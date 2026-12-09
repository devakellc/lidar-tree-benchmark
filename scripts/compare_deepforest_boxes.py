#!/usr/bin/env python
"""Compare a DeepForest box file predicted again with the paper's stored one.

    python scripts/compare_deepforest_boxes.py <new.csv> <stored.csv> [report.json]

The rule, declared before any comparison was run and applied whatever the
device: boxes (x, y, score, w_m, h_m, as gpu/run_deepforest.py writes them)
are matched one to one, a pair needing centres within 0.10 m, widths and
heights each within 0.10 m and scores within 0.01. Pairs are taken greedily
in order of centre distance, then score difference. A box on either side
without a partner is allowed only if its score is below 0.12, within 0.02 of
DeepForest's score cut-off of 0.1, where boxes at the cut or at suppression
ties can appear or vanish with the same weights. Agreement means every box
scoring at least 0.12 on either side is matched.

Prints and optionally writes a report: the counts on each side, the matched
count, the unmatched counts below and at or above 0.12 on each side, and the
largest deviations among matched pairs. Exits 0 on agreement and 1 on
disagreement. A disagreement does not by itself show a different model
revision (the device, library versions and the order of arithmetic can move
boxes), and agreement on one tile is evidence for that tile only. Standard
library only; reads the two files and writes only the report.
"""
import csv
import json
import math
import sys

CENTRE_TOL_M = 0.10
SIZE_TOL_M = 0.10
SCORE_TOL = 0.01
UNMATCHED_SCORE_BELOW = 0.12
EPS = 1e-9          # absorbs decimal representation of the stored values
FIELDS = ("x", "y", "score", "w_m", "h_m")


def read_boxes(path):
    with open(path, newline="") as f:
        rows = list(csv.DictReader(f))
    if rows and any(k not in rows[0] for k in FIELDS):
        raise ValueError("%s lacks one of the columns %s" % (path, ", ".join(FIELDS)))
    return [{k: float(r[k]) for k in FIELDS} for r in rows]


def _pairs(a, b):
    """Candidate pairs within every tolerance: (distance, score diff, i, j)."""
    cell = CENTRE_TOL_M
    grid = {}
    for j, q in enumerate(b):
        grid.setdefault((math.floor(q["x"] / cell), math.floor(q["y"] / cell)), []).append(j)
    out = []
    for i, p in enumerate(a):
        cx, cy = math.floor(p["x"] / cell), math.floor(p["y"] / cell)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for j in grid.get((cx + dx, cy + dy), ()):
                    q = b[j]
                    d = math.hypot(p["x"] - q["x"], p["y"] - q["y"])
                    ds = abs(p["score"] - q["score"])
                    if (d <= CENTRE_TOL_M + EPS and abs(p["w_m"] - q["w_m"]) <= SIZE_TOL_M + EPS
                            and abs(p["h_m"] - q["h_m"]) <= SIZE_TOL_M + EPS
                            and ds <= SCORE_TOL + EPS):
                        out.append((d, ds, i, j))
    return sorted(out)


def compare(new, stored):
    """The report of the declared rule for two lists of boxes."""
    used_a, used_b, matched = set(), set(), []
    for d, ds, i, j in _pairs(new, stored):
        if i in used_a or j in used_b:
            continue
        used_a.add(i); used_b.add(j); matched.append((i, j, d, ds))

    def unmatched(boxes, used):
        scores = [p["score"] for k, p in enumerate(boxes) if k not in used]
        return {"below_0.12": sum(s < UNMATCHED_SCORE_BELOW for s in scores),
                "at_or_above_0.12": sum(s >= UNMATCHED_SCORE_BELOW for s in scores)}

    um_new, um_stored = unmatched(new, used_a), unmatched(stored, used_b)
    dev = {"centre_m": 0.0, "width_m": 0.0, "height_m": 0.0, "score": 0.0}
    for i, j, d, ds in matched:
        dev["centre_m"] = max(dev["centre_m"], d)
        dev["width_m"] = max(dev["width_m"], abs(new[i]["w_m"] - stored[j]["w_m"]))
        dev["height_m"] = max(dev["height_m"], abs(new[i]["h_m"] - stored[j]["h_m"]))
        dev["score"] = max(dev["score"], ds)
    return {"rule": {"centre_tol_m": CENTRE_TOL_M, "size_tol_m": SIZE_TOL_M,
                     "score_tol": SCORE_TOL, "unmatched_allowed_below": UNMATCHED_SCORE_BELOW},
            "n_new": len(new), "n_stored": len(stored), "matched": len(matched),
            "unmatched_new": um_new, "unmatched_stored": um_stored,
            "largest_deviation": {k: round(v, 6) for k, v in dev.items()},
            "agreement": um_new["at_or_above_0.12"] == 0 and um_stored["at_or_above_0.12"] == 0}


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) not in (2, 3):
        print(__doc__, file=sys.stderr)
        return 2
    report = compare(read_boxes(argv[0]), read_boxes(argv[1]))
    report["files"] = {"new": argv[0], "stored": argv[1]}
    text = json.dumps(report, indent=2)
    print(text)
    if len(argv) == 3:
        with open(argv[2], "w") as f:
            f.write(text + "\n")
    return 0 if report["agreement"] else 1


if __name__ == "__main__":
    sys.exit(main())
