# UC Santa Cruz Forest Ecology Research Plot: preflight results

Checked on 7 December 2026. This preflight asks whether the published stem
census of the UC Santa Cruz Forest Ecology Research Plot, paired with the
two public USGS 3DEP flights over it, can become a reference site for
redwood and mixed-evergreen forest. It follows the
[preflight protocol](../docs/ucsc-plot-preflight-protocol.md), which was
committed at 17:04 UTC on 7 December 2026, before any stem was counted
against a gate and before any density was measured. It is score-blind: no
detector was run, no stem was matched and nothing was scored.

**Decision: no-go.** Criterion (a) fails: neither of the two sources that
could be read, the data description and the 2024 methods paper it cites,
states a positional accuracy for the stem coordinates. The 2010 paper it
also cites, which describes how the plot was set up, could not be read. The
other three criteria hold: both flights cover the plot and its buffer, all
81 scoring cells hold at least six reference stems in both populations, and
the census nearest the 2020 flight lies within four years of it. No clip
was frozen and no detector was run. The plot is not part of the benchmark's
reference.

The other findings matter for any later attempt:

- **The published UTM positions are the plot grid turned about one corner.**
  The package's UTM coordinates are its plot coordinates, in metres east
  and north of the plot's south-west corner, rotated by 14.667° about the
  published position of that corner. Rounding to 1 cm explains every
  residual, and no projection scale was applied. They are not an
  independent survey of each stem, so their accuracy against the ground is
  that of the corner, of the rotation and of the compass-and-rangefinder
  mapping inside the plot, and none of these is stated. The rotation is the
  2006 magnetic declination itself. If the plot's axes do point at 2006
  magnetic north, the rotation against the UTM grid should be 0.557°
  smaller, and the published positions would be off by 3.9 m at the
  south-east and north-west corners and 5.5 m at the north-east corner. A
  model declination computed after the decision is closer to the stated
  angle read as a true declination than to the angle read from grid north.
  None of this decides the question, and no position was changed.
- **Boles share their individual's position.** All 421 individuals with
  more than one bole of at least 10 cm carry one position for every such
  bole. The identifiers name boles, but the map locates plants.
- **The census overlaps the 2020 flight.** In the reference census, the
  third, 6,143 live boles of at least 10 cm pass the gate, and 6,139 of them
  in 5,510 individuals have mapped positions. The census ran from August
  2017 to November 2021; the 2020 flight fell inside it.
- **Both flights cover the plot.** The 2020 flight (quality level 1) gives
  19.0 first returns/m², the 2018 flight (quality level 2) 4.9 first
  returns/m², over the whole plot.

## Decision

The decision table is `decision.csv` in the job directory. Kept returns are
the returns other than the noise classes 7 and 18 that are not flagged
withheld.

| Criterion | Holds | Reading |
| --- | --- | --- |
| (a) Coordinates in a documented system with a stated positional accuracy of 2 m or better | no | The systems are documented: the plot's own frame and UTM zone 10 on WGS 84. No accuracy is stated in the data description or in the Forests paper. The 2010 paper, which describes how the plot was set up, was not read: the publisher refused the automated request (HTTP 403) on 7 December 2026. |
| (b) Both flights cover the plot and its 20 m buffer, with first-return density measured | yes | Both flights hold kept returns in all 7,731 cells of 5 m; first-return density 19.04/m² (2020) and 4.89/m² (2018) |
| (c) At least 30 cells with at least six reference stems, for boles and for individuals | yes | 81 of 81 cells for boles and 81 of 81 for individuals |
| (d) Reference census within four years of the 2020 flight | yes | The third census ran from 5 August 2017 to 29 November 2021; the flight was on 2 April 2020 (UTC), 971 days after the first and 606 days before the last observation (limit 1,461) |
| Decision | no-go | (a) fails; under the protocol a failure of (a) is no-go whatever the others show |

- **What settled (a).** Criterion (a) was settled by documents read before
  the protocol was declared: the data description and the Forests paper.
  No measurement of this study could have changed the decision.
- **What the no-go rests on.** The 2010 paper returned HTTP 403, a refusal
  of an automated request, not a statement that the paper is unavailable.
  The no-go is a reading of what could be fetched on 7 December 2026. The
  next step for anyone who wants this plot as a reference is to read the
  2010 paper for a stated positional accuracy.
- **Note added after the decision, outside the protocol's rule.** A stated
  accuracy of 2 m or better would turn the protocol's reading to go, while
  the orientation question of the frame check below would still be open.
  Positions could then be off by up to 5.5 m within the plot. A re-reading
  should settle that question first.

The missing heights are a stated deviation and the frame check is a report;
neither is a criterion.

## What was read before the declaration

The protocol lists what was read before it was committed. In addition:

- The whole version archive of the Dryad package, the complete stem table
  included, had been downloaded and unpacked before the protocol commit;
  the request, at 16:56:54 UTC, is in the sources record. By this study's
  own account, only the header line of the stem table had been read at
  that point; the file was also hashed and its type checked,
  which reads its bytes without displaying them. Its access time, 16:57:11
  UTC, is the moment it was unpacked; under the file system's `relatime`
  setting a later read within a day does not change it. The access time is
  therefore consistent with this account but cannot prove it.
- The script first ran from the working tree before its first commit: the
  fetch, the first `stems` run and both pulls started between 17:12 and
  17:14 UTC, and the script was committed at 17:14 UTC. Fixes to the
  measurement step were committed at 17:20 UTC. The tables reported here
  were regenerated from the stored inputs by the code as committed with
  this document, and an independent rerun of the `stems`, `decide` and
  `report` steps from an earlier committed head gave byte-identical
  outputs.

## What was run

| Step | What it does | Writes under the job directory |
| --- | --- | --- |
| `fetch` | Dryad record and files, 3DEP index, USGS work-unit table, resource metadata | `sources/`, `sources.json` |
| `stems` | Census boles and individuals, dates, reference census, frame check, cells | `stems/` |
| `lidar` | Pulls both flights over the plot and a 20 m buffer and measures them | `clouds/`, `lidar/` |
| `declination` | Model declination at the corner; added after the declaration, not decisive | `stems/declination_check.csv` |
| `decide` | Reads the four criteria; compares stored and current crop polygons | `decision.csv`, `cells/cells.csv`, `stems/census_gaps.csv`, `lidar/crop_check.csv` |
| `report` | Tables of this document | `report_tables.md` |

All steps are in [preflight_ucsc_plot.R](../scripts/preflight_ucsc_plot.R),
with the helpers in [ucsc_preflight_lib.R](../scripts/ucsc_preflight_lib.R).
The `stems` step ran twice: first with the protocol's fallback flight date
to place the plot for the pull, then with the date read from the 2020
flight's GPS times. Both runs chose the same census and the same transform.

Each pull record carries a digest of the plot-to-map transform the cloud
was cropped with, and a stored cloud is reused only under the same
transform. The `decide` step stops unless the census was chosen with the
measured flight date, the measurements were made under the current
transform, both stored clouds carry its digest, and the crop polygon each
pull pipeline stored (`clouds/<flight>.pipeline.json`) matches the current
one. The two clouds of this study were pulled before the digest field
existed. Their digests were recorded after the pull, at 17:53 UTC, with the
script's `ADOPT_TRANSFORM` option, and the pull records say so. What
justifies that adoption is the comparison of crop polygons, which the
option now makes itself before it records anything: for both flights the
stored polygon is string-identical to the current one, 125 vertices each,
with a largest distance of 0 m between corresponding vertices
(`lidar/crop_check.csv`).

## Access and sources

The Dryad API answered every metadata request. Its per-file download route
answered HTTP 401 (it needs an access token) and the website's file links
HTTP 403. The route that downloads a whole version as one archive answered
with the archive (HTTP 200). Both files in it, the stem table
(`FERP123merged_20231029.csv`, 6,601,557 bytes) and the data description
(`README.md`, 13,055 bytes), match the SHA-256 digests the API gives. The
package is version 3, published on 29 January 2024 under CC0. Every
request, file, size and digest is in
[ucsc-plot-preflight-sources.json](../docs/ucsc-plot-preflight-sources.json),
including the requests made by hand before the protocol was declared.

The methods paper the description cites, Gilbert, Carvill, Krohn and Jones
(2024) in Forests 15: 164, was read on the publisher's page through a
page-reading tool that returns extracts; the page was not stored. The
sources record quotes the passages used here, with the times they were
read. The second paper, Gilbert and others (2010) in the Journal of
Vegetation Science 21: 388–405, returned HTTP 403 from the publisher and
was not read.

## Coordinates and survey

The data description gives each stem in two coordinate pairs. `east_m` and
`north_m` are metres east and north of the plot's south-west corner, on
axes "oriented to magnetic north"; this is called the plot frame below.
`east_UTM` and `north_UTM` are "UTM coordinates (zone 10, WGS84)",
EPSG:32610. The Forests paper adds that the plot is a 400 m square laid out
on a 20 m grid of corner posts, that corner posts and stems were mapped
with laser rangefinders and sighting compasses, that the 2006 mapping used
a declination of +14.667° east, and that the south-west corner lies at
37.012416, −122.074833, or 582305.3 E, 4096649.8 N. Neither source says how
the corner or the UTM coordinates were obtained, and neither states the
accuracy of any position.

The one declared plausibility check compares the package's UTM coordinates
with the description. A similarity transform from the plot frame to the UTM
columns was fitted to the 6,139 reference boles (`stems/frame_check.csv`).
The rows marked as added were computed after the declaration.

| Quantity | Value |
| --- | --- |
| Scale | 1.0000002 |
| Residual, root mean square / largest | 0.0041 m / 0.0070 m |
| Added: residual that rounding the UTM values to 1 cm alone predicts, root mean square / largest | 0.0041 m / 0.0071 m |
| Added: scale of the projection at the corner | 0.99968 |
| Added: scale for ground distances at 296 to 335 m elevation | 0.99963 to 0.99964 |
| Fitted clockwise rotation of the plot axes from UTM grid north | 14.667° |
| Azimuth of true north in the UTM grid at the corner | −0.557° |
| Expected rotation if the axes point at magnetic north with the 2006 declination | 14.110° |
| Difference, fitted minus expected | 0.557° |
| Plot-frame origin against the paper's UTM corner | 0.0001 m |
| Paper's corner in latitude and longitude, projected, against its UTM corner | 0.049 m |

The UTM columns are therefore computed from the plot frame, with no further
information per stem:

- **Rotation.** They are the plot frame rotated by the declination about
  the published corner.
- **Rounding.** The UTM values are stored to 1 cm and the plot frame to
  0.1 m. Rounding both UTM values to 1 cm alone would leave residuals with
  a root mean square of 0.0041 m and a largest value of 0.0071 m, which is
  what the fit shows. Nothing else separates the two coordinate pairs.
- **Scale.** The fitted scale is 1.0000002. Ground distances projected to
  this UTM zone would shrink by the projection's scale, 0.99968 at the
  corner, or 0.99963 to 0.99964 with the elevation of 296 to 335 m (the
  geoid height was not applied). That scale was not applied either; over
  the 566 m to the far corner it amounts to about 0.21 m.

So the published positions are as accurate as the corner's position, the
rotation and the compass-and-rangefinder mapping inside the plot, and
nothing states any of the three.

Magnetic declination is measured from true north, and UTM grid north at the
corner lies 0.557° east of true north. Read literally, the description puts
the plot's axes 14.110° clockwise of grid north, while the published
positions use 14.667°. Rotating 0.557° about the corner moves a point by
0.97 m at 100 m from it, 3.89 m at 400 m and 5.50 m at the far corner,
566 m away. Which orientation is right is not known: the plot may have been
laid out differently from the declination's literal reading, and a compass
layout over 400 m may carry errors of its own. The check decides nothing,
and the stem map was not corrected or registered.

### Model declination: added after the decision, not decisive

This check was added after the decision and is outside the protocol. If the
angle of 14.667° is a true declination for 2006, a geomagnetic model should
give about that value at the corner. If it was measured from UTM grid north,
the true declination would be 14.667° + 0.557° = 15.224°, and the published
positions would be consistent with the description.

NOAA's online declination calculator could not be used: its interface
answered HTTP 400 at 17:46 UTC on 7 December 2026 because it needs a
registered key, and registering needs an e-mail address. Instead, the
International Geomagnetic Reference Field (IGRF-14) was evaluated at the
corner, 0.3 km above the ellipsoid, from the coefficient file NOAA
publishes for the International Association of Geomagnetism and Aeronomy
(`igrf14coeffs.txt`, fetched at 17:53 UTC). The code was written for this
check. It reproduces a dipole field exactly in its unit test, and for 2023
it gives 12.90° (mid-year) and 12.86° (end of year) against the paper's
statement that the declination "had shifted to +12.84" by 2023.
Values are from `stems/declination_check.csv`.

| Date | Model declination | Stated angle read as a true declination | Stated angle read from grid north |
| --- | --- | --- | --- |
| 1 January 2006 | 14.50° | 14.667° | 15.224° |
| 1 July 2006 | 14.45° | 14.667° | 15.224° |
| 8 December 2006, start of the first census | 14.40° | 14.667° | 15.224° |

The model lies 0.17° to 0.26° below the stated angle read as a true
declination and 0.72° to 0.82° below it read from grid north. If the model
holds at this site and the plot was laid out on the stated angle as a true
declination, the grid-convergence question stands as written above. Local
crustal fields can move the real declination from the model by tenths of a
degree, and the model's 2006 value is not the instrument the plot was laid
out with. The check does not settle the orientation.

## Censuses and the reference census

The package names its three censuses FERP1, FERP2 and FERP3. Census dates
come from `stems/census_dates.csv`, gaps from `stems/census_gaps.csv`. A
gap is the flight date minus the observation date, in years of 365.25 days;
it is positive when the stem was observed before the flight. Flight dates
are UTC dates, the median date of the returns over the plot.

| Census | Dated rows | First | Last | Median | Gap to 2 April 2020, median (first, last) | Gap to 1 April 2018, median (first, last) |
| --- | --- | --- | --- | --- | --- | --- |
| FERP1 | 11,646 | 2006-12-08 | 2007-09-13 | 2007-06-01 | 12.84 (13.32, 12.55) | 10.83 (11.31, 10.55) |
| FERP2 | 40,827 | 2011-09-29 | 2015-06-17 | 2013-08-07 | 6.65 (8.51, 4.79) | 4.65 (6.51, 2.79) |
| FERP3, reference | 47,346 | 2017-08-05 | 2021-11-29 | 2018-11-26 | 1.35 (2.66, −1.66) | −0.65 (0.65, −3.66) |

- The third census (FERP3) is nearest to the 2020 flight and is the
  reference census. Its dates agree with the Forests paper. The package
  holds three censuses and the paper reports three; whether a fourth has
  begun was not searched for outside the package.
- Every reference bole has an observation date. Of the 6,139, 98% were
  observed before the 2020 flight, at most 2.51 years before it; 131 were
  observed after it, all in 2021. No reference bole was observed between
  10 March 2020 and 28 February 2021.
- Against the 2018 flight, 17% of the reference boles were observed before
  it and 83% after it, up to 3.66 years after.

## Reference population

Gate: live in the census (`status` `living`) with a diameter of at least
10 cm. Reference: passes the gate, has both coordinate pairs and was not
given a random position. Counts are from `stems/census_counts.csv`.

| Census | Species group | Boles passing the gate | Reference boles | Individuals passing the gate | Reference individuals |
| --- | --- | --- | --- | --- | --- |
| FERP1 (6 ha) | Redwood | 87 | 87 | 84 | 84 |
| FERP1 (6 ha) | Tanoak | 145 | 145 | 123 | 123 |
| FERP1 (6 ha) | Douglas-fir | 926 | 926 | 892 | 892 |
| FERP1 (6 ha) | Other named trees | 1,563 | 1,563 | 1,211 | 1,211 |
| FERP1 (6 ha) | Other species | 32 | 32 | 28 | 28 |
| FERP1 (6 ha) | All species | 2,753 | 2,753 | 2,338 | 2,338 |
| FERP2 | Redwood | 1,402 | 1,402 | 1,175 | 1,175 |
| FERP2 | Tanoak | 625 | 625 | 566 | 566 |
| FERP2 | Douglas-fir | 2,051 | 2,051 | 2,016 | 2,016 |
| FERP2 | Other named trees | 2,290 | 2,290 | 1,941 | 1,941 |
| FERP2 | Other species | 59 | 59 | 56 | 56 |
| FERP2 | All species | 6,427 | 6,427 | 5,754 | 5,754 |
| FERP3, reference | Redwood | 1,427 | 1,425 | 1,204 | 1,203 |
| FERP3, reference | Tanoak | 616 | 616 | 560 | 560 |
| FERP3, reference | Douglas-fir | 2,131 | 2,131 | 2,091 | 2,091 |
| FERP3, reference | Other named trees | 1,916 | 1,914 | 1,611 | 1,609 |
| FERP3, reference | Other species | 53 | 53 | 47 | 47 |
| FERP3, reference | All species | 6,143 | 6,139 | 5,513 | 5,510 |

"Other named trees" are coast live oak (`QUERAG`), Shreve oak (`QUERPA`)
and Pacific madrone (`ARBUME`). With redwood, tanoak and Douglas-fir they
are the six tree species that, in the Forests paper's words, "account for
77% of all stems"; the package's description counts 13 tree species in
all. "Other species" holds
the other seven tree species and every shrub and liana. FERP1 covered only
6 ha, so its counts are not comparable with the later ones. In FERP1 and
FERP2 no gate-passing bole was given a random position or lacks
coordinates.

In the reference census:

- **Random positions.** Four gate-passing boles of three individuals were
  given random positions in their quadrat and are excluded: two boles of one
  redwood and one bole each of two Shreve oaks. No gate-passing bole lacks
  coordinates, and no individual is unresolved.
- **Possibly live boles outside the gate.** Three boles are recorded living
  without a diameter, and ten are recorded `nodata` although they were
  living and at least 10 cm in the second census. They are counted here
  beside the population and are not part of it (`stems/reference_detail.csv`).
- **Boles and individuals.** 421 individuals have more than one bole that
  passes the gate, 420 of them in the reference; their reference boles
  number 1,049, up to nine per individual. By group the 420 are 178 other
  named trees, 161 redwoods, 40 tanoaks, 37 Douglas-firs and 4 of other
  species. In none of them do the gate-passing boles lie more than 0.1 m
  apart: every such bole carries its individual's position. Across every
  row of the table, whatever its census or status, 14 tags have rows more
  than 0.1 m apart, in 65 rows. Boles can be counted from `tag` and
  `stemtag`, but they cannot be told apart on the map, so a bole reference
  would put up to nine reference stems on one point. Following the
  [individual-reference comparison](neon-individual-reference-results.md),
  the two populations are reported side by side and never pooled.
- **Species.** The six named tree species hold 6,086 of the 6,139 reference
  boles and 5,463 of the 5,510 reference individuals
  (`stems/species_reference.csv`). An individual takes the species code most
  of its gate-passing boles carry; a tie goes to the alphabetically first
  code. Four reference individuals have boles under two codes.
- **Shrubs and lianas.** The package records no habit. The habits used
  here come from Table 1 of the Forests paper, read after the decision; it
  gives one for every species code: 13 trees, 18 shrubs and 3 lianas, the
  totals of the package's description. By it, 28 reference
  boles in 22 individuals belong to eight shrub species: California
  coffeeberry (`RHAMCA`, 9 boles, 9 individuals), Pacific willow (`SALILA`,
  6, 3), a cotoneaster (`COTOPA`, 4, 3), toyon (`HETEAR`, 3, 2), a manzanita
  (`ARCTCR`, 2, 2), California hazelnut (`CORYCO`, 2, 1), California wax
  myrtle (`MORECA`, 1, 1) and evergreen huckleberry (`VACCOV`, 1, 1). No
  liana is in the reference. The list was completed from Table 1 after a
  review of this report. No habit rule was applied to the reference; the
  benchmark's NEON reference keeps trees only.
- **Condition.** Of the reference boles, 266 are recorded as leaning more
  than 30°, 55 as prostrate and 10 as broken below 1.3 m; 91 were measured
  at a height other than 1.3 m. All stay in the reference.
- **Diameter classes.** Reference boles: 3,619 of 10 to 30 cm, 1,540 of 30
  to 60 cm and 980 of at least 60 cm. Reference individuals, classed by
  their largest bole: 3,229, 1,359 and 922.

## Scoring cells

The cell grid keeps 81 cells of 40 m, with edges at 20, 60, …, 380 m on both
axes (`cells/cells.csv`). Because edges lie on quadrat lines, the first
admissible edge is at 20 m, and a strip 20 m wide around the plot is not
scored. All 400 quadrats of the square have rows in the reference census,
and every one holds a gate-passing bole.

| Quantity | Boles | Individuals |
| --- | --- | --- |
| Reference stems in cells | 4,826 | 4,343 |
| Reference stems outside every cell | 1,313 | 1,167 |
| Per cell, minimum / median / maximum | 17 / 59 / 111 | 13 / 54 / 90 |
| Cells with fewer than six | 0 | 0 |
| In cells, 10 to 30 cm | 2,899 | 2,573 |
| In cells, 30 to 60 cm | 1,191 | 1,063 |
| In cells, at least 60 cm | 736 | 707 |

The sparsest cells are E060_N340 (17 boles, 13 individuals) and E060_N300
(20 and 20). Every cell would be a headline cell; the sensitivity
population of cells with fewer than six stems would be empty. The site
would be reported on its own and never pooled into the five-site totals.

## LiDAR

Both flights were pulled from their Entwine resources over the plot square
buffered by 20 m, with every class kept, reprojected from EPSG:3857 to
EPSG:32610 and stored as LAZ in LAS point format 1, checked field by field
against the uncompressed pull. The polygon used to crop the stored clouds
lies up to 6.9 mm outside the true 20 m buffer, and 6.9 mm all along its
straight sides. So 562 stored returns of the 2020 flight and 134 of the
2018 flight lie outside the exact buffer; every measurement uses the exact
buffer. Values are from `lidar/flights.csv`,
`lidar/classes.csv` and `lidar/cell_density.csv`. Times are UTC unless
marked local; local time is Pacific Daylight Time, UTC−7.

| Quantity | 2020 flight | 2018 flight |
| --- | --- | --- |
| Work unit | `CA_SantaCruzCounty_2020` | `CA_FEMA_Z4_B1_2018` |
| Quality level, from the work-unit table | QL 1 | QL 2 |
| Collection window, from the work-unit table | 22 March to 15 April 2020 | 16 February to 21 April 2018 |
| Returns over the plot, from GPS time (UTC) | 2 April 2020, 00:36:42 to 01:08:21 | 1 April 2018, 21:32:44 to 21:32:49 (1,124,074 kept returns); 9 April 2018, 20:31:38 to 20:31:43 (1,075,602) |
| The same in local time | 1 April 2020, 17:36 to 18:08 | 1 April 2018, 14:32; 9 April 2018, 13:31 |
| Returns stored, within the crop polygon | 9,215,164 | 2,525,348 |
| Returns within the exact plot and 20 m buffer | 9,214,602 | 2,525,214 |
| Returns in the plot | 7,667,885 | 2,200,001 |
| Kept returns in the plot | 6,941,062 | 2,199,676 |
| All-return density over the plot, kept | 43.38 /m² | 13.75 /m² |
| First-return density over the plot, kept | 19.04 /m² | 4.89 /m² |
| First-return density per cell, minimum / median / maximum | 13.6 / 19.7 / 21.5 /m² | 1.9 / 5.3 / 8.9 /m² |
| All-return density per cell, minimum / median / maximum | 21.9 / 44.1 / 52.9 /m² | 4.5 / 15.1 / 24.8 /m² |
| Coverage, 5 m cells of plot and buffer holding a kept return | 7,731 of 7,731 | 7,731 of 7,731 |
| Classes present in the plot (share) | 1 (89.8%), 2 (10.2%), 7, 18 | 1 (93.5%), 2 (6.5%), 7, 18 |
| Noise classes 7 and 18 in the plot | 372 returns, 0.005% | 325 returns, 0.015% |
| Returns flagged withheld in the plot | 726,823, 9.48% | 325, 0.015% |
| Largest return number | 7 | 5 |
| Kept ground returns in the plot, height minimum / median / maximum | 296.5 / 326.1 / 334.9 m | 296.7 / 325.9 / 334.9 m |
| Resource coordinate system (`ept.json`) | EPSG:3857, no vertical system stated | EPSG:3857, no vertical system stated |
| Delivered coordinate system, from the work-unit table | NAD83(2011) / California zone 3 (US feet), EPSG:6420 | NAD83(2011) / California zone 4 (US feet), EPSG:6422 |
| Delivered vertical system, from the work-unit table | NAVD88 height (US feet), EPSG:6360, geoid GEOID12B | NAVD88 height (US feet), EPSG:6360, geoid GEOID12B |
| Stored cloud | WGS 84 / UTM zone 10N, EPSG:32610 | WGS 84 / UTM zone 10N, EPSG:32610 |

- **Flight dates.** The 2020 flight crossed the plot on the evening of
  1 April local time, which is 2 April in UTC; the gaps above count from
  the UTC date, and the one day makes no difference to criterion (d). In
  2018 each day's returns over the plot came within five seconds.
- **Withheld returns.** In the 2020 flight 726,451 returns of class 1
  inside the plot are flagged withheld, besides every noise return. With
  them, its all-return density would be 47.92/m². A methods and datasets
  survey on 16 November 2026, made before this study, pulled a 1 ha box
  near the plot centre from the same flight and found 48.6 returns/m². That
  box is not the plot, and it is not recorded whether it kept withheld
  returns, so the two figures are not compared further. In the 2018 flight
  only the noise returns are withheld.
- **Heights.** The stored heights are read as metres. The Forests paper
  says the site "ranges in elevation between 296 and 335 m above sea level";
  the kept ground returns of both flights lie between 296.5 and 334.9 m, and
  their medians differ by 0.15 m. The resources state no vertical datum;
  the work-unit table gives NAVD88 with GEOID12B for the delivered tiles.
  Whether the conversion to the resource kept that datum was not checked.
- **Sparse cells.** The 2018 flight falls below 4 first returns/m² in 18 of
  the 81 cells and below 2/m² in one, E260_N340 (1.89/m²). The 2020 flight
  is at least 13.6/m² in every cell.
- **Frames.** The stems are labelled WGS 84 and the clouds came from
  NAD83(2011) through EPSG:3857. The difference between the two
  realizations, about 1 to 1.5 m in California according to the
  [protocol of the Open Forest Observatory preflight](../docs/ofo-preflight-protocol.md),
  was not resolved.

## Deviations from the benchmark's protocol

These would apply if the plot went on to scoring. They are stated here and
are not criteria.

- **No heights.** The package records no tree height; `hom_m` is the height
  of the diameter measurement. Matching would run on distance alone at 4 m,
  without the matcher's height-consistency gate. Diameter classes (10 to
  30, 30 to 60 and at least 60 cm) would replace crown classes, and height
  bands and height error would not be reported. No height was derived from
  an allometry.
- **Individuals, not boles.** The map locates individuals, so a bole
  reference would stack up to nine stems on one point. Both populations
  were counted; neither is pooled with the other.
- **No habit rule.** 28 reference boles in 22 individuals belong to shrub
  species and none to lianas; the NEON reference keeps trees only.
- **Cells, not plots.** The reference would be 81 cells cut from one
  contiguous census, with the outer 20 m strip unscored, and the site would
  never be pooled with the five NEON sites.

## Readings and choices made after the declaration

None of these changes a rule of the protocol or the decision.

- One status value of the third census is `living` followed by a tab. It
  was read as `living` after trimming white space.
- The protocol did not say how an individual takes a diameter class or a
  species. It takes the class of its largest gate-passing bole and the
  species code most of its gate-passing boles carry, ties going to the
  alphabetically first code.
- Habits come from Table 1 of the Forests paper, read after the decision.
- The pull read the buffered square plus 5 m from the resource and then
  cropped the stored cloud with a polygon up to 6.9 mm outside the true
  20 m buffer, 6.9 mm all along its straight sides; 562 and 134 stored
  returns lie outside the exact buffer. Coverage and density use the exact
  buffer.
- The census gaps were written to `stems/census_gaps.csv` rather than
  `stems/census_dates.csv`. The steps also write `stems/cell_counts.csv`,
  `stems/species_reference.csv`, `stems/reference_detail.csv`,
  `stems/declination_check.csv`, `lidar/cell_density.csv`,
  `lidar/empty_cells.csv` and `lidar/crop_check.csv`.
- The rounding and scale rows of the frame check and the model declination
  were added after the decision.

## What was not checked

- The accuracy of the corner position, of the plot grid or of any stem
  against the ground, and the 2010 methods paper. The stem map was not
  registered to the LiDAR, as the protocol requires.
- Which orientation of the plot axes is right, given the 0.557° question.
- Disturbance between the observations and the flights: deaths, falls or
  fire. 131 reference boles were observed after the 2020 flight, and most
  reference boles were observed after the 2018 flight.
- Leaf condition at the flight dates. Both flights fall in early April; the
  six named tree species hold 5,463 of the 5,510 reference individuals.
- Whether a census later than the third exists outside the package.
- The vertical datum of the resources' heights.

## Reproduce

```sh
export CLAUDE_JOB_DIR=$(pwd)/work
Rscript scripts/preflight_ucsc_plot.R OUT=$CLAUDE_JOB_DIR/ucsc_plot_preflight
```

The default steps are `fetch,stems,lidar,stems,declination,decide,report`.
They need network access: about 6.6 MB from Dryad, 11 MB of USGS index
files and the IGRF coefficient file, and the stored point clouds take about
75 MB. They use PDAL 2.9 and the R packages `data.table`, `sf`, `curl`,
`digest`, `jsonlite`, `rlas` and `lidR`. `ACCURACY_M=` and
`ACCURACY_SOURCE=` record a stated accuracy if one is found, for example in
the 2010 paper; the decision is then read again with `STEPS=decide,report`.
A stated accuracy of 2 m or better would turn the protocol's reading to go
while the orientation question of the frame check is still open, with
positions possibly off by up to 5.5 m within the plot; settle that
question before relying on such a re-reading.
Unit tests of the helpers are in
[test-ucsc-preflight.R](../tests/testthat/test-ucsc-preflight.R).

The whole sequence, as the code stood before this report's review, was run
a second time into a fresh directory on the same day. Every table agreed
except for the stored clouds' digests, which `lidar/flights.csv`,
`report_tables.md` and the sources record carry. The clouds held the same
points in another order, because the Entwine reader fetches in parallel, so
their SHA-256 digests differ between pulls; the digests recorded are those
of the run reported here.
