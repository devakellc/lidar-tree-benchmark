#!/usr/bin/env python
"""Extract the `model` weights of a published CanopyRS checkpoint, re-save them
alone, and prove every tensor unchanged (docs/canopyrs-arm-protocol.md,
amendment of 8 December 2026 on the checkpoints).

The published files also hold optimizer and grad-scaler state that names
classes outside the protocol's allowlist (omegaconf, typing, builtins). They
are never passed to torch.load. Instead:

1. The archive must pass scan_checkpoint.layout_problems (the zip layout
   PyTorch writes; no prepended or appended data, no duplicate members).
2. data.pkl is read by a restricted unpickler: find_class admits the
   protocol's allowlist, mapped to local stand-ins (the tensor rebuild returns
   a reference to a storage record, the storage types are dtype markers), and
   turns every other name into an inert stub that is never imported. Storage
   records are not read while unpickling.
3. Only the top-level `model` entry is kept; it must map names to tensor
   references. Each tensor is rebuilt from its storage record (data/<n>) as a
   view with the recorded offset, size and stride.
4. The tensors are saved alone as {'model': OrderedDict} with torch.save.
5. The re-saved file is loaded with torch.load(weights_only=True) and every
   tensor's bytes are compared with the bytes of the same view taken directly
   from the original archive's storage record.

    python extract_model.py <published.pth> <model_only.pth> <report.json>

Exit 0 when every tensor is identical, 1 otherwise; a refused archive or an
unexpected `model` entry stops with exit 2.
"""
import collections
import hashlib
import json
import pickle
import sys
import zipfile
from pathlib import Path

import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import scan_checkpoint  # noqa: E402  (standard library only)

DTYPES = {'FloatStorage': torch.float32, 'HalfStorage': torch.float16,
          'BFloat16Storage': torch.bfloat16, 'DoubleStorage': torch.float64,
          'LongStorage': torch.int64, 'IntStorage': torch.int32, 'ShortStorage': torch.int16,
          'CharStorage': torch.int8, 'ByteStorage': torch.uint8, 'BoolStorage': torch.bool}


class StorageType:
    def __init__(self, name):
        self.name, self.dtype = name, DTYPES[name]


class StorageRef:
    def __init__(self, stype, key, location, numel):
        self.dtype, self.key, self.location, self.numel = stype.dtype, str(key), location, numel


class TensorRef:
    def __init__(self, storage, offset, size, stride):
        self.storage, self.offset, self.size, self.stride = storage, offset, tuple(size), tuple(stride)


def _rebuild_tensor_v2(storage, storage_offset, size, stride, requires_grad=False,
                       backward_hooks=None, metadata=None):
    return TensorRef(storage, storage_offset, size, stride)


class Inert:
    """Stands in for every name outside the allowlist; state is discarded."""
    names = collections.Counter()

    def __init__(self, *args, **kwargs):
        pass

    def __call__(self, *args, **kwargs):
        return Inert()

    def __setstate__(self, state):
        pass

    def __setitem__(self, key, value):
        pass

    def append(self, value):
        pass

    def extend(self, values):
        pass


def _inert_class(module, name):
    Inert.names[f'{module}.{name}'] += 1
    return Inert


# Safe by construction: find_class never imports a name. Allowlisted names map to
# the local stand-ins above, every other name to Inert; persistent ids become
# references to storage records, which are read only after unpickling.
class RestrictedUnpickler(pickle.Unpickler):
    def find_class(self, module, name):
        if (module, name) not in scan_checkpoint.ALLOWED:
            return _inert_class(module, name)
        if (module, name) == ('torch._utils', '_rebuild_tensor_v2'):
            return _rebuild_tensor_v2
        if module == 'torch' and name in DTYPES:
            return StorageType(name)
        if (module, name) == ('collections', 'OrderedDict'):
            return collections.OrderedDict
        return _inert_class(module, name)          # numpy and codecs names: not needed here

    def persistent_load(self, pid):
        if not (isinstance(pid, tuple) and pid and pid[0] == 'storage'):
            raise pickle.UnpicklingError(f'unexpected persistent id {pid!r}')
        _, stype, key, location, numel = pid
        if not isinstance(stype, StorageType):
            raise pickle.UnpicklingError('storage of an unknown type')
        return StorageRef(stype, key, location, numel)


def view_from_record(raw, ref):
    """The tensor a reference describes, from its storage record's bytes."""
    base = torch.frombuffer(bytearray(raw), dtype=ref.storage.dtype)
    if base.numel() != ref.storage.numel:
        raise ValueError(f'record {ref.storage.key} holds {base.numel()} elements, '
                         f'not {ref.storage.numel}')
    return torch.as_strided(base, ref.size, ref.stride, ref.offset).clone()


def tensor_bytes(t):
    return t.contiguous().reshape(-1).view(torch.uint8).numpy().tobytes()


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def main(argv):
    src, dst, rep = argv
    report = {'published': src, 'published_sha256': sha256(src)}
    problems, names = scan_checkpoint.layout_problems(src)
    if problems:
        report['refused'] = problems
        json.dump(report, open(rep, 'w'), indent=1)
        print(json.dumps(report, indent=1))
        return 2
    top = names[0].split('/', 1)[0]
    with zipfile.ZipFile(src) as z:
        infos = {i.filename: i for i in z.infolist()}
        if z.read(infos[f'{top}/byteorder']).decode().strip() != 'little':
            raise SystemExit('byte order is not little-endian')
        with z.open(infos[f'{top}/data.pkl']) as f:
            obj = RestrictedUnpickler(f).load()
        if not isinstance(obj, dict) or 'model' not in obj:
            report['refused'] = ['no top-level model entry']
        report['top_level_keys'] = sorted(str(k) for k in obj) if isinstance(obj, dict) else None
        report['stubbed_names'] = dict(sorted(Inert.names.items()))
        model = obj.get('model') if isinstance(obj, dict) else None
        if not isinstance(model, dict) or not all(isinstance(v, TensorRef) for v in model.values()):
            report.setdefault('refused', []).append('model entry is not a mapping of tensors')
        if 'refused' in report:
            json.dump(report, open(rep, 'w'), indent=1)
            print(json.dumps(report, indent=1))
            return 2
        records = {}
        sd = collections.OrderedDict()
        for k, ref in model.items():
            name = f'{top}/data/{ref.storage.key}'
            if name not in records:
                records[name] = z.read(infos[name])
            sd[k] = view_from_record(records[name], ref)
        torch.save({'model': sd}, dst)
        again = torch.load(dst, map_location='cpu', weights_only=True)['model']
        differ = []
        for k, ref in model.items():
            expect = view_from_record(records[f'{top}/data/{ref.storage.key}'], ref)
            got = again.get(k)
            if (got is None or got.dtype != expect.dtype or tuple(got.shape) != tuple(expect.shape)
                    or tensor_bytes(got) != tensor_bytes(expect)):
                differ.append(k)
    report.update(model_tensors=len(model), storage_records_read=len(records),
                  tensors_differing=differ, extra_keys_in_resaved=sorted(set(again) - set(model)),
                  resaved=dst, resaved_sha256=sha256(dst), resaved_bytes=Path(dst).stat().st_size,
                  dtypes=dict(collections.Counter(str(t.dtype) for t in sd.values())))
    ok = not differ and not report['extra_keys_in_resaved']
    json.dump(report, open(rep, 'w'), indent=1)
    print(json.dumps({k: v for k, v in report.items() if k != 'tensors_differing'}, indent=1))
    print('EXTRACTION', 'PASS' if ok else 'FAIL', f'({len(model) - len(differ)} of {len(model)} identical)')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
