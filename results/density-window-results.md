# SegmentAnyTree near the QL2 floor, and the cost of one fixed detector

The paper keeps SegmentAnyTree off clouds below 2 pulses/m² and compares
detectors run unchanged at every density level. This study measures where
below that floor SegmentAnyTree falls behind, by the first-return density of
each plot core, and what running one detector at every level costs against
the best detector of each level. It is post hoc, added in December 2026 after
the paper's tables were fixed and its archive was deposited, in answer to a
review of the draft; it re-pools the paper's scores, runs no detector, and its
outputs are not in the archive.

## Summary

- **From 1.0 to 2.0 pulses/m² as a whole, SegmentAnyTree trails every
  alternative**: by 0.024 to 0.028 F1 against ForestFormer3D, TreeisoNet,
  `multichm` and CHM-VWF without its smoothing, narrowly against
  ForestFormer3D and `multichm`. Keeping it off clouds below 2 pulses/m² is a
  reasonable precaution.
- **The floor is not a measured threshold.** Over the five sites
  SegmentAnyTree is level with all four from 1.5 to 2.0 pulses/m² and trails
  all four, by 0.059 to 0.075, from 1.0 to 1.25; the 23 cells between are
  too few to place the change. In California it already trails
  ForestFormer3D and `multichm` from 1.5 to 2.0, by 0.063 and 0.075.
- **The windows mostly re-sort the thinning levels.** Inside 1.0 to 2.0
  pulses/m² the deficit lies in the cells of the 1.1 level, which are
  sparser in first returns and in all returns than those of the 1.8 level,
  so this series cannot separate first-return from all-return density.
- **In Washington the gain of switching below 2 pulses/m² comes from the
  cells below 1.0 and from observed F1.** `multichm` leads SegmentAnyTree by
  0.281 F1 below 1.0 pulses/m² and is level with it from 1.0 to 2.0; over
  all 203 cells its corrected gain, +0.012, is level.
- **Run at every level, ForestFormer3D loses at most 0.021 F1 to the level's
  best of the eight**, TreeisoNet 0.052, `multichm` 0.042 and SegmentAnyTree
  0.312. These bests are chosen on the same data, so the losses overstate
  the cost of a fixed choice.
- **Choosing the detector that is best at native density is not a safe
  rule.** ForestFormer3D is the native best in 62% of the plot resamples
  and SegmentAnyTree in the rest, and with ForestFormer3D's second run
  SegmentAnyTree is ahead, 0.4947 against 0.4926; SegmentAnyTree is the one
  that collapses at 0.6 pulses/m².

## Design

- **Cells.** The 106 plots of the paper's adopted population at six levels,
  636 cells: native density and thinned copies with all-return targets of 8,
  4, 3.2, 2 and 1 points/m², named by their five-site medians in the plot
  cores: 9.8 (native), 4.4, 2.2, 1.8 (the QL2 level), 1.1 and
  0.6 pulses/m².
- **Windows.** Each cell's first returns per m² inside its nominal plot core,
  as the [density routing](density-routing-results.md) bands cells, place it
  in one of eight windows (edges at 1.0, 1.25, 1.5, 2.0, 2.5, 4.0 and
  8.0 pulses/m², lower edge included) and in the spans 1.0 to 2.0 and below
  2.0, the routing's band below the QL2 floor. Its all returns per m² are
  reported alongside. A stem counts once per level.
- **Scores.** The paper's chance-agreement re-scores at the 4 m and 2 m
  match radii, observed and null (each cell's mean counts over 200 random
  shifts), pooled by summing counts over a window's cells. Excess F1 is F1
  minus null F1; corrected F1 is (F1 − null F1) / (1 − null F1).
- **Resamples.** The master tables' 1,000 plot resamples (plots within
  site, seed 20261002), drawn once over the 106 plots, so differences are
  paired. A window or region pools the resampled plots it holds, and a plot
  without a cell in it counts zero, as the routing pools its bands.
- **Comparisons.** SegmentAnyTree's F1 minus that of ForestFormer3D,
  TreeisoNet, `multichm`, CHM-VWF without its smoothing (from the
  [baseline-smoothing study](baseline-smoothing-sensitivity-results.md)) and
  CHM-VWF. Level means that the 95% interval includes zero, which is not
  proof of equivalence; narrow means that it excludes zero but ends within
  0.01 of it.
- **Fixed detectors.** At each level each of the eight detectors run at
  every density, and CHM-VWF without its smoothing, is measured against the
  best of the eight by F1, chosen once on the estimate and again in every
  resample. ForestFormer3D's second run is that of the [repeat-run
  study](learned-repeat-results.md).
- **Parity.** The script stops unless it reproduces, to 1e-9, the master tables'
  F1 of the eight detectors at every level in each scope (Table 4 of the
  manuscript, also to its printed rounding), the observed and null F1 of all
  nine detectors at both radii, the Washington gain below 2 pulses/m² of the
  [density routing](density-routing-results.md) (its native-only choice by band,
  also as printed) and its band sizes, and the second run's scores. All checks
  pass (`checks.txt`).

## Windows of first-return density

Five sites; cells of each density level in each window:

| Window | Cells | Plots | Stems | Median pulses/m² | Median points/m² | Cells at 9.8 | Cells at 4.4 | Cells at 2.2 | Cells at 1.8 | Cells at 1.1 | Cells at 0.6 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| < 1.0 | 122 | 106 | 2,808 | 0.58 | 1.00 | 0 | 0 | 0 | 0 | 16 | 106 |
| 1.0–1.25 | 65 | 65 | 1,979 | 1.09 | 2.00 | 0 | 0 | 0 | 0 | 65 | 0 |
| 1.25–1.5 | 23 | 23 | 276 | 1.40 | 2.01 | 0 | 0 | 0 | 8 | 15 | 0 |
| 1.5–2.0 | 101 | 89 | 2,583 | 1.72 | 3.21 | 0 | 0 | 20 | 71 | 10 | 0 |
| 2.0–2.5 | 83 | 82 | 2,121 | 2.18 | 3.98 | 0 | 0 | 60 | 23 | 0 | 0 |
| 2.5–4.0 | 48 | 44 | 643 | 3.05 | 4.04 | 0 | 18 | 26 | 4 | 0 | 0 |
| 4.0–8.0 | 113 | 93 | 2,784 | 4.79 | 8.03 | 25 | 88 | 0 | 0 | 0 | 0 |
| ≥ 8.0 | 81 | 81 | 1,956 | 10.80 | 20.31 | 81 | 0 | 0 | 0 | 0 | 0 |
| 1.0–2.0 | 189 | 106 | 4,838 | 1.53 | 3.14 | 0 | 0 | 20 | 79 | 90 | 0 |
| < 2.0 | 311 | 106 | 7,646 | 1.09 | 2.00 | 0 | 0 | 20 | 79 | 106 | 106 |

Most windows hold mainly one level, and their median all-return density is
close to its target: 1.00 points/m² below 1.0 pulses/m², 2.00 from 1.0 to
1.25 and 3.21 from 1.5 to 2.0.

## SegmentAnyTree by window

Five sites, 4 m: SegmentAnyTree's F1 and its paired difference to each
alternative.

| Window | Cells | SegmentAnyTree F1 | minus ForestFormer3D | minus TreeisoNet | minus `multichm` | minus CHM-VWF without smoothing | minus CHM-VWF |
| --- | --- | --- | --- | --- | --- | --- | --- |
| < 1.0 | 122 | 0.147 [0.128, 0.170] | −0.274 [−0.299, −0.247] | −0.291 [−0.325, −0.259] | −0.288 [−0.312, −0.263] | −0.284 [−0.313, −0.256] | −0.226 [−0.250, −0.203] |
| 1.0–1.25 | 65 | 0.383 [0.352, 0.413] | −0.066 [−0.093, −0.040] | −0.075 [−0.099, −0.055] | −0.059 [−0.092, −0.028] | −0.073 [−0.093, −0.055] | −0.000 [−0.026, +0.028] |
| 1.25–1.5 | 23 | 0.435 [0.353, 0.512] | +0.034 [−0.057, +0.110] | +0.045 [−0.019, +0.109] | −0.008 [−0.091, +0.064] | −0.017 [−0.080, +0.043] | +0.016 [−0.047, +0.077] |
| 1.5–2.0 | 101 | 0.448 [0.420, 0.475] | −0.011 [−0.034, +0.011] | −0.007 [−0.024, +0.009] | −0.004 [−0.028, +0.019] | −0.000 [−0.021, +0.020] | +0.054 [+0.029, +0.079] |
| 2.0–2.5 | 83 | 0.462 [0.434, 0.488] | +0.011 [−0.013, +0.032] | +0.011 [−0.009, +0.032] | +0.027 [+0.001, +0.051] | +0.012 [−0.009, +0.033] | +0.076 [+0.048, +0.106] |
| 2.5–4.0 | 48 | 0.486 [0.437, 0.536] | +0.027 [−0.007, +0.061] | +0.051 [+0.014, +0.088] | +0.023 [−0.010, +0.060] | +0.037 [+0.005, +0.070] | +0.069 [+0.020, +0.117] |
| 4.0–8.0 | 113 | 0.486 [0.458, 0.510] | −0.006 [−0.026, +0.013] | +0.037 [+0.017, +0.057] | +0.032 [+0.008, +0.053] | +0.023 [+0.002, +0.042] | +0.081 [+0.057, +0.106] |
| ≥ 8.0 | 81 | 0.497 [0.466, 0.528] | +0.004 [−0.018, +0.024] | +0.051 [+0.027, +0.076] | +0.052 [+0.027, +0.074] | +0.046 [+0.020, +0.072] | +0.046 [+0.020, +0.072] |
| 1.0–2.0 | 189 | 0.424 [0.400, 0.446] | −0.027 [−0.046, −0.010] | −0.028 [−0.043, −0.012] | −0.024 [−0.046, −0.003] | −0.028 [−0.043, −0.013] | +0.033 [+0.013, +0.052] |
| < 2.0 | 311 | 0.350 [0.328, 0.369] | −0.091 [−0.109, −0.074] | −0.098 [−0.113, −0.083] | −0.094 [−0.116, −0.074] | −0.095 [−0.111, −0.080] | −0.035 [−0.053, −0.019] |

SegmentAnyTree is level with the four alternatives from 1.5 to 2.0
pulses/m² and trails all four from 1.0 to 1.25. The 23 cells between give
intervals too wide to place the change. From 2.0 to 2.5 it is level with
three and narrowly leads `multichm`. It leads CHM-VWF from 1.5 pulses/m² up
and is level with it from 1.0 to 1.25.

By region, 4 m, windows from 1.0 to 2.5 pulses/m² (`window_scores.csv` holds
every window):

| Region | Window | Cells | SegmentAnyTree F1 | minus ForestFormer3D | minus TreeisoNet | minus `multichm` | minus CHM-VWF without smoothing | minus CHM-VWF |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| California | 1.0–1.25 | 18 | 0.308 [0.252, 0.365] | −0.092 [−0.149, −0.027] | −0.041 [−0.099, +0.015] | −0.098 [−0.158, −0.038] | −0.052 [−0.098, −0.007] | −0.025 [−0.094, +0.046] |
| California | 1.5–2.0 | 31 | 0.365 [0.324, 0.414] | −0.063 [−0.097, −0.028] | −0.005 [−0.044, +0.037] | −0.075 [−0.120, −0.034] | −0.005 [−0.045, +0.036] | +0.013 [−0.035, +0.064] |
| California | 2.0–2.5 | 37 | 0.401 [0.351, 0.457] | −0.012 [−0.052, +0.031] | +0.046 [+0.011, +0.084] | −0.021 [−0.063, +0.024] | +0.035 [−0.000, +0.069] | +0.066 [+0.016, +0.116] |
| California | 1.0–2.0 | 63 | 0.346 [0.309, 0.389] | −0.057 [−0.087, −0.022] | −0.008 [−0.038, +0.027] | −0.076 [−0.112, −0.043] | −0.025 [−0.054, +0.002] | −0.001 [−0.038, +0.037] |
| Washington | 1.0–1.25 | 47 | 0.401 [0.366, 0.432] | −0.062 [−0.091, −0.033] | −0.087 [−0.113, −0.066] | −0.051 [−0.087, −0.016] | −0.079 [−0.101, −0.058] | +0.005 [−0.023, +0.036] |
| Washington | 1.5–2.0 | 70 | 0.469 [0.438, 0.499] | +0.001 [−0.026, +0.025] | −0.012 [−0.030, +0.007] | +0.014 [−0.013, +0.040] | −0.001 [−0.026, +0.023] | +0.064 [+0.034, +0.093] |
| Washington | 2.0–2.5 | 46 | 0.487 [0.457, 0.513] | +0.019 [−0.008, +0.043] | −0.007 [−0.034, +0.017] | +0.046 [+0.014, +0.072] | +0.002 [−0.026, +0.028] | +0.082 [+0.045, +0.117] |
| Washington | 1.0–2.0 | 126 | 0.446 [0.421, 0.471] | −0.021 [−0.044, −0.001] | −0.039 [−0.055, −0.022] | −0.010 [−0.035, +0.014] | −0.031 [−0.048, −0.012] | +0.042 [+0.018, +0.066] |

In California SegmentAnyTree trails ForestFormer3D and `multichm` from 1.5
to 2.0 pulses/m², and is level with both from 2.0 to 2.5. In Washington it
is level with all four from 1.5 to 2.0 and trails all four from 1.0 to 1.25.

Five sites at the 2 m radius, windows from 1.0 to 2.5 pulses/m²:

| Window | Cells | SegmentAnyTree F1 | minus ForestFormer3D | minus TreeisoNet | minus `multichm` | minus CHM-VWF without smoothing | minus CHM-VWF |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1.0–1.25 | 65 | 0.268 [0.242, 0.294] | −0.040 [−0.062, −0.018] | −0.087 [−0.107, −0.069] | −0.029 [−0.054, −0.005] | −0.068 [−0.086, −0.049] | −0.003 [−0.027, +0.020] |
| 1.25–1.5 | 23 | 0.274 [0.193, 0.348] | +0.005 [−0.054, +0.058] | −0.012 [−0.054, +0.027] | +0.023 [−0.044, +0.092] | −0.021 [−0.073, +0.019] | +0.002 [−0.071, +0.074] |
| 1.5–2.0 | 101 | 0.316 [0.288, 0.346] | −0.008 [−0.030, +0.013] | −0.039 [−0.057, −0.019] | +0.015 [−0.008, +0.040] | −0.019 [−0.040, +0.003] | +0.025 [−0.000, +0.052] |
| 2.0–2.5 | 83 | 0.327 [0.296, 0.357] | +0.010 [−0.014, +0.035] | −0.016 [−0.037, +0.005] | +0.036 [+0.012, +0.060] | −0.010 [−0.031, +0.015] | +0.054 [+0.026, +0.082] |
| 1.0–2.0 | 189 | 0.296 [0.273, 0.320] | −0.017 [−0.034, −0.001] | −0.054 [−0.067, −0.040] | +0.000 [−0.019, +0.021] | −0.037 [−0.051, −0.020] | +0.015 [−0.006, +0.034] |

At 2 m the pattern is the same except against TreeisoNet, which
SegmentAnyTree already trails from 1.5 to 2.0 pulses/m². Over 1.0 to 2.0 it
trails TreeisoNet and CHM-VWF without its smoothing, narrowly trails
ForestFormer3D and is level with `multichm`.

## Inside 1.0 to 2.0 pulses/m², by level

SegmentAnyTree minus each alternative on the cells of one level within a
window, 4 m. The 20 cells of the 2.2 level all lie from 1.5 to 2.0.

| Scope | Window, level | Cells | Median pulses/m² | Median points/m² | minus ForestFormer3D | minus TreeisoNet | minus `multichm` | minus CHM-VWF without smoothing | minus CHM-VWF |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| five sites | 1.0–2.0, level 2.2 | 20 | 1.91 | 3.99 | +0.008 [−0.049, +0.069] | +0.013 [−0.022, +0.050] | −0.007 [−0.057, +0.059] | +0.002 [−0.047, +0.047] | +0.065 [−0.007, +0.137] |
| five sites | 1.0–2.0, level 1.8 | 79 | 1.70 | 3.20 | −0.012 [−0.033, +0.009] | −0.007 [−0.022, +0.012] | −0.001 [−0.028, +0.022] | −0.001 [−0.022, +0.021] | +0.054 [+0.031, +0.079] |
| five sites | 1.0–2.0, level 1.1 | 90 | 1.15 | 2.00 | −0.055 [−0.080, −0.030] | −0.062 [−0.083, −0.044] | −0.055 [−0.084, −0.028] | −0.066 [−0.086, −0.048] | −0.001 [−0.025, +0.025] |
| five sites | 1.5–2.0, level 1.8 | 71 | 1.71 | 3.20 | −0.012 [−0.035, +0.010] | −0.010 [−0.027, +0.008] | −0.001 [−0.029, +0.023] | −0.002 [−0.024, +0.019] | +0.055 [+0.032, +0.081] |
| five sites | 1.5–2.0, level 1.1 | 10 | 1.54 | 2.01 | −0.055 [−0.142, +0.023] | −0.017 [−0.151, +0.096] | −0.058 [−0.207, +0.058] | +0.021 [−0.105, +0.153] | −0.002 [−0.103, +0.110] |
| five sites | 1.25–1.5, level 1.8 | 8 | 1.43 | 3.19 | +0.004 [−0.122, +0.113] | +0.077 [−0.008, +0.148] | +0.005 [−0.137, +0.141] | +0.027 [−0.067, +0.112] | +0.052 [−0.063, +0.155] |
| five sites | 1.25–1.5, level 1.1 | 15 | 1.37 | 2.00 | +0.024 [−0.079, +0.117] | +0.013 [−0.052, +0.086] | −0.018 [−0.117, +0.066] | −0.053 [−0.122, +0.025] | −0.009 [−0.088, +0.065] |
| California | 1.5–2.0, level 1.8 | 19 | 1.84 | 3.21 | −0.058 [−0.099, −0.012] | +0.001 [−0.038, +0.047] | −0.072 [−0.121, −0.025] | −0.007 [−0.048, +0.038] | +0.018 [−0.035, +0.077] |
| California | 1.5–2.0, level 1.1 | 10 | 1.54 | 2.01 | −0.055 [−0.142, +0.023] | −0.017 [−0.151, +0.096] | −0.058 [−0.207, +0.058] | +0.021 [−0.105, +0.153] | −0.002 [−0.103, +0.110] |

The deficit lies in the 90 cells of the 1.1 level, where SegmentAnyTree
trails all four alternatives by 0.055 to 0.066; on the 79 cells of the 1.8
level it is level with all four. The two sets differ in both densities
(medians 1.15 against 1.70 pulses/m², 2.00 against 3.20 points/m²). Where
the two levels share a window, the smaller sets, of 8 to 15 cells, give
intervals 0.14 to 0.28 wide. The series therefore cannot separate
first-return from all-return density. In California the deficit from 1.5 to
2.0 pulses/m² holds on the 19 cells of the 1.8 level alone.

## Washington below 2 pulses/m²

`multichm` minus SegmentAnyTree, Washington, 4 m:

| Window | Cells | F1 | Excess F1 | Corrected F1 |
| --- | --- | --- | --- | --- |
| < 1.0 | 77 | +0.281 [+0.254, +0.308] | +0.038 [+0.021, +0.056] | +0.076 [+0.054, +0.101] |
| 1.0–2.0 | 126 | +0.010 [−0.014, +0.035] | −0.016 [−0.030, −0.001] | −0.019 [−0.040, +0.004] |
| < 2.0 | 203 | +0.080 [+0.058, +0.103] | −0.002 [−0.014, +0.011] | +0.012 [−0.006, +0.031] |

The last row is the routing's gain below the QL2 floor in Washington. It comes
from the 77 cells below 1.0 pulses/m², and over all 203 cells it is a gain in
observed F1 only: from 1.0 to 2.0 `multichm` narrowly trails in excess F1, so
the excess and corrected differences are level.

## The cost of one detector at every level

Five sites, 4 m: F1 shortfall from the level's best of the eight, chosen on
the estimate (first row); the largest over the six levels, the mean over the
thinned levels, and the share of resamples in which the detector is the best
at native density.

| Detector | 9.8 | 4.4 | 2.2 | 1.8 | 1.1 | 0.6 | Largest | Mean over the thinned levels | Best at native density |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Best of the eight | ForestFormer3D 0.498 | ForestFormer3D 0.487 | SegmentAnyTree 0.469 | ForestFormer3D 0.452 | AMS3D 0.459 | TreeisoNet 0.440 |  |  |  |
| ForestFormer3D | 0.000 | 0.000 | 0.011 | 0.000 | 0.021 | 0.019 | 0.021 | 0.010 | 62% |
| SegmentAnyTree | 0.004 | 0.001 | 0.000 | 0.003 | 0.083 | 0.312 | 0.312 | 0.080 | 38% |
| TreeisoNet | 0.052 | 0.036 | 0.016 | 0.003 | 0.014 | 0.000 | 0.052 | 0.014 | 0% |
| `multichm` | 0.042 | 0.036 | 0.028 | 0.003 | 0.018 | 0.006 | 0.042 | 0.018 | 0% |
| CHM-VWF | 0.048 | 0.092 | 0.073 | 0.060 | 0.076 | 0.066 | 0.092 | 0.073 | 0% |
| AMS3D | 0.258 | 0.174 | 0.080 | 0.040 | 0.000 | 0.003 | 0.258 | 0.059 | 0% |
| `ptrees` | 0.167 | 0.043 | 0.055 | 0.047 | 0.098 | 0.169 | 0.169 | 0.082 | 0% |
| `lmfauto` | 0.112 | 0.147 | 0.185 | 0.179 | 0.197 | 0.171 | 0.197 | 0.176 | 0% |
| CHM-VWF without smoothing | 0.045 | 0.024 | 0.015 | 0.004 | 0.010 | 0.008 | 0.045 | 0.012 | — |

ForestFormer3D's shortfall, with the best chosen again in every resample:

| Level | Best | ForestFormer3D F1 | Shortfall | ForestFormer3D best |
| --- | --- | --- | --- | --- |
| 9.8 | ForestFormer3D | 0.498 | 0.000 [0.000, 0.015] | 62% |
| 4.4 | ForestFormer3D | 0.487 | 0.000 [0.000, 0.015] | 52% |
| 2.2 | SegmentAnyTree | 0.457 | 0.011 [0.000, 0.029] | 16% |
| 1.8 | ForestFormer3D | 0.452 | 0.000 [0.000, 0.020] | 34% |
| 1.1 | AMS3D | 0.438 | 0.021 [0.004, 0.041] | 1% |
| 0.6 | TreeisoNet | 0.421 | 0.019 [0.009, 0.043] | 0% |

The best of a level is the highest of eight scores on the same data, so a
shortfall from it overstates what a fixed choice costs. Where ForestFormer3D
is the best on the estimate, another detector is ahead in 38% to 66% of the
resamples. Its shortfall excludes zero, narrowly, only at 1.1 and
0.6 pulses/m².

ForestFormer3D's two runs against SegmentAnyTree at native density, five
sites, 4 m (`second_run.csv` adds 0.6 pulses/m²):

| Level | Run | ForestFormer3D F1 | SegmentAnyTree F1 | Difference | ForestFormer3D best |
| --- | --- | --- | --- | --- | --- |
| 9.8 | first | 0.4983 | 0.4947 | +0.004 [−0.015, +0.023] | 62% |
| 9.8 | second | 0.4926 | 0.4947 | −0.002 [−0.021, +0.018] | 42% |

At native density the order of the two segmenters turns with the resample
and with the run. Running the native best everywhere would pick
ForestFormer3D with the first run and SegmentAnyTree with the second, which
falls 0.312 F1 behind the best at 0.6 pulses/m².

## Limits

- Post hoc and descriptive: the windows were chosen after the paper's
  results and the review were known.
- Below native density every cell is a thinned copy of a native cloud, and
  the manuscript's comparison with native sparse flights suggests that
  thinning is optimistic (its Section 5.6).
- Some windows are small: 23 cells from 1.25 to 1.5 pulses/m² at the five
  sites, 18 from 1.0 to 1.25 in California.
- A plot's cells at several levels in one window move together under the
  resamples; they are not independent replicates.
- Precision is that of the nominal plot core, which unmapped trees bias low.
- One second run of one detector at two levels: a range, not a distribution.
- The outputs are not in the paper's archive.

## Reproduce

`W` is the work directory that holds the paper's re-run job directory
`paper_runs` and, next to it, `paper_runs_ql2`, `paper_runs_nosmooth`,
`paper_runs_nosmooth_ql2` and `paper_runs_repeat1`, with the outputs of the
chance-agreement re-scores, the master tables, the density routing and the
repeat-run study:

```sh
CLAUDE_JOB_DIR=$W/paper_runs Rscript scripts/density_windows.R
Rscript -e 'testthat::test_file("tests/testthat/test-density-windows.R")'
```

The script (`scripts/density_windows.R`, functions in
`scripts/density_windows_lib.R`) runs in a few seconds and writes
`checks.txt`, `windows.csv`, `window_scores.csv`, `washington_switch.csv`,
`fixed_choice.csv`, `second_run.csv` and `tables.md` to
`$W/paper_runs_checks/density_windows`. The tables above are those of
`tables.md`, some with fewer rows or columns.
