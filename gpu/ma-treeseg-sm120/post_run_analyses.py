#!/usr/bin/env python3
"""Analyses of the MA-TreeSeg pilot made after its run, outside its protocol.

numpy only; reads the run's files and writes only the paths it is given.
scripts/ma_treeseg_post_run.R calls it and adds the provider's ground class.

    cell <cell folder> <flags.csv> <slice.json>
        The network's tree or non-tree call for every source point
        (source_index,called_tree): from out/segmented.npz when the routine
        completed, or else from the tree points it wrote before it stopped
        (out/work/output/tree_points_only.npz), matched to the input's rows in
        order. And the slice the trunk-base step drew, by its rule: the tree
        points in the slab, or every tree point seen from above when the slab
        is empty; their extent, and the pixels per metre of the 1024-pixel
        image Segment Anything was shown.
    example <install-check folder> <plot_23_annotated.npz> <out.json>
        The same slice figures for the release's example, the example's
        horizontal extent, and for each labelled tree not recovered: its
        largest share in one predicted instance, and which reference tree
        holds the largest share of that instance.
"""
import csv
import json
import sys
from pathlib import Path

import numpy as np

RESOLUTION, POINT_SIZE = 1024, 2           # points_to_image() defaults
SHARE, THICKNESS, MIN_HALF = 0.1, 0.02, 0.25  # the routine's slice settings


def slice_figures(tree_xyz):
    """The trunk-base module's slice (lines 144 to 167) and image scale (170 to 233)."""
    z = tree_xyz[:, 2].astype(np.float64)
    z_min, z_max = float(z.min()), float(z.max())
    rng = z_max - z_min
    height = z_min + rng * SHARE
    half = max(rng * THICKNESS, MIN_HALF)
    mask = (z >= height - half) & (z <= height + half)
    projection = not mask.any()
    pts = tree_xyz[:, :2] if projection else tree_xyz[mask][:, :2]
    pts = pts.astype(np.float64)
    extent = float(max(np.ptp(pts[:, 0]), np.ptp(pts[:, 1])))
    scale = (RESOLUTION - 2 * POINT_SIZE) / (1.2 * extent) if extent > 0 else None
    return {'n_tree_points': int(len(z)), 'slice_points': int(mask.sum()),
            'whole_projection_used': projection, 'points_drawn': int(len(pts)),
            'drawn_extent_m': extent, 'pixels_per_metre': scale}


def align_tree_points(in_xyz, tree_xyz, tol=1e-3):
    """Which input rows the routine called tree, from the tree points it wrote
    in input order (x and y unchanged, z raised by the same offset)."""
    z_off = float(tree_xyz[0, 2]) - float(in_xyz[np.flatnonzero(
        (in_xyz[:, 0] == tree_xyz[0, 0]) & (in_xyz[:, 1] == tree_xyz[0, 1]))[0], 2])
    flags = np.zeros(len(in_xyz), dtype=np.int8)
    j, m = 0, len(tree_xyz)
    for i in range(len(in_xyz)):
        if (j < m and in_xyz[i, 0] == tree_xyz[j, 0] and in_xyz[i, 1] == tree_xyz[j, 1]
                and abs(float(in_xyz[i, 2]) + z_off - float(tree_xyz[j, 2])) < tol):
            flags[i] = 1
            j += 1
    if j != m:
        raise SystemExit(f'only {j} of {m} tree points matched the input in order')
    return flags


def cell(cell_dir, flags_csv, slice_json):
    cd = Path(cell_dir)
    with np.load(cd / 'input.npz', allow_pickle=False) as d:
        in_xyz, si = d['coords'], d['source_index']
    with np.load(cd / 'out' / 'work' / 'output' / 'tree_points_only.npz', allow_pickle=False) as d:
        tree_xyz = d['coords']
    seg = cd / 'out' / 'segmented.npz'
    if seg.exists():
        with np.load(seg, allow_pickle=False) as d:
            flags = (d['semantic_pred_class'] == 0).astype(np.int8)
        source = 'segmented.npz'
    else:
        flags = align_tree_points(in_xyz, tree_xyz)
        source = 'tree_points_only.npz'
    if int(flags.sum()) != len(tree_xyz):
        raise SystemExit('tree calls and tree points disagree')
    with open(flags_csv, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['source_index', 'called_tree'])
        w.writerows(zip(si.tolist(), flags.tolist()))
    rec = slice_figures(tree_xyz)
    rec['tree_calls_from'] = source
    Path(slice_json).write_text(json.dumps(rec, indent=1) + '\n')
    return rec


def example(check_dir, demo_npz, out_json):
    cd = Path(check_dir)
    out = cd / 'work' / 'output'
    with np.load(out / 'tree_points_only.npz', allow_pickle=False) as d:
        tree_xyz = d['coords']
    with np.load(out / 'plot_23_annotated_segmented.npz', allow_pickle=False) as d:
        pred = d['pred_instances'].astype(np.int64)        # plain member only
    with np.load(demo_npz, allow_pickle=False) as d:
        ref = d['instance_labels'].astype(np.int64)
        xyz = d['coords']
    rec = slice_figures(tree_xyz)
    rec['extent_x_m'] = float(np.ptp(xyz[:, 0]))
    rec['extent_y_m'] = float(np.ptp(xyz[:, 1]))
    trees = []
    for t in np.unique(ref[ref > 0]).tolist():
        in_t = ref == t
        ids, n = np.unique(pred[in_t & (pred > 0)], return_counts=True)
        best = int(ids[np.argmax(n)]) if len(ids) else 0
        overlap = int(n.max()) if len(n) else 0
        in_best = pred == best
        owners, m = np.unique(ref[in_best], return_counts=True)
        top = int(owners[np.argmax(m)])
        recovered = best > 0 and 2 * overlap > int(in_t.sum()) and 2 * overlap > int(in_best.sum())
        trees.append({'tree': t, 'points': int(in_t.sum()), 'best_instance': best,
                      'share_in_best': overlap / int(in_t.sum()),
                      'instance_points': int(in_best.sum()), 'instance_top_owner': top,
                      'top_owner_share_of_instance': int(m.max()) / int(in_best.sum()),
                      'recovered': bool(recovered)})
    rec['unrecovered'] = [t for t in trees if not t['recovered']]
    rec['n_recovered'] = sum(t['recovered'] for t in trees)
    Path(out_json).write_text(json.dumps(rec, indent=1) + '\n')
    return rec


def main(argv):
    if len(argv) == 4 and argv[0] == 'cell':
        res = cell(*argv[1:])
    elif len(argv) == 4 and argv[0] == 'example':
        res = example(*argv[1:])
    else:
        raise SystemExit(__doc__)
    print(json.dumps({k: v for k, v in res.items() if k != 'unrecovered'}))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
