#!/usr/bin/env python3
"""Input and output adapters of the MA-TreeSeg pilot, and a dry run's stand-in.

Standard library and numpy only; nothing from the release is imported. Run
with ``python3 -I``, on the host (scripts/ma_treeseg_pilot.R calls it) or in
the runtime image.

    to-npz   <points.csv> <cell.json> <input.npz>
        points.csv holds source_index,X,Y,Z: the clip's points in file order,
        in UTM metres. cell.json gives origin_x, origin_y and origin_z. Writes
        the routine's input: coords (N x 3 float32, the origin subtracted in
        double precision before the cast), feat (N x 1 float32, all zero; the
        network replaces it with ones) and source_index (N int64), which the
        routine does not read.
    from-npz <segmented.npz> <input.npz> <labels.csv>
        The routine's output as source_index,instance, with the background
        label 0 written empty (NA in R). Refuses an object array, a missing or
        non-integer pred_instances, a negative label, another row count, and x
        or y that differ from the input's.
    stand-in <input.npz> <out_dir>
        For a dry run of the host side only: writes segmented.npz,
        base_points.csv and run.json in the runner's formats, marked as a
        stand-in, from a 10 m grid over the points more than 2 m above the
        lowest. No model is involved.
    compare-labels <a.npz> <b.npz>
        Whether two runs' pred_instances are equal, or the same partition
        under other ids (the installation check with and without the
        wrapper). Reads the plain member only.
"""
import ast
import csv
import hashlib
import json
import struct
import sys
import zipfile
from pathlib import Path

import numpy as np


class AdapterError(Exception):
    """An input or output the pilot refuses."""


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def npy_header(fp):
    """The header of one .npy member, parsed as a literal; no data is read."""
    if fp.read(6) != b'\x93NUMPY':
        raise AdapterError('not an .npy member')
    major, minor = fp.read(2)
    if major == 1:
        (hlen,) = struct.unpack('<H', fp.read(2))
    elif major in (2, 3):
        (hlen,) = struct.unpack('<I', fp.read(4))
    else:
        raise AdapterError(f'npy version {major}.{minor}')
    d = ast.literal_eval(fp.read(hlen).decode('latin1' if major < 3 else 'utf8'))
    descr = str(d['descr'])
    return {'descr': descr, 'shape': list(d['shape']), 'object_dtype': 'O' in descr}


def npz_members(path):
    """Member name (without .npy) -> header, for every member of an .npz."""
    out = {}
    with zipfile.ZipFile(path) as z:
        names = [i.filename for i in z.infolist()]
        if len(names) != len(set(names)):
            raise AdapterError(f'{path}: duplicate member names')
        for info in z.infolist():
            if not info.filename.endswith('.npy'):
                raise AdapterError(f'{path}: member {info.filename} is not an array')
            with z.open(info) as fp:
                out[info.filename[:-4]] = npy_header(fp)
    return out


def read_points_csv(path):
    with open(path, newline='') as f:
        header = f.readline().strip()
    if header != 'source_index,X,Y,Z':
        raise AdapterError(f'{path}: header is {header!r}, not source_index,X,Y,Z')
    a = np.loadtxt(path, delimiter=',', skiprows=1, dtype=np.float64, ndmin=2)
    if a.shape[0] == 0 or a.shape[1] != 4:
        raise AdapterError(f'{path}: no points')
    si = a[:, 0]
    if not np.all(si == np.round(si)) or si.min() < 0:
        raise AdapterError(f'{path}: source_index is not a non-negative integer')
    return si.astype(np.int64), a[:, 1:4]


def write_input_npz(points_csv, cell_json, out_npz):
    out_npz = Path(out_npz)
    if out_npz.suffix != '.npz' or out_npz.exists():
        raise AdapterError(f'{out_npz}: must be a new .npz path')
    si, xyz = read_points_csv(points_csv)
    cell = json.loads(Path(cell_json).read_text())
    origin = np.array([cell['origin_x'], cell['origin_y'], cell['origin_z']], dtype=np.float64)
    if not np.all(np.isfinite(xyz)) or not np.all(np.isfinite(origin)):
        raise AdapterError('coordinates or origin not finite')
    if np.unique(si).size != si.size:
        raise AdapterError('source_index repeats a point')
    local = xyz - origin                      # double precision first
    coords = local.astype(np.float32)
    err = float(np.max(np.abs(coords.astype(np.float64) - local)))
    if err > 0.005:                           # a wrong origin, not a rounding
        raise AdapterError(f'float32 coordinates lose {err:.4f} m; check the origin')
    feat = np.zeros((len(si), 1), dtype=np.float32)
    np.savez(out_npz, coords=coords, feat=feat, source_index=si)
    return {'n': int(len(si)), 'max_float32_error_m': err, 'sha256': sha256_file(out_npz)}


def read_output(segmented_npz, input_npz):
    """(source_index, pred_instances) of a run, after every refusal check."""
    members = npz_members(segmented_npz)
    obj = sorted(k for k, h in members.items() if h['object_dtype'])
    if obj:
        raise AdapterError(f'output holds object arrays (pickles): {obj}')
    for need in ('pred_instances', 'coords'):
        if need not in members:
            raise AdapterError(f'output lacks {need}')
    with np.load(segmented_npz, allow_pickle=False) as d:
        pred = d['pred_instances']
        out_coords = d['coords']
    with np.load(input_npz, allow_pickle=False) as d:
        in_coords = d['coords']
        si = d['source_index']
    if pred.ndim != 1 or pred.dtype.kind not in 'iu':
        raise AdapterError(f'pred_instances is {pred.dtype} {pred.shape}, not integer labels')
    if not (len(pred) == len(in_coords) == len(si)) or out_coords.shape != in_coords.shape:
        raise AdapterError(f'output has {len(pred)} rows, input {len(in_coords)}')
    if (pred < 0).any():
        raise AdapterError(f'{int((pred < 0).sum())} negative labels (-1) in the output')
    if not np.array_equal(out_coords[:, :2], in_coords[:, :2]):
        raise AdapterError('output x and y differ from the input; row order not kept')
    return si.astype(np.int64), pred.astype(np.int64)


def write_labels_csv(si, pred, out_csv):
    out_csv = Path(out_csv)
    if out_csv.exists():
        raise AdapterError(f'{out_csv} exists')
    with open(out_csv, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['source_index', 'instance'])
        for s, p in zip(si.tolist(), pred.tolist()):
            w.writerow([s, p if p > 0 else ''])
    return {'n': int(len(si)), 'n_instances': int(np.unique(pred[pred > 0]).size),
            'n_background': int((pred == 0).sum()), 'sha256': sha256_file(out_csv)}


def recovered_trees(reference, predicted):
    """The installation check's rule, fixed in Amendment 1.

    A labelled tree is recovered when more than half of its points fall in one
    predicted instance and more than half of that instance's points are its
    own. Reference 0 and prediction 0 are background; an instance's points
    include background points it holds.
    """
    ref = np.asarray(reference).astype(np.int64)
    pred = np.asarray(predicted).astype(np.int64)
    if ref.shape != pred.shape:
        raise AdapterError('reference and prediction differ in length')
    ref_ids, ref_n = np.unique(ref[ref > 0], return_counts=True)
    pred_ids, pred_n = np.unique(pred[pred > 0], return_counts=True)
    pred_size = dict(zip(pred_ids.tolist(), pred_n.tolist()))
    both = (ref > 0) & (pred > 0)
    trees = []
    if both.any():
        pairs, counts = np.unique(np.stack([ref[both], pred[both]], axis=1), axis=0,
                                  return_counts=True)
    else:
        pairs, counts = np.zeros((0, 2), dtype=np.int64), np.zeros(0, dtype=np.int64)
    for t, n in zip(ref_ids.tolist(), ref_n.tolist()):
        sel = pairs[:, 0] == t
        if sel.any():
            c = counts[sel]
            k = int(np.argmax(c))                    # ties: the smaller instance id
            best, overlap = int(pairs[sel][k, 1]), int(c[k])
        else:
            best, overlap = 0, 0
        ok = best > 0 and 2 * overlap > n and 2 * overlap > pred_size[best]
        trees.append({'tree': t, 'points': n, 'instance': best, 'overlap': overlap,
                      'instance_points': pred_size.get(best, 0), 'recovered': bool(ok)})
    return {'n_labelled': len(trees), 'n_instances': len(pred_size),
            'n_recovered': sum(t['recovered'] for t in trees), 'trees': trees}


def compare_labels(a_npz, b_npz):
    """pred_instances of two runs on the same input: equal, or the same
    partition under other ids, or different. Plain members only."""
    with np.load(a_npz, allow_pickle=False) as d:
        a = d['pred_instances']
    with np.load(b_npz, allow_pickle=False) as d:
        b = d['pred_instances']
    if a.shape != b.shape:
        return {'equal': False, 'same_partition': False, 'reason': 'lengths differ'}
    pairs = np.unique(np.stack([a, b], axis=1), axis=0)
    same = len(pairs) == np.unique(a).size == np.unique(b).size
    return {'equal': bool(np.array_equal(a, b)), 'same_partition': bool(same),
            'n_points': int(a.size), 'n_differ': int((a != b).sum()),
            'instances': [int(np.unique(a[a > 0]).size), int(np.unique(b[b > 0]).size)]}


def stand_in(input_npz, out_dir):
    """Writes the runner's three output files from a grid, for a dry run only."""
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=False)
    with np.load(input_npz, allow_pickle=False) as d:
        coords = d['coords']
        feat = d['feat']
    z = coords[:, 2].astype(np.float64)
    tree = z > z.min() + 2.0
    if (coords[:, :2] < 0).any():
        raise AdapterError('stand-in expects local x and y from the clip corner')
    cell = np.floor(coords[:, :2] / 10.0).astype(np.int64)
    keys = cell[:, 0] * 100000 + cell[:, 1]
    uniq = np.unique(keys[tree])
    pred = np.zeros(len(coords), dtype=np.int32)
    pred[tree] = np.searchsorted(uniq, keys[tree]) + 1
    np.savez_compressed(out / 'segmented.npz', coords=coords, feat=feat, pred_instances=pred,
                        semantic_pred_class=np.where(tree, 0, 1).astype(np.int64))
    with open(out / 'base_points.csv', 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['id', 'x', 'y'])
        for i, k in enumerate(uniq.tolist(), start=1):
            cx, cy = divmod(k, 100000)
            w.writerow([i, cx * 10.0 + 5.0, cy * 10.0 + 5.0])
    rec = {'mode': 'stand-in', 'stand_in': True, 'status': 'ok', 'error': None,
           'path': 'stand-in', 'wrapper': False, 'n_base_points': int(len(uniq)),
           'wall_seconds': None, 'peak_gpu_allocated_bytes': None,
           'peak_gpu_reserved_bytes': None, 'input_sha256': sha256_file(input_npz),
           'outputs': {p.name: sha256_file(p) for p in (out / 'segmented.npz',
                                                       out / 'base_points.csv')}}
    (out / 'run.json').write_text(json.dumps(rec, indent=1) + '\n')
    return rec


def main(argv):
    if not argv:
        raise SystemExit(__doc__)
    cmd, args = argv[0], argv[1:]
    try:
        if cmd == 'to-npz' and len(args) == 3:
            res = write_input_npz(*args)
        elif cmd == 'from-npz' and len(args) == 3:
            si, pred = read_output(args[0], args[1])
            res = write_labels_csv(si, pred, args[2])
        elif cmd == 'stand-in' and len(args) == 2:
            res = stand_in(*args)
        elif cmd == 'compare-labels' and len(args) == 2:
            res = compare_labels(*args)
        else:
            raise SystemExit(__doc__)
    except AdapterError as e:
        print(f'refused: {e}', file=sys.stderr)
        return 1
    print(json.dumps(res))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
