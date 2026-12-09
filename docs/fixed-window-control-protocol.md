# Fixed-window control of the CHM-VWF baseline: protocol

Declared on 7 December 2026, before the control was run on any NEON plot. The
[results](../results/fixed-window-control-results.md) follow this page; any
analysis added after the first score is labelled as such there.

## Question

The benchmark's baseline, CHM-VWF, finds local maxima of a canopy height model
inside a window that widens with height: 0.1 h + 3 m, clamped to 3–5 m
([configuration provenance](configuration-provenance.md)). The window was
taken from the literature and never compared with a constant one on the
benchmark's plots. This control asks how much the variable window earns: does
a fixed window score lower, the same or higher against the same field stems?

The control is post hoc and outside the paper's twelve arms. It changes no
table of the paper, and the declared baseline stays the baseline: a window
chosen after the five-site results are known would be tuned on the test set.

## The control

CHM-VWF's own pipeline with one change. The canopy model, the smoothing rule
and the height cutoff are the baseline's: a lasR triangulation of first
returns, rasterized at 0.25 m where the clip holds at least 8 first
returns/m² and at 0.5 m below that, pit-filled, smoothed below the smoothing
threshold with a circular moving mean 3 m across, and searched for local
maxima at least 2 m high. Only the window differs: one constant diameter in
place of the height-dependent one. lasR's window is circular and its `ws`
argument is the diameter, for a number as for a function.

Three windows, fixed here:

| Window | Role | Why this value |
| --- | --- | --- |
| 2.5 m | Primary control | The value the benchmark's methods survey of 16 November 2026 proposed for this control, taken from its reading of a published comparison on stem-mapped mixed-conifer plots in Idaho ([Sparks et al. 2022](https://doi.org/10.3390/rs14143480)); smaller than any window the variable rule uses |
| 3 m | Bracket | The smallest window the variable rule uses (its value at ground level) |
| 5 m | Bracket | The largest window the variable rule uses (reached at 20 m height and kept above it) |

The brackets separate two things the primary control changes at once: the
window's size and whether it varies with height. Between them they span every
window the variable rule can produce, and above 20 m the 5 m bracket applies
the same window as the baseline.

Each window runs twice, as the baseline does in the paper: with the declared
smoothing rule (smoothing below 8 first returns/m²) and with the smoothing
off, the sensitivity row of the
[baseline smoothing study](../results/baseline-smoothing-sensitivity-results.md).
That gives six control runs, each compared with the variable window under the
same smoothing setting.

No other window, canopy model or smoothing setting is part of this study. The
publisher's site refused automated access when this page was written, so the
Idaho comparison's window and scores were not re-checked against the paper:
the 2.5 m value stands as the survey gave it, and no score from that paper is
quoted here or in the results.

## Data and scoring

- **Clips.** The sealed 2021 root (native density and the 8, 4, 2 and 1
  points/m² rungs) and the QL2 rung's own sealed root (3.2 points/m²), read
  through `frozen_scope()` and `frozen_clip()`. Nothing is written to either
  root or to the paper's job directories.
- **Population.** `adopted`: 106 plots and 2,525 live mapped stems of at least
  10 cm diameter at the five sites.
- **Runs.** `detect_lidrplugins_sweep.R ARMS=chm_vwf WS_FIXED=<m>
  [SMOOTH_BELOW=0] CORES=1`, one job directory per window, smoothing setting
  and root, with the paper's ground truth and plot centroids linked.
- **Matching.** The benchmark's matcher unchanged: greedy one-to-one within
  4 m with the height gate, scored on the nominal plot core.
- **Pooling.** Summed counts, never averaged rates, on the plots every
  compared run scored. Intervals are the master tables' paired plot bootstrap:
  1,000 draws, plots resampled within site, one set of resamples for every
  run, level and metric.
- **Chance agreement.** The null of the paper: 200 toroidal shifts of each
  cell's detections, at 4 m and 2 m, the same shifts for every run. Corrected
  F1 is (F1 − null F1) / (1 − null F1).
- **Censused subplots.** The primary control and both variable-window
  baselines are also scored inside the censused subplot interiors of the
  headline census declaration, where a detection outside the mapped reference
  does not count as commission. No chance null is computed there.

## Comparisons

The primary comparison is the 2.5 m control minus the variable window in F1,
on five sites, at each of the six density levels and under each smoothing
setting: twelve paired differences. A difference is read as follows.

- **The variable window earns F1** where the interval of the difference lies
  below zero.
- **The variable window costs F1** where the interval lies above zero.
- **No measurable difference** where the interval includes zero.

The intervals are not adjusted for the twelve comparisons.

Secondary, reported for context and not as tests:

- the same differences in recall, precision, detection count and corrected F1
  (4 m and 2 m);
- the 3 m and 5 m brackets against the variable window;
- California and Washington separately, because the settings were developed in
  California;
- recall by crown class;
- the censused-subplot scores of the primary control.

## Checks before any result is read

1. **The driver is unchanged for the paper's arms.** Re-running the variable
   window through the modified driver must repeat the paper's CHM-VWF cells
   and the unsmoothed baseline's cells: equal reference and true-positive
   counts, and detections and matched detections within one per cell (lasR's
   canopy-model maxima move by one tree top in a few cells from run to run).
2. **The QL2 runs read the same native clips.** The native cells of each QL2
   job directory must repeat the main run's, to the same tolerance.
3. **One sealed root per comparison.** Every detection directory read carries
   its root's stamp.
4. **Equal support.** Every compared run scored the same plots at each level;
   the analysis stops otherwise.

## Detectors proposed with this control and not run

The control was proposed together with two detectors of the lidRplugins
package that the benchmark has never run, `LayerStacking()` and `lmfx()`.
Neither executes with the packages the benchmark pins (lidRplugins 0.4.0 at
`567592a`, installed without its retired dependencies, and lidR 4.3.2):

- `LayerStacking()` stops for want of the `rgeos` package, which is no longer
  on CRAN.
- `lmfx()` stops with "object not a >= 2-column array": it builds its output
  through an interface that lidR 4 no longer provides.

Running them would mean building a retired dependency for one and
re-implementing the other, and a re-implementation would no longer be the
package's detector. Both are recorded as not runnable;
`probe_lidrplugins_detectors.R` repeats the two calls on frozen clips and
writes the outcome of each.

## Outputs

Job directories under `<work>/fixed_window_runs/`, none of them inside the
paper's: `ws2.5`, `ws3` and `ws5` with the declared smoothing rule, the same
names with `_nosmooth`, each with a `_ql2` twin on the QL2 root, and
`variable` runs for the first check. `fixed_window_control.R` pools them into
`<work>/fixed_window_runs/analysis/`.
