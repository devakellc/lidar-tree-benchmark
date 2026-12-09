# UC Santa Cruz Forest Ecology Research Plot: preflight protocol

Declared on 7 December 2026, before any stem of the plot is counted against
a gate and before any LiDAR density over the plot is measured. This stage
is score-blind: no detector is run, no stem is matched and nothing is
scored. It decides whether the published stem census of the UC Santa Cruz
Forest Ecology Research Plot, paired with the two public USGS 3DEP flights
over it, can become a reference site for redwood and mixed-evergreen
forest. The findings are in the
[preflight results](../results/ucsc-plot-preflight-results.md).

## What was read before this declaration

- The Dryad record of the
  [stem data](https://doi.org/10.5061/dryad.6q573n64s) through its public
  API: metadata, the version list and the file list of version 3,
  published on 29 January 2024 under CC0.
- The package's data description (`README.md`) and the header line of its
  stem table (`FERP123merged_20231029.csv`). No other line of the table had
  been read.
- The methods of the paper the description cites, Gilbert, Carvill, Krohn
  and Jones (2024), "Three censuses of a mapped plot in coastal California
  mixed-evergreen and redwood forest", Forests 15: 164
  (<https://doi.org/10.3390/f15010164>), read on the publisher's web page.
  The second paper it cites, Gilbert and others (2010), Journal of
  Vegetation Science 21: 388–405
  (<https://doi.org/10.1111/j.1654-1103.2009.01151.x>), could not be read:
  the publisher's page returned HTTP 403 on 7 December 2026.
- A methods and datasets survey on 16 November 2026 pulled a 1 ha box near
  the plot centre from the 2020 flight and found 48.6 returns/m² and 21.3
  first returns/m², flown on 2 April 2020. That box is not the plot, and
  none of its numbers is a result of this study.

What these sources say, as far as this protocol relies on it:

- The plot is a 400 m by 400 m square (16 ha) laid out on a 20 m grid of
  corner posts, measured east and north from its south-west corner and
  oriented to magnetic north. The 2006 mapping used a declination of
  +14.667° east (Forests paper). The 20 m squares are called quadrats.
- Corner posts and stems were mapped with laser rangefinders and sighting
  compasses, the distances and bearings being converted to metres east and
  north (Forests paper).
- The stem table gives each stem in two coordinate pairs: `east_m` and
  `north_m` in the plot's own frame, and `east_UTM` and `north_UTM` in
  "UTM coordinates (zone 10, WGS84)" (data description). The paper gives
  the south-west corner as 37.012416, −122.074833, or 582305.3 E,
  4096649.8 N in zone 10. Neither source states how the UTM coordinates
  were obtained or how accurate any position is.
- Stems of 70 individuals (90 stems) without measured coordinates were
  given random positions within their quadrat and are flagged
  `loc_rand_inQ` in column `locfix` (data description).
- No tree height is recorded. Column `hom_m` is the height at which the
  diameter was measured.
- Three censuses: FERP1 from 8 December 2006 to 13 September 2007 over
  6 ha, FERP2 from 29 September 2011 to 17 June 2015 and FERP3 from
  5 August 2017 to 29 November 2021, both over 16 ha (Forests paper). The
  package holds these three and no other.
- Column `tag` identifies an individual plant and `stemtag` a stem within
  it from FERP2 on. FERP1 stems of multi-stem plants carry post-hoc numbers
  in `stemtag1` that cannot be linked to later stems (data description).
- A fire road of 614 m² inside the plot carries no vegetation (Forests
  paper).

## Scope and separation

- Every output of this study lives under its own job directory, written
  `<job>` below. Nothing is written under any other job directory, and the
  sealed NEON root and the earlier preflights' outputs are not read.
- The plot would be reported as its own site. It is never pooled into the
  totals of the benchmark's five NEON sites, nor with any other source.
- No detector is run in this study and no stem is matched. A go
  authorises a clip freeze and a detector protocol, and nothing more.
- The stem map is not corrected or re-registered. The
  [preflight of Open Forest Observatory stem maps](../results/ofo-preflight-results.md)
  found no registration method that passed its known-truth test, and this
  study does not reopen that.
- A change to a rule after its first use is a dated amendment at the end
  of this file, with its reason. Results obtained before it stay reported.

## Sources

| Source | Use | Pin |
| --- | --- | --- |
| Dryad dataset doi:10.5061/dryad.6q573n64s, version 3, CC0 | Stem table and data description | SHA-256 of each file, checked against the digest the Dryad API gives |
| Forests paper (2024) | Methods: survey, frame, census dates | Read online; DOI quoted |
| USGS 3DEP Entwine index (`resources.geojson`) | Which public point clouds cover the plot | Retrieval time and SHA-256 |
| USGS work-unit table (`WESM.csv`) | Quality level and collection window | Retrieval time and SHA-256 |
| `ept.json` of each resource | Coordinate system and point layout | Retrieval time and SHA-256 |
| 3DEP Entwine point clouds | Coverage, density, flight dates, classes | SHA-256 of each stored cloud |

Retrieval times, sizes and digests are written to
[ucsc-plot-preflight-sources.json](ucsc-plot-preflight-sources.json),
together with every request that failed and its HTTP status.

## Frames

- **Plot frame.** `east_m` and `north_m`, in metres from the south-west
  corner. The plot is the square from 0 to 400 m on both axes. Scoring
  cells are defined in this frame.
- **Map frame.** WGS 84 / UTM zone 10N (EPSG:32610), the frame of the
  package's UTM columns. Every LiDAR quantity is measured in it. The 3DEP
  resources are stored in EPSG:3857; points are reprojected to EPSG:32610
  on extraction, and nothing metric is computed in EPSG:3857.
- **From plot frame to map frame.** A four-parameter similarity transform
  (rotation, one scale, two shifts) is fitted by least squares to the
  reference boles defined below, from their two coordinate pairs. It is a
  reading of the package's own columns, not a registration against the
  LiDAR, and it moves no stem. It places the plot square and the cells in
  the map frame. Its root-mean-square and largest residuals are reported.
- The difference between the WGS 84 and NAD83(2011) realizations, about
  1 to 1.5 m in California according to the earlier preflight's protocol,
  is not resolved here. The stems are labelled WGS 84; the 3DEP clouds'
  datum is read from their metadata and reported.

### Plausibility check

One check is declared. It involves no detector and does not enter the
decision. It asks whether the package's UTM coordinates put the plot where
the description does:

1. the distance between the paper's corner in latitude and longitude,
   projected to EPSG:32610, and the paper's corner in UTM;
2. the distance between the fitted transform's image of the plot-frame
   origin and the paper's corner in UTM;
3. the fitted rotation against the expected one: the 2006 declination of
   +14.667° minus the convergence of the UTM grid at the corner, computed
   from the projection; and the fitted scale against 1.

The check cannot show how accurate the positions are against the ground.
Its numbers are reported as they come out.

## Censuses and the reference census

- A census's observation dates are the values of its date column (`date1`,
  `date2`, `date3`) over the rows observed in it. Its span runs from the
  first to the last of them; its median is the median over those rows.
- The **QL1 flight date** is the median UTC date of the GPS times of the
  kept returns inside the plot from `CA_SantaCruzCounty_2020` (see LiDAR
  below). If no date can be read from the GPS times, 2 April 2020 is used
  and the fallback is stated.
- The **reference census** is the census whose median observation date is
  nearest to the QL1 flight date.
- For each flight the gap is reported in years (days divided by 365.25)
  from the flight date to the reference census's median and to both ends
  of its span, and the distribution of the gaps of the reference boles.
- Whether a census later than the reference census exists is read from
  the package; nothing outside it is searched.

## Reference population

### Boles

- A **bole** is one row of the stem table. In FERP2 and FERP3 its
  identifier is `tag` with `stemtag`; FERP1 multi-stem rows use `stemtag1`.
- In census k a bole's diameter is `dsh<k>_mm`. In FERP1 it is `dsh1m_mm`
  where `dsh1_mm` is missing.
- A bole passes the **gate** of census k when its status in that census
  (`status<k>`) is `living` and its diameter is at least 100 mm (10 cm).
- A **reference bole** passes the gate of the reference census, has both
  coordinates in both frames, and is not flagged `loc_rand_inQ`. Boles that
  pass the gate but were given random positions, or lack coordinates, are
  excluded and counted.
- Boles recorded as broken below 1.3 m, leaning or prostrate, or measured
  at a height other than 1.3 m, stay in the population and are counted.
- The package records no growth form. No growth-form rule is applied.
  Gate-passing boles of the species the Forests paper calls shrubs or
  lianas are counted separately, because the benchmark's NEON reference
  keeps trees only. That difference is reported, not resolved here.

### Individuals

- An **individual** is one `tag`. It passes the gate of a census when at
  least one of its boles does.
- Its position is the recorded position of its gate-passing boles when
  they all lie within 0.1 m of each other. Otherwise it is the position of
  its primary stem (`stemtag` 1) when that stem passes the gate, and
  otherwise the individual is unresolved: counted, and left out of the
  cells. No position is taken from a dead stem or borrowed from another
  individual.
- An individual is excluded and counted when any of its gate-passing boles
  was given a random position or lacks coordinates.
- How many individuals have gate-passing boles at different positions is
  reported; it says whether the identifiers locate boles or only plants.

### The two populations

Boles and individuals follow the policy of the
[individual-reference comparison](../results/neon-individual-reference-results.md):
they are counted and reported side by side and are never mixed in one
pooled figure. Every count below is given for both.

Counts are reported for each of the three censuses under the same gate,
and by species group: redwood (`SEQUSE`), tanoak (`LITHDE`), Douglas-fir
(`PSEUME`), the other species the Forests paper names as trees (`QUERAG`,
`QUERPA`, `ARBUME`), and all other species. Only the reference census
enters the cells and the decision.

## Scoring cells

- Cells are squares of 40 m in the plot frame. Their edges lie on quadrat
  lines, that is on multiples of 20 m.
- A cell is kept when it lies wholly inside the plot square with at least
  4 m, the matching radius, between the cell and the plot's boundary.
- Among the four grid phases (0 or 20 m on each axis), the one that keeps
  the most cells is used. Ties go to the smaller east offset, then the
  smaller north offset.
- The censused area is the 400 m square. Quadrats of the square with no
  row in the reference census are reported. The fire road is not cut out.
- A reference bole or individual belongs to the cell that holds its
  plot-frame position, lower edges included and upper edges excluded.
  Stems outside every cell are reported as unscored.
- Reported: the number of cells, the boles and individuals per cell, by
  diameter class, and the cells holding fewer than six reference stems,
  for each population. A cell with at least six reference stems would be
  a headline cell, and cells with fewer would form a sensitivity
  population, as in the benchmark.
- Counts are summed over cells, rates are never averaged over cells, and
  the site is reported on its own.

## Heights and matching: a deviation

No height was measured, and heights are not derived from an allometry.
If the plot went on to scoring, matching would run on distance alone at
the benchmark's 4 m, without the matcher's height-consistency gate. Crown
class would be replaced by three diameter classes: 10 to 30 cm, 30 to
60 cm, and at least 60 cm (lower bounds included). Height bands and height
error would not be reported. This is a deviation from the benchmark's
protocol. It is stated, and it is not a criterion of the decision.

## LiDAR

Each of the two flights, `CA_SantaCruzCounty_2020` (quality level 1) and
`CA_FEMA_Z4_B1_2018` (quality level 2), is treated alike.

- **Resource.** Its Entwine resource must be listed in the index and
  intersect the plot. Its quality level and collection window are read
  from `WESM.csv`.
- **Pull.** The points inside the plot square buffered by 20 m are read
  from the resource with every class kept, reprojected to EPSG:32610,
  cropped to the buffered square and written as uncompressed LAS. They are
  measured there, then compressed to LAZ in LAS point format 1 and checked
  field by field against the LAS before it is deleted, because compressed
  formats 6 to 10 corrupted GPS times in earlier work. Where a PDAL
  pipeline drops classes, it does so with `filters.expression`;
  `filters.range` joins ranges on one dimension with "or" and keeps every
  point. Nothing beyond the buffered square is pulled.
- **Classes.** The count of returns in each classification code is
  reported over the buffered square and over the plot, with the share of
  noise classes 7 and 18 and of returns flagged withheld.
- **Kept returns.** Densities, coverage and dates use the kept returns:
  classes 7 and 18 and withheld returns are dropped, as in the benchmark's
  other readers.
- **Coverage.** Square cells of 5 m aligned to multiples of 5 m in
  EPSG:32610 are taken when their centre lies in the buffered square. The
  flight covers the plot and its buffer when at least 99% of them hold a
  kept return, the earlier preflight's rule. The empty cells are counted.
- **Density.** All-return density and first-return density (return
  number 1) are measured as returns per m² of planar area in EPSG:32610,
  over the plot square and in each scoring cell.
- **Dates.** Flight days are the UTC dates of the GPS times of the kept
  returns inside the plot, with leap seconds removed. GPS week seconds
  carry no date and are reported as such.
- **Frame.** The horizontal and vertical coordinate systems are read from
  the resource's `ept.json` and from the stored cloud's header.

## Decision rule

The plot is **go** only when all of these hold:

- **(a)** The stem coordinates are in a documented coordinate system with
  a stated positional accuracy of 2 m or better.
- **(b)** Both flights cover the plot and its 20 m buffer, and native
  first-return density was measured for both.
- **(c)** At least 30 scoring cells hold at least six reference stems
  each. This is read separately for boles and for individuals and holds
  only when it holds for both.
- **(d)** The reference census is within four years of the QL1 flight:
  both ends of its span lie within 1,461 days of the QL1 flight date.

If (a) fails, the result is **no-go**. If (a) holds and only (b), (c) or
(d) fails, the result is **hold**, with the reason.

Reading of (a). The accuracy has to concern the published stem positions
against the ground, as a LiDAR match at 4 m needs. An accuracy of the
mapping within the plot alone, with none for the plot's placement, does
not meet it. The accuracy is read from the data description and the two
papers it cites. If none of the documents that could be read states it,
(a) fails as read, and any cited document that could not be read is
named, as the one source that could change the reading.

A go authorises a clip freeze and a detector protocol and nothing more.
Hold and no-go authorise nothing further. The missing heights are a stated
deviation, and the plausibility check is a report; neither is a criterion.

## Outputs

Every table is written under `<job>` by
[preflight_ucsc_plot.R](../scripts/preflight_ucsc_plot.R):

| File | Content |
| --- | --- |
| `sources.json` | Every request, file, size, SHA-256 and retrieval time |
| `stems/boles.csv` | One row per bole and census: gate, exclusions, frames, species group, diameter class |
| `stems/individuals.csv` | One row per individual and census: gate, position rule, exclusions |
| `stems/census_counts.csv` | Boles and individuals under the gate, by census and species group |
| `stems/census_dates.csv` | Span and median of each census's dates; gaps to each flight |
| `stems/frame_check.csv` | Fitted transform and the plausibility check |
| `cells/cells.csv` | Cells with their counts by population and diameter class, and LiDAR densities |
| `lidar/flights.csv` | Per flight: resource, quality level, coverage, densities, dates, frame |
| `lidar/classes.csv` | Returns per classification code, per flight and area |
| `decision.csv` | Each criterion, its reading and the decision |
