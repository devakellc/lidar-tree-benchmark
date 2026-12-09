#!/usr/bin/env python3
"""List the members of .npz archives and read each array's header only.

The .npy header is a Python literal (a dict of descr, fortran_order, shape),
parsed here with ast.literal_eval; no array data is read and nothing is
unpickled. An object dtype ('|O') would need pickle and is flagged.

    python3 -I npz_headers.py <out.json> <file.npz> [<file.npz> ...]
"""
import ast
import json
import struct
import sys
import zipfile


def npy_header(fp):
    magic = fp.read(6)
    if magic != b'\x93NUMPY':
        raise ValueError('not an .npy member')
    major, minor = fp.read(2)
    if major == 1:
        (hlen,) = struct.unpack('<H', fp.read(2))
    elif major in (2, 3):
        (hlen,) = struct.unpack('<I', fp.read(4))
    else:
        raise ValueError(f'npy version {major}.{minor}')
    header = fp.read(hlen).decode('latin1' if major < 3 else 'utf8')
    d = ast.literal_eval(header)
    return {'npy_version': f'{major}.{minor}', 'descr': str(d['descr']),
            'fortran_order': d['fortran_order'], 'shape': list(d['shape']),
            'object_dtype': 'O' in str(d['descr'])}


def main(out, paths):
    report = {}
    for p in paths:
        with zipfile.ZipFile(p) as z:
            members = {}
            for info in z.infolist():
                with z.open(info) as fp:
                    members[info.filename] = npy_header(fp)
                members[info.filename]['compress_type'] = info.compress_type
        report[p.rsplit('/', 1)[-1]] = members
    with open(out, 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=1)
    for name, members in report.items():
        print(name)
        for m, h in members.items():
            print(f"  {m:24s} {h['descr']:6s} {str(h['shape']):18s} object={h['object_dtype']}")


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
