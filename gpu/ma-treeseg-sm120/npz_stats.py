#!/usr/bin/env python3
"""Describe a release .npz cloud: extents, feat, ground surface, density.

Loads plain-dtype members only, with allow_pickle=False.

    python3 -I npz_stats.py <out.json> <file.npz> [<file.npz> ...]
"""
import json
import sys

import numpy as np


def ground_cells(xyz, cell=2.0):
    """Lowest z per cell of the given points: (cell x, cell y, min z)."""
    ij = np.floor(xyz[:, :2] / cell).astype(np.int64)
    key = ij[:, 0] * 100003 + ij[:, 1]
    order = np.lexsort((xyz[:, 2], key))
    k = key[order]
    first = np.r_[True, k[1:] != k[:-1]]
    sel = order[first]
    return xyz[sel]


def describe(path):
    out = {}
    with np.load(path, allow_pickle=False) as d:
        names = list(d.keys())
        xyz = d['coords'].astype(np.float64)
        feat = d['feat'][:, 0] if 'feat' in names else None
        labels = d['labels'] if 'labels' in names else None
        inst = d['instance_labels'] if 'instance_labels' in names else None
        cls = d['classification'] if 'classification' in names else None
        center = d['center'].tolist() if 'center' in names else None
    out['n'] = int(len(xyz))
    out['center'] = center
    out['min'] = xyz.min(0).round(3).tolist()
    out['max'] = xyz.max(0).round(3).tolist()
    if feat is not None:
        q = np.quantile(feat, [0, 0.01, 0.25, 0.5, 0.75, 0.99, 1])
        out['feat'] = {'quantiles_0_1_25_50_75_99_100': q.round(4).tolist(),
                       'n_unique': int(np.unique(feat).size),
                       'share_zero': float((feat == 0).mean()),
                       'corr_with_z': float(np.corrcoef(feat, xyz[:, 2])[0, 1])
                       if feat.std() > 0 else None}
        if feat.std() > 0:
            u = np.unique(feat)
            out['feat']['smallest_step'] = float(np.diff(u).min())
            out['feat']['first_values'] = u[:6].round(6).tolist()
    if labels is not None:
        out['share_label_tree'] = float((labels > 0.5).mean())
    if inst is not None:
        out['n_instances'] = int(np.unique(inst[inst > 0]).size)
    if cls is not None:
        u, c = np.unique(cls, return_counts=True)
        out['classification'] = {int(a): int(b) for a, b in zip(u, c)}
        out['classification_z_median'] = {int(a): float(np.median(xyz[cls == a, 2]).round(2))
                                          for a in u}
    # Ground surface from non-tree points (labels <= 0.5), else all points.
    base = xyz[labels <= 0.5] if labels is not None and (labels <= 0.5).any() else xyz
    g = ground_cells(base, 2.0)
    A = np.c_[g[:, 0], g[:, 1], np.ones(len(g))]
    coef, *_ = np.linalg.lstsq(A, g[:, 2], rcond=None)
    resid = g[:, 2] - A @ coef
    out['ground_2m_cells'] = {
        'n_cells': int(len(g)),
        'min_z_quantiles_5_50_95': np.quantile(g[:, 2], [0.05, 0.5, 0.95]).round(2).tolist(),
        'plane_slope_deg': float(np.degrees(np.arctan(np.hypot(coef[0], coef[1]))).round(2)),
        'plane_resid_sd': float(resid.std().round(2)),
    }
    occ1 = np.unique(np.floor(xyz[:, :2]).astype(np.int64), axis=0)
    out['occupied_1m_cells'] = int(len(occ1))
    out['points_per_occupied_m2'] = float(round(len(xyz) / len(occ1), 1))
    return out


def main(out, paths):
    rep = {p.rsplit('/', 1)[-1]: describe(p) for p in paths}
    with open(out, 'w', encoding='utf-8') as f:
        json.dump(rep, f, indent=1)
    print(json.dumps(rep, indent=1))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
