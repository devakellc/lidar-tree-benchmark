# TREETOPS treetop detection on the frozen density ladder

**Status on 9 December 2026: run, scored and repeated.** The
[protocol](../docs/treetops-trial-protocol.md) fixes the package revision, the
calls, four configurations, the comparisons and a cost step that came before
any score. Its three amendments were committed before any score was read:
the run covers the five thinned levels only (Amendment 1), a repaired final
filter is reported as a sensitivity (Amendment 2), and the run was stopped and
resumed with fewer calls in parallel when memory ran short (Amendment 3). The
trial is post hoc and outside the paper's twelve arms; it changes no table of
the paper.

**The outcome.** In the protocol's primary comparison TREETOPS scores lower
than CHM-VWF with its smoothing off, which searches the same raster, at all
five levels: the difference in F1 is −0.128 [−0.156, −0.097] at 8 points/m²
and −0.098 [−0.118, −0.074] at 1 point/m², and it stays below zero with the
intervals adjusted for the five levels. Its declared 5 m spacing keeps about
half as many tops as the baseline, so its recall is about half the
baseline's while its precision is higher. With a spacing of 2.5 m, one of the
protocol's other configurations, TREETOPS scores 0.013 to 0.028 F1 above the
same baseline, a secondary result that is not a test; at 8 points/m² the
interval only just clears zero (lower bound +0.0003). Corrected for chance
that lead is +0.002 to +0.017, and its interval includes zero in 8 of the 10
combinations of level and matching radius. No call reached a limit, and
neither defect of the final filter occurred. The repeat of the two
smallest sites gave the same counts and scores in every cell.

## What is fixed

| Item | Value |
| --- | --- |
| Package | TREETOPS 0.1.0, commit `bb2a18642f512e4b44843307ad4f3fa86e4e659c` (29 October 2025), MIT licence |
| Source file | `R/TREETOPS.R`, SHA-256 `1e6c8cc2df2f0da91eaf3955d558bd8d157d0f2f745d256e0c62a8bf40f220ca` |
| Installation | `scripts/install_treetops.sh`: the first line, `usethis::use_pipe()`, removed; installed file SHA-256 `f3e2f444314547e5fa85c625004541292a71709a1ab323ad5626fa23fffa4f53` |
| Detection call | `get_TREETOPS(<canopy model>, min_H = 2, level_increment = 0.2)`, once per clip |
| Canopy model | The baseline's pit-filled lasR raster, without the baseline's smoothing |
| Primary configuration | `finalize_TREETOPS(distance = 5, min_H = 2)` |
| Other configurations | `min_H = 5`; `distance = 2.5`; `distance = 1.5` |
| Primary comparison | Against CHM-VWF with its smoothing off, which searches the same raster |
| Levels run (Amendment 1) | 8, 4, 3.2, 2 and 1 points/m²; native density is not run |
| Limits per call (Amendment 1) | Its own process, 60 minutes and 8 GiB of address space |

## The run

The detection covered 530 cells: the 106 plots of the declared population
(2,525 live mapped stems of at least 10 cm) at 8, 4, 2 and 1 points/m² from
the 2021 root (424 cells) and at 3.2 points/m² from the QL2 root (106 cells).
A cell is one plot at one density level. Each of the four configurations is
derived from the markers of every cell, so the trial holds 2,120
configuration-cells, one per cell and configuration.
Every call ran in its own process under the limits of Amendment 1, on one
thread. The run had three parts, by its logs and
`<work>/treetops_runs/run_parts.csv`:

| Part | Started (+04:00) | Calls in parallel | Cells | Plots | Median call | Longest call |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 8 Dec 08:53:56 | 5 | 160 | tower | 531 s | 981 s |
| 2 | 8 Dec 13:14:41 | 2 | 216 | 100 tower, 116 distributed | 258 s | 1,085 s |
| 3 | 8 Dec 23:08:23 | 4 | 154 | distributed | 241 s | 403 s |

- **Stops.** The run was stopped twice and resumed each time into the same
  output directory. Between the parts only the number of calls in parallel
  (5, then 2, then 4) and the runner's free-memory floor (6,144 MB in part
  1, 12,000 MB after) changed. Part 1 was stopped at 13:14 for memory, as
  Amendment 3 records. Its five calls in flight, ABBY_062 at 8, 4, 2 and 1
  points/m² and ABBY_063 at 8, had stored their rasters between 13:01 and
  13:11 but no markers, so part 2 ran the package again on those stored
  rasters; the amendment's "start again from the beginning" is inexact on
  this point. Part 2 was stopped by hand at about 23:08 to resume with four
  calls at a time: the watchdog logged the runner's end at 23:08:26, and
  part 2's log ends without its collect step. Its two calls in flight,
  WREF_007 at 8 and 4 points/m², had begun at about 23:04:53 and 23:04:55,
  when their rasters were stored, and had stored no markers; part 3 ran the
  two calls again on those stored rasters. The `reused` column of the cell
  records covers stored markers only, so it is false for all seven of these
  cells. The memory watchdog of Amendment 3 stopped
  nothing: the lowest available memory it logged from 13:15 on was 12,413 MB.
  The run ended at 01:48:13 on 9 December, 16 hours 54 minutes after it
  started.
- **Limits.** No cell reached either limit, no call ended with an error and
  no failure was recorded: 530 of 530 cells were scored. The calls took
  181,063 s in all (median 272 s). Resident memory peaked at a median of
  788 MiB on distributed plots and 1,859 MiB on tower plots, and at most at
  7,802 MiB (ABBY_074 at 8 points/m²), 95% of the 8 GiB address-space limit,
  which bounds the address space and not only the resident memory. A
  call's time depends on the load of the machine, so the times are given by
  the calls that ran beside it (the parts above). The table below gives them
  by level and by site (`treetops_calls.csv`, which also splits them by plot
  type). The rows ran under different mixes of the parts, counted by when
  each cell's record was written: levels 8, 4, 2 and 1 each had 40, 41 and
  25 calls in parts 1, 2 and 3, but level 3.2 ran only in parts 2 and 3 (52
  and 54), so none of its calls ran five at a time. SJER ran only in parts 1
  and 2 (24 and 6); SOAP had 28, 51 and 11, TEAK 24, 58 and 13, WREF 80, 40
  and 70 and ABBY 4, 61 and 60. Differences between rows therefore reflect
  the load as well as the plots.

| By | Value | Calls | Median call | Longest call | All calls | Median peak | Highest peak |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Level | 8 | 106 | 282 s | 1,085 s | 11.2 h | 1,159 MiB | 7,802 MiB |
| Level | 4 | 106 | 275 s | 969 s | 10.7 h | 1,183 MiB | 7,203 MiB |
| Level | 3.2 | 106 | 287 s | 802 s | 9.6 h | 1,187 MiB | 7,278 MiB |
| Level | 2 | 106 | 270 s | 701 s | 10.0 h | 1,056 MiB | 6,272 MiB |
| Level | 1 | 106 | 239 s | 663 s | 8.7 h | 970 MiB | 4,345 MiB |
| Site | SJER | 30 | 132 s | 234 s | 1.1 h | 1,079 MiB | 1,662 MiB |
| Site | SOAP | 90 | 203 s | 593 s | 5.6 h | 861 MiB | 3,071 MiB |
| Site | TEAK | 95 | 245 s | 759 s | 9.2 h | 775 MiB | 2,097 MiB |
| Site | WREF | 190 | 404 s | 788 s | 21.6 h | 1,166 MiB | 3,586 MiB |
| Site | ABBY | 125 | 312 s | 1,085 s | 12.8 h | 2,401 MiB | 7,802 MiB |

- **Scoring.** The chance nulls (200 shifts per cell, at 4 m and 2 m) and the
  censused-subplot scores ran on 9 December. The null re-scores repeat every
  configuration's own result rows (1,696 and 424 cells, none differing), and
  the census scored 57 admitted plots at each level with no cell missing.

All numbers below are read from `<work>/treetops_runs/analysis/`, written by
`scripts/analyze_treetops.R`. Intervals are the master tables' paired plot
bootstrap (1,000 draws, plots resampled within site); scores pool summed
counts over the plots of five sites.

## Checks

Every check passed, so the tables were read.

| Check | Result |
| --- | --- |
| 1. The raster is the baseline's | The tops of the lasR call that made each raster repeat the unsmoothed baseline's cells in their counts (reference stems, detections, matches and matched core detections, as the check compares them): equal in all 424 and 106 cells, none within the slack and none failing |
| 2. The QL2 runs read the same native clips | Not applicable: native density is not run (Amendment 1) |
| 3. One sealed root per comparison | All 18 detection and cell directories read carry their root's stamp at all five sites |
| 4. Equal support | All eight arms hold the same 424 and 106 cells with the same reference counts; no cell failed, so none was removed |
| 5. The configurations are consistent | In all 530 cells the tops of the 5 m cutoff lie within the primary's, those within the 2.5 m spacing's, and those within the 1.5 m spacing's |
| 6. The package is the pinned one | All 2,120 result rows and 530 call records carry the pinned source SHA-256 |
| Additional | Every listed cell has a record and stored markers; the repaired filter, replayed on the stored markers, keeps the package's own tops in all 2,120 configuration-cells; the observed F1 of the 4 m null cells equals the pooled F1 |

## The primary comparison

TREETOPS, the primary configuration (`distance` 5 m, `min_H` 2 m), minus
CHM-VWF with its smoothing off, in F1, on five sites. First returns/m² is the
median over the cells. The adjusted interval is Bonferroni over the five
levels, from 20,000 resamples.

| Level (points/m²) | First returns/m² | TREETOPS F1 | CHM-VWF, smoothing off | Difference [95%] | Reading | Adjusted interval | Adjusted reading |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 8 | 4.72 | 0.335 | 0.463 | −0.128 [−0.156, −0.097] | TREETOPS scores lower | [−0.163, −0.090] | TREETOPS scores lower |
| 4 | 2.49 | 0.334 | 0.453 | −0.119 [−0.147, −0.089] | TREETOPS scores lower | [−0.153, −0.083] | TREETOPS scores lower |
| 3.2 | 2.00 | 0.331 | 0.448 | −0.117 [−0.142, −0.090] | TREETOPS scores lower | [−0.147, −0.085] | TREETOPS scores lower |
| 2 | 1.27 | 0.334 | 0.449 | −0.114 [−0.138, −0.091] | TREETOPS scores lower | [−0.145, −0.084] | TREETOPS scores lower |
| 1 | 0.64 | 0.334 | 0.431 | −0.098 [−0.118, −0.074] | TREETOPS scores lower | [−0.124, −0.068] | TREETOPS scores lower |

By the protocol's rule TREETOPS scores lower at every level. The difference
comes from recall: the 5 m spacing keeps 1,123 to 1,147 tops in the plot
cores where the baseline keeps 2,152 to 2,653, so TREETOPS matches about a
quarter of the stems (recall 0.248 to 0.251) where the baseline matches 0.419
to 0.497, while its precision is higher (0.496 to 0.506 against 0.430 to
0.445).

| Level | Recall difference | Precision difference | Detections, difference | Detections, ratio |
| --- | --- | --- | --- | --- |
| 8 | −0.246 [−0.284, −0.206] | +0.071 [+0.043, +0.098] | −1,530 [−1,826, −1,196] | 0.42 |
| 4 | −0.228 [−0.265, −0.189] | +0.074 [+0.051, +0.098] | −1,439 [−1,713, −1,127] | 0.44 |
| 3.2 | −0.220 [−0.254, −0.186] | +0.066 [+0.044, +0.091] | −1,390 [−1,647, −1,088] | 0.45 |
| 2 | −0.213 [−0.248, −0.176] | +0.070 [+0.047, +0.095] | −1,315 [−1,555, −1,032] | 0.46 |
| 1 | −0.167 [−0.193, −0.138] | +0.052 [+0.030, +0.075] | −1,005 [−1,187, −793] | 0.53 |

## Secondary comparisons

Reported for context, not as tests; no interval below is adjusted.

### F1 of every arm

Five sites; the comparators are read from their own runs on the same clips.
Stock `multichm` is the paper's `multichm` arm as the paper runs it, not one
of its later gated or depth-gated variants.

| Arm | 8 | 4 | 3.2 | 2 | 1 |
| --- | --- | --- | --- | --- | --- |
| CHM-VWF, smoothing off | 0.463 | 0.453 | 0.448 | 0.449 | 0.431 |
| CHM-VWF as declared | 0.395 | 0.396 | 0.392 | 0.383 | 0.374 |
| Stock `multichm` | 0.451 | 0.441 | 0.449 | 0.440 | 0.434 |
| lidaRtRee, primary | 0.469 | 0.462 | 0.458 | 0.460 | 0.438 |
| `treetops` (5 m, 2 m) | 0.335 | 0.334 | 0.331 | 0.334 | 0.334 |
| `treetops_hmin5` (5 m, 5 m) | 0.335 | 0.337 | 0.333 | 0.335 | 0.337 |
| `treetops_d25` (2.5 m, 2 m) | 0.477 | 0.474 | 0.477 | 0.473 | 0.455 |
| `treetops_d15` (1.5 m, 2 m) | 0.469 | 0.472 | 0.469 | 0.470 | 0.452 |

### Differences in F1

Each row is the arm minus the reference, five sites.

| Arm minus reference | 8 | 4 | 3.2 | 2 | 1 |
| --- | --- | --- | --- | --- | --- |
| `treetops` − CHM-VWF as declared | −0.060 [−0.078, −0.035] | −0.061 [−0.082, −0.040] | −0.061 [−0.080, −0.038] | −0.049 [−0.065, −0.030] | −0.040 [−0.055, −0.023] |
| `treetops` − `multichm` | −0.115 [−0.142, −0.085] | −0.106 [−0.132, −0.080] | −0.118 [−0.145, −0.090] | −0.106 [−0.130, −0.080] | −0.100 [−0.124, −0.077] |
| `treetops` − lidaRtRee | −0.133 [−0.162, −0.102] | −0.128 [−0.157, −0.096] | −0.127 [−0.152, −0.099] | −0.126 [−0.150, −0.101] | −0.104 [−0.126, −0.080] |
| `treetops_hmin5` − smoothing off | −0.128 [−0.157, −0.098] | −0.117 [−0.145, −0.087] | −0.115 [−0.139, −0.088] | −0.114 [−0.138, −0.090] | −0.094 [−0.116, −0.070] |
| `treetops_d25` − smoothing off | +0.013 [+0.000, +0.027] | +0.021 [+0.009, +0.034] | +0.028 [+0.014, +0.042] | +0.024 [+0.010, +0.038] | +0.023 [+0.011, +0.036] |
| `treetops_d15` − smoothing off | +0.005 [−0.009, +0.021] | +0.019 [+0.003, +0.035] | +0.021 [+0.005, +0.038] | +0.021 [+0.004, +0.038] | +0.021 [+0.004, +0.037] |
| `treetops_d25` − CHM-VWF as declared | +0.081 [+0.059, +0.102] | +0.079 [+0.057, +0.100] | +0.085 [+0.063, +0.107] | +0.090 [+0.071, +0.109] | +0.081 [+0.059, +0.101] |
| `treetops_d25` − `multichm` | +0.026 [+0.008, +0.044] | +0.034 [+0.018, +0.049] | +0.027 [+0.008, +0.046] | +0.033 [+0.017, +0.049] | +0.021 [+0.003, +0.038] |
| `treetops_d25` − lidaRtRee | +0.008 [−0.005, +0.021] | +0.012 [+0.001, +0.025] | +0.019 [+0.005, +0.032] | +0.013 [−0.001, +0.026] | +0.017 [+0.005, +0.030] |
| `treetops_hmin5` − CHM-VWF as declared | −0.060 [−0.079, −0.035] | −0.059 [−0.079, −0.038] | −0.058 [−0.077, −0.035] | −0.048 [−0.064, −0.029] | −0.037 [−0.053, −0.019] |
| `treetops_hmin5` − `multichm` | −0.116 [−0.143, −0.084] | −0.104 [−0.132, −0.077] | −0.116 [−0.143, −0.087] | −0.105 [−0.131, −0.080] | −0.097 [−0.122, −0.073] |
| `treetops_hmin5` − lidaRtRee | −0.134 [−0.164, −0.102] | −0.125 [−0.155, −0.095] | −0.124 [−0.151, −0.096] | −0.125 [−0.151, −0.099] | −0.101 [−0.124, −0.075] |
| `treetops_d15` − CHM-VWF as declared | +0.074 [+0.046, +0.099] | +0.077 [+0.050, +0.102] | +0.078 [+0.053, +0.105] | +0.087 [+0.063, +0.111] | +0.078 [+0.053, +0.103] |
| `treetops_d15` − `multichm` | +0.018 [−0.001, +0.037] | +0.032 [+0.013, +0.049] | +0.020 [−0.001, +0.039] | +0.030 [+0.012, +0.049] | +0.018 [−0.002, +0.036] |
| `treetops_d15` − lidaRtRee | −0.000 [−0.014, +0.014] | +0.010 [−0.004, +0.024] | +0.012 [−0.003, +0.027] | +0.010 [−0.005, +0.025] | +0.014 [−0.001, +0.029] |
| `treetops_hmin5` − `treetops` | −0.000 [−0.003, +0.003] | +0.002 [−0.001, +0.006] | +0.002 [−0.001, +0.006] | +0.000 [−0.004, +0.004] | +0.003 [+0.000, +0.006] |
| `treetops_d25` − `treetops` | +0.141 [+0.114, +0.165] | +0.140 [+0.112, +0.166] | +0.146 [+0.118, +0.170] | +0.138 [+0.116, +0.160] | +0.121 [+0.097, +0.142] |
| `treetops_d15` − `treetops` | +0.133 [+0.099, +0.165] | +0.138 [+0.106, +0.169] | +0.138 [+0.106, +0.168] | +0.136 [+0.106, +0.164] | +0.118 [+0.090, +0.145] |

- **The spacing decides the score.** The 5 m cutoff barely moves F1: it is
  within 0.003 of the primary at every level, because it trades a little
  recall (0.003 to 0.005) for precision (+0.021 to +0.027), and few tops of
  the 5 m spacing lie below 5 m. Halving the spacing to 2.5 m adds
  0.121 to 0.146 F1, and the 2.5 m configuration lies 0.013 to 0.028 above
  the unsmoothed baseline, with every interval above zero, though at 8
  points/m² only just (lower bound +0.0003). Corrected for chance its lead
  is +0.002 to +0.017, with the interval including zero in 8 of the 10
  combinations of level and radius (next section). The 1.5 m spacing lies
  0.005 to 0.021 above,
  with the interval above zero at four levels. Both spacings come from the
  baseline's window range and were fixed before any score; they gain recall
  (+0.033 to +0.061 and +0.102 to +0.124 against the unsmoothed baseline)
  and keep 6 to 16% and 37 to 41% more tops.
- **Other comparators.** The primary and the 5 m cutoff are lower than every
  comparator at every level. The 2.5 m configuration is above CHM-VWF as
  declared and stock `multichm` at every level. Against the lidaRtRee arm its
  estimate is higher at all five levels (+0.008 to +0.019), and its interval
  lies above zero at three of them (4, 3.2 and 1 points/m²). The 1.5 m
  spacing is above CHM-VWF as declared at every level and above `multichm`
  at two, and level with the lidaRtRee arm: its intervals include zero at
  every level (−0.000 [−0.014, +0.014] at 8 points/m²).

### Corrected for chance

The chance null of the paper's tables: each cell's detections are shifted
together 200 times by random toroidal offsets, wrapped around the plot core
plus the matching radius and each at least 8 m from no shift, the same
offsets for every arm, and the shifted copies are scored like the
detections. Corrected F1 is (F1 − null F1) / (1 − null F1).

| Radius | Arm minus CHM-VWF with smoothing off, corrected F1 | 8 | 4 | 3.2 | 2 | 1 |
| --- | --- | --- | --- | --- | --- | --- |
| 4 m | `treetops` | −0.056 [−0.080, −0.030] | −0.048 [−0.071, −0.024] | −0.049 [−0.066, −0.029] | −0.047 [−0.067, −0.028] | −0.035 [−0.055, −0.014] |
| 4 m | `treetops_d25` | +0.004 [−0.011, +0.021] | +0.011 [−0.005, +0.026] | +0.017 [+0.000, +0.034] | +0.015 [−0.002, +0.032] | +0.013 [−0.004, +0.029] |
| 4 m | `treetops_d15` | −0.006 [−0.021, +0.010] | +0.009 [−0.009, +0.027] | +0.008 [−0.009, +0.026] | +0.010 [−0.009, +0.028] | +0.004 [−0.014, +0.022] |
| 2 m | `treetops` | −0.049 [−0.070, −0.027] | −0.055 [−0.074, −0.035] | −0.053 [−0.073, −0.032] | −0.052 [−0.071, −0.032] | −0.033 [−0.052, −0.013] |
| 2 m | `treetops_d25` | +0.014 [+0.002, +0.026] | +0.002 [−0.009, +0.012] | +0.005 [−0.008, +0.019] | +0.009 [−0.008, +0.027] | +0.005 [−0.009, +0.019] |
| 2 m | `treetops_d15` | +0.009 [−0.005, +0.022] | +0.003 [−0.010, +0.015] | +0.011 [−0.005, +0.026] | +0.013 [−0.004, +0.031] | +0.001 [−0.015, +0.016] |

The primary stays below the baseline after the correction, by 0.033 to 0.056.
Its null F1 is lower (0.217 to 0.220 at 4 m, against 0.303 to 0.323), because
it keeps fewer tops. The 2.5 m spacing's null F1 is higher than the baseline's
(0.321 to 0.339 at 4 m), and corrected for chance its lead shrinks to 0.002 to
0.017, with the interval above zero at one level for each radius (3.2
points/m² at 4 m, lower bound +0.0005; 8 points/m² at 2 m). The 1.5 m
spacing's corrected difference, −0.006 to +0.013, includes zero at every
level and radius.

### California and Washington, and each site

The primary difference in F1 (`treetops` minus CHM-VWF with its smoothing off).

| Scope | Plots | 8 | 4 | 3.2 | 2 | 1 |
| --- | --- | --- | --- | --- | --- | --- |
| California | 43 | −0.044 [−0.075, −0.006] | −0.018 [−0.053, +0.012] | −0.036 [−0.063, −0.002] | −0.032 [−0.060, −0.004] | −0.023 [−0.053, +0.004] |
| Washington | 63 | −0.160 [−0.197, −0.125] | −0.158 [−0.191, −0.125] | −0.149 [−0.179, −0.116] | −0.146 [−0.174, −0.117] | −0.126 [−0.151, −0.098] |
| SJER | 6 | +0.056 [−0.019, +0.126] | +0.038 [−0.054, +0.139] | +0.029 [−0.036, +0.095] | +0.045 [−0.016, +0.087] | +0.011 [−0.088, +0.113] |
| SOAP | 18 | −0.043 [−0.107, +0.042] | +0.017 [−0.041, +0.072] | −0.018 [−0.078, +0.052] | −0.029 [−0.097, +0.038] | −0.013 [−0.066, +0.052] |
| TEAK | 19 | −0.077 [−0.115, −0.039] | −0.066 [−0.120, −0.020] | −0.068 [−0.099, −0.035] | −0.054 [−0.093, −0.022] | −0.040 [−0.081, −0.010] |
| WREF | 38 | −0.088 [−0.126, −0.048] | −0.082 [−0.118, −0.047] | −0.092 [−0.124, −0.058] | −0.093 [−0.128, −0.057] | −0.075 [−0.102, −0.046] |
| ABBY | 25 | −0.215 [−0.269, −0.156] | −0.220 [−0.269, −0.166] | −0.191 [−0.236, −0.139] | −0.188 [−0.230, −0.145] | −0.172 [−0.206, −0.130] |

The deficit is largest in the dense Washington stands, where the baseline
scores highest (F1 0.454 to 0.495 against 0.326 to 0.335 for TREETOPS). At
SOAP the difference changes sign between levels, and at SJER there is no
deficit: TREETOPS is ahead at every level (+0.011 to +0.056). No interval at
either site excludes zero. The 2.5 m
spacing's lead over the unsmoothed baseline is larger in California (+0.021
to +0.054) than in Washington (+0.008 to +0.018).

### Recall by crown class

Five sites. Per-class true positives are recovered from each cell's recall
in the class as round(recall × stems), as the benchmark's other analyses
pool them. The four classes hold 2,464 of the 2,525 stems: 61 stems have no
crown class, because their canopy position was not recorded and the height
fallback could not place them (58 of them have no height either).

| Stems | Stems (n) | CHM-VWF, smoothing off | `treetops` | `treetops_d25` | `treetops_d15` |
| --- | --- | --- | --- | --- | --- |
| Dominant | 347 | 0.648 to 0.709 | 0.470 to 0.504 | 0.695 to 0.767 | 0.720 to 0.816 |
| Codominant | 1,525 | 0.459 to 0.565 | 0.242 to 0.256 | 0.516 to 0.584 | 0.567 to 0.663 |
| Intermediate | 552 | 0.165 to 0.201 | 0.085 to 0.101 | 0.230 to 0.270 | 0.279 to 0.328 |
| Suppressed | 40 | 0.050 to 0.125 | 0.025 to 0.075 | 0.150 to 0.200 | 0.175 to 0.250 |
| Overstory | 1,872 | 0.494 to 0.591 | 0.291 to 0.299 | 0.549 to 0.617 | 0.596 to 0.690 |
| Understory | 592 | 0.162 to 0.191 | 0.083 to 0.098 | 0.225 to 0.264 | 0.272 to 0.321 |

The primary's recall is lower than the baseline's for dominant stems (by
0.159 to 0.239), codominant ones (0.203 to 0.308) and the understory (0.073
to 0.095), with every interval below zero.

### Recall beside shifted copies

At 4 m, five sites: the recall of the detections, of their shifted copies
(the null) and the difference.

| Arm | Recall | Null recall | Above the null |
| --- | --- | --- | --- |
| CHM-VWF, smoothing off | 0.419 to 0.497 | 0.297 to 0.351 | 0.122 to 0.147 |
| `treetops` | 0.248 to 0.251 | 0.164 to 0.167 | 0.081 to 0.087 |
| `treetops_d25` | 0.474 to 0.530 | 0.337 to 0.379 | 0.137 to 0.152 |
| `treetops_d15` | 0.521 to 0.602 | 0.376 to 0.433 | 0.145 to 0.172 |

### Censused subplots

Inside the censused subplot interiors of the headline declaration: 57 plots
and 1,190 stems at each level, resamples drawn over those plots.

| Arm | 8 | 4 | 3.2 | 2 | 1 |
| --- | --- | --- | --- | --- | --- |
| CHM-VWF, smoothing off | 0.623 | 0.606 | 0.612 | 0.613 | 0.569 |
| `treetops` | 0.421 | 0.411 | 0.407 | 0.410 | 0.404 |
| `treetops_d25` | 0.649 | 0.634 | 0.636 | 0.629 | 0.590 |
| `treetops_d15` | 0.650 | 0.651 | 0.646 | 0.640 | 0.607 |
| `treetops` − smoothing off | −0.203 [−0.251, −0.157] | −0.194 [−0.235, −0.150] | −0.205 [−0.241, −0.166] | −0.203 [−0.242, −0.162] | −0.165 [−0.202, −0.124] |
| `treetops_d25` − smoothing off | +0.025 [+0.004, +0.045] | +0.028 [+0.009, +0.047] | +0.024 [+0.003, +0.044] | +0.016 [−0.006, +0.038] | +0.021 [−0.000, +0.043] |

Inside the censused subplots the primary's deficit is larger than on the
nominal plot cores: 0.165 to 0.205 against 0.098 to 0.128, mainly in recall
(−0.183 to −0.252, with precision +0.059 to +0.113).

### Detections below 5 m

The share of each arm's detections in the plot cores that lie below 5 m, five
sites: 0.059 to 0.066 for the primary, 0.088 to 0.109 for the unsmoothed
baseline, 0.085 to 0.103 for the 2.5 m spacing and 0.083 to 0.108 for the
1.5 m spacing (the 5 m cutoff has none by construction).

## Amendment 2: the defects of the final filter

Neither defect occurred in any of the 2,120 configuration-cells: every
configuration's markers held at least one pair within its distance, and no
configuration's result was empty (every cell held 451 to 3,514 markers). The
repaired filter therefore keeps the declared tops in every cell, and its
pooled precision, recall and F1 equal the declared configurations' at every
level, with paired differences of exactly zero (`treetops_defects.csv`,
`treetops_repaired.csv`).

## The repeat

The run took more than 12 hours, so, as Amendment 3 fixes it, the repeat
covers the two smallest sites, SJER and SOAP: 24 plots and 120 cells, each
run again in full (raster, call and configurations) into its own output
directory, `<work>/treetops_runs_repeat`. It ran on 9 December from 02:10:07
to 03:53:46 with four calls in parallel. No cell reached a limit, and the
memory watchdog stopped nothing (the lowest available memory it logged was
15,810 MB). The comparison is in `treetops_repeat.csv` and, cell by cell,
`treetops_repeat_cells.csv`. The comparison of the rasters handed to the
package, `treetops_repeat_rasters.csv`, was added to the analysis after the
first scores had been read.

| What | Cells | Identical | Equal counts | Pooled F1, first and second run |
| --- | --- | --- | --- | --- |
| Tops of the four configurations, five levels | 480 | 471 | 480 | Equal at every level and configuration |
| Markers of `get_TREETOPS()` | 120 | 113 | – | – |
| The raster handed to the package (added after the first score) | 120 | 106 | – | – |
| Tops of the unsmoothed baseline from the same lasR call | 120 | – | 120 | Equal at every level |

- **Scores.** Every configuration-cell has the same numbers of detections,
  matches and matched core detections in both runs, so the pooled precision,
  recall and F1 over the two sites are equal at every level, for every
  configuration.
- **Tops.** The nine configuration-cells with other tops are all at
  SJER_053: the four configurations at 8 and 4 points/m², and the 1.5 m
  spacing at 1 point/m². The tops moved without changing their numbers of
  detections, matches or matched core detections.
- **Markers and rasters (added after the first score).** The markers differ
  in seven cells, all at SJER (SJER_047 at 8 and 3.2 points/m², SJER_050 at
  3.2, SJER_052 at 8, and SJER_053 at 8, 4 and 1). In each of them the raster
  file differs too, in 3 to 161 of its cells and by up to 2.699 m: the
  run-to-run variation of lasR's canopy model that the protocol expected. The
  raster files differ in 14 cells in all (11 at SJER, 3 at SOAP), and in the
  other seven of them by 1 to 11 raster cells without changing the markers.
  In the 106 cells whose raster files are identical (by SHA-256) the markers
  are identical, as a package that draws no random number should give.
- **Time.** The 120 calls took 24,323 s in the first run, which ran them two
  to five at a time, and 23,875 s in the repeat, four at a time.

## What its authors report

Read from the paper's abstract (Diószegi and others, 2024,
[doi:10.1007/s40808-024-02060-w](https://doi.org/10.1007/s40808-024-02060-w))
and the package's README; nothing here was measured by the benchmark.

- **Accuracy.** In five temperate forests in Central Europe, root-mean-square
  rates of 74% matched, 19% commission and 27% omission, against 71%, 20% and
  31% for a local-maximum search with an optimised variable window.
- **Cost.** On the mixed-conifer example of the lidR package at 0.5 m, about
  13.5 minutes for the original function, 12.5 minutes for the optimised one
  and 3 minutes for its parallel option on four cores.

The paper's full text could not be retrieved from the benchmark machine on
7 December 2026. Its point densities, reference trees and parameter values
are therefore not recorded here.

## The cost step

On 8 December 2026 `get_TREETOPS()` ran on one thread on the baseline's
unsmoothed raster of two plots, SOAP_009 (a distributed plot, 20 m core) and
WREF_071 (a tower plot, 40 m core), at native density and at 1 point/m². A
call at 8 points/m² on WREF_071 was added afterwards. Every raster came from
the lasR call that also returns the baseline's tops, and no field stem was
read. The raster is the plot core plus a 25 m buffer. A tower plot's raster is
therefore 181 × 181 cells at 0.5 m, and 361 × 361 at 0.25 m, where the clip
holds at least 8 first returns/m². The logs are under
`<work>/treetops_dev/smoke/`, one per call.

| Plot, level | First returns/m² | Raster | Highest cell (m) | Time, `min_H` 2 | Markers | Levels with markers | Time, `min_H` 5 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SOAP_009, 1 point/m² | 0.90 | 141 × 141 at 0.5 m | 45.5 | 70 s | 484 | 68 | 39 s |
| SOAP_009, native | 7.98 | 141 × 141 at 0.5 m | 44.2 | 90 s | 503 | 59 | 45 s |
| WREF_071, 1 point/m² | 0.59 | 181 × 181 at 0.5 m | 44.0 | 622 s | 2,725 | 194 | 612 s |
| WREF_071, 8 points/m² | 4.42 | 181 × 181 at 0.5 m | 43.6 | 534 s | 3,027 | 201 | not run |
| WREF_071, native | 9.84 | 361 × 361 at 0.25 m | 45.1 | stopped at about 21 minutes | – | – | stopped at about 21 minutes |

- **Memory.** The two native calls on WREF_071 were stopped by hand after
  about 21 minutes, when their resident memory had reached 10.6 GB
  (`min_H` 2) and 11.5 GB (`min_H` 5) and was still growing; the machine was
  then within about 3 GB of running out of memory. The call at 8 points/m²
  ran under a 10 GB address-space limit and peaked at 2,167,248 KiB (2.1 GiB)
  of resident memory, by GNU time's report in its log.
- **Tops kept.** The configurations kept these tops in the whole clip, with
  those in the plot core in brackets; the baseline's own tops of the same
  lasR call are given for scale.

| Plot, level | `treetops` | `treetops_hmin5` | `treetops_d25` | `treetops_d15` | Baseline tops |
| --- | --- | --- | --- | --- | --- |
| SOAP_009, 1 point/m² | 32 (5) | 19 (4) | 57 (9) | 66 (10) | 77 (7) |
| SOAP_009, native | 28 (5) | 14 (4) | 71 (11) | 103 (15) | 105 (11) |
| WREF_071, 1 point/m² | 110 (19) | 106 (19) | 207 (44) | 244 (51) | 163 (28) |
| WREF_071, 8 points/m² | 108 (17) | 104 (17) | 190 (42) | 230 (50) | 161 (30) |

- **`treetops_hmin5` against a call with `min_H` 5.** The protocol derives
  `treetops_hmin5` from the markers of the `min_H` 2 call, filtered at 5 m.
  On the three clips where both calls ran, that keeps one top more per clip
  than a call with `min_H` 5 and the same 5 m distance: 19 against 18, 14
  against 13 and 106 against 105, with the same number in the plot core. At
  the other distances tried in the cost step (3, 2.5 and 1.5 m) the filtered
  markers keep 1 to 6 tops more per clip.
- **The decision.** By the time rule alone the full ladder would have run:
  the estimate was 18.4 hours, within the protocol's 36. The memory of the
  native call ruled it out, and Amendment 1 runs the five thinned levels,
  whose 530 cells are estimated at 10.2 hours with five calls in parallel.
  The amendment gives the arithmetic.

## The run's plumbing

Before the run, the trial's child process (`scripts/treetops_child.R`, under
the limits of Amendment 1) was given SOAP_009 at 1 point/m², again without a
field stem. It returned the same 484 markers at 68 levels as the cost step,
and the four configurations kept the same 32, 19, 57 and 66 tops. The call
took 53 s and peaked at 725 MiB of resident memory, by GNU time's report.
