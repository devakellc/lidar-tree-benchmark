# MA-TreeSeg pilot: outcome, runtime checks and access to the release

## Outcome

The pilot ended in a no-go, read on 8 December 2026 by the rule written before
any run (the [pilot protocol](../docs/ma-treeseg-pilot-protocol.md) and its
Amendment 1). On both primary cells at 2 points/m² the released routine
stopped with its own error: no Segment Anything mask reached the shipped
score of 0.88 (0 of 405 and 0 of 121 prompts), and the shipped fallback cannot
complete. At native density it found 21 trunk candidates in SOAP_031's plot
core (the bar was 4) and none in WREF_002's (bar 7), and matched 8 of 34 and 0
of 69 reference stems (bars 13 and 8), so a full run over the benchmark's
plots is not justified.

All files named below are under the pilot's job folder
`work/ma_treeseg_pilot/run/`. The scores are in its `score-20261208T083046Z/`
folder. The first scoring, `score-20261208T075936Z/`, is superseded: it gave
the peak GPU memory in gibibytes under a gigabyte label. Among the columns
both scorings have, only that one differs; the decision, every count and
every label file are identical.

## Runtime checks

Run on 8 December 2026 in the image `matreeseg-sm120:2026-12-08` of the
[MA-TreeSeg runtime](../gpu/ma-treeseg-sm120/README.md), one container at a
time. Before each container the card's memory in use (310 MiB), its compute
processes (none) and the free memory were checked: by hand before the three
checks, and by the loop that started the cells before each cell. Both were
printed to the console and not saved to a file.

**Card check** (07:50:07 to 07:50:20 UTC; `checks/card-check/run.json`):

- the RTX 5090 reported compute capability 12.0 to torch 2.7.0+cu128;
- spconv's `PointToVoxel` and a sparse convolution ran on 5,000 synthetic
  points;
- `NIBIO.pth` loaded strictly into the network the routine builds, with no
  missing, unexpected or resized key, and one forward pass on 50,000
  synthetic points gave finite offsets, with a peak of 0.72 GB of GPU memory;
- the trunk-base module's own check took the `segment_anything` path, and
  Segment Anything ViT-H segmented a synthetic image in 3.8 s with a best mask
  score of 0.987 and a peak of 6.02 GB;
- the NVIDIA runtime accepted the read-only root file system.

**Installation check on the release's example** (07:50:43 to 07:51:06 UTC;
`checks/install-check/run.json` and the routine's own
`checks/install-check/work/output/plot_23_annotated_statistics.txt`). The
routine was called on `plot_23_annotated.npz` with the arguments the agent's
tool passes for the README's worked example (statistics on,
`cloth_filter_mode="auto"`), without running the agent.

- Path: Segment Anything. Of 47 prompts, 28 masks scored at least 0.88,
  giving 28 trunk bases. The slice lay 6.11 m above the plot's lowest point,
  0.65 m thick on each side, and held 11,265 points.
- 28 instances against the 28 labelled trees. 22 trees were recovered by the
  rule of Amendment 1 (more than half of a tree's points in one instance, and
  more than half of that instance's points the tree's own). Of the six others,
  five (trees 11, 14, 18, 25 and 27) have 57% to 98% of their points in an
  instance that a neighbouring tree dominates; tree 22's largest share in one
  instance is 49% (`post-run-20261208T083221Z/example.json`).
- The routine's own statistics: instance IoU 0.6748; instance precision,
  recall and F1 0.7500 (21 of 28 reference trees with an instance of IoU above
  0.5); semantic accuracy 0.9865; tree precision 0.9827, tree recall 0.9982,
  tree F1 0.9904.
- The release states no score for this example: its README gives scores only
  for the test of the agent's instructions, and its stored result files hold
  no segmentation metric (searched for the metric names), so there is nothing
  to set these beside.
- Time: 13.3 s for the call and 23 s for the container. Peak GPU memory:
  6.83 GB allocated, 8.42 GB reserved.
- With and without the recording wrapper the runs agree: the run without it
  (`checks/install-check-nowrapper/run.json`) has the same path, 28 instances
  and 22 recovered trees, and the two runs' `pred_instances` are identical on
  all 3,239,361 points (`checks/install-check-compare-labels.json`). No third
  run was needed.

**What the records prove.** The scoring checked each run record against the
committed runner, adapters and pins and against the pinned network
checkpoint, whose digest the runner computed from the file; each clip and
terrain raster against the sealed manifest; and the stored results files
against the protocol's SHA-256. On the host, at scoring time, it hashed both
checkpoints against their pins and checked the 14 code copies (eight cells,
six checks) against the release's listing, with no bytecode present
(`score-20261208T083046Z/decision.json`). Five limits remain.

- The run records' Segment Anything digest is a copy of the pin, written
  after the runner's own check of the file passed, so on its own it shows
  only that the check passed.
- Every run record was written by a process that also ran the release's
  code, so the checks made inside it guard against accidents, not against
  that code; the host-side checks see the files afterwards, not what
  happened during the run.
- An exception of any origin raised inside the routine's call is recorded
  as an error of the routine. Here both tracebacks end at the routine's own
  line 111.
- The check of the code copies requires at least one copy, not one for
  every run record; the 14 it checked are listed in `decision.json`.
- The outputs of the analyses made after the run record no digest of their
  scripts and were written 46 seconds before those scripts were committed.
  The independent review reproduced all of them, byte for byte, with the
  committed scripts.

## The eight cells

Run on 8 December 2026 from 07:52:34 to 07:54:32 UTC, one container at a time,
primary cells first; no cell was run twice. The primary cells, fed the clip of
heights above ground, decide. The secondary cells, fed the clip with ground,
are reported beside them and decide nothing. Each cell's record is
`cells/<cell>/out/run.json` with its messages in `messages.log`; the table
below comes from `score-20261208T083046Z/ma_treeseg_cells.csv`. Peak GPU
memory is in decimal gigabytes (10^9 bytes), allocated by PyTorch.

| Input | Plot | Rung | Outcome | Trunk bases from | Prompts (accepted) | Base points | In the core | Instances | Points in trees / background | Slice height (m) | Slice points | Call (s) | Peak GPU (GB) |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| primary | SOAP_031 | native | completed | Segment Anything | 353 (85) | 85 | 21 | 85 | 63,373 / 64,966 | 4.70 | 7,015 | 6.4 | 6.16 |
| primary | SOAP_031 | 2 points/m² | error, line 111 | fallback after no mask reached 0.88 | 405 (0) | 21 in the fallback's pair, unused | none | none | none | 4.65 | 890 | 5.8 | 6.14 |
| primary | WREF_002 | native | completed | Segment Anything | 238 (4) | 4 | 0 | 4 | 88,585 / 9,482 | 4.52 | 1,100 | 5.7 | 6.16 |
| primary | WREF_002 | 2 points/m² | error, line 111 | fallback after no mask reached 0.88 | 121 (0) | 2 in the fallback's pair, unused | none | none | none | 4.27 | 165 | 5.0 | 6.14 |
| secondary | SOAP_031 | native | completed | Segment Anything | 212 (15) | 15 | 1 | 15 | 66,186 / 62,153 | 6.18 | 2,417 | 5.8 | 6.16 |
| secondary | SOAP_031 | 2 points/m² | completed | Segment Anything | 253 (2) | 2 | 0 | 2 | 16,397 / 737 | 5.84 | 1,110 | 5.4 | 6.14 |
| secondary | WREF_002 | native | completed | Segment Anything, on the whole projection | 3 (2) | 2 | 2 | 2 | 89,507 / 8,566 | 21.19 | 0 | 6.5 | 6.16 |
| secondary | WREF_002 | 2 points/m² | completed | Segment Anything | 269 (2) | 2 | 0 | 2 | 10,758 / 10 | 11.57 | 486 | 5.5 | 6.14 |

"In the core" counts the trunk candidates of Amendment 1: base points that
label at least one point and lie in the plot core. "Points in trees" are the
points assigned to an instance; the rest are background. The slice height is
above the ground for the primary cells and above the clip's lowest point for
the secondary ones; the slice is 0.96 to 0.98 m thick on each side in the
primary cells. Both errors end in `ValueError: setting an array element with
a sequence. The requested array has an inhomogeneous shape after 1
dimensions.` raised at `point_cloud_segmentation.py` line 111, called from
line 888, after the message "SAM prompt mode did not generate valid results,
falling back to HDBSCAN".

Instances, matched stems, detections in the plot core, recall and precision,
within 4 m with the height gate
(`score-20261208T083046Z/ma_treeseg_comparison.csv`).
The stored SegmentAnyTree and ForestFormer3D counts come from their results
files under `work/paper_runs/neon/<SITE>/`, whose SHA-256 the scoring checked
against the protocol's table, and their instance counts from their persisted
instance clouds in `segmentanytree_instances/` and `forestformer3d_instances/`
there, read with the arms' own readers (equal, cell by cell, to the `n_apex`
of their results files). Each entry reads instances; matched, core
detections, recall, precision. A dash marks a precision with no detection in
the core.

| Plot | Rung | Reference stems | MA-TreeSeg primary | MA-TreeSeg secondary, decides nothing | SegmentAnyTree, stored | ForestFormer3D, stored |
| --- | --- | ---: | --- | --- | --- | --- |
| SOAP_031 | native | 34 | 85; 8, 23, 0.24, 0.35 | 15; 0, 1, 0.00, 0.00 | 281; 26, 55, 0.76, 0.38 | 226; 22, 48, 0.65, 0.42 |
| SOAP_031 | 2 points/m² | 34 | did not run | 2; 0, 0, 0.00, – | 112; 7, 17, 0.21, 0.35 | 247; 20, 46, 0.59, 0.41 |
| WREF_002 | native | 69 | 4; 0, 0, 0.00, – | 2; 0, 0, 0.00, – | 148; 6, 9, 0.09, 0.67 | 205; 16, 15, 0.23, 0.80 |
| WREF_002 | 2 points/m² | 69 | did not run | 2; 0, 0, 0.00, – | 66; 5, 5, 0.07, 1.00 | 159; 11, 11, 0.16, 0.82 |

A stem can be matched to a detection just outside the core, so matched stems
can exceed core detections (ForestFormer3D, WREF_002 native).

## The four criteria

Read on the four primary cells (`score-20261208T083046Z/decision.json`):

| Criterion | Bar at SOAP_031, WREF_002 | Value at SOAP_031, WREF_002 | State |
| --- | --- | --- | --- |
| 1. The routine runs on all four cells | all four | it ended with an error on both cells at 2 points/m² | not met |
| 2. Trunk candidates in the plot core at native density | at least 4, at least 7 | 21, 0 | not met |
| 3. Matched stems at native density | at least 13, at least 8 | 8, 0 | not met |
| 4. Matched stems at the 2 points/m² rung | at least 10, at least 6 | none: the routine did not run | not assessable |

The decision's own sentence (`score-20261208T083046Z/decision.txt`): "No-go,
read on the four primary cells (heights above ground): criterion 1 (the
routine runs on all four cells) not met: it ended with an error on SOAP_031 2
points/m2 and WREF_002 2 points/m2; criterion 2 (trunk candidates in the plot
core at native density) not met: SOAP_031 21 (at least 4), WREF_002 0 (at
least 7); criterion 3 (matched stems at native density) not met: SOAP_031 8
(at least 13), WREF_002 0 (at least 8); criterion 4 (matched stems at the 2
points/m2 rung) not assessable: SOAP_031 has no value (the routine did not
run), WREF_002 has no value (the routine did not run)."

The three states (met, not met, not assessable) were added to the scoring
after the GPU runs, when the two errors were known: commit `a865d47`, seconds
before the first scoring run. They changed no detection, matching, bar or
tolerance. Under the protocol's own two-state wording (go only if all four
hold), criterion 4 does not hold. The decision is the same either way.

## What the pilot shows and does not show

It shows how the released routine, with its shipped settings and its one
published checkpoint, `NIBIO.pth`, behaves on two plots of NEON airborne
laser data. It is not an accuracy estimate: two plots, no interval, and no
tuning. It says nothing about a retrained or repaired version of the method.

Two mechanisms were observed, and they are distinct.

- **No Segment Anything mask reached the shipped score of 0.88** in the two
  primary cells at 2 points/m² (0 of 405 and 0 of 121 prompts). Where few
  masks pass, there are few trunk bases, so each instance spans much of the
  clip: at WREF_002 native the primary cell's four instances hold 88,585
  points over the 4,900 m² clip, and none of their highest points lies in the
  20 m core.
- **The fallback that the shipped code cannot complete.** When no mask
  passes, the trunk-base module falls back to HDBSCAN and returns a pair (the
  bases and the slice points' cluster labels), which the routine's
  nearest-base step hands to `cKDTree` at `point_cloud_segmentation.py` line
  111, where it raises (finding 6 below). This is why the two primary cells at
  2 points/m² did not run.

A note, not something done: for those cells to complete, a repair would have
to change the fallback's returns (`detect_base_points_hdbscan()` returns a
pair at lines 391, 447, 448, 451 and 453, and `detect_base_points_sam3()`
passes it on) or the routine's call of it (lines 861 to 876). The protocol
does not allow either, and whether the routine would then complete was not
tested. At WREF_002 the fallback's pair held 2 bases, so a completed run there
could have given at most 2 instances and so at most 2 matched stems, against
criterion 4's bar of 6.

**The slices, an analysis made after the run and outside the protocol**
(`post-run-20261208T083221Z/slices.csv`, from
[`scripts/ma_treeseg_post_run.R`](../scripts/ma_treeseg_post_run.R)). The nine
slices Segment Anything was shown, ordered by the points drawn per square
metre of the clip (of the example's 27.8 m by 27.8 m extent):

| Cloud | Slice points | Points drawn per m² | Pixels per metre | Prompts | Accepted | Share accepted |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| WREF_002, native, secondary | 0; the whole projection, 89,507 points, was drawn | 18.27 | 12.1 | 3 | 2 | 0.67 |
| Release's example | 11,265 | 14.54 | 42.2 | 47 | 28 | 0.60 |
| SOAP_031, native, primary | 7,015 | 0.87 | 9.5 | 353 | 85 | 0.24 |
| SOAP_031, native, secondary | 2,417 | 0.30 | 9.4 | 212 | 15 | 0.071 |
| WREF_002, native, primary | 1,100 | 0.22 | 12.2 | 238 | 4 | 0.017 |
| SOAP_031, 2 points/m², secondary | 1,110 | 0.14 | 9.4 | 253 | 2 | 0.0079 |
| SOAP_031, 2 points/m², primary | 890 | 0.11 | 9.5 | 405 | 0 | 0 |
| WREF_002, 2 points/m², secondary | 486 | 0.099 | 12.2 | 269 | 2 | 0.0074 |
| WREF_002, 2 points/m², primary | 165 | 0.034 | 12.2 | 121 | 0 | 0 |

Across the nine, a smaller share of prompts was accepted where fewer points
per square metre were drawn, with one inversion: WREF_002's secondary slice
at 2 points/m² (0.099 per m², 2 of 269 accepted) above SOAP_031's primary
slice at that rung (0.11 per m², 0 of 405). The ordering counts WREF_002's
native secondary cell by the projection the routine drew, since its slice
held no point. The two secondary slices at 2 points/m² were about as sparse
as SOAP_031's primary one (0.14 and 0.099 against 0.11 points per m²) and
still had 2 masks accepted each. The clouds also
differ in extent, and so in the pixels per metre of the image Segment
Anything was shown (42 for the example's slice, which spans 20.1 m, against
about 9.5 for SOAP_031 and 12 for WREF_002), and in site; two plots cannot
separate these.

The secondary cell of WREF_002 at native density shows the elevation input's
weakness that Amendment 1 anticipated. The network called the clip's
low-noise outliers tree, so the tree points' z range spanned 211.9 m, the
slice lay 21.19 m above the clip's lowest point, 4.24 m thick on each side,
and it held none of the tree points; the routine then used the whole cloud
seen from above, which gave 3 prompts, 2 accepted masks and 2 instances. Like
every secondary cell, it decides nothing.

**The tree and non-tree calls, an analysis made after the run and outside
the protocol** (`post-run-20261208T083221Z/labels.csv`). The only reference
used is the provider's ground class (LAS class 2) of each cell's sealed clip;
no tree or non-tree truth exists for these clips. For the two cells that
ended with an error, the calls are those of the tree points the routine wrote
before it stopped.

| Cell | Points | Ground class | Not ground | Called tree | Ground-class points called tree |
| --- | ---: | ---: | ---: | ---: | ---: |
| SOAP_031, native, primary | 128,339 | 58,187 | 54.7% | 63,373 (49.4%) | 318 (0.5%) |
| SOAP_031, native, secondary | 128,339 | 58,187 | 54.7% | 66,186 (51.6%) | 2,412 (4.1%) |
| SOAP_031, 2 points/m², primary | 17,134 | 8,363 | 51.2% | 14,993 (87.5%) | 6,299 (75.3%) |
| SOAP_031, 2 points/m², secondary | 17,134 | 8,363 | 51.2% | 16,397 (95.7%) | 7,641 (91.4%) |
| WREF_002, native, primary | 98,067 | 4,177 | 95.7% | 88,585 (90.3%) | 1,412 (33.8%) |
| WREF_002, native, secondary | 98,073 | 4,177 | 95.7% | 89,507 (91.3%) | 2,630 (63.0%) |
| WREF_002, 2 points/m², primary | 10,767 | 584 | 94.6% | 10,747 (99.8%) | 573 (98.1%) |
| WREF_002, 2 points/m², secondary | 10,768 | 584 | 94.6% | 10,758 (99.9%) | 580 (99.3%) |

At native density the share called tree lies a few points below the share
the provider does not class as ground (SOAP_031 49% and 52% against 55%;
WREF_002 90% and 91% against 96%). At 2 points/m², in both plots and both
inputs, most ground-class points are called tree (75% to 99%). WREF_002's
ground class is small at native density (4,177 points, 4%), and a third of it
in the primary cell and nearly two thirds in the secondary cell are called
tree.

## What follows

- No full run over the benchmark's plots and density rungs: the protocol's
  rule gives a no-go.
- Nothing in the manuscript or its tables changes. MA-TreeSeg was never one
  of the paper's arms, and these numbers are not an accuracy estimate.
- A later attempt would need a new decision and a new protocol, written
  before any run: a version of the routine whose fallback completes (a change
  to the release's code), another mask threshold or slice (a change of the
  shipped settings), or weights trained on airborne clouds would each be a
  method other than the one released. The paper's full text, not yet read,
  may state the training data and densities of `NIBIO.pth`.

## Reproducing the run

The release and the Segment Anything checkpoint are expected where the
[runtime's README](../gpu/ma-treeseg-sm120/README.md) says; the clips and the
reference stems are read from the paper's job directory and never written.

```sh
J="$CLAUDE_JOB_DIR/ma_treeseg_pilot/run"
bash gpu/ma-treeseg-sm120/run_container.sh card-check OUT="$J/checks/card-check" ALLOW_GPU=1
bash gpu/ma-treeseg-sm120/run_container.sh install-check OUT="$J/checks/install-check" ALLOW_GPU=1
bash gpu/ma-treeseg-sm120/run_container.sh install-check \
  OUT="$J/checks/install-check-nowrapper" ALLOW_GPU=1 WRAPPER=0
python3 -I gpu/ma-treeseg-sm120/ma_treeseg_adapters.py compare-labels \
  "$J/checks/install-check/work/output/plot_23_annotated_segmented.npz" \
  "$J/checks/install-check-nowrapper/work/output/plot_23_annotated_segmented.npz" \
  > "$J/checks/install-check-compare-labels.json"
Rscript scripts/ma_treeseg_pilot.R STAGE=prepare SRC="$CLAUDE_JOB_DIR/paper_runs" OUT="$J"
for c in SOAP_031_native_primary SOAP_031_2_primary WREF_002_native_primary \
         WREF_002_2_primary SOAP_031_native_secondary SOAP_031_2_secondary \
         WREF_002_native_secondary WREF_002_2_secondary; do
  bash gpu/ma-treeseg-sm120/run_container.sh cell CELL="$J/cells/$c" ALLOW_GPU=1
done
Rscript scripts/ma_treeseg_pilot.R STAGE=score SRC="$CLAUDE_JOB_DIR/paper_runs" OUT="$J"
# Analyses made after the run, outside the protocol:
Rscript scripts/ma_treeseg_post_run.R OUT="$J"
```

## Access to the release

This part is the history of the desk stage that came before the run:
obtaining, recording and reading the published release.

On 8 December 2026 a person downloaded the release's five files through the
dataset's landing page in a web browser. All five match the sizes and SHA-256
digests that Dryad publishes, checked with no network request (route "local
copy" in the inventory script's words; see [How to
reproduce](#how-to-reproduce)). The day before, no file could be obtained by
a script without an account, as recorded below:

- Dryad's application programming interface (API), the addresses a script
  uses to read a dataset, answers each file's download with HTTP 401 and asks
  for a bearer token, a credential of a Dryad account sent with each request.
- The API's version archive, a single zip of a version's files that Dryad
  offers without an account, answers HTTP 405: the dataset is too large.
- The download links of the dataset's web page (its landing page) answer
  HTTP 403. The answers suggest that the refusal comes from the load balancer
  in front of Dryad's servers, not from Dryad's application (see below).

Two records are kept. The pinned record,
[`docs/ma-treeseg-assets.json`](../docs/ma-treeseg-assets.json), holds the
release's public metadata of 7 December 2026, with the SHA-256 digest that
Dryad publishes for every file; it is the reference that later checks read
and is not overwritten. The record of the 8 December check,
[`docs/ma-treeseg-assets-local-copy-2026-12-08.json`](../docs/ma-treeseg-assets-local-copy-2026-12-08.json),
lists each file as obtained by the route "local copy", verified against the
pinned digests, and the members of each archive with their sizes and SHA-256.

During the desk stage the release's code was read as text, and imported once
inside the runtime's container with no network and no GPU to check that it
imports; nothing from it was called, no checkpoint (a file of trained network
weights) was loaded and no model was run. The [pilot
protocol](../docs/ma-treeseg-pilot-protocol.md) fixed what the pilot does
before the GPU phase, whose results open this page.

## Why the pilot

MA-TreeSeg is described by Zhao et al. (2026) in Methods in Ecology and
Evolution ([paper](https://doi.org/10.1111/2041-210X.70434)), with code and
weights on Dryad ([release](https://doi.org/10.5061/dryad.7h44j108r)). Its
README summarises the method: a neural network labels each point as tree or
non-tree and predicts its offset to three anchors on the trunk (bottom, middle
and top); trunk positions are read from a horizontal slice of the cloud, and
each tree point is assigned to a trunk.

The [SegmentAnyTree grouping-radius check](segmentanytree-radius-results.md)
found that on sparse airborne clouds a grouping radius that keeps trees apart
does not join a tree's points, and one that joins them merges trees: with
three times the point spacing SegmentAnyTree grouped 0.65 and 0.40 of its
tree points at 2 and 1 point/m² (0.23 and 0.05 at its upstream radius), but
about half of the grouped points then sat in instances holding two or more
mapped stems. Whether an explicit trunk cue helps was outside that check.
MA-TreeSeg's trunk slice is such a cue, and the authors' own sparse examples are
subsamples of ground-based scans. The pilot would run it on two plots of the
benchmark's [frozen clips](frozen-clips-results.md): each plot's cloud cut once
and kept unchanged for every method, at native density (before any thinning) and
at each rung of the density ladder (the clip thinned to 8, 4, 2 or 1 points/m²
of all returns, that is of every recorded echo).

## How to reproduce

```sh
Rscript scripts/inventory_ma_treeseg_assets.R \
  OUT="$CLAUDE_JOB_DIR/ma_treeseg_pilot" FETCH=0
```

[`inventory_ma_treeseg_assets.R`](../scripts/inventory_ma_treeseg_assets.R)
records the routes below; its header lists what a run folder holds. This form
makes the metadata requests and one HEAD request (one that asks for a file's
status, size and date, not its content) and keeps its record in its run folder.
The committed record came from `FETCH=1 RECORD=docs/ma-treeseg-assets.json`,
which also tries every download, so it would fetch the whole release
(566,761,448 bytes) if a route opened, and overwrites the committed record.
The files downloaded in a browser were checked with no network request:

```sh
Rscript scripts/inventory_ma_treeseg_assets.R \
  PINNED=docs/ma-treeseg-assets.json FROM=<folder of the five files> \
  OUT="$CLAUDE_JOB_DIR/ma_treeseg_pilot"
```

This reads the file list and digests from the pinned record, records each
file found in the folder under its own name as route "local copy" (the file
name only, not the folder), and unpacks each verified archive into its own
folder with a listing of member paths, sizes and SHA-256. The job folder
`work/ma_treeseg_pilot` holds four online runs of 7 December (17:37:55,
17:38:56, 17:51:10 and 18:11:41 UTC; the pinned record is the last, and the
first, made before the record took its present form, left empty download
folders) and the offline run of 8 December (05:20:24 UTC), whose record is
the second file above. The browser's download folder also held five small
files that a Mac writes beside copied files (names beginning `._`); they are
not release files and are not in either record.

## Routes tried

All on 7 December 2026 (UTC), by the inventory runs and by manual probes
from 17:27 to 18:09, with the same status every time a route was repeated (the
landing page's HTML differs on every fetch).

| Route | URL | Answer |
| --- | --- | --- |
| API: dataset, versions, current version, file list | `https://datadryad.org/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r` and its `/versions`; `https://datadryad.org/api/v2/versions/468145` and its `/files` | 200; one version, five files on one page |
| API, file download (each of the five files) | `https://datadryad.org/api/v2/files/<id>/download` | 401, `{"error":"Unauthorized, must have current bearer token"}` (56 bytes), server Apache |
| API, version archive | `https://datadryad.org/api/v2/versions/468145/download` | 405, "The dataset is too large for zip file generation. Please download each file individually." (89 bytes), server Apache |
| API, dataset download | `https://datadryad.org/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r/download` | 401, same answer as the file download |
| Landing page and its link set | `https://datadryad.org/dataset/doi:10.5061/dryad.7h44j108r` and `.../linkset.json` | 200; the README rendered; no Zenodo record linked for the software |
| Landing page, file link (each of the five files) | `https://datadryad.org/downloads/file_stream/<id>` | 403, a 118-byte "403 Forbidden" page, server `awselb/2.0` |
| Landing page, README's file link with curl's default user agent, and as a HEAD request (manual probes, 17:28 and 18:09) | `https://datadryad.org/downloads/file_stream/5000415` | 403, same page; the HEAD answer has the same status, server and length |
| Landing page, file list for its download button (a manual probe at 17:28 and the first three script runs; the current script does not call it) | `https://datadryad.org/downloads/zip_assembly_info/468145` | 403, same page |
| DataCite, the registry of the DOI and its metadata | `https://api.datacite.org/dois/10.5061/dryad.7h44j108r` | 200 |
| Segment Anything checkpoint, HEAD only | `https://dl.fbaipublicfiles.com/segment_anything/sam_vit_h_4b8939.pth` | 200, 2,564,550,879 bytes, last modified 4 April 2023 |
| Paper metadata: Crossref (the journal's DOI registry) and OpenAlex (an open index of papers) | `https://api.crossref.org/works/10.1111/2041-210X.70434`, `https://api.openalex.org/works/https://doi.org/10.1111/2041-210x.70434` | 200 |
| Paper, publisher's pages: DOI redirect, `full`, `full-xml`, `pdf` and `pdfdirect` | `https://besjournals.onlinelibrary.wiley.com/doi/...`, `https://onlinelibrary.wiley.com/doi/pdfdirect/10.1111/2041-210x.70434` | 403, a challenge page of Cloudflare, the publisher's web firewall (`cf-mitigated: challenge`) |
| Control: version archive of a small record (manual probe, redirect not followed) | `https://datadryad.org/api/v2/versions/26724/download` (doi:10.5061/dryad.j1fd7, 2,590,611 bytes) | 302 to a signed archive link |

An earlier download attempt, made before 18 November 2026, also got HTTP
403; its file, route and exact date were not recorded.

On 8 December 2026 the landing page's download links worked in a person's
web browser, and the five files were then checked offline as above. Which
browser answers the load balancer accepts, and whether a human check
appeared, was not recorded.

**Why the routes are closed.** The API's answers agree with Dryad's documented
rule and with its code, read in
[dryad-app](https://github.com/datadryad/dryad-app) at commit
`3938f8430a679b45a67056d2132a4c672169749e` on 7 December 2026 (the configuration
Dryad runs was not seen); the landing page's refusal is inferred from the
answers.

- **API downloads need a token.** Dryad's
  [API accounts page](https://github.com/datadryad/dryad-app/blob/3938f8430a679b45a67056d2132a4c672169749e/documentation/apis/api_accounts.md)
  says (line 82) that some calls, "such as creating a new dataset and
  downloading files, require a token for any call". The code has
  `before_action :require_api_user, only: %i[update destroy download]` in
  `app/controllers/stash_api/files_controller.rb` line 20, and the same rule
  in `app/controllers/stash_api/datasets_controller.rb` line 18. An API
  account needs a Dryad account made through ORCID, a register of researcher
  identifiers.
- **The version archive needs no account but has a size limit.**
  `before_action :optional_api_user`
  (`app/controllers/stash_api/versions_controller.rb` line 9); a
  redirect to a signed zip link for a version under `api_zip_size`, otherwise
  405 with the text received here (`lib/stash/download/version_presigned.rb`
  lines 40, 60 and 62). The limit is 200,000,000 bytes in the default
  settings (`config/app_config.yml` line 239), which production inherits
  (line 368); this release holds 566,761,448 bytes.
- **The landing page's refusal, by inference.** The 403 answers carry the load
  balancer's server header (`awselb/2.0`), lack the `x-request-id` and
  `x-runtime` headers of the application's answers, and lack its refusal
  text, "You may not download this file."
  (`app/controllers/stash_engine/downloads_controller.rb` lines 106 and 116).
  The page's own script shows a CAPTCHA, a test meant to tell people from
  programs, from AWS WAF (Amazon's web application firewall) when its file
  list request is answered with 405. What a browser receives was not tried.

So the one Dryad route that offered a script without an account a download
in these checks, the version archive, is closed to this release by its size,
and the per-file API route it points to needs a token.

## What the public metadata shows

### The record

| Field | Value |
| --- | --- |
| DOI | 10.5061/dryad.7h44j108r |
| Title | TreeSegAgent: Agentic tree instance segmentation via a multi-anchor pipeline |
| Dataset id, version id | 182546, 468145 (the only version the API lists; its version number is 9) |
| Version status; curation status (API) | submitted; Published (published and last modified 8 October 2026) |
| DOI created (DataCite's record of the DOI) | 8 October 2026, 20:35:46 UTC; registered one second later; metadata updated 23 November 2026 |
| "Created" date in the dataset's metadata | 31 March 2026 (also: submitted 1 October 2026, issued 8 October 2026) |
| Licence | CC0 1.0 (`https://spdx.org/licenses/CC0-1.0.html`) |
| Size | 566,761,448 bytes in five files |
| Related identifier (DataCite) | the paper, <https://doi.org/10.1111/2041-210x.70434> (IsCitedBy) |
| Cited in the README text | TreeLearn data release, <https://doi.org/10.25625/VPMPID> |

### Files

As Dryad publishes them, with what each day's attempt gave.

| File | Dryad file id | Bytes | Published SHA-256 | 7 December, by script | 8 December, in a browser |
| --- | --- | ---: | --- | --- | --- |
| `README.md` | 5000415 | 20,286 | `7033d99f9369b133d2c556d52dc22a1fb0e8e3617eb721403d577b295738f7aa` | refused (API 401, landing page 403) | obtained; size and digest match |
| `TreeLearn_sparse.zip` | 5000375 | 115,901,098 | `98f067d2649c4b138a1ac0b37a23403d5f92b3756b116a4701ef5ac42a9978dc` | refused (API 401, landing page 403) | obtained; size and digest match; 19 members |
| `TreeSegAgent.zip` | 5000376 | 273,238 | `6009f4e6117767b99a941a7839acfcfb090344e9a58b29962da7b3e20c193367` | refused (API 401, landing page 403) | obtained; size and digest match; 49 members |
| `data_pth_and_demo.zip` | 5000373 | 450,463,388 | `b89de7995c8e9f144eff45c80753caab333cabef9df8784b9217189a64450e9a` | refused (API 401, landing page 403) | obtained; size and digest match; 3 members |
| `test_prompts_and_result.zip` | 5000374 | 103,438 | `8b178e2a0c2e080e72afbd989fa22a1751a6a4bdf7c109f986e72d946f4a7abe` | refused (API 401, landing page 403) | obtained; size and digest match; 16 members |

The landing page's link set also lists file id 5000414, which the API
describes as a `README.md` with status `deleted`; it was not tried.

### What the README says the files hold

Read on 7 December 2026 from the landing page's rendering of the README, whose
own bytes were not checked then; it describes folders, and which archive holds
which was inferred from their names. The deposited README obtained on
8 December carries the published digest, and the archives' listings confirm
the assignment below.

- **`TreeSegAgent.zip`**: the code, with Python scripts, the `MAPtreeseg`
  package, configuration files and `requirements.txt`.
- **`data_pth_and_demo.zip`**: `NIBIO.pth` ("Trained Multi-Anchor weights for
  the example plot. Load with PyTorch"), the example plot
  `plot_23_annotated.npz`, "a NIBIO plot" of 3,239,361 points with local x
  and y from about 0 to 28 m and z from about 0 to 35 m, and a demonstration
  video.
- **`TreeLearn_sparse.zip`**: 19 subsamples of 150,000 points each of plots
  of the TreeLearn data release (Henrich et al., 2024: ground-based laser
  scans in Germany), with offset and anchor arrays added and `feat` 0 for
  every point.
- **`test_prompts_and_result.zip`**: English instructions used to test the
  agent's choice of tool, with the scores of one run on 21 April 2026 with a
  mock language-model backend.

Among the scripts, `point_cloud_segmentation.py` does "Network inference,
horizontal slice, trunk bases, and assignment of points to trees" on an `.npz`
"with at least `coords` and `feat`"; `detect_base_points_from_cross_sections.py`
takes a slice, "a height fraction, and an optional SAM checkpoint";
`tree_agent.py` is the agent that reads an English instruction and calls a tool;
`MAPtreeseg/model/` holds the network.

### The Segment Anything checkpoint

SAM, the Segment Anything Model, is the image model that the README says marks
trunk bases on the slice. The README calls `sam_vit_h_4b8939.pth` "the Segment
Anything checkpoint used at run time", not in the deposit, from the [Segment
Anything
repository](https://github.com/facebookresearch/segment-anything/blob/dca509fe793f601edb92606367a655c15ac00fdf/README.md#model-checkpoints),
whose README at that commit states "The model is licensed under the Apache 2.0
license" and publishes no checksum. The file was not downloaded. On
7 December whether segmentation needs it was open: the abstract makes the
SAM-driven trunk constraint one of MA-TreeSeg's two modules; the README calls
the checkpoint optional for the trunk-base script. The code settles it: the
segmentation routine stops without it (finding 6 under [What the code
shows](#what-the-code-shows)).

### What the paper states

The full text could not be read: OpenAlex lists the paper as open access under
[CC BY-NC 4.0](http://creativecommons.org/licenses/by-nc/4.0/) at the publisher,
whose pages refused every automated request; the one other location it lists, an
entry of the Directory of Open Access Journals, holds no full text. Crossref
gives the issue, Methods in Ecology and Evolution 17(12), 3463–3478, and the
online date, 19 October 2026. In the abstract the authors describe a
"multi-anchor (three-vertical-anchor) structural grouping module" and a
SAM-driven "trunk constraint module", and report "improved robustness to density
variation" on benchmarks it does not name. This stage tested none of their
statements, and did not read the paper's training data, densities, runtime or
settings.

## Training sources and exposure

What follows is inference from names; the readable sources do not state what
`NIBIO.pth` was trained on. NIBIO, the Norwegian Institute of Bioeconomy
Research, is named by the checkpoint and by the README's "a NIBIO plot"; the
language-test prompts spell "BINIO" and also name CULS, MRIT, RMIT, SCION,
TREELEARN, TUWIEN and WYTHAM, as example paths whose clouds are not included.
CULS, NIBIO, RMIT, SCION and TUWIEN are regions of FOR-instance, annotated
forest laser scans used in SegmentAnyTree's training and extended by
ForestFormer3D's FOR-instanceV2; Wytham Woods is a test-only set for
ForestFormer3D, and ForestFormer3D's list of test plots
(`data/ForAINetV2/meta_data/test_list.txt` at commit
`6a75c3735e4a4108d02ee944a8b93177f2360a4f`) names a NIBIO `plot_23_annotated`,
the example plot's file name (sources archived by the [checkpoint overlap
review](fgiemit-checkpoint-overlap-results.md)). If `NIBIO.pth` was trained on
that family, it shares a training source with those two models.

No readable source names a NEON site, NEON data or any US airborne survey,
nor the two outside datasets of this repository's validation studies
(FGI-EMIT in Finland, NEWFOR in the Alps): no documented overlap found,
absence unproven. The code and the checkpoint, read on 8 December, do not
name the training data either; what they add is in finding 10 below. The
same eight names recur in the agent's code (`tree_agent_tools.py` line 79),
which expects one checkpoint per name.

## What the code shows

Read on 8 December 2026 as text, after the offline check. No file of the
release was installed, imported, compiled or executed, no `.pyc` file was
opened, and the checkpoint was not loaded. Paths are relative to the code
folder `TreeSegAgent/TreeSegAgent/` of `TreeSegAgent.zip` unless they name
another archive. "The routine" is `segment_point_cloud()` in
`point_cloud_segmentation.py`; "the trunk-base module" is
`detect_base_points_from_cross_sections.py`. The files cited, with their sizes
and digests from the archive listings:

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| `point_cloud_segmentation.py` | 46,125 | `00612acf8ec5aea2841b0e20a049ece41e11c701eea5bcd00d184f1fe45189d6` |
| `detect_base_points_from_cross_sections.py` | 34,337 | `83500f7a63cf57e3fb0d7f2392055719dd7b2f4882a7ea5a89a85d8d86fc6765` |
| `MAPtreeseg/model/tree_learn_multi_anchor.py` | 13,840 | `733f5978805ebd272cac4cecf257b83195d28477c2332f2be65b6eb00530a163` |
| `MAPtreeseg/model/blocks.py` | 5,844 | `d6c2e2fff70c3249531fb47756cc16a28585b6f060aeb280f77ec4e404d67999` |
| `MAPtreeseg/model/multi_anchor_head.py` | 6,821 | `c71422e935943a6f867e5e79869909a7a09b0977f472d795d385d064e7f66d44` |
| `MAPtreeseg/model/__init__.py` | 61 | `a41917347e14bb1147f9db5aeee911fa3552d2e3f74a6bdd18f9e8151a75b72c` |
| `MAPtreeseg/util/__init__.py` | 332 | `edb7d848982b1d912804ad6ce55710cbc546634efa23c7c933cd50815dbe7e25` |
| `MAPtreeseg/util/train.py` | 4,870 | `72a3be911c2309f5b3572daafb78851e85d72ed99f5fa78fa3803fcf99b2549e` |
| `MAPtreeseg/util/parser.py` | 2,569 | `5bd63e6fbc7297b5754e7e37d28858f9300370e2e15641b0443778c9ad00ad69` |
| `MAPtreeseg/util/logger.py` | 1,519 | `a175d0906ef3036f7c325d8d8aabfaeefee431c49251b7d11cf6cbb8c3b1c29e` |
| `configs/training/train_multi_anchor.yaml` | 2,696 | `e1b43878a4bac97abc44d69fa0d40c2b586cde80369784ca53c3325ea044e1af` |
| `configs/_modular/dataset_train.yaml` | 558 | `e29e1c804878a0ad70a8d8a99e10d2dfda0fb08d6b84a1841898abc2637052c0` |
| `configs/_modular/dataset_test.yaml` | 382 | `cf357f4bbb9f23a68f05289bbe5f91c45934ccae8af9400eaaa0301752715cfc` |
| `requirements.txt` | 616 | `c9144f1c4fef8032e69d5808e9faf25859a00c32947ce7e7d3cc8183ab6c475a` |
| `README.md` (the code folder's) | 3,223 | `4eaeabdd84b2f6ebfc883badbdec53f751f5ae3c704deba5aa185b23a08d0715` |
| `tree_agent_tools.py` | 14,637 | `1bcce911bb25d691b7050ab12cb9e33b6df4d6e23468544af6506546040e8f76` |
| `tree_agent.py` (lines 1 to 40 and 356 to 775 read; the rest searched) | 62,578 | `5354ebbe3cb8aa792fc8b56f63eac9af49856bcc61beb6a36d6c17c4583039a4` |
| `tree_agent_multi_anchor_chat.py` (searched) | 5,231 | `edbfffc1beceebff3cc1f9d28bb9021a1c662a583d6e97c5a13f1dc3a690a343` |
| `tools/training/train_multi_anchor.py` (searched) | 21,752 | `869a3ee4f104050522386e89cfa003ad132a77b001388cc7ff5d654e65e4ea3d` |
| `README.md` (the deposit's file) | 20,286 | `7033d99f9369b133d2c556d52dc22a1fb0e8e3617eb721403d577b295738f7aa` |
| `data_pth_and_demo/data_pth_and_demo/NIBIO.pth` in `data_pth_and_demo.zip` | 362,352,555 | `a17b5ce5f893ac8913ccf48f510bbceff1f49ea2df9efb1dbf73d85704dc9828` |
| `data_pth_and_demo/data_pth_and_demo/plot_23_annotated.npz` in `data_pth_and_demo.zip` | 70,676,252 | `871fe4e4251bd31d2998c1ef8cfb4e9181d88c56be79dd5d1ae8abe27137db38` |

The other `.py` files were searched for the patterns of finding 8, not read
line by line; the digests of all 49 members of the code archive are in the
8 December record. The checkpoint was read without unpickling: its zip
members, and the opcodes of its pickle parsed with Python's `pickletools`, by
the static scan written for the CanopyRS arm's runtime
(`gpu/canopyrs-sm120/scan_checkpoint.py` on that arm's branch, commit
`99afe55af452070e40bc148f43639c3f8bb84643`, copied unchanged, SHA-256
`beef92bccdff8d338eff835b523138a02333f97031c0250d0ac31a188075e6fd`) and by a
simulation of the pickle's stack that puts an inert placeholder wherever the
pickle would call something. The `.npz` headers were read as text, and
plain-type arrays with `numpy.load(..., allow_pickle=False)`. These helpers
are committed in [`gpu/ma-treeseg-sm120`](../gpu/ma-treeseg-sm120/README.md)
(`scan_checkpoint.py`, `pickle_structure.py`, `npz_headers.py`, `npz_stats.py`
and `demo_slice_check.py`), with regressions.

### 1. The routine runs without the agent

`point_cloud_segmentation.py` defines the routine (lines 530 to 1046) and its
own command line, which calls it directly (lines 1049 to 1096). It imports
`torch`, `numpy` and `scipy`, the `MAPtreeseg` package (lines 17 to 19) and,
inside `try` blocks, the trunk-base module and an optional ground filter
(lines 22 to 43). Nothing on its path imports the agent, `openai` or
`requests`, reads an API key or opens a network connection; those occur only
in `tree_agent.py` (lines 12 to 23, 419, 427, 463 and 531) and
`tree_agent_multi_anchor_chat.py` (line 36).

The agent's segmentation tool is a thin wrapper that passes its arguments
through (`tree_agent_tools.py` lines 100 to 182, the call at 147 to 162). It
adds `cloth_filter_mode="auto"`, which the routine treats as "off"
(`point_cloud_segmentation.py` lines 584 and 585). The README's worked example
therefore runs the routine with its shipped defaults. As written, that
example would not find its file with the mock backend: the backend takes
the path from the request with a regular expression (`tree_agent.py`
line 597) that turns `../../data_pth_and_demo/...` into
`/data_pth_and_demo/...`, a path from the file system's root (checked by
applying the expression to the example's text, not by running the agent).

Two needs follow from the imports. Importing `MAPtreeseg.util` (line 17) loads
the training logger and scheduler, so `tensorboardX`
(`MAPtreeseg/util/logger.py` line 5) and `timm` (`MAPtreeseg/util/train.py`
line 5) must be installed though inference uses neither. And the routine needs
a CUDA device: the checkpoint loader calls `torch.cuda.current_device()`
(`MAPtreeseg/util/train.py` line 67), and the network moves its inputs with
`.cuda()` (`MAPtreeseg/model/tree_learn_multi_anchor.py` lines 17 to 33).

### 2. Trunk candidates

The trunk positions are the base points that the trunk-base module's
`detect_base_points_sam3()` returns (called at
`point_cloud_segmentation.py` lines 861 to 867). They receive the instance
ids 1 to K in their order (line 876). Every point predicted as tree is then
shifted by its predicted offset towards its trunk (line 885) and assigned to
the nearest base point in the horizontal plane (lines 109 to 129, called at
888 to 893). Instance id k in the output is therefore base point k, and a
base point that receives no point does not appear in the output. Base points
are horizontal positions only: the centroid of a mask in the slice's image,
mapped back to the input's x and y (trunk-base module lines 589 to 595,
inverse transform at 236 to 255).

The routine does not report the base points' positions: its result and its
output file hold no base points (lines 956 to 964), and the module's printed
messages give the prompts' pixel coordinates, not positions (trunk-base
module line 596). Counting trunk candidates in the plot core therefore needs
the positions captured at the call; the options are in [Amendment
1](../docs/ma-treeseg-pilot-protocol.md#amendment-1-8-december-2026-what-the-code-fixes).

### 3. Output format and background label

One `.npz` written with `numpy.savez_compressed` to the `output_npz` argument,
by default `output/<input name>_segmented.npz` under the working folder
(lines 969 to 982). Its arrays, in the input's point order (the tree mask
indexes the full arrays, lines 908 and 909):

- `pred_instances`, int32: 0 for every point not predicted as tree (line 908;
  the comment at line 959 calls it background), and the instance id 1 to K
  for tree points. No -1 is left: the nearest-base assignment labels every
  tree point (lines 111 to 113), and leftover -1 labels are reassigned
  otherwise (lines 238 to 252 and 896 to 900).
- `semantic_pred_class` (0 tree, 1 non-tree, line 663), `semantic_pred_prob`
  (N by 2), `offset_final` (N by 3, metres), `attention_weights` (N by 3) and
  `feat`.
- `coords`: the input's coordinates, with z raised by the absolute minimum z
  plus 1 m when the input's minimum z is negative (lines 717 to 723).
- With `save_statistics`, also `metrics`, a Python dictionary, which numpy
  stores as a pickled object array (lines 966 and 967); reading it needs
  `allow_pickle=True`.

If no point is predicted as tree, every label is 0 and the trunk-base step is
skipped (lines 673 to 714). The routine also writes, under `output/` in the
working folder, a slice image `original_cross_section_z_10pct.png`, the tree
points as `tree_points_only.npz` (lines 787 to 820) and, with
`save_statistics`, a text summary (lines 986 to 1044).

### 4. Settings

Shipped values on the path the release's instructions run. "Trunk-base" is
the trunk-base module; "model" is `MAPtreeseg/model/tree_learn_multi_anchor.py`;
"yaml" is `configs/training/train_multi_anchor.yaml`; bare line numbers are in
`point_cloud_segmentation.py`.

| Setting | Shipped value | Where | Used on the shipped path |
| --- | --- | --- | --- |
| Configuration | yaml, read relative to the working folder with its two templates | 563 and 588; `MAPtreeseg/util/parser.py` lines 23 to 41 | yes, only its `model` section (591 to 611) |
| Voxel size | 0.15 m | yaml 12 (fallback 606) | yes |
| Network input channels | 3 coordinate + 1 feature (`dim_feat: 1`) | yaml 13; model 82 | yes, but see `use_coords` |
| `use_coords`, `use_feats` | false, false (defaults; not in the yaml) | 602 and 603 | yes: both replaced by ones, model 328 to 331 |
| Width, depth, kernel | 32 channels (first of the yaml's `[32, 64, 128, 256]`), 7 levels, 3 | yaml 35; 596 to 598; model 59 to 61 and 93 | yes |
| Points kept per voxel | 3 | 605 | yes |
| Voxel grid | from the cloud's minimum to its maximum plus 1 m | model 301 and 302 | yes |
| Anchors, head width | 3, 128 | yaml 18; model 101 | yes |
| Tree class | class 0 of the semantic head | 663 | yes |
| Ground filter and terrain model | off (`auto` is the same) | 542 and 576 to 585 | yes, off |
| Slice height | 10% of the predicted tree points' z range above their minimum | 573 and 823; trunk-base 149 | yes |
| Slice half-thickness | 2% of that range, at least 0.25 m | 850; trunk-base 155 to 157 | yes |
| Empty slice | all tree points projected from above | trunk-base 163 to 165 | only if the slice holds no point |
| Other slice heights tried | 0.05 to 0.25 | 847 | not reached in practice: the loader returns the projection first |
| Slice image | 1024 pixels square, 10% margin, each point a disc of radius 2 pixels in green (0, 200, 0) on white | 859; trunk-base 170 to 233 | yes |
| Prompts | text "green dot": green pixels (G > 1.5 R, G > 1.5 B, G > 100) grouped by DBSCAN (radius 5 pixels, at least 10), one prompt per group centre | 568; trunk-base 295 to 339 | yes |
| SAM model | ViT-H, `sam_vit_h_4b8939.pth` | trunk-base 521 to 523; 828 to 833 | yes |
| SAM masks | best of three per prompt, kept if its score is at least 0.88 | 569; trunk-base 575 to 586 | yes |
| SAM fallback | HDBSCAN on the slice points (minimum cluster 10, minimum samples 10, `eom`); DBSCAN if `hdbscan` is missing | trunk-base 377 to 413, 547 to 549, 607 to 611, 620 to 623 | when SAM yields no base point, and the routine then stops (finding 6) |
| Assignment | nearest base point (Voronoi) | 570 and 109 to 129 | yes |
| Local-density settings | search radius 4.0 m, minimum cluster 3 | 566 and 567 | no: the Voronoi path ignores them |
| Slice height above the terrain model | 3.0 m | 574 | no: ground filter only |
| Matching to reference labels | off | 572 | no |
| Statistics | off by default on the command line (`--save_statistics`), on in the agent | 1057; `tree_agent.py` 757 | no effect on labels |
| Device | `cuda:0` | 533 | yes |
| Loss weights, class weights | branch 1.0, final 1.0, diversity 0.1, L1; classes [1.0, 2.0] | yaml 21 to 28 | no: training loss only |
| Inner square of a tile | 8 m | `configs/_modular/dataset_train.yaml` line 10, `dataset_test.yaml` line 4 | no: training data templates, not read by the routine |

The release's instructions change none of these: the worked example passes
no override (`tree_agent.py` lines 763 to 772; `tree_agent_tools.py` lines
147 to 162) beyond `cloth_filter_mode="auto"`, equal to "off", and statistics
on. Optimiser, scheduler, epochs and data loading in the yaml (lines 37 to 105)
serve training only.

### 5. Input

The routine reads an `.npz` with `numpy.load` and no `allow_pickle` (line
619): `coords`, cast to float32 (line 621), and `feat`, cast to float32
(line 622). `instance_labels` and `labels` are optional and serve only the
metrics (lines 623 to 634 and 933 to 953). Other arrays are not read, so an
extra index array passes unnoticed.

`feat` must be N by 1, because it is stacked beside the coordinates (model
line 135). With the shipped settings its value has no effect: before the
network, `voxelize()` replaces the three coordinate channels and the feature
channel of every voxel with ones (model lines 328 to 331), so the network
sees only which 0.15 m voxels are occupied. In the example plot `feat` holds
17,219 distinct values from 0 to 1 (correlation 0.41 with z; what it is is
not stated); in the TreeLearn subsamples it is 0 everywhere.

Coordinates are metres. The routine computes the cloud's mean as `centers`
(lines 637 and 643), but the network ignores it (it lands in `**kwargs`, model
line 131), and the voxel grid starts at the cloud's minimum (model lines 301
and 302). Nothing is centred or scaled; only the output's z can be shifted
(finding 3). Coordinates are float32, so a per-clip origin must be
subtracted in double precision first: at a UTM northing of 4 to 5 million
metres, float32 resolves only 0.25 to 0.5 m.

The routine does not need heights above ground, and the example plot does not
use them. Its z runs from 0 to 35.37 m above the plot's lowest point (its
`center` holds the origin, z 243.98 m); the lowest non-tree point of each 2 m
cell lies between 0.34 and 7.92 m (5th to 95th percentile), on a plane of
16.3 degrees. The TreeLearn subsamples are not normalised either (A1N's
ground lies between -6.3 and 0.0 m). What matters for the routine is the
slice: it lies at one height, 10% of the way up the tree points' z range,
over the whole cloud. In the example the trees stand at nearly the same
level: taking its reference tree labels in place of predictions, the slice
lies at 5.64 ± 0.66 m, the lowest points of the 28 annotated trees lie
between 2.34 and 6.01 m, and all 28 trees have points in the slice, 0.5 to
3.5 m above the ground beneath them. The pilot's clips are not like that: the
ground points of SOAP_031's and WREF_002's native clips span 25.6 m and
14.7 m of elevation (1st to 99th percentile). With elevations, one slice
would cut the trunks low on the slope and pass beneath the bases of the trees
above. With heights above ground it would lie about 4.8 m above the ground
everywhere. This is a choice the code leaves open (Amendment 1).

The frozen clips, read without writing, hold per plot and rung a clip with
ground (`clip_rawground.laz`, elevations), a clip of heights above ground
(`clip_normalized.laz`, kept between -1 and 80 m by
[`model_bench_lib.R`](../scripts/model_bench_lib.R) line 348) and a terrain
raster, in metres of the Universal Transverse Mercator projection. In LAS, the
standard file format for laser points, the SOAP and TEAK clips are version
1.4 point format 7 and the SJER, WREF and ABBY clips version 1.3 point format
3; both carry X, Y, Z, intensity (8 to 442 on SOAP_031's native clip),
returns, classification, scan angle, GPS time, point source ID and 16-bit RGB
colour. The SegmentAnyTree and ForestFormer3D arms feed the clip with ground
and convert their detections to heights above ground with the terrain raster
([`detect_segmentanytree_sweep.R`](../scripts/detect_segmentanytree_sweep.R)
lines 180 and 214, `det_to_agl()`;
[`detect_forestformer3d_sweep.R`](../scripts/detect_forestformer3d_sweep.R)
lines 159, 160 and 199, `agl_guard()`).

Densities, measured two ways. The example plot holds 3,239,361 points: about
4,130 points/m² over its 28 m by 28 m bounding box, and 4,923 per occupied
1 m cell (658 cells). The 19 TreeLearn subsamples hold 150,000 points each:
7.5 to 15.2 points per occupied 1 m cell (median 10.5), close to the pilot
clips' native densities, though they are random subsamples of ground-based
scans and keep their many stem returns. The pilot clips, measured over the
clip in all returns, hold 15.8 (SOAP_031) and 20.0 (WREF_002) points/m² at
native density and 2.12 and 2.20 at the 2 points/m² rung.

### 6. Segment Anything at run time

The routine requires it. It looks for `sam_vit_h_4b8939.pth` in the working
folder, beside the script, in `checkpoints/` and in `models/` (lines 828 to
833), and stops with `FileNotFoundError` if it is absent (lines 840 and 841)
and with `RuntimeError` if no SAM package imports (lines 843 and 844). SAM
turns each prompt into a mask whose centroid becomes a trunk base (trunk-base
module lines 520 to 611); the checkpoint is loaded once per call inside the
`segment_anything` package (`sam_model_registry["vit_h"](checkpoint=...)`,
line 523), which unpickles it with `torch.load` in that package's code.

Three details matter for a run. Despite the names "SAM3" and "SAM2", the model
is the original Segment Anything through `segment_anything`; but the module
first tries `from sam3 import SAM3` (line 37), and if that import succeeds it
takes a stub that always uses HDBSCAN (lines 613 to 618), so the runtime must
hold no `sam3` module. When SAM yields no trunk base, the module falls back to
HDBSCAN on the slice points: no green group (lines 547 to 549), no mask
scoring 0.88 or more (lines 607 to 611), or any exception (lines 620 to 623);
only printed messages show which path ran. With the prompt "green dot" no
text-grounding model is used: the prompts come from colour filtering (lines
295 to 339).

**Corrected on 8 December 2026.** This finding first said that the fallback
was silent and that the routine stopped only if HDBSCAN found nothing either.
A closer reading while the runner was built, before any run, showed that a
fallback cannot complete. Every fallback returns
`detect_base_points_hdbscan(points)` (lines 487, 513, 518, 539, 549, 559, 611,
618 and 623), a pair of the base points and the slice points' cluster labels
(lines 391, 447, 448, 451 and 453), whereas SAM's success returns an array (line
608). The routine takes the pair's length, 2, as the number of bases
(`point_cloud_segmentation.py` lines 869 and 876) and passes the pair to
`cKDTree` (line 111), which raises `ValueError` under the runtime's numpy
1.26.4 and scipy 1.10.1 (checked in the base image with a synthetic pair,
without the release's code). So with the shipped code a fallback ends the
call with that error, and the routine's own "SAM found no base points."
(lines 877 and 878) cannot be reached.

### 7. Runtime versions

- **Python**: the README says Python 3. The bytecode files are tagged
  `cpython-39` (18 files) and `cpython-312` (2: `tree_agent` and
  `test_agent_batch`), so the authors ran 3.9, and 3.12 for the agent.
- **PyTorch**: not pinned (deposit README line 184). The checkpoint's
  optimiser state carries the `differentiable` and `fused` keys of recent
  PyTorch releases, and its archive lacks the `byteorder` record that PyTorch
  2.7.0 writes by default (its `torch/serialization.py` line 914): an older
  2.x release saved it; the exact version is not established. Its pickle
  names only `collections.OrderedDict`, `torch.FloatStorage`,
  `torch.LongStorage` and `torch._utils._rebuild_tensor_v2`, so the loader's
  `torch.load` without a `weights_only` argument (`MAPtreeseg/util/train.py`
  line 68) reads it under PyTorch 2.6 and later, whose default is the
  restricted weights-only load.
- **CUDA**: not stated; spconv "must be a CUDA build that matches the
  installed PyTorch" (deposit README line 184; `requirements.txt` lines 23 to
  26).
- **Sparse convolution**: spconv 2. The code uses `spconv.pytorch`,
  `PointToVoxel` and `replace_feature` (model lines 5 and 9;
  `MAPtreeseg/model/blocks.py` lines 2, 4 and 77), and the checkpoint stores
  convolution weights as output channels, three kernel axes, input channels
  (`input_conv.0.weight` is 32 by 3 by 3 by 3 by 4), spconv 2's layout, so no
  conversion of the weight layout is needed under spconv 2.
- **Compiled extensions**: none of its own; the code archive holds no shared
  library or build file.
- **Packages on the routine's path**: numpy, scipy, torch, spconv (with its
  cumm), PyYAML, munch, timm, tensorboardX, matplotlib, pillow, opencv,
  scikit-learn (prompt grouping, trunk-base line 315), hdbscan (optional: DBSCAN
  if missing, which changes the fallback) and segment-anything with its own
  dependencies (not read here). Not needed: openai and requests (agent), open3d
  and `cloth_simulation_filter` (ground filter off), tqdm (training).

The checkpoint matches the network the code builds: 449 tensors, 390 in seven
U-Net levels of 32 to 224 channels, 53 in the head, 5 in the output layer and
1 in the input convolution with 4 input channels. This matters because the
loader passes `logger=None` and calls `logger.info` on any missing,
unexpected or resized key (`MAPtreeseg/util/train.py` lines 93 to 99), so a
mismatch would stop the routine.

### 8. Security

| What | Where | On the routine's path |
| --- | --- | --- |
| Network | OpenAI client (`tree_agent.py` lines 463 to 477); `requests.post` to an Ollama server, default `http://localhost:11434` (lines 521 to 539) | no, agent only |
| Subprocess, `eval`, `exec`, `compile`, dynamic import | none in any `.py` file (`model.eval()` is PyTorch's evaluation mode) | none |
| Pickle | `torch.load` of the MA-TreeSeg checkpoint without `weights_only` (`MAPtreeseg/util/train.py` line 68); before PyTorch 2.6 it would unpickle fully | yes; the static scan found only tensor rebuilds |
| Pickle | `torch.load` of the SAM checkpoint inside `segment_anything` (trunk-base line 523) | yes; third-party code, file not yet fetched or scanned |
| Pickle | every `numpy.load` in the release runs without `allow_pickle` (for example line 619; trunk-base line 129); the routine's own output holds a pickled `metrics` member when statistics are on (lines 966, 967 and 982) | yes, own output |
| Files written | `output/` under the working folder and the `output_npz` path (lines 703 to 712, 747 to 768, 788 to 820, 970 to 994) | yes, only those |
| Files written | agent tools write wherever the language model's reply points (`tree_agent_tools.py` lines 309 to 405); training removes old checkpoints and copies its configuration (`MAPtreeseg/util/train.py` line 61; `logger.py` line 41) | no |
| Environment, credentials | `OPENAI_API_KEY`, `HTTP_PROXY`, `HTTPS_PROXY` (`tree_agent.py` lines 419 and 427; `tree_agent_multi_anchor_chat.py` line 36); a key accepted on the command line (`tree_agent.py` lines 1243 and 1250); training sets `PYTORCH_CUDA_ALLOC_CONF` (`tools/training/train_multi_anchor.py` line 22) | no |
| Embedded keys and addresses | no key (a placeholder in a comment, `tree_agent_multi_anchor_chat.py` line 19); example proxies `192.168.1.1:8080` and `proxy.example.com:3128` and `api.openai.com` in error texts (`tree_agent.py` lines 436, 437, 500 and 504); GitHub links in printed messages (trunk-base lines 512 and 517) | links printed only |
| Absolute paths | only `~/sam_vit_h_4b8939.pth` (trunk-base line 499), searched when no checkpoint is passed, which the routine never does | no |
| Import path | the script puts its own folder first on `sys.path` (line 15), so a module placed in that folder would be imported | yes; run from a clean copy |

Text addressed to a language model: the agent's system prompt (`tree_agent.py`
from line 39, opening "You are a professional point cloud segmentation
assistant") and the prompt files of `test_prompts_and_result.zip`, one-line
English requests such as "Segment BINIO point cloud data/BINIO/plot_1.npz"
(the first line of `category1_single_task.txt`, the only lines read of that
archive). They were described here and followed nowhere. The prompt archive
holds four result files (JSON and text) and twelve prompt files (text, JSON
and CSV) and is not needed for the pilot.

### 9. Source and bytecode

The code archive holds 24 `.py` and 20 `.pyc` files. Two bytecode modules have
no source and are imported by no source: `__pycache__/_evaluate_translate_addon`
and `_evaluate_translate_addon2` (`cpython-39`); Python loads a file in
`__pycache__` only beside a matching source, so they cannot be imported. Eight
sources have no bytecode, and five of them are imported by modules that have
it: `detect_base_points_from_cross_sections.py` by `point_cloud_segmentation`,
`MAPtreeseg/model/blocks.py` by `tree_learn_multi_anchor`,
`MAPtreeseg/util/parser.py` and `train.py` by `MAPtreeseg/util`, and
`MAPtreeseg/dataset/__init__.py`, which runs before `multi_anchor_dataset`.
Importing the shipped sources would normally have compiled those too, so the
bytecode does not come from the sources as they stand; correspondence is not
established, and no file was decompiled. The routine depends on no module
present only as bytecode. A run should use a copy of the code without
`__pycache__` folders; an interpreter other than 3.9 or 3.12 ignores these
files anyway.

### 10. Training data, sensor, density and licence

The deposit's README says only that `NIBIO.pth` holds "Trained Multi-Anchor
weights for the example plot. Load with PyTorch." (line 72), that the example
is "a NIBIO plot" (line 5) and that its origin is `(599182.44, 6655559.0,
243.98)` (line 68). It states no training data, sensor or point density.
Neither README nor any code file contains a licence statement; the Dryad
record's licence is CC0 1.0.

The checkpoint adds provenance. Its top-level keys are `net` (the weights),
`optimizer` and `epoch`, the layout of the training code's `checkpoint_save()`
(`MAPtreeseg/util/train.py` lines 49 to 53). It was saved at epoch 300 under
the name `epoch_300`, with AdamW at a learning rate of 0.00005 from an initial
0.001 and weight decay 0.0001: the shipped yaml's optimiser and the floor of
its schedule (lines 74 to 89), but the yaml sets 200 epochs (lines 83 and 92)
and a start from `data/model_weights/epoch_10.pth` (line 98), so the
checkpoint did not come from that yaml unchanged. The agent maps each dataset
name (NIBIO, CULS, MRIT, RMIT, SCION, TREELEARN, TUWIEN, WYTHAM) to its own
checkpoint under `data/model_weights` (`tree_agent_tools.py` lines 20 to 57
and 79); only `NIBIO.pth` is deposited. The example plot's 3,239,361 points
carry a `classification` array with classes 0, 1, 2, 4, 5 and 6, which the
README says to ignore. Nothing read names a NEON site or a US airborne
survey.

### 11. Hosting on the RTX 5090

The [ForestFormer3D runtime](../gpu/forestformer3d-sm120/README.md) already
has the parts that are hard on compute capability 12.0. Its image is built on
`pytorch/pytorch:2.7.0-cuda12.8-cudnn9-devel` through the [MinkowskiEngine
base](../gpu/minkowski-sm120/Dockerfile) (line 5), with Python 3.11 (the
[ForestMamba runtime's](../gpu/forestmamba-sm120/Dockerfile) line 10), and its
[version lock](../gpu/forestformer3d-sm120/ff3d_freeze.txt) holds torch
2.7.0+cu128 (line 158), torchvision 0.22.0+cu128 (164), spconv-cu128 2.4.1
(150) with cumm-cu128 0.9.1 (25), numpy 1.26.4 (87), scipy 1.10.1 (145),
scikit-learn 1.2.2 (144), opencv-python-headless 4.7.0.72 (105), pillow 11.0.0
(113), matplotlib 3.5.2 (70) and PyYAML (136). The [ForestMamba
runtime](../gpu/forestmamba-sm120/Dockerfile) is that image plus Mamba
kernels the routine does not need. The MinkowskiEngine base and the
[SegmentAnyTree runtime](../gpu/segmentanytree-sm120/Dockerfile) have no
spconv.

What would have to be built is a thin layer on the ForestFormer3D image that
adds timm, tensorboardX, munch, hdbscan and segment-anything, at pinned
versions and without letting them replace the image's torch. Only hdbscan is
compiled, for the CPU; nothing needs a new CUDA build. Not yet known: whether
spconv's `PointToVoxel`, which the ForestFormer3D arm may not exercise, runs
on this GPU, and whether `segment_anything` runs under PyTorch 2.7. Whether
the image is present on the workstation was not checked (no container was
touched in this stage).

### 12. The four cells

Read without writing from the sealed root's `clip_manifest.csv`, each cell's
`manifest.json` and the clip files' LAS headers; the noise class and z
quantiles came from reading the points of the same files.

| Plot | Rung | Points, clip with ground | Points, normalised clip | Clip | All-return density (points/m²) | Z span of the clip with ground | Low-noise points (class 7) |
| --- | --- | ---: | ---: | --- | ---: | ---: | ---: |
| SOAP_031 | native | 128,339 | 128,339 | 90 m by 90 m | 15.84 | 61.8 m | 5 |
| SOAP_031 | 2 points/m² | 17,134 | 17,134 | 90 m by 90 m | 2.12 | 58.4 m | 1 |
| WREF_002 | native | 98,073 | 98,067 | 70 m by 70 m | 20.01 | 211.9 m | 8 |
| WREF_002 | 2 points/m² | 10,768 | 10,767 | 70 m by 70 m | 2.20 | 115.7 m | 2 |

The routine handles the whole cloud in one pass, with no tiling (lines 637 to
659); the 8 m inner square of the data templates is not read. Its example
holds 3,239,361 points, 25 to 300 times more than these cells, so the
network's memory is no concern. Two other assumptions are. First, the slice
image spans the whole cloud: 1024 pixels over the clip plus margins give about
9.4 pixels per metre for SOAP_031 and 12 for WREF_002, against about 30 for
the 28 m example, so each slice point is a disc 5 pixels, about 0.5 m, across
on SOAP_031's image, and a trunk covers two and a half to three times fewer
pixels per metre than in the example. Second, the slice's place depends on
the z range: six of WREF_002's eight class 7 points lie 68 m below or 90 to
130 m above the range of its ground points (1st to 99th percentile), which
would move a slice computed with elevations if the network called them tree;
the normalised clip drops them. The SAM model adds its
2.56 GB checkpoint and the encoder's working memory for one 1024-pixel image
to the GPU; the peak was not measured. On 7 December another service held
27,714 of the GPU's 32,607 MiB.

Corrected on 8 December 2026, after the run: the slice image spans the
slice's own points, not the whole cloud, and the figures above for the
example were estimates. Measured, the example's slice spans 20.1 m and gets
42.2 pixels per metre, against 9.5 for SOAP_031 and 12.1 to 12.2 for
WREF_002, so a trunk covers 3.5 to 4.5 times fewer pixels per metre on these
clips than in the example, not two and a half to three times (the slice
table under [What the pilot shows and does not
show](#what-the-pilot-shows-and-does-not-show)).

## What the reading meant for the pilot, before the run

Written before the GPU phase. The four cells can be run with adapters only:
the routine is called without the agent, its input is a plain `.npz` of
coordinates and an inert feature,
its output keeps the input's order with 0 for background, and its settings
need no change. The checkpoint loads under spconv 2 without conversion. What
has to be built is the thin runtime layer of finding 11, the input and output
adapters, a capture of the trunk positions, and a driver that runs each cell
in a fresh copy of the code folder; the Segment Anything checkpoint has to be
fetched, hashed and scanned. The main risks are the slice on sloped clips
(finding 5), the gap between the dense example the release pairs with the
weights and these airborne clips of 2 to 20 points/m², a cell
where SAM yields no trunk base, which ends the call with an error (finding 6),
the smaller trunks in SAM's image (finding 12), and the GPU memory SAM needs
while another service holds most of it. [Amendment
1](../docs/ma-treeseg-pilot-protocol.md#amendment-1-8-december-2026-what-the-code-fixes)
settles what the code fixes and records the decisions on the choices it left
open.

## Decisions, runtime and checks of 8 December 2026

After the reading above, the same day and before any run:

- **Decisions.** The protocol's author settled the three open points
  ([Amendment
  1](../docs/ma-treeseg-pilot-protocol.md#amendment-1-8-december-2026-what-the-code-fixes)):
  the go or no-go is read on four primary cells fed the clip of heights above
  ground, with the clip with ground run beside them as a recorded secondary
  that decides nothing; the recording wrapper captures the trunk positions;
  and a cell that falls back to HDBSCAN counts as a run, which the shipped
  code makes moot, since such a cell ends with the error of finding 6 and
  fails criterion 1. An installation check on the release's example comes
  before any cell.
- **The Segment Anything checkpoint**, fetched with one request to
  `https://dl.fbaipublicfiles.com/segment_anything/sam_vit_h_4b8939.pth`, the
  file the deposit's README leads to through the publisher's repository
  (whose README at commit `dca509fe793f601edb92606367a655c15ac00fdf`, line
  112, links it): 2,564,550,879 bytes as on 7 December, SHA-256
  `a7bf3b02f3ebf1267aba913ff637d9a2d5c33d3173bb679e46d9f338c26f262e`, MD5
  `4b8939a88964f0f4ff5f5b2642c598a6`, whose first six digits are the name's
  tag. A copy on Hugging Face (`ybelkada/segment-anything`) lists the same
  size and SHA-256. Its pickle passed the static scan before anything loaded
  it: a dictionary of 594 tensors whose only globals are an ordered
  dictionary, float storage and the tensor rebuild.
- **The `segment_anything` package**: version 1.0 from PyPI, the name the
  release's `requirements.txt` gives (wheel SHA-256
  `86f67d417a915823c3302098effe9008b688945772517310956bb49de0e7f02e`). Read as
  text: `build_sam.py` reads the checkpoint with `torch.load(f)` (line 105)
  and loads it strictly into the model.
- **The runtime**: [`gpu/ma-treeseg-sm120`](../gpu/ma-treeseg-sm120/README.md),
  the image `matreeseg-sm120:2026-12-08` (ID `sha256:e6fe4b4a3a54…`), a thin
  layer on the ForestFormer3D image, whose versions were confirmed from inside
  it before building. It adds six wheels pinned by SHA-256, protobuf among
  them because tensorboardX cannot import without it, and forces every
  `torch.load` to the restricted weights-only load. The host side is
  [`scripts/ma_treeseg_pilot.R`](../scripts/ma_treeseg_pilot.R).
- **Checks without a GPU**: in the container, with no network and no GPU,
  the image's imports, `import sam3` failing, torch 2.7.0, the forced
  weights-only load refusing a global outside PyTorch's allowlist even when
  `weights_only=False` is passed, the code copy's 27 files against the
  listing, and an import of the routine's module, with no bytecode written;
  nothing from the release was called. On the host, a dry run prepared the
  eight cells' inputs from the sealed root (point counts as in finding 12,
  float32 coordinates within 6 µm) and scored stand-in outputs end to end;
  its decision sentence is marked as deciding nothing.

This section was written before the GPU phase, which ran the same day after
these checks; its results open this page.

## Not checked

Not checked beyond what is said above: the paper's peer-review history, and
whether the authors publish the code elsewhere (the README says "A separate code
repository is not linked here"; no search beyond Dryad was made).
