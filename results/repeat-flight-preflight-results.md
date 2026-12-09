# Repeat NEON flights after 2021: preflight

Checked on 7 December 2026 under the
[repeat-flight protocol](../docs/repeat-flight-preflight-protocol.md). The
preflight asks, for each of the five benchmark sites (SJER, SOAP and TEAK in
NEON's Domain 17, D17, in California; WREF and ABBY in Washington), whether
the earliest NEON discrete-return LiDAR flight after 2021 can repeat the 2021
flight that the benchmark scores. It is score-blind: no detector was run, no
field stem was matched or scored, and no clip was frozen.

Terms used throughout. The **adopted** population is the benchmark's headline
reference: live mapped stems of at least 10 cm diameter at breast height
(DBH) in plots holding at least six of them, 106 plots and 2,525 stems in the
sealed root `neon/frozen_2021`. A plot's **nominal core** is the square of
±20 m (tower plots) or ±10 m (distributed plots) around its centre, inside
which stems are scored. A **payload label** such as P1C2 names NEON's
airborne payload 1 flown in campaign 2 of a season.

**Decision: go for SOAP, TEAK, WREF and ABBY; hold for SJER.** At the four
go sites the later flight (July 2023 at SOAP and TEAK, July 2022 at WREF and
ABBY) was flown by the same Optech Galaxy Prime unit as in 2021 (at WREF by
the protocol's first amendment), at a median first-return tile density within
3.4% of the 2021 flight's on the same tiles, and at least five adopted plots
have a census from the later flight's year on that records six or more of
their 2021 stems as live, with no disturbance or management record between
the flights. SJER's April 2023 flight changed sensor (RIEGL Q780 in 2021,
Galaxy Prime in 2023) and holds 2.18 times the 2021 first-return density, so
by the declared rule it is a different density question, not a repeat.

**At SOAP the go is qualified** by the reference rule it rests on;
[The reference reading](#the-reference-reading) states how, and who decides.

A go authorises a freeze of the later flight's clips to a new root and
nothing more. Scoring waits for NEON's corrected sampled-area values in a
release: the corrections that NEON announced on 12 November 2026 could not be
reached through the API for any of the 160 census events the population and
its census support rest on.

| Site | Later flight | Sensor, 2021 → later | First returns per m², 2021 → later (tile medians) | Flight reading | Plots confirmed, declared rule: released (with provisional) | Stricter count, released (sensitivity) | Decision (under the stricter count) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SJER | 2023-04 | RIEGL Q780 → Galaxy Prime | 8.5 → 18.5 (× 2.18) | different density | 6 of 6 (6) | 2 | hold (hold) |
| SOAP | 2023-07 | Galaxy Prime, same unit | 13.1 → 13.2 (× 1.01) | like-for-like | 5 of 18 (5) | 1 | go (hold) |
| TEAK | 2023-07 | Galaxy Prime, same unit | 13.1 → 13.3 (× 1.02) | like-for-like | 5 of 19 (5) | 5 | go (go) |
| WREF | 2022-07 | Galaxy Prime, same unit by amendment 1 | 9.8 → 9.6 (× 0.98) | like-for-like (sensor change under the original wording) | 18 of 38 (31) | 8 | go (go) |
| ABBY | 2022-07 | Galaxy Prime, same unit | 9.7 → 10.0 (× 1.03) | like-for-like | 12 of 25 (12) | 11 | go (go) |

## What was known before the declaration

The preflight was blind for SJER, SOAP and TEAK. For WREF and ABBY the flight
reading repeats a result the repository had already published: the
[gated multichm confirmation tests](multichm-gated-confirmation-results.md)
list both July 2022 Washington flights as flown by the "Optech Galaxy Prime",
"Same instrument as 2021", with all and first returns per m² of "17.0 / 9.6"
(WREF) and "16.3 / 10.0" (ABBY). Before the protocol was committed, three
files of an earlier flight-selection check for the Washington sites, kept in
the working directory under `work/epoch_wa_selection/`, were opened to see
their format: `flight_selection.csv` and `population_tile_headers.csv`
(first five lines of each, showing flights up to 2021) and
`instrument_evidence.txt` (first 40 lines, up to the ABBY July 2022 L1 report
statement). The protocol's opening disclosed only the last, and its
amendment 2 now discloses all three and the published result. The files hold
more than was
printed: the selection table lists the July 2022 flights' instrument,
payload, densities and census years, and its WREF 2022 row already resolves
the instrument through the mission shared with ABBY. The rule of the
protocol's first amendment had therefore been reached in that earlier check.
The WREF 2022 trajectory reports were opened before the amendment was
written.

## Flights

The later flight of a site is its earliest month after 2021 in NEON's
RELEASE-2026, as the API listed it on 7 December 2026. A plot clip is covered
when every 1 km tile of its nominal core plus 25 m is in the month's file
list. Flight dates are the mission dates of the L3 processing reports.

| Site | 2021 flight | Later flight | Years apart | Adopted plots | Clips covered by the later list |
| --- | --- | --- | ---: | ---: | ---: |
| SJER | 31 March 2021 | 1 and 4 April 2023 | 2 | 6 | 6 |
| SOAP | 12 and 13 July 2021 | 6 and 7 July 2023 | 2 | 18 | 18 |
| TEAK | 13 and 14 July 2021 | 8 and 9 July 2023 | 2 | 19 | 19 |
| WREF | 18, 19, 23 and 24 July 2021 | 11, 12 and 14 July 2022 | 1 | 38 | 38 |
| ABBY | 19 and 24 July 2021 | 11 and 12 July 2022 | 1 | 25 | 25 |

SOAP lists two months in 2023. The June 2023 list holds 86 classified tiles
and covers none of the 18 adopted clips; the July 2023 list holds 155 and
covers all 18, so July was taken. Later flights in RELEASE-2026 that were not
used: SJER 2024-04, SOAP 2024-06, TEAK 2024-06, WREF 2023-06 and ABBY
2023-06; provisional flights (SJER and SOAP 2026-04, SOAP and TEAK 2026-07,
WREF 2025-07, ABBY 2025-08) were not used.

## Sensor, frame and heights

Read from the L3 processing reports' sentence "flown with ⟨instrument⟩ as
part of payload ⟨payload⟩", with the L1 reports' instrument folder as
corroboration, and from the LAS headers of every tile holding an adopted plot
core (53 tiles per epoch).

| Site | Epoch | Instrument (L3 report) | Payload | LAS version, point format | Header CRS | Heights, by the L1 report | Vertical datum correction (L3 report) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SJER | 2021 | RIEGL Q780, serial 2220855 | P3C1 | 1.3, 3 | EPSG:32611 | not stated | 0.6 m |
| SJER | 2023 | Teledyne Optech Galaxy Prime, serial 5060445 | P1C1 | 1.4, 7 | EPSG:32611 | ITRF00, UTM 11N, Geoid12A | 0.6 m |
| SOAP | 2021 | Galaxy Prime 5060445 | P1C2 | 1.4, 7 | EPSG:32611 | ITRF00, UTM 11N, Geoid12A | 0.614 m |
| SOAP | 2023 | Galaxy Prime 5060445 | P1C1 | 1.4, 7 | EPSG:32611 | ITRF00, UTM 11N, Geoid12A | 0.614 m |
| TEAK | 2021 | Galaxy Prime 5060445 | P1C2 | 1.4, 7 | EPSG:32611 | ITRF00, UTM 11N, Geoid12A | 0.621 m |
| TEAK | 2023 | Galaxy Prime 5060445 | P1C1 | 1.4, 7 | EPSG:32611 | ITRF00, UTM 11N, Geoid12A | 0.621 m |
| WREF | 2021 | Galaxy Prime 5060445 | P1C2 | 1.3, 3 | EPSG:32610 | ITRF00, UTM 10N, Geoid12A | 0.375 m |
| WREF | 2022 | "Optech Galaxy" as stated; Galaxy Prime 5060445 by amendment 1 | P1 (missions of P1C1) | 1.4, 7 | EPSG:32610 | no L1 report | not stated |
| ABBY | 2021 | Galaxy Prime 5060445 | P1C2 | 1.3, 3 | EPSG:32610 | ITRF00, UTM 10N, Geoid12A | 0.368 m |
| ABBY | 2022 | Galaxy Prime 5060445 | P1C1 | 1.3, 3 | EPSG:32610 | ITRF00, UTM 10N, Geoid12A | 0.368 m |

- **One unit flew every later flight.** Each later flight used NEON's
  Teledyne Optech Galaxy Prime with serial number 5060445, the unit that flew
  SOAP, TEAK, WREF and ABBY in 2021. SJER's 2021 flight used a RIEGL Q780
  (serial 2220855, payload P3C1), so SJER changes sensor. SJER is also the
  only 2021 site flown with the RIEGL sensor, so in the 2021 benchmark itself
  site and sensor are confounded there, as the
  [Pacific Northwest preflight](pacific-northwest-extension-results.md)
  already notes.
- **Payload and campaign.** P1C2 in 2021 against P1C1 in 2022 and 2023 is the
  same payload 1, with the same laser unit, in another campaign. The L1
  reports name a dated calibration file of the unit for each campaign (the
  LMS `.lcp` file), whose suffixes differ between flights: files beginning
  with `5060445_20210403_B10F_P1C2` for the 2021 flights, with
  `5060445_20220425_B10F_P1C1` for ABBY 2022 and also for SJER's April 2023
  flight, and with `5060445_20230328_B10F_P1C1` for SOAP and TEAK 2023. The
  reports do not say whether the unit was removed and reinstalled between
  campaigns.
- **WREF 2022.** Its only processing report is an L3 quality report that
  names "Optech Galaxy" with no serial number. By
  [amendment 1](../docs/repeat-flight-preflight-protocol.md#amendment-1-7-december-2026),
  written after the reports were read and before any density was read, its
  instrument is taken from the ABBY July 2022 flight, which shares mission
  2022071215 of payload P1C1 and names Galaxy Prime 5060445. The evidence:
  the trajectory report of that mission, an SBET (smoothed best estimate of
  trajectory) quality report, is in both file lists with the same size
  (1,181,650 bytes) and CRC32C (cfadd0d9); it plots the trajectory over the
  flight plans of both sites (D16 ABBY R2 and D16 WREF C1) and uses base
  stations at both (WREF and ABBY). The same sharing occurs in 2021 (SOAP and
  TEAK share mission 2021071315; WREF and ABBY share 2021071915 and
  2021072415). The trajectory reports are archived under `reports/` and
  summarised in `sbet_reports.csv`. Under the protocol's original wording the
  model names differ ("Galaxy" against "Galaxy Prime") and the flight would
  read as a repeat with a sensor change; the site decision is the same either
  way.
- **Frames.** Every header of both epochs declares the site's WGS 84 UTM zone
  (EPSG:32611 at D17, EPSG:32610 at WREF and ABBY), the frame of the field
  references. No header declares a vertical system: LAS 1.3 tiles carry
  GeoTIFF keys with the projected system only, and LAS 1.4 tiles a WKT record
  with the projected system only. Where they state it, the L1 reports give
  the heights as Geoid12A heights on ITRF00, and the L3 reports apply the
  same vertical datum correction to both epochs of each site; the WREF 2022
  quality report states neither.
- **Files.** Every header names LAStools as system and `lascolor` as
  software. The 2021 SOAP and TEAK tiles of RELEASE-2026 were written in
  November 2022 (creation days 321 and 326) in LAS 1.4 point format 7, while
  the 2021 SJER, WREF and ABBY tiles date from 2021 and use LAS 1.3 point
  format 3. For every 2021 tile the header and variable-length records read
  over the network are byte-identical to those of the tile on disk that the
  frozen clips were cut from, and the file sizes agree. Every header of both
  epochs stores GPS week time (seconds since the start of a GPS week, without
  the week number), so flight dates cannot be read from the points; the
  dates above are the reports'.

### Acquisition settings

From the per-line "LiDAR acquisition settings" tables of the L1 reports
(`acquisition_settings.csv`); counts of flight lines in brackets.

| Site | Epoch | Lines | Pulse rate, kHz | Scan angle, ° | Scan frequency, Hz | Beam divergence, mrad |
| --- | --- | ---: | --- | --- | --- | --- |
| SJER | 2021 (RIEGL) | 31 | 400 (31), planned | not stated | not stated | 0.25 |
| SJER | 2023 | 37 | 350 (29), 400 (6), 450 (2) | 18 (37) | 72 to 80 | 0.25 |
| SOAP | 2021 | 48 | 200 (48) | 18 (48) | 50 to 61 | 0.25 |
| SOAP | 2023 | 35 | 200 (35) | 18 (35) | 50 to 60 | 0.25 |
| TEAK | 2021 | 42 | 200 (42) | 18 (42) | 50 to 59 | 0.25 |
| TEAK | 2023 | 42 | 200 (42) | 18 (42) | 48 to 58 | 0.25 |
| WREF | 2021 | 81 | 150 (81) | 18 (81) | 45 to 51 | 0.25 |
| WREF | 2022 | — | no L1 report in the file list | — | — | — |
| ABBY | 2021 | 48 | 150 (48) | 18 (48) | 46 to 51 | 0.25 |
| ABBY | 2022 | 77 | 150 (77) | 18 (77) | 46 to 51 | 0.25 |

At SOAP, TEAK and ABBY the two epochs share pulse rate, scan angle and beam
divergence, and their scan frequencies overlap; WREF 2022 cannot be checked.
SJER 2023 was flown at 350 to 450 kHz, against 150 to 200 kHz for every other
Galaxy Prime flight whose L1 report gives its settings (WREF 2022 has no such
report), which is why it is the densest later flight. The
2021 RIEGL flight's planned rate (400 kHz) is in the range of SJER 2023's,
but its report gives no scan angle or scan rate, and the RIEGL scanner is of
another design, so pulse rate alone does not account for the 2.2-fold density
difference at SJER.

## Density from tile headers

Each tile's header was read with HTTP range requests (689 to 1,470 bytes per
tile; no tile was downloaded for this step). Densities divide the header's
point and first-return counts by the nominal 1,000,000 m² tile. The header's
bounding box bounds the points, so it cannot show that a tile is full; the
per-tile ratios between epochs (0.90 to 1.18 at the go sites) show that no
tile was half-empty in one epoch only. Header counts include every class,
noise included. All 53 tiles holding an adopted core are listed in both
epochs.

| Site | Tiles | First returns per m², 2021 (range) | First returns per m², later (range) | Ratio of medians | Per-tile ratio (range) | All returns per m², 2021 → later | Ratio |
| --- | ---: | --- | --- | ---: | --- | --- | ---: |
| SJER | 4 | 8.49 (8.22–8.79) | 18.55 (18.27–19.03) | 2.18 | 2.10–2.31 | 13.09 → 23.52 | 1.80 |
| SOAP | 6 | 13.08 (12.50–13.41) | 13.16 (12.95–13.76) | 1.01 | 1.00–1.05 | 18.50 → 17.17 | 0.93 |
| TEAK | 11 | 13.05 (11.51–14.20) | 13.30 (12.70–13.90) | 1.02 | 0.90–1.18 | 21.06 → 19.49 | 0.93 |
| WREF | 17 | 9.77 (7.66–10.16) | 9.61 (8.33–9.97) | 0.98 | 0.91–1.13 | 18.67 → 16.98 | 0.91 |
| ABBY | 15 | 9.70 (9.28–10.06) | 10.02 (9.66–10.52) | 1.03 | 0.98–1.08 | 16.89 → 16.35 | 0.97 |

At the four Galaxy Prime sites the later flights hold the same first-return
(pulse) density and 3% to 9% fewer returns in all: fewer returns per pulse
(median 1.30 against 1.43 at SOAP, 1.77 against 1.93 at WREF). The cause is
not established: the flight plans differ between the epochs at SOAP (none
recorded in 2021) and TEAK (a variant of the 2021 plan in 2023), and the
Galaxy Prime reports give no flying height. At SJER the
2023 flight holds 2.2 times the pulses and 1.8 times the returns of the 2021
RIEGL flight. Every canonical rung (8, 4, 3.2, 2 and 1 points/m²) lies below
both SJER flights' median all-return density, so the thinned levels are
where the two SJER flights could be compared.

## The header method checked on 2021

Each adopted plot was paired with the 2021 tile holding its core centre, and
the tile's header density compared with the plot's native clip density in the
sealed root's `clip_manifest.csv` (core plus 25 m, height-normalised).

| Site | Plots | First returns per m², header → clip (medians) | Per-plot ratio header / clip, median (range) | All returns per m², header → clip (medians) | Per-plot ratio, median (range) |
| --- | ---: | --- | --- | --- | --- |
| SJER | 6 | 8.74 → 9.62 | 0.86 (0.66–1.36) | 13.52 → 16.59 | 0.82 (0.60–1.39) |
| SOAP | 18 | 12.92 → 12.17 | 1.05 (0.82–1.64) | 18.43 → 19.17 | 0.98 (0.85–1.80) |
| TEAK | 19 | 13.05 → 11.68 | 1.13 (0.80–1.67) | 21.39 → 19.96 | 1.07 (0.82–1.68) |
| WREF | 38 | 9.77 → 8.79 | 1.09 (0.64–1.86) | 18.67 → 17.11 | 1.06 (0.72–1.92) |
| ABBY | 25 | 9.90 → 10.21 | 0.99 (0.79–1.46) | 16.50 → 19.22 | 0.90 (0.70–1.52) |

Site medians of header and clip first-return density agree within 12%, and
over all 106 plots the per-plot ratio has a median of 1.05 (first returns)
and 1.01 (all returns). A single plot's clip, however, differs from its tile
by a factor of 0.64 to 1.86 in first returns (0.60 to 1.92 in all returns),
and the rank correlation between them over the 106 plots is 0.48 for first
returns and 0.18 for all returns: flight-line overlap varies inside a tile.
The header method is therefore a site-level measure, adequate for the flight
reading, and says little about one plot's density.

## One full tile per site

The tile of the later flight that wholly contains the most adopted plot clips
was downloaded (five tiles, 134 to 225 MB, each matching its listed size and
CRC32C) and measured beside the 2021 tile of the same key already on disk
(each matching the 2021 file list). Core densities are inside the nominal
core with classes 7 and 18 dropped; keeping them changes no core density by
more than 0.01 per m². The core densities include points flagged synthetic or
withheld, which are few: 86 and 158 synthetic points in the SOAP cores (0.1%
and 0.2% of their points, 2021 and 2023) and 2 withheld points in the SJER
2021 cores, none elsewhere.

| Site | Tile | Adopted cores in it | First returns per m² in cores, 2021 → later (median, range) | Per-plot ratio, median (range) | Scan angles, 2021 / later | Distinct GPS times with several first returns, 2021 / later |
| --- | --- | ---: | --- | --- | --- | --- |
| SJER | 256000_4110000 | 3 | 6.6 (5.4–10.5) → 19.9 (19.4–25.8) | 2.93 (1.90–4.77) | ±18° / −22° to 21° | 0% / 100% |
| SOAP | 299000_4101000 | 6 | 13.1 (7.4–18.7) → 13.6 (9.9–17.3) | 1.09 (0.63–2.00) | −22° to 23° / −22° to 21° | 100% / 99.5% |
| TEAK | 321000_4097000 | 5 | 8.9 (7.5–17.4) → 12.0 (7.5–17.0) | 1.00 (0.69–2.21) | −24° to 23° / −22° to 22° | 99.4% / 99.9% |
| WREF | 580000_5075000 | 10 | 9.4 (5.3–19.9) → 9.8 (8.9–12.0) | 1.02 (0.58–1.72) | −22° to 27° / −20° to 20° | 0% / 99.8% |
| ABBY | 552000_5067000 | 8 | 9.6 (5.9–11.4) → 9.7 (6.4–13.2) | 1.03 (0.85–1.52) | −21° to 25° / −23° to 23° | 0% / 0% |

- **Density on the cores.** At the four go sites the median per-plot ratio
  of later to 2021 core density is 1.00 to 1.09, but single plots gain or
  lose up to a factor of about two (0.58 to 2.21). On TEAK's five plots the
  median core densities differ (8.9 against 12.0 per m²) while the median
  per-plot ratio is 1.00; with so few plots the two medians need not agree.
  The tile median does not stand for a plot. On the SJER tile the 2023 cores
  are 1.9 to 4.8 times denser than in 2021.
- **Pulses.** In the six tiles of LAS 1.4 point format 7 read whole (the
  later SJER, SOAP, TEAK and WREF tiles and the 2021 SOAP and TEAK tiles),
  almost every distinct GPS time carries several first returns, so GPS times
  do not separate pulses. The four LAS 1.3 point-format-3 tiles (SJER, WREF
  and ABBY 2021, ABBY 2022) separate them completely. Whole-pulse thinning,
  which the repository's pulse-thinning provider refuses above 1% merged
  pulses, is therefore possible on the later ABBY flight only.
- **Classes and dates.** All ten tiles hold classes 1 (unclassified), 2
  (ground) and 5 (high vegetation), TEAK also class 6 (building); class 7 (low
  noise) holds at most 0.05% of a tile's points and is absent from the SJER
  2023 tile; no tile holds class 18. All ten store GPS week time, so no
  flight date could be read from the points.

## Census between the flights

Woody-vegetation structure was downloaded for each site on 7 December 2026
with provisional data included, and every row keeps its release tag.
Provisional records begin with census visits in 2025 at every site: at SOAP
from February 2025, under the event NEON labels `vst_SOAP_2024`; at the
other sites under the 2025 event. Everything earlier is RELEASE-2026. Each
table is given from released rows and, in brackets, with provisional rows
added. A stem is one of the 2,525 records of the adopted population; a tree
is live on a date when any of its bole records that day is live.

| Site | Adopted plots | Plots with stems recorded from the later flight's year | Stems | Recorded live from the later flight's year | No record after the 2021 flight | First record not live: before the later flight | First record not live: from the later flight on |
| --- | ---: | --- | ---: | --- | --- | --- | --- |
| SJER | 6 | 6 (6) | 57 | 57 (57) | 0 (0) | 0 (0) | 0 (0) |
| SOAP | 18 | 7 (17) | 231 | 125 (183) | 96 (24) | 0 (0) | 1 (23) |
| TEAK | 19 | 6 (7) | 374 | 184 (198) | 0 (0) | 7 (7) | 9 (25) |
| WREF | 38 | 31 (32) | 1,063 | 567 (957) | 487 (63) | 0 (0) | 18 (53) |
| ABBY | 25 | 16 (16) | 800 | 461 (461) | 22 (22) | 0 (0) | 11 (12) |

- **Status changes.** In released records 46 stems have a first record that
  is not live after the 2021 flight: 42 dead (standing dead, downed or dead
  with a broken bole) and 4 no longer qualifying; none removed or lost. With
  provisional records 120: 109 dead, 6 lost and 5 no longer qualifying.
- **When they changed.** Each change is read against the later flight's
  month (`change` in `stem_status.csv`):

  | Reading | Released | With provisional |
  | --- | ---: | ---: |
  | First record not live before the later flight's month | 7 | 7 |
  | Straddles it: last live record before that month, first record not live on or after it | 22 | 77 |
  | Latest live record on or after that month: live at both flights | 17 | 36 |
  | All changes | 46 | 120 |

  The seven before the later flight are TEAK stems in plots TEAK_043, 044,
  045 and 046 recorded in July 2022 as dead (6) or no longer qualifying (1).
  One of them, in TEAK_046, is recorded live again in September 2024, so the
  change is not certain; with provisional records a second, in TEAK_044, is
  recorded live again in 2026. The last class mostly holds stems recorded
  live after the later flight and not live at a later census, which died
  after it. Two WREF stems in it are instead recorded not live and then live
  again (eight stems, six of them at TEAK, with provisional records).
- **Unrecorded stems.** SOAP's distributed plots and WREF's tower plots carry
  most stems without a later record. No SOAP distributed plot was censused in
  a released year after 2021, and WREF's tower plots were measured in 2022 to
  2024 mostly in dendrometer-only bouts, which record only banded trees:
  twelve WREF tower plots recorded only 1 to 5 of their adopted stems in
  released records, and WREF_080 none. The 2025 census of all WREF tower
  plots, still provisional, records most of them.

### Disturbance and management

The window of a plot runs from the first day of the 2021 flight month to the
last day of the later flight's month, or to the end of the plot's confirming
census when that is later. In released records:

| Site | Plot | Record | Date | Has a confirming census |
| --- | --- | --- | --- | --- |
| ABBY | ABBY_061 | 33 census remarks of a thinning event; 4 individuals removed | September 2021 | yes |
| ABBY | ABBY_062 | 3 census remarks of a thinning event | October 2021 | yes |
| ABBY | ABBY_069 | 8 census remarks of a thinning event | September 2021 | no |
| ABBY | ABBY_075 | 13 census remarks of a thinning event | September 2021 | no |
| ABBY | ABBY_014 | Site management: clear-cut of the "Heart Throb" timber sale, naming the plot's mammal grid | March to June 2024 | yes |
| SOAP | SOAP_046, SOAP_055 | Site management: herbicide (glyphosate) applied, naming the base plots | May and June 2022 | yes |
| SOAP | SOAP_015, SOAP_020 | Site management: herbicide applied, naming the base plots | 19 to 23 June 2023 | no |
| SOAP | SOAP_020 | Site management: the Blue Fire, high severity, naming the base plot | 29 June to 8 July 2021 | no |
| SOAP | SOAP_002 | Site management: flood damage | January and February 2022 | no |

- The ABBY thinning remarks date the census visit after the 2021 flight, not
  the thinning; whether the stands were thinned before or after that flight
  is not recorded.
- **ABBY_014 is excluded by an implementation choice made after the
  declaration** (protocol amendment 2). The protocol counts plot-level
  events; the study counts any record that names a sampling location
  carrying the plot's ID. The harvest record names the plot's mammal grid,
  not its base plot, and is dated after the later flight; it falls inside
  the window only because the window extends to the plot's confirming census
  of November 2024, which records 10 of its adopted stems, and 64 bole
  records in all, as live. Without the exclusion ABBY would confirm 13 plots
  instead of 12, with the same reading.
- Site-wide records in the windows, not assigned to plots: grazing at SJER
  (47 monthly records), SOAP (29) and TEAK (27); access obstructions at SOAP
  (July and August 2021, after the Blue Fire) and TEAK (December 2021 to May
  2022); vandalism and other human disturbance at ABBY (2023 and 2024); one
  unspecified record at WREF.
- **Grazing records changed form in December 2024.** Until November 2024
  NEON's monthly grazing records at SJER, SOAP and TEAK name only the site;
  from December 2024 they list the plots, base plots included. With
  provisional records this puts grazing records on SOAP_004, 015, 020 and 021
  and TEAK_052, inside the windows of plots whose confirming census is the
  provisional 2025 census. The four SOAP distributed plots whose provisional
  census records six or more live stems are therefore excluded, and the
  other seven record fewer, so the provisional censuses add no confirmed
  plot at SOAP or TEAK. Those exclusions reflect a change in record-keeping,
  not a newly recorded disturbance.

### SOAP_020 and the Blue Fire

Two sources disagree on whether the Blue Fire reached SOAP_020, an adopted
distributed plot of the 2021 benchmark.

| Source | What it says |
| --- | --- |
| NEON site management and event reporting (released) | A wildfire, the Blue Fire, of high severity, from 29 June to 8 July 2021, whose record lists `SOAP_020.basePlot.all` among its locations; the fire ended four days before SOAP's 2021 flight of 12 and 13 July |
| The repository's [reference-population audit](reference-population-audit-results.md) | The plot's centroid lies 15 m outside CAL FIRE's mapped perimeter of the Blue Fire, which ended nine days before the flight; its references were measured in June 2019 and "predate a fire before the flight" |

SOAP_020's ten adopted stems (one dominant, three codominant, five
intermediate and one suppressed; 10.7 to 67.5 cm DBH, 7.5 to 23.9 m tall)
were all measured live in June 2019. No released record follows. NEON's
provisional census of 16 April 2025 records eight of them live and two
standing dead, both intermediate (14.7 and 18.6 cm DBH, 11.8 and 13.7 m
tall). This is an open question for the reference audit that bears on the
2021 benchmark itself: if the fire burned the plot, at most two of its ten
stems, the two recorded standing dead in 2025, may have been dead at the 2021
flight and scored as missed; the other eight were live in 2025. Neither the
audit nor the benchmark was re-run or edited here.

#### The camera mosaic over the plot, checked on 8 December 2026

A post hoc check, `scripts/soap020_fire_check.R`, measured NEON's 2021 camera
mosaic over the plot and recomputed the paper's scores without the plot. It
read only; its outputs are under `work/soap020_fire_check/`, and the figure
is below. The stored results, the master tables and the paper are unchanged.
A separate review reproduced its numbers; the comparisons it asked for
were added the same day and are marked below.

The mosaic (DP3.30010.001, RELEASE-2026,
[doi:10.48443/8vq2-s021](https://doi.org/10.48443/8vq2-s021), 10 cm pixels)
is the tile `2021_SOAP_5_299000_4101000_image.tif` that the paper's imagery
arms used. It belongs to the 2021 campaign whose LiDAR was flown on 12 and
13 July, four or five days after NEON's recorded end of the fire (8 July)
and nine or ten days after CAL FIRE's containment date (3 July). The tile
does not record its capture day: its TIFF time stamp, 6 December 2022, is a
processing date.

The plot centre is 299265.56 E, 4101312.95 N (UTM zone 11N), as the sealed
root's `population.csv` and `plot_centroids.csv` give it. The scored square
is the nominal core of ±10 m. NEON's base plot is 40 m by 40 m (±20 m), as
the [density-ladder sweep report](density-ladder-sweep-results.md) states;
NEON's own documents were not read for this check.

**How the colour rules were fixed.** The rules and thresholds are constants
of `scripts/soap020_fire_check_lib.R`. They were written down after a look by
eye at the plot's window and at renders of two reference squares, and before
any number was computed in the plot's window. The look at the plot's window
is the reading by eye tested below, made from two renders of it at 11:31 on
8 December 2026, two hours before the rules were committed, and known when
they were written. The commits of one working session record that order;
they are not a preregistration. The
first outputs were written by code whose last change was committed after
them; the outputs cited here were rewritten after the review by the
committed script. What limits the room a choice of rule had: all nine
combinations of the three pixel rules and three band thresholds put the edge
30 to 38 m south of the centre (table below).

The reference squares (`image_references.csv`) lie more than 500 m from the
plot. They were placed from CAL FIRE's cached perimeters and the distance to
the plot, before any image of them was viewed, using a table of candidate
100 m squares (`work/soap020_fire_check/scratch/ref_candidates.csv`):

- **Unburned square:** 299700 to 299900 E, 4101700 to 4101900 N, outside
  the Blue and Creek perimeters and 564 m from the Blue edge. It follows no
  rule of the candidate table: it was picked by hand as a 200 m square in
  the plot's own tile near the candidates farthest from both perimeters,
  which lie at 299750 to 299950 E, 4101750 to 4101950 N.
- **Burned square:** 299250 to 299350 E, 4100650 to 4100750 N, in tile
  `2021_SOAP_5_299000_4100000_image.tif`. It is the candidate deepest inside
  the Blue perimeter (249 m, tied with the square 50 m north of it; the first
  of the two in the table) among those at least 300 m from the plot.

Brightness is the mean of the three 8-bit bands. Chroma is the largest band
minus the smallest. Saturation is chroma divided by the largest band.

- **Ash** is grey to white and spectrally flat: brightness at least 150 and
  saturation at most 0.06. The two alternatives are a looser rule
  (brightness at least 130) and a stricter one (brightness at least 170,
  saturation at most 0.04). The rule is not proof against exposure.
  Saturation, a ratio, is unchanged only when one gain scales all three bands
  of a source image, and the reference squares show two effects. Haze adds
  light to every band and lowers saturation: the unburned square's eastern
  40 m column, in a hazier source image, flags 14.5% against 1.3% to 3.6% in
  its other columns (`image_reference_columns.csv`). The brightness floor
  depends on exposure. Added after the review: a triangle at the burned
  square's north-west corner, 30 m along its northern edge and 36 m along its
  western edge, lies in a darker source image whose seam was placed by eye
  on a render. There, pixels with saturation at most 0.06 have a median
  brightness of 167, against 217 in the rest of the square. The primary rule
  flags 61.8% of the triangle against 86.3% of the rest
  (`image_reference_subregions.csv`).
- **Char** is dark and flat. Shadows are dark too, but blue sky lights them.
  The char rule therefore takes brightness at most 100, chroma at most 12 and
  blue no higher than red. It does not separate char from shadow here. It
  flags 4.5% of the unburned square, where dark sunlit bark, soil and canopy
  pass it, and 0.02% of the burned square, which holds almost no dark pixels.
  It is reported but never used to place an edge.
- **A 2 m band passes** when 0.50 of its pixels are ash-coloured; the
  alternatives are 0.30 and 0.70. Among 2 m by 40 m bands, the unburned
  square's largest ash share is 0.45 and the burned square's smallest is
  0.57.

| Reference square | Ash, primary rule | Looser | Stricter | Char rule | Ash in log-shaped patches |
| --- | ---: | ---: | ---: | ---: | ---: |
| Unburned | 4.7% | 6.9% | 1.4% | 4.5% | 0.36% |
| Burned | 85.0% | 86.4% | 64.9% | 0.02% | 0.03% |

**Bleached logs and other bright surfaces where nothing burned.** Under the
primary rule, 4.7% of the unburned square's pixels are ash-coloured. By 40 m
column from west to east the shares are 1.4%, 1.3%, 2.6%, 3.6% and 14.5%
(`image_reference_columns.csv`). Log-shaped patches hold 0.36% of the
square's pixels, 8% of its ash-coloured ones (`image_references.csv`). A
patch is log-shaped when it has at least 20 pixels and its axis ratio is at
least 3. Inspected by eye over 299700 to 299800 E, 4101750 to 4101850 N,
most flagged pixels are grey dead shrubs and branches, and most bleached
logs there are tan, so they fail the saturation test. That holds in the
unburned square, not in the plot's window. There, many logs are white and
pass the rule: log-shaped patches hold 8.3% of the ring from 80 to 100 m
around the centre (`image_regions.csv`), against 0.36% of the unburned
square. Such logs inflate the ash share; they do not hide ash.

**At the plot** (`image_regions.csv`). The last column is the share of the
region's area inside CAL FIRE's perimeter of the Blue Fire. The strip row
was added after the review: the 40 m strip from 20 to 100 m north of the
centre, in the same tile and outside the mapped perimeter.

| Region | Ash, primary rule | Looser | Stricter | Char rule | Inside the mapped perimeter |
| --- | ---: | ---: | ---: | ---: | ---: |
| Scored square (±10 m) | 3.0% | 5.8% | 0.45% | 0.11% | 0% |
| Base plot (±20 m) | 2.9% | 5.7% | 0.55% | 0.09% | 13% |
| Ring 0 to 10 m | 3.0% | 5.8% | 0.32% | 0.11% | 0% |
| Ring 10 to 20 m | 3.1% | 5.8% | 0.63% | 0.10% | 11% |
| Ring 20 to 30 m | 3.5% | 5.5% | 0.94% | 0.06% | 29% |
| Ring 30 to 40 m | 13.2% | 15.0% | 8.0% | 0.04% | 32% |
| Ring 40 to 60 m | 21.8% | 23.9% | 15.3% | 0.06% | 33% |
| Ring 60 to 80 m | 20.1% | 22.4% | 12.1% | 0.08% | 34% |
| Ring 80 to 100 m | 19.6% | 22.0% | 10.0% | 0.05% | 32% |
| Strip 20 to 100 m north | 5.3% | 9.6% | 1.5% | 0.10% | 0% |

The char rule cannot fire in the plot's 200 m window: almost no pixel there
is both darker than 100 and achromatic, at most 0.76% of any band of the
profile below (`share_dark_neutral` in `image_profile.csv`). The rule flags
at most 0.41% of any band, and at most 0.04% of any band whose primary ash
share is at least 0.5, the ash bed of the figure (31 bands, from 34 to 100 m
south), where charred logs are visible by eye (`image_profile.csv`). In the
unburned square, in the same tile, it flags 4.5%.

The profile runs in 2 m bands of northing across a 40 m strip centred on the
plot, over ±100 m (`image_profile.csv`). From 26 m south to 24 m north of the
centre, every band's ash share is between 0.013 and 0.047. No band north of
the centre passes any threshold; the largest share there is 0.13, at 86 to
88 m north. South of the centre the share rises from 0.11 (26 to 28 m south)
to 0.32 (30 to 32 m) and 0.52 (32 to 34 m). It stays at 0.70 or more from
34 to 44 m south. The edge is measured only within this strip.

Distance to the near edge of the nearest passing band south of the centre
(`image_distances.csv`):

| Pixel rule | Band threshold | From the centre | From the scored square's edge | From the base plot's edge |
| --- | --- | ---: | ---: | ---: |
| Primary | 0.50 | 32 m | 22 m | 12 m |
| Primary | 0.30 | 30 m | 20 m | 10 m |
| Primary | 0.70 | 34 m | 24 m | 14 m |
| Looser | 0.30, 0.50, 0.70 | 30, 32, 34 m | 20, 22, 24 m | 10, 12, 14 m |
| Stricter | 0.30, 0.50, 0.70 | 32, 34, 38 m | 22, 24, 28 m | 12, 14, 18 m |

CAL FIRE's perimeter crosses the strip mostly 14 to 18 m south of the
centre: the bands there are 60% and 98% inside it. The centre is 14.6 m from
the perimeter's edge. Inside the mapped perimeter but north of the ash, from
14 to 26 m south, the bands' ash shares are 0.016 to 0.047, as low as in the
scored square.

![SOAP_020 in NEON's 2021 camera mosaic, with the ash profile](figures/soap020_fire_check.png)

**The reading by eye, tested.** A reading of a 200 m window by eye had put
fresh grey ash and charred logs over the southern part, with a northern edge
about 25 to 30 m south of the centre beside what looked like a bulldozed line,
and green crowns with no ash in the scored square. The measurement supports
the ash part of that reading. Within the strip, the ash share starts to rise
26 to 28 m south of the centre and reaches 0.50 at 32 m. Across the
alternatives that edge lies 30 to 38 m south, a few metres further than the
reading by eye. The scored square's ash share, 3.0%, is lower than that of
the strip 20 to 100 m north of the centre in the same tile (5.3%). It also
lies within the range of the unburned square's four western columns (1.3% to
3.6%), a different stand in a different source image. The measurement cannot
test the charred logs, because the char rule cannot fire in the plot's
200 m window.
The bulldozed line and the colour of the crowns were not measured. Seen in
the figure and not measured: a pinkish ground tone west of the plot, which
could be dry grass, soil or fire retardant.

**Limits of the image.**

- It is one image, from the campaign flown four or five days after the
  fire's recorded end. It shows the ground after the fire, not when or how
  the fire burned.
- Colours are not burn severity. White ash marks consumed fuel, not tree
  mortality. A low-intensity surface fire can leave little white ash. The
  rules separate ash beds from this stand's unburned floor in the two
  reference squares; no field severity was available to validate them.
- A low ash share in the scored square does not show that no stem was
  scorched. Only ground between crowns is visible from above. Scorched
  crowns, charred boles and surface fire under crowns do not show as ash, and
  blackened ground would not register, because the char rule cannot fire in
  the plot's 200 m window. Near the plot, orthorectification smears the
  crowns in the mosaic.
- Positions carry errors. The repository states no positional accuracy for
  the camera mosaic. NEON's issue log for the product, downloaded with the
  tiles (`issueLog_DP3.30010.001.csv` under `work/paper_runs/neon/SOAP/rgb/`),
  lists SOAP among seven sites with "Inaccurate geolocation of camera pixels
  due to noise identified in lidar derived DSMs", which "generally affects
  <1% of pixels within the site and introduces pixel geolocation errors on
  the order of meters", for data from 1 May 2021 to 30 June 2022. Its
  resolution, dated 8 December 2022, is that "downstream products were
  re-processed". The four surveyed grid points at the corners of the scored
  square carry NEON coordinate uncertainties of 0.1 m
  (`work/paper_runs/neon_location_cache/`). The centre lies 0.10 m from
  their mean. An error of metres in the mosaic would shift every distance
  above by as much. The repository has no figure for the accuracy of CAL
  FIRE's perimeter.

**Scores without the plot** (`drop_one.csv`, `drop_one_arms.csv`). All
twelve of the paper's arms were read from their stored per-plot results, at
every rung including the QL2 rung (3.2 points/m²). Scores were pooled by
summed counts with `mt_boot_scores()` from `master_tables_lib.R`. With the
plot, the estimates reproduce the stored master tables
(`work/paper_runs/master_tables/master_long.csv`) to within 10⁻¹⁵. Over 52
arm and rung cells per scope (the California row was added after the
review):

| Scope | Reference stems, with and without | Largest change in recall | In precision | In F1 | Recall bound |
| --- | --- | --- | --- | --- | ---: |
| Five sites | 2,525 and 2,515 | +0.0014 (AMS3D, QL2 rung) | +0.0012 (SAM2Point, native) | +0.0010 (TreeisoNet, rung 4) | 0.0040 |
| California (SJER, SOAP, TEAK) | 662 and 652 | +0.0054 (AMS3D, native) | −0.0044 (Detectree2, native) | +0.0026 (SAM2Point, native) | 0.0153 |
| SOAP | 231 and 221 | +0.0189 (AMS3D, QL2 rung) | −0.0100 (Detectree2, native) | +0.0098 (SAM2Point, native) | 0.0452 |

The recall bound follows from the plot's share of the reference stems.
Leaving out n of N stems changes pooled recall by n·|R − r| / (N − n), where
R is the pooled recall and r the plot's. That is at most n / (N − n): 10 /
2,515 at five sites, 10 / 652 in California and 10 / 221 at SOAP. Precision
and F1 also depend on the detections, so the stem counts alone do not bound
them.

Without the plot, some pairs of arms trade places by F1. The stored 95%
plot-bootstrap intervals of each pair, with the plot, overlap almost
entirely:

| Scope | Rung | Arms | F1 with the plot [interval] | F1 without |
| --- | --- | --- | --- | --- |
| Five sites | 8 | ForestFormer3D, SegmentAnyTree | 0.4871 [0.4663, 0.5088], 0.4866 [0.4626, 0.5086] | 0.4870, 0.4871 |
| Five sites | QL2 | `multichm`, TreeisoNet | 0.4492 [0.4311, 0.4693], 0.4489 [0.4224, 0.4735] | 0.4496, 0.4497 |
| California | 4 | AMS3D, TreeisoNet | 0.3628 [0.3163, 0.4113], 0.3615 [0.3216, 0.4022] | 0.3617, 0.3633 |
| SOAP | QL2 | CHM-VWF, TreeisoNet | 0.3886 [0.3338, 0.4446], 0.3829 [0.3421, 0.4245] | 0.3871, 0.3872 |

The plot appears in none of the 23 stored censused-subplot score files
(`drop_one_census_files.csv`), so the censused-subplot tables are unaffected.

**What the three sources now jointly support.**

- NEON's record names the base plot among the fire's locations. CAL FIRE
  maps the fire's edge 15 m south of the centre, across the southern 13% of
  the base plot. Within the 40 m strip through the plot, the image's ash
  share rises above background from 26 m south of the centre and forms a bed
  from 30 to 38 m south, 10 to 18 m beyond the base plot's southern edge.
- The scored square (3.0%) and the base plot (2.9%) show fewer ash-coloured
  pixels than the strip 20 to 100 m north of the centre, outside the mapped
  perimeter in the same tile (5.3%).
- Together, if the georeferencing holds, they support this: within the
  strip, the Blue Fire consumed fuel south of a line 30 to 38 m south of the
  centre. The mapped perimeter and NEON's location list both take in ground
  near the plot that shows no ash. In the image, which the flight dates put
  four or five days after the fire's recorded end, the visible ground of the
  scored square shows no white-ash bed. Only ground between crowns is
  visible, and the char rule flags essentially nothing anywhere in the
  plot's 200 m window, even over the ash bed where charred logs are visible,
  so blackened ground from a surface fire would not register.

What stays open:

- whether surface fire or scorch reached the scored square or any of its ten
  stems;
- whether NEON's record means fire inside the base plot or lists the plot
  among locations in the incident area;
- why two of the stems were recorded standing dead in 2025.

Whatever the answer, leaving the plot out moves no pooled score by more than
0.0014 at five sites, 0.0054 in California or 0.019 at SOAP, the scopes
shown above.

### The reference reading

The declared rule counts a plot when its window holds no disturbance or
management record and one census from the later flight's year on records at
least six of its 2021 stems as live. At 19 of the 46 confirming plots that
census is also the census in which the stems it needs were measured for the
2021 reference, after both flights, so the rule passes by construction. The
rule stands, as protocol amendment 2 records: a stem measured live after both
flights was alive at both, which is what a comparison on stems live in both
epochs needs. It is not a re-census. The stricter count, a sensitivity added
after the results, counts only stems measured before the later flight's year
that one census from that year on records as live. A plot "confirms only
with stems from that census" when, without the stems whose reference was
measured in the confirming census, fewer than six live stems remain.

| Site | Confirming plots, declared rule | Of which confirm only with stems whose reference comes from that census | Stricter count | Declared rule (stricter count) with provisional records | Confirming plots whose every reference stem was measured after the 2021 flight | With some stems measured after it | Years from the 2021 flight to those references |
| --- | ---: | ---: | ---: | --- | ---: | ---: | --- |
| SJER | 6 | 4 | 2 | 6 (2) | 6 | 0 | 1.6 to 3.6 |
| SOAP | 5 | 4 | 1 | 5 (1) | 5 | 0 | 0.2 to 2.2 |
| TEAK | 5 | 0 | 5 | 5 (5) | 5 | 0 | 0.2 to 3.2 |
| WREF | 18 | 10 | 8 | 31 (21) | 12 | 6 | 0.2 to 3.1 |
| ABBY | 12 | 1 | 11 | 12 (11) | 2 | 7 | 0.1 to 3.3 |

SOAP is go under the declared rule and would be hold under the stricter
count, with no margin either way: four of its five confirming plots (SOAP_048,
049, 050 and 057) confirm only with stems whose references were measured in
September and October 2023, after both flights (all but one stem at SOAP_048
and SOAP_057, whose other stem dates from December 2021), and SOAP_057 holds
exactly six stems. Only SOAP_031 has stems measured before 2023 and
recorded live again. Which reading governs a freeze at SOAP is the
repository owner's decision. SJER is hold under both; TEAK, WREF and ABBY are
go under both.

**What the declared rule does not show.** Where a plot's reference was
measured after the 2021 flight, the reference describes the later epoch, and
a comparison between the epochs is biased toward the later one at that plot.

- Precision: trees alive at the 2021 flight that died before the census are
  absent from the reference. Their crowns count as false detections in the
  2021 scores, and may not in the later epoch if the dead trees have lost
  their crowns or fallen.
- Recall: whether a stem belongs to the reference holds, since it was live
  at both flights, but its attributes do not. The references carry the
  heights and diameters of the later census, after up to 3.6 years of growth
  at SJER, 2.2 at SOAP, 3.2 at TEAK, 3.1 at WREF and 3.3 at ABBY (the years
  from the 2021 flight to the references, in the table above), and the
  matcher gates on reference height. Stems that reached 10 cm DBH only after
  the 2021 flight are references in both epochs, although in 2021 they were
  below the population's threshold and possibly below the canopy: in the
  confirming plots 19 stems were below 10 cm at every record up to the 2021
  flight (14 of them at TEAK), and 128 have no record before it, so their
  size then is unknown (`stems_below10_at_flight21` and
  `stems_unrecorded_at_flight21` in `plot_reference.csv`).

The site table above counts a plot as affected only when every reference
stem postdates the 2021 flight: every confirming plot at SJER, SOAP and TEAK, 12
of 18 at WREF and 2 of 12 at ABBY. Six more confirming plots at WREF and
seven at ABBY are partly affected: some of their reference stems postdate
the flight. Among all adopted plots the whole reference postdates the flight
at 6 of 6 SJER, 7 of 18 SOAP, 19 of 19 TEAK, 13 of 38 WREF and 11 of 25 ABBY
plots.

Per confirming plot (released records; `plot_reference.csv`). "Live in the
census" counts the stems the confirming census records as live; "from that
census" those whose reference was measured in it; "re-recorded" the stems
measured before the later flight's year and recorded live in a census from
that year on, with their share of the plot's adopted stems.

| Site | Plot | Type | Adopted stems | Confirming census | Live in the census | From that census | Re-recorded (share) | Confirms only with stems from that census | References measured after the 2021 flight |
| --- | --- | --- | ---: | --- | ---: | ---: | --- | --- | --- |
| SJER | SJER_046 | tower | 6 | Nov 2023 | 6 | 0 | 6 (100%) | no | all 6, 1.6 yr |
| SJER | SJER_047 | tower | 6 | Dec 2023 | 6 | 1 | 5 (83%) | yes | all 6, 1.6 to 2.7 yr |
| SJER | SJER_050 | tower | 22 | Dec 2023 | 20 | 0 | 20 (91%) | no | all 22, 1.6 to 3.6 yr |
| SJER | SJER_051 | tower | 6 | Nov 2024 | 6 | 6 | 0 (0%) | yes | all 6, 3.6 yr |
| SJER | SJER_052 | tower | 8 | Nov 2024 | 8 | 7 | 1 (12%) | yes | all 8, 1.7 to 3.6 yr |
| SJER | SJER_053 | tower | 9 | Nov 2024 | 9 | 8 | 1 (11%) | yes | all 9, 1.7 to 3.6 yr |
| SOAP | SOAP_031 | tower | 34 | Sep 2023 | 25 | 1 | 24 (71%) | no | all 34, 0.2 to 2.2 yr |
| SOAP | SOAP_048 | tower | 31 | Sep 2023 | 31 | 30 | 1 (3%) | yes | all 31, 0.4 to 2.2 yr |
| SOAP | SOAP_049 | tower | 8 | Oct 2023 | 8 | 8 | 0 (0%) | yes | all 8, 2.2 yr |
| SOAP | SOAP_050 | tower | 27 | Oct 2023 | 27 | 27 | 0 (0%) | yes | all 27, 2.2 yr |
| SOAP | SOAP_057 | tower | 6 | Oct 2023 | 6 | 5 | 1 (17%) | yes | all 6, 0.4 to 2.2 yr |
| TEAK | TEAK_043 | tower | 16 | Aug 2023 | 11 | 0 | 12 (75%) | no | all 16, 0.3 to 3.1 yr |
| TEAK | TEAK_044 | tower | 73 | Aug 2023 | 62 | 0 | 67 (92%) | no | all 73, 0.3 to 3.1 yr |
| TEAK | TEAK_045 | tower | 30 | Aug 2023 | 27 | 0 | 27 (90%) | no | all 30, 0.4 yr |
| TEAK | TEAK_046 | tower | 43 | Aug 2023 | 39 | 4 | 36 (84%) | no | all 43, 0.2 to 3.1 yr |
| TEAK | TEAK_047 | tower | 32 | Aug 2023 | 29 | 0 | 30 (94%) | no | all 32, 0.3 to 3.2 yr |
| WREF | WREF_001 | distributed | 9 | Oct 2022 | 9 | 9 | 0 (0%) | yes | all 9, 1.2 yr |
| WREF | WREF_002 | distributed | 69 | Nov 2022 | 67 | 36 | 31 (45%) | no | 36 of 69 |
| WREF | WREF_003 | distributed | 51 | Oct 2022 | 51 | 51 | 0 (0%) | yes | all 51, 1.2 yr |
| WREF | WREF_004 | distributed | 13 | Oct 2022 | 13 | 13 | 0 (0%) | yes | all 13, 1.2 yr |
| WREF | WREF_005 | distributed | 26 | Oct 2022 | 26 | 26 | 0 (0%) | yes | all 26, 1.2 to 1.3 yr |
| WREF | WREF_007 | distributed | 25 | Oct 2022 | 25 | 25 | 0 (0%) | yes | all 25, 1.2 yr |
| WREF | WREF_010 | distributed | 12 | Nov 2022, partial census | 12 | 10 | 2 (17%) | yes | 10 of 12 |
| WREF | WREF_011 | distributed | 28 | Oct 2022 | 28 | 28 | 0 (0%) | yes | all 28, 1.3 yr |
| WREF | WREF_012 | distributed | 8 | Oct 2022 | 8 | 8 | 0 (0%) | yes | all 8, 1.3 yr |
| WREF | WREF_013 | distributed | 49 | Oct 2022 | 48 | 48 | 0 (0%) | yes | 48 of 49 |
| WREF | WREF_014 | distributed | 21 | Nov 2022 | 21 | 21 | 0 (0%) | yes | all 21, 1.3 yr |
| WREF | WREF_073 | tower | 57 | Sep 2022 | 54 | 0 | 54 (95%) | no | all 57, 0.2 yr |
| WREF | WREF_074 | tower | 39 | Oct 2022 | 38 | 1 | 37 (95%) | no | all 39, 0.2 to 1.2 yr |
| WREF | WREF_075 | tower | 63 | Sep 2022 | 59 | 0 | 60 (95%) | no | all 63, 0.2 to 3.1 yr |
| WREF | WREF_076 | tower | 32 | Oct 2022 | 32 | 0 | 32 (100%) | no | all 32, 0.3 yr |
| WREF | WREF_077 | tower | 22 | Oct 2022 | 20 | 0 | 20 (91%) | no | 21 of 22 |
| WREF | WREF_083 | tower | 16 | Sep 2022, dendrometer-only bout | 9 | 0 | 9 (56%) | no | 9 of 16 |
| WREF | WREF_085 | tower | 23 | Sep 2022, dendrometer-only bout | 6 | 0 | 6 (26%) | no | 6 of 23 |
| ABBY | ABBY_003 | distributed | 15 | Oct 2024 | 15 | 0 | 15 (100%) | no | none |
| ABBY | ABBY_006 | distributed | 15 | Oct 2024 | 15 | 0 | 15 (100%) | no | none |
| ABBY | ABBY_008 | distributed | 10 | Nov 2024 | 10 | 0 | 10 (100%) | no | none |
| ABBY | ABBY_010 | distributed | 18 | Oct 2024 | 17 | 1 | 16 (89%) | no | 1 of 18 |
| ABBY | ABBY_016 | distributed | 19 | Nov 2024 | 18 | 1 | 17 (89%) | no | 1 of 19 |
| ABBY | ABBY_017 | distributed | 24 | Nov 2024 | 24 | 6 | 18 (75%) | no | 6 of 24 |
| ABBY | ABBY_023 | distributed | 48 | Oct 2024 | 46 | 14 | 32 (67%) | no | 14 of 48 |
| ABBY | ABBY_025 | distributed | 20 | Nov 2024 | 19 | 1 | 18 (90%) | no | 1 of 20 |
| ABBY | ABBY_063 | tower | 30 | Sep 2022 | 29 | 1 | 29 (97%) | no | 29 of 30 |
| ABBY | ABBY_070 | tower | 53 | Aug 2022 | 53 | 0 | 53 (100%) | no | 52 of 53 |
| ABBY | ABBY_073 | tower | 55 | Sep 2022 | 49 | 6 | 44 (80%) | no | all 55, 0.1 to 3.2 yr |
| ABBY | ABBY_077 | distributed | 28 | Nov 2024 | 28 | 28 | 0 (0%) | yes | all 28, 3.3 yr |

The WREF tower plots WREF_083 and WREF_085 are confirmed from dendrometer-only
bouts, which recorded 9 and 6 live stems; WREF_010 is confirmed by a partial
census. Without these three WREF still confirms 15 plots under the declared
rule and 6 under the stricter count.

## Sampled-area correction

NEON's change log of 12 November 2026 reports that the growth-form sampled
area, nested-subplot area and presence fields of `vst_perplotperyear` were
blank, wrongly filled or wrongly calculated, with corrected values "available
now in provisional data and in RELEASE-2027".

The events checked are the census events from which adopted stems are scored
(145 plot events, joined as `neon_historical_support` joins them; 83 stems,
33 of them at SJER, have a scored-year record that does not resolve to one
event and are left out) and the 68 plot events admitted in the four
censused-subplot declarations; 53 are in both, 160 in all (SJER 9, SOAP 24,
TEAK 27, WREF 56, ABBY 44). For each, 30 fields were compared: the nine that
`neon_reference_support_lib.R` reads and every `nestedSubplotArea*`,
`totalSampledArea*` and `*Present` field.

**The corrected values cannot be told apart from the released ones through
the API.** What was tried on 7 December 2026 (`sampled_area_queries.csv`):

1. The product download with provisional data included (`neonUtilities`
   3.0.3, `loadByProduct(include.provisional = TRUE)`): provisional plot
   records exist only for the events of census visits from 2025 on. None of
   the 160 events has a provisional row; all 4,800 field comparisons are "no
   corrected row".
2. The data endpoint of each of the 41 site-months that hold those events,
   with no release given: HTTP 200 for all 41, serving RELEASE-2026 and the
   same `vst_perplotperyear` file (name, publication time stamp and checksum)
   as the request for RELEASE-2026. As a positive control, the latest
   provisional month of each site (for example WREF 2026-09), asked the same
   way, is served as `PROVISIONAL`.
3. The same endpoint asked for release `PROVISIONAL`: HTTP 400 for all 41
   months and also for the five provisional control months, with the saved
   response "Release not found. See data response element for valid
   releases.", listing RELEASE-2021 to RELEASE-2026. These answers show only
   that the API rejects that form of query; the conclusion rests on the first
   two routes.

The product record read the same day lists provisional months only from 2025
on for these sites.

**What the correction could change.** By the code, not by data:

- The adopted population cannot change through these fields.
  `neon_ground_truth.R` reads plot centres, plot types, UTM zones and dates
  from `vst_perplotperyear`, and no sampled-area, nested-subplot or presence
  field; `freeze_clips.R` builds the population from that reference. The
  duplicate correction to `vst_apparentindividual` announced on 17 November
  2026 could change it and was not checked.
- The census support could change. `neon_event_subplots` rejects an event
  whose listed subplot areas do not sum to `totalSampledAreaTrees`, and
  `neon_historical_support` classifies events by that field, so a corrected
  value could remove or add admitted events. Which, if any, cannot be known
  before the corrected values are released.

## The design a repeat comparison needs

Recommended to a later protocol, not tested here. Per-plot core density
ratios between the epochs run from 0.58 to 2.21 at the go sites, so a
comparison of the two flights at native density would confound
repeatability with density. The comparison should therefore pair each plot
at a common density: thin the denser epoch's clip to the sparser one's
density, or thin both to a level below both, and score both epochs on the
same stems live in both. Alternatively it can model the native-density
difference against each plot's density ratio and report repeatability at a
ratio of one. Thinning here means point thinning: whole-pulse thinning needs
GPS times that separate pulses, which only the later ABBY flight's tiles
(and the 2021 SJER, WREF and ABBY tiles) have. Precision and recall should
be compared only where the reference predates the 2021 flight, or reported
with the limits stated under [The reference reading](#the-reference-reading).

## What a go allows

At SOAP, TEAK, WREF and ABBY the later flight's clips may be frozen to a new
root with `freeze_clips.R ... OUT=`, after the later epoch's tiles are
acquired with `prepare_sparse_epoch.R` and its field reference is built with
`neon_ground_truth.R` in a job directory of its own; at SOAP the go is
qualified, as [The reference reading](#the-reference-reading) states.
Nothing else is authorised: no detector runs and no score until
NEON releases the corrected sampled-area values, and then only on stems live
in both epochs. Confirmed plots at SOAP and TEAK are five tower plots each,
and the provisional 2025 censuses add none there, because of the grazing
records described above.

SJER holds: its later flight is a different density with a different sensor,
comparable with 2021 only on thinned levels, which is a question for the
[native sparse epoch study](native-sparse-epoch-results.md)'s kind of design,
not a repeat.

## Not checked

- Field-to-LiDAR positional agreement of the later flights beyond the
  declared coordinate systems.
- Density on plots outside the one full tile per site; elsewhere density
  comes from headers, which count noise returns.
- Flight dates from the points: every tile stores GPS week time.
- Canopy change between the flights other than what the census records, and
  whether the ABBY thinning recorded in September 2021 preceded the 2021
  flight.
- Field references for the later years (`neon_ground_truth.R` was not run
  for 2022 or 2023), and censused-subplot support for the later epoch.
- NEON's correction of duplicate records in `vst_apparentindividual`
  (17 November 2026).
- Whether the Blue Fire burned SOAP_020. One camera image was measured later
  ([the camera mosaic over the
  plot](#the-camera-mosaic-over-the-plot-checked-on-8-december-2026)); what
  stays open is listed there.

## Reproduction

```sh
export CLAUDE_JOB_DIR="$PWD/work"   # NEON_TOKEN set outside the repository
Rscript scripts/preflight_repeat_flights.R OUT="$PWD/work/repeat_flight_preflight"
```

The script reads the sealed root `neon/frozen_2021`, the 2021 references and
the 2021 tiles under `neon/`, and writes only under `OUT`. It checks the
SHA-256 of the root's three tables before and after the run. Steps cache
their outputs and can be rerun one at a time with `STEPS=`. Outputs under
`work/repeat_flight_preflight/`: `flight_months.csv`, `flight_choice.csv`,
`reports.csv`, `flight_sensors.csv`, `acquisition_settings.csv`,
`sbet_reports.csv`, `tile_headers.csv`, `header_check_2021.csv`,
`full_tile_plots.csv`, `full_tile_summary.csv`, `census_events.csv`,
`stem_status.csv`, `plot_reference.csv`, `management_plot_events.csv`,
`management_site_events.csv`, `sampled_area_event_list.csv`,
`sampled_area_events.csv`, `sampled_area_queries.csv`, `site_readings.csv`,
`sources_log.csv` and `run_record.json`, with the archived product records
(`api/`), file lists without download URLs (`listings/`), processing and
trajectory reports (`reports/`), header bytes (`headers/`), the five later
tiles (`tiles/`) and the census downloads (`census/`). The table the
protocol calls `plot_disturbance.csv` was not written separately: its
columns (remark records, removed and burned individuals, site-management
events, window end) are in `plot_reference.csv`.

The SOAP_020 check of 8 December 2026 needs no network and about 1.2 GB of
memory:

```sh
CLAUDE_JOB_DIR="$PWD/work" Rscript scripts/soap020_fire_check.R
Rscript -e 'testthat::test_file("tests/testthat/test-soap020-fire-check.R")'
```

It reads the mosaic tiles under `work/paper_runs/neon/SOAP/rgb/`, CAL FIRE's
perimeters cached by the reference-population audit
(`work/paper_runs/reference_audit/fire_cache/`, checked against its
manifest), the sealed root, the stored per-plot results of the paper's arms
(`work/paper_runs` and, for the QL2 rung, `work/paper_runs_ql2`) and the
stored master tables. It checks that each tile has the same SHA-256 after the
run, and writes only under `work/soap020_fire_check/`: `image_profile.csv`,
`image_regions.csv`, `image_distances.csv`, `image_references.csv`,
`image_reference_columns.csv`, `image_reference_subregions.csv`,
`image_inputs.csv` (inputs and their SHA-256), `soap020_fire_check.png`,
`drop_one.csv`, `drop_one_arms.csv` and `drop_one_census_files.csv`.
