# CanopyRS imagery arm: protocol

> **Status: frozen by the smoke tests; run and scored on 8 December 2026**
> ([results](../results/canopyrs-arm-results.md)). First declared on
> 7 December 2026 in commit
> `5aa6bd4c4c9dd48fb435d023ac135c7f64200e31` and revised after two reviews
> the same day, before any run. On 8 December 2026, with the repository
> owner's approval, the first phase ran everything that needs no GPU: the
> checks, the crops, the weights, the container and a CPU-only import test.
> The smoke tests of both detectors followed that day and froze this
> protocol; amendment 8 records what they showed
> ([amendments](#amendments-before-the-run)). Desk findings and results are
> on the [results page](../results/canopyrs-arm-results.md), pins in
> [canopyrs-arm-sources.json](canopyrs-arm-sources.json). Later changes are
> dated [amendments](#amendments-before-the-run).

## Question

CanopyRS (Apache-2.0) is the crown detection pipeline published with the
SelvaBox dataset of tropical crowns, its weights on the Hugging Face Hub
(the model hosting service at `huggingface.co`, "the Hub"). Its authors
report that its multi-dataset detector beats DeepForest's and Detectree2's
release weights against hand-drawn crown boxes, never against field-mapped
stems. Do two CanopyRS detectors, run with their published settings, find
the benchmark's field-mapped stems better than its DeepForest arm on the
same plots, stems, imagery, apex heights and matching? They are the
**multi-dataset detector**, trained among other data on NEON imagery of two
benchmark sites, and a **SelvaBox-only detector**, trained on tropical drone
imagery only. The arm is post hoc, outside the paper's twelve; the paper's
arm list (`MT_ARMS`) and outputs do not change.

## Terms

- **Box**: an axis-aligned rectangle around one crown, with a score in [0, 1].
- **IoU** (intersection over union): the area two boxes share over the area
  they cover together. **NMS** (non-maximum suppression): of boxes
  overlapping by more than an IoU threshold, keep the best-scoring one; a
  higher threshold removes fewer boxes.
- **Tree top**: a box centre with an apex height from a canopy height model.
  **Scoring window**: the plot core widened by the 4 m matching radius.
  **GSD** (ground sampling distance): the ground size of one pixel.
- **Reference stems**: the `adopted` population of the
  [frozen-clip study](../results/frozen-clips-results.md), live mapped stems
  of at least 10 cm diameter inside the nominal core (±20 m at tower plots,
  ±10 m at distributed plots) of plots holding at least six such stems.
- **DINO**: a transformer detector with deformable attention (detrex
  library); **Faster R-CNN**: a two-stage convolutional detector (detectron2
  library). **Swin-L**: the large Swin Transformer backbone pretrained on
  384-pixel images; **ResNet-50**: a 50-layer convolutional backbone.

## What was looked at before this protocol was fixed

The upstream code at the pinned commits, read as text; the SelvaBox paper
(arXiv 2507.00170, versions 1 and 2); the MillionTrees leaderboard; the Hub
metadata and configuration files of both detectors and the Hub's copy of
NeonTreeEvaluation; the OAM-TCD image locations; the benchmark's published
DeepForest and Detectree2 results, their stored rows and box caches (pooled
once; DeepForest boxes counted in the smoke-test square); tile extents and
plot centroids. No CanopyRS output of any kind.

## Sources

[canopyrs-arm-sources.json](canopyrs-arm-sources.json) holds every upstream
pin with the file lists, sizes and hashes the Hub and GitHub publish:
CanopyRS `86cf19e` with its detrex (`32774bb`) and detectron2 (`70f4543`)
submodules, geodataset `423b649` (tag `v0.6.5`) and the Hub revisions
`b7fba7c` and `e6c8737`. `scripts/inventory_canopyrs_sources.py MODE=check`
refuses to continue when a pin has moved or vanished. Upstream paths starting
`detrex/` or `geodataset/` are in those repositories, others in CanopyRS.

This repository's code is cited at commit
`53e4d924da9c968d5cde327c91121e2ece6ba131` (2 December 2026). The files the
arm uses are below; check 2 requires every file of `scripts/` at that commit,
so also the libraries these source, to be unchanged on disk at run time:

| File | Functions used or cited | Blob hash at `53e4d92` |
| --- | --- | --- |
| `scripts/sweep_lib.R` | `score_plot()`, `greedy_match()`, `null_offset()`, `shift_detections()`, `plot_half()` | `16ee22ac0f8d0ea3e4ed5b96995d57e26b875a39` |
| `scripts/model_bench_lib.R` | `frozen_scope()`, `frozen_clip()`, `frozen_results_stamp()`, `seed_for()`, `equal_set_guard()`, `pool()` | `35706783b2e72ea040d9ada633e34ea18af51aef` |
| `scripts/coverage_lib.R` | `boxes_to_dets()` | `5f7b1c0f886480848a0dee29d51c0dc6cc4b552a` |
| `scripts/master_tables_lib.R` | `mt_plot_weights()`, `mt_boot_scores()`, `mt_contrast()`, `mt_stratum_rows()`, `mt_region_leads()` | `6016fb4cbf1766308ecfbea5d4d844dd1a4cd758` |
| `scripts/master_tables.R` | the reference-count check of `load_part()` | `7fec04a51c6107a5971215f6e79a7d669415081f` |
| `scripts/neon_spatial_lib.R` | `neon_file_signature()`, `neon_check_manifest()` | `2b45645d6e04eca5893d752cc0411340996b0f72` |
| `scripts/detect_deepforest_sweep.R` | `plot_chm()`, `all_boxes()` | `e92c37db600dd30c4951d5a8e23f0f7a338329a7` |
| `scripts/detect_detectree2_sweep.R` | `dt2_window()`, `dt2_crop_half()` | `28bb8ea72962bfdb19b7e442d1adb5609a0de066` |
| `scripts/paper_sensitivity.R` | the shifted-copy null of `MODE=null` | `1e3d03ba63d4396b553423681c9b4b61150b9d77` |

## The two detectors

**Multi-dataset detector**: Hub `CanopyRS/dino-swin-l-384-multi-NQOS`, preset
`canopyrs/config/pipelines/preset_det_multi_NQOS_dino_swinL.yaml`, model
configuration `canopyrs/config/detectors/dino_swinL_multi_NQOS.yaml`. DINO
with a Swin-L backbone, trained on NeonTreeEvaluation, QuebecTrees, OAM-TCD
and SelvaBox; "the best detection model from our paper"
(`docs/user-guide/presets.md` line 30).

**SelvaBox-only detector**: Hub `CanopyRS/dino-resnet50-single-6p0cm-S`,
preset `canopyrs/config/pipelines/preset_det_single_S_dino_r50.yaml`, model
configuration `canopyrs/config/detectors/dino_r50_single_S.yaml`. DINO with
a ResNet-50 backbone, trained on SelvaBox only at a GSD of 6 cm. No upstream
document argues against it. It is preferred to the SelvaBox-only Faster
R-CNN for three reasons. It has the multi-dataset detector's head and
decoding (the Swin-L model configuration takes its model from `dino_r50.py`,
`detrex/projects/dino/configs/models/dino_swin_large_384.py` line 5). It
applies no score threshold or NMS inside the detector, while the Faster
R-CNN applies `box_score_thresh` 0.05 and `box_nms_thresh` 0.5 before the
aggregation (`canopyrs/config/detectors/fasterrcnn_r50_single_S.yaml` lines
26 and 28, read by `train_detectron2.py` lines 204 to 210). And the presets
page rates it "Medium" and the Faster R-CNN "Low"
(`docs/user-guide/presets.md` lines 31 and 32). Resolution does not separate
the two: the Faster R-CNN preset tiles the mosaic at 10 cm in 800 px tiles,
but its `augmentation_image_size` of 1,333 (line 16 of its configuration)
resizes each tile to 1,333 px at test time
(`canopyrs/engine/models/detector/train_detectron2/augmentation.py` lines
293 and 345 to 354; `canopyrs/engine/models/detector/detectron2_infer.py`
line 52), the 6 cm per pixel of the DINO ResNet-50 preset.

The two CanopyRS variants differ in more than training data and backbone:
their presets differ in ground resolution (4.5 against 6 cm), tile size
(1,777 against 1,333 px), feature scales (5 against 4,
`dino_swin_large_384_5scale_36ep.py` line 23 against `dino_r50.py` line 72),
score threshold (0.5 against 0.4) and NMS threshold (0.7 against 0.55). Any
difference between their results is a difference of whole presets.

**No segmenter.** Boxes only; CanopyRS's segmenters are out of scope.

### Settings

From the upstream presets and configuration files at the pinned commits;
nothing is tuned on the benchmark's plots.

| Setting | Multi-dataset | SelvaBox-only | Read from | Effect at inference |
| --- | --- | --- | --- | --- |
| Tiling | `tile`, 1,777 px, overlap 0.75: 79.97 m tiles on a 19.98 m step | `tile`, 1,333 px, overlap 0.75: 79.98 m tiles on a 19.98 m step | preset lines 3 to 5 | Step `int((1 - 0.75) × size)` px (`geodataset/tilerize/raster_tilerizer.py` line 78) from the crop's top-left corner; tiles beyond the crop are filled with 0 (`geodataset/geodata/raster.py` line 409) |
| Ground resolution | 0.045 m | 0.06 m | preset line 6 | The crop keeps its projected coordinate system, so the scale factors of `geodataset/utils/utils.py` lines 586 to 610 apply and the in-memory, same-system branch resamples it bilinearly (lines 668 to 686, the read at 679 to 686) |
| Skipped tiles | 75% or more of the in-crop pixels black, white or transparent | same | default, `canopyrs/engine/config_parsers/tilerizer.py` line 15 | Rows of tiles also stop before the raster's south edge; amendment 8 describes the layout |
| Architecture | `dino/configs/dino-swin/dino_swin_large_384_5scale_36ep.py` | `dino/configs/dino-resnet/dino_r50_4scale_24ep.py` | model configuration line 2 | Under `detrex/projects/` |
| Checkpoint | `model_best.pth` | same | model configuration line 3 | Resolves the Hub's `main`; replaced by the pinned file (below), and since amendment 1 by its re-saved weights, `model_only.pth` |
| Test-time resize | into 1,024 to 1,777 px: none for a 1,777 px tile | shortest edge 1,333 px, longest at most 1,333 px: none for a 1,333 px tile | model configuration lines 16 to 18 and 16; `canopyrs/engine/models/detector/train_detectron2/augmentation.py` lines 383 to 390 and 565 to 580 | `augmentation_early_image_resize_test_only` unset (`canopyrs/engine/config_parsers/detector.py` line 34) |
| Batch size | 1 | 2 | model configuration lines 27 and 25 | Tiles of one size per forward pass |
| Boxes per tile | top 300 of 900 queries | same | `detrex/projects/dino/configs/models/dino_r50.py` line 77; `detrex/projects/dino/modeling/dino.py` line 72 | Exactly 300 per tile, no threshold or NMS ([diagnostics](#diagnostics-of-the-detector-stage)) |
| Input, device, precision | RGB with ImageNet mean and standard deviation; CUDA; no mixed precision | same | `dino_r50.py` lines 105 to 109; `canopyrs/engine/models/detector/detector_base.py` line 25; `canopyrs/engine/models/detector/detectron2_infer.py` lines 91 to 131 | No autocast at inference (`use_amp` is read for training only). PyTorch's TensorFloat-32 defaults (on for cuDNN convolutions, off for matrix products) are left as they are and recorded |
| Edge band | 0.05 of the tile width (4.0 m) | same | preset line 12 | Boxes not wholly inside the tile shrunk by the band are dropped first (`geodataset/aggregator/aggregator.py` lines 71 to 80 and 754 to 786) |
| Score threshold and weights | 0.5; detector score, weight 1.0 | 0.4; same weight | preset lines 10 and 13; `canopyrs/engine/config_parsers/aggregator.py` lines 14 and 22 to 37 | Applied after the edge band (same aggregator file, lines 737 to 748); with one score the default weighted geometric mean is that score |
| NMS | IoU, 0.7 | IoU, 0.55 | preset lines 9 and 11 | Global over all remaining boxes of the crop, within and across tiles (same aggregator file, lines 811 to 836 and 966 to 977) |
| Present, unused by DINO | `box_predictions_per_image` 500 | that, `box_score_thresh` 0.05, `box_nms_thresh` 0.5 | model configuration line 28 and lines 26 to 28 | Read only by detectron2 and torchvision detectors (`train_detectron2.py` lines 204 to 210; `canopyrs/engine/models/detector/pt_faster_rcnn.py` lines 34 to 36) |

The Hub repositories' `tilerizer.yaml` and `aggregator.yaml` equal the
presets, which add only the default `edge_band_buffer_percentage: 0.05`
(`canopyrs/engine/config_parsers/aggregator.py` line 16). The SelvaBox
paper (version 2) gives the multi-dataset detector the same thresholds
(Table 15). For DINO ResNet-50 at 6 cm and 1,333 px its Table 13 has the
same score threshold, 0.40, but an NMS threshold of 0.35 where the preset
has 0.55; the preset's 0.55 suppresses fewer boxes. The run uses 0.55
because the configuration published with these weights, the Hub's
`aggregator.yaml` at the pinned revision, says 0.55.

**Changes to the upstream files**: two lines per detector, in copies kept
outside the checkouts. Line 3 of the copied model configuration names the
weights file downloaded at the pinned revision instead of the Hub's
`resolve/main` URL; line 7 of the copied preset names that copy. Each copy's
diff against its upstream file is recorded.

## Inputs

**Plots and reference stems**: the `adopted` population of the paper runs'
sealed frozen root (clip manifest SHA-256
`4567a247a6dd6d9630d6cea5427da3e262b1dcaac4a07a1173b3764e8a63c8d4`), read
with `frozen_scope()` and `frozen_clip()` as the two imagery arms read it.

| Site | SJER | SOAP | TEAK | WREF | ABBY | Five sites |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Plots | 6 | 18 | 19 | 38 | 25 | 106 |
| Reference stems | 57 | 231 | 374 | 1,063 | 800 | 2,525 |

**Imagery**: the 79 tiles of the 2021 NEON camera mosaic (DP3.30010.001,
0.1 m pixels, three 8-bit bands) under the paper runs' `neon/<SITE>/rgb/`
(SJER 11, SOAP 8, TEAK 18, WREF 21, ABBY 21). No other imagery is fetched,
so every arm sees the same tiles. DeepForest ran on whole 1 km tiles
(`all_boxes()`); Detectree2 on per-plot crops cut by `dt2_window()` with the
35 m or 55 m half-width of `dt2_crop_half()`, sized for its 40 m tiles.

**Crops**: one per plot, read by both CanopyRS detectors, cut from the same
tiles by the same `dt2_window()`, loaded by parsing the Detectree2 sweep
script as `tests/testthat/test-detectree2-crop.R` does.

- The window is a 200 m square centred on the plot centroid of
  `plot_centroids.csv`, its edges moved outward to the mosaic's 0.1 m grid by
  the arm before it calls `dt2_window()`, so nothing is rounded or
  resampled. The crop is that square clipped to the available tiles; pixels
  in its rectangle that no tile covers are 0 in all bands, as the tilerizer
  fills beyond an image edge, and the file has no nodata value.
- It is an uncompressed three-band 8-bit GeoTIFF with red, green and blue
  colour interpretation in the tiles' coordinate system (UTM 11N in
  California, 10N in Washington). CanopyRS's validator checks band count,
  colour interpretation, data type and value range
  (`canopyrs/engine/raster_validation.py` lines 21 to 114), not the
  coordinate system, which the arm checks.
- The run records each crop's window, source tiles, shortfall on each side
  (how far imagery falls short of the square), pixel dimensions, count of
  zero-filled pixels and SHA-256, and per preset the clearance between the
  scoring window and the kept area of every tile that runs past the crop's
  edge, and the tiles the tilerizer skipped as mostly empty (the expected
  grid against the tiles written).
- A crop fails, and its plot is left out for every arm compared, when its
  scoring window does not lie wholly inside the tiles' extent, when a
  clearance is negative, or when a skipped tile's kept area overlaps the
  scoring window. All 106 plots pass the first two at the desk; skipped
  tiles are known only at run time.

At the desk 101 plots get the full square (2,000 or 2,001 pixels a side).
Five fall short, from tile extents after snapping:

| Plot | Short on | By | Crop (px) | Scoring window to nearest crop edge |
| --- | --- | ---: | --- | ---: |
| TEAK_015 | west | 37.5 m | 1,626 × 2,001 | 48.5 m |
| TEAK_043 | west | 45.1 m | 1,550 × 2,001 | 30.9 m |
| ABBY_003 | east | 6.2 m | 1,939 × 2,000 | 79.9 m |
| ABBY_023 | west | 0.7 m | 1,994 × 2,001 | 85.4 m |
| ABBY_076 | west, along the northern 121.9 m (the tile at 551000 5068000 was not read) | 0.4 m | 2,001 × 2,001, a 4 × 1,219 px strip zero-filled | 76.0 m |

The five stay in the primary comparison; a [sensitivity](#sensitivity)
leaves them out. The 200 m follows from the presets, which tile the
resampled crop in 80 m tiles on a 20 m step from its top-left corner, fill
beyond it with 0 and drop boxes within 4 m of a tile's edge. On a full
square the scoring window lies 76 to 124 m (tower) or 86 to 114 m
(distributed) from the west and north edges. For all 106 crops, the short
ones included, no tile reaching past the crop's edge can keep a box centred
in the scoring window (smallest clearance 5.0 m, TEAK_043, recomputed per
crop at run time), and each window
point lies in the kept area of at least two tiles of imagery along each
axis. Each preset places 121 tiles on a full crop, 88 to 121 on a short one.
Amendment 8 corrects the tile counts (88 on a full crop, 64 to 88 on a short
one) and the description of the layout; clearance and cover are unchanged.

**Canopy model**: as in both imagery arms, `plot_chm()` rasterizes the
plot's native normalized frozen clip with `lidR::rasterize_canopy(las,
res = 0.5, algorithm = lidR::p2r())`; a plot without one is skipped and
reported.

## From boxes to tree tops

Both imagery arms reduce each box or polygon to its centre, keep those
within the core half-width plus 4 m of the centroid in x and y, read the
apex height there from the canopy model with a 2.0 m floor where it has no
value (`boxes_to_dets()`), and call `score_plot()` with tolerance 4 m and
the nominal core. The CanopyRS arm calls the same functions:

1. `infer.py -c <preset copy> -i <crop> -o <attempt folder>` per crop and
   detector; the final GeoPackage (`canopyrs/engine/pipeline.py` lines 479
   to 484) holds the aggregated boxes in the crop's coordinates.
2. Each box's centre is cached per plot as `x, y, score, w_m, h_m` (the
   DeepForest cache's columns) under `canopyrs_multi_boxes/` or
   `canopyrs_selvabox_boxes/`; no box gives a header-only file, zero
   detections, a valid result.
3. `boxes_to_dets(bp, chm)` with no score floor on the boxes within the core
   half-width plus 4 m, then `score_plot()` with the DeepForest arm's
   arguments (4 m, nominal core, default greedy matcher and height gate).
4. One row per plot with the DeepForest arm's columns, detector
   `canopyrs_multi` or `canopyrs_selvabox`, rung `rgb`, in
   `canopyrs_<variant>_results.csv`, stamped by `frozen_results_stamp()`.

## Diagnostics of the detector stage

DINO returns exactly 300 boxes per 80 m tile; at the densest ABBY and WREF
plots the DeepForest arm's core detections reach 400 to 464 per 6,400 m², so
the cap may bind. With 0.75 overlap each point lies in 16 tiles, so
near-duplicates overlapping by less than the NMS threshold survive. No
setting changes; two descriptive diagnostics are reported per site and
detector from output the pipeline already saves:

- **Cap**: read from the detector component's own GeoPackage, the
  `…_infernotaggregated.gpkg` in the output folder `1_detector/`
  (`canopyrs/engine/components/detector.py` lines 158 and 159, written by
  `canopyrs/engine/pipeline.py` lines 290, 291 and 486 to 495 into the
  folder of line 89), never from the file of the same suffix in
  `2_aggregator/`, which is written after the edge band
  (`geodataset/aggregator/aggregator.py` lines 71 to 76). The detector
  component drops invalid or empty boxes before saving (`detector.py` lines
  149 and 150), so a tile can hold fewer than 300. The cap bound on a tile
  when its lowest saved detector score is at or above the preset's score
  threshold. Reported: tiles, boxes per tile, and tiles where the cap bound.
- **Near-duplicates**: in the final GeoPackage, pairs of boxes with centres
  less than 1 m apart, over the crop and within the scoring window.

## Checks before any result is read

A failed check stops the analysis; it is recorded, its input put right
without changing any setting, and the affected step run again.

1. **Upstream code**: in the container, `git rev-parse HEAD` gives the pinned
   commits of CanopyRS, detrex and detectron2, each with an empty
   `git status --porcelain`; geodataset, which pip installs from the tag in
   `pyproject.toml` line 21, records commit
   `423b649d65a64c898bfeeb937996e01050e739c8` in the `vcs_info` of its
   installed `direct_url.json`.
2. **Benchmark code**: for every file under `scripts/` at commit `53e4d92`,
   `git hash-object` of the file on disk equals `git rev-parse
   53e4d92:<file>`. This compares what will run, not what is committed, and
   covers the libraries the listed files source (among them
   `neon_reference_support_lib.R`, `site_extension_lib.R`, `io_bridge.R`,
   `census_support_lib.R`, `bootstrap.R` and `repo_paths.R`). Any other file
   under `scripts/` must be the arm's own, committed and listed in the run
   manifest. A difference stops the run until reviewed and amended.
3. **Weights**: the inventory check passes; each `model_best.pth` has the
   recorded size and SHA-256 and passes the opcode scan before loading.
   Since amendment 1 the scan's layout check applies to the published files,
   and the whole scan and the restricted load to the re-saved files that
   upstream reads.
4. **Configuration copies**: each differs from its upstream file in the one
   line named above.
5. **Imagery**: each tile's path, size and modification time equal the
   entries `neon_file_signature()` wrote into the two imagery arms'
   `coordinate_manifest.json`. Those hold no content hash, so identity with
   what DeepForest read rests on them; each tile's SHA-256 is recorded.
6. **Crops** have the format above, lie on the tiles' 0.1 m grid, equal the
   tiles' pixels where there is imagery, have a complete record and do not
   fail by the rule above.
7. **Stored imagery results**, read unchanged and not re-run, SHA-256
   recorded, `.frozen` stamps naming the clip manifest above and population
   `adopted`. Over 106 plots DeepForest sums to 2,525 reference stems, 1,376
   true positives, 3,241 core detections and 1,263 matched core detections
   (recall 0.545, precision 0.390, F1 0.454), Detectree2 to 2,525, 781, 1,578
   and 687 (0.309, 0.435, 0.362).
8. **DeepForest weights**: the inventory check confirms revision `cc21436`
   still lists `model.safetensors` with the SHA-256 of
   `docs/model-provenance.json` line 43, and reports where `main` points.
9. **Reference counts**, a step of this analysis since `equal_set_guard()`
   checks only that each arm has each cell: per cell, `n_ref`, the
   crown-class counts and the height-band counts are identical across the
   four arms, and `n_ref` equals the plot's count of `adopted` stems in the
   sealed root's `population_stems.csv`, as `load_part()` in
   `scripts/master_tables.R` (lines 48, 49 and 115 to 118) checks each paper
   arm.
10. **Sealed root**: the clip manifest's SHA-256 is the value above and the
    results' stamps record it.
11. **Paper runs untouched**: a listing of their job directory with sizes and
    modification times is identical before and after the run.

## Comparisons

All use the native rung, the 4 m radius, the nominal core and the master
tables' paired plot bootstrap: 1,000 resamples of plots within each site,
shared by every arm (`mt_plot_weights()` with seed 20261002,
`mt_boot_scores()`, `mt_contrast()`), on the plots all four imagery arms
scored, pooling summed counts.

### Primary

F1 of the multi-dataset detector minus F1 of DeepForest, and F1 of the
SelvaBox-only detector minus F1 of DeepForest, five sites. Each is read on
its own: a 95% percentile interval wholly above zero reads "higher", wholly
below "lower", otherwise "no measurable difference". No adjustment is made
for there being two. The primary reading needs a common support of at least
101 of the 106 plots; with fewer, all results are descriptive.

### Secondary

Reported with intervals and no reading beyond the numbers:

1. Each CanopyRS detector minus Detectree2 in F1.
2. Recall, precision and core detections (also per reference stem) of all
   four arms; each CanopyRS detector minus DeepForest in recall and
   precision.
3. Recall by crown class (dominant, codominant, intermediate, suppressed,
   overstory, understory) from `mt_stratum_rows()`; each CanopyRS detector
   minus DeepForest in overstory and understory recall.
4. California (SJER, SOAP, TEAK: 43 plots, 662 stems) and Washington (WREF,
   ABBY: 63 plots, 1,863 stems): F1 of each arm, each CanopyRS detector's
   lead over DeepForest per region and the difference of the regions' leads
   (`mt_region_leads()`).
5. Sites whose imagery was in the multi-dataset detector's training data
   (SJER, TEAK: 25 plots, 431 stems) against the others (SOAP, WREF, ABBY:
   81 plots, 2,094 stems), as in item 4. DeepForest's hand-annotated data
   include the same two sites; the repository names only these two of its
   six hand-annotated sites and none of its pretraining sites, so whether it
   has seen the other three is not established
   ([results page](../results/canopyrs-arm-results.md)). The groups separate
   sites the multi-dataset detector has seen from sites it has not, not so
   for DeepForest, and differ in forest type, so the contrast cannot
   separate training exposure from stand structure.
6. Chance-corrected F1 with the paper's shifted-copy null, as
   `scripts/paper_sensitivity.R MODE=null` computes it (lines 149 to 152 and
   209 to 220): each scoring window's detections shifted together by 200
   random offsets of at least 8 m, wrapped at the window's edges
   (`null_offset()`, `shift_detections()`), seeds
   `seed_for(site, plot, "null")` plus the draw number, the same offsets for
   every arm; null F1 from mean counts; corrected F1 = (F1 − null F1) /
   (1 − null F1). **First**, before any restriction of support, the null of
   DeepForest and Detectree2 is recomputed on all 106 plots from their
   stored boxes: each plot's mean counts must equal its row in the paper
   runs' `sensitivity/null_cells.csv` to within 1e-6 (means of 200 integer
   counts are multiples of 0.005, read back from text), and the sums the
   paper's to the same tolerance: DeepForest
   2,525 reference stems, 3,197.255 core detections, 1,008.315 true
   positives, 890.975 matched core detections; Detectree2 2,525, 1,544.345,
   551.995, 479.900; otherwise corrected results are not read. Then the four
   arms' nulls on the common support give each CanopyRS detector's corrected
   lead over DeepForest with its paired interval.

### Sensitivity

The primary contrasts and secondary item 1 are repeated without the five
short-crop plots (TEAK_015, TEAK_043, ABBY_003, ABBY_023, ABBY_076): 101
plots, 2,388 stems, reported beside the primary result.

## Failures, re-runs and repeatability

- Every attempt on a crop writes to a fresh output folder; every attempt,
  folder and log goes into the run manifest. A failed attempt (an error, or
  no final GeoPackage) is retried once with the same inputs and settings; a
  plot whose first attempt succeeded is never re-run, except for the declared
  repeatability pass below, which is never scored; a plot that fails twice
  leaves the common support of every arm. Failures are reported per site and
  detector. No setting changes after any output has been seen.
- **Repeatability**: each detector runs a second, unscored pass on the two
  adopted plots with the most reference stems at each site (`n_core_dbh10`
  of the sealed root's `population.csv`): SJER_050 (22), SJER_053 (9),
  SOAP_031 (34), SOAP_048 (31), TEAK_044 (73), TEAK_046 (43), WREF_002 (69),
  WREF_080 (67), ABBY_067 (66) and ABBY_062 (59). The first pass is scored.
  Boxes of the two passes are paired one to one by `greedy_match()` on their
  centres, tolerance 1 m, no height gate. Reported per plot: boxes per
  pass, pairs, unpaired boxes per pass, and the largest and 95th-percentile
  centre distance of the pairs.

## Environment plan

Nothing in this plan was tested.

**Upstream requirements** (`docs/getting-started/installation.md` lines 9 to
51; `pyproject.toml` lines 15 to 41): Linux, Python 3.10, CUDA 12.6, PyTorch
2.7.1 and torchvision 0.22.1, GDAL 3.6.2 from conda-forge, the detrex fork
and its detectron2 submodule built from source with `--no-build-isolation`
(C++ and CUDA extensions, DINO's deformable attention among them,
`detrex/setup.py` lines 83 to 136), and pins including `setuptools<=70.0.0`,
`GDAL>=3.0.0,<=3.8.0`, rasterio 1.3.7, numpy below 2, geodataset at tag
`v0.6.5`, `sam2` 0.4.1 and an open-ended `transformers>=4.47.1`.

### Container plan

1. Base `pytorch/pytorch:2.7.1-cuda12.8-cudnn9-devel` pulled by the digest
   Docker Hub listed on 7 December 2026,
   `sha256:3d614dfd422b7e43647491cbf07d6acc516c032fc49c594a94afdebd52552fb9`:
   upstream's PyTorch, built with CUDA 12.8, which the RTX 5090 (compute
   capability 12.0) needs, as the repository's other GPU images do
   (`gpu/minkowski-sm120/Dockerfile` lines 1 to 10). A Python other than
   3.10 is recorded, not changed.
2. GDAL from conda-forge; CanopyRS and its submodules at the pinned commits;
   detectron2 and detrex built with `TORCH_CUDA_ARCH_LIST="12.0"` and
   `FORCE_CUDA=1`; `sam2` with `SAM2_BUILD_CUDA=0`; `pip freeze` and
   `conda list` committed under `gpu/canopyrs-sm120/`. Weights downloaded
   once, outside the container, at the pinned revision. Amendment 3 drops
   conda-forge's GDAL; amendment 4 installs geodataset from a clone.
3. The container runs as a non-root user without the host home directory or
   any credentials, with `--network none`, `HF_HUB_OFFLINE=1`,
   `WANDB_MODE=disabled`, `--shm-size=8g` (the detector's data loader runs
   three worker processes, `canopyrs/engine/models/detector/detector_base.py`
   lines 50 to 52, and the default 64 MB of `/dev/shm` can stall them; the
   SegmentAnyTree arm uses 8 GB, `gpu/segmentanytree-sm120/README.md` line
   71) and a memory limit. Crops and weights are read-only; the output
   folder is the only writable mount. Bind mounts have come up empty for
   containers started from background sessions on this workstation; then
   files are copied in and out with `docker cp`, as
   `gpu/run_sat_radius_check.sh` (lines 40 to 45) does, and the SHA-256
   checks of weights and crops run inside the container after the copy.
4. **Checkpoint scan.** CanopyRS loads the checkpoints with
   `torch.load(..., weights_only=False)`
   (`canopyrs/engine/models/detector/detectron2_infer.py` lines 7 to 17),
   which runs code the pickle names; the hash shows only that the file is the
   one published. Before loading, a file that is not a plain PyTorch zip
   archive or that holds TorchScript is refused, and every pickle in the
   archive is read with Python's `pickletools`, without executing it. The
   scan refuses the extension-registry opcodes (`EXT1`, `EXT2`, `EXT4`) and
   any `STACK_GLOBAL` whose module and name are not strings pushed, or
   fetched from the memo, just before it; it resolves every `GLOBAL`,
   `STACK_GLOBAL` and `INST` to a module and name, and refuses any outside
   this list. The first nine are those of the repository's ForestMamba
   checkpoint check (`gpu/forestmamba-sm120/fm_checkpoint.py` lines 18 to
   23); the storage types are the names PyTorch's zip format records for each
   tensor's storage:

   - `torch._utils._rebuild_tensor_v2`; `collections.OrderedDict`;
     `_codecs.encode`;
   - `numpy.dtype`; `numpy.ndarray`; `numpy.core.multiarray._reconstruct`;
     `numpy.core.multiarray.scalar`; `numpy._core.multiarray._reconstruct`;
     `numpy._core.multiarray.scalar`;
   - `torch.FloatStorage`, `torch.HalfStorage`, `torch.BFloat16Storage`,
     `torch.DoubleStorage`, `torch.LongStorage`, `torch.IntStorage`,
     `torch.ShortStorage`, `torch.CharStorage`, `torch.ByteStorage`,
     `torch.BoolStorage`.

   The checkpoints are large (2.6 GB and 571 MB) and may hold optimizer or
   training state besides the weights, which can name other classes. Then
   the run stops, the names are recorded, and an amendment decides.
   Amendment 1 records the names found and the decision.
5. **Smoke test**: both detectors on the 200 m square from easting 296100 to
   296300 and northing 4100250 to 4100450 (UTM 11N) in tile
   `2021_SOAP_5_296000_4100000_image.tif`, 759 m from the nearest SOAP plot
   centroid of any population. It checks that boxes come back in that
   coordinate system and in metres, and scores nothing. It counts as a
   detector run and freezes this protocol.
6. **Run manifest**: base digest, image ID, GPU, driver, CUDA runtime,
   PyTorch version and TensorFloat-32 flags, the four commits and
   geodataset's recorded commit, weights' SHA-256 and scan results, the
   versions of GDAL, setuptools and transformers, crop records,
   configuration diffs and every attempt.

### Risks

- **CUDA extensions on the RTX 5090.** This repository has built detectron2
  only for the CPU, for the Detectree2 arm
  ([RGB-LiDAR comparison](../results/rgb-lidar-fusion-results.md#detectree2--a-second-optical-detector));
  mmcv needed C++17 for PyTorch 2.7's headers
  (`gpu/forestformer3d-sm120/build_mmcv.sh` lines 5, 6 and 15); the detrex
  fork's pinned commit is titled "support for pytorch 2.7.1". If the builds
  fail the run stops; DINO on the CPU would need its device setting changed
  (`dino_r50.py` line 109; `dino_swin_large_384_4scale_36ep.py` lines 25 and
  26, under `detrex/projects/dino/configs/`), an amendment.
- **Two GDAL installations**: conda's GDAL and the one inside the rasterio
  1.3.7 wheel can load different libraries into one process. Both versions
  are recorded, and a crop read through each must give identical pixels.
  Amendment 3 leaves only the wheel's GDAL; the pixel check against the
  host's reader passed.
- **setuptools downgrade**: `setuptools<=70.0.0` downgrades the base image's
  setuptools, which detectron2 and detrex then build against.
- **Unpinned transformers**: the newest at build time. CanopyRS imports every
  model module at start-up and tolerates only an `ImportError`
  (`canopyrs/engine/models/__init__.py` lines 19 to 22), so missing SAM 3
  classes (`canopyrs/engine/models/segmenter/sam3.py` line 7) are skipped and
  any other import error stops the run.
- **CUDA 12.8 and old pins**: kernels differ from the authors' CUDA 12.6
  build; the old pins may lack wheels for the base image's Python.
- **Shared GPU**: the Swin-L presets need about 10 GB
  (`docs/user-guide/presets.md` line 30); the card is in use elsewhere.
- **Repeatability** on the GPU, measured on the ten repeat plots.
- **Resolution**: the multi-dataset preset resamples to 4.5 cm, inside the
  2.3 to 11.7 cm at which training showed it NEON imagery (SelvaBox paper,
  version 2, Table 19); the SelvaBox-only preset resamples to 6 cm, its one
  training GSD, on drone imagery.

## Outputs and records

The run writes only under a new job directory, `work/canopyrs_arm/run`,
with byte-identical copies of each site's `ground_truth_stems.csv` and
`plot_centroids.csv`, the paper runs' sealed root via `FROZEN_ROOT=`, and
tiles, stored results and null outputs read in place. After the run the
[status page](../results/canopyrs-arm-results.md) gets the results; the
[detector table](../results/detector-table.md) and the five-site section of
the [cross-model benchmark](../results/model-benchmark-results.md) get both
detectors, marked outside the paper's twelve, with training data and
in-domain sites; `docs/model-provenance.json` gets their image ID, commits
and hashes; and the README row changes from declared to run.

## What this protocol does not check

That each `model_best.pth` came from the run its published configuration
describes; anything about the detectors' behaviour; whether the container
builds; and which MillionTrees sources form its out-of-distribution split.

## Amendments before the run

The reviews of 7 December 2026 are folded into the text above, which no run
had used. The amendments below were made on 8 December 2026, in the first
phase of the run and, for the seventh, at the start of the second, before any
detector ran (the smoke test included). None changes a detector setting or a
rule of the comparison.

1. **The checkpoints reach upstream's loader as re-saved weights.** The scan
   refused both published files: their pickles name nine globals outside the
   allowlist, `__builtin__.dict`, `__builtin__.list` and `__builtin__.long`
   (`builtins.dict`, `builtins.list` and `builtins.int` once mapped),
   `collections.defaultdict`, `omegaconf.base.ContainerMetadata`,
   `omegaconf.base.Metadata`, `omegaconf.listconfig.ListConfig`,
   `omegaconf.nodes.AnyNode` and `typing.Any`, all in the `trainer` entry
   (optimizer and grad-scaler state). The `model` entry uses allowlisted names
   only. The allowlist is not extended, and the published files are never
   passed to `torch.load`. Instead `gpu/canopyrs-sm120/extract_model.py`
   reads each file with a restricted unpickler that admits the allowlist and
   turns every other name into an inert stub, never imported; keeps only
   `model`; rebuilds its tensors from the archive's storage records
   (`data/<n>`); saves them alone as `{'model': …}`; loads the new file with
   `weights_only=True`; and compares every tensor's bytes with the same view
   taken from the original record. Results: SelvaBox-only, 634 of 634 tensors
   identical, new file 194,300,811 bytes, SHA-256
   `96f75c83525ab69a14e5a67eb569aa89e2d14a5195ccb43a90da5ac12698fd71`;
   multi-dataset, 730 of 730, 880,623,339 bytes,
   `9dd9563d7878ceb4030a9f6292f9de5fd75374032ea8b0d0ee56e8bb2a174882`.
   `load_check.py` (the restricted load) passes on both new files, which hold
   `model` only, and both pass the static scan. Upstream's loader reads only
   `model`: fvcore's `Checkpointer.load` restores the checkpointables it is
   given, and at inference it is given none
   (`canopyrs/engine/models/detector/detectron2_infer.py` line 70), so
   dropping `iteration` and `trainer` changes no weight. Line 3 of each
   configuration copy now names the new file, `model_only.pth`.
2. **The static scan is hardened** after a security review. It requires the
   zip signature at offset 0 and the end record at the file's end, refuses
   duplicate, overlapping and compressed members and any layout other than
   PyTorch's, and reads every pickle by its zip entry.
3. **No GDAL Python bindings.** Conda-forge's `gdal` 3.6.2 cannot be
   installed into the base image's environment: its `libgdal` needs ICU 70,
   the image's conda solver ICU 75 or later. No CanopyRS or geodataset module
   imports the bindings: a search of `/opt/CanopyRS` and `/opt/geodataset` in
   the image for `from osgeo` and `import gdal` finds none. Rasters are read
   through the GDAL 3.6.4 inside the rasterio 1.3.7 wheel. The smoke crop read
   through that reader and through the host's rasterio 1.3.9 (GDAL 3.8.4)
   gives identical pixels (SHA-256 of the array
   `58ff468e943b7a0bc6e43194679675f1918238ae478e781ce34a995eca27d079`).
   `pip check` reports CanopyRS's unmet `gdal` requirement and the `iopath`
   conflict upstream's guide expects.
4. **geodataset comes from a clone** at `423b649`, not from pip's tag. Check
   1 for it becomes the clone's `git rev-parse HEAD` and an empty status,
   both verified during the build, with pip recording
   `geodataset @ file:///opt/geodataset`.
5. **Build and versions.** detectron2 and detrex were compiled with four
   jobs, for the workstation's memory, in a build capped at 16 GB. The base
   image carries Python 3.11.13, not the recommended 3.10. Upstream's
   open-ended pins resolved to pandas 3.0.6 and transformers 5.27.0; pandas is
   not pinned lower, because the import test's GeoPackage round trip through
   geopandas 1.0.1 passes. The version lock is
   `gpu/canopyrs-sm120/canopyrs_freeze.txt`.
6. **Crop shortfall, a clarification.** The shortfall on each side is
   measured on the crop's extent. A gap that does not cross a side is recorded
   as zero-filled pixels with their extent: at ABBY_076, 4,876 pixels over a
   0.4 m by 121.9 m strip on the west side.
7. **Tile images are removed after each attempt.** The tilerizer writes each
   tile as an uncompressed GeoTIFF (`geodataset/geodata/raster.py` lines 518
   to 524 at `423b649`, where compression is commented out): 121 tiles per
   full crop, about 1.1 GB per crop for the multi-dataset preset and 0.6 GB
   for the SelvaBox-only preset, about 200 GB for both detectors and both
   passes, against 58 GB free on the workstation's disk. After each attempt,
   once its boxes and diagnostics are extracted, the runner records each tile
   image's path, size and SHA-256 in the attempt folder's
   `tiles_removed.csv` and deletes the image. The tiles are derived from the
   crop by the preset's resampling, no later step reads them, and
   `tiles_written.csv` keeps their names and offsets for the skipped-tile
   check. The runner also appends each attempt to `attempts.csv` as it
   finishes, so a stopped run keeps its record. The image's last layer was
   rebuilt with this runner; it is
   `sha256:245c90e8e69fbf59ced47d2a78afc1a0995eca42491678a9e5afd184959908e6`.
   The first phase's import test, extraction and load checks ran on the
   previous build, which differs only in `run_canopyrs.py`.

### Amendment of 8 December 2026, after the smoke tests

The smoke tests ran on 8 December 2026 from 04:22:49 UTC, at commit
`3bee0d84e30fd9b9981958b332d1a660705c6ba5`, and froze this protocol. The
amendment below was made after them and before the full run. It records
observations and corrects a description; it changes no setting and no rule.
The decision to run both detectors unchanged is the study lead's.

8. **Smoke-test observations and the real tile layout.**
   - **The SelvaBox-only detector on the smoke square.** The detector stage
     returned 300 raw boxes on each of the 88 tiles written (26,400 boxes).
     The highest raw score is 0.278, against the preset's score threshold of
     0.4; after the edge band 738 boxes remain, the highest at 0.246, and no
     final box survives. The weights load completely: built on the CPU from
     the configuration copies and loaded with upstream's checkpointer, the
     model holds 634 of 634 keys, every tensor equal to the re-saved file
     (730 of 730 for the multi-dataset detector, whose smoke test gave 164
     boxes with scores from 0.50 to 0.93). The run proceeds with both presets
     unchanged. The reasons are the study lead's: this protocol fixes every
     setting from the upstream presets and forbids tuning on the benchmark;
     it already counts a crop without a box as a valid result with zero
     detections; and a detector trained without NEON data that finds nothing
     at its published threshold on NEON imagery is a finding this comparison
     was meant to allow. Lowering the threshold is not an amendment. The
     detector stage's raw boxes are kept for every crop (each attempt's
     `1_detector` GeoPackage and the per-plot detector-box diagnostic). No
     analysis at another threshold is declared here: any such analysis would
     be post hoc, would need its own declaration, and could never replace the
     result at the published threshold.
   - **The tile layout.** Both presets wrote 88 of the 121 tiles this
     protocol expected on the full smoke crop: 11 tile starts along columns,
     8 along rows. geodataset's `RasterTilerizer._create_tiles`
     (`geodataset/tilerize/raster_tilerizer.py` at `423b649`, lines 144 to
     256) lays tiles out as follows, on the resampled crop of W columns and H
     rows (4,445 a side at 0.045 m, 3,334 at 0.06 m), with tile size T,
     step s = int(0.25 × T) (444 and 333 px) and o = T − s:
     - **Columns** (west to east): a tile starts at every multiple of s below
       W (lines 189 and 236), so the last tiles run far past the east edge;
       on a full crop the last starts 5 px (multi-dataset) or 4 px
       (SelvaBox-only) inside it.
     - **Rows** (north to south): row 0, then each multiple of s while rows
       remain to be read into the rolling buffer of T rows (lines 175 to 215):
       a start r > 0 is used only if r + o < H. The last row of tiles
       therefore reaches the south edge and ends less than one step past it;
       further rows are never laid out. On a full crop that gives 8 rows.
     - **The mostly-empty rule** (lines 189 to 203 and 236 to 252): a tile is
       skipped when at least 75% of the pixels in its mask slice are black or
       white in all three bands. Along columns the slice is cut at the
       raster's east edge, so the share is of the tile's pixels inside the
       crop and the thin eastern tiles are kept unless their imagery is empty.
       Along rows the slice is the buffer's full T rows; for the last row of
       tiles its rows past the south edge hold rows left from the previous
       strip, not zeros, which can only lower the share.
     - **Areas of interest.** Inference puts every tile into one generated
       band, `infer` (`canopyrs/engine/config_parsers/infer_io.py` lines 18
       to 23; `canopyrs/engine/utils.py` lines 212 to 216). Generated areas of
       interest set no tile mask, so the second skip check
       (`raster_tilerizer.py` lines 289 to 295) does not run, and no global
       area of interest is given (`canopyrs/engine/components/tilerizer.py`
       lines 236 to 245), so the 10% overlap rule of
       `geodataset/aoi/aoi_generator.py` lines 58 to 64 does not apply.

     This corrects the layout described after the short-crop table and in the
     settings table, which assumed tile starts at every multiple of the step
     along both axes. Rows past the last one that reaches the south edge are
     not laid out, so a full crop gets 88 tiles, not 121, and a short one 64
     to 88. Those rows hold only tiles that run past the crop's edge, so no
     tile made wholly of imagery is lost.
   - **What it means for the checks.** The tile layout of every crop was
     recomputed with this rule before the full run
     (`scripts/canopyrs_checks.R STEP=layout`, written to the run's
     `tile_layout.csv`): 102 crops get 88 tiles per preset, two get 80, one
     72 and one 64. For all 106 crops and both presets each point of the
     scoring window lies in the kept area of at least two tiles of imagery
     along each axis (two at TEAK_043, three elsewhere), and the smallest
     clearance from a tile that runs past the crop's edge is 5.008 m
     (multi-dataset) and 5.009 m (SelvaBox-only), at TEAK_043, as declared;
     neither changed for any crop. At run time the clearance and skipped-tile
     checks use the tiles actually written (`tiles_written.csv`) against
     this layout: a tile missing from it is one the mostly-empty rule
     skipped, and the plot fails if that tile's kept area overlaps the
     scoring window.
