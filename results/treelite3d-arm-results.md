# TreeLite3D: desk stage of a possible detector arm

**Status: examined, not run; decided no-go on 8 December 2026.** Desk stage
completed on 7 December 2026.

TreeLite3D is a published learned model that segments individual trees in
LiDAR point clouds. The methods survey of 16 November 2026 (summarised in the
literature section of the paper proposal and in Section S24 of the paper's
supplement) proposed it as a
*completeness arm*: a detector run so that the benchmark covers the public
models of its kind, not because it is expected to beat the arms already run.
This document records the desk stage: the checkpoint and its terms, what a
run would take, the published third-party evidence, and the case for and
against running it. Whether to run it (go) or not (no-go) was the repository
owner's decision. On 8 December 2026 the owner decided not to run it; see
[the decision](#the-decision).

Nothing was installed, built, imported, executed or loaded. The upstream code
was read as text at a pinned commit, the container image was identified from
registry metadata without being pulled, and the two checkpoints were
downloaded and hashed but never opened with a deserialiser: they are Python
pickles, which can run code when loaded. Every web source was read on
7 December 2026 over plain HTTPS with the user agent `research-client` and no
account.

## Summary

- **Checkpoint.** The upstream README links a public Google Drive folder with
  two files. The one its inference command names, `model_best.pth`, is
  313,587,253 bytes, SHA-256 `b1a5a190…563926cc`, and downloads without an
  account. The repository's only licence file is Pointcept's MIT text with
  Pointcept's copyright line, GitHub classifies the repository as MIT, the
  TreeLite3D authors add no licence or copyright line of their own, and
  nothing states terms for the weights.
- **Training data.** The paper's labelled experiments use FOR-instance drone
  scans at about 500 to 9,500 points/m²; the released checkpoint's labelled
  data are not stated. Self-supervised pretraining used unlabelled drone
  tiles and about 5,500 airborne tiles at 20 to 30 points/m², partly from the
  USGS 3D Elevation Program (3DEP). No benchmark site or outside dataset is
  listed in either set; 3DEP tiles over the California plots, from flights
  other than the NEON clips the benchmark scores, cannot be ruled out.
- **Third-party evaluation.** On 22 alpine plots (1,437 trees, 36 to 173
  points/m²) TreeLite3D scored pooled F1 0.139 with its published settings
  and 0.622 with grouping settings chosen on the same plots, against 0.749
  for SegmentAnyTree and 0.707 for ForestFormer3D, both untuned. Its recall
  is 0.055 above what as many uniformly placed detections reach, the smallest
  excess of the five methods. SegmentAnyTree's pooled recall lead over it has
  an interval that includes zero, but at the sparser site, Chamrousse, the
  lead is +0.213 [+0.096, +0.278]. When the denser site is thinned by pulse to
  about 30 points/m², still denser than the benchmark's clips, its recall
  falls from 0.678 to 0.21, where SegmentAnyTree keeps 0.545. Both of its
  scores were most likely obtained with raw intensity, an input scale the
  evaluation's own converter says the model was not trained on.
- **Runtime.** The upstream image is PyTorch 1.11.0 with CUDA 11.3 and an
  unpinned `spconv-cu113`; inference also needs two CUDA extensions compiled
  from the repository, and the README's command names a missing configuration
  file. The ForestMamba image already holds spconv 2.4.1 for the RTX 5090 and
  is the closer base for a rebuild. GPU time is not the deciding cost: a run
  is estimated at about an hour or less, assuming a per-cell start-up like
  ForestMamba's.

## Assets

### Upstream code and licence

| Item | Value |
| --- | --- |
| Repository | <https://github.com/aldinorizaldy/TreeLite3D>, branch `main` |
| Pinned commit | `5f5f85cea6e29096bec1e752c8c612b16120d1e7`, committed 2026-11-21 03:21:48 UTC, the head on the access date |
| Head the survey saw | `0fbd0ee83876f521e6791f0f09f22faf8a6c4244`, 2026-10-28 09:51:42 UTC |
| Changes since | Species classification in four files. `pointcept/datasets/__init__.py` gained an import (line 23) of the new module `forspecies.py`, which the tester therefore loads; that module imports only NumPy, PyTorch and Pointcept. No other file the inference path loads changed |
| Paper | Rizaldy et al., [arXiv 2511.06331](https://arxiv.org/abs/2511.06331) v3 (22 June 2026, CC BY 4.0); journal version <https://doi.org/10.1016/j.rse.2026.115564> |

`LICENSE` is the MIT text with the line "Copyright (c) 2023 Pointcept"; it
is the only licence file, and GitHub's licence field reads MIT. No file
carries a licence or copyright line of the TreeLite3D authors; the TreeLite3D
files keep Pointcept's author headers. Some vendored preprocessing files
carry their own headers, among them a GPL-3.0 `plyfile.py` in the ScanNet
preprocessing, which inference does not load. The paper says the "pretrained
models … are openly available" at the repository (page 43), which names no
licence.

### Checkpoint

README line 48 links the folder `12IYq9gx-p1BQntIBxKyNLWlb47LIeM3A`. Its
public listing (`drive.google.com/embeddedfolderview?id=<folder>`) shows a
folder named `model` holding two files and nothing else.

| File | Drive file ID | Bytes | SHA-256 | Served as last modified |
| --- | --- | ---: | --- | --- |
| `model_best.pth` | `1udVYoSEs53_hLkL6vx8vIw7TCZXf-4Nu` | 313,587,253 | `b1a5a190a803a5b80017b1bbe4fb15dc3e8256a0e3d4a270c2fe1b1c563926cc` | 2026-08-13 12:42:41 UTC |
| `model_last.pth` | `1Y0OciLH3DC47l_TUylz198hpT6jQhH8f` | 313,587,253 | `189c806887a5c50b683815c6d257f08efef4d2585a9113ff32bf93cc424b04d1` | 2026-08-13 12:40:34 UTC |

- **Route.** `https://drive.usercontent.google.com/download?id=<file ID>&export=download`
  answers with a page saying the 299 MB file is too large to scan for
  viruses; the same request with `confirm=t` and the page's `uuid` returns
  the file. No sign-in is involved; the repository's mirror script uses this
  route for the ForestMamba checkpoint.
- **Status.** Both files were downloaded and hashed twice, with the same
  hashes. The README's inference command (line 79) names `model_best`, so a
  run would use `model_best.pth`; nothing states how the two files differ.
- **Format.** PyTorch zip archives of `archive/data.pkl`, `archive/version`
  and 550 tensor records, by the zip index. The pickle was not read, so the
  epoch, the sparse-convolution weight layout and any metadata are unknown.

### Image and pins

README line 72 recommends `pointcept/pointcept:v1.5.0-pytorch1.11.0-cuda11.3-cudnn8-devel`
and links its manifest digest `sha256:8bdaf256…21feb823`, which Docker Hub
lists for the tag: pushed 29 August 2023, 8,828,836,175 bytes compressed.
Its configuration and build history were read from the registry with an
anonymous pull token; no layer was pulled.

[`docs/treelite3d-assets.json`](../docs/treelite3d-assets.json) holds every
pin: the upstream commit with the size and SHA-256 of each upstream file
cited here, the checkpoints, the image, the paper, and the third-party
evaluation's commit with each of its files cited here.
[`scripts/inventory_treelite3d_assets.R`](../scripts/inventory_treelite3d_assets.R)
checks the commits and their dates (GitHub API), the pinned files, the Drive
listing and the checkpoints, downloading a missing checkpoint into a `.part`
file renamed only once its size and hash match, and stops on any difference;
the image and paper entries are a record only. `CHECK=local` checks the
checkpoints in place, offline. Both forms passed on 7 December 2026 with the
heads still at the pins. The script never deserialises a checkpoint; its test
(`tests/testthat/test-treelite3d-inventory.R`) uses a fake server.

```sh
Rscript scripts/inventory_treelite3d_assets.R OUT=$CLAUDE_JOB_DIR/treelite3d_arm [CHECK=local]
```

## What the model is

TreeLite3D is built on Pointcept, a point-cloud deep-learning code base, and
follows PointGroup: a sparse 3-D convolutional U-Net encodes the voxelised
points, one head predicts each point's class and another its offset to the
centre of its tree, and the shifted points are grouped into trees by a
breadth-first search within a fixed radius. In the paper the encoder is
pretrained without labels by Masked Scene Contrast (Wu et al. 2023) and then
trained with labels (sections 3.3 and 3.6.1). File references are to the
pinned commit; "the configuration" is
`configs/trees/TREE-UNIFIED-insseg-pointgroup-v1m1-0-spunet-base copy.py`,
the only instance configuration (its name ends in " copy").

- **Classes and inputs.** Four classes, terrain, stem, crown and branch
  (configuration lines 15–21), and six input channels (line 29): the
  coordinates and three further channels (line 215).
- **Network voxel.** The points reach the network on a 0.12 m grid (lines
  185–192); the paper states a 5 cm voxel (page 14). The `voxel_size` of
  0.05 (line 48) only scales the shifted coordinates before clustering
  (`pointcept/models/point_group/point_group_v1m1_base_TREE.py`, line 100).
- **Grouping.** Every class but terrain is mapped to "tree" (model lines
  103–105); points are joined within `cluster_thresh` 1, that is 0.05 m in
  shifted space, into components of at least 50 points, and components of
  more than 100 become instances (configuration lines 39–48; model lines
  128–156). The radius equals the paper's value for two of its five regions
  (NIBIO and SCION; 2 and 3 for the others); the paper's minimum cluster is
  1,000 points (pages 20–21), the released one 50 and 100.
- **Terrain is clustered too.** The paper says clustering runs "exclusively
  on the points labeled as trees" (page 20), but the configuration ignores
  only class −1 (line 22) and `bfs_cluster` joins neighbours of one class
  (`libs/pointgroup_ops/src/bfs_cluster.cpp`, line 69), so terrain also forms
  instances, of class 0.
- **Encoder.** `pointcept/models/sparse_unet/spconv_unet_v1m1_base.py` uses
  the spconv 2 interface (line 14); its syntax tree equals that file at
  Pointcept's v1.5.0 tag.

## What it was trained on

| Set | What the sources say | Source |
| --- | --- | --- |
| Labelled, the paper's experiments | FOR-instance drone scans from Norway, the Czech Republic, Austria, New Zealand and Australia; 21 development and 11 test plots; about 498 to 9,500 points/m²; domain adaptation from NIBIO to SCION | arXiv v3, pages 9, 16, 26, 36 |
| Labelled, the released checkpoint | Not stated. The configuration reads `data/trees_UNIFIED` (line 59) with classes that differ from the FOR-instance classes the paper lists (page 9) | Configuration lines 15–21, 59 |
| Unlabelled, drone | About 400 tiles of 20 m, about 5,000 points/m², 16 ha in Germany, from GFZ Potsdam | Table 1 (page 11), page 43 |
| Unlabelled, airborne | About 5,500 tiles of 100 m at 20 to 30 points/m², "Multi-country (Europe, North America, South America)"; named sources USGS 3DEP, AHN-4, Estonia, LidarBC and New Brunswick, besides unnamed "collaborating research institutions" | Page 10, Table 1 |

The repository also registers loaders named for two airborne data sets the
paper does not name, ISPRS Vaihingen 3D and the 2018 IEEE GRSS Data Fusion
Contest (`pointcept/datasets/__init__.py`, lines 16–17; absent from
Pointcept's v1.5.0 tag); no shipped configuration uses them.

The airborne tiles resemble the benchmark's native clips in density (median
18.7 all-return points/m² in the plot cores, by the
[core-density study](core-density-results.md)), and no learned point arm the
benchmark has run lists airborne scans from crewed aircraft. Density alone is
not the deciding difference, though: SegmentAnyTree was trained with labels
on copies thinned to 10 points/m² ([detector table](detector-table.md)),
while TreeLite3D's airborne data were unlabelled.

| Benchmark data | Labelled set | Unlabelled set |
| --- | --- | --- |
| NEON clips of the five sites (2021 flights) | Not listed; the released checkpoint's set could not be established | NEON not listed. 3DEP is, and holds clouds over the California plots from other flights; a tile there would expose the model to another unlabelled acquisition of the same stand, not to the clip scored. No public 3DEP tile set covers the Washington plots (README). Could not be established |
| 3DEP clouds of the [3DEP cross-check](native-ql2-crosscheck-results.md) (43 California plots) | Not listed; could not be established | The one benchmark use that could share the exact cloud. Could not be established |
| FGI-EMIT (Finland) | Not listed; could not be established | Not among the named sources; could not be established |
| NEWFOR (Alpine plots) | Not listed; could not be established | Not among the named sources; Europe is in the region list; could not be established |

As in the [checkpoint overlap review](fgiemit-checkpoint-overlap-results.md),
no overlap is documented and absence is unproven. Unlabelled exposure never
includes the field stems the benchmark scores against.

## The third-party evaluation

The repository [jossuema/treelearn-density-transfer](https://github.com/jossuema/treelearn-density-transfer)
(Malla Campoverde, Osorio Tinitana and Tusa, Universidad Técnica de Machala;
code and aggregated results, no paper) was read at commit `a45b3014` of
30 November 2026. Every figure below but the GPU timings is the same at its
first commit, `d6082bb6` of 11 November 2026, which the survey saw; the
timings (`results/gpu_runtimes.json`) first appear in its second commit, of
29 November. It scores three
networks from their released weights and two classical methods tuned on each
plot against 1,437 field-inventoried trees on 7 plots at Chamrousse (France,
median 40.9 points/m²) and 15 at Pellizzano (Italy, median 110.3).

| Figure the survey quoted | Value and source | Confirmed |
| --- | --- | --- |
| F1 0.622, TreeLite3D | TP 810, detections 1,169, references 1,437, F1 0.622; `results/main_evaluation.json`, `main` → `Both`, lines 404–409, setting `t4_p30` (line 2) | Yes, for the tuned setting |
| F1 0.749, SegmentAnyTree; 0.707, ForestFormer3D | Same block, lines 349 and 389 | Yes |
| 22 plots, 1,437 trees, 36 to 173 points/m² | `density` block (lines 37 and 73: 36.1 and 172.9); density is all points in the scored region per m² (README lines 125–127) | Yes |

**Tuning.** The evaluation's authors publish TreeLite3D both as released and
tuned, and call the tuned figure an upper bound ("oracle … an upper bound",
`analysis/treelite_results.py`, lines 1–12); the survey quoted 0.622 without
that caveat.

| TreeLite3D setting | Recall | Precision | F1 | Detections |
| --- | ---: | ---: | ---: | ---: |
| Released: 0.05 m, proposals over 100 points (`t1`) | 0.075 | 0.908 | 0.139 | 119 |
| Best of 23 on the same 22 plots: 0.20 m, 30 points (`t4_p30`) | 0.564 | 0.693 | 0.622 | 1,169 |
| Chosen on the other 21 plots, plot by plot | 0.564 | 0.693 | 0.622 | 1,169 |

- The 23 settings are 22 swept ones plus the released one
  (`results/treelite_evaluation.json`). The grid is irregular: proposal
  sizes of 12 to 50 points were tried only at radii of 3 to 6 units and 30
  points also at 8, which fits a search refined around the best result.
  Leave-one-plot-out selection picks `t4_p30` in all 22 folds, so selection
  among these candidates did not inflate the score within these two sites;
  it cannot undo how the candidates were chosen.
- `t4_p30` is not fully specified. The runner stores the radius but passes
  the proposal option as free text that is not recorded
  (`modal/run_treelite.py`, lines 304–320), and the cluster minimum of 50
  must also have changed, since the sizes 12, 20 and 30 give different
  results. The setting cannot be reproduced exactly.
- The comparison is asymmetric. SegmentAnyTree and ForestFormer3D ran at
  their released defaults (README lines 140–145); AMS3D (F1 0.726) and the
  watershed (0.570) were tuned on each plot; TreeLite3D had two settings
  chosen on all 22 plots. The tuning favours TreeLite3D, the intensity scale
  below disfavours it.
- By site, with `t4_p30`: at Pellizzano its recall is the highest of the five
  methods (0.678; SegmentAnyTree 0.624) and its F1 0.658 against 0.733; at
  the sparser Chamrousse its recall is 0.494 against 0.707 and F1 0.594
  against 0.758 (`results/paired_comparison.json`, `per_site`). Its
  Pellizzano recall is only 0.032 above chance (0.678 against 0.645), where
  SegmentAnyTree's excess is 0.136 and ForestFormer3D's 0.124
  (`results/chance_floor.json`, thinning block at 100% of pulses).

**Chance floor.** A uniform detector given each method's number of
detections in each plot's scored region, matched alike (40 draws, line 31
of `analysis/chance_floor.py`; method in lines 1–10), recovers 0.509 of the
trees for TreeLite3D's 1,169 detections, so its recall of 0.564 exceeds
chance by 0.055, the least of the five methods: SegmentAnyTree 0.161, AMS3D
0.140, ForestFormer3D 0.135, watershed 0.097 (`results/chance_floor.json`,
3.5 m).
Nearest stems are a median 1.89 m apart at Chamrousse and 1.98 m at
Pellizzano, inside the 3.5 m tolerance.

**Pulse thinning.** The 15 Pellizzano plots were thinned by whole pulses and
rescored (README lines 107–129); TreeLite3D kept `t4_p30`:

| Pulses kept (mean density, points/m²) | TreeLite3D recall / F1 | SegmentAnyTree recall / F1 | ForestFormer3D recall / F1 |
| --- | --- | --- | --- |
| 100% (118.1) | 0.678 / 0.658 | 0.624 / 0.733 | 0.630 / 0.719 |
| 25% (29.5; plots 22.7 to 43.0) | 0.210 / 0.338 | 0.545 / 0.675 | 0.372 / 0.534 |

Sources: `results/thinning_t4_p30.json`, `thinning_SAT.json`,
`thinning_FF3D.json` and `thinning_density.json`. The paired per-plot recall
drop is 0.424 [0.296, 0.536] for TreeLite3D (14 of 15 plots down), 0.311
[0.234, 0.384] for ForestFormer3D and 0.109 [0.052, 0.175] for
SegmentAnyTree (`results/multiplicity.json`). Even at 25% the clouds are
denser than the benchmark's native clips. The headline densities are means
over plots (`analysis/thinning_density.py`, line 53); the median at 25% is
27.4.

**Paired tests.** SegmentAnyTree's recall minus TreeLite3D's, plots
resampled in pairs, is +0.112 [−0.015, +0.190] over both sites, +0.213
[+0.096, +0.278] at Chamrousse and −0.053 [−0.125, +0.030] at Pellizzano
(`results/paired_comparison.json`, `diff_vs_SAT`). Pooled, the interval
includes zero; at Chamrousse it excludes zero. In the declared family of
correlations between recall and plot density over the 22 plots, only
TreeLite3D's survives the Benjamini-Hochberg correction (q 0.001;
`results/multiplicity.json`); with the sparse plots all at Chamrousse and the
dense ones at Pellizzano, that correlation mixes site with density.

**Input mismatch.** The converter passes raw LAS intensity unless told
otherwise, as its docstring declares (`modal/prepare_treelite_data.py`,
lines 11–14, 38–41 and 59–65), and its own comment says the model "trained
seeing ~200 in that channel and with the raw values it sees ~0" (lines
31–34). No published result records either of
its rescaling options, so both 0.139 and 0.622 were most likely obtained with
an input the model was not trained on. Among the three networks only
TreeLite3D reads intensity: ForestFormer3D and SegmentAnyTree take
coordinates alone, as this repository stages them
(`gpu/forestformer3d-sm120/ff3d_arm.py`, lines 40 and 53;
`gpu/run_segmentanytree.py`, line 6).

**Matching and checkpoint.** One detection per instance of at least 10
points, at its highest point (`modal/run_treelite.py`, lines 192 and
236–243; instances of every class are kept). Detections count inside the
reference stems' convex hull enlarged by 1.5 m (`modal/evaluation_core.py`,
lines 101–106) and pair one to one by increasing horizontal distance up to
3.5 m, with no height check (`analysis/main_evaluation.py`, lines 40–53);
counts are summed over plots and intervals come from 2,000 plot resamples
(lines 87–101). The benchmark matches within 4 m with a height check. The
evaluation downloaded the same Drive folder (`modal/download_treelite_weights.py`,
line 15) and ran its `model_best.pth` (`modal/run_treelite.py`, line 84) on a
rented NVIDIA T4 from the upstream image, cloned without a pinned commit and
with the configuration renamed (lines 25 and 31–50). It records no hash; by
date it was very likely the pinned file, which is not established.

The evaluation's Pellizzano plots are named `p1` to `p15` from a Trento data
set; the benchmark's [NEWFOR validation](newfor-multichm-results.md) has two
Pellizzano areas, 07 and 08. How the two sets relate was not established.

## What a run needs

From the pinned commit and the image metadata:

| Need | Upstream | Source |
| --- | --- | --- |
| PyTorch, CUDA, cuDNN, Python | 1.11.0, 11.3.0, 8.2.0.53; Python 3.8 by the third party's runner, not verified | Image configuration; third party's `modal/run_treelite.py`, lines 36–38 |
| Sparse convolution | `spconv-cu113`, unpinned, installed on 29 August 2023; spconv 2 interface | Image history |
| Pointcept | "Pointcept 1.5.0"; of eleven files compared with the v1.5.0 tag, nine are byte-identical, the encoder differs in formatting only, and `pointcept/engines/test.py` adds the instance tester. The image predates that tag (31 December 2023), and `scripts/build_image.sh` is Pointcept's generic script (defaults PyTorch 2.0.1, CUDA 11.7), so the image history is the authority | README line 72; `scripts/build_image.sh`, lines 1–3 |
| Compiled CUDA code | `pointops` (`pointcept/engines/test.py`, line 17) and `pointgroup_ops` (model line 14), built in the image from Pointcept's main branch of 29 August 2023 for compute capabilities 5.2 to 8.0, with PTX (NVIDIA's intermediate code, compiled by the driver for newer GPUs) for 7.0. `pointgroup_ops` needs Google's sparsehash headers (`bfs_cluster.cpp`, line 15) and uses the deprecated `Tensor::data<T>()` (lines 41–45, 120–122, 133–134); neither `setup.py` sets a C++ standard (lines 54 and 29 pass only `-g` and `-O2`) | Image history |
| Other packages at import | `torch_geometric` (encoder line 15), `timm` (line 17), `torch_scatter`, `einops`, `addict`, `yapf`, `regex`, `termcolor`, `scipy` and the compiled `SharedArray` (`pointcept/utils/cache.py`, line 9); MinkowskiEngine optional (`pointcept/models/sparse_unet/mink_unet.py`, lines 13–16) | Static walk of the import statements from `tools/test.py` |
| Entry point | `sh scripts/test.sh -g 1 -p python -d trees -c TREE-UNIFIED-insseg-pointgroup-v1m1-0-spunet-base -n TREE-UNIFIED_trees_insseg-pointgroup-v1m1-0-spunet-base -w model_best` runs `tools/test.py` with `InsSegTester` (`pointcept/engines/test.py`, line 342). `-c` reads `configs/trees/<name>.py` (`scripts/test.sh`, lines 55–60), which does not exist | README line 79 |
| Input | One `.pth` pickle per scene in `data/trees_UNIFIED/test` holding `coord`, `color`, `semantic_gt` and `instance_gt`; the labels are needed at inference (`pointcept/datasets/trees.py`, lines 78 and 90–108; model lines 57–92) | Configuration lines 171–174 |
| Features | The paper names the three channels intensity, return number and number of returns (page 14) and scaled the pretraining data's intensity and echo values to [0, 1] (page 10); the configuration applies `x/127.5 − 1` (`pointcept/datasets/transform.py`, lines 113–117); the third party, reading the authors' sample, found the order intensity, number of returns, return number and intensities up to 963,288 | Third party's `modal/prepare_treelite_data.py`, lines 3–14 and 31–34 |
| Preprocessing | Heights from the scene's lowest point (`CenterShift`, line 176); one random point per 0.12 m cell (lines 185–192; `transform.py`, lines 819–823), the network's voxel, against the paper's 5 cm (page 14). With no seed set Pointcept draws one and records it in the dumped configuration (`pointcept/engines/defaults.py`, lines 120–127). The instance path applies only the transform list (`trees.py`, lines 151–154), which holds no crop (line 193 is commented out; `crop=None` at line 230 belongs to test settings that path does not use) | Files cited |
| Output | Per scene, in unsorted loader order (`trees.py`, line 66): `instance_pred_<i>.npy`, the index of the proposal holding each input point, in which a point in no proposal gets 0 like the first proposal (model lines 177–179), and `semantic_pred_<i>.npy`, both mapped to every input point by nearest neighbour; `shifted_coord_<i>.npy` has one row per grid-sampled point and is not mapped back (`pointcept/engines/test.py`, lines 711–724 and 760–772) | Files cited |
| Checkpoint loading | Unrestricted `torch.load`, then a strict load (`pointcept/engines/test.py`, lines 72 and 82) | File cited |
| Density, tile size, GPU memory | Not stated. Training used four A100 GPUs (README line 88); the third party ran inference on a T4, a 16 GB card by its specification | Third party's `results/gpu_runtimes.json` |

## What the workstation already has

Of the learned arms' images under [`gpu/`](../gpu) (recorded in
[`docs/model-provenance.json`](../docs/model-provenance.json)), only two hold
spconv built for the RTX 5090; the SegmentAnyTree and SAM2Point images and
their MinkowskiEngine base hold MinkowskiEngine only. The images themselves
were not inspected.

| Image | Sparse convolution | Stack | Also holds |
| --- | --- | --- | --- |
| `ff3d-sm120` (ForestFormer3D), `sha256:fd60f5cd…` | spconv-cu128 2.4.1, cumm-cu128 0.9.1 (Dockerfile lines 16–22) | PyTorch 2.7.0, CUDA 12.8, Python 3.11 | `torch_scatter` 2.1.2 compiled for 12.0, `addict`, `yapf`, `termcolor`, `scipy` |
| `forestmamba-sm120`, built from it | The same | The same | Also `einops` 0.8.2 and `regex` |

| Need | Upstream | On the workstation | Gap |
| --- | --- | --- | --- |
| PyTorch, CUDA | 1.11.0, 11.3 | 2.7.0, 12.8 | PyTorch 1 against 2, CUDA 11 against 12 |
| spconv | `spconv-cu113`, version unrecorded | spconv-cu128 2.4.1 | Same interface; checkpoint layout unknown |
| `pointops`, `pointgroup_ops` | Up to compute capability 8.0 | None | Compile for 12.0 |
| `torch_geometric`, `timm`, `SharedArray` | Unpinned | `torch-geometric` 2.3.1 in the SegmentAnyTree image; `timm` 0.9.16 in the TreeisoNet environment, with PyTorch 2.7.0 (`gpu/setup_treeisonet_env.sh`, lines 15–21) | Add; `SharedArray` compiles from source |

**Rebuild.** An image from `forestmamba-sm120`, the closer base since it
already has `einops` and `regex`, adding `torch_geometric`, `timm` (the pin
under 1.0 keeps the `timm.models.layers` the encoder imports), `SharedArray`
and the sparsehash headers, compiling the two extensions for compute
capability 12.0, and carrying an *adapter*: the benchmark's code that stages
a clip in the model's input format and turns its output back into labelled
points, as `gpu/forestmamba-sm120/fm_arm.py` does for ForestMamba. mmcv
2.0.0 and `torch-points-kernels` were compiled here for the 5090 after
patches ([ForestFormer3D runtime](../gpu/forestformer3d-sm120/README.md)).

**What cannot be known without trying.**

- Whether the extensions compile under PyTorch 2.7 and CUDA 12.8 (mmcv 2.0.0
  had hard-coded C++14 and needed C++17; these two set no standard), and
  whether PyTorch 2.7 still accepts the deprecated accessor.
- Whether the checkpoint's sparse-convolution weights are in spconv 2.4.1's
  layout; a strict load would refuse a mismatch. ForestFormer3D's needed a
  permutation disabled, ForestMamba's one applied.
- Whether the 2023 code behaves the same under newer packages; the
  SegmentAnyTree port met five breaks, among them `torch.load` refusing
  pickled objects by default from PyTorch 2.6.
- Whether a port reproduces the model: the authors publish no predictions
  (README lines 52–56 show images), so ForestMamba's parity check has no
  counterpart; the upstream image on a GPU it supports is the substitute.
- Whether runs repeat beyond the seed: ForestMamba's did not, because the
  sparse-convolution kernels are outside PyTorch's deterministic control.
- Whether the upstream image runs on the RTX 5090; the upstream environments
  of SegmentAnyTree (PyTorch 1.9, CUDA 11.1) and ForestFormer3D (1.13, 11.6)
  do not, by their runtime notes.

**What trying would not tell.** The intensity scale and channel order the
checkpoint expects, the largest risk to a valid result: a run with the wrong
scale executes normally. Nor does trying recover the third party's `t4_p30`.

## The two runtimes

| | Rebuild on the workstation | Rented GPU with the upstream image |
| --- | --- | --- |
| Steps | Build from `forestmamba-sm120`; compile the extensions; adapter; strict load; port check against the upstream image on one clip; smoke test; run | Pull the image by digest on a GPU its compiled code covers (7.x or 8.x by its build flags; the third party used a T4); clone the pinned commit; rename the configuration; adapter; upload staged clips and checkpoint; smoke test; run; download and score locally |
| Uncertain | The compile, the weight layout, numerical agreement with PyTorch 1.11, the port check | The provider's support for an 8.8 GB CUDA 11.3 image; the unpinned packages inside it; transfer of the clips; a run off the workstation, unlike every other arm |
| Provenance to record | In `docs/model-provenance.json`: image ID and build files, upstream commit with a modification flag and patch digest, checkpoint source and SHA-256, the grouping and feature settings; the checkpoint in `gpu/CHECKSUMS.sha256`; a `gpu/TreeLite3D.commit` pin; a `pip freeze` lock; run manifests and receipts | The same with the registry digest instead of an image ID and build files, plus provider, GPU, driver, the container's `pip freeze`, and the SHA-256 of every uploaded clip against the sealed root's `clip_manifest.csv` and of every output |

**GPU time, estimated, is not the deciding cost.** The third party's passes
over its 22 plots took a median 61 s (51 to 80 s over 23 passes) on a T4
(`results/gpu_runtimes.json`; 16 GB by the card's specification). Those
plots hold 1,795,863 points inside their scored regions alone (`density` of
`results/main_evaluation.json`). The arm's
212 cells hold about 106 × 109,572 + 106 × 44,162 = 16.3 million points
(median clip sizes of the native and 8 points/m² rungs,
[ForestMamba compute table](forestmamba-results.md#compute)). Scaled by
points, 16.3 / 1.80 × 61 s = 553 s, about 9 minutes, an upper estimate since
the third party's clouds held at least those points; scaled by plots,
212 / 22 × 61 s = 588 s. The estimate assumes that TreeLite3D's per-cell
start-up equals ForestMamba's, which runs each cell in its own container:
that arm's wall-minus-inference time of 11.7 s (native) and 11.6 s
(8 points/m²) per cell adds 212 × about 11.65 s = 41 minutes. The estimated
total is about an hour or less. The third party's largest plot holds
331,515 points in its scored region, three times the median native clip, and
ran on that card; the model's memory need is not stated.

## What the arm would be if run

- **Scope.** Native density and the 8 points/m² rung only, the scope the
  [triage table](../docs/model-benchmark-plan.md) gave ForestFormer3D: the
  `adopted` population of the [frozen-clip study](frozen-clips-results.md)
  (106 plots, 2,525 stems at five sites), 212 cells read through
  `frozen_scope()` and `frozen_clip()` from the sealed root, which is neither
  decimated nor written.
- **Smoke test first.** Two native plots, one tower and one distributed,
  named beforehand; it passes when the checkpoint loads strictly, every input
  row returns in order with a valid label, and tree instances are found.
- **Settings fixed before any run.** The triage table's zero-shot protocol
  allows released defaults or settings from prior work recorded in the run's
  ledger, never settings tuned on the benchmark's scores. Three candidates
  for the grouping radius and minimum sizes can be fixed that way: the
  shipped configuration (0.05 m, 50 and 100 points); the paper's values (1 to
  3 units, 1,000 points); or a rule tied to the measured point spacing. The
  [SegmentAnyTree radius check](segmentanytree-radius-results.md) is the
  precedent for the third: a radius scaled to 1.5 and 3 times the point
  spacing did not rescue that detector. The third party's `t4_p30` is not
  fully specified. The intensity scale and channel order need a declared
  rule too.
- **Adapter.** Noise classes left out and heights measured from the lowest
  ground return, because the model measures heights from the scene's lowest
  point; x and y centred; dummy labels; a fixed seed; instances read from the
  proposal masks and classes, terrain instances dropped; a loader that
  refuses all but audited tensor types before unpickling, as
  `gpu/forestmamba-sm120/fm_checkpoint.py` does; output in ForestFormer3D's
  *whole-scene schema*, every input point in order with its instance label
  and confidence ([ForestFormer3D runtime](../gpu/forestformer3d-sm120/README.md)),
  so the existing scene checks read it.
- **Scoring.** Highest points scored by the unchanged harness (greedy one to
  one within 4 m with the height check, nominal plot core, pooled counts,
  paired plot-bootstrap intervals), compared on equal support with *the
  paper's re-run arms* (the runs on the sealed clips behind the draft paper's
  tables, as in the [ForestMamba benchmark](forestmamba-results.md)), labelled
  post hoc. The manuscript names TreeLite3D among the models not evaluated
  (Section 2.3); a run would add one post hoc row outside the tables.

## The decision

The case as it was put to the repository owner:

| For running it | Against running it |
| --- | --- |
| Pretrained on unlabelled airborne tiles at 20 to 30 points/m², near the benchmark's density; no other learned arm here lists airborne data | Released: F1 0.139 on 22 alpine plots; tuned on those plots: 0.622, below SegmentAnyTree (0.749) and ForestFormer3D (0.707), both untuned |
| Tuned, its pooled recall gap to SegmentAnyTree has an interval that includes zero (+0.112 [−0.015, +0.190]), and its recall is the best of five at Pellizzano | Its recall is 0.055 above a uniform detector's, the least of five methods; at Pellizzano only 0.032 above chance (SegmentAnyTree 0.136, ForestFormer3D 0.124); at the sparser Chamrousse SegmentAnyTree leads in recall by +0.213 [+0.096, +0.278] |
| Both third-party scores likely used raw intensity, a scale the model was not trained on, so they may understate it | At 25% of pulses (about 30 points/m², still denser than the benchmark) its recall fell to 0.21, against 0.545 for SegmentAnyTree |
| GPU time estimated at about an hour or less (assuming ForestMamba's per-cell start-up); spconv for the 5090 already built here | Two extensions never built here and no reference predictions for a port check; or a rented GPU, a runtime no other arm used |
| Checkpoint public without an account, pinned by size and SHA-256 | The only licence file is Pointcept's MIT text with Pointcept's copyright line (GitHub classifies the repository as MIT); the TreeLite3D authors add no licence of their own, and nothing states terms for the weights |
| Grouping settings can be fixed in advance without tuning on the benchmark (shipped, paper, spacing rule) | The paper's settings were set for drone scans and a spacing rule did not rescue SegmentAnyTree; the intensity scale and channel order are undocumented |
| Would replace "not evaluated" in the manuscript with a post hoc row | It would change no table; the released checkpoint's labelled data are not stated and 3DEP exposure cannot be ruled out |

**Decision, 8 December 2026: no-go.** The repository owner decided not to
run TreeLite3D. The recommendation put to the owner was no-go, for three
reasons from the table: the cited F1 of 0.622 was tuned on the plots it was
scored on, and the released settings gave 0.139; the model's recall is
little above a uniform detector's and fell steeply when pulses were thinned
to a density still above the benchmark's; and a run needs two extensions
never built here, with no reference predictions to check a port against.

What follows from the decision:

- Nothing was run, so no result changes and nothing needs undoing.
- The manuscript keeps TreeLite3D among the models not evaluated
  (Section 2.3).
- The pinned asset record and the inventory script stay, so that a later
  run could start from the same files. The downloaded checkpoints stay
  unopened in the job directory.
- A run would need a new explicit decision, with its settings fixed in
  advance.

## What was not checked

- No upstream code was installed, built, imported or run, no image was
  pulled, and no model was run; the checkpoints' pickles were not read, so
  how the two files differ is unknown.
- The sample data, pretrained-only and species folders were not downloaded;
  the sample, also pickles, would show the authors' feature scaling.
- The journal version (its DOI reaches a publisher redirect) and arXiv
  versions 1 and 2 were not read.
- The third party's data and detections are not public; its figures were not
  recomputed. The pretraining tile list is not published.
- The import list comes from a static walk with Python's `ast` module.
- Pointcept's main branch of 29 August 2023, from which the image compiled
  its extensions, was not compared with the repository's `libs/`.

## Sources

Read on 7 December 2026: the [TreeLite3D repository at the pinned
commit](https://github.com/aldinorizaldy/TreeLite3D/tree/5f5f85cea6e29096bec1e752c8c612b16120d1e7);
the [checkpoint folder](https://drive.google.com/drive/folders/12IYq9gx-p1BQntIBxKyNLWlb47LIeM3A);
the paper, [arXiv v3 PDF](https://arxiv.org/pdf/2511.06331v3) (4,825,867
bytes, SHA-256 `0b1e7431…8ccbf5a2`); the
[image tag](https://hub.docker.com/v2/repositories/pointcept/pointcept/tags/v1.5.0-pytorch1.11.0-cuda11.3-cudnn8-devel)
and its manifest and configuration from `registry-1.docker.io`; Pointcept's
[v1.5.0 release](https://github.com/Pointcept/Pointcept/releases/tag/v1.5.0);
and the [third-party evaluation at commit `a45b3014`](https://github.com/jossuema/treelearn-density-transfer/tree/a45b3014af1d82a97333706377af886b1f25ea88).
