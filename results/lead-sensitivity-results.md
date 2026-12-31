# Leads over CHM-VWF: form of the correction, scored area and reference

The paper reports each detector's lead over CHM-VWF as a difference of
corrected F1. This study asks how far those leads depend on the form of the
chance correction, on the area in which recall and precision are scored and
on the reference. It is post hoc: it was added in December 2026, after the
paper's tables were fixed and its archive was deposited, in answer to a review
of the draft. It reads and re-scores stored outputs only, no detector is
re-run, and its outputs are not in the archive.

## Summary

- **The observed leads hold under every scored area.** Both segmenters'
  observed F1 leads exclude zero on the nominal cores and inside the censused
  subplots under all three scored areas (+0.044 to +0.077, Table 5).
- **Inside censused subplots, SegmentAnyTree's corrected lead excludes zero
  only when each detector is scaled by its own headroom:** +0.063
  [+0.016, +0.108] corrected, +0.017 [−0.008, +0.039] above the null, +0.030
  [−0.013, +0.069] with a shared headroom (Table 1). Under the stricter
  exclusion rule the corrected lead is level too.
- **The larger censused lead comes from geometry, not from the census
  references.** On the same 57 plots the corrected lead changes by +0.034
  [−0.002, +0.064] in all: +0.036 [+0.002, +0.065] from the nominal core to
  the censused interior, −0.002 [−0.013, +0.009] from the nominal stems to the
  census references. Above the null it changes by +0.005 [−0.013, +0.022]
  (Table 3).
- **One scored area moves the segmenters' corrected leads on the nominal cores
  by at most 0.003.** Inside censused subplots, with matches inside only,
  SegmentAnyTree's corrected lead is +0.042 [+0.003, +0.080] and Li 2012 is
  second in corrected F1 (Tables 4 and 5). Matches outside the scored area give
  3.4 to 5.5 points of recall on the nominal cores and 7.6 to 11.5 inside
  censused subplots (Table 6).
- **Neither form is neutral, and the simulation does not settle the
  choice.** At fixed skill, F1 above the null falls as the null rises;
  corrected F1 is constant when recall and precision skill are equal and
  rises when they differ (Table 8). The corrected form is closest to the oracle
  where the two nulls differ by 0.002 (Table 7).
- **Tied field records do not move the leads.** 108 adopted stems have
  several records equally near 2021; without them the observed leads change
  by less than 0.003 (Table 9).

## Design

- **Plots and levels.** The adopted population: 106 plots and 2,525 stems on
  the nominal cores; 57 plots and 1,190 references inside the censused
  subplots, as in the [censused chance agreement](censused-chance-agreement-results.md).
  Levels are five-site medians of first-return density in the plot cores:
  9.8 (native), 4.4, 2.2, 1.8 (the QL2 level), 1.1 and 0.6 pulses/m², from
  all-return targets of 8, 4, 3.2, 2 and 1 points/m².
- **Forms.** Null F1 is the F1 of the mean counts over the paper's 200
  toroidal shifts; excess F1 is F1 − null F1; corrected F1, the paper's
  measure, is (F1 − null F1)/(1 − null F1). A lead is a detector's value
  minus CHM-VWF's on the same plots. The shared-headroom lead divides the
  excess lead by CHM-VWF's 1 − null F1.
- **Scored areas.** "Published" (the paper's) matches detections within the
  area plus 4 m and counts precision inside it. "Inside" removes detections
  outside the area before matching. "Margin" also counts a matched margin
  detection in both precision terms. Shifted detections are scored alike.
- **Reference steps, 57 plots.** S0: nominal core and stems. S1: censused
  interior, the nominal stems inside it. S2: censused interior and census
  references, the published censused scoring.
- **Intervals.** The master tables' 1,000 plot resamples within site, seed
  20261002; leads and changes are paired. Level: the interval includes zero,
  which is not proof of equivalence. Narrow: it excludes zero but ends within
  0.01 of it. Clear: otherwise.
- **Parity.** The script first reproduces the paper's pooled leads and
  corrected F1 (nominal: both radii, every level, both baselines; censused:
  both radii, the stricter rule, the 48 plots) and the simulation's leads,
  within 2.4 × 10⁻¹⁵, and its re-scored counts equal the committed cells and
  the repository's scorers exactly (`checks.txt`).

## Forms of the lead

Table 1. Leads over CHM-VWF at native density, five sites:

| Setting | Detector | Observed | Excess | Corrected | Shared headroom |
| --- | --- | --- | --- | --- | --- |
| Nominal, 106 plots, 4 m | SegmentAnyTree | +0.044 [+0.021, +0.067] | +0.017 [−0.000, +0.031] | +0.034 [+0.008, +0.057] | +0.025 [−0.000, +0.046] |
| Nominal, 106 plots, 4 m | ForestFormer3D | +0.048 [+0.028, +0.069] | +0.005 [−0.011, +0.018] | +0.020 [−0.002, +0.041] | +0.007 [−0.015, +0.027] |
| Nominal, 106 plots, 2 m | SegmentAnyTree | +0.026 [+0.009, +0.043] | +0.010 [−0.004, +0.024] | +0.017 [−0.001, +0.033] | +0.012 [−0.005, +0.029] |
| Nominal, 106 plots, 2 m | ForestFormer3D | +0.012 [−0.008, +0.031] | −0.000 [−0.014, +0.015] | +0.003 [−0.014, +0.021] | −0.000 [−0.017, +0.018] |
| Censused, 57 plots, 4 m | SegmentAnyTree | +0.068 [+0.036, +0.100] | +0.017 [−0.008, +0.039] | +0.063 [+0.016, +0.108] | +0.030 [−0.013, +0.069] |
| Censused, 57 plots, 4 m | ForestFormer3D | +0.059 [+0.020, +0.099] | −0.004 [−0.025, +0.017] | +0.030 [−0.016, +0.074] | −0.008 [−0.045, +0.029] |
| Censused, 57 plots, 2 m | SegmentAnyTree | +0.047 [+0.021, +0.074] | +0.015 [−0.007, +0.036] | +0.034 [+0.006, +0.063] | +0.019 [−0.008, +0.048] |
| Censused, 57 plots, 2 m | ForestFormer3D | +0.021 [−0.011, +0.054] | +0.003 [−0.021, +0.028] | +0.011 [−0.021, +0.044] | +0.004 [−0.027, +0.038] |
| Censused, stricter rule, 54 plots, 4 m | SegmentAnyTree | +0.059 [+0.022, +0.094] | +0.012 [−0.015, +0.037] | +0.052 [−0.002, +0.100] | +0.022 [−0.028, +0.064] |
| Censused, stricter rule, 54 plots, 4 m | ForestFormer3D | +0.055 [+0.011, +0.100] | −0.007 [−0.029, +0.015] | +0.024 [−0.029, +0.073] | −0.013 [−0.054, +0.027] |
| Censused, without nine plots, 48 plots, 4 m | SegmentAnyTree | +0.057 [+0.025, +0.089] | +0.013 [−0.014, +0.037] | +0.052 [+0.002, +0.098] | +0.023 [−0.025, +0.066] |
| Censused, without nine plots, 48 plots, 4 m | ForestFormer3D | +0.057 [+0.015, +0.103] | +0.002 [−0.025, +0.025] | +0.038 [−0.015, +0.089] | +0.003 [−0.045, +0.043] |

The nine plots left out hold a census reference outside the nominal core.
Inside censused subplots every excess and shared-headroom lead of the two
segmenters is level. SegmentAnyTree's corrected lead is clear at 4 m, narrow
at 2 m and on the 48 plots, and level under the stricter rule.
ForestFormer3D's censused lead is −0.004 above the null and +0.030
corrected, both level. The leads of every detector, for California and
Washington too, are in `leads.csv`.

Table 2. Leads on the nominal cores at 4 m at every level, over CHM-VWF and
over CHM-VWF without its smoothing, five sites:

| Level, pulses/m² | Detector | Excess, smoothed | Corrected, smoothed | Excess, unsmoothed | Corrected, unsmoothed |
| --- | --- | --- | --- | --- | --- |
| 9.8 (native) | SegmentAnyTree | +0.017 [−0.000, +0.031] | +0.034 [+0.008, +0.057] | +0.017 [−0.000, +0.033] | +0.034 [+0.005, +0.059] |
| 9.8 (native) | ForestFormer3D | +0.005 [−0.011, +0.018] | +0.020 [−0.002, +0.041] | +0.005 [−0.010, +0.018] | +0.020 [−0.003, +0.040] |
| 4.4 | SegmentAnyTree | +0.023 [+0.005, +0.041] | +0.053 [+0.026, +0.080] | +0.007 [−0.006, +0.020] | +0.015 [−0.005, +0.037] |
| 4.4 | ForestFormer3D | +0.014 [−0.004, +0.032] | +0.041 [+0.014, +0.069] | −0.003 [−0.017, +0.011] | +0.004 [−0.017, +0.026] |
| 2.2 | SegmentAnyTree | +0.012 [−0.007, +0.029] | +0.033 [+0.005, +0.060] | +0.002 [−0.012, +0.016] | +0.007 [−0.014, +0.028] |
| 2.2 | ForestFormer3D | −0.004 [−0.022, +0.013] | +0.011 [−0.014, +0.037] | −0.013 [−0.027, +0.002] | −0.014 [−0.035, +0.008] |
| 1.8 (QL2) | SegmentAnyTree | +0.002 [−0.015, +0.019] | +0.017 [−0.008, +0.041] | −0.005 [−0.021, +0.011] | −0.006 [−0.029, +0.018] |
| 1.8 (QL2) | ForestFormer3D | −0.001 [−0.018, +0.016] | +0.014 [−0.012, +0.040] | −0.008 [−0.022, +0.005] | −0.009 [−0.030, +0.011] |
| 1.1 | SegmentAnyTree | −0.008 [−0.029, +0.013] | −0.011 [−0.039, +0.018] | −0.023 [−0.040, −0.006] | −0.045 [−0.069, −0.021] |
| 1.1 | ForestFormer3D | +0.002 [−0.015, +0.019] | +0.016 [−0.010, +0.041] | −0.013 [−0.029, +0.001] | −0.018 [−0.042, +0.002] |
| 0.6 | SegmentAnyTree | −0.080 [−0.098, −0.064] | −0.117 [−0.139, −0.097] | −0.085 [−0.106, −0.066] | −0.137 [−0.163, −0.111] |
| 0.6 | ForestFormer3D | −0.009 [−0.026, +0.007] | +0.000 [−0.024, +0.022] | −0.014 [−0.030, +0.001] | −0.020 [−0.043, +0.003] |

Over the smoothed baseline SegmentAnyTree's corrected lead excludes zero at
4.4 and 2.2 pulses/m², its excess lead at 4.4 only. Over CHM-VWF without its
smoothing no lead of either segmenter excludes zero from 4.4 to
1.8 pulses/m², in either form.

## Nominal cores to censused subplots

Table 3. Leads over CHM-VWF at each reference step and their paired changes,
57 plots, native density, 4 m, five sites:

| Detector | Step | Observed | Excess | Corrected | Shared headroom |
| --- | --- | --- | --- | --- | --- |
| SegmentAnyTree | S0 lead | +0.041 [+0.018, +0.066] | +0.012 [−0.006, +0.030] | +0.029 [+0.000, +0.059] | +0.018 [−0.009, +0.047] |
| SegmentAnyTree | S1 lead | +0.069 [+0.039, +0.100] | +0.018 [−0.006, +0.040] | +0.065 [+0.020, +0.109] | +0.031 [−0.012, +0.070] |
| SegmentAnyTree | S2 lead | +0.068 [+0.036, +0.100] | +0.017 [−0.008, +0.039] | +0.063 [+0.016, +0.108] | +0.030 [−0.013, +0.069] |
| SegmentAnyTree | S1 − S0 (geometry) | +0.028 [+0.008, +0.047] | +0.006 [−0.012, +0.021] | +0.036 [+0.002, +0.065] | +0.013 [−0.018, +0.039] |
| SegmentAnyTree | S2 − S1 (reference) | −0.001 [−0.008, +0.005] | −0.001 [−0.007, +0.004] | −0.002 [−0.013, +0.009] | −0.002 [−0.012, +0.007] |
| SegmentAnyTree | S2 − S0 (both) | +0.027 [+0.004, +0.048] | +0.005 [−0.013, +0.022] | +0.034 [−0.002, +0.064] | +0.011 [−0.021, +0.040] |
| ForestFormer3D | S0 lead | +0.026 [−0.000, +0.053] | −0.007 [−0.027, +0.012] | +0.000 [−0.030, +0.030] | −0.010 [−0.040, +0.018] |
| ForestFormer3D | S1 lead | +0.062 [+0.024, +0.099] | −0.000 [−0.023, +0.020] | +0.037 [−0.011, +0.081] | −0.001 [−0.039, +0.037] |
| ForestFormer3D | S2 lead | +0.059 [+0.020, +0.099] | −0.004 [−0.025, +0.017] | +0.030 [−0.016, +0.074] | −0.008 [−0.045, +0.029] |
| ForestFormer3D | S1 − S0 (geometry) | +0.036 [+0.013, +0.061] | +0.006 [−0.009, +0.023] | +0.036 [+0.001, +0.073] | +0.009 [−0.018, +0.038] |
| ForestFormer3D | S2 − S1 (reference) | −0.003 [−0.010, +0.005] | −0.004 [−0.011, +0.005] | −0.007 [−0.020, +0.008] | −0.007 [−0.020, +0.009] |
| ForestFormer3D | S2 − S0 (both) | +0.033 [+0.007, +0.062] | +0.002 [−0.015, +0.022] | +0.030 [−0.009, +0.068] | +0.003 [−0.028, +0.034] |

The interiors hold 1,194 nominal stems and 1,190 census references. 26
nominal stems are not references (24 have no record in the census event);
22 references are not among those stems (20 have a nominal position outside
the core, 2 are not in the plot's nominal reference; `membership.csv`).
The observed and corrected leads grow at the geometry step, the corrected
ones narrowly, and not at the reference step. The excess and
shared-headroom leads are level at both steps.

## One scored area

Table 4. Scores by scored area, native density, 4 m, five sites. Each cell
gives F1 / null F1 / corrected F1, then the rank by F1 and by corrected F1
among the eleven detectors (nominal) or nine (censused):

| Reference | Scored area | SegmentAnyTree | ForestFormer3D | Li 2012 | CHM-VWF |
| --- | --- | --- | --- | --- | --- |
| Nominal, 106 | published | 0.495 / 0.345 / 0.229 (2, 1) | 0.498 / 0.361 / 0.215 (1, 2) | 0.456 / 0.325 / 0.195 (3, 3) | 0.450 / 0.318 / 0.195 (6, 4) |
| Nominal, 106 | inside | 0.483 / 0.333 / 0.225 (1, 1) | 0.483 / 0.346 / 0.210 (2, 2) | 0.449 / 0.315 / 0.195 (3, 3) | 0.436 / 0.302 / 0.192 (6, 4) |
| Nominal, 106 | margin | 0.509 / 0.362 / 0.230 (2, 1) | 0.514 / 0.381 / 0.216 (1, 2) | 0.467 / 0.341 / 0.192 (5, 4) | 0.461 / 0.332 / 0.193 (6, 3) |
| Censused, 57 | published | 0.677 / 0.490 / 0.366 (1, 1) | 0.668 / 0.502 / 0.333 (2, 2) | 0.638 / 0.462 / 0.328 (3, 3) | 0.608 / 0.438 / 0.303 (5, 5) |
| Censused, 57 | inside | 0.624 / 0.448 / 0.318 (1, 1) | 0.615 / 0.454 / 0.295 (2, 3) | 0.602 / 0.429 / 0.302 (3, 2) | 0.559 / 0.390 / 0.277 (5, 4) |
| Censused, 57 | margin | 0.693 / 0.514 / 0.369 (1, 1) | 0.687 / 0.530 / 0.333 (2, 2) | 0.652 / 0.483 / 0.326 (3, 3) | 0.617 / 0.455 / 0.297 (5, 5) |

Table 5. Leads over CHM-VWF by scored area, native density, 4 m:

| Reference | Scope | Scored area | Detector | Observed | Excess | Corrected | Shared headroom |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Nominal | five sites | published | SegmentAnyTree | +0.044 [+0.021, +0.067] | +0.017 [−0.000, +0.031] | +0.034 [+0.008, +0.057] | +0.025 [−0.000, +0.046] |
| Nominal | five sites | inside | SegmentAnyTree | +0.047 [+0.024, +0.068] | +0.016 [−0.001, +0.030] | +0.033 [+0.007, +0.056] | +0.023 [−0.002, +0.044] |
| Nominal | five sites | margin | SegmentAnyTree | +0.048 [+0.025, +0.071] | +0.018 [+0.000, +0.032] | +0.037 [+0.010, +0.060] | +0.026 [+0.001, +0.047] |
| Nominal | five sites | published | ForestFormer3D | +0.048 [+0.028, +0.069] | +0.005 [−0.011, +0.018] | +0.020 [−0.002, +0.041] | +0.007 [−0.015, +0.027] |
| Nominal | five sites | inside | ForestFormer3D | +0.047 [+0.026, +0.067] | +0.003 [−0.011, +0.017] | +0.018 [−0.002, +0.037] | +0.005 [−0.016, +0.024] |
| Nominal | five sites | margin | ForestFormer3D | +0.053 [+0.031, +0.076] | +0.005 [−0.011, +0.019] | +0.023 [+0.000, +0.045] | +0.007 [−0.016, +0.028] |
| Nominal | five sites | published | Li 2012 | +0.006 [−0.009, +0.019] | −0.001 [−0.012, +0.008] | +0.000 [−0.015, +0.014] | −0.002 [−0.017, +0.012] |
| Nominal | five sites | inside | Li 2012 | +0.013 [−0.000, +0.026] | −0.000 [−0.010, +0.009] | +0.003 [−0.011, +0.017] | −0.000 [−0.014, +0.013] |
| Nominal | five sites | margin | Li 2012 | +0.006 [−0.008, +0.020] | −0.002 [−0.014, +0.007] | −0.001 [−0.018, +0.013] | −0.004 [−0.020, +0.010] |
| Nominal | Washington | published | SegmentAnyTree | +0.030 [+0.006, +0.050] | +0.006 [−0.014, +0.022] | +0.017 [−0.014, +0.042] | +0.010 [−0.021, +0.034] |
| Nominal | Washington | inside | SegmentAnyTree | +0.033 [+0.009, +0.054] | +0.006 [−0.014, +0.022] | +0.017 [−0.014, +0.043] | +0.009 [−0.021, +0.034] |
| Nominal | Washington | margin | SegmentAnyTree | +0.031 [+0.007, +0.053] | +0.006 [−0.013, +0.022] | +0.018 [−0.014, +0.044] | +0.010 [−0.021, +0.034] |
| Censused | five sites | published | SegmentAnyTree | +0.068 [+0.036, +0.100] | +0.017 [−0.008, +0.039] | +0.063 [+0.016, +0.108] | +0.030 [−0.013, +0.069] |
| Censused | five sites | inside | SegmentAnyTree | +0.065 [+0.034, +0.095] | +0.007 [−0.015, +0.030] | +0.042 [+0.003, +0.080] | +0.012 [−0.026, +0.048] |
| Censused | five sites | margin | SegmentAnyTree | +0.077 [+0.044, +0.107] | +0.018 [−0.005, +0.039] | +0.073 [+0.028, +0.115] | +0.033 [−0.008, +0.072] |
| Censused | five sites | published | ForestFormer3D | +0.059 [+0.020, +0.099] | −0.004 [−0.025, +0.017] | +0.030 [−0.016, +0.074] | −0.008 [−0.045, +0.029] |
| Censused | five sites | inside | ForestFormer3D | +0.056 [+0.015, +0.095] | −0.008 [−0.029, +0.014] | +0.018 [−0.026, +0.060] | −0.012 [−0.048, +0.022] |
| Censused | five sites | margin | ForestFormer3D | +0.070 [+0.032, +0.109] | −0.005 [−0.025, +0.014] | +0.037 [−0.010, +0.079] | −0.009 [−0.047, +0.026] |
| Censused | five sites | published | Li 2012 | +0.030 [+0.011, +0.049] | +0.006 [−0.010, +0.024] | +0.025 [−0.004, +0.057] | +0.011 [−0.018, +0.042] |
| Censused | five sites | inside | Li 2012 | +0.043 [+0.021, +0.063] | +0.004 [−0.012, +0.019] | +0.026 [−0.002, +0.051] | +0.006 [−0.019, +0.031] |
| Censused | five sites | margin | Li 2012 | +0.035 [+0.015, +0.053] | +0.007 [−0.010, +0.024] | +0.029 [−0.002, +0.061] | +0.012 [−0.018, +0.045] |
| Censused | Washington | published | SegmentAnyTree | +0.066 [+0.030, +0.099] | +0.013 [−0.011, +0.035] | +0.058 [+0.005, +0.105] | +0.025 [−0.020, +0.065] |
| Censused | Washington | inside | SegmentAnyTree | +0.058 [+0.023, +0.091] | −0.000 [−0.024, +0.022] | +0.029 [−0.017, +0.068] | −0.000 [−0.041, +0.037] |
| Censused | Washington | margin | SegmentAnyTree | +0.073 [+0.037, +0.105] | +0.015 [−0.009, +0.036] | +0.066 [+0.015, +0.113] | +0.028 [−0.016, +0.069] |

On the nominal cores no corrected lead of a segmenter moves by more than
0.003 between scored areas, and SegmentAnyTree and ForestFormer3D stay first
and second in corrected F1. Inside censused subplots, matching inside only
changes SegmentAnyTree's corrected lead by −0.021 [−0.042, −0.001], narrow,
and puts Li 2012 second in corrected F1 (`changes.csv`, `scores.csv`).

## Recall from matches outside the scored area

Table 6. Points of recall from stems matched to a detection outside the
scored area, native density, 4 m, five sites (`margin_recall.csv`):

| Detector | Nominal, points | Share of recall | Censused, points | Share of recall |
| --- | ---: | ---: | ---: | ---: |
| SegmentAnyTree | 4.83 | 8.0% | 11.51 | 18.0% |
| ForestFormer3D | 5.47 | 8.8% | 11.43 | 17.3% |
| Li 2012 | 3.49 | 6.2% | 8.40 | 14.2% |
| CHM-VWF | 3.52 | 7.6% | 7.90 | 15.8% |
| `multichm` | 4.83 | 8.9% | 10.00 | 17.8% |
| `lmfauto` | 3.37 | 6.1% | 7.65 | 12.8% |
| `ptrees` | 4.20 | 5.9% | 8.82 | 11.9% |
| AMS3D | 3.88 | 5.4% | 8.32 | 11.6% |
| TreeisoNet | 4.08 | 7.9% | 8.66 | 15.8% |
| DeepForest | 4.48 | 8.2% | — | — |
| Detectree2 | 3.72 | 12.0% | — | — |

The segmenters gain more recall from the margin than CHM-VWF, by 1.3 to 2.0
points on the nominal cores and by 3.5 to 3.6 inside censused subplots.

## Choosing a form

Table 7. Mean absolute difference of each form of the lead from the oracle
F1 lead over the 60 settings of the
[chance simulation](chance-correction-simulation-results.md), with the mean
difference of the two detectors' null F1 (`simulation.csv`):

| Comparison | Null difference | Observed | Excess | Corrected | Shared headroom |
| --- | ---: | ---: | ---: | ---: | ---: |
| (a) more skill, more commission | 0.0071 | 0.0206 | 0.0276 | 0.0288 | 0.0322 |
| (b) more skill, equal commission | 0.0019 | 0.0170 | 0.0189 | 0.0115 | 0.0125 |
| (c) more commission, equal skill | 0.0101 | 0.0166 | 0.0129 | 0.0169 | 0.0203 |
| (d) split crowns at 0.5 | −0.0041 | 0.0219 | 0.0260 | 0.0218 | 0.0228 |
| (d) split crowns at 0.8 | −0.0072 | 0.0297 | 0.0367 | 0.0294 | 0.0311 |

The corrected form is closest to the oracle in (b), where the nulls differ by
0.002, and about equal to the observed form for split crowns. In (c), where
they differ most, F1 above the null is closest. The simulated nulls differ on
average by 0.010 at most. SegmentAnyTree's and ForestFormer3D's nulls exceed
CHM-VWF's by 0.027 and 0.043 on the nominal cores and by 0.052 and 0.063
inside censused subplots (Table 4).

Table 8. A detector of fixed skill, with recall s + (1 − s) × null and
precision q + (1 − q) × null at equal null recall and precision
(`fixed_skill.csv`):

| s | q | Null F1 | F1 | Excess F1 | Corrected F1 |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0.30 | 0.60 | 0.3 | 0.597 | 0.297 | 0.424 |
| 0.30 | 0.60 | 0.4 | 0.658 | 0.258 | 0.430 |
| 0.30 | 0.60 | 0.5 | 0.717 | 0.217 | 0.434 |
| 0.45 | 0.45 | 0.3 | 0.615 | 0.315 | 0.450 |
| 0.45 | 0.45 | 0.4 | 0.670 | 0.270 | 0.450 |
| 0.45 | 0.45 | 0.5 | 0.725 | 0.225 | 0.450 |

At equal skill a higher null lowers F1 above the null. Corrected F1 is
constant when s equals q and rises, by 0.010 here, when they differ.

## Tied field records

The reference keeps, for each stem, the first of its records nearest 2021.
For 108 of the 2,525 adopted stems several records are equally near
(SJER 33, SOAP 8, WREF 65, ABBY 2; `tied_stems.csv`). 100 of them span census
events, 84 differ in height and 98 in stem diameter, and for 7 another record
would fail the reference's gate. Table 9 gives the observed leads with those
stems left out and the detections matched to them ignored (106 plots, native
density, 4 m, 2,417 stems):

| Detector | All stems | Tied stems left out | Change |
| --- | --- | --- | --- |
| SegmentAnyTree | +0.044 [+0.021, +0.067] | +0.044 [+0.021, +0.066] | −0.000 [−0.003, +0.003] |
| ForestFormer3D | +0.048 [+0.028, +0.069] | +0.049 [+0.029, +0.070] | +0.002 [−0.001, +0.005] |

## Limits

- Post hoc and unplanned: the scored areas, the shared headroom and the
  reference steps were chosen after the review; none is the paper's declared
  measure, and the intervals are not adjusted for the many contrasts.
- No detector was re-run. The re-scoring uses the stored native detections,
  the paper's shifts and its greedy 4 m matcher with the height gate.
- The fixed-skill rows assume equal null recall and precision and fixed
  skill shares; they show the direction of each form, not its size in the
  benchmark.
- The tie audit compares measurement years only. Leaving tied stems out is a
  sensitivity, not a corrected reference.
- The outputs are not in the reproduction archive.

## Reproduce

`W` is the work directory that holds the paper's job directory `paper_runs`
and its siblings `paper_runs_ql2`, `paper_runs_nosmooth` and
`paper_runs_nosmooth_ql2`, all read only:

```sh
CLAUDE_JOB_DIR=$W/paper_runs Rscript scripts/lead_sensitivity.R CORES=5
Rscript -e 'testthat::test_file("tests/testthat/test-lead-sensitivity.R")'
```

The script writes `checks.txt`, `scores.csv`, `leads.csv`, `changes.csv`,
`margin_recall.csv`, `membership.csv`, `cells.csv`, `tied_stems.csv`,
`simulation.csv`, `simulation_leads.csv` and `fixed_skill.csv` under
`$W/paper_runs_checks/lead_sensitivity`. It took about two and a half
minutes on five cores.
