# Repeat NEON flights: preflight protocol

Declared on 7 December 2026, before any density, sensor or census number of a
NEON flight after 2021 was read for this study. The preflight asks, for each
of the benchmark's five NEON sites (SJER, SOAP, TEAK, WREF and ABBY), whether
the earliest discrete-return LiDAR flight after 2021 can serve as a repeat of
the 2021 flight that the benchmark scores. A second flight over the same
plots would give a flight-to-flight repeatability estimate at native density.
The findings will be reported in
`results/repeat-flight-preflight-results.md`.

This stage is score-blind: no detector is run, no field stem is matched or
scored, and no clip is frozen.

## What was read before this declaration

- The NEON data portal's product records of the discrete-return point cloud
  (DP1.30003.001) and of woody-vegetation structure (DP1.10098.001), read on
  7 December 2026: the months available in each release and the product
  change logs. The months are listed under [Flights](#flights).
- NEON's change log for woody-vegetation structure, entry of 12 November 2026:
  the growth-form sampled-area, nested-subplot and presence fields of the
  `vst_perplotperyear` table were found blank, wrongly filled or wrongly
  calculated, and corrected values are "available now in provisional data and
  in RELEASE-2027". A further entry of 17 November 2026 reports duplicate
  records in `vst_apparentindividual`, corrected the same way.
- Disclosure: to see its format, an earlier flight-selection note for the
  Washington sites kept in the working directory was opened. Its first lines
  included one statement from the L1 processing report of the ABBY July 2022
  flight, naming the instrument folder `Galaxy5060445`. No density, census or
  other sensor number of a later flight was read, and the decision rule below
  was fixed before this study began.

## Scope and separation

- Inputs that already exist are read, never written: the sealed root
  `neon/frozen_2021` (`population.csv`, `population_stems.csv`,
  `clip_manifest.csv`), the 2021 field references under `neon/<SITE>/` and the
  2021 tiles under `neon/<SITE>/lidar/`. The script records the SHA-256 of the
  root's three tables before and after its run and stops if they differ.
- Every output and download goes to the study's own output directory
  (`OUT=`), outside `neon/`. The script refuses an output directory inside
  the sealed root or inside `neon/`.
- The population is the benchmark's headline population `adopted`: live
  mapped stems of at least 10 cm DBH in plots holding at least six of them,
  106 plots in the sealed root (SJER 6, SOAP 18, TEAK 19, WREF 38, ABBY 25).
- A go here authorises a freeze of the later flight's clips to a new root
  (`freeze_clips.R ... OUT=`) and nothing more. Scoring waits for NEON's
  corrected sampled-area values in a release (RELEASE-2027 by the change log),
  whatever this preflight finds.
- A change to a rule after its first use is a dated amendment at the end of
  this file, with its reason. Results obtained before the change stay
  reported.

## Flights

The 2021 flights are the benchmark's: SJER 2021-03, and SOAP, TEAK, WREF and
ABBY 2021-07. Months after 2021 listed by NEON's API on 7 December 2026:

| Site | In RELEASE-2026 | Provisional | Later flight taken here |
| --- | --- | --- | --- |
| SJER | 2023-04, 2024-04 | 2026-04 | 2023-04 |
| SOAP | 2023-06, 2023-07, 2024-06 | 2026-04, 2026-07 | 2023-06 or 2023-07 |
| TEAK | 2023-07, 2024-06 | 2026-07 | 2023-07 |
| WREF | 2022-07, 2023-06 | 2025-07 | 2022-07 |
| ABBY | 2022-07, 2023-06 | 2025-08 | 2022-07 |

- The later flight of a site is its earliest month after 2021 in
  RELEASE-2026.
- SOAP lists two months in 2023. Both file lists are read and the month whose
  listed tiles cover more adopted plot clips (nominal core plus 25 m, every
  tile listed) is taken; on a tie, the earlier month. The coverage of both
  months and of their union is reported.
- Provisional flights are not used: they are not in a release and may change.

## Sources

| Source | Use | Pin |
| --- | --- | --- |
| NEON API product records of DP1.30003.001 and DP1.10098.001 | Months per release, change logs | Retrieval time, SHA-256 of the response |
| NEON API file lists of DP1.30003.001 per site and month, RELEASE-2026 | Tile identities, report names | Archived without download URLs: name, size, CRC32C or MD5; retrieval time |
| L1 and L3 discrete-LiDAR processing reports (PDF) in those file lists | Sensor model and unit, payload, flight dates, datum statements | Size and checksum against the file list; SHA-256 |
| L1 classified point-cloud tiles, read by HTTP range request | LAS header: version, format, counts by return, bounding box, GPS-time type, coordinate-system records | Bytes read per tile; the tile's listed size and checksum |
| One full L1 tile per site of the later flight | Density on plot cores, scan angle, GPS time, classes, flight dates | Size and checksum against the file list |
| The 2021 tile of the same key, already on disk (read only) | The same measurements on the 2021 flight | CRC32C compared with the 2021 file list |
| Woody-vegetation structure DP1.10098.001, all years, RELEASE-2026 and provisional | Census events, stem status, remarks; sampled-area fields | Download time; the `release` tag of every row |
| Site management and event reporting DP1.10111.001, RELEASE-2026 and provisional | Management events at the plots | Download time; release tag |
| The sealed root's tables and the census-support declarations under `docs/` | Population, its scored events and admitted census events | SHA-256 |

A source that cannot be reached is recorded with its URL, HTTP status and
date, and the study carries on without it. No value is estimated in its
place.

## What is measured

Every measurement below is made for both epochs, the 2021 flight and the later
flight, unless it says otherwise.

### Tiles

- The tiles of a site are the 1 km tiles that contain any part of the nominal
  core of an adopted plot (tower ±20 m, distributed ±10 m around the plot
  centre in `population.csv`).
- If a file list holds a colorized and a plain classified cloud for one tile,
  the colorized one is read. Any other duplicate stops the run.
- A tile absent from a file list is recorded as not listed.

### Sensor, system and dates

- The sensor is read from the L3 processing report's statement "flown with
  ⟨instrument⟩ as part of payload ⟨payload⟩ on dates ⟨list⟩", with the L1
  report's instrument folder or laser-device line as corroboration. The
  product-level sensor field is not used; it names the Optech Gemini for
  every flight.
- The sensor model is the instrument name without its maker and serial
  number (for example "Galaxy Prime"); the unit is the serial number and the
  system the payload. Two units of one model are the same model.
- Where the reports disagree, the L3 statement is taken, as in the
  [Pacific Northwest preflight](../results/pacific-northwest-extension-results.md).
  Where no report names an instrument, the sensor is "not stated".
- Acquisition dates are the report's flight dates and, on the full tile, the
  dates of the GPS times.
- The reports' statements of horizontal and vertical datum are recorded.

### Tile headers

- Each tile's header and variable-length records are read with HTTP range
  requests: the first 375 bytes, then the bytes up to the offset to the point
  data, then the extended records at the end of the file if the coordinate
  system was not found before. If a server ignores the range, the transfer is
  stopped once the requested bytes have arrived. No tile is downloaded whole
  for this step.
- Recorded per tile: LAS version, point format, system identifier, generating
  software, creation day, number of points, numbers of points by return (the
  legacy fields for LAS 1.0 to 1.3, the extended fields for LAS 1.4),
  bounding box, GPS-time type, horizontal coordinate system (EPSG code from the
  GeoTIFF key 3072 or from the WKT record) and vertical coordinate system or
  datum (GeoTIFF keys 4096 and 4098, or the vertical part of the WKT), or "not
  declared".
- All-return tile density is the number of points divided by the nominal
  tile area of 1,000,000 m²; first-return density the number of first returns
  divided by the same area. Both are also given over the header's bounding
  box, as a check on partly flown tiles. Header counts include every class,
  noise included: they describe the files, not cleaned clouds.
- The site's figure is the median over its tiles listed in both epochs.

### Check of the header method on 2021

- The 2021 header densities are compared with the native-clip densities that
  the sealed root's `clip_manifest.csv` records for the adopted plots
  (`pdens` and `frdens`: whole clip of core plus 25 m, height-normalised,
  −1 m ≤ Z < 80 m). Each plot is paired with the tile that holds its core
  centre. Reported per site: the median of each, their ratio, and the range of
  the per-plot ratios. The agreement is reported, not tested.

### One full tile per site of the later flight

- The tile is the listed tile that wholly contains the most adopted plot
  clips (core plus 25 m); ties go to more core stems, then to the smaller tile
  key (`ext_header_tile` of `site_extension_lib.R`). If no clip lies wholly in
  one tile, the tile holding the most adopted cores is taken. The tile is
  downloaded to the output directory and checked against its listed size and
  checksum. At most five tiles are downloaded.
- The 2021 tile of the same key is read from disk, not downloaded.
- Measured on both tiles, at each adopted plot whose core lies wholly in the
  tile: first-return and all-return density inside the nominal core, with the
  returns of classes 7 and 18 (low and high noise) dropped, and also with them.
- Measured on both tiles as a whole and on the cores: the range of scan
  angles; the classification codes present and their counts; whether GPS
  times separate pulses, as the share of distinct GPS times (rounded to the
  microsecond) that carry more than one first return, with the repository's
  threshold of 1% (`frozen_thin_pulses` in `model_bench_lib.R`); and flight
  dates from GPS times when the header declares adjusted standard GPS time
  (UTC dates, 18 leap seconds), or "not derivable" for GPS week time.

### Census between the flights

The woody-vegetation product is downloaded for each site with provisional
data included. Every row keeps its release tag, and every census table is
given twice: from RELEASE-2026 rows alone and with provisional rows added.

- **Re-measurement.** For each adopted plot, the census events after the 2021
  flight, with dates and release tag, and whether the plot was measured in or
  after the later flight's year.
- **Stem status.** For each stem of the 2021 adopted population, every record
  dated on or after the first day of the 2021 flight month. A tree is live on
  a date when any of its bole records that day is live. Statuses are grouped
  as live, dead (dead, standing dead, downed), removed, lost, no longer
  qualifies, and other. Reported per site: stems with no later record; stems
  whose first record that is not live falls before the later flight's month
  (a change between the flights), and in or after it (a change at an
  unresolved time after the last live record).
- **Disturbance and management.** For each adopted plot: records whose remarks
  match the repository's management pattern (`ext_is_disturbance` of
  `site_extension_lib.R`), individuals of any size recorded as removed or
  lost to fire, and plot-level events of the site management product. The
  window runs from the first day of the 2021 flight month to the last day of
  the later flight's month, or to the last record of the confirming census
  (below) when that is later, because a remark dates a census visit, not the
  event. Site-wide management events are listed as context and are not
  assigned to plots.

### Sampled-area correction

- The events the adopted population rests on are (a) the census event of the
  record from which each adopted stem is scored (its plot, its measurement
  year in the 2021 reference and the event of its record in that year, as
  `neon_historical_support` of `neon_reference_support_lib.R` joins them),
  and (b) every plot and event admitted in the censused-subplot declarations
  `docs/census-support-declaration-*.json`.
- Compared fields: those that `neon_reference_support_lib.R` reads from
  `vst_perplotperyear` (`subplotsSampled`, `totalSampledAreaTrees`,
  `samplingImpractical`, `dataCollected`, `samplingProtocolVersion`, `dataQF`,
  `eventType`, `date`, `namedLocation`), plus every field named
  `nestedSubplotArea*`, `totalSampledArea*` or `*Present`.
- Released values are the RELEASE-2026 rows. Corrected values are rows tagged
  provisional for the same plot and event, sought in three ways: the product
  download with provisional data included; the data endpoint of each month
  that holds such an event, asked for release `PROVISIONAL`; and the same
  endpoint asked for no release. If none of them serves a provisional row
  for those events, the corrected values cannot be told apart from the
  released ones, and the exact queries, HTTP statuses and dates are reported.
- Whether the population or its census support would change is stated from
  what each depends on. The population reads plot centres and plot types
  from `vst_perplotperyear` and no sampled-area field. The census support
  reads `subplotsSampled` and `totalSampledAreaTrees`: an event whose listed
  subplot areas do not sum to `totalSampledAreaTrees` is unsupported
  (`neon_event_subplots`). A change is reported per event.

## Decision rule

Three readings per site, all reported.

- **Flight.** "Like-for-like" when the later flight used the same sensor model
  as the 2021 flight and its median first-return tile density is within a
  factor of 1.5 of the 2021 flight's on the same tiles (a ratio from 1/1.5 to
  1.5). "Repeat with a sensor change" when the density is within that factor
  and the sensor model differs. "Different density" otherwise: the flights
  are then comparable only on the thinned levels both support, and the
  canonical rungs (8, 4, 3.2, 2 and 1 points/m²) below both flights' median
  all-return tile density are listed; each plot's support is left to the
  freeze's own no-upsampling guard. When the sensor of either flight is not
  stated, or no tile header is read in both epochs, the reading is "not
  determined".
- **Reference.** "Confirmed" when at least five adopted plots each have no
  disturbance or management record in their window and a census in or after
  the later flight's year (the confirming census, the earliest such event)
  that records at least six of the plot's 2021 adopted stems as live.
  Otherwise "not confirmed for the later epoch". The reading uses RELEASE-2026
  rows; the reading with provisional rows added is reported beside it, and
  whether it differs is stated.
- **Site decision.** Go when the flight reading is like-for-like or repeat
  with a sensor change and the reference is confirmed; hold otherwise, with
  the reason.
- Whatever the reading, scoring waits for NEON's corrected sampled-area
  values in a release, and a go here authorises a freeze to a new root and
  nothing more.

## Outputs

All under the output directory: the archived product records and file lists,
the reports and their extracted statements, `flight_choice.csv`,
`tile_headers.csv`, `header_check_2021.csv`, `full_tile_plots.csv`,
`full_tile_summary.csv`, `census_events.csv`, `stem_status.csv`,
`plot_disturbance.csv`, `plot_reference.csv`, `sampled_area_events.csv`,
`sampled_area_queries.csv`, `site_readings.csv` and a run record with the
input and code checksums.

## Not checked here

- Field-to-LiDAR positional agreement beyond the declared coordinate systems.
- Density on plots outside the one full tile per site; elsewhere density
  comes from headers, which count noise returns.
- Canopy change between the flights other than what the census records.
- Whether NEON's corrected sampled-area values change any score: nothing is
  scored.

## Amendments

### Amendment 1, 7 December 2026

Made after the processing reports were read and before any density or census
number of a later flight was read.

The only processing report of the WREF July 2022 flight is an L3 quality
report. It states "flown with Optech Galaxy as part of payload P1 on date(s)
2022071215, 2022071415, 2022071121": a model family without a serial number.
Compared by name, "Galaxy" differs from the 2021 flight's "Galaxy Prime",
which would read as a sensor change although the report names no other
instrument.

Rule added: when a flight's statement names an instrument without a serial
number, the instrument is taken from the L3 statement of another flight read
in this study that shares a flight mission with it (the same mission and
payload in the names of the SBET quality reports of both file lists) and
names the instrument with its serial number. For WREF 2022 that is the ABBY
July 2022 flight, which shares mission 2022071215 of payload P1C1 and states
"Teledyne Optech Galaxy Prime 5060445". The flight reading under the original
wording is reported beside the amended one.

### Amendment 2, 7 December 2026

Made after the results were known and after an independent review of them.
It clarifies two rules, adds one sensitivity and completes the disclosure of
what was known before the declaration; it changes no reading.

**The reference rule.** The census that confirms a plot's stems as live may
be the census in which those stems were measured for the 2021 reference: a
stem measured live after both flights counts as confirmed. This is how the
rule above was applied, and it stands and governs the readings: a stem
measured live after both flights was live at both, which a comparison on
stems live in both epochs needs. It is not a re-census of the 2021 stems. The
results therefore report, beside each reading and as a sensitivity added
after the results, a stricter count: plots without a disturbance or
management record where one census from the later flight's year on records
at least six stems as live that were measured before that year. Under the
stricter count SOAP reads "not confirmed for the later epoch" (one plot) and
would be hold; under the declared rule it is go with no margin (SOAP_057
holds exactly six stems). Which reading governs a freeze at SOAP is the
repository owner's decision.

**Site-management records.** The protocol counts "plot-level events of the
site management product". The study counts a record for a plot when it
names any sampling location that carries the plot's ID: its base plot, tick
plot, mammal grid or bird grid. This is an implementation choice made after
the declaration. It excludes ABBY_014 through a clear-cut record that names
the plot's mammal grid, dated March to June 2024: after the later flight,
and inside the plot's window only because the window extends to the
confirming census of November 2024. Counting only records that name the
base plot, ABBY would confirm 13 plots instead of 12, with the same reading.

**What was known before this declaration, in full.** The disclosure at the
top of this protocol is incomplete. Three files of an earlier flight-selection
check for the Washington sites, kept in the working directory under
`work/epoch_wa_selection/`, were opened before the protocol was committed:
the first five lines of `flight_selection.csv` and of
`population_tile_headers.csv` and the first forty lines of
`instrument_evidence.txt` were printed. Those files hold the July 2022
Washington flights' instrument, payload, densities and census years, and
resolve the WREF 2022 instrument through the mission it shares with ABBY,
the rule that amendment 1 later wrote down. The repository had also already
published the instrument and densities of the July 2022 Washington flights in
the [gated multichm confirmation
tests](../results/multichm-gated-confirmation-results.md). The preflight was
therefore blind for SJER, SOAP and TEAK only; for WREF and ABBY its flight
readings repeat a published result.
