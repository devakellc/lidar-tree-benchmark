#!/usr/bin/env python3
"""Where the routine's slice falls on the release's example plot, with the
example's reference tree labels standing in for the network's predictions.

The routine cuts its slice at 10% of the predicted tree points' z range above
their minimum, half as thick as the larger of 2% of that range and 0.25 m
(point_cloud_segmentation.py line 573; detect_base_points_from_cross_sections.py
lines 144 to 160). For every labelled tree this reports the ground beneath it
(the lowest non-tree point in the 1 m cell under the mean x and y of its points
within 0.5 m of its lowest point), how high the slice's centre lies above that
ground, and whether the tree has points in the slice. Plain arrays only,
loaded with allow_pickle=False.

    python3 -I demo_slice_check.py <plot_23_annotated.npz> [<report.json>]
"""
import json
import sys

import numpy as np


def slice_check(coords, labels, instances, share=0.1):
    tree = labels > 0.5
    t, ti = coords[tree], instances[tree]
    z_min, z_max = float(t[:, 2].min()), float(t[:, 2].max())
    rng = z_max - z_min
    height = z_min + share * rng
    half = max(0.02 * rng, 0.25)
    in_slab = (t[:, 2] >= height - half) & (t[:, 2] <= height + half)
    hit = set(np.unique(ti[in_slab & (ti > 0)]).tolist())
    nt = coords[~tree]
    cell = np.floor(nt[:, :2]).astype(np.int64)
    key = cell[:, 0] * 1000003 + cell[:, 1]
    order = np.lexsort((nt[:, 2], key))
    k = key[order]
    first = np.r_[True, k[1:] != k[:-1]]
    ground = dict(zip(k[first].tolist(), nt[order[first], 2].tolist()))
    trees = []
    for i in np.unique(ti[ti > 0]).tolist():
        p = t[ti == i]
        base = p[p[:, 2] <= p[:, 2].min() + 0.5][:, :2].mean(0)
        g = ground.get(int(np.floor(base[0])) * 1000003 + int(np.floor(base[1])))
        trees.append({'tree': int(i), 'lowest_z': float(p[:, 2].min()),
                      'ground_z': g, 'slice_above_ground': None if g is None else height - g,
                      'in_slice': int(i) in hit})
    return {'tree_z_min': z_min, 'tree_z_max': z_max, 'slice_centre': height,
            'slice_half_thickness': half, 'n_trees': len(trees),
            'n_trees_in_slice': sum(x['in_slice'] for x in trees), 'trees': trees}


def main(argv):
    if not 1 <= len(argv) <= 2:
        raise SystemExit(__doc__)
    with np.load(argv[0], allow_pickle=False) as d:
        rep = slice_check(d['coords'].astype(np.float64), d['labels'], d['instance_labels'])
    if len(argv) == 2:
        with open(argv[1], 'w', encoding='utf-8') as f:
            json.dump(rep, f, indent=1)
    print(json.dumps({k: v for k, v in rep.items() if k != 'trees'}, indent=1))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
