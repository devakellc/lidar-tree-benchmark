# Hainan Bawangling crown-mask reference: admission audit

Run on 7 December 2026 under the
[admission protocol](../docs/hainan-mask-audit-protocol.md), which was
committed at 17:34 UTC that day (commit `c7afaca`), before this study parsed
any header or body of the release's PLY files (PLY, the Polygon File Format,
is the point-cloud file format of the release). That committed version is
called the declaration below. When the study was set up, an
earlier read of region 6 had already reported its point count and its numbers
of positive reference and prediction identifiers; the protocol discloses this.
The audit is score-blind: no tree detector or segmenter was run and nothing
was scored, including the model predictions bundled with the release. After a
review, the protocol received [Amendment 1](../docs/hainan-mask-audit-protocol.md#amendment-1),
made after the audit and before any detector or segmenter ran on these plots;
the sections below say what it changed. Admission did not change.

**Reading.** All six plots of the release are admitted as a manually labelled
crown-mask reference; a crown mask is the set of points that belong to one
tree. Of their 1,025 reference trees, 762 pass the scoring rules; the other
263 touch the plot edge. As the benchmark's drivers stand, two methods could
run on these plots: SegmentAnyTree and ForestFormer3D, the latter with a
caveat, because its driver shifts each whole plot by its lowest point and
these plots hold 28 to 106 m of relief. Six could run only with a stated
deviation, because the release's heights are elevations: Li 2012, AMS3D,
`ptrees`, TreeisoNet and ForestMamba need heights above ground, and the
classical Treeiso arm needs ground points classified (its final merge also
compares segments' elevations across these slopes). That reading is
conditional on a terrain source: the files appear to hold few ground points,
so a terrain model derived from them may not be obtainable. Four are not
eligible: the canopy-height-model baseline (CHM-VWF), `multichm`, `lmfauto`
and SAM2Point. Six admitted plots exceed the four a comparison needs, but a
comparison needs its own amendment to the protocol, fixed before any method
runs, and a scorer that the repository does not yet have. How the manual
labelling started is not documented, and the release's code descends from
ForestFormer3D; a comparison has to address that.

## Scope

The benchmark's sites are conifer and mixed forest in California and
Washington, flown from aircraft at about 1 to 20 points per m². These plots
are tropical montane forest in Hainan, China, scanned from a drone at 19 to
170 points per m². They are examined as a crown-mask reference only and are
never pooled with the benchmark's sites. Three kinds of reference are kept
apart in every table below: the manual point labels of this release
(`gt_tree_id`), the model predictions bundled with it (`pred_tree_id`), and
the field-mapped stems of the benchmark's other studies, which play no part
here.

## Release

Wu, Zhou, Lv, Tao, Zhang and Liang, *Hainan Bawangling component of PanTree:
point-level individual-tree annotations for UAV laser scanning data*, Zenodo,
version v2, published 5 September 2026,
[doi:10.5281/zenodo.22315895](https://doi.org/10.5281/zenodo.22315895),
licence CC BY 4.0, read through the Zenodo API on 7 December 2026. The record
is a supplement to the [SylvaSeg3D code](https://github.com/giserhaili/SylvaSeg3D)
(Apache-2.0). Its first version (v1, record 20730220, 17 June 2026) holds six
other files and is inventoried below. The data are not redistributed here.

How the plots were flown and labelled, as the v2 record and the code
repository's data README (commit `9497a65`) state it, both read on
7 December 2026: six plots of 100 m × 100 m of drone laser scanning in tropical
montane forest at Hainan Bawangling; "Individual tree instances were manually
annotated at the point level using CloudCompare", with "two rounds of
cross-checking"; "Crowns intersecting plot boundaries were manually revised
based on crown completeness to minimise boundary-truncation effects." Neither
source states the flight dates, the scanner, the flying height, the coordinate
system, the height datum, the date of the labelling, how the labelling
started, or which model produced `pred_tree_id`. The citation file says that
the paper is not yet published, and a web search on 7 December 2026 found
none.

**Lineage.** The code repository's notice calls ForestFormer3D "the direct
upstream this work is based on". Both versions of the release name the
ForestFormer3D record (Zenodo 16742708, which holds FOR-instanceV2 and the
ForestFormer3D weights) as a dataset they are derived from. FOR-instanceV2 is
a public collection of point clouds labelled tree by tree, from drone, mobile
and terrestrial scanning in six countries, released with ForestFormer3D. The
model configuration holds a commented-out line that would load a pre-trained
model (`work_dirs/pre_trained/trained_fix.pth`). Nothing documents whether the
manual labelling started from a model's output.

The files were first fetched by a shell loop that checked each against the
record's MD5, so that their SHA-256 could be pinned in
[hainan-release-files.json](../docs/hainan-release-files.json) with its
access times. The committed downloader then verified all 12 files in place,
and its own fetch path was tested on two of them in a scratch folder. The
run's `inventory.csv` holds the check of every file.

| File | Version | Bytes | Points | MD5 (record) | SHA-256 |
| --- | --- | ---: | ---: | --- | --- |
| `region_1_GT_Pred_RGB.ply` | v2 | 28,000,023 | 799,994 | `25f916d3003a43d614a2b406a2d23ec3` | `9dc257b94b2c5f1140923c223baec4ced89401c07b2afcb34eafd615ead26219` |
| `region_2_GT_Pred_RGB.ply` | v2 | 37,163,584 | 1,061,810 | `c26bb39185bbb16f2ee0e7d95c17b209` | `50610d03b8b3a501b71229359d78fcc75258324262ba54a81a075ae22316e4d7` |
| `region_3_GT_Pred_RGB.ply` | v2 | 36,942,909 | 1,055,505 | `9af81b94d7f29585b4aa769362e7fe74` | `d2120e8a78626f37ff403e08975c5ac6be87d4e9d7a38f969a3df269ce0c9eb8` |
| `region_4_GT_Pred_RGB.ply` | v2 | 16,562,793 | 473,216 | `50f2ff98959fac6f08c0009458fbcd25` | `27a894df0924dc56267d0f36c751368bae14ebf081091f442fa58d6c0f3171ea` |
| `region_5_GT_Pred_RGB.ply` | v2 | 59,611,779 | 1,703,187 | `57ccede3339ba386adb5fb048ba820fa` | `a6fed8b04eb6130c2cf7a5ad0f0b36cf1f26ab4f1e796e526341f2f7d868eee3` |
| `region_6_GT_Pred_RGB.ply` | v2 | 6,569,488 | 187,693 | `823e2e1ab2afdfe9fae4f94cd26b0638` | `900fe9ba8004601ae10cdcdfa93f6479ee440faa061d081510582ec5cfc5d7ad` |
| `Hainan_plot_0320_003_train.ply` | v1 | 5,733,592 | 104,237 | `049aa6ae0db58234591d6dbf55be38f0` | `fda7c5f60282002ce839112d23e8bfe998d09fd86b2183048ee5d49e8e297abb` |
| `Hainan_plot_0320_004_test.ply` | v1 | 7,466,553 | 143,578 | `12c8c4629c71486af96000a89453c886` | `109c6345782add3b58f9f053e01b5e9b33d90438c190a0d0361a40d4341bdcbd` |
| `Hainan_plot_0321_001_val.ply` | v1 | 5,135,548 | 98,751 | `8f52379651a5d76845ee6f5ffb0011f0` | `750fcb2fe4f98aeb2207df4103121d8dc837bb8e19657107e3601b9ea9cb0d3e` |
| `Hainan_plot_0321_004_train.ply` | v1 | 3,415,544 | 65,674 | `0a195ea5bf07d1214ba59dca5aba462f` | `b9781999efb0fa541907758ae968bebe1fa9063ef3c830d85f3222ac9d083a86` |
| `Hainan_plot_0321_005_train.ply` | v1 | 4,509,624 | 86,714 | `1c20678eda4d62608b97a3c1f7c4ac20` | `4551592ad1884335e641547a396e4d49dd039db10309c0a130aed782e4e10414` |
| `Hainan_plot_0322_004_train.ply` | v1 | 16,244,309 | 312,381 | `389d272af51718e55003081bd1a749c9` | `27892e8575caed869d810f908a3d9b4724141c44f5f8e1bb6ee862664027902b` |

### Schema as read

- **Version v2.** Each file is binary little-endian PLY 1.0 with one element,
  `vertex`, and eight properties: `x`, `y` and `z` as double; `red`, `green`
  and `blue` as uchar (8 bits); `gt_tree_id` and `pred_tree_id` as int
  (32 bits). The headers carry no comment. There is no return number, number
  of returns, intensity or class field, as documented.
- **Version v1.** Each file is a binary little-endian PLY written by
  CloudCompare v2.14.alpha, with header comments dated 26 February 2026. It
  holds `x`, `y` and `z` as double; colour (uchar) in one file only; and
  `scalar_Intensity`, `scalar_Return_Number`, `scalar_Number_Of_Returns`,
  `scalar_Classification`, `scalar_Point_Source_ID`, `scalar_Gps_Time` and
  `scalar_Tree_ID`, all as float.

## Coordinates and heights

Measured on every point of each v2 file (`plots.csv` and `cells.csv`). The
relief is the range of the lowest points of the plot's 5 m cells.

| Plot | Easting (m) | Northing (m) | Sides (m) | Z (m) | Relief (m) | Z reads as | Points per m², rectangle | Convex hull | Documented |
| --- | --- | --- | --- | --- | ---: | --- | ---: | ---: | ---: |
| region_1 | 302,983.9–303,083.9 | 2,110,168.7–2,110,268.7 | 99.999 × 99.999 | 749.0–820.5 | 42.5 | elevation or another datum | 80.0 | 80.0 | 80.0 |
| region_2 | 301,884.7–301,984.7 | 2,114,982.6–2,115,082.6 | 99.999 × 99.999 | 385.1–441.6 | 29.6 | elevation or another datum | 106.2 | 106.2 | 106.2 |
| region_3 | 310,497.8–310,597.8 | 2,111,801.8–2,111,901.8 | 99.999 × 99.999 | 1,079.7–1,200.9 | 106.1 | elevation or another datum | 105.6 | 105.6 | 105.6 |
| region_4 | 310,004.1–310,104.1 | 2,112,090.3–2,112,190.3 | 99.999 × 99.999 | 1,016.0–1,126.8 | 89.2 | elevation or another datum | 47.3 | 47.3 | 47.3 |
| region_5 | 312,004.5–312,104.5 | 2,114,339.5–2,114,439.5 | 99.999 × 99.999 | 787.5–881.9 | 72.7 | elevation or another datum | 170.3 | 170.3 | 170.3 |
| region_6 | 301,346.5–301,446.4 | 2,111,960.5–2,112,060.5 | 99.993 × 99.998 | 380.0–425.4 | 27.8 | elevation or another datum | 18.8 | 20.9 | 18.8 |

- **Units.** Every plot spans 99.99 to 100.00 m on both sides, so the
  coordinates read as metres. The files carry no coordinate system. The
  numbers are consistent with zone 49 north of the Universal Transverse
  Mercator projection (UTM) near 19° N, 109° E, but that was not established;
  no system was assigned and nothing was transformed.
- **Height datum.** No 5 m cell has its lowest point within 0.5 m of zero, and
  every plot's lowest point lies between 380 and 1,080 m, so `z` reads as
  elevation or another datum on all six plots, not as height above ground.
  Within a plot the cell minima rise by 28 to 106 m.
- **Returns.** A laser pulse can return several echoes; first returns are the
  first echo of each pulse, and their density is the pulse density. No v2
  file has a return number or number of returns, so first-return density
  cannot be measured on these plots. All-return density ranges from 18.8 to
  170.3 points per m² over the bounding rectangle; region 6 covers 8,970 m² of
  its rectangle, which raises its density over the convex hull to 20.9.

## Reference audit

From `gt_tree_id`, `x`, `y` and `z` (`plots.csv` and `trees.csv`). Points per
tree count every point carrying the tree's identifier. "Edge" counts the
reference trees with a point 1 m or less from a side of the plot's rectangle;
"scored" those with at least 100 points that do not touch the edge.

| Plot | Points (documented) | Reference trees (documented) | Points per tree, min / median / max | Under 100 points | Edge | Scored | Share labelled −1 | Height of −1 points above their cell's lowest point, quartiles (m) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| region_1 | 799,994 (799,994) | 179 (179) | 504 / 3,325 / 14,050 | 0 | 49 | 130 | 0.088 | 10.1 / 16.2 / 21.5 |
| region_2 | 1,061,810 (1,061,810) | 221 (221) | 571 / 3,307 / 23,966 | 0 | 52 | 169 | 0.114 | 1.6 / 7.5 / 13.7 |
| region_3 | 1,055,505 (1,055,505) | 156 (156) | 514 / 5,208 / 25,307 | 0 | 47 | 109 | 0.106 | 15.9 / 20.2 / 22.9 |
| region_4 | 473,216 (473,216) | 126 (126) | 507 / 2,408 / 12,084 | 0 | 40 | 86 | 0.106 | 12.3 / 17.2 / 21.8 |
| region_5 | 1,703,187 (1,703,187) | 226 (226) | 540 / 5,256 / 39,459 | 0 | 53 | 173 | 0.123 | 11.7 / 17.5 / 21.5 |
| region_6 | 187,693 (187,693) | 117 (117) | 503 / 842 / 7,313 | 0 | 22 | 95 | 0.324 | 2.8 / 8.1 / 15.4 |
| All | 5,281,405 | 1,025 | 503 / – / 39,459 | 0 | 263 | 762 | 0.118 | – |

- **Identifiers.** In every plot each value of `gt_tree_id` and of
  `pred_tree_id` is −1 or a positive whole number, as documented. The point
  counts and the numbers of reference trees equal the data README's table in
  every plot.
- **What −1 means.** The documentation says that −1 "denotes points not
  assigned to an instance". It does not say whether that covers ground,
  vegetation left unlabelled, or points of trees rooted outside the plot, and
  it does not say that every tree in the plots was labelled. Most −1 points
  lie well above the lowest points around them (next section), so −1 covers
  vegetation not assigned to a reference tree. Under the protocol, −1 points
  are never counted as commission. That rests on the documentation's silence
  about completeness, not on a measurement; the reporting and the sensitivity
  of the [commission rule](#scoring-rules-for-a-comparison) are its safeguard.
- **Small trees.** The smallest reference tree has 503 points, so the
  100-point rule excludes none.
- **Bundled predictions.** `pred_tree_id` holds 179, 232, 175, 139, 252 and
  114 distinct positive values in regions 1 to 6. They are counted only to
  check the field and were not compared with the reference.

## Ground points

Added after the declaration (Amendment 1), as description (`ground.csv`). The
height proxy of the protocol, a point's height above the lowest point of its
own 5 m cell, is weak on this ground: the lowest points of side-by-side cells
differ by a median of 0.8 to 2.9 m, by 2.0 to 6.9 m at the 90th percentile and
by up to 18.4 m. The stricter proxy measures a point against the highest cell
minimum of its cell's 3 by 3 neighbourhood, which no longer credits the rise
of the slope inside the cell as height.

| Plot | Cells | Lowest point is a reference-tree point | Lowest point is labelled −1 | Rise between neighbouring cell minima, median / 90% / max (m) | −1 points over 2 m, own cell | −1 points over 2 m, stricter | −1 median height, stricter (m) | Reference points over 2 m, stricter |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| region_1 | 400 | 0.515 | 0.485 | 1.4 / 4.3 / 17.3 | 0.947 | 0.885 | 11.8 | 0.973 |
| region_2 | 400 | 0.505 | 0.495 | 0.8 / 2.0 / 7.2 | 0.707 | 0.581 | 5.0 | 0.935 |
| region_3 | 400 | 0.583 | 0.417 | 2.9 / 6.6 / 18.4 | 0.976 | 0.900 | 13.9 | 0.972 |
| region_4 | 400 | 0.585 | 0.415 | 2.9 / 6.9 / 15.6 | 0.966 | 0.864 | 11.1 | 0.955 |
| region_5 | 400 | 0.760 | 0.240 | 2.1 / 4.5 / 16.6 | 0.957 | 0.894 | 13.7 | 0.956 |
| region_6 | 358 | 0.399 | 0.601 | 0.9 / 3.8 / 12.6 | 0.776 | 0.680 | 5.1 | 0.898 |

- In 40 to 76% of the occupied cells the lowest point belongs to a reference
  tree, and only 0.6 to 15.8% of −1 points (0.1 to 1.2% of reference points)
  lie within 0.5 m of their cell's lowest point. The files appear to hold few
  ground points: either little ground was recorded under the canopy, or the
  ground was removed or labelled as part of trees. The files carry no class
  field, so this could not be settled.
- Under the stricter proxy, 58 to 90% of −1 points still lie more than 2 m up,
  so the reading that −1 covers mostly vegetation holds.
- **What follows.** A terrain model derived from the points, which Li 2012,
  AMS3D, `ptrees`, TreeisoNet, ForestMamba and Treeiso would need, may not be
  obtainable from these files. Their "only with a stated deviation" reading is
  therefore conditional on a terrain source, and a comparison's amendment has
  to show that one exists before it relies on them.

## Edge rule sensitivity

Added after the declaration (Amendment 1), as description
(`edge_sensitivity.csv`, `edge_strip.csv`, `tree_edge.csv`). The declared rule
is 1 m; admission does not change at any distance shown.

| Edge distance (m) | Edge trees | Scored trees | Fewest scored trees in a plot |
| ---: | ---: | ---: | ---: |
| 0.01 | 219 | 806 | 94 |
| 0.1 | 245 | 780 | 88 |
| 0.5 | 253 | 772 | 87 |
| 1 | 263 | 762 | 86 |
| 2 | 298 | 727 | 82 |
| 3 | 334 | 691 | 77 |

| Plot | Edge trees (1 m) | Of them at the crop line | Points within 1 m of a side | Share −1 within 1 m of a side | Share −1 inside | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| region_1 | 49 | 42 | 0.040 | 0.156 | 0.085 | 1.8 |
| region_2 | 52 | 48 | 0.040 | 0.239 | 0.109 | 2.2 |
| region_3 | 47 | 39 | 0.038 | 0.206 | 0.102 | 2.0 |
| region_4 | 40 | 32 | 0.039 | 0.224 | 0.101 | 2.2 |
| region_5 | 53 | 44 | 0.041 | 0.185 | 0.121 | 1.5 |
| region_6 | 22 | 14 | 0.031 | 0.529 | 0.317 | 1.7 |

- Every plot's cloud ends at its 100 m square, and region 6 also has an
  unscanned corner of about 1,030 m² inside it (the part of its rectangle
  outside the convex hull of its points; 42 of its 400 cells hold no point).
  219 of the 263 edge trees reach the crop line (a point within 0.01 m of a
  side), so their crowns lost whatever lay beyond it.
- The 1 m edge strip holds 1.5 to 2.2 times the interior share of −1 points in
  every plot.
- The release says that crowns at the boundary were "manually revised based on
  crown completeness". Two readings fit. In one, crowns mostly outside the
  square were set to −1 and crowns mostly inside were kept, cut at the crop
  line; that would explain both the excess of −1 points in the strip and the
  219 kept trees that reach the line. In the other, boundary crowns were
  completed by hand inside the square; but no hand revision can restore points
  the crop removed. Either way the trees that reach the line are truncated,
  which is what the edge rule guards against. Which reading is right is not
  documented.

## Version 1 files

The six v1 files hold other, smaller plots in the same coordinate frame, not
the v2 plots (`v1.csv`). Their rectangles measure 45 to 69 m a side and none
overlaps a v2 plot: the nearest, `Hainan_plot_0321_001_val.ply`, lies 8.6 m
from region 6, and the others lie 115 to 477 m from the nearest v2 plot. Every
point of every v1 file has 1 ≤ return number ≤ number of returns, so the v1
plots have verified returns, but no released file carries returns for the six
admitted plots. The train, val and test splits in the v1 file names (four
train, one val, one test) therefore say nothing about the v2 plots. Which v2
plots were used to train the model that produced `pred_tree_id` is not
documented. The v1 `Tree_ID` field was not decoded.

## Training exposure

PanTree, the collection the SylvaSeg3D model was trained on, consists of a
Hainan Bawangling component and, according to the v1 record, FOR-instanceV2.
The v2 record calls its six plots that component; the v1 record said the same
of its own six plots. SylvaSeg3D is not a method of the benchmark. Each answer
below is one of the protocol's three: listed, not listed, or could not be
established (`exposure.csv`).

| Checkpoint | Hainan | PanTree's public part (FOR-instanceV2) | What the training source says | Source, access date |
| --- | --- | --- | --- | --- |
| ForestFormer3D `epoch_3000_fix.pth`, published 5 August 2025 | Not listed | Listed: it is the training set | FOR-instanceV2 regions in Czech Republic, Norway, Australia, New Zealand, Austria and French Guiana; committed split lists at `6a75c37` name 47 training, 16 validation and 28 test scenes, none from Hainan or China | [Supplement, Table 1](https://openaccess.thecvf.com/content/ICCV2025/supplemental/Xiang_ForestFormer3D_A_Unified_ICCV_2025_supplemental.pdf), archived 25 September 2026; [split lists](https://github.com/SmartForest-no/ForestFormer3D/tree/6a75c3735e4a4108d02ee944a8b93177f2360a4f/data/ForAINetV2/meta_data), 7 December 2026 (unchanged since 25 September); [weight record](https://zenodo.org/records/16742708), 7 December 2026 |
| SegmentAnyTree `PointGroup-PAPER.pt`, commit `a3561ed` | Not listed | Listed, for part of it only: FOR-instance and the Norwegian mobile scans | FOR-instance drone scanning (Norway, Czech Republic, Austria, Australia, New Zealand) and Norwegian mobile scanning, with sparsified copies; which training scenario the released file is, is not stated | [Paper](https://arxiv.org/abs/2401.15739), archived 25 September 2026 |
| TreeisoNet `als_treeloc.pth`, `als_treeoff.pth` | Not listed, on a description tied to these files by their names only | Not listed, with the same caveat | Drone scanning of reclaimed wellsites near Grande Prairie, Alberta | [Movchan et al. 2025](https://doi.org/10.3390/rs17203440), as read for the [detector table](detector-table.md) on 5 October 2026; [TreeAIBox README](https://github.com/NRCan/TreeAIBox/blob/5380ddec2799f55adb43b63407dd12ccf7abefae/README.md), 7 December 2026 |
| ForestMamba `v6_epoch_1500_fix.pth`, publication date not established | Not listed | Listed: it is the training set | FOR-instanceV2 from the ForestFormer3D record; committed split lists at `f0c5239` name 97 training, 23 validation and 33 test scenes, none from Hainan or China | [README and split lists](https://github.com/thanhhff/ForestMamba/tree/f0c5239d0d83e95f56508cdc20287f025a0b98db), 7 December 2026 |
| SAM2Point `sam2_hiera_large.pt` | Not listed | Not listed | SAM 2 was trained on the SA-1B and SA-V images and video, not on point clouds | [Detector table](detector-table.md), 5 October 2026 |
| DeepForest `weecology/deepforest-tree`, revision `cc21436` | Not listed | Not listed | Crowns derived from LiDAR at NEON sites, then hand annotations of NEON imagery | [Model card](https://huggingface.co/weecology/deepforest-tree/blob/cc21436bc5d572dde8ff5f93c1e71a32f563cace/README.md), 7 December 2026; [detector table](detector-table.md), 5 October 2026 |
| Detectree2 `250312_flexi.pth` | Not listed | Not listed | RGB imagery of Harapan, Danum, Paracou, Cambridge and Sepilok | [Model record](https://zenodo.org/records/15863800), 7 December 2026 |

Every checkpoint has a training list or description, and none names Hainan,
so no answer for Hainan is "could not be established". "Not listed" is not
proof of absence: names cannot exclude renamed or cropped inputs, and dates
before 17 June 2026, when Hainan data first became public, cannot exclude
earlier private access. ForestMamba's checkpoint is distributed through a
Google Drive folder whose date was not established.

**What the lineage means for a comparison.** ForestFormer3D and ForestMamba
were trained on FOR-instanceV2, and SegmentAnyTree on part of it, so they
share training data with SylvaSeg3D. How the labelling started is not
documented. If it started from a model's output, the reference would lean
toward ForestFormer3D and toward ForestMamba, which is built on it. The bundled
predictions, if ever used as a comparator, come from a model of the same
family trained on data of this kind. The comparison's amendment has to address
this; asking the authors how the labelling started is the repository owner's
step.

## Eligibility by method

The protocol's six rules as amended, applied to the six admitted plots
(`eligibility.csv`): first returns; heights above ground or a ground class;
intensity; point masks; density (recorded only); and training exposure. No
driver reads intensity, and no training exposure is "listed" for Hainan, so
those two rules pass for every method. ForestMamba's reading changed with the
amendment, from yes to only with a stated deviation; `lmfauto`, SAM2Point and
Treeiso were added.

| Method | Needs first returns | Needs heights above ground or a ground class | Gives point masks | Eligibility | Reason or caveat |
| --- | --- | --- | --- | --- | --- |
| CHM-VWF | Yes; no file of these plots has returns | Heights (2 m minimum on the normalised clip) | No, tree tops | No | Its surface is a triangulation of first returns and its resolution and smoothing follow first-return density; it gives tree tops |
| `multichm` | Yes; no file of these plots has returns | Heights (normalised clip) | No, tree tops | No | Its resolution follows first-return density; it gives tree tops |
| `lmfauto` | No | Heights (normalised clip) | No, tree tops | No | It gives tree tops, not masks |
| SAM2Point | Yes, through its prompts | Heights (normalised clip) | Yes | No | It is prompted with up to 40 CHM-VWF tree tops, and the baseline is not eligible |
| Li 2012 | No | Heights (2 m minimum on the normalised clip) | Yes | Only with a stated deviation, conditional on a terrain source | A terrain model derived from the points |
| AMS3D | No | Heights (input taken as normalised; segments above 2 m) | Yes | Only with a stated deviation, conditional on a terrain source | As Li 2012 |
| `ptrees` | No | Heights (2 m minimum on the normalised clip) | Yes | Only with a stated deviation, conditional on a terrain source | As Li 2012 |
| TreeisoNet | No | Heights (normalised clip; masks cut at 2 m) | Yes | Only with a stated deviation, conditional on a terrain source | As Li 2012 |
| ForestMamba | No | Heights: it reads `z` as height; its canopy-peak queries keep peaks of at least 1.5 m and search a window that grows with height, and its decoder orders queries vertically | Yes | Only with a stated deviation, conditional on a terrain source | Without a ground class its heights count from the plot's lowest point, which on 28 to 106 m of relief mixes terrain and canopy |
| Treeiso (classical) | No | Ground class: its runner removes ground by class 2, which these files lack | Yes | Only with a stated deviation, conditional on a ground source | Ground classified from the points; without it the runner keeps every point, unlike on NEON. Caveat: its final merge compares neighbouring segments' lowest elevations in absolute `z`, so on 28 to 106 m of relief the terrain's rise enters that comparison; not tested |
| SegmentAnyTree | No | No: `x`, `y` and `z` only | Yes | Yes | – |
| ForestFormer3D | No | No: `x`, `y` and `z` only | Yes | Yes, with a caveat | Its driver runs each plot as one scene shifted by its lowest `z`; how that behaves on 28 to 106 m of relief was not tested |

The two image detectors, DeepForest and Detectree2, are out of scope: they need
an image mosaic of the plot, which the release does not hold.

**Density.** The plots hold 18.8 to 170.3 points per m², counting all points.
The benchmark ran its classical methods on NEON flights of 0.6 to 9.8 first
returns per m² in the plot cores; those figures count first returns only, so
the two ranges are not in the same unit. The learned point models were
trained on dense scanning, at hundreds to thousands of points per m²
according to the [detector table](detector-table.md). The FOR-instance plots
at the core of FOR-instanceV2 hold 498 to 9,529 points per m², and the
ForAINet paper, by ForestFormer3D's first author, reports that its
segmentation "noticeably deteriorate[s] ... if the point density falls below
≈100 pts/m²" (Xiang et al. 2024, Remote Sensing of Environment,
[doi:10.1016/j.rse.2024.114078](https://doi.org/10.1016/j.rse.2024.114078);
read as [arXiv 2312.15084v2](https://arxiv.org/abs/2312.15084) on
7 December 2026, Table 2 and the conclusions). The density of
FOR-instanceV2's other parts is not stated. The SegmentAnyTree paper reports
that its best model "was stable for all metrics in point clouds with point
densities > 50 points m-2" and dropped at 10 (Wielgosz et al. 2024,
[arXiv 2401.15739](https://arxiv.org/abs/2401.15739), Section 4.2, archived
25 September 2026). All six plots lie below the lowest FOR-instance plot;
three (region 1 at 80.0, region 4 at 47.3 and region 6 at 18.8 points per m²)
lie below about 100 points per m², and regions 4 and 6 below 50. TreeisoNet's
models are described on drone scans of about 1,160 points per m². Under the
protocol these ranges are recorded and exclude no method.

## Admission

| Plot | File verifies | Identifiers read as documented | Scored reference trees (at least 30) | Admitted |
| --- | --- | --- | ---: | --- |
| region_1 | Yes | Yes | 130 | Yes |
| region_2 | Yes | Yes | 169 | Yes |
| region_3 | Yes | Yes | 109 | Yes |
| region_4 | Yes | Yes | 86 | Yes |
| region_5 | Yes | Yes | 173 | Yes |
| region_6 | Yes | Yes | 95 | Yes |

Six plots are admitted, with 762 scored reference trees between them. The
threshold of 30 trees was set knowing the documented counts of 117 to 226
trees per plot, so it could have excluded a plot only if most of its trees
had touched the edge; it did not bind. A mask comparison needs at least four
admitted plots, which holds, and its own amendment to the protocol, fixed
before any method runs; item 7 of
[Amendment 1](../docs/hainan-mask-audit-protocol.md#amendment-1) lists what
that amendment must declare at least.

## Scoring rules for a comparison

The rule for commission is stated in full in item 5 of
[Amendment 1](../docs/hainan-mask-audit-protocol.md#amendment-1). It is for a
later comparison and has been applied to nothing.

The repository cannot apply it as it stands. `score_instance_cell()` counts
every predicted and every reference instance, and `panoptic_quality()` takes
the matches and those counts as given; neither has a notion of ignored
reference trees or of predictions left out. Coverage is computed by
`coverage_table()` over every reference tree, so it too must be limited to the
scored trees. A comparison therefore needs a scorer that filters the matches,
the counts and the coverage by these rules before the repository's measures are
applied, written and tested before any method runs.

## Detector inputs

The derived copies were written once and sealed, so that any later run reads
fixed inputs (`<job>/hainan/detector_inputs`: 12 files of 54,940,166 bytes
listed in the manifest, which itself has 1,161 bytes). LAZ is the compressed
form of LAS, the standard exchange format for laser-scanning point clouds.
Each plot has `cloud.laz` and `input.json`. The root's manifest,
`freeze_manifest.csv`, lists the SHA-256 of all 12 files; its own SHA-256 is
`0b42afcf1ec3ed0d58a084c1ac37983c8be1ddd808aee751574fa60179728845`. The root
was written by commit `f6ca636`. It was checked again against its manifest
and with the stricter read-back check of commit `a74135b`, whose code already
applied the amendment's rules (the amendment's text followed a minute later,
in commit `064fdb8`), and it still passes. It was not rebuilt.

- The stage decoded `x`, `y`, `z` and colour from each verified v2 file. The
  identifier fields were loaded as bytes with the rest of each row and never
  decoded. Every copy was read back: it has no identifier field, `src_index`
  runs from 1 to n in source order, and colour is reproduced.
- The files are LAS point format 3. Return number, number of returns, class,
  intensity and GPS time are 0, which means unknown. Colour is 257 times the
  8-bit source value.
- **Coordinate change.** Coordinates moved by at most 0.000048 m. The cause is
  the LAS offsets: they were set to the whole metre below each minimum, while
  the source coordinates lie on a 1 mm or 0.1 mm grid counted from their own
  minimum, which is not a whole metre (region 4's easting starts at
  310,004.093648 m, about half a step off the 0.1 mm grid from 310,004 m).
  Offsets at the source minima would have kept the change near 5 × 10⁻¹⁰ m.
  The sealed root stays as it is; from commit `a74135b` the code puts the
  offsets at the source minima for any future freeze.
- lidR shortened the description of `src_index` in the LAZ header to its
  limit of 32 characters ("1-based row of the point in the"); `input.json`
  states its full meaning. Future freezes use a shorter description.
- **An rlas defect.** rlas 1.9.2 (with lidR 4.3.2 and R 4.3.3) writes R's
  compact sequences wrongly when they become LAS extra attributes, integer and
  double alike, whether through `add_lasattribute`, `add_lasattribute_manual`
  or a column assigned with `[[<-`. A plain vector, or one made with `+ 0L`, is
  written correctly. The writer warns "subscript out of bounds" once for every
  point after the first. This stage materialises its index, writes through
  `hainan_write_las`, which stops on that warning, and checks every read-back;
  a unit test round-trips a compact sequence. No other script in the
  repository writes a compact sequence.
- From commit `a74135b`, each future input record also holds the code
  identity (git commit and the SHA-256 of the scripts) and the R, lidR, rlas
  and data.table versions; `audit.json` holds them for the audit. The sealed
  root's records predate this.

## What was not checked

- No detector or segmenter ran, and nothing was scored, the bundled
  predictions included.
- The completeness and accuracy of the labels were not checked against any
  independent reference, and how the labelling started is not known.
- Whether a ground filter can find ground in these files, and so whether a
  terrain source exists.
- The coordinate system, which the files do not carry.
- The first-return share of the v1 plots, which was not tabulated; the v1
  `Tree_ID` field was not decoded.
- The landscape-scale results record (Zenodo 22317088) was read for its
  metadata only and not downloaded.
- The training description of TreeisoNet's models (Movchan et al. 2025) and
  the SegmentAnyTree and ForestFormer3D papers were not fetched again; they are
  cited as read on the dates given.
- The run time and memory of each method on plots of up to 1.7 million
  points.

## Deviations

None from the protocol's rules. Two details went beyond its wording: the GPS
time field of the detector inputs is 0 as well, and the eligibility code
requires a source with verified returns for every admitted plot, where the
protocol says "for the plot"; since no plot has one, the outcome is the same.
Everything that changed after the audit ran is in Amendment 1, and the
sections above mark what was added after the declaration.

## Comparison of methods

A comparison of methods on these plots is declared in
[Amendment 2](../docs/hainan-mask-audit-protocol.md#amendment-2-the-comparison-of-methods)
of the protocol, whose open points were decided the same day. On
8 December 2026 it has not run: no method, no ground filter and no scoring,
the bundled predictions included. Its status, decisions, shared scorer,
staged inputs and measured costs are on the
[comparison page](hainan-mask-comparison-results.md). This page is unchanged
otherwise.

## Reproduction

```sh
export CLAUDE_JOB_DIR=<job>
Rscript scripts/download_external_hainan.R
Rscript scripts/audit_hainan_reference.R STAGE=audit
Rscript scripts/audit_hainan_reference.R STAGE=inputs
```

[download_external_hainan.R](../scripts/download_external_hainan.R) fetches
both versions into `<job>/external/hainan/raw/<version>/` and writes
`download_manifest.csv` once every file verifies.
[audit_hainan_reference.R](../scripts/audit_hainan_reference.R) writes the
audit to `<job>/hainan/audit` (`inventory.csv`, `schema.csv`, `plots.csv`,
`trees.csv`, `cells.csv`, `v1.csv`, `exposure.csv`, `eligibility.csv`,
`ground.csv`, `edge_sensitivity.csv`, `edge_strip.csv`, `tree_edge.csv` and
`audit.json`) and the sealed detector inputs to
`<job>/hainan/detector_inputs`; it refuses to rewrite an existing input root.
The helpers are in [hainan_lib.R](../scripts/hainan_lib.R) and reuse the
NEWFOR file check, convex-hull area and root seal from
[newfor_lib.R](../scripts/newfor_lib.R).

**Which run is which.** The audit stage ran four times, each from the stored
files, and the input stage once:

| Run | Commit | Started (UTC) | Protocol pinned in `audit.json` | What changed in the tables |
| --- | --- | --- | --- | --- |
| Audit and inputs | `f6ca636` | 17:43 and 17:44 | The declaration | First run (6 s and 8 s on one thread) |
| Audit | `e0c6734` | 17:54 | The declaration | Nothing: a change to the run record only |
| Audit | `a74135b` | 18:20 | The declaration (the amendment's text was committed at 18:21, in `064fdb8`) | `eligibility.csv` and `exposure.csv` changed and the four tables of Amendment 1 were added; the amendment's rules were already in the committed code |
| Audit | `e208483` | 18:39 | The protocol with Amendment 1, SHA-256 `e137d073ab5a0c0acbe5743b6f1c45639c9b93fefb8617975ab70788c90ebba3` | Only `eligibility.csv`: its wording (a separate condition column, the ground source for Treeiso, the slope caveat, the training densities) |

In every run `inventory.csv`, `schema.csv`, `plots.csv`, `trees.csv`,
`cells.csv` and `v1.csv` came out byte-identical, and admission did not
change. `audit.json` records the last run.

**Rebuilding the sealed root.** Commit `f6ca636` rebuilds the root as sealed:
run on 7 December 2026 into a fresh folder, its input stage gave a manifest
with the same SHA-256. The LAZ headers carry their creation date (day 341 of
2026), so a rebuild on another day differs in those bytes. The current
default differs from the sealed root in three ways: offsets at the source
minima, a shorter description of `src_index`, and the code identity in
`input.json`; its root holds the same points and fields but other bytes.

The unit tests in `tests/testthat/test-hainan-lib.R` use synthetic data only.
