# MA-TreeSeg pilot protocol

Nothing in this protocol has been run, and no file of the MA-TreeSeg release
has been read: on 7 December 2026 Dryad refused every file to a script
without an account (see the [access record](../results/ma-treeseg-pilot-results.md)).
The protocol was revised on review the same day, before any release file was
read. It fixes the parts of the pilot that do not depend on the code; what
does is listed at the end and is to be added as amendments before any cell is
run.

## Scope

A feasibility pilot of MA-TreeSeg on two plots. It decides whether a full
run over the benchmark's plots and density rungs (the same clip thinned to
8, 4, 2 or 1 points/m² of all returns) is justified. Its numbers are never
reported as an accuracy estimate.

## Plots and clips

The plot with the most reference stems (live mapped stems with a diameter at
breast height of at least 10 cm) in the adopted population (plots holding at
least six of them) at SOAP (California) and at WREF (Washington), read from
`population_stems.csv` of the sealed root, the folder of clips and hash
manifest of the [frozen-clip study](../results/frozen-clips-results.md)
(read on 7 December 2026, without writing):

| Plot | Reference stems in the plot core | Next plot at the site |
| --- | ---: | --- |
| SOAP_031 | 34 | SOAP_048, 31 |
| WREF_002 | 69 | WREF_080, 67 |

Each plot at native density (the clip before any thinning) and at the
2 points/m² rung, through the frozen-clip interface (`frozen_clip()`,
`scripts/model_bench_lib.R` line 311): four cells. The clips are read, never
written.

## How the routine is run

The segmentation routine is run as the release's own inference instructions
run it, with the settings the release ships, and with the Segment Anything
checkpoint if those instructions use it at run time (its SHA-256 recorded on
the first fetch). The agent loop and the language model are not used. If the
routine cannot be called without the agent, the pilot is a no-go, recorded
with the reason.

## Inputs

Inference features only, as the routine reads them. An index column carries
each point's position in the source clip, so that source-point identity and
the points left as background can be restored.

## Recorded per cell

Trunk candidates (as defined under criterion 2 below), points assigned to
trees and to background, number of instances, failures with their messages,
wall time, peak GPU memory, and the SHA-256 of every input and output file.

## Comparison

Detections are derived from the instances as the benchmark derives them for its
instance-segmentation arms (the methods it scores): the highest point of each
instance, with unassigned points (missing values) dropped
(`reduce_instances()`, `scripts/model_bench_lib.R` line 24), as height above
the clip's terrain raster (`det_to_agl()`, `scripts/io_bridge.R` line 81),
matched one to one to the reference stems of the plot core (the central square
that is scored) within 4 m with a height-consistency gate (`score_plot()`,
`scripts/sweep_lib.R` line 452), as in `scripts/detect_segmentanytree_sweep.R`
lines 214 and 215. Matched stems are the reference stems matched, the column
`TP` of the results files (not `tp_core`, the matched detections that count
for precision).

They are set beside the stored SegmentAnyTree and ForestFormer3D outputs for
the same four cells, read without writing from
`work/paper_runs/neon/<SITE>/segmentanytree_instances/`,
`forestformer3d_instances/` and these results files: instance counts, matched
stems, recall and precision, per cell. No pooled statistic and no interval.

| Results file under `work/paper_runs/neon/` | SHA-256 |
| --- | --- |
| `SOAP/segmentanytree_results.csv` | `ed088de7059833ad8bc3ee02a44f0da9b75279288069cc79119044047592b3ca` |
| `SOAP/forestformer3d_results.csv` | `7b7ed375938b9db9a3de75c97000ad6268af241fa875d061a6050a914d3334a8` |
| `WREF/segmentanytree_results.csv` | `d34fc2be91cb85f2e40e1884458ceb9844fe6b31eb7af359ab139b5612208b7d` |
| `WREF/forestformer3d_results.csv` | `181d149799cf90f44ac92011acea33e56e23645d2d6179bf34682db5a3d47a5e` |

Matched stems in those files (read on 7 December 2026):

| Plot | Density | SegmentAnyTree | ForestFormer3D |
| --- | --- | ---: | ---: |
| SOAP_031 | native | 26 | 22 |
| SOAP_031 | 2 points/m² | 7 | 20 |
| WREF_002 | native | 6 | 16 |
| WREF_002 | 2 points/m² | 5 | 11 |

## Go or no-go for a full run

Go only if all four hold:

1. **The routine runs on all four cells** with no change to the release's code
   beyond adapters. An adapter converts inputs and outputs; a load-time
   conversion of a checkpoint's weight layout for the installed library
   version also counts, only if it changes no weight value, and it is recorded
   as an amendment with the evidence. Any other change to the release's code
   fails this criterion.
2. **Trunk candidates at native density**: the trunk positions the routine
   itself reports and assigns tree points to, counted within the plot core
   (the clips extend 25 m beyond it, so a count over the clip would be nearly
   free). At least one per ten reference stems: at least 4 at SOAP_031 and at
   least 7 at WREF_002.
3. **Matched stems at native density**: at least half as many as the larger
   of SegmentAnyTree's and ForestFormer3D's stored counts in each plot: at
   least 13 at SOAP_031 (half of 26) and at least 8 at WREF_002 (half of 16).
4. **Matched stems at the 2 points/m² rung**, the density the pilot exists
   for: at least half as many as ForestFormer3D's stored count in each plot,
   the arm that does not collapse there: at least 10 at SOAP_031 (half of 20)
   and at least 6 at WREF_002 (half of 11, rounded up). No bar computes to
   zero; had one, at least one matched stem would be required.

Otherwise no-go, with the reason.

## Checks

- Checkpoint hashes equal the ones recorded before inference (the release's
  archives against [`ma-treeseg-assets.json`](ma-treeseg-assets.json); the
  Segment Anything checkpoint, which has no published hash, against the hash
  recorded when it is first fetched).
- Clip hashes equal those of the sealed manifest, and the results files'
  hashes equal those above.
- The adapter restores the source-point order exactly, tested on a synthetic
  cloud.

## What waits for the code

- Whether the routine can be called without the agent.
- The exact output that is a trunk candidate.
- The output format and its background label, which the output adapter maps
  to missing values for the instance reduction.
- Every setting the routine uses, with its shipped value, file and line.
- What the input feature `feat` is and how it is scaled, and whether heights
  are above ground or elevations.
- Whether the inference instructions use the Segment Anything checkpoint at
  run time.
- The runtime versions the checkpoint needs.

## Amendment 1, 8 December 2026: what the code fixes

Written on 8 December 2026 after the release was obtained and read as text
([what the code
shows](../results/ma-treeseg-pilot-results.md#what-the-code-shows)). The three
choices the code left open were decided by the protocol's author the same
day, after the release was read and before anything was installed; each
keeps the options considered, the decision and its reasons. The amendment
settles the seven points of [What waits for the code](#what-waits-for-the-code);
the text above stands except where this amendment says otherwise. The go or
no-go rule above is read on the four primary cells of A1.3.

**Correction, added on 8 December 2026 after the run.** The paragraph above
compresses the timing. The records give this sequence on 8 December
(+04:00): this amendment was drafted with its three points open at 09:44
(commit `c315086`), before anything was installed; the Segment Anything
checkpoint was fetched from 09:53 to 09:54; the runtime image was built at
09:58; the runtime was checked without a GPU in the container at 10:02 and
10:09, and the host side by a dry run on stand-in outputs at 10:05; the
decisions were committed with this final text at 10:12 (`d3d7166`); and the
first GPU container started at 11:50. By the author's account the decisions
were given before the build began; no record shows when, and no file from
before 10:10 holds them. So the decisions were committed after the build,
the fetch, two checks without a GPU and a stand-in dry run, and before any
GPU check or cell, when no outcome of the routine could be known. The
secondary input convention first appears in the committed text at 10:12. A
third check without a GPU ran at 10:15, after the commit. Also, A1.6 lists
the lines where the HDBSCAN fallback returns a pair as 391, 448, 451 and 453;
line 447 returns a pair too.

Line numbers refer to the code folder `TreeSegAgent/TreeSegAgent/` of
`TreeSegAgent.zip`; the files' digests are on the results page. "The routine"
is `segment_point_cloud()` in `point_cloud_segmentation.py`; "the trunk-base
module" is `detect_base_points_from_cross_sections.py`. The runtime and the
host side that carry this amendment out are
[`gpu/ma-treeseg-sm120`](../gpu/ma-treeseg-sm120/README.md) and
[`scripts/ma_treeseg_pilot.R`](../scripts/ma_treeseg_pilot.R).

The routine can be called without the agent and without a language model
(finding 1 of the results page), so the pilot is not a no-go on that ground.

### A1.1 The call

Each cell runs this call, with every other argument at its default (`None`,
and `cloth_filter_mode="off"`):

```python
segment_point_cloud(npz_path=<cell input>, model_path=<NIBIO.pth>,
                    device="cuda:0", output_npz=<cell output>,
                    save_statistics=False)
```

It is the release's own command line, `python point_cloud_segmentation.py
--npz <cell input> --model <NIBIO.pth> --device cuda:0 --output <cell
output>` (lines 1049 to 1096), made in-process by the runner so that A1.5 can
capture the trunk positions. Apart from statistics it is what the agent's
worked example runs: the agent passes `cloth_filter_mode="auto"`, which the
routine treats as "off" (`tree_agent_tools.py` lines 147 to 162;
`point_cloud_segmentation.py` lines 584 and 585). Statistics stay off, the
command line's default: computing them does not change the labels (lines 911
to 953 only read them), and they would add a pickled member to the output
(lines 966 and 967). The installation check of A1.8 calls the routine with
the agent tool's arguments instead.

The routine reads its configuration and looks for the SAM checkpoint relative
to the working folder, and writes `output/` there (lines 563, 787 to 820 and
828 to 833). Each run therefore takes a fresh working folder holding a copy
of the code archive's `.py` and `.yaml` files, made from the verified archive
without any `__pycache__` folder or `.pyc` file, each file checked against
the archive listing's SHA-256 when copied and again after the call, with the
SAM checkpoint linked at `checkpoints/sam_vit_h_4b8939.pth`. No file of the
release is edited.

### A1.2 Settings

The shipped values, none changed and none tuned to the clips (finding 4 of
the results page gives each with its file and line):

- network: voxels of 0.15 m, 32 channels, 7 U-Net levels, kernel 3, up to 3
  points kept per voxel, the coordinate and feature channels replaced by ones
  (`use_coords` and `use_feats` false), the checkpoint `NIBIO.pth`;
- tree points: class 0 of the semantic head; ground filter off;
- slice: at 10% of the predicted tree points' z range above their minimum,
  half-thickness the larger of 2% of that range and 0.25 m, all tree points
  projected from above if the slice is empty;
- trunk bases: the slice drawn on a 1024-pixel image, prompts at the centres
  of groups of green pixels (DBSCAN, 5 pixels, at least 10), Segment Anything
  ViT-H keeping the best of three masks if it scores at least 0.88, mask
  centroids as bases; HDBSCAN on the slice points (minimum cluster 10,
  minimum samples 10) when SAM yields none (but see A1.6);
- assignment: every tree point, shifted by its predicted offset, to the
  nearest base in the horizontal plane.

The local-density radius of 4.0 m and minimum of 3, the slice height of 3.0 m
above a terrain model, and the 8 m inner square of the data templates are not
used on this path. No seed or setting is set that the release does not set.

### A1.3 Input adapter

One `.npz` per cell with three arrays, every point of the chosen clip
included (its class 7 low-noise points too, as the other arms are fed them):

- `coords`, N by 3, float32, in metres: x and y minus the clip's lower-left
  corner (`cx - core_half - buffer` and `cy - core_half - buffer`, from
  `clip_manifest.csv`), subtracted in double precision before the cast,
  because float32 resolves only 0.25 to 0.5 m at these UTM northings; z as
  decided under point 1. Nothing else is scaled; the routine neither centres
  nor scales (finding 5).
- `feat`, N by 1, float32, all zero, as in the release's TreeLearn
  subsamples. Its value cannot change the result: the network replaces the
  feature channel with ones (`MAPtreeseg/model/tree_learn_multi_anchor.py`
  lines 328 to 331). It must be present and N by 1 (line 135 of that file).
- `source_index`, N, integer: each point's position, from 0, in the clip file
  as read. The routine does not read it (lines 619 to 628), and its output
  keeps the input's order (lines 908 and 909), so output row i is source point
  `source_index[i]`.

No `labels` or `instance_labels` are written; they serve only reference
metrics (lines 623 to 634).

**Point 1, decided: heights above ground for the primary cells, elevations
as a recorded secondary.** The options considered:

- (a) The clip of heights above ground, `clip_normalized.laz`, with z as it
  is. The slice then lies about 4.8 m above the ground across the whole clip
  (10% of a height range of about 48 m). That is how it sits in the release's
  example: the lowest points of its 28 trees lie within 3.7 m of one another,
  and the slice lies 0.5 to 3.5 m above the ground beneath each tree
  (finding 5). The provider has already dropped points outside -1 to 80 m,
  among them WREF_002's six outliers. The network sees the terrain flattened,
  unlike the example's slope of about 16 degrees; it sees only which voxels
  are occupied.
- (b) The clip with ground, `clip_rawground.laz`, with z minus the clip's
  lowest z, as the example plot's z starts at 0 and as the SegmentAnyTree and
  ForestFormer3D arms are fed. One slice at one elevation then crosses ground
  spanning 25.6 m (SOAP_031) and 14.7 m (WREF_002): it cuts trunks low on the
  slope and passes beneath the bases of the trees above, and WREF_002's
  outliers widen the z range if the network calls them tree.

Decision: (a) is the primary input, and the go or no-go is decided on the
four primary cells only. The routine finds trunks in one slice at a fixed
share of the z range, which presumes level ground; on these slopes only (a)
puts the slice where the release's example has it; the choice uses no field
stem, changes no setting, and is the convention a full run would have to use
at these sites. (b) is run as well, as a recorded secondary: the same four
cells fed the clip with ground exactly as sealed (z minus the clip's lowest
z, outliers included). Its numbers are reported beside the primary's and
cannot turn a no-go into a go or a go into a no-go. Eight cells in all.

### A1.4 Output adapter

The adapter reads the cell's output with `numpy.load(..., allow_pickle=False)`
and only its plain arrays, and refuses the file if it holds an object array
(with statistics off it holds none). `pred_instances` keeps the ids 1 to K and
maps the background label 0 to a missing value (`NA`) for
`reduce_instances()`; a negative label, which the routine should never leave
(lines 111 to 113 and 896 to 900), is refused, as are a non-integer label
array, another row count, and x or y that differ from the input's. Rows are
joined to source points through `source_index`, every source point exactly
once; the output's z is not used, since the routine may shift it (lines 717
to 723). Detections are the highest point of each instance in the source
clip's own coordinates (A1.10).

### A1.5 Trunk candidates

A trunk candidate is a base point k returned by `detect_base_points_sam3()`
(called at lines 861 to 867) whose instance id k (line 876) labels at least
one point of the output, located at its x and y plus the clip's origin, and
counted for criterion 2 when it lies in the plot core. Base points carry no
height.

**Point 2, decided: the recording wrapper.** The routine reports the base
points' positions nowhere: neither its result nor its files hold them, and
its messages give pixel coordinates only (finding 2 of the results page). The
options considered:

- (a) A recording wrapper: the runner replaces the name
  `detect_base_points_sam3` in the imported `point_cloud_segmentation` module
  with a function that calls the original with the same arguments, keeps a
  copy of the returned array and returns that very object. No file of the
  release is edited and no argument or result changes.
- (b) A position derived from each instance with the release's own
  `compute_base_points()` (lines 48 to 72: the mean x and y of the instance's
  points within 0.5 m of its lowest point, instances under 10 points
  skipped). No wrapper, but these are not the positions the routine reports,
  and they move with every assignment error.
- (c) A second call of the trunk-base functions on the routine's own
  `output/tree_points_only.npz` with the same arguments. A second SAM run,
  with no guarantee that it matches the first.

Decision: (a), accepted as an output adapter under criterion 1, because it is
the only option that counts the positions the routine itself reports and
assigns points to, as criterion 2 asks. The evidence required: a synthetic
test that the wrapper passes the arguments through unchanged and returns the
original's result unchanged; and, on the GPU, the release's example plot run
once with the wrapper and once without, comparing `pred_instances`. If they
differ, a second run without the wrapper shows whether the routine itself
varies between runs.

### A1.6 Segment Anything

The routine requires the checkpoint and stops without it or without the
`segment_anything` package (lines 840 to 844), so it is used at run time:
SAM turns each prompt into the mask whose centroid becomes a trunk base.
`sam_vit_h_4b8939.pth` was fetched on 8 December 2026 with one request to
the address the deposit's README leads to (its link to the publisher's
repository, whose README links the file on the publisher's host). It holds
2,564,550,879 bytes, SHA-256
`a7bf3b02f3ebf1267aba913ff637d9a2d5c33d3173bb679e46d9f338c26f262e` and MD5
`4b8939a88964f0f4ff5f5b2642c598a6`, whose first six digits are the name's
tag; a copy on Hugging Face lists the same size and SHA-256. Its pickle was
scanned statically before anything loaded it and names only tensor rebuilds
and an ordered dictionary. It is loaded only by the restricted weights-only
load (A1.7), inside `segment_anything` 1.0, whose `build_sam.py` reads it
with `torch.load(f)` (line 105). The runtime holds no module named `sam3`:
the trunk-base module tries it first (line 37) and would then take a stub
that always uses HDBSCAN (lines 613 to 618).

**Point 3, decided: a cell that falls back to HDBSCAN is a run of the
routine.** When SAM yields no trunk base, the trunk-base module falls back to
HDBSCAN on the slice points (lines 547 to 549, 607 to 611 and 620 to 623). The
options considered were (a) to count such a cell as a run of the routine and
(b) to count it as failing criterion 1. Decision: (a). The path is recorded
for each cell from the kept messages (trunk-base module lines 486, 548, 610,
615, 621 and 622), the tables carry it, and a go that rests on a cell that
fell back says so in the decision's own sentence.

A consequence found while building the runner, the same day and before any
run: with the shipped code a fallback cannot complete. Every fallback returns
`detect_base_points_hdbscan(points)` (lines 487, 513, 518, 539, 549, 559,
611, 618 and 623), which is a pair of the base points and the slice points'
cluster labels (lines 391, 448, 451 and 453), while SAM's success returns an
array (line 608). The routine takes the pair's length, 2, as a count of bases
(lines 869 and 876) and hands the pair to `cKDTree` (line 111), which raises
`ValueError` under the runtime's numpy 1.26.4 and scipy 1.10.1 (checked in
the base image with a synthetic pair, without the release's code). So a cell
whose SAM step yields no base ends with that error: the routine did not run
on it, and criterion 1 fails. The decision above applies only to a fallback
that completes, which the shipped code does not allow. The cell's messages,
the path and the error are recorded as for any other cell.

### A1.7 Runtime

- The image `matreeseg-sm120:2026-12-08` (ID
  `sha256:e6fe4b4a3a5447ada1faa2079418926a012653b915929c00ce7447a7031890a3`),
  built on the ForestFormer3D runtime's image `ff3d-sm120:2026-06-09`
  (checked from inside: Python 3.11.12, torch 2.7.0+cu128 with CUDA 12.8,
  torchvision 0.22.0, spconv-cu128 2.4.1 with cumm-cu128 0.9.1, numpy 1.26.4,
  scipy 1.10.1, scikit-learn 1.2.2). It adds, as PyPI wheels pinned by
  version and SHA-256 and installed without their dependencies: timm 1.0.15,
  tensorboardX 2.6.2.2, munch 4.0.0, hdbscan 0.8.40 (the last release that
  accepts scikit-learn 1.2.2), segment-anything 1.0 (the name the release's
  `requirements.txt` gives), and protobuf 4.23.4, which tensorboardX needs to
  import and the base image lacks. `pip check` adds timm's unused
  huggingface-hub and safetensors to the base image's own unmet entries and
  removes the base image's missing protobuf. The release's code and both
  checkpoints are mounted at run time, never built in.
- Environment settings that change no code: `TORCH_FORCE_WEIGHTS_ONLY_LOAD=1`,
  so that every `torch.load` is the restricted weights-only load whatever a
  caller passes (the release's own loader, `MAPtreeseg/util/train.py`
  line 68, and `segment_anything`'s pass no `weights_only`);
  `PYTHONDONTWRITEBYTECODE=1`; the code copy and fresh working folder of
  A1.1, its digests checked before each cell; containers with no network, a
  non-root user, `--memory=16g --memory-swap=16g`, and read-only mounts except
  the run's output folder. The runner also starts the container with a
  read-only root file system and a private `/tmp`, all capabilities dropped
  and no privilege escalation.
- No conversion of the weight layout: the checkpoint is in spconv 2's layout
  and matches the network the code builds, tensor for tensor (finding 7 of
  the results page).
- Checks before any cell, on the GPU and on synthetic data only: spconv's
  `PointToVoxel` and a sparse convolution; `NIBIO.pth` loaded strictly into
  the network the routine builds, with no missing, unexpected or resized key,
  and one forward pass; the trunk-base module's SAM check taking the
  `segment_anything` path; SAM ViT-H loaded and run on a synthetic image.
  Done without the GPU on 8 December: the image's imports, `import sam3`
  failing, torch 2.7.0, the forced weights-only load refusing a global
  outside PyTorch's allowlist even when `weights_only=False` is passed, the
  code copy's 27 files against the listing, and an import of the routine's
  module, with no bytecode written.

### A1.8 Installation check on the release's own example

Before any pilot cell, the routine is run on `plot_23_annotated.npz` as the
README instructs, in the same runtime and container settings as the cells:
the call the agent's tool makes for the README's worked example
(`tree_agent_tools.py` lines 147 to 162: statistics on,
`cloth_filter_mode="auto"`, the output under `output/`), without running the
agent. Recorded: the path (SAM or fallback), the number of instances against
the 28 labelled trees, how many labelled trees are recovered, time and peak
GPU memory. A labelled tree counts as recovered when more than half of its
points fall in one predicted instance and more than half of that instance's
points are its own (background points an instance holds count as not its
own). The check carries no weight in the go or no-go. If the routine stops
with an error or returns no instance on its own example, the pilot stops
there as a fault of the runtime, to be fixed in the environment and never by
changing the release's code or settings. The example is also run without
the wrapper, for A1.5.

### A1.9 Additions to what is recorded and checked

Recorded for each cell, in addition: the base points with their ids, the
path that produced them, the slice's height and half-thickness (computed by
the routine's rule from its own `output/tree_points_only.npz`), the number of
points in the slice, the routine's printed messages, and the SHA-256 of the
code copy's files, both checkpoints and every input and output.

Checked, in addition: the wrapper passes arguments and result through
unchanged; the output adapter refuses an object array, a negative label, a
non-integer label array, another row count and moved x or y; the input
adapter keeps centimetres at UTM-sized coordinates; the criteria flag a go
that rests on a cell that fell back; the installation check's recovery rule
on a synthetic labelling.

### A1.10 Consequence for the comparison

For the primary cells the Comparison section's `det_to_agl()` step is
replaced by each instance's highest point taken as it is, from the
normalised clip's coordinates, which are already heights above ground. For
the secondary cells the section stands as written, with `det_to_agl()`
against the clip's terrain raster. Both are set beside the stored
SegmentAnyTree and ForestFormer3D counts, whose files' SHA-256 are checked
against the table above.
