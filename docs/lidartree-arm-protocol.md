# lidaRtRee treetop detection on the frozen density ladder: protocol

Declared on 7 December 2026, before lidaRtRee was scored on any NEON plot. The
[results](../results/lidartree-arm-results.md) follow this page; any analysis
added after the first score is labelled as such there.

## Question

`lidaRtRee::tree_detection()` picks tree tops from a canopy height model by
their dominance: a local maximum is kept when no higher cell lies within a
distance proportional to its height. The benchmark's baseline, CHM-VWF, keeps
the maxima of a window that widens with height but never drops below 3 m.
Given the same canopy model, how does lidaRtRee score against the same field
stems, across the benchmark's six density levels?

The arm is post hoc and outside the paper's twelve arms. It changes no table
of the paper. Its settings are fixed here and are not tuned on the benchmark's
plots.

## The detector

- **Package.** lidaRtRee 4.0.9 from CRAN (source archive SHA-256
  `241a8e3f7ac384cbaba35d03d37d6f129d7444aa0a3f0220cd108e08eedd0836`), with
  imager 1.0.8 for the image operations. The package describes its tree
  detection as method 1 of the benchmark of
  [Eysn et al. 2015](https://doi.org/10.3390/f6051721).
- **Call.** `tree_detection(<canopy model>, hmin = 2)` on a raster, every
  other argument at the package's default.
- **What the call does**, read from the package's source:
    1. cells without a value are set to 0;
    2. a morphological closing with a disk 5 cells wide (`nl_filter`,
       `nl_size`);
    3. a Gaussian filter with a standard deviation of 0.3 m (`sigma`);
    4. on the smoothed image, each cell's dominance radius: one cell more
       than the half-width of the largest square window in which it is the
       highest cell, with half-widths tested up to 5.5 m (`max.width` =
       11 m). Before the test a small random noise is added to break ties
       between equal cells (`jitter`);
    5. a maximum is kept when its dominance radius is at least 0.05 times its
       height in the closed image (`dmin` = 0, `dprop` = 0.05);
    6. a watershed grows one segment from each kept maximum. A maximum is
       dropped when its segment does not reach `hmin` in the closed image,
       or when its own cell lies below 2 m or below 0.3 times its segment's
       highest cell (`min.value`, `prop`).
- **Units.** The closing is sized in cells, the Gaussian filter and the
  dominance test in metres. The disk is therefore 1.25 m wide on a 0.25 m
  raster and 2.5 m wide on a 0.5 m raster. The package's documentation works
  on a 0.5 m raster.
- **Coordinates and heights.** A treetop is the centre of its cell. Its
  height is the package's `h`, the value of the closed image at that cell.
- **Random numbers.** The noise of step 4 and the segment labels of step 6
  are drawn from R's generator. Each call is seeded with
  `seed_for(site, plot, rung)`, the same seed for every configuration of a
  cell.

## The canopy model

The baseline's own: a lasR triangulation of first returns, rasterized at
0.25 m where the clip holds at least 8 first returns/m² and at 0.5 m below
that, then pit-filled. The raster is taken from the lasR call that also
returns the baseline's tree tops for it, so that the first check below can
compare those tops with the paper's.

Below 8 first returns/m² the baseline smooths its raster with a circular
moving mean 3 m across before it searches for maxima. That smoothing is the
baseline's step before detection, and lidaRtRee has its own (steps 2 and 3).
The primary configuration therefore receives the pit-filled raster without
the baseline's smoothing. A second configuration receives the raster with it.

## Configurations

Four, fixed here. Each differs from the primary in one respect.

| Label | Canopy model | `hmin` | Role |
| --- | --- | --- | --- |
| `lidartree` | Pit-filled, at the benchmark's resolution | 2 m | Primary |
| `lidartree_hmin5` | As the primary | 5 m, the package's default | The package with every argument at its default |
| `lidartree_smoothed` | With the baseline's smoothing below 8 first returns/m² | 2 m | The raster the declared baseline searches |
| `lidartree_res05` | Pit-filled, at 0.5 m at every density | 2 m | The resolution of the package's documentation |

`hmin` = 2 m is the primary because every classical detector of the benchmark
uses a 2 m height cutoff ([configuration provenance](configuration-provenance.md)).
The package's default is 5 m. With a dominance radius proportional to height
and no minimum (`dmin` = 0), the cutoff decides how much low vegetation is
reported as trees, so the 5 m configuration is given every table the primary
is given.

`lidartree_smoothed` differs from the primary only in cells below 8 first
returns/m², and `lidartree_res05` only in cells at or above it. Where a
configuration's raster is the primary's, its tops are the primary's.

No other setting, filter or canopy model is part of this study.

## Data and scoring

- **Clips.** The sealed 2021 root (native density and the 8, 4, 2 and 1
  points/m² rungs) and the QL2 rung's own sealed root (3.2 points/m²), read
  through `frozen_scope()` and `frozen_clip()`. Nothing is written to either
  root or to the paper's job directories.
- **Population.** `adopted`: 106 plots and 2,525 live mapped stems of at least
  10 cm diameter at the five sites.
- **Comparators.** CHM-VWF as declared and stock `multichm`, read from the
  paper's job directories and not re-run; CHM-VWF with its smoothing off, the
  sensitivity row of the
  [baseline smoothing study](../results/baseline-smoothing-sensitivity-results.md),
  because it searches the raster the primary configuration receives.
- **Matching.** The benchmark's matcher unchanged: greedy one-to-one within
  4 m with the height gate, scored on the nominal plot core.
- **Pooling.** Summed counts, never averaged rates, on the plots every
  compared run scored. Intervals are the master tables' paired plot bootstrap:
  1,000 draws, plots resampled within site, one set of resamples for every
  run, level and metric.
- **Chance agreement.** The null of the paper: 200 toroidal shifts of each
  cell's detections, at 4 m and 2 m, the same shifts for every run. Corrected
  F1 is (F1 − null F1) / (1 − null F1).
- **Censused subplots.** The four configurations are also scored inside the
  censused subplot interiors of the headline census declaration, beside the
  comparators' scores there. No chance null is computed there.
- **Failures.** A call that raises an error is recorded with its message, and
  its cell is left out for every run compared. A call that returns no treetop
  is a result with no detection.

## Comparisons

The primary comparison is `lidartree` minus CHM-VWF as declared in F1, on
five sites, at each of the six density levels: six paired differences. A
difference is read as follows.

- **lidaRtRee scores higher** where the interval of the difference lies above
  zero.
- **lidaRtRee scores lower** where the interval lies below zero.
- **No measurable difference** where the interval includes zero.

The 95% intervals are not adjusted for the six comparisons. Beside them the
results give intervals adjusted for six (Bonferroni, from 20,000 resamples of
the same kind) and the reading under them.

Secondary, reported for context and not as tests:

- the same differences in recall, precision, detection count and corrected F1
  (4 m and 2 m);
- `lidartree` against stock `multichm` and against CHM-VWF with its smoothing
  off;
- the other three configurations against the same comparators, and against
  the primary configuration;
- California and Washington separately, and each site;
- recall by crown class;
- the recall of the detections beside the recall of their shifted copies;
- the censused-subplot scores;
- the share of detections below 5 m, and the time a call takes.

## Checks before any result is read

1. **The raster is the baseline's.** The baseline tops returned by the lasR
   call that made each raster must repeat the paper's cells: CHM-VWF as
   declared for the raster with the smoothing rule, and the unsmoothed
   baseline for the pit-filled raster. Equal reference and true-positive
   counts, and detections and matched detections within one per cell (lasR's
   canopy model moves by one tree top in a few cells from run to run).
2. **The QL2 runs read the same native clips.** The native cells of the QL2
   job directory must repeat the main run's baseline tops, to the same
   tolerance.
3. **One sealed root per comparison.** Every detection directory read carries
   its root's stamp.
4. **Equal support.** Every compared run scored the same plots with the same
   reference counts at each level; the analysis stops otherwise.
5. **The configurations are consistent.** In every cell, each apex of
   `lidartree_hmin5` is an apex of `lidartree`; `lidartree_smoothed` equals
   `lidartree` at or above 8 first returns/m², and `lidartree_res05` equals
   it below.

## Repeatability

lasR's canopy model is not identical from run to run on a few clips, and the
package's tie-breaking noise depends on the seed. Two further runs measure
both, on the detections alone and on the scores: the whole detection repeated
with the same seeds, and repeated with other seeds (`seed_for(site, plot,
rung, salt = 1)`). The tables come from the first run.

## What was looked at before this page was written

Three smoke tests ran `tree_detection()` on frozen clips without reading a
field stem into a score: ten clips of five plots, then 40 cells of 21 plots
at three sites, then three clips four times each. They looked at the raster
handed over (size, share of empty cells, distance from the plot core to the
raster's edge), the number, heights and dominance radii of the tops, the time
of a call, whether a seed repeats a result, and the number of apexes the
baseline had stored for the same cells. Three observations from them bear on
the choices above:

- at one SOAP plot at native density, 68 of the primary configuration's 105
  tops were below 5 m, where the declared baseline had stored 19 apexes in
  all. The 2 m cutoff was kept as the primary for the reason given above, and
  with this count known;
- another seed changed the apex set in 2 of 40 cells;
- on one SJER clip, repeated lasR calls returned canopy models that differ in
  about 20 to 50 cells, by up to 3 m.

No score of lidaRtRee against field stems existed when this page was
committed.

## Outputs

Job directories under `<work>/lidartree_runs/`, none of them inside the
paper's: `lidartree` on the 2021 root and `lidartree_ql2` on the QL2 root,
each holding the four configurations. `analyze_lidartree.R` pools them into
`<work>/lidartree_runs/analysis/`.
