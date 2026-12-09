# Fixed-window control of the CHM-VWF baseline

Run on 7 December 2026 on the frozen five-site `adopted` population (106
plots, 2,525 stems), under a
[protocol](../docs/fixed-window-control-protocol.md) fixed before the control
was scored. The benchmark's baseline, CHM-VWF, searches its canopy height
model with a window that widens with height: 0.1 h + 3 m, clamped to 3–5 m.
The control replaces that window with a constant one and changes nothing else,
to measure how much the variable window earns.

The control is post hoc and outside the paper's twelve arms. It changes no
table of the paper, and CHM-VWF as declared stays the baseline: a window chosen
after the five-site results are known would be tuned on the test set. Analyses
added after the first score are labelled where they appear.

## Summary

- **At native density the 2.5 m control scores 0.02 to 0.03 F1 lower at the
  4 m radius. These are the two of the twelve primary readings that favour the
  variable window, and in raw F1 neither survives adjustment.** The control
  scores 0.427 against 0.450 (−0.024 [−0.046, −0.001]), and −0.027 [−0.049,
  −0.005] with the baseline's smoothing off. It makes 1.8 times as many
  detections: recall rises by 0.16 and precision falls by 0.11. The raw
  difference is not measurable at the 2 m radius, in either region alone or
  inside the censused subplots (+0.001 [−0.039, +0.040]), and adjusted for the
  twelve comparisons both intervals include zero. Corrected for chance the
  control is lower at both radii: −0.032 [−0.054, −0.011] at 4 m and −0.030
  [−0.047, −0.013] at 2 m under the declared rule.
- **Below native density the difference depends on the smoothing setting.**
  With the declared rule the control scores 0.020 to 0.026 F1 higher than the
  variable window on all five thinned levels, and the adjusted intervals stay
  above zero. With the smoothing off there is no measurable difference (−0.016
  to +0.009). Paired between the two settings, the difference under the rule
  exceeds the difference without it by 0.014 to 0.042 F1 on the thinned
  levels, each interval above zero, and by 0.040 [+0.002, +0.069] on the 18
  plots that the rule smooths at native density (added after the first score).
- **In raw F1 a constant 3 m window does as well as the variable window or
  better.** It is within 0.006 where the canopy model is not smoothed, except at
  0.6 pulses/m² (+0.012 [+0.000, +0.023]), and 0.016 to 0.021 higher on every
  thinned level under the smoothing rule. Corrected for chance at 4 m with the
  smoothing off it is 0.007 to 0.020 lower, with an interval below zero on
  three levels. The 5 m bracket is 0.003 to 0.013 lower in raw F1 throughout.
  The brackets bound the effect of the height dependence without isolating it.
- **Shifted copies of the control's detections gain most of the recall it
  gains.** At native density and 4 m its recall rises by 0.156 and its shifted
  copies' by 0.133, which leaves 0.023 [+0.008, +0.037] above them (added
  after the first score). With the smoothing off the control's corrected F1
  at 4 m is 0.012 to 0.035 lower than the variable window's on every level,
  the interval below zero on five of six; with the declared rule it is 0.032
  lower at native density, and on the thinned levels a corrected gain of
  0.009 to 0.017 remains.
- **The smoothing rule remains the larger lever** (a comparison across the
  two settings, added after the first score). Turning it off moves the
  variable-window baseline by 0.057 to 0.068 F1 on the thinned levels
  ([baseline smoothing study](baseline-smoothing-sensitivity-results.md));
  changing the window moves it by at most 0.03. On the thinned levels no
  constant window under the declared rule reaches the unsmoothed variable
  window.
- **Two detectors proposed with this control were not run.** `LayerStacking()`
  and `lmfx()` of lidRplugins do not execute with the pinned packages.

## The control

CHM-VWF's own pipeline with one constant window diameter in place of the
height-dependent one: the same lasR canopy model (0.25 m where the clip holds
at least 8 first returns/m², else 0.5 m, pit-filled), the same smoothing rule
and the same 2 m height cutoff. Three windows were fixed in the protocol:

- **2.5 m**, the primary control, smaller than any window the variable rule
  uses;
- **3 m** and **5 m**, brackets at the clamp limits of the variable rule.
  Above 20 m the 5 m bracket applies the same window as the baseline. With the
  2 m height cutoff the smallest window the rule applies is 3.2 m, so the 3 m
  bracket is slightly smaller than any of its windows; the protocol calls 3 m
  the smallest window the rule uses.

Each window ran under both smoothing settings, as the baseline does in the
paper: with the declared smoothing rule (a circular moving mean 3 m across
below 8 first returns/m²) and with the smoothing off. Every difference below
is a window minus the variable window under the same smoothing setting.

Rungs are named by their all-return target in points/m²; `3.2` is the QL2
rung, frozen in its own sealed root. Densities are whole-clip medians of first
returns, as in the baseline smoothing study: 9.8 pulses/m² at native density,
then 4.7, 2.5, 2.0, 1.3 and 0.6. The paper names the same levels by the medians
inside the scored plot cores. At native density the two smoothing settings
differ only on the 18 plots whose clips hold fewer than 8 first returns/m².

Scores are on the nominal plot core with the benchmark's matcher (greedy
one-to-one within 4 m, with the height gate), pooled by summed counts.
Intervals are the master tables' paired plot bootstrap: 1,000 draws, plots
resampled within site, the same resamples for every run. A bound printed as
+0.000 or −0.000 lies on that side of zero, except in the crown-class tables,
where +0.000 is exactly zero.

The whole control was run a second time on 7 December 2026, after the first
run's results had been read. The second run changes no setting: it records the
smoothing threshold in every control row, which the first did not, and the
tables below are from it. The two runs hold the same scored counts in all
4,452 control cells. In 58 of them lasR returned slightly different apexes:
131 apexes are in one run only, 20 of them inside a scored core, where the two
runs' apexes lie within 0.25 m of each other and within 0.09 m in height. The
pooled scores, differences, crown-class and censused tables of the two runs
are identical. Their chance-corrected values differ by less than 10⁻⁴, and no
printed value changes.

## Checks

The protocol's four checks ran before any table was written, and all passed.

| Check | Compared | Result |
| --- | --- | --- |
| The modified driver repeats the paper's cells | 1,484 cells: the declared and the unsmoothed baseline re-run with the variable window, on both sealed roots | 1,483 identical in reference, true positives, detections and matched detections; one cell (SJER_053, native density, smoothing off) holds 23 detections against 22 with the same matches, the run-to-run variation the protocol allows |
| The QL2 runs read the same native clips | 848 native cells: the eight runs' QL2 directories against their main directories | All identical |
| One sealed root per comparison | 100 detection directories: 20 job directories at five sites | All carry their root's stamp |
| Equal support | Eight runs at six levels | Every run scored the same 106 plots with the same reference counts |

Further checks tie the tables to the runs. Every control row carries its
window and the smoothing threshold of its run, and no baseline row carries
either. Every chance-null re-score repeats its run's own result rows: no cell
of 530, or of 106 at the QL2 rung, differs in any of the 12 control
directories. The null cells at both radii and the censused scores hold the
detection and reference counts of the result rows they are pooled with, and
each run's corrected F1 in the tables equals that run's own null summary to
within 10⁻¹⁵.

## Scores

With the declared smoothing rule:

| Rung | Pulses/m² (median) | variable F1 | variable recall | variable precision | variable detections | 2.5 m F1 | 2.5 m recall | 2.5 m precision | 2.5 m detections | 3 m F1 | 3 m recall | 3 m precision | 3 m detections | 5 m F1 | 5 m recall | 5 m precision | 5 m detections |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | 9.78 | 0.450 [0.423, 0.478] | 0.464 | 0.438 | 2475 | 0.427 [0.395, 0.456] | 0.621 | 0.325 | 4520 | 0.454 [0.424, 0.480] | 0.561 | 0.381 | 3472 | 0.442 [0.418, 0.465] | 0.408 | 0.483 | 1965 |
| 8 | 4.72 | 0.395 [0.370, 0.420] | 0.327 | 0.500 | 1510 | 0.421 [0.396, 0.446] | 0.365 | 0.497 | 1696 | 0.416 [0.392, 0.440] | 0.358 | 0.496 | 1668 | 0.382 [0.359, 0.405] | 0.307 | 0.506 | 1402 |
| 4 | 2.48 | 0.396 [0.371, 0.421] | 0.328 | 0.499 | 1498 | 0.416 [0.390, 0.441] | 0.359 | 0.494 | 1667 | 0.412 [0.387, 0.436] | 0.353 | 0.495 | 1638 | 0.383 [0.358, 0.407] | 0.307 | 0.508 | 1377 |
| 3.2 | 2.00 | 0.392 [0.365, 0.416] | 0.321 | 0.502 | 1463 | 0.414 [0.386, 0.440] | 0.359 | 0.488 | 1682 | 0.411 [0.384, 0.438] | 0.354 | 0.492 | 1643 | 0.381 [0.355, 0.404] | 0.303 | 0.511 | 1355 |
| 2 | 1.27 | 0.383 [0.357, 0.408] | 0.311 | 0.499 | 1424 | 0.407 [0.382, 0.433] | 0.346 | 0.494 | 1602 | 0.402 [0.377, 0.427] | 0.339 | 0.493 | 1572 | 0.377 [0.352, 0.402] | 0.297 | 0.516 | 1317 |
| 1 | 0.64 | 0.374 [0.353, 0.396] | 0.296 | 0.506 | 1337 | 0.397 [0.377, 0.420] | 0.329 | 0.502 | 1507 | 0.395 [0.374, 0.417] | 0.325 | 0.503 | 1481 | 0.366 [0.344, 0.389] | 0.285 | 0.512 | 1267 |

With the smoothing off:

| Rung | Pulses/m² (median) | variable F1 | variable recall | variable precision | variable detections | 2.5 m F1 | 2.5 m recall | 2.5 m precision | 2.5 m detections | 3 m F1 | 3 m recall | 3 m precision | 3 m detections | 5 m F1 | 5 m recall | 5 m precision | 5 m detections |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | 9.78 | 0.454 [0.426, 0.480] | 0.480 | 0.430 | 2611 | 0.426 [0.397, 0.453] | 0.646 | 0.318 | 4820 | 0.454 [0.426, 0.479] | 0.585 | 0.371 | 3725 | 0.450 [0.426, 0.473] | 0.424 | 0.480 | 2065 |
| 8 | 4.72 | 0.463 [0.437, 0.489] | 0.497 | 0.434 | 2653 | 0.447 [0.420, 0.472] | 0.623 | 0.349 | 4185 | 0.458 [0.432, 0.482] | 0.598 | 0.371 | 3786 | 0.454 [0.430, 0.476] | 0.442 | 0.467 | 2183 |
| 4 | 2.48 | 0.453 [0.427, 0.479] | 0.478 | 0.431 | 2571 | 0.440 [0.414, 0.464] | 0.612 | 0.344 | 4195 | 0.450 [0.425, 0.475] | 0.590 | 0.364 | 3787 | 0.442 [0.417, 0.466] | 0.429 | 0.457 | 2167 |
| 3.2 | 2.00 | 0.448 [0.423, 0.473] | 0.469 | 0.430 | 2529 | 0.442 [0.415, 0.467] | 0.600 | 0.350 | 4010 | 0.449 [0.421, 0.473] | 0.578 | 0.367 | 3674 | 0.442 [0.419, 0.465] | 0.424 | 0.462 | 2122 |
| 2 | 1.27 | 0.449 [0.424, 0.473] | 0.463 | 0.436 | 2449 | 0.446 [0.419, 0.470] | 0.585 | 0.361 | 3776 | 0.450 [0.424, 0.473] | 0.560 | 0.377 | 3461 | 0.438 [0.415, 0.461] | 0.419 | 0.460 | 2082 |
| 1 | 0.64 | 0.431 [0.406, 0.456] | 0.419 | 0.445 | 2152 | 0.441 [0.417, 0.466] | 0.525 | 0.380 | 3234 | 0.443 [0.419, 0.468] | 0.507 | 0.393 | 3002 | 0.421 [0.397, 0.445] | 0.385 | 0.463 | 1886 |

## The 2.5 m control against the variable window

The primary comparison: twelve paired differences in F1, read as the protocol
declared. The variable window earns F1 where the interval lies below zero,
costs F1 where it lies above, and there is no measurable difference where it
includes zero. The intervals are not adjusted for the twelve comparisons.

With the declared smoothing rule (the 3 m and 5 m rows are the brackets):

| Rung | Window | F1 change | Recall change | Precision change | Detection ratio | Reading |
| --- | --- | --- | --- | --- | --- | --- |
| native | 2.5 m | −0.024 [−0.046, −0.001] | +0.156 [+0.132, +0.180] | −0.113 [−0.131, −0.096] | 1.83 | variable window earns F1 |
| native | 3 m | +0.003 [−0.011, +0.019] | +0.097 [+0.082, +0.112] | −0.057 [−0.069, −0.046] | 1.40 |  |
| native | 5 m | −0.008 [−0.019, +0.002] | −0.057 [−0.071, −0.044] | +0.046 [+0.034, +0.058] | 0.79 |  |
| 8 | 2.5 m | +0.026 [+0.019, +0.033] | +0.038 [+0.031, +0.046] | −0.003 [−0.010, +0.004] | 1.12 | variable window costs F1 |
| 8 | 3 m | +0.021 [+0.013, +0.028] | +0.031 [+0.024, +0.039] | −0.004 [−0.011, +0.003] | 1.10 |  |
| 8 | 5 m | −0.013 [−0.018, −0.008] | −0.020 [−0.026, −0.014] | +0.006 [+0.001, +0.013] | 0.93 |  |
| 4 | 2.5 m | +0.020 [+0.014, +0.027] | +0.031 [+0.025, +0.038] | −0.005 [−0.012, +0.002] | 1.11 | variable window costs F1 |
| 4 | 3 m | +0.016 [+0.010, +0.022] | +0.025 [+0.019, +0.032] | −0.005 [−0.012, +0.002] | 1.09 |  |
| 4 | 5 m | −0.013 [−0.019, −0.007] | −0.021 [−0.028, −0.014] | +0.008 [+0.001, +0.016] | 0.92 |  |
| 3.2 | 2.5 m | +0.022 [+0.015, +0.029] | +0.038 [+0.031, +0.045] | −0.014 [−0.023, −0.005] | 1.15 | variable window costs F1 |
| 3.2 | 3 m | +0.020 [+0.013, +0.027] | +0.032 [+0.026, +0.040] | −0.010 [−0.019, −0.001] | 1.12 |  |
| 3.2 | 5 m | −0.011 [−0.017, −0.005] | −0.018 [−0.024, −0.012] | +0.010 [+0.003, +0.017] | 0.93 |  |
| 2 | 2.5 m | +0.024 [+0.018, +0.030] | +0.035 [+0.029, +0.042] | −0.005 [−0.012, +0.003] | 1.12 | variable window costs F1 |
| 2 | 3 m | +0.019 [+0.013, +0.025] | +0.029 [+0.023, +0.035] | −0.006 [−0.013, +0.002] | 1.10 |  |
| 2 | 5 m | −0.006 [−0.010, −0.001] | −0.013 [−0.018, −0.009] | +0.017 [+0.010, +0.025] | 0.92 |  |
| 1 | 2.5 m | +0.023 [+0.016, +0.031] | +0.032 [+0.025, +0.041] | −0.005 [−0.012, +0.003] | 1.13 | variable window costs F1 |
| 1 | 3 m | +0.021 [+0.014, +0.029] | +0.029 [+0.021, +0.036] | −0.003 [−0.011, +0.005] | 1.11 |  |
| 1 | 5 m | −0.008 [−0.013, −0.003] | −0.011 [−0.016, −0.007] | +0.006 [−0.001, +0.012] | 0.95 |  |

With the smoothing off:

| Rung | Window | F1 change | Recall change | Precision change | Detection ratio | Reading |
| --- | --- | --- | --- | --- | --- | --- |
| native | 2.5 m | −0.027 [−0.049, −0.005] | +0.166 [+0.144, +0.188] | −0.112 [−0.130, −0.097] | 1.85 | variable window earns F1 |
| native | 3 m | +0.000 [−0.014, +0.016] | +0.105 [+0.091, +0.119] | −0.059 [−0.071, −0.048] | 1.43 |  |
| native | 5 m | −0.003 [−0.014, +0.007] | −0.055 [−0.070, −0.042] | +0.050 [+0.037, +0.062] | 0.79 |  |
| 8 | 2.5 m | −0.016 [−0.032, +0.001] | +0.126 [+0.110, +0.144] | −0.085 [−0.098, −0.074] | 1.58 | no measurable difference |
| 8 | 3 m | −0.006 [−0.019, +0.009] | +0.101 [+0.087, +0.116] | −0.063 [−0.074, −0.054] | 1.43 |  |
| 8 | 5 m | −0.009 [−0.021, +0.003] | −0.055 [−0.072, −0.039] | +0.033 [+0.022, +0.046] | 0.82 |  |
| 4 | 2.5 m | −0.013 [−0.028, +0.002] | +0.134 [+0.116, +0.151] | −0.087 [−0.101, −0.075] | 1.63 | no measurable difference |
| 4 | 3 m | −0.003 [−0.015, +0.011] | +0.112 [+0.095, +0.128] | −0.067 [−0.078, −0.056] | 1.47 |  |
| 4 | 5 m | −0.011 [−0.020, −0.001] | −0.050 [−0.063, −0.036] | +0.026 [+0.017, +0.036] | 0.84 |  |
| 3.2 | 2.5 m | −0.006 [−0.023, +0.011] | +0.131 [+0.113, +0.149] | −0.080 [−0.094, −0.067] | 1.59 | no measurable difference |
| 3.2 | 3 m | +0.000 [−0.015, +0.015] | +0.109 [+0.093, +0.125] | −0.063 [−0.076, −0.051] | 1.45 |  |
| 3.2 | 5 m | −0.006 [−0.016, +0.004] | −0.044 [−0.059, −0.032] | +0.032 [+0.023, +0.041] | 0.84 |  |
| 2 | 2.5 m | −0.002 [−0.019, +0.016] | +0.122 [+0.107, +0.138] | −0.075 [−0.088, −0.062] | 1.54 | no measurable difference |
| 2 | 3 m | +0.002 [−0.013, +0.016] | +0.097 [+0.085, +0.111] | −0.059 [−0.070, −0.048] | 1.41 |  |
| 2 | 5 m | −0.010 [−0.020, −0.001] | −0.044 [−0.058, −0.032] | +0.024 [+0.016, +0.034] | 0.85 |  |
| 1 | 2.5 m | +0.009 [−0.005, +0.023] | +0.107 [+0.093, +0.120] | −0.065 [−0.079, −0.052] | 1.50 | no measurable difference |
| 1 | 3 m | +0.012 [+0.000, +0.023] | +0.089 [+0.078, +0.099] | −0.052 [−0.064, −0.041] | 1.39 |  |
| 1 | 5 m | −0.011 [−0.017, −0.004] | −0.033 [−0.042, −0.024] | +0.018 [+0.010, +0.027] | 0.88 |  |

- **Native density.** The variable window earns F1 under both settings. The
  control trades precision for recall: 1.83 times the detections, recall up by
  0.156 and precision down by 0.113 under the declared rule. Both intervals
  end close to zero, at −0.001 and −0.005.
- **Thinned levels, declared rule.** The variable window costs F1 on all five.
  The control makes 11 to 15% more detections at almost no cost in precision
  (−0.003 to −0.014).
- **Thinned levels, smoothing off.** No measurable difference on any of the
  five, although at 4.7 pulses/m² the interval ends at +0.001. The control
  makes 50 to 63% more detections; recall rises by 0.11 to 0.13 and precision
  falls by 0.065 to 0.087, and the two cancel in F1.

### Adjusted for the twelve comparisons

Added after the first score. A Bonferroni adjustment widens each interval to
the 99.58% level, here from 20,000 resamples of the same kind:

| Smoothing | Rung | F1 change | Adjusted interval | Share of draws below zero | Adjusted reading |
| --- | --- | --- | --- | --- | --- |
| Declared smoothing rule | native | −0.024 [−0.046, −0.001] | [−0.054, +0.010] | 0.982 | no measurable difference |
| Declared smoothing rule | 8 | +0.026 [+0.019, +0.033] | [+0.015, +0.037] | 0.000 | variable window costs F1 |
| Declared smoothing rule | 4 | +0.020 [+0.014, +0.027] | [+0.011, +0.030] | 0.000 | variable window costs F1 |
| Declared smoothing rule | 3.2 | +0.022 [+0.015, +0.029] | [+0.012, +0.033] | 0.000 | variable window costs F1 |
| Declared smoothing rule | 2 | +0.024 [+0.018, +0.030] | [+0.015, +0.033] | 0.000 | variable window costs F1 |
| Declared smoothing rule | 1 | +0.023 [+0.016, +0.031] | [+0.012, +0.035] | 0.000 | variable window costs F1 |
| Smoothing off | native | −0.027 [−0.049, −0.005] | [−0.057, +0.005] | 0.992 | no measurable difference |
| Smoothing off | 8 | −0.016 [−0.032, +0.001] | [−0.040, +0.009] | 0.972 | no measurable difference |
| Smoothing off | 4 | −0.013 [−0.028, +0.002] | [−0.035, +0.009] | 0.952 | no measurable difference |
| Smoothing off | 3.2 | −0.006 [−0.023, +0.011] | [−0.030, +0.019] | 0.777 | no measurable difference |
| Smoothing off | 2 | −0.002 [−0.019, +0.016] | [−0.028, +0.024] | 0.609 | no measurable difference |
| Smoothing off | 1 | +0.009 [−0.005, +0.023] | [−0.011, +0.029] | 0.090 | no measurable difference |

Adjusted, neither native-density interval excludes zero, and the five
thinned-level intervals under the declared rule stay above it, with lower
ends of +0.011 to +0.015. After the adjustment no reading favours the variable
window, five go against it and seven show no measurable difference. The share
of draws below zero is the share of the 20,000 resampled differences that fall
below zero, not a probability, and the adjusted bounds rest on about 42 draws
in each tail, so they are approximate.

### The smoothing setting and the window

Added after the first score. The control's difference under the declared rule
minus its difference with the smoothing off, paired over the same resamples:

| Rung | Five sites | California | Washington |
| --- | --- | --- | --- |
| native | +0.003 [−0.001, +0.008] | +0.001 [−0.003, +0.007] | +0.004 [−0.001, +0.010] |
| 8 | +0.042 [+0.025, +0.059] | +0.030 [+0.008, +0.053] | +0.044 [+0.022, +0.065] |
| 4 | +0.033 [+0.017, +0.049] | +0.018 [−0.010, +0.047] | +0.037 [+0.018, +0.054] |
| 3.2 | +0.028 [+0.011, +0.045] | +0.027 [+0.003, +0.051] | +0.028 [+0.004, +0.049] |
| 2 | +0.026 [+0.008, +0.043] | +0.008 [−0.020, +0.036] | +0.032 [+0.010, +0.054] |
| 1 | +0.014 [+0.000, +0.028] | −0.004 [−0.026, +0.021] | +0.020 [+0.004, +0.037] |

On the five thinned levels the difference under the rule exceeds the
difference without it by 0.014 to 0.042 F1, and each five-site interval lies
above zero, at 0.6 pulses/m² only just. The interval excludes zero in
Washington on every thinned level and in California at 4.7 and 2.0 pulses/m²
only. At native density, where the rule smooths 18 plots, the two differences
are 0.003 apart.

### Native density by smoothed and unsmoothed plots

Added after the first score. Under the declared rule the native level mixes
88 plots whose 0.25 m canopy model is not smoothed with 18 plots whose 0.5 m
model is. With the declared smoothing rule:

| Subset | Window | Plots | Variable F1 | Window F1 | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| smoothed | 2.5 m | 18 | 0.462 [0.373, 0.539] | 0.477 [0.388, 0.550] | +0.015 [+0.001, +0.026] | +0.026 [+0.014, +0.037] | −0.006 [−0.030, +0.010] | 1.08 |
| unsmoothed | 2.5 m | 88 | 0.449 [0.418, 0.480] | 0.422 [0.388, 0.454] | −0.027 [−0.052, −0.002] | +0.177 [+0.153, +0.203] | −0.113 [−0.132, −0.097] | 1.90 |

With the smoothing off, on the same two groups of plots:

| Subset | Window | Plots | Variable F1 | Window F1 | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| smoothed | 2.5 m | 18 | 0.481 [0.400, 0.542] | 0.456 [0.396, 0.508] | −0.025 [−0.058, +0.018] | +0.094 [+0.076, +0.118] | −0.091 [−0.139, −0.055] | 1.50 |
| unsmoothed | 2.5 m | 88 | 0.449 [0.418, 0.480] | 0.422 [0.388, 0.454] | −0.027 [−0.052, −0.002] | +0.177 [+0.153, +0.203] | −0.113 [−0.132, −0.097] | 1.90 |

The difference under the rule minus the difference without it, on each group:

| Subset | Plots | F1 interaction | Recall interaction | Precision interaction |
| --- | --- | --- | --- | --- |
| smoothed | 18 | +0.040 [+0.002, +0.069] | −0.069 [−0.096, −0.046] | +0.085 [+0.053, +0.126] |
| unsmoothed | 88 | +0.000 [+0.000, +0.000] | +0.000 [+0.000, +0.000] | +0.000 [+0.000, +0.000] |

On the 18 plots that the rule smooths, the control scores 0.015 F1 higher
under the rule (+0.015 [+0.001, +0.026]) and 0.025 lower with the smoothing
off, an interval that includes zero (−0.025 [−0.058, +0.018]). Paired, the
first difference exceeds the second by 0.040 [+0.002, +0.069]: on these plots
the smoothing changes the window's effect, narrowly measurably, while the sign
of the difference without smoothing is not measured. Between the two settings
only the smoothing differs there, not the clips, the density or the 0.5 m
raster. On the 88 plots the rule leaves alone, the control is 0.027 lower
under either setting (−0.027 [−0.052, −0.002]), and the two settings hold the
same detections. Ten of the 18 smoothed plots are at WREF, so a comparison of
the 18 with the 88 also differs by site; the comparison between settings on
the same plots does not. The native-density difference of the whole population
pools the two groups.

## The brackets

The 3 m and 5 m rows of the tables above bound the effect of varying the
window with height. They do not isolate it: a bracket differs from the
variable window in size as well as in being constant.

- **In raw F1 a constant 3 m window does as well as the variable window or
  better.** At native density it differs by +0.003 [−0.011, +0.019] under the
  declared rule and by +0.000 [−0.014, +0.016] with the smoothing off. On the
  thinned levels without smoothing it is within 0.006, except at 0.6
  pulses/m² (+0.012 [+0.000, +0.023]). Under the smoothing rule it is 0.016 to
  0.021 higher on every thinned level, each interval above zero.
- **Corrected for chance the 3 m bracket turns lower where the model is not
  smoothed.** With the smoothing off its corrected F1 at 4 m is
  0.007 to 0.020 lower than the variable window's, with the interval below
  zero at 4.7, 2.5 and 2.0 pulses/m² (see the next section).
- **A constant 5 m window is slightly lower in raw F1.** By 0.003 to 0.013 in
  all twelve comparisons, with an interval below zero in eight. It makes 5 to
  21% fewer detections than the variable window. Corrected for chance at 4 m
  it is within 0.008 of the variable window.
- **The variable window sits between its brackets** at every level: in
  detections, as nested windows imply, and in recall and precision too. It is
  no farther than 0.021 F1 from either.

So the height dependence is not shown to earn raw F1 on these plots: a
constant window at either clamp limit scores within 0.021 of it, the smaller
one level or higher and the larger one slightly lower.

## Chance agreement

The null of the paper: each cell's detections re-scored after 200 toroidal
shifts, the same shifts for every run. Null share is null F1 over F1; corrected
F1 is (F1 − null F1) / (1 − null F1). Corrected F1 is on another scale than
F1, so the sizes of raw and corrected differences are not compared here.

At the 4 m radius, with the declared smoothing rule:

| Rung | Arm | F1 | Null F1 | Null share | Corrected F1 |
| --- | --- | --- | --- | --- | --- |
| native | variable | 0.450 | 0.318 | 0.705 | 0.195 [0.169, 0.222] |
| native | 2.5 m | 0.427 | 0.315 | 0.739 | 0.163 [0.140, 0.187] |
| 8 | variable | 0.395 | 0.272 | 0.688 | 0.170 [0.144, 0.196] |
| 8 | 2.5 m | 0.421 | 0.288 | 0.685 | 0.186 [0.160, 0.214] |
| 4 | variable | 0.396 | 0.270 | 0.683 | 0.172 [0.147, 0.199] |
| 4 | 2.5 m | 0.416 | 0.287 | 0.690 | 0.181 [0.155, 0.209] |
| 3.2 | variable | 0.392 | 0.268 | 0.685 | 0.168 [0.141, 0.194] |
| 3.2 | 2.5 m | 0.414 | 0.284 | 0.686 | 0.181 [0.154, 0.208] |
| 2 | variable | 0.383 | 0.265 | 0.691 | 0.161 [0.136, 0.186] |
| 2 | 2.5 m | 0.407 | 0.280 | 0.688 | 0.176 [0.151, 0.202] |
| 1 | variable | 0.374 | 0.251 | 0.671 | 0.164 [0.142, 0.190] |
| 1 | 2.5 m | 0.397 | 0.269 | 0.677 | 0.175 [0.151, 0.203] |

| Rung | Window | F1 change | Corrected F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.024 [−0.046, −0.001] | −0.032 [−0.054, −0.011] |
| native | 3 m | +0.003 [−0.011, +0.019] | −0.006 [−0.021, +0.010] |
| native | 5 m | −0.008 [−0.019, +0.002] | +0.001 [−0.009, +0.011] |
| 8 | 2.5 m | +0.026 [+0.019, +0.033] | +0.017 [+0.009, +0.026] |
| 8 | 3 m | +0.021 [+0.013, +0.028] | +0.012 [+0.004, +0.020] |
| 8 | 5 m | −0.013 [−0.018, −0.008] | −0.008 [−0.014, −0.002] |
| 4 | 2.5 m | +0.020 [+0.014, +0.027] | +0.009 [+0.001, +0.017] |
| 4 | 3 m | +0.016 [+0.010, +0.022] | +0.006 [−0.001, +0.014] |
| 4 | 5 m | −0.013 [−0.019, −0.007] | −0.007 [−0.014, −0.001] |
| 3.2 | 2.5 m | +0.022 [+0.015, +0.029] | +0.013 [+0.004, +0.023] |
| 3.2 | 3 m | +0.020 [+0.013, +0.027] | +0.012 [+0.003, +0.021] |
| 3.2 | 5 m | −0.011 [−0.017, −0.005] | −0.006 [−0.012, +0.000] |
| 2 | 2.5 m | +0.024 [+0.018, +0.030] | +0.016 [+0.008, +0.024] |
| 2 | 3 m | +0.019 [+0.013, +0.025] | +0.011 [+0.003, +0.018] |
| 2 | 5 m | −0.006 [−0.010, −0.001] | +0.003 [−0.002, +0.008] |
| 1 | 2.5 m | +0.023 [+0.016, +0.031] | +0.011 [+0.002, +0.021] |
| 1 | 3 m | +0.021 [+0.014, +0.029] | +0.010 [+0.002, +0.019] |
| 1 | 5 m | −0.008 [−0.013, −0.003] | −0.003 [−0.009, +0.003] |

At 4 m with the smoothing off:

| Rung | Arm | F1 | Null F1 | Null share | Corrected F1 |
| --- | --- | --- | --- | --- | --- |
| native | variable | 0.454 | 0.321 | 0.708 | 0.195 [0.171, 0.222] |
| native | 2.5 m | 0.426 | 0.317 | 0.742 | 0.161 [0.139, 0.183] |
| 8 | variable | 0.463 | 0.323 | 0.698 | 0.207 [0.180, 0.232] |
| 8 | 2.5 m | 0.447 | 0.328 | 0.734 | 0.177 [0.155, 0.198] |
| 4 | variable | 0.453 | 0.319 | 0.704 | 0.197 [0.171, 0.223] |
| 4 | 2.5 m | 0.440 | 0.328 | 0.744 | 0.167 [0.145, 0.188] |
| 3.2 | variable | 0.448 | 0.318 | 0.709 | 0.191 [0.168, 0.214] |
| 3.2 | 2.5 m | 0.442 | 0.330 | 0.747 | 0.167 [0.145, 0.189] |
| 2 | variable | 0.449 | 0.316 | 0.703 | 0.195 [0.173, 0.218] |
| 2 | 2.5 m | 0.446 | 0.328 | 0.736 | 0.176 [0.155, 0.198] |
| 1 | variable | 0.431 | 0.303 | 0.703 | 0.184 [0.158, 0.212] |
| 1 | 2.5 m | 0.441 | 0.325 | 0.736 | 0.172 [0.149, 0.197] |

| Rung | Window | F1 change | Corrected F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.027 [−0.049, −0.005] | −0.035 [−0.057, −0.014] |
| native | 3 m | +0.000 [−0.014, +0.016] | −0.008 [−0.025, +0.007] |
| native | 5 m | −0.003 [−0.014, +0.007] | +0.007 [−0.004, +0.017] |
| 8 | 2.5 m | −0.016 [−0.032, +0.001] | −0.030 [−0.046, −0.013] |
| 8 | 3 m | −0.006 [−0.019, +0.009] | −0.020 [−0.033, −0.006] |
| 8 | 5 m | −0.009 [−0.021, +0.003] | −0.006 [−0.019, +0.007] |
| 4 | 2.5 m | −0.013 [−0.028, +0.002] | −0.030 [−0.047, −0.014] |
| 4 | 3 m | −0.003 [−0.015, +0.011] | −0.018 [−0.032, −0.004] |
| 4 | 5 m | −0.011 [−0.020, −0.001] | −0.008 [−0.018, +0.004] |
| 3.2 | 2.5 m | −0.006 [−0.023, +0.011] | −0.024 [−0.042, −0.006] |
| 3.2 | 3 m | +0.000 [−0.015, +0.015] | −0.016 [−0.032, −0.000] |
| 3.2 | 5 m | −0.006 [−0.016, +0.004] | +0.001 [−0.009, +0.011] |
| 2 | 2.5 m | −0.002 [−0.019, +0.016] | −0.019 [−0.037, −0.001] |
| 2 | 3 m | +0.002 [−0.013, +0.016] | −0.014 [−0.029, +0.001] |
| 2 | 5 m | −0.010 [−0.020, −0.001] | −0.005 [−0.015, +0.005] |
| 1 | 2.5 m | +0.009 [−0.005, +0.023] | −0.012 [−0.028, +0.002] |
| 1 | 3 m | +0.012 [+0.000, +0.023] | −0.007 [−0.021, +0.004] |
| 1 | 5 m | −0.011 [−0.017, −0.004] | −0.004 [−0.012, +0.003] |

At the 2 m radius, with the declared smoothing rule:

| Rung | Window | F1 change | Corrected F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.015 [−0.033, +0.004] | −0.030 [−0.047, −0.013] |
| native | 3 m | +0.006 [−0.006, +0.020] | −0.004 [−0.016, +0.008] |
| native | 5 m | −0.015 [−0.025, −0.004] | −0.003 [−0.013, +0.006] |
| 8 | 2.5 m | +0.024 [+0.017, +0.030] | +0.018 [+0.011, +0.024] |
| 8 | 3 m | +0.019 [+0.012, +0.025] | +0.014 [+0.007, +0.021] |
| 8 | 5 m | −0.010 [−0.016, −0.004] | −0.007 [−0.012, −0.001] |
| 4 | 2.5 m | +0.015 [+0.010, +0.022] | +0.009 [+0.003, +0.015] |
| 4 | 3 m | +0.013 [+0.008, +0.019] | +0.008 [+0.003, +0.013] |
| 4 | 5 m | −0.012 [−0.019, −0.006] | −0.009 [−0.016, −0.002] |
| 3.2 | 2.5 m | +0.013 [+0.007, +0.019] | +0.006 [−0.001, +0.013] |
| 3.2 | 3 m | +0.012 [+0.006, +0.018] | +0.006 [−0.001, +0.013] |
| 3.2 | 5 m | −0.010 [−0.015, −0.006] | −0.006 [−0.010, −0.002] |
| 2 | 2.5 m | +0.016 [+0.010, +0.022] | +0.010 [+0.003, +0.017] |
| 2 | 3 m | +0.012 [+0.007, +0.018] | +0.007 [+0.001, +0.013] |
| 2 | 5 m | −0.007 [−0.011, −0.003] | −0.001 [−0.006, +0.003] |
| 1 | 2.5 m | +0.021 [+0.013, +0.029] | +0.014 [+0.006, +0.023] |
| 1 | 3 m | +0.021 [+0.014, +0.029] | +0.016 [+0.008, +0.024] |
| 1 | 5 m | −0.006 [−0.010, −0.003] | −0.003 [−0.007, +0.000] |

At 2 m with the smoothing off:

| Rung | Window | F1 change | Corrected F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.017 [−0.035, +0.002] | −0.031 [−0.048, −0.014] |
| native | 3 m | +0.004 [−0.009, +0.018] | −0.006 [−0.018, +0.007] |
| native | 5 m | −0.012 [−0.023, −0.001] | −0.001 [−0.011, +0.009] |
| 8 | 2.5 m | +0.002 [−0.010, +0.015] | −0.010 [−0.023, +0.002] |
| 8 | 3 m | +0.009 [−0.002, +0.019] | −0.002 [−0.014, +0.010] |
| 8 | 5 m | −0.008 [−0.017, +0.002] | +0.002 [−0.007, +0.011] |
| 4 | 2.5 m | +0.002 [−0.011, +0.015] | −0.013 [−0.026, +0.001] |
| 4 | 3 m | +0.008 [−0.005, +0.019] | −0.006 [−0.019, +0.007] |
| 4 | 5 m | −0.015 [−0.024, −0.005] | −0.009 [−0.018, +0.000] |
| 3.2 | 2.5 m | −0.001 [−0.014, +0.013] | −0.018 [−0.030, −0.005] |
| 3.2 | 3 m | +0.005 [−0.007, +0.018] | −0.010 [−0.021, +0.003] |
| 3.2 | 5 m | −0.014 [−0.022, −0.006] | −0.006 [−0.014, +0.002] |
| 2 | 2.5 m | +0.008 [−0.007, +0.024] | −0.006 [−0.021, +0.009] |
| 2 | 3 m | +0.014 [+0.001, +0.026] | +0.003 [−0.011, +0.015] |
| 2 | 5 m | −0.011 [−0.020, −0.002] | −0.003 [−0.011, +0.005] |
| 1 | 2.5 m | +0.013 [+0.003, +0.024] | −0.002 [−0.014, +0.009] |
| 1 | 3 m | +0.014 [+0.004, +0.023] | +0.000 [−0.010, +0.010] |
| 1 | 5 m | −0.014 [−0.022, −0.007] | −0.008 [−0.016, −0.001] |

- **The native-density loss remains under the correction.** The control's
  corrected F1 is 0.030 to 0.035 lower than the variable window's at both radii
  and under both settings, each interval below zero. In raw F1 at the 2 m
  radius the difference is not measurable (−0.015 [−0.033, +0.004]; −0.017
  [−0.035, +0.002] with the smoothing off).
- **With the smoothing off, smaller windows score lower in corrected F1 at
  4 m.** The control is lower on every level (−0.012 to −0.035, the interval
  below zero on five of six) and the 3 m bracket on every level (−0.007 to
  −0.020, below zero on three, at the QL2 rung only just). The 5 m bracket
  stays within 0.008 of the variable window. The null share of the control's
  F1 is 0.73 to 0.75, against 0.70 to 0.71 for the variable window.
- **At 2 m those differences mostly close.** With the smoothing off the
  control's interval stays below zero only at native density and at the QL2
  rung.
- **With the declared rule a corrected gain remains on the thinned levels.**
  +0.009 to +0.017 at 4 m, each interval above zero; +0.006 to +0.018 at 2 m,
  where the QL2 rung's interval includes zero. At 4 m null F1 rises by 0.015 to
  0.018 with the control's extra detections.

### Recall of the detections and of their shifted copies

Added after the first score. The control's gain in recall beside the gain of
the shifted copies of the same detections, at 4 m, for all stems, the
overstory (dominant and codominant) and the understory (intermediate and
suppressed). With the declared smoothing rule:

| Rung | Stems | Recall change of the detections | Recall change of the shifted copies | Change above the shifted copies |
| --- | --- | --- | --- | --- |
| native | all | +0.156 [+0.132, +0.180] | +0.133 [+0.116, +0.151] | +0.023 [+0.008, +0.037] |
| native | overstory | +0.161 [+0.138, +0.185] | +0.138 [+0.121, +0.156] | +0.023 [+0.006, +0.040] |
| native | understory | +0.133 [+0.089, +0.179] | +0.111 [+0.083, +0.140] | +0.022 [−0.004, +0.048] |
| 8 | all | +0.038 [+0.031, +0.046] | +0.026 [+0.021, +0.031] | +0.012 [+0.007, +0.018] |
| 8 | overstory | +0.042 [+0.033, +0.052] | +0.029 [+0.023, +0.035] | +0.013 [+0.006, +0.021] |
| 8 | understory | +0.027 [+0.015, +0.039] | +0.018 [+0.011, +0.025] | +0.009 [−0.001, +0.020] |
| 4 | all | +0.031 [+0.025, +0.038] | +0.025 [+0.021, +0.029] | +0.006 [+0.001, +0.012] |
| 4 | overstory | +0.034 [+0.025, +0.042] | +0.027 [+0.023, +0.032] | +0.006 [−0.001, +0.014] |
| 4 | understory | +0.024 [+0.013, +0.037] | +0.018 [+0.014, +0.022] | +0.006 [−0.005, +0.019] |
| 3.2 | all | +0.038 [+0.031, +0.045] | +0.026 [+0.022, +0.030] | +0.012 [+0.006, +0.019] |
| 3.2 | overstory | +0.044 [+0.034, +0.054] | +0.029 [+0.025, +0.034] | +0.015 [+0.007, +0.023] |
| 3.2 | understory | +0.020 [+0.008, +0.033] | +0.015 [+0.011, +0.020] | +0.005 [−0.005, +0.016] |
| 2 | all | +0.035 [+0.029, +0.042] | +0.024 [+0.021, +0.028] | +0.011 [+0.005, +0.017] |
| 2 | overstory | +0.041 [+0.033, +0.049] | +0.026 [+0.022, +0.031] | +0.014 [+0.007, +0.022] |
| 2 | understory | +0.020 [+0.010, +0.033] | +0.017 [+0.012, +0.022] | +0.003 [−0.008, +0.017] |
| 1 | all | +0.032 [+0.025, +0.041] | +0.025 [+0.021, +0.028] | +0.008 [+0.001, +0.014] |
| 1 | overstory | +0.035 [+0.026, +0.045] | +0.027 [+0.023, +0.032] | +0.008 [−0.000, +0.016] |
| 1 | understory | +0.022 [+0.011, +0.034] | +0.017 [+0.012, +0.021] | +0.005 [−0.004, +0.016] |

With the smoothing off:

| Rung | Stems | Recall change of the detections | Recall change of the shifted copies | Change above the shifted copies |
| --- | --- | --- | --- | --- |
| native | all | +0.166 [+0.144, +0.188] | +0.143 [+0.129, +0.158] | +0.023 [+0.008, +0.037] |
| native | overstory | +0.169 [+0.148, +0.192] | +0.147 [+0.131, +0.163] | +0.023 [+0.004, +0.039] |
| native | understory | +0.147 [+0.104, +0.191] | +0.123 [+0.097, +0.149] | +0.024 [−0.003, +0.049] |
| 8 | all | +0.126 [+0.110, +0.144] | +0.113 [+0.103, +0.125] | +0.013 [+0.003, +0.024] |
| 8 | overstory | +0.125 [+0.108, +0.144] | +0.116 [+0.104, +0.129] | +0.009 [−0.004, +0.022] |
| 8 | understory | +0.127 [+0.100, +0.157] | +0.100 [+0.080, +0.120] | +0.026 [+0.007, +0.048] |
| 4 | all | +0.134 [+0.116, +0.151] | +0.119 [+0.108, +0.131] | +0.015 [+0.002, +0.027] |
| 4 | overstory | +0.138 [+0.118, +0.159] | +0.124 [+0.112, +0.136] | +0.015 [−0.002, +0.030] |
| 4 | understory | +0.117 [+0.088, +0.146] | +0.102 [+0.079, +0.125] | +0.015 [−0.010, +0.037] |
| 3.2 | all | +0.131 [+0.113, +0.149] | +0.119 [+0.107, +0.131] | +0.013 [−0.001, +0.026] |
| 3.2 | overstory | +0.130 [+0.111, +0.149] | +0.123 [+0.110, +0.136] | +0.007 [−0.012, +0.024] |
| 3.2 | understory | +0.135 [+0.100, +0.173] | +0.101 [+0.077, +0.123] | +0.034 [+0.011, +0.060] |
| 2 | all | +0.122 [+0.107, +0.138] | +0.110 [+0.102, +0.119] | +0.012 [−0.001, +0.026] |
| 2 | overstory | +0.123 [+0.108, +0.139] | +0.115 [+0.106, +0.126] | +0.009 [−0.005, +0.022] |
| 2 | understory | +0.122 [+0.092, +0.157] | +0.092 [+0.075, +0.109] | +0.030 [+0.000, +0.061] |
| 1 | all | +0.107 [+0.093, +0.120] | +0.096 [+0.087, +0.106] | +0.010 [−0.000, +0.021] |
| 1 | overstory | +0.112 [+0.097, +0.128] | +0.104 [+0.094, +0.114] | +0.009 [−0.004, +0.022] |
| 1 | understory | +0.086 [+0.061, +0.116] | +0.069 [+0.054, +0.085] | +0.017 [−0.006, +0.042] |

- **At native density the shifted copies gain 0.133 of the 0.156 the
  detections gain.** Under the declared rule the control makes 2,045 more
  detections and matches 395 more stems; the shifted copies of the two runs
  differ by 337 matches. The gain above the copies is 0.023 [+0.008, +0.037],
  and it is the same in the overstory (0.023) and the understory (0.022).
- **On the thinned levels the copies gain two-thirds to four-fifths of what
  the detections gain under the declared rule** (0.024 to 0.026 of 0.031 to
  0.038) **and about nine-tenths with the smoothing off** (0.096 to 0.119 of
  0.107 to 0.134).
- **At the 2 m radius more of the gain stays above the copies.** At native
  density under the declared rule the detections gain 0.123 and the copies
  0.088, which leaves 0.035 [+0.022, +0.048].

The shift null is not an estimate of the chance part of a score, so these
tables do not say how many of the control's extra matches are real. They say
that the same detections, shifted so that they no longer follow the stems,
gain most of the recall at 4 m that the control gains.

## Regions

The baseline's settings were developed in California. The control was fixed
after both regions had been scored, so neither region is held out for it. The
2.5 m control minus the variable window in F1, with the declared smoothing
rule:

| Rung | Window | California F1 change | Washington F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.022 [−0.050, +0.008] | −0.021 [−0.049, +0.008] |
| 8 | 2.5 m | +0.018 [+0.007, +0.032] | +0.028 [+0.019, +0.037] |
| 4 | 2.5 m | +0.009 [+0.001, +0.019] | +0.024 [+0.015, +0.032] |
| 3.2 | 2.5 m | +0.019 [+0.006, +0.034] | +0.023 [+0.015, +0.031] |
| 2 | 2.5 m | +0.010 [+0.002, +0.020] | +0.029 [+0.021, +0.037] |
| 1 | 2.5 m | +0.010 [−0.000, +0.025] | +0.028 [+0.019, +0.038] |

With the smoothing off:

| Rung | Window | California F1 change | Washington F1 change |
| --- | --- | --- | --- |
| native | 2.5 m | −0.023 [−0.051, +0.005] | −0.025 [−0.052, +0.004] |
| 8 | 2.5 m | −0.012 [−0.037, +0.015] | −0.015 [−0.034, +0.007] |
| 4 | 2.5 m | −0.009 [−0.035, +0.018] | −0.013 [−0.030, +0.006] |
| 3.2 | 2.5 m | −0.008 [−0.033, +0.020] | −0.005 [−0.025, +0.017] |
| 2 | 2.5 m | +0.002 [−0.024, +0.029] | −0.003 [−0.025, +0.020] |
| 1 | 2.5 m | +0.014 [−0.008, +0.038] | +0.008 [−0.009, +0.024] |

The two regions agree in direction on every level under the declared rule. The
gain under the smoothing rule is larger in Washington (+0.023 to +0.029)
than in California (+0.009 to +0.019), as the cost of that rule is. The
native-density loss is the same size in the two pooled regions (−0.021 to
−0.025), and neither region's interval excludes zero on its own.

By site (added after the first score), with the declared smoothing rule:

| Rung | SJER F1 change | SOAP F1 change | TEAK F1 change | WREF F1 change | ABBY F1 change |
| --- | --- | --- | --- | --- | --- |
| native | −0.053 [−0.119, +0.010] | −0.040 [−0.083, +0.003] | +0.014 [−0.027, +0.060] | +0.005 [−0.032, +0.044] | −0.041 [−0.075, +0.001] |
| 8 | −0.000 [−0.017, +0.030] | +0.019 [−0.001, +0.044] | +0.023 [+0.007, +0.041] | +0.023 [+0.012, +0.036] | +0.033 [+0.019, +0.045] |
| 4 | −0.005 [−0.013, +0.000] | +0.010 [−0.005, +0.032] | +0.013 [+0.002, +0.026] | +0.018 [+0.010, +0.028] | +0.030 [+0.014, +0.044] |
| 3.2 | −0.016 [−0.044, +0.020] | +0.019 [−0.009, +0.052] | +0.029 [+0.014, +0.042] | +0.025 [+0.015, +0.036] | +0.021 [+0.007, +0.034] |
| 2 | +0.002 [−0.011, +0.013] | +0.013 [−0.001, +0.032] | +0.010 [−0.002, +0.022] | +0.033 [+0.023, +0.045] | +0.024 [+0.013, +0.035] |
| 1 | −0.001 [−0.025, +0.033] | +0.019 [+0.000, +0.048] | +0.008 [−0.007, +0.028] | +0.028 [+0.016, +0.041] | +0.029 [+0.014, +0.043] |

With the smoothing off:

| Rung | SJER F1 change | SOAP F1 change | TEAK F1 change | WREF F1 change | ABBY F1 change |
| --- | --- | --- | --- | --- | --- |
| native | −0.036 [−0.096, +0.028] | −0.042 [−0.086, +0.000] | +0.013 [−0.028, +0.057] | +0.003 [−0.034, +0.042] | −0.046 [−0.078, −0.006] |
| 8 | −0.063 [−0.106, −0.005] | −0.020 [−0.059, +0.026] | +0.024 [−0.017, +0.067] | +0.008 [−0.022, +0.040] | −0.030 [−0.052, −0.003] |
| 4 | −0.028 [−0.082, +0.013] | −0.025 [−0.060, +0.007] | +0.017 [−0.025, +0.063] | +0.004 [−0.025, +0.030] | −0.021 [−0.044, +0.004] |
| 3.2 | −0.049 [−0.103, −0.010] | −0.012 [−0.061, +0.039] | +0.014 [−0.020, +0.045] | +0.007 [−0.027, +0.043] | −0.008 [−0.027, +0.016] |
| 2 | −0.044 [−0.072, −0.011] | −0.020 [−0.068, +0.038] | +0.037 [+0.006, +0.065] | +0.005 [−0.029, +0.042] | −0.004 [−0.029, +0.027] |
| 1 | +0.010 [−0.029, +0.059] | −0.009 [−0.054, +0.035] | +0.033 [+0.002, +0.060] | +0.001 [−0.024, +0.023] | +0.021 [−0.003, +0.044] |

At native density the control is lower at SJER, SOAP and ABBY (−0.040 to
−0.053 under the declared rule) and not lower at TEAK and WREF (+0.014 and
+0.005, intervals including zero). No site's interval excludes zero under the
declared rule; with the smoothing off ABBY's does (−0.046 [−0.078, −0.006]).
The pooled regions hide that split: WREF holds 38 of Washington's 63 plots. On
the thinned levels under the declared rule the point estimate is positive at
every site except SJER, whose six plots show no gain. With the smoothing off
the sites disagree in sign on the thinned levels: SJER is lower on three of
them and ABBY on one, TEAK is higher on two, each with an interval that
excludes zero. The pooled "no measurable difference" there averages over
sites that differ, and SJER's six plots make its intervals unreliable.

## Crown classes

Recall by crown class at native density (347 dominant, 1,525 codominant, 552
intermediate and 40 suppressed stems), with the declared smoothing rule:

| Rung | Arm | dominant recall | codominant recall | intermediate recall | suppressed recall |
| --- | --- | --- | --- | --- | --- |
| native | variable | 0.712 [0.645, 0.778] | 0.519 [0.464, 0.574] | 0.181 [0.124, 0.243] | 0.025 [0.000, 0.097] |
| native | 2.5 m | 0.850 [0.801, 0.897] | 0.685 [0.636, 0.733] | 0.317 [0.224, 0.406] | 0.125 [0.024, 0.300] |

With the smoothing off:

| Rung | Arm | dominant recall | codominant recall | intermediate recall | suppressed recall |
| --- | --- | --- | --- | --- | --- |
| native | variable | 0.715 [0.648, 0.783] | 0.542 [0.484, 0.601] | 0.185 [0.127, 0.248] | 0.025 [0.000, 0.097] |
| native | 2.5 m | 0.862 [0.812, 0.908] | 0.716 [0.666, 0.763] | 0.333 [0.243, 0.423] | 0.150 [0.042, 0.353] |

The 2.5 m control minus the variable window on every level, with the declared
smoothing rule:

| Rung | Window | dominant change | codominant change | intermediate change | suppressed change |
| --- | --- | --- | --- | --- | --- |
| native | 2.5 m | +0.138 [+0.095, +0.179] | +0.167 [+0.140, +0.195] | +0.136 [+0.090, +0.184] | +0.100 [+0.000, +0.245] |
| 8 | 2.5 m | +0.037 [+0.018, +0.058] | +0.043 [+0.032, +0.055] | +0.027 [+0.016, +0.040] | +0.025 [+0.000, +0.083] |
| 4 | 2.5 m | +0.032 [+0.014, +0.053] | +0.034 [+0.024, +0.044] | +0.025 [+0.014, +0.040] | +0.000 [+0.000, +0.000] |
| 3.2 | 2.5 m | +0.052 [+0.033, +0.073] | +0.042 [+0.032, +0.053] | +0.022 [+0.009, +0.036] | +0.000 [+0.000, +0.000] |
| 2 | 2.5 m | +0.037 [+0.018, +0.060] | +0.041 [+0.032, +0.052] | +0.020 [+0.009, +0.033] | +0.025 [+0.000, +0.100] |
| 1 | 2.5 m | +0.032 [+0.011, +0.060] | +0.036 [+0.025, +0.048] | +0.022 [+0.011, +0.034] | +0.025 [+0.000, +0.107] |

With the smoothing off:

| Rung | Window | dominant change | codominant change | intermediate change | suppressed change |
| --- | --- | --- | --- | --- | --- |
| native | 2.5 m | +0.147 [+0.104, +0.191] | +0.174 [+0.150, +0.201] | +0.149 [+0.104, +0.193] | +0.125 [+0.026, +0.304] |
| 8 | 2.5 m | +0.121 [+0.086, +0.161] | +0.126 [+0.108, +0.145] | +0.127 [+0.099, +0.156] | +0.125 [+0.021, +0.290] |
| 4 | 2.5 m | +0.133 [+0.092, +0.169] | +0.140 [+0.116, +0.164] | +0.118 [+0.087, +0.150] | +0.100 [+0.024, +0.250] |
| 3.2 | 2.5 m | +0.107 [+0.071, +0.148] | +0.135 [+0.112, +0.159] | +0.139 [+0.102, +0.179] | +0.075 [+0.000, +0.182] |
| 2 | 2.5 m | +0.101 [+0.072, +0.131] | +0.129 [+0.111, +0.147] | +0.121 [+0.091, +0.158] | +0.125 [+0.025, +0.269] |
| 1 | 2.5 m | +0.095 [+0.064, +0.124] | +0.116 [+0.098, +0.134] | +0.089 [+0.062, +0.121] | +0.050 [+0.000, +0.167] |

The recall gain is spread evenly over the crown classes: at native density
0.14 for dominant, 0.17 for codominant and 0.14 for intermediate stems under
the declared rule. It is not confined to the understory. The shifted copies
gain nearly as much in the overstory and in the understory (see the recall of
the shifted copies above), so these tables do not show which stems the
variable window misses.
The suppressed class holds 40 stems and its intervals are wide.

## Censused subplots

The primary control and the variable window inside the censused subplot
interiors of the headline census declaration (57 plots, 1,190 references),
where a detection outside the mapped reference does not count as commission.
With the declared smoothing rule:

| Rung | variable F1 | variable recall | variable precision | variable detections | 2.5 m F1 | 2.5 m recall | 2.5 m precision | 2.5 m detections |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | 0.608 [0.566, 0.651] | 0.499 | 0.779 | 642 | 0.609 [0.567, 0.653] | 0.646 | 0.576 | 1146 |
| 8 | 0.502 [0.456, 0.548] | 0.355 | 0.859 | 404 | 0.542 [0.492, 0.590] | 0.399 | 0.845 | 465 |
| 4 | 0.504 [0.455, 0.550] | 0.357 | 0.858 | 395 | 0.534 [0.486, 0.583] | 0.389 | 0.849 | 436 |
| 3.2 | 0.495 [0.450, 0.538] | 0.347 | 0.862 | 390 | 0.535 [0.486, 0.583] | 0.390 | 0.852 | 445 |
| 2 | 0.481 [0.435, 0.527] | 0.334 | 0.863 | 365 | 0.521 [0.474, 0.565] | 0.375 | 0.855 | 421 |
| 1 | 0.475 [0.440, 0.511] | 0.327 | 0.867 | 369 | 0.508 [0.475, 0.545] | 0.361 | 0.857 | 419 |

| Rung | Window | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- |
| native | 2.5 m | +0.001 [−0.039, +0.040] | +0.147 [+0.118, +0.176] | −0.203 [−0.248, −0.160] | 1.79 |
| 8 | 2.5 m | +0.040 [+0.027, +0.053] | +0.045 [+0.033, +0.057] | −0.014 [−0.029, +0.001] | 1.15 |
| 4 | 2.5 m | +0.029 [+0.018, +0.041] | +0.032 [+0.022, +0.044] | −0.010 [−0.023, +0.003] | 1.10 |
| 3.2 | 2.5 m | +0.040 [+0.029, +0.052] | +0.043 [+0.032, +0.056] | −0.010 [−0.023, +0.001] | 1.14 |
| 2 | 2.5 m | +0.040 [+0.029, +0.051] | +0.041 [+0.031, +0.052] | −0.008 [−0.022, +0.005] | 1.15 |
| 1 | 2.5 m | +0.034 [+0.020, +0.046] | +0.034 [+0.023, +0.046] | −0.010 [−0.026, +0.003] | 1.14 |

With the smoothing off:

| Rung | variable F1 | variable recall | variable precision | variable detections | 2.5 m F1 | 2.5 m recall | 2.5 m precision | 2.5 m detections |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | 0.619 [0.575, 0.661] | 0.519 | 0.766 | 685 | 0.614 [0.574, 0.657] | 0.676 | 0.562 | 1238 |
| 8 | 0.623 [0.581, 0.666] | 0.529 | 0.758 | 699 | 0.630 [0.593, 0.669] | 0.643 | 0.618 | 1066 |
| 4 | 0.606 [0.565, 0.646] | 0.510 | 0.746 | 677 | 0.618 [0.580, 0.655] | 0.636 | 0.600 | 1095 |
| 3.2 | 0.612 [0.570, 0.656] | 0.513 | 0.758 | 683 | 0.624 [0.588, 0.660] | 0.628 | 0.620 | 1038 |
| 2 | 0.613 [0.572, 0.656] | 0.513 | 0.762 | 669 | 0.621 [0.581, 0.661] | 0.619 | 0.623 | 1008 |
| 1 | 0.569 [0.525, 0.611] | 0.450 | 0.772 | 571 | 0.602 [0.563, 0.642] | 0.561 | 0.650 | 863 |

| Rung | Window | F1 change | Recall change | Precision change | Detection ratio |
| --- | --- | --- | --- | --- | --- |
| native | 2.5 m | −0.005 [−0.043, +0.035] | +0.156 [+0.129, +0.182] | −0.204 [−0.248, −0.165] | 1.81 |
| 8 | 2.5 m | +0.007 [−0.018, +0.035] | +0.113 [+0.093, +0.133] | −0.140 [−0.166, −0.114] | 1.53 |
| 4 | 2.5 m | +0.012 [−0.013, +0.036] | +0.126 [+0.104, +0.147] | −0.146 [−0.172, −0.122] | 1.62 |
| 3.2 | 2.5 m | +0.012 [−0.018, +0.042] | +0.114 [+0.089, +0.138] | −0.138 [−0.166, −0.112] | 1.52 |
| 2 | 2.5 m | +0.008 [−0.019, +0.036] | +0.107 [+0.087, +0.127] | −0.139 [−0.171, −0.110] | 1.51 |
| 1 | 2.5 m | +0.033 [+0.011, +0.056] | +0.110 [+0.092, +0.129] | −0.122 [−0.153, −0.094] | 1.51 |

- **Inside the censused subplots the native-density difference is not
  measurable.** +0.001 [−0.039, +0.040] under the declared rule and −0.005
  [−0.043, +0.035] with the smoothing off; both intervals are wide enough to
  hold the nominal-core loss. Precision still falls by 0.20: most of the
  control's extra detections match no censused stem of at least 10 cm
  diameter, and the extra stems it finds offset them in F1.
- **The gain under the smoothing rule is larger there.** +0.029 to +0.040 F1
  on the thinned levels, each interval above zero.
- **With the smoothing off the control is level with the variable window**
  down to 1.3 pulses/m² and 0.033 [+0.011, +0.056] higher at 0.6.

No chance null was computed inside the censused subplots, and stems under
10 cm diameter are outside the reference there too.

## Against the smoothing rule

This comparison across the two smoothing settings was added after the first
score; the protocol compares within a setting only.

On the thinned levels the best constant window under the declared rule scores
F1 0.397 to 0.421, and the variable window with the smoothing off scores 0.431
to 0.463. The smoothing rule costs the baseline 0.057 to 0.068 F1 there
([baseline smoothing study](baseline-smoothing-sensitivity-results.md)), and a
smaller window makes up 0.020 to 0.026 in raw F1. The window is the smaller
of the two levers.

## Detectors not run

The control was proposed together with two lidRplugins detectors the benchmark
has never run. Neither executes with the pinned packages (lidRplugins 0.4.0,
installed without its retired dependencies, and lidR 4.3.2).
`probe_lidrplugins_detectors.R` called both through `lidR::locate_trees()` on
18 frozen clips: the first tower and the first distributed plot of each site
(SJER has tower plots only), at native density and at the sparsest rung.

| Call | Calls | Outcome |
| --- | ---: | --- |
| `LayerStacking()` | 18 | Error: there is no package called 'rgeos' |
| `lmfx(ws = 3)` | 18 | Error: object not a >= 2-column array |
| `lmfx(ws = ws_factory(0.10))` | 18 | Error: object not a >= 2-column array |

`rgeos` is no longer on CRAN. `lmfx()` builds its output through an interface
that lidR 4 no longer provides. Running them would mean building a retired
dependency for one and re-implementing the other, and a re-implementation
would no longer be the package's detector.

## Compute

Timing was not part of the protocol. With the harness of the
[compute-cost study](compute-cost-results.md) on its nine plots at native
density (45,465 to 173,650 points), one call at a time, and CHM-VWF re-timed
in the same session:

| Run                       | Plots | Median wall, s | Maximum wall, s | Median detection, s | Peak host RSS, MiB |
| ------------------------- | ----: | -------------: | --------------: | ------------------: | -----------------: |
| CHM-VWF (variable window) |     9 |            3.0 |             3.6 |                0.81 |                303 |
| 2.5 m control             |     9 |            2.3 |             2.5 |                0.25 |                303 |

The control costs no more than the baseline. It was timed twice; in the
first timing the median wall time of both runs was 3.1 s. Its detection step
was faster on these nine calls; the timings do not show why.

## Limits

- **Post hoc.** The windows were fixed before the control was scored, but
  after the five-site results of the paper's arms were known. The control is a
  sensitivity row, not a benchmark arm, and no window is proposed as a new
  baseline.
- **Three windows, not a search.** Nothing here says which window is best. The
  2.5 m value was proposed by a methods survey made for the benchmark on 16
  November 2026, whose notes are not part of the repository. The survey took
  the value, and the description of its source as stem-mapped mixed-conifer
  plots in Idaho, from its reading of
  [Sparks et al. 2022](https://doi.org/10.3390/rs14143480). The publisher's
  site refused automated access, so neither was re-checked against the paper
  and no score from it is quoted.
- **Brackets bound, they do not isolate.** No run varies the window with
  height at a matched size, so the cost or gain of the height dependence
  itself is known only to lie within the brackets' differences.
- **Twelve unadjusted comparisons.** One interval in twenty excludes zero by
  chance alone, and the adjustment above removes the native-density reading.
- **One mixed level.** Under the declared rule the native level pools
  smoothed and unsmoothed plots that move in opposite directions.
- **Incomplete reference.** On the nominal cores unmapped trees count as
  commission, which penalises the run with more detections. The censused
  subplots answer that for the primary control only, without a chance null,
  and stems under 10 cm diameter count as commission there as well.
- **One canopy model.** The window acts on a raster whose resolution follows
  the density: a 2.5 m window is 10 cells across at 0.25 m and 5 cells at
  0.5 m. Another canopy model or resolution rule could move these differences.
- **Five sites.** The bootstrap resamples plots within the five sites, which
  are fixed. The intervals say nothing about other sites or forest types.
- **Two runs.** lasR's canopy-model maxima differed in 58 control cells
  between the two runs and by one detection in one baseline cell; no scored
  count of the control changed.

## Outputs

Under `<work>/fixed_window_runs/`, none of it inside the paper's job
directories:

- `ws2.5`, `ws3`, `ws5`, each also with `_nosmooth`, `_ql2` and
  `_nosmooth_ql2`: one job directory per window, smoothing setting and sealed
  root, with `neon/<SITE>/lidrplugins_results.csv`, the persisted detections
  and the chance-null re-scores under `sensitivity/`;
- `variable`, `variable_nosmooth` and their `_ql2` twins: the variable-window
  re-runs of the parity check;
- `analysis/`: `fixed_window_checks.csv`, the pooled scores and differences
  (`fixed_window_pooled.csv`, `fixed_window_contrasts.csv`), crown classes
  (`fixed_window_strata*.csv`), chance agreement
  (`fixed_window_corrected*.csv`, `fixed_window_null_recall*.csv`), censused
  subplots (`fixed_window_census*.csv`), the adjusted primary differences
  (`fixed_window_primary_adjusted.csv`), the interaction of the smoothing
  setting with the window (`fixed_window_interaction.csv`), the native split
  (`fixed_window_native_split*.csv`) and `fixed_window_tables.md`, from which
  every table of this page that reports a score is copied;
- `lidrplugins_probe.csv` and `compute_cost/`.

The first run is kept beside it as
`<work>/fixed_window_runs.2026-12-07-first-run/`.

## Reproduce

```sh
bash scripts/run_fixed_window_control.sh WORK=work        # every stage
bash scripts/run_fixed_window_control.sh STAGES=analyze   # tables only
bash scripts/compute_cost.sh OUT=work/fixed_window_runs/compute_cost \
  ARMS=chm_vwf,chm_fixed
```

The stages are `detect`, `null`, `census`, `analyze` and `probe`. The run needs
the paper's job directory (`work/paper_runs`, with the unsmoothed and QL2
directories beside it) and the two sealed roots. With `JOBS=8 CORES=12`
detection took four minutes and the chance nulls fourteen.
