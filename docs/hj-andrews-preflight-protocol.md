# HJ Andrews Experimental Forest: preflight protocol

Declared on 7 December 2026, before any stem table is counted against a gate
and before any LiDAR density is measured. This preflight decides whether the
H.J. Andrews Experimental Forest in the western Cascades of Oregon can join
the benchmark as a site of tall Douglas-fir and western hemlock forest, using
public sources only. It is score-blind: no detector is run, no stem is
matched and nothing is scored. The findings will be written to
`results/hj-andrews-preflight-results.md`.

The best stem data at the site, the forest dynamics plots, are said to be
available on request from their investigators. Sending such a request is the
repository owner's decision and is not part of this study. The study
establishes what can and cannot be done without it, and what exactly a
request would have to ask for.

## What was read before this declaration

On 7 December 2026, before this file was written, the following were read.
No data table was downloaded, no stem was counted and no point cloud was
read.

- The index of the Andrews Forest data catalogue
  (<https://andrewsforest.oregonstate.edu/data/datacatalog>, 230 records),
  the index of the older catalogue site
  (<https://andlter.forestry.oregonstate.edu/data/>, 247 codes, 17 of them
  absent from the current index), and the package identifiers of the
  `knb-lter-and` scope on the Environmental Data Initiative (EDI) portal
  (164 identifiers, six absent from the current catalogue).
- Catalogue pages and metadata of the permanent-plot tree data `TV010`, the
  common permanent-plot data `TP001` and the watershed data `TP091` (older
  site), the boundary `GI006`, the LiDAR records `GI010`, `GI011` and
  `GI013` (older site), the meteorological stations `MS001`, and the maps
  and aerial imagery page.
- The download route of the current catalogue, the EDI portal and the EDI
  application programming interface (API), without completing any of them.
- Footprint metadata of public LiDAR: the USGS work-unit layer, the Oregon
  Department of Geology and Mineral Industries (DOGAMI) project layers, the
  NOAA Digital Coast footprints and the file listings of its public bucket.

These readings shaped the rules below. Six of them matter:

1. Every data-table download of the current catalogue redirects to a data
   user registration form that asks for a name, an e-mail address, an
   affiliation, a proposed use and agreement to a data use agreement.
2. The EDI portal shows its package pages only after an automated human
   verification check, and the EDI API refused every public call tried.
3. In `TV010` the table with tree positions holds local coordinates within
   each stand. Its catalogue note says that entry into it stopped in 2010
   and that "master treeid data and spatial coordinates are stored in
   TP001".
4. On the older catalogue site, `TP001` entity 14, "Spatial data for
   Individual tree position", lists UTM fields per tree and is marked
   "Data not online".
5. The point clouds of the 2008 and 2011 Andrews flights are available on
   request only; their derived rasters are online.
6. Several other flights over the forest, from 2008 to 2021, have public
   point clouds at NOAA Digital Coast or in the USGS 3D Elevation Program
   (3DEP).

## Scope and separation

- Every output lives under `<job>/hja_preflight`, where `<job>` is
  `CLAUDE_JOB_DIR`. Nothing is written under `<job>/neon`, `<job>/ofo`,
  `<job>/paper_runs*` or any other existing job directory.
- No detector is run, no stem is matched to the LiDAR, nothing is scored and
  no clip is frozen.
- Stem positions are taken as published. No stem map is fitted, shifted or
  registered to a canopy model. The
  [first Open Forest Observatory preflight](../results/ofo-preflight-results.md)
  found no registration method that passed its known-truth test, and this
  study does not reopen that question. A dataset whose positions are local
  plot coordinates without surveyed corners cannot be placed and does not
  qualify.
- A change to a rule after its first use is a dated amendment at the end of
  this file, with its reason. Results obtained before the change stay
  reported.

## Access rules

- **Public** means that anyone can download the file without an account, a
  registration form, a request or contact with a person. A file behind a
  registration form is recorded as "registration form"; a file that its
  catalogue lists as not online, or offers only on request, is recorded as
  such.
- This study does not create accounts, fill in registration or request
  forms, pass human verification checks or contact anyone. It does not use
  a direct file address to step around a form. It reads the metadata of
  such files and records their access route, and it does not read their
  contents.
- No personal details are sent in any request; the client names itself
  generically.
- Every downloaded file is recorded with its address, size, SHA-256 digest
  and retrieval time in `docs/hj-andrews-preflight-sources.json`, together
  with the catalogue facts the results rely on, each with its
  address and access date.

## Reference inventory

The inventory covers every public dataset at the Andrews Forest that holds
individual trees. It is built in four steps.

1. **Title screen.** Every record of the current catalogue index is kept
   when its title or index abstract contains one of these words: tree,
   trees, stem, stems, DBH, diameter, diameters, stand, stands, plot, plots,
   mapped, stem map, canopy, biomass, forest structure, old-growth, LiDAR.
   Records only on the older site are screened on their title, and `TP001`
   is added because `TV010` names it as the store of tree positions. EDI
   identifiers absent from both catalogues are screened on a title where one
   can be found and are otherwise listed as not screened.
2. **Tree tables.** The metadata of each kept record is read. A record holds
   individual trees when one of its tables has a tree identifier (an
   attribute named like `TREEID`, `TREE_ID`, `TREENO`, `TREE_NO`, `TREE` or
   `TAG`) and a diameter (an attribute named like `DBH` or containing
   `DIAM`).
3. **Andrews coverage.** A record is at the Andrews Forest when its
   catalogue bounds intersect the bounds of the forest's administrative
   boundary (`GI006`: 122.260544 to 122.099675 W, 44.197854 to 44.282118 N).
   A record without bounds is at the Andrews Forest when its title names the
   forest or one of its watersheds.
4. **Reading.** For each record that passes steps 2 and 3, the methods,
   table descriptions and attributes are read by hand, and these fields are
   recorded with the address and access date of each fact:
   - what a row of each tree table is;
   - whether tree positions exist, and in which coordinate system:
     projected, geographic or local plot coordinates;
   - how positions were surveyed and their stated accuracy;
   - whether plot corners or centres have surveyed coordinates;
   - diameter and height fields, and whether heights were measured or
     modelled;
   - census years, status codes, access route and licence.

A map derived from a model or from LiDAR is recorded as such and is never a
field reference.

**Terms used in the decision.**

- *Surveyed corners* means coordinates in a documented coordinate system,
  stated in the documentation or in a public table, that tie a plot's local
  frame to the ground: two points of the frame, or one point and the
  documented azimuth of the frame's axes. A table of stand reference points
  whose relation to the local frame is neither documented nor readable does
  not establish surveyed corners.
- *Stated accuracy* means a horizontal accuracy in units of length, given in
  the dataset's documentation or in a linked report, for the stem positions
  or, for local coordinates, for the surveyed corners. A per-record error
  field counts when its unit is documented as a length and the records can
  be read. The accuracy of the within-plot mapping is recorded where it is
  stated; it is not required.
- A *plot* is the smallest unit of a dataset with its own census record (a
  stand and plot number in the permanent-plot data).
- A *census* is a remeasurement year of a plot in the dataset's activity
  history or tree table.

**Reference population.** Where a dataset qualifies, its reference stems
are stems recorded live, under the dataset's own status codes, with a
diameter of at least 10 cm in the census nearest a public flight, in plots
that hold at least six of them. The nearest census is the one with the
smallest gap in years to the year of a public flight whose density was
measured; a tie goes to the later census. Plots and stems under this gate
are counted per dataset. The same count is made for a dataset with public
tables that fails only on positions, and is then reported as the population
a request could make usable, not as a reference.

## LiDAR inventory

Every airborne LiDAR acquisition over the forest is listed from these
sources: the Andrews catalogue (`GI010`, `GI011`, `GI013` and the maps
page), the 3DEP Entwine index read with
[ept_discovery.R](../scripts/ept_discovery.R), the USGS work-unit layer, the
DOGAMI project layers and the NOAA Digital Coast footprints. The query
extent is the `GI006` bounds above.

For each acquisition the inventory records its access route, year and
dates, sensor where stated, coordinate system and vertical datum, and
nominal density as stated, with its unit (pulses, points or first returns
per m²) and source. A **public flight** is one whose point cloud is public
in the sense above.

**Density measurement.**

- Density is measured on the footprints of the candidate plots of
  qualifying datasets only, a few plots pulled as small boxes.
- If no dataset qualifies, density is measured on one box of 1 ha instead,
  so that the flights can be compared, and the results say that this is
  what was done. The box is a 100 m square in UTM zone 10N (EPSG:32610),
  with sides along the grid axes, centred on the published position of the
  Primary Meteorological Station (`MS001`: 122.255941 W, 44.211893 N, 436 m),
  which stands in the headquarters clearing, so that the box holds clearing
  and forest edge. The box is fixed here and is not moved after any point is
  read.
- Every public flight that covers the box is pulled, as a small box and
  never as a whole delivery: an Entwine resource through PDAL's EPT reader,
  a NOAA cloud through its cloud-optimised tile found from the dataset's
  tile index. Classes 7 and 18 are dropped in the PDAL pipeline with
  `filters.expression`, never with `filters.range`, which joins ranges on
  one dimension with "or" and keeps every point. Points are reprojected to
  EPSG:32610 before anything metric is computed, and clouds are stored in
  LAS point format 1, which keeps GPS times intact.
- Returns flagged withheld are dropped when a cloud is measured, as in the
  benchmark's other readers. All-return and first-return density are
  counted inside the box and divided by its area, 10,000 m², and reported
  separately. Flight days come from the GPS times of the returns where the
  times are adjusted standard GPS time.
- A density counts as measured when at least 99% of the box's 5 m cells
  hold a kept return. Other pulls are reported with their coverage.
- The job directory stays under 5 GB. R runs single-threaded.

## What the site would add

The results state, from the
[Pacific Northwest extension](../results/pacific-northwest-extension-results.md),
which forest types and densities Wind River (WREF) and Abby Road (ABBY)
already cover, and from the catalogue facts gathered here what the Andrews
Forest would add beyond them. They report this without arguing either way.

## Decision rule

| Criterion | Met when |
| --- | --- |
| C1, positions | A public dataset has field-surveyed stem positions in a documented projected or geographic coordinate system, or local coordinates with surveyed corners, with a stated accuracy of 2 m or better |
| C2, plots | The same dataset has at least five plots that pass the six-stem gate of the reference population, counted on its public tables |
| C3, timing | The same dataset has a census within four years of a public flight whose native first-return density was measured |

- **Go** only when one dataset meets C1, C2 and C3. A go authorises a clip
  freeze and a detector protocol, and nothing more.
- Otherwise the result is **hold: needs the investigators' data**, and the
  results list the exact fields, census years, plots and coordinate
  information that a request would need to ask for.
- A criterion that cannot be checked because the file it needs is not
  public is not met, and the results say so.
- Missing measured heights are a stated deviation, not a criterion.

## Amendment 1: clouds with more than seven returns (7 December 2026)

**Reason.** The 2020 Forest Service cloud pulled over the density box
records up to nine returns per pulse. LAS point format 1 holds return
numbers up to seven, so its copy in that format did not match the pulled
cloud, and the stage stopped before any density was written.

**Rule.** A pulled cloud with a return number above seven or a class above
31 is stored as the uncompressed LAS 1.4 point format 6 file it was pulled
as. The corrupted GPS times seen in the first Open Forest Observatory
preflight came from the compressed formats 6 to 10, not from format 6
itself. Densities are measured on the pulled file before it is stored, so
this rule changes no measurement.

## Amendment 2: the reference screen (7 December 2026, 22:16 +04:00)

**Reason.** This amendment records after the fact two changes made after
the first screen run and before any stem table was counted (none ever was),
which were not written here at the time; and it corrects the screen, as
described below.

- **Changes made without an amendment.** The tree-identifier match of step 2
  was widened from the listed names to any name containing `TAG`, reading
  "named like `TAG`" as including `STEMTAG`; this added `TP041`. The second
  screen run used the widened match at about 21:30 +04:00, before any
  density was measured. `TV081`, whose entities are GIS layers without an
  attribute list and so cannot pass step 2, was added to the inventory by
  name, because the dataset plan names it as the catalogue's stem map. That
  addition was first recorded in the commit of the hand readings at 21:43
  +04:00, after the first densities had been written at about 21:38.
- **Correction.** The widened match also accepted names such as
  `DECAY_STAGE`, and the name `TREENR` of the cone-production record `TV019`
  was not matched. From now on a tree identifier is an attribute whose name
  contains `TREEID`, `TREE_ID`, `TREENO`, `TREE_NO`, `TREENR`, `TREE_NR` or
  `TREENUM`, the name `TREE`, or a name ending in `TAG`, `TAGNO`, `TAG_NO`,
  `TAGNUM` or `TAG_NUM`. The screen is rerun from the saved pages with this
  rule; no page is fetched again unless it is missing.
- **Recorded limits.** Step 2 cannot see tables delivered as GIS layers
  without an attribute list. The title screen as implemented also accepts
  "stem maps" and "old growth" written without a hyphen. Both are reported
  in the results.

The decision rule and every other step are unchanged.
