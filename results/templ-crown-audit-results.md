# TEMPL airborne crown labels: reference and coverage audit

TEMPL is a published set of LiDAR point clouds from nine forest inventory
plots in Martell Forest, Indiana, an oak-hickory hardwood stand. For every
inventoried tree it releases the points of that tree in the airborne cloud.
This audit asks whether those per-tree point sets can serve as a reference for
crown masks, the sets of points a segmentation method assigns to each tree.

The audit followed a [protocol](../docs/templ-crown-audit-protocol.md) fixed
and committed (`0322c95`, 7 December 2026, 17:21 UTC) before any cloud, label
or field file was downloaded; one small text file of the release archive, a
directory listing, had been read, as the protocol says. The audit ran no tree
detector and no segmenter and scored nothing. Every count below comes from the
audit's output files under the job directory (`templ_audit/`, named with each
table), unless another source is named. The code was revised after a review;
the section [Changes after the review](#changes-after-the-review) lists what
changed.

The benchmark's sites are conifer and mixed forests in California and
Washington. This is one hardwood forest in Indiana, examined as a crown-mask
reference only. Nothing from it is pooled with the benchmark's sites.

## Terms

- **Label**: the points of one inventoried tree in the airborne cloud, as one
  per-tree file of the release gives them.
- **Core**: the circle of 16 m radius around a plot's centre, the inventory
  plot. **Context**: the 25 m circle to which the release clipped each cloud.
  Distances are horizontal; a distance on the boundary is inside.
- **Reference trees**: inventoried trees that have an airborne label and whose
  field-measured stem position lies in the core.
- **Claimed row**: a point record of the airborne cloud to which at least one
  label point maps.
- **Ambiguous**: a cloud row claimed by two or more labels, or a label point
  that matches no row. The protocol's **ambiguous share** divides them by the
  claimed rows plus the unmatched label points: it is a share of rows, not of
  label points.
- **Canopy**: 2 m or more above ground. The **unlabelled canopy share** of a
  plot is the share of canopy rows in its core that no label claims.

## Summary

- **Release.** The 247 files the audit needs (196,327,114 bytes) were fetched
  one by one and each matched the catalogue's size and the release archive's
  CRC-32 for the same file. The release states no version. The catalogue
  gives the licence as CC BY 4.0; the DOI record's rights field is a
  placeholder, and the publisher's landing page states no licence.
- **Two felled trees.** Plot 4D11 tree 14 (sugar maple, 15.7 cm diameter at
  breast height) and plot 4D12 tree 18 (black oak, 57.8 cm) have field rows
  and drone and backpack labels but no airborne label.
- **Heights.** No height in the release was measured in the field. Every
  height comes from LiDAR. A field-stem analysis with the benchmark's height
  gate is therefore not admitted.
- **Source-point map.** All 631,928 points of the 229 airborne label files
  map to rows of the airborne cloud: 118,807 exactly and 513,121 within at
  most 0.031 mm. No label point is left unmatched. One file repeats two of
  its points. 1,547 cloud rows are claimed by two labels; 1,110 of them are
  shared by plot 4D08's trees 25 and 26.
- **Admission.** Eight plots meet every rule: 4D06, 4D07, 4D09, 4D11,
  4D12, 4D13, 4D14 and 4D15. Together they hold 195 reference trees. Plot
  4D08 fails the 1% limit with 3.2% of its claimed rows ambiguous.
- **Coverage.** In the cores of the seven admitted plots other than 4D06,
  17% to 35% of the canopy rows carry no label. 4D06's share is not
  established: it lies between 23.5% and 52.3% depending on the settings of
  the ground filter. The share rises toward the core's edge, in 4D07 from 17%
  within 8 m of the centre to 53% between 14 and 16 m. Much of it lies near
  the edge, where crowns of trees rooted outside the inventory circle most
  likely reach in; that cause is inferred, not measured. A mask comparison
  can judge predicted crowns only on labelled rows.
- **Field positions.** In every plot the labelled stems, 1 to 2 m above
  ground, lie west of the field positions: by 0.34 m on average, and 0.08 m
  north. The shift does not depend on stem diameter; removing each plot's
  mean shift leaves a median of 0.15 m. No position was moved. With
  tolerances of 0.1 m and 1 m on the core's edge the reference would hold
  228 and 229 trees instead of 226.
- **Inputs.** The released clouds have no ground class and no coordinate
  system recorded in the files. SegmentAnyTree, ForestFormer3D and
  ForestMamba take coordinates only. The canopy-height-model baseline,
  `multichm`, Li 2012 and TreeisoNet need heights above ground, which a user
  must first derive with a ground filter, a step 4D06 shows is not neutral.
- **Training exposure.** The checkpoints of six of the seven learned models
  were published before the airborne flight of 27 March 2026, so its cloud
  and labels cannot be in their training data. ForestMamba's checkpoint has
  no established date; its published training lists do not include TEMPL.

## Mask comparison

On 8 December 2026 a comparison of crown masks on the eight admitted plots
was declared in
[Amendment 1](../docs/templ-crown-audit-protocol.md#amendment-1-crown-mask-comparison)
of the protocol, its open choices decided and corrected the same day; seven
methods then ran on the eight plots, and the comparison was scored once. Its
[results page](templ-mask-comparison-results.md) gives the outcome: pooled
coverage of the 195 labelled trees from 0.293 to 0.784 across the methods,
and the one declared contrast, ForestFormer3D minus SegmentAnyTree, not
separated on these plots (an interval that excludes zero, but six of eight
plots agreeing in sign where seven are needed). The audit's findings are
unchanged, except that the amendment corrects what the summary above and
the [Inputs by method](#inputs-by-method) table say of ForestMamba: its
driver counts heights from the lowest ground row, so it needs a ground
class, which these clouds lack.

## Release inventory

Catalogue facts, each source accessed on 7 December 2026.

| Item | Value | Source |
| --- | --- | --- |
| Dataset | Park et al., *TEMPL: Temperate Forest Multiplatform LiDAR*, Purdue University Research Repository | [doi:10.4231/5DGX-DP81](https://doi.org/10.4231/5DGX-DP81) |
| Published | 24 July 2026 | [landing page](https://purr.lib.purdue.edu/registry/dataset/10_4231_5DGX_DP81); [DataCite record](https://api.datacite.org/dois/10.4231/5dgx-dp81) |
| Version | none stated | DataCite record |
| Licence | CC-BY-4.0 in the catalogue's collection record; DataCite rights: "User must agree with this license. The content will be updated later"; the landing page states no licence | [collection record](https://stac.d2s.org/api/v1/collections/templ); DataCite record; landing page |
| Access | open HTTPS download, no login, request or agreement form | Data-to-Science catalogue |
| Data paper | Park et al., Earth System Science Data Discussions, preprint under review | [doi:10.5194/essd-2026-632](https://doi.org/10.5194/essd-2026-632) |
| Whole release | one archive, 15,636,681,359 bytes served (15,634,053,988 in the collection record), 1,251 entries, last modified 30 September 2026 | archive headers and central directory |

The archive was not downloaded. Its central directory was read by range
requests, and every file the catalogue lists has the same name and size in it.
The release holds no README, no data dictionary and no table of plot centres.
No agreement was accepted on anyone's behalf; the study relies on the CC BY 4.0
licence the distributor states and redistributes nothing.

### Dates

| Data | Date | Source |
| --- | --- | --- |
| Backpack LiDAR, both systems | 16 January 2025, leaf-off | paper, Table 1; catalogue |
| Drone LiDAR | 27 February 2025, leaf-off | paper, Table 1; catalogue |
| Field inventory | summer 2025; the catalogue gives 1 June to 30 September 2025 | paper, Section 3.3; catalogue |
| Airborne LiDAR | 27 March 2026, leaf-off, snow-free | paper, Table 1 and Section 3.1.1; catalogue |

### Files downloaded

Only the airborne cloud, its label files and the field table of each plot.
The drone and backpack clouds, their labels and the tree models were not
fetched. Every file's size, CRC-32 and SHA-256 is pinned in
[templ-release-files.json](../docs/templ-release-files.json).

| Plot | Airborne cloud | Cloud (bytes) | Points | Label files | Labels (bytes) | Field table (bytes) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 4D06 | `4D06.las` | 16,117,613 | 287,776 | 24 | 2,289,239 | 1,049 |
| 4D07 | `4D07.las` | 13,720,309 | 244,967 | 28 | 2,645,109 | 1,218 |
| 4D08 | `4D08.las` | 14,495,069 | 258,802 | 31 | 1,952,502 | 1,336 |
| 4D09 | `4D09.las` | 16,367,261 | 292,234 | 23 | 2,255,939 | 1,019 |
| 4D11 | `4D11.las` | 21,042,981 | 375,729 | 39 | 5,042,199 | 1,713 |
| 4D12 | `4D12.las` | 21,686,309 | 387,217 | 26 | 5,112,895 | 1,174 |
| 4D13 | `4D13.las` | 21,912,885 | 391,263 | 29 | 4,967,718 | 1,267 |
| 4D14 | `4D_14.las` | 20,814,445 | 371,648 | 15 | 3,923,984 | 679 |
| 4D15 | `4D15.las` | 19,158,693 | 342,081 | 14 | 2,811,875 | 634 |
| Total | | 165,315,565 | 2,951,717 | 229 | 31,001,460 | 10,089 |

The cloud of 4D14 alone is named `4D_14.las` and dated 25 September 2026 in
the archive; the others are dated 22 July 2026. The point total equals the
paper's Table 1.

## Identifiers and felled trees

A tree joins across platforms when its plot matches and the number in its
file name equals the field table's `tree_tag`. Platform membership is read
from the archive's file list (`inventory_join.csv`).

| Plot | Field rows | Airborne | Drone | Backpack (BP-HDL32) | Backpack (Hovermap) | Tree models | Felled |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 24 | 24 | 24 | 24 | 0 | 24 | 0 |
| 4D07 | 28 | 28 | 28 | 28 | 28 | 28 | 0 |
| 4D08 | 31 | 31 | 31 | 31 | 0 | 31 | 0 |
| 4D09 | 23 | 23 | 23 | 23 | 23 | 23 | 0 |
| 4D11 | 40 | 39 | 40 | 40 | 40 | 40 | 1 |
| 4D12 | 27 | 26 | 27 | 27 | 27 | 27 | 1 |
| 4D13 | 29 | 29 | 29 | 29 | 0 | 29 | 0 |
| 4D14 | 15 | 15 | 15 | 15 | 15 | 15 | 0 |
| 4D15 | 14 | 14 | 14 | 14 | 14 | 14 | 0 |
| Total | 231 | 229 | 231 | 231 | 147 | 231 | 2 |

Every file joins a field row and every field row joins at least the drone,
backpack and tree-model files. The two trees without an airborne file are the
two the paper says were felled between the backpack and drone surveys and
the airborne flight:

| Plot | Tree | Species | Diameter at breast height (cm) |
| --- | ---: | --- | ---: |
| 4D11 | 14 | sugar maple (SUM) | 15.7 |
| 4D12 | 18 | black oak (BLO) | 57.8 |

Two pairs of field rows share identical coordinates: 4D06 trees 1 and 2
(both white oak) and 4D07 trees 2 and 3 (both bitternut hickory). Each tree
has its own airborne label. Two trees fall at or below the inventory's stated
threshold of 12.7 cm: 4D06 tree 16 (12.7 cm) and 4D08 tree 21 (12.5 cm).

### Where each attribute comes from

| Attribute | Measured in the field | Source |
| --- | --- | --- |
| Plot and tree identifiers | yes | field tables; paper 3.5 |
| Diameter at breast height | yes: tape at 1.37 m, outside bark | paper 3.3 |
| Species, with snags (dead standing trees) as a class | yes | paper 3.3 and Table 3 |
| Stem position (X, Y) | yes: distance and azimuth from the plot centre | paper 3.3 |
| Plot centre | no: targets measured on drone orthophotos, not released | paper 2.1 |
| Airborne labels | no: transferred from backpack segments, corrected by hand | paper 3.2.2 |
| Drone and backpack labels | no: segmented or transferred, corrected by hand | paper 3.2 |
| Tree height, volume, stem length, surface area, model diameter | no: SmartQSM structure models of the backpack tree clouds | paper 3.4 |
| Tree height in the field tables | absent | field-table columns; paper 3.3 |

## Plot geometry

The release has no table of plot centres, so each centre is the midpoint of
the airborne cloud's X and Y ranges (protocol, Scoring geometry). Both
declared checks pass on every plot (`plots.csv`). The farthest point of each
cloud lies 25.00 to 25.01 m from its centre, within the 25.05 m allowed, and
the centre of the drone item's catalogue bounding box lies 1.0 to 9.3 mm away.
Between 5 and 109 points per plot (394 in all) lie up to 0.01 m beyond 25 m;
they are counted and kept.

The checks show that each clip is a disc around its declared centre and that
the drone and airborne boxes agree. The second check could already be settled
from the catalogue records of the drone and airborne items, which were read
before the protocol was committed; only the first rests on the downloaded
clouds. Neither tests whether the field coordinates share the cloud's frame;
that is examined under
[Field positions against the cloud](#field-positions-against-the-cloud).

The paper gives a plot radius of 16 m (804.25 m²) and a clip radius of 25 m;
the audit used both unchanged. Of the 229 labelled trees, three have a field
position outside the core and are labelled but not in the reference: 4D13
trees 5 (16.02 m from the centre) and 6 (16.08 m), just outside, and 4D15
tree 8, 0.93 m outside (16.93 m). That leaves 226 reference trees, 9 of them
snags.

## Source-point map

Every point of every airborne label file was mapped to rows of the cloud.
Label points with an identical row at the file's precision match exactly;
the rest take the nearest row within 1 mm (protocol, Source-point map).

The label files are written with 6 decimals (70 files) or 8 (159 files); the
cloud stores 5 (a scale of 0.00001 m). Every point of the 6-decimal files
equals a stored value. Points of the 8-decimal files differ from the stored
values by at most 0.031 mm in 3-D, so none of them is identical and all go to
the nearest-neighbour step. No two cloud rows share their coordinates and no
label point is unmatched. Most files hold three columns per line; 11 of the
8-decimal files hold 6 to 37, of which only the first three (X, Y, Z) were
read. No line was skipped.

One file, `4D12_24.xyz`, repeats two of its points exactly; each repeat lands
on the row its first copy maps to. So 4D12's 105,818 label points are the
105,574 rows claimed by one label, plus twice the 121 rows claimed by two,
plus the 2 repeats (`plots.csv`, `trees.csv`, column `n_duplicate_points`).

| Plot | Cloud points | Within 25 m | Label points | Repeated | Exact | Nearest | Rows, one label | Rows, two labels | Ambiguous share of claimed rows | Unlabelled, below 2 m | Unlabelled, 2 m and above |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 287,776 | 287,740 | 49,869 | 0 | 947 | 48,922 | 49,869 | 0 | 0.000% | 62,303 | 175,604 |
| 4D07 | 244,967 | 244,940 | 44,796 | 0 | 11,501 | 33,295 | 44,454 | 171 | 0.383% | 118,724 | 81,618 |
| 4D08 | 258,802 | 258,762 | 37,084 | 0 | 29,869 | 7,215 | 34,762 | 1,161 | 3.232% | 115,927 | 106,952 |
| 4D09 | 292,234 | 292,229 | 49,764 | 0 | 6,641 | 43,123 | 49,764 | 0 | 0.000% | 130,502 | 111,968 |
| 4D11 | 375,729 | 375,620 | 100,880 | 0 | 8,491 | 92,389 | 100,710 | 85 | 0.084% | 118,111 | 156,823 |
| 4D12 | 387,217 | 387,132 | 105,818 | 2 | 12,438 | 93,380 | 105,574 | 121 | 0.114% | 124,859 | 156,663 |
| 4D13 | 391,263 | 391,219 | 111,373 | 0 | 31,088 | 80,285 | 111,373 | 0 | 0.000% | 125,570 | 154,320 |
| 4D14 | 371,648 | 371,629 | 69,824 | 0 | 5,023 | 64,801 | 69,806 | 9 | 0.013% | 136,886 | 164,947 |
| 4D15 | 342,081 | 342,052 | 62,520 | 0 | 12,809 | 49,711 | 62,520 | 0 | 0.000% | 143,045 | 136,516 |

No row is claimed by three or more labels. The counts of rows cover every row
of the cloud, including the 394 that lie up to 0.01 m beyond 25 m. Unlabelled
rows by height band exclude no row: the clouds hold no noise class and no
withheld flag. The height bands use the declared ground surface, which is
misplaced in 4D06 (see [Heights above ground](#heights-above-ground)).

**Ties.** A label point equally near two rows stays unmatched. Distances are
computed in grid units relative to the header offset, so each carries at most
about 5e-10 m of rounding error, and two distances within 1e-8 m count as a
tie. No result depends on this rule: no second row lies within 1 mm of any
nearest-neighbour match. The column `min_second_dist_m` of `plots.csv` gives
the distance to the closest second row among the cells searched, which reach
at least 1 mm around each point. It is empty in seven of the nine plots,
because no second row lies in those cells; in 4D12 the closest is 1.003 mm
away and in 4D13 2.226 mm.

The shared rows sit in 25 trees of five plots. In 4D08, trees 25 (black oak,
27.1 cm) and 26 (sugar maple, 24.2 cm), whose stems are 2.1 m apart, share
1,110 rows: more than two thirds (69%) of tree 26's 1,604 labelled rows are
also in tree 25's file (`shared_pairs.csv`, `trees.csv`). The paper describes
a transfer that gives each airborne point to one backpack tree; these
duplicates were not explained by it.

### How the ambiguous share is defined

The protocol's share counts rows. Other definitions read differently
(`ambiguity_definitions.csv`); none changes admission, which follows the
protocol:

| Plot | Claimed rows (protocol) | Label points | All cloud rows | Reference trees with more than 1% of their rows shared | Pair sharing most rows | Claimed rows without that pair |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| 4D06 | 0.000% | 0.00% | 0.000% | 0 | - | 0.000% |
| 4D07 | 0.383% | 0.76% | 0.070% | 3 | 8 and 12 (76) | 0.213% |
| 4D08 | 3.232% | 6.26% | 0.449% | 3 | 25 and 26 (1,110) | 0.142% |
| 4D09 | 0.000% | 0.00% | 0.000% | 0 | - | 0.000% |
| 4D11 | 0.084% | 0.17% | 0.023% | 2 | 8 and 15 (34) | 0.051% |
| 4D12 | 0.114% | 0.23% | 0.031% | 1 | 23 and 24 (111) | 0.009% |
| 4D13 | 0.000% | 0.00% | 0.000% | 0 | - | 0.000% |
| 4D14 | 0.013% | 0.03% | 0.002% | 0 | 1 and 2 (9) | 0.000% |
| 4D15 | 0.000% | 0.00% | 0.000% | 0 | - | 0.000% |

Counted per label point, a shared row counts once for each label, so 4D07
reads 0.76% and 4D08 6.3%; the admission does not change. Counted over all
cloud rows, 4D08 would pass at 0.45%. A rule per tree, that no reference tree
have more than 1% of its rows shared, would fail 4D07, 4D08, 4D11 and 4D12
and leave five admitted plots, below the six-plot floor. Without the one pair
of trees 25 and 26, 4D08's share would be 0.14%. Most of the ambiguity is
therefore one pair, while a few rows are shared in five plots; a later
comparison should handle shared rows tree by tree rather than through one
plot-level share.

## Reference and coverage

Densities count every return, and first returns (return number 1), inside
the core (`plots.csv`). Canopy rows use the declared ground surface.

| Plot | Reference trees (snags) | Their labelled rows | Share outside the core | Density, all returns (per m²) | Density, first returns (per m²) | Canopy rows in core | Labelled by a reference tree | Unlabelled canopy share |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 24 (0) | 49,869 | 8.1% | 148.2 | 43.8 | 95,475 | 45,589 | 52.3% (not established) |
| 4D07 | 28 (0) | 44,454 | 15.7% | 124.3 | 24.8 | 51,934 | 36,259 | 29.9% |
| 4D08 | 31 (5) | 34,762 | 11.5% | 127.5 | 29.3 | 54,879 | 29,550 | 44.0% |
| 4D09 | 23 (1) | 49,764 | 18.2% | 142.0 | 42.3 | 59,484 | 39,405 | 33.8% |
| 4D11 | 39 (2) | 100,710 | 11.7% | 190.2 | 57.7 | 103,576 | 84,959 | 18.0% |
| 4D12 | 26 (1) | 105,574 | 18.9% | 194.2 | 60.1 | 103,471 | 83,764 | 18.9% |
| 4D13 | 27 (0) | 107,864 | 12.0% | 204.2 | 60.7 | 110,708 | 91,533 | 16.9% |
| 4D14 | 15 (0) | 69,806 | 12.3% | 185.9 | 57.5 | 92,905 | 60,209 | 35.2% |
| 4D15 | 13 (0) | 59,885 | 9.4% | 176.2 | 60.5 | 82,649 | 53,420 | 35.3% |

The share outside the core is the part of the reference trees' labelled rows
that lies beyond 16 m: crowns that cross the core's edge keep all their
points, as declared. The remaining canopy rows of the core are claimed by two
labels (171, 1,161, 14 and 121 rows in 4D07, 4D08, 4D11 and 4D12) or by the
three trees rooted outside the core (421 rows in 4D13, 63 in 4D15).

The airborne density in the cores, 124 to 204 returns and 25 to 61 first
returns per m², is 7 to 11 times the all-return density and 2.5 to 6 times the
first-return density of the benchmark's native NEON clips (medians of 17.9 and
9.8 per m², from the [detector table](detector-table.md)).

### Why canopy rows are unlabelled

The unlabelled share rises steeply from the centre to the core's edge, and
beyond it (`rings.csv`, declared ground; rings are closed on their outer
edge):

| Plot | 0-8 m | 8-12 m | 12-14 m | 14-16 m | 16-20 m | 20-25.05 m |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 50.2% | 47.1% | 52.2% | 63.9% | 91.4% | 99.9% |
| 4D06, slope smoothing | 11.8% | 13.5% | 28.3% | 47.4% | 87.6% | 99.9% |
| 4D07 | 17.3% | 22.1% | 28.0% | 52.9% | 81.0% | 97.3% |
| 4D08 | 30.2% | 37.9% | 50.2% | 66.1% | 90.2% | 99.0% |
| 4D09 | 12.0% | 30.9% | 40.4% | 44.4% | 78.1% | 98.9% |
| 4D11 | 12.5% | 12.0% | 19.5% | 31.4% | 77.3% | 99.4% |
| 4D12 | 11.2% | 13.4% | 19.4% | 32.5% | 71.2% | 97.1% |
| 4D13 | 15.0% | 16.1% | 12.7% | 24.0% | 75.0% | 98.8% |
| 4D14 | 19.0% | 20.2% | 38.5% | 64.0% | 87.0% | 99.3% |
| 4D15 | 31.8% | 28.6% | 30.2% | 52.6% | 85.0% | 98.5% |

The 4D06 row with slope smoothing uses the ground surface that passes the
ground check there (see [Heights above ground](#heights-above-ground)). The
0-8 m column is also the share inside an inner radius of 8 m.

Three causes leave canopy rows unlabelled:

- **Trees rooted outside the core, most likely.** The inventory covers
  trees rooted in the plot circle, and only inventoried trees are labelled,
  so crowns of trees rooted outside it that reach in are unlabelled. Between
  16 and 20 m, where only three inventoried trees are rooted (4D13 trees 5
  and 6, 4D15 tree 8), 71% to 90% of the canopy rows are unlabelled in the
  eight plots other than 4D06. Inside the core the share rises toward the
  edge: in 4D07 from 17% within 8 m to 53% between 14 and 16 m, in 4D14 from
  19% to 64% and in 4D09 from 12% to 44%. The ring from 12 to 16 m is 44% of
  the core's area and holds 51% to 70% of its unlabelled canopy rows in the
  seven admitted plots other than 4D06. This cause is inferred from the
  gradient, not measured. By a rough split, which counts as edge-related only
  the excess of each ring beyond 8 m over the plot's share within 8 m, the
  edge accounts for 14% to 65% of a plot's unlabelled canopy rows in those
  seven plots. Both figures are computed from the counts in `rings.csv`.
- **Small trees.** Trees under 12.7 cm in diameter are not inventoried, so
  their crowns are unlabelled anywhere in the core.
- **Points the transfer left out.** The labels kept only airborne points
  within fixed horizontal distances of a backpack tree, and were then
  corrected by hand.

Within 8 m of the centre, where crowns from outside the circle reach least,
11% to 32% of the canopy rows stay unlabelled in the seven admitted plots
other than 4D06 (12% in 4D06 with slope smoothing). For a mask comparison
this means: predicted crowns can be judged only on labelled rows; near the
core's edge much of the unlabelled canopy probably belongs to uninventoried
trees, and a predicted crown over it is neither right nor wrong; and
restricting a
comparison to an inner circle would lower that unjudged share at the cost of
fewer reference trees. Which of these a comparison uses would have to be
declared in its own amendment.

## Heights above ground

No cloud holds a ground class: every point is class 0 (never classified) or
class 1 (unclassified). As the protocol prescribes for that case, ground was
classified with lidR's cloth simulation filter at its default settings: no
argument is passed to `csf()` or `classify_ground()`, whose default
`last_returns = TRUE` uses last returns only. Heights were taken from a
triangulation of those ground points, computed on a copy of each cloud with
coordinates rounded to 1 mm, which moves each coordinate by at most 0.5 mm and
a point by at most 0.87 mm in 3-D; the largest move in these clouds was
0.43 mm. Neither the filter nor `normalize_height()` raised a warning in any
plot or setting (`ground_settings.csv`).

For each field stem the audit took the lowest height above ground of any
point within 0.5 m. With a surface that follows the terrain this is about
0 m. It is 0.00 m (median) on every plot but 4D06. Three other settings of the
filter were run as sensitivities, not as the declared method
(`ground_settings.csv`):

| 4D06 setting | Ground points | Lowest height near stems, median (m) | Stems more than 0.5 m above ground | Reference trees with a stem slice | Unlabelled canopy share |
| --- | ---: | ---: | --- | ---: | ---: |
| Declared (lidR's defaults) | 28,897 | 3.23 | 20 of 24 | 6 | 52.3% |
| `last_returns = FALSE` | 29,648 | 3.06 | 20 of 24 | 8 | 50.7% |
| Slope smoothing | 123,440 | -0.01 | 0 of 24 | 23 | 23.5% |
| Slope smoothing, `last_returns = FALSE` | 45,616 | 0.19 | 8 of 24 | 21 | 26.1% |

The other eight plots have 110,296 to 126,067 ground points under the
declared run, and their unlabelled canopy share moves by at most 0.2
percentage points across the four settings. In 4D06 only slope smoothing with
lidR's default `last_returns` gives a ground surface that passes the check;
slope smoothing with `last_returns = FALSE`, which the first version of this
report used as its sensitivity, is itself misplaced, with about a third of
the ground points of the passing setting and 8 stems more than 0.5 m above
it. 4D06's unlabelled canopy
share is therefore not established: it lies between about 23.5% and 52.3%
depending on the filter's settings. Its stem slices and height bands under
the declared surface are unreliable for the same reason. Admission does not
depend on heights.

Relief alone does not explain the failure. The declared ground points of 4D09
span 11.8 m of elevation (2nd to 98th percentile), and the filter followed
them: the median stem sits 0.00 m above the surface and the highest 0.54 m,
one of 23 more than 0.5 m.
4D06's ground points span 4.9 m under the declared run and 8.0 m with slope
smoothing.

## Field positions against the cloud

For each reference tree with at least three labelled rows between 1 and 2 m
above ground, its stem slice, the audit took the median position of those
rows and compared it with the tree's field position. With the declared ground
this covers 198 of the 226 reference trees (6 of 24 in 4D06). One tree is
left out of the shift below because its offset exceeds 2 m: 4D11 tree 15,
discussed at the end of this section.

| Plot | Ground | Trees | Mean dx (m) | Mean dy (m) | SD dx (m) | SD dy (m) | Median offset (m) | Median residual (m) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | declared | 6 | -0.20 | +0.08 | 0.07 | 0.21 | 0.28 | 0.19 |
| 4D07 | declared | 26 | -0.30 | -0.02 | 0.07 | 0.18 | 0.33 | 0.15 |
| 4D08 | declared | 27 | -0.45 | +0.21 | 0.07 | 0.13 | 0.51 | 0.12 |
| 4D09 | declared | 22 | -0.44 | +0.02 | 0.22 | 0.20 | 0.51 | 0.23 |
| 4D11 | declared | 37 | -0.36 | +0.03 | 0.14 | 0.12 | 0.37 | 0.10 |
| 4D12 | declared | 26 | -0.29 | +0.06 | 0.09 | 0.19 | 0.34 | 0.16 |
| 4D13 | declared | 26 | -0.37 | +0.13 | 0.23 | 0.23 | 0.39 | 0.17 |
| 4D14 | declared | 15 | -0.20 | +0.12 | 0.08 | 0.14 | 0.31 | 0.15 |
| 4D15 | declared | 12 | -0.24 | +0.20 | 0.06 | 0.19 | 0.35 | 0.15 |
| All | declared | 197 | -0.34 | +0.08 | 0.16 | 0.19 | 0.36 | 0.15 |
| 4D06 | slope smoothing | 23 | -0.27 | +0.12 | 0.18 | 0.17 | 0.26 | 0.17 |
| All | slope smoothing in all plots | 214 | -0.34 | +0.09 | 0.16 | 0.18 | 0.36 | 0.15 |

Here dx and dy are the stem slice minus the field position, east and north;
the residual of a tree is its distance from its own plot's mean offset
(`stem_shift.csv`). In every plot the labelled stems lie west of the field
positions, by 0.20 to 0.45 m on average, and in all but 4D07 slightly north.
The shift does not depend on stem diameter: with plot effects, dx changes by
-0.0007 m per cm of diameter (standard error 0.0006, p = 0.22) and dy by
+0.0002 m per cm (p = 0.81), over 197 trees (`stem_shift_dbh.csv`). Removing
each plot's mean leaves a median residual of 0.15 m. Most of the typical
offset of 0.36 m is therefore a shift shared by the trees of a plot, and
about 0.15 m varies from tree to tree. Whether the shift lies in the field
positions, the plot centres or the labels was not established.

The study takes the positions as published and moves none. Core membership
is sensitive to them, as these labelled sensitivities show
(`core_sensitivity.csv`, `stem_offsets.csv`):

| Plot | Declared | Edge widened by 0.1 m | Edge widened by 1 m | By stem slice, declared ground | By stem slice, slope smoothing |
| --- | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 24 | 24 | 24 | 24 | 23 (tree 21 leaves) |
| 4D07 | 28 | 28 | 28 | 28 | 28 |
| 4D08 | 31 | 31 | 31 | 30 (tree 28 leaves) | 30 (tree 28 leaves) |
| 4D09 | 23 | 23 | 23 | 22 (tree 26 leaves) | 22 (tree 26 leaves) |
| 4D11 | 39 | 39 | 39 | 39 | 39 |
| 4D12 | 26 | 26 | 26 | 25 (tree 23 leaves) | 25 (tree 23 leaves) |
| 4D13 | 27 | 29 | 29 | 29 (trees 5 and 6 enter) | 29 (trees 5 and 6 enter) |
| 4D14 | 15 | 15 | 15 | 15 | 15 |
| 4D15 | 13 | 13 | 14 | 13 | 13 |
| Total | 226 | 228 | 229 | 225 | 224 |

By stem slice, a labelled tree belongs to the core when the median position
of its stem slice lies within 16 m; a tree without a stem slice keeps its
field-based membership. 4D13 trees 5 and 6 then lie inside (15.88 and
15.91 m), and four reference trees lie beyond 16 m once 4D06's ground passes
its check: 4D06 tree 21 (16.20 m), 4D08 tree 28 (16.31 m), 4D09 tree 26
(16.41 m) and 4D12 tree 23 (16.50 m). In 4D06 the column by stem slice with
the declared ground rests on only 6 of its 24 reference trees; the other 18
keep their field-based membership. No plot's admission changes under any of
these.

**4D11 tree 15** (sugar maple, 16.3 cm) is the one tree with a large offset:
12.13 m. Its label claims 1,832 rows (1,747 alone, 85 shared with four
neighbours) and spreads 16.5 m from south to north and 6.2 m from west to
east. Half of its own rows lie below 1.1 m above ground and the highest at
8.4 m (`trees.csv`). A stem lying on the ground would look like this; whether
the tree fell or broke was not checked. It stays in the reference under the
declared rules. The only other offset above 1 m is 4D13 tree 21 (white oak,
45.8 cm) at 1.34 m.

## Inputs by method

The nine clouds share their format (`cloud_attributes.csv`): LAS 1.4, point
format 6, scale 0.00001 m, return numbers up to 10 and numbers of returns up
to 11, intensity (18 to 145), GPS time, and nine extra attributes (echo range,
amplitude, reflectance, deviation, scan line and facet among them). The point
class attribute among the extras equals the classification on every point.
No file records a coordinate system: the header's flag for a WKT coordinate
system is set, but the only variable-length record is the extra-bytes
description (`LASF_Spec`, record 4), and there is no extended record. The
catalogue and the paper give NAD83(2011) / UTM zone 16N (EPSG:6345) with
heights above the GRS 1980 ellipsoid. The heights are not above ground. Each
plot's cloud is the full 25 m disc, not only the labelled trees: 72% to 86% of
its points carry no label.

The benchmark's own drivers read frozen clips whose ground is classified. The
canopy-height-model baseline, `multichm`, Li 2012 and TreeisoNet read the clip
normalized to heights above ground; SegmentAnyTree, ForestFormer3D and
ForestMamba read the raw clip with its ground class and convert the heights of
their tree tops with the clip's terrain raster. A mask comparison needs no
tree-top height, so the table states what each method would need from these
clouds for such a comparison, and whether the release provides it.

| Method | Inputs a mask comparison on these clouds would need | Present in the release |
| --- | --- | --- |
| Canopy-height-model baseline (CHM-VWF, lasR) | full cloud, heights above ground, first returns | no: no ground class |
| `multichm` (lidRplugins) | full cloud, heights above ground | no: no ground class |
| Li 2012 (lidR) | full cloud, heights above ground | no: no ground class |
| SegmentAnyTree | full cloud, coordinates | yes |
| ForestFormer3D | full cloud, coordinates | yes |
| TreeisoNet (TreeAIBox ALS models) | full cloud, heights above ground | no: no ground class |
| ForestMamba | full cloud, coordinates | yes |

The four methods marked "no" could run after a user adds a ground
classification, as this audit did for its height bands. That step is a
processing choice the release does not make, and 4D06 shows that it is not
neutral. The coordinate system has to be assigned from the documentation.
None of the methods was run.

## Training exposure

Each checkpoint in [model-provenance.json](../docs/model-provenance.json),
and ForestMamba's, which the benchmark also runs, was checked against two
scopes: TEMPL's airborne cloud and labels (flown 27 March 2026, released
24 July 2026), and other TEMPL or Martell Forest data (backpack 16 January
2025, drone 27 February 2025, and any earlier survey of the forest).
"Excluded by date" means the checkpoint was published before the data were
acquired. "Not listed" means its published training data are named and
neither TEMPL nor Martell Forest is among them, which does not prove it never
saw them. "Could not be established" means no training list or no checkpoint
date was found.

| Checkpoint | Published | Training data as published | TEMPL airborne cloud and labels | Other TEMPL or Martell Forest data |
| --- | --- | --- | --- | --- |
| ForestFormer3D `epoch_3000_fix.pth` | 5 August 2025, [Zenodo 16742708](https://zenodo.org/records/16742708) | FOR-instanceV2; the training list at the pinned commit names 47 scenes from CULS, NIBIO, NIBIO2, RMIT, SCION, TUWIEN and Yuchen | excluded by date | not listed |
| SegmentAnyTree `PointGroup-PAPER.pt` | 2 September 2024, the only commit to the file ([a74cb70](https://github.com/SmartForest-no/SegmentAnyTree/commits/a3561ed8447bbb7938f059ba65a3e9c97d6e2ee9/model_file/PointGroup-PAPER.pt)) | FOR-instance drone scans of five countries, Norwegian mobile scans and sparsified copies ([paper](https://arxiv.org/abs/2401.15739)) | excluded by date | excluded by date for TEMPL; not listed for other surveys |
| TreeisoNet `als_treeloc.pth`, `als_treeoff.pth` | 15 June 2025, upload of the [TreeAIBox v1.0](https://github.com/NRCan/TreeAIBox/releases/tag/v1.0) assets whose SHA-256 equals the pinned files | drone scans of reclaimed wellsites near Grande Prairie, Alberta, as the [detector table](detector-table.md) records from the TreeAIBox models; no training list for these exact files was found, and the detector table links them to that description by their names | excluded by date | could not be established |
| ForestMamba `v6_epoch_1500_fix.pth` | could not be established; the [repository](https://github.com/thanhhff/ForestMamba) was created on 3 June 2026 and the pinned commit is dated 16 August 2026 | FOR-instanceV2; the training list at the pinned commit names 97 scenes, the 47 above and 50 BlueCat subsets | not listed (the date does not exclude it) | not listed |
| SAM 2 `sam2_hiera_large.pt` (SAM2Point) | 28 July 2024, the file's last-modified date on its download server (response headers saved with the job's sources) | SA-1B images and SA-V videos | excluded by date | excluded by date for TEMPL; could not be established for other images of the forest, since neither set lists locations |
| DeepForest `weecology/deepforest-tree`, revision `cc21436` | 20 September 2024, the [revision's commit](https://huggingface.co/weecology/deepforest-tree/commit/cc21436bc5d572dde8ff5f93c1e71a32f563cace) | NEON camera images; NEON has no site in Indiana (81 sites in the [NEON site list](https://data.neonscience.org/api/v0/sites)) | excluded by date | excluded by date for TEMPL; not listed for other surveys |
| Detectree2 `250312_flexi.pth` | 11 July 2025, [Zenodo 15863800](https://zenodo.org/records/15863800) | Harapan, Danum, Paracou, Sepilok and Cambridge, as the record lists | excluded by date | not listed |

All sources were accessed on 7 December 2026; the training-data descriptions
of SegmentAnyTree and TreeisoNet are taken from the
[detector table](detector-table.md), checked on 5 October 2026, and the
[checkpoint-overlap study](fgiemit-checkpoint-overlap-results.md). The
training lists searched are the committed split lists of ForestFormer3D at
`6a75c37` and of ForestMamba at `f0c5239`; neither names a United States
source. As the checkpoint-overlap study found, a list of scene names is not
an exhaustive record of a checkpoint's training, so "not listed" stays short
of proof. TEMPL releases no images, so the three image models could not run
on it in any case.

## Field-stem analysis

The benchmark's stem matcher accepts a detection only between half a stem's
field height and 8 m above it, so it needs heights measured independently of
the LiDAR. The TEMPL field tables carry diameter, species and position but no
height, and the release's only heights come from structure models fitted to
the backpack tree clouds. A field-stem analysis is not admitted.

## Admission

| Plot | Ambiguous share of claimed rows at most 1% | At least six reference trees | Centre checks | Admitted |
| --- | --- | --- | --- | --- |
| 4D06 | yes (0.000%) | yes (24) | yes | yes |
| 4D07 | yes (0.383%) | yes (28) | yes | yes |
| 4D08 | no (3.232%) | yes (31) | yes | no |
| 4D09 | yes (0.000%) | yes (23) | yes | yes |
| 4D11 | yes (0.084%) | yes (39) | yes | yes |
| 4D12 | yes (0.114%) | yes (26) | yes | yes |
| 4D13 | yes (0.000%) | yes (27) | yes | yes |
| 4D14 | yes (0.013%) | yes (15) | yes | yes |
| 4D15 | yes (0.000%) | yes (13) | yes | yes |

Eight plots are admitted, with 195 reference trees. The protocol sets six
admitted plots as the least on which a later mask comparison would be run, so
this audit does not rule one out. A comparison would need its own amendment
to the protocol, fixed before any method is run.

## What one forest and nine plots can and cannot establish

They can establish that the airborne labels are a consistent point-level
reference on eight plots: every labelled point is a row of the released
cloud, at most 0.4% of a plot's claimed rows are ambiguous, and 195
inventoried trees are rooted in the cores. Two qualifications attach to it:
the label of 4D11 tree 15 lies mostly on the ground, and in every plot the
field positions sit east of the labelled stems, by 0.34 m on average (0.20 to
0.45 m by plot). A later comparison
on these plots could measure how well a method's crowns match the labelled
rows of those trees, whether it splits or merges them, and how that differs
between methods given the same cloud.

They cannot establish:

- **Commission over the canopy.** In the cores of the seven admitted plots
  other than 4D06, 17% to 35% of the canopy rows carry no label, much of it
  near the core's edge, where crowns of trees rooted outside the circle most
  likely reach in; 4D06's share is not established. A predicted crown over
  those rows cannot be judged; only agreement on the labelled rows can be
  measured.
- **Anything beyond one stand.** The nine plots lie about 80 m apart in one
  management compartment of one forest. They are not independent samples of
  hardwood forests, and eight plots give wide intervals for any plot-level
  resampling.
- **Anything about the benchmark's forests.** These are leaf-off broadleaf
  crowns, branches without foliage, at 7 to 11 times the benchmark's native
  all-return density. No result here transfers to the leaf-on or evergreen
  conifer and mixed forests of California and Washington, and nothing is
  pooled with them.
- **Independent truth.** The labels were transferred from backpack segments
  by fixed horizontal distances and corrected by hand. Agreement with them is
  agreement with that processing, not with a field delineation of crowns.
- **Stem detection.** No height was measured in the field, so the benchmark's
  height-gated stem matching cannot be applied.
- **Small trees.** Trees under 12.7 cm in diameter are not inventoried and
  their points are unlabelled.
- **Methods that need heights above ground,** as released: they depend on a
  ground classification the user must add, and 4D06 shows that choice changes
  the result.

## Deviations from the protocol

- **Height computation.** lidR's triangulation stopped on the release's
  0.00001 m coordinate scale ("xy coordinates were not converted to
  integer"). Heights were therefore computed on a copy of each cloud with
  coordinates rounded to 1 mm, as described under
  [Heights above ground](#heights-above-ground). The map, the distances and
  every count use the stored coordinates.
- **Added outputs, not declared.** The ground check under the field stems;
  the height-dependent counts under three other settings of the cloth filter
  (`ground_settings.csv`, `rings.csv`); the unlabelled share by ring; the
  shift from field positions to stem slices and its dependence on diameter;
  core membership with tolerances and by stem slice; the ambiguous share under
  other definitions and the pairs of trees that share rows; repeated points
  per file; each label's extent and lowest, median and highest point; the
  largest match distance and the distance to the second-nearest row; the
  count of field rows that share a position; and the header's WKT flag and
  records. They are descriptive and change no rule or declared value.

## Changes after the review

The first version ran the cloth filter with `last_returns = FALSE`, against
the protocol's default settings; the declared run now passes no argument.
Every value that depends on heights changed (`plots.csv`): 4D06's unlabelled
canopy share from 50.7% to 52.3%, 4D09's from 33.6% to 33.8% and the others'
by at most 0.01 percentage points; the unlabelled rows by height band; 4D06's
stem slices from 8 to 6 trees; and its ground check from 3.06 m to 3.23 m
(median).

The map's tie tolerance was 1e-12 m, below the rounding error of distances
computed from projected coordinates. Distances are now computed in grid units
relative to the header offset, with a tolerance first of 1e-9 m and then, for
headroom, of 1e-8 m. No match changed (every tree's exact, nearest and
claimed-row counts are identical), and the largest match distance moved by
less than 1e-9 m. Repeated points in label files are now counted. The
admission did not change: the same eight plots.

## Not checked

- The drone and backpack clouds, their labels and the tree models were not
  downloaded; the platform join rests on file names in the archive's listing,
  and no structure-model height was read.
- Whether the flight was leaf-off and snow-free, and the vertical datum, are
  taken from the paper; the files do not record them.
- Whether 4D11 tree 15 fell or broke, and why 4D08's trees 25 and 26 share
  rows, were not checked against the drone or backpack data.
- Whether the field coordinates share the cloud's frame was examined only
  through the stem-slice shift; whether the shift lies in the field
  positions, the plot centres or the labels was not established.
- No detector, segmenter or learned model was run, and nothing was scored.

## Reproduce

From the repository root, with the job directory as `CLAUDE_JOB_DIR`:

```sh
Rscript scripts/download_external_templ.R      # 247 files, checked against the pinned list
Rscript scripts/audit_templ_reference.R        # writes $CLAUDE_JOB_DIR/templ_audit
```

The download writes the files to `$CLAUDE_JOB_DIR/external/templ/raw`, with
the archive's listing and the catalogue's items beside them; the audit checks
every file against [templ-release-files.json](../docs/templ-release-files.json)
before reading it, and renders this report's tables to `report_tables.md`.
`download_external_templ.R PIN=<json>` rebuilds the pinned list from the
catalogue and the archive. The audit runs lidR on one thread and takes about
two minutes. The library is [templ_lib.R](../scripts/templ_lib.R); its unit
tests are in `tests/testthat/test-templ-audit.R`.
