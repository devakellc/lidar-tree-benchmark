#!/usr/bin/env python3
"""Static opcode scan of a PyTorch checkpoint before anything loads it.

CanopyRS loads its checkpoints with torch.load(..., weights_only=False), which
unpickles them and so runs whatever callables the pickle names. Before that,
this scan reads every pickle inside the checkpoint's zip archive with
pickletools, which parses opcodes and executes nothing, and refuses the file
(docs/canopyrs-arm-protocol.md, container plan, checkpoint scan) when:

- it is not laid out as PyTorch writes a checkpoint: a zip signature at
  offset 0, nothing appended, no duplicate or overlapping members, members
  stored uncompressed, one top-level folder holding one data.pkl, the data/
  records and PyTorch's small version files (so that this scan and PyTorch's
  loader read the same pickle), or it holds TorchScript code;
- a pickle uses an extension-registry opcode (EXT1, EXT2, EXT4);
- a STACK_GLOBAL's module and name are not strings pushed, or fetched from
  the memo, just before it;
- any GLOBAL, STACK_GLOBAL or INST names a module and name outside ALLOWED.

Standard library only; nothing is imported from the checkpoint.

    python3 -I gpu/canopyrs-sm120/scan_checkpoint.py <model_best.pth> [<report.json>]

Exit 0 when the file passes, 1 when it is refused.
"""
import _compat_pickle
import hashlib
import json
import pickletools
import sys
import zipfile
from collections import Counter
from pathlib import Path

# The first nine as in gpu/forestmamba-sm120/fm_checkpoint.py lines 18 to 23;
# then the storage types PyTorch's zip format records for each tensor.
ALLOWED = {
    ('torch._utils', '_rebuild_tensor_v2'), ('collections', 'OrderedDict'),
    ('_codecs', 'encode'), ('numpy', 'dtype'), ('numpy', 'ndarray'),
    ('numpy.core.multiarray', '_reconstruct'), ('numpy.core.multiarray', 'scalar'),
    ('numpy._core.multiarray', '_reconstruct'), ('numpy._core.multiarray', 'scalar'),
} | {('torch', f'{t}Storage') for t in (
    'Float', 'Half', 'BFloat16', 'Double', 'Long', 'Int', 'Short', 'Char', 'Byte', 'Bool')}

STRING_OPS = {'SHORT_BINUNICODE', 'BINUNICODE', 'BINUNICODE8', 'UNICODE',
              'SHORT_BINSTRING', 'BINSTRING', 'STRING'}
GET_OPS = {'GET', 'BINGET', 'LONG_BINGET'}
PUT_OPS = {'PUT', 'BINPUT', 'LONG_BINPUT'}
EXT_OPS = {'EXT1', 'EXT2', 'EXT4'}


def _fix(module, name, proto):
    """The names Python's unpickler would look up (fix_imports for protocol < 3)."""
    if proto < 3:
        if (module, name) in _compat_pickle.NAME_MAPPING:
            module, name = _compat_pickle.NAME_MAPPING[(module, name)]
        elif module in _compat_pickle.IMPORT_MAPPING:
            module = _compat_pickle.IMPORT_MAPPING[module]
    return module, name


def scan_pickle(data):
    """Globals named by one pickle, and the reasons to refuse it (if any)."""
    found, refusals = Counter(), []
    memo, last = {}, []           # memo: index -> string or None; last: recent stack values
    proto = 0
    try:
        ops = list(pickletools.genops(data))
    except Exception as e:        # malformed pickle: refuse, never guess
        return found, [f'unparsable pickle: {e}']
    for op, arg, _pos in ops:
        n = op.name
        if n == 'PROTO':
            proto = arg
            continue
        if n == 'FRAME':          # framing leaves the stack as it is
            continue
        if n in EXT_OPS:
            refusals.append(f'extension opcode {n}')
        elif n in STRING_OPS:
            last.append(arg if isinstance(arg, str) else None)
        elif n in GET_OPS:
            last.append(memo.get(arg))
        elif n == 'MEMOIZE':
            memo[len(memo)] = last[-1] if last else None
            continue                  # leaves the stack as it is
        elif n in PUT_OPS:
            memo[arg] = last[-1] if last else None
            continue
        elif n in ('GLOBAL', 'INST'):
            module, name = arg.split(' ', 1)
            found[_fix(module, name, proto)] += 1
            last.append(None)
        elif n == 'STACK_GLOBAL':
            if len(last) < 2 or not isinstance(last[-2], str) or not isinstance(last[-1], str):
                refusals.append('STACK_GLOBAL whose module and name cannot be resolved statically')
            else:
                found[_fix(last[-2], last[-1], proto)] += 1
            last.append(None)
        else:
            last.append(None)
        if len(last) > 2:
            del last[:-2]
    for g in sorted(found):
        if g not in ALLOWED:
            refusals.append(f'global outside the allowlist: {g[0]}.{g[1]}')
    return found, refusals


# What PyTorch's zip format writes under its one top-level folder: data.pkl,
# the tensor records data/<n>, and these small files (version and byte order,
# the serialization id, and in some PyTorch versions alignment and format).
LAYOUT_FILES = {'data.pkl', 'version', 'byteorder', '.data/version', '.data/serialization_id',
                '.format_version', '.storage_alignment'}


def layout_problems(path):
    """Ways the archive departs from a plain PyTorch zip, and its member list.

    The scan and PyTorch's loader must read the same bytes: no data before the
    first local header or after the end-of-central-directory record, no
    duplicate or overlapping members, every member stored uncompressed, and only
    the files PyTorch writes under one top-level folder.
    """
    problems = []
    size = Path(path).stat().st_size
    with open(path, 'rb') as f:
        if f.read(4) != b'PK\x03\x04':
            return ['no zip signature at offset 0 (data prepended, or not a zip archive)'], []
        f.seek(max(size - 22, 0))
        if f.read(4) != b'PK\x05\x06':
            problems.append('end-of-central-directory record is not at the end of the file '
                            '(an archive comment or appended data)')
    try:
        z = zipfile.ZipFile(path)
    except zipfile.BadZipFile as e:
        return [f'unreadable zip: {e}'], []
    with z:
        infos = z.infolist()
        names = [i.filename for i in infos]
        if not infos:
            return ['empty archive'], []
        dups = sorted(n for n, c in Counter(names).items() if c > 1)
        if dups:
            problems.append(f'duplicate member names: {dups}')
        if min(i.header_offset for i in infos) != 0:
            problems.append('the first member does not start at offset 0')
        if z.comment:
            problems.append('archive comment present')
        with open(path, 'rb') as f:
            spans = []
            for i in infos:
                f.seek(i.header_offset)
                h = f.read(30)
                if len(h) < 30 or h[:4] != b'PK\x03\x04':
                    problems.append(f'{i.filename}: no local header at its offset')
                    continue
                n_len, x_len = int.from_bytes(h[26:28], 'little'), int.from_bytes(h[28:30], 'little')
                spans.append((i.header_offset, i.header_offset + 30 + n_len + x_len + i.compress_size,
                              i.filename))
            spans.sort()
            for (s0, e0, n0), (s1, _e1, n1) in zip(spans, spans[1:]):
                if s1 < e0:
                    problems.append(f'members overlap: {n0} and {n1}')
        if any(i.compress_type != zipfile.ZIP_STORED for i in infos):
            problems.append('compressed members (PyTorch stores every member uncompressed)')
        tops = {n.split('/', 1)[0] for n in names}
        if len(tops) != 1 or any('/' not in n for n in names):
            problems.append(f'not one top-level folder: {sorted(tops)}')
        top = sorted(tops)[0]
        rel = [n.split('/', 1)[1] if '/' in n else n for n in names]
        stray = sorted(n for n, r in zip(names, rel)
                       if r not in LAYOUT_FILES and not (r.startswith('data/') and r[5:].isdigit()))
        if stray:
            problems.append(f'members PyTorch does not write: {stray}')
        if rel.count('data.pkl') != 1:
            problems.append(f'{rel.count("data.pkl")} data.pkl members, not one')
        if 'version' not in rel:
            problems.append('no version member')
    return problems, names


def scan_checkpoint(path):
    """A report dict; report['ok'] is True only when nothing was refused."""
    report = {'file': str(path), 'ok': False, 'layout': {}, 'pickles': [], 'globals': {},
              'refusals': []}
    problems, names = layout_problems(path)
    rel = Counter('data/<n>' if n.split('/', 1)[-1].startswith('data/') else n.split('/', 1)[-1]
                  for n in names)
    report['layout'] = dict(sorted(rel.items()))
    report['refusals'].extend(problems)
    if not names:
        return report
    if any(n.endswith('/constants.pkl') or '/code/' in n for n in names):
        report['refusals'].append('TorchScript archive')
    allg = Counter()
    with zipfile.ZipFile(path) as z:
        for info in z.infolist():                    # by entry, never by name
            if not info.filename.endswith('.pkl'):
                continue
            with z.open(info) as member:
                found, refusals = scan_pickle(member.read())
            allg.update(found)
            report['pickles'].append(info.filename)
            report['refusals'].extend(f'{info.filename}: {r}' for r in refusals)
    if not report['pickles']:
        report['refusals'].append('no pickle in the archive')
    report['globals'] = {f'{m}.{k}': c for (m, k), c in sorted(allg.items())}
    report['ok'] = not report['refusals']
    return report


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def main(argv):
    if not 1 <= len(argv) <= 2:
        raise SystemExit(__doc__)
    report = scan_checkpoint(argv[0])
    report['sha256'] = sha256(argv[0])
    text = json.dumps(report, indent=1)
    if len(argv) == 2:
        with open(argv[1], 'w', encoding='utf-8') as f:
            f.write(text + '\n')
    print(text)
    print('PASS' if report['ok'] else 'REFUSED')
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
