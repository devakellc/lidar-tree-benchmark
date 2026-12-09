# Hainan Bawangling crown-mask reference: admission protocol

Fixed on 7 December 2026, after the release files were downloaded and their
checksums verified, and before any count was taken against a rule of this
protocol and before the identifier fields were tabulated. This stage is
score-blind: no tree detector or segmenter is run, and nothing is scored,
including the model predictions bundled with the release. The findings will be
reported in `results/hainan-mask-audit-results.md`, which links back here. This
file is not edited once the audit has run, except by dated amendments at its
end.

## Question

The Hainan Bawangling release holds six plots of drone laser scanning with
point labels drawn by hand for 1,025 trees. This study asks whether those labels
can serve as a manually labelled crown-mask reference for the methods the
benchmark runs. A crown mask is the set of points that belong to one tree. This
stage decides three things: which plots are admitted as a reference, which
methods could run on them, and the rules by which a later comparison would
score them. A comparison of methods on these plots is a later stage. It needs
its own amendment to this protocol, fixed before any method runs.

## Scope and separation

- The benchmark's sites are conifer and mixed forest in California and
  Washington, flown from aircraft at densities of about 1 to 20 points per m².
  These plots are tropical montane forest, scanned from a drone at far higher
  density. They are examined as a crown-mask reference only and are never
  pooled with the benchmark's sites.
- Three kinds of reference are kept apart in every table: the manual point
  labels of this release (`gt_tree_id`), the model predictions bundled with it
  (`pred_tree_id`), and the field-mapped stems of the benchmark's other
  studies.
- Raw files live under `<job>/external/hainan/raw/<version>/`, where `<job>` is
  `CLAUDE_JOB_DIR`. Every output of this study lives under `<job>/hainan`.
  Nothing is written under `<job>/neon`, `<job>/external/newfor`,
  `<job>/external/fgiemit` or any other study's directory.
- The data are licensed CC BY 4.0 and are not redistributed by this repository.

## Release

Wu, Zhou, Lv, Tao, Zhang and Liang, *Hainan Bawangling component of PanTree:
point-level individual-tree annotations for UAV laser scanning data*, Zenodo,
version v2, published 5 September 2026,
[doi:10.5281/zenodo.22315895](https://doi.org/10.5281/zenodo.22315895), concept
DOI 10.5281/zenodo.20730219, licence CC BY 4.0. The record was read through the
Zenodo API on 7 December 2026. It holds six files, `region_1_GT_Pred_RGB.ply` to
`region_6_GT_Pred_RGB.ply`, 184.9 MB in all. Each was downloaded on 7 December
2026, matched the record's MD5, and was then recorded with SHA-256 in
[hainan-release-files.json](hainan-release-files.json).

The first version of the same record (v1, record 20730220, published 17 June
2026) holds six other files, `Hainan_plot_<code>_<split>.ply`, 42.5 MB in all.
Its description says that they carry "x, y, z, RGB, LiDAR attributes, and a
`Tree_ID` instance label", that the file names "encode plot id and the
train/val/test split", and that "the remaining portion of PanTree is the
public FOR-instanceV2 dataset". They were downloaded and verified in the same
way and are pinned in the same file list. They are used only as stated under
[Version 1 files](#version-1-files).

What the release documentation states, read from the v2 record and the
[data README](https://github.com/giserhaili/SylvaSeg3D/blob/main/data/README.md)
of the code repository at commit `9497a65` on 7 December 2026:

- six plots of 100 m × 100 m of drone laser scanning in tropical montane forest
  at Hainan Bawangling, China; 5,281,405 points and reference labels for 1,025
  trees in all; per plot, the points, reference trees, stems per hectare and
  points per m² of a table in the data README;
- "Individual tree instances were manually annotated at the point level using
  CloudCompare. Particular attention was given to overlapping neighbouring
  crowns, ambiguous crown boundaries and trees with limited point-cloud
  representation. Annotation quality was controlled through two rounds of
  cross-checking. Crowns intersecting plot boundaries were manually revised
  based on crown completeness to minimise boundary-truncation effects.";
- each file is a binary little-endian PLY with `x`, `y`, `z`, `red`, `green`,
  `blue`, `gt_tree_id` and `pred_tree_id`; "Positive `gt_tree_id` values
  identify reference tree instances, positive `pred_tree_id` values identify
  predicted instances, and -1 denotes points not assigned to an instance."

The documentation does not state the flight dates, the scanner, the flying
height, the coordinate system, the height datum, the date of the labelling, or
which model produced `pred_tree_id`. The citation file of the code repository
says that the paper is not yet published, and a web search on 7 December 2026
found no paper. None of these facts can therefore be taken from a paper.

## What was looked at before this protocol was fixed

- the records of both versions, their file lists and MD5 sums, and the SHA-256
  of every downloaded file (computed over the bytes, without parsing them);
- the data README, the code repository's README, citation file, notice, model
  configuration and dataset class;
- the training descriptions of the checkpoints listed below;
- the drivers of the benchmark's methods in this repository.

The per-plot table of the data README was read, and the task that set up this
study reported an earlier read of region 6 (187,693 points, 117 positive
reference identifiers, 114 positive prediction identifiers). No header or body
of any PLY file was parsed before this protocol was fixed. The thresholds below
were set without any count of the release's points against them.

## Inventory

For every file of both versions the audit records its name, version, size,
MD5 against the record's, SHA-256 against the pin, and access date, and its
schema as read from the header: the format, every element with its count, every
vertex property with its type, and any header comment. A file that does not
verify is reported and not read further.

## Separation of fields

- `gt_tree_id` is the reference. It is used for scoring only.
- `pred_tree_id` is the output of a model and is not a reference. It is never
  scored in this stage and never passed to a detector. The audit checks only
  that it reads as documented (see [Admission](#admission)) and records the
  number of its distinct positive values.
- **Detector inputs.** A later detector run reads a derived copy of each plot,
  never the raw release. The copy holds every point of the plot in source
  order, with `x`, `y`, `z` and the colour, without `gt_tree_id` and
  `pred_tree_id`, and with `src_index`, the point's 1-based row in the source
  PLY, so that any output can be joined back to the reference point by point.
  It is written as LAZ, the format the benchmark's drivers read, with a
  coordinate scale of 0.0001 m; the largest difference between a written and
  a source coordinate is recorded. Colour stored with 8 bits is written as LAS
  16-bit values, 257 times the source value, which is exactly reversible;
  colour stored with more bits is written unchanged. Return number,
  number of returns and class are written as 0, which means unknown, so that no
  reader can take every point for a first return. The copies are written once
  to `<job>/hainan/detector_inputs/<plot>/cloud.laz`, each with a record of its
  source file's SHA-256, and the root is sealed by a manifest of the SHA-256 of
  every file under it. A sealed root is never rewritten. The copy is read back
  after writing and must contain no identifier field, carry `src_index` as 1
  to n in order, and reproduce the source coordinates within half the scale.

## Coordinates and heights

Measured per plot of version v2:

- **Units and system.** The ranges of `x`, `y` and `z` and the sides of the
  plot's bounding rectangle, the rectangle spanned by all its points.
  Coordinates read as metres when both sides lie between 90 and 130 m: the
  documentation describes 100 m plots, and crowns completed by hand at the
  boundary may reach beyond them. The PLY format carries no coordinate
  system; any header comment that names one is recorded. No coordinate system
  is assigned and nothing is transformed.
- **Height datum.** The documentation does not say whether `z` is elevation or
  height above ground, so the data decide. The plot is divided into 5 m cells
  from the corner of its bounding rectangle, and the lowest point of every cell
  that holds points is taken. `z` reads as **height above ground** when at least
  90% of those cell minima lie between −0.5 and 0.5 m; as **elevation or
  another datum** when the plot's lowest point lies below −2 m or above 2 m;
  and as **not established** otherwise. The range and quartiles of the cell
  minima are reported with the reading.
- **Returns, intensity and classes.** Whether the header has a return number,
  number of returns, intensity or class field. The documented schema has none.
- **Density.** Points per m² over the bounding rectangle, over the convex hull
  of the points and over the documented 1 ha. First-return density cannot be
  measured without return numbers.

## Version 1 files

The v1 files are read for their header, their point count and the bounding
rectangle of their `x` and `y`, and for any return-number fields. Their
`Tree_ID` and any other label field are not read. Two questions are answered:

- **Returns.** A plot has a **source with verified returns** when a released
  file of the same plot carries a return number and a number of returns, and
  every point has 1 ≤ return number ≤ number of returns.
- **Correspondence.** A v1 file corresponds to the v2 region whose bounding
  rectangle overlaps its own the most, when that overlap covers at least half
  of the smaller of the two rectangles. Otherwise it corresponds to none. The
  split in its file name (train, val or test) is then recorded for that region.

## Reference audit

Per plot of version v2, from `gt_tree_id`, `x`, `y` and `z` only:

- the points; the reference trees (distinct positive values of `gt_tree_id`);
  points per tree (minimum, median and maximum); the trees with fewer than
  100 points;
- the share of points whose `gt_tree_id` is −1, what −1 means according to the
  documentation, and the distribution of `z` of those points (minimum, 5%,
  25%, 50%, 75%, 95% and maximum), together with the same quantiles of their
  height above the lowest point of their 5 m cell. That height is a proxy, not a
  terrain model;
- the reference trees that touch the plot edge: a tree touches it when any of
  its points lies 1 m or less from a side of the plot's bounding rectangle.
  Such a crown may be truncated;
- the point count and the number of reference trees, each against the
  documentation's table.

## Scoring rules for a later comparison

Declared now and applied unchanged by any later comparison unless an amendment
fixed before that comparison runs says otherwise.

- **Substrate.** Every point of the plot. A method runs on the plot's detector
  input and its labels are joined to the reference by `src_index`, so reference
  and prediction label the same points. A point a method leaves out or leaves
  unassigned is unassigned in its partition.
- **Scored reference trees.** A reference tree enters scoring when it has at
  least 100 points and does not touch the plot edge.
- **Ignored reference trees.** The other reference trees stay in the cloud and
  may be matched. A prediction matched to one is neither a true nor a false
  positive, and an ignored tree is never a miss.
- **Points labelled −1.** The documentation says that −1 marks points not
  assigned to an instance and that 1,025 trees were labelled. It does not say
  that every tree in the plots was labelled. Points labelled −1 are therefore
  not counted as commission: a prediction that matches no reference tree is a
  false positive only when more than half of its points belong to scored
  reference trees; otherwise it is left out of the counts.
- **Metrics.** The repository's point-set measures in
  [model_bench_lib.R](../scripts/model_bench_lib.R): the IoU of a prediction
  and a reference tree is their shared points over the union of their points
  on the substrate (`point_set_iou`); predictions and reference trees, scored
  and ignored alike, are matched one to one by descending IoU with a gate of
  0.5 (`iou_match`); coverage is the mean, over scored reference trees, of
  each tree's highest IoU with any prediction (`coverage_table`); panoptic
  quality is the mean IoU of the true positives times TP / (TP + FP/2 + FN/2)
  (`panoptic_quality`). They are reported per plot and pooled over plots by
  summing the counts and IoU sums, never by averaging rates (`pool_pq`).
- **Bundled predictions.** They are not a method of the benchmark and are not
  scored in this stage. A later amendment that wants them as a comparator must
  say so, keep them apart from the benchmark's methods, and report which plots
  the v1 file names mark as training plots of the model that may have produced
  them.

## Eligibility by method

What each method's driver in this repository requires, read from the code
before this protocol was fixed:

| Method | Driver | Needs first returns or first-return density | Needs heights above ground | Reads a class | Reads intensity | Gives point masks | Densities it was set up or trained on |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Canopy-height-model baseline (CHM-VWF) | `detect_lasr` in `sweep_lib.R` | Yes: its surface is a triangulation of first returns, and its resolution and smoothing follow first-return density | Yes: 2 m minimum height on the normalised clip | Ground, through the normalised clip | No | No, tree tops | NEON airborne, 0.6 to 9.8 first returns per m² (core medians) |
| `multichm` | `det_multichm` in `detect_lidrplugins_sweep.R` | Yes: its resolution follows first-return density | Yes: normalised clip | Ground, through the normalised clip | No | No, tree tops | As the baseline |
| Li 2012 | `det_li2012` in `detect_li2012_native.R` | No | Yes: 2 m minimum height, height thresholds of 1.5 and 2 m | Ground, through the normalised clip | No | Yes | NEON native density only |
| AMS3D | `det_ams3d` in `detect_ams3d_sweep.R` | No | Yes: segments above 2 m and takes the input as normalised | Ground, through the normalised clip | No | Yes | NEON airborne ladder |
| `ptrees` | `det_ptrees` in `detect_lidrplugins_sweep.R` | No | Yes: 2 m minimum height | Ground, through the normalised clip | No | Yes | NEON airborne ladder |
| SegmentAnyTree | `detect_segmentanytree_sweep.R` | No | No: `x`, `y`, `z` only; ground is used only to put tree-top heights above ground | No | No | Yes | Drone and mobile scanning, with copies thinned to 10 to 1,000 points per m² |
| ForestFormer3D | `detect_forestformer3d_sweep.R` | No | No: `x`, `y`, `z` only, shifted by the lowest `z` | No | No | Yes | FOR-instanceV2: drone, mobile and terrestrial scanning |
| TreeisoNet | `detect_treeisonet_sweep.R` | No | Yes: normalised clip, 2 m mask height cutoff | Ground, through the normalised clip | No | Yes | Drone scanning of about 1,160 points per m² |
| ForestMamba | `detect_forestmamba_sweep.R` | No | No: heights count from the lowest ground point (class 2), or from the lowest point when the clip has no ground class | Noise and ground classes, when present | No | Yes | FOR-instanceV2 |

Each method is then recorded as **yes**, **no**, or **only with a stated
deviation**, with the reason, by these rules:

1. A method whose settings or input filter depend on first returns is **no**,
   unless a source with verified returns exists for the plot. If one exists,
   it is **only with a stated deviation**: the deviation names that source and
   how its returns would reach the scored points.
2. A method that needs heights above ground is **yes** on that count when `z`
   reads as height above ground on every plot. Otherwise it is **only with a
   stated deviation**: a terrain model derived from the points by a ground
   filter declared in the comparison's amendment.
3. No driver reads intensity, so its absence excludes no method.
4. A method whose driver gives tree tops and no point masks cannot be scored
   by the rules above without a crown segmenter, which would be another method.
   It is **no** for a mask comparison.
5. A plot density outside the range a method was set up or trained on is
   recorded. It does not by itself exclude the method.
6. The method's checkpoint must not be known to have been trained on these
   plots (see [Training exposure](#training-exposure)). A checkpoint whose
   training list names Hainan is **no**.

The reading takes the most restrictive outcome of rules 1 to 6.

## Training exposure

Hainan is part of PanTree, the collection the SylvaSeg3D model was trained
on; the v1 record names FOR-instanceV2 as PanTree's other part. SylvaSeg3D is
not a method of the benchmark. For each learned checkpoint in
[model-provenance.json](model-provenance.json), and for the ForestMamba
checkpoint pinned in `gpu/CHECKSUMS.sha256`, the audit establishes from its
paper, model card or training list whether Hainan data, and whether PanTree's
public part, could have been in its training set. The answers are kept apart:

- **listed**: a training list or description of the checkpoint names it;
- **not listed**: a training list or description of the checkpoint exists and
  does not name it;
- **could not be established**: no training list or description of the
  checkpoint was found.

"Not listed" is not proof of absence: names cannot exclude renamed or cropped
inputs, and a publication date before 17 June 2026, when Hainan data first
became public, cannot exclude earlier private access. Each source is cited
with its URL and access date.

## Admission

A plot of version v2 is admitted as a mask reference when all of these hold:

| Rule | Criterion |
| --- | --- |
| File | The file is present, its size and MD5 equal the record's and its SHA-256 equals the pin. |
| Identifiers | `gt_tree_id` and `pred_tree_id` are both present, and every value of each is −1 or a positive whole number. Their stored types are recorded. |
| Trees | At least 30 reference trees pass the scoring rules (at least 100 points, not touching the plot edge). |

The point count and the number of reference trees against the documentation's
table, the height reading and the coordinate units are recorded for every plot
but do not decide admission. The results state how many plots are admitted
and which methods are eligible. A comparison of methods needs at least four
admitted plots and its own amendment to this protocol, fixed before any method
runs.

## Limits known in advance

- The labels were drawn by the release's authors to train and test their own
  model. Their completeness and accuracy are not checked here against anything
  independent.
- The documentation does not say what −1 covers: unlabelled vegetation,
  ground, points of trees outside the plot, or all of these.
- The authors revised crowns at the plot boundary "based on crown
  completeness". The 1 m edge rule may therefore remove trees that were
  completed by hand, or keep trees cut by that revision.
- Without return numbers, first-return density is unknown, and the benchmark's
  density-derived settings cannot be applied as declared.
- No flight date, scanner or coordinate system is documented, and no paper was
  found.

## Deviations

Any departure from this protocol is listed in the results with its reason.

## Amendments

### Amendment 1

Made on 7 December 2026, after the audit had run and before any detector or
segmenter ran on these plots, following a review of the audit. The body of
this protocol above is unchanged, except that the word "None." under this
heading was removed when the amendment was placed here. Admission is
unchanged: no rule of the
[Admission](#admission) section is altered. The amendment corrects one
eligibility reading and one description, adds three methods, restates the
commission rule, and lists what a later comparison's own amendment must
declare. The audit results report what changed.

1. **ForestMamba needs heights above ground.** Its runtime documentation
   (`gpu/forestmamba-sm120/README.md` and `fm_arm.py`) says that the model
   reads the staged `z` as height: its canopy-peak queries keep peaks of at
   least 1.5 m and search a window that grows with height (0.25·h^0.5 m), and
   its decoder orders queries vertically. Without a ground class its heights
   count from the plot's lowest point, which on plots with tens of metres of
   relief mixes terrain and canopy. Its row in the table of
   [Eligibility by method](#eligibility-by-method) should read "Yes" under
   heights above ground, and its eligibility is "only with a stated
   deviation". ForestFormer3D stays eligible, but its driver runs each plot as
   one scene shifted by its lowest `z`; how that behaves on such relief is a
   caveat that a comparison must address.
2. **Rule 2 extended.** A method whose driver needs ground points classified
   (class 2) is treated as one that needs heights above ground: "only with a
   stated deviation", the deviation being a ground classification derived
   from the points. Where the files appear to hold few ground points, every
   reading of "only with a stated deviation" under rule 2 is conditional on a
   terrain or ground source being obtainable.
3. **Methods added**, read from their drivers:

   | Method | Driver | What it needs | Reading |
   | --- | --- | --- | --- |
   | `lmfauto` | `det_lmfauto` in `detect_lidrplugins_sweep.R` | The normalised clip; gives tree tops only | No: no point masks |
   | SAM2Point | `detect_sam2point_sweep.R` | The normalised clip, prompted with up to 40 CHM-VWF tree tops whose resolution and smoothing follow first-return density | No: its prompts need the baseline, which needs first returns |
   | Treeiso (classical) | `detect_treeiso_sweep.R` with `external/treeiso/run_treeiso.py` | The raw clip with ground removed by class 2; absolute `z`; gives point masks | Only with a stated deviation: ground classified from the points |

   The two image detectors (DeepForest and Detectree2) are out of scope: they
   need an image mosaic of the plot, which the release does not hold.
4. **Correction.** In the Li 2012 row, `dt1` and `dt2` (1.5 and 2 m) are
   spacing thresholds, not height thresholds; the height at which the
   algorithm switches from `dt1` to `dt2` is `Zu`, lidR's default of 15 m,
   which the driver does not change. The reading does not change.
5. **The commission rule, restated.** It is a rule for a later comparison and
   has been applied to nothing. Points labelled −1 are unlabelled. After
   one-to-one matching against scored and ignored trees, an unmatched
   prediction is a false positive when the points it shares with scored
   reference trees, taken together, are more than half of its points;
   otherwise it is left out of true positives, false positives and false
   negatives. Every comparison reports, per plot and method, the predictions
   left out and the share of their points labelled −1, and a sensitivity that
   counts every unmatched prediction as a false positive. The comparison's
   amendment states whether −1 points are removed from a prediction before its
   overlap is computed or kept, as the repository's `point_set_iou` keeps
   them, and reports the other choice as a sensitivity.
6. **Training-exposure answers** use only the three defined answers. A
   checkpoint trained on part of a collection is "listed" for it, with a note
   saying which part; a training description tied to the files only by their
   names carries that caveat.
7. **What a comparison's amendment must declare**, at least: the terrain or
   ground source, and the ground filter, for the six methods that need one
   (Li 2012, AMS3D, `ptrees`, TreeisoNet, ForestMamba and Treeiso), after
   checking that such a source can be obtained; how ForestFormer3D's
   whole-scene shift, and Treeiso's final merge, which compares neighbouring
   segments' lowest elevations in absolute `z`, are handled on these slopes;
   the scorer that applies the rules of item 5, with coverage limited to
   scored reference trees, written and tested before any method runs; the −1
   overlap
   choice of item 5; how the labelling started, since the release does not
   document it and its code descends from ForestFormer3D (asking the authors
   is the repository owner's step); whether the bundled predictions enter as a
   comparator, and if so apart from the benchmark's methods; and the run time
   and memory limits for the larger plots.
8. **Added to the audit after the declaration** (the protocol as committed
   before the audit ran), as description only, not as
   admission criteria: the label of the lowest point of each 5 m cell, a
   stricter height proxy measured against the highest cell minimum of each
   cell's 3 by 3 neighbourhood, the edge rule at 0.01, 0.1, 0.5, 1, 2 and 3 m,
   the trees that reach the crop line (a point within 0.01 m of a side), and
   the share of −1 points within 1 m of a side against the interior.

This amendment was revised the same day, still before any detector or
segmenter ran on these plots, to place it under the Amendments heading and to
add Treeiso's elevation comparison and the coverage limit to item 7.

### Amendment 2: the comparison of methods

Made on 8 December 2026, after the audit and Amendment 1, and before any
detector, segmenter or ground filter ran on these plots. Nothing above this
heading changes. It declares the comparison that item 7 of Amendment 1 asks
for. Its status, its cost measurements and the decisions on its open points
are reported in
[hainan-mask-comparison-results.md](../results/hainan-mask-comparison-results.md).

**What was known when it was written.** The audit's published tables (point
and tree counts, the edge rule, the share of points labelled −1, relief,
density and the description of ground points), the drivers and run records of
the benchmark's arms, and a cost stage that read only the coordinates of the
sealed detector inputs (item 11). No method output exists, no label was read
beyond the audit's counts, and no ground filter has been applied to these
plots.

**Open points.** Each point marked **Open** is a choice for the repository
owner, stated with its options and a recommendation. Nothing runs until every
Open point is decided and the decisions are recorded in a dated note under
this amendment.

1. **Question.** On the six admitted plots, how closely do the point masks of
   the benchmark's eligible methods agree with the release's manual labels
   (`gt_tree_id`), scored by the rules of this protocol and its Amendment 1?
   Three kinds of reference stay apart. The manual labels are the only
   reference. The model predictions bundled with the release
   (`pred_tree_id`) are scored as a separate row and are never a method of
   the benchmark (item 8). Field stems play no part, and nothing is said
   about them.

2. **The two methods eligible as they stand.** Each runs once per plot with
   the image, checkpoint, settings and container call of its benchmark arm;
   nothing is tuned on these plots. The arms' sweep scripts read NEON clips
   and stems, so a runner of this study stages each plot and makes the same
   container call.
   - **SegmentAnyTree**: image `sat-sm120-test`, upstream commit `a3561ed`,
     checkpoint `PointGroup-PAPER.pt` built into the image, input a PLY of
     the plot's `x`, `y` and `z` as doubles in absolute coordinates, as its arm
     stages a clip. The arm keeps the merged file that the upstream pipeline
     writes, and that file cannot be joined to the source points: its rows
     are sorted by coordinate, its coordinates are rewritten on a 1 mm grid,
     and points that share coordinates are multiplied by an outer join on a
     text key. Its label 0 (not a tree, or unassigned) becomes unassigned.
     **Open (output route).** (a) Take the labels from the
     row-exact export of the FGI-EMIT development pilot
     (`gpu/run_fgiemit_segmentanytree.py`): same image, checkpoint and
     inference, with the labels the model assigns to every input row before
     the merge, and source changes limited to bookkeeping and to binary
     writers, each checked by hash; (b) keep the merged file and transfer its
     labels by nearest coordinate, as the NEON instance study did, which
     cannot give each source point exactly one label. Recommended: (a).
     **Open (image).** The image of the benchmark runs (ID beginning
     `27ce258d`) is no longer on the machine. (a) Rebuild it with
     `gpu/segmentanytree-sm120/build.sh` at the pinned commit, record the new
     ID, verify the checkpoint's SHA-256, and before any Hainan plot rerun one
     stored NEON clip and require the same instances point for point up to
     their numbering, reporting any difference before going on; (b) leave
     SegmentAnyTree out. Recommended: (a).
   - **ForestFormer3D**: image `ff3d-sm120` (ID beginning `fd60f5cd`),
     upstream commit `6a75c37` with the arm's patch, checkpoint
     `epoch_3000_fix.pth`, the arm's whole-scene layout and its 2,048-row
     chunk; input a copy of the plot's detector input. Its export keeps every
     input row in order with `ff3d_row`, the instance in `PointSourceID` (0 is
     background, which becomes unassigned) and the input's `src_index`;
     `ff3d_scene_check` is applied as in the arm. **Caveat on slopes.** The
     arm shifts the whole plot by its lowest `z` before the model sees it. In
     the pinned code the model then works in cylinders of 16 m radius on a
     4 m grid, with coordinates taken relative to each cylinder, so the shift
     by itself should not reach the model's input; this is a reading of the
     code, not a test. The same code sets an instance's score to 0 when its
     lowest point lies more than 5 m above the highest point it predicted as
     ground in that cylinder. On steep plots with few ground points this can
     remove trees upslope. It is handled by reporting, for every method,
     recall of scored trees in the lower and upper halves of each plot's
     elevation (a tree's elevation being that of its lowest point), as
     description, not as a test. **Open (sensitivity).** If the terrain test
     of item 3 passes: (a) also run ForestFormer3D on the height copy of
     item 4, reported as a labelled sensitivity that never replaces its
     primary row; (b) do not. Recommended: (a).

3. **Terrain admission test**, for the six methods that need heights above
   ground or a ground class (Li 2012, AMS3D, `ptrees`, TreeisoNet,
   ForestMamba and Treeiso). It reads `x`, `y` and `z` only and is applied to
   all six plots before any of these methods runs. Its outcome cannot be
   revisited by changing the filter or its settings.
   - **Ground filter.** lidR's cloth simulation filter,
     `classify_ground(las, csf(sloop_smooth = TRUE), last_returns = FALSE)`
     on one lidR thread, all other arguments at the defaults of lidR 4.3.2
     (class threshold 0.5 m, cloth resolution 0.5 m, rigidness 1, 500
     iterations, time step 0.65). The files have no return numbers, so
     `last_returns` must be `FALSE`; with `TRUE` lidR would silently use every
     point, because every point carries 0 in both fields.
   - **Terrain.** A triangulation of the ground points, as the benchmark's
     frozen clips normalise heights: `normalize_height(las, tin())`, which
     fills points outside the triangulation from their nearest ground points.
     If lidR refuses the 0.1 mm coordinate scale, heights are computed on a
     copy rounded to 1 mm, as the audit below did, and the largest move is
     recorded.
   - **Comparison with the TEMPL crown-label audit** (Martell Forest,
     Indiana), which also classified ground with this filter: it used lidR's
     defaults, without slope smoothing, and judged the surface against field
     stems. Its plot 4D06 failed that check under the defaults and passed
     only with slope smoothing. The approach fits here in part. The filter
     fits; the defaults do not suit plots with 28 to 106 m of relief, hence
     slope smoothing, which lidR's documentation advises "when steep slopes
     exist". The check does not fit, because these plots have no field stems
     and the test must not read the labels.
   - **Criteria**, label-free, each computed per plot on the audit's 5 m
     cells:
     1. *Coverage*: at least half of the occupied cells hold a ground point,
        and every occupied cell has a ground point in its 3 by 3
        neighbourhood;
     2. *Points below the surface*: at most 1% of the plot's points lie more
        than 0.5 m below the terrain;
     3. *Stability*: the terrain from a second run of the filter with a cloth
        resolution of 1 m differs from the declared terrain by at most 1 m
        at the 95th percentile over the plot's points, so that the surface is
        set by the data rather than by the filter's setting;
     4. *Plausible canopy*: the 99th percentile of heights above the terrain
        lies between 10 and 60 m.
   - **Decision.** A plot's terrain is usable when all four criteria hold.
     **Open (plots).** (a) The six methods run only when the terrain is
     usable on all six plots; (b) they run on the plots where it is usable,
     if there are at least four, and every comparison involving them is
     limited to those plots. Recommended: (a), which keeps one population
     and does not select the plots where ground is easiest to find.
     **Open (settings).** (a) The filter and criteria as stated; (b) lidR's
     defaults without slope smoothing, as the TEMPL audit used; (c) a second
     filter (lidR's `mcc()`) instead of the second cloth resolution for
     criterion 3. Recommended: (a).
   - **If the test fails**, the six methods are not run, each is recorded as
     not run with the criteria and plots that failed, and the comparison
     proceeds with the two methods of item 2.
   - **After the decision, as description only:** the number and share of
     ground points, the heights of the reference trees' lowest points and
     the share of reference points within 0.5 m of the terrain. These read
     the labels and cannot change the decision.

4. **Deviations if the terrain is admitted.** A *height copy* of a plot is
   its detector input with `z` replaced by the height above the terrain of
   item 3, classes set by the filter (2 ground, 1 other), and points
   outside −1 to 80 m left out, as the frozen clips' normalised copy does; a
   point left out is unassigned in that method's partition. Every copy keeps
   `src_index` and is written and read back by `hainan_stage_las`. Each
   method otherwise keeps its arm's settings:
   - **Li 2012** (`det_li2012`, `hmin = 2`, `dt1 = 1.5`, `dt2 = 2`, `R = 2`,
     lidR's `Zu = 15`), **AMS3D** (`det_ams3d`) and **`ptrees`**
     (`det_ptrees`, `k = c(30, 15)`, `hmin = 2`) run in R on the height copy,
     as their arms run on NEON's normalised clip. Their deviation is the
     terrain source: ground classified from the points instead of NEON's
     classes.
   - **TreeisoNet** runs its arm's mask pass on the height copy in the
     repository's TreeAIBox environment. Its blocks are 25.6 m high at its
     native voxel size, and on the absolute elevations 14 to 64 of each
     plot's 60 to 64 blocks of 12.8 m span more than that (item 11), so a
     height copy is needed as well as a terrain source.
   - **ForestMamba**: **Open (input).** (a) The height copy, keeping the
     classes, so its origin is the lowest ground point, near 0 m; (b)
     absolute `z` with the filter's ground class, as its driver stands, which
     counts heights from the lowest ground point of the plot and leaves the
     relief inside its height-based query seeding and its rule that drops
     instances more than 5 m above the highest predicted ground. Recommended:
     (a).
   - **Treeiso**: its runner leaves out points of class 2 and returns only
     the other rows, so ground points are unassigned in its partition.
     **Open (input).** (a) The height copy, which removes the terrain's rise
     from its final merge, a comparison of neighbouring segments' lowest
     `z`; (b) absolute `z` with the filter's ground class, as its arm runs.
     Recommended: (a). **Open (defect).** The vendored `treeiso.py` refers to
     a name that is never defined (`clusterMapU`, in `final_segs`) when
     non-stem segments remain unmerged, and the arm's driver discards the
     subprocess's messages. (a) Run it unchanged, keep its messages, and
     record any failure as such, which leaves it without a pooled row if it
     fails on any plot; (b) correct the name, which makes it a different
     arm. Recommended: (a).

5. **Matching and counting**, the rules of this protocol and of Amendment 1,
   item 5, unchanged, applied by `hainan_score_plot` in
   [hainan_compare_lib.R](../scripts/hainan_compare_lib.R):
   - The substrate is every point of the plot's source file, in source
     order. The reference is `gt_tree_id` read from the verified source file,
     with −1 unlabelled. A method's labels are joined to the source points by
     `src_index` (`hainan_restore_output`); a point the method leaves out or
     leaves unassigned is unassigned.
   - Scored and ignored trees follow the audit's rule (at least 100 points
     and no point within 1 m of a side of the rectangle spanned by all the
     plot's points). The scorer recomputes them and must reproduce the
     audit's `trees.csv` (item 10).
   - IoU is `point_set_iou`. Predictions are matched one to one with scored
     and ignored trees alike by descending IoU with a gate of 0.5
     (`iou_match`). A match with a scored tree is a true positive; a match
     with an ignored tree is neither a true nor a false positive; a scored
     tree without a match is a false negative.
   - An unmatched prediction is a false positive when the points it shares
     with scored trees are more than half of *all* its points, −1 points
     included, whatever the overlap choice below; otherwise it is left out.
     Reported per plot and method: the predictions left out, their points
     and the share of those labelled −1, the predictions matched to ignored
     trees, and the sensitivity that counts every unmatched prediction as a
     false positive.
   - **The −1 overlap choice. Open.** (a) Points labelled −1 are removed from
     every prediction before its IoU is computed, as unlabelled regions are
     treated in panoptic quality (Kirillov et al. 2019); (b) they are kept,
     as `point_set_iou` keeps them. The other choice is reported as a
     sensitivity in either case. Recommended: (a), because the audit found
     that −1 marks mostly vegetation whose membership the release does not
     state, so neither including nor excluding it can be judged.
   - Coverage is the mean, over scored trees only, of each tree's highest IoU
     with any prediction (`coverage_table`, limited to scored trees).

6. **Measures, pooling, intervals and comparisons.**
   - Measures per plot and method: TP, FP and FN; precision, recall and F1
     at IoU 0.5 (F1 equals the recognition quality of panoptic quality); the
     mean IoU of the true positives (segmentation quality); panoptic quality;
     and coverage. **Open (primary measure).** (a) F1 primary, the others
     secondary, as in the FGI-EMIT development comparison; (b) panoptic
     quality primary. Recommended: (a).
   - Pooling over plots sums the counts and the IoU sums (`hainan_pool`,
     built on `pool_pq`), never averages rates. A method gets a pooled row
     only when it has a result on all six plots; otherwise its plots are
     reported one by one with the reason.
   - **Intervals over six plots.** A percentile interval from resampling the
     six plots with replacement (10,000 draws, seed 20261208,
     `hainan_pooled_interval`) describes how much the pooled value depends on
     which of these plots are included. Six plots allow only 462 distinct
     resamples, such intervals are known to be too narrow with so few units,
     and trees within a plot are not independent, so resampling trees would
     be narrower still and wrong. The interval cannot support a statement
     about other plots, other forests or the benchmark's sites. Every
     table shows the per-plot values next to the pooled ones.
   - **Comparisons between methods** are paired over plots
     (`hainan_paired`): per-plot differences, the pooled difference with a
     paired whole-plot bootstrap interval (the same plots drawn for both
     methods), the number of plots above, below and level, and the exact
     two-sided sign-flip p over the 64 sign patterns of the six differences.
     That p cannot fall below 2/64 = 0.031, which it reaches only when all
     six plots agree in sign. **Open (declared contrast).** (a) One contrast
     is declared: ForestFormer3D minus SegmentAnyTree in pooled F1, read as a
     difference only when its interval excludes 0 and all six plots agree in
     sign, and as not established otherwise; every other pair is
     description; (b) all pairs described, none declared. Recommended: (a).

7. **Run limits.** One method at a time, at most one container, and no other
   GPU job. Before each container at least 14 GB of memory must be available
   and before each CPU run 8 GB; containers start with `--memory=16g`. Time
   limits per method and plot: the arms' own (`TIMEOUT` 1,800 s for
   SegmentAnyTree, 3,600 s for ForestFormer3D and ForestMamba), 1,800 s for
   TreeisoNet, and 7,200 s for each CPU method. A run that fails or exceeds
   its limit is recorded with its message and is not repeated with other
   settings. Learned methods run once, as their arms do; their run-to-run
   spread on NEON is reported elsewhere and is not measured here.

8. **The bundled predictions.** `pred_tree_id` is read from the verified
   source file in source order, −1 becomes unassigned, and it is scored by
   the same scorer as a row named "bundled predictions", kept apart from the
   methods in every table and left out of the paired comparisons. The
   release does not name the model that produced it; the release supplements
   the SylvaSeg3D code, whose notice calls ForestFormer3D its direct
   upstream, and SylvaSeg3D was trained on PanTree, whose parts are this
   Hainan component and FOR-instanceV2. Which of the six plots, if any, were
   in its training is not documented; the version 1 file names mark training
   plots, but those are other plots (audit, Version 1 files). The bundled
   predictions may therefore be scored on their own training data. How the
   manual labelling started is not documented either. If it started from
   the output of a model of this family, the labels lean towards the bundled
   predictions, ForestFormer3D and ForestMamba (which is built on it), and a
   higher score for them could reflect shared lineage rather than accuracy.
   **Open (authors).** (a) Run and report now with these caveats, adding the
   authors' answer when it comes (asking them is the owner's step); (b) wait
   for the answer. Recommended: (a).

9. **What the comparison can claim, and what is post hoc.** It measures
   agreement with one group's manual labels on six plots of one tropical
   montane forest scanned from a drone at 19 to 170 points per m², far denser
   than the benchmark's airborne data. It cannot claim that a method finds
   more real trees, that it would rank the same on the benchmark's sites or
   at airborne densities, or anything about field stems. Nothing is pooled
   with the benchmark's sites. This amendment was written after the audit's
   counts, the shares of points labelled −1, the relief and the description
   of ground points were known, so its terrain criteria and the overlap
   choice were chosen with that knowledge, though without any method output
   and without applying a ground filter. Any analysis not declared here is
   reported as post hoc.

10. **Checks.** Before the runs: the release files' SHA-256 against the
    pinned list, and the sealed detector inputs against their manifest,
    whose own SHA-256 the audit recorded (`hainan_check_seal`); the
    scorer's reference trees reconciled with the audit's `plots.csv` and
    `trees.csv` for every plot (`hainan_reconcile`: 5,281,405 points, 1,025
    trees, 762 scored and 263 ignored in all), before any method's output is
    read; every staged copy read back with its points, `src_index` 1 to n
    and coordinates; the terrain test recorded before any of the six methods
    runs; and the scorer's unit tests passing at the commit that runs. After
    each run: the output joined by `src_index` with no row twice and none
    outside 1 to n, the number of source points it lacks reported (0
    expected from every method except Treeiso, which drops ground rows, and
    the height copies' points outside −1 to 80 m), `ff3d_scene_check` for
    ForestFormer3D and ForestMamba, the row-exact export's own check of rows
    and coordinates for SegmentAnyTree, every label a positive whole number or
    the method's declared unassigned value, and the scorer's identities
    (TP + FN equals the scored trees; TP, FP, predictions left out and
    predictions matched to ignored trees add up to all predictions). Each run
    records the image ID, checkpoint and code hashes, wall time and peak
    memory.

11. **Costs** were measured by `compare_hainan_masks.R STAGE=costs` from the
    coordinates of the sealed inputs and of the nine NEON clips of the
    benchmark's compute-cost record, and scaled from that record; the
    results page gives the table and the rules. SegmentAnyTree,
    ForestFormer3D, ForestMamba and TreeisoNet need the GPU; the others run
    on the CPU.

12. **Code and outputs.** The scorer, pooling, comparisons and adapters are
    in [hainan_compare_lib.R](../scripts/hainan_compare_lib.R), tested on
    synthetic clouds in `tests/testthat/test-hainan-compare.R`; the study's
    driver is [compare_hainan_masks.R](../scripts/compare_hainan_masks.R),
    which has only its cost stage until the Open points are decided. Every
    output lives under `<job>/hainan/comparison`; the audit's outputs and
    its sealed inputs are read, never written.

#### Decisions on the open points

Made by the protocol's author on 8 December 2026, before any detector,
segmenter or ground filter ran on these plots. Each decision names the options
that were considered and the reason. With them Amendment 2 is complete; an
independent review of it, of the Indiana (TEMPL) comparison's amendment and of
the shared scorer comes before anything runs.

1. **SegmentAnyTree output route: the row-exact export.** Considered: the
   row-exact export of the FGI-EMIT development pilot, or the arm's merged
   file with labels moved by nearest coordinate. Reason: only the export
   gives every source point exactly one label; the merged file reorders rows,
   rewrites coordinates and multiplies coincident points.
2. **SegmentAnyTree image: rebuilt, with a parity check before any plot of
   this study.** Considered: rebuilding, or leaving the method out. Reason:
   the image of the benchmark runs is gone, and a rebuild must first show
   that it reproduces them. The parity check replaces the one sketched in
   item 2. It is shared with the Indiana (TEMPL) comparison, which needs the
   same image, is declared identically there, and is done once:
   - **Cell:** the first plot of SJER's `adopted` population in plot-ID
     order, at native density, resolved from the sealed frozen root without
     opening any result.
   - **Runs:** the cell is run twice on the rebuilt image, as the
     SegmentAnyTree arm runs it.
   - **Pass:** each run's matched stems are within 1, and its instance count
     within 2, of the paper's stored result for that cell. Whether the
     instance labels are identical to the stored ones, and to each other, is
     reported.
   - **Fail:** SegmentAnyTree is not run in this study, and the matter goes
     back to the protocol's author.
3. **ForestFormer3D on the height copy: yes**, as a labelled sensitivity, if
   the terrain is admitted. Considered: running it or not. Reason: it shows
   whether the relief inside the plot changes ForestFormer3D's result,
   without replacing its primary row.
4. **Terrain test, plots: all six must pass.** Considered: all six, or the
   plots that pass if at least four. Reason: one population for every
   method, and no selection of the plots where ground is easiest to find.
5. **Terrain test, settings: as stated in item 3.** Considered: those
   settings, lidR's defaults without slope smoothing, or `mcc()` as the
   second filter. Reason: slope smoothing is what lidR advises on steep
   ground, and the TEMPL audit's plot 4D06 passed only with it.
6. **ForestMamba input: the height copy.** Considered: the height copy, or
   absolute `z` with a ground class as its driver stands. Reason: the model
   reads `z` as height, and on absolute `z` the relief enters its query
   seeding and its rule against floating instances.
7. **Treeiso input: the height copy.** Considered: the height copy, or
   absolute `z` as its arm runs. Reason: its final merge compares
   neighbouring segments' lowest `z`, which on absolute `z` mixes the
   terrain's rise into the comparison.
8. **Treeiso defect: run unchanged, record any failure, no fix inside this
   study.** Considered: running unchanged, or correcting the name, which
   would make it another arm. The author confirmed the two lines:
   `clusterMapU` is used at lines 386 and 387 of the vendored
   `external/treeiso/treeiso.py` and defined nowhere. A cell whose non-stem
   segments stay unmerged therefore ends in an error, which the arm's sweep
   script discards, so the cell is silently dropped. The paper's stored
   results hold no classical Treeiso file at the five NEON sites, so the
   paper's tables are not affected as far as those files show. The defect
   stays a finding of this study; nothing in the sweep script is changed.
9. **Points labelled −1 in a prediction's overlap: dropped**, with keeping
   them reported as a sensitivity. Considered: dropping or keeping. Reason:
   −1 marks points whose membership the release does not state. The Indiana
   (TEMPL) comparison made the same choice for its unlabelled rows, with the
   same consequence: a prediction is not penalised for the unlabelled part
   it covers.
10. **Primary measure: F1 at an overlap of 0.5.** Considered: F1 or panoptic
    quality. Reason: F1 is the primary measure of the FGI-EMIT development
    comparison. It differs from the Indiana (TEMPL) comparison's primary,
    coverage, because the two references differ: here the release labels
    the trees across each whole plot, so commission can be counted under
    Amendment 1's rule, which counts a prediction as a false positive only
    when it lies mostly on scored trees; there only inventoried trees are
    labelled, so commission cannot be counted.
11. **The declared contrast: ForestFormer3D minus SegmentAnyTree in pooled
    F1**, read as a difference only if its interval excludes zero and all
    six plots agree in sign, and as not established otherwise; every other
    pair is description. Considered: one declared contrast or none. Reason:
    it is the contrast the FGI-EMIT development comparison measured, and
    declaring one keeps the other pairs from being read as tests.
12. **Run now with the caveats on how the labelling started.** Considered:
    running now, or waiting for the authors' answer. Reason: the caveats are
    stated in item 8 and the results carry them; the authors' answer, when
    it comes, is added to the results.

#### Correction of 8 December 2026: criterion 3, a plumbing test, the split share

Made on 8 December 2026 on synthetic terrain only, before any plot of the
release was filtered, at the protocol's author's request. Nothing above
changes; this note corrects item 3 and adds two declarations.

1. **Why criterion 3 was examined.** Its purpose is to catch a cloth that
   rests on low vegetation where no ground return lies beneath the canopy:
   such a surface should move when the filter is perturbed. Its declared
   second run, a cloth of 1 m, failed for another reason. On a synthetic
   slope of 31 degrees with ground returns throughout it found 7% of the
   ground, so the criterion rejected a terrain that the declared run had
   recovered to within 0.1 m.
2. **Synthetic plots** (`hainan_synthetic_plot` in
   [hainan_compare_lib.R](../scripts/hainan_compare_lib.R), run by
   [hainan_terrain_synthetic.R](../scripts/hainan_terrain_synthetic.R)):
   100 m × 100 m of terrain rising 0.2, 0.6 or 1.0 m per m (11, 31 and 45
   degrees; relief of about 23, 63 and 103 m, the first below the six plots'
   28 to 106 m), with undulations of 1.5 and 1 m; a closed canopy of trees 15
   to 30 m tall on a jittered 8 m grid; and an understorey layer 1 to 3 m above
   the ground. Ground returns lie either everywhere (3 per m²) or only in gaps
   covering about 10% or 30% of the area, where no understorey or crown
   stands, so that the true terrain is known but mostly unobserved. The plots
   hold 28 to 43 points per m², within the six plots' 19 to 170. No plot's
   filtered ground was looked at.
3. **Candidates for the second run**, each against the declared first run
   (cloth of 0.5 m with slope smoothing): the declared cloth of 1 m; (a) 0.5 m
   without slope smoothing; (b) rigidness 2, rigidness 3, and a class
   threshold of 1 m; (c) lidR's `mcc()` with its defaults (`s = 1.5`,
   `t = 0.3`). The table gives the 95th percentile of the distance between
   the two terrains over the plot's points, which criterion 3 rejected above
   1 m, next to the declared run's own distance from the truth. Criteria 1, 2
   and 4 passed in every case. In the gap cases every candidate's terrain
   also lay at least 1.4 m from the truth at the 95th percentile: every
   filter rests on the understorey where no ground return exists.

   | Case | Slope (°) | Points per m² | Declared run from truth (m) | Cloth 1 m | No slope smoothing | Rigidness 2 | Rigidness 3 | Class threshold 1 m | `mcc()` | Wanted |
   | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
   | ground everywhere | 11 | 43 | 0.08 | 1.59 | 0.00 | 0.23 | 0.36 | 0.92 | 0.07 | pass |
   | ground in gaps, 11% | 11 | 36 | 1.89 | 1.77 | 0.00 | 0.50 | 0.58 | 0.79 | 0.71 | reject |
   | ground in gaps, 30% | 11 | 29 | 1.76 | 1.81 | 0.00 | 0.48 | 0.60 | 1.02 | 1.12 | reject |
   | ground everywhere | 31 | 43 | 0.50 | 34.91 | 0.00 | 0.51 | 0.61 | 0.99 | 0.50 | pass |
   | ground in gaps, 10% | 31 | 36 | 2.00 | 32.41 | 0.00 | 0.56 | 0.64 | 0.78 | 0.85 | reject |
   | ground in gaps, 30% | 31 | 28 | 1.83 | 36.41 | 0.00 | 0.72 | 0.85 | 1.05 | 1.30 | reject |
   | ground everywhere | 45 | 43 | 0.56 | 86.55 | 0.00 | 19.40 | 22.73 | 1.01 | 0.56 | pass |
   | ground in gaps, 10% | 45 | 36 | 1.91 | 87.72 | 0.00 | 20.06 | 22.99 | 0.83 | 1.01 | reject |
   | ground in gaps, 30% | 45 | 29 | 1.82 | 86.65 | 0.18 | 19.12 | 21.71 | 0.92 | 1.29 | reject |

4. **Outcome: criterion 3 is dropped.** No candidate passes the correct
   terrain at 11 and 31 degrees and rejects the unobserved-ground cases. The
   cloth of 1 m rejects everything. Without slope smoothing the second run
   repeats the first, so the criterion would pass on nothing. Rigidness 2 and
   3 pass the gap cases at 11 and 31 degrees and reject everything at 45
   degrees, correct terrain included. A class threshold of 1 m lands on
   either side of 1 m whatever the case. `mcc()` passes all
   correct terrain but also the 10% gap cases at 11 and 31 degrees. A
   threshold between 0.56 and 0.71 m would have separated these cases for
   `mcc()`, by a margin of 0.15 m on plots whose understorey height was
   chosen here; it is not adopted. **The test cannot detect a cloth resting
   on vegetation where no ground return exists.** On the synthetic plots no
   other criterion reacts to that case: criteria 1, 2 and 4 passed all six gap
   cases, while the declared terrain lay 1.1 to 1.4 m above the truth at the
   median and 1.8 to 2.0 m at the 95th percentile. Where a plot of the
   release has no ground return beneath its understorey, heights are
   therefore measured from the understorey's lower envelope, and the six
   methods' 2 m thresholds would lie 1 to 3 m higher above the true ground
   there. The heights of the reference trees' lowest points, reported after
   the decision as description (item 3), are the only view of this, and they
   cannot change the decision. The terrain test is now criteria 1, 2 and 4
   on the declared run; item 3 and decision 5 hold otherwise.
5. **The declared run at 45 degrees and steeper**, with ground returns
   everywhere at the densities shown and the understorey of item 2:

   | Slope (°) | Ground returns per m² | Ground found | Terrain from truth, median / 95th percentile (m) | Criterion 1 | Criterion 2 | Criterion 4 |
   | ---: | ---: | ---: | --- | --- | --- | --- |
   | 45 | 0.5 | 0.50 | 0.74 / 1.69 | pass | pass | pass |
   | 45 | 1.0 | 0.68 | 0.03 / 1.41 | pass | pass | pass |
   | 45 | 3.0 | 0.85 | 0.02 / 0.62 | pass | pass | pass |
   | 52 | 1.0 | 0.51 | 0.15 / 25.78 | fails (78 cells without ground nearby) | pass | pass |
   | 52 | 3.0 | 0.61 | 0.03 / 25.07 | fails (78 cells without ground nearby) | pass | pass |

   At 45 degrees the declared run holds when ground returns are dense, and
   errs by 1.4 to 1.7 m at the 95th percentile when they are sparse, with
   every criterion passing. At 52 degrees it misses ground over whole cells
   and criterion 1 rejects the plot. Criterion 2 reacted in none of these
   cases. For the six plots: the rise between neighbouring 5 m cell minima
   corresponds to 22 to 54 degrees at its 90th percentile, so their steepest
   parts reach this range. Where the filter misses ground over a patch wide
   enough to leave a 5 m cell without ground in its 3 by 3 neighbourhood,
   criterion 1 rejects the whole plot; smaller misses pass, and heights there
   may be wrong by a metre or more.
6. **Cost.** On a synthetic plot of 1,692,379 points (about 170 per m², the
   densest plot's size) the declared run took 0.4 s and its heights 0.5 s,
   with a peak of 0.63 GB; `mcc()` took 40 s with 0.58 GB.
7. **Plumbing test of the row-exact SegmentAnyTree route.** After the parity
   check passes and before the first plot of this study, the parity cell is
   also run once through the row-exact route, staged as the plots are (an
   uncompressed copy with `src_index` 1 to n). It must return one label per
   input row with `src_index` intact; if it does not, SegmentAnyTree is not
   run in this study. Its instances are set beside those of the arm's route
   for that cell as description: the number of instances of each route, and
   how many apexes (highest points) of each lie within 1 m of an apex of the
   other. No score is involved. The same declaration is made in the TEMPL
   comparison's amendment.
8. **Splits and merges** are reported per plot and method as description,
   from the scorer's overlap table (`hainan_split_merge`): a scored tree is
   split when two or more predictions each hold at least a quarter of its
   rows, and a prediction merges when it holds at least a quarter of the rows
   of each of two or more scored trees. One half was proposed. A quarter is
   declared instead because predictions share no rows: at one half, a tree
   could be split only by two predictions holding exactly half each, so
   splits would almost never be counted.

#### Correction of 8 December 2026: the independent review's rulings

Made on 8 December 2026 by the protocol's author after an independent review
of this amendment, of the TEMPL comparison's amendment and of the shared
scorer, before any ground filter ran on a plot and before any method ran.
Where it conflicts with the notes above, this correction holds. The TEMPL
comparison declares the same scorer rules, parity check, container rules and
lock.

1. **The shared scorer** ([mask_score_lib.R](../scripts/mask_score_lib.R)),
   one for both studies:
   - F1 is 2 TP / (2 TP + FP + FN), so it is 0, not missing, when there is no
     true positive; it cannot be undefined, because every call has a scored
     tree. Precision stays undefined when no prediction is counted.
     `panoptic_quality` is unchanged for its earlier callers.
   - A scored tree without rows after exclusion stays in every denominator
     as a false negative with coverage 0, and is listed. This corrects the
     earlier statement that such trees are not counted; for this study it is
     latent, since no row is excluded.
   - Splits and merges have one definition, the TEMPL amendment's: a scored
     tree is merged when one prediction holds more than half of its rows and
     more than half of another scored tree's; split when no prediction holds
     more than half of its rows but predictions together do; missed when
     predictions together hold at most half. The quarter declared in item 8
     of the previous correction is withdrawn: it was right for splits but
     does not carry to merges, and two definitions on one output would not
     be comparable.
   - Guards: pooling refuses rows of more than one method or variant and a
     plot set other than the declared one (this study declares all six); a
     paired comparison refuses two methods scored under different settings
     (overlap choice, variant, instance filter); the excluded rows must be
     given explicitly; labels must be numbers that are 0, missing or positive
     whole numbers within range; a tree listed twice among the classes is
     refused; several class dimensions are scored one call each. An IoU of
     exactly 0.5 with both a scored and an ignored tree goes to the lower tree
     number, whichever role it has.
   - Intervals and paired comparisons resample whole plots, take the number
     of draws and the seed from the caller (this study: 10,000 draws, seed
     20261208; the TEMPL comparison declares its own), support coverage,
     recall, precision and F1, and stop rather than drop a draw whose measure
     is undefined.
2. **Instance filter.** Decision 11 names the contrast the FGI-EMIT
   development comparison measured; that comparison scored only predictions
   of at least 40 points and at least 1.5 m of height extent. The same filter
   is the primary for every method and for the bundled predictions alike: a
   prediction with fewer rows, or a smaller range of `z` over all its rows,
   is unassigned before matching. Scoring without the filter is a
   sensitivity. The primary rows are those with the filter and with −1 rows
   dropped from overlaps.
3. **Decision 10's reason is corrected.** The audit found the labels'
   completeness undocumented and 8.8 to 32% of each plot's points labelled
   −1, so the earlier reason does not hold. F1 at an overlap of 0.5 stays the
   primary measure for comparability with the FGI-EMIT development
   comparison. Precision describes only the predictions the labels can judge
   (an unmatched prediction lying mostly on unlabelled or ignored rows is
   left out), as the TEMPL amendment says.
4. **Criterion 5 of the terrain test.** As corrected above, criteria 1, 2
   and 4 pass plots with no ground return at all, so the test could not show
   that a terrain source exists, which item 7 of Amendment 1 requires. A
   fifth criterion is added. It reads the reference labels and no method
   output, and decides admission only; nothing from the labels enters any
   method's input. For each scored tree it takes the height above the
   declared terrain of the tree's lowest labelled point (its point of lowest
   `z`), the terrain interpolated beneath that point. A plot passes when at
   least 80% of its scored trees lie within −0.5 to +1.0 m and their median
   lies within −0.25 to +0.5 m. The window is asymmetric because occlusion
   can only raise a tree's lowest labelled point above the ground, while a
   terrain resting on vegetation puts it below. The thresholds were fixed on
   the synthetic plots below (`MODE=labels` of
   [hainan_terrain_synthetic.R](../scripts/hainan_terrain_synthetic.R): 100 m
   plots, 28 to 43 points per m², trees with stems of 40 points reaching the
   stated height, the reviewer's cases included), before any plot was
   filtered. Terrain error is the declared terrain minus the truth (median)
   and its absolute 95th percentile; the next three columns describe the
   scored trees' lowest-point heights.

   | Case | ° | Kind | Terrain error, median / 95th (m) | Median height (m) | Share within −0.5 to +1.0 m | Criterion 5 | Criteria 1, 2, 4 |
   | --- | ---: | --- | --- | ---: | ---: | --- | --- |
   | ground everywhere, stems to the ground | 11 | correct | 0.00 / 0.30 | 0.00 | 0.958 | pass | pass |
   | ground everywhere, stems to the ground | 31 | correct | 0.00 / 0.70 | 0.00 | 0.934 | pass | pass |
   | ground everywhere, stems to the ground | 45 | correct | 0.00 / 0.60 | 0.00 | 0.950 | pass | pass |
   | ground in gaps 10%, stems to the ground | 11 | cloth on understorey | 1.32 / 1.90 | −0.95 | 0.267 | fail | pass |
   | ground in gaps 10%, stems to the ground | 31 | cloth on understorey | 1.35 / 1.97 | −0.94 | 0.217 | fail | pass |
   | ground in gaps 30%, stems to the ground | 31 | cloth on understorey | 1.12 / 1.83 | 0.00 | 0.376 | fail | pass |
   | gaps 10%, understorey 2 to 6 m, stems to the ground | 31 | cloth on understorey | 2.30 / 3.16 | −1.93 | 0.113 | fail | pass |
   | no ground, stems to the ground | 11 | cloth on understorey | 1.45 / 1.97 | −1.24 | 0.116 | fail | pass |
   | no ground, stems to the ground | 31 | cloth on understorey | 1.47 / 2.07 | −1.22 | 0.127 | fail | pass |
   | no ground, stems to the ground | 45 | cloth on understorey | 1.42 / 2.08 | −1.12 | 0.203 | fail | pass |
   | no ground, understorey 2 to 6 m, stems to the ground | 31 | cloth on understorey | 2.55 / 3.22 | −2.42 | 0.008 | fail | pass |
   | sparse ground 0.2 per m², stems to the ground | 31 | cloth on understorey | 1.30 / 1.89 | −0.98 | 0.285 | fail | pass |
   | sparse ground 0.05 per m², stems to the ground | 31 | cloth on understorey | 1.42 / 2.03 | −1.26 | 0.198 | fail | pass |
   | no returns near the ground (understorey 2 to 6 m, stems from 5 m) | 31 | cloth on understorey | 2.55 / 3.24 | +2.58 | 0.000 | fail | pass |
   | no ground, crowns only | 31 | cloth on understorey | 1.47 / 2.08 | +9.94 | 0.000 | fail | pass |
   | ground everywhere, ravine and ridge | 31 | information | −0.01 / 3.77 | 0.00 | 0.487 | fail | criterion 1 fails |
   | ground everywhere 1 per m², ravine and ridge | 31 | information | 0.01 / 3.48 | 0.00 | 0.387 | fail | criteria 1 and 2 fail |
   | sparse ground 0.5 per m², stems to the ground | 45 | information | 0.51 / 1.70 | 0.00 | 0.602 | fail | pass |
   | no ground, no understorey, stems from 4 m | 31 | information | 9.64 / 12.05 | −5.27 | 0.000 | fail | criterion 2 fails |

   The rule passes the three correct cases, with at least 93.4% of trees
   inside the window, and rejects every case where the cloth rests on
   understorey, where at most 37.6% are inside. Gaps covering 30% of the area
   keep the median at 0, so the share decides there. The criterion assumes
   that the labels reach each tree's stem base. If they stop short, from
   occlusion or from how the trees were labelled, the plot fails even with a
   correct terrain, and the methods are not run; that is the conservative
   direction. The decision over plots stays: all six must pass every
   criterion. Otherwise the six methods are recorded as "terrain source not
   established" and are not run. If they run, they are reported in a separate
   block, with the terrain caveat beside every number, and outside every
   paired statement.
5. **Criterion 1 on steep features.** Criterion 1 may reject a plot on its
   steepest features even where ground exists: the rise between neighbouring
   5 m cell minima reaches 12.6 to 18.4 m on the six plots, and on the
   reviewer's synthetic ravine and ridge with ground returns everywhere it
   failed. With the rule that all six plots must pass, one such plot stops
   the six methods.
6. **A figure corrected.** In item 1 of the previous correction, "found 7% of
   the ground" refers to the earlier 60 m test slope (6.7%). On the 100 m
   plot of that correction's table, the cloth of 1 m found 11.0% of the
   ground at 31 degrees.
7. **The SegmentAnyTree parity check**, replacing the one of decision 2 and
   item 7 of the previous correction, declared identically in the TEMPL
   comparison's amendment and done once for both studies before any plot of
   either. The image of the paper's runs gave byte-identical labels when run
   again, so identity is the bar.
   - (a) Inside the rebuilt image, the checkpoint's SHA-256 equals the
     repository's record (`0b4d74b4…` in `docs/model-provenance.json`).
   - (b) SJER_046 (the first plot of SJER's `adopted` population in plot-ID
     order, resolved from the sealed frozen root without opening any
     result), at native density, through the arm's own route
     (`run_segmentanytree.py`, the merged file), run twice: each run's
     partition of the clip is identical to the stored labels of the paper's
     run up to renumbering of the instances.
   - (c) A dense cell through the row-exact route both studies use:
     FGI-EMIT development plot 1001, by rule the first plot of the FGI-EMIT
     development pilot whose stored row-exact prediction was made by the
     image the NEON arm used (`27ce258d…`, as `docs/model-provenance.json`
     records). Its records (the pilot and its two reruns) name that image,
     and the three stored predictions are byte-identical (SHA-256
     `4aaee854…`, 2,946,895 rows). Its input is staged as this study stages a
     plot, an uncompressed copy with `src_index` 1 to n, and run once. Its
     output must hold one label per row, keep `src_index` intact, and give a
     partition identical to the stored prediction's up to renumbering.
   - The image passes only if (a), (b) and (c) all hold. Its ID is then
     recorded and pinned, and each study's runner refuses SegmentAnyTree
     without that record (`hainan_gpu_command` does). Short of identity, the
     agreement is reported (the share of points in instances that map one to
     one, the instance counts, and, for the NEON cell, the matched stems),
     SegmentAnyTree is run in neither study, the matter goes back to the
     protocol's author, and no other contrast is substituted. An instance
     count means the instances in the clip (234 in the stored SJER_046
     result), not the detections in the plot's core (59).
   - The rebuild records everything that can be pinned: the base image's
     digest, the commit of every repository it clones, and a full package
     freeze. It is not the paper's image byte for byte.
8. **The plumbing run.** After the parity check, SJER_046 is also staged
   exactly as this study stages its plots and run once through the row-exact
   route. It passes when it holds one label per input row with `src_index`
   intact, and when its partition is identical up to renumbering to the
   partition of (b) on every row whose coordinates are unique in both
   outputs. Rows with repeated coordinates are left out of that comparison,
   counted and reported. The reason, read from the code: both routes take the
   same labels that the model assigns to every input row; the arm's route
   then joins them to the rows by a text key of the coordinates, which
   multiplies rows that share coordinates, and writes them on a 1 mm grid.
   SJER_046's raw clip has 4 rows repeating another row's coordinates, and
   the stored output 16.
9. **Containers and host runs.** Every container runs as the calling user,
   with no network, `PYTHONDONTWRITEBYTECODE=1`, a 16 GB memory cap, an 8 GB
   `/dev/shm` without `--ipc=host`, and every mount read-only except the
   run's own output directory. The parity runs use the same flags. If the
   row-exact driver cannot write the paths it rewrites inside the image
   (`/opt/segment-any-tree`, its `conf/eval.yaml`,
   `/home/nibio/mutable-outside-world`), that is fixed in the rebuilt image,
   recorded in the build and never in the release's code, and the parity runs
   are then repeated in full. SegmentAnyTree never runs as root. Before each
   run the host must have 14 GB available for a container and 8 GB for a CPU
   method, and the run takes the lock shared with the TEMPL comparison, a
   directory created atomically at `work/locks/mask-comparison.lock` next to
   the job directories. Each run's receipt names its actual workspace.
   TreeisoNet (on the host) and Treeiso run under a watchdog that stops them
   when available host memory falls below 6 GB, with their peak memory
   recorded and no address-space limit, since CUDA reserves address space.
   A stopped run is a failed run, re-run once only for a fault of the
   machine. The CPU methods record their peak memory. The GPU runs are made
   with the other service on the card stopped, which the repository owner
   has allowed.
10. **Densities, disclosed.** Every plot lies below the learned models'
    training densities: all six below the FOR-instance plots at the core of
    ForestFormer3D's and ForestMamba's training (498 to 9,529 points per m²)
    and below TreeisoNet's drone scans (about 1,160); regions 4 (47.3) and 6
    (18.8) below the 50 points per m² above which SegmentAnyTree's paper
    reports stable results; and three plots, regions 1 (80.0), 4 and 6,
    below the roughly 100 points per m² under which ForAINet, ForestFormer3D's
    predecessor, deteriorates.
11. **The driver's stages.** [compare_hainan_masks.R](../scripts/compare_hainan_masks.R)
    now has, besides its cost and staging stages, the terrain test (run once),
    the height copies (only when the terrain is admitted), the CPU runs, the
    GPU commands (built and printed, never run by the driver) and the
    scoring, each tested on synthetic data.

#### Correction of 8 December 2026: the second review

Made on 8 December 2026 by the protocol's author after a second independent
review, before any ground filter ran on a plot and before any method ran. It
holds over every note above where they conflict.

1. **Ruling.** The six methods that need heights above ground or a ground
   class (Li 2012, AMS3D, `ptrees`, TreeisoNet, ForestMamba and Treeiso) are
   not run on these plots, and the terrain test is not run. They are recorded
   as "terrain source not established". The release holds no ground class and
   few ground returns, and the synthetic evidence shows that neither a
   label-free test nor a test that reads the labels can establish that a
   derived terrain is right on these plots. Numbers from methods run on a
   terrain that cannot be shown to be right could not be interpreted. The
   decision is blind to any outcome on the plots: no ground filter has run on
   them. A future release with a ground class could change this.
2. **The evidence.** The candidate second runs of criterion 3
   (`terrain_synthetic.csv`), the cases of criterion 5
   (`terrain_labels.csv`, `terrain_label_heights.csv`), both from
   [hainan_terrain_synthetic.R](../scripts/hainan_terrain_synthetic.R), and
   the reviewer's adversarial cases of criterion 5:

   | Case | Terrain error, median / 95th (m) | Share within −0.5 to +1.0 m | Median height (m) | Criterion 5 | Admitted |
   | --- | --- | ---: | ---: | --- | --- |
   | no ground, understorey 1 to 3 m, stems labelled from 0.8 m | 1.46 / 2.08 | 0.653 | 0 | fail | no |
   | no ground, understorey 1 to 3 m, stems labelled from 1.0 m | 1.47 / 2.07 | 0.797 | 0 | fail | no |
   | no ground, understorey 1 to 3 m, stems labelled from 1.5 m | 1.49 / 2.08 | 0.950 | 0 | pass | yes |
   | gaps 10%, stems labelled from 1.0 m | 1.35 / 2.00 | 0.760 | 0 | fail | no |
   | sparse ground 0.2 per m², stems labelled from 1.0 m | 1.34 / 1.98 | 0.719 | 0 | fail | no |
   | no ground, understorey 2 to 6 m, stems labelled from 2.0 m | 2.56 / 3.25 | 0.661 | 0 | fail | no |
   | correct terrain, stems labelled from 0.5 m | 0.00 / 0.52 | 0.828 | 0.62 | fail | no |
   | correct terrain, stems labelled from 1.0 m | 0.00 / 0.56 | 0.083 | 1.16 | fail | no |
   | correct terrain, stems labelled from 1.5 m | 0.00 / 0.51 | 0.033 | 1.64 | fail | no |
   | correct terrain, stems labelled from 2.0 m | 0.00 / 0.39 | 0.008 | 2.17 | fail | no |

   When the labels and the ground share the same occlusion (stems labelled
   from 1.5 m, no ground return), each tree's lowest labelled point becomes a
   vertex of the cloth, so a terrain 1.5 m too high is admitted. Correct
   terrain is rejected when stems are labelled from 0.5 m or higher, and,
   as the review also found, on slopes where low branches lie downslope of
   the stem. No check that uses the labels alone can separate "the labels
   reach the stem base" from "the terrain is right".
3. **Withdrawn.** In item 4 of the previous correction, "rejects every case
   where the cloth rests on understorey" and "If they stop short, from
   occlusion or from how the trees were labelled, the plot fails even with a
   correct terrain, and the methods are not run; that is the conservative
   direction" are withdrawn: the cases above contradict both. The terrain
   code and its tests remain in the repository as the record of what was
   tried; the driver refuses the terrain, height-copy and CPU stages, so that
   nothing runs them by accident.
4. **What remains.** The comparison is SegmentAnyTree and ForestFormer3D,
   with the bundled predictions as their own row. The sensitivity of
   ForestFormer3D on heights (decision 3) is not made. Decisions 4 to 8 and
   their run limits concern only the six methods and lapse; the Treeiso defect
   stays a finding.
5. **One parity procedure for both studies**, implemented once in
   [sat_parity_check.R](../scripts/sat_parity_check.R) with
   [sat_parity_lib.R](../scripts/sat_parity_lib.R), which the TEMPL comparison
   uses unchanged. It replaces item 7 of the review's rulings where they
   differ:
   - (a) the checkpoint's SHA-256 inside the rebuilt image equals the
     repository's record;
   - (b) SJER_046 at native density through the arm's own Python entry point
     (`run_segmentanytree.py`, as the NEON arm called it) with the studies'
     container flags (the calling user, read-only mounts except the run's own
     output, a 16 GB memory cap, an 8 GB `/dev/shm`, no `--ipc=host`), run
     twice, each identical to the paper's stored labels up to renumbering;
   - (c) FGI-EMIT plot 1001's stored input, unchanged, through the row-exact
     route with the same flags, identical to the stored prediction up to
     renumbering, with one label per row.
   - The image passes only if (a), (b) and (c) hold. The script then writes
     the parity record with the image ID at one fixed path,
     `work/sat_parity/segmentanytree_parity.json` under the repository's own
     work directory, which both studies' runners check.
   - Each study's plumbing run is separate and comes after the image has
     passed: the parity cell staged as that study stages its plots, through
     the row-exact route, with the declared rule (identity up to renumbering
     on rows whose coordinates are unique in both outputs). This study's run
     is `MODE=plumbing STUDY=hainan`, and its record,
     `<job>/hainan/comparison/sat_plumbing.json`, decides whether
     SegmentAnyTree runs here, not whether the image passes.
   - If dropping `--ipc=host` breaks SegmentAnyTree's clustering pool (the
     benchmark's runner notes that the arm needed it), SegmentAnyTree goes
     back to the protocol's author; it is not run again with the old flags.
6. **A ForestFormer3D smoke run** before the first plot, in the same script:
   SJER_046 at native density through the arm's own entry point
   (`ff3d_entry.sh`, whole scene) with the studies' flags. It must complete
   with one label per input row. ForestFormer3D does not repeat bit for bit:
   the [repeat study](../results/learned-repeat-results.md) found the same
   counts in 18% of the native cells. So identity is not required, and the
   measure and threshold are fixed now, before any run. The measure is the
   share of instances matched one to one at an IoU of at least 0.5 (over the
   larger instance count) and the change in the instance count. The
   threshold is a matched share of at least 0.80 and a count within 10% of
   the stored labels'. The reason: comparing the paper's stored run with its
   stored repeat on all 106 native cells (`MODE=ff3d_baseline`, which reads
   stored outputs only), no cell repeated exactly, the matched share was at
   least 0.842 (median 0.912) and the count changed by at most 7.0%; on
   SJER_046, 0.949 and 1.5%. A failure goes back to the protocol's author.
7. **A real GPU runner.** `STAGE=gpu` runs the containers itself, one at a
   time, each after the memory gate and under the shared lock, with its
   timeout and a receipt holding the command, the workspace, the exit status,
   the seconds and the peak memory of its host processes. It stops at the
   first failure, which goes back to the protocol's author; `PRINT=1` only
   builds the commands. SegmentAnyTree needs the passing parity record and
   this study's passing plumbing record for the same image.
8. **The lock** is one fixed path for both studies,
   `work/locks/mask-comparison.lock` under the repository's own work
   directory (found from the git common directory, the same from every
   worktree), taken through one helper, `mask_lock` of
   [mask_run_lib.R](../scripts/mask_run_lib.R).
9. **Scorer residuals.** The interval and paired functions fix R's
   generators to Mersenne-Twister, Inversion and Rejection, and restore the
   caller's generator and random state afterwards. `mask_pool_classes`
   refuses missing columns or counts, counts that do not add up, a class twice
   in one plot and rows of several methods, variants or settings.
10. **The instance filter, disclosed.** It measures a prediction's height
    extent in elevation. On these slopes a low fragment spread across the
    slope can reach 1.5 m of extent through the ground's rise alone, so the
    filter is nominally the FGI-EMIT development comparison's but weaker
    here.

#### Note of 8 December 2026: the elevation halves

Item 2 reports, as description, recall of scored trees in the lower and
upper halves of each plot's elevation, a tree's elevation being that of its
lowest point. The halves were not defined further. They are split at the
midpoint between the lowest and highest elevation of the plot's scored
trees, and a tree at the midpoint is in the lower half. The rule was fixed in
the scoring stage (`hainan_tree_halves` in
[hainan_compare_lib.R](../scripts/hainan_compare_lib.R)) in commit `f62fbad`
at 21:39:16 local time (UTC+4), 24 seconds before the first scoring run
started (21:39:40, from that run's end and elapsed time). It is description
and tests nothing. This note is written after the scoring; the rule it
records was fixed before any score was computed.
