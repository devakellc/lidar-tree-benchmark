# lidaRtRee treetop detection on the frozen density ladder

Run on 7 December 2026 on the frozen five-site `adopted` population (106
plots, 2,525 stems), under a [protocol](../docs/lidartree-arm-protocol.md)
fixed before the arm was scored. `lidaRtRee::tree_detection()` picks tree tops
from a canopy height model by their dominance: a local maximum is kept when no
higher cell lies within a distance proportional to its height. Here it is
given the canopy model of the benchmark's baseline, CHM-VWF, and scored
against the same field stems at the benchmark's six density levels.

Throughout, "lidaRtRee" means `tree_detection()` with a 2 m height cutoff on
the baseline's raster. That is not the package as shipped: its default cutoff
is 5 m, which ran as a second configuration, and its own path from a point
cloud to a raster was not run.

The arm is post hoc and outside the paper's twelve arms. It changes no table
of the paper, and its settings were fixed in the protocol, not tuned on the
benchmark's plots. Analyses added after the first score are labelled where
they appear.

Four terms recur. The *declared baseline* is CHM-VWF as the paper runs it:
below 8 first returns/m² it smooths its raster before it looks for maxima.
The *unsmoothed baseline* is the same detector with that smoothing off, a
sensitivity row of an earlier study. The *thinned levels* are the five
density levels below native density. A score *corrected for chance* is
(F1 − null F1) / (1 − null F1), where the null F1 is the score of randomly
shifted copies of the detections. Scores are at a 4 m matching radius unless
the 2 m radius is named; a 2 m or 5 m *cutoff* is a height threshold, not a
radius. A difference is the first-named run minus the second.

## Summary

Only the first point is the protocol's test. The others are secondary
analyses, reported for context with intervals that are not adjusted for
their number.

- **The primary comparison: lidaRtRee (2 m cutoff, the baseline's raster)
  scores higher than the declared baseline at every level, by 0.019 F1 at
  native density and by 0.064 to 0.077 below it.** It scores 0.470 against
  0.450 at native density (+0.019 [+0.004, +0.035]). Adjusted for the six
  comparisons the native-density interval includes zero ([−0.000, +0.041]);
  the five others stay above it.
  The comparison is not one of detection rules alone. Below native density
  the two do not search the same raster, and an earlier study had already put
  the cost of the baseline's smoothing at 0.057 to 0.068 F1 there, so a
  difference of about that size was to be expected if the two rules did
  equally well on the same raster.
- **On the same raster the two detection rules differ by about 0.01 F1 below
  native density.** Against the unsmoothed baseline, which searches the raster
  lidaRtRee received, lidaRtRee is 0.005 to 0.011 higher on the thinned
  levels with as many detections; three of the five intervals lie above zero,
  and corrected for chance at 4 m none does. Given the baseline's smoothed
  raster instead, lidaRtRee is 0.003 to 0.009 above the declared baseline,
  again with three of five intervals above zero, and 0.055 to 0.070 below its
  own run on the unsmoothed raster. What the smoothing costs the two
  detectors is not measurably different (added after the first score).
- **At native density lidaRtRee makes 1.28 times the unsmoothed baseline's
  detections and scores 0.016 F1 higher** (+0.016 [+0.002, +0.032]): recall
  rises by 0.088 and precision falls by 0.029. Corrected for chance the
  difference is +0.014 [−0.000, +0.029] at 4 m.
- **The package's default 5 m cutoff scores 0.008 to 0.026 F1 higher than the
  2 m cutoff, and part of its lead over detectors that keep tops down to 2 m
  is the cutoff.** On the same raster the 5 m configuration leads the
  unsmoothed baseline by 0.042 F1 at native density and by 0.014 to 0.024
  below it, each interval above zero; corrected for chance at 4 m the lead is
  0.035 and 0.007 to 0.018, above zero on five of the six levels. With the
  baseline's own apexes below 5 m dropped too (added after the first score,
  without a chance null), the raw lead is 0.022 at native density (+0.022
  [+0.008, +0.038]) and 0.003 to 0.007 below it, each of those five intervals
  including zero. Against the declared baseline the cutoff changes little
  below native density: the lead there is 0.072 to 0.092 as run and 0.073 to
  0.090 with one cutoff for both.
- **Against stock `multichm` the five-site F1 is not measurably different at
  any level, and corrected for chance lidaRtRee is 0.028 to 0.046 higher at
  4 m, each interval above zero.** In raw F1 the regions disagree: lidaRtRee
  is 0.024 to 0.059 lower in California, with five of the six intervals below
  zero, and 0.029 to 0.048 higher in Washington, with all six above it. It
  finds fewer understory stems (recall lower by 0.10 to 0.17) and is more
  precise on the thinned levels (by 0.051 to 0.068). Inside the censused
  subplots its F1 is higher on three of the six levels.
- **The lead over the declared baseline is larger in Washington.** There it
  is 0.081 to 0.093 F1 on the thinned levels; in California the estimates are
  +0.002 to +0.036 and every interval includes zero. On the same raster
  neither region shows more than 0.018, so most of the regional difference in
  these estimates lies in what the baseline's smoothing costs. The two
  regions were not contrasted directly.
- **Every check passed and no call failed.** The baseline tops of the lasR
  calls that made the rasters have the paper's scored counts in all 1,484
  cells. No call raised an error or a warning, and none returned no treetop.
  A repeat of the whole detection gave every configuration the same scored
  counts in every cell, and other seeds changed no pooled F1 at three
  decimals.
- **The median wall time of a plot is 3.6 s against the baseline's 2.9 s** on
  the nine plots of the compute-cost study, with R's start included. A
  `tree_detection()` call itself takes a median 0.38 s at native density.

Read beside the [fixed-window control](fixed-window-control-results.md) of
the same baseline, a comparison across two studies that was added after the
first score and is not a test: there a change of window moved raw F1 by 0.03
at most; here another detection rule on the same raster, with the same
height cutoff, moves it by 0.003 to 0.022 on the nominal plot cores, over the
two same-raster pairs at the 2 m cutoff and the 5 m configuration against
the unsmoothed baseline cut at 5 m; and in both studies the baseline's
smoothing costs the baseline 0.057 to 0.068 on the thinned levels. Part of
that last figure is chance agreement: corrected for chance at 4 m the
baseline gains 0.020 to 0.037 from switching its smoothing off
([baseline smoothing study](baseline-smoothing-sensitivity-results.md)).

## The detector

lidaRtRee 4.0.9 from CRAN, with imager 1.0.8 for the image operations. The
package describes its tree detection as method 1 of the benchmark of
[Eysn et al. 2015](https://doi.org/10.3390/f6051721). The call is
`tree_detection(<canopy model>, hmin = 2)` with every other argument at the
package's default. Read from the package's source, it does this:

1. cells without a value are set to 0;
2. a morphological closing with a disk 5 cells wide;
3. a Gaussian filter with a standard deviation of 0.3 m;
4. on the smoothed image, each cell's dominance radius: one cell more than the
   half-width of the largest square window in which it is the highest cell,
   with half-widths tested up to 5.5 m. A small random noise is added first to
   break ties between equal cells;
5. a maximum is kept when its dominance radius is at least 0.05 times its
   height in the closed image;
6. a watershed grows one segment from each kept maximum. A maximum is dropped
   when its segment does not reach `hmin` in the closed image, or when its own
   cell lies below 2 m or below 0.3 times its segment's highest cell.

Steps 2 and 3 are the smoothing the package adds to any raster it receives.
The closing is sized in cells and the Gaussian filter in metres, so the disk
is 1.25 m wide on a 0.25 m raster and 2.5 m wide on a 0.5 m raster; the
package's [tree detection article](https://lidar.pages-forge.inrae.fr/lidaRtRee/articles/tree.detection.html)
works on a 0.5 m raster.

Step 5 amounts to a square window that widens with height from a floor of
one cell to each side. Every maximum of its 3 × 3 neighbourhood is kept up
to a height of 20 m on a 0.5 m raster and of 10 m on a 0.25 m raster. For a
20 m tree the window is 1.5 m across on a 0.5 m raster and 1.75 m on a 0.25 m
raster, where the baseline's circular window is 5 m across.

A treetop is the centre of its cell, and its height is the package's `h`, the
value of the closed image at that cell. Because step 6 tests the segment and
not the top, a top of the 5 m configuration can itself lie below 5 m: 25 of
its 2,949 detections in the plot cores at native density do.

The noise of step 4 and the segment labels of step 6 come from R's random
number generator. Every call is seeded with `seed_for(site, plot, rung)`, the
same seed for each configuration of a cell.

## The canopy model and the configurations

The canopy model is the baseline's own: a lasR triangulation of first
returns, rasterized at 0.25 m where the clip holds at least 8 first
returns/m² and at 0.5 m below that, then pit-filled. Each raster is taken
from the lasR call that also returns the baseline's tree tops for it, and the
first check below compares those tops with the paper's.

Below 8 first returns/m² the baseline smooths its raster with a circular
moving mean 3 m across before it searches for maxima. lidaRtRee has its own
smoothing, so the primary configuration receives the pit-filled raster
without the baseline's. "Unsmoothed" in this report always means without that
moving mean; lidaRtRee applies its own closing and Gaussian filter to
whichever raster it receives. Four configurations were fixed in the protocol,
each differing from the primary in one respect:

| Label | Name in the tables | Canopy model | `hmin` |
| --- | --- | --- | --- |
| `lidartree` | lidaRtRee | Pit-filled, at the benchmark's resolution | 2 m |
| `lidartree_hmin5` | lidaRtRee, 5 m cutoff | As the primary | 5 m, the package's default |
| `lidartree_smoothed` | lidaRtRee, smoothed raster | With the baseline's smoothing below 8 first returns/m² | 2 m |
| `lidartree_res05` | lidaRtRee, 0.5 m raster | Pit-filled, at 0.5 m at every density | 2 m |

The 2 m cutoff is the primary because every classical detector of the
benchmark uses one
([configuration provenance](../docs/configuration-provenance.md)). It was
chosen with one thing known. Before the protocol was written, smoke tests ran
the call on frozen clips without reading a field stem into a score, and at
one SOAP plot at native density 68 of the 105 tops of the 2 m call were below
5 m, where the declared baseline had stored 19 apexes in all. The protocol
records this, and it gave the 5 m default every table the primary has.

The smoothed-raster configuration differs from the primary only in cells
below 8 first returns/m²: every cell of the thinned levels and 18 plots at
native density. The 0.5 m configuration differs only in the other 88
native-density cells. Where a configuration's raster is the primary's, its
tops are the primary's, so the tables print the 0.5 m configuration at native
density only: below it every one of its rows equals the primary's.

Three comparators, read from the paper's job directories and not re-run:
CHM-VWF as declared, stock `multichm`, and CHM-VWF with its smoothing off,
the sensitivity row of the
[baseline smoothing study](baseline-smoothing-sensitivity-results.md), which
searches the raster the primary configuration receives.

Levels are named by their all-return target in points/m²; `3.2` is the QL2
level, frozen in its own sealed root. Their densities, as whole-clip medians
of first returns, are 9.8 pulses/m² at native density, then 4.7 (level 8),
2.5 (level 4), 2.0 (level 3.2), 1.3 (level 2) and 0.6 (level 1).

Scores are on the nominal plot core with the benchmark's matcher (greedy
one-to-one within 4 m, with the height gate), pooled by summed counts.
Intervals are the master tables' paired plot bootstrap: 1,000 draws, plots
resampled within site, the same resamples for every run. A bound printed as
+0.000 or −0.000 lies on that side of zero.

## Checks

All checks ran before any table was written, and all passed. The first five
are the protocol's; the others were added with the analysis. "Identical"
means equal scored counts in the plot core: reference stems, true positives,
detections and matched detections.

| Check | Protocol | What was compared | Cells | Identical | Within one | Failed |
| --- | --- | --- | --- | --- | --- | --- |
| raster | protocol | Baseline tops of the lasR calls that made the rasters against the paper's CHM-VWF cells | 1484 | 1484 | 0 | 0 |
| ql2_native | protocol | Native baseline tops of the QL2 job directory against the main one | 212 | 212 | 0 | 0 |
| root_stamp | protocol | Apex directories carry their sealed root's stamp (one per site) | 70 | 70 | – | 0 |
| support | protocol | Plots and reference counts of every arm against CHM-VWF, per level | 4452 | 4452 | – | 0 |
| consistency | protocol | Apex sets of the configurations (1 mm), copied flags and raster resolutions | 2968 | 2968 | – | 0 |
| package | additional | lidaRtRee 4.0.9, imager 1.0.8, seed salt 0 and the cell's seed in every row | 2968 | 2968 | – | 0 |
| ties | additional | Null and census cells against the result rows; corrected F1 against each job's null summary | 13944 | 13944 | – | 0 |
| rescore | additional | Persisted apexes re-scored against the field stems repeat the result rows (added after the first score) | 3180 | 3180 | – | 0 |
| null_shifts | additional | Null counts are means over exactly 200 shifts: times 200 whole numbers with common divisor 1 | 8904 | 8904 | – | 0 |

- **The raster is the baseline's.** In all 1,484 cells the baseline tops of
  the lasR call that made the raster have the paper's scored counts: CHM-VWF
  as declared for the raster with the smoothing rule, the unsmoothed baseline
  for the pit-filled raster. The protocol allowed a difference of one
  detection per cell; none occurred in the scored counts. The check compares
  tops, not rasters: outside the plot core the number of tops in a clip
  differs by one from the paper's in two cells, both of SJER_053, where
  lasR's canopy model is not the same from call to call.
- **The QL2 run reads the same native clips.** Its 106 native cells have the
  main run's scored counts for the baseline tops and for each configuration.
- **The configurations are consistent.** In every cell each apex of the 5 m
  configuration is an apex of the primary, and the other two configurations
  equal the primary exactly where their raster is the primary's.
- **Ties.** Every chance-null and censused-subplot cell holds the counts of
  the result row it is pooled with, each run's corrected F1 here equals its
  job directory's own null summary to within 10⁻⁹, and every null rests on
  200 shifts. A re-score of every stored apex file repeats its arm's own rows
  (added with the matched-cutoff analysis below).

## Scores

| Level | Pulses/m² (median) | Arm | F1 [interval] | Recall | Precision | Detections | Matched (TP) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| native | 9.78 | CHM-VWF | 0.450 [0.423, 0.478] | 0.464 | 0.438 | 2475 | 1172 |
| native | 9.78 | CHM-VWF, smoothing off | 0.454 [0.426, 0.480] | 0.480 | 0.430 | 2611 | 1211 |
| native | 9.78 | multichm | 0.456 [0.435, 0.477] | 0.541 | 0.394 | 3157 | 1366 |
| native | 9.78 | lidaRtRee | 0.470 [0.441, 0.496] | 0.567 | 0.401 | 3334 | 1432 |
| native | 9.78 | lidaRtRee, 5 m cutoff | 0.496 [0.467, 0.521] | 0.558 | 0.446 | 2949 | 1410 |
| native | 9.78 | lidaRtRee, smoothed raster | 0.466 [0.437, 0.494] | 0.550 | 0.404 | 3193 | 1389 |
| native | 9.78 | lidaRtRee, 0.5 m raster | 0.473 [0.446, 0.497] | 0.515 | 0.437 | 2746 | 1300 |
| 8 | 4.72 | CHM-VWF | 0.395 [0.370, 0.420] | 0.327 | 0.500 | 1510 | 825 |
| 8 | 4.72 | CHM-VWF, smoothing off | 0.463 [0.437, 0.489] | 0.497 | 0.434 | 2653 | 1256 |
| 8 | 4.72 | multichm | 0.451 [0.431, 0.472] | 0.553 | 0.380 | 3298 | 1397 |
| 8 | 4.72 | lidaRtRee | 0.469 [0.444, 0.493] | 0.505 | 0.438 | 2676 | 1275 |
| 8 | 4.72 | lidaRtRee, 5 m cutoff | 0.487 [0.462, 0.511] | 0.499 | 0.476 | 2428 | 1259 |
| 8 | 4.72 | lidaRtRee, smoothed raster | 0.403 [0.379, 0.427] | 0.338 | 0.498 | 1568 | 854 |
| 8 | 4.72 | lidaRtRee, 0.5 m raster | 0.469 [0.444, 0.493] | 0.505 | 0.438 | 2676 | 1275 |
| 4 | 2.48 | CHM-VWF | 0.396 [0.371, 0.421] | 0.328 | 0.499 | 1498 | 827 |
| 4 | 2.48 | CHM-VWF, smoothing off | 0.453 [0.427, 0.479] | 0.478 | 0.431 | 2571 | 1207 |
| 4 | 2.48 | multichm | 0.441 [0.423, 0.459] | 0.530 | 0.377 | 3191 | 1339 |
| 4 | 2.48 | lidaRtRee | 0.462 [0.434, 0.487] | 0.495 | 0.433 | 2652 | 1250 |
| 4 | 2.48 | lidaRtRee, 5 m cutoff | 0.477 [0.450, 0.502] | 0.487 | 0.468 | 2409 | 1229 |
| 4 | 2.48 | lidaRtRee, smoothed raster | 0.398 [0.374, 0.424] | 0.332 | 0.498 | 1529 | 838 |
| 4 | 2.48 | lidaRtRee, 0.5 m raster | 0.462 [0.434, 0.487] | 0.495 | 0.433 | 2652 | 1250 |
| 3.2 | 2.00 | CHM-VWF | 0.392 [0.365, 0.416] | 0.321 | 0.502 | 1463 | 811 |
| 3.2 | 2.00 | CHM-VWF, smoothing off | 0.448 [0.423, 0.473] | 0.469 | 0.430 | 2529 | 1183 |
| 3.2 | 2.00 | multichm | 0.449 [0.431, 0.469] | 0.539 | 0.385 | 3149 | 1362 |
| 3.2 | 2.00 | lidaRtRee | 0.458 [0.434, 0.482] | 0.482 | 0.436 | 2571 | 1217 |
| 3.2 | 2.00 | lidaRtRee, 5 m cutoff | 0.471 [0.448, 0.495] | 0.472 | 0.469 | 2342 | 1193 |
| 3.2 | 2.00 | lidaRtRee, smoothed raster | 0.397 [0.371, 0.421] | 0.328 | 0.504 | 1487 | 827 |
| 3.2 | 2.00 | lidaRtRee, 0.5 m raster | 0.458 [0.434, 0.482] | 0.482 | 0.436 | 2571 | 1217 |
| 2 | 1.27 | CHM-VWF | 0.383 [0.357, 0.408] | 0.311 | 0.499 | 1424 | 785 |
| 2 | 1.27 | CHM-VWF, smoothing off | 0.449 [0.424, 0.473] | 0.463 | 0.436 | 2449 | 1168 |
| 2 | 1.27 | multichm | 0.440 [0.423, 0.459] | 0.525 | 0.379 | 3095 | 1325 |
| 2 | 1.27 | lidaRtRee | 0.460 [0.435, 0.484] | 0.473 | 0.447 | 2452 | 1195 |
| 2 | 1.27 | lidaRtRee, 5 m cutoff | 0.472 [0.448, 0.495] | 0.466 | 0.477 | 2257 | 1177 |
| 2 | 1.27 | lidaRtRee, smoothed raster | 0.390 [0.365, 0.415] | 0.318 | 0.503 | 1442 | 802 |
| 2 | 1.27 | lidaRtRee, 0.5 m raster | 0.460 [0.435, 0.484] | 0.473 | 0.447 | 2452 | 1195 |
| 1 | 0.64 | CHM-VWF | 0.374 [0.353, 0.396] | 0.296 | 0.506 | 1337 | 748 |
| 1 | 0.64 | CHM-VWF, smoothing off | 0.431 [0.406, 0.456] | 0.419 | 0.445 | 2152 | 1057 |
| 1 | 0.64 | multichm | 0.434 [0.415, 0.453] | 0.506 | 0.380 | 2972 | 1277 |
| 1 | 0.64 | lidaRtRee | 0.438 [0.412, 0.461] | 0.429 | 0.447 | 2208 | 1084 |
| 1 | 0.64 | lidaRtRee, 5 m cutoff | 0.446 [0.420, 0.470] | 0.421 | 0.474 | 2044 | 1064 |
| 1 | 0.64 | lidaRtRee, smoothed raster | 0.383 [0.362, 0.405] | 0.306 | 0.512 | 1376 | 773 |
| 1 | 0.64 | lidaRtRee, 0.5 m raster | 0.438 [0.412, 0.461] | 0.429 | 0.447 | 2208 | 1084 |

## lidaRtRee against the declared baseline

The primary comparison: six paired differences in F1, read as the protocol
declared. lidaRtRee scores higher where the interval lies above zero, lower
where it lies below, and there is no measurable difference where it includes
zero. The 95% intervals are not adjusted for the six comparisons; the adjusted
ones (Bonferroni, two-sided level 0.9917, from 20,000 resamples) are beside
them.

| Level | F1 change [95%] | Recall change [95%] | Precision change [95%] | Detection ratio | Reading | Adjusted interval | Adjusted reading |
| --- | --- | --- | --- | --- | --- | --- | --- |
| native | +0.019 [+0.004, +0.035] | +0.103 [+0.084, +0.123] | −0.037 [−0.050, −0.025] | 1.35 | lidaRtRee scores higher | [−0.000, +0.041] | no measurable difference |
| 8 | +0.074 [+0.052, +0.095] | +0.178 [+0.153, +0.203] | −0.062 [−0.081, −0.043] | 1.77 | lidaRtRee scores higher | [+0.045, +0.102] | lidaRtRee scores higher |
| 4 | +0.067 [+0.044, +0.087] | +0.168 [+0.140, +0.195] | −0.066 [−0.085, −0.047] | 1.77 | lidaRtRee scores higher | [+0.038, +0.095] | lidaRtRee scores higher |
| 3.2 | +0.066 [+0.045, +0.087] | +0.161 [+0.135, +0.185] | −0.066 [−0.090, −0.042] | 1.76 | lidaRtRee scores higher | [+0.039, +0.095] | lidaRtRee scores higher |
| 2 | +0.077 [+0.059, +0.097] | +0.162 [+0.140, +0.186] | −0.051 [−0.072, −0.032] | 1.72 | lidaRtRee scores higher | [+0.052, +0.101] | lidaRtRee scores higher |
| 1 | +0.064 [+0.044, +0.082] | +0.133 [+0.111, +0.152] | −0.059 [−0.080, −0.040] | 1.65 | lidaRtRee scores higher | [+0.040, +0.086] | lidaRtRee scores higher |

- **All six unadjusted intervals lie above zero.** Adjusted, the five thinned
  levels stay above zero, with lower ends of +0.038 to +0.052, and the
  native-density interval includes it ([−0.000, +0.041]).
- **lidaRtRee makes more detections than the declared baseline at every
  level**: 1.35 times as many at native density and 1.65 to 1.77 times on the
  thinned levels. Recall rises by 0.103 and by 0.133 to 0.178, and precision
  falls by 0.037 and by 0.051 to 0.066.
- **At the 2 m radius the differences are of the same size**: +0.024 [+0.011,
  +0.038] at native density and +0.056 to +0.068 on the thinned levels
  (`lidartree_corrected_contrasts.csv`, the observed F1 at that radius).

The protocol's question speaks of the same canopy model. Its primary pair
shares the pit-filled raster, but below 8 first returns/m² the declared
baseline smooths that raster and lidaRtRee's primary configuration does not.
The [baseline smoothing study](baseline-smoothing-sensitivity-results.md),
made before this protocol, had put the cost of that smoothing at 0.057 to
0.068 F1 on the thinned levels. A difference of about that size below native
density was therefore to be expected from the raster alone, and the next
section separates the two.

## On the same raster

Three pairs search the same raster: lidaRtRee and its 5 m configuration
against the unsmoothed baseline, on the pit-filled raster, and the
smoothed-raster configuration against the declared baseline, on the raster
with the smoothing rule.

| Level | Pair | F1 change | Recall change | Precision change | Detection ratio | Corrected F1 change, 4 m | Corrected F1 change, 2 m |
| --- | --- | --- | --- | --- | --- | --- | --- |
| native | lidaRtRee minus CHM-VWF with its smoothing off | +0.016 [+0.002, +0.032] | +0.088 [+0.069, +0.106] | −0.029 [−0.042, −0.017] | 1.28 | +0.014 [−0.000, +0.029] | +0.012 [−0.000, +0.025] |
| native | lidaRtRee on the smoothed raster minus CHM-VWF | +0.016 [+0.002, +0.032] | +0.086 [+0.068, +0.104] | −0.033 [−0.046, −0.020] | 1.29 | +0.013 [−0.002, +0.028] | +0.011 [−0.002, +0.024] |
| native | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.042 [+0.028, +0.057] | +0.079 [+0.060, +0.097] | +0.015 [−0.003, +0.035] | 1.13 | +0.035 [+0.019, +0.051] | +0.030 [+0.018, +0.043] |
| 8 | lidaRtRee minus CHM-VWF with its smoothing off | +0.005 [−0.003, +0.014] | +0.008 [−0.004, +0.018] | +0.004 [−0.005, +0.012] | 1.01 | +0.002 [−0.009, +0.013] | +0.013 [+0.003, +0.023] |
| 8 | lidaRtRee on the smoothed raster minus CHM-VWF | +0.008 [+0.002, +0.013] | +0.011 [+0.006, +0.017] | −0.002 [−0.009, +0.005] | 1.04 | +0.003 [−0.004, +0.010] | +0.000 [−0.006, +0.006] |
| 8 | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.024 [+0.013, +0.035] | +0.001 [−0.011, +0.012] | +0.042 [+0.028, +0.058] | 0.92 | +0.018 [+0.004, +0.031] | +0.021 [+0.011, +0.032] |
| 4 | lidaRtRee minus CHM-VWF with its smoothing off | +0.009 [+0.001, +0.017] | +0.017 [+0.004, +0.029] | +0.002 [−0.006, +0.011] | 1.03 | +0.007 [−0.004, +0.019] | +0.008 [−0.002, +0.017] |
| 4 | lidaRtRee on the smoothed raster minus CHM-VWF | +0.003 [−0.004, +0.009] | +0.004 [−0.003, +0.011] | −0.001 [−0.008, +0.006] | 1.02 | −0.002 [−0.011, +0.006] | +0.000 [−0.008, +0.008] |
| 4 | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.024 [+0.014, +0.034] | +0.009 [−0.004, +0.022] | +0.037 [+0.024, +0.049] | 0.94 | +0.018 [+0.006, +0.030] | +0.017 [+0.007, +0.027] |
| 3.2 | lidaRtRee minus CHM-VWF with its smoothing off | +0.009 [+0.001, +0.019] | +0.013 [+0.002, +0.024] | +0.006 [−0.003, +0.016] | 1.02 | +0.007 [−0.004, +0.019] | +0.010 [−0.001, +0.020] |
| 3.2 | lidaRtRee on the smoothed raster minus CHM-VWF | +0.005 [−0.001, +0.012] | +0.006 [+0.000, +0.013] | +0.002 [−0.006, +0.010] | 1.02 | +0.005 [−0.004, +0.014] | +0.002 [−0.003, +0.009] |
| 3.2 | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.023 [+0.013, +0.033] | +0.004 [−0.007, +0.015] | +0.039 [+0.026, +0.054] | 0.93 | +0.016 [+0.004, +0.030] | +0.016 [+0.004, +0.028] |
| 2 | lidaRtRee minus CHM-VWF with its smoothing off | +0.011 [+0.004, +0.019] | +0.011 [+0.000, +0.020] | +0.012 [+0.004, +0.021] | 1.00 | +0.010 [−0.001, +0.020] | +0.009 [−0.001, +0.018] |
| 2 | lidaRtRee on the smoothed raster minus CHM-VWF | +0.007 [+0.001, +0.012] | +0.007 [+0.001, +0.012] | +0.005 [−0.002, +0.013] | 1.01 | +0.003 [−0.004, +0.011] | +0.007 [+0.001, +0.013] |
| 2 | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.023 [+0.014, +0.032] | +0.004 [−0.008, +0.014] | +0.041 [+0.030, +0.055] | 0.92 | +0.017 [+0.006, +0.029] | +0.013 [+0.003, +0.023] |
| 1 | lidaRtRee minus CHM-VWF with its smoothing off | +0.006 [−0.002, +0.014] | +0.011 [+0.000, +0.020] | +0.002 [−0.009, +0.011] | 1.03 | +0.003 [−0.008, +0.013] | +0.006 [−0.005, +0.016] |
| 1 | lidaRtRee on the smoothed raster minus CHM-VWF | +0.009 [+0.003, +0.017] | +0.010 [+0.003, +0.016] | +0.006 [−0.002, +0.015] | 1.03 | +0.007 [−0.002, +0.016] | +0.012 [+0.005, +0.019] |
| 1 | lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off | +0.014 [+0.004, +0.025] | +0.003 [−0.009, +0.014] | +0.028 [+0.013, +0.044] | 0.95 | +0.007 [−0.006, +0.020] | +0.009 [−0.003, +0.021] |

- **On the pit-filled raster the two detection rules are close below native
  density.** lidaRtRee is 0.005 to 0.011 F1 higher on the thinned levels, with
  1.00 to 1.03 times the baseline's detections; three of the five intervals
  lie above zero, none by more than 0.004. Corrected for chance at 4 m the
  differences are +0.002 to +0.010 and every interval includes zero; at 2 m
  one of the five lies above it (+0.013 [+0.003, +0.023] at level 8).
- **At native density lidaRtRee is 0.016 F1 higher** (+0.016 [+0.002,
  +0.032]) with 1.28 times the detections: recall +0.088, precision −0.029.
  Corrected for chance the interval ends at zero at both radii: +0.014
  [−0.000, +0.029] at 4 m and +0.012 [−0.000, +0.025] at 2 m.
- **On the smoothed raster lidaRtRee is 0.003 to 0.009 F1 above the declared
  baseline below native density**, with 1.01 to 1.04 times the detections.
  Three of the five intervals lie above zero and none reaches beyond +0.017.
  Corrected for chance at 4 m no interval excludes zero; at 2 m those of the
  two sparsest levels do.
- **The 5 m configuration leads the unsmoothed baseline at every level**: by
  0.042 F1 at native density and by 0.014 to 0.024 below it, each interval
  above zero. Part of that lead is the cutoff, which the
  [matched cutoff](#a-5-m-cutoff-for-every-detector) below takes out.

What the smoothing costs each detector, compared directly (added after the
first score). The value is lidaRtRee minus the unsmoothed baseline, less the
smoothed-raster configuration minus the declared baseline, on the same
resamples:

| Level | Five sites | California | Washington |
| --- | --- | --- | --- |
| native | +0.001 [−0.002, +0.003] | +0.003 [+0.000, +0.007] | −0.000 [−0.003, +0.002] |
| 8 | −0.002 [−0.012, +0.008] | −0.001 [−0.026, +0.021] | −0.002 [−0.014, +0.009] |
| 4 | +0.006 [−0.004, +0.016] | +0.007 [−0.005, +0.019] | +0.006 [−0.007, +0.019] |
| 3.2 | +0.004 [−0.006, +0.015] | −0.000 [−0.021, +0.019] | +0.006 [−0.005, +0.019] |
| 2 | +0.005 [−0.005, +0.015] | +0.011 [−0.004, +0.026] | +0.003 [−0.010, +0.015] |
| 1 | −0.003 [−0.012, +0.005] | −0.012 [−0.033, +0.007] | +0.001 [−0.007, +0.009] |

lidaRtRee scores 0.055 to 0.070 F1 lower on the smoothed raster than on the
pit-filled one, and the baseline 0.057 to 0.068 lower. On five sites the
paired difference of the two costs is within 0.006 at every level and each of
its intervals includes zero: no measurable difference in what the smoothing
costs the two detectors. Of the twelve regional intervals one excludes zero,
California's at native density.

So of the 0.064 to 0.077 F1 that lidaRtRee scores above the declared baseline
on the thinned levels, all but 0.005 to 0.011, with intervals reaching
+0.019, is the effect of the baseline's 3 m moving mean. Corrected for chance
at 4 m the lead is 0.023 to 0.044, of which 0.002 to 0.010 remains on the
same raster; at the 2 m radius 0.006 to 0.013 of 0.026 to 0.038 remains.

## The other configurations

Each secondary configuration minus the primary:

| Level | Configuration | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- |
| native | lidaRtRee, 5 m cutoff | +0.026 [+0.019, +0.034] | −0.009 [−0.014, −0.005] | +0.045 [+0.035, +0.056] | 0.88 |
| native | lidaRtRee, smoothed raster | −0.004 [−0.010, +0.001] | −0.017 [−0.031, −0.006] | +0.004 [−0.002, +0.011] | 0.96 |
| native | lidaRtRee, 0.5 m raster | +0.003 [−0.008, +0.013] | −0.052 [−0.065, −0.039] | +0.037 [+0.026, +0.046] | 0.82 |
| 8 | lidaRtRee, 5 m cutoff | +0.018 [+0.012, +0.025] | −0.006 [−0.010, −0.003] | +0.039 [+0.029, +0.050] | 0.91 |
| 8 | lidaRtRee, smoothed raster | −0.066 [−0.087, −0.045] | −0.167 [−0.191, −0.142] | +0.060 [+0.040, +0.080] | 0.59 |
| 4 | lidaRtRee, 5 m cutoff | +0.015 [+0.009, +0.022] | −0.008 [−0.014, −0.004] | +0.035 [+0.026, +0.044] | 0.91 |
| 4 | lidaRtRee, smoothed raster | −0.064 [−0.084, −0.043] | −0.163 [−0.189, −0.137] | +0.065 [+0.046, +0.085] | 0.58 |
| 3.2 | lidaRtRee, 5 m cutoff | +0.013 [+0.007, +0.020] | −0.010 [−0.015, −0.006] | +0.034 [+0.025, +0.045] | 0.91 |
| 3.2 | lidaRtRee, smoothed raster | −0.061 [−0.083, −0.039] | −0.154 [−0.178, −0.130] | +0.068 [+0.044, +0.091] | 0.58 |
| 2 | lidaRtRee, 5 m cutoff | +0.012 [+0.006, +0.018] | −0.007 [−0.012, −0.003] | +0.030 [+0.022, +0.039] | 0.92 |
| 2 | lidaRtRee, smoothed raster | −0.070 [−0.090, −0.052] | −0.156 [−0.179, −0.133] | +0.056 [+0.037, +0.075] | 0.59 |
| 1 | lidaRtRee, 5 m cutoff | +0.008 [+0.003, +0.013] | −0.008 [−0.012, −0.004] | +0.027 [+0.019, +0.036] | 0.93 |
| 1 | lidaRtRee, smoothed raster | −0.055 [−0.072, −0.036] | −0.123 [−0.143, −0.100] | +0.065 [+0.047, +0.087] | 0.62 |

- **The 5 m cutoff scores higher than the 2 m cutoff at every level**, by
  0.026 F1 at native density and by 0.008 to 0.018 below it, each interval
  above zero. It drops 7 to 12% of the detections, almost all of them
  unmatched: recall falls by 0.006 to 0.010 and precision rises by 0.027 to
  0.045.
- **The smoothed raster** changes little at native density, where the rule
  smooths 18 plots, and costs 0.055 to 0.070 F1 on the thinned levels.
- **The 0.5 m raster** differs only at native density, where there is no
  measurable change in F1 (+0.003 [−0.008, +0.013]) with 0.82 times the
  detections: recall falls by 0.052 and precision rises by 0.037. On the
  thinned levels it is the primary's raster.

Every configuration minus every comparator, in F1 on the nominal plot cores:

| Level | Configuration | CHM-VWF | CHM-VWF, smoothing off | multichm |
| --- | --- | --- | --- | --- |
| native | lidaRtRee | +0.019 [+0.004, +0.035] | +0.016 [+0.002, +0.032] | +0.014 [−0.009, +0.035] |
| native | lidaRtRee, 5 m cutoff | +0.045 [+0.030, +0.061] | +0.042 [+0.028, +0.057] | +0.040 [+0.017, +0.061] |
| native | lidaRtRee, smoothed raster | +0.016 [+0.002, +0.032] | +0.013 [−0.004, +0.030] | +0.010 [−0.015, +0.033] |
| native | lidaRtRee, 0.5 m raster | +0.022 [+0.009, +0.034] | +0.019 [+0.008, +0.030] | +0.017 [−0.004, +0.037] |
| 8 | lidaRtRee | +0.074 [+0.052, +0.095] | +0.005 [−0.003, +0.014] | +0.018 [−0.008, +0.041] |
| 8 | lidaRtRee, 5 m cutoff | +0.092 [+0.073, +0.112] | +0.024 [+0.013, +0.035] | +0.036 [+0.010, +0.060] |
| 8 | lidaRtRee, smoothed raster | +0.008 [+0.002, +0.013] | −0.061 [−0.082, −0.040] | −0.048 [−0.076, −0.022] |
| 4 | lidaRtRee | +0.067 [+0.044, +0.087] | +0.009 [+0.001, +0.017] | +0.021 [−0.002, +0.042] |
| 4 | lidaRtRee, 5 m cutoff | +0.082 [+0.061, +0.101] | +0.024 [+0.014, +0.034] | +0.036 [+0.013, +0.057] |
| 4 | lidaRtRee, smoothed raster | +0.003 [−0.004, +0.009] | −0.055 [−0.075, −0.037] | −0.042 [−0.068, −0.017] |
| 3.2 | lidaRtRee | +0.066 [+0.045, +0.087] | +0.009 [+0.001, +0.019] | +0.008 [−0.015, +0.030] |
| 3.2 | lidaRtRee, 5 m cutoff | +0.079 [+0.059, +0.100] | +0.023 [+0.013, +0.033] | +0.022 [−0.003, +0.044] |
| 3.2 | lidaRtRee, smoothed raster | +0.005 [−0.001, +0.012] | −0.051 [−0.072, −0.031] | −0.052 [−0.079, −0.026] |
| 2 | lidaRtRee | +0.077 [+0.059, +0.097] | +0.011 [+0.004, +0.019] | +0.020 [−0.003, +0.042] |
| 2 | lidaRtRee, 5 m cutoff | +0.089 [+0.070, +0.108] | +0.023 [+0.014, +0.032] | +0.031 [+0.007, +0.055] |
| 2 | lidaRtRee, smoothed raster | +0.007 [+0.001, +0.012] | −0.059 [−0.076, −0.043] | −0.051 [−0.078, −0.025] |
| 1 | lidaRtRee | +0.064 [+0.044, +0.082] | +0.006 [−0.002, +0.014] | +0.004 [−0.018, +0.024] |
| 1 | lidaRtRee, 5 m cutoff | +0.072 [+0.052, +0.090] | +0.014 [+0.004, +0.025] | +0.012 [−0.013, +0.034] |
| 1 | lidaRtRee, smoothed raster | +0.009 [+0.003, +0.017] | −0.048 [−0.066, −0.029] | −0.051 [−0.073, −0.027] |

Detections in the plot cores and how many of them lie below 5 m:

| Level | Arm | Detections in the cores | Below 5 m | Share |
| --- | --- | --- | --- | --- |
| native | CHM-VWF | 2475 | 271 | 0.109 |
| native | CHM-VWF, smoothing off | 2611 | 286 | 0.110 |
| native | multichm | 3157 | 481 | 0.152 |
| native | lidaRtRee | 3334 | 410 | 0.123 |
| native | lidaRtRee, 5 m cutoff | 2949 | 25 | 0.008 |
| native | lidaRtRee, smoothed raster | 3193 | 393 | 0.123 |
| native | lidaRtRee, 0.5 m raster | 2746 | 257 | 0.094 |
| 8 | CHM-VWF | 1510 | 150 | 0.099 |
| 8 | CHM-VWF, smoothing off | 2653 | 287 | 0.108 |
| 8 | multichm | 3298 | 496 | 0.150 |
| 8 | lidaRtRee | 2676 | 255 | 0.095 |
| 8 | lidaRtRee, 5 m cutoff | 2428 | 7 | 0.003 |
| 8 | lidaRtRee, smoothed raster | 1568 | 151 | 0.096 |
| 4 | CHM-VWF | 1498 | 153 | 0.102 |
| 4 | CHM-VWF, smoothing off | 2571 | 279 | 0.109 |
| 4 | multichm | 3191 | 467 | 0.146 |
| 4 | lidaRtRee | 2652 | 249 | 0.094 |
| 4 | lidaRtRee, 5 m cutoff | 2409 | 6 | 0.002 |
| 4 | lidaRtRee, smoothed raster | 1529 | 145 | 0.095 |
| 3.2 | CHM-VWF | 1463 | 143 | 0.098 |
| 3.2 | CHM-VWF, smoothing off | 2529 | 270 | 0.107 |
| 3.2 | multichm | 3149 | 447 | 0.142 |
| 3.2 | lidaRtRee | 2571 | 234 | 0.091 |
| 3.2 | lidaRtRee, 5 m cutoff | 2342 | 5 | 0.002 |
| 3.2 | lidaRtRee, smoothed raster | 1487 | 143 | 0.096 |
| 2 | CHM-VWF | 1424 | 134 | 0.094 |
| 2 | CHM-VWF, smoothing off | 2449 | 244 | 0.100 |
| 2 | multichm | 3095 | 480 | 0.155 |
| 2 | lidaRtRee | 2452 | 200 | 0.082 |
| 2 | lidaRtRee, 5 m cutoff | 2257 | 5 | 0.002 |
| 2 | lidaRtRee, smoothed raster | 1442 | 125 | 0.087 |
| 1 | CHM-VWF | 1337 | 106 | 0.079 |
| 1 | CHM-VWF, smoothing off | 2152 | 190 | 0.088 |
| 1 | multichm | 2972 | 428 | 0.144 |
| 1 | lidaRtRee | 2208 | 167 | 0.076 |
| 1 | lidaRtRee, 5 m cutoff | 2044 | 3 | 0.001 |
| 1 | lidaRtRee, smoothed raster | 1376 | 103 | 0.075 |

About one in ten of either baseline's detections is below 5 m, one in seven
of `multichm`'s, and 8 to 12% of lidaRtRee's with the 2 m cutoff.

### A 5 m cutoff for every detector

Added after the first score, and without a chance null. The 5 m configuration
is compared above with detectors that keep tops down to 2 m. Here every
detector's stored apexes are re-scored with the apexes below 5 m dropped. For
CHM-VWF and for `multichm` that equals raising the detector's own cutoff to
5 m: in both a peak below the cutoff never suppresses a higher one. The
re-score of the unfiltered apexes repeats every arm's own rows.

Scores with the apexes below 5 m dropped. The 5 m configuration is printed as
run, because the package applies its cutoff to a top's segment:

| Level | Arm | F1 [interval] | Recall | Precision | Detections | Change in F1 from the arm's own cutoff [interval] |
| --- | --- | --- | --- | --- | --- | --- |
| native | CHM-VWF | 0.465 [0.436, 0.492] | 0.453 | 0.477 | 2204 | +0.014 [+0.007, +0.022] |
| native | CHM-VWF, smoothing off | 0.474 [0.446, 0.500] | 0.472 | 0.475 | 2325 | +0.020 [+0.013, +0.028] |
| native | multichm | 0.486 [0.465, 0.507] | 0.526 | 0.451 | 2676 | +0.030 [+0.024, +0.037] |
| native | lidaRtRee | 0.496 [0.468, 0.522] | 0.557 | 0.448 | 2924 | +0.027 [+0.019, +0.035] |
| native | lidaRtRee, 5 m cutoff | 0.496 [0.467, 0.521] | 0.558 | 0.446 | 2949 | – |
| 8 | CHM-VWF | 0.397 [0.373, 0.421] | 0.316 | 0.534 | 1360 | +0.002 [−0.004, +0.007] |
| 8 | CHM-VWF, smoothing off | 0.484 [0.458, 0.509] | 0.490 | 0.479 | 2366 | +0.021 [+0.014, +0.028] |
| 8 | multichm | 0.477 [0.457, 0.499] | 0.534 | 0.431 | 2802 | +0.026 [+0.020, +0.033] |
| 8 | lidaRtRee | 0.487 [0.463, 0.511] | 0.498 | 0.477 | 2421 | +0.019 [+0.012, +0.025] |
| 8 | lidaRtRee, 5 m cutoff | 0.487 [0.462, 0.511] | 0.499 | 0.476 | 2428 | – |
| 4 | CHM-VWF | 0.392 [0.367, 0.418] | 0.312 | 0.526 | 1345 | −0.004 [−0.012, +0.004] |
| 4 | CHM-VWF, smoothing off | 0.471 [0.445, 0.494] | 0.469 | 0.473 | 2292 | +0.017 [+0.010, +0.025] |
| 4 | multichm | 0.464 [0.446, 0.482] | 0.511 | 0.425 | 2724 | +0.023 [+0.017, +0.030] |
| 4 | lidaRtRee | 0.478 [0.451, 0.503] | 0.487 | 0.469 | 2403 | +0.016 [+0.009, +0.022] |
| 4 | lidaRtRee, 5 m cutoff | 0.477 [0.450, 0.502] | 0.487 | 0.468 | 2409 | – |
| 3.2 | CHM-VWF | 0.395 [0.369, 0.419] | 0.312 | 0.539 | 1320 | +0.003 [−0.002, +0.009] |
| 3.2 | CHM-VWF, smoothing off | 0.464 [0.439, 0.489] | 0.458 | 0.471 | 2259 | +0.016 [+0.009, +0.024] |
| 3.2 | multichm | 0.471 [0.452, 0.491] | 0.518 | 0.431 | 2702 | +0.022 [+0.016, +0.028] |
| 3.2 | lidaRtRee | 0.471 [0.449, 0.495] | 0.472 | 0.470 | 2337 | +0.014 [+0.008, +0.021] |
| 3.2 | lidaRtRee, 5 m cutoff | 0.471 [0.448, 0.495] | 0.472 | 0.469 | 2342 | – |
| 2 | CHM-VWF | 0.383 [0.357, 0.408] | 0.300 | 0.529 | 1290 | +0.000 [−0.006, +0.006] |
| 2 | CHM-VWF, smoothing off | 0.465 [0.439, 0.489] | 0.455 | 0.475 | 2205 | +0.016 [+0.010, +0.023] |
| 2 | multichm | 0.466 [0.448, 0.486] | 0.507 | 0.431 | 2615 | +0.026 [+0.019, +0.033] |
| 2 | lidaRtRee | 0.472 [0.448, 0.495] | 0.466 | 0.478 | 2252 | +0.012 [+0.006, +0.018] |
| 2 | lidaRtRee, 5 m cutoff | 0.472 [0.448, 0.495] | 0.466 | 0.477 | 2257 | – |
| 1 | CHM-VWF | 0.373 [0.350, 0.396] | 0.287 | 0.530 | 1231 | −0.001 [−0.007, +0.005] |
| 1 | CHM-VWF, smoothing off | 0.442 [0.416, 0.466] | 0.410 | 0.479 | 1962 | +0.010 [+0.005, +0.016] |
| 1 | multichm | 0.454 [0.437, 0.473] | 0.486 | 0.426 | 2544 | +0.021 [+0.014, +0.028] |
| 1 | lidaRtRee | 0.446 [0.420, 0.470] | 0.421 | 0.474 | 2041 | +0.008 [+0.004, +0.014] |
| 1 | lidaRtRee, 5 m cutoff | 0.446 [0.420, 0.470] | 0.421 | 0.474 | 2044 | – |

The 5 m configuration as run, against each comparator with its apexes below
5 m dropped:

| Level | Arm | Reference (at 5 m) | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- | --- |
| native | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.031 [+0.015, +0.048] | +0.106 [+0.086, +0.126] | −0.032 [−0.045, −0.018] | 1.34 |
| native | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.022 [+0.008, +0.038] | +0.086 [+0.068, +0.105] | −0.029 [−0.043, −0.016] | 1.27 |
| native | lidaRtRee, 5 m cutoff (as run) | multichm | +0.010 [−0.014, +0.030] | +0.032 [−0.011, +0.071] | −0.006 [−0.033, +0.021] | 1.10 |
| 8 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.090 [+0.071, +0.110] | +0.183 [+0.157, +0.207] | −0.058 [−0.077, −0.041] | 1.79 |
| 8 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.003 [−0.006, +0.012] | +0.009 [−0.002, +0.020] | −0.003 [−0.012, +0.007] | 1.03 |
| 8 | lidaRtRee, 5 m cutoff (as run) | multichm | +0.010 [−0.016, +0.032] | −0.035 [−0.076, +0.002] | +0.045 [+0.018, +0.073] | 0.87 |
| 4 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.085 [+0.064, +0.105] | +0.174 [+0.145, +0.201] | −0.058 [−0.078, −0.039] | 1.79 |
| 4 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.007 [−0.002, +0.015] | +0.018 [+0.007, +0.030] | −0.005 [−0.014, +0.004] | 1.05 |
| 4 | lidaRtRee, 5 m cutoff (as run) | multichm | +0.013 [−0.011, +0.034] | −0.024 [−0.063, +0.010] | +0.043 [+0.018, +0.066] | 0.88 |
| 3.2 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.076 [+0.055, +0.099] | +0.161 [+0.135, +0.186] | −0.069 [−0.094, −0.045] | 1.77 |
| 3.2 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.007 [−0.001, +0.016] | +0.015 [+0.004, +0.025] | −0.002 [−0.011, +0.008] | 1.04 |
| 3.2 | lidaRtRee, 5 m cutoff (as run) | multichm | +0.000 [−0.022, +0.022] | −0.046 [−0.080, −0.014] | +0.038 [+0.014, +0.061] | 0.87 |
| 2 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.088 [+0.069, +0.108] | +0.166 [+0.142, +0.190] | −0.052 [−0.075, −0.030] | 1.75 |
| 2 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.006 [−0.002, +0.015] | +0.011 [+0.000, +0.020] | +0.002 [−0.008, +0.012] | 1.02 |
| 2 | lidaRtRee, 5 m cutoff (as run) | multichm | +0.006 [−0.018, +0.028] | −0.040 [−0.076, −0.006] | +0.046 [+0.023, +0.069] | 0.86 |
| 1 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF | +0.073 [+0.053, +0.091] | +0.134 [+0.112, +0.153] | −0.057 [−0.078, −0.037] | 1.66 |
| 1 | lidaRtRee, 5 m cutoff (as run) | CHM-VWF, smoothing off | +0.004 [−0.005, +0.013] | +0.011 [+0.001, +0.021] | −0.005 [−0.016, +0.005] | 1.04 |
| 1 | lidaRtRee, 5 m cutoff (as run) | multichm | −0.008 [−0.030, +0.012] | −0.065 [−0.097, −0.036] | +0.047 [+0.026, +0.068] | 0.80 |

The primary configuration with its own apexes below 5 m dropped gives the
same F1 differences to within 0.001, with interval bounds within 0.002.

- **Dropping the apexes below 5 m raises F1 for every detector at native
  density**, and at every level for all but the declared baseline: by 0.010
  to 0.021 for the unsmoothed baseline, 0.021 to 0.030 for `multichm` and
  0.008 to 0.027 for lidaRtRee. The declared baseline gains 0.014 at native
  density and nothing measurable below it.
- **With one cutoff for both, lidaRtRee and the unsmoothed baseline are not
  separable below native density**: +0.003 to +0.007 F1, each interval
  including zero, where the 5 m configuration led the baseline as run by
  0.014 to 0.024. At native density the lead goes from 0.042 to 0.022 (+0.022
  [+0.008, +0.038]).
- **Against the declared baseline the cutoff changes little below native
  density**: the 5 m configuration leads it by 0.072 to 0.092 F1 as run and by
  0.073 to 0.090 with one cutoff for both, because the declared baseline gains
  nothing from the cutoff there.
- **Against `multichm` at 5 m no interval excludes zero** at any level.

Three cautions. The matched cutoff has no chance null, so it does not test
the 5 m configuration's corrected lead over the unsmoothed baseline, which is
0.035 at native density and 0.016 to 0.018 on four of the five thinned
levels at 4 m. Each detector's cutoff acts on its own height surface:
lidaRtRee's heights come from the closed image, which is never below the
raster, the declared baseline's below 8 first returns/m² from the smoothed
raster, whose moving mean lowers the peaks, and `multichm`'s from its layer
rasters. One threshold is therefore looser for lidaRtRee and stricter for the
declared baseline than it would be on a common surface. And the benchmark's
reference holds stems of at least 10 cm
diameter, so a detection that matches none of them counts as commission
whatever its height: these rows say what a 5 m cutoff does to the scores on
these plots, not that the low detections are not trees, and they are no
reason to change the benchmark's cutoff.

## Against `multichm`

| Level | Arm | Reference | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- | --- |
| native | lidaRtRee | multichm | +0.014 [−0.009, +0.035] | +0.026 [−0.016, +0.067] | +0.007 [−0.016, +0.029] | 1.06 |
| native | lidaRtRee, 5 m cutoff | multichm | +0.040 [+0.017, +0.061] | +0.017 [−0.026, +0.057] | +0.052 [+0.029, +0.074] | 0.93 |
| 8 | lidaRtRee | multichm | +0.018 [−0.008, +0.041] | −0.048 [−0.091, −0.011] | +0.057 [+0.035, +0.079] | 0.81 |
| 8 | lidaRtRee, 5 m cutoff | multichm | +0.036 [+0.010, +0.060] | −0.055 [−0.097, −0.017] | +0.096 [+0.074, +0.120] | 0.74 |
| 4 | lidaRtRee | multichm | +0.021 [−0.002, +0.042] | −0.035 [−0.074, −0.000] | +0.056 [+0.034, +0.076] | 0.83 |
| 4 | lidaRtRee, 5 m cutoff | multichm | +0.036 [+0.013, +0.057] | −0.044 [−0.084, −0.009] | +0.091 [+0.071, +0.110] | 0.75 |
| 3.2 | lidaRtRee | multichm | +0.008 [−0.015, +0.030] | −0.057 [−0.092, −0.025] | +0.051 [+0.030, +0.072] | 0.82 |
| 3.2 | lidaRtRee, 5 m cutoff | multichm | +0.022 [−0.003, +0.044] | −0.067 [−0.101, −0.035] | +0.084 [+0.062, +0.107] | 0.74 |
| 2 | lidaRtRee | multichm | +0.020 [−0.003, +0.042] | −0.051 [−0.087, −0.018] | +0.068 [+0.051, +0.088] | 0.79 |
| 2 | lidaRtRee, 5 m cutoff | multichm | +0.031 [+0.007, +0.055] | −0.059 [−0.095, −0.024] | +0.098 [+0.080, +0.116] | 0.73 |
| 1 | lidaRtRee | multichm | +0.004 [−0.018, +0.024] | −0.076 [−0.109, −0.049] | +0.067 [+0.047, +0.086] | 0.74 |
| 1 | lidaRtRee, 5 m cutoff | multichm | +0.012 [−0.013, +0.034] | −0.084 [−0.118, −0.056] | +0.094 [+0.073, +0.114] | 0.69 |

On five sites no F1 interval of the primary configuration excludes zero.
lidaRtRee makes 0.74 to 0.83 times `multichm`'s detections on the thinned
levels, with a precision 0.051 to 0.068 higher and a recall 0.035 to 0.076
lower. By region the differences have opposite signs:

| Level | California | Washington |
| --- | --- | --- |
| native | −0.043 [−0.071, −0.010] | +0.037 [+0.010, +0.061] |
| 8 | −0.037 [−0.073, −0.001] | +0.039 [+0.006, +0.068] |
| 4 | −0.047 [−0.080, −0.018] | +0.048 [+0.020, +0.072] |
| 3.2 | −0.047 [−0.083, −0.014] | +0.030 [+0.002, +0.059] |
| 2 | −0.024 [−0.061, +0.004] | +0.037 [+0.008, +0.064] |
| 1 | −0.059 [−0.095, −0.027] | +0.029 [+0.002, +0.055] |

lidaRtRee's understory recall is 0.10 to 0.17 lower than `multichm`'s at
every level, while its overstory recall is 0.067 higher at native density,
lower at level 1 and not measurably different on the four levels between
([crown classes](#crown-classes)). Corrected for chance, lidaRtRee is 0.028
to 0.046 higher than `multichm` at 4 m and 0.036 to 0.052 higher at 2 m,
each interval above zero ([chance agreement](#chance-agreement)); by region
that corrected lead is Washington's, and California's intervals all include
zero ([regions](#regions-and-sites)).

## Chance agreement

Corrected F1 is (F1 − null F1) / (1 − null F1), with the null from 200
toroidal shifts of each cell's detections, the same shifts for every run.

At 4 m:

| Level | Arm | F1 | Null F1 | Corrected F1 [interval] |
| --- | --- | --- | --- | --- |
| native | CHM-VWF | 0.450 | 0.318 | 0.195 [0.169, 0.222] |
| native | CHM-VWF, smoothing off | 0.454 | 0.321 | 0.195 [0.171, 0.222] |
| native | multichm | 0.456 | 0.338 | 0.178 [0.158, 0.202] |
| native | lidaRtRee | 0.470 | 0.329 | 0.210 [0.182, 0.237] |
| native | lidaRtRee, 5 m cutoff | 0.496 | 0.345 | 0.230 [0.200, 0.259] |
| native | lidaRtRee, smoothed raster | 0.466 | 0.326 | 0.207 [0.180, 0.236] |
| native | lidaRtRee, 0.5 m raster | 0.473 | 0.328 | 0.216 [0.189, 0.241] |
| 8 | CHM-VWF | 0.395 | 0.272 | 0.170 [0.144, 0.196] |
| 8 | CHM-VWF, smoothing off | 0.463 | 0.323 | 0.207 [0.180, 0.232] |
| 8 | multichm | 0.451 | 0.338 | 0.171 [0.148, 0.194] |
| 8 | lidaRtRee | 0.469 | 0.328 | 0.209 [0.181, 0.233] |
| 8 | lidaRtRee, 5 m cutoff | 0.487 | 0.338 | 0.225 [0.196, 0.252] |
| 8 | lidaRtRee, smoothed raster | 0.403 | 0.278 | 0.172 [0.147, 0.198] |
| 4 | CHM-VWF | 0.396 | 0.270 | 0.172 [0.147, 0.199] |
| 4 | CHM-VWF, smoothing off | 0.453 | 0.319 | 0.197 [0.171, 0.223] |
| 4 | multichm | 0.441 | 0.336 | 0.158 [0.138, 0.180] |
| 4 | lidaRtRee | 0.462 | 0.324 | 0.204 [0.179, 0.229] |
| 4 | lidaRtRee, 5 m cutoff | 0.477 | 0.334 | 0.215 [0.190, 0.240] |
| 4 | lidaRtRee, smoothed raster | 0.398 | 0.276 | 0.170 [0.144, 0.198] |
| 3.2 | CHM-VWF | 0.392 | 0.268 | 0.168 [0.141, 0.194] |
| 3.2 | CHM-VWF, smoothing off | 0.448 | 0.318 | 0.191 [0.168, 0.214] |
| 3.2 | multichm | 0.449 | 0.337 | 0.169 [0.151, 0.190] |
| 3.2 | lidaRtRee | 0.458 | 0.324 | 0.198 [0.175, 0.222] |
| 3.2 | lidaRtRee, 5 m cutoff | 0.471 | 0.332 | 0.207 [0.183, 0.235] |
| 3.2 | lidaRtRee, smoothed raster | 0.397 | 0.271 | 0.173 [0.149, 0.197] |
| 2 | CHM-VWF | 0.383 | 0.265 | 0.161 [0.136, 0.186] |
| 2 | CHM-VWF, smoothing off | 0.449 | 0.316 | 0.195 [0.173, 0.218] |
| 2 | multichm | 0.440 | 0.332 | 0.162 [0.144, 0.184] |
| 2 | lidaRtRee | 0.460 | 0.321 | 0.204 [0.181, 0.228] |
| 2 | lidaRtRee, 5 m cutoff | 0.472 | 0.329 | 0.212 [0.188, 0.237] |
| 2 | lidaRtRee, smoothed raster | 0.390 | 0.270 | 0.164 [0.139, 0.190] |
| 1 | CHM-VWF | 0.374 | 0.251 | 0.164 [0.142, 0.190] |
| 1 | CHM-VWF, smoothing off | 0.431 | 0.303 | 0.184 [0.158, 0.212] |
| 1 | multichm | 0.434 | 0.329 | 0.156 [0.138, 0.175] |
| 1 | lidaRtRee | 0.438 | 0.309 | 0.187 [0.161, 0.213] |
| 1 | lidaRtRee, 5 m cutoff | 0.446 | 0.315 | 0.192 [0.162, 0.219] |
| 1 | lidaRtRee, smoothed raster | 0.383 | 0.256 | 0.171 [0.146, 0.199] |

Every configuration minus every comparator in corrected F1 at 4 m:

| Level | Configuration | CHM-VWF | CHM-VWF, smoothing off | multichm |
| --- | --- | --- | --- | --- |
| native | lidaRtRee | +0.015 [−0.002, +0.032] | +0.014 [−0.000, +0.029] | +0.032 [+0.010, +0.056] |
| native | lidaRtRee, 5 m cutoff | +0.035 [+0.018, +0.053] | +0.035 [+0.019, +0.051] | +0.052 [+0.030, +0.076] |
| native | lidaRtRee, smoothed raster | +0.013 [−0.002, +0.028] | +0.012 [−0.005, +0.029] | +0.030 [+0.006, +0.054] |
| native | lidaRtRee, 0.5 m raster | +0.021 [+0.006, +0.036] | +0.021 [+0.006, +0.034] | +0.038 [+0.016, +0.059] |
| 8 | lidaRtRee | +0.040 [+0.020, +0.059] | +0.002 [−0.009, +0.013] | +0.038 [+0.015, +0.060] |
| 8 | lidaRtRee, 5 m cutoff | +0.055 [+0.036, +0.074] | +0.018 [+0.004, +0.031] | +0.054 [+0.029, +0.077] |
| 8 | lidaRtRee, smoothed raster | +0.003 [−0.004, +0.010] | −0.035 [−0.054, −0.015] | +0.002 [−0.025, +0.027] |
| 4 | lidaRtRee | +0.033 [+0.014, +0.051] | +0.007 [−0.004, +0.019] | +0.046 [+0.025, +0.066] |
| 4 | lidaRtRee, 5 m cutoff | +0.043 [+0.025, +0.061] | +0.018 [+0.006, +0.030] | +0.057 [+0.036, +0.078] |
| 4 | lidaRtRee, smoothed raster | −0.002 [−0.011, +0.006] | −0.028 [−0.048, −0.009] | +0.011 [−0.013, +0.036] |
| 3.2 | lidaRtRee | +0.029 [+0.010, +0.051] | +0.007 [−0.004, +0.019] | +0.028 [+0.006, +0.052] |
| 3.2 | lidaRtRee, 5 m cutoff | +0.039 [+0.018, +0.061] | +0.016 [+0.004, +0.030] | +0.038 [+0.014, +0.064] |
| 3.2 | lidaRtRee, smoothed raster | +0.005 [−0.004, +0.014] | −0.018 [−0.038, +0.002] | +0.004 [−0.024, +0.029] |
| 2 | lidaRtRee | +0.044 [+0.024, +0.064] | +0.010 [−0.001, +0.020] | +0.042 [+0.023, +0.061] |
| 2 | lidaRtRee, 5 m cutoff | +0.051 [+0.032, +0.071] | +0.017 [+0.006, +0.029] | +0.050 [+0.031, +0.069] |
| 2 | lidaRtRee, smoothed raster | +0.003 [−0.004, +0.011] | −0.031 [−0.048, −0.013] | +0.002 [−0.023, +0.027] |
| 1 | lidaRtRee | +0.023 [+0.003, +0.041] | +0.003 [−0.008, +0.013] | +0.031 [+0.007, +0.055] |
| 1 | lidaRtRee, 5 m cutoff | +0.027 [+0.006, +0.047] | +0.007 [−0.006, +0.020] | +0.036 [+0.010, +0.060] |
| 1 | lidaRtRee, smoothed raster | +0.007 [−0.002, +0.016] | −0.013 [−0.032, +0.009] | +0.015 [−0.007, +0.042] |

And at 2 m, for the primary and the 5 m configuration (the other rows are in
`lidartree_corrected_contrasts.csv`):

| Level | Configuration | CHM-VWF | CHM-VWF, smoothing off | multichm |
| --- | --- | --- | --- | --- |
| native | lidaRtRee | +0.013 [+0.000, +0.026] | +0.012 [−0.000, +0.025] | +0.044 [+0.025, +0.064] |
| native | lidaRtRee, 5 m cutoff | +0.031 [+0.019, +0.044] | +0.030 [+0.018, +0.043] | +0.062 [+0.043, +0.083] |
| 8 | lidaRtRee | +0.032 [+0.017, +0.047] | +0.013 [+0.003, +0.023] | +0.044 [+0.025, +0.063] |
| 8 | lidaRtRee, 5 m cutoff | +0.040 [+0.025, +0.055] | +0.021 [+0.011, +0.032] | +0.052 [+0.033, +0.071] |
| 4 | lidaRtRee | +0.035 [+0.018, +0.051] | +0.008 [−0.002, +0.017] | +0.047 [+0.027, +0.065] |
| 4 | lidaRtRee, 5 m cutoff | +0.044 [+0.027, +0.060] | +0.017 [+0.007, +0.027] | +0.056 [+0.036, +0.075] |
| 3.2 | lidaRtRee | +0.029 [+0.014, +0.045] | +0.010 [−0.001, +0.020] | +0.052 [+0.032, +0.074] |
| 3.2 | lidaRtRee, 5 m cutoff | +0.036 [+0.020, +0.052] | +0.016 [+0.004, +0.028] | +0.059 [+0.037, +0.081] |
| 2 | lidaRtRee | +0.038 [+0.023, +0.053] | +0.009 [−0.001, +0.018] | +0.044 [+0.023, +0.063] |
| 2 | lidaRtRee, 5 m cutoff | +0.042 [+0.026, +0.057] | +0.013 [+0.003, +0.023] | +0.048 [+0.027, +0.067] |
| 1 | lidaRtRee | +0.026 [+0.008, +0.046] | +0.006 [−0.005, +0.016] | +0.036 [+0.015, +0.056] |
| 1 | lidaRtRee, 5 m cutoff | +0.030 [+0.012, +0.049] | +0.009 [−0.003, +0.021] | +0.039 [+0.017, +0.060] |

- **Against the declared baseline** the corrected difference of the primary
  configuration is +0.023 to +0.044 on the thinned levels at 4 m, each
  interval above zero, and +0.015 [−0.002, +0.032] at native density. At 2 m
  all six intervals lie above zero, the native one by a bound that prints as
  +0.000.
- **Against the unsmoothed baseline** no corrected interval of the primary
  configuration excludes zero at 4 m, and one of six does at 2 m. The 5 m
  configuration's corrected lead is above zero on five of the six levels at
  4 m.
- **The null F1 is about 0.7 of the observed F1 at 4 m**: 0.67 to 0.71 of it
  for both baselines and for lidaRtRee, and 0.74 to 0.76 for `multichm`.

The recall of each run's detections and of their shifted copies is in
`lidartree_null_recall.csv`. At native density and 4 m, lidaRtRee's recall is
0.567 and its copies' 0.405; the declared baseline's are 0.464 and 0.333.

Each lidaRtRee configuration minus each comparator in the recall above the
copies:

| Level | Arm | Reference | Difference in recall above the copies [interval] |
| --- | --- | --- | --- |
| native | lidaRtRee | CHM-VWF | +0.031 [+0.018, +0.045] |
| native | lidaRtRee | CHM-VWF, smoothing off | +0.030 [+0.018, +0.042] |
| native | lidaRtRee | multichm | +0.027 [+0.009, +0.049] |
| native | lidaRtRee, 5 m cutoff | CHM-VWF | +0.033 [+0.021, +0.046] |
| native | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.032 [+0.020, +0.044] |
| native | lidaRtRee, 5 m cutoff | multichm | +0.030 [+0.011, +0.050] |
| 8 | lidaRtRee | CHM-VWF | +0.046 [+0.033, +0.059] |
| 8 | lidaRtRee | CHM-VWF, smoothing off | −0.002 [−0.010, +0.006] |
| 8 | lidaRtRee | multichm | +0.009 [−0.010, +0.026] |
| 8 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.048 [+0.035, +0.061] |
| 8 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.000 [−0.009, +0.010] |
| 8 | lidaRtRee, 5 m cutoff | multichm | +0.011 [−0.008, +0.028] |
| 4 | lidaRtRee | CHM-VWF | +0.042 [+0.029, +0.055] |
| 4 | lidaRtRee | CHM-VWF, smoothing off | +0.006 [−0.003, +0.015] |
| 4 | lidaRtRee | multichm | +0.024 [+0.008, +0.039] |
| 4 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.041 [+0.029, +0.054] |
| 4 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.006 [−0.003, +0.015] |
| 4 | lidaRtRee, 5 m cutoff | multichm | +0.024 [+0.007, +0.039] |
| 3.2 | lidaRtRee | CHM-VWF | +0.038 [+0.026, +0.052] |
| 3.2 | lidaRtRee | CHM-VWF, smoothing off | +0.005 [−0.004, +0.015] |
| 3.2 | lidaRtRee | multichm | +0.007 [−0.009, +0.024] |
| 3.2 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.037 [+0.026, +0.051] |
| 3.2 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.004 [−0.006, +0.014] |
| 3.2 | lidaRtRee, 5 m cutoff | multichm | +0.006 [−0.010, +0.024] |
| 2 | lidaRtRee | CHM-VWF | +0.044 [+0.030, +0.058] |
| 2 | lidaRtRee | CHM-VWF, smoothing off | +0.004 [−0.005, +0.013] |
| 2 | lidaRtRee | multichm | +0.012 [−0.003, +0.027] |
| 2 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.044 [+0.031, +0.057] |
| 2 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.004 [−0.005, +0.012] |
| 2 | lidaRtRee, 5 m cutoff | multichm | +0.012 [−0.003, +0.026] |
| 1 | lidaRtRee | CHM-VWF | +0.027 [+0.014, +0.039] |
| 1 | lidaRtRee | CHM-VWF, smoothing off | +0.001 [−0.007, +0.008] |
| 1 | lidaRtRee | multichm | +0.001 [−0.015, +0.018] |
| 1 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.026 [+0.013, +0.039] |
| 1 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | −0.000 [−0.009, +0.008] |
| 1 | lidaRtRee, 5 m cutoff | multichm | −0.000 [−0.016, +0.017] |

lidaRtRee's recall above its shifted copies exceeds the declared baseline's
by 0.027 to 0.046 at every level, each interval above zero. Against the
unsmoothed baseline it is 0.030 higher at native density and within 0.006 on
the thinned levels, where no interval excludes zero.

## Regions and sites

Against the declared baseline:

| Level | California | Washington |
| --- | --- | --- |
| native | +0.011 [−0.012, +0.038] | +0.024 [+0.006, +0.043] |
| 8 | +0.030 [−0.005, +0.062] | +0.091 [+0.065, +0.117] |
| 4 | +0.019 [−0.013, +0.052] | +0.086 [+0.061, +0.111] |
| 3.2 | +0.028 [−0.005, +0.059] | +0.081 [+0.056, +0.109] |
| 2 | +0.036 [−0.001, +0.073] | +0.093 [+0.073, +0.114] |
| 1 | +0.002 [−0.032, +0.035] | +0.088 [+0.068, +0.106] |

Against the unsmoothed baseline, on the same raster:

| Level | California | Washington |
| --- | --- | --- |
| native | +0.016 [−0.005, +0.040] | +0.018 [+0.001, +0.037] |
| 8 | +0.005 [−0.014, +0.022] | +0.006 [−0.003, +0.016] |
| 4 | +0.004 [−0.007, +0.017] | +0.011 [+0.001, +0.021] |
| 3.2 | +0.006 [−0.010, +0.020] | +0.011 [+0.001, +0.022] |
| 2 | +0.012 [−0.001, +0.026] | +0.011 [+0.002, +0.021] |
| 1 | −0.006 [−0.025, +0.010] | +0.012 [+0.002, +0.020] |

Corrected for chance at 4 m:

| Level | Reference | California | Washington |
| --- | --- | --- | --- |
| native | CHM-VWF | +0.003 [−0.023, +0.032] | +0.020 [+0.001, +0.040] |
| native | CHM-VWF, smoothing off | +0.010 [−0.013, +0.038] | +0.017 [−0.002, +0.037] |
| native | multichm | −0.017 [−0.054, +0.027] | +0.054 [+0.030, +0.078] |
| 8 | CHM-VWF | +0.007 [−0.030, +0.041] | +0.053 [+0.031, +0.076] |
| 8 | CHM-VWF, smoothing off | +0.006 [−0.016, +0.025] | +0.000 [−0.012, +0.015] |
| 8 | multichm | +0.000 [−0.040, +0.041] | +0.057 [+0.028, +0.082] |
| 4 | CHM-VWF | −0.009 [−0.044, +0.028] | +0.050 [+0.028, +0.072] |
| 4 | CHM-VWF, smoothing off | +0.008 [−0.007, +0.023] | +0.007 [−0.008, +0.023] |
| 4 | multichm | −0.012 [−0.047, +0.021] | +0.074 [+0.049, +0.098] |
| 3.2 | CHM-VWF | +0.004 [−0.035, +0.039] | +0.040 [+0.016, +0.066] |
| 3.2 | CHM-VWF, smoothing off | +0.007 [−0.014, +0.025] | +0.007 [−0.006, +0.022] |
| 3.2 | multichm | −0.016 [−0.056, +0.023] | +0.050 [+0.023, +0.081] |
| 2 | CHM-VWF | +0.014 [−0.026, +0.055] | +0.055 [+0.035, +0.076] |
| 2 | CHM-VWF, smoothing off | +0.011 [−0.003, +0.027] | +0.009 [−0.005, +0.023] |
| 2 | multichm | +0.005 [−0.034, +0.038] | +0.060 [+0.036, +0.083] |
| 1 | CHM-VWF | −0.027 [−0.065, +0.012] | +0.044 [+0.023, +0.063] |
| 1 | CHM-VWF, smoothing off | −0.007 [−0.029, +0.011] | +0.008 [−0.006, +0.019] |
| 1 | multichm | −0.028 [−0.068, +0.013] | +0.058 [+0.032, +0.086] |

- **Against the declared baseline the lead is larger in Washington**: 0.081
  to 0.093 F1 on the thinned levels and 0.024 at native density. In
  California the estimates are +0.002 to +0.036 and every interval includes
  zero, in raw and in corrected F1: no measurable difference there, which is
  not the absence of one.
- **On the same raster neither region shows more than 0.018 F1.**
  California's intervals all include zero; Washington's lie above it on five
  levels, by at most 0.002. Most of the regional difference in the estimates
  against the declared baseline is therefore in what the baseline's smoothing
  costs. The two regions were not contrasted with an interval of their own.

By site, against the declared baseline:

| Level | SJER | SOAP | TEAK | WREF | ABBY |
| --- | --- | --- | --- | --- | --- |
| native | −0.025 [−0.102, +0.042] | −0.006 [−0.035, +0.026] | +0.046 [+0.006, +0.094] | +0.047 [+0.024, +0.070] | −0.000 [−0.024, +0.028] |
| 8 | −0.054 [−0.106, −0.015] | +0.025 [−0.039, +0.085] | +0.064 [+0.011, +0.105] | +0.058 [+0.032, +0.083] | +0.111 [+0.068, +0.160] |
| 4 | −0.049 [−0.117, +0.002] | +0.003 [−0.064, +0.067] | +0.052 [+0.006, +0.098] | +0.064 [+0.034, +0.087] | +0.096 [+0.055, +0.141] |
| 3.2 | −0.119 [−0.163, −0.047] | +0.017 [−0.043, +0.073] | +0.080 [+0.035, +0.115] | +0.056 [+0.030, +0.085] | +0.097 [+0.052, +0.146] |
| 2 | −0.057 [−0.125, −0.000] | +0.025 [−0.041, +0.102] | +0.069 [+0.021, +0.109] | +0.070 [+0.045, +0.095] | +0.108 [+0.078, +0.143] |
| 1 | −0.064 [−0.159, +0.016] | +0.031 [−0.029, +0.107] | −0.001 [−0.044, +0.046] | +0.060 [+0.041, +0.077] | +0.112 [+0.077, +0.141] |

WREF's intervals lie above zero at every level, and ABBY's and TEAK's at
five of the six; SOAP's all include zero. SJER, six plots of open oak
savanna, is the one site with intervals below zero, on three levels. With six
to 38 plots a site, these intervals are wide.

## Crown classes

Overstory is the dominant and codominant classes together, understory the
intermediate and suppressed ones. Each run's recall by class is in
`lidartree_strata.csv`; the table gives the changes against the comparators.

| Level | Arm | Reference | overstory | understory | dominant | codominant | intermediate | suppressed |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | lidaRtRee | CHM-VWF | +0.112 [+0.093, +0.131] | +0.073 [+0.045, +0.101] | +0.058 [+0.023, +0.093] | +0.124 [+0.102, +0.147] | +0.071 [+0.046, +0.099] | +0.100 [+0.000, +0.256] |
| native | lidaRtRee | CHM-VWF, smoothing off | +0.092 [+0.074, +0.111] | +0.069 [+0.042, +0.097] | +0.055 [+0.018, +0.089] | +0.101 [+0.079, +0.123] | +0.067 [+0.042, +0.094] | +0.100 [+0.000, +0.256] |
| native | lidaRtRee | multichm | +0.067 [+0.021, +0.109] | −0.096 [−0.163, −0.034] | +0.012 [−0.048, +0.077] | +0.079 [+0.025, +0.130] | −0.098 [−0.165, −0.034] | −0.075 [−0.191, +0.077] |
| native | lidaRtRee, 5 m cutoff | CHM-VWF | +0.102 [+0.083, +0.121] | +0.068 [+0.042, +0.096] | +0.040 [+0.003, +0.075] | +0.116 [+0.095, +0.138] | +0.065 [+0.041, +0.091] | +0.100 [+0.000, +0.256] |
| native | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.083 [+0.063, +0.101] | +0.064 [+0.039, +0.090] | +0.037 [+0.000, +0.072] | +0.093 [+0.071, +0.115] | +0.062 [+0.037, +0.087] | +0.100 [+0.000, +0.256] |
| native | lidaRtRee, 5 m cutoff | multichm | +0.057 [+0.009, +0.100] | −0.101 [−0.167, −0.039] | −0.006 [−0.064, +0.056] | +0.071 [+0.015, +0.123] | −0.103 [−0.169, −0.039] | −0.075 [−0.191, +0.077] |
| 8 | lidaRtRee | CHM-VWF | +0.208 [+0.179, +0.236] | +0.090 [+0.056, +0.125] | +0.161 [+0.112, +0.213] | +0.219 [+0.184, +0.251] | +0.096 [+0.060, +0.134] | +0.000 [+0.000, +0.000] |
| 8 | lidaRtRee | CHM-VWF, smoothing off | +0.006 [−0.008, +0.018] | +0.015 [−0.002, +0.031] | +0.017 [−0.009, +0.042] | +0.003 [−0.012, +0.018] | +0.018 [+0.000, +0.035] | −0.025 [−0.107, +0.000] |
| 8 | lidaRtRee | multichm | −0.008 [−0.052, +0.033] | −0.169 [−0.227, −0.114] | −0.014 [−0.062, +0.033] | −0.007 [−0.062, +0.042] | −0.161 [−0.222, −0.100] | −0.275 [−0.455, −0.105] |
| 8 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.200 [+0.171, +0.229] | +0.088 [+0.054, +0.122] | +0.138 [+0.085, +0.193] | +0.214 [+0.180, +0.246] | +0.094 [+0.058, +0.133] | +0.000 [+0.000, +0.000] |
| 8 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | −0.002 [−0.017, +0.011] | +0.014 [−0.003, +0.029] | −0.006 [−0.041, +0.025] | −0.001 [−0.017, +0.014] | +0.016 [−0.002, +0.033] | −0.025 [−0.107, +0.000] |
| 8 | lidaRtRee, 5 m cutoff | multichm | −0.016 [−0.061, +0.023] | −0.171 [−0.228, −0.115] | −0.037 [−0.087, +0.013] | −0.011 [−0.068, +0.038] | −0.163 [−0.224, −0.103] | −0.275 [−0.455, −0.105] |
| 4 | lidaRtRee | CHM-VWF | +0.201 [+0.170, +0.231] | +0.066 [+0.039, +0.095] | +0.170 [+0.125, +0.215] | +0.208 [+0.172, +0.242] | +0.071 [+0.041, +0.102] | +0.000 [+0.000, +0.000] |
| 4 | lidaRtRee | CHM-VWF, smoothing off | +0.018 [+0.002, +0.034] | +0.014 [−0.005, +0.031] | +0.017 [−0.015, +0.046] | +0.018 [+0.001, +0.037] | +0.014 [−0.005, +0.033] | +0.000 [+0.000, +0.000] |
| 4 | lidaRtRee | multichm | +0.006 [−0.040, +0.043] | −0.155 [−0.200, −0.103] | −0.026 [−0.072, +0.016] | +0.013 [−0.040, +0.058] | −0.143 [−0.190, −0.093] | −0.325 [−0.500, −0.123] |
| 4 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.190 [+0.158, +0.221] | +0.064 [+0.037, +0.093] | +0.147 [+0.102, +0.191] | +0.200 [+0.165, +0.233] | +0.069 [+0.040, +0.100] | +0.000 [+0.000, +0.000] |
| 4 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.007 [−0.010, +0.025] | +0.012 [−0.006, +0.029] | −0.006 [−0.046, +0.029] | +0.010 [−0.007, +0.028] | +0.013 [−0.006, +0.031] | +0.000 [+0.000, +0.000] |
| 4 | lidaRtRee, 5 m cutoff | multichm | −0.005 [−0.051, +0.034] | −0.157 [−0.203, −0.104] | −0.049 [−0.100, −0.003] | +0.005 [−0.049, +0.051] | −0.145 [−0.192, −0.096] | −0.325 [−0.500, −0.123] |
| 3.2 | lidaRtRee | CHM-VWF | +0.193 [+0.166, +0.219] | +0.071 [+0.039, +0.105] | +0.173 [+0.139, +0.212] | +0.197 [+0.166, +0.227] | +0.067 [+0.035, +0.100] | +0.125 [+0.021, +0.290] |
| 3.2 | lidaRtRee | CHM-VWF, smoothing off | +0.013 [+0.001, +0.027] | +0.019 [+0.002, +0.035] | +0.023 [+0.000, +0.047] | +0.011 [−0.004, +0.027] | +0.018 [+0.000, +0.036] | +0.025 [+0.000, +0.105] |
| 3.2 | lidaRtRee | multichm | −0.021 [−0.063, +0.016] | −0.160 [−0.207, −0.114] | −0.049 [−0.091, −0.010] | −0.015 [−0.067, +0.028] | −0.163 [−0.210, −0.119] | −0.125 [−0.289, +0.129] |
| 3.2 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.182 [+0.155, +0.208] | +0.068 [+0.036, +0.100] | +0.153 [+0.115, +0.193] | +0.189 [+0.159, +0.218] | +0.063 [+0.033, +0.094] | +0.125 [+0.021, +0.290] |
| 3.2 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.003 [−0.011, +0.016] | +0.015 [−0.002, +0.031] | +0.003 [−0.028, +0.032] | +0.003 [−0.013, +0.019] | +0.014 [−0.003, +0.031] | +0.025 [+0.000, +0.105] |
| 3.2 | lidaRtRee, 5 m cutoff | multichm | −0.032 [−0.073, +0.007] | −0.164 [−0.213, −0.119] | −0.069 [−0.112, −0.031] | −0.024 [−0.075, +0.020] | −0.167 [−0.213, −0.124] | −0.125 [−0.289, +0.129] |
| 2 | lidaRtRee | CHM-VWF | +0.194 [+0.171, +0.218] | +0.074 [+0.042, +0.108] | +0.153 [+0.113, +0.193] | +0.203 [+0.178, +0.229] | +0.076 [+0.040, +0.114] | +0.050 [+0.000, +0.167] |
| 2 | lidaRtRee | CHM-VWF, smoothing off | +0.009 [−0.003, +0.021] | +0.017 [−0.000, +0.036] | +0.009 [−0.022, +0.035] | +0.009 [−0.004, +0.021] | +0.016 [−0.002, +0.036] | +0.025 [+0.000, +0.100] |
| 2 | lidaRtRee | multichm | −0.011 [−0.053, +0.027] | −0.167 [−0.205, −0.128] | −0.061 [−0.107, −0.015] | +0.000 [−0.050, +0.043] | −0.170 [−0.210, −0.128] | −0.125 [−0.231, +0.035] |
| 2 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.185 [+0.161, +0.208] | +0.073 [+0.040, +0.105] | +0.138 [+0.097, +0.180] | +0.195 [+0.168, +0.221] | +0.074 [+0.038, +0.111] | +0.050 [+0.000, +0.167] |
| 2 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.000 [−0.014, +0.013] | +0.015 [−0.003, +0.033] | −0.006 [−0.043, +0.028] | +0.001 [−0.012, +0.014] | +0.014 [−0.004, +0.033] | +0.025 [+0.000, +0.100] |
| 2 | lidaRtRee, 5 m cutoff | multichm | −0.020 [−0.064, +0.018] | −0.169 [−0.206, −0.130] | −0.075 [−0.128, −0.024] | −0.008 [−0.060, +0.036] | −0.172 [−0.212, −0.130] | −0.125 [−0.231, +0.035] |
| 1 | lidaRtRee | CHM-VWF | +0.147 [+0.122, +0.169] | +0.095 [+0.064, +0.127] | +0.121 [+0.085, +0.162] | +0.153 [+0.124, +0.177] | +0.096 [+0.063, +0.129] | +0.075 [+0.000, +0.211] |
| 1 | lidaRtRee | CHM-VWF, smoothing off | +0.010 [−0.003, +0.023] | +0.015 [+0.002, +0.030] | +0.017 [−0.011, +0.046] | +0.009 [−0.007, +0.023] | +0.018 [+0.003, +0.035] | −0.025 [−0.083, +0.000] |
| 1 | lidaRtRee | multichm | −0.053 [−0.094, −0.021] | −0.147 [−0.196, −0.096] | −0.066 [−0.104, −0.024] | −0.050 [−0.098, −0.011] | −0.145 [−0.195, −0.093] | −0.175 [−0.341, +0.000] |
| 1 | lidaRtRee, 5 m cutoff | CHM-VWF | +0.137 [+0.111, +0.160] | +0.093 [+0.062, +0.125] | +0.101 [+0.057, +0.144] | +0.145 [+0.116, +0.170] | +0.094 [+0.062, +0.127] | +0.075 [+0.000, +0.211] |
| 1 | lidaRtRee, 5 m cutoff | CHM-VWF, smoothing off | +0.000 [−0.015, +0.014] | +0.014 [+0.000, +0.030] | −0.003 [−0.040, +0.030] | +0.001 [−0.017, +0.017] | +0.016 [+0.002, +0.034] | −0.025 [−0.083, +0.000] |
| 1 | lidaRtRee, 5 m cutoff | multichm | −0.064 [−0.105, −0.030] | −0.149 [−0.196, −0.100] | −0.086 [−0.130, −0.042] | −0.058 [−0.108, −0.018] | −0.147 [−0.195, −0.097] | −0.175 [−0.341, +0.000] |

Against the declared baseline lidaRtRee's recall is higher in the overstory
and in the understory at every level. Against the unsmoothed baseline it is
higher in both at native density (overstory +0.092, understory +0.069) and
within 0.02 of it below. Against `multichm` its understory recall is 0.10 to
0.17 lower at every level. The suppressed class holds 40 stems, so one match
moves its recall by 0.025.

## Censused subplots

On the nominal plot cores a detection of an unmapped tree counts as
commission. Inside the censused subplot interiors of 57 plots every stem of
at least 10 cm diameter is mapped; the plots are those of the census
declaration behind the benchmark's headline censused scores
([censused-subplot study](census-support-results.md)). No chance null is
computed there, and the intervals resample those 57 plots in a draw of their
own.

| Level | Arm | Plots | F1 [interval] | Recall | Precision |
| --- | --- | --- | --- | --- | --- |
| native | CHM-VWF | 57 | 0.608 [0.566, 0.651] | 0.499 | 0.779 |
| native | CHM-VWF, smoothing off | 57 | 0.619 [0.575, 0.661] | 0.519 | 0.766 |
| native | multichm | 57 | 0.597 [0.570, 0.626] | 0.563 | 0.636 |
| native | lidaRtRee | 57 | 0.650 [0.609, 0.691] | 0.595 | 0.716 |
| native | lidaRtRee, 5 m cutoff | 57 | 0.668 [0.627, 0.708] | 0.589 | 0.772 |
| native | lidaRtRee, smoothed raster | 57 | 0.640 [0.601, 0.682] | 0.574 | 0.724 |
| native | lidaRtRee, 0.5 m raster | 57 | 0.647 [0.609, 0.684] | 0.559 | 0.769 |
| 8 | CHM-VWF | 57 | 0.502 [0.456, 0.548] | 0.355 | 0.859 |
| 8 | CHM-VWF, smoothing off | 57 | 0.623 [0.581, 0.666] | 0.529 | 0.758 |
| 8 | multichm | 57 | 0.603 [0.577, 0.633] | 0.575 | 0.634 |
| 8 | lidaRtRee | 57 | 0.634 [0.593, 0.677] | 0.541 | 0.766 |
| 8 | lidaRtRee, 5 m cutoff | 57 | 0.646 [0.603, 0.689] | 0.536 | 0.813 |
| 8 | lidaRtRee, smoothed raster | 57 | 0.513 [0.465, 0.558] | 0.368 | 0.848 |
| 4 | CHM-VWF | 57 | 0.504 [0.455, 0.550] | 0.357 | 0.858 |
| 4 | CHM-VWF, smoothing off | 57 | 0.606 [0.565, 0.646] | 0.510 | 0.746 |
| 4 | multichm | 57 | 0.589 [0.566, 0.613] | 0.561 | 0.621 |
| 4 | lidaRtRee | 57 | 0.633 [0.593, 0.672] | 0.537 | 0.771 |
| 4 | lidaRtRee, 5 m cutoff | 57 | 0.645 [0.605, 0.683] | 0.533 | 0.816 |
| 4 | lidaRtRee, smoothed raster | 57 | 0.513 [0.466, 0.561] | 0.364 | 0.871 |
| 3.2 | CHM-VWF | 57 | 0.495 [0.450, 0.538] | 0.347 | 0.862 |
| 3.2 | CHM-VWF, smoothing off | 57 | 0.612 [0.570, 0.656] | 0.513 | 0.758 |
| 3.2 | multichm | 57 | 0.603 [0.578, 0.627] | 0.572 | 0.636 |
| 3.2 | lidaRtRee | 57 | 0.618 [0.573, 0.663] | 0.517 | 0.769 |
| 3.2 | lidaRtRee, 5 m cutoff | 57 | 0.626 [0.581, 0.672] | 0.509 | 0.814 |
| 3.2 | lidaRtRee, smoothed raster | 57 | 0.503 [0.454, 0.551] | 0.356 | 0.854 |
| 2 | CHM-VWF | 57 | 0.481 [0.435, 0.527] | 0.334 | 0.863 |
| 2 | CHM-VWF, smoothing off | 57 | 0.613 [0.572, 0.656] | 0.513 | 0.762 |
| 2 | multichm | 57 | 0.568 [0.544, 0.594] | 0.542 | 0.598 |
| 2 | lidaRtRee | 57 | 0.625 [0.587, 0.663] | 0.523 | 0.777 |
| 2 | lidaRtRee, 5 m cutoff | 57 | 0.633 [0.594, 0.670] | 0.516 | 0.818 |
| 2 | lidaRtRee, smoothed raster | 57 | 0.491 [0.444, 0.538] | 0.340 | 0.883 |
| 1 | CHM-VWF | 57 | 0.475 [0.440, 0.511] | 0.327 | 0.867 |
| 1 | CHM-VWF, smoothing off | 57 | 0.569 [0.525, 0.611] | 0.450 | 0.772 |
| 1 | multichm | 57 | 0.566 [0.539, 0.590] | 0.524 | 0.615 |
| 1 | lidaRtRee | 57 | 0.572 [0.531, 0.612] | 0.457 | 0.765 |
| 1 | lidaRtRee, 5 m cutoff | 57 | 0.580 [0.538, 0.623] | 0.451 | 0.812 |
| 1 | lidaRtRee, smoothed raster | 57 | 0.485 [0.452, 0.520] | 0.336 | 0.870 |

Every configuration minus every comparator in F1 inside the censused
subplots:

| Level | Configuration | CHM-VWF | CHM-VWF, smoothing off | multichm |
| --- | --- | --- | --- | --- |
| native | lidaRtRee | +0.042 [+0.019, +0.064] | +0.031 [+0.009, +0.054] | +0.053 [+0.013, +0.089] |
| native | lidaRtRee, 5 m cutoff | +0.060 [+0.038, +0.082] | +0.049 [+0.028, +0.070] | +0.071 [+0.030, +0.106] |
| native | lidaRtRee, smoothed raster | +0.032 [+0.011, +0.055] | +0.021 [−0.003, +0.047] | +0.043 [+0.004, +0.080] |
| native | lidaRtRee, 0.5 m raster | +0.039 [+0.020, +0.058] | +0.028 [+0.010, +0.048] | +0.050 [+0.013, +0.086] |
| 8 | lidaRtRee | +0.132 [+0.097, +0.174] | +0.011 [−0.002, +0.024] | +0.031 [−0.009, +0.072] |
| 8 | lidaRtRee, 5 m cutoff | +0.144 [+0.110, +0.183] | +0.023 [+0.006, +0.038] | +0.043 [−0.000, +0.083] |
| 8 | lidaRtRee, smoothed raster | +0.011 [+0.002, +0.020] | −0.110 [−0.154, −0.071] | −0.090 [−0.135, −0.049] |
| 4 | lidaRtRee | +0.129 [+0.091, +0.169] | +0.027 [+0.013, +0.040] | +0.044 [+0.006, +0.079] |
| 4 | lidaRtRee, 5 m cutoff | +0.140 [+0.103, +0.181] | +0.039 [+0.025, +0.052] | +0.055 [+0.018, +0.090] |
| 4 | lidaRtRee, smoothed raster | +0.009 [−0.000, +0.019] | −0.093 [−0.128, −0.061] | −0.076 [−0.119, −0.034] |
| 3.2 | lidaRtRee | +0.123 [+0.088, +0.162] | +0.006 [−0.009, +0.020] | +0.016 [−0.028, +0.055] |
| 3.2 | lidaRtRee, 5 m cutoff | +0.132 [+0.095, +0.170] | +0.014 [−0.003, +0.030] | +0.024 [−0.021, +0.065] |
| 3.2 | lidaRtRee, smoothed raster | +0.008 [−0.003, +0.017] | −0.110 [−0.153, −0.073] | −0.100 [−0.145, −0.058] |
| 2 | lidaRtRee | +0.144 [+0.112, +0.178] | +0.012 [+0.002, +0.022] | +0.057 [+0.018, +0.095] |
| 2 | lidaRtRee, 5 m cutoff | +0.152 [+0.119, +0.189] | +0.020 [+0.008, +0.032] | +0.064 [+0.026, +0.102] |
| 2 | lidaRtRee, smoothed raster | +0.010 [+0.002, +0.018] | −0.122 [−0.155, −0.094] | −0.077 [−0.124, −0.033] |
| 1 | lidaRtRee | +0.097 [+0.069, +0.122] | +0.003 [−0.010, +0.016] | +0.007 [−0.031, +0.040] |
| 1 | lidaRtRee, 5 m cutoff | +0.105 [+0.078, +0.131] | +0.011 [−0.004, +0.025] | +0.015 [−0.026, +0.050] |
| 1 | lidaRtRee, smoothed raster | +0.010 [−0.000, +0.020] | −0.084 [−0.110, −0.057] | −0.081 [−0.116, −0.045] |

- **Against the declared baseline** lidaRtRee is 0.042 F1 higher at native
  density and 0.097 to 0.144 higher below it, larger differences than on the
  nominal cores and of the same sign.
- **Against the unsmoothed baseline** it is 0.031 higher at native density
  (+0.031 [+0.009, +0.054]) and 0.003 to 0.027 higher below it, with
  intervals above zero on two of the five thinned levels.
- **On the smoothed raster** lidaRtRee is 0.008 to 0.011 above the declared
  baseline on the thinned levels, close to the 0.003 to 0.009 of the nominal
  cores.
- **Against `multichm`** it is higher on three of the six levels: +0.053
  [+0.013, +0.089] at native density, +0.044 [+0.006, +0.079] at level 4 and
  +0.057 [+0.018, +0.095] at level 2.

## Coordinates, heights, edges and runtime

What the smoke tests looked at before the protocol was written, counted here
over every call of the run where the run recorded it. The rows are the
primary configuration; the others are in `lidartree_calls.csv`.

| Level | Configuration | Cells | Copied | No apex | Median secs | Max secs | Median share of empty cells | Min edge (m) | Warnings |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | lidaRtRee | 106 | 0 | 0 | 0.38 | 0.87 | 0.025 | 25.00 | 0 |
| 8 | lidaRtRee | 106 | 0 | 0 | 0.12 | 0.29 | 0.049 | 25.00 | 0 |
| 4 | lidaRtRee | 106 | 0 | 0 | 0.11 | 0.25 | 0.049 | 25.00 | 0 |
| 3.2 | lidaRtRee | 106 | 0 | 0 | 0.12 | 0.28 | 0.048 | 25.00 | 0 |
| 2 | lidaRtRee | 106 | 0 | 0 | 0.11 | 0.24 | 0.047 | 25.00 | 0 |
| 1 | lidaRtRee | 106 | 0 | 0 | 0.11 | 0.27 | 0.047 | 24.99 | 0 |

- **Coordinates.** Tops are cell centres in the clip's projected coordinates;
  no call returned a coordinate that is not finite.
- **Heights.** A stored height is the closed image's value at the top. A
  closing can only raise a cell, so a height is never below the raster's
  value there. By how much it exceeds it was not recorded by the run.
- **Edges.** Every plot core lies at least 24.99 m inside its raster, further
  than the 5.5 m the dominance test reaches plus the 4 m matching radius. The
  package pads the raster by repeating its edge values before filtering. A
  median 2.5% of the pit-filled raster's cells are empty at native density
  and 4.7 to 4.9% on the thinned levels; the package sets them to 0.
- **Runtime.** A `tree_detection()` call of the primary configuration takes a
  median 0.38 s at native density, where 88 of the 106 rasters are at 0.25 m,
  and 0.11 to 0.12 s on the thinned levels' 0.5 m rasters, at most 0.87 s,
  timed while ten processes ran side by side.
- **Failures.** None: no error, no warning and no call without a treetop in
  2,968 result rows.

## Repeatability

lasR's canopy model is not identical from run to run on a few clips, and the
package's tie-breaking noise depends on the seed. The whole detection was
repeated twice, once with the same seeds and once with other seeds
(`seed_for(site, plot, rung, salt = 1)`). For the primary configuration:

| Comparison | Level | Configuration | Cells | Identical apex sets | Equal counts | Apexes in one run only | Of them in the cores | F1 first run | F1 second run | Difference |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| repeat | native | lidaRtRee | 106 | 101 | 106 | 17 | 0 | 0.470 | 0.470 | +0.000 |
| repeat | 8 | lidaRtRee | 106 | 106 | 106 | 0 | 0 | 0.469 | 0.469 | +0.000 |
| repeat | 4 | lidaRtRee | 106 | 104 | 106 | 7 | 2 | 0.462 | 0.462 | +0.000 |
| repeat | 3.2 | lidaRtRee | 106 | 106 | 106 | 0 | 0 | 0.458 | 0.458 | +0.000 |
| repeat | 2 | lidaRtRee | 106 | 106 | 106 | 0 | 0 | 0.460 | 0.460 | +0.000 |
| repeat | 1 | lidaRtRee | 106 | 106 | 106 | 0 | 0 | 0.438 | 0.438 | +0.000 |
| other_seed | native | lidaRtRee | 106 | 94 | 105 | 31 | 7 | 0.470 | 0.470 | +0.000 |
| other_seed | 8 | lidaRtRee | 106 | 100 | 106 | 16 | 0 | 0.469 | 0.469 | +0.000 |
| other_seed | 4 | lidaRtRee | 106 | 99 | 106 | 16 | 2 | 0.462 | 0.462 | +0.000 |
| other_seed | 3.2 | lidaRtRee | 106 | 100 | 104 | 10 | 2 | 0.458 | 0.458 | +0.000 |
| other_seed | 2 | lidaRtRee | 106 | 100 | 106 | 8 | 0 | 0.460 | 0.460 | +0.000 |
| other_seed | 1 | lidaRtRee | 106 | 100 | 106 | 8 | 0 | 0.438 | 0.438 | +0.000 |

- **Same seeds.** Every cell of every configuration has the same scored
  counts in both runs. The apex sets differ in up to five cells of a level,
  by up to 17 apexes, of which at most two lie inside a plot core.
- **Other seeds.** At most two cells of a level change a scored count, and up
  to 33 apexes of a configuration and level are in one run only, at most
  seven of them inside a core. No pooled F1 changes at three decimals.
- **The canopy model.** `tree_detection()` returns the same tops for the same
  raster and seed, which the smoke tests and the unit tests check, so with the
  seeds fixed only the raster can differ between two runs. The baseline tops
  of the same lasR calls, which do not depend on the seed, show that the
  raster does differ: they have the first run's scored counts in every cell
  of the six levels, and another number of tops in two cells of the same-seed
  repeat and in three of the other-seed run (`lidartree_repeat.csv`, added
  after the first score). lidaRtRee's apexes moved in more cells than those.

## Compute

Timed with the harness of the [compute-cost study](compute-cost-results.md)
on its nine plots at native density (45,465 to 173,650 points), one call at a
time, with CHM-VWF re-timed in the same session:

| Run | Plots | Median wall, s | Maximum wall, s | Median detection, s | Peak host RSS, MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| CHM-VWF | 9 | 2.9 | 3.6 | 0.81 | 303 |
| lidaRtRee (primary) | 9 | 3.6 | 4.3 | 1.48 | 348 |

The wall time includes starting R and reading the clip. The detection step
is the lasR canopy model with its local maxima for CHM-VWF, and the same call
followed by `tree_detection()` for lidaRtRee.

## Limits

- **Post hoc, and the primary comparison was partly foreseeable.** The
  settings were fixed before the arm was scored, but after the five-site
  results of the paper's arms and the cost of the baseline's smoothing were
  known. Below native density the primary pair differs in the raster as well
  as in the rule, so its lead there says little about the rule; the
  same-raster pairs do. The arm is a sensitivity row, not a benchmark arm.
- **One canopy model, and not the package as shipped.** lidaRtRee was given
  the baseline's raster so that the comparison isolates the rule that picks
  the maxima, with a 2 m cutoff in place of its default 5 m. The package's
  own path from a point cloud (the highest return per cell of a 1 m raster by
  default) was not run.
- **Defaults, not a search.** No argument was tuned. The closing is sized in
  cells, so its metric size follows the benchmark's resolution rule; the
  0.5 m configuration shows that this moves the detection count at native
  density, with no measurable change in F1.
- **The height cutoff confounds the 5 m configuration's comparisons.** Part
  of its lead over detectors that keep tops down to 2 m is the cutoff: most of
  it against the unsmoothed baseline below native density and against
  `multichm`, about half against the unsmoothed baseline at native density,
  and next to none against the declared baseline below native density. The
  matched-cutoff rows were added after the first score and have no chance
  null.
- **Heights come from different surfaces.** lidaRtRee's are from the closed
  image, the declared baseline's below 8 first returns/m² from the smoothed
  raster and `multichm`'s from its layer rasters. A height cutoff and the
  matcher's height gate therefore act on different surfaces in different
  detectors.
- **Many unadjusted intervals.** Only the six primary differences have
  adjusted intervals, and the adjustment removes the native-density reading.
  The secondary tables hold several hundred intervals at the 95% level, one
  in twenty of which would exclude zero by chance alone; counts such as
  "three of the five intervals" describe them and are not tests.
- **The levels are not independent.** The six levels are the same 106 plots,
  and the thinned ones are thinnings of the same clips. A result at every
  level is not six replications.
- **Chance agreement is large.** The null F1 is about 0.7 of the observed F1
  at 4 m. The baseline's smoothing costs 0.057 to 0.068 in raw F1 on the
  thinned levels and 0.020 to 0.037 in corrected F1.
- **Incomplete reference.** On the nominal cores unmapped trees count as
  commission, which penalises the run with more detections. The censused
  subplots answer that without a chance null, and stems under 10 cm diameter
  count as commission there as well.
- **Five sites.** The bootstrap resamples plots within the five sites, which
  are fixed. The intervals say nothing about other sites or forest types, and
  the regions differ.
- **Repeatability is to the scored counts.** lasR's canopy model moved a few
  apexes between two runs with the same seeds; no scored count of a
  configuration changed.

## Outputs

Under `<work>/lidartree_runs/`: the job directories `lidartree` (the 2021
root) and `lidartree_ql2` (the QL2 root), each with the four configurations'
result rows, the baseline tops of the same lasR calls
(`lidartree_parity.csv`), the failure and warning logs, the stored apexes,
the chance nulls and the censused scores. `analysis/` holds the pooled
tables: `lidartree_checks.csv`, `lidartree_pooled.csv`,
`lidartree_contrasts.csv`, `lidartree_primary_adjusted.csv`,
`lidartree_interaction.csv`, `lidartree_strata{,_contrasts}.csv`,
`lidartree_corrected{,_contrasts}.csv`,
`lidartree_null_recall{,_contrasts}.csv`, `lidartree_census{,_contrasts}.csv`,
`lidartree_heights.csv`, `lidartree_cutoff{,_contrasts}.csv`,
`lidartree_calls.csv`, `lidartree_failures_all.csv`, `lidartree_repeat.csv`
and `lidartree_tables.md`, from which the tables above are copied. Rows that
a table here leaves out, such as each configuration's recall and precision
against each comparator, are in those files. The repeats are under
`<work>/lidartree_runs_repeat/` and `<work>/lidartree_runs_seed1/`.

## Reproduce

lidaRtRee 4.0.9 and imager 1.0.8 are not among the benchmark's pinned
packages. Install them in a library of their own and name it with `RLIB=`:

```sh
bash scripts/run_lidartree_arm.sh WORK=<work> RLIB=<library> \
  STAGES=detect,null,census
bash scripts/run_lidartree_arm.sh WORK=<work> RLIB=<library> STAGES=detect \
  OUT=<work>/lidartree_runs_repeat
bash scripts/run_lidartree_arm.sh WORK=<work> RLIB=<library> STAGES=detect \
  OUT=<work>/lidartree_runs_seed1 SEED_SALT=1
bash scripts/run_lidartree_arm.sh WORK=<work> STAGES=analyze \
  REPEAT=<work>/lidartree_runs_repeat OTHER_SEED=<work>/lidartree_runs_seed1
R_LIBS=<library> bash scripts/compute_cost.sh OUT=<new dir> WORK=<work> \
  ARMS=chm_vwf,lidartree
```

The detection took three minutes with ten processes, the chance nulls four
and a half minutes with twelve workers, and the analysis about a minute. The
run needs the sealed roots, the paper's job directories and the unsmoothed
baseline's job directories of the baseline smoothing study.
