# TREETOPS treetop detection on the frozen density ladder: protocol

Declared on 7 December 2026, before the TREETOPS package was installed or run
on any clip of the benchmark. The
[results page](../results/treetops-trial-results.md) follows this page; any
analysis added after the first score is labelled as such there.

## Question

The TREETOPS package implements a Growing Tree Region detector: it cuts a
canopy height model into height levels from the top down and marks a tree
where a region of canopy grows from one level to the next. Its authors
describe it as made for canopy models from low-density LiDAR, the regime of
the benchmark's thinned density levels. Two questions, in this order:

1. What does a call cost on the benchmark's clips? The package's own example
   reports about 13.5 minutes for one small canopy model.
2. If the cost allows a run: given the baseline's canopy model, how does the
   detector score against the same field stems, at the thinned levels in
   particular?

The trial is post hoc and outside the paper's twelve arms. It changes no
table of the paper. Its settings are fixed here and are not tuned on the
benchmark's plots.

## The detector

- **Package.** TREETOPS 0.1.0 from
  [its repository](https://github.com/DijoG/TREETOPS) at commit
  `bb2a18642f512e4b44843307ad4f3fa86e4e659c` of 29 October 2025. Its one
  source file, `R/TREETOPS.R`, has SHA-256
  `1e6c8cc2df2f0da91eaf3955d558bd8d157d0f2f745d256e0c62a8bf40f220ca`. The
  `LICENSE` file is the MIT licence (the `DESCRIPTION` file names "MTI").
- **Installation.** The first line of the source file calls a development
  helper, `usethis::use_pipe()`, which stops an installation where the
  usethis package is absent. The trial installs the pinned source into a
  library of its own with that one line removed and nothing else changed. The
  driver records the SHA-256 of the source file it was installed from and
  refuses any other.
- **Paper.** Diószegi and others (2024), Modeling Earth Systems and
  Environment 10 (4), 5225–5240,
  [doi:10.1007/s40808-024-02060-w](https://doi.org/10.1007/s40808-024-02060-w),
  open access under CC BY 4.0. Its abstract reports a test in five temperate
  forests in Central Europe against a local-maximum search with an optimised
  variable window, with root-mean-square rates of 74% matched, 19% commission
  and 27% omission for the new method and 71%, 20% and 31% for the window
  filter. The full text could not be retrieved from the benchmark machine on
  7 December 2026, so the paper's point densities, reference trees and
  parameter values are not recorded here. They are added to the results page
  if the text is obtained, and they change nothing below.
- **Calls.** `get_TREETOPS(<canopy model>, min_H = 2, level_increment = 0.2)`
  once per clip, then `finalize_TREETOPS(<markers>, distance, min_H)` for
  each configuration below. Neither function has a default for `min_H` or
  `distance`. The package's README shows one example, with `min_H = 5`,
  `level_increment = 0.2` and `distance = 5`.
- **Which function.** The package has three. `get_TREETOPS()` is the
  original and is the one used. `get_TREETOPS_optimized()` calls the same
  steps without the original's error handling, so a level at which no
  region grows stops the whole call. Its parallel option cuts the raster
  into horizontal strips and runs the original on each, which changes the
  result along the strip edges. The trial runs cells in parallel and each
  call on one thread.
- **What the calls do**, read from the package's source:
    1. height levels run from the raster's lowest value plus `min_H` to its
       highest value in steps of `level_increment`, and are processed from
       the top down;
    2. at each level the cells at or above it form patches;
    3. a patch of one level is a growing tree region when it contains both
       cells of the level above and cells that are new at this level. A patch
       that is entirely new, or that has gained no cell, is not;
    4. the centroid of each growing tree region becomes a marker when it
       falls inside a growing tree region of the next level down. The marker
       carries its level and the canopy height at its position;
    5. a tree therefore leaves a marker at many levels. `finalize_TREETOPS()`
       ranks the markers by level and then by height, both descending, drops
       every marker that has a higher-ranked marker within `distance`
       (whether or not that marker is itself dropped), and keeps the markers
       whose canopy height is at least `min_H`.
- **Cells without a value** stay without one; the package does not fill
  them.

## The canopy model

The baseline's own, as in the
[lidaRtRee arm](lidartree-arm-protocol.md): a lasR triangulation of first
returns, rasterized at 0.25 m where the clip holds at least 8 first
returns/m² and at 0.5 m below that, then pit-filled, without the smoothing
that the baseline applies below 8 first returns/m². The raster is taken from
the lasR call that also returns the baseline's tree tops for it. The package
reads the raster's layer by the name `Z`, so the driver gives it that name.

One raster per clip. The lidaRtRee arm showed that a comparison with the
declared, smoothed baseline below native density mostly measures the
baseline's smoothing. The primary comparison here is therefore with the
baseline on the same raster.

## Configurations

`get_TREETOPS()` runs once per clip with `min_H = 2` and
`level_increment = 0.2`. Four configurations of `finalize_TREETOPS()` are
fixed here and are all computed from that one set of markers.

| Label | `distance` | `min_H` | Role |
| --- | --- | --- | --- |
| `treetops` | 5 m | 2 m | Primary: the README's distance and the benchmark's height cutoff |
| `treetops_hmin5` | 5 m | 5 m | Both values of the README's example |
| `treetops_d25` | 2.5 m | 2 m | Half the baseline's widest window (5 m) |
| `treetops_d15` | 1.5 m | 2 m | Half the baseline's narrowest window (3 m) |

- **The cutoff.** 2 m is the primary because every classical detector of the
  benchmark uses it
  ([configuration provenance](configuration-provenance.md)). The README's
  example uses 5 m. `treetops_hmin5` filters the markers of the 2 m run at
  5 m; that is not the same as calling `get_TREETOPS()` with `min_H = 5`,
  whose levels start 3 m higher. The smoke test compares the two on its
  clips, and the results page reports what it finds.
- **The distance.** 5 m is the primary because it is the only value the
  package publishes. `distance` is a minimum spacing between tree tops, and
  the baseline's window, 3 to 5 m wide, allows tops 1.5 to 2.5 m apart, so
  5 m is expected to miss trees in dense stands. The two other distances are
  the ends of that range. They are fixed here from the baseline's window and
  not chosen from scores, and every table of the primary is given for them.
- **The level increment** is the README's 0.2 m. It is not raised to make
  the run cheaper.

No other setting, filter or canopy model is part of this trial.

## Cost: the step before any score

A smoke test runs first and reads no field stem. On two plots (SOAP_009 and
WREF_071), at native density and at the 1 point/m² rung, it records the size
and highest value of the raster, the wall time of `get_TREETOPS()` on one
thread, the number of markers and of levels with markers, the number of tops
each configuration keeps, and the baseline's stored apex count for the same
cells. A call is stopped at 45 minutes and counted as 45 minutes.

From the mean native time and the mean thinned time, the wall time of a run
is estimated as the plots times the levels times those means, divided by
five parallel jobs. The estimate decides what is run:

- **Full ladder** (native density and the five thinned levels) when its
  estimate is at most 36 hours.
- **Thinned levels only**, where the raster is 0.5 m, when the full ladder
  is over 36 hours and the thinned levels alone are within it. These are the
  levels the detector is described for.
- **No run** otherwise. The trial then ends as a no-go on cost, and the
  results page records the timings.

In a run, a call that passes 60 minutes is stopped and recorded as a failed
cell. If more than 5% of the cells fail on time, the run stops and the trial
ends as a no-go on cost.

## Data and scoring

- **Clips.** The sealed 2021 root (native density and the 8, 4, 2 and 1
  points/m² rungs) and the QL2 rung's own sealed root (3.2 points/m²), read
  through `frozen_scope()` and `frozen_clip()`. Nothing is written to either
  root or to the paper's job directories.
- **Population.** `adopted`: 106 plots and 2,525 live mapped stems of at
  least 10 cm diameter at the five sites.
- **Comparators.** CHM-VWF with its smoothing off, the sensitivity row of the
  [baseline smoothing study](../results/baseline-smoothing-sensitivity-results.md),
  which searches the same raster; CHM-VWF as declared and stock `multichm`,
  from the paper's job directories; and the primary configuration of the
  [lidaRtRee arm](../results/lidartree-arm-results.md), which received the
  same raster. None is re-run.
- **Matching.** The benchmark's matcher unchanged: greedy one-to-one within
  4 m with the height gate, scored on the nominal plot core.
- **Pooling.** Summed counts, never averaged rates, on the plots every
  compared run scored. Intervals are the master tables' paired plot
  bootstrap: 1,000 draws, plots resampled within site, one set of resamples
  for every run, level and metric.
- **Chance agreement.** The null of the paper: 200 toroidal shifts of each
  cell's detections, at 4 m and 2 m, the same shifts for every run.
  Corrected F1 is (F1 − null F1) / (1 − null F1).
- **Censused subplots.** The four configurations are also scored inside the
  censused subplot interiors of the headline census declaration, beside the
  comparators' scores there. No chance null is computed there.
- **Failures.** A call that raises an error or passes the time limit is
  recorded with its message, and its cell is left out for every run
  compared. A call that returns no marker is a result with no detection.
- **Stored markers.** Every cell's markers are stored before the
  configurations are applied, so that each configuration can be derived
  again without the long call.

## Comparisons

The primary comparison is `treetops` minus CHM-VWF with its smoothing off in
F1, on five sites, at each density level that is run. A difference is read
as follows.

- **TREETOPS scores higher** where the interval of the difference lies above
  zero.
- **TREETOPS scores lower** where the interval lies below zero.
- **No measurable difference** where the interval includes zero.

The 95% intervals are not adjusted for the number of levels. Beside them the
results give intervals adjusted for that number (Bonferroni, from 20,000
resamples of the same kind) and the reading under them.

Secondary, reported for context and not as tests:

- the same differences in recall, precision, detection count and corrected
  F1 (4 m and 2 m);
- `treetops` against CHM-VWF as declared, against stock `multichm` and
  against the lidaRtRee arm's primary configuration;
- the other three configurations against the same comparators, and against
  the primary configuration;
- California and Washington separately, and each site;
- recall by crown class;
- the recall of the detections beside the recall of their shifted copies;
- the censused-subplot scores;
- the share of detections below 5 m, and the time a call takes, by level and
  by site.

## Checks before any result is read

1. **The raster is the baseline's.** The baseline tops returned by the lasR
   call that made each raster must repeat the unsmoothed baseline's cells:
   equal reference and true-positive counts, and detections and matched
   detections within one per cell (lasR's canopy model moves by one tree top
   in a few cells from run to run).
2. **The QL2 runs read the same native clips**, where native density is run:
   the native cells of the QL2 job directory must repeat the main run's
   baseline tops, to the same tolerance.
3. **One sealed root per comparison.** Every detection directory read
   carries its root's stamp.
4. **Equal support.** Every compared run scored the same plots with the same
   reference counts at each level; the analysis stops otherwise.
5. **The configurations are consistent.** In every cell, each top of
   `treetops_hmin5` is a top of `treetops`, each top of `treetops` is a top
   of `treetops_d25`, and each top of `treetops_d25` is a top of
   `treetops_d15`.
6. **The package is the pinned one.** Every result row carries the SHA-256
   of the installed source file, and the analysis stops on any other.

## Repeatability

The package's code draws no random number, so its result depends on the
raster alone. lasR's canopy model is not identical from run to run on a few
clips. If the run takes less than 12 hours, the whole detection is repeated
once and compared on the detections and on the scores; otherwise the repeat
covers the two smallest sites, and the results page says so.

## What was looked at before this page was written

The package's source, README and licence at the pinned commit were read in
full, and the paper's abstract and citation were read from the publisher's
metadata. The README gives its authors' timings on the mixed-conifer example
of the lidR package at 0.5 m: about 13.5 minutes for `get_TREETOPS()`, 12.5
minutes for the optimised function and 3 minutes for its parallel option on
four cores.

The package had not been installed or run on the benchmark machine when this
page was committed. No clip had been given to it, and no score of TREETOPS
against field stems existed.

## Outputs

Job directories under `<work>/treetops_runs/`, none of them inside the
paper's: `treetops` on the 2021 root and `treetops_ql2` on the QL2 root, each
holding the stored markers and the four configurations. The analysis pools
them into `<work>/treetops_runs/analysis/`.

## Amendment 1, 8 December 2026: the five thinned levels only

Made after the cost step and before any score. No field stem had been read
into a score of TREETOPS when it was committed. The timings it rests on are
recorded on the [results page](../results/treetops-trial-results.md).

- **The time rule alone would run the full ladder.** The mean native time is
  (90 s + 2,700 s) / 2 = 1,395 s and the mean thinned time (70 s + 622 s) / 2
  = 346 s, so the estimate is (106 × 1,395 s + 530 × 346 s) / 5 = 18.4 hours,
  within 36 hours. The 2,700 s (45 minutes) is this protocol's convention for
  a stopped call. The call it stands for, at native density on the tower plot
  WREF_071, was in fact stopped by hand at about 21 minutes, for memory.
- **The time rule did not foresee memory.** That native call works on a
  0.25 m raster of 361 × 361 cells. It held more than 10 GB of resident
  memory without finishing, and its memory was still growing when it was
  stopped. Five such calls in parallel cannot run on the benchmark machine,
  which has 64 GB of memory. The largest thinned-level call measured, the same
  plot at 8 points/m² on a 0.5 m raster, peaked at 2.2 GB.
- **The run is therefore the protocol's second tier:** the five thinned
  levels (8, 4, 3.2, 2 and 1 points/m²), where every raster is 0.5 m.
  Native density is not run at any plot, not even where its raster is 0.5 m,
  so that every level that is run is complete. It is recorded as not runnable
  on this machine's memory. The estimate for the five thinned levels is
  530 × 346 s / 5 = 10.2 hours.
- **Limits.** Every call runs in its own process under the protocol's
  60-minute limit and under a new address-space limit of 8 GB. A call that
  reaches either limit is a failed cell, recorded with the limit it reached.
  The rule that stops the run when more than 5% of the cells fail applies to
  both limits together.
- **Comparisons.** The primary comparison and its adjusted intervals are over
  the five levels that are run.
- **Repeat.** As declared: the whole detection is repeated once if the run
  takes less than 12 hours.

Nothing else in this protocol changes.

## Amendment 2, 8 December 2026: two defects of the final filter

Made after the detection run had started and before any score was read. The
run scores each cell as it finishes, but no score had been opened, tabulated
or compared when this amendment was committed.

Writing the run's wrapper around `finalize_TREETOPS()` showed two defects of
that function which this protocol did not foresee:

- when no two markers lie within `distance` of each other, the function
  keeps no marker at all. It removes the lower-ranked marker of every close
  pair by a negative index, and an empty negative index removes every row;
- when its result is empty, for that reason or because no kept marker
  reaches `min_H`, it stops with an error and returns no table.

What follows from them:

- **The four declared configurations keep the package as published.** In a
  cell where the function keeps nothing, that configuration has no
  detection, as this protocol already says of a call that returns nothing.
  The wrapper replays the function's steps to tell such a cell from any
  other error, which remains a failure. The results give, for each level
  and configuration, the number of cells in which each defect applied.
- **A repaired filter is reported beside each configuration as a
  sensitivity.** It takes the same steps on the same stored markers, except
  that an empty set of close pairs removes nothing and an empty result is
  an empty table. It can differ from the declared configuration only in the
  cells where the first defect applied. For each configuration the results
  give its pooled precision, recall and F1 at each level and its paired
  difference from the declared configuration, on the same resamples. It has
  no chance null of its own and enters no other comparison.
- **The primary comparison is unchanged:** the declared `treetops` against
  CHM-VWF with its smoothing off.

Nothing else in this protocol changes.

## Amendment 3, 8 December 2026: the run stopped and resumed, two at a time

Made while the detection run was in progress and before any score was read.

- **What happened.** At 13:14 (+04:00), after 160 of the 530 cells, the run
  was stopped by its documented method, a signal to its process group.
  Another service had returned to the machine shortly before 13:00 and left
  8 GB of memory available. The first tower plot of ABBY had just finished:
  its four cells in the 2021 root peaked at 3.6 to 6.9 GB of resident
  memory, against at most 3.6 GB in the 156 cells before them. Five such
  calls in parallel would not have fitted.
- **What was lost.** The five calls in flight, cells of ABBY_062 and
  ABBY_063, were stopped with the run. They had written no record and start
  again from the beginning. No stored cell was changed or removed.
- **How it resumed.** At 13:14:41 the same command resumed the run with two
  calls at a time and with the runner's free-memory floor raised from 6,144
  to 12,000 MB: a new cell starts only when that much memory is available.
  A watchdog stops the run if available memory stays under 2.5 GB; a run
  stopped that way is resumed in the same way, and the results page records
  each stop.
- **Later parts of the run.** The number of calls in parallel may be raised
  again for the plots with a 20 m core, once the tower plots are done and
  if their measured peaks allow. The results page gives the parallelism of
  each part of the run.
- **What this changes.** No detection and no score: each call depends on
  its raster alone. The recorded time of a call depends on the load of the
  machine, so the results page gives the times together with the number of
  calls that ran in parallel. The limits of Amendment 1 are unchanged: a
  call that reaches 8 GB of address space or 60 minutes is a failed cell.
- **The repeat.** At five in parallel the run was on course for about ten
  hours. At two it will take more than the 12 hours of the Repeatability
  section, whose rule is applied as written: the repeat covers the two
  smallest sites. They are SJER and SOAP, the two sites with the fewest
  plots (6 and 18).

Nothing else in this protocol changes.
