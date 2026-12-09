# Hainan Bawangling crown masks: comparison of methods

**Status on 8 December 2026: run and scored, once, as declared.** The
comparison is declared in
[Amendment 2](../docs/hainan-mask-audit-protocol.md#amendment-2-the-comparison-of-methods)
of the [admission protocol](../docs/hainan-mask-audit-protocol.md), which
follows the [admission audit](hainan-mask-audit-results.md). Its open points
were decided
([decisions](../docs/hainan-mask-audit-protocol.md#decisions-on-the-open-points))
and it was corrected after two independent reviews
([rulings](../docs/hainan-mask-audit-protocol.md#correction-of-8-december-2026-the-independent-reviews-rulings),
[second review](../docs/hainan-mask-audit-protocol.md#correction-of-8-december-2026-the-second-review)),
all on 8 December 2026 and before any method ran. An independent review of
these results is to follow.

The study compares the benchmark's point segmenters with the release's manual
labels (`gt_tree_id`) on six one-hectare plots of drone laser scanning in
tropical montane forest. A crown mask is the set of points that belong to one
tree. The manual labels are the only reference; the predictions bundled with
the release are a separate row, never a method of the benchmark; field stems
play no part. Nothing here is pooled with the benchmark's sites. The methods
are SegmentAnyTree and ForestFormer3D; the six that need heights above ground
are not run ([terrain source not established](#terrain-source-not-established)).

## Outcome

Against the manual labels, ForestFormer3D's pooled F1 at an overlap of 0.5
over the six plots is 0.402 (plot-resampling interval 0.313 to 0.485) and
SegmentAnyTree's is 0.311 (0.254 to 0.369). The declared contrast,
ForestFormer3D minus SegmentAnyTree in pooled F1, is +0.091 (0.042 to 0.138),
with ForestFormer3D higher on five plots and lower on one; the protocol reads
it "as a difference only if its interval excludes zero and all six plots
agree in sign, and as not established otherwise", so the difference is **not
established**. The predictions bundled with the release agree with the
manual labels far more closely (F1 0.945). The evidence leaves open why: the
closeness cannot be told apart from possible training of their model on
these plots or from a lineage shared with the labels (see below).

## Results

Every table comes from `compare_hainan_masks.R STAGE=score`, run once; its
files are under `<job>/hainan/comparison/scores/`. The primary rows apply the
instance filter (a prediction needs at least 40 points and 1.5 m of height
extent) and drop points labelled −1 from every overlap. An interval is the
95% percentile interval over 10,000 resamples of the six plots (seed
20261208). It describes how much the pooled value depends on which of these
plots are included: six plots allow only 462 distinct resamples, such
intervals are known to be too narrow with so few units, and they support no
statement about other plots, other forests or the benchmark's sites.

### Pooled over the six plots

From `pooled.csv` and `intervals.csv`; 762 scored trees.

| Row | TP | FP | FN | Precision | Recall | F1 | Coverage | Panoptic quality |
| --- | ---: | ---: | ---: | --- | --- | --- | --- | ---: |
| ForestFormer3D | 403 | 839 | 359 | 0.324 (0.236–0.410) | 0.529 (0.450–0.609) | **0.402** (0.313–0.485) | 0.510 (0.476–0.553) | 0.271 |
| SegmentAnyTree | 236 | 521 | 526 | 0.312 (0.261–0.350) | 0.310 (0.243–0.395) | **0.311** (0.254–0.369) | 0.376 (0.337–0.427) | 0.205 |
| Bundled predictions (not a method) | 713 | 34 | 49 | 0.954 (0.935–0.972) | 0.936 (0.915–0.956) | 0.945 (0.925–0.961) | 0.855 (0.835–0.874) | 0.847 |

- F1 is the primary measure; recall, precision, coverage (the mean over
  scored trees of each tree's best overlap) and panoptic quality are beside
  it. Panoptic quality is F1 times the mean overlap of the true positives
  (0.675, 0.661 and 0.896); no interval is declared for it.
- Precision describes only the predictions the labels can judge. An
  unmatched prediction that lies mostly on unlabelled points or ignored trees
  is left out (ForestFormer3D 647, SegmentAnyTree 350, bundled 95, with 30%,
  20% and 56% of their points labelled −1), and a prediction matched to an
  ignored tree counts neither way (133, 106 and 249).

### The declared contrast

From `contrast.csv` and `contrast_plots.csv`, primary rows.

| Plot | ForestFormer3D F1 | SegmentAnyTree F1 | Difference |
| --- | ---: | ---: | ---: |
| region_1 | 0.306 | 0.210 | +0.097 |
| region_2 | 0.518 | 0.338 | +0.180 |
| region_3 | 0.355 | 0.276 | +0.079 |
| region_4 | 0.233 | 0.240 | −0.007 |
| region_5 | 0.443 | 0.320 | +0.123 |
| region_6 | 0.550 | 0.449 | +0.100 |
| Pooled | 0.402 | 0.311 | +0.091 (0.042 to 0.138) |

ForestFormer3D is higher on five plots and lower on one (region_4), level on
none; the exact two-sided sign-flip p is 0.0625, where 0.031 is the smallest
six plots allow. The interval excludes zero but the plots do not all agree in
sign, so the reading is **not established**. Under the three sensitivities
below the pooled difference is +0.080 to +0.089, with region_4 lower each
time (by 0.013 to 0.023); those rows are description.

### Per plot

From `scores.csv`, primary rows: F1, with recall and precision in brackets.
Density (all points over the plot's convex hull) and relief are from the cost
stage.

| Plot | Scored trees | Points per m² | Relief (m) | ForestFormer3D | SegmentAnyTree | Bundled predictions |
| --- | ---: | ---: | ---: | --- | --- | --- |
| region_1 | 130 | 80.0 | 42.5 | 0.306 (0.392, 0.251) | 0.210 (0.185, 0.242) | 0.942 (0.931, 0.953) |
| region_2 | 169 | 106.2 | 29.6 | 0.518 (0.592, 0.461) | 0.338 (0.337, 0.339) | 0.964 (0.964, 0.964) |
| region_3 | 109 | 105.6 | 106.1 | 0.355 (0.505, 0.274) | 0.276 (0.257, 0.298) | 0.963 (0.945, 0.981) |
| region_4 | 86 | 47.3 | 89.2 | 0.233 (0.419, 0.161) | 0.240 (0.267, 0.217) | 0.960 (0.965, 0.954) |
| region_5 | 173 | 170.3 | 72.7 | 0.443 (0.532, 0.380) | 0.320 (0.306, 0.335) | 0.910 (0.902, 0.918) |
| region_6 | 95 | 20.9 | 27.8 | 0.550 (0.726, 0.442) | 0.449 (0.537, 0.386) | 0.946 (0.916, 0.978) |

### Sensitivities

From `pooled.csv`: pooled F1 under each declared variant.

| Row | Primary | −1 points kept | No instance filter | Both | Every unmatched prediction a false positive |
| --- | ---: | ---: | ---: | ---: | ---: |
| ForestFormer3D | 0.402 | 0.371 | 0.391 | 0.361 | 0.304 |
| SegmentAnyTree | 0.311 | 0.282 | 0.308 | 0.280 | 0.253 |
| Bundled predictions | 0.945 | 0.939 | 0.945 | 0.939 | 0.889 |

The filter set aside 160 of ForestFormer3D's 2,182 predictions, 28 of
SegmentAnyTree's 1,241 and none of the bundled 1,091. The last column keeps
the primary settings and counts every unmatched prediction as a false
positive, as the protocol asks to report beside the commission rule.

### Description only

These read the labels but test nothing.

**Recall by elevation half** (`halves.csv`). A tree's elevation is that of
its lowest labelled point. Each plot is split at the midpoint between the
lowest and highest elevation of its scored trees, a reading of "the lower
and upper halves of each plot's elevation" fixed before any score was
computed.

| Row | Lower half: trees | Lower half: recall | Upper half: trees | Upper half: recall |
| --- | ---: | ---: | ---: | ---: |
| ForestFormer3D | 393 | 0.545 | 369 | 0.512 |
| SegmentAnyTree | 393 | 0.318 | 369 | 0.301 |
| Bundled predictions | 393 | 0.957 | 369 | 0.913 |

The concern that ForestFormer3D's rule against instances more than 5 m above
its predicted ground would remove trees upslope finds no particular sign
here: its upper half's recall is 0.032 below the lower half's, against 0.017
for SegmentAnyTree and 0.043 for the bundled predictions (from the unrounded
recalls), and the upper half is lower in four of the six plots for each
method and in five for the bundled predictions.

**Splits and merges** (`split_summary.csv`), by the shared majority
definition: a scored tree is merged when one prediction holds more than half
of its points and of another scored tree's, split when no prediction holds
more than half but all together do, missed when all together hold at most
half.

| Row | Single | Split | Merged | Missed |
| --- | ---: | ---: | ---: | ---: |
| ForestFormer3D | 459 | 195 | 75 | 33 |
| SegmentAnyTree | 301 | 177 | 130 | 154 |
| Bundled predictions | 720 | 7 | 17 | 18 |

On these plots ForestFormer3D's errors are mostly splits: a quarter of the
scored trees are held by several predictions, none holding more than half.
Of its 839 false positives, 515 hold under a quarter of the points of their
main tree (the scored tree they share most points with), and the main tree
of 180 was matched by another prediction; for SegmentAnyTree the figures are
253 and 73 of 521. These two counts were computed after the scoring,
with the same scorer and inputs (`fp_profile.R`, `fp_profile.csv`).
SegmentAnyTree merges and misses more trees.

### What the comparison shows, and what it does not

It shows how closely each method's point masks agree with one group's manual
labels on six plots of one tropical montane forest, scored by the audit's
rules: SegmentAnyTree and ForestFormer3D agree with them far less than the
bundled predictions do, and ForestFormer3D's pooled F1 is higher than
SegmentAnyTree's by 0.09 on these plots, a difference the declared rule does
not establish. It does not show the following.

- **Other forests or plots.** Six plots of one forest; the intervals describe
  these plots only.
- **The benchmark's sites or densities.** The plots were scanned from a drone
  at 18.8 to 170.3 points per m² (all points over each plot's rectangle), far
  denser than the benchmark's airborne data at about 1 to 20.
  Nothing says how the methods would rank on airborne data, and nothing is
  pooled with the benchmark's sites.
- **Real trees.** The labels are one group's, their completeness is not
  documented, and 8.8 to 32% of each plot's points are labelled −1. A
  method can find a tree the labels lack and be charged for it only when its
  prediction lies mostly on scored trees; precision covers only what the
  labels can judge. Field stems play no part.
- **That the bundled model or ForestFormer3D is more accurate.** The release
  does not name the model behind its predictions. It supplements the
  SylvaSeg3D code, whose notice calls ForestFormer3D its direct upstream,
  and SylvaSeg3D was trained on PanTree, of which these plots are a part;
  which of the six plots, if any, were in its training is not documented, so
  the bundled predictions may be scored on their own training data. How the
  manual labelling started is not documented either. If it started from the
  output of a model of this family, the labels lean towards the bundled
  predictions and towards ForestFormer3D, and their higher agreement could
  reflect shared lineage rather than accuracy. Asking the authors is the
  repository owner's step; their answer, when it comes, is to be added
  here.
- **The six methods that need heights above ground.** Li 2012, AMS3D,
  `ptrees`, TreeisoNet, ForestMamba and Treeiso were not run, because no
  test could establish a terrain from these points (see below); the
  comparison says nothing about them.
- **A filter as strong as its name.** The instance filter measures height
  extent in elevation, so on these slopes a low fragment spread across the
  slope can pass it through the ground's rise alone; it set aside few
  predictions and changed pooled F1 by 0.011 at most.
- **Run-to-run spread.** Each method ran once, as its arm does.
  ForestFormer3D does not repeat bit for bit (on the benchmark's NEON clips a
  repeat matched at least 84% of instances), and the SegmentAnyTree image was
  rebuilt; it passed its parity check but is not the paper's image byte for
  byte.

### How the scores were made

`STAGE=score` ran once, at commit `1e72e89`, on the CPU in one R process
(13 minutes 44 seconds, peak resident memory 0.84 GB), not under the GPU lock.
Before reading any method's output it checked the release files against the
pinned list, the staged inputs' seal and the run checks. Then, plot by plot
and before reading that plot's method outputs, it reconciled the plot's
reference trees with the audit's `trees.csv` and `plots.csv`; after the last
plot it checked the totals: 5,281,405 points, 1,025 trees, 762 scored and 263
ignored. The scorer's
identities (TP + FN equals the scored trees; TP, FP, predictions left out and
predictions matched to ignored trees add up to all predictions) held on every
call, and the seal held after the stage. Its record is `score.json`.

A first run read and scored every method in memory, plot by plot, then
stopped at the check of the totals: the check compared whole numbers stored
as integers with the declared totals stored as decimals and found them
different though equal. It wrote only `reconcile.csv`, identical to the final
one, and its log; no score was written or printed. Both are kept in
`<job>/hainan/comparison/scores.superseded-1`. The check was corrected and
tested, and the stage was run again whole. The stage's intervals, contrast,
halves and split summaries were added to it before its first run, from the
declaration; the rule for the elevation halves is recorded in the
[protocol](../docs/hainan-mask-audit-protocol.md#note-of-8-december-2026-the-elevation-halves).

## What is declared

- **Methods.** SegmentAnyTree and ForestFormer3D, run with their arms'
  images, checkpoints and entry points under the studies' container flags,
  SegmentAnyTree only after its rebuilt image passes the parity check and
  this study's plumbing run, ForestFormer3D after a smoke run. Li 2012,
  AMS3D, `ptrees`, TreeisoNet, ForestMamba and Treeiso are not run: terrain
  source not established.
- **Scoring.** The audit's rules, unchanged: every point of the plot is
  scored; reference trees with at least 100 points and no point within 1 m of
  the plot's edge are scored, the others ignored; predictions are matched one
  to one with scored and ignored trees by descending IoU with a gate of 0.5;
  a match with an ignored tree counts for nothing; an unmatched prediction is
  a false positive only when more than half of its points lie on scored
  trees, and is otherwise left out and reported. Coverage is limited to
  scored trees. Predictions under 40 points or 1.5 m of height extent are
  unassigned first (the primary; unfiltered is a sensitivity).
- **Measures.** F1 at IoU 0.5 (primary; 0 when there is no true positive),
  precision, recall, segmentation quality, panoptic quality and coverage, per
  plot and pooled over plots by summing counts; paired differences between
  methods over plots, with a whole-plot bootstrap interval of 10,000 draws
  and an exact sign-flip test. Precision describes only the predictions the
  labels can judge.
- **Checks.** File hashes and the sealed inputs' manifest before anything is
  read; the scorer's trees reconciled with the audit's 5,281,405 points,
  1,025 trees, 762 scored and 263 ignored; each output joined by `src_index`
  with no row twice; the scorer's totals adding up.

## Decisions

All twelve open points were decided as recommended on 8 December 2026; the
amendment's notes give each with its options and reason. Two reviews then
changed what the decisions carried. The SegmentAnyTree decision carried less
than the recommendation, not more: its first parity check compared counts
within tolerances. It is now one procedure for this study and the TEMPL
comparison, run once before any plot of either
([sat_parity_check.R](../scripts/sat_parity_check.R)):

- (a) the checkpoint's SHA-256 inside the rebuilt image equals the
  repository's record;
- (b) SJER_046 at native density through `run_segmentanytree.py` with the
  studies' container flags, run twice, each identical to the paper's stored
  labels up to renumbering (234 instances in the clip);
- (c) FGI-EMIT development plot 1001's stored input, unchanged, through the
  row-exact route, identical to its stored prediction up to renumbering (made
  by the image the NEON arm used; three stored copies are byte-identical),
  with one label per row.

The image passes only if all three hold; the record with its ID is written
to `work/sat_parity/segmentanytree_parity.json` under the repository's own
work directory, and both studies' runners check it. This study's plumbing
run (SJER_046 staged as Hainan stages a plot, matched to (b) on rows whose
coordinates are unique in both outputs) then decides whether SegmentAnyTree
runs here. If dropping `--ipc=host` breaks SegmentAnyTree's clustering pool,
it goes back to the protocol's author. Short of identity it runs in neither
study and no other contrast is substituted. The image was rebuilt and
passed both on 8 December 2026 ([runs](#runs-of-8-december-2026)).

ForestFormer3D has a smoke run first: SJER_046 through its own entry point
with the studies' flags, one label per input row, and its partition compared
with the stored labels. ForestFormer3D does not repeat bit for bit, so the
threshold is a share of at least 0.80 of instances matched one to one at an
IoU of 0.5 and an instance count within 10%. Between the paper's stored run
and its stored repeat, the 106 native cells gave at least 0.842 and at most
7.0% (SJER_046: 0.949 and 1.5%).

The primary measure stays F1 at IoU 0.5, for comparability with the FGI-EMIT
development comparison; the earlier reason, that the release labels every
tree, was withdrawn, since the audit found the labels' completeness
undocumented.

## Terrain source not established

The six methods that need heights above ground or a ground class (Li 2012,
AMS3D, `ptrees`, TreeisoNet, ForestMamba and Treeiso) are not run on these
plots, and the terrain test is not run. The release holds no ground class and
few ground returns, and the synthetic evidence shows that neither a
label-free test nor a test that reads the labels can establish that a terrain
derived from the points is right on these plots. The ruling was made before
any ground filter ran on a plot, so it is blind to any outcome there. A
future release with a ground class could change it.

What was tried, on synthetic plots only
([hainan_terrain_synthetic.R](../scripts/hainan_terrain_synthetic.R); the
tables are in the protocol's corrections):

- **Criteria from the points alone.** Coverage of ground points, points below
  the surface and a plausible canopy height pass plots whose cloth rests on
  an understorey 1 to 3 m above ground where no ground return lies beneath,
  with the terrain 1.8 to 2.0 m too high at the 95th percentile. A stability
  criterion against a second run of the filter could not separate those
  plots from correct terrain with any of six second runs: at a cloth of 1 m
  the filter itself fails on steep ground (it found 11.0% of the ground at
  31 degrees), and the other runs either agree with the first everywhere or
  differ by similar amounts in both cases.
- **A criterion reading the labels.** The height of each scored tree's lowest
  labelled point above the terrain separates correct terrain from a cloth on
  understorey when stems are labelled down to the ground, but the second
  review showed where it fails: when the labels and the ground share the
  same occlusion (stems labelled from 1.5 m, no ground return) each tree's
  lowest labelled point becomes a vertex of the cloth, and a terrain 1.5 m
  too high is admitted; correct terrain is rejected when stems are labelled
  from 0.5 m up, and on slopes where low branches lie downslope of the stem.
  No check using the labels alone can tell "the labels reach the stem base"
  from "the terrain is right".

The terrain code and its tests stay in the repository as the record of what
was tried. The driver refuses its terrain, height-copy and CPU stages.

## Runs of 8 December 2026

Every run was made one container at a time under the lock shared by the two
mask comparisons, with the GPU idle before it (the desktop's 310 MiB) and
under the studies' container rules: the calling user, no network, a 16 GB
memory cap with no swap, an 8 GB `/dev/shm` without `--ipc=host`, and
read-only mounts except the run's own output directory. The staged inputs'
seal was checked before and after each method's runs. Nothing was tuned on
these plots.

### The SegmentAnyTree image and its parity check

The image of the benchmark runs is no longer on the machine, so it was
rebuilt from the same build files at the pinned SegmentAnyTree commit
(`sat-sm120:2026-12-08`, image ID beginning `e6b0b5fd`). The
[build record](../gpu/segmentanytree-sm120/build-record-2026-12-08.md) lists
its inputs and deviations, and says that it is not the paper's image byte
for byte. The parity check
([sat_parity_check.R](../scripts/sat_parity_check.R)) passed every part:

| Part | Input | Seconds | Result |
| --- | --- | ---: | --- |
| (a) | the checkpoint inside the image | 2 | SHA-256 `0b4d74b4…5dd803a`, the declared value |
| (b), first run | SJER_046 at native density, through the arm's own entry point | 462 | identical to the stored labels up to renumbering: 165,344 rows with identical coordinates, 234 of 234 instances matched |
| (b), second run | the same | 455 | identical, as the first run |
| (c) | FGI-EMIT plot 1001's stored input, through the row-exact route | 126 | identical to the stored predictions: 2,946,895 rows, one label per row, 112 of 112 instances matched |

The first evaluation of these outputs recorded a failure, because its parser
read only the first line of part (a)'s log and the image prints a banner
before the checksum. In order (UTC): part (a) finished at 12:19:26; the
parser's fix was committed at 12:20:14 while the parity process, which had
loaded the old code, ran on; its evaluation at 12:36:54 failed on the banner
line; and the re-evaluation of the same outputs at 12:40:14 passed. When the
fix was made, part (a)'s log, showing the expected checksum after the banner,
had been read, and the outcomes of parts (b) and (c) were not known. No run
was repeated, and both records are kept. This
study's plumbing run (SJER_046 staged as the plots are, through the
row-exact route) gave one label per row and part (b)'s partition on all
165,324 rows whose coordinates are unique in both outputs (437 s).

### The ForestFormer3D smoke run

SJER_046, run with the arm's image (ID beginning `fd60f5cd`) and checkpoint
(`epoch_3000_fix.pth`) under the studies' rules, gave 135 instances against
the stored run's 134 (a change of 0.7%, where at most 10% is allowed) and
matched 132 of them (a share of 0.978, where at least 0.80 is required), with
one label per input row. It passed (105 s).

### The runs on the six plots

| Plot | Method | Status | Seconds | Container peak (MiB) | Anonymous and shared memory (MiB) | GPU peak, whole card (MiB) | Points | Points in an instance | Instances |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| region_1 | SegmentAnyTree | ok | 918 | 14,930 | not recorded | 1,314 | 799,994 | 615,704 | 168 |
| region_2 | SegmentAnyTree | ok | 644 | 15,124 | not recorded | 1,344 | 1,061,810 | 863,988 | 259 |
| region_3 | SegmentAnyTree | ok | 648 | 15,003 | not recorded | 1,430 | 1,055,505 | 863,798 | 161 |
| region_4 | SegmentAnyTree | ok | 613 | 14,587 | not recorded | 1,242 | 473,216 | 288,195 | 173 |
| region_5 | SegmentAnyTree | ok | 725 | 15,564 | not recorded | 1,598 | 1,703,187 | 1,154,951 | 233 |
| region_6 | SegmentAnyTree | ok | 502 | 13,300 | not recorded | 1,194 | 187,693 | 128,293 | 247 |
| region_1 | ForestFormer3D | ok | 186 | 2,469 | 2,259 | 3,458 | 799,994 | 654,978 | 365 |
| region_2 | ForestFormer3D | ok | 215 | 2,725 | 2,600 | 3,630 | 1,061,810 | 886,987 | 343 |
| region_3 | ForestFormer3D | ok | 208 | 2,680 | 2,556 | 4,138 | 1,055,505 | 816,945 | 365 |
| region_4 | ForestFormer3D | ok | 144 | 2,235 | 2,160 | 2,706 | 473,216 | 375,343 | 399 |
| region_5 | ForestFormer3D | ok | 316 | 3,325 | 3,126 | 5,944 | 1,703,187 | 1,354,157 | 371 |
| region_6 | ForestFormer3D | ok | 113 | 2,013 | 1,935 | 1,774 | 187,693 | 156,139 | 339 |

- **Seconds** run from the container's start to its exit, reading and
  writing the files included.
- **Container peak** is the peak its memory control group recorded, which
  counts page cache as well as the processes' own memory; the cap is 16,384
  MiB. SegmentAnyTree came within 820 MiB of it (region_5). The parity cell,
  a cloud a tenth as large, peaked at 12,476 MiB, so much of this is likely
  page cache, which the kernel reclaims at the cap rather than stopping the
  run. The memory that cannot be reclaimed without swap (anonymous and
  shared memory, `/dev/shm` among it) was recorded from the ForestFormer3D
  runs on; for SegmentAnyTree it was not, so its true margin is not known.
  Every run completed.
- **GPU peak** is the memory in use on the whole card, polled every 2 s, the
  desktop's 310 MiB included; a peak shorter than the interval is missed.
- **Instances** are counted before the declared instance filter; points not
  in an instance are those the method left unassigned.

The check stage (`STAGE=check`, which reads no labels) found that every
output gives one label to each source point of its plot, with none missing,
`src_index` and the method's row counter (`sat_row`, `ff3d_row`) in
agreement and coordinates unchanged; that ForestFormer3D's outputs pass its
whole-scene check; that each output hashes as its receipt recorded; and that
each method's six runs used one image, one checkpoint and one set of driver
files. The staged inputs were unchanged after both methods' runs.

Against the estimates, SegmentAnyTree took 67 minutes for the six plots
(estimate 51, range 38 to 76), with region_1 above its plot's range (918 s
against at most 774). ForestFormer3D took 20 minutes (estimate 32, range 16
to 63). GPU memory stayed within the estimates.

Not planned:

- **The SegmentAnyTree stage ended with an R parse error** after its last
  run and the seal check. R reads a script one expression at a time, and
  the script had been edited while it ran (the check stage was added); when
  the run function returned, R read on at its old position in the changed
  file. Every run, its receipt and the seal check had finished, and nothing
  was changed. The drivers now end the process in the same expression as the
  run.
- **The first check of ForestFormer3D's outputs failed**, because the driver
  did not load the function of the whole-scene check. That was fixed, and
  the check was run again on the same outputs.
- **The TEMPL comparison's plumbing run** took the shared lock between this
  study's two methods, as the lock allows.

## Costs

Measured on 8 December 2026 by `compare_hainan_masks.R STAGE=costs` from the
coordinates of the sealed detector inputs (their seal checked first) and of
the nine NEON clips of the benchmark's [compute-cost record](compute-cost-results.md);
no method ran. The run read 5.3 million Hainan points in 9 s with a peak of
0.5 GB. Outputs are under `<job>/hainan/comparison/costs`.

### What each method would be given

| Plot | Points | Hull (m²) | Points per m² | Relief (m) | LAZ input (MB) | PLY for SegmentAnyTree (MB) | Voxels of 0.2 m | Sliding-cylinder load (million voxels) | Fullest cylinder (voxels) | TreeisoNet blocks over 25.6 m on elevations | Treeiso vertices at 0.05 m |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| region_1 | 799,994 | 9,999 | 80.0 | 42.5 | 8.1 | 19.2 | 664,902 | 29.1 | 60,189 | 61 of 64 | 793,329 |
| region_2 | 1,061,810 | 10,000 | 106.2 | 29.6 | 11.5 | 25.5 | 757,373 | 33.2 | 68,839 | 23 of 64 | 1,039,031 |
| region_3 | 1,055,505 | 10,000 | 105.6 | 106.1 | 11.1 | 25.3 | 738,974 | 32.6 | 83,182 | 64 of 64 | 1,032,245 |
| region_4 | 473,216 | 9,999 | 47.3 | 89.2 | 4.4 | 11.4 | 397,309 | 17.5 | 45,300 | 64 of 64 | 468,121 |
| region_5 | 1,703,187 | 10,000 | 170.3 | 72.7 | 18.0 | 40.9 | 1,198,298 | 52.4 | 139,397 | 61 of 64 | 1,666,224 |
| region_6 | 187,693 | 8,970 | 20.9 | 27.8 | 1.9 | 4.5 | 174,061 | 7.7 | 21,470 | 14 of 60 | 186,983 |
| NEON clips | 45,465–173,650 | 4,900–8,100 | 9.3–21.9 | – | – | – | 44,708–157,058 | 1.9–6.9 | 9,104–33,006 | – | – |

- The sliding-cylinder load is the number of 0.2 m voxels summed over the
  cylinders of 16 m radius on a 4 m grid that ForestFormer3D and ForestMamba
  slide over a scene; it sets their run time. Their GPU memory follows the
  fullest cylinder. Hainan's largest load is 7.6 times the largest NEON clip's,
  and its fullest cylinder 4.2 times; the fullest cylinder of FGI-EMIT plot
  1001, the densest scene ForestFormer3D has run, held about 383,000.
- On absolute elevations, 14 to 64 of each plot's blocks of 12.8 m exceed the
  25.6 m that a TreeisoNet block holds at its native voxel size, so TreeisoNet
  needs heights above ground here as well as a terrain source.

### Estimates per method and plot

Wall time in minutes, central estimate with its range in brackets. The rows
of the six methods that are not run (ForestMamba, TreeisoNet, Treeiso,
Li 2012, `ptrees` and AMS3D) are kept as the record of the costs measured
before the second review's ruling:

| Method | GPU | region_1 | region_2 | region_3 | region_4 | region_5 | region_6 | Six plots | Peak GPU memory (GiB) | Peak host memory (GB) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| SegmentAnyTree | Yes | 8.6 (6.4–12.9) | 8.6 (6.4–12.9) | 8.6 (6.4–12.9) | 8.6 (6.4–12.9) | 8.6 (6.4–12.9) | 7.8 (5.8–11.7) | 51 (38–76) | 0.9–1.4 | 3.4 for the model; near 11 for the container in an earlier run |
| ForestFormer3D | Yes | 5.3 (2.6–10.6) | 6.0 (3.0–11.9) | 5.9 (2.9–11.8) | 3.5 (1.7–6.9) | 9.0 (4.5–18.1) | 1.9 (0.9–3.8) | 32 (16–63) | 1.9–4.9, up to 9.7 | about 6 |
| ForestMamba | Yes | 2.8 (1.4–8.5) | 3.2 (1.6–9.5) | 3.1 (1.6–9.3) | 1.9 (0.9–5.7) | 4.7 (2.4–14.2) | 1.1 (0.6–3.2) | 17 (8–50) | 3.1–4.9, up to 9.7 | about 6 |
| TreeisoNet | Yes | 0.1 (0.1–0.4) | 0.1 (0.1–0.4) | 0.1 (0.1–0.4) | 0.1 (0.1–0.4) | 0.1 (0.1–0.4) | 0.1 (0.1–0.4) | 1 (0.4–2.6) | 2.8 | 1.5–2.9 |
| Treeiso | No | 3.5 (2.6–7.0) | 4.6 (3.5–9.2) | 4.6 (3.4–9.1) | 2.1 (1.6–4.1) | 7.4 (5.5–14.7) | 0.8 (0.6–1.6) | 23 (17–46) | – | not recorded anywhere |
| Li 2012 | No | 0.3 (0.2–0.6) | 0.5 (0.2–1.0) | 0.5 (0.2–1.0) | 0.2 (0.1–0.3) | 0.9 (0.4–2.2) | 0.1 | 2.5 (1.3–5.2) | – | 0.3–0.9 |
| `ptrees` | No | 0.2 (0.1–0.5) | 0.4 (0.2–0.7) | 0.4 (0.2–0.7) | 0.1 (0.1–0.2) | 0.7 (0.3–1.6) | 0.1 | 1.9 (1.0–3.7) | – | 0.3–0.9 |
| AMS3D | No | 1.3 (0.3–5.5) | 2.2 (0.5–11.9) | 2.2 (0.4–11.7) | 0.5 (0.2–1.4) | 5.3 (0.7–42.5) | 0.1 | 12 (2–73) | – | 0.7–4.9 |

How each was scaled, and how far to trust it:

- **SegmentAnyTree** follows area, not points: its NEON times lie on a line
  in clip area (250 to 297 s at 4,900 m², 411 to 445 s at 8,100 m²), and the
  dense FGI-EMIT plots, with 1.6 to 5.3 million points, follow the same rate
  per m². The estimate is that line at each plot's hull area. It is the
  firmest estimate here (range ×0.75 to ×1.5).
- **ForestFormer3D and ForestMamba** follow the sliding-cylinder load: a line
  fitted to their NEON times, extrapolated 1.1 to 7.6 times beyond the NEON
  range (ranges ×0.5 to ×2 and ×0.5 to ×3). On dense FGI-EMIT plots
  ForestFormer3D took 215 to 796 s, slower per unit of load than the NEON
  line, which the upper ends cover. GPU memory is the reserved memory of
  FGI-EMIT plot 1001 in proportion to each plot's fullest cylinder, never
  below the NEON peaks; ForestMamba has no record beyond NEON clips, so it
  borrows ForestFormer3D's rule. These are the least certain GPU figures.
- **TreeisoNet** follows its blocks of 12.8 m, and its GPU peak was a constant
  2,886 MiB on NEON; on dense FGI-EMIT plots it took 4 to 7 s.
- **Treeiso** uses its FGI-EMIT rate per vertex of its 0.05 m graph (262 to
  623 s for 1.07 to 2.12 million vertices). Its memory was never recorded,
  and its graph held up to 93 million edges there, so a memory limit matters.
- **Li 2012, `ptrees` and AMS3D** scale their NEON detection times by the
  number of points with exponents 1 and 1.7 (1.7 is the growth the
  repository measured for Li 2012 at 2.25 ha); AMS3D's upper end also scales
  by density, since its kernels hold more points at higher density. No record
  of these three exists beyond 174,000 points, so the ranges are wide.
- Every estimate assumes a quiet machine like the one of the compute-cost
  record. Today another service and a long CPU job share it.

### The GPU phase

| Method | Runtime | Present on this machine | Estimated GPU time, six plots | GPU memory |
| --- | --- | --- | --- | --- |
| SegmentAnyTree | Docker image `sat-sm120-test` | No: the image of the benchmark runs is gone; it was rebuilt as `sat-sm120:2026-12-08` and passed the parity check (two runs of SJER_046 through the arm's entry point, one row-exact run of FGI-EMIT plot 1001) and this study's plumbing run of SJER_046 (see the runs) | 0.6–1.3 h (1.1 h taken) | under 1.5 GiB (1.3 GB at most, desktop included) |
| ForestFormer3D | Docker image `ff3d-sm120` (ID beginning `fd60f5cd`), checkpoint `epoch_3000_fix.pth` | Yes; a smoke run of SJER_046 comes first (passed) | 0.3–1.1 h (0.3 h taken) | 2–5 GiB, up to 10 (5.9 GB at most, desktop included) |

With the six methods not run, the GPU phase is SegmentAnyTree and
ForestFormer3D on six plots, 0.9 to 2.3 hours (1.4 at the central estimates),
plus the parity procedure and the ForestFormer3D smoke run (about 30 minutes),
the SegmentAnyTree rebuild, one container at a time, with the other service
on the card stopped (the repository owner has allowed it). A container needs
up to about 11 GB of host memory (SegmentAnyTree's earlier peak), so each
starts only with 14 GB available. No CPU method runs. The estimates of the
six methods above are kept as the record of the costs that were measured.
The model checkouts and weights are in the main checkout's `gpu/store`,
which worktrees do not hold.

## Findings that affect the runs

- **SegmentAnyTree's arm output cannot be joined to source rows.** The
  upstream merge sorts rows by coordinate, rewrites coordinates on a 1 mm
  grid and multiplies coincident points through an outer join on a text key.
  The FGI-EMIT comparison met the same problem and built a row-exact export,
  which this comparison uses.
- **The SegmentAnyTree image of the benchmark runs is no longer on the
  machine.** Rebuilding it gives a new image ID, and the decided parity check
  must pass before it runs here. The rebuilt image passed it on
  8 December 2026.
- **The vendored Treeiso has a latent defect.** `final_segs` in
  `external/treeiso/treeiso.py` uses `clusterMapU` at lines 386 and 387 and
  defines it nowhere, so a cell whose non-stem segments stay unmerged ends in
  an error, which the arm's sweep script discards. The paper's stored results
  hold no classical Treeiso file at the five NEON sites, so the paper's tables
  are not affected as far as those files show. Nothing in the sweep script is
  changed here.
- **ForestFormer3D drops instances that float above predicted ground.** In
  the pinned code an instance whose lowest point lies more than 5 m above the
  highest predicted ground point of its cylinder gets a score of 0; on steep
  plots with little ground this could remove trees upslope. Recall in each
  plot's lower and upper elevation halves is reported for every method
  ([description only](#description-only)).
- **The instance filter is weaker here than its name.** It measures a
  prediction's height extent in elevation, so on these slopes a low fragment
  spread across the slope can reach 1.5 m of extent through the ground's
  rise alone; it is nominally the FGI-EMIT development comparison's filter.
- **lidR's `last_returns = TRUE` does nothing on these files.** With return
  numbers stored as 0, every point counts as a last return without a warning;
  the test sets `last_returns = FALSE` to say so.

## The shared scorer and the run stages

The scorer is shared with the TEMPL comparison, which keeps no scorer of its
own. [mask_score_lib.R](../scripts/mask_score_lib.R) holds the
study-neutral part, without changing `score_instance_cell()`,
`panoptic_quality()` or `coverage_table()`:

- `mask_score_plot`: one method on one plot. Inputs: `pred` and `ref`, one
  integer per row (0 or missing unassigned); the scored and the ignored trees,
  which must hold every reference tree with rows; a per-row `excluded` mask,
  given explicitly and removed from both sides before anything is computed;
  the overlap switch for unlabelled rows (drop or keep); a class per scored
  tree; the 0.5 gate; the commission share; and the instance filter (minimum
  rows and height extent, judged over all of a prediction's rows). Equal IoUs
  go to the lower prediction number, then the lower tree number. Outputs:
  true positives, false positives and false negatives, matches to ignored
  trees, predictions left out with their unlabelled rows, the IoU sum of the
  true positives, coverage over scored trees, the same per class, one row
  per prediction and per tree, the full overlap table, splits and merges, and
  the sensitivity that counts every unmatched prediction as a false positive.
  F1 is 2 TP / (2 TP + FP + FN), 0 without a true positive. A scored tree
  without rows stays in every denominator as a false negative with coverage
  0.
- `mask_split_merge`: each scored tree single, split, merged or missed by the
  TEMPL amendment's majority definition.
- `mask_pool`, `mask_pool_classes`, `mask_pooled_interval` and `mask_paired`:
  pooling by summed counts over the declared plots, per class, the whole-plot
  bootstrap with declared draws and seed, and the paired comparison with its
  sign-flip test. Pooling refuses rows of several methods or variants; the
  paired comparison refuses methods scored under different settings; a draw
  whose measure is undefined stops the interval.
- It refuses inputs that would let it pass on nothing: no row, rows of
  different lengths, every row excluded, a label that is not a number, not 0,
  missing or a positive whole number in range, no scored tree or none with a
  row, a tree both scored and ignored or in neither set, a tree with two
  class rows or a scored tree without a class, a gate outside (0, 1] and a
  share outside [0, 1).

[hainan_compare_lib.R](../scripts/hainan_compare_lib.R) keeps this study's
side: `hainan_score_plot` checks the release's labels (−1 unlabelled), takes
the audit's scored trees and ignores every other tree, then calls
`mask_score_plot`; `hainan_pool`, `hainan_pooled_interval` and
`hainan_paired` apply the declared six plots, 10,000 draws and seed 20261208.
It also holds the adapters and routes back, the staging, the GPU commands and
the GPU runner (one container at a time, memory gate, shared lock, timeout,
receipts; it stops at the first failure), scoring with the bundled
predictions, the cost measures, and, as the record of what was tried, the
terrain test and the height-copy and CPU stages that the driver refuses. The
shared run helpers ([mask_run_lib.R](../scripts/mask_run_lib.R): the lock at
`work/locks/mask-comparison.lock` under the repository's own work
directory, the memory gate, the command runner and the container flags) and
the parity procedure ([sat_parity_lib.R](../scripts/sat_parity_lib.R),
[sat_parity_check.R](../scripts/sat_parity_check.R)) serve both studies.

**Tests**, last run on 8 December 2026 at the scoring's commit and after it,
none failing:

- `tests/testthat/test-mask-score-lib.R` (19 tests, 129 expectations): the
  shared scorer, including the first review's cases (the exact 0.5 tie
  between a scored and an ignored tree, F1 without a true positive, a
  commission share of exactly one half, a scored tree without rows, pooling
  of two methods, methods scored under different settings, label coercion,
  duplicate class rows, an interval over plots without a true positive), the
  caller's random state left alone, and per-class pooling's guards;
- `tests/testthat/test-hainan-compare.R` (29 tests, 214 expectations): every
  Hainan scoring rule through the shared scorer, the majority splits, and the
  terrain record;
- `tests/testthat/test-hainan-runs.R` (15 tests, 194 expectations): the
  terrain and height-copy record, the lock, the CPU record, the shared
  runner, the GPU commands and their records' preconditions, the GPU runner
  with a stand-in for docker, the staged seal before and after, the run
  checks, the refused stages, a driver edited while it runs, the driver's
  functions in a fresh process, and the scoring stage (reconciliation and
  totals, intervals, the declared contrast and its reading, elevation
  halves, split counts, one scoring only);
- `tests/testthat/test-sat-parity.R` (10 tests, 105 expectations): the
  parity comparisons, part (a)'s checksum after the image's banner, the
  plumbing rule on unique coordinates, the ForestFormer3D threshold, the
  fixed paths, the commands under the studies' flags, the waiting lock, the
  idle-GPU gate, the container and GPU memory readings, and a whole parity
  run with a stand-in for docker.

## Staged inputs

Written once on 8 December 2026 by `compare_hainan_masks.R STAGE=inputs`
(commit `d616ac7`) into `<job>/hainan/comparison/inputs`, after the sealed
detector inputs verified against their manifest, and sealed by
`freeze_manifest.csv` (SHA-256
`ffe69b4e719298515e1e94339d58b6c144292200797606e33df154e179876347`; 24
files). ForestFormer3D gets a byte copy of each detector input, as its arm
stages a copy of its clip; SegmentAnyTree gets the same points written
uncompressed, as the row-exact export was given its input in the FGI-EMIT
development pilot. Every file was read back with its points, `src_index`
1 to n, and X, Y and Z identical to the detector input's. The run took 11 s
with a peak of 0.5 GB. No label was read.

| Plot | Method | File | Points | Bytes | SHA-256 |
| --- | --- | --- | ---: | ---: | --- |
| region_1 | ForestFormer3D | `cloud.laz` | 799,994 | 8,090,877 | `b421fe0fd8e4f6437fff711e384d65d1314e7619aef99ddc6915f40afb3f17a5` |
| region_1 | SegmentAnyTree | `geometry.las` | 799,994 | 30,400,245 | `2b8ca4ef588196e0ce25da132915dba18b0021e145527bde744c54b6f791bd9f` |
| region_2 | ForestFormer3D | `cloud.laz` | 1,061,810 | 11,516,000 | `ad8f92869b3879cecd2b2d68b4b50aa47c4429cfd301054331b90840b87e566c` |
| region_2 | SegmentAnyTree | `geometry.las` | 1,061,810 | 40,349,253 | `ec05afdae28ea376e0acc5447c213d41eae3067c7d3bd4cb7d409e6e7201c9ba` |
| region_3 | ForestFormer3D | `cloud.laz` | 1,055,505 | 11,068,316 | `85b58456b5a1297cb52ca188973f098393d08740e58769f4dc911532f8c76c39` |
| region_3 | SegmentAnyTree | `geometry.las` | 1,055,505 | 40,109,663 | `bbd91bfc6fbf1b5819b7a2dad0a8266e3bb72bb74189a85010aa33708e7b74cb` |
| region_4 | ForestFormer3D | `cloud.laz` | 473,216 | 4,406,439 | `9d787e44fb9c59fe04ce0ed3856921c0585438d013f6f3ef02431e7f7a3fb7ba` |
| region_4 | SegmentAnyTree | `geometry.las` | 473,216 | 17,982,681 | `321275f37b77e97edae4f0997ad862fc11b3d780b237e425d733fe0bafd3156d` |
| region_5 | ForestFormer3D | `cloud.laz` | 1,703,187 | 17,951,520 | `b09c31378a18239138b4bb6f905770679a0e6ce6c3128449246324933b5ebb24` |
| region_5 | SegmentAnyTree | `geometry.las` | 1,703,187 | 64,721,579 | `0dd8da8cdb7ca7be7e1c8a1ef8f289da1267905404d7382f0d59cf617520a62f` |
| region_6 | ForestFormer3D | `cloud.laz` | 187,693 | 1,901,892 | `32468a6ac0681f847b627f810056e4c0b4fe7700a48ee54174c8f7134961c9ad` |
| region_6 | SegmentAnyTree | `geometry.las` | 187,693 | 7,132,807 | `66a4a6855841746bcb9d9a76d9efe317f27d06faed270aa48bd9aefa55c0e2c2` |

No height copy is written: the six methods that would read them are not run.

## Reproduction

```sh
export CLAUDE_JOB_DIR=<job>
Rscript scripts/compare_hainan_masks.R STAGE=costs \
  INPUTS=<audit job>/hainan/detector_inputs AUDIT=<audit job>/hainan/audit \
  NEON_ROOT=work/neon/frozen_2021 \
  COST_CELLS=work/paper_runs/compute_cost/compute_cost_cells.csv \
  FM_CELLS=work/compute_cost_forestmamba/compute_cost_cells.csv
```

It writes `costs_plots.csv`, `costs_anchors.csv`, `costs_estimates.csv` and
`costs.json` under `<job>/hainan/comparison/costs`. The staging:

```sh
Rscript scripts/compare_hainan_masks.R STAGE=inputs \
  INPUTS=<audit job>/hainan/detector_inputs AUDIT=<audit job>/hainan/audit
```

writes the sealed root `<job>/hainan/comparison/inputs` and, next to it,
`staging.csv` and `staging.json`; it refuses an existing root and stops when
less than 10 GB of memory is available before a plot is loaded. The later
stages are `gpu` (`METHOD=segmentanytree` or `forestformer3d`; `PRINT=1`
builds the commands only), `check` (`METHOD=` as for `gpu`) and `score`;
`terrain`, `heights` and `cpu` are refused. The image build, the parity
procedure, the smoke run and this study's plumbing run come first:

```sh
bash gpu/build_me_sm120.sh me-sm120:2026-12-08
ME_BASE=me-sm120:2026-12-08 bash gpu/segmentanytree-sm120/build.sh \
  sat-sm120:2026-12-08
Rscript scripts/sat_parity_check.R MODE=ff3d_baseline     # stored outputs only
Rscript scripts/sat_parity_check.R MODE=parity IMAGE=<rebuilt image ID>
Rscript scripts/sat_parity_check.R MODE=smoke IMAGE=<rebuilt image ID> \
  STORE=<main checkout>/gpu/store
Rscript scripts/sat_parity_check.R MODE=plumbing STUDY=hainan JOB=<job> \
  IMAGE=<rebuilt image ID>
```

The runs and their checks (`images.json` names the two image IDs):

```sh
for m in segmentanytree forestformer3d; do
  Rscript scripts/compare_hainan_masks.R STAGE=gpu METHOD=$m \
    AUDIT=<audit job>/hainan/audit IMAGES=<job>/hainan/comparison/images.json \
    STORE=<main checkout>/gpu/store
  Rscript scripts/compare_hainan_masks.R STAGE=check METHOD=$m \
    AUDIT=<audit job>/hainan/audit
done
```

The runs are written under `<job>/hainan/comparison/runs/<method>/<plot>`,
each with its `receipt.json`, and the checks to
`<job>/hainan/comparison/checks/<method>.csv`. The parity, smoke and
plumbing records are `work/sat_parity/segmentanytree_parity.json`,
`work/sat_parity/forestformer3d_smoke.json` and
`<job>/hainan/comparison/sat_plumbing.json`. The scoring, once, on the CPU:

```sh
Rscript scripts/compare_hainan_masks.R STAGE=score \
  METHODS=segmentanytree,forestformer3d AUDIT=<audit job>/hainan/audit \
  RAW=<audit job>/external/hainan/raw/v2
```

It writes the tables above to `<job>/hainan/comparison/scores` and refuses a
directory that already holds a scoring.
