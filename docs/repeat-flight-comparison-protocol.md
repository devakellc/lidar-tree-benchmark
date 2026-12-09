# Repeat NEON flights: freeze and comparison protocol

Declared on 8 December 2026, before any tile of a later flight was
downloaded for this stage and before any detector was run on a later flight.
The [repeat-flight preflight](../results/repeat-flight-preflight-results.md)
read go at SOAP, TEAK, WREF and ABBY and hold at SJER. At SOAP the go is
qualified: it holds under the preflight's declared reference rule and would
be a hold under its stricter count. On 8 December 2026, before any tile of a
later flight was downloaded, the repository owner decided that the declared
rule governs the freeze and that SOAP is a sensitivity in the comparison,
and settled the protocol's other open points
([decisions of the repository owner](#decisions-of-the-repository-owner)).
This protocol has two parts.

- **Part A, the freeze**, acquires the later flight's tiles, builds the later
  epoch's field reference and freezes the later flight's plot clips to new
  roots. It is what the preflight's go allows. The repository owner
  reviewed this protocol and authorised Part A on 8 December 2026, with the
  decisions written in.
- **Part B, the comparison**, is declared now. It runs only after NEON has
  published RELEASE-2027 with the corrected sampled-area values of the
  woody-vegetation table `vst_perplotperyear`, and only after the check of
  [B2](#b2-the-first-check-under-the-corrected-values).

The stage's status is kept in the
[results page](../results/repeat-flight-comparison-results.md).

## Terms

- **2021 flight** and **later flight**: the NEON discrete-return LiDAR flight
  (product DP1.30003.001) that the benchmark scores, and the earliest flight
  after 2021 in RELEASE-2026, as the preflight chose it.
- **Adopted population**: the benchmark's headline reference, live mapped
  stems of at least 10 cm diameter at breast height (DBH) in plots holding at
  least six of them, declared in the sealed root `neon/frozen_2021`.
- **Nominal core**: the square of ±20 m (tower plots) or ±10 m (distributed
  plots) around a plot's centre, inside which stems and detections are
  scored. A **clip** is the nominal core plus a 25 m buffer.
- **Root**: a directory of frozen clips written by `scripts/freeze_clips.R`
  and sealed by its `clip_manifest.csv`, which records the SHA-256 of every
  file. A sealed root refuses to be written again, and the arms read clips
  only from sealed roots.
- **Level**: a density at which a clip is frozen. It is native (not thinned)
  or a rung, an all-return density in points/m² to which the clip is thinned
  (8, 4, 3.2, 2 or 1). First-return density, in pulses/m², is reported
  beside it; the two differ by the number of returns recorded per pulse.
- **Comparison stems** and **comparison plots**: the stems and plots on which
  Part B pairs the two flights, defined in
  [B3](#b3-the-reference-stems-live-in-both-epochs).

## What was known when this was written

- Everything in the preflight's results: the later flights' tile densities,
  the per-plot core densities on one full tile per site, the census readings
  and the plots each reading confirms.
- Fresh RELEASE-2026 file lists of the four later flights, requested on
  8 December 2026 through the repository's `neon_released_files()` and
  archived without download URLs. They are identical in every file's name,
  size and CRC32C checksum to the preflight's archive of 7 December.
- The population that the later references would declare, predicted from the
  census snapshot from which the 2021 references were built
  ([A5](#a5-the-population-the-new-roots-declare)).
- The time and memory of one native clip, measured on the later TEAK tile
  that the preflight had downloaded. The tile was read and nothing was
  written.
- The repository owner's decisions D1 to D10 of 8 December 2026.
- No detector has been run on any later flight and no stem has been matched
  against one.

## Scope and separation

- **Job directory.** All work of this stage happens in
  `work/repeat_flight_stage2`, written `$J` below and named by
  `CLAUDE_JOB_DIR`. It holds the later references under `$J/neon/<SITE>/`,
  their tiles under `$J/neon/<SITE>/lidar/`, the four new roots under
  `$J/neon/`, the acquisition plan under `$J/plan/`, the checks under
  `$J/checks/` and, in Part B, the comparison under `$J/compare/`.
- **Read and never written**: the roots `work/neon/frozen_2021` and
  `work/neon/frozen_2021_ql2`, the 2021 references and tiles under
  `work/neon/<SITE>/`, every `work/paper_runs*` directory and the preflight's
  outputs under `work/repeat_flight_preflight`.
- One job directory serves both reference years. Each site's reference
  records its own acquisition year, and `freeze_clips.R` checks it per site.
- A change to a rule after its first use is a dated amendment at the end of
  this file, with its reason. Results obtained before the change stay
  reported.

## Part A: the freeze

### A1. Flights

From the preflight. Sensor and payload are read from NEON's L3 processing
reports; the dates are the reports' mission dates, because every tile stores
GPS week time, from which no date can be read.

| Site | 2021 flight | Later flight | Instrument, both flights | Payload, 2021 → later | Later tiles: LAS version, point format | Frame |
| --- | --- | --- | --- | --- | --- | --- |
| SOAP | 12 and 13 July 2021 | July 2023 (6 and 7 July) | Optech Galaxy Prime, unit 5060445 | P1C2 → P1C1 | 1.4, 7 | EPSG:32611 |
| TEAK | 13 and 14 July 2021 | July 2023 (8 and 9 July) | Optech Galaxy Prime, unit 5060445 | P1C2 → P1C1 | 1.4, 7 | EPSG:32611 |
| WREF | 18, 19, 23 and 24 July 2021 | July 2022 (11, 12 and 14 July) | Optech Galaxy Prime, unit 5060445, by the preflight's amendment 1 | P1C2 → P1 (missions of P1C1) | 1.4, 7 | EPSG:32610 |
| ABBY | 19 and 24 July 2021 | July 2022 (11 and 12 July) | Optech Galaxy Prime, unit 5060445 | P1C2 → P1C1 | 1.3, 3 | EPSG:32610 |

At WREF the later flight's only report names "Optech Galaxy" without a serial
number; the unit is inferred from the trajectory mission that the WREF and
ABBY July 2022 flights share. SJER is held and is not part of this stage.

### A2. The later references

- **Census snapshot.** Before each build, the 2021 reference's cached
  woody-vegetation download, `work/neon/<SITE>/vst/<site>_vst_allyears.rds`,
  is copied to `$J/neon/<SITE>/vst/`, as the native sparse and 2019
  Washington epochs did. Every row of the four files carries the tag
  RELEASE-2026. Both epochs' references then rest on the same census rows.
  The builder records the file's MD5 in `reference_manifest.json`; it must
  be `0372fbbeb92d1a2851bfaec52b842c7c` (SOAP),
  `281823cbdcc7af176457d5a215e7d1bf` (TEAK),
  `4526b7e68a2dd0fca50b26594c635e19` (WREF) and
  `c08900a25eac8bdaea055984d41b334b` (ABBY).
- **Build.** `scripts/neon_ground_truth.R SITE=<site> YEAR=<year>` with the
  default four-year gap, YEAR=2023 at SOAP and TEAK and YEAR=2022 at WREF and
  ABBY. For each stem the builder takes the measurement nearest the year, and
  for each plot the plot record nearest it. It fetches the coordinates of the
  named grid points again from NEON's public locations endpoint.
- **Check.** Every plot of the 2021 root at the site must have the same
  centre in the later `plot_centroids.csv` as in the 2021 root's
  `population.csv`. Predicted from the snapshot, no centre moves. A centre
  that moves stops Part A for review, because the later clip would not cover
  the same core.

### A3. Tiles: list, sizes and checksums

- **Which tiles.** Those that `scripts/prepare_sparse_epoch.R` selects: every
  1 km tile that a clip needs, for the plots with a live mapped stem in the
  later reference and the plots of the 2021 root's `population.csv` (the
  script covers both geometries; its default population file is the 2021
  root's, one level above the job directory). They are pinned in
  [repeat-flight-tiles.json](repeat-flight-tiles.json) with name, size and
  CRC32C: 63 tiles, 11.29 GB. Every one is in the later flight's file list,
  so the default `MISSING_TILES=stop` applies and no plot is left out. No
  tile key is listed twice; every tile is the colorized classified cloud.
- **Acquisition.** `prepare_sparse_epoch.R` with RELEASE-2026 archives each
  file list without its signed URLs as `$J/neon/<SITE>/lidar_files.json`,
  downloads the tiles and checks each against its listed size and CRC32C; a
  mismatch stops the run. The NEON access token is read from the R session's
  environment by `neon_token()`; it is never printed or written.
- **Checks.** The SHA-256 of each archived list must equal the pin's
  `listing_sha256`, and the verified tiles in `downloaded_tiles.csv` must be
  exactly the pinned ones. The header checks of `neon_spatial_lib.R` apply:
  `neon_validate_files()` reads every tile header and stops unless it
  declares the site's frame (EPSG:32611 at SOAP and TEAK, EPSG:32610 at WREF
  and ABBY), and `neon_acquisition_manifest()` pins product, year and frame
  for the folder. The freeze repeats them through `neon_read_catalog()`
  against the reference. The SHA-256 of every tile, with its LAS version,
  point format, point count and first-return count from the header, is
  written to `$J/checks/tile_sha256.csv`.
- **Not reused.** The four later tiles that the preflight downloaded (0.70
  GB) are downloaded again, so that the acquisition is one auditable run.
  Copying them in first would also need two passes: `prepare_sparse_epoch.R`
  refuses tiles found in a folder before its acquisition manifest exists.

### A4. Acquisition plan

Measured on 8 December 2026 from the file lists, without downloading a
cloud. Tile counts and sizes are those of the pinned list.

| Site | Later flight | Tiles | GB | Median tile, MB | Tiles (GB) for the 2021 adopted plots only | Tiles (GB) for the preflight's confirmed plots only | GB of tile read per level of the freeze |
| --- | --- | ---: | ---: | ---: | --- | --- | ---: |
| SOAP | 2023-07 | 7 | 0.95 | 135 | 7 (0.95) | 4 (0.58) | 3.8 |
| TEAK | 2023-07 | 18 | 3.86 | 216 | 12 (2.64) | 2 (0.45) | 8.3 |
| WREF | 2022-07 | 18 | 3.48 | 194 | 17 (3.29) | 11 (2.15) | 8.5 |
| ABBY | 2022-07 | 20 | 3.00 | 146 | 15 (2.21) | 12 (1.79) | 5.9 |
| **All** | | **63** | **11.29** | | 51 (9.09) | 29 (4.97) | 26.6 |

- **Download.** 11.29 GB. The 2019 Washington acquisition fetched and
  verified 29 tiles (6.0 GB) in 6.8 minutes, 14.7 MB/s; at that rate this one
  takes about 13 minutes, and up to 30 at half the bandwidth. The R process
  should stay below 0.4 GB: the CRC32C is computed by streaming, and the
  plan's own listing and census run peaked at 190 MiB.
- **Freeze time.** A clip is cut by decompressing every tile it touches, once
  per level, so the time follows the gigabytes of tile read: 26.6 GB per
  level over the 134 plots, 133 GB for the canonical roots (native and four
  rungs) and 53 GB for the QL2 roots (native and 3.2), 186 GB in all. One
  native clip of TEAK_046 from its 225 MB later tile took 9.3 s in one
  process (41 s per GB); the 2019 Washington and 2018 TEAK freezes ran at 52
  to 55 worker-seconds per GB with four workers (74 for the small 2018 SOAP
  run, whose time includes start-up), and the 2021 freeze at 87 to 107 with
  sixteen. That gives 2.1 to 2.8 worker-hours: about 2.1 to 2.8
  hours with one worker, 1.1 to 1.4 hours with two and 0.5 to 0.7 hours with
  four, if the cores are free.
- **Freeze memory.** The native TEAK_046 clip (170,503 points) peaked at
  401 MiB of resident memory in one process. With `CORES=2` the parent and
  two workers come to about 1.3 GB; with `CORES=4` about 2.2 GB. The freeze
  runs with `CORES=1` (decision D7): about 2.1 to 2.8 hours, in one process
  of about 0.5 GB.
- **Disk.** 11.29 GB of tiles, kept after the freeze as the 2021 tiles are,
  and about 0.9 GB of roots (the 2021 roots of these sites hold 582 MiB in
  the canonical root and 350 MiB in the QL2 root; the later flights hold 3%
  to 9% fewer returns). About 12.2 GB in all; 211 GB were free.

### A5. The population the new roots declare

**Decision: each new root declares the whole population of its later
reference** under the three declared populations (`adopted`, `all_mapped`
and `relaxed`), as every root of the repository does, and not only the plots
the preflight confirmed. The reasons:

1. Which plots can be compared is decided in Part B from RELEASE-2027
   records, which the preflight could not read. With provisional records
   WREF confirms 31 plots instead of 18; a root of the 40 confirmed plots
   could need a second freeze.
2. The freeze is score-blind, and Part B's plot rules are declared here, so
   freezing more plots leaves no choice that could follow a score.
3. `freeze_clips.R` has no plot filter; a root of confirmed plots only would
   need new code.
4. The cost is 63 tiles (11.3 GB) instead of 29 (5.0 GB), and about three
   times the freeze time of a confirmed-only root, under three hours in all.

Predicted from the census snapshot, the later references declare the same
134 plots as the 2021 root at these sites, every 2021 adopted plot among
them, with the same centres:

| Site | Root | Plots, 2021 root | Plots, predicted | Adopted, 2021 | Adopted, predicted | Confirmed by the preflight, declared rule (stricter count) |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| SOAP | `frozen_2023` | 27 | 27 | 18 | 18 | 5 (1) |
| TEAK | `frozen_2023` | 36 | 36 | 19 | 19 | 5 (5) |
| WREF | `frozen_2022` | 39 | 39 | 38 | 38 | 18 (8) |
| ABBY | `frozen_2022` | 32 | 32 | 25 | 28 | 12 (11) |

At ABBY the reference for 2022 takes the 2024 census as the nearest record
for the stems of five plots whose 2021 reference took the 2019 census. Three
stands that held no stem of 10 cm in the 2021 root (ABBY_002, 004 and 013)
and ABBY_009, which held one, then pass the gate and become adopted, and
ABBY_001 drops to five gated stems. Membership in the later
adopted population therefore reflects census years, not the flight, which is
why Part B defines its plots from the 2021 adopted population and the census
records ([B3](#b3-the-reference-stems-live-in-both-epochs)), not as plots
adopted in both roots.

### A6. Clip geometry

As `freeze_clips.R` cuts it: a square of the nominal core plus 25 m around
the plot centre of the later `plot_centroids.csv`, half side 45 m (tower) or
35 m (distributed). With the centres unchanged (A2), every later clip covers
the same ground as the 2021 clip of its plot.

### A7. Levels and seeds

- **Levels.** Native and the canonical rungs 8, 4, 2 and 1 points/m² in one
  root per reference year, and the QL2 rung of 3.2 points/m² (about 2
  pulses/m² in 2021) in a second root per year, as the 2021 benchmark froze
  them in `frozen_2021` and `frozen_2021_ql2`. The QL2 level is frozen
  because the benchmark scores both arms there; a root of its own keeps the
  later roots laid out as the 2021 roots are, which the arms and
  `core_density.R` expect, at the cost of one more native pass (about 0.4
  worker-hours). The QL2 root's native cells repeat the canonical root's and
  must be byte-identical to them, as the QL2 rung declaration required in
  2021.
- **The levels both flights support.** Every rung lies below both flights'
  median all-return density at every go site: the tile medians are 16.3 to
  21.1 points/m² in both epochs, and no native clip of these sites held fewer
  than 9.3 in 2021. All five rungs are therefore supported at every site.
  Plot by plot, each epoch's freeze applies its own no-upsampling guard: a
  rung at or above the clip's native all-return density is recorded as
  upsampled and not written. A plot enters a level of the comparison only
  where both epochs hold a usable cell ([B5](#b5-levels)). No cell of these
  four sites was upsampled in 2021; the later flights hold 3% to 9% fewer
  returns at the tile medians, and single plot cores gained or lost up to a
  factor of about two on the preflight's full tiles, so a few plots may lose
  rung 8 in the later epoch. The checks list them.
- **Thinning.** Single returns are thinned (`THIN=returns`: lidR
  `homogenize` in 5 m cells), as in 2021. Whole-pulse thinning is not
  possible: the later SOAP, TEAK and WREF tiles store GPS times that do not
  separate pulses.
- **Seeds.** The canonical seeds (`SEED_SALT=0`): each cell's seed is the
  FNV-1a hash of site, plot and rung (`seed_for()` of `model_bench_lib.R`),
  the same number as the 2021 cell of that plot and rung. The same seed on a
  different cloud does not select corresponding points: `homogenize` samples
  by position in each 5 m cell's list of points, and the two clouds hold
  different points in a different order. The two epochs' thinning draws are
  therefore independent whether or not the seeds agree. Salt 0 keeps the new
  roots canonical for every arm and follows the native sparse and 2019
  Washington epochs. No further seed replicates are frozen: the decimation
  noise is stated from the frozen-clip study's measurement instead
  ([B10](#b10-secondary-and-sensitivity-analyses)).

### A8. Roots and sealing

| Root | Sites | Levels | Plots, predicted | Cells, predicted |
| --- | --- | --- | ---: | ---: |
| `$J/neon/frozen_2023` | SOAP, TEAK | native, 8, 4, 2, 1 | 63 | 315 |
| `$J/neon/frozen_2022` | WREF, ABBY | native, 8, 4, 2, 1 | 71 | 355 |
| `$J/neon/frozen_2023_ql2` | SOAP, TEAK | native, 3.2 | 63 | 126 |
| `$J/neon/frozen_2022_ql2` | WREF, ABBY | native, 3.2 | 71 | 142 |

- Two roots per year, because `freeze_clips.R` takes one reference year per
  run. The roots are named by the reference year, the name
  `compare_sparse_epoch.R` and `audit_sparse_epoch.R` read
  (`<job>/neon/frozen_<year>`).
- Each root is sealed by its `clip_manifest.csv`; `frozen_record.json` holds
  the freeze contract (sites, populations, year, rungs, buffer, seed salt,
  lidR threads, point order, package versions, input and code checksums),
  the SHA-256 of the three tables and each population's plots. After the
  freeze, copies of the four records are committed under `docs/` as
  `repeat-flight-frozen-record-<root>.json`, as the 2021 root's record is.
- The freeze runs under lidR 4.3.2, rlas 1.9.2 and terra 1.8.29 with R
  4.3.3, the versions of every earlier root; another version is reported in
  the checks.
- SOAP is frozen with the other three go sites, by the repository owner's
  decision ([D1](#decisions-of-the-repository-owner)).

### A9. Commands

```sh
W=$PWD/work   # from the repository root
J=$W/repeat_flight_stage2
export CLAUDE_JOB_DIR=$J
for s in SOAP TEAK WREF ABBY; do
  l=$(echo $s | tr A-Z a-z)
  mkdir -p $J/neon/$s/vst
  cp $W/neon/$s/vst/${l}_vst_allyears.rds $J/neon/$s/vst/
done
for s in SOAP TEAK; do Rscript scripts/neon_ground_truth.R SITE=$s YEAR=2023; done
for s in WREF ABBY; do Rscript scripts/neon_ground_truth.R SITE=$s YEAR=2022; done
Rscript scripts/prepare_sparse_epoch.R \
  MONTHS=SOAP:2023-07,TEAK:2023-07,WREF:2022-07,ABBY:2022-07
for y in 2023:SOAP,TEAK 2022:WREF,ABBY; do
  Y=${y%%:*}; S=${y#*:}
  /usr/bin/time -v Rscript scripts/freeze_clips.R SITES=$S YEAR=$Y CORES=1 \
    OUT=$J/neon/frozen_$Y
  /usr/bin/time -v Rscript scripts/freeze_clips.R SITES=$S YEAR=$Y CORES=1 \
    RUNGS=3.2 OUT=$J/neon/frozen_${Y}_ql2
done
```

The output of each command, with the `/usr/bin/time` report, is kept under
`$J/logs/`. The 2021 root digests of A10 are taken before the first command
and after the last. Before each freeze command at least 8 GB must be free
(`free -m`); otherwise the run waits and checks again every few minutes. Each
command runs one R process. The download stops if it would exceed 15 GB.

### A10. Score-blind checks after the freeze

Written under `$J/checks/`. They read clips through `frozen_read()`, which
checks every file against its manifest. They run no detector, match no stem
and read no census rows other than the RELEASE-2026 snapshot of A2.

1. **The 2021 roots are unchanged.** The SHA-256 of `clip_manifest.csv`,
   `population.csv`, `population_stems.csv` and `frozen_record.json` of
   `frozen_2021` and of `frozen_2021_ql2`, before the acquisition and after
   the last freeze. They must equal the digests recorded on 8 December 2026:
   clip manifests `4567a247a6dd6d9630d6cea5427da3e262b1dcaac4a07a1173b3764e8a63c8d4`
   and `cde679e1266067bfcf7acfd2b908a9c18c4fde44b6277a932a724215698c4b8a`;
   population tables
   `f1abbee19d2c11f0de607bfb906a0c51802aa17c8adac8f9b9750e2b820dad04` and
   stem tables `e7de5071cbb91ffd217577eca8868cc6243d8890f975416ab0e27b53ea9a2bfb`
   in both; records
   `691755ccce0882c4749fec298e4414789554a9d303717c473f1149608fa54a1c` and
   `51017bc23e04a420fa92f8cd9c020c168fa26d226e6e79c7081ef143f5f84a72`. A
   difference stops the stage.
2. **The new roots.** Each freeze contract (year, rungs, seed salt 0,
   thinning by returns, one lidR thread, versions); the QL2 roots' native
   cells byte-identical to the canonical roots'; plot sets, membership in
   each population, plot types, centres and core sizes against the 2021
   root, plot by plot.
3. **Density per plot and level beside 2021.** All-return and first-return
   density over the whole clip (from both manifests) and inside the nominal
   core (counted from the normalized clip as `core_density.R` counts it),
   returns per pulse, and the ratio of later to 2021; site medians and
   ranges; the cells upsampled in each epoch and the levels both epochs hold
   per plot; at native density and at rung 8, the canopy-model branch each
   epoch takes (0.25 m at 8 or more first returns per m² over the clip,
   otherwise 0.5 m, smoothed by CHM-VWF only; corrected by amendment 1).
4. **Coverage.** The share of each core's 2 m cells holding a first return,
   native clips, both epochs (`se_core_cover()` of `sparse_epoch_lib.R`).
5. **Frame and canopy screens** (decision D6). Per core:
   the median of the later minus the 2021 terrain model (the native cells'
   `ground_dtm.tif`); the horizontal shift of the later canopy surface
   against the 2021 one that maximises the correlation of the two 1 m
   highest-return rasters, searched over ±3 m in 0.25 m steps; and the share
   of the core's 1 m cells whose highest return falls by more than 5 m. No
   tree is located.
6. **Dates and sensor.** Restated from the preflight's L3 statements, with
   the check that the fresh file lists carry the same processing reports
   (name, size, CRC32C) as the lists the preflight read.
7. **Run record.** `$J/checks/run_record.json`: the commit, the MD5 of every
   script run, the input digests, the package versions, and the wall time
   and peak resident memory of each step.
8. **The primary level** (decision D2): the comparison-eligible plots of the
   primary scope, their rung-8 first-return densities in both epochs, the
   plots on different sides of 8 per m², their share and the level the rule
   selects.

The stage stops, and nothing is worked around, on: a tile whose size or
checksum differs from the pinned list; a header that fails the frame checks;
a plot centre that differs from the 2021 root's (A2); a changed digest of
either 2021 root (1); a download that would exceed 15 GB; or a QL2 native
cell that differs from the canonical one (2). Everything else is reported and
feeds the rules of Part B ([B11](#b11-what-makes-a-sites-comparison-invalid)).

Checks 2 to 5 and 8 need a script, `scripts/check_repeat_flight_freeze.R`,
with its functions in `scripts/repeat_flight_freeze_lib.R` and unit tests on
synthetic data. It is written after this protocol is committed and before
the checks run, and it writes only under `$J/checks/`.

### A11. Where Part A follows the earlier epoch freezes and where it differs

The [native sparse epoch study](../results/native-sparse-epoch-results.md)
and the 2019 Washington flight of the
[gated multichm confirmation tests](../results/multichm-gated-confirmation-results.md)
froze other epochs with the same scripts. Part A follows them in the
scripts and their arguments, the copied census snapshot, a job directory
outside `neon/`, roots named `frozen_<year>`, seed salt 0 and point thinning.
It differs in six points:

1. It also freezes the QL2 rung, in a root of its own per year, because the
   2021 benchmark scores that level.
2. It keeps `MISSING_TILES=stop`; the 2019 Washington flight needed `drop`
   because its list lacked the tiles of eight ABBY plots.
3. One job directory holds both reference years.
4. Comparison plots are not the plots adopted in both roots, the rule of
   `se_common_plots()`; they are defined in Part B from the 2021 adopted
   population and the census records (A5 gives the reason).
5. The checks add the frame and canopy screens and record peak memory.
6. The freeze runs with one worker instead of four (decision D7).

## Part B: the comparison

Declared now, run later. Nothing in Part B may change after any detector
has run on a later root, except by a dated amendment.

### B1. When it runs

Part B runs when all of these hold, in this order:

1. Part A is complete and the owner has reviewed its checks.
2. NEON has published RELEASE-2027 of woody-vegetation structure
   (DP1.10098.001) and of site management and event reporting
   (DP1.10111.001), and its `vst_perplotperyear` rows carry the corrected
   values announced on 12 November 2026, as its change log or a changed field
   shows. If RELEASE-2027 does not carry them, Part B waits for the release
   that does, and the status page says so.
3. The check of B2 has been run and reported.
4. The code of B13 is written, tested and reviewed.

Until then no detector runs on a later root, and the 2021 side is not
re-scored on the comparison stems either.

### B2. The first check under the corrected values

In a job directory of its own, `$J/release2027`, before any detector runs:

1. Woody-vegetation structure and site-management events of the four sites
   are downloaded from RELEASE-2027, released rows only.
2. The 2021 reference is rebuilt from them (`neon_ground_truth.R YEAR=2021`),
   and the three populations are derived from it as `freeze_clips.R` derives
   them, without freezing. They are compared with the sealed 2021 root plot
   by plot and stem by stem: each plot's membership in each population and
   its centre; the adopted stems of each core; each adopted stem's position,
   height, DBH, crown class and live status.
3. The census support is recomputed from the RELEASE-2027
   `vst_perplotperyear`: the event from which each adopted stem is scored
   (`neon_historical_support()`) and the plot events that the four
   censused-subplot declarations (`docs/census-support-declaration-*.json`)
   admit. Each event is compared field by field (`subplotsSampled`,
   `totalSampledAreaTrees` and the growth-form sampled-area, nested-subplot
   and presence fields) and by whether `neon_event_subplots()` admits it.
4. The adopted stems whose records the duplicate correction to
   `vst_apparentindividual` (change log of 17 November 2026) removed or
   changed are counted.

The outcomes are reported in full, whatever they are:

- **Nothing changes.** Part B proceeds.
- **The adopted population or its stems change.** The candidate stems of B3
  are the sealed root's adopted stems that stay adopted, in the same plot and
  core, under RELEASE-2027; stems that would newly enter are not added. Both
  sides score the RELEASE-2027 rows of these stems, so a corrected position
  or height applies to both epochs alike. A plot whose centre changes leaves
  the comparison, because its sealed clips no longer match its core. The
  stems and plots lost are reported per site; if a site loses more than a
  tenth of its candidate stems, Part B stops for the owner's decision
  (decision D10).
- **The census support changes.** Only the censused-precision rows of B10
  are affected; they use the RELEASE-2027 support. The primary quantity,
  scored on the nominal cores, is not.
- In every case the benchmark's 2021 tables are neither re-scored nor
  corrected here. A change is reported to the owner as a finding about the
  benchmark.

### B3. The reference: stems live in both epochs

- **Census.** The RELEASE-2027 rows of `vst_apparentindividual`, released
  rows only; provisional rows are a sensitivity (decision D8). A tree's
  status on a day follows the preflight: live when any of its bole records
  that day is live (`rf_tree_days()` of `repeat_flight_lib.R`), and
  otherwise dead, removed, lost, no longer qualifying or other.
- **Candidate stems.** The adopted stems of the sealed 2021 root
  (`population_stems.csv`, population `adopted`) that pass B2.
- **Comparison stem**, the declared rule. A candidate stem with a live record
  dated on or after the first day of the later flight's month (1 July 2023 at
  SOAP and TEAK, 1 July 2022 at WREF and ABBY), and with no record that is
  not live dated between the first day of the 2021 flight's month and its
  last live record. Such a tree was alive at both flights. This is the
  preflight's declared reference rule applied stem by stem, with the later
  flight's month in place of its year; no confirming census of the preflight
  falls between the two.
- **Stricter stem**, a sensitivity (B10). A comparison stem whose 2021
  reference record was measured before the later flight's year, so that its
  survival rests on a census after the one it is scored from. This is the
  preflight's stricter count applied stem by stem.
- **Excluded and counted per site**: stems first recorded not live before
  the later flight's month; stems with no live record from that month on
  (unresolved); stems recorded live after a record that is not live.
- **Comparison plot.** A plot of the 2021 adopted population for which all
  of these hold:
  1. both epochs' canonical roots hold a usable native cell with the same
     centre and core;
  2. at least 95% of its core's 2 m cells hold a first return in both native
     clips (the threshold of the 2019 Washington comparison);
  3. no disturbance or management record falls in its window (below);
  4. at least six comparison stems lie in its core (decision D4); under the
     stricter rule, at least six stricter stems.
- **Window.** From the first day of the 2021 flight's month to the later of
  the last day of the later flight's month and the end of the plot's
  confirming census, the earliest census from the later flight's month on
  that records at least six of its candidate stems as live, as in the
  preflight. In it count census remarks that match the repository's
  management pattern (`ext_is_disturbance()`) and individuals of any size
  recorded as removed or lost to fire. Site-management events count when
  they name a sampling location that carries the plot's ID (base plot, tick
  plot, mammal or bird grid, as the preflight implemented it) and are dated
  between the first day of the 2021 flight's month and the last day of the
  later flight's month (decision D9). The site-management events that the
  preflight's longer window, up to the end of the confirming census, would
  also have caught are listed as description, with their dates.
- **Reference rows.** Both sides score the same rows: the comparison stems'
  rows of the 2021 reference rebuilt in B2, with identical positions,
  heights and crown classes (decision D3). They are written
  to two job directories that hold nothing else, `$J/compare/later` and
  `$J/compare/y2021`, each with its own root's plot centres (identical by
  A10), as `compare_sparse_epoch.R` writes its shared-stem directories.
- **Expected size.** From the RELEASE-2026 records the preflight read: 40
  comparison plots under the declared rule (SOAP 5, TEAK 5, WREF 18, ABBY
  12), about 1,110 stems that their confirming censuses record live, and 25
  plots under the stricter rule (SOAP 1, TEAK 5, WREF 8, ABBY 11).
  RELEASE-2027 will change these numbers.

### B4. Arms and settings

- **CHM-VWF**: `scripts/run_sweep.R TOL=4`, reading for each cell the row
  with variable-window slope 0.10 and the density-derived canopy-model
  resolution: 0.25 m where the clip's first-return density over the whole
  clip is at least 8 per m², otherwise 0.5 m smoothed with a 3 m circular
  moving mean; window 0.1h + 3 m clamped to 3 to 5 m; minimum height 2 m.
- **`multichm`**: `scripts/detect_multichm_sweep.R TOL=4 A=0.10`, with the
  density-derived resolution, the CHM-VWF window and the lidRplugins 0.4.0
  layer settings (0.5 m layers, 2-D window 3 m, 3-D window 5 m).
- These are the settings of the paper runs
  ([configuration provenance](configuration-provenance.md)). Nothing is
  tuned on a later clip and no setting differs between the sides.
- Both arms run on both sides in one session, with the same packages and
  one worker. The later side reads `frozen_2022`, `frozen_2023` and their
  QL2 roots; the 2021 side reads `frozen_2021` and `frozen_2021_ql2`. Each
  side runs with the population of its root that holds every comparison
  plot: `adopted`, or `relaxed` (the same 10 cm stem gate) where a comparison
  plot is not adopted in the later root. Before pooling, a guard stops unless
  both sides scored the same plots with the same reference stems per plot at
  every level.
- lasR's detection varies slightly between runs on identical bytes; the
  frozen-clip study found one top in 116 on one clip. The cells of the
  primary level are therefore run twice on both sides, and the pooled
  differences of the two runs are reported. Run 1 gives the primary quantity
  (amendment 1).

### B5. Levels

- **Primary: rung 8 or rung 4, chosen by a score-blind rule** (decision
  D2). Thinned to a common all-return density, the two epochs' clips lose
  the per-plot density differences of the native clouds (a factor of 0.58 to
  2.21 on the preflight's full tiles), as the preflight's results ask. Both
  arms change their canopy model at 8 first returns per m² over the clip:
  0.25 m at or above, 0.5 m below, where CHM-VWF also smooths and
  `multichm` does not (corrected by amendment 1). A plot whose clip falls on
  different sides of 8 in the two epochs is not a like-for-like repeat at
  that level. In 2021 every rung-8 clip of these sites held 3.9 to 7.9 first
  returns per m² and took the 0.5 m branch; with the later flights' fewer
  returns per pulse (below), some of the densest later clips may cross 8.
- **The rule**, applied after the freeze's density check (A10 item 8) and
  before any detector runs: the primary level is rung 8 if fewer than 10% of
  the comparison-eligible plots of the primary scope fall on different sides
  of 8 first returns per m² in the two epochs at rung 8, and rung 4
  otherwise, where no clip can reach 8. Comparison-eligible here means plots
  of the 2021 adopted population at TEAK, WREF and ABBY that meet the
  geometry and coverage conditions of B3 (items 1 and 2) and hold a usable
  rung-8 cell in both epochs; stems are not yet known. The level selected,
  with the counts behind it, is recorded before any detector runs.
- **Secondary**, whichever level the rule selects: native and the other
  thinned levels (8 or 4, 3.2, 2 and 1).
- At each level a plot enters only where both epochs hold a usable cell, and
  each level is resampled over its own plots.
- At equal all-return density the later flights hold more pulses: they
  record fewer returns per pulse (tile medians 1.30 against 1.43 at SOAP and
  1.77 against 1.93 at WREF), so a later clip at rung 8 holds about 7% to 10%
  more first returns. The checks report it. The levels match all returns, as
  the benchmark's ladder does.

### B6. Scoring and pooling

- **Matching**: the benchmark's global greedy one-to-one matcher
  (`greedy_match`) within 4 m, with the apex height inside [0.5h, h + 8 m] of
  the stem's height h; stems and detections inside the nominal core.
- **Pooling** by summed counts over the same plots and stems in both epochs:
  recall ΣTP / Σn_ref, precision Σ(true positives in the core) /
  Σ(detections in the core), and F1 from the pooled recall and precision,
  never averaged over plots. Recall by crown class from
  round(recall × stems) per class, as the sweeps pool it.
- Precision is the benchmark's nominal-core precision against mapped stems.
  A detection on an unmapped tree, or on a candidate stem left out of the
  comparison, counts as false in both epochs.

### B7. The primary quantity and its intervals

- **Quantity.** For each arm, at the primary level of B5, over the
  comparison plots of the primary scope (B8): Δ = later − 2021 for recall,
  precision and F1, each epoch's metric pooled over the same plots and
  stems. F1 is the headline; recall and precision show where a change in F1
  comes from. The two arms are reported separately, without a correction for
  multiplicity.
- **Intervals.** The master tables' paired plot bootstrap: plots resampled
  with replacement within each site, sites fixed as strata, 1,000 draws with
  seed 20261002 (`mt_plot_weights()` of `master_tables_lib.R`). In each draw
  both epochs' metrics are pooled from the same resampled plots and
  differenced; the interval is the 2.5th to 97.5th percentile. One set of
  draws serves both arms, every level and every metric.
- **Reading** of the primary quantity (decision D5): it **differs** when
  the interval excludes zero; it is **within the margin** when the whole
  interval lies inside ±0.05; otherwise it is **not resolved**. A difference
  can differ and lie within the margin at once. The report always gives the
  interval's bounds. "Within the margin" is the only wording allowed for an
  interval inside ±0.05, never "equivalent", "identical" or "no
  difference", and the margin applies to the primary quantity only; every
  other quantity is reported with its interval alone.
- Per-plot differences are reported, not tested.

### B8. Scopes, and SOAP under each reading

- **Primary scope**: TEAK, WREF and ABBY pooled, the sites that read go under
  both of the preflight's readings (decision D1). The primary result does not
  depend on which reading governs SOAP.
- **SOAP as a sensitivity**: the primary quantity with SOAP added, the four
  go sites pooled, reported beside the primary result. Its row states SOAP's
  confirmed plots under each reading: five under the declared rule (SOAP_031,
  048, 049, 050 and 057) and one under the stricter count (SOAP_031), as the
  preflight read them from RELEASE-2026, and the numbers B3 finds under
  RELEASE-2027. Under the stricter stem rule (B10) SOAP holds fewer than five
  comparison plots and is therefore reported descriptively (B11); the
  four-site row is then given under the declared rule only.
- Also reported: each site alone, and California (SOAP and TEAK, two years
  between the flights) against Washington (WREF and ABBY, one year), each
  region with and without SOAP where SOAP belongs to it.
- Intervals of a site with fewer than ten comparison plots are shown but
  marked: resampling five plots within a site gives few distinct draws.

### B9. What the design can and cannot detect

| Scope | Rule | Plots | Stems, about | Expected 95% half-width, F1 | Smallest difference detected four times in five |
| --- | --- | ---: | ---: | ---: | ---: |
| TEAK, WREF and ABBY (primary) | declared | 35 | 1,020 | 0.032 | 0.045 |
| TEAK, WREF and ABBY | stricter | 24 | 690 | 0.038 | 0.055 |
| With SOAP (sensitivity) | declared | 40 | 1,110 | 0.030 | 0.042 |
| With provisional records, four sites | declared | 53 | — | 0.026 | 0.037 |
| WREF | declared | 18 | 530 | 0.044 | 0.063 |
| ABBY | declared | 12 | 320 | 0.054 | 0.077 |
| SOAP or TEAK alone | declared | 5 | 100 and 170 | 0.084 | 0.12 |

- Plots are those the preflight confirmed from released records (and, in one
  row, with provisional records added); stems are those their confirming
  censuses record live. RELEASE-2027 will change both.
- The half-widths scale the paired intervals of the
  [native sparse epoch study](../results/native-sparse-epoch-results.md),
  the closest design in the repository (39 plots, 586 stems, one flight
  against another on the same stems): 0.029 to 0.030 in F1 against the
  2021 clips at rung 8, 0.030 to 0.036 in recall and 0.027 to 0.040 in
  precision, and 0.031 to 0.049 at native density. They are multiplied by
  the square root of 39 over the plot count. The smallest detectable
  difference, two-sided at 5% with 80% power, is 1.43 times the half-width.
- These are rough guides. The analogue paired a sensor and density change
  over three years on plots with fewer stems; the realised intervals replace
  them.
- **Can detect**: a pooled change in F1 of about 0.045 or more in the
  primary scope, and changes of about 0.05 in recall or precision. WREF and
  ABBY alone carry some information (0.06 and 0.08).
- **Cannot detect**: pooled changes below about 0.03 to 0.04, any change of
  a single plot, or a change at SOAP or TEAK alone below about 0.12. A
  reading "within the margin" needs the estimated difference to lie
  within about ±0.02 of zero. At native density the intervals are expected
  to be up to 1.6 times wider. At rung 4, should the rule of B5 select it,
  the analogue's F1 intervals have half-widths of 0.030 to 0.034, about as
  at rung 8.
- **The arm contrast** (B10 item 1). Within one epoch, the master tables'
  paired interval for `multichm` minus CHM-VWF has a half-width of 0.023 to
  0.027 over 106 plots (native density, the QL2 level and 1 point/m²); scaled
  the same way to the 35 plots of the primary scope, 0.040 to 0.047. The
  change of that contrast between the epochs is bounded by treating the two
  arms' changes as independent: √2 times the per-arm half-width above, 0.045
  at 35 plots, so a change of the contrast of about 0.065 in F1 would be
  detected four times in five. The two arms read the same clouds, so their
  changes are likely correlated and the realised interval narrower.

### B10. Secondary and sensitivity analyses

1. **The arm contrast, the first secondary quantity.** `multichm` minus
   CHM-VWF in recall, precision and F1 in each epoch, and the difference of
   those differences between the epochs (the later contrast minus the 2021
   contrast), at the primary level over the primary scope, with the same
   paired plot bootstrap: each draw resamples plots and carries both arms and
   both epochs together. Flight noise that moves both arms alike cancels in
   this contrast, so it is the quantity that bears on the benchmark's own
   comparisons between arms. It is also reported at native density and the
   other levels.
2. **The spread across plots**, as description: for each arm, the
   distribution of each comparison plot's change in F1 between the epochs
   (median, quartiles and the largest change, with its plot), at the primary
   level and at native density. Per-plot F1 rests on six to a few dozen
   stems and is coarse.
3. **Native level**: all comparison plots; only the plots whose native core
   first-return density ratio (later over 2021) lies between 0.8 and 1.25;
   and the per-plot difference in F1 plotted against the logarithm of the
   density ratio.
4. **The other thinned levels**: 8 or 4, whichever is not primary, 3.2, 2
   and 1.
5. **Branch-changing plots left out**: at every level where any comparison
   plot takes a different canopy-model branch in the two epochs (native
   density, and rung 8 if any clip there reaches 8 first returns per m²), the
   quantities again without those plots.
6. **The stricter stem rule** of B3.
7. **References that predate the 2021 flight**: the plots whose every
   comparison stem's 2021 reference record predates the 2021 flight, where
   the reference does not describe the later epoch better than the earlier
   one.
8. **Canopy screen** (decision D6): without the plots where more than 10% of
   the core's 1 m cells lose more than 5 m of canopy height between the
   flights (A10 item 5).
9. **Provisional records** added to the census of B3 (decision D8), if
   RELEASE-2027 leaves later census visits provisional.
10. **Recall by crown class**: overstory (dominant and codominant) and
    understory (intermediate and suppressed).
11. **Censused precision**: precision inside the censused interior of the
    plots and events admitted under the RELEASE-2027 support (B2), by the
    declarations' rules, both epochs on the same events.
12. **Decimation noise**: each thinned level carries one decimation draw per
    epoch. The [frozen-clip study](../results/frozen-clips-results.md)
    measured the spread of per-site CHM-VWF F1 over eleven seeds at rung 8 as
    0.012 to 0.018 (D17); it is stated beside the thinned levels' intervals.
13. **lasR repeat**: the two runs of B4.

### B11. What makes a site's comparison invalid

Decided from the checks of A10 and from the census, before any detector
runs. An invalid site or level is reported with its reason and left out of
every pooled row.

1. **Sensor**: the later flight's L3 statement names another instrument
   model than the 2021 flight's. All four name the Galaxy Prime unit 5060445,
   WREF by inference (A1). The check is repeated only if NEON replaces a
   processing report in the file lists.
2. **Native density**: the median over the site's comparison plots of the
   native core first-return density ratio lies outside 1/1.5 to 1.5, the
   preflight's flight-reading band applied to the clips. The site's native
   level is then invalid; its thinned levels stay valid.
3. **A thinned level**: fewer than half of the site's comparison plots hold
   usable cells at that level in both epochs.
4. **Too few plots**: fewer than five comparison plots remain after B3, the
   preflight's threshold, for example through disturbance records. The site
   is reported descriptively.
5. **Frame**: the median horizontal canopy offset over the site's comparison
   plots exceeds 1 m (A10 item 5); undetermined offsets are left out of the
   median (amendment 1). Positions are shared by both
   epochs and matched within 4 m, so a shift of the cloud of that size
   changes matches without any change of the detector. A median terrain
   difference is reported but does not invalidate, because heights are
   normalised to each epoch's own ground.
6. **Season**: the later flight's dates lie more than 30 days from the 2021
   flight's in day of the year. They lie within two weeks at every site.

### B12. What is not claimed

- Not the noise of the instrument alone. One (Washington) or two
  (California) growing seasons lie between the flights, with the growth,
  death and fall of neighbouring trees, other flight lines and another
  calibration campaign of the same unit. The difference is the change a
  re-flight meets on stems alive at both flights.
- Not a comparison across sensors or densities: SJER is held, and natively
  sparse flights are the native sparse epoch study's question.
- Not a re-score or correction of the benchmark's 2021 tables: the 2021
  side is re-scored on the comparison stems only.
- Not the stems that died, were removed or went unrecorded between the
  flights, nor stems that a later census first admits.
- Not precision free of unmapped trees: nominal-core precision counts a
  detection on an unmapped tree as false in both epochs, and only the
  censused rows of B10 reduce that.
- Not the learned detectors or the other classical arms.
- Not a statement about a single plot; SOAP and TEAK rest on about five
  plots each.
- Not field-to-LiDAR positional accuracy beyond the frame screen.

### B13. Code to write before Part B runs

Each with unit tests, reviewed before use:

1. A `RELEASE=` argument to `neon_ground_truth.R` (default RELEASE-2026),
   recorded in the reference manifest.
2. A population-only mode of the freeze's population step that writes no
   clip, for B2.
3. A census script for B3 that reuses `rf_tree_days()`,
   `rf_plot_disturbance()` and `rf_window_end()` of `repeat_flight_lib.R`
   and writes the comparison stems and plots with every exclusion and its
   reason.
4. A step that writes the two comparison job directories from that list, as
   `compare_sparse_epoch.R MODE=prepare` does.
5. A report script that pools both sides, applies the guard of B4 and
   computes the differences, the arm contrast and its change, and their
   intervals with `mt_plot_weights()`, and the per-plot spread of B10.

## Decisions of the repository owner

**D1, 8 December 2026: SOAP is frozen; the declared rule governs the
freeze.** Made before any tile of a later flight was downloaded for this
stage. The preflight's declared reference rule governs the freeze, so SOAP's
clips are frozen with TEAK's, WREF's and ABBY's. In Part B SOAP is a
sensitivity: the primary comparison is over the sites that read go under
both of the preflight's readings (TEAK, WREF and ABBY), and the result with
SOAP added is reported beside it, with SOAP's confirmed plots under each
reading stated: five under the declared rule and one under the stricter
count (B8). Options considered: the declared rule governs the freeze, SOAP
frozen and compared with the other sites; the stricter count governs, SOAP
held and not frozen; or SOAP frozen under the declared rule and kept out of
the primary scope as a sensitivity, chosen, so that the primary result does
not depend on which reading governs.

**D2 to D10, 8 December 2026: the protocol's other open points.** Decided
after the protocol's first draft and before any tile of a later flight was
downloaded. Each lists the options considered.

- **D2, the primary level, by a score-blind rule.** Options: rung 8 fixed
  in advance; native density; rung 8 and native as co-primary; a rule. The
  rule of B5 decides between rung 8 and rung 4 after the freeze's density
  check and before any detector runs; native density and the other thinned
  levels are secondary either way, and the sensitivity without
  branch-changing plots is reported at every level where there are any.
  Reason: the first draft found that some of the densest later clips at rung
  8 may cross the 8 first returns per m² at which CHM-VWF and `multichm`
  change their raster resolution (and CHM-VWF its smoothing; corrected by
  amendment 1), and a plot that
  changes parameter branch between the epochs is not a like-for-like repeat
  at that level.
- **D3, the reference rows: the same 2021 rows on both sides.** Options: the
  same rows; each epoch scored against each stem's record nearest its own
  flight. Reason: it keeps the reference fixed, so that only the flight
  changes.
- **D4, the plot gate: at least six comparison stems.** Options: six; one.
  Reason: it matches the adopted population's rule.
- **D5, the reading margin: ±0.05, with conditions.** Options: ±0.05; ±0.03;
  intervals only. The report always gives the interval's bounds; "within
  the margin" is the only wording allowed for an interval inside ±0.05,
  never "equivalent", "identical" or "no difference"; and the margin applies
  to the primary quantity only. Reason: a margin of 0.03 is about the
  expected half-width and could not be met, and the conditions keep the
  margin from being read as a proof that the flights agree.
- **D6, the frame and canopy screens: added.** Options: add them; leave them
  out. The horizontal offset is a validity rule (B11 item 5) and the canopy
  loss a sensitivity (B10 item 8); both are written as code with tests
  before the freeze's checks run. Reason: they are score-blind and belong in
  Part A's checks.
- **D7, workers for the freeze: `CORES=1`.** Options: one, two or four
  workers. Reason: the freeze takes an hour or so longer, but nothing about
  the worker count can enter a sealed root, and the machine is short of
  memory.
- **D8, the census of "live in both epochs": released rows only**, with
  provisional rows as a sensitivity. Options: released rows only; released
  and provisional rows. Reason: the preflight's readings used released rows.
- **D9, the window of site-management events: the months from one flight to
  the other.** Options: those months; the preflight's window, up to the end
  of the confirming census. The events the longer window would have caught
  are listed as description, with their dates; the preflight found the
  clear-cut that names ABBY_014's mammal grid (March to June 2024) and, among
  provisional rows, the grazing records that name SOAP_004, 015, 020 and 021
  and TEAK_052 from December 2024. Reason: site-management events carry
  their own dates, and an event after both flights changes neither flight's
  canopy.
- **D10, a population change under the corrected values: keep the stems that
  stay adopted, and stop for the owner's decision if any site loses more than
  10% of its candidate stems.** Options: keep the stems that stay adopted;
  rebuild the comparison from a re-declared RELEASE-2027 population; stop
  until the benchmark's population is re-declared. Reason: the pairing stays
  valid on any subset fixed before scoring.

**D11 and D12, 8 December 2026: the two additions to Part B.** Decided
with D2 to D10 and recorded with their options by amendment 1.

- **D11, the arm contrast: the first secondary quantity** (B10 item 1).
  Options: not included; a sensitivity, as in the first draft; the first
  secondary quantity, chosen. Reason: flight-to-flight noise that moves both
  arms together cancels in a paired contrast, so this is the quantity that
  bears on the benchmark's own comparisons between arms.
- **D12, the spread of the per-plot change in F1: description only** (B10
  item 2). Options: none; description only, chosen; a declared test,
  rejected. Reason: per-plot F1 on six to a few dozen stems is too coarse to
  test.

**Part A authorised, 8 December 2026**, once these decisions were written
into this protocol: acquisition, references, freeze and checks, with no
detector run and no stem matched or scored.

## Amendments

### Amendment 1, 8 December 2026

Ruled by the repository owner after the freeze and its checks, and before
any detector was run on a later root or anything was scored. It follows an
independent review that reproduced the acquisition, the four roots, every
density, the screens and the choice of the primary level.

1. **Which lasR run is primary.** The cells of the primary level run twice
   on both sides (B4). Run 1 gives the primary quantity; run 2 is reported
   beside it as the repeat. If the reading under the ±0.05 margin of D5
   differs between the two runs, both are reported and the primary quantity
   is given no reading.
2. **Offsets on the edge of the search.** A plot whose best shift lies on
   the edge of the ±3 m search, or whose best correlation is below 0.5, has
   an undetermined offset. It is left out of its site's median offset (B11
   item 5) and listed with its shift and correlation. In the checks of Part A
   three plots qualify: SOAP_013 (shift +3.00, +2.50 m, correlation 0.39),
   SOAP_056 (shift +0.25, +0.25 m, correlation 0.48) and ABBY_002 (shift
   −0.25, 0 m, correlation 0.41); only SOAP_013 is adopted, and no site's
   median changes.
3. **Options of D1, and D11 and D12.** D1 now lists its options. The two
   additions to Part B made with D2 to D10, the arm contrast as the first
   secondary quantity and the per-plot spread as description, are recorded
   as D11 and D12 with their options and reasons.
4. **Correction of fact.** `multichm` changes only its raster resolution at
   8 first returns per m² (0.25 m at or above, 0.5 m below); it does not
   smooth. Only CHM-VWF also smooths its 0.5 m model. B5, D2 and A10 item 3
   said both arms smooth and are corrected. The rule of D2 is unchanged,
   because both arms change their canopy model at that density.
