# Configuration provenance

Checked on 5 October 2026. The Washington sites (WREF and ABBY) can serve as
a replication of the California sites (SJER, SOAP and TEAK) only if no
setting behind the paper runs was chosen after, or from, Washington scores.
This table records, for every tunable setting, its value in the paper runs,
the data it was chosen on and the commit that fixed it.

## When Washington was first scored

- WREF and ABBY were admitted on 2026-10-01 at 10:02 (`39f3a5f`) by a
  preflight that ran no detector and clipped no plot for scoring (see the
  [Pacific Northwest extension](../results/pacific-northwest-extension-results.md)).
- The frozen population was declared at 17:14 (`966a93c`); the root was
  sealed at 18:36:02.
- The first Washington scores were the CHM-VWF sweep files written at 18:38:42
  (WREF) and 18:39:11 (ABBY). No earlier Washington score exists in the
  working directory.

A setting committed after 2026-10-01 18:37 counts as "after" below. Times are
local (+04:00).

## Settings

| Arm | Setting | Value in the paper runs | Chosen on | Fixed | After? | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| TreeisoNet | Apex voxel | 0.8 × 0.8 × 2.0 m (run manifests) | TreeAIBox's ALS anisotropic setting, adopted after the June SOAP ladder | 2026-06-09, `34703d8` | No | The same value at every site |
| TreeisoNet | Confidence | 0.22 | Pooled F1 on five SOAP plots at the native voxel | 2026-06-08, `cf17f4c` | No | Not recalibrated after the voxel change; the plot IDs are not recorded |
| TreeisoNet | Mask voxel | Checkpoint voxel (0.1 m) | The June crown arm and the FGI-EMIT transfer audit | Value 2026-06-08 (`0718872`); argument split from the apex voxel 2026-10-01 21:32 (`8857d6b`) | Argument only | No TreeisoNet Washington run existed then. When later five-site results favoured the apex voxel for masks, the headline was not switched |
| TreeisoNet | Mask height cutoff, apex snap radius | 2 m, 2 m | The June crown arm; height frame corrected in the FGI-EMIT audit | 2026-06-08 (`0718872`), 2026-09-15 (`a19b52e`) | No | Batching on 2026-10-02 left results identical |
| ForestFormer3D | Scene layout | Whole scene (run manifests) | FGI-EMIT training plots 1001 and 1019, under a rule declared beforehand (prefer whole-scene regardless of scores) | Study 2026-09-15 (`17bc05b`); re-run declared 2026-09-30 (`87797f8`); NEON default 2026-10-01 19:12 (`2e63e48`) | Default only | An adapter defect fix to a pre-declared plan; the first ForestFormer3D Washington pass started at 21:11 |
| ForestFormer3D | Spacing, merge tolerance | 24 m, 2.0 m | The June SOAP cylinder route | 2026-06-09, `16aa463` | No | Inert for the whole-scene layout |
| CHM-VWF | Window slope `a`, window | `a` = 0.10; 0.1h + 3 clamped to 3–5 m; minimum height 2 m | Literature ([approach](treetop-detection-approach.md)); the June D17 grid moved F1 by at most 0.02 | 2026-06-05 (`2c3846a`), 2026-06-07 (`3d1cb11`) | No | |
| CHM-VWF | CHM resolution, smoothing | 0.25 m at ≥ 8 first returns/m², else 0.5 m smoothed with a circular moving mean 3 m across (lasR `focal(size = 3)`, map units) | Literature rules of thumb; two-tier form from the D17 sweep | 2026-06-05 (`2c3846a`, `80e9071`), 2026-06-07 (`3d1cb11`) | No | The paper CSVs follow the rule exactly; the smoothing's cost below native density is measured post hoc in the [baseline smoothing sensitivity](../results/baseline-smoothing-sensitivity-results.md) |
| `multichm` | Resolution, window, layers | Density-derived resolution; CHM-VWF window; layer 0.5 m, 2-D 3 m, 3-D 5 m | lidRplugins 0.4.0 defaults with the CHM-VWF allometry | 2026-06-07, `230731a` | No | |
| `lmfauto` | Height cutoff | 2 m | Package default | 2026-06-07, `230731a` | No | |
| `ptrees` | k, height cutoff | k = (30, 15), 2 m | lidRplugins example and default | 2026-06-07, `230731a` | No | |
| AMS3D | Crown ratios, height cutoff | 0.4, 0.8, 2 m | Literature default (Ferraz 2016 allometry), recorded in the arm's ledger | 2026-06-07, `1c12f82` | No | |
| Li 2012 | dt1, dt2, R, height cutoff | 1.5, 2, 2, 2 m | lidR 4.3.2 defaults | 2026-06-08, `d4930c9` | No | |
| Detectree2 | Plot crop | 35 m half-width (distributed) and 55 m (tower), mosaicked across RGB tiles | The runner's 40 m tiling grid | 2026-10-04 05:21, `ae6ce6d` | **Yes** | A defect fix: the old crop held no tile for distributed plots and truncated crops at tile edges. It was found on SJER and SOAP; the run stopped at TEAK before any Washington Detectree2 run, and the first Washington box was written at 05:25 |
| Detectree2 | Weights, crown cleaning, tiles | `250312_flexi.pth`; IoU 0.7, confidence 0.2; 40 m tiles with a 10 m buffer | Public weights and package defaults | 2026-06-21, `330a3cb` | No | |
| DeepForest | Model, patch, threshold | `weecology/deepforest-tree`; patch 400, overlap 0.05; package score threshold 0.1 | Package defaults | 2026-06-21, `fe4f693` | No | The paper runs loaded the model without a revision; their tie to revision `cc21436` is indirect (the [CanopyRS arm's desk checks](../results/canopyrs-arm-results.md#checks-made-at-the-desk)). From 2026-12-08 `gpu/run_deepforest.py` takes the revision and the SHA-256 of its `model.safetensors` and `config.json` from [model-provenance.json](model-provenance.json), loads that revision and refuses to predict unless the two cached files of the revision hash to those values (it does not check at run time that huggingface_hub loaded those cached files, which its source shows); the sweep refuses box caches without the pin. The stored results were not re-run; a direct check on one tile on 2026-12-08 reproduced its stored boxes exactly (16,913 of 16,913; see the README's reproduction section), evidence for that tile only. The paper's sensitivity, coverage, calibration and fusion numbers read the stored boxes, made before the pin was enforced, through readers that do not check it (`paper_sensitivity.R`, `coverage_gap.R` and `coverage_lib.R`, used by `calibrate_confidence.R` and `fuse_detectors.R`). The manuscript's cost table lists the arm on the GPU and the RGB-LiDAR fusion results on the CPU; the paper runs did not record their device |
| SegmentAnyTree | All | Upstream defaults at `a3561ed` | Not tuned | 2026-06-09 (`43b538d`, `4c099d7`) | Workers only | Parallel workers (2026-10-02) gave identical results |
| SAM2Point | Prompts, voxel, seeds | 40 prompts; voxel 0.02 of the unit cube; CHM-VWF seeds | Compute cap; a two-plot SOAP proof of concept | 2026-06-21, `0d95188` | No | A later voxel pilot changed report text only |
| Scoring | Match tolerance, height gate | Greedy 1:1 within 4 m; apex height within [0.5h, h + 8 m] | D17; NEON stem-mapping uncertainty | 2026-06-05, `2c3846a` | No | A later fix (`0cbbcd5`) only affects references without heights |
| Population | Six-stem plot gate | ≥ 6 gated live stems | June D17 | 2026-06-05 (`2c3846a`); kept 2026-10-01 17:14 | No | Sealed before the first score |
| Population | Stem gate | DBH ≥ 10 cm | The WREF/ABBY preflight (sapling stands without a canopy position) | 2026-10-01 10:02, `39f3a5f` | No | Chosen from Washington reference data, not detector scores, and applied to every site |
| CanopyRS, post hoc, outside the paper's twelve | Tile size, overlap, resolution, score threshold, NMS threshold, edge band | Multi-dataset 1,777 px, 0.75, 0.045 m, 0.5, IoU 0.7, 0.05; SelvaBox-only 1,333 px, 0.75, 0.06 m, 0.4, IoU 0.55, 0.05 | Upstream presets at CanopyRS `86cf19e`, not tuned | Declared 2026-12-07 (`5aa6bd4`); frozen by the smoke tests on 2026-12-08 at `3bee0d8` | Yes, not from scores | Fixed before any CanopyRS output was seen; the SelvaBox-only preset was kept after its smoke test found no box (protocol amendment 8). See the [CanopyRS protocol](canopyrs-arm-protocol.md) |

## Verdict

The replication claim holds for the detector settings behind the master
tables. Every tunable value was fixed before Washington was scored, from
California data, FGI-EMIT, the literature or package defaults. Four changes
came later:

- the ForestFormer3D whole-scene default, a defect fix to a pre-declared plan,
  made before any ForestFormer3D Washington output;
- the TreeisoNet mask-voxel argument, which kept the existing value;
- the Detectree2 crop, a geometric defect fix made before any Washington
  Detectree2 run;
- SegmentAnyTree's worker count, which does not change results.

None of them is tuning, and none could have used that arm's Washington
scores. The CanopyRS rows describe a post hoc arm outside the master tables;
its settings are the upstream presets, fixed in a protocol before any of its
output existed.

## Limits of the claim

- **Censused precision.** The subplot-exclusion rule was narrowed on
  2026-10-01 at 22:39 (`2c8fb35`), two minutes after censused scores that
  included Washington were committed under the broader rule (`815f363`). The
  broader rule is kept as the declared strict sensitivity. The change mostly
  affects SJER (10 against 42 missing targets; WREF 17 against 22, ABBY 10
  against 11). The repository does not show whether the scores prompted it, so
  censused precision is reported with its strict sensitivity alongside.
- **Credited F1 and fusion** select each site's best configuration on that
  site's own pooled F1, a rule fixed in June (`992a014`), and fusion chooses
  its vote threshold in-sample. Their Washington numbers are therefore not
  out-of-sample, although the rule predates Washington. The development
  against replication comparison uses the master tables' fixed
  configurations only.

## Upstream inference behaviour, read from the code on 17 November 2026

A check of the paper's methods text against the code found settings that the
table above and the detector table did not state, or stated loosely. None is
a change to a run: these are the values the paper runs used.

- **SegmentAnyTree** (`segment-any-tree` at `a3561ed`). The IoU threshold of
  0.25 in the checkpoint's configuration (`min_iou_threshold`) belongs to the
  training loss of the score network. At inference the tracker keeps a cluster
  after non-maximum suppression at IoU 0.3 if it holds more than 10 points
  and its score exceeds 0.6 (`get_instances` in
  `torch_points3d/models/panoptic/structure_3heads.py`, called with the
  tracker's `min_cluster_points = 10`). The driver runs a patched copy of
  `run_inference.sh` and replaces `conf/eval.yaml` inside the container; the
  model source is unchanged. On FGI-EMIT the instance labels are exported
  before the upstream background-removal step; on NEON they are read from the
  upstream `final_results`. The two paths were not compared.
- **ForestFormer3D** (`6a75c37`, `oneformer3d/oneformer3d.py`). A point joins
  an instance's mask above a mask score of 0.15 (`sp_score_thr`), and an
  instance needs at least 10 points. Upstream post-processing also drops masks
  with a point within 0.5 m of the edge of their input cylinder, zeroes
  instances that are mostly ground or whose lowest point is more than 5 m
  above the ground, and merges overlapping instances. Query points are drawn
  by farthest-point sampling (`torch_cluster.fps`) with its default random
  start, and the runs set no seed, so a re-run is not expected to repeat bit
  for bit. No repeat run of ForestFormer3D was made; ForestMamba, a fork of
  the same code, moved by up to 0.007 pooled F1 between two runs.
- **TreeisoNet** (`gpu/run_treeisonet.py`). Peaks above the confidence
  threshold are merged by TreeAIBox's `postPeakExtraction`; each keeps its
  horizontal position and takes as height the highest point within 2 m
  horizontally. The checkpoint voxel of the offset network is
  0.1 × 0.1 × 0.2 m. The confidence of 0.22 was chosen by hand; no selection
  script or output exists.
- **RGB detectors.** A detection's height is the value of a 0.5 m
  highest-return raster of the plot's native normalised clip at the box centre
  or polygon centroid, and 2 m where that raster is empty.
- **`ptrees` and AMS3D.** `ptrees` uses the package example's neighbourhood
  sizes k = (30, 15); AMS3D's crown diameter- and length-to-height ratios of
  0.4 and 0.8 are literature values recorded in the arm's ledger, and it
  segments only above 2 m.
- **Height bands.** The height bands of the master tables are right-closed:
  up to 8 m, above 8 and up to 15 m, above 15 m.

## Post hoc controls outside the paper runs

Settings of runs made after the paper's tables were fixed. They are not
behind any table of the paper and do not bear on the replication claim above;
they are recorded here so that each has a commit that fixed it before it was
scored.

| Control | Setting | Value | Chosen on | Fixed | Notes |
| --- | --- | --- | --- | --- | --- |
| Fixed-window control of CHM-VWF | Window | One constant diameter: 2.5 m (primary), 3 m and 5 m (brackets); canopy model, smoothing rule and height cutoff as CHM-VWF | A methods survey made for the benchmark on 16 November 2026, whose notes are not part of the repository (2.5 m); the clamp limits of the variable window (3 m, 5 m) | 2026-12-07 11:17, `7e9d951` | Declared in the [protocol](fixed-window-control-protocol.md) before the control was run on any plot; the five-site results of the paper's arms were known |
| lidaRtRee arm | Package, call, canopy model, seeds | lidaRtRee 4.0.9 with imager 1.0.8; `tree_detection(<raster>, hmin = 2)` with every other argument at the package's default (closing disk 5 cells wide, Gaussian filter of 0.3 m, dominance radius at least 0.05 h); the baseline's pit-filled lasR raster; `seed_for(site, plot, rung)`. Three single-change configurations: `hmin` = 5, the baseline's smoothing rule applied first, a 0.5 m raster at every density | The package's defaults; the 2 m cutoff of every classical arm above | 2026-12-07 14:55, `d84575b` | Declared in the [protocol](lidartree-arm-protocol.md) before the arm was scored; the score-blind smoke tests that came first are listed there; the five-site results of the paper's arms were known |
| TREETOPS trial | Package, calls, canopy model, cost step | TREETOPS 0.1.0 at commit `bb2a186`; `get_TREETOPS(<raster>, min_H = 2, level_increment = 0.2)`, then `finalize_TREETOPS()` with `distance` 5 m (primary), 2.5 m and 1.5 m and `min_H` 2 m (primary) and 5 m; the baseline's pit-filled lasR raster; a run only if the timed estimate is at most 36 hours; by Amendment 1, the five thinned levels only, each call in its own process under 60 minutes and 8 GiB of address space | The package README's one example (distance 5 m, increment 0.2 m, cutoff 5 m); the 2 m cutoff of every classical arm above; the baseline's window range (1.5 m and 2.5 m); for the amendment, the memory of a native-density call in the cost step | 2026-12-07 21:24, `d7e8c2c`; Amendment 1 2026-12-08 08:21, `1e0f84a`; Amendment 2 2026-12-08 08:58, `1642957`; Amendment 3 2026-12-08 13:17, `fd27c90` | Declared in the [protocol](treetops-trial-protocol.md) before the package was installed or run; amended after the cost step (Amendment 1) and during the run (Amendments 2 and 3, a repaired final filter as a sensitivity and the run's stop and resume), each before any score was read; the five-site results of the paper's arms and of the lidaRtRee arm were known |

## The MA-TreeSeg pilot, outside the paper's arms

Added on 8 December 2026. The [MA-TreeSeg
pilot](../results/ma-treeseg-pilot-results.md) ran the released routine on two
plots, SOAP_031 and WREF_002, and ended in a no-go; it is not one of the
paper's arms and changes none of its tables. Its settings and rules were
fixed before any of its scores existed, and in this order (times +04:00):

- **The protocol and its bars**, written before the release could be read:
  2026-12-07 22:12 (`de00ad6`) and 22:30 (`892296a`). The bars come from the
  reference counts and the stored SegmentAnyTree and ForestFormer3D results,
  which use WREF as they use SOAP.
- **Amendment 1**, drafted with its three points open at 2026-12-08 09:44
  (`c315086`), after the release was read and before anything was installed.
  The decisions were committed with the final text at 10:12 (`d3d7166`); by
  the author's account they were given before the runtime was built, and no
  record shows when. The commit came after the
  checkpoint fetch (09:53 to 09:54), the image build (09:58), two checks
  without a GPU (10:02 and 10:09) and a dry run on stand-in outputs (10:05),
  and before any GPU check or cell, when no outcome of the routine could be
  known. The secondary input convention first appears in that committed text.
  Every setting of the routine is its shipped value (finding 4 of the results
  page), none tuned; the input convention (heights above ground for the four
  primary cells that decide) was chosen from the terrain of the clips and the
  release's example, not from any score.
- **The GPU runs**: 2026-12-08 11:50 to 11:54, one container per cell, none
  repeated.
- **The scoring code**, committed at 11:59 (`a865d47`) and run once at
  11:59:36. It was changed after the runs, when the cells' outcomes, base
  points and instance counts were known but before any matched-stem or
  trunk-candidate count had been computed: the criteria gained a third state,
  "not assessable", for a cell that did not run, as the protocol's author
  asked on receiving those outcomes, and the scoring gained checks of the run
  records against the pinned files. The go still needs all four criteria met;
  no bar, tolerance or setting changed.
- **The scoring after review**: an independent review found the peak GPU
  memory given in gibibytes under a gigabyte label, a check that could not
  fail and missing declared items. The scoring was fixed (`7ed8e1a`) and run
  again, once, at 12:30:46; the first scoring is kept as superseded. Only the
  memory column changed among the first scoring's columns; the decision, every
  count and every label file are identical.
