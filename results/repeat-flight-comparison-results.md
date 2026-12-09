# Repeat NEON flights: freeze and comparison status

Status on 8 December 2026. **Part A is done: the later flights' clips are
frozen to four sealed roots and checked. No detector has been run and
nothing has been scored.** This stage follows the
[repeat-flight preflight](repeat-flight-preflight-results.md), which read go
at SOAP, TEAK, WREF and ABBY and hold at SJER, under the
[freeze and comparison protocol](../docs/repeat-flight-comparison-protocol.md).

- **Part A, the freeze**, acquired the later flights' tiles (July 2023 at
  SOAP and TEAK, July 2022 at WREF and ABBY), built the later epoch's field
  reference in a job directory of its own and froze the later flights' plot
  clips to four new roots. Every check that can stop the stage passed.
- **Part B, the comparison**, scores CHM-VWF and `multichm` on both flights
  against the same stems, live at both flights by the census records. It
  waits for NEON's corrected sampled-area values (announced for
  RELEASE-2027) and for the protocol's first check under them.

**The primary level is rung 8.** By the protocol's score-blind rule, rung 8
is primary unless 10% or more of the eligible plots take a different canopy
model in the two epochs there. None of the 82 eligible plots at TEAK, WREF
and ABBY does (`primary_level.json`).

## Decisions

The repository owner decided on 8 December 2026, before any later tile was
downloaded, that SOAP is frozen with the other three sites and is a
sensitivity in the comparison, and settled the protocol's other open points:
the primary level by the rule above, one worker for the freeze, the frame
and canopy screens in the checks, a reading margin of ±0.05 with conditions
on its wording, and the change between flights of the contrast between the
two arms as the first secondary quantity. The protocol records these as
decisions D1 to D12, each with the options considered; D1's options, and
D11 and D12 (the arm contrast and the per-plot spread of Part B), were
written in by its amendment 1, after the freeze and before any score. The
same amendment makes the first of the two lasR runs of the primary level the
primary one, leaves offsets on the edge of the shift search or with a
correlation below 0.5 out of the frame median, and corrects how `multichm`
depends on density.

## What was done, and when

| Step | When (+04:00) | Wall time | Peak memory |
| --- | --- | --- | --- |
| Protocol with the decisions committed | 13:51:05 | — | — |
| Later references, four sites | 13:51 to 13:59 | 1.7 to 2.1 min each | 196 MiB |
| Acquisition of 63 tiles | 13:59:13 to 14:22:44 | 23.5 min (8.0 MB/s) | 243 MiB |
| Freeze, `frozen_2023` | 14:24 to 15:06 | 41.8 min | 588 MiB |
| Freeze, `frozen_2022` | 15:06 to 15:54 | 48.4 min | 564 MiB |
| Freeze, `frozen_2023_ql2` | 15:54 to 16:11 | 17.2 min | 587 MiB |
| Freeze, `frozen_2022_ql2` | 16:11 to 16:31 | 19.3 min | 553 MiB |
| Tile check | 14:23:10 to 14:23:50 | 0.7 min | 229 MiB |
| Checks of the roots, density, screens and primary level | 16:30 to 16:34 | 3.4 min | 312 MiB |

Each step ran as one R process with one worker. Before each freeze 17.4 to
56.5 GB were available. Times and memory are in `checks/run_record.json`.
The tile check ran 15 s before its code was committed (`bbd9670`, 14:24:05),
from the same files: the check script and library of that commit have the
MD5s recorded in the run record for every check run. The summary of the
screens was written again at 16:59 under amendment 1 by the new stage
`frame`, which reads `screens.csv` only and adds its `offset_determined`
column, with the code committed right after it (`aa6ccb1`).

## Tiles

All 63 pinned tiles (11.29 GB) were downloaded and match their listed size
and CRC32C; the archived file lists match the pinned digests
([repeat-flight-tiles.json](../docs/repeat-flight-tiles.json)). Every header
declares the site's frame (EPSG:32611 at SOAP and TEAK, EPSG:32610 at WREF
and ABBY): LAS 1.4 point format 7 at SOAP, TEAK and WREF and LAS 1.3 point
format 3 at ABBY, as the preflight read them. The SHA-256 of each tile is in
`checks/tile_sha256.csv`. The fresh file lists also carry the same
processing reports as the lists the preflight read (four PDF reports each,
and every other file the same in name, size and CRC32C;
`plan/fresh_listings.csv`), so the sensor and dates of A1 stand (protocol
A10 item 6).

## References and roots

The later references rest on the same RELEASE-2026 census rows as the 2021
references (the cached files, with the MD5s the protocol pins). Every plot
centre is the same as in the 2021 root (`checks/centre_check.csv`).

| Root | Sites | Levels | Plots | Cells, all usable | `clip_manifest.csv` SHA-256 |
| --- | --- | --- | ---: | ---: | --- |
| `frozen_2023` | SOAP, TEAK | native, 8, 4, 2, 1 | 63 | 315 | `097cc80bc7ed31dc90d3780442d15e075c4196c887e3dcc3e44ec64edf107b65` |
| `frozen_2022` | WREF, ABBY | native, 8, 4, 2, 1 | 71 | 355 | `97c91791a81ba3b3fa0f783ffa5bd044f56cd732b24ff2be9cd80088c6ee1031` |
| `frozen_2023_ql2` | SOAP, TEAK | native, 3.2 | 63 | 126 | `ca0f64e1ad86235b7c1f1a3ebdde10618b8d3093254cdc8849b0b6fd0a1d6a3a` |
| `frozen_2022_ql2` | WREF, ABBY | native, 3.2 | 71 | 142 | `86e04ec9059a3dd2aabf9142dc5e76dddcaae2adcdf321f34986e10891b0c2eb` |

The roots hold 948 MiB; with the tiles the job directory holds 12 GB. Their
records are committed as `docs/repeat-flight-frozen-record-<root>.json`.

| Site | Adopted plots, 2021 → later | Adopted core stems, 2021 → later |
| --- | --- | --- |
| SOAP | 18 → 18 | 231 → 230 |
| TEAK | 19 → 19 | 374 → 368 |
| WREF | 38 → 38 | 1,063 → 1,053 |
| ABBY | 25 → 28 | 800 → 867 |

As predicted, only ABBY's plot membership changes: with the 2024 census
nearest to 2022, ABBY_002, 004, 009 and 013 become adopted and ABBY_001 does
not. In the other two populations `relaxed` gains ABBY_002, 004, 011 and
013, and `all_mapped` loses ABBY_001 and 011 (`population_vs_2021.csv`).
The adopted core stems fall by 1 at SOAP, 6 at TEAK and 10 at WREF, net:
13 stems leave and 7 join at TEAK, 12 leave and 2 join at WREF, most of
those that leave recorded dead in the census nearest the later year. Every
stem keeps its position (the same named-point coordinates and offsets). The
comparison takes its plots and stems from the 2021 adopted population and
the census records, so none of this changes them.

## Checks

From `checks/` under the job directory:

- **The 2021 roots are unchanged.** All eight tables of `frozen_2021` and
  `frozen_2021_ql2` keep their recorded digests, before the acquisition and
  after the last freeze (`root_digests_before.csv`,
  `root_digests_after.csv`).
- **The new roots.** Each freeze contract has the reference year, seed salt
  0, thinning by returns, one lidR thread and the 2021 package versions
  (lidR 4.3.2, rlas 1.9.2, terra 1.8.29, R 4.3.3; `root_contracts.csv`). The
  QL2 roots' native cells are byte-identical to the canonical roots', 134 of
  134 (`ql2_native_identity.csv`). All 134 plots of the 2021 root at these
  sites are in the later roots with the same centre, plot type and core
  (`population_vs_2021.csv`).
- **No cell is upsampled** in either epoch at any level, so every plot holds
  all six levels in both.
- **Coverage.** At least 96% of every core's 2 m cells hold a first return
  in both native clips (`screens.csv`), above the 95% the comparison needs.

### Density beside 2021

First returns per m², medians over plots, whole clip and nominal core
(`density_summary.csv`, `density.csv`).

| Site | Level | Plots | Clip, 2021 → later | Core, 2021 → later | Core ratio later / 2021, median (range) | Returns per pulse, 2021 → later |
| --- | --- | ---: | --- | --- | --- | --- |
| SOAP | native | 27 | 12.49 → 13.12 | 12.63 → 12.69 | 1.03 (0.63–2.45) | 1.44 → 1.30 |
| SOAP | 8 | 27 | 6.10 → 6.54 | 5.79 → 6.50 | 1.09 (0.98–1.32) | 1.33 → 1.25 |
| SOAP | 4 | 27 | 3.08 → 3.35 | 2.88 → 3.24 | 1.09 (0.97–1.31) | 1.33 → 1.25 |
| SOAP | 3.2 | 27 | 2.49 → 2.68 | 2.30 → 2.61 | 1.10 (0.98–1.29) | 1.33 → 1.25 |
| SOAP | 2 | 27 | 1.57 → 1.72 | 1.45 → 1.63 | 1.11 (0.99–1.27) | 1.33 → 1.25 |
| SOAP | 1 | 27 | 0.79 → 0.87 | 0.73 → 0.81 | 1.10 (0.96–1.45) | 1.34 → 1.26 |
| TEAK | native | 36 | 12.61 → 12.49 | 11.41 → 11.94 | 1.00 (0.42–2.83) | 1.65 → 1.54 |
| TEAK | 8 | 36 | 5.50 → 5.84 | 4.90 → 5.36 | 1.08 (0.93–1.22) | 1.53 → 1.46 |
| TEAK | 4 | 36 | 2.87 → 3.02 | 2.45 → 2.69 | 1.06 (0.98–1.27) | 1.53 → 1.45 |
| TEAK | 3.2 | 36 | 2.31 → 2.43 | 1.98 → 2.16 | 1.07 (0.99–1.21) | 1.53 → 1.45 |
| TEAK | 2 | 36 | 1.46 → 1.53 | 1.24 → 1.33 | 1.07 (0.91–1.30) | 1.52 → 1.45 |
| TEAK | 1 | 36 | 0.73 → 0.77 | 0.63 → 0.68 | 1.08 (0.95–1.19) | 1.52 → 1.46 |
| WREF | native | 39 | 8.77 → 10.14 | 8.58 → 9.87 | 1.08 (0.58–2.10) | 1.92 → 1.75 |
| WREF | 8 | 39 | 4.39 → 4.92 | 4.17 → 4.59 | 1.10 (1.04–1.20) | 1.91 → 1.72 |
| WREF | 4 | 39 | 2.29 → 2.55 | 2.08 → 2.32 | 1.11 (1.04–1.19) | 1.91 → 1.72 |
| WREF | 3.2 | 39 | 1.84 → 2.06 | 1.67 → 1.85 | 1.10 (1.00–1.18) | 1.89 → 1.72 |
| WREF | 2 | 39 | 1.17 → 1.30 | 1.04 → 1.15 | 1.09 (0.98–1.18) | 1.90 → 1.72 |
| WREF | 1 | 39 | 0.59 → 0.66 | 0.53 → 0.58 | 1.11 (0.93–1.28) | 1.90 → 1.71 |
| ABBY | native | 32 | 10.06 → 10.31 | 10.06 → 10.04 | 0.95 (0.37–2.13) | 1.77 → 1.68 |
| ABBY | 8 | 32 | 4.87 → 5.02 | 4.48 → 4.66 | 1.05 (0.79–1.19) | 1.73 → 1.66 |
| ABBY | 4 | 32 | 2.50 → 2.59 | 2.21 → 2.34 | 1.04 (0.90–1.28) | 1.72 → 1.65 |
| ABBY | 3.2 | 32 | 1.99 → 2.06 | 1.81 → 1.89 | 1.04 (0.91–1.25) | 1.72 → 1.67 |
| ABBY | 2 | 32 | 1.26 → 1.31 | 1.12 → 1.16 | 1.02 (0.87–1.22) | 1.72 → 1.66 |
| ABBY | 1 | 32 | 0.64 → 0.66 | 0.56 → 0.58 | 1.04 (0.85–1.31) | 1.72 → 1.66 |

- **At native density single plots differ by up to a factor of about 2.8**
  between the flights (core ratios 0.37 to 2.83), while each site's median
  per-plot core ratio lies between 0.95 and 1.08.
- **A forecast of the native-density rule.** The protocol's band of 1/1.5
  to 1.5 applies to the median over a site's comparison plots, which are
  known only under RELEASE-2027. Over the adopted plots the site medians are
  0.96 (ABBY) to 1.09 (SOAP); over the plots the preflight confirmed they
  are 1.25 at SOAP (range 1.11 to 1.78, five plots), 1.07 at TEAK, 1.10 at
  WREF and 0.97 at ABBY. All lie inside the band, SOAP's nearest its upper
  bound.
- **At the thinned levels** the site medians of the per-plot core ratio show
  2% to 12% more first returns in the later clips, because the later
  flights record fewer returns per pulse and the levels fix all returns;
  single plots range from 0.79 to 1.45.
- **WREF's later clips are denser than its tiles suggested.** The preflight's
  tile headers gave a later-to-2021 ratio of 0.98 in first returns. The
  clips' median first-return density is 16% higher in the later flight over
  the whole clip and 15% higher in the cores, and the median per-plot core
  ratio is 1.08.
  Header counts are tile-wide and include noise, and the preflight had
  already found that they say little about a single plot.

### Canopy-model branch and the primary level

Both arms build a 0.25 m canopy model at 8 or more first returns per m² over
the clip and a 0.5 m one below; CHM-VWF also smooths its 0.5 m model, while
`multichm` changes resolution only.

- **Rung 8**: one clip of the four sites crosses 8 first returns per m²,
  SOAP_018 (7.87 in 2021, 8.05 later), which is not an adopted plot. Among
  the 82 eligible plots of the primary scope (every 2021 adopted plot at
  TEAK, WREF and ABBY meets the geometry and coverage conditions), none
  changes branch: share 0%, below the 10% of the rule, so **rung 8 is
  primary** (`primary_level.csv`, `primary_level.json`).
- **Native density**: 21 plots change branch, 18 of them adopted and 16 in
  the primary scope (2 at TEAK, 11 at WREF, 3 at ABBY), so the native-level
  sensitivity without them matters there. No thinned level other than rung
  8 holds a clip at 8 or more.

### Frame and canopy screens

From `screens.csv` and `screens_summary.csv`:

- **Terrain.** The median difference of the later and 2021 terrain models
  over each core lies between −0.11 and +0.18 m.
- **Horizontal offset.** Under amendment 1 an offset is undetermined when
  the best shift lies on the edge of the ±3 m search or its correlation is
  below 0.5. Three plots qualify: SOAP_013, adopted, whose best shift
  (+3.00, +2.50 m) lies on the edge with a correlation of 0.39 (0.29
  unshifted), and where 38% of the core lost more than 5 m of canopy height,
  a changed canopy rather than a shifted cloud; and SOAP_056 (correlation
  0.48) and ABBY_002 (0.41), neither adopted in 2021. Single determined
  offsets reach 0.75 m (TEAK_011) and 0.71 m (WREF_010).
- **A forecast of the frame rule.** The 1 m rule applies to the median over
  a site's comparison plots. Over the adopted plots with a determined offset
  the site medians are 0.25 m (SOAP and TEAK) and 0 m (WREF and ABBY); over
  the plots the preflight confirmed, 0.25 m at SOAP, 0 m at TEAK and WREF
  and 0.25 m at ABBY. Both are well under 1 m.
- **Canopy loss.** Eleven plots lose more than 5 m of canopy height on more
  than 10% of their core: eight at SOAP (four adopted: SOAP_013, 015, 049 and
  057), two at TEAK (TEAK_015 and 019, both adopted) and one at WREF
  (WREF_002, adopted, 25%); none at ABBY. SOAP_049, SOAP_057 and WREF_002
  are among the plots the preflight confirmed, and SOAP_015 has the herbicide
  record of June 2023. The comparison reports its results without these
  plots as a sensitivity. That sensitivity removes SOAP_049 and SOAP_057,
  two of SOAP's five expected comparison plots, leaving three, below the
  protocol's five-plot threshold, so its SOAP row would be description
  only.

## Deviations from the protocol

- The 2021 root digests before the acquisition were taken with `sha256sum`
  in the shell; those after the freeze, with the check script. Both match
  the recorded digests.
- Before the download, a separate check recomputed the tiles from the real
  references and found them equal to the pinned list (`centre_check.csv`,
  `needed_tiles_check.csv`). A guard polled the tile folders every 10 s and
  would have stopped the download above 15 GB; it never fired. It was
  started as a one-line command, whose text is kept beside its log in
  `logs/download_guard.sh`.

### Points flagged synthetic

Recounted in the native clips (`checks/synthetic_points.csv`): 11 of the 63
later SOAP and TEAK clips hold points flagged synthetic, TEAK_006 the most
with 2,057 of its 93,292 points, of which 1,900 are ground points at height
0 m and 1,765 first returns; 2 of the 71 later WREF and ABBY clips hold some
(at most 329, at WREF_011); and 9 of the 134 2021 clips of these sites. The
provider keeps them, as in 2021, so they enter the first-return densities
and the canopy models. They do not change the primary level: TEAK_006 holds
6.80 first returns per m² at rung 8 with them, below 8. Reading such a clip,
lidR warns about them.

## Where the files are

Under `work/repeat_flight_stage2/`: the later references and tiles in
`neon/<SITE>/`, the four roots in `neon/`, the checks in `checks/`, the
logs in `logs/`, and in `plan/` the plan's scripts and outputs, the
pre-download check (`precheck_acquisition.R`) and the freeze runner
(`run_freeze.sh`). The check script is
[check_repeat_flight_freeze.R](../scripts/check_repeat_flight_freeze.R):

```sh
J=$PWD/work/repeat_flight_stage2
CLAUDE_JOB_DIR=$J Rscript scripts/check_repeat_flight_freeze.R STAGES=tiles
CLAUDE_JOB_DIR=$J Rscript scripts/check_repeat_flight_freeze.R \
  STAGES=digests,roots,density,screens,primary LABEL=after
```
