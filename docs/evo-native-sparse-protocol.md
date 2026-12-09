# Evo native sparse flight versus matched thinning: stage 1 protocol

Fixed on 7 December 2026, before any tree table was counted against a gate
and before any point density was measured. It was amended once the same
day, before any cloud was read; the
[last section](#amendments-before-the-run) lists what changed. The report
that follows it, `results/evo-native-sparse-results.md`, links back here.
This file is not edited once stage 1 has run; any change made after that is
an amendment, listed in its own section with its date.

## Question

The benchmark simulates sparse airborne laser scanning (ALS) by thinning a
dense flight. Two earlier studies tested that simulation against a native
sparse flight: the [native 3DEP cross-check](../results/native-ql2-crosscheck-results.md)
and the [native sparse epoch study](../results/native-sparse-epoch-results.md).
Both used California plots, and in the second the two flights were three
years apart. The Evo test site in southern Finland offers two flights of
2014 by one scanner, a Leica ALS70-HA, at 900 m and 2,500 m above ground,
over the same sample plots. This study asks whether the repository's seeded
point thinning of the denser flight, matched to the sparse flight's density,
reproduces what a detector finds in the native sparse flight.

**Scope.** The benchmark's sites are in California and Washington; Evo is
boreal forest in Finland. This is a check of the thinning method, not a new
benchmark site. Its scores are never pooled with those of the five sites.

## Two stages

- **Stage 1 (this protocol)** builds the plot and reference crosswalk,
  checks the clouds, measures both flights' point densities on common
  footprints, decides which plots have an admissible tree reference, and
  freezes the thinning design in a sealed root. No detector is run and no
  tree is matched or scored.
- **Stage 2** is the paired detector comparison on identical field stems.
  It needs an amendment to this protocol that states its contrasts and its
  reading rule before any score is computed. Without that amendment nothing
  is scored.

## What was looked at before this protocol was fixed

Only catalogue facts and text, never a point density or a tree table:

- the landing pages and Fairdata catalogue (Metax) records of the three
  releases below, and their file lists with sizes and SHA-256 sums;
- a search of the Fairdata catalogue for other Evo releases, with their
  titles, descriptions and file lists;
- the text of the field study and of the benchmark paper it cites (see
  Sources), the archived web page of that benchmark, and the current state
  of that page's site;
- the reply of the Fairdata download service to one authorization request.
  A test of whether the service honours byte ranges fetched one terrestrial
  scan file in full (plot 1002, 133,512,831 bytes); the server ignored the
  range. The bytes at the start of the file were displayed; the header
  fields were not decoded and the file was deleted.

## Sources

Catalogue facts read on 7 December 2026 from
`https://metax.fairdata.fi/v3/datasets/<dataset>`.

| Release | DOI | Version, issued | Licence | Files | Bytes |
| --- | --- | --- | --- | ---: | ---: |
| Denser flight: ALS, 900 m, about 6 points/m², 5 September 2014 | [10.23729/397dd90d-3643-4228-9768-b76ce0b6a9ac](https://doi.org/10.23729/397dd90d-3643-4228-9768-b76ce0b6a9ac) | 1, 2023-04-14 | CC BY 4.0 | 119 | 27,733,698 |
| Sparse flight: ALS, 2,500 m, about 0.7 points/m², 22 May and 8 September 2014 | [10.23729/958d4b59-52f4-4d84-9306-5c21d244c7e3](https://doi.org/10.23729/958d4b59-52f4-4d84-9306-5c21d244c7e3) | 1, 2023-04-14 | CC BY 4.0 | 119 | 9,179,048 |
| Terrestrial scans, spring and summer 2014 | [10.23729/e417a814-5fde-45fb-9b4e-1a878366f662](https://doi.org/10.23729/e417a814-5fde-45fb-9b4e-1a878366f662) | 1, 2021-11-12 | CC BY 4.0 | 37 | 6,154,777,678 |

All three are published by the University of Eastern Finland in the
Fairdata IDA catalogue with access type "Open". **Access route:** each file
is fetched without a login, request or agreement: a `POST` of
`{"cr_id": <dataset>, "file": <pathname>}` to
`https://etsin.fairdata.fi/api/download/authorize` returns a one-file URL
on `download.fairdata.fi`. **Terms:** CC BY 4.0, which requires
attribution; the data are not redistributed by this repository. The file
list is pinned in [evo-release-files.json](evo-release-files.json).

The two ALS releases describe their files as LAS 1.2 clouds of a 25 m
radius around each sample plot's centre, in "EUREF-FIN (ETRS89)", named by
a four-digit plot number. The terrestrial release describes multi-scan
clouds of five scan positions per plot, registered with targets measured by
real-time kinematic GNSS, with heights normalized above the ground.

**Tree-level field reference.** The releases name no tree table. The 2014
terrestrial release points to Liang and others (2018) for its acquisition,
and the 2019 terrestrial release of the same 37 plots
([doi:10.23729/b6e7c1bc-69a9-401d-aad2-af4b0c062a25](https://doi.org/10.23729/b6e7c1bc-69a9-401d-aad2-af4b0c062a25))
to the field study below.

- **Field study.** Yrttimaa and others (2020), *Structural changes in boreal
  forests can be quantified using terrestrial laser scanning*, Remote
  Sensing 12(17), 2672, [doi:10.3390/rs12172672](https://doi.org/10.3390/rs12172672),
  CC BY 4.0. The publisher's site refuses automated requests from this
  machine; the text was read from the
  [University of Eastern Finland repository copy](https://erepo.uef.fi/handle/123456789/23921).
  It describes 91 sample plots of 32 m by 32 m established in 2014, of which
  37 were scanned and inventoried again in 2019. Tree positions were
  measured by hand on stem cross-sections of the terrestrial scans, then
  verified and completed in the field; in summer 2014 species, diameter at
  1.3 m (steel callipers, two perpendicular readings), height (electronic
  clinometer) and live or dead status were recorded for every tree above
  5 cm in diameter. The article has no data availability statement and
  names no published tree table.
- **Benchmark paper.** Liang and others (2018), *International benchmarking
  of terrestrial laser scanning approaches for forest inventories*, ISPRS
  Journal of Photogrammetry and Remote Sensing 144, 137–179,
  [doi:10.1016/j.isprsjprs.2018.06.021](https://doi.org/10.1016/j.isprsjprs.2018.06.021),
  CC BY-NC-ND 4.0, read from the
  [University of Eastern Finland repository copy](https://erepo.uef.fi/handle/123456789/6864).
  It used 24 of the Evo plots, with a reference made in May to August 2014
  in the same way, height measured with a Vertex 3.0. It states that the
  scans and reference of six of the 24 plots are open for non-profit
  research at `http://laserscanning.fi/tls-benchmarking-results/`.

The catalogue search found two other open Evo releases with tree-level
tables, both assessed under the same rules: terrestrial scans with tree
attributes from 55 plots in spring 2024
([doi:10.23729/c79e6546-756a-46a8-81a7-9520b8852056](https://doi.org/10.23729/c79e6546-756a-46a8-81a7-9520b8852056)),
whose diameters are measured on the 2024 scans, and point clouds of 302
conifers scanned in 2014 and 2023
([doi:10.23729/fd-46a3dc10-c2b3-3720-98a9-f41fd5e0ce29](https://doi.org/10.23729/fd-46a3dc10-c2b3-3720-98a9-f41fd5e0ce29)),
whose one table its description gives as tree id, age, species, ring width
and wood density. A release of raw Evo scans is "restricted use".

Whether any tree table can be obtained by open access is part of stage 1
(see Reference admission). Stage 1 contacts nobody, creates no account and
accepts no agreement. A source that needs a login, a request or an
agreement is recorded with that as its access route and is not open.

## Download

Plot-level files only, each checked against the pinned size and SHA-256 and
recorded with its URL, size, SHA-256 and access date. All plots common to
the two flights total under 25 GB (37 MB of ALS and 6.2 GB of terrestrial
scans), so every file of the three releases is fetched. The terrestrial
scans are used only for their headers: coordinate system and extent. Raw
files sit on an external drive linked into the job directory.

## Crosswalk

For every plot number found in any of the three file lists:

- **Plot identifier.** The four digits before `.laz` in the ALS file names
  and before `_hnorm.laz` in the terrestrial ones.
- **Footprint of each ALS cloud.** Its centre is the midpoint of the X and
  Y range of its points; its radius is the largest distance of a point from
  that centre; its extent is the convex hull of its points.
- **Footprint of each terrestrial cloud.** The X and Y bounding box of its
  header, and that box's centre.
- **Geometry join.** A sparse cloud joins a dense cloud when each is the
  other's nearest by centre and the centres lie within 5 m. A terrestrial
  cloud joins a dense cloud when each is the other's nearest by centre and
  the dense centre lies inside the terrestrial box. When the terrestrial
  boxes are not in the ALS coordinate frame (no box lies within 1 km of any
  ALS centre), the terrestrial geometry join is reported as impossible.
- **Disagreement.** For each plot, whether the identifier join and the
  geometry join pair the same files. Every disagreement is listed.
- **Flight dates.** From each point's GPS time. When the header marks
  adjusted standard GPS time, the date is the UTC date of that time (GPS
  minus 16 leap seconds, the 2014 value). When it marks GPS week time, the
  weekday is read from the seconds of the week and matched to the dates
  that release states (5 September 2014 for the denser flight; 22 May and
  8 September 2014 for the sparse one); a weekday that matches no stated
  date, or more than one, leaves the date unresolved. A plot's date is the
  date of most of its points; the share of points on other dates is
  reported.
- **Gap.** Days from the sparse flight's date to the denser flight's date,
  per plot.
- **September subset.** Plots whose sparse cloud was flown in September,
  reported apart from the May plots.

## Checks on the clouds

Per plot and flight, all recorded, none gating unless stated:

- the coordinate system in the header (horizontal and, if present,
  vertical), against the releases' "EUREF-FIN (ETRS89)";
- whether heights are ellipsoidal or orthometric, as the header or the
  release states; when neither does, it is recorded as not stated, with the
  plots' median ground elevation;
- the vertical offset between the flights: the median, over the sparse
  flight's ground points inside the footprint, of their elevation minus the
  denser flight's ground surface (a TIN of its class 2 points, read at
  0.5 m with bilinear interpolation);
- classification codes and their counts, and whether class 2 (ground) is
  present;
- `ReturnNumber` and `NumberOfReturns`: their ranges and the share of
  points where either is zero or the return number exceeds the number of
  returns;
- scan angle: range and median absolute value;
- GPS time encoding and whether GPS times separate pulses: the share of
  pulses (runs of equal GPS time, as `lidR::retrieve_pulses` forms them)
  that hold more than one first return. Times separate pulses when that
  share is at most 1%, the limit of the repository's pulse thinning.

No horizontal registration between the flights is estimated in stage 1.

## Common plots and densities

- **Common plot.** A plot held by both ALS releases, joined both by
  identifier and by geometry, whose footprint (below) lies inside the convex
  hull of each flight's points.
- **Footprint.** A disc of 17.5 m radius around the denser cloud's centre,
  962.1 m². A 5 m cell of the thinning grid spans at most 7.07 m, its
  diagonal, so every cell that reaches the footprint lies within 24.57 m of
  the centre, inside the released 25 m disc: no cell that the released disc
  cuts, and that thinning therefore leaves denser, enters the footprint.
- **Points counted.** Every point except classes 7 and 18 (noise) and
  points flagged withheld. A first return has `ReturnNumber` 1.
- **Densities.** All-return and first-return density of each flight: the
  points inside the footprint, boundary included, divided by its area.
- No height normalization is done in stage 1.

## Thinning design

Frozen here and executed in stage 1 when the clouds can be obtained:

- **Root.** A new folder under the job directory (`<job>/evo/frozen_v1` by
  default). A folder that already holds anything is refused, and nothing
  is written to any other root.
- **Inputs.** For each common plot, the whole released denser cloud and the
  whole released sparse cloud, with classes 7 and 18 and withheld points
  dropped, put in the canonical point order and coordinate snapping of the
  NEON frozen clips (`frozen_canonical`).
- **Target.** The sparse flight's all-return density on the plot's
  footprint.
- **Thinning.** The repository's seeded point thinning, as
  `freeze_clips.R` thins a rung: `set.seed(seed)` then
  `lidR::decimate_points(las, lidR::homogenize(density = target, res = 5))`
  on one lidR thread. Each 5 m cell keeps at most `round(25 × target)`
  points.
- **Seed.** One per plot, `seed_for("EVO", <plot>, "matched")`, the
  function `freeze_clips.R` and `freeze_newfor.R` use to derive seeds.
- **No upsampling.** When the target is at least the denser flight's
  all-return density on the footprint, the plot is recorded as
  "upsampled" and no thinned cloud is written.
- **Recorded.** Per plot: the target, the seed, and the thinned cloud's
  all-return and first-return density on the footprint beside the native
  sparse flight's.
- **Written.** Per common plot, the canonical denser, sparse and thinned
  clouds, and a record of the plot's values; for the root, the crosswalk,
  the checks, the densities, the reference admission and a run record with
  the SHA-256 of the inputs, this protocol and every R file the freeze
  sources. A manifest of every file's SHA-256, written last, seals the
  root.

If the clouds cannot be obtained, the design stays written down here and is
not executed.

## Reference admission

Per plot. A plot's reference is **admissible** when all of these hold:

1. individual-tree positions are published in a documented coordinate
   system, with a stated survey method;
2. diameters were measured in the field between 2013 and 2015;
3. at least six live trees with a diameter of at least 10 cm stand inside
   the plot as the reference bounds it.

Recorded separately, not gating: whether positions come from a field
survey or from the terrestrial scans, and whether heights were measured in
the field, taken from the scans, or are absent. Positions are taken as
published: no tree map is fitted or shifted to the airborne data.

"Published" means obtainable by open access: downloadable without a login,
a request or an agreement. If no tree-level reference can be obtained that
way for any plot, stage 1 ends with **reference not accessible**, and the
report says exactly what was tried and what would be needed.

## Stage 1 reading

Stated per plot and in total:

- plots common to both flights;
- plots with an admissible reference, and of those, the common plots;
- plots in the September subset, and how many of them have an admissible
  reference;
- whether stage 2 is possible: it needs at least ten common plots with an
  admissible reference. Fewer than ten means stage 2 is not run, by this
  protocol.

## Limits known in advance

- The sparse flight's month differs from the denser flight's on most plots
  (May against September): leaf-off broadleaves and spring conditions
  against late summer. Only the September subset is free of that.
- Point thinning drops single returns, a sparse flight whole pulses; the
  first-return densities recorded here show how far that matters on Evo.
- The field reference of 2014 was mapped on the terrestrial scans, so
  positions are not independent of a laser instrument, though they are of
  the airborne ones.

## Deviations

Any departure from this protocol is listed in the report with its reason.

## Amendments before the run

The first version was committed at 17:22 UTC on 7 December 2026. While the
code was written against it, and before any cloud was read, any density
measured or any tree table counted, these changes were made:

- **Footprint radius.** The first version used 20 m and said that the edge
  cells of the 5 m thinning grid could not enter it. That was wrong: a cell
  touching a 20 m disc can reach 27.1 m from the centre, beyond the released
  25 m disc. The radius is now 17.5 m, for which the statement holds.
- **Order of steps.** Classes 7 and 18 and withheld points are dropped
  before anything else is computed on a cloud: its footprint, its date and
  every check. The numbers dropped are recorded. A noise point far from the
  plot would otherwise move a footprint's centre.

## Amendment 2, after the stage 1 results

Appended on 7 December 2026, after stage 1 had run and its report had been
reviewed. Nothing above this section was changed; where the opening says the
protocol was amended once, it means the first amendment. The sealed root is
not rebuilt and no admission, density or thinning value changes. What
follows corrects statements and records what was added once the results
were known; nothing added decides anything.

- **Amendment 1's wording.** It says the changes came before "any tree table
  counted". By then the plot column of the open 302-conifer table had been
  read and its 56 plot numbers listed. The accurate wording is: before any
  tree table was counted against a gate.
- **The September subset.** "Limits known in advance" says that only the
  September subset is free of the difference in month. Under the protocol's
  rule (the date of most of a plot's sparse points) that does not hold: 24
  of the subset's 29 plots hold 27 to 50% of their sparse points from
  22 May. Only the five plots flown on 8 September alone are free of it.
  Splitting each sparse cloud by date would give a September-only native
  cloud on 52 plots; a later stage may choose that.
- **What first-return densities can show.** "Limits known in advance" says
  the recorded first-return densities "show how far" thinning single returns
  instead of whole pulses matters on Evo. They cannot. Point thinning keeps
  the denser flight's mix of returns, and the two flights have about the
  same share of first returns (0.48), so the thinned clouds match the native
  first-return density by construction. What thinning changes is the number
  of pulses, each a line of sight: the thinned clouds hold more pulses with
  fewer returns each. That is measured after the review, from the sealed
  clouds, by `scripts/analyze_evo_stage1.R`. Point thinning stays the frozen
  design because the question is about the repository's point thinning;
  thinning by whole pulses (`frozen_thin_pulses`), which GPS time allows on
  Evo, is a candidate second arm for a later stage.
- **The outcome label.** During stage 1 the code that names the outcome was
  changed: a dry run printed "fewer than ten admissible plots", and the
  changed code prints "reference not accessible". Both facts stand and are
  stated together: no plot has an admissible field tree reference (0 of
  119; ten are needed), and the 2014 field reference is not openly
  accessible. Whether a second stage runs does not depend on the label.
- **Added after the results.** The pulse, strip and footprint-date analysis
  above; a stop when GPS times read as adjusted standard time fall outside
  the stated flight dates; and the SHA-256 of the open tree table, now
  pinned and verified. The vertical datum check against the 2024 scans is
  not among them: it is beyond the protocol, was written during stage 1,
  and ran on the sealed root within two minutes of the freeze, before the
  review. The root's
  clouds and tables are unaffected. A freeze with the current code would
  record other code and source hashes, and so get another root id.
- **A later stage would need more than a reference.** A tree table obtained
  by request is not published, so it fails the first admission rule; using
  one needs an amendment. The field plots' numbers must map to the airborne
  plot numbers. The six benchmark plots carry a restriction to non-profit
  research.
