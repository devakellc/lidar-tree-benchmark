#!/usr/bin/env python3
"""Read the structure of a PyTorch checkpoint's pickle without unpickling it.

Walks the opcodes of the archive's data.pkl with pickletools.genops (which only
parses) and simulates the pickle's stack with inert placeholders: a GLOBAL
becomes ('GLOBAL', module, name), a REDUCE or NEWOBJ ('CALL', callable, args),
a persistent id ('PERSID', args). Nothing named in the pickle is imported or
called. Writes the top-level keys and, for every tensor rebuilt through
torch._utils._rebuild_tensor_v2, its shape and storage type, to a JSON report.
Run the static scan (scan_checkpoint.py) first; this reads structure only.

    python3 -I pickle_structure.py <checkpoint.pth> <report.json>
"""
import json
import pickletools
import sys
import zipfile

MARK = object()
_ITEMS = {}       # id(placeholder) -> (placeholder, items) for OrderedDict() etc.

LITERAL_OPS = {'SHORT_BINUNICODE', 'BINUNICODE', 'BINUNICODE8', 'UNICODE',
               'SHORT_BINSTRING', 'BINSTRING', 'STRING', 'SHORT_BINBYTES',
               'BINBYTES', 'BINBYTES8', 'BININT', 'BININT1', 'BININT2',
               'LONG1', 'LONG4', 'INT', 'LONG', 'BINFLOAT', 'FLOAT'}


def _key(k):
    return k if isinstance(k, (str, int, float, bool, type(None))) else repr(k)[:80]


def _pop_mark(stack):
    i = len(stack) - 1 - stack[::-1].index(MARK)
    items = stack[i + 1:]
    del stack[i:]
    return items


def _setitem(target, k, v):
    if isinstance(target, dict):
        target[_key(k)] = v
    elif isinstance(target, tuple) and target and target[0] == 'CALL':
        _ITEMS.setdefault(id(target), (target, {}))[1][_key(k)] = v
    else:
        raise SystemExit(f'setitem on {type(target).__name__}')


def _append(target, items):
    if isinstance(target, list):
        target.extend(items)
    else:
        _ITEMS.setdefault(id(target), (target, []))[1].extend(items)


def simulate(data):
    stack, memo = [], {}
    for op, arg, _pos in pickletools.genops(data):
        n = op.name
        if n in ('PROTO', 'FRAME'):
            continue
        if n == 'MARK':
            stack.append(MARK)
        elif n == 'EMPTY_DICT':
            stack.append({})
        elif n == 'EMPTY_LIST':
            stack.append([])
        elif n == 'EMPTY_TUPLE':
            stack.append(())
        elif n in LITERAL_OPS:
            stack.append(arg)
        elif n == 'NONE':
            stack.append(None)
        elif n in ('NEWTRUE', 'NEWFALSE'):
            stack.append(n == 'NEWTRUE')
        elif n in ('TUPLE1', 'TUPLE2', 'TUPLE3'):
            k = int(n[-1])
            items = tuple(stack[-k:])
            del stack[-k:]
            stack.append(items)
        elif n == 'TUPLE':
            stack.append(tuple(_pop_mark(stack)))
        elif n == 'LIST':
            stack.append(list(_pop_mark(stack)))
        elif n == 'DICT':
            items = _pop_mark(stack)
            stack.append({_key(items[j]): items[j + 1] for j in range(0, len(items), 2)})
        elif n == 'MEMOIZE':
            memo[len(memo)] = stack[-1]
        elif n in ('PUT', 'BINPUT', 'LONG_BINPUT'):
            memo[arg] = stack[-1]
        elif n in ('GET', 'BINGET', 'LONG_BINGET'):
            stack.append(memo[arg])
        elif n == 'GLOBAL':
            module, name = arg.split(' ', 1)
            stack.append(('GLOBAL', module, name))
        elif n == 'STACK_GLOBAL':
            name = stack.pop()
            module = stack.pop()
            stack.append(('GLOBAL', module, name))
        elif n in ('REDUCE', 'NEWOBJ'):
            args = stack.pop()
            func = stack.pop()
            stack.append(('CALL', func, args))
        elif n == 'BINPERSID':
            stack.append(('PERSID', stack.pop()))
        elif n == 'BUILD':
            state = stack.pop()
            stack.append(('BUILT', stack.pop(), state))
        elif n == 'SETITEM':
            v = stack.pop()
            k = stack.pop()
            _setitem(stack[-1], k, v)
        elif n == 'SETITEMS':
            items = _pop_mark(stack)
            for j in range(0, len(items), 2):
                _setitem(stack[-1], items[j], items[j + 1])
        elif n == 'APPEND':
            _append(stack[-1], [stack.pop()])
        elif n == 'APPENDS':
            items = _pop_mark(stack)
            _append(stack[-1], items)
        elif n == 'STOP':
            return stack.pop()
        else:
            raise SystemExit(f'opcode not handled: {n}')
    raise SystemExit('pickle has no STOP')


def describe(obj):
    """A JSON-able summary of a simulated object."""
    if isinstance(obj, dict):
        return {k: describe(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [describe(v) for v in obj[:5]] + (['...'] if len(obj) > 5 else [])
    if isinstance(obj, tuple) and obj and obj[0] == 'CALL':
        func, args = obj[1], obj[2]
        fname = (f'{func[1]}.{func[2]}' if isinstance(func, tuple) and func[0] == 'GLOBAL'
                 else repr(func))
        if fname == 'torch._utils._rebuild_tensor_v2':
            storage = args[0]
            stype = storage[1][1] if isinstance(storage, tuple) and storage[0] == 'PERSID' else None
            st = f'{stype[1]}.{stype[2]}' if isinstance(stype, tuple) else repr(stype)
            return {'tensor': list(args[2]), 'storage': st}
        reg = _ITEMS.get(id(obj))
        if reg is not None:
            items = reg[1]
            if isinstance(items, dict):
                return {'__call__': fname, 'items': {k: describe(v) for k, v in items.items()}}
            return {'__call__': fname, 'items': [describe(v) for v in items[:5]]}
        return {'__call__': fname}
    if isinstance(obj, tuple) and obj and obj[0] == 'BUILT':
        return {'__built__': describe(obj[1])}
    if isinstance(obj, tuple):
        return [describe(v) for v in obj]
    if isinstance(obj, bytes):
        return f'<{len(obj)} bytes>'
    return obj


def read_structure(path):
    with zipfile.ZipFile(path) as z:
        infos = [i for i in z.infolist() if i.filename.endswith('/data.pkl')]
        if len(infos) != 1:
            raise SystemExit(f'{len(infos)} data.pkl members, not one')
        data = z.read(infos[0])
        small = {}
        for i in z.infolist():
            rel = i.filename.split('/', 1)[1]
            if not rel.startswith('data/') and rel != 'data.pkl':
                small[rel] = z.read(i)[:64].decode('ascii', 'replace')
    _ITEMS.clear()
    top = simulate(data)
    return {'pickle_member': infos[0].filename, 'small_members': small,
            'top_level_type': type(top).__name__,
            'top_level_keys': list(top.keys()) if isinstance(top, dict) else None,
            'structure': describe(top)}


def main(argv):
    if len(argv) != 2:
        raise SystemExit(__doc__)
    report = read_structure(argv[0])
    with open(argv[1], 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=1)
    keys = report['top_level_keys'] or []
    print(json.dumps({'pickle_member': report['pickle_member'],
                      'small_members': report['small_members'],
                      'top_level_type': report['top_level_type'],
                      'n_top_level_keys': len(keys), 'first_keys': keys[:10]}, indent=1))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
