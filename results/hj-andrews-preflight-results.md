# HJ Andrews Experimental Forest: preflight results

Checked on 7 December 2026. Later the same day the screen, the access
routes, the request list and several statements were corrected, under the
protocol's second amendment (22:16 +04:00), and the tables were written
again from saved inputs by the committed code. This preflight asks whether
the H.J. Andrews Experimental Forest in the western Cascades of Oregon can
join the benchmark as a site of tall Douglas-fir and western hemlock
forest, from public sources only. A file is **public** here,
as the [preflight protocol](../docs/hj-andrews-preflight-protocol.md)
defines it, when anyone can download it without an account, a registration
form, a request or contact with a person. The protocol was committed before
any stem table was counted and before any LiDAR density was measured; two
dated amendments followed. The study is score-blind: no detector was run,
no stem was matched and nothing was scored.

**Decision: hold: needs the investigators' data.** Criterion C1 asks for
field-surveyed stem positions that can be placed in a documented coordinate
system with a stated accuracy of 2 m or better. No dataset at the forest
meets it. Criteria C2 (at least five plots holding six reference stems) and
C3 (a census within four years of a public flight whose density was
measured) are not met under the protocol's rule for files that are not
public; they were not evaluated, because no tree table could be read.
Registering with the catalogue, which is the repository owner's decision,
would let C2 and C3 be evaluated for the permanent-plot data (`TV010`) and
would not change C1.

- **Positions.** The inventory holds 16 tree datasets. The permanent-plot
  tree data (`TV010`) give positions in local coordinates, with no
  documented tie to surveyed corners and no stated accuracy, and their
  catalogue says that tree coordinates are now kept in another dataset
  (`TP001`), whose table of tree positions with UTM fields is "Data not
  online". Twelve datasets hold no stem positions at all, one locates a few
  sap-flow trees on an unexplained grid, and the catalogue's stem map
  (`TV081`) was derived from the 2008 LiDAR.
- **Access.** Every tree table of the Andrews catalogue sits behind a data
  user registration form. The Environmental Data Initiative (EDI)
  repository shows its package pages only after an automated human
  verification check, and its programming interface refused every public
  call tried. No form was filled in and no check was passed, so no stem was
  counted and no census year was read.
- **LiDAR.** Seven public point-cloud collections overlap the forest's
  bounding box, and five of them, flown from 2011 to 2021, cover the 1 ha
  box declared at the edge of the headquarters clearing. There they hold 8.5
  to 24.8 first returns per m² and 10.1 to 44.8 returns per m². These
  figures compare flights; they are not a forest density. The point clouds
  of the 2008 Andrews flight are available on request only; the 2011
  flight, also listed as on request by the Andrews catalogue, is public at
  Digital Coast, a service of the National Oceanic and Atmospheric
  Administration (NOAA).
- **Forest dynamics plots.** No record of the dynamics plots was found in
  the Andrews catalogue or among the identifiers of its EDI scope, and the
  network's site page did not open. They remain the request route named in
  the [dataset plan](../docs/dataset-research-and-sweep-plan.md).

## Decision

| Dataset | C1, positions | C2, plots | C3, timing | Reason |
| --- | --- | --- | --- | --- |
| `TV010` permanent plots | not met: local coordinates, no documented tie to surveyed corners, no stated accuracy | not met (not evaluated: tables behind the registration form) | not met (not evaluated: census years are in those tables) | Positions cannot be placed |
| `TP001` permanent-plot common data | not met: UTM fields listed, table not online; zone, datum, method and accuracy not documented | not met (not evaluated: position table not online) | not met (not evaluated: older-site data links not tested, apart from one that answered with the catalogue index) | Positions not public |
| `TW003` sap flow | not met: grid positions of a few sap-flow trees, unit "number", no frame | not met (not evaluated) | not met (not evaluated) | Positions cannot be placed |
| `TP073` Watersheds 1 and 3 | not met: trees located by plot quarter only; plot centres by GPS without stated accuracy | not met (not evaluated) | not met (not evaluated) | No stem positions |
| `TP091`, `TP114`, `TP041`, `FS123`, `DF028`, `TV009`, `TP120`, `TP088`, `TV052`, `TV019` | not met: no stem positions (`FS123` records an azimuth without a distance, `TV052` a plot quarter) | not met (not evaluated) | not met (not evaluated) | No stem positions |
| `DF014` fire history | not met: stumps, site positions only | not met (not evaluated: not a reference of live trees) | not met (not evaluated) | Not a stem reference |
| `TV081` LiDAR metrics | not met: stem map derived from the 2008 LiDAR | not met (not evaluated: not a field reference) | not met (not evaluated: not a field reference) | Not a field reference |

A go needs one dataset that meets all three criteria. None meets C1, so the
result is hold whatever the census years or plot counts turn out to be.
`tables/criteria.csv` stores C2 and C3 as missing values with these
readings, and the decision function counts a missing value as not met.
Missing measured heights would have been a stated deviation, not a
criterion; the permanent-plot heights end in 2004.

## What was run

| Stage | Writes under `work/hja_preflight` |
| --- | --- |
| `catalogue`: catalogue indexes, title screen, metadata of kept records, access routes | `sources/catalogue/`, `tables/screen.csv`, `entities.csv`, `attributes.csv`, `files.csv`, `edi_routes.csv` |
| `inventory`: hand readings of the inventory, Andrews stands of the permanent plots | `tables/reference_inventory.csv`, `tv010_sampling_units.csv` |
| `lidar`: acquisitions over the forest, small-box pulls or their stored copies, density | `sources/lidar/`, `ept_discovery/`, `lidar/clouds/`, `tables/lidar_sources.csv`, `density_box.csv`, `density.csv`, `pulls.json` |
| `decision`: criteria, decision, census windows per stand, request list, sources record | `tables/criteria.csv`, `decision.csv`, `stand_census_windows.csv`, `request_list.csv`, `request_list.md`, `hj-andrews-preflight-sources.json` |

All four stages are in [preflight_hj_andrews.R](../scripts/preflight_hj_andrews.R),
with its pure helpers, the hand readings and the declared catalogue facts in
[hja_preflight_lib.R](../scripts/hja_preflight_lib.R). Addresses, sizes,
SHA-256 digests and retrieval times of every fetched file, the files read
before the declaration, the pull record of every cloud and the catalogue
facts with their access dates are in
[hj-andrews-preflight-sources.json](../docs/hj-andrews-preflight-sources.json).

The revised tables come from a rerun on saved inputs. It fetched no
catalogue page, reused the stored answers of the access-route checks and
measured the stored copies of the five clouds, checked against their
SHA-256 digests. It did read the NOAA tile indexes again for the box,
which is metadata, not points. Four code paths were never exercised,
because no tree table was public: the reference gate, the choice of the
nearest census, and the computation of C2 and C3; they are covered by unit
tests only. The protocol's branch that measures density on the footprints
of a qualifying dataset's plots is not implemented, because no dataset
qualified.

## Catalogue screen

| Source | Records | Pass the title screen (step 1) | Hold a tree table (step 2) | At the Andrews Forest (step 3) |
| --- | --- | --- | --- | --- |
| Current Andrews catalogue | 230 | 86 | 17 | 13 |
| Older catalogue site, codes absent from the current one, and `TP001` | 18 | 8 | 3 | 2 |
| EDI identifiers absent from the current catalogue | 6 | 0 | — | — |
| Total | 254 | 94 | 20 | 15 |

`TV081` is added by name, so the inventory holds 16 datasets.

- **Step 2 as amended.** After the first screen run, and before anything
  was counted, the tree-identifier match was widened to any name containing
  `TAG`, which added `TP041` (`STEMTAG`). That match also accepted names
  such as `DECAY_STAGE`, and `TREENR` was missed; both were corrected by the
  protocol's second amendment, and the screen was rerun from the saved
  pages. It added the cone-production record `TV019`, whose diameter
  table carries `TREENR`, and removed nothing; `TV019` has no positions,
  so the decision does not change.
- **Blind spot of step 2.** Records whose entities are GIS layers have no
  attribute list, so step 2 cannot see a tree table among them. Eleven kept
  records are of this kind: `DF020`, `DH001`, `GI010`, `GI011`, `HF013`,
  `SP028`, `SP029`, `SP030`, `TV062`, `TV080` and `TV081`. The mat
  transects of `SP029`, for example, are in "xy coordinates, not tied to
  real world coordinates". None was read by hand except `TV081`.
- **Title screen.** The implemented word list also accepts "stem maps" and
  "old growth" without a hyphen, two variants the protocol does not list.
  Only one record, the stream-temperature record `HT006`, passed because of
  them, and it holds no tree table.
- **Records away from the forest.** Five records hold tree tables away from
  the forest or were judged so: the Demonstration of Ecosystem Management
  Options study (`TP104`), the Rogue River-Siskiyou plots (`TP122`),
  Torrey-Charlton (`TV045`) and a Washington old-growth stand (`TV069`),
  all by their catalogue bounds; and the experimental gap study (`TV025`),
  excluded by its title alone, because the older site gives no bounds. Its
  data are restricted, and one of its entities, "Tree locations within each
  gap", is not online; whether any gap lies in the forest was not checked.
- **EDI identifiers.** All six identifiers absent from the current
  catalogue are titled in the DataONE metadata search saved before the
  declaration: watershed boundaries and gaging stations, a visitor survey,
  an arts and humanities record, the Discovery Trail record, a vegetation
  history and an air-quality sensor. Four match a catalogue record by
  title: three older-site records (`SS003`, `SS005`, `SS006`) and the
  current `TP119`, filed there under another package number. The gaging
  stations and the air-quality sensor match no record in the saved indexes.
  None holds trees, and none is the dynamics plots.

## Reference inventory

Facts are from each record's catalogue page and metadata document, accessed
on 7 December 2026 (current site
`https://andrewsforest.oregonstate.edu/data/datacatalog/<code>`, older site
`https://andlter.forestry.oregonstate.edu/data/abstract.aspx?dbcode=<code>`).
The record period is the temporal coverage stated on the catalogue page;
census years per plot could not be read.

| Dataset | What a row is | Tree positions | Survey and stated accuracy | Plot corners or centres | Diameter; height | Record period | Status codes | Access | Licence | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `TV010` v29, `knb-lter-and.2742.29` | One tagged tree at one census (entity 2, 611,570 records); positions in entity 1 (51,491 trees, entry stopped in 2010) | Local `XCOORD`, `YCOORD` in m; "plot-specific" in the abstract, "within stand" in `TP001`; origin and axes not on the page | Staked 25 m subplots, trees mapped on a 5 m string grid; the field methods cite an attached sheet the page does not include; no accuracy stated | Entity 7: 129 GPS reference points with transect, plot number, datum, elevation and its standard deviation in m, UTM fields in m, and latitude and longitude standard deviations in "decimal degrees" (0.08 to 76.51); relation to the frame not documented | DBH to 0.1 cm; heights measured with distance and angles on selected trees, last in 2004 | 1910 to 2023; plots censused every 5 or 6 years | 1 living, 2 ingrowth, 3 fused, 6 dead, 9 missing; mortality table | Registration form; EDI behind human verification; EDI interface refused | CC BY 4.0 | Local coordinates without surveyed corners |
| `TP001` (older site only) | One tree ever tagged; one tree at one census; one tree position | Entity 14: `XUTM`, `YUTM`, `XCOORD`, `YCOORD`, reference point, distance, direction | Not documented | Not documented; plot and stand entities not online | DBH; no heights | 1910 to present | `TREE_STATUS` | Entities 4, 5, 13 and 14 "Data not online"; the data links of the others were not tested, apart from one that answered with the catalogue index | Not stated | Positions not online |
| `TP091` (older site only) | One tree in 1982 (entity 13) | None | Not applicable | Stake bearings for microplots | Core height only | 1981 to 1993 | Not listed | Every entity "Data not online" | Not stated | No stem positions |
| `TP073` v19 | One tagged tree at one census in a 250 m² circular plot, Watersheds 1 and 3 | Plot quarter only | Plot centres by differentially corrected GPS in 2004 (91 measured, rest interpolated); no accuracy stated | Centres in UTM zone 10 and NAD83 latitude and longitude; two reference trees per centre | DBH and basal diameter; heights in 1979 only | 1962 to 2022; trees every 2 to 6 years since 1979/1980 | Live or dead, vigour | Registration form | CC BY 4.0 | No stem positions |
| `TP114` v8 | One tree at one census in an 8.92 m radius plot, Watersheds 6 and 7 | None | Not applicable | Staked centres, no coordinates in the tables | DBH; heights of 3 to 5 trees per species and size class in 2016 | 1979 to 2021 | Status, vigour, main stem | Registration form | CC BY 4.0 | No stem positions |
| `TP041` v11 | One tagged stem at one census in a 10 × 15 m plot, Watershed 10 | None | Not applicable | Pipes at plot corners; "Plots have been GPS'd", no coordinates in the tables | DBH; no heights | 1973 to 2016 | Status, vigour | Registration form | CC BY 4.0 | No stem positions |
| `FS123` v2 | One tree or snag in a 0.1 ha plot | Azimuth from plot centre, no distance | Not applicable | Centres from a 50 m grid, no coordinates in the tables | DBH; heights on a subsample | 1997 to 2005 | Survival, condition | Registration form | Not stated ("N/A") | No stem positions |
| `DF028` v4 | One tree over 15 cm DBH in a 0.02 ha transect plot | None | Not applicable | Not in the tables | DBH; core height only | 2005 to 2010 | Status | Registration form | Not stated | No stem positions |
| `DF014` v9 | One stump sampled for fire history | Site position only (UTM zone 10) | Not documented | Not applicable | Stump diameter and height | 1996 to 1998 | Not applicable | Registration form | CC BY 4.0 | Not live trees |
| `TV009` v9 | One dendrometer tree, western US | None | Not applicable | Not in the tables | DBH; heights by dendrometer | 1976 to 1993 | Not listed | Registration form | Not stated | No stem positions |
| `TP120` v4 | One cored tree in a permanent plot | None | Not applicable | Not in the tables | DBH; no heights | 2000 to 2004 | Not listed | Registration form | Not stated | No stem positions |
| `TP088` v6 | One tree of a density experiment, per growth year | None | Not applicable | Not in the tables | DBH; heights measured | 1981 to 1996 | State, condition | Registration form | CC BY 4.0 | No stem positions |
| `TV052` v6 | One tagged tree at one census in a harvest-unit plot | Plot quarter only | Not applicable | Not in the tables | DBH; heights measured | 1999 to 2000 (page; the title says to present) | Status, vigour, canopy class | Registration form | CC BY 4.0 | No stem positions |
| `TV019` v16 | One tree diameter in a year (entity 3); cone counts of a tagged tree in a year | None; plots by location code | Not applicable | Not in the tables | DBH; no heights | 1959 to 2022 | Status, vigour | Registration form | CC BY 4.0 | No stem positions |
| `TW003` v7 | One riparian woody plant; one sap-flow tree | Sap-flow trees: `XCOORD` −3 to 5, `YCOORD` 0 to 6, unit "number" | Not documented | Not documented | Diameter; heights on 5 trees per species and plot | 1999 to 2002 | Not listed | Registration form | Not stated | Positions cannot be placed |
| `TV081` v4, added by name | A stem map of trees over 10 m and LiDAR metric grids, as GIS layers without an attribute list | Points from the TreeVaW software on a 0.5 m canopy model of the 2008 LiDAR | Derived, not surveyed | Not applicable | Modelled heights | 2008 LiDAR | Not applicable | Registration form | CC BY 4.0 | Not a field reference |

Four points matter beyond the table.

- **The permanent plots are the strongest candidate, and they fail on
  positions.** Entity 1 of `TV010` (51,491 trees, entry stopped in 2010)
  holds local `XCOORD` and `YCOORD` in metres, mapped on a 5 m string grid
  within staked 25 m subplots. The abstract calls the locations
  plot-specific, while `TP001` calls them "within stand". The catalogue
  page does not say where the frame's origin lies or how its axes are
  oriented; its field methods refer to an attached sheet that the page does
  not include, and the permanent-plot programme's own site was not read.
  Entity 7 lists 129 GPS reference points with a transect and plot number,
  datum, number of fixes, elevation with a standard deviation in metres
  (0.20 to 77.42), UTM fields in metres and latitude and longitude standard
  deviations documented in "decimal degrees" (0.08 to 76.51). It does not
  say which points of the frame they are. The table itself sits behind the
  registration form, so whether it ties any stand or plot to its frame could
  not be checked. The rules for C1 were written after these entity 7 fields
  and their "decimal degrees" had been read.
- **The tree positions with UTM fields exist but are not online.** Entity 14
  of `TP001`, "Spatial data for Individual tree position", lists a reference
  point or tree, a distance and a direction, local coordinates and
  `XUTM`/`YUTM` per tree. The older catalogue marks it "Data not online",
  and the current catalogue has no record of `TP001`. `TP001` also serves
  the watershed plots of `TP091` (Watershed 2 and Hagan), `TP114`
  (Watersheds 6 and 7) and `TP115` (Watersheds 8 and 9); whether entity 14
  holds positions for them is not stated.
- **Plot centres by GPS without stem positions.** The watershed plots of
  `TP073` have centres measured in 2004 "using a differentially corrected
  Trimble GPS" on 91 plots, the rest interpolated, with no stated accuracy;
  their trees are located only by quarter of a 250 m² plot.
- **Stands of the permanent plots at the forest.** The `TV010` metadata name
  39 stands inside the forest's bounds: 29 reference stands (`RS`), 8
  high-elevation stands (`HE`), Watershed 2 and the Carpenter Mountain stand,
  from 453 m to 1,602 m. For 22 of them the metadata give a bounding box to
  eight decimals of a degree, for the others a single point; the source and
  accuracy of these coordinates are not stated. They are listed in
  `tables/tv010_sampling_units.csv`.

## Access routes

| Route | What happened on 7 December 2026 |
| --- | --- |
| Andrews catalogue data links | The first data link of each of the 85 kept current records that offer one redirected (HTTP 302) to a data user registration form asking for name, e-mail address, affiliation, proposed use and agreement to a data use agreement. The form was not filled in, and the file address encoded in its download parameter was not requested. |
| Older catalogue site | Entities marked "Data not online". One data link of an online entity (`TP001` entity 12) was requested before the declaration and answered with the catalogue index, not a table; no other was tested. The routes of those links are therefore recorded as "not tested". Such a route stops the run for a dataset that meets C1; `TP001` does not, so its route is recorded and the run goes on. |
| EDI portal | Seven package pages opened before the declaration and one after showed a human verification check (Cloudflare Turnstile). |
| EDI interface (PASTA) | HTTP 403 for metadata, entity names and search: "not authorized to execute service method". |
| DataONE | A metadata search found 450 Andrews records, 449 from the LTER member node, the latest uploaded on 5 December 2026, with `TV010` up to revision 28. The member node is served by the same EDI system that refused the interface calls. Whether it serves the data objects was not tested; the earlier check for `TV010` data objects searched the dotted identifier of the 2005 revision only and says nothing about the current ones. Testing this route is left to the repository owner. |
| Forest dynamics plots | The ForestGEO site page answered with an error page reading "Temporary service interruption"; the request printed HTTP 403 at the time, but no headers were kept. No Andrews catalogue record. |

## LiDAR inventory

Acquisitions over the forest's bounds come from the Andrews catalogue, the
USGS 3D Elevation Program (3DEP) index of Entwine resources read with
[ept_discovery.R](../scripts/ept_discovery.R), the USGS work-unit layer, the
project layers of the Oregon Department of Geology and Mineral Industries
(DOGAMI) and the footprints of NOAA Digital Coast's Data Access Viewer. An
Entwine resource is a point cloud stored so that a small box can be read over
the web. Boxes were pulled with PDAL, the Point Data Abstraction Library.
Stated densities are quoted with their unit and source. Measured densities
are counted in the 1 ha box after dropping noise classes 7 and 18 and
withheld returns, which the data producer flags as not to be used.

| Acquisition | Access route | Dates | Sensor | Coordinate system; vertical datum | Stated density (source) | Covers the box | Returns / first returns per m² in the box | Flight day |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2008 Andrews and Willamette National Forest, Forest Service (`GI010`) | Point clouds on request from the Andrews information manager; rasters online | 10 and 11 August 2008 | Leica ALS50 Phase II | NAD83 UTM zone 10; NAVD88 (Geoid03), m | Designed for 8 points per m² (`GI010`); average 9.14 pulses per m² (DOGAMI) | Footprint covers it | Not measured: not public | — |
| 2008 to 2009 Oregon LiDAR Consortium, Willamette Valley | Public: NOAA Digital Coast (1078) and USGS legacy point-cloud tiles | 31 August 2008 to 1 July 2009 | Leica ALS50 Phase II | NAD83(HARN) Oregon Lambert, ft; NAVD88 (Geoid03) | Average 8.14 pulses per m² (DOGAMI) | No: no tile intersects it | — | — |
| 2011 Blue River, Forest Service and EPA (`GI011`) | Public: NOAA Digital Coast (8788); on request from the Andrews catalogue | 27 and 28 October and 1 November 2011 | Leica ALS60 Phase II, 105 kHz | NAD83(CORS96) UTM zone 10N; NAVD88 (Geoid03), m | Designed for 8 pulses per m² (`GI011`); average 10.40 pulses per m² (DOGAMI) | Yes | 10.37 / 8.90 | 27 October 2011, from the weekday |
| 2013 to 2015 Oregon LiDAR Consortium, Lane County | Public: NOAA Digital Coast (8866) | 7 September 2013 to 8 June 2015 | Leica ALS50 and ALS70 (DOGAMI); ALS80 for one delivery (NOAA) | NAD83(2011) Oregon Lambert, ft; NAVD88 (Geoid12A) | Average 12.44 pulses per m² (DOGAMI) | Yes | 10.14 / 8.46 | A Sunday and a Wednesday within the window |
| 2016 Oregon LiDAR Consortium, McKenzie River | Public: NOAA Digital Coast (6317) | 28 May to 21 June 2016 (see the note below) | Leica ALS80 | NAD83(2011) Oregon Lambert, ft; NAVD88 (Geoid12B) | Average 12.49 pulses per m² (DOGAMI) | Yes | 21.88 / 11.97 | 31 May, 7, 14 or 21 June 2016, from the weekday |
| 2016 Forest Service, Willamette National Forest, Sweet Home | Public: NOAA Digital Coast (8941) | 30 July to 6 August 2016 | Leica ALS70-HP | NAD83 Forest Service Region 6 Albers, m; NAVD88 (Geoid12B) | Nominal 13.71 pulses per m² (DOGAMI) | No: no tile intersects it | — | — |
| 2020 Forest Service (filed under Wallowa-Whitman National Forest) | Public: NOAA Digital Coast (9716) | 11 to 23 July 2020 | Riegl VQ-1560i | NAD83 Forest Service Region 6 Albers, m; NAVD88 (Geoid12B) | Specification of 8 points per m² (DOGAMI) | Yes | 44.80 / 24.81 | 11 July 2020 |
| 2021 USGS McKenzie River, quality level 1 | Public: 3DEP Entwine resource `OR_McKenzieRiver_1_2021` and USGS tiles | 4 to 6 July 2021 | Riegl VQ-1560 II-S | NAD83(2011) Oregon Lambert, ft (EPSG:6557); NAVD88, ft (EPSG:8228, Geoid18) | Average 17.50 first returns per m² (DOGAMI) | Yes | 36.31 / 23.38 | 4 July 2021 |
| Andrews time series and later flights | The maps page lists flights in 2008, 2011, 2014, 2016, 2020, 2021, 2023 and 2024; raw data by arrangement; `GI013` reprojects 2008 to 2021 to UTM 10 | — | — | — | — | — | — | — |
| Western Oregon 3DEP | DOGAMI lists it as in progress (2024) | 2024 | — | — | — | Footprint covers it | — | — |

- **Copies pulled.** The coordinate system above is the delivery's. The
  copies read here are the Entwine copy of the 2021 flight, in EPSG:3857,
  and NOAA's copies of the other four, in NAD83(2011) UTM zone 10N
  (EPSG:6339) by their tile indexes. Every copy was reprojected to UTM zone
  10N (EPSG:32610) before anything was measured.
- **Discovery helper.** `ept_discovery.R`, given the box centre as its only
  site point, finds one Entwine resource, `OR_McKenzieRiver_1_2021`; the
  same resource is the only one over the forest's bounds.
- **The box.** It is not a clearing: it straddles the edge of the
  headquarters clearing, and 56% (2021) to 81% (2020) of its 400 cells of
  5 m hold a return more than 10 m above the ground. Every pulled cloud
  holds a kept return in all 400 cells, so all five densities count as
  measured. Why the share is lower in 2021 than in 2020 was not examined.
  The flights that miss the box (2008 to 2009 Willamette Valley, 2016 Sweet
  Home) may still cover parts of the forest.
- **Withheld and noise returns.** Classes 7 and 18 were dropped in the
  PDAL pipeline. Withheld returns, dropped at measurement, are 3.2% of the
  2021 box's returns and 0.75% of the 2020 box's, counting all returns left
  in the box after classes 7 and 18 were dropped; the older NOAA clouds hold
  none.
- **Flight days.** The 2020 and 2021 clouds store adjusted standard GPS
  time, which dates each return; each box was flown on one day. The 2011,
  2013 to 2015 and 2016 clouds store GPS week time, which gives the weekday
  and time of day only. The 2011 box was flown on a Thursday between 19:13
  and 19:37 GPS time, which in its window of 27 and 28 October and 1
  November is 27 October 2011. The 2016 box was flown on a Tuesday, which
  leaves four dates; the 2013 to 2015 box on a Sunday and a Wednesday,
  which leaves 183 dates in the project's window.
- **Storage.** The 2020 cloud records up to nine returns per pulse and is
  kept as uncompressed point format 6 under the protocol's first
  amendment. The other four are LAS point format 1, compared with the
  pulled cloud on nine fields (coordinates, GPS time, intensity, return
  numbers, class and the withheld flag).

Note on the 2016 dates: NOAA's record gives a start date of 28 May 2015
beside text that dates the survey from 28 May to 21 June 2016; the DOGAMI
record gives 28 May to 21 June 2016, which is used here.

## What the site would add

The [Pacific Northwest extension](pacific-northwest-extension-results.md)
already covers a pair of Washington forests flown in July 2021 with an
Optech Galaxy Prime: Wind River (WREF), old-growth Douglas-fir and western
hemlock, and Abby Road (ABBY), managed Douglas-fir. The medians over their
tower plots are 17.9 and 17.1 returns per m² and 9.8 and 9.6 first returns
per m² in the plot clips, and their reference populations hold 38 plots
with 1,063 stems and 25 plots with 800 stems at 10 cm DBH or more.

The Andrews Forest would add an Oregon site, the 6,400 ha basin of Lookout
Creek from 410 m to 1,630 m. Its permanent-plot stands run from 453 m to
1,602 m, eight of them in a high-elevation series from 1,173 m upward; the
extension document states no elevations for its plots, so the two are not
compared. Its permanent-plot census records reach back to 1910, and its
experimental watersheds pair old-growth stands (Watersheds 2, 8 and 9) with
stands regrown after logging from the 1960s to the 1980s (Watersheds 1, 3,
6, 7 and 10). WREF and ABBY already cover old-growth and managed
Douglas-fir forest; the Andrews records read here describe Douglas-fir and
western hemlock forests (`DF028`) and do not give the species of the
high-elevation stands. The Andrews public flights date from 2011 to 2021; the
densities in the headquarters box are a comparison of flights and are not
comparable with the plot clips of the extension.

## Request list

A request to the plot investigators would need to ask for the items below.
The table is copied from `tables/request_list.md`, which the decision stage
writes from `tables/request_list.csv`. Rows marked "registration" need the
catalogue's registration form, which is the repository owner's decision,
not a request.

The census window is set per stand. Here a census is counted when it falls
within four years of a measured public flight whose footprint holds the
stand's centre; the footprint condition is this study's way of counting,
not part of the protocol's C3. The 2013 to 2015, 2016, 2020 and 2021
flights cover all 39 stand centres; the 2011 flight covers 6 of them. The
Lane County window is counted as all three of its years, because the flight
day of each stand is unknown. Footprints are not a coverage test, so the
windows guide a request and are not a criterion result; the per-stand
table is `tables/stand_census_windows.csv`.

| Dataset | Item | Ask for | Plots | Route | Census years |
| --- | --- | --- | --- | --- | --- |
| TV010 and TP001, permanent-plot stands | Tree positions | TP001 entity 14 for every tree alive at any census of the stand's window, whatever the year it was mapped: TREEID, YEAR, REFERENCE, DISTANCE, DIRECTION, XCOORD, YCOORD, XUTM, YUTM, SAMPLEDATE | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | request | Per stand: 2007-2025 for 6 stands (CMNF, RS06, RS11, RS20, RS26, RS31); 2009-2025 for 33 stands |
| TV010 and TP001, permanent-plot stands | Conventions of the position fields | The units of DISTANCE and DIRECTION; whether directions are true or magnetic, and the declination applied; whether distances are slope or horizontal; whether XCOORD and YCOORD are per stand or per plot | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | request | - |
| TV010 and TP001, permanent-plot stands | Frame and accuracy | Per stand or per plot, the coordinates of the local frame's origin and of a second point (or the azimuth of its axes); the UTM zone, datum, realisation and epoch of XUTM and YUTM, how they were computed or surveyed (instrument, differential correction) and a stated horizontal accuracy; the meaning of REF_POINT and the unit of LATSTDDEV and LONSTDDEV in TV010 entity 7 | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | request | - |
| TV010 and TP001, permanent-plot stands | Licence | The licence and terms of use of TP001 entity 14, which is not online and states none | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | request | - |
| TV010 and TP001, permanent-plot stands | Census tables | TV010 entities 2, 3, 5, 6, 7 and 9 for the Andrews stands: status, DBH, plot areas, census dates, stand reference points and activity history | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | registration | Per stand: 2007-2025 for 6 stands (CMNF, RS06, RS11, RS20, RS26, RS31); 2009-2025 for 33 stands |
| TV010 and TP001, permanent-plot stands | Local positions and stem-map flags | TV010 entity 1 (local XCOORD and YCOORD of trees entered before 2010) and entity 6's STEM_MAP and MAP_TREES flags, which say which stands have stem maps | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | registration | - |
| TV010 and TP001, permanent-plot stands | Heights | Any tree heights measured after 2004 (TV010 entity 4 ends then), with the method | The 39 TV010 stands at the forest (tables/stand_census_windows.csv) | request | Per stand: 2007-2025 for 6 stands (CMNF, RS06, RS11, RS20, RS26, RS31); 2009-2025 for 33 stands |
| TP001, watershed plots | Watershed plots | Whether TP001 entity 14 holds positions for the watershed plots it serves at the forest, and if so the same fields, conventions, frame, accuracy and census tables as for the stands. Hagan Block (TP091) lies outside the forest's bounds and is left out | Watershed 2 (old growth, TP091; also a TV010 stand), Watersheds 6 and 7 (TP114) and Watersheds 8 and 9 (old growth, TP115) | request | 2009-2025 if covered like the stands by the flights that cover all 39 stand centres; the watershed plots were not checked against the footprints |
| Andrews forest dynamics plots | Plots and censuses | Which plots exist, their sizes and locations, and the dates of every census | All dynamics plots | request | A census within 4 years of a public flight covering the plot; 2009-2025 under the flights that cover all 39 stand centres |
| Andrews forest dynamics plots | Stem tables | Per census: tag, stem identifier, species, DBH, status, measurement date and the local plot coordinates of every stem | All dynamics plots | request | A census within 4 years of a public flight covering the plot; 2009-2025 under the flights that cover all 39 stand centres |
| Andrews forest dynamics plots | Plot frame and accuracy | Coordinates of the grid posts or plot corners in a documented system (zone, datum, epoch), the survey instrument and a stated horizontal accuracy; heights if measured; licence and terms of use | All dynamics plots | request | - |

### The request sent on 8 December 2026

After the preflight, on 8 December 2026, the repository owner sent the
request by e-mail to the Andrews Forest information manager, the contact
that the catalogue lists for the permanent-plot data (`TV010`). For the 39
permanent-plot stands it asked for the items of the rows marked "request":
the tree positions of `TP001` entity 14 for trees alive at any census since
2007, the conventions of its position fields, the frame and its accuracy,
heights measured after 2004, whether the table also covers the watershed
plots, and the licence. It also asked whether the forest dynamics plots have
stem tables with plot coordinates and surveyed corners, and whom to ask
about them. It did not ask for the 2008 point clouds. The rows marked
"registration" need the catalogue's form and are not part of the request.

No reply is recorded here. The decision stays hold until data are received
and criterion C1 can be evaluated on them. The preflight's own statement
stands: it used public sources only and contacted nobody; the request is a
later step.

## Deviations and limits

- **Amendments.** The protocol's first amendment changed how clouds of more
  than seven returns are stored. Its second records, after the fact, two
  changes made after the first screen run and before anything was counted
  (the widened tree-identifier match and `TV081` by name), and corrects the
  match.
- **Read before the declaration.** Besides what the protocol lists, these
  were read before it was committed: the ForestGEO site page; the DataONE
  metadata searches and its 2005 copy of the `TV010` metadata; DataCite
  searches for the EDI identifiers; the Research Data Archive page of the
  2026 LiDAR rasters; seven EDI package pages; the EDI search and scope
  pages; the older-site data link that returned the catalogue index; the
  registration form page itself; and web searches. All saved files are
  listed with digests in the sources record.
- **Logs.** The log of the run that stopped on the 2020 cloud was not kept:
  later runs overwrote it. Runs now append to `run_full.log` and
  `run_history.log`.
- **Nothing counted.** The reference gate was not applied to any table,
  because none could be read. Plots and census years in the request list
  come from metadata and footprints.
- **Not checked.** The Pacific Northwest Permanent Sample Plot programme's
  own site, the Research Data Archive's LiDAR products, the investigators'
  publications and any data outside the Andrews catalogue and its EDI
  identifiers were not searched for stem positions; nor was the FOREG plot
  network named in the dataset plan. The registration form was not
  completed, so whether `TV010` entity 7 ties any stand frame to the ground
  is unknown.
- **One box.** Density was measured on one 1 ha box at the edge of the
  headquarters clearing, so it compares flights, not plots.

## Reproduce

```sh
export CLAUDE_JOB_DIR=$(pwd)/work
Rscript scripts/preflight_hj_andrews.R STAGES=catalogue,inventory,lidar,decision \
  >> work/hja_preflight/run_full.log 2>&1
cp work/hja_preflight/hj-andrews-preflight-sources.json docs/
```

Fetched files are kept under `work/hja_preflight/sources` and reused on a
rerun, a stored failure staying a failure; the access-route answers of the
previous screen are reused, and the stored clouds are measured again when
their digests match. `REFRESH=TRUE` fetches and probes again, and
`REPULL=TRUE` pulls the boxes again.
