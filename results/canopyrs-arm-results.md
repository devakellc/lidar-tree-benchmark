# CanopyRS imagery arm: results

> **Status: run and scored on 8 December 2026** under a
> [protocol](../docs/canopyrs-arm-protocol.md) fixed before any CanopyRS
> output was seen, then revised after two rounds of independent review the
> same day: no computed value changed; ten figures were corrected in their
> last digit, a median, a count and two distances were restated, claims were
> narrowed, and disclosures and guards were added. The arm is post hoc and
> outside the paper's twelve; it changes no table of the paper. Pins and
> hashes are in [canopyrs-arm-sources.json](../docs/canopyrs-arm-sources.json).

CanopyRS (Apache-2.0) is the crown detection pipeline published with the
SelvaBox dataset of tropical crowns, with weights on the Hugging Face Hub
(the model hosting service at `huggingface.co`, "the Hub"). The arm ran two
of its box detectors on the NEON camera mosaic of the benchmark's plots,
beside the DeepForest and Detectree2 arms: the multi-dataset detector
`dino-swin-l-384-multi-NQOS` (a DINO detector with a Swin-L backbone, the
large Swin Transformer) and the SelvaBox-only detector
`dino-resnet50-single-6p0cm-S` (DINO with a ResNet-50 backbone). Both ran
with their upstream presets unchanged. Each box's centre became a tree top
with its apex height read from the plot's native canopy model, and the tops
were scored against the 2,525 field-mapped stems of the 106 plots, as the
DeepForest arm's boxes are.

F1 is the harmonic mean of recall (the share of reference stems matched) and
precision (the share of core detections matched), at the 4 m matching radius
on the nominal plot core. Intervals are 95% percentile intervals of the
benchmark's paired plot bootstrap: 1,000 resamples of plots within each
site, shared by every arm. They cover plot sampling only, not the variation
between training seeds or hardware. A lead is one arm's score minus
another's. The results and diagnostics figures taken from the run's analysis
files and detector outputs (scores, intervals, contrasts, nulls, the group,
site, seam, box, cap, near-duplicate and repeat tables, box counts and
scores, raw-score shares, edge-band counts and per-crop times) are rounded
once, from full precision, by `scripts/canopyrs_report_tables.R`. The desk
figures, the distances to training areas, the wall times, the GPU memory,
the per-tile times and the 5.008 m clearance are not.

## Summary

- **Multi-dataset detector: no measurable difference from DeepForest.** F1
  0.464 [0.437, 0.488] against DeepForest's 0.454 [0.428, 0.478]. The primary
  contrast is +0.009 [−0.003, +0.022]: it rules out a deficit of more than
  0.003 F1 but not a lead of up to 0.022. No equivalence margin was declared,
  so the result is not a demonstration of equivalence. Corrected for chance
  agreement its F1 is 0.186 [0.161, 0.210] against 0.188 [0.163, 0.212], a
  corrected lead of −0.002 [−0.017, +0.013]. As a secondary result without a
  reading, it leads Detectree2 by +0.102 [+0.073, +0.134] F1.
- **SelvaBox-only detector: almost no detections at its published
  threshold.** It kept 154 detections in the 106 plot cores (0.06 per
  reference stem), and 56 plot cores hold none. F1 is 0.047 [0.031, 0.065],
  lower than DeepForest's by −0.407 [−0.435, −0.377], and 0.016
  [0.004, 0.029] corrected for chance. Why is not established: its score
  threshold was chosen on SelvaBox validation data, it was trained on finer
  drone imagery of tropical forest, and sensor, forest type, resolution and
  score calibration were not separated here.
- **Run.** Both detectors completed all 106 plots on the first attempt; the
  ten plots run twice gave identical boxes; no tile was skipped. Without the
  five plots whose crops fall short of the full square, both primary readings
  stay the same.
- **Training exposure.** The multi-dataset detector was trained on NEON
  imagery of SJER and TEAK from 2018 and 2019. Its F1 lead over DeepForest at
  those two sites, +0.033 [+0.005, +0.065], comes from SJER alone
  (+0.150 [+0.077, +0.246]); at TEAK it is −0.014 [−0.042, +0.009]. SJER is
  6 plots and 57 stems, where DeepForest places 205 core detections, and a
  percentile interval over six plots is not evidence. The difference between
  the seen and the other three sites' leads, +0.030 [−0.002, +0.063],
  includes zero, and the grouping cannot separate training exposure from
  stand structure.

## What was run

| When (2026, UTC) | What | Record |
| --- | --- | --- |
| 7 December | Protocol declared (commit `5aa6bd4`) and revised after two reviews, before any run | [Protocol](../docs/canopyrs-arm-protocol.md) |
| 8 December, until 04:18 | First phase, without a GPU: checks, 106 crops and a smoke-test square, weights downloaded, verified and re-saved, container built, import test; amendments 1 to 7 | [First phase](#first-phase-of-the-run-8-december-2026), [amendments](../docs/canopyrs-arm-protocol.md#amendments-before-the-run) |
| 8 December, 04:22:49 | Smoke tests of both detectors on a SOAP square away from every plot, at commit `3bee0d8`; the first detector run, which froze the protocol | `run/b1_logs/b1_events.log` |
| 8 December, after the smoke tests | Amendment 8: the smoke-test observations and the real tile layout, recorded before the full run; no setting or rule changed | [Amendment 8](../docs/canopyrs-arm-protocol.md#amendment-of-8-december-2026-after-the-smoke-tests) |
| 8 December, 04:32 to 07:30 | Pass 1, all 106 plots: multi-dataset detector 04:32 to 06:48, SelvaBox-only 06:48 to 07:30 | `run/detect/<detector>/attempts.csv` |
| 8 December, 07:31 to 07:48 | Pass 2, the ten repeat plots, unscored | Same files |
| 8 December, 07:50:57 and 07:51:06 | Check 1, then the inventory for checks 3 and 8; both before commit `3b6ca95` (07:51:13), which added the step for checks 7 and 10 | `run/checks/check1_upstream.txt`, `check3_8_inventory.log` |
| 8 December, 07:51:13 to 07:51:38 | Scoring of both detectors, at `3b6ca95` | `run/b2_logs/detect_*.log` |
| 8 December, 07:51:49 | Checks 7 and 10, with the CanopyRS results' stamps; the step had also run before the commit and before scoring, and that record was overwritten | `run/checks/check7_10_stored.json` |
| 8 December, 07:51:53 to 07:52:29 | Diagnostics and the first comparison run | `run/b2_logs/superseded/compare_first_run.log`, `run/superseded/analysis_before_review/diagnostics.log` |
| 8 December, 07:53:49 | Comparison re-run whole after secondary items 4 and 5 were completed in the script (commit `cf4eeee`, 07:53:17) | `run/superseded/analysis_before_review/` |
| 8 December, 07:54:49 | Check 2 re-run after scoring | `run/checks/check2_code_after_scoring.json` |
| 8 December, 08:30:50 to 08:31:25 | Diagnostics and comparison re-run whole after the first review's code changes: guards on the runner's outputs, readings on primary contrasts only, the tile-seam table (at `cb4e7fb`) | `run/analysis/`, `run/b2_logs/` |
| 8 December, after the second review | Check 2 on the final tree, after the report script was added to the arm's own files (`b4842d7`) | `run/checks/check2_code.json` |

Paths are under the arm's job directory, `work/canopyrs_arm` (not part of the
repository). Every attempt succeeded the first time: 106 of 106 plots per
detector in pass 1 and 10 of 10 in pass 2; none failed and none was retried.
Each re-run of the comparison left every declared number unchanged: the first
added the group tables, the second removed the readings from the secondary
contrasts and added the guards and the tile-seam table.

**Timing of the first phase.** Check 2, check 5 and the null reproduction
ran at 03:47 and 03:48 UTC and the crops at 03:52 UTC, minutes before the
arm's R files were first committed at 03:53 UTC (`94f7f33`, `a0671c5`). For
the steps that ran then (code, tiles and null), the checks script changed
afterwards only by file names added to check 2's list of the arm's own
files; the stored and layout steps were added later and the listing step
was rewritten. Check 2 was run again after scoring and on the final tree.
The static scans of the published checkpoints at 03:55 UTC already contain
the hardened layout report; the hardened scanner was committed at 03:57 UTC
(`99afe55`), and the extraction at 04:08 UTC applied the layout check again.
The weights were extracted and re-saved at 04:08 UTC, two minutes before the
extraction script and amendment 1 were committed (`8606c7e`, `5b31e9e`). No
detector output existed at any of these times.

**The image.** The runs used the tag `canopyrs-sm120:2026-12-08`, which
three builds carried in turn (`65f6faff` at 04:03 UTC, `1d230912` at 04:08
UTC and `245c90e8` at 04:22 UTC; `build/build2.log` to `build4.log`); the
image ID was not recorded per run. It is inferred
to be `sha256:245c90e8e69fbf59ced47d2a78afc1a0995eca42491678a9e5afd184959908e6`:
that image was created at 04:22:03 UTC, before the first container of the
runs at 04:22:36 UTC (the GPU import test); the SHA-256 of the five arm
scripts inside the tagged image, taken at 04:22 UTC, equal the committed
files, the runner of amendment 7 included (`build/image_arm_scripts.sha256`);
and the inspect record of the tag, written after the runs
(`build/image_inspect.json`, 07:54 UTC), names that ID. The tag was not
rebuilt in between.

## Checks before any result was read

| Check (protocol numbering) | Outcome | Record |
| --- | --- | --- |
| 1. Upstream code in the image | CanopyRS `86cf19e`, detrex `32774bb`, detectron2 `70f4543` and geodataset `423b649`, each with an empty `git status` (geodataset from a clone, amendment 4) | `run/checks/check1_upstream.txt` |
| 2. Benchmark code on disk | All 251 files of `scripts/` at `53e4d92` unchanged; run in the first phase, after scoring and on the final tree, with only the arm's own files changed in between | `run/checks/check2_code.json` |
| 3. Weights | Published files match their size and SHA-256; their `model` weights re-saved and verified tensor by tensor; the re-saved files pass the scan and PyTorch's restricted load (amendment 1) | `weights_resaved/*/extract_report.json`, `load_check.json` |
| 4. Configuration copies | One line changed in each of the four files | `run/configs/*.diff` |
| 5. Imagery | All 79 mosaic tiles match the two imagery arms' manifests by path, size and modification time | `run/checks/check5_tiles.csv` |
| 6. Crops | All 106 pass; tile layout recomputed with amendment 8, each scoring window covered by at least two tiles of imagery along each axis, smallest clearance 5.008 m | `run/crops/crop_manifest.csv`, `run/checks/tile_layout.csv` |
| 7. Stored imagery results | Read unchanged, stamps name the sealed root and population `adopted`; sums as declared (DeepForest 2,525, 1,376, 3,241, 1,263; Detectree2 2,525, 781, 1,578, 687) | `run/checks/check7_10_stored.json` |
| 8. DeepForest weights | Revision `cc21436` still lists the recorded `model.safetensors`; the Hub's `main` still points to it | `run/checks/check3_8_inventory.log` |
| 9. Reference counts | Identical across the four arms in every plot and equal to the sealed root's `adopted` counts | `run/analysis/check9_reference_counts.json` |
| 10. Sealed root | Clip manifest SHA-256 `4567a247…`, recorded in every stamp, the CanopyRS results' included | `run/checks/check7_10_stored.json` |
| 11. Paper runs untouched | Listing of `work/paper_runs` (the root and the 16,803 entries under it) identical before the run, after the first phase and after scoring | `run/checks/paper_runs_listing_*.tsv` |
| Null reproduction (secondary 6, first step) | DeepForest's and Detectree2's chance nulls recomputed on all 106 plots equal the paper's in every plot and in the sums | `run/checks/null_reproduction_sums.csv` |
| Runner outputs (added after the review) | Every plot has a successful pass-1 attempt; the detector-box files name exactly the 9,272 tiles written per detector; aggregator, detector and cached scores are equal for all 103,039 and 4,760 final boxes | `run/analysis/diagnostics_guards.json` |

Check 1 (a command in the image) and the inventory for checks 3 and 8
(`scripts/inventory_canopyrs_sources.py`) ran after the detector runs and
before scoring. Checks 7 and 10 (`scripts/canopyrs_checks.R STEP=stored`)
ran before scoring and again after it; only the later record is kept. Check
2 was repeated after scoring and on the final tree. Every check passed.

The paper-runs listings were made with
`find paper_runs -printf '%P\t%y\t%s\t%T@\n' | LC_ALL=C sort` from the job
directory; the first line is the root itself. Since the review,
`scripts/canopyrs_checks.R STEP=listing` runs the same command, and its
output was byte-identical to the stored listing taken before the run.

## Results

All tables are on the common support of the four imagery arms: 106 plots,
2,525 reference stems. The primary reading needs at least 101 plots.

### Pooled scores

From `run/analysis/scores.csv`. Core detections are the detections inside the
nominal plot cores.

| Arm | Core detections (per stem) | True positives | Recall | Precision | F1 |
| --- | --- | --- | --- | --- | --- |
| CanopyRS multi-dataset | 3,142 (1.24) | 1,383 | 0.548 [0.507, 0.588] | 0.402 [0.369, 0.437] | 0.464 [0.437, 0.488] |
| DeepForest | 3,241 (1.28) | 1,376 | 0.545 [0.505, 0.585] | 0.390 [0.358, 0.423] | 0.454 [0.428, 0.478] |
| Detectree2 | 1,578 (0.62) | 781 | 0.309 [0.276, 0.345] | 0.435 [0.398, 0.474] | 0.362 [0.334, 0.390] |
| CanopyRS SelvaBox-only | 154 (0.06) | 64 | 0.025 [0.016, 0.035] | 0.364 [0.258, 0.452] | 0.047 [0.031, 0.065] |

### Chance agreement

The paper's shifted-copy null: each scoring window's detections shifted
together by 200 random offsets of at least 8 m, the same offsets for every
arm; corrected F1 = (F1 − null F1) / (1 − null F1). From
`run/analysis/corrected_f1.csv` and `corrected_leads.csv`.

| Arm | Null F1 | Corrected F1 | Corrected lead over DeepForest |
| --- | --- | --- | --- |
| CanopyRS multi-dataset | 0.341 | 0.186 [0.161, 0.210] | −0.002 [−0.017, +0.013] |
| DeepForest | 0.328 | 0.188 [0.163, 0.212] | — |
| Detectree2 | 0.257 | 0.141 [0.118, 0.165] | not declared |
| CanopyRS SelvaBox-only | 0.031 | 0.016 [0.004, 0.029] | −0.171 [−0.198, −0.145] |

### Primary comparison

Each CanopyRS detector's F1 minus DeepForest's, five sites, read on its own
by whether the interval excludes zero (`run/analysis/contrasts.csv`).

| Contrast | F1 lead | Reading |
| --- | --- | --- |
| Multi-dataset minus DeepForest | +0.009 [−0.003, +0.022] | No measurable difference |
| SelvaBox-only minus DeepForest | −0.407 [−0.435, −0.377] | Lower |

### Secondary comparisons

Reported with intervals and no reading beyond the numbers.

**1 and 2. Against Detectree2, and recall and precision against DeepForest**
(`run/analysis/contrasts.csv`):

| Contrast | Multi-dataset | SelvaBox-only |
| --- | --- | --- |
| F1 minus Detectree2 | +0.102 [+0.073, +0.134] | −0.314 [−0.341, −0.288] |
| Recall minus DeepForest | +0.003 [−0.015, +0.020] | −0.520 [−0.557, −0.483] |
| Precision minus DeepForest | +0.012 [−0.002, +0.028] | −0.026 [−0.132, +0.062] |

**3. Recall by crown class** (`run/analysis/recall_by_class.csv` and
`recall_by_class_contrasts.csv`). Overstory is dominant and codominant,
understory intermediate and suppressed; 61 stems have no crown class.

| Class (stems) | CanopyRS multi-dataset | DeepForest | Detectree2 | CanopyRS SelvaBox-only |
| --- | --- | --- | --- | --- |
| Dominant (347) | 0.761 [0.712, 0.813] | 0.706 [0.638, 0.782] | 0.501 [0.414, 0.584] | 0.052 [0.026, 0.082] |
| Codominant (1,525) | 0.612 [0.559, 0.661] | 0.612 [0.567, 0.658] | 0.334 [0.293, 0.376] | 0.025 [0.014, 0.038] |
| Intermediate (552) | 0.261 [0.192, 0.335] | 0.274 [0.215, 0.338] | 0.130 [0.094, 0.171] | 0.007 [0.002, 0.015] |
| Suppressed (40) | 0.100 [0.022, 0.222] | 0.100 [0.022, 0.222] | 0.025 [0.000, 0.107] | 0.000 [0.000, 0.000] |
| Overstory (1,872) | 0.640 [0.598, 0.678] | 0.630 [0.594, 0.667] | 0.365 [0.325, 0.403] | 0.030 [0.019, 0.042] |
| Understory (592) | 0.250 [0.187, 0.321] | 0.262 [0.206, 0.323] | 0.123 [0.089, 0.162] | 0.007 [0.001, 0.014] |

Recall leads over DeepForest: multi-dataset +0.010 [−0.011, +0.030]
(overstory) and −0.012 [−0.049, +0.027] (understory), both intervals
including zero; SelvaBox-only −0.600 [−0.636, −0.564] and −0.255
[−0.315, −0.200].

**4 and 5. Regions, and sites the multi-dataset detector has seen in
training.** F1 per group from `run/analysis/group_scores.csv`, leads over
DeepForest from `group_leads.csv`, and the difference of two groups' leads
from `region_leads.csv` and `training_site_leads.csv`. California is SJER,
SOAP and TEAK, Washington WREF and ABBY; "seen" is SJER and TEAK, "not seen"
SOAP, WREF and ABBY.

| Group (plots, stems) | DeepForest F1 | Detectree2 F1 | Multi-dataset F1 | Its lead | SelvaBox-only F1 | Its lead |
| --- | --- | --- | --- | --- | --- | --- |
| California (43, 662) | 0.423 [0.377, 0.467] | 0.350 [0.315, 0.390] | 0.442 [0.394, 0.488] | +0.019 [−0.001, +0.042] | 0.066 [0.032, 0.101] | −0.357 [−0.396, −0.316] |
| Washington (63, 1,863) | 0.466 [0.436, 0.493] | 0.366 [0.331, 0.402] | 0.471 [0.441, 0.500] | +0.005 [−0.009, +0.019] | 0.040 [0.021, 0.061] | −0.426 [−0.459, −0.390] |
| Seen in training (25, 431) | 0.408 [0.339, 0.473] | 0.318 [0.269, 0.369] | 0.441 [0.369, 0.516] | +0.033 [+0.005, +0.065] | 0.088 [0.039, 0.141] | −0.320 [−0.377, −0.257] |
| Not seen (81, 2,094) | 0.464 [0.437, 0.489] | 0.371 [0.341, 0.402] | 0.468 [0.440, 0.494] | +0.003 [−0.009, +0.017] | 0.038 [0.021, 0.057] | −0.427 [−0.457, −0.395] |

Difference of the leads, California minus Washington: multi-dataset
+0.014 [−0.012, +0.041], SelvaBox-only +0.069 [+0.018, +0.120]. Seen minus
not seen: multi-dataset +0.030 [−0.002, +0.063], SelvaBox-only +0.107
[+0.042, +0.177]. A difference of leads is the arm's own F1 difference
between the groups minus DeepForest's. For the SelvaBox-only detector, whose
F1 is near zero, it mostly carries DeepForest's own differences: of the
+0.107, +0.051 is its own F1 difference and +0.056 is DeepForest's F1 being
lower at the seen sites; of the +0.069, +0.026 and +0.043. These differences
say nothing about training exposure; the SelvaBox-only detector has seen none
of the five sites.

**6. Chance-corrected F1**: in the chance agreement table above.

### Sensitivity without the five short-crop plots

TEAK_015, TEAK_043, ABBY_003, ABBY_023 and ABBY_076 left out: 101 plots,
2,388 stems (`run/analysis/scores.csv` and `contrasts.csv`, set "without the
five short-crop plots").

| Contrast | All 106 plots | Without the five |
| --- | --- | --- |
| Multi-dataset minus DeepForest, F1 (primary) | +0.009 [−0.003, +0.022] | +0.009 [−0.003, +0.019] |
| SelvaBox-only minus DeepForest, F1 (primary) | −0.407 [−0.435, −0.377] | −0.401 [−0.428, −0.373] |
| Multi-dataset minus Detectree2, F1 | +0.102 [+0.073, +0.134] | +0.097 [+0.069, +0.129] |
| SelvaBox-only minus Detectree2, F1 | −0.314 [−0.341, −0.288] | −0.312 [−0.339, −0.284] |

Pooled F1 without the five: multi-dataset 0.458 [0.433, 0.483], DeepForest
0.450 [0.425, 0.474], Detectree2 0.361 [0.330, 0.389], SelvaBox-only 0.048
[0.031, 0.066].

### By site, descriptive

Not a declared comparison, and made after the run: the same resamples
restricted to one site (`run/analysis/group_scores.csv` and
`group_leads.csv`). SJER has 6 plots and 57 stems, so its intervals are wide.

| Site (plots, stems) | DeepForest F1 | Detectree2 F1 | Multi-dataset F1 | Its lead | SelvaBox-only F1 | Its lead |
| --- | --- | --- | --- | --- | --- | --- |
| SJER (6, 57) | 0.261 [0.116, 0.404] | 0.250 [0.154, 0.322] | 0.411 [0.220, 0.592] | +0.150 [+0.077, +0.246] | 0.241 [0.050, 0.385] | −0.020 [−0.117, +0.063] |
| SOAP (18, 231) | 0.451 [0.420, 0.495] | 0.405 [0.354, 0.468] | 0.442 [0.411, 0.484] | −0.009 [−0.039, +0.020] | 0.017 [0.007, 0.040] | −0.434 [−0.478, −0.395] |
| TEAK (19, 374) | 0.461 [0.384, 0.546] | 0.337 [0.278, 0.405] | 0.447 [0.375, 0.528] | −0.014 [−0.042, +0.009] | 0.045 [0.018, 0.073] | −0.417 [−0.497, −0.340] |
| WREF (38, 1,063) | 0.423 [0.385, 0.460] | 0.314 [0.273, 0.355] | 0.424 [0.385, 0.462] | +0.001 [−0.019, +0.021] | 0.022 [0.009, 0.040] | −0.401 [−0.442, −0.358] |
| ABBY (25, 800) | 0.510 [0.469, 0.550] | 0.426 [0.361, 0.478] | 0.513 [0.469, 0.557] | +0.003 [−0.014, +0.022] | 0.064 [0.027, 0.106] | −0.446 [−0.502, −0.390] |

Also descriptive and made after the run: at SJER DeepForest places 205 core
detections for 57 stems (precision 0.166) and the multi-dataset detector 84
(precision 0.345). The multi-dataset detector's SJER lead comes from
precision; its recall there is 0.509 against DeepForest's 0.614.

### Tile seams, descriptive

Made after the run, at the review's request; no reading is attached. The two
pipelines tile the imagery differently. The stored DeepForest arm predicted
on each 1 km mosaic tile separately and concatenated the boxes without
merging across seams (`scripts/detect_deepforest_sweep.R`, `all_boxes()`);
CanopyRS predicted on 200 m crops mosaicked across tiles. The scoring windows
(plot core plus the 4 m radius) of 12 of the 106 plots cross a 1 km tile seam
(`cr_straddles_seam()` in `scripts/canopyrs_lib.R`; from
`run/analysis/seam_scores.csv` and `seam_leads.csv`):

| Plots | Plots, stems | DeepForest F1 | Multi-dataset F1 | Multi-dataset lead over DeepForest |
| --- | --- | --- | --- | --- |
| Scoring window crosses a tile seam | 12, 338 | 0.482 [0.380, 0.544] | 0.511 [0.436, 0.569] | +0.029 [−0.004, +0.087] |
| Scoring window within one tile | 94, 2,187 | 0.449 [0.423, 0.473] | 0.455 [0.428, 0.481] | +0.006 [−0.008, +0.019] |

The twelve are SJER_047, SJER_052, SOAP_003, WREF_082, WREF_086, WREF_088,
ABBY_001, ABBY_017, ABBY_061, ABBY_062, ABBY_067 and ABBY_076.

### Censused subplots

Not reported. The protocol declares no censused-subplot scoring for this arm,
and the paper's two imagery arms are not in the censused scorer either, so
there is no imagery comparator inside censused subplots. Computing it now
would be a post hoc analysis needing its own declaration.

## The SelvaBox-only detector at its published threshold

On the smoke-test square the detector stage returned 300 raw boxes on each of
88 tiles; the highest raw score was 0.278 against the preset's threshold of
0.4, so no box survived. Its weights load completely (634 of 634 tensors
equal to the re-saved file). The study lead's decision, recorded in amendment
8 before the full run, was to run both detectors unchanged: the protocol
fixes every setting from the upstream presets, counts a crop without a box
as a valid result, and a detector trained without NEON data that finds
nothing at its published threshold on NEON imagery is a finding the
comparison was meant to allow.

The rest of this section is descriptive and was made after the run. In the
full run the detector stage returned 2,781,600 raw boxes (300 on each of
9,272 tiles), of which 36,884 (1.3%) reach 0.4: 7.9% at SJER, 0.4% at SOAP,
1.6% at TEAK, 0.7% at WREF and 1.1% at ABBY
(`run/detect/selvabox/pass1/diagnostics/`). After the edge band and
non-maximum suppression it kept boxes on 105 of 106 crops (SOAP_002 has
none), 4,760 in all, scores from 0.40 to 0.96 (median 0.50). By site, from
`run/detect/selvabox/pass1/boxes/` and the scored results:

| Site | Crops | Boxes in the crops | Detections in the plot cores | Plot cores without a detection | True positives | Reference stems |
| --- | --- | --- | --- | --- | --- | --- |
| SJER | 6 | 1,416 | 59 | 0 | 14 | 57 |
| SOAP | 18 | 287 | 9 | 14 | 2 | 231 |
| TEAK | 19 | 1,113 | 19 | 11 | 9 | 374 |
| WREF | 38 | 978 | 25 | 22 | 12 | 1,063 |
| ABBY | 25 | 966 | 42 | 9 | 27 | 800 |
| All | 106 | 4,760 | 154 | 56 | 64 | 2,525 |

At its published threshold the SelvaBox-only detector finds 2.5% of the
stems on the NEON 10 cm mosaic; where it keeps a box, 36% of its core
detections match a stem. The cause is not established. Its score threshold
of 0.4 is the one the SelvaBox paper selected on SelvaBox: the caption of its
Table 13 (version 2) says "Both optimal NMS and score thresholds are selected
by maximizing the RF1₇₅ metric on the validation set of SelvaBox", and the
row for DINO ResNet-50 at 6 cm and 1,333 px gives 0.40. It was trained on
drone imagery of tropical forest; its published configuration
(`detector.yaml` on the Hub at revision `e6c8737`) cuts training crops of
1,200 to 1,466 px half the time (lines 10 and 21 to 23) and resizes images
to 1,333 px (line 16), so it saw ground resolutions within about ±10% of
6 cm. Sensor, forest type,
resolution and score calibration differ together between that training data
and the NEON mosaic, and were not separated here. No analysis at another
threshold is declared or reported: any such analysis would be post hoc,
would need its own declaration, and could not replace this result. The
detector stage's raw boxes are kept for every crop.

## Diagnostics of the detector stage

**Box cap** (`run/analysis/diagnostics_cap.csv`). DINO keeps 300 boxes per
tile. The cap bound on a tile when its lowest saved detector score is at or
above the preset's threshold, so boxes the threshold would keep may have been
cut. Every one of the 9,272 tiles per detector held exactly 300 raw boxes.

| Site | Tiles per detector | Multi-dataset tiles where the cap bound | SelvaBox-only |
| --- | --- | --- | --- |
| SJER | 528 | 0 | 0 |
| SOAP | 1,584 | 0 | 0 |
| TEAK | 1,632 | 0 | 0 |
| WREF | 3,344 | 69 | 0 |
| ABBY | 2,184 | 530 | 0 |

**Near-duplicates** (`run/analysis/diagnostics_duplicates.csv`): pairs of
final boxes with centres less than 1 m apart. The scoring window is the plot
core plus the 4 m matching radius on each side.

| Site | Multi-dataset boxes in the crops (pairs) | In the scoring windows (pairs) | SelvaBox-only boxes in the crops (pairs) | In the scoring windows (pairs) |
| --- | --- | --- | --- | --- |
| SJER | 1,499 (17) | 113 (2) | 1,416 (2) | 94 (0) |
| SOAP | 9,689 (217) | 424 (15) | 287 (0) | 15 (0) |
| TEAK | 14,025 (229) | 590 (9) | 1,113 (2) | 30 (0) |
| WREF | 35,796 (739) | 1,497 (47) | 978 (0) | 36 (0) |
| ABBY | 42,030 (1,043) | 2,156 (57) | 966 (0) | 59 (0) |

**Edge band**, descriptive and made after the run. Before the score
threshold, the aggregator drops boxes not wholly inside a tile shrunk by 5%
of its width. It removed 955,441 of the multi-dataset detector's 2,781,600
raw boxes (34%) and 2,267,759 of the SelvaBox-only detector's (82%), from the
line each attempt's log prints
(`run/detect/<detector>/pass1/<site>/<plot>/attempt_1/log.txt`).

**Tiles** (`run/analysis/diagnostics_skipped.csv`, `run/checks/tile_layout.csv`).
On every crop and for both detectors the tiles written equal the layout of
amendment 8 (88 on a full crop, 64 to 80 on four short crops): no tile was
skipped as mostly empty, so no crop failed by the skipped-tile rule.

**Repeatability** (`run/analysis/diagnostics_repeatability.csv`). Boxes of the
two passes paired one to one within 1 m, as the protocol declares:

| Plot | Detector | Boxes, pass 1 | Boxes, pass 2 | Pairs | Unpaired, pass 1 | Unpaired, pass 2 | Largest distance (m) | 95th percentile (m) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| SJER_050 | Multi-dataset | 275 | 275 | 275 | 0 | 0 | 0.000 | 0.000 |
| SJER_053 | Multi-dataset | 139 | 139 | 139 | 0 | 0 | 0.000 | 0.000 |
| SOAP_031 | Multi-dataset | 714 | 714 | 714 | 0 | 0 | 0.000 | 0.000 |
| SOAP_048 | Multi-dataset | 653 | 653 | 653 | 0 | 0 | 0.000 | 0.000 |
| TEAK_044 | Multi-dataset | 920 | 920 | 920 | 0 | 0 | 0.000 | 0.000 |
| TEAK_046 | Multi-dataset | 896 | 896 | 896 | 0 | 0 | 0.000 | 0.000 |
| WREF_002 | Multi-dataset | 1,036 | 1,036 | 1,036 | 0 | 0 | 0.000 | 0.000 |
| WREF_080 | Multi-dataset | 1,792 | 1,792 | 1,792 | 0 | 0 | 0.000 | 0.000 |
| ABBY_067 | Multi-dataset | 1,633 | 1,633 | 1,633 | 0 | 0 | 0.000 | 0.000 |
| ABBY_062 | Multi-dataset | 1,857 | 1,857 | 1,857 | 0 | 0 | 0.000 | 0.000 |
| SJER_050 | SelvaBox-only | 320 | 320 | 320 | 0 | 0 | 0.000 | 0.000 |
| SJER_053 | SelvaBox-only | 188 | 188 | 188 | 0 | 0 | 0.000 | 0.000 |
| SOAP_031 | SelvaBox-only | 25 | 25 | 25 | 0 | 0 | 0.000 | 0.000 |
| SOAP_048 | SelvaBox-only | 10 | 10 | 10 | 0 | 0 | 0.000 | 0.000 |
| TEAK_044 | SelvaBox-only | 88 | 88 | 88 | 0 | 0 | 0.000 | 0.000 |
| TEAK_046 | SelvaBox-only | 74 | 74 | 74 | 0 | 0 | 0.000 | 0.000 |
| WREF_002 | SelvaBox-only | 11 | 11 | 11 | 0 | 0 | 0.000 | 0.000 |
| WREF_080 | SelvaBox-only | 7 | 7 | 7 | 0 | 0 | 0.000 | 0.000 |
| ABBY_067 | SelvaBox-only | 25 | 25 | 25 | 0 | 0 | 0.000 | 0.000 |
| ABBY_062 | SelvaBox-only | 41 | 41 | 41 | 0 | 0 | 0.000 | 0.000 |

Both passes ran on the same card, driver and image.

**Boxes and scores**, descriptive and made after the run
(`run/detect/<detector>/pass1/boxes/`). The multi-dataset detector kept
103,039 boxes in the 106 crops, 139 to 2,295 per crop (median 805.5), scores
0.50 to 0.94 (median 0.81).

**Time and GPU memory** (`run/detect/<detector>/attempts.csv`,
`run/b1_logs/b1_events.log`). One NVIDIA RTX 5090 (32 GB), one container at a
time.

| Detector | Pass 1 wall time | Per crop | Per tile | Peak card memory |
| --- | --- | --- | --- | --- |
| Multi-dataset | 2 h 16 min | 61.3 to 80.5 s (median 77.9 s) | about 0.67 s | 8,782 MiB |
| SelvaBox-only | 42 min | 20.5 to 25.2 s (median 23.5 s) | about 0.11 s | 3,008 MiB |

Peak card memory includes about 310 MiB used by the desktop. Pass 2 took
13 min and 4 min. The per-tile times are the smoke tests' detector stage
(88 tiles in 59 s and in 10 s); the rest of each attempt is tiling,
aggregation and model loading.

## How the weights were loaded

The published checkpoints are never passed to an unrestricted unpickler.
`gpu/canopyrs-sm120/extract_model.py` reads each with a restricted unpickler
that admits the protocol's allowlist and turns every other name into an inert
stub, keeps the `model` entry, rebuilds its tensors from the archive's
storage records and saves them alone as `model_only.pth`, comparing every
tensor's bytes with the original record (protocol amendment 1). Upstream
loads checkpoints with `weights_only=False`:
`canopyrs/engine/models/detector/detectron2_infer.py` (lines 7 to 17 at
`86cf19e`) replaces `torch.load` process-wide with a version that
defaults to it. It reads only the re-saved `model_only.pth`, which
`load_check.py` first loaded with `weights_only=True`. The runner does not
re-hash `model_only.pth` before upstream loads it; the run manifests record
the same SHA-256 for both files before the runs (04:17 UTC) and after them.

"The weights load completely" rests on `gpu/canopyrs-sm120/check_keys.py`,
run on the CPU in the image without a network: it builds each model from the
configuration copies, loads the re-saved file with upstream's checkpointer,
and finds 634 of 634 and 730 of 730 keys present and every tensor equal
(`run/b1_logs/keycheck/keycheck.json`). The extraction and load-check tests
(`tests/test_canopyrs_extract.py`) ran in the image with no GPU and no
network after the review; their output is kept in
`run/checks/test_canopyrs_extract_image.log` (6 tests, OK).

The tooling that produced the run's evidence is committed as it ran, with its
SHA-256: the GPU wrapper `gpu/canopyrs-sm120/b1_run.sh` (`ee4bfc61…`), which
checked memory and the card before each container and logged card memory,
and `gpu/canopyrs-sm120/check_keys.py` (`d015d60b…`).

## What the result shows and does not show

- **The multi-dataset detector shows no measurable difference from
  DeepForest.** On the same plots, stems, imagery, apex heights and matching,
  its F1 lead is +0.009 [−0.003, +0.022] and its corrected lead −0.002
  [−0.017, +0.013]. The interval rules out a deficit of more than 0.003 F1,
  not a lead of up to 0.022; no equivalence margin was declared, and the
  interval covers plot sampling only, not training seeds or hardware. Its
  overstory and understory recall leads include zero; its dominant-class
  recall is 0.761 against DeepForest's 0.706, a gap no declared contrast
  tests.
- **The published mAP lead does not appear as a measurable F1 lead against
  field stems.** The SelvaBox paper reports mAP50:95 23.90 against 18.06 for
  DeepForest on NeonTreeEvaluation, a measure over all score thresholds
  against hand-drawn boxes. At the published operating points the two
  detectors' F1 against field-mapped stems differ by no measurable amount
  here; mAP was not computed here, and the two quantities are not the same.
- **Against Detectree2.** As a secondary result without a reading, the
  multi-dataset detector leads Detectree2 by +0.102 [+0.073, +0.134] F1.
- **The SelvaBox-only detector finds almost nothing at its published
  threshold,** and why is not established (see
  [its section](#the-selvabox-only-detector-at-its-published-threshold)).
  The result says that this preset finds almost nothing on the NEON mosaic;
  it does not say how the detector would rank stems at another threshold.
- **Training exposure is not independence.** The multi-dataset detector's
  training data include NEON rasters of SJER and TEAK from 2018 and 2019,
  about 1.0 km (998 m) from the nearest SJER scoring window and about 1.2 km
  (1,151 m) from the nearest TEAK one; none from 2021, the year of the
  benchmark's imagery, and none of SOAP, WREF or ABBY per the published
  configuration. DeepForest's hand-annotated data include SJER and TEAK;
  whether its LiDAR-derived pretraining crowns include the other three sites
  is not established. The SelvaBox-only detector and Detectree2 have seen none
  of the five sites. The seen-site lead comes from SJER alone, 6 plots where
  DeepForest's precision is low.
- **Resolution.** The mosaic is 10 cm; the presets resample it to 4.5 cm
  (multi-dataset), inside the 2.3 to 11.7 cm at which its training showed it
  NEON imagery, and to 6 cm (SelvaBox-only). Upsampling adds no detail: at
  6 cm the resampled mosaic still carries the detail of 10 cm imagery, less
  than the drone imagery the SelvaBox-only detector was trained on. Whether
  that explains its result was not tested.
- **Tiling.** The DeepForest arm predicted per 1 km tile without merging
  across seams, CanopyRS on 200 m mosaicked crops. On the 12 plots whose
  scoring window crosses a seam the multi-dataset detector's lead is
  +0.029 [−0.004, +0.087], on the other 94 +0.006 [−0.008, +0.019]
  (descriptive, made after the run).
- **Box cap.** At ABBY the 300-box cap bound on 530 of 2,184 tiles for the
  multi-dataset detector, so it may have lost boxes there; its ABBY recall,
  0.760 [0.696, 0.817], is still the highest of the four arms (DeepForest
  0.700 [0.633, 0.759]).
- **Tile layout.** The protocol first described 121 tiles per crop;
  amendment 8 corrected this to the layout the tilerizer uses (88 on a full
  crop) before the full run. Coverage and clearance of every scoring window
  were unchanged, and no tile was skipped.
- **DeepForest's weights revision.** The DeepForest runner that produced the
  stored results loaded its model without a revision; the evidence that they
  used `cc21436` is circumstantial (see [checks made at the
  desk](#checks-made-at-the-desk)), and check 8 found the Hub's `main` still
  at that revision. From 8 December 2026 the runner loads the recorded
  revision and refuses to predict unless the revision's cached weights and
  configuration hash to the recorded values. The stored results were not
  re-run, so that check does not extend to them; their evidence is still the
  circumstantial one.
- **What is post hoc.** The whole arm was added after the paper's tables were
  fixed. Within it, the primary and secondary comparisons and the
  sensitivity were declared before any CanopyRS output was seen. Made after
  the run: the per-group F1 and leads of secondary items 4 and 5, declared
  but missing from the comparison script and added after its first run had
  printed the primary contrasts and corrected scores, which did not change;
  and seven descriptive summaries that were not declared: the per-site
  table, the SJER precision breakdown, the tile-seam table, the raw-score
  shares at the threshold, the SelvaBox-only detector's per-site box table,
  the box counts and score distribution, and the edge-band counts. Running
  the SelvaBox-only detector unchanged after its smoke test is the study
  lead's decision, recorded before the full run.
- **Not shown.** Censused-subplot precision, crown delineation (no segmenter
  was run), other thresholds or presets, and other sites or years.

## Desk findings and the first phase

The sections below record what was confirmed at the desk on 7 December 2026,
before any run, and what the first phase of the run did. They are unchanged
except where the run has since settled a point.

### Pins

| Item | Pinned revision | Weights file and published SHA-256 |
| --- | --- | --- |
| CanopyRS code, `hugobaudchon/CanopyRS` | `86cf19ef3b5d8103e0d9d1c7cb03e9419b0abdea`, 5 September 2026, head of `main` on 7 December 2026 | — |
| detrex fork and detectron2 (submodules) | `32774bb398f9ff3d65a36795ab41133c7d50166c` and `70f454304e1a38378200459dd2dbca0f0f4a5ab4` | — |
| geodataset, tag `v0.6.5` | `423b649d65a64c898bfeeb937996e01050e739c8` | — |
| Multi-dataset detector, Hub `CanopyRS/dino-swin-l-384-multi-NQOS` | `b7fba7c6ccc150a26c4a0fbb8d7575939601b664`, 15 May 2025 | `model_best.pth`, 2,622,868,490 bytes, `84e8a6883f6fd7c68a0eec7fc5bd4f26810d860fa620858ad3b8d0e8d8c2a73f` |
| SelvaBox-only detector, Hub `CanopyRS/dino-resnet50-single-6p0cm-S` | `e6c8737e668aafb3e26d7af02b98a10e34637f9d`, 15 May 2025 | `model_best.pth`, 570,746,177 bytes, `bf025357242a44db6d2bf30cfc2e80ebd18f57cb6a88e19b0c61fdec75c965ea` |
| DeepForest arm's weights, Hub `weecology/deepforest-tree` | `cc21436bc5d572dde8ff5f93c1e71a32f563cace`, 20 September 2024 | `model.safetensors`, 129,049,980 bytes, `d37a7af0b5ba2754282a80d41b4c7b66e8c7149234df5bf3f41bdaf57d329fc8` |

Both CanopyRS model repositories are tagged `license:apache-2.0` and are not
gated; the CanopyRS, detrex and geodataset repositories are Apache-2.0
according to the GitHub API. Size and SHA-256 are the values the Hub
publishes for files stored with Git Large File Storage (LFS), its store for
large files; the files downloaded in the first phase match them.
`python3 scripts/inventory_canopyrs_sources.py MODE=check` re-reads this
metadata and refuses to continue on any difference.

### Published figures

The figures cited when the arm was proposed were all found as cited. Sources
were read on 7 December 2026 between 17:35 and 17:45 UTC; the SHA-256 of each
copy read is in the sources file. Score names: mAP50:95 and mAR50:95 are the
COCO mean average precision and mean average recall over box IoU
(intersection over union) thresholds 0.50 to 0.95; RF1₇₅ is the SelvaBox
paper's F1 at IoU 0.75 on whole rasters; AP40 and AP60 are average precision
at IoU 0.4 and 0.6.

| Figure | Source and location | Value found | Confirmed, and what it rests on |
| --- | --- | --- | --- |
| mAP50:95 of the multi-dataset detector on the NeonTreeEvaluation test split | SelvaBox paper, [arXiv 2507.00170v2](https://arxiv.org/html/2507.00170v2), Table 5, row "DINO-Swin-L NQOS" (version 1, Table 6, row "DINO-Swin-L N+Q+O+S") | 23.90 (± 0.49 over three seeds) | Yes. A mean over three trained seeds; the test split is in-distribution for this detector |
| mAP50:95 of DeepForest's release weights, same split | Same table, row "DeepForest N" | 18.06 | Yes. One released model; in-distribution for DeepForest too |
| mAP50:95 of Detectree2, same split | Same table, row "Detectree2-flexi D+u" | 1.75 | Yes, for the "flexi" model; the "Detectree2-resize D" model scores 4.09 |
| Out-of-distribution box F1 of the multi-dataset detector | [MillionTrees leaderboard](https://milliontrees.idtrees.org/en/latest/leaderboard.html), "Split: out-of-distribution", TreeBoxes, row "CanopyRS DINO Swin-L" | 0.853 | Yes, with two caveats from the page: its precision is "mask-aware", which the page says "is not comparable to a standard COCO precision", so the F1 inherits that; and its score threshold, 0.30, is "the best-F1 point from a full-test-set sweep" on the data it is scored on |
| Out-of-distribution box F1 of DeepForest's release weights | Same table, row "DeepForest (release weights)" | 0.639 | Yes, with the same mask-aware precision, at the page's standard threshold of 0.10 |

The SelvaBox rows read, in the paper's columns for NeonTreeEvaluation
(mAP50:95, mAR50:95, RF1₇₅, out-of-distribution, relative gain):

```text
Detectree2-resize    D     4.09            15.67            N/A  ✓  -78%
Detectree2-flexi     D+u   1.75             9.86            N/A  ✓  -91%
DeepForest           N    18.06            25.82            N/A  ✗    0%
DINO-Swin-L          NQOS 23.90 (± 0.49)   35.53 (± 0.50)   N/A  ✗  +32%
```

The caption of version 2's Table 5 says: "We cannot compute RF1 75 for
NeonTreeEvaluation and OAM-TCD as only individual images are available for
their test splits. Standard deviations (over three seeds) are reported only
for models we trained ourselves, whereas Detectree2 and DeepForest (N) rely on
single released model without variability estimates." A cross (✗) in the
out-of-distribution column marks a dataset in the method's training data.
Version 1 (30 June 2025) and version 2 (27 February 2026, the latest) give
the same numbers. The paper calls the Detectree2 model "'flexi' (joint
tropical-urban training)"; CanopyRS's own wrapper for it loads
`250312_flexi.pth` from Zenodo record 15863800
(`canopyrs/config/segmenters/detectree2_flexi.yaml` line 3), the file the
benchmark's Detectree2 arm uses. That the paper's row used this file is
likely but not stated.

The MillionTrees rows read (detection recall, mask-aware precision, F1,
AP40, AP60, counting error; "✗" means not fine-tuned on MillionTrees):

```text
CanopyRS DINO Swin-L          ✗  0.842  0.864  0.853  0.633  0.472  13.793
DeepForest (release weights)  ✗  0.540  0.781  0.639  0.298  0.123  13.104
```

The page scores MillionTrees data version 0.25 (documentation 0.12.0) and
says mask-aware precision ignores "an unmatched prediction that lands on
tree-covered pixels". It names the checkpoint only as "CanopyRS DINO Swin-L
release". The out-of-distribution split holds out sources from MillionTrees'
own training split; which sources, and whether they overlap CanopyRS's
training data, was not checked. On the within-distribution split the same
rows give F1 0.734 and 0.503. None of these figures is a score against
field-mapped stems.

### Training data of each detector

| Detector | Training data | Source |
| --- | --- | --- |
| CanopyRS multi-dataset | NeonTreeEvaluation (NEON 10 cm camera imagery, hand-drawn boxes), QuebecTrees (drone imagery, Québec), OAM-TCD (OpenAerialMap imagery worldwide) and SelvaBox (drone imagery of tropical forest in Brazil, Ecuador and Panama), from COCO-pretrained weights | `detector.yaml` on the Hub at revision `b7fba7c`, lines 42 to 61; `canopyrs/data/detection/preprocessed_datasets.py` lines 172 to 476; paper, Section 4 and Appendix F.1 |
| CanopyRS SelvaBox-only | SelvaBox only (Brazil ZF2, Ecuador Tiputini, Panama Agua Salud) at a single ground sampling distance (GSD, the ground size of a pixel) of 6 cm, from COCO-pretrained weights | `detector.yaml` on the Hub at revision `e6c8737`, lines 44 to 56; `preprocessed_datasets.py` lines 192 to 219 |
| DeepForest, `weecology/deepforest-tree` `cc21436` | As this repository records it: crowns derived from LiDAR at 22 NEON sites, then hand annotations from six NEON sites including SJER and TEAK | [Detector table](detector-table.md) |
| Detectree2, `250312_flexi.pth` | As this repository records it: closed-canopy tropical forest (Harapan, Danum, Paracou, Sepilok) and urban Cambridge | [Detector table](detector-table.md) |

The Hub's `detector.yaml` is the training configuration published with each
set of weights. For the multi-dataset detector it lists the six training and
validation sets, `brazil_zf2`, `ecuador_tiputini`, `panama_aguasalud`,
`quebec_trees`, `unitedstates_neon` and `global_oamtcd` (lines 44 to 61),
sets no test sets (line 43) and records seed 1 (line 42), which identifies
the released weights among the paper's three seeds if the file describes
their run; the SelvaBox-only detector's file records seed 33 (line 44). The
pinned code reads only the training and validation sets when it trains
(`canopyrs/engine/models/detector/train_detectron2/train_detrex.py` lines
457 to 471). What follows about test data rests on these files: that a test
image was not used in training is what the published configuration and the
pinned code show, not something the weights can confirm. File paths without
a repository are in CanopyRS at the pinned commit.

#### NEON imagery in the multi-dataset detector's training

CanopyRS builds its NEON data from version 0.2.2 of the NeonTreeEvaluation
data (Zenodo record 5914554;
`canopyrs/data/detection/raw_datasets/NeonTreeEvaluation/neon_tree_evaluation.py`
line 23). Training and validation tiles are cut from the benchmark's large
annotated training rasters inside areas of interest (AOIs, polygons that
limit which part of a raster is used) shipped in the `aois/` folder beside
that file, one training and one validation AOI per raster. The test split is
the benchmark's 194 evaluation images of 40 m (lines 34 to 39 and 104 to
145). The paper says: "For NeonTreeEvaluation, we keep the proposed 400 × 400
pixels test inputs at 10 cm GSD and define train and validation AOIs on their
rasters" (Appendix F.1).

The Hub's copy of that dataset, `CanopyRS/NeonTreeEvaluation` (dataset
revision `0faba9eb`), lists the tiles per raster; its 912 training and 934
validation tiles match `preprocessed_datasets.py` lines 371 to 377, and its
17 rasters lines 389 to 410:

| NEON raster (year, site, 1 km tile origin) | Training tiles | Validation tiles |
| --- | ---: | ---: |
| 2018 BART 322000 4882000, crop | 3 | 4 |
| 2018 HARV 733000 4698000, crop | 6 | 8 |
| 2018 JERC 742000 3451000, crop | 4 | 6 |
| 2018 MLBS 541000 4140000, crop | 6 | 10 |
| 2018 MLBS 541000 4140000, second crop | 11 | 13 |
| 2018 NIWO 450000 4426000, crop | 28 | 39 |
| 2018 OSBS 405000 3286000 | 129 | 47 |
| **2018 SJER 258000 4106000** | **265** | **326** |
| **2018 SJER 259000 4110000** | **267** | **290** |
| **2018 TEAK 315000 4094000, crop** | **99** | **149** |
| 2019 DELA 423000 3601000, crop | 4 | 6 |
| 2019 LENO 383000 3523000, crop | 8 | 9 |
| 2019 ONAQ 367000 4449000, crop | 25 | 12 |
| 2019 OSBS 405000 3287000, crop | 8 | 11 |
| 2019 OSBS 405000 3287000, second crop | 12 | 4 |
| **2019 SJER 251000 4103000** | **33** | 0 |
| 2019 TOOL 403000 7617000 | 4 | 0 |
| Total, 12 NEON sites | 912 | 934 |

No raster of SOAP, WREF or ABBY, and none from 2021, the year of the
benchmark's imagery, is in training or validation. None of the shipped AOIs
overlaps a scoring window (plot core plus the 4 m matching radius) of the
106 scored plots. At SJER the nearest AOI is about 1.0 km (998 m) from the
nearest scoring window (the validation strip of the 2018 tile at 259000
4110000; its training AOI is 1.1 km away), the other 2018 tile's 2.8 km and
the 2019 tile's 7.5 km. At TEAK the training AOI is about 1.2 km (1,151 m)
and the validation strip 1.7 km away.

The test split holds images at all five benchmark sites from other years:
SJER 2018 (31 plot images and 30 cut from 2018 rasters), TEAK 2018 (18 and
33), SOAP 2019 (2), WREF 2019 (5) and ABBY 2019 (2). Nineteen of the 106
plots fall in one: SJER 046, 050, 051, 052 and 053; SOAP 031; TEAK 043, 044,
045, 046, 047 and 052; WREF 070, 072, 075, 083 and 084; ABBY 063 and 076.
They were found by intersecting the bounds the Hub publishes for each of the
194 test tiles with the 106 scoring windows; matching plot numbers in the
file names gives the same 19, but names alone could not show that none of
the 63 test images cut from rasters overlaps a scoring window. Per the
published configuration these images were not used in training, so they do
not put a site in the training domain, but the published NeonTreeEvaluation
figures were measured partly on images of these plots.

The other training sets: QuebecTrees covers three areas in Québec
(`preprocessed_datasets.py` lines 336 to 342), SelvaBox the three tropical
locations above. OAM-TCD version 1.0.0 (Zenodo record 11617167) lists a
location for each of its 4,169 training and 439 test images; in that
metadata the field named `lat` holds the longitude and `lon` the latitude,
as the records' Mercator bounds confirm. The nearest OAM-TCD training image
is 49 km from a scored ABBY plot, 78 km from WREF and 100 to 103 km from
SJER, SOAP and TEAK; the nearest test image is at least 195 km away.

### Which benchmark sites each detector has seen in training

Two tables, because the repository's record of DeepForest covers only its
hand-annotated data.

**Hand-annotated training data from the site** (any year):

| Site | CanopyRS multi-dataset | CanopyRS SelvaBox-only | DeepForest, as recorded | Detectree2, as recorded |
| --- | --- | --- | --- | --- |
| SJER | Yes: 2018 and 2019 rasters, about 1.0 km (998 m) or more from any scoring window | No | Yes | No |
| SOAP | No | No | No, by the record's note; four of the six sites are not named | No |
| TEAK | Yes: a 2018 raster, about 1.2 km (1,151 m) or more from any scoring window | No | Yes | No |
| WREF | No | No | No, by the record's note; four of the six sites are not named | No |
| ABBY | No | No | No, by the record's note; four of the six sites are not named | No |

**Any training imagery from the site** (any year, any kind of label):

| Site | CanopyRS multi-dataset | CanopyRS SelvaBox-only | DeepForest | Detectree2, as recorded |
| --- | --- | --- | --- | --- |
| SJER | Yes | No | Yes | No |
| SOAP | No | No | Not established: pretraining sites not listed here | No |
| TEAK | Yes | No | Yes | No |
| WREF | No | No | Not established: pretraining sites not listed here | No |
| ABBY | No | No | Not established: pretraining sites not listed here | No |

The repository's record of DeepForest names two of its six hand-annotated sites,
SJER and TEAK ([detector table](detector-table.md) line 20); its "No" cells for
SOAP, WREF and ABBY in the first table rest on the record's note that the
Washington and SOAP scores are independent of the training sites (lines 26 to
28), with the other four sites unnamed. DeepForest was first trained on crowns
derived from LiDAR at 22 NEON sites, which the repository does not list, so the
second table leaves those cells open. The same independence note appears in the
manuscript (Table 2's caption and the limitations table). It is a claim of the
paper that deserves its own follow-up: naming DeepForest's six annotated sites
and 22 pretraining sites from its sources. Neither document is edited here. The
CanopyRS columns rest on the published training configurations, the shipped
AOIs, the Hub's tile lists and the OAM-TCD locations above.

For the analysis, SJER and TEAK are the sites whose imagery the multi-dataset
detector has seen in training. DeepForest's hand-annotated data include the
same two; for DeepForest the other three are only "not among its two named
hand-annotated sites". No site is in either domain for the SelvaBox-only
detector or Detectree2.

### Checks made at the desk

- **DeepForest's weights revision.** The pin `cc21436` is recorded in
  `docs/model-provenance.json` (line 42), the DeepForest row of the component
  table in `docs/data-code-availability.md` and the
  [detector table](detector-table.md) (line 20), but the
  runner did not enforce it: `gpu/run_deepforest.py` line 15 then loaded
  `weecology/deepforest-tree` without a revision, and nothing recorded the
  revision when the arm ran. What ties the stored results to the pin: the
  local Hub cache holds a single snapshot, of `cc21436`, created on
  3 October 2026 at 12:47:58 (UTC+4), six seconds after SJER's
  `deepforest_boxes/coordinate_manifest.json` (12:47:52) and before SJER's
  first box file (13:11:11), the first site of the run; its
  `model.safetensors` hashes to `d37a7af0…`, the value
  `docs/model-provenance.json` records; and on 7 December 2026 the Hub's
  `main` still pointed to `cc21436`. Pinning the revision in the runner's
  model load was left to a separate change. That change, of 8 December 2026,
  makes the runner read the revision and the SHA-256 of the revision's
  `model.safetensors` and `config.json` from `docs/model-provenance.json`,
  load that revision and refuse to predict unless the revision's cached files
  hash to the recorded values; the sweep refuses box caches without the pin.
  It does not reach back to the stored results, which were not re-run. A
  direct check on one tile, made the same day with the pinned runner on the
  CPU, reproduced the stored boxes of SOAP's tile at easting 299000 and
  northing 4101000 exactly (16,913 of 16,913 matched, no deviation); it is
  evidence for that tile only (the README's reproduction section).
- **Stored imagery results.** The paper runs' per-plot rows, read without
  re-running anything, pool to the published values: DeepForest 106 plots,
  2,525 reference stems, 1,376 true positives, 3,241 core detections, recall
  0.545, precision 0.390, F1 0.454; Detectree2 the same plots and stems, 781
  true positives, 1,578 core detections, recall 0.309, precision 0.435, F1
  0.362. Both arms scored the same plots with the same reference count in
  each: SJER 6, SOAP 18, TEAK 19, WREF 38, ABBY 25.
- **Imagery coverage.** The paper runs hold 79 mosaic tiles (SJER 11, SOAP 8,
  TEAK 18, WREF 21, ABBY 21), three 8-bit bands at 0.1 m. A 200 m square
  around each plot fits them for 101 plots; TEAK_015, TEAK_043, ABBY_003,
  ABBY_023 and ABBY_076 fall short by 0.4 to 45.1 m on one side, and every
  scoring window lies inside imagery (see the protocol's crop table).

The distance and coverage checks used the AOIs shipped with CanopyRS, the
Hub's test tile bounds, tile extents, plot centroids and the OAM-TCD
metadata; the working scripts are under `work/canopyrs_arm/desk_checks` and
are not part of the repository.

### First phase of the run (8 December 2026)

Everything that needs no GPU, under the protocol and its
[amendments](../docs/canopyrs-arm-protocol.md#amendments-before-the-run). No
detector ran in this phase.

- **Checks.** All 251 files of `scripts/` at the pinned commit are unchanged
  on disk (check 2). All 79 tiles match the two imagery arms' manifests by
  path, size and modification time, and their SHA-256 values are recorded
  (check 5). The shifted-copy null of DeepForest and Detectree2, recomputed on
  all 106 plots, equals the paper's in every plot to within 1e-6 and in the
  sums: DeepForest 2,525 reference stems, 3,197.255 core detections,
  1,008.315 true positives, 890.975 matched core detections; Detectree2
  2,525, 1,544.345, 551.995, 479.900.
- **Crops.** All 106 crops and the smoke-test square pass their checks.
  101 are full 200 m squares; TEAK_015, TEAK_043, ABBY_003 and ABBY_023 fall
  short by 37.5, 45.1, 6.2 and 0.7 m on one side; ABBY_076 keeps its full
  size with 4,876 zero-filled pixels. The smallest clearance of a scoring
  window from a tile that runs past a crop's edge is 5.0 m, at TEAK_043.
- **Weights.** Both files match their published size and SHA-256. The static
  scan refused both for nine names in their optimizer and grad-scaler state;
  the `model` weights were extracted by restricted unpickling and re-saved
  alone, every tensor byte-identical to the original record (634 of 634 and
  730 of 730), and the re-saved files pass PyTorch's restricted load.
- **Container.** Image `sha256:1d230912ca48…` (18.8 GB; rebuilt as
  `sha256:245c90e8e69f…` with the runner of amendment 7), from the base image
  by digest, with detectron2 and detrex compiled for compute capability
  12.0; version lock in `gpu/canopyrs-sm120/canopyrs_freeze.txt`.
- **Import test,** in a container with no network and no GPU: the compiled
  operators load and hold kernels for compute capability 12.0, both presets
  parse, and both DINO models build on the CPU (218,171,479 and 47,487,971
  parameters; 900 queries, 300 kept per tile). A crop read through the
  container's reader and the host's gives identical pixels.
- **Dry run of the scoring.** With DeepForest's cached boxes standing in for
  CanopyRS boxes, the arm's scoring and analysis scripts reproduce
  DeepForest's rows exactly (contrasts of zero) and its null F1, 0.3283.

## Not checked

- Whether the released weights come from the runs their published
  configurations describe (seed 1 and seed 33).
- Whether the Hub's copy of NeonTreeEvaluation was built by the pinned code;
  its raster names and tile counts agree with it.
- Whether the OAM-TCD tiles CanopyRS trained on are exactly the images in the
  version 1.0.0 metadata.
- The sites of DeepForest's LiDAR-derived pretraining crowns.
- How either detector ranks stems at a threshold other than its preset's.
- Whether the run repeats on another GPU, driver or CUDA version: the repeat
  pass ran on the same card and image.
