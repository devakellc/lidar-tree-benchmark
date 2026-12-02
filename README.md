# LiDAR Tree Benchmarks

<!-- HTML preserves the centered header and explicit image width. -->
<!-- rumdl-disable MD033 -->

<p align="center">
  <img src="assets/intelifore-promo-lidar.gif"
       alt="Animated LiDAR point-cloud forest scene"
       width="720">
</p>

<p align="center">
  <strong>Individual-tree detection and crown delineation from airborne
  LiDAR.</strong><br>
  Classical CHM methods · Point-cloud segmentation · Deep models · RGB fusion
</p>

<p align="center">
  <a href="#results-at-a-glance">At a glance</a> ·
  <a href="#methods-and-results">Results</a> ·
  <a href="#start-here">Quick start</a> ·
  <a href="#reproduce-a-workflow">Workflows</a> ·
  <a href="#script-reference">Scripts</a>
</p>

<!-- rumdl-enable MD033 -->

This research repository compares tree detectors and crown segmenters across
point densities, forest types, and reference annotations. It contains
standalone R scripts, Python/GPU model adapters, evaluation tools, and reports.
Outputs include treetop coordinates, crown polygons, labelled point clouds,
and detection and delineation metrics.

The main questions are practical: how much does sparse LiDAR change detection,
which methods recover understory trees, and when does combining detectors help?
Start with the results below, or run the bundled tile to explore the methods
without downloading a benchmark dataset.

## Results at a glance

![F1, recall, precision and chance-corrected F1 against pulse density](paper/figures/figure_3.png)

*Figure 3 of the [draft paper](paper/manuscript.md). (a) F1, (b) recall, (c)
precision and (d) F1 corrected for chance agreement at the 4 m radius (Section
4.2) against the median first-return pulse density of the plot cores, five
sites, nominal plot core, with 95% plot-bootstrap intervals; the QL2 level is
included. Dotted lines mark the QL1 (8 pulses/m²) and QL2 (2 pulses/m²) floors.
The dashed line with open circles is CHM-VWF run without its smoothing below 8
pulses/m² (Section 5.2, Table S16), with its interval in (d).*

### Accuracy by detector

Eleven detectors scored against 2,525 field-mapped stems in 106 plots
(nominal plot core, greedy 4 m matching with a height gate). The three learned
point detectors run zero-shot with their published checkpoints; DeepForest's
training annotations include SJER and TEAK, so it is not zero-shot at those
two sites. Li 2012 and the two RGB detectors have no density ladder, and the
RGB detectors are not in the censused scorer. Corrected F1 removes the score
that randomly shifted copies of the same detections earn,
(F1 − null) / (1 − null); the corrected lead is on the nominal plot core
unless the column says censused. Censused F1 and its corrected lead are scored
inside the censused subplots of 57 plots (1,190 references). Densities are
median first-return pulses/m² inside the scored plot cores; the QL2 level is
the thinned level declared at the QL2 floor of 2 pulses/m² (see
[Detection across point densities](#detection-across-point-densities)). Values
are from Tables 3, 4 and 5 of the draft paper.

| Detector | Type | F1, native (9.8 pulses/m²) | F1, QL2 level (1.8) | F1, 0.6 pulses/m² | Lead over CHM-VWF, native | Corrected lead, native | Censused F1, native | Censused corrected lead, native |
| --- | --- | --- | ---: | ---: | --- | --- | ---: | --- |
| ForestFormer3D | Learned, transformer instance segmentation | 0.498 [0.478, 0.520] | 0.452 | 0.421 | +0.048 [+0.028, +0.069] | +0.020 [−0.002, +0.041] | 0.668 | +0.030 [−0.016, +0.074] |
| SegmentAnyTree | Learned, sparse-convolutional instance segmentation | 0.495 [0.466, 0.522] | 0.449 | 0.128 | +0.044 [+0.021, +0.067] | +0.034 [+0.008, +0.057] | 0.677 | +0.063 [+0.016, +0.108] |
| `multichm` | Classical, local maxima over height-sliced CHMs | 0.456 [0.435, 0.477] | 0.449 | 0.434 | +0.005 [−0.018, +0.028] | −0.017 [−0.039, +0.005] | 0.597 | −0.043 [−0.082, −0.008] |
| Li 2012 | Classical, point-cloud region growing | 0.456 [0.426, 0.483] | — | — | +0.006 [−0.009, +0.019] | +0.000 [−0.015, +0.014] | 0.638 | +0.025 [−0.004, +0.057] |
| DeepForest | RGB crown boxes | 0.454 [0.428, 0.478] | — | — | +0.004 [−0.014, +0.022] | −0.007 [−0.028, +0.012] | — | — |
| CHM-VWF | Classical, CHM local maxima with a height-dependent window | 0.450 [0.423, 0.478] | 0.392 | 0.374 | — | — | 0.608 | — |
| TreeisoNet | Learned, tree localisation and offset networks | 0.446 [0.420, 0.470] | 0.449 | 0.440 | −0.004 [−0.018, +0.009] | −0.011 [−0.029, +0.005] | 0.622 | +0.000 [−0.033, +0.030] |
| `lmfauto` | Classical, point local maxima with an automatic window | 0.386 [0.352, 0.421] | 0.273 | 0.269 | −0.064 [−0.095, −0.030] | −0.056 [−0.079, −0.034] | 0.539 | −0.073 [−0.127, −0.012] |
| Detectree2 | RGB crown polygons | 0.362 [0.334, 0.390] | — | — | −0.089 [−0.120, −0.060] | −0.054 [−0.088, −0.021] | — | — |
| `ptrees` | Classical, multi-scale point segmentation | 0.331 [0.296, 0.369] | 0.405 | 0.271 | −0.120 [−0.154, −0.085] | −0.095 [−0.123, −0.067] | 0.496 | −0.128 [−0.201, −0.058] |
| AMS3D | Classical, adaptive mean shift in 3D | 0.240 [0.214, 0.267] | 0.412 | 0.437 | −0.210 [−0.240, −0.180] | −0.132 [−0.159, −0.107] | 0.364 | −0.212 [−0.257, −0.166] |

At the QL2 level ForestFormer3D, SegmentAnyTree, TreeisoNet and `multichm` lead
CHM-VWF by 0.057 to 0.060 F1, and at 0.6 pulses/m² ForestFormer3D, TreeisoNet,
`multichm` and AMS3D lead it by 0.05 to 0.07. Corrected for chance at 4 m on the
nominal plot cores, the QL2-level leads are +0.001 to +0.017 and the 0.6
pulses/m² leads −0.008 to +0.021, and none excludes zero. The baseline's sub-8
pulses/m² smoothing rule costs it 0.06 to 0.07 F1 and 0.02 to 0.04 corrected F1
on each thinned level. Against CHM-VWF re-run without the rule, the four
detectors' leads at the QL2 level are +0.001 to +0.004, and corrected for chance
at 4 m no detector leads it on any thinned level, on the nominal cores or inside
censused subplots ([baseline smoothing
sensitivity](results/baseline-smoothing-sensitivity-results.md), [censused
chance
agreement](results/censused-chance-agreement-results.md#leads-over-the-unsmoothed-baseline)).

SAM2Point, prompted with up to 40 CHM-VWF tops per plot, scores F1 0.132 at
native density against 0.405 for its own seeds. It appears in the
[master tables](results/master-tables-results.md) and the sensitivity studies
but is not analysed further; the
[SAM2Point study](results/sam2point-promptable-refine-results.md) describes the
method and a two-plot pilot. The [detector table](results/detector-table.md)
gives each detector's type, input, training data, hashes and licence.

### Experiments in the paper

One row per study of the [draft paper](paper/manuscript.md). Earlier studies
on the three-site population are described under
[Methods and results](#methods-and-results).

| Experiment | Question | Data | Main result | Report |
| --- | --- | --- | --- | --- |
| Density ladder | How does accuracy change from native density to 0.6 pulses/m²? | 5 NEON sites, 106 plots, 2,525 stems; 8 detectors at 6 densities | ForestFormer3D loses 0.08 F1 over the ladder and TreeisoNet stays flat; SegmentAnyTree falls from 0.495 to 0.128; below native density the leads over CHM-VWF rest on its smoothing rule (next row) | [master tables](results/master-tables-results.md#headline-tables), [model comparison](results/model-benchmark-results.md#five-sites-every-arm-paper-numbers) |
| Baseline smoothing | Does CHM-VWF's sub-8 pulses/m² smoothing rule drive the sparse-density leads? | CHM-VWF re-run without the rule on every thinned level, the QL2 level included, with the chance null at 4 m and 2 m; post hoc | Without the rule CHM-VWF scores F1 0.431–0.463 across the six levels (0.448 at the QL2 level); the rule costs it 0.06–0.07 F1 and 0.02–0.04 corrected F1 on each thinned level, a Washington effect; against the unsmoothed baseline the observed leads of ForestFormer3D, TreeisoNet and `multichm` below native density, and SegmentAnyTree's down to the QL2 level, are −0.013 to +0.024 (only the two segmenters' at 4.4 pulses/m² exclude zero, both weakly); corrected for chance at 4 m on the nominal cores no detector leads it on any thinned level, and `multichm` trails it on four of the five; inside censused subplots no positive corrected lead over it excludes zero on a thinned level either; the headline keeps the declared rule | [baseline smoothing](results/baseline-smoothing-sensitivity-results.md), [censused chance agreement](results/censused-chance-agreement-results.md#leads-over-the-unsmoothed-baseline) |
| Core density | How dense are the scored plot cores? | First and all returns counted in the nominal core, the outer 5 m ring and the whole clip of all 636 frozen cells and the 156 clips of the sparse-flight comparison, checked against the clip manifests; post hoc | Cores are about 10% sparser than the whole-clip labels on the thinned levels (4.4, 2.2, 1.8, 1.1 and 0.6 against 4.7, 2.5, 2.0, 1.3 and 0.6 pulses/m²; 9.8 at native density either way); the QL2 level holds 1.77 in the cores, 79 of its 106 cores below 2; the all-return targets are met in the cores and the excess sits at the clip edge; no score changes | [core density](results/core-density-results.md) |
| QL2 floor | On which side of 2 pulses/m² does each detector change? | A sixth density level declared at the QL2 floor (2.0 pulses/m² over whole clips, 1.8 in the plot cores) and frozen in its own root | SegmentAnyTree is level with the leaders at the QL2 level, having lost almost a quarter of its recall, and collapses below it; native rank predicts rank down to the QL2 level (Spearman 0.71) and not below (−0.05), and the break survives the chance correction | [QL2 rung](results/master-tables-results.md#the-ql2-rung), [rank stability](results/master-tables-results.md#rank-stability-across-density), [chance agreement](results/matcher-robustness-results.md#chance-agreement) |
| Collapse mechanism | Why does SegmentAnyTree collapse below the QL2 floor? | Persisted instance clouds of the two segmenters at native density and the four decimated rungs other than the QL2 rung | Its semantic head still labels 70–89% of core points as tree, but the share of them grouped into instances falls from 0.86 to 0.05; its fixed 0.3 m grouping radius does not explain the collapse alone (next row) | [instance audit](results/instance-audit-results.md) |
| Grouping radius check | Does widening SegmentAnyTree's grouping radius with the point spacing restore it on sparse clouds? | 10 California plots at 1.1 and 0.6 pulses/m² (the 2 and 1 points/m² rungs); radius 1.5 and 3 times the mean point spacing (1.0–2.9 m) against the upstream 0.3 m; post hoc, outside the tables (Section S18 of the supplement) | No: F1 changes by −0.019 to +0.027, every interval including zero; the 1.5× radius changes little, and the 3× radius groups more tree points but merges trees, about half of its grouped points lying in instances that hold two or more mapped stems (0.14 for the upstream radius at native density) | [radius check](results/segmentanytree-radius-results.md) |
| Chance agreement | How much F1 do randomly shifted detections earn? | 200 shared random shifts per plot on every density level, scored on the nominal plot cores, 4 m and 2 m radius | At native density the null reaches 70–79% of every detector's F1 at 4 m (67–79% below native density), and on the nominal cores the two segmenters' corrected leads at 4 or 2 m are 0.00–0.03 (larger inside censused subplots, next row); below native density, positive corrected leads that exclude zero at 4 m appear only for SegmentAnyTree at 4.4 and 2.2 pulses/m² (+0.053, and +0.033 weakly) and ForestFormer3D at 4.4 pulses/m² (+0.041) | [matcher robustness](results/matcher-robustness-results.md#chance-agreement) |
| Chance agreement inside censused subplots | Do the corrected leads hold where the reference is censused? | The same shifts scored by the censused scorer on 57 plots (1,190 references), 4 m and 2 m, on every density level, with the unsmoothed baseline as a second comparator; the nominal null also by plot type and without the three SOAP plots inside CAL FIRE's perimeter of the 2020 Creek Fire that were measured only before it; post hoc | The null reaches 72–83% of censused F1; at native density and 4 m SegmentAnyTree's corrected lead is +0.063 [+0.016, +0.108] (nominal cores, 106 plots: +0.034 [+0.008, +0.057]) and ForestFormer3D's +0.030 [−0.016, +0.074] (+0.020 [−0.002, +0.041]); SegmentAnyTree's is +0.034 [+0.006, +0.063] at 2 m and +0.052 [−0.002, +0.100] under the stricter exclusion rule; in Washington it is +0.058 [+0.005, +0.105], and its interval includes zero under the stricter rule, without the nine plots that hold a reference outside the nominal core, and at 2 m; in corrected recall both segmenters lead by about 0.10–0.11; below native density 15 positive censused corrected leads over the declared baseline exclude zero (up to +0.12) and no positive lead over the unsmoothed baseline does, so they reflect the smoothing rule; on the nominal cores the null's share is only slightly larger on half-mapped tower plots than on distributed plots (by 0.00 to 0.04 for most detectors and 0.07 for CHM-VWF), and leaving out the three fire plots moves no five-site corrected lead at 4 m by more than 0.002 | [censused chance agreement](results/censused-chance-agreement-results.md) |
| Chance-correction simulation | How do the chance-corrected scores behave when the truth is known? | Synthetic tower plots at 60–400 trees/ha in unclustered, loosely clustered and tightly clustered stands with all, 80% or 60% of the trees mapped; detectors of known skill and commission, two without skill on the mapped stems whose detections follow the trees, and split crowns (extra detections beside detected trees, no extra skill); the paper's matcher, shifts and pooling, complete or half-sampled cores; the clustering of the reference stems on the 54 distributed plots, 24 of them with admitted census support; post hoc | Corrected scores measure agreement beyond shifted copies of the same detections and are not bounds on skill: at 4 m corrected recall falls 0.05–0.16 short of the true skilled share in unclustered stands (0.06–0.14 at 240 trees/ha on complete references) and exceeds it by 0.04–0.13 in tight clusters with 60–80% of the trees mapped; in loose clusters, which the stems of all 54 distributed plots match within 4 m (+0.37 [+0.13, +0.63] neighbours beyond random, loose clusters +0.38), it lies from 0.07 below to 0.01 above; the stems of the 24 plots with admitted census support lie between the unclustered stand and the loose clusters (+0.16 [−0.07, +0.38]) and within 2 m (−0.06 [−0.17, +0.06]) cannot be told from the unclustered stand at 240 trees/ha; detections 5–10 m from their trees score corrected recall +0.11 to +0.15 without skill in clustered stands; corrected F1 leads stay below an oracle's when the extra detections are of the leader's own trees or uniform, and exceed it in every setting with split crowns, which turn positive without skill in tight clusters (up to +0.06) but not in loose ones at the segmenters' surplus of detections, where they raise corrected recall by +0.09 to +0.13; a half-sampled core cuts a real F1 lead to at most about three fifths, observed, corrected and in the oracle; the direction of the error in the benchmark is not established | [chance-correction simulation](results/chance-correction-simulation-results.md) |
| Split-crown diagnostic | Do the point-cloud segmenters place second detections on one crown, as the simulated split crowns do, and how often? | Every arm's persisted native-density detections; pairs of detections 1.5–4 m apart with no valley deeper than 1 m in the canopy model between them (two canopy models, six thresholds); unmatched detections beside a matched one counted per detected tree, on all 106 plots and inside the censused subplots of 57, and calibrated on the simulation's plots; post hoc | SegmentAnyTree and ForestFormer3D place 0.08–0.14 more split-crown candidates per detected tree than CHM-VWF (0.05–0.13 inside censused subplots), equal to a simulated split rate of 0.26–0.43 (0.16–0.40), below the simulated 0.5 and 0.8. That explains 0.03–0.07 of their corrected recall leads of about 0.11 and not their corrected F1 leads; TreeisoNet and `multichm` place as many candidates with corrected recall leads of 0.02–0.03 | [split-crown diagnostic](results/split-crown-diagnostic-results.md) |
| Regions | Do the California findings replicate in Washington? | 43 California plots (development), 63 Washington plots (replication) | At native density the two segmenters lead CHM-VWF by about 0.09 in California and 0.03 in Washington (weak contrasts), and on the nominal cores above chance only in California; inside censused subplots SegmentAnyTree's corrected lead is about the same in both regions (+0.067 [−0.042, +0.167] on 12 California plots, +0.058 [+0.005, +0.105], weakly, on 45 Washington plots), and at 2 m both segmenters lead in California and neither in Washington (the regional difference was not tested); `multichm` and DeepForest lead only in California; at 4.4 pulses/m² the two segmenters' corrected leads do not separate the regions | [regions](results/master-tables-results.md#development-and-replication-regions), [chance agreement](results/matcher-robustness-results.md#chance-agreement), [censused chance agreement](results/censused-chance-agreement-results.md#regions) |
| Population rule | Do the leads depend on the DBH floor or the six-tree plot rule? | Populations without the 10 cm DBH floor (116 plots, 2,854 stems) and without the six-tree rule (149 plots, 2,628 stems) | At native density ForestFormer3D's lead holds in both (+0.038, and +0.033 weakly) and SegmentAnyTree's without the DBH floor (+0.035, weakly); SegmentAnyTree's inference fails on one clip of the other population | [sensitivity populations](results/master-tables-results.md#sensitivity-populations) |
| Reference audit | What is a reference record, and did fires touch the plots between census and flight? | 106 plots, 2,525 records; NIFC and CAL FIRE perimeters, 2015–2025; post hoc | A record is a bole (37 additional boles of 20 trees, 27 at SJER); 61 records unclassed, 62 without height; CAL FIRE places 6 SOAP plots inside the 2020 Creek Fire (3 measured only in 2019), NIFC's copy, about 0.9 km away, none; 6 TEAK plots lie inside the 2025 Garnet Fire, after the flight; no reference, rule or score changes | [reference audit](results/reference-population-audit-results.md) |
| Understory | Which detectors find intermediate and suppressed stems? | 592 understory and 1,872 overstory stems | At native density AMS3D recalls 0.63, `ptrees` 0.46, ForestFormer3D 0.45, CHM-VWF 0.17; above the null, AMS3D and ForestFormer3D add 0.09 at 4 m | [crown classes](results/master-tables-results.md#recall-by-crown-class), [chance agreement](results/matcher-robustness-results.md#chance-agreement) |
| Reference completeness | How much do unmapped trees understate precision? | Censused subplots of 57 plots; co-detection credit on 106 plots (104 for CHM-VWF) | Censused precision is 0.08–0.34 higher; censused F1 0.68 (SegmentAnyTree), 0.67 (ForestFormer3D), 0.61 (CHM-VWF); co-detection credit, taken at each detector's best density per site and so in sample, adds 0.07–0.14 F1 | [censused subplots](results/census-support-results.md), [coverage gap](results/coverage-gap-results.md) |
| Native sparse flights | Does decimation predict a natively sparse acquisition? | SJER 2017, SOAP and TEAK 2018 flights (median 4.6 pulses/m² in the plot cores); 586 stems on 39 plots | Native flights give lower recall than both thinned 2021 levels, one close to them in density (4.9 pulses/m² in these cores) and one about half as dense (2.5): 0.03–0.05 for CHM-VWF, `multichm`, ForestFormer3D and TreeisoNet, 0.06–0.19 for SegmentAnyTree | [native sparse epochs](results/native-sparse-epoch-results.md) |
| Cross-sensor check | Does another sensor, decimated alike, give the same scores? | USGS 3DEP clouds, without their noise-class and withheld points, and NEON clouds over the 43 California plots, both decimated to 2 points/m² (about 1.2 pulses/m² in the plot cores) | 3DEP minus NEON F1: CHM-VWF −0.026 [−0.057, +0.006]; `multichm` −0.015 [−0.037, +0.009]; neither excludes zero | [native 3DEP cross-check](results/native-ql2-crosscheck-results.md) |
| Matcher and stem position | Do the leads depend on the matcher or on stem-position error? | Hungarian assignment, a crown-scaled tolerance, both together and a soft 3-D cost; 2–5 m radii; 200 jitter draws | The two segmenters' leads hold under every matcher and at 3–5 m radii, where the ranking keeps Kendall τ ≥ 0.85; at 2 m ForestFormer3D's falls to +0.012 [−0.008, +0.031]; jitter bands ≤ 0.008 F1 | [matcher robustness](results/matcher-robustness-results.md), [positional uncertainty](results/positional-uncertainty-results.md) |
| Temporal gap | Do results hold against stems measured in the flight year only? | 44 plots with 2021 measurements | SegmentAnyTree keeps +0.039 [+0.008, +0.069]; ForestFormer3D's lead vanishes (+0.000), and stays at +0.006 [−0.026, +0.037] when the stems measured in other years are ignored instead of removed (post hoc), so the loss is not a penalty for finding them | [temporal sensitivity](results/temporal-sensitivity-results.md) |
| Calibration | Does tuning CHM-VWF help on held-out plots? | Stratified calibration and validation halves, 10 seeds | Held-out F1 within a few hundredths of the fixed setting; the best grid cell gains 0.006–0.016 in sample | [calibration/validation](results/calibration-validation-results.md) |
| Crown diameters | Which segmenters match field crown widths? | 790 stems matched by every segmenter except TreeisoNet | Lowest equivalent-circle RMSE: random walker with per-crown stop 1.71 m, SegmentAnyTree 1.74 m | [crown benchmark](results/crown-segmentation-results.md) |
| Instance masks | How good are point-level masks on NEON? | Stem-based proxy masks; proxy checked on FGI-EMIT's true labels | Mask F1 0.152 (SegmentAnyTree) and 0.135 (ForestFormer3D); the proxy costs a quarter to a third of mask F1, so these scores rank only | [instance IoU](results/instance-iou-pq-results.md), [proxy validation](results/fgiemit-proxy-validation-results.md) |
| Detector fusion | Does combining detectors help? | Union, majority and k-of-n agreement over nine detectors | No fused mode beats the best single detector at native density; 0.01–0.02 F1 at sparser densities, in sample | [fusion](results/detector-fusion-results.md) |
| Dense control | Do the checkpoints work on dense ALS with manual labels? | FGI-EMIT reserve: 3 plots, 257 trees | Apex F1 0.78 (ForestFormer3D), 0.75 (SegmentAnyTree), 0.49 (CHM-VWF) | [FGI-EMIT pipeline](results/final-ensemble-pipeline-results.md) |
| Dense control thinned | Does density explain the FGI-EMIT and NEON contrast? | 10 FGI-EMIT development plots thinned to the NEON densities | At 11 pulses/m² ForestFormer3D's lead (0.08) agrees with NEON's (0.05) within the intervals; from 5 pulses/m² down it stays at 0.17–0.21, so the datasets are a contrast; SegmentAnyTree's collapse replicates | [thinning](results/fgiemit-thinning-results.md) |
| Compute cost | What does each detector cost per plot? | 9 plots on an i9-14900K and an RTX 5090 | Classical detectors take seconds; ForestFormer3D 64–104 s; SegmentAnyTree 251–445 s | [compute cost](results/compute-cost-results.md) |
| Reproduction | Can every table be rebuilt from the archive? | 5.6 GB archive of clips, detections and provenance | One command rebuilds the NEON tables and figures on CPU, in about three hours on 8 cores. The archive staged for deposit on 2 December 2026, with the e-mail addresses of NEON field staff replaced by pseudonyms, was rebuilt in the clean container with no network: of 1,503 files compared, 1,474 were byte-identical, 6 within declared tolerances and 23 intermediate (figure images, the native QL2 cross-check's detection rows, one tree-top cache and the export it feeds), with none differing. Two runs of the baseline without its smoothing are re-scored from archived detections, not re-detected. The rebuild record keeps the earlier stagings: the clean-container rebuilds of 5 and 6 October 2026 (1,221 files, none differing), the test rebuilds of 17 November, the first of which found six differing files that were put right, and the archive staged on 18 November 2026 (1,503 files, none differing) | [archive guide](docs/reproduction-archive.md), [rebuild record](docs/reproduction-rebuilds.md) |
| ForestMamba, added after the tables were fixed | Does a fourth learned detector fit the pattern of the tables? | ForestMamba's released checkpoint, zero-shot on the sealed clips of the five sites at every rung, the QL2 rung included; the native and sparsest rungs run twice; post hoc, outside the tables (Section S23 of the supplement) | F1 0.442 [0.421, 0.464] at native density, 0.056 below ForestFormer3D at 0.78 detections per stem; level with ForestFormer3D on every decimated rung and within 0.03 of CHM-VWF run without its smoothing (compared on the four decimated rungs other than the QL2 rung); loses 0.034 F1 from native density to 0.6 pulses/m² (0.022, level, in the repeat) and does not collapse | [ForestMamba benchmark](results/forestmamba-results.md) |
| Thinning by whole pulses, added after the tables were fixed | Do the sparse-density findings depend on thinning single returns instead of whole pulses? | The three sparsest levels (1.8, 1.1 and 0.6 pulses/m²) thinned again by whole pulses at the same first-return density at SJER, WREF and ABBY (69 plots, 1,920 stems; the 2021 SOAP and TEAK tiles carry GPS times that do not separate pulses), all eight ladder detectors and CHM-VWF without its smoothing on both versions; nominal cores at 4 m; post hoc, outside the tables (Section S29 of the supplement) | The pulse-thinned clouds hold the same first returns and about 0.6 times the lines of sight; seven detectors and the unsmoothed baseline change by −0.015 to +0.025 F1; SegmentAnyTree gains 0.021 (narrow), 0.044 and 0.113 F1, because its grouping stage assigns more points when pulses are whole, and still collapses, from 0.484 at the QL2 level to 0.248 at 0.6 pulses/m² (not at SJER; to 0.156 at WREF) | [pulse-thinning study](results/pulse-thinning-results.md) |
| Repeat runs of the learned detectors, added after the tables were fixed | How much do ForestFormer3D and TreeisoNet vary between two runs on the same clips? | A second run of both at native density and 0.6 pulses/m² on the 106 plots, with the paper's image, checkpoints and settings; post hoc, outside the tables (Section S30 of the supplement) | ForestFormer3D repeats the counts of 15–18% of its cells; its pooled F1 moves by 0.006 and 0.002, a single site's by up to 0.018, and no five-site contrast changes reading; TreeisoNet repeats every cell; the routing's pick at 8 pulses/m² and above stays SegmentAnyTree, its margin over ForestFormer3D 0.009 in the first run and 0.017 in the repeat | [repeat runs](results/learned-repeat-results.md) |
| Density routing (guidance in the paper's discussion) | Which detector should run at each USGS quality level, with or without a GPU? | Every plot and density level routed by the first-return density of its plot core (≥ 8, 2–8 and < 2 pulses/m²); picks chosen on the 43 California plots and checked on the 63 Washington plots; post hoc | GPU route: SegmentAnyTree at 2 pulses/m² or more (QL2 density or denser), `multichm` below QL2; CPU route: `multichm` throughout. Between the QL2 and QL1 floors the GPU pick is a tie that depends on the density definition: SegmentAnyTree by 0.002 F1 over ForestFormer3D (0.433 against 0.431) with core-density bands, ForestFormer3D by 0.001 over `multichm` with whole-clip bands. In Washington every pick but the CPU pick at QL1 density or denser (0.035 F1 behind CHM-VWF, weakly) is level with its band's best in F1; below QL2 the route beats the native-only choice (SegmentAnyTree) by 0.080 [0.058, 0.103] F1 in Washington (corrected F1 +0.012 [−0.006, +0.031]), and ForestFormer3D run at every density is level with the route (+0.003 [−0.006, +0.012] F1, five sites) | [density routing](results/density-routing-results.md) |

## Methods and results

### Detection across point densities

The paper's numbers come from the [master
tables](results/master-tables-results.md): every arm on one declared population
of five NEON sites (SJER, SOAP and TEAK in California; WREF and ABBY in
Washington; 106 plots and 2,525 field stems). The [frozen-clip
study](results/frozen-clips-results.md) fixes hash-verified clips at native
density and at four decimated rungs, plus a rung declared at the USGS QL2 floor
and frozen in its own root, the QL2 level. Inside the scored plot cores their
median first-return densities are 9.8, 4.4, 2.2, 1.1 and 0.6 pulses/m², and 1.8
at the QL2 level, where 79 of the 106 cores lie below 2 pulses/m². The paper
names the density levels by these core medians. The reports name them by rung
and quote medians over the whole evaluation clip (9.8, 4.7, 2.5, 1.3 and 0.6
pulses/m², and 2.0 at the QL2 level), which are about 10% higher on the thinned
levels because thinning leaves the clip's edge denser; the detectors' density
rules read the whole-clip density, as in the runs ([core
density](results/core-density-results.md)). Every pooled number and
arm-versus-arm difference carries a paired plot-bootstrap interval.

![Sites, reference stems, native pulse density and stem heights](paper/figures/figure_1.png)

*Figure 1 of the draft paper. Sites and reference population. (a) The five NEON
sites: SJER, SOAP and TEAK in California, the development region, and WREF and
ABBY in Washington, the replication region; each point is the mean position of
the site's plots. Albers equal-area projection; base map from Natural Earth
(public domain). (b) Classed stems by field crown class at each site; the 61
stems without a crown class, 29 of them at SJER, are not shown. (c)
First-return pulse density inside the plot cores at native density; the dotted
lines mark the QL1 (8 pulses/m²) and QL2 (2 pulses/m²) floors. (d) Field
heights of the reference stems.*

- At native density ForestFormer3D (F1 **0.498**) and SegmentAnyTree (**0.495**)
  lead CHM variable-window filtering (CHM-VWF, **0.450**) by **+0.048 [+0.028,
  +0.069]** and **+0.044 [+0.021, +0.067]**. `multichm`, Li 2012, DeepForest and
  TreeisoNet are indistinguishable from CHM-VWF.
- Randomly shifted copies of each arm's detections reach 70–79% of its native F1
  at the 4 m match radius, a zero-skill score and not an estimate of the chance
  part of a score. Corrected for chance on the nominal plot cores,
  ForestFormer3D's lead is **+0.020 [−0.002, +0.041]** and SegmentAnyTree's
  **+0.034 [+0.008, +0.057]** (+0.003 and +0.017 at 2 m); see the
  [matcher-robustness
  study](results/matcher-robustness-results.md#chance-agreement). Inside
  censused subplots their corrected leads are larger (see below), and in
  corrected recall both lead CHM-VWF by about 0.11 while neither leads it in
  corrected precision. In a
  [simulation](results/chance-correction-simulation-results.md) a corrected
  recall lead also credits more numerous detections, and the corrected scores
  are not bounds on skill.
- SegmentAnyTree stays level with the leading arms at the QL2 level (F1
  **0.449** at 1.8 pulses/m², with almost a quarter of its recall lost) and
  collapses below it (**0.38** at 1.1 and **0.13** at 0.6 pulses/m²).
  TreeisoNet, `multichm` and ForestFormer3D hold and lead CHM-VWF by 0.05–0.07
  at 0.6 pulses/m², but corrected for chance on the nominal cores those leads
  are −0.008 to +0.021. Against CHM-VWF run without its sub-8 pulses/m²
  smoothing (a post hoc sensitivity on every thinned level, the QL2 level
  included) they are within 0.03 of zero, and corrected for chance no detector
  leads it on any thinned level, on the nominal cores or inside censused
  subplots; see the [baseline smoothing
  sensitivity](results/baseline-smoothing-sensitivity-results.md).
  SegmentAnyTree's collapse is a failure of its instance grouping, not of its
  semantic head ([instance audit](results/instance-audit-results.md)), and
  widening its grouping radius with the point spacing does not restore it
  ([radius check](results/segmentanytree-radius-results.md)). Native rank
  predicts rank down to the QL2 level (Spearman 0.71) and not below (−0.05 at
  1.1 pulses/m²); SegmentAnyTree and AMS3D carry the break, and without them the
  other six keep 0.54.
- CHM-VWF is flat across density on the California sites but loses 0.07–0.10 F1
  in Washington; one density curve does not describe every site. See the
  [density-ladder study](results/density-ladder-sweep-results.md).
- The point segmenters find understory stems best: AMS3D recalls **0.63** of 592
  intermediate and suppressed stems, against **0.17** for CHM-VWF, at a large
  precision cost. The null reaches 79–97% of every arm's understory recall at 4
  m; above it AMS3D and ForestFormer3D recall 0.09 (0.15 and 0.11 at 2 m).
- ForestFormer3D and SegmentAnyTree lead CHM-VWF in both regions, by about 0.09
  in California and 0.03 in Washington, where Li 2012 is level with them; the
  [configuration provenance](docs/configuration-provenance.md) shows that no
  detector setting was chosen from Washington scores. Corrected for chance at
  native density on the nominal cores, both leads are clear in California and
  not in Washington. Inside censused subplots SegmentAnyTree's corrected lead is
  about the same in the two regions and weakly excludes zero in Washington
  (+0.058 [+0.005, +0.105] on 45 plots) under the headline exclusion rule only;
  under the stricter rule, without the nine plots that hold a reference outside
  the nominal core, and at 2 m its interval includes zero. ForestFormer3D's
  includes zero in both regions. On the exact-2021 reference SegmentAnyTree's
  lead holds overall and in California and is positive but not distinguishable
  from zero in Washington, while ForestFormer3D's holds in California and is
  negative in Washington, within an interval that spans zero (−0.018 [−0.061,
  +0.020] on 33 plots, and −0.011 [−0.050, +0.024] when the stems measured in
  other years are ignored instead of removed; [temporal-sensitivity
  study](results/temporal-sensitivity-results.md)).

![Rank of each detector across the density series](paper/figures/figure_4.png)

*Figure 4 of the draft paper. (a) Rank by F1 of the eight detectors run at
every density, at each density level. (b) Spearman correlation between the
ranking at native density and the ranking at each density level, with 95%
plot-bootstrap intervals, for all eight detectors and for the six left when
SegmentAnyTree and AMS3D are removed; the open circles are drawn slightly to
the right of their level.*

![Overstory and understory recall against pulse density](paper/figures/figure_5.png)

*Figure 5 of the draft paper. Recall of (a) overstory (dominant and codominant)
and (b) understory (intermediate and suppressed) stems against median
first-return pulse density, five sites, with 95% intervals.*

![Sensitivity to match radius, matcher, stem jitter and chance agreement](paper/figures/figure_s2.png)

*Figure S2 of the [supplement](paper/supplement.md). Sensitivity of the
evaluation at native density, five sites. (a) F1 against the match radius. (b)
Change in F1 from the default greedy 4 m matcher under four alternatives, with
95% intervals. (c) Width of the 90% stem-jitter band against the width of the
95% plot-bootstrap interval for each detector. (d) Observed F1 and the F1 of
randomly shifted copies of the same detections (the null of Section 4.2 of the
manuscript) at the 4 m and 2 m radii; the segment between the open and the
filled symbol is the F1 above the null. SAM2Point is shown in (a) to (c) for
completeness (Section S10).*

The [model
comparison](results/model-benchmark-results.md#five-sites-every-arm-paper-numbers)
gives every arm by rung and site; the [detector
table](results/detector-table.md) gives each arm's type, input, training data,
hashes and licence, and the [compute-cost
table](results/compute-cost-results.md) its wall time and memory per plot
(seconds for the classical arms, TreeisoNet and Detectree2; one to seven minutes
for the other learned arms). The [native sparse epoch
study](results/native-sparse-epoch-results.md) compares earlier, sparser NEON
flights (SJER 2017, SOAP and TEAK 2018; a median of 4.6 first-return pulses/m²
in the plot cores, 3.1 to 5.0 by site) with the 2021 clouds thinned to 8 and 4
points/m², on the same 586 stems. In the cores of those plots the two thinned
levels hold 4.9 and 2.5 pulses/m², so the first is close to the sparse flights
in density and the second about half as dense. Decimation is mildly optimistic
for CHM-VWF and `multichm` (recall **0.03–0.05** higher than the native flight)
and more so for SegmentAnyTree (**0.19** at the level close in density and
**0.06** at the sparser one), so its sparse-rung recall is an upper bound.

![Recall on native sparse flights and thinned density levels](paper/figures/figure_6.png)

*Figure 6 of the draft paper. Recall on the natively sparse 2017 and 2018
flights and on the 2021 clouds at two thinned density levels and at native
density, for the 586 stems live in both epochs on 39 California plots: (a) all
stems, (b) overstory and (c) understory. Densities are medians inside the cores
of these plots: 4.6 pulses/m² for the sparse flights (3.1 to 5.0 by site), and
4.9 and 2.5 for the two thinned levels, which are denser on these plots than
over the five sites. Differences with paired intervals are given in the text.*

All scores in this section are field-stem detection scores, and incomplete
mapping limits their reading as complete-census precision; the
[reference-support audit](results/neon-reference-support-results.md) documents
those limits. The [censused-subplot study](results/census-support-results.md)
therefore scores precision only inside surveyed, censused subplots, from each
plot's nearest full census within four years of the 2021 flights. It scores 57
of the 106 plots. On identical detections, censused precision is 0.08–0.34
higher than nominal-box precision (CHM-VWF at native density: 0.78 against
0.48). At native density SegmentAnyTree (**0.68**) and ForestFormer3D (**0.67**)
have the highest censused F1, against **0.61** for CHM-VWF. The [censused
chance-agreement study](results/censused-chance-agreement-results.md) scores the
shifted copies of the chance null inside the same subplots: they reach 72–83% of
each arm's censused F1, as on the nominal cores. Above that null SegmentAnyTree
leads CHM-VWF by **+0.063 [+0.016, +0.108]** (+0.034 [+0.006, +0.063] at 2 m;
+0.052 [−0.002, +0.100] under the stricter exclusion rule) and ForestFormer3D by
**+0.030 [−0.016, +0.074]**, against +0.034 and +0.020 on the nominal cores of
all 106 plots; in corrected recall both lead by about 0.10–0.11 in either
scoring. A [simulation with detectors of known
skill](results/chance-correction-simulation-results.md) shows that the corrected
scores are not bounds on skill: they understate it in unclustered stands, and in
clustered ones detections lying beside mapped stems rather than on them raise
them without any skill. With uniform commission, corrected F1 leads stayed below
the leads of an oracle score in every simulated setting; with split crowns,
which add detections beside detected trees, they exceeded the oracle's in every
setting. In loose clusters, the simulated stand nearest to the reference stems
of all 54 distributed plots, split crowns at the
segmenters' surplus of detections reproduce their corrected recall lead but not
a positive corrected F1 lead. A [count of split crowns in the benchmark's
detections](results/split-crown-diagnostic-results.md) finds that the segmenters
do split crowns more than CHM-VWF, at about half that rate or less, enough for
part of their corrected recall lead. A core of which half holds no reference, as
on a tower plot, cut a real lead to about half or less, observed or corrected.
The [coverage-gap study](results/coverage-gap-results.md) brackets the precision
bias of incomplete mapping from the other side: crediting detections that two
other arm families also find raises F1 by **+0.07 to +0.14** per arm.

![Precision under three references](paper/figures/figure_s1.png)

*Figure S1 of the [supplement](paper/supplement.md). Precision under three
references. Circles: nominal plot core at native density, 106 plots, with 95%
intervals. Triangles: censused subplots at native density, 57 plots, with 95%
intervals. Arrows: raw to credited precision at the density each detector
scores best at per site (Table S5), except CHM-VWF, whose arrow is at native
density. For the other LiDAR detectors except Li 2012 that density is a sparser
density level at one or more sites, and the arrows of AMS3D, `ptrees`,
TreeisoNet and SegmentAnyTree start visibly away from the native-density
circle. Circles and triangles are on different plot sets; on the same 57 plots
CHM-VWF's nominal precision is 0.48.*

ForestFormer3D and TreeisoNet were re-run on all five sites with corrected
adapters; the [re-run
comparison](results/model-benchmark-results.md#corrected-adapter-re-runs-on-the-frozen-clips)
supersedes their June 2026 rows. The historical June study on SOAP (18 plots,
232 stems), the paired [RGB-LiDAR study](results/rgb-lidar-fusion-results.md)
and the other three-site reports use separate reference populations; compare
methods within each study.

The [point-cloud detector study](results/pointcloud-detector-results.md)
compares native-density understory recovery by crown class, with a separate
two-rung density-ladder extension.

The [ForestMamba benchmark](results/forestmamba-results.md) runs a newer
zero-shot segmenter, which seeds its tree queries at canopy-height peaks, on the
same population, rungs and QL2 root. It was added after the paper's tables were
fixed and is not one of its arms; the paper reports it beside them in Section
S23 of its [supplement](paper/supplement.md). At native density it scores F1
**0.442** [0.421, 0.464], 0.056 below ForestFormer3D, because it places only
0.78 detections per field stem. Thinning raises its detection count: below
native density it is level with ForestFormer3D on every rung and with the other
learned arms at the QL2 level (**0.454**). On the four decimated ladder rungs it
is also level with CHM-VWF run without its sparse-density smoothing, except at
0.6 pulses/m², where it is weakly behind in one of two runs. Its censused F1 at
native density (**0.564**) is the lowest point estimate of the five arms
compared, level with CHM-VWF's.

Two checks were added after the paper's tables were fixed, in answer to its
pre-submission review, and are reported in Sections S29 and S30 of its
[supplement](paper/supplement.md). The [pulse-thinning
study](results/pulse-thinning-results.md) thins the three sparsest levels again
by whole pulses instead of single returns, at SJER, WREF and ABBY, where GPS
times separate pulses. Seven of the eight ladder detectors score within
−0.015 to +0.025 F1 of their scores on thinned returns. SegmentAnyTree scores
higher with whole pulses (by **0.021**, **0.044** and **0.113** at 1.8, 1.1 and
0.6 pulses/m²) and still collapses below the QL2 level. The [repeat
runs](results/learned-repeat-results.md) infer ForestFormer3D and TreeisoNet a
second time at native density and 0.6 pulses/m²: ForestFormer3D's pooled F1
moves by at most **0.006** and a single site's by up to 0.018, and TreeisoNet
repeats every cell.

The [gated multichm study](results/multichm-gated-results.md) adds a post hoc
arm, `multichm_gated`, outside the paper's twelve. Its premise is that in
closed stands `multichm`'s deeper layers often find peaks inside crowns already
detected, mainly where crowns are large and far apart, and that its distance
filter removes neighbouring surface peaks. The arm drops deeper-layer peaks
below 5 m everywhere. Where canopy cover is at least 0.6 it exempts surface
peaks from the distance filter, and where the clip's crowns are also at least
8 m apart it drops deeper-layer peaks not lit from above (first-return share
below 0.75). Crown spacing is measured on the clip itself, from the local
maxima of its first-return canopy surface. The five thresholds were selected
on 57 calibration plots by chance-corrected F1. On the 49 held-out plots at
native density corrected F1 rises from 0.166 to **0.200** (+0.034 [+0.014,
+0.053]; median +0.030 over 200 splits) with 7% fewer detections than stock,
and plain F1 rises by 0.032 [0.010, 0.057]. The change is +0.044 [+0.019,
+0.068] in Washington and +0.013 [−0.006, +0.028] in California; the
difference between the regions (+0.031 [+0.000, +0.059]) has its lower bound
on zero. At that density the 5 m floor alone gives +0.015 [+0.009, +0.021].
What the share gate and the exemption add to it together, +0.019 [−0.002,
+0.039], is not separable from zero there, and neither is the share gate's own
contribution (+0.006 [−0.008, +0.023]) there or on any decimated rung. The
crown-spacing switch was added after later exploratory passes and is not
established by the held-out criterion: against the same configuration with
the share gate in every closed stand it changes corrected F1 by −0.000
[−0.016, +0.017] and raises corrected recall by 0.022 [0.004, 0.045]. The 200
splits pick 8 m and 8.5 m equally often (70 each). Inside censused subplots
(57 plots, calibration plots included) precision rises from 0.636 to 0.733
and plain F1 from 0.597 to 0.657 (+0.059 [+0.031, +0.087]), with a gain at
ABBY, no change at WREF and a lower point estimate on the California plots
(−0.024 [−0.064, +0.008]). The gate's form, the grid of candidate thresholds
and the criterion were fixed after exploratory passes over all plots. The
later passes read all plots by stand height and by crown density, the held-out
plots' nominal cores and censused subplots included, and detection counts on
four closed plots outside the benchmark that have no field reference. The
held-out score therefore tests only the selection within that grid: 434 of its
446 non-stock configurations beat stock on the held-out plots.

The [confirmation tests](results/multichm-gated-confirmation-results.md) then
ran five frozen configurations of the arm on data it had not been run on, under
a [protocol](docs/multichm-gated-confirmation-protocol.md) written beforehand.
At the QL2 level the declared configuration gains +0.025 [+0.012, +0.037] in
corrected F1 over `multichm` on the five sites: +0.035 [+0.019, +0.052] in
Washington and +0.006 [−0.007, +0.020] in California. On a July 2019 flight of
the Washington sites with another instrument it gains +0.023 [+0.000, +0.045],
about half of its gain on the 2021 clips of the same stems; under 40 other
bootstrap seeds that lower bound runs from −0.0013 to +0.0041. On the native
sparse California flights and on 3DEP clouds over the California plots thinned
to 2 points/m² it is not worse, with lower recall; on those 3DEP clouds at their
own density the reading is inconclusive (+0.000 [−0.030, +0.029]). By the
protocol's rules the arm is supported as better than `multichm` in closed
conifer stands and not worse in open ones, at the margin. The share gate adds
corrected F1 at the QL2 level and nothing on the 2019 flight. Without it, the
floor with the exemption passes the protocol's conditions 1, 2 and 4, and
condition 3 only when the 3DEP and complete-label tests (C4 and C5) are read as
qualifications: as the protocol words condition 3, it fails on C5 at 11.3
pulses/m². Against the complete labels of FGI-EMIT the arm is inconclusive at
the two dense levels, 0.016 F1 below `multichm`, where the 5 m floor removes
labelled small trees, and not worse below them. Added to the paper's density
routing as banded by whole-clip density, its definition when the test was run,
with its thresholds selected on California alone, the arm has the highest F1
among the Washington candidates below the QL2 floor and is level with
ForestFormer3D in corrected F1 over all cells pooled (+0.003 [−0.008, +0.015]),
while the routing's California rule cannot tell it from `multichm`. The test
was not repeated on the core-density bands the routing uses now. No public
3DEP tile set covers the Washington plots, and the confirmation tests include
no stand outside the benchmark with a field count.

The [NEWFOR validation](results/newfor-multichm-results.md) runs the declared
configuration, unchanged, on 13 fully callipered Alpine plots (1,244 stems of
at least 10 cm) under a [protocol](docs/newfor-validation-protocol.md) fixed
before any detector ran on them. Pooled F1 is 0.615 against 0.632 for stock
`multichm`: −0.017 [−0.041, +0.015], which the protocol reads as inconclusive.
The NEON held-out gain lies above that interval. Precision rises by 0.072
[0.047, 0.088] and recall falls by 0.061 [0.003, 0.111].
The floor and the surface exemption keep their sign but not their size
(+0.014 [+0.007, +0.020], against +0.037 on NEON). The share gate's own
change is −0.030, with an interval that ends just short of zero and reaches
it when forests are resampled instead of plots. As on the 2019 Washington
flight of the confirmation tests, the floor and the exemption carry over and
the share gate does not. The pattern is the one the
arm showed at WREF inside NEON's censused subplots: fewer detections, higher
precision, lower recall, no change in F1. NEON and NEWFOR differ in forest,
sensors and reference, so the two results are not like for like. One plot was
excluded by a registration check that the detections later did not bear out;
including it changes nothing.

The [depth-gated multichm study](results/multichm-depth-results.md) adds a
successor, `multichm_depth`, also outside the paper's twelve. It replaces the
share gate and the crown-spacing switch with one measurement: how far a
deeper-layer peak sits under the highest return within about 1 m. A grid of 240
configurations adds height floors and an optional horizontal spacing rule. Under
a [protocol](docs/multichm-depth-protocol.md) fixed before the held-out plots
were scored, the configuration selected on the 57 calibration plots was set
against the declared gated arm once, on the 49 held-out plots: corrected F1
rises from 0.200 to **0.234** (+0.034 [+0.014, +0.055]) with 8% fewer
detections, and by +0.068 [+0.044, +0.092] over `multichm`. The selection is
better at the QL2 level (+0.027 [+0.008, +0.047]) and not worse on the 2019
Washington flight and the 2017 and 2018 California flights. Of its three changes
only the 5 m floor on surface peaks is established on its own (+0.015 [+0.009,
+0.022]). A post hoc walk puts the depth rule at +0.011 [−0.006, +0.028] over
the share gate and the switch on the held-out plots, and finds a gain of the
spacing rule only on the 2021 native clips over all plots, which include the
plots it was selected on. None of the ten configurations examined, stock
included, finds the reference stems under 5 m above the chance rate. The arm
runs another configuration, chosen after those results had been read: the depth
rule with the gated arm's distance filter and 3 m floors
(`k4_r0_z3_f3_l0_c0.6`). Its scores are descriptive. Against the declared gated
arm its corrected F1 is better or not worse on eight datasets: level at native
density (+0.006 [−0.004, +0.017] over all plots) and better at the QL2 level
(+0.013 [+0.004, +0.022]). At native density it scores 0.021 below the
selection, and with 5 m floors the same rules score 0.005 to 0.016 higher on
every dataset. It finds fewer of the stems of 20 m and more than the gated arm.
The held-out plots are the gated study's and had been read before, so the
held-out score tests only the selection within the grid.

### Crown delineation

The [crown benchmark](results/crown-segmentation-results.md) compares growing
rules on a shared canopy-height model (CHM) and common seed basis, and the
deep instance segmenters, against NEON field crown diameters. On the frozen
five-site population, over the 790 stems every arm matched, the random walker
with a per-crown stopping rule and SegmentAnyTree have the lowest
equivalent-circle diameter RMSE (**1.71 m** and **1.74 m**), and SegmentAnyTree
the lowest maximum-caliper RMSE (**2.38 m**, against **2.83 m** for the random
walker). Crown width holds to 2 points/m² and degrades slightly at 1.

Diameter definitions matter: equivalent-circle diameter is compared with
`ninetyCrownDiameter`, and maximum-caliper diameter with `maxCrownDiameter`.
These errors measure crown size, separately from detection F1 or point-mask IoU.
The [NEON instance study](results/instance-iou-pq-results.md) uses
Voronoi-on-stems proxy masks, not manually delineated crowns.

### Native FGI-EMIT pipeline

The [native pipeline study](results/final-ensemble-pipeline-results.md) compares
CHM-VWF, SegmentAnyTree (SAT), and ForestFormer3D (FF3D) against manual point
instances. It separates ten development plots from three reserve plots.
FF3D was selected on development data before the reserve was evaluated.

| Detector | Reserve apex F1 | Reserve instance F1 at IoU 0.5 |
| --- | ---: | ---: |
| CHM-VWF | 0.4881 | — |
| SegmentAnyTree | 0.7462 | 0.5758 |
| ForestFormer3D | 0.7761 | 0.6493 |

All three reserve plots and 257 reference trees contribute to these pooled
scores. CHM-VWF has no instance-mask score. FF3D has the highest pooled F1,
although per-plot rankings vary.

The fixed fusion candidates did not beat FF3D on development F1, so the
pipeline's default remains the frozen single-model policy. It exports
separate treetop and instance products; general site/density routing and fused
crown refinement are not validated. Upstream checkpoint training exposure is
unknown, and independent above-ground-height accuracy is unverified. These
results therefore support a conditional within-dataset comparison, not proof
of performance on unseen USGS or NEON data.

Two development diagnostics bridge FGI-EMIT to the NEON benchmark. The
[proxy validation](results/fgiemit-proxy-validation-results.md) builds NEON's
Voronoi-on-stems mask reference from FGI-EMIT's true trees: it keeps the arms'
order and compresses their mask scores. The
[thinning study](results/fgiemit-thinning-results.md) thins the development
plots to the NEON densities: at 11 pulses/m² ForestFormer3D's lead over
CHM-VWF falls to 0.08, close to its NEON lead, and from 5 pulses/m² down it
stays at 0.17–0.21, two to four times the NEON lead, so the two datasets are
reported as a contrast rather than a controlled density effect.
SegmentAnyTree collapses below 2 pulses/m² on the thinned plots, as on NEON.

### TEAK and USGS-like data

The [USGS 3DEP example](#usgs-3dep-aoi) demonstrates acquisition and processing.
The historical NEON results provide field-stem comparisons in western forests,
including TEAK. Neither alone validates a detector for a new survey.

The [TEAK canopy comparison](results/teak-comparison-workflow-results.md)
provides a review workflow for historical RGB boxes and native LiDAR. Real
accuracy comparison remains blocked by reference review, registration, and
validated crown-box adapters. Its detector compatibility runs establish that
the models execute; they do not establish a TEAK crown-accuracy ranking.

### Open Forest Observatory stem maps

A score-blind [preflight](results/ofo-preflight-results.md) checked whether
stem maps of the Open Forest Observatory catalogue, paired with public 3DEP
point clouds, can extend the field reference beyond the NEON plots. Of the
225 plots that are not NEON plots, 169 have an admitted flight (quality
level 1, within four years of the survey, covering the plot) at about twice
the NEON density. The decision is no-go for every plot group: the stem maps
must be shifted onto the LiDAR before matching at 4 m, and no registration
method passed its known-truth test on NEON plots. No detector was run on
these plots and they are not part of any result above. That test also put
the stem maps of three Abby Road plots about 3 m from their canopy; whether
this affects the NEON results at Abby Road was not examined. The
[protocol](docs/ofo-preflight-protocol.md) holds the rules and its
amendments.

A [second preflight](results/ofo-preflight-2-results.md) tested the same
method against crowns drawn by people, for the two plot groups that are
complete from 10 cm diameter. Where that truth was credible the method
agreed with it, on five plots per signal, and the
[second protocol](docs/ofo-preflight-protocol-2.md) asks for ten. The test
was therefore inconclusive, and the decision is hold, or no-go on a strict
reading of the protocol; neither authorises anything further. One of
the three Abby Road plots was among the five: its drawn crowns lie about
3 m from its mapped stems, as the method had found. No plot is registered
and none is a reference. The study was closed there on 18 November 2026:
these stem maps are not part of the benchmark's reference.

## Benchmark design

The [methodology](docs/treetop-detection-approach.md) explains the processing
and evaluation choices. The main principles are:

- Measure density first. First-return density (`frdens`) controls CHM
  resolution, window size, and smoothing; all-return density (`pdens`)
  controls thinning and prevents requests to upsample sparse inputs.
- Report density as first-return pulses/m², measured where it is scored.
  Rungs are named by their all-return decimation target (8, 4, 3.2 for the
  QL2 level, 2 and 1 points/m²); inside the plot cores of the frozen
  five-site population these give medians of 4.4, 2.2, 1.8, 1.1 and 0.6
  pulses/m², and the native clouds 9.8 (all-return 18.7 points/m²).
  Whole-clip medians are about 10% higher on the thinned rungs (see
  [Detection across point densities](#detection-across-point-densities)). The
  [master tables](results/master-tables-results.md) list the whole-clip
  density of every rung and site, and the
  [core-density study](results/core-density-results.md) the core density.
- Compare equivalent support. Keep site, plot, density, and reference support
  aligned across methods, and report missing or failed cells explicitly. All
  NEON arms read one declared plot population and one sealed set of frozen
  clips.
- Match detections one-to-one within the mapped plot core, with a height gate.
  Pool counts before calculating rates, and error sums before calculating RMSE.
- Keep calibration and evaluation plots separate. Density variants of one
  plot stay together, and frozen reserve results do not select parameters.
- Distinguish field stems, proxy masks, manual point instances, and image
  boxes. They support different claims and cannot share an accuracy ranking.
- Use metric coordinates and explicit height datums. lasR's TIN-based
  `pit_fill` and lidR's `pitfree()` construct different CHMs; the
  [engine comparison](results/treetop-lasr-vs-lidr-comparison.md) includes a
  shared-CHM test to separate surface construction from peak finding.

## Start here

Run commands from the repository root. The core examples need R with **lasR
from `r-lidar/lasR@pre-devel`**, lidR, terra, sf, and data.table. The variable
window used here requires that lasR build; see the
[setup notes](results/density-ladder-sweep-results.md). Model-specific
containers, checkpoints, and environments are documented under [gpu](gpu/).

The following comparison uses `MixedConifer.las` from the lasR installation;
no additional data download is needed:

```sh
export CLAUDE_JOB_DIR="$PWD/work/demo"
mkdir -p "$CLAUDE_JOB_DIR"
Rscript scripts/detect_lasr.R
Rscript scripts/detect_lidr.R
Rscript scripts/compare.R
Rscript scripts/shared_chm.R
```

The two detection scripts write treetop CSVs. `compare.R` compares their
locations, while `shared_chm.R` runs both peak finders on the same CHM. This
tile is an implementation example, not a field-ground-truth accuracy test.

For crown polygons and their comparison, continue with:

```sh
Rscript scripts/segment_lasr.R
Rscript scripts/segment_lidr.R
Rscript scripts/compare_crowns.R \
  "$CLAUDE_JOB_DIR/crowns_lasr.gpkg" \
  "$CLAUDE_JOB_DIR/crowns_lidr.gpkg"
```

## Reproduce a workflow

Use a distinct `CLAUDE_JOB_DIR` for each experiment. Downloaded data, model
resources, and accepted-run artifacts are prerequisites for the larger
studies; a clone does not include them. Most R drivers use `KEY=VALUE`
arguments, while most Python drivers use flags; the paper converters
`scripts/paper_to_elsevier.py` and `scripts/paper_to_ieee.py` take `KEY=VALUE`
arguments. Check the selected
script's parser and linked study instructions before changing its invocation.

### Rebuild the paper tables

The reproduction archive holds the sealed frozen clips, plot populations,
every arm's per-cell results and persisted detections, and the census and
sparse-epoch inputs. One command rebuilds every table of the frozen-clip
benchmark from it on CPU, without inference, downloads or a NEON token, and
checks each rebuilt file against the archived copy:

```sh
docker build -t lidar-tree-benchmark-reproduce reproduce
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":/repo:ro \
  -v /path/to/archive:/archive:ro -v /path/to/scratch:/out \
  lidar-tree-benchmark-reproduce \
  bash scripts/reproduce_paper_tables.sh ARCHIVE=/archive OUT=/out/run CORES=8
```

The image pins R 4.3.3, lasR, lidR and the geometry packages to the versions
the tables were computed with. The [archive guide](docs/reproduction-archive.md)
lists its layout and what it leaves out;
[model-provenance.json](docs/model-provenance.json) records the checkpoint
hashes, image IDs and source commits of the learned arms.
`scripts/stage_archive.sh` builds the archive from a working directory, with
the edits the archive guide lists: the `.rds` files are rewritten as plain R
vectors, and `scripts/redact_archive_emails.R` replaces NEON field staff's
e-mail addresses with pseudonyms and removes a contact address from the cached
fire-perimeter responses.
`scripts/package_deposit.sh` packs a staged archive for deposit: the archive as
one tarball, a source snapshot of its `CODE_COMMIT`, its README and the report
of its rebuild, with checksums.

### USGS 3DEP AOI

With PDAL 2.9 or later, extract the fixed example area of interest (AOI) from a
public EPT source. The extraction reprojects Web Mercator to UTM before metric
processing. After setting `CLAUDE_JOB_DIR` to a new directory and creating it:

```sh
REPO_ROOT="$(git rev-parse --show-toplevel)"
(cd "$CLAUDE_JOB_DIR" && pdal pipeline "$REPO_ROOT/scripts/extract.json")
Rscript scripts/detect_lasr_aoi.R
Rscript scripts/detect_lidr_aoi.R
Rscript scripts/shared_chm_aoi.R
```

Inspect [extract.json](scripts/extract.json) for the source, bounds, and target
CRS. The [AOI report](results/treetop-lasr-vs-lidr-comparison.md) covers the
comparison and larger-area experiments.

### Field and instance benchmarks

| Workflow | Instructions and results |
| --- | --- |
| Plot population and frozen clips | [Frozen-clip study](results/frozen-clips-results.md); run it before any NEON arm |
| Precision inside censused subplots | [Censused-subplot study](results/census-support-results.md) and its reviewed declarations under `docs/` |
| NEON field-stem density ladder | [Density-ladder study](results/density-ladder-sweep-results.md) and [cross-model comparison](results/model-benchmark-results.md) |
| ForestMamba arm, outside the paper's twelve | [ForestMamba benchmark](results/forestmamba-results.md) and its [Blackwell runtime](gpu/forestmamba-sm120/README.md) |
| SegmentAnyTree grouping-radius check, outside the tables | [Radius check](results/segmentanytree-radius-results.md) |
| Thinning by whole pulses, outside the tables | [Pulse-thinning study](results/pulse-thinning-results.md); it freezes its own roots with `freeze_clips.R THIN=pulses` |
| Repeat runs of ForestFormer3D and TreeisoNet, outside the tables | [Repeat runs](results/learned-repeat-results.md) |
| Gated multichm arm, outside the paper's twelve | [Gated multichm study](results/multichm-gated-results.md) and its [confirmation tests](results/multichm-gated-confirmation-results.md) under a [protocol written beforehand](docs/multichm-gated-confirmation-protocol.md) |
| Gated multichm on fully callipered Alpine plots | [NEWFOR validation](results/newfor-multichm-results.md) and its [protocol](docs/newfor-validation-protocol.md) |
| Depth-gated multichm arm, outside the paper's twelve | [Depth-gated multichm study](results/multichm-depth-results.md) under a [protocol fixed beforehand](docs/multichm-depth-protocol.md) |
| Crown diameters and segmentation | [Crown benchmark](results/crown-segmentation-results.md) |
| Paired optical/LiDAR fusion | [RGB-LiDAR comparison](results/rgb-lidar-fusion-results.md) and [confidence calibration](results/confidence-calibration-results.md) |
| Native FGI-EMIT products | [Current execution guide](docs/final-ensemble-pipeline-v2.md) and [development/reserve results](results/final-ensemble-pipeline-results.md) |
| Historical TEAK canopy review | [Review protocol](docs/teak-comparison-workflow-protocol.md) and [current eligibility limits](results/teak-comparison-workflow-results.md) |

NEON acquisition also needs `neonUtilities`, `jsonlite`, `curl`, `digest`,
network access, and `NEON_TOKEN` for downloads. GPU arms require their existing
model environments and weights; use the corresponding runtime guide rather
than a single environment for every detector. The NEWFOR validation needs
`lidRplugins` 0.4.0 and lidR 4.3.2, which its detection script enforces, plus
`jsonlite` and `digest`; its download step also needs `curl` and network
access.

The native FGI-EMIT entry point verifies prepared inputs, a frozen policy, and
accepted inference before assembling products. Follow its guide to supply
those resources and choose a fresh output directory. To explore the assembly
interfaces without models or benchmark data, use the synthetic example:

```sh
Rscript scripts/assemble_metapipeline_v2.R MODE=synthetic \
  OUT="$CLAUDE_JOB_DIR/synthetic-assembly"
```

This needs the core R packages plus `jsonlite` and `digest`, and an output path
that does not exist. It illustrates completed, empty, failed, and unsupported
inputs; it computes no real-data accuracy metrics. See the
[assembly contracts](docs/metapipeline-contracts.md).

## Script reference

These are the main entry points; each study above documents its supporting
scripts and configuration.

| Task | Entry points |
| --- | --- |
| Toy detection and engine comparison | [detect_lasr.R](scripts/detect_lasr.R), [detect_lidr.R](scripts/detect_lidr.R), [compare.R](scripts/compare.R), [shared_chm.R](scripts/shared_chm.R) |
| Toy crown products | [segment_lasr.R](scripts/segment_lasr.R), [segment_lidr.R](scripts/segment_lidr.R), [compare_crowns.R](scripts/compare_crowns.R) |
| USGS extraction and detection | [extract.json](scripts/extract.json), [detect_lasr_aoi.R](scripts/detect_lasr_aoi.R), [detect_lidr_aoi.R](scripts/detect_lidr_aoi.R), [shared_chm_aoi.R](scripts/shared_chm_aoi.R) |
| Tiled point-cloud processing | [tile_aoi.R](scripts/tile_aoi.R), [detect_lasr_catalog.R](scripts/detect_lasr_catalog.R), [detect_lidr_catalog.R](scripts/detect_lidr_catalog.R) |
| NEON acquisition and references | [neon_ground_truth.R](scripts/neon_ground_truth.R), [neon_download_lidar.R](scripts/neon_download_lidar.R), [neon_download_aop.R](scripts/neon_download_aop.R), [preflight_site_extension.R](scripts/preflight_site_extension.R) |
| Open Forest Observatory preflight (no detector) | [preflight_ofo_catalog.R](scripts/preflight_ofo_catalog.R), [preflight_ofo_registration.R](scripts/preflight_ofo_registration.R), [preflight_ofo_conditions.R](scripts/preflight_ofo_conditions.R), [preflight_ofo_state_lidar.R](scripts/preflight_ofo_state_lidar.R), [preflight_ofo_decision.R](scripts/preflight_ofo_decision.R), [prepare_ofo_reference.R](scripts/prepare_ofo_reference.R), [report_ofo_preflight.R](scripts/report_ofo_preflight.R); second preflight: [preflight_ofo_crowntruth.R](scripts/preflight_ofo_crowntruth.R), [preflight_ofo_niwo.R](scripts/preflight_ofo_niwo.R), [preflight_ofo_disturbance.R](scripts/preflight_ofo_disturbance.R), [preflight_ofo2_assemble.R](scripts/preflight_ofo2_assemble.R), [report_ofo_preflight2.R](scripts/report_ofo_preflight2.R) |
| NEON population and frozen clips | [freeze_clips.R](scripts/freeze_clips.R), [check_frozen_ladder.R](scripts/check_frozen_ladder.R) |
| Reference population and fire-history audit | [reference_population_audit.R](scripts/reference_population_audit.R) |
| NEON master tables and intervals | [master_tables.R](scripts/master_tables.R), [master_tables_lib.R](scripts/master_tables_lib.R) |
| Core density of the scored plot cores | [core_density.R](scripts/core_density.R), [core_density_lib.R](scripts/core_density_lib.R) |
| Paper density routing (which detector at which USGS density) | [paper_density_routing.R](scripts/paper_density_routing.R), [density_routing_lib.R](scripts/density_routing_lib.R) |
| Paper sensitivities, figures and compute cost | [paper_sensitivity.R](scripts/paper_sensitivity.R), [corrected_rank_stability.R](scripts/corrected_rank_stability.R), [baseline_smoothing_sensitivity.R](scripts/baseline_smoothing_sensitivity.R), [instance_audit.R](scripts/instance_audit.R), [paper_figures.R](scripts/paper_figures.R), [compute_cost.sh](scripts/compute_cost.sh), [compute_cost_cell.R](scripts/compute_cost_cell.R) |
| Paper chance agreement inside censused subplots | [paper_census_null.R](scripts/paper_census_null.R), [paper_census_null_unsmoothed.R](scripts/paper_census_null_unsmoothed.R), [census_null_lib.R](scripts/census_null_lib.R) |
| Paper chance agreement on plot subsets (tower, distributed, fire-plot exclusion) | [paper_null_subsets.R](scripts/paper_null_subsets.R) |
| Chance-correction simulation | [simulate_chance_correction.R](scripts/simulate_chance_correction.R), [reference_stem_clustering.R](scripts/reference_stem_clustering.R), [chance_simulation_lib.R](scripts/chance_simulation_lib.R) |
| Split-crown diagnostic | [split_crown_diagnostic.R](scripts/split_crown_diagnostic.R), [split_crown_lib.R](scripts/split_crown_lib.R) |
| Paper LaTeX version for the ISPRS Journal of Photogrammetry and Remote Sensing (the target) | [paper_to_elsevier.py](scripts/paper_to_elsevier.py), [paper/elsevier](paper/elsevier/README.md) |
| Paper LaTeX version for IEEE JSTARS (the fallback) | [paper_to_ieee.py](scripts/paper_to_ieee.py), [paper/ieee](paper/ieee/README.md) |
| Native 3DEP cross-check | [native_ql2_crosscheck.R](scripts/native_ql2_crosscheck.R), [native_ql2_paired.R](scripts/native_ql2_paired.R), [ept_discovery.R](scripts/ept_discovery.R), [clip_noise_audit.R](scripts/clip_noise_audit.R) |
| Reproduction archive and table rebuild | [stage_archive.sh](scripts/stage_archive.sh), [portable_rds.R](scripts/portable_rds.R), [redact_archive_emails.R](scripts/redact_archive_emails.R), [package_deposit.sh](scripts/package_deposit.sh), [reproduce_paper_tables.sh](scripts/reproduce_paper_tables.sh), [compare_reproduction.R](scripts/compare_reproduction.R), [reproduce/Dockerfile](reproduce/Dockerfile) |
| NEON censused-subplot precision | [neon_reference_support.R](scripts/neon_reference_support.R), [review_census_support.R](scripts/review_census_support.R), [score_census_support.R](scripts/score_census_support.R) |
| Native sparse epochs and flights of another year | [prepare_sparse_epoch.R](scripts/prepare_sparse_epoch.R), [audit_sparse_epoch.R](scripts/audit_sparse_epoch.R), [compare_sparse_epoch.R](scripts/compare_sparse_epoch.R), [epoch_stand_measures.R](scripts/epoch_stand_measures.R), [sparse_epoch_lib.R](scripts/sparse_epoch_lib.R) |
| NEON density ladder | [run_sweep.R](scripts/run_sweep.R), [analyze_sweep.R](scripts/analyze_sweep.R), [compare_sites.R](scripts/compare_sites.R) |
| Point-cloud understory detection | [detect_pc_sweep.R](scripts/detect_pc_sweep.R), [detect_pc_ladder.R](scripts/detect_pc_ladder.R) |
| Cross-model detection analysis | [analyze_model_benchmark.R](scripts/analyze_model_benchmark.R), [compare_model_sites.R](scripts/compare_model_sites.R) |
| ForestMamba arm | [detect_forestmamba_sweep.R](scripts/detect_forestmamba_sweep.R), [analyze_forestmamba.R](scripts/analyze_forestmamba.R), [gpu/forestmamba-sm120](gpu/forestmamba-sm120/README.md) |
| Thinning by whole pulses (pulse-thinned root and its comparison) | [freeze_clips.R](scripts/freeze_clips.R) `THIN=pulses`, [analyze_pulse_thinning.R](scripts/analyze_pulse_thinning.R) |
| Repeat runs of the learned arms | [analyze_learned_repeats.R](scripts/analyze_learned_repeats.R) |
| SegmentAnyTree grouping-radius check | [sat_radius_check.R](scripts/sat_radius_check.R), [run_sat_radius_check.sh](gpu/run_sat_radius_check.sh), the opt-in radius of [gpu/sat_compat](gpu/sat_compat/usercustomize.py) |
| Gated multichm arm | [detect_multichm_gated_sweep.R](scripts/detect_multichm_gated_sweep.R), [calval_multichm_gated.R](scripts/calval_multichm_gated.R), [multichm_gated_lib.R](scripts/multichm_gated_lib.R) |
| Gated multichm confirmation tests | [confirm_multichm_gated.R](scripts/confirm_multichm_gated.R), [multichm_gated_confirm_lib.R](scripts/multichm_gated_confirm_lib.R), [confirm_gated_3dep.R](scripts/confirm_gated_3dep.R), [confirm_gated_fgiemit.R](scripts/confirm_gated_fgiemit.R), [confirm_gated_scoring_variants.R](scripts/confirm_gated_scoring_variants.R), [confirm_gated_removed_peaks.R](scripts/confirm_gated_removed_peaks.R), [confirm_gated_routing.R](scripts/confirm_gated_routing.R) |
| Gated multichm on the NEWFOR Alpine plots | [download_external_newfor.R](scripts/download_external_newfor.R), [freeze_newfor.R](scripts/freeze_newfor.R), [detect_newfor_multichm.R](scripts/detect_newfor_multichm.R), [analyze_newfor_multichm.R](scripts/analyze_newfor_multichm.R), [check_newfor_run.R](scripts/check_newfor_run.R), [newfor_lib.R](scripts/newfor_lib.R) |
| Depth-gated multichm arm | [calval_multichm_depth.R](scripts/calval_multichm_depth.R), [confirm_multichm_depth.R](scripts/confirm_multichm_depth.R), [posthoc_multichm_depth.R](scripts/posthoc_multichm_depth.R), [multichm_depth_lib.R](scripts/multichm_depth_lib.R) |
| Crown-diameter evaluation | [crown_metrics_sweep.R](scripts/crown_metrics_sweep.R), [crown_metrics_3d.R](scripts/crown_metrics_3d.R), [crown_metrics_deepmodel.R](scripts/crown_metrics_deepmodel.R), [analyze_crown_metrics.R](scripts/analyze_crown_metrics.R) |
| Instance masks, credited F1 and re-scoring | [score_instances_iou.R](scripts/score_instances_iou.R), [compare_matching_rules.R](scripts/compare_matching_rules.R), [coverage_gap.R](scripts/coverage_gap.R), [export_best_treetops_geojson.R](scripts/export_best_treetops_geojson.R), [rescore_population.R](scripts/rescore_population.R), [compare_adapter_reruns.R](scripts/compare_adapter_reruns.R) |
| Calibration/validation and the historical sensitivity studies | [calval_split.R](scripts/calval_split.R), [matcher_robustness.R](scripts/matcher_robustness.R), [mc_positional_uncertainty.R](scripts/mc_positional_uncertainty.R), [temporal_sensitivity.R](scripts/temporal_sensitivity.R) |
| FGI-EMIT proxy validation and thinning | [fgiemit_proxy_validation.R](scripts/fgiemit_proxy_validation.R), [fgiemit_thin_select.R](scripts/fgiemit_thin_select.R), [fgiemit_thin_write.py](scripts/fgiemit_thin_write.py), [run_fgiemit_thinning.py](scripts/run_fgiemit_thinning.py), [fgiemit_thinning_summary.R](scripts/fgiemit_thinning_summary.R) |
| Detection fusion and calibration | [fuse_detectors.R](scripts/fuse_detectors.R), [calibrate_confidence.R](scripts/calibrate_confidence.R) |
| Native and synthetic product assembly | [assemble_metapipeline_v2.R](scripts/assemble_metapipeline_v2.R), [run_ensemble_pipeline_v2.py](scripts/run_ensemble_pipeline_v2.py) |
| TEAK review preparation and eligibility | [run_teak_comparison_workflow.R](scripts/run_teak_comparison_workflow.R) |

## Repository contents

- [scripts](scripts/) — acquisition, processing, scoring, and export drivers.
- [gpu](gpu/) — model adapters and runtime setup instructions.
- [results](results/) — committed study reports and interpretation limits.
- [docs](docs/) — methodology, study protocols, execution guides, and the
  [paper proposal](docs/paper-proposal.md).
- [paper](paper/) — the draft manuscript of the benchmark paper, its
  supplement and figures, and their LaTeX versions for the [ISPRS Journal of
  Photogrammetry and Remote Sensing](paper/elsevier/README.md), the target
  journal, and for [IEEE JSTARS](paper/ieee/README.md), the fallback.
- [Data and code availability](docs/data-code-availability.md) — data
  sources, model licences and what the archive holds; the
  [bibliography](docs/references.bib) holds the verified references.
- [data](data/) — tracked GeoJSON site, plot, stem, and AOI context.
- [tests](tests/) — regression tests for scoring, data handling, and workflows.

Generated clouds, rasters, tables, review packets, logs, model weights, and
local environments are ignored by Git. Their paths in reports identify local
artifacts, not files available through GitHub. R scripts use
`CLAUDE_JOB_DIR`, defaulting to `work/`; preserve existing results and use fresh
locations for changed experiments.

For R regression tests and documentation checks:

```sh
Rscript tests/run_tests.R
rumdl check --no-cache .
git diff --check
```

Python/GPU tests use the environment required by the affected model or workflow;
raster tests additionally require `rasterio`. Test success checks implementation
contracts; performance claims require the corresponding data and study runs.

## License

The code and documentation in this repository are released under the
[MIT License](LICENSE). Components and data keep their own terms:

- [external/treeiso](external/treeiso/) is vendored under its own MIT License
  ([LICENSE](external/treeiso/LICENSE)).
- NEON field and airborne data are released under CC0 1.0; USGS 3DEP point
  clouds are public domain.
- FGI-EMIT data are licensed CC BY-NC-SA 4.0 and are not redistributed here.
- The NEWFOR benchmark dataset is released under the Etalab Open Licence 2.0
  and is not redistributed here; the download script fetches it from its
  repository and checks every file.
- Model checkpoints and container images used by the GPU arms remain under
  their upstream licences; this repository pins their hashes but does not
  redistribute them.
