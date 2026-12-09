# TEMPL airborne crown-label audit: protocol

Fixed on 7 December 2026, after the release's catalogue, file listing and data
paper were read and before any file of the release was downloaded. No per-tree
file had been matched to the airborne cloud and no count had been taken against
a rule. The report that follows it, `results/templ-crown-audit-results.md`,
links back here; this file is not edited once the audit has run. Any departure
is listed in the report with its reason.

## Question

TEMPL is a published set of LiDAR point clouds from nine forest inventory plots
in Martell Forest, Indiana. For each inventoried tree it releases the points of
that tree in the airborne cloud: a crown label. This study asks whether those
labels can serve as a reference for crown masks, the sets of points a
segmentation method assigns to each tree.

This first stage is an audit only. It inventories the release, maps every
labelled point back to the airborne cloud, counts per plot what the labels
cover, and declares the geometry a later comparison would score on. It runs no
tree detector and no segmenter and scores nothing. A comparison of methods on
these labels would need its own amendment to this protocol, fixed before any
method is run.

## Scope

The benchmark's sites are conifer and mixed forests in California and
Washington. TEMPL is one hardwood forest in Indiana. It is examined here as a
crown-mask reference only. Nothing from it is ever pooled with the benchmark's
sites.

## Release

Facts read before this protocol was fixed. Every source was accessed on
7 December 2026; local copies and their SHA-256 are kept under the job
directory (`sources/`, listed in `sources/SHA256SUMS`).

- **Dataset.** Park, Horve, Wingren, Saunders, Zhao, Shin, Flatt, Habib and
  Fei, *TEMPL: Temperate Forest Multiplatform LiDAR*, Purdue University
  Research Repository, [doi:10.4231/5DGX-DP81](https://doi.org/10.4231/5DGX-DP81).
  The landing page gives a published date of 24 July 2026 and states that the
  dataset "is freely accessible" from the Data-to-Science (D2S) catalogue. The
  DOI's DataCite record
  ([api.datacite.org](https://api.datacite.org/dois/10.4231/5dgx-dp81)) gives
  no version.
- **Licence.** The D2S catalogue's collection record
  ([stac.d2s.org](https://stac.d2s.org/api/v1/collections/templ)) states
  CC-BY-4.0. The DataCite record's rights field holds a placeholder: "User must
  agree with this license. The content will be updated later", naming no
  licence. The files are served over HTTPS without a login, a request form or
  a click-through agreement. No agreement is accepted on anyone's behalf; the
  study relies on the CC BY 4.0 licence the distributor states, cites the
  dataset and redistributes none of it.
- **Data paper.** Park et al., *TEMPL: a Multi-Platform LiDAR Dataset of a
  Temperate Forest in the Eastern United States*, Earth System Science Data
  Discussions, preprint under review,
  [doi:10.5194/essd-2026-632](https://doi.org/10.5194/essd-2026-632),
  discussion started 22 September 2026.
- **Distribution.** The collection lists 51 items: per plot an airborne
  cloud with its per-tree files, a drone cloud with its per-tree files, one or
  two backpack clouds with their per-tree files, a set of tree models and a
  field table. It also offers the whole release as one archive,
  `CFI_Plots.zip`. The collection record gives the archive 15,634,053,988
  bytes; the server answered 15,636,681,359 bytes, last modified 30 September
  2026. The archive's central directory, read by range requests without
  fetching any member's data, holds 1,251 entries. Every file the collection
  lists has the same name and size in the archive. The archive adds one file,
  `plot_tree.txt`, a directory listing. Neither the collection nor the archive
  holds a README, a data dictionary or a table of plot centres.

### Dates

| Data | Date | Source |
| --- | --- | --- |
| Backpack LiDAR, both systems | 16 January 2025, leaf-off, snow-free | paper, Table 1 and Section 3.1.3; catalogue items |
| Drone LiDAR | 27 February 2025, leaf-off, snow-free | paper, Table 1 and Section 3.1.2; catalogue items |
| Field inventory | summer 2025 (catalogue: 1 June to 30 September 2025) | paper, Section 3.3; catalogue items |
| Airborne LiDAR | 27 March 2026, leaf-off, snow-free | paper, Table 1 and Section 3.1.1; catalogue items |
| Release | 24 July 2026 | landing page; DataCite record |

The airborne flight came six to ten months after the field inventory.

### Airborne cloud

From the paper (Sections 2.2.1 and 3.1): a RIEGL VUX-160 scanner on a crewed
aircraft at 300 m above ground, four north-south lines with 50% overlap. Every
plot cloud was clipped to a 25 m radius around the plot centre, in
NAD83(2011) / UTM zone 16N (EPSG:6345) with ellipsoidal heights. Table 1 gives
2,951,717 airborne points over 17,671.5 m² (nine discs of 25 m radius), 167
points per m² on average; the catalogue's nine point counts sum to the same
total. The catalogue's schema lists return number, number of returns,
intensity, classification and GPS time.

### Labels

From the paper (Section 3.2.2): the airborne labels were transferred from the
backpack (BP-HDL32) tree segments, which were segmented automatically and
corrected by hand. Each airborne point took the tree of its nearest backpack
tree point in 3-D, and kept it only if the horizontal distance to that point
was within 0.2 m in the lower 70% of the tree's height range and within 1.5 m
above. Unmatched points were left out, and the airborne trees were then
inspected and corrected by hand. Table 2 gives 229 airborne trees: two of the
231 inventoried trees were felled between the backpack and drone surveys and
the airborne flight.

### Field inventory

From the paper (Sections 2.1 and 3.3): circular plots of 804.25 m² with a
16 m radius, part of the forest's continuous inventory. Every tree with a
diameter at breast height (DBH) above 12.7 cm was recorded: DBH by tape at
1.37 m, species, and position by distance and azimuth from the plot centre.
Dead standing trees are recorded as a separate class (snags; 9 of 231 trees in
Table 3). The plot centres were marked with targets and measured on leaf-off
drone orthophotos, which are not released. The catalogue gives the field
table's columns as `plot_id`, `tree_tag`, `field_dbh_cm`,
`species_common_name_code`, `X`, `Y`; no height. Tree heights in the release
come only from quantitative structure models fitted to the backpack tree
clouds (Section 3.4).

## What was looked at before this protocol was fixed

Only catalogue records, file lists and the paper:

- the landing page, the DataCite record, the D2S catalogue's root,
  collection and item records (point counts, densities over each item's
  bounding box, schema, CRS, bounding boxes, dates, file sizes);
- the archive's central directory and its `plot_tree.txt`;
- the data paper;
- for the training-exposure section, the model sources named there.

No file of the release other than `plot_tree.txt` was fetched. Known from the
lists at the time of writing:

- the nine plots are 4D06, 4D07, 4D08, 4D09, 4D11, 4D12, 4D13, 4D14 and 4D15;
- the field tables have 231 rows by the catalogue's row counts;
- there are 229 airborne per-tree files and 231 drone per-tree files; the
  drone files `4D11_14.xyz` and `4D12_18.xyz` have no airborne counterpart,
  which identifies the two felled trees by name;
- the airborne cloud of plot 4D14 is named `4D_14.las`; it was re-dated in the
  archive on 25 September 2026, the other eight on 22 July 2026;
- each airborne item's bounding box is about 50 m by 50 m.

## Download

Only what the audit needs, file by file from the catalogue's paths, never the
archive: per plot the airborne cloud, its per-tree files and the field table,
247 files and 196,327,114 bytes by the catalogue's sizes. The drone and
backpack clouds, their per-tree files and the tree models are not fetched.

Each file is checked against the catalogue's size and against the CRC-32 that
the archive's central directory records for the same member, which shows that
the file served on its own is the archive's. Its SHA-256 is then computed and
recorded with the access date in `docs/templ-release-files.json`. A later
download is
checked against that list. A file that fails a check is not kept under its own
name. Requests carry a generic client name and nothing about the user or the
machine. The raw files stay under the job directory and are not
redistributed.

## Inventory

- **Identifiers.** A field row is `plot_id` and `tree_tag`. A per-tree file is
  named `<plot>_<tree>.xyz` for the airborne, drone and both backpack clouds,
  and `<plot>_<tree>.mat` for the tree models. A tree joins across platforms
  when the plot matches and the tree number, read as an integer, equals
  `tree_tag`. Platform membership is read from the archive's file list. Rows
  and files that do not join are listed.
- **Felled trees.** An inventoried tree without an airborne file. The paper
  says there are two.
- **Provenance of each attribute.** Field-measured: DBH, species (snag as a
  class), position. Derived from LiDAR: everything in the tree models (DBH,
  height, volume, stem length, surface area) and the per-tree point sets. The
  plot centres are measured on drone orthophotos. The audit lists each
  attribute with its source.

## Scoring geometry, declared now

- **Plot centre.** The release has no table of centres. The paper clips every
  cloud to a 25 m radius around the centre, so the centre is taken as the
  midpoint of the airborne cloud's X range and Y range. Two checks: no
  airborne point lies farther than 25.05 m from that centre, horizontally; and
  the midpoint of the drone item's catalogue bounding box lies within 0.10 m
  of it. A plot that fails either check has no defined core and is not
  admitted.
- **Radii.** The inventory core is the 16 m radius the paper gives for the
  plots (804.25 m²); the context is the 25 m radius of the clip. Both are
  confirmed by the documentation; neither differs from the values this study
  was set up with. Distances are horizontal; a boundary distance counts as
  inside.
- **Reference trees.** A tree belongs to a plot's reference when it has an
  airborne label and its field-measured stem position lies in the core.
  Snags are included and counted separately. The felled trees have no
  airborne label and are not in the reference.
- **Crowns across the core's edge.** A reference crown may extend beyond the
  core and keeps all its labelled points. A predicted crown would be scored
  against the labelled points of rooted reference trees only. Unlabelled
  points never count as commission, because the labels cover the inventoried
  trees and not every tree in the cloud. Points labelled with a tree that is
  not in the reference count as neither reference nor commission.
- **Ambiguous points.** A cloud point claimed by two or more trees, and a tree
  point that matches no cloud point, are ambiguous. They are excluded from any
  later scoring and counted per plot.
- **Unlabelled canopy share.** In each core, the share of points at 2 m or
  more above ground that carry no label. It bounds what a mask comparison on
  that plot can claim: a method's crowns over those points cannot be judged.

## Source-point map

Per plot, every point of every airborne per-tree file is mapped to rows of
the airborne cloud.

1. **Cloud rows.** Every point record of the cloud is a row. Rows with the same
   stored X, Y and Z integers form one coordinate group; tree points are
   mapped to groups, and every row of a group takes the group's labels. Rows
   in groups of two or more are counted.
2. **Reading a per-tree file.** Lines whose first three fields do not parse as
   numbers are skipped and counted. The first three fields are X, Y and Z;
   further columns are recorded and not used. A file's precision, d, is the
   largest number of decimals among its coordinate fields.
3. **Exact match.** A tree point matches a group exactly when the group's
   coordinates, rounded to d decimals, equal the tree point's in all three
   axes, and exactly one group has those rounded coordinates. When d is at
   least the cloud's own precision this is equality of the stored values.
4. **Nearest neighbour.** A tree point without an exact match is matched to the
   group nearest to it in 3-D when that group lies within 1 mm. A tie at the
   least distance, or no group within 1 mm, leaves the point unmatched. These
   matches are reported separately from the exact ones.
5. **Claims.** A group is claimed by every tree with at least one point mapped
   to it.

Counts per plot:

| Count | Definition |
| --- | --- |
| Context points | cloud rows within 25 m of the centre |
| One tree | rows claimed by exactly one tree |
| Several trees | rows claimed by two or more trees (ambiguous) |
| Unmatched tree points | per-tree points matched to no row (ambiguous) |
| Exact, nearest | tree points matched by each step |
| Unlabelled, below 2 m | rows claimed by no tree, height below 2 m |
| Unlabelled, 2 m and above | rows claimed by no tree, height 2 m or more |

The ambiguous share of a plot is (rows claimed by several trees + unmatched
tree points) divided by (rows claimed by at least one tree + unmatched tree
points).

**Heights above ground** serve the height bands only; the map uses the stored
coordinates. They come from a triangulation of the cloud's own ground points
(class 2) with lidR's `normalize_height(las, tin())` on one thread. A cloud
without class 2 points is first classified with lidR's cloth simulation filter
at its default settings, and the report says so. Rows of classes 7 and 18
(noise) and rows flagged withheld are left out of the height bands, the
densities and the canopy share, and counted on their own.

**Descriptive checks, without a rule.** Per reference tree: the horizontal
distance from its field position to the median position of its labelled rows
between 1 m and 2 m above ground, the stem slice the paper uses to check
alignment (not computed below three such rows). Per plot: the share of the
reference trees' labelled rows that lie outside the core.

## Inputs by method

Read from the airborne cloud and reported per plot: point density in the core
for all returns and for first returns (return number 1), per m² of the core's
804.25 m²; whether return numbers, intensity and classification are present
and what class codes occur; the CRS recorded in the file and the vertical
datum; whether the heights are above ground; and whether the release holds a
full cloud beyond the labelled trees.

For each method the benchmark runs, the audit states whether its required
inputs are present. None of them is run.

| Method | Required inputs, as the benchmark runs it |
| --- | --- |
| Canopy-height-model baseline (CHM-VWF, lasR) | full cloud, heights above ground, first returns for the density that sets resolution and window |
| `multichm` (lidRplugins) | full cloud, heights above ground |
| Li 2012 (lidR) | full cloud, heights above ground |
| SegmentAnyTree | full cloud, coordinates only |
| ForestFormer3D | full cloud, coordinates only |
| TreeisoNet (TreeAIBox ALS models) | full cloud, heights above ground |
| ForestMamba | full cloud, coordinates only |

Heights above ground need a ground class or a terrain model; the release has
no terrain raster, so the class codes decide this column.

## Training exposure

For each learned checkpoint in [model-provenance.json](model-provenance.json),
and for ForestMamba's checkpoint, which the benchmark also runs, its paper,
model card, release record and published training lists are read. Two scopes
are answered separately: TEMPL's airborne cloud and labels, and other TEMPL or
Martell Forest data. Each answer is one of:

- **Excluded by date**: the checkpoint was published before the data were
  acquired, so they cannot be in its training set;
- **Not listed**: the published training data are named, and neither TEMPL
  nor Martell Forest is among them; this does not prove that the checkpoint
  never saw them;
- **Could not be established**: no training list or no checkpoint date was
  found.

The three answers are never merged.

## Field-stem analysis

The benchmark's stem matcher accepts a detection only between half the stem's
field height and 8 m above it, so it needs heights measured independently of
the LiDAR. TEMPL's field tables carry no height; its only heights come from the
tree models fitted to backpack clouds. A stem analysis is therefore not
admitted, and the report says so.

## Admission

Every plot is audited and reported. A plot is admitted for a later mask
comparison when:

| Rule | Criterion |
| --- | --- |
| Map | Its per-tree files map to the cloud with an ambiguous share of at most 1%. |
| Trees | Its reference holds at least six trees. |
| Centre | Both centre checks pass (the core is defined). |

The centre rule is a precondition of the declared geometry rather than a
criterion of the labels. The report states how many plots are admitted. A
later comparison on fewer than six admitted plots would not be run.

## Outputs

Under the job directory, a release check, the identifier join, one row per
tree (platforms, felled, reference, mapped points, stem-slice offset), one row
per plot (every count above, densities, centre checks, admission), the
cloud's attributes, the inputs-by-method table, and a JSON record of the run
with the code's git blobs.

## Limits known in advance

- One forest and nine plots, 229 airborne trees. Nothing here generalises
  beyond an oak-hickory stand in the central hardwood region.
- The airborne cloud was flown leaf-off. Its crowns are branches without
  foliage, unlike the leaf-on or evergreen crowns of the benchmark's sites.
- The labels were transferred from backpack segments by fixed horizontal
  thresholds and corrected by hand; they are a processed product, not an
  independent delineation, and the 1.5 m upper threshold can cut crown edges.
- The inventory is complete only above 12.7 cm DBH. Smaller trees, and any
  point the transfer left out, are unlabelled.
- The airborne density, about 167 points per m², is roughly ten times the
  benchmark's native NEON clouds.
- The plot centres are recovered from the clip, not from a released table.

## Amendment 1: crown-mask comparison

Made on 8 December 2026, after the audit had run and been reported, and
before any tree detector or segmenter ran on a TEMPL cloud. The protocol
above is unchanged. Nothing on these clouds has been scored. Since the audit,
the released clouds were read only to count rows, returns, occupied voxels
and repeated coordinates for the cost estimate on the
[comparison's status page](../results/templ-mask-comparison-results.md).

The audit left a comparison of methods to "its own amendment to this
protocol, fixed before any method is run". This is that amendment. Where a
real choice remained it was marked **Open**, with its options and a
recommendation. The protocol's author decided all eight on 8 December 2026,
still before any method ran; the decisions, with the options considered and
the reasons, are in [A11](#a11-decisions), and where the text below gives a
recommendation, the decision in A11 is what applies. No method runs before
an independent review of this amendment, of the Hainan Bawangling
comparison's amendment and of the shared scorer (A9).

Terms used below, beyond those of the audit's report: a *row* is a point
record of a released airborne cloud; a *predicted instance* is the set of rows
a method assigns to one tree, its crown mask; a *driver* is the script or
container entry point through which the benchmark runs a method; the
*substrate* is the set of rows on which masks are compared.

### A1. Question

On the eight admitted plots (4D06, 4D07, 4D09, 4D11, 4D12, 4D13, 4D14 and
4D15), how closely do the crown masks of each eligible method agree with the
labels of the 195 reference trees, and do the methods differ consistently
across the plots? Plot 4D08, which failed admission, is neither run nor
scored; the report lists it as excluded, with its reason. No tree top is
scored and no field stem is matched, since the audit admitted no field-stem
analysis. Nothing is pooled with the benchmark's sites.

### A2. Methods

Each method runs as its benchmark arm runs it: the same driver code,
settings, checkpoint and container or environment, with nothing tuned on
these plots. The benchmark's drivers read NEON clips from a sealed root and
score tree tops against field stems; that part does not apply. A comparison
script calls the same detector functions and containers on the inputs of A3
and keeps the label each method gives every row. A method that gives only
tree tops has no place in a mask comparison.

The seven methods of the audit's section "Inputs by method":

| Method | Driver and settings | Output | Input it reads | GPU | Reading | Reason or stated deviation |
| --- | --- | --- | --- | --- | --- | --- |
| Canopy-height-model baseline (CHM-VWF, lasR) | `detect_lasr` in `sweep_lib.R` | tree tops | normalised clip; first returns set its resolution | no | no | Tree tops only. Its inputs would exist here once ground is classified: these clouds carry return numbers. |
| `multichm` (lidRplugins) | `det_multichm` in `detect_lidrplugins_sweep.R` | tree tops | normalised clip | no | no | Tree tops only. |
| Li 2012 (lidR) | `det_li2012` in `detect_li2012_native.R`: `hmin` 2 m, `dt1` 1.5 m, `dt2` 2 m, `R` 2 m, lidR's default `Zu` of 15 m | masks of rows 2 m or more above ground | normalised clip | no | only with a stated deviation | Its heights above ground come from the ground classification of A3, not from a ground class delivered with the cloud. |
| SegmentAnyTree | upstream pipeline in image `sat-sm120-test`, checkpoint `PointGroup-PAPER.pt`, the inference configuration of `gpu/run_segmentanytree.py` | masks of every row | raw clip, `x`, `y` and `z` only | yes | yes, with a stated deviation in its export | The benchmark's driver returns labels through the upstream merge, which joins rows by coordinate strings and writes coordinates to a quantised grid, so one label per input row is not guaranteed. The FGI-EMIT development driver (`gpu/run_fgiemit_segmentanytree.py`) runs the same image, checkpoint and configuration and exports SAT's own full-cloud labels with their row numbers before that merge (decision O3). The image is no longer on the machine and must be rebuilt (A8). |
| ForestFormer3D | `gpu/forestformer3d-sm120/ff3d_arm.py`, whole scene, nearest-neighbour row batch 2,048, image `ff3d-sm120` (ID `sha256:fd60f5cd…`, the one the benchmark ran), checkpoint `epoch_3000_fix.pth` | masks of every row, in input order | raw clip, `x`, `y` and `z`, shifted by the scene's lowest `z` | yes | yes | Caveat: the whole plot is shifted by its lowest point. The audit's ground points of 4D09 span 11.8 m of elevation; the benchmark's own sites carry relief too. |
| TreeisoNet (TreeAIBox ALS models) | `gpu/run_treeisonet_crowns.py`, the mask path of `detect_treeisonet_sweep.R` (`MASKS=1`): checkpoint-native 0.1 m mask voxel, confidence 0.22, `hmin` 2 m, the benchmark's Python environment | masks of rows 2 m or more above ground; every input row exported, background 0 | normalised clip | yes | only with a stated deviation | As Li 2012. |
| ForestMamba | `gpu/forestmamba-sm120/fm_arm.py`, whole scene, seed 0, image `forestmamba-sm120` (ID `sha256:5de76a1c…`, the one the benchmark ran), checkpoint `v6_epoch_1500_fix.pth` | masks of every row, in input order | raw clip; `z` counted from the lowest ground return (class 2), or from the lowest return when no row is class 2 | yes | only with a stated deviation | It reads the staged `z` as height. These clouds have no ground class, so the class it uses comes from A3. This corrects the audit's table, which listed ForestMamba as needing coordinates only, as item 1 of [Amendment 1 of the Hainan Bawangling protocol](hainan-mask-audit-protocol.md#amendment-1) did there. Caveat: on slopes, as ForestFormer3D. |

The benchmark's other arms, which the audit's table did not list:

| Method | Output | Reading | Reason |
| --- | --- | --- | --- |
| `lmfauto`, gated and depth-ranked `multichm`, lidaRtRee | tree tops | no | Tree tops only. |
| `ptrees` (lidRplugins) | masks | only with a stated deviation (added by decision O1) | One of the paper's twelve arms; reads the normalised clip with a 2 m minimum height; CPU. Same deviation as Li 2012. |
| AMS3D (crownsegmentr) | masks | only with a stated deviation (added by decision O1) | One of the paper's twelve arms; reads the normalised clip and segments above 2 m; CPU. Same deviation as Li 2012. On NEON it took 1 to 51 s per plot; how its time grows with density is not known. |
| Treeiso (classical) | masks | not in this comparison (decision O1) | Reads the raw clip and removes ground by class 2, so it needs A3's ground class. Its final merge compares segments' lowest elevations in absolute `z`, which on slopes brings terrain into the comparison. CPU. Outside the paper's twelve arms. |
| SAM2Point | masks | not in this comparison (decision O1) | Prompted with up to 40 CHM-VWF tree tops, ranked by height, which these clouds could supply once ground is classified. Its process takes nearly the whole 32 GB GPU, and 40 prompts may be fewer than a plot's trees. |
| DeepForest, Detectree2, CanopyRS | crown boxes in images | no | The release holds no images. |

**O1: methods beyond the audit's table** (decided in A11). (a) None: the comparison
runs the five mask methods of the audit's table. (b) Add `ptrees` and AMS3D,
the paper's other two point-mask arms, which read the same normalised clip
as Li 2012 and run on the CPU. (c) (b) and Treeiso. (d) (c) and SAM2Point.
Recommendation: (b). Without them the classical side is one method; they
add no GPU time and no new kind of input. Treeiso's elevation merge and
SAM2Point's GPU demand and prompt cap each add a caveat that the question
does not need.

Four of the seven methods the comparison runs (A11) need the GPU:
SegmentAnyTree, ForestFormer3D, TreeisoNet and ForestMamba. Li 2012,
`ptrees` and AMS3D run on the CPU.

### A3. Inputs

- **Rows.** Each method is given every row of the released cloud of an
  admitted plot: the 25 m context, including the 354 rows of the admitted
  plots that lie up to 0.01 m beyond it. Nothing is clipped, thinned or
  removed, and the rows keep their source order.
- **Ground.** Ground rows are classified (class 2) by lidR's cloth simulation
  filter, run as the audit ran it: on a copy with coordinates rounded to 1 mm,
  lidR on one thread. **O2: the filter's settings** (decided in A11). (a) lidR's
  defaults, the audit's declared surface, which is misplaced in 4D06: the lowest
  point near its field stems lies at a median 3.23 m above it, and 20 of 24
  stems more than 0.5 m above. (b) Slope smoothing (`sloop_smooth = TRUE`, every
  other argument at its default) in all eight plots: of the four settings the
  audit tried, the only one whose surface passes the audit's ground check in
  every plot (no stem more than 0.5 m above it). In the seven admitted plots
  other than 4D06 the unlabelled canopy share moved by at most 0.2 percentage
  points between settings. (c) (a), with 4D06 left out. Recommendation: (b),
  with a seven-plot sensitivity without 4D06 (A4). The recommendation follows
  the audit's ground check, which uses only the cloud and the field positions,
  no label agreement and no method output.
- **Heights above ground** come from a triangulation of the class 2 rows,
  made as the benchmark's frozen-clip provider makes them:
  `normalize_height(las, tin(), na.rm = TRUE)`, then rows with heights from
  −1 m to under 80 m are kept. A row the normalisation drops is absent from
  the normalised input and unassigned in the masks of the methods that read
  it; such rows are counted.
- **Two inputs per plot**, as the provider makes them: the raw clip
  (elevations, ground marked as class 2) for SegmentAnyTree, ForestFormer3D
  and ForestMamba, and the normalised clip (heights above ground) for
  Li 2012, `ptrees`, AMS3D and TreeisoNet. Both are written as uncompressed
  LAS, which every driver's reader takes.
- **Height convention of each driver.** The raw clip carries the released
  ellipsoidal heights. SegmentAnyTree shifts each coordinate by its minimum,
  as the row check of its row-preserving export confirms; ForestFormer3D
  subtracts the scene's lowest `z`; ForestMamba subtracts the lowest class 2
  `z`. None of the three needs a terrain surface. Li 2012, `ptrees`, AMS3D
  and TreeisoNet read heights above the ground of this section and label
  nothing below 2 m.
- **Fields.** `x`, `y` and `z` on a 0.001 m grid: the release stores them to
  0.00001 m and lidR's triangulation refuses that grid, as the audit found.
  Rounding moves a row by at most 0.87 mm in 3-D (the audit's largest move
  was 0.43 mm), and no two rows of the eight clouds share coordinates on the
  1 mm grid. The inputs also carry intensity, return number, number of
  returns, GPS time and the released class (0 or 1), with ground set to 2,
  and `src_index`, the row's 1-based position in the released file, as a
  32-bit integer extra attribute. `src_index` is materialised (`+ 0L`)
  before writing and checked on read-back, because rlas 1.9.2 writes R's
  compact sequences wrongly as extra attributes. The release's nine other
  extra attributes are not carried, since no driver reads them. No label,
  tree number, field attribute or audit output enters any input.
- **Coordinate system.** EPSG:6345, from the documentation, is written into
  each header. Nothing is transformed.
- **Seal.** The inputs are written once under
  `<job>/templ_comparison/inputs/<plot>/`, each with a record of its source
  file's SHA-256, the ground setting, the code identity and the package
  versions. A manifest lists the SHA-256 of every file under that root. A
  sealed root is never rewritten.
- **The reference is kept apart.** What the scorer needs from the labels
  (A9: each row's labelled tree, the rows to exclude, the scored and ignored
  trees and their classes) is written to a second sealed root,
  `<job>/templ_comparison/reference/<plot>/`, which no method's input,
  staging folder or container ever reads.
- **Source-row order.** Each method's output is mapped back to the released
  rows by `src_index`, or by the driver's own row identity: ForestFormer3D
  and ForestMamba check that the staged order is unchanged and export every
  row in it; TreeisoNet's aligned export writes one label per input row;
  SegmentAnyTree's row-preserving export checks that its rows are complete
  and in order. Rows are never joined by coordinates or by nearest neighbour.
  The comparison checks that the map is one-to-one onto the input's rows and
  that every output coordinate equals its input row's within half the 1 mm
  grid; an output that fails is rejected for that plot. So restored, the
  label of row *i* of the released file is the method's label of that row,
  exactly.

### A4. Scoring

Per plot and method:

- **Substrate.** Every row of the plot except (i) the 386 rows that two labels
  claim (171 in 4D07, 85 in 4D11, 121 in 4D12 and 9 in 4D14), which the audit
  protocol's rule on ambiguous points excludes from any scoring, and (ii) under
  option (a) of O4, rows less than 2 m above the ground of A3. **O4: rows below
  2 m** (decided in A11). (a) Left out: the substrate is the canopy as the audit
  defined it. (b) Kept: every row. Recommendation: (a), with (b) as a
  sensitivity. The labels reach the ground (median lowest labelled point 0.0 m),
  while Li 2012 and TreeisoNet, by their 2 m minimum height, label nothing below
  2 m; with every row kept, their scores would fall by each tree's share of stem
  rows whatever their crowns. The benchmark's NEON mask scoring also used rows
  at 2 m and above.
- **Reference.** A substrate row carries the tree whose label alone claims
  it, or no tree.
- **Scored trees.** The 195 reference trees: 24, 28, 23, 39, 26, 27, 15 and
  13 in the plot order above; 4 are snags (4D09 tree 17, 4D11 trees 20 and
  31, 4D12 tree 12). A crown keeps every labelled row inside and outside the
  core. No minimum size is set: the smallest reference label has 96 rows
  that no other label claims (4D12 tree 25), the only one under 100. Every
  scored tree stays in every denominator, including one left with no
  substrate row; any such tree is listed.
- **Ignored trees.** The three labelled trees rooted outside the core: 4D13
  trees 5 and 6, 4D15 tree 8. A prediction may be matched to one; that match
  is neither a true nor a false positive, and an ignored tree is never a
  miss.
- **Unlabelled rows, and rows of ignored trees,** never make a prediction a
  false positive (see Outcomes), as the audit protocol declared: unlabelled
  points never count as commission, and points of a tree outside the
  reference count as neither reference nor commission.
- **Predicted instances.** The positive labels of a method's output on the
  substrate. Label 0, or no label, is unassigned. A prediction with no
  substrate row is not counted.
- **Overlap.** The IoU of prediction P and tree T is the rows they share over
  the rows of their union, on the substrate (`point_set_iou` in
  `model_bench_lib.R`). **O5: P's unlabelled rows** (decided in A11). (a)
  Removed from P before its overlap with any tree is computed. (b) Kept, as
  `point_set_iou` keeps them. Recommendation: (a), with (b) as a sensitivity.
  The labels leave out, by construction, crown points beyond the transfer's
  horizontal thresholds from the backpack tree (0.2 m in the lower 70% of its
  height, 1.5 m above) and every tree under 12.7 cm; under (b) a prediction that
  covers them loses IoU, which counts unlabelled rows as commission row by row.
  Under (a) a prediction that merges a reference crown with an unlabelled
  neighbour is not penalised; the sensitivity shows how much that matters. Rows
  of ignored trees carry a label and stay in P under either option, so a merge
  of two labelled crowns always lowers the IoU.
- **Matching.** `iou_match`: pairs in descending IoU, one to one, IoU at
  least 0.5, over scored and ignored trees together. Equal IoUs go to the
  lower prediction number, then the lower tree number.
- **Outcomes.** A prediction matched to a scored tree is a true positive
  (TP); a scored tree left unmatched is a false negative (FN). An unmatched
  prediction is a false positive (FP) when the rows it shares with scored
  trees, taken together, are more than half of its substrate rows (labelled
  or not); otherwise it is left out of TP, FP and FN, and counted with the
  share of its rows that carry no label. This is the rule of item 5 of the
  [Hainan Bawangling protocol's Amendment 1](hainan-mask-audit-protocol.md#amendment-1),
  applied with this section's substrate and label definitions.
- **Measures.** Coverage: the mean, over the 195 scored trees, of each tree's
  highest IoU with any prediction (0 when none overlaps it). Recall: TP / 195.
  Precision: TP / (TP + FP). F1. Segmentation quality (SQ): the mean IoU of the
  true positives. Panoptic quality (PQ): SQ × F1. These are the repository's
  `coverage_table`, `iou_match`, `panoptic_quality` and `pool_pq`, with coverage
  and the counts limited to scored trees. **O6: the primary measure** (decided
  in A11). (a) Coverage. (b) Recall. (c) F1. (d) PQ. Recommendation: (a).
  Coverage and recall need only the labelled trees; precision, and so F1 and PQ,
  depend on which unmatched predictions the commission rule can judge, and most
  of the disc beyond the core is unlabelled. Coverage also needs no threshold.
- **Splits and merges, descriptive.** A scored tree is *merged* when one
  prediction holds more than half of its substrate rows and more than half
  of another scored tree's; *split* when no prediction holds more than half
  of its substrate rows but predictions together hold more than half;
  *missed* when predictions together hold at most half.
- **Classes, descriptive.** Live and snag; diameter at breast height below
  25 cm (80 trees), 25 cm to under 40 cm (48) and 40 cm or more (67).
- **Pooling.** Per plot and over the eight plots, by summing counts and sums
  (scored trees, TP, FP, FN, left out, the IoU sum of the true positives,
  the sum of each scored tree's highest IoU) and recomputing the rates from
  the sums, as `pool_pq` does; never by averaging plot rates.
- **Intervals.** The repository's paired whole-plot percentile bootstrap
  (`mt_plot_weights` and `mt_interval` in `master_tables_lib.R`): 1,000 draws
  of eight plots with replacement, drawn once with seed 20261208 and shared
  by every method, measure and sensitivity, so that differences are paired;
  the 2.5% and 97.5% percentiles. The plots lie about 80 m apart in one
  management compartment. The interval describes how a result varies between
  plots of this stand; it says nothing of other hardwood stands, and with
  eight plots percentile intervals tend to be too narrow.
- **Comparisons.** For every pair of methods: the difference of each pooled
  measure, its interval under the same draws, the eight per-plot differences and
  how many of them share the sign of the pooled difference. **O7: when two
  methods are said to differ** (decided in A11). (a) When the interval excludes
  zero and at least seven of the eight per-plot differences share its sign;
  otherwise "not separated on these plots". (b) When the interval excludes zero.
  (c) (a), and an exact paired sign-flip test over the 256 sign patterns of
  eight plots, whose smallest two-sided p is 2/256. Recommendation: (a). No
  method is ranked by point estimates alone, nothing is called significant, and
  no multiplicity correction is made; the report says how many pairs were
  compared (21 for the seven methods of A11).
- **The core's edge.** The unlabelled share of the canopy rises toward the
  core's edge, so commission is least observable there. **O8: scored trees**
  (decided in A11). (a) The 195 reference trees. (b) The 111 trees rooted within
  12 m of the centre, the others ignored (4D14 keeps 5 and 4D15 8).
  Recommendation: (a), with (b) as a sensitivity.
- **Sensitivities**, each reported beside the primary result and never in
  its place, each a rescoring of the same outputs: the other option of O4;
  of O5; of O8; every unmatched prediction counted as a false positive; and
  the seven plots without 4D06.
- **4D11 tree 15**, whose label lies mostly on the ground (audit), stays a
  scored tree; its outcome is reported for every method.

### A5. What the comparison can and cannot establish

- **Leaf state and season.** The airborne cloud was flown on 27 March 2026,
  leaf-off and snow-free by the data paper; the files do not record it. Its
  crowns are branches without foliage. Nothing here bears on leaf-on crowns,
  of this stand or any other.
- **Density.** In the cores, 124 to 204 returns and 25 to 61 first returns per
  m²: 7 to 11 times the all-return density and 2.5 to 6 times the
  first-return density of the benchmark's native NEON clips. The learned
  checkpoints were trained or described on denser scans: FOR-instance plots of
  498 to 9,529 points per m², TreeisoNet's drone scans of about 1,160;
  SegmentAnyTree's paper reports stable results above 50 points per m², and
  the ForAINet paper, by ForestFormer3D's first author, a decline below about
  100 (sources as cited in the
  [Hainan Bawangling audit](../results/hainan-mask-audit-results.md#eligibility-by-method)).
  The classical methods were set up on NEON clips. These ranges are
  recorded; none excludes a method.
- **Labels.** The labels were transferred from backpack tree segments (an
  automatic trunk-seeded segmentation, corrected by hand) by fixed horizontal
  distances of 0.2 m and 1.5 m, then corrected by hand. None of the benchmark's
  methods made them. Agreement with them is agreement with that processing,
  not with an independent delineation, and the 1.5 m threshold can cut crown
  edges.
- **The comparison can establish** how closely each method's masks agree
  with the labels of 195 inventoried trees (diameter at breast height above
  12.7 cm) in the canopy rows of eight plots of one leaf-off oak-hickory
  stand, how often each method splits, merges or misses those crowns, and
  whether two methods differ consistently across these eight plots.
- **It cannot establish** commission over unlabelled canopy (in the cores,
  17% to 35% of the canopy rows carry no label, and most rows beyond the
  core); anything about field stems or tree tops; anything about small trees;
  anything about leaf-on crowns; anything about the benchmark's conifer and
  mixed sites, with which nothing is pooled; or anything about hardwood
  forests beyond this one stand.

### A6. Training exposure

From the audit's section, for the seven methods the comparison runs (A11):

| Method | TEMPL airborne cloud and labels | Other TEMPL or Martell Forest data |
| --- | --- | --- |
| SegmentAnyTree `PointGroup-PAPER.pt` | excluded by date | excluded by date for TEMPL; not listed for other surveys |
| ForestFormer3D `epoch_3000_fix.pth` | excluded by date | not listed |
| TreeisoNet `als_treeloc.pth`, `als_treeoff.pth` | excluded by date | could not be established |
| ForestMamba `v6_epoch_1500_fix.pth` | not listed (the date does not exclude it) | not listed |
| Li 2012, `ptrees`, AMS3D | not applicable: no learned weights; settings from the benchmark's arms, not tuned on these plots | not applicable |

The report uses these answers verbatim and never merges them. It may say
that the TEMPL airborne cloud and labels cannot have been in a checkpoint's
training data only for the checkpoints excluded by date. For ForestMamba it
says "not listed", and adds that a list of scene names does not prove
absence. No learned method's result is called a result on unseen data for
the scope "other TEMPL or Martell Forest data".

### A7. Checks

Before any method runs:

1. **Files.** Every release file the comparison reads matches its size and
   SHA-256 in `docs/templ-release-files.json`. The audit outputs it reads
   match the SHA-256 recorded on the comparison's status page.
2. **Map and counts.** The audit's source-point map is recomputed with its
   code and must give, tree by tree, the rows of `trees.csv`; per plot the
   rows, reference trees (195 in all, 4 snags), ignored trees (3) and rows
   claimed by two labels (386) of the audit.
3. **Ground.** With the setting of O2, the audit's ground check passes in
   every plot: for each field stem, the lowest height above ground of any
   row within 0.5 m, with a median within 0.25 m of zero and no stem's more
   than 0.5 m. Each core's unlabelled canopy share equals the audit's value
   for that setting to 0.1 percentage point. The substrate's rows per plot
   are then recorded.
4. **Inputs.** Each written input is read back: its rows equal the released
   cloud's (or, for the normalised clip, the released rows minus the counted
   drops); `src_index` runs 1 to n in source order (a subsequence, in order,
   for the normalised clip); coordinates lie within half the 1 mm grid of
   the released ones; classes are 0, 1 or 2; no label or field attribute is
   present. The root is sealed.
5. **Scorer.** The shared scorer (A9) is written and tested on synthetic
   partitions before any method runs, covering the commission rule, ignored
   trees, excluded rows, both overlap options and ties. On the real
   reference it must give, per plot: with the reference partition as the
   prediction, coverage 1, recall 1, no FP and nothing left out; with no
   prediction, coverage 0, TP 0 and FN equal to the plot's scored trees;
   totals of 195 scored trees, 4 snags and 3 ignored trees.
6. **Environment.** The ForestFormer3D and ForestMamba images carry the IDs
   in A2; the rebuilt SegmentAnyTree image's ID is recorded; every
   checkpoint's SHA-256 matches `gpu/CHECKSUMS.sha256` or
   `docs/model-provenance.json`; the R, lidR, rlas and Python package
   versions are recorded.

After the runs:

1. **Rows.** Each output has one label for every row of its
   input, the map to the released rows is one-to-one, and the coordinates
   agree within half the 1 mm grid; rows the normalisation dropped are
   counted and unassigned.
2. **Receipts.** Per method and plot: instances, the share of rows assigned,
   wall time, peak host memory and peak GPU memory.
3. **Totals.** Per method, scored trees per plot equal the audit's, 195 in
   all; TP + FN = 195; per plot, TP + FP + left out + matches to ignored
   trees equals the predictions with a substrate row; the substrate's rows
   equal the record made before the runs.
4. Every number in the report comes from an output file.

### A8. Runs, limits and failures

- Each method runs once per plot. A run that fails is retried once with
  unchanged settings; a second failure is recorded, and no empty output is
  put in its place. A method's pooled result then covers only the plots it
  completed and is marked incomplete, and its comparisons use only the plots
  both methods completed, which the report states.
- Time limits are the drivers' own: 1,800 s per plot for SegmentAnyTree,
  3,600 s for ForestFormer3D and ForestMamba, 900 s for TreeisoNet; 7,200 s
  per plot for the CPU methods, which have none.
- One GPU container at a time. The SegmentAnyTree container's memory is
  capped when it is started (`--memory=16g --memory-swap=16g`); a running GPU
  container is never changed with `docker update`, which drops its GPU. The
  CPU methods run in one R process.
- **SegmentAnyTree's image.** The image the benchmark ran is no longer on the
  machine. It is rebuilt once, from `gpu/minkowski-sm120` and
  `gpu/segmentanytree-sm120`, for this study and the Hainan Bawangling
  comparison, which needs the same image, and its ID is recorded; it is not
  the image of the paper's runs, byte for byte. O3 offered three options:
  (a) the row-preserving export with the rebuilt image, after a check on one
  NEON native cell; (b) the same without the check; (c) leave SegmentAnyTree
  out. Decided (A11): (a), with this check, declared before the rebuild and
  without opening any result, the same in both studies.
  - **Cell.** The first plot of the `adopted` population at SJER in plot-ID
    order, at native density, resolved from the sealed root's
    `population.csv` (root manifest SHA-256 `4567a247…`): SJER_046.
  - **Runs.** The cell runs twice on the rebuilt image, through the
    benchmark's own SegmentAnyTree driver (`detect_segmentanytree_sweep.R`),
    the route that made the paper's stored result, each run into its own
    scratch job directory.
  - **Pass.** The image passes when, in each run, the matched field stems
    are within 1, and the instance count within 2, of the paper's stored
    result for that cell (`segmentanytree_results.csv` and
    `segmentanytree_instances/SJER_046_native.laz` of the paper's runs).
  - **Reported**, without a rule: whether the instance labels of each run
    are identical to the stored ones and to each other's, row by row after
    joining on the stored coordinates (unique in the NEON clips), both as
    numbers and up to a renumbering of the instances.
  - **If it fails,** SegmentAnyTree is not run in either study, and the
    matter returns to the protocol's author. The check is done once for
    both studies.
- Free GPU memory is a precondition, not a choice of this protocol: on
  8 December 2026 another service held 28,620 of the GPU's 32,607 MiB, and
  the estimates on the status page for ForestFormer3D and ForestMamba
  approach or exceed the remaining 3,987 MiB.

### A9. The shared scorer

A scorer for the rules of item 5 of the Hainan Bawangling protocol's
Amendment 1 is being written separately, for that study's comparison. This
study needs no scorer of its own; one scorer serves both if it does the
following.

Per plot and method it takes:

- `pred`: an integer per row, 0 or missing for unassigned, aligned to the
  reference rows;
- `ref`: an integer per row, the labelled tree that alone claims the row, or
  missing;
- `scored` and `ignored`: the sets of tree numbers scored and ignored; a
  labelled tree in neither set is an error;
- `excluded`: a logical per row; an excluded row is removed from both
  partitions before anything is computed (TEMPL: rows two labels claim, and
  rows below 2 m under option (a) of O4);
- `unlabelled_overlap`: "drop" or "keep" (O5);
- `classes`: a class per scored tree (TEMPL: live and snag; diameter bands);
- the IoU gate, 0.5.

It returns per plot and method: predictions with a substrate row; TP, FP, FN;
matches to ignored trees; predictions left out, with their rows and the
share of those rows that carry no label; the IoU sum of the true positives;
each scored tree's highest IoU and coverage over scored trees only; the same
counts per class; the full overlap table (prediction, tree, shared rows,
sizes), from which splits and merges are counted; and the counts of the
sensitivity in which every unmatched prediction is a false positive. Pooling
sums these over plots. Equal IoUs are resolved by the lower prediction
number, then the lower tree number.

Where this study's rules differ from the Hainan rules of item 5:

| Rule | Hainan Bawangling, item 5 | TEMPL, this amendment |
| --- | --- | --- |
| Substrate | every point of the plot | every row except rows two labels claim and, under O4 (a), rows below 2 m: needs `excluded` |
| Reference per point | one `gt_tree_id` per point | per-tree files mapped to rows, a row possibly claimed twice; resolved to one tree or excluded before scoring |
| Scored trees | at least 100 points, none within 1 m of a side of the plot's bounding rectangle | rooted in the 16 m core, with a label (195); no size or edge rule |
| Ignored trees | the other labelled trees | the 3 labelled trees rooted outside the core |
| Unlabelled points | −1, not commission | no label, not commission |
| Commission | unmatched prediction is FP when more than half of its points lie on scored trees; otherwise left out | the same, over substrate rows |
| Overlap with unlabelled points | to be declared by that comparison | O5, recommended "drop" |
| Coverage | scored trees only | scored trees only |
| Classes | none declared | live and snag; diameter bands |
| Pooling and intervals | sums over plots | sums over plots; paired plot bootstrap as in A4 |

### A10. Open points

| Point | Options | Recommendation | Decision (A11) |
| --- | --- | --- | --- |
| O1 Methods beyond the audit's table | none; `ptrees` and AMS3D; and Treeiso; and SAM2Point | `ptrees` and AMS3D | `ptrees` and AMS3D |
| O2 Ground filter setting | lidR defaults; slope smoothing in all plots; defaults without 4D06 | slope smoothing, with a sensitivity without 4D06 | as recommended |
| O3 SegmentAnyTree route and image | row-preserving export, rebuilt image, with a NEON cell check; the same without it; leave it out | row-preserving export with the NEON cell | row-preserving export, with the pass rule of A8 on SJER_046 |
| O4 Rows below 2 m | left out; kept | left out, with "kept" as a sensitivity | as recommended |
| O5 A prediction's unlabelled rows in its overlap | dropped; kept | dropped, with "kept" as a sensitivity | as recommended |
| O6 Primary measure | coverage; recall; F1; PQ | coverage | coverage; recall, F1 and PQ secondary |
| O7 When two methods differ | interval and at least 7 of 8 plots; interval only; and an exact sign-flip test | interval and at least 7 of 8 plots | as recommended |
| O8 Scored trees | all 195; those rooted within 12 m | all 195, with 12 m as a sensitivity | as recommended |

### A11. Decisions

Decided by the protocol's author on 8 December 2026, after the options and
recommendations above were written and before any method ran on a TEMPL
cloud. The options stay above as they were written; these decisions apply.

- **O1, methods.** Options: (a) the five mask methods of the audit's table;
  (b) these and `ptrees` and AMS3D; (c) (b) and Treeiso; (d) (c) and
  SAM2Point. Decided: (b). The comparison runs seven methods: Li 2012,
  `ptrees`, AMS3D, SegmentAnyTree, ForestFormer3D, TreeisoNet and
  ForestMamba, so 21 pairs. `ptrees` and AMS3D are the paper's other two
  point-mask arms; they read the same normalised clip as Li 2012, with the
  same stated deviation, and run on the CPU. Treeiso is left out because its
  final merge compares the lowest elevations of neighbouring segments. As
  the benchmark runs it, Treeiso reads the raw clip, with its elevations,
  and removes the class 2 rows, so on these slopes the terrain's rise enters
  that comparison; the height-normalised clip is not its input, and giving it
  that clip would add a second deviation from its arm to remove the first.
  SAM2Point is left out because it is seeded by the tree tops of the
  canopy-height-model baseline, which would bring a tree-top detector into a
  mask comparison, and because it needs nearly the whole 32 GB card.
  Leaving the two out is a limit of this comparison's scope, not a finding
  about either method.
- **O2, ground filter.** Options: lidR's defaults; slope smoothing in all
  eight plots; lidR's defaults without 4D06. Decided: slope smoothing
  (`sloop_smooth = TRUE`, every other argument at its default) in all eight
  plots, with the seven-plot sensitivity without 4D06. The setting was chosen
  by the audit's ground check, which uses the cloud and the field positions
  and no label, before any method ran.
- **O3, SegmentAnyTree.** Options as in A8. Decided: its row-preserving
  export on the rebuilt image, run on TEMPL only if the image passes the
  check on SJER_046 defined in A8. The rebuild and the check are done once,
  for this study and the Hainan Bawangling comparison.
- **O4, rows below 2 m.** Options: left out; kept. Decided: left out of the
  substrate, with the sensitivity that keeps them.
- **O5, a prediction's unlabelled rows in the overlap.** Options: dropped;
  kept. Decided: dropped, with the sensitivity that keeps them. The
  consequence: a prediction that merges a labelled tree with unlabelled
  canopy is not penalised for the unlabelled part, so the measures are
  lenient to over-merging into unlabelled trees (trees under 12.7 cm, trees
  rooted outside the core). The sensitivity that keeps those rows errs the
  other way: it also penalises a labelled tree's own crown rows that the
  label transfer left out.
- **O6, primary measure.** Options: coverage; recall; F1; PQ. Decided:
  coverage over the scored trees. Recall at an overlap of 0.5, F1 and
  panoptic quality are secondary. Each is reported with the note that
  commission cannot be fully counted where only inventoried trees are
  labelled: the commission rule counts as false positives only unmatched
  predictions that lie mostly on scored trees and leaves the others out, so
  precision, and with it F1 and panoptic quality, describe only the
  predictions the labels can judge.
- **O7, when two methods are said to differ.** Options: the interval
  excludes zero and at least seven of the eight plots agree in sign; the
  interval alone; the first with an exact sign-flip test. Decided: the paired
  interval excludes zero and at least seven of the eight per-plot differences
  share its sign. A percentile interval over eight plots is fragile: a
  resample of eight plots holds about five distinct ones, a single plot can
  move it, and such intervals tend to be too narrow. The sign criterion asks
  that the difference hold plot by plot. On its own it is modest evidence:
  with no difference between two methods, the chance that at least seven of
  eight plots agree in sign, in either direction, is 18/256 = 0.07, and that
  all eight agree 2/256 = 0.008 (the two-sided sign test).
- **O8, scored trees.** Options: all 195; the 111 rooted within 12 m of the
  centre. Decided: all 195, with the 111 as a sensitivity.

### A12. Correction of 8 December 2026

Made by the protocol's author on 8 December 2026, after an independent review
of this amendment and of the Hainan Bawangling comparison's, and before any
method ran on a TEMPL cloud. Where it differs from the sections above, this
section applies; their text stays as written.

1. **One declared contrast.** O7 named no measure, applied its rule to all
   21 pairs without any control of multiplicity (under no difference the
   sign criterion alone is met with a chance of 0.07 for each pair), and gave
   no rule for fewer than eight plots. Ruling: one contrast is declared, the
   same as the Hainan Bawangling comparison's: ForestFormer3D minus
   SegmentAnyTree, in pooled coverage on the primary variant, from the shared
   scorer's paired comparison. It is read as a difference only if its
   interval excludes zero and at least seven of the eight per-plot
   differences share the pooled difference's sign. If either method lacks
   plots, the contrast uses their common plots and is read only if there are
   at least six, all of whose differences share that sign, with the interval
   excluding zero. If SegmentAnyTree fails its parity check (item 5), no
   contrast is read and none is put in its place. Every other pair of methods
   is described, with its interval and signs, and given no reading.
2. **The scorer's arguments.** A9's list is corrected to the shared scorer's
   interface, `mask_score_plot()`: what the adapter hands it is exactly
   `pred`, `ref`, `scored`, `ignored`, `excluded`, `unlabelled` ("drop" or
   "keep"), `classes` (a table of `tree_id` and `class`, one class dimension
   per call: live or snag in one call, the diameter bands in another), `gate`
   (0.5) and `share` (0.5), and nothing else. The scorer keeps scored trees
   without rows in every denominator, as A4 requires, and implements A4's
   majority-based definitions of split and merged trees as the one definition
   for both studies.
3. **Intervals.** A4 named the master tables' resampling (`mt_plot_weights`,
   `mt_interval`), which does not handle coverage, the primary measure.
   Ruling: intervals and paired comparisons come from the shared scorer's
   functions (`mask_pooled_interval`, `mask_paired`), with 1,000 draws and the
   seed 20261208. The rows are passed in plot order, so every call draws the
   same resamples of plots. The paired comparison's exact sign-flip p is
   reported as description and is not part of the reading of item 1.
4. **Instance filter.** Before scoring, a method's predicted instance is
   kept only if it holds at least 40 rows of the released cloud and the
   elevations of its rows span at least 1.5 m, both counted over every row
   the method gave it, before any row is excluded from scoring. The
   elevations are those of the raw input, on its 1 mm grid. The rows of a
   dropped instance become unassigned. The filter is the same for every
   method and is the one the FGI-EMIT development comparison used; the
   Hainan Bawangling comparison declares it too. No filter is a sensitivity.
5. **SegmentAnyTree's parity, plumbing and pin.** Declared identically in
   both studies and done once for both, before SegmentAnyTree runs on any
   plot. A8's check (matched stems within 1, instances within 2) is replaced
   by this one. Three checks on the rebuilt image:
   - (a) inside the image, the checkpoint's SHA-256 equals the repository's
     record (`0b4d74b4…` in `docs/model-provenance.json`);
   - (b) SJER_046 at native density, the cell A8 declares, runs twice
     through the arm's own route (`detect_segmentanytree_sweep.R`), and each
     run's partition of the clip is identical, up to a renumbering of
     instances, to the labels the paper's run stored; the image that made
     them was deterministic. The labelled rows are joined by coordinates;
     rows whose coordinates repeat cannot be told apart, are left out of the
     comparison and are counted;
   - (c) a dense cell through the row-exact route both studies use: the
     SegmentAnyTree prediction the FGI-EMIT development pilot stored for its
     first plot, 1001, made by the image the NEON arm used (`27ce258d…`, as
     `docs/model-provenance.json` records), is made again with the rebuilt
     image and must be identical to it up to a renumbering of instances,
     with one label per input row and the rows' identity intact.

   A plumbing run follows: SJER_046's raw clip, staged exactly as the TEMPL
   plots are (LAS 1.4 point format 6 on the 1 mm grid, `src_index`, its
   coordinate system EPSG:32611), runs through the row-exact route. It passes
   with one label per input row, `src_index` intact and in order, and
   identity with the output of (b) up to a renumbering of instances on every
   row whose coordinates are unique in both, the rows where the two routes
   compute the same thing. The rows with repeated coordinates are left out,
   because the arm's own route joins its labels to rows by coordinates and
   cannot tell those rows apart.

   The image passes only if (a), (b), (c) and the plumbing run all hold.
   Its ID is then written, with the checkpoint's SHA-256 and the four
   results, into a parity record, and pinned. The runner refuses
   SegmentAnyTree without that record, or when the image on the machine has
   another ID, or when the record's checkpoint is not the repository's.
   Short of identity, SegmentAnyTree is not run, and the matter returns to
   the protocol's author. A8 is corrected: the coordinates of the NEON clips
   are not all unique. SJER_046's raw clip has 4 rows that repeat another
   row's coordinates (4 pairs, 8 rows), and the paper's stored output for it
   has 16 (4 groups, 20 rows) and 12 rows more than the clip.
6. **Containers.** Every container runs without a network, as the calling
   user rather than root, with `HOME=/tmp`, `PYTHONDONTWRITEBYTECODE=1` and a
   memory cap of 16 GB set when it starts. Checkpoints, entry scripts,
   drivers, the adapter code and the staged input are mounted read-only;
   only the output folder and the per-attempt copy of the model checkout are
   writable. SegmentAnyTree gets an 8 GB `/dev/shm` in its own IPC namespace;
   `--ipc=host` is not combined with `--shm-size`. Before each attempt the
   runner checks the memory the host has available (16 GiB for a container,
   10 GiB for a CPU method) and takes a lock that both comparisons share;
   each receipt records every attempt's workspace (`model_<attempt>`),
   command and exit status, and each CPU method's peak memory (the R
   process's peak resident memory, reset before the run), as A7 asks.
   TreeisoNet runs on the host, in the benchmark's Python environment, with
   `PYTHONDONTWRITEBYTECODE=1`. No byte code can be written into the
   repository's code folders; the root-owned `gpu/sat_compat/__pycache__` of
   the main checkout is left as it is. A known risk: the row-exact
   SegmentAnyTree driver rewrites files of the image's own source tree and
   creates a folder under `/home`, which a user other than root may not be
   allowed to do; the parity runs use the same command and will show it.
7. **Disclosures.**
   - *Densities.* These plots hold 124 to 204 returns and 25 to 61 first
     returns per m² in their cores. SegmentAnyTree was trained on drone and
     mobile scans with copies thinned to 10 to 1,000 points per m² and is
     reported stable above 50, so the plots lie inside its training range.
     ForestFormer3D and ForestMamba were trained on FOR-instanceV2, whose
     FOR-instance plots hold 498 to 9,529 points per m² (its other parts'
     densities are not stated), so the plots are 2.4 to 77 times sparser than
     those plots, near the 100 points per m² below which the ForAINet paper
     reports a decline. TreeisoNet's models are described on drone scans of
     about 1,160 points per m², 6 to 9 times denser than these plots. Li 2012,
     `ptrees` and AMS3D were set up on NEON clips of 17.9 returns and 9.8 first
     returns per m² (medians in the cores), so the plots are 7 to 11 times
     denser in all returns.
   - *The GPU.* The GPU runs are made with the other service on the card
     stopped, which the repository owner has allowed.
8. **Further rulings, 8 December 2026,** by the protocol's author, on the
   points the correction left open; still before any method ran.
   - *Non-root containers.* Every container runs as the calling user, and
     SegmentAnyTree never runs as root. If the parity runs show that the
     row-exact driver cannot write what it rewrites inside the image
     (`/opt/segment-any-tree`, its `conf/eval.yaml`,
     `/home/nibio/mutable-outside-world`), that is fixed in the rebuilt image,
     those paths made writable for the run user and the change recorded in
     the build, never in the release's code, and the parity runs are
     repeated in full. ForestFormer3D's behaviour as a user other than root
     is untested; its runs are compared with nothing in this study, so a
     failure would show as a failed run, not as a silent difference.
   - *The dense cell of item 5 (c)* is chosen by a rule: the first plot of
     the FGI-EMIT development pilot whose stored row-exact prediction was
     made by the image the NEON arm used (`27ce258d…`, as
     `docs/model-provenance.json` records). That is plot 1001. The Hainan
     Bawangling comparison names the same.
   - *Fewer than eight common plots* (item 1): the interval must still
     exclude zero, in addition to at least six plots all agreeing in sign.
   - *The plumbing run's pass rule* (item 5) is adopted for both studies as
     written there: identity up to a renumbering of instances on every row
     whose coordinates are unique in both outputs; the rows with repeated
     coordinates are left out of the comparison, counted and reported with
     the reason.
   - *SegmentAnyTree's IPC flags.* Dropping `--ipc=host` (item 6) is
     accepted in both studies. The parity runs are made with the same flags
     as the study's runs, so they cover it.
   - *TreeisoNet on the host* runs under a memory watchdog
     (`scripts/templ_memory_watchdog.sh`) that stops it when the host's
     available memory falls below 4 GiB. The floor is its estimated peak of
     3 GiB (1.25 GiB on the largest NEON clip in the compute-cost study,
     scaled by these plots' up to 2.3 times as many rows) plus 1 GiB. Its
     peak resident memory is recorded. A stopped run is a failed run; it is
     re-run once only for a fault of the machine, which the runner takes to
     be a stop with a recorded peak at or under the 3 GiB estimate. No
     address-space limit is set: CUDA reserves address space and would fail
     spuriously. Before it starts, the host must have the 16 GiB available
     that item 6 asks of a GPU method.
9. **Note of 8 December 2026,** by the protocol's author, after a second
   review; still before any method ran.
   - *The lock.* Every attempt of every method, the CPU methods included,
     takes the lock both comparisons share before it starts, and the memory
     check of item 6 is made while it is held; the runner had taken it for
     the GPU methods only. The lock has a fixed path,
     `work/locks/mask-comparison.lock` under the repository's main checkout,
     whichever worktree the code runs from; both studies will use one helper
     for it, at that path. A run waits while the lock is held, and for at
     most 30 minutes while memory is short.
   - *A CPU method that fails on a plot* is recorded and the next plot runs.
     It is re-run once only for a fault of the machine; A8's re-run of every
     failure no longer applies to the CPU methods.
   - *Item 2's list of the scorer's arguments* adds the instance filter's
     three, `z`, `min_points` and `min_extent`; the scorer applies the filter
     of item 4 itself.
   - *The parity check,* in the words both studies use. One parity script,
     written for both: (a) inside the image, the checkpoint's SHA-256 equals
     the repository's record; (b) SJER_046 at native density runs twice
     through the arm's own Python entry point, `gpu/run_segmentanytree.py`,
     with the studies' container flags, and each run is identical to the
     stored labels up to a renumbering of instances; (c) the stored input of
     FGI-EMIT plot 1001, unchanged, runs through the row-exact route, and its
     labels are identical to the stored prediction up to a renumbering of
     instances. The image passes on (a) to (c) only. Each study's plumbing
     run is separate and made after the pass; here it is the plumbing run of
     item 5, with its pass rule, and it decides whether SegmentAnyTree runs
     in this study. Where items 5 and 8 say otherwise (the route of (b), and
     the plumbing run as a condition of the image's pass), this note
     applies.
   - *A ForestFormer3D smoke run* on SJER_046 at native density, under the
     studies' container flags, is made before ForestFormer3D's first plot.
     It passes when it completes and its output keeps every input row in
     order, with one label each; its labels are not compared. The runner
     refuses ForestFormer3D without its record.
   - *Density levels.* Where A5 and item 7 compare these plots with the
     benchmark's NEON clips, 17.9 returns and 9.8 first returns per m² are
     medians over the plot cores of the clips at native density. The
     benchmark's thinned levels reach down to 0.6 first returns per m² in the
     cores; the Hainan Bawangling comparison's range of 0.6 to 9.8 spans the
     levels, from the sparsest to native. The two statements describe
     different levels and do not contradict each other.
10. **Rulings of 8 December 2026,** by the protocol's author, after the CPU
    methods had run and before any GPU method ran; nothing has been scored.
    - *AMS3D on 4D12 and 4D14.* The 2 GB cap that stopped these two runs was
      an operational limit of that step, not a limit this protocol sets, and
      the machine had 40 to 55 GB available: the stops are a fault of the
      run's environment, not of the method. Each is re-run once, its memory
      guarded at 6 GB (sampled every 0.5 s). The stopped attempts and their
      records are kept, and the re-runs are recorded as such, with this
      reason. A run stopped again at 6 GB is recorded as failed for that plot
      and is not re-run.
    - *Correction to A2: Li 2012's labels.* `hmin` sets where trees may
      start, not which rows receive labels. As its arm runs, Li 2012 labels
      ground and low rows too: over the eight plots, 974,144 of the 974,145
      ground rows, 15,072 of the 15,125 other rows below 0.5 m and all
      69,592 rows from 0.5 m to 2 m belong to its instances. Of the 54 rows
      it leaves unlabelled, 53 are the rows the normalised input drops and
      one is a row it was given. 150 of its 586 instances have
      most of their rows below 2 m (1 to 36 per plot). What follows: the
      primary variant excludes rows below 2 m, so those labels do not enter
      it; the instance filter is judged on all rows, so an instance made
      mostly of low rows can pass it; and the sensitivity that keeps rows
      below 2 m counts them. No rule changes.
    - *The ForestFormer3D smoke run* is done once for both studies with the
      rule the Hainan Bawangling comparison declared, which replaces "completes
      with every row kept in order" (item 9): one label per input row, at
      least 0.80 of the instances matched one to one at IoU 0.5 with the
      stored run's, and the instance count within 10% of the stored run's.
      The threshold comes from the agreement between the paper's run and its
      stored repeat (`work/sat_parity/ff3d_baseline.csv`): at least 0.842 of
      the instances matched over the 106 native cells, with counts changed by
      at most 7.0%.
    - *The records.* The runner reads the shared parity record and smoke
      record at their fixed paths under the main checkout
      (`work/sat_parity/`), and this study's plumbing record at
      `<job>/templ_comparison/sat_plumbing.json`. It refuses SegmentAnyTree
      without a passing parity record and plumbing record for the image on
      the machine, and ForestFormer3D without a smoke record that meets the
      rule above. This study's plumbing staging lives in its own files
      (`scripts/templ_sat_plumbing.R`), calling the shared functions without
      changing them.
11. **Rulings of 8 December 2026,** by the protocol's author, after every
    method had run on the eight plots and before anything was scored.
    - *TreeisoNet's first attempts.* On all eight plots they failed in about
      a second, before the method was loaded: the driver, run from this
      branch's checkout, could not import the TreeAIBox checkout it needs
      (`gpu/TreeAIBox`, which is not in git and exists only in the main
      checkout) and stopped with `ModuleNotFoundError`. The method ran on no
      plot, so no outcome existed to choose between: this is a fault of the
      run's environment, not of the method. The fix runs the driver from the
      main checkout's `gpu/`, after checking by SHA-256 that its two files
      (`run_treeisonet_crowns.py` and `treeisonet_export.py`) equal this
      repository's copies and that the TreeAIBox checkout is at its pinned
      commit (`gpu/TreeAIBox.commit`). Each plot was then run once more, and
      those runs stand. The failed attempts are kept, with their cause.
    - *The automatic retry.* During the runs the runner re-ran a GPU method
      once after any failure, which is broader than the rule that a run is
      re-run once only for a fault of the machine. No container run needed
      it; it was triggered only by the TreeisoNet fault above, whose second
      attempts failed in the same way, so no result depends on it. The retry
      is narrowed to faults of the machine or the environment recognised
      before a method produces output: a container that does not start, or
      a command that cannot be found or invoked (exit 125, 126 or 127), a
      kill under the container's memory cap (exit 137 without the runner's
      own time stop), a watchdog
      stop with a recorded peak at or under the estimate (item 8), and a
      staged input that is missing or changed after the attempt. Any other
      failure is recorded and not re-run.
    - *The lock left behind.* The command that stopped the failing
      TreeisoNet runner matched it by name and killed it during 4D15, while
      it held the lock both comparisons share. Both of 4D15's attempts had
      failed with the same import error, and the runner was killed before it
      wrote that plot's receipt. The lock was removed after its process was
      confirmed dead.
