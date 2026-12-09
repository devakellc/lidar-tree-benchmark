# TEMPL crown-mask comparison: results

**Scored on 8 December 2026, once, as
[Amendment 1](../docs/templ-crown-audit-protocol.md#amendment-1-crown-mask-comparison)
of the TEMPL audit protocol and its corrections declare it; no rule changed
after the numbers were seen.**

On the eight admitted plots of one leaf-off oak-hickory stand, the masks of
ForestFormer3D covered the 195 labelled trees with a pooled coverage of
0.778 (interval 0.751 to 0.822) and those of SegmentAnyTree with 0.701 (0.641
to 0.776); ForestMamba's was 0.784, and the four other methods' 0.293 to
0.411. The one declared contrast, ForestFormer3D minus SegmentAnyTree in
pooled coverage, is +0.077 with a paired interval of +0.016 to +0.131, but
only six of the eight per-plot differences share its sign where the rule asks
for seven: in the protocol's words, the two methods are *not separated on
these plots*. Everything else below is description, given no reading.

The [audit](templ-crown-audit-results.md) admitted eight of the nine plots
of the TEMPL release (airborne LiDAR of inventory plots in Martell Forest,
Indiana, flown leaf-off) as a crown-mask reference, with 195 reference trees:
the release gives, for each inventoried tree, the cloud points that belong
to it, its *label*. Plot 4D08, which failed admission on rows two labels
share, was neither run nor scored. Nothing here is pooled with the
benchmark's conifer and mixed sites.

## How it was scored

- **Terms.** A *crown mask* is the set of points a method assigns to one
  tree, a *predicted instance*; *IoU* is the points two sets share over the
  points of their union. *Coverage* is the mean, over the 195 scored trees,
  of each tree's highest IoU with any prediction (0 when none overlaps it).
  *Recall at 0.5* is the share of scored trees matched one to one to a
  prediction at an IoU of 0.5 or more. *Precision* is the share of counted
  predictions so matched, *F1* their harmonic mean, *SQ* the mean IoU of the
  matches and *panoptic quality* (PQ) SQ times the matching rate.
- **Primary variant.** Rows claimed by two labels (386) and rows less than
  2 m above the ground the comparison classified are left out; a
  prediction's rows without a label are dropped before its overlap is
  computed; an instance is kept only if it holds at least 40 rows spanning at
  least 1.5 m of elevation, judged on all its rows. Predictions are matched to
  scored and ignored trees together; a match to one of the 3 ignored trees
  counts for nothing.
- **Commission cannot be fully counted.** Only inventoried trees (diameter
  above 12.7 cm) carry labels. An unmatched prediction counts as a false
  positive only when more than half of its rows lie on scored trees;
  otherwise it is *left out*. Precision, and with it F1 and PQ, therefore
  describe only the predictions the labels can judge: the left-out
  predictions hold 0.80 to 0.99 million rows per method, 91% to 99% of them
  unlabelled.
- **Pooling and intervals.** Counts and IoU sums are summed over the plots
  and the measures recomputed from the sums. Each interval is the 2.5% and
  97.5% percentiles of 1,000 resamples of the eight plots with replacement
  (seed 20261208), the same resamples for every method and measure, so that
  differences are paired. It describes how results vary between plots of
  this stand, about 80 m apart; with eight plots such intervals tend to be
  too narrow, and they say nothing of other stands.
- **The reading rule** (protocol section A12, item 1): the contrast is read
  as a difference only if its interval excludes zero and at least seven of
  the eight per-plot differences share the pooled difference's sign;
  otherwise the methods are not separated on these plots.

The scores are in the job directory's `templ_comparison/scores/`, sealed by
its manifest (SHA-256 `4b18f62fd593926d6357ec8ffb787c58a069137793e7dbf12f9b52855ff9eafe`);
each table names its file.

## Pooled over the eight plots

Primary variant, with intervals (`pooled.csv`, rows `primary`):

| Method | Coverage (primary) | Recall at 0.5 | F1 | PQ | TP | FP | FN | Left out | Matched to ignored | Instances filtered |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Li 2012 | 0.325 [0.306, 0.350] | 0.113 [0.075, 0.155] | 0.115 [0.077, 0.155] | 0.074 [0.047, 0.102] | 22 | 166 | 173 | 392 | 1 | 5 |
| `ptrees` | 0.372 [0.335, 0.421] | 0.215 [0.142, 0.314] | 0.049 [0.028, 0.079] | 0.033 [0.019, 0.054] | 42 | 1,477 | 153 | 2,932 | 0 | 4,591 |
| AMS3D | 0.411 [0.344, 0.492] | 0.323 [0.211, 0.464] | 0.413 [0.281, 0.561] | 0.309 [0.197, 0.431] | 63 | 47 | 132 | 689 | 2 | 2,532 |
| SegmentAnyTree | 0.701 [0.641, 0.776] | 0.764 [0.686, 0.858] | 0.739 [0.685, 0.807] | 0.607 [0.554, 0.670] | 149 | 59 | 46 | 684 | 2 | 35 |
| ForestFormer3D | 0.778 [0.751, 0.822] | 0.862 [0.829, 0.903] | 0.887 [0.855, 0.925] | 0.761 [0.726, 0.814] | 168 | 16 | 27 | 818 | 1 | 53 |
| TreeisoNet | 0.293 [0.268, 0.319] | 0.097 [0.061, 0.147] | 0.038 [0.021, 0.065] | 0.023 [0.012, 0.039] | 19 | 796 | 176 | 1,855 | 1 | 751 |
| ForestMamba | 0.784 [0.758, 0.822] | 0.831 [0.803, 0.872] | 0.883 [0.854, 0.921] | 0.784 [0.745, 0.832] | 162 | 10 | 33 | 741 | 2 | 30 |

F1 and PQ carry the note above: they count as false positives only the
unmatched predictions lying mostly on scored trees. The same file gives, per
method:

| Method | Precision | SQ | Predictions counted (TP + FP) | Left out: rows, unlabelled share | Every unmatched prediction a false positive: precision, F1, PQ |
| --- | --- | --- | ---: | --- | --- |
| Li 2012 | 0.117 | 0.644 | 188 | 985,210, 0.913 | 0.038, 0.057 [0.037, 0.076], 0.037 [0.023, 0.049] |
| `ptrees` | 0.028 | 0.666 | 1,519 | 943,970, 0.971 | 0.009, 0.018 [0.011, 0.026], 0.012 [0.008, 0.018] |
| AMS3D | 0.573 | 0.748 | 110 | 872,960, 0.962 | 0.079, 0.127 [0.085, 0.180], 0.095 [0.063, 0.135] |
| SegmentAnyTree | 0.716 | 0.821 | 208 | 931,270, 0.976 | 0.167, 0.274 [0.242, 0.304], 0.225 [0.204, 0.247] |
| ForestFormer3D | 0.913 | 0.859 | 184 | 897,468, 0.990 | 0.168, 0.281 [0.218, 0.346], 0.241 [0.194, 0.291] |
| TreeisoNet | 0.023 | 0.601 | 815 | 797,725, 0.942 | 0.007, 0.013 [0.007, 0.022], 0.008 [0.004, 0.013] |
| ForestMamba | 0.942 | 0.888 | 172 | 944,642, 0.994 | 0.177, 0.292 [0.234, 0.340], 0.260 [0.214, 0.296] |

The last column is the declared sensitivity that counts every unmatched
prediction as a false positive. Most of those predictions lie on the
unlabelled canopy beyond the core, so it is a floor, not an estimate.

## Per plot

Coverage, primary variant (`plot_rows.csv`):

| Method | 4D06 | 4D07 | 4D09 | 4D11 | 4D12 | 4D13 | 4D14 | 4D15 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Li 2012 | 0.324 | 0.338 | 0.353 | 0.302 | 0.290 | 0.294 | 0.355 | 0.420 |
| `ptrees` | 0.403 | 0.408 | 0.383 | 0.333 | 0.305 | 0.295 | 0.508 | 0.473 |
| AMS3D | 0.409 | 0.509 | 0.507 | 0.307 | 0.368 | 0.269 | 0.472 | 0.652 |
| SegmentAnyTree | 0.686 | 0.763 | 0.768 | 0.574 | 0.656 | 0.646 | 0.871 | 0.872 |
| ForestFormer3D | 0.755 | 0.730 | 0.762 | 0.750 | 0.758 | 0.783 | 0.883 | 0.946 |
| TreeisoNet | 0.224 | 0.332 | 0.311 | 0.276 | 0.274 | 0.299 | 0.360 | 0.297 |
| ForestMamba | 0.734 | 0.785 | 0.793 | 0.742 | 0.779 | 0.772 | 0.888 | 0.904 |

Recall at 0.5 and F1, primary variant (`plot_rows.csv`):

| Method | 4D06 | 4D07 | 4D09 | 4D11 | 4D12 | 4D13 | 4D14 | 4D15 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Li 2012 | 0.083, 0.091 | 0.107, 0.103 | 0.130, 0.133 | 0.154, 0.164 | 0.038, 0.042 | 0.074, 0.080 | 0.067, 0.059 | 0.308, 0.258 |
| `ptrees` | 0.208, 0.073 | 0.214, 0.107 | 0.261, 0.075 | 0.179, 0.051 | 0.038, 0.006 | 0.111, 0.018 | 0.533, 0.084 | 0.462, 0.078 |
| AMS3D | 0.250, 0.343 | 0.536, 0.638 | 0.478, 0.629 | 0.154, 0.203 | 0.308, 0.400 | 0.074, 0.108 | 0.400, 0.500 | 0.692, 0.643 |
| SegmentAnyTree | 0.667, 0.667 | 0.893, 0.877 | 0.913, 0.875 | 0.615, 0.667 | 0.731, 0.691 | 0.704, 0.691 | 0.933, 0.778 | 0.846, 0.688 |
| ForestFormer3D | 0.875, 0.913 | 0.893, 0.893 | 0.870, 0.909 | 0.821, 0.842 | 0.846, 0.880 | 0.778, 0.808 | 0.933, 0.966 | 1.000, 1.000 |
| TreeisoNet | 0.000, 0.000 | 0.143, 0.108 | 0.130, 0.053 | 0.051, 0.021 | 0.115, 0.060 | 0.074, 0.027 | 0.267, 0.085 | 0.077, 0.019 |
| ForestMamba | 0.792, 0.864 | 0.857, 0.923 | 0.870, 0.909 | 0.795, 0.827 | 0.808, 0.875 | 0.778, 0.840 | 0.933, 0.966 | 0.923, 0.960 |

## The declared contrast

ForestFormer3D minus SegmentAnyTree, pooled coverage, primary variant
(`contrast.json`):

| | 4D06 | 4D07 | 4D09 | 4D11 | 4D12 | 4D13 | 4D14 | 4D15 | Pooled |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| ForestFormer3D | 0.755 | 0.730 | 0.762 | 0.750 | 0.758 | 0.783 | 0.883 | 0.946 | 0.778 |
| SegmentAnyTree | 0.686 | 0.763 | 0.768 | 0.574 | 0.656 | 0.646 | 0.871 | 0.872 | 0.701 |
| Difference | +0.069 | −0.033 | −0.007 | +0.177 | +0.102 | +0.137 | +0.012 | +0.074 | +0.077 |

- The paired interval of the pooled difference is +0.016 to +0.131 and
  excludes zero. Six plots lie above zero and two below (4D07 and 4D09);
  the rule asks for seven. **Reading: not separated on these plots.**
- SegmentAnyTree passed its parity, plumbing and pin checks before it ran,
  so the contrast was read; both methods completed all eight plots.
- The exact sign-flip p of the mean per-plot difference, 0.047, is reported
  as description and is not part of the reading.

The same difference under each sensitivity (`contrast_sensitivities.csv`),
description only; the reading is the primary variant's:

| Variant | ForestFormer3D | SegmentAnyTree | Difference [interval] | Plots above, below |
| --- | --- | --- | --- | --- |
| Rows below 2 m kept | 0.763 | 0.687 | +0.076 [+0.022, +0.126] | 7, 1 |
| Unlabelled rows kept in the overlap | 0.715 | 0.632 | +0.083 [+0.022, +0.131] | 7, 1 |
| 111 trees rooted within 12 m scored | 0.764 | 0.679 | +0.086 [+0.005, +0.161] | 6, 2 |
| No instance filter | 0.778 | 0.701 | +0.077 [+0.016, +0.131] | 6, 2 |
| Seven plots without 4D06 | 0.781 | 0.703 | +0.078 [+0.012, +0.135] | 5, 2 |

Under two sensitivities (rows below 2 m kept; unlabelled rows kept in the
overlap) seven of eight plots agree and the interval excludes zero, so those
rows would meet the reading rule; the declared reading is the primary
variant's, and the sensitivities are description only.

## Sensitivities

Coverage [interval] under each declared sensitivity, every one a rescoring
of the same outputs (`pooled.csv`):

| Method | Primary | Rows below 2 m kept | Unlabelled rows kept in the overlap | 111 trees within 12 m | No instance filter | Seven plots without 4D06 |
| --- | --- | --- | --- | --- | --- | --- |
| Li 2012 | 0.325 [0.306, 0.350] | 0.325 [0.305, 0.351] | 0.245 [0.236, 0.258] | 0.304 [0.290, 0.325] | 0.325 [0.306, 0.350] | 0.325 [0.305, 0.354] |
| `ptrees` | 0.372 [0.335, 0.421] | 0.371 [0.333, 0.422] | 0.326 [0.301, 0.364] | 0.356 [0.327, 0.396] | 0.372 [0.335, 0.421] | 0.368 [0.329, 0.419] |
| AMS3D | 0.411 [0.344, 0.492] | 0.399 [0.333, 0.479] | 0.324 [0.275, 0.389] | 0.364 [0.296, 0.444] | 0.411 [0.345, 0.494] | 0.411 [0.336, 0.502] |
| SegmentAnyTree | 0.701 [0.641, 0.776] | 0.687 [0.627, 0.764] | 0.632 [0.576, 0.711] | 0.679 [0.618, 0.752] | 0.701 [0.641, 0.777] | 0.703 [0.636, 0.787] |
| ForestFormer3D | 0.778 [0.751, 0.822] | 0.763 [0.737, 0.808] | 0.715 [0.683, 0.768] | 0.764 [0.719, 0.824] | 0.778 [0.751, 0.822] | 0.781 [0.754, 0.831] |
| TreeisoNet | 0.293 [0.268, 0.319] | 0.283 [0.260, 0.309] | 0.259 [0.243, 0.280] | 0.305 [0.271, 0.336] | 0.293 [0.268, 0.319] | 0.302 [0.285, 0.325] |
| ForestMamba | 0.784 [0.758, 0.822] | 0.769 [0.743, 0.811] | 0.723 [0.698, 0.765] | 0.757 [0.725, 0.804] | 0.784 [0.758, 0.822] | 0.791 [0.766, 0.830] |

Recall at 0.5, F1 and PQ under the same variants (`pooled.csv`; their
intervals are in the file):

| Method | Primary | Rows below 2 m kept | Unlabelled rows kept in the overlap | 111 trees within 12 m | No instance filter | Seven plots without 4D06 |
| --- | --- | --- | --- | --- | --- | --- |
| Li 2012 | 0.113, 0.115, 0.074 | 0.118, 0.155, 0.099 | 0.031, 0.032, 0.017 | 0.072, 0.075, 0.046 | 0.113, 0.115, 0.074 | 0.117, 0.118, 0.077 |
| `ptrees` | 0.215, 0.049, 0.033 | 0.205, 0.047, 0.031 | 0.118, 0.027, 0.017 | 0.153, 0.037, 0.024 | 0.215, 0.027, 0.018 | 0.216, 0.047, 0.032 |
| AMS3D | 0.323, 0.413, 0.309 | 0.303, 0.387, 0.285 | 0.215, 0.284, 0.200 | 0.270, 0.353, 0.250 | 0.323, 0.341, 0.255 | 0.333, 0.422, 0.312 |
| SegmentAnyTree | 0.764, 0.739, 0.607 | 0.754, 0.730, 0.590 | 0.682, 0.673, 0.529 | 0.730, 0.714, 0.582 | 0.764, 0.732, 0.601 | 0.778, 0.749, 0.613 |
| ForestFormer3D | 0.862, 0.887, 0.761 | 0.856, 0.881, 0.745 | 0.821, 0.853, 0.694 | 0.856, 0.888, 0.754 | 0.862, 0.887, 0.761 | 0.860, 0.883, 0.763 |
| TreeisoNet | 0.097, 0.038, 0.023 | 0.072, 0.028, 0.017 | 0.046, 0.018, 0.011 | 0.126, 0.054, 0.032 | 0.097, 0.032, 0.019 | 0.111, 0.046, 0.028 |
| ForestMamba | 0.831, 0.883, 0.784 | 0.831, 0.888, 0.773 | 0.800, 0.857, 0.720 | 0.811, 0.878, 0.762 | 0.831, 0.883, 0.784 | 0.836, 0.885, 0.790 |

- Keeping a prediction's unlabelled rows in its overlap lowers every
  method's coverage, by 0.03 to 0.09; that variant also penalises a
  labelled tree's own crown rows that the label transfer left out, so it
  errs the other way from the primary.
- The instance filter changes no coverage by as much as 0.001. It removes
  small fragments: without it `ptrees` has 2,859 false positives instead of
  1,477, AMS3D 112 instead of 47 and TreeisoNet 975 instead of 796.
- Leaving out 4D06, whose ground the audit found hardest to place, moves no
  pooled coverage by more than 0.01.

## Other pairs

Every pair of the seven methods, 21 in all, compared on coverage, recall at
0.5, F1 and PQ (84 comparisons) and given no reading. Coverage, first
method minus second (`pairs.csv`; per-plot differences in
`pairs_per_plot.csv`):

| Method | Minus | Difference [interval] | Plots above, below | Sign-flip p |
| --- | --- | --- | --- | ---: |
| Li 2012 | `ptrees` | −0.047 [−0.077, −0.025] | 0, 8 | 0.008 |
| Li 2012 | AMS3D | −0.085 [−0.145, −0.035] | 1, 7 | 0.023 |
| Li 2012 | SegmentAnyTree | −0.376 [−0.430, −0.330] | 0, 8 | 0.008 |
| Li 2012 | ForestFormer3D | −0.453 [−0.485, −0.426] | 0, 8 | 0.008 |
| Li 2012 | TreeisoNet | +0.033 [+0.009, +0.061] | 6, 2 | 0.039 |
| Li 2012 | ForestMamba | −0.459 [−0.483, −0.440] | 0, 8 | 0.008 |
| `ptrees` | AMS3D | −0.039 [−0.090, +0.004] | 3, 5 | 0.133 |
| `ptrees` | SegmentAnyTree | −0.329 [−0.367, −0.291] | 0, 8 | 0.008 |
| `ptrees` | ForestFormer3D | −0.406 [−0.445, −0.367] | 0, 8 | 0.008 |
| `ptrees` | TreeisoNet | +0.079 [+0.045, +0.122] | 7, 1 | 0.016 |
| `ptrees` | ForestMamba | −0.412 [−0.446, −0.379] | 0, 8 | 0.008 |
| AMS3D | SegmentAnyTree | −0.291 [−0.328, −0.262] | 0, 8 | 0.008 |
| AMS3D | ForestFormer3D | −0.367 [−0.432, −0.290] | 0, 8 | 0.008 |
| AMS3D | TreeisoNet | +0.118 [+0.057, +0.192] | 7, 1 | 0.016 |
| AMS3D | ForestMamba | −0.374 [−0.430, −0.307] | 0, 8 | 0.008 |
| ForestFormer3D | SegmentAnyTree | +0.077 [+0.016, +0.131] | 6, 2 | 0.047 |
| SegmentAnyTree | TreeisoNet | +0.409 [+0.356, +0.467] | 8, 0 | 0.008 |
| SegmentAnyTree | ForestMamba | −0.083 [−0.125, −0.036] | 0, 8 | 0.008 |
| ForestFormer3D | TreeisoNet | +0.485 [+0.451, +0.525] | 8, 0 | 0.008 |
| ForestFormer3D | ForestMamba | −0.006 [−0.027, +0.013] | 4, 4 | 0.734 |
| TreeisoNet | ForestMamba | −0.492 [−0.522, −0.471] | 0, 8 | 0.008 |

The declared contrast is the one row read. For the others, an interval that
excludes zero with all plots on one side is description: with 84
comparisons and no control of multiplicity, such patterns arise by chance
too. As description: SegmentAnyTree, ForestFormer3D and ForestMamba lie
above each of the other four methods in coverage on every plot, and between
ForestFormer3D and ForestMamba the interval includes zero and the plots
split four and four.

## Splits, merges and misses

Per scored tree, by the shared definition: *merged* when one prediction
holds more than half of its rows and more than half of another scored
tree's; *split* when no prediction holds more than half of its rows but
predictions together do; *missed* when predictions together hold at most
half; otherwise *single*. Summed over the eight plots, primary variant
(`pooled.csv`; per tree in `trees.csv`):

| Method | Single | Merged | Split | Missed |
| --- | ---: | ---: | ---: | ---: |
| Li 2012 | 59 | 64 | 72 | 0 |
| `ptrees` | 60 | 14 | 121 | 0 |
| AMS3D | 46 | 148 | 0 | 1 |
| SegmentAnyTree | 138 | 48 | 7 | 2 |
| ForestFormer3D | 157 | 30 | 1 | 7 |
| TreeisoNet | 39 | 19 | 106 | 31 |
| ForestMamba | 143 | 44 | 1 | 7 |

A merge into unlabelled canopy is not counted, since only scored trees
enter the definition.

## Classes

Coverage and recall at 0.5 by class, primary variant, one scoring per class
dimension (`per_class.csv`). Only 4 of the scored trees are snags:

| Method | Live (191) | Snag (4) | Diameter under 25 cm (80) | 25 to under 40 cm (48) | 40 cm or more (67) |
| --- | --- | --- | --- | --- | --- |
| Li 2012 | 0.330, 0.115 | 0.086, 0.000 | 0.246, 0.013 | 0.393, 0.271 | 0.371, 0.119 |
| `ptrees` | 0.368, 0.209 | 0.563, 0.500 | 0.379, 0.225 | 0.455, 0.333 | 0.304, 0.119 |
| AMS3D | 0.419, 0.330 | 0.030, 0.000 | 0.349, 0.200 | 0.408, 0.312 | 0.486, 0.478 |
| SegmentAnyTree | 0.706, 0.770 | 0.457, 0.500 | 0.667, 0.713 | 0.686, 0.729 | 0.753, 0.851 |
| ForestFormer3D | 0.785, 0.869 | 0.460, 0.500 | 0.759, 0.812 | 0.756, 0.812 | 0.816, 0.955 |
| TreeisoNet | 0.293, 0.094 | 0.280, 0.250 | 0.356, 0.138 | 0.323, 0.104 | 0.195, 0.045 |
| ForestMamba | 0.783, 0.827 | 0.859, 1.000 | 0.747, 0.762 | 0.783, 0.812 | 0.829, 0.925 |

## Trees named by the protocol

- Every scored tree kept rows in the primary substrate; none had to be held
  in the denominators without rows.
- **4D11 tree 15**, whose label lies mostly on the ground, keeps 324 rows
  in the primary substrate. No method matched it at 0.5; its best IoU was
  0.039 (Li 2012), 0.466 (`ptrees`), 0.448 (AMS3D), 0.247 (SegmentAnyTree),
  0.244 (ForestFormer3D), 0.139 (TreeisoNet) and 0.253 (ForestMamba)
  (`trees.csv`).
- Plot 4D08 failed admission and is excluded, with its reason in the
  [audit](templ-crown-audit-results.md).

## Checks

All 432 checks of the score stage passed (`checks.csv`), before any number
was pooled:

- both sealed roots against their manifests; the reference's declared
  counts (195 scored trees, 24 to 13 per plot, 4 snags, 3 ignored trees,
  386 rows claimed twice, 111 trees within 12 m, the diameter bands of 80,
  48 and 67) and its agreement with the audit plot by plot;
- the SegmentAnyTree parity record and this study's plumbing record, and
  that SegmentAnyTree ran the image they name;
- for each of the 56 runs: a completed receipt, the staged input equal to
  the sealed input, the output unchanged since its run (SHA-256), the
  output read back to the released rows again and equal to the labels
  scored, and no row missing but those the height range dropped;
- the scorer on the real reference in every plot and variant
  (`reference_checks.csv`): the reference partition as the prediction gives
  coverage 1, recall 1, no false positive and nothing left out, and no
  prediction gives coverage 0 and every scored tree a false negative;
- the scorer's totals (`totals_checks.csv`, 1,190 checks): scored trees and
  substrate rows per plot equal the reference's record, TP + FN = 195 for
  every method and variant (111 for the 12 m variant), and per plot TP +
  FP + left out + matches to ignored trees equal the predictions with a
  substrate row; 3 ignored trees with rows; every scored tree in one class
  of each dimension.

The stage ran at commit `ac2f1a2` (`score_templ_comparison.R`) in one R
process, in 9 minutes 55 seconds, with a peak of 404 MiB. No check failed,
so the stage ran once.

## What the comparison shows and does not show

- **One stand, leaf-off.** Eight plots about 80 m apart in one management
  compartment of an oak-hickory stand, flown on 27 March 2026, leaf-off and
  snow-free by the data paper: crowns of branches without foliage. Nothing
  here bears on leaf-on crowns, of this stand or any other, or on other
  hardwood stands.
- **Only inventoried trees are labelled.** The 195 scored trees are those
  rooted in the 16 m cores with a diameter above 12.7 cm. In the cores 17%
  to 35% of the canopy rows carry no label, and most rows beyond them. The
  comparison measures how well the labelled crowns are recovered; it does
  not count commission over unlabelled canopy, and says nothing about small
  trees.
- **Agreement with a processing.** The labels were transferred from backpack
  tree segments by fixed horizontal distances (0.2 m and 1.5 m) and
  corrected by hand; agreement with them is agreement with that processing,
  not with an independent delineation, and the 1.5 m threshold can cut crown
  edges.
- **Density.** The plots hold 124 to 204 returns and 25 to 61 first returns
  per m² in their cores. SegmentAnyTree was trained on scans thinned to 10
  to 1,000 points per m² and is reported stable above 50, so the plots lie
  inside its training range. ForestFormer3D and ForestMamba were trained on
  FOR-instanceV2, whose FOR-instance plots hold 498 to 9,529 points per m²;
  these plots are 2.4 to 77 times sparser, near the 100 points per m² below
  which the ForAINet paper reports a decline. TreeisoNet's models are
  described on drone scans of about 1,160 points per m², 6 to 9 times
  denser. Li 2012, `ptrees` and AMS3D were set up on NEON clips of 17.9
  returns and 9.8 first returns per m² (medians in the cores), so the plots
  are 7 to 11 times denser in all returns.
- **Heights above ground** for Li 2012, `ptrees`, AMS3D and TreeisoNet,
  and ForestMamba's ground class, come from a ground classification the
  comparison added (cloth filter with slope smoothing), not from the
  release. The rows below 2 m left out of the primary substrate are those
  of that ground.
- **Nothing about field stems or tree tops**: the audit admitted no
  field-stem analysis, and tree-top methods were not run. Nothing is pooled
  with the benchmark's conifer and mixed sites.
- **Eight plots.** The intervals describe variation among these plots and
  tend to be too narrow; a resample of eight plots holds about five distinct
  ones, and a single plot can move an interval.

## Training exposure

As the audit established, in the protocol's words (section A6):

| Method | TEMPL airborne cloud and labels | Other TEMPL or Martell Forest data |
| --- | --- | --- |
| SegmentAnyTree `PointGroup-PAPER.pt` | excluded by date | excluded by date for TEMPL; not listed for other surveys |
| ForestFormer3D `epoch_3000_fix.pth` | excluded by date | not listed |
| TreeisoNet `als_treeloc.pth`, `als_treeoff.pth` | excluded by date | could not be established |
| ForestMamba `v6_epoch_1500_fix.pth` | not listed (the date does not exclude it) | not listed |
| Li 2012, `ptrees`, AMS3D | not applicable: no learned weights; settings from the benchmark's arms, not tuned on these plots | not applicable |

Only for the checkpoints excluded by date can the TEMPL airborne cloud and
labels not have been in their training data. For ForestMamba the cloud and
labels are not listed among its training scenes, and a list of scene names
does not prove absence. No learned method's result here is a result on
unseen data for other TEMPL or Martell Forest data.

## What is description only

Everything but the declared contrast: the pooled values and intervals of
each method, the other 20 pairs and every pair's sign-flip p, the
sensitivities and the contrast under them, the per-plot values, the splits
and merges, the classes, and the outcome of 4D11 tree 15. No method is
ranked here by its point estimates, and nothing is called significant.

## Disclosures from the runs

- TreeisoNet's first attempts failed on all eight plots before the method
  loaded: run from this branch's checkout, its driver could not import the
  TreeAIBox checkout it needs. The protocol's author ruled this a fault of
  the environment, not of the method (A12 item 11). The fix runs the driver
  from the main checkout's `gpu/`, checked by SHA-256 against this
  repository's copies and against the pinned TreeAIBox commit, and the clean
  runs stand. The failed attempts are kept.
- During the runs the runner re-ran a GPU method once after any failure,
  broader than the rule. It was triggered only by that TreeisoNet fault, so
  no result depends on it; the retry is now limited to faults of the machine
  or the environment recognised before a method produces output.
- The command that stopped the failing TreeisoNet runner killed it during
  4D15 while it held the shared lock; both of 4D15's attempts had failed
  with the same import error, and no receipt was written for them. The lock
  was removed once its process was confirmed dead.

## History

The sections below record how the comparison was prepared and run, as each
step was completed; statements in the present tense describe the state at
that step.

### What has been done

- The amendment was written from the audit's protocol, report and output
  files, the benchmark's drivers, and the
  [Hainan Bawangling protocol](../docs/hainan-mask-audit-protocol.md), whose
  comparison is being prepared separately with a scorer that one study can
  share with the other.
- Before the amendment was committed, the released clouds were read, without
  any method, to count rows, returns, occupied voxels and repeated
  coordinates. Every count that the audit also
  took was reproduced exactly: the rows within 25 m, the rows in the core
  and the first returns in the core of all nine plots, and the SHA-256 of
  the nine cloud files against the pinned list.
- Run time and memory per method were estimated from the benchmark's own
  records of those methods on NEON clips and on the FGI-EMIT plots, without
  running any method. The estimates are below.

### Methods

From the amendment's section A2:

| Method | Masks | GPU | Reading on these clouds |
| --- | --- | --- | --- |
| Canopy-height-model baseline (CHM-VWF) | no, tree tops | no | not eligible: tree tops only |
| `multichm` | no, tree tops | no | not eligible: tree tops only |
| Li 2012 | yes | no | only with a stated deviation: heights above ground from a ground classification the comparison adds |
| SegmentAnyTree | yes | yes | eligible, with a stated deviation in its export (Open point O3) |
| ForestFormer3D | yes | yes | eligible, with a caveat on slopes |
| TreeisoNet | yes | yes | only with a stated deviation: heights above ground, as Li 2012 |
| ForestMamba | yes | yes | only with a stated deviation: it counts heights from the lowest ground row, a class these clouds lack |
| `ptrees`, AMS3D | yes | no | added by decision O1; only with a stated deviation, as Li 2012 |
| Treeiso, SAM2Point | yes | Treeiso no, SAM2Point yes | not in this comparison (decision O1), a limit of scope |
| `lmfauto`, lidaRtRee, the image detectors | no | not applicable | not eligible: tree tops, or images the release does not hold |

ForestMamba's reading corrects the audit's table, which listed it as
needing coordinates only.

### Decisions

The amendment's [section A11](../docs/templ-crown-audit-protocol.md#a11-decisions)
gives each decision with its options and reasons:

| Point | Decision |
| --- | --- |
| O1 Methods beyond the audit's table | add `ptrees` and AMS3D; seven methods, 21 pairs |
| O2 Ground filter setting | slope smoothing in all eight plots, with a sensitivity without 4D06 |
| O3 SegmentAnyTree route and image | its row-preserving export on a rebuilt image, run only if the image passes the parity, plumbing and pin checks of A12 item 5 |
| O4 Rows below 2 m above ground | left out of the scored rows, kept as a sensitivity |
| O5 A prediction's unlabelled rows when overlap is computed | dropped, kept as a sensitivity; the measures are lenient to merges into unlabelled trees |
| O6 Primary measure | coverage: the mean over scored trees of each tree's best overlap; recall, F1 and panoptic quality secondary |
| O7 When two methods are said to differ | as corrected by A12 item 1: one declared contrast, ForestFormer3D minus SegmentAnyTree in pooled coverage, read only if its interval excludes zero and at least 7 of the 8 plots agree in sign; every other pair is description |
| O8 Scored trees | all 195, with the 111 rooted within 12 m of the centre as a sensitivity |

### Sealed inputs

Prepared on 8 December 2026 with `prepare_templ_comparison.R STAGE=inputs`
at commit `dafbd7f`, as the amendment's section A3 declares, after the
release files were checked against the pinned list. Ground was classified by
lidR's cloth filter with slope smoothing on a copy rounded to 1 mm, lidR on
one thread. Each plot's folder holds the raw input (every released row, on a
1 mm grid, ground as class 2, `src_index` the row's place in the released
file), the normalised input (heights above that ground), the heights of
every row (`heights.csv.gz`, label-free) and a record of the run. The root's
manifest has SHA-256 `fb307b4800d949f155301181e8d6e45230fb86c45a2606d328e0fc91b3845e96`.
The run took 13 s and at most 0.39 GB of memory.

| Plot | Rows | Ground rows (share) | Rows below −1 m, not in the normalised input | Ground check: stems, median, highest, more than 0.5 m above | Largest move to the 1 mm grid (mm) | `raw.las` SHA-256 | `normalized.las` SHA-256 |
| --- | ---: | --- | ---: | --- | ---: | --- | --- |
| 4D06 | 287,776 | 123,440 (42.9%) | 20 | 24, −0.008 m, 0.000 m, 0 | 0.43 | `0f440e1f27…` | `4e9f9e966c…` |
| 4D07 | 244,967 | 115,611 (47.2%) | 5 | 28, 0.000 m, 0.000 m, 0 | 0.42 | `3005a8fa65…` | `9381dd7d92…` |
| 4D09 | 292,234 | 122,840 (42.0%) | 10 | 23, 0.000 m, 0.000 m, 0 | 0.42 | `0988e1358f…` | `e0aa5f709e…` |
| 4D11 | 375,729 | 117,289 (31.2%) | 3 | 40, 0.000 m, 0.000 m, 0 | 0.42 | `da26846c13…` | `7a2d15e4b3…` |
| 4D12 | 387,217 | 122,587 (31.7%) | 4 | 27, 0.000 m, 0.000 m, 0 | 0.42 | `74904f2f19…` | `105e671388…` |
| 4D13 | 391,263 | 122,322 (31.3%) | 4 | 29, 0.000 m, 0.000 m, 0 | 0.42 | `309f84264a…` | `62023e75df…` |
| 4D14 | 371,648 | 123,135 (33.1%) | 4 | 15, 0.000 m, 0.000 m, 0 | 0.42 | `3dacf44781…` | `155eea7304…` |
| 4D15 | 342,081 | 126,921 (37.1%) | 3 | 14, 0.000 m, 0.000 m, 0 | 0.43 | `0c95171d37…` | `dcb1d8e524…` |

- The ground check is the audit's, label-free: for each field stem, the
  lowest height above ground of any row within 0.5 m. It passes in every
  plot. The ground rows equal the audit's for the same setting in all eight
  plots; the stems counted include the felled trees' field positions, as in
  the audit.
- The triangulation gave every row a height. The normalised input leaves out
  the 53 rows that lie more than 1 m below the ground surface (none lies 80 m
  or more above it), as the benchmark's frozen-clip provider does; for the
  methods that read it these rows are unassigned, and they lie outside the
  primary substrate.
- Every input was read back: every row present, `src_index` in source order,
  coordinates within 0.36 mm of the released ones (half the grid is 0.5 mm),
  classes 0, 1 and 2 only, no extra attribute but `src_index`, and the
  coordinate system EPSG:6345. The release's nine other extra attributes were
  dropped. The full SHA-256 of each file is in the root's manifest and in
  `inputs.csv`.

### Reference bundles

Prepared with `STAGE=reference` from the sealed inputs, into a second sealed
root that no method reads (manifest SHA-256
`29203317faf4411bc5154f67f6186161488df1228649254b51601dd236f1736a`). The
audit's outputs it reads matched their pinned SHA-256, and the source-point
map, recomputed with the audit's code, matched the audit tree by tree (rows
claimed alone and shared, label points matched exactly and by nearest row)
in all eight plots.

| Plot | Scored trees (snags) | Ignored trees | Rows claimed by two labels | Rows below 2 m | Rows in the primary substrate | Labelled ones | Unlabelled canopy share in the core (audit, same setting) |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| 4D06 | 24 (0) | 0 | 0 | 145,108 | 142,668 | 48,663 | 23.5% (23.5%) |
| 4D07 | 28 (0) | 0 | 171 | 119,978 | 124,818 | 43,200 | 29.9% (29.9%) |
| 4D09 | 23 (1) | 0 | 0 | 133,639 | 158,595 | 48,317 | 33.6% (33.6%) |
| 4D11 | 39 (2) | 0 | 85 | 122,178 | 253,537 | 96,717 | 18.0% (18.0%) |
| 4D12 | 26 (1) | 0 | 121 | 126,925 | 260,171 | 103,531 | 18.9% (18.9%) |
| 4D13 | 27 (0) | 2 | 0 | 129,175 | 262,088 | 107,768 | 16.9% (16.9%) |
| 4D14 | 15 (0) | 0 | 9 | 137,932 | 233,707 | 68,777 | 35.2% (35.2%) |
| 4D15 | 13 (0) | 1 | 0 | 143,927 | 198,154 | 61,650 | 35.3% (35.3%) |
| Eight plots | 195 (4) | 3 | 386 | 1,058,862 | 1,633,738 | 578,623 | |

The scorer's inputs were then built for every plot and variant with the
reference partition itself standing in for a prediction (no method): the
primary variant scores 195 trees, ignores 3 and keeps 1,633,738 rows; the
variant keeping rows below 2 m keeps 2,692,529 (every row but the 386
claimed twice); the variant limited to trees rooted within 12 m scores 111
and ignores 87.

### Adapters

`templ_comparison_lib.R` holds one adapter for each of the seven methods and
`run_templ_comparison.R` runs them.

- **CPU methods.** Li 2012, `ptrees` and AMS3D run through their arms' own
  detector functions, sourced from their driver scripts, with the arms'
  settings; each persists its labelled cloud, which carries `src_index`. The
  receipt records the R process's peak memory during each run.
- **GPU methods.** SegmentAnyTree runs through
  the FGI-EMIT development driver's row-preserving export; ForestFormer3D and
  ForestMamba through their whole-scene drivers on a per-attempt copy of the
  model checkout; TreeisoNet through its mask driver's aligned export. Every
  container runs without a network, as the calling user, with
  `PYTHONDONTWRITEBYTECODE=1` and a 16 GB memory cap; the staged input, the
  checkpoints and the code are mounted read-only, and only the output folder
  and the workspace are writable. SegmentAnyTree gets an 8 GB `/dev/shm`
  without the host's IPC namespace, and never runs as root: if its driver
  cannot write inside the image, the rebuilt image is fixed and the parity
  runs repeated. No container sees a sealed root. TreeisoNet runs on the
  host under a memory watchdog that stops it when available memory falls
  below 4 GiB (its estimated peak of 3 GiB plus 1 GiB) and records its peak;
  no address-space limit is set.
- **Before each attempt** of every method the runner takes the lock both
  comparisons share, at its fixed path (`work/locks/mask-comparison.lock`
  under the main checkout), waiting while it is held, and then checks the
  host's available memory (16 GiB for a GPU method, 10 GiB for a CPU method);
  each receipt records every attempt's lock wait, time and exit status, the
  workspace and command of a GPU method and the peak memory of a CPU one. A
  plot that fails is recorded and the next one runs. A GPU method is re-run
  once only for a fault of the machine or the environment recognised before
  it produces output (A12 item 11); a CPU method only by hand, for a fault
  of the machine.
- **SegmentAnyTree** is refused without the shared parity record, passing
  every check and naming the image on the machine and the repository's
  checkpoint, and without this study's plumbing record for that image;
  **ForestFormer3D** without the record of its smoke run.
- **Back to the released rows.** Every output is matched to its input row by
  `src_index`, and, where the driver has its own row field, that field must
  run in input order. The output must hold every input row once, with its
  coordinates within half the grid; any other output is refused.
- **To the scorer.** `tcmp_bundle()` hands the shared scorer
  (`scripts/mask_score_lib.R`, now on this branch) exactly the arguments of
  `mask_score_plot()`: `pred`, `ref`, `scored`, `ignored` and `excluded`
  (both explicit), `unlabelled`, `classes` (one class dimension per call),
  `gate`, `share`, and the instance filter's `z` (the raw input's
  elevations), `min_points` (40) and `min_extent` (1.5 m), which the scorer
  applies before exclusion; the sensitivity sets both to 0. `tcmp_contrast()`
  runs the one declared contrast through the scorer's `mask_paired` with
  1,000 draws and seed 20261208 on the two methods' common plots, and
  `tcmp_contrast_reading()` applies its reading rule.
- **Environment.** Checked on 8 December 2026 without running anything: the
  ForestFormer3D and ForestMamba images and checkpoints and the TreeisoNet
  checkpoints and environment match their pins; the SegmentAnyTree image was
  then not on the machine, and was rebuilt for the parity check. The model
  files sit in the main checkout, outside git, which the runner names with
  `STORE=`.
- **Tests.** `tests/testthat/test-templ-comparison.R`, on synthetic clouds
  only: 22 tests and 265 expectations at this step, all passing (30 tests
  and 386 expectations once the runner's retry rule and the score stage,
  run end to end on a synthetic root, were added). Besides the ground,
  input, sealing, restoring and read-back tests and the CPU methods end to
  end, they pass every variant's bundle, in both class dimensions, through
  the shared scorer; check its instance filter (judged before exclusion), a
  scored tree without rows kept in the denominators, and the declared
  contrast through its paired comparison (eight, seven and five common
  plots, and no parity); and cover the hardened commands, the parity
  record's refusals, the memory reading, the lock's path and exclusivity,
  the peak memory, the memory watchdog, staging the parity cell as the plots
  are, and comparing partitions up to renumbering. The shared scorer's own
  tests and the Hainan Bawangling comparison's pass on this branch too.

### CPU runs

Run on 8 December 2026, at commit `3aed675` of the code, one method and plot
at a time, each attempt taking the shared lock and passing the memory gate
(no first attempt waited for either). Each output was read back and restored to
the released rows by `src_index`, one to one; the receipts and labels are in
`templ_comparison/runs/<method>/<plot>/`. Times are the method's own, from
input to labelled cloud; peak memory is the R process's, reset before each
run.

| Plot | Li 2012: time (s), peak (MiB), instances | `ptrees`: time, peak, instances | AMS3D: time, peak, instances |
| --- | --- | --- | --- |
| 4D06 | 61, 288, 60 | 4.3, 286, 635 | 146, 1,475, 300 |
| 4D07 | 31, 314, 75 | 2.8, 315, 701 | 59, 720, 379 |
| 4D09 | 99, 338, 72 | 3.8, 336, 1,059 | 180, 1,706, 456 |
| 4D11 | 132, 373, 77 | 5.2, 373, 1,258 | 326, 1,308, 207 |
| 4D12 | 117, 401, 76 | 5.3, 394, 1,534 | re-run: 594, 3,452, 205 |
| 4D13 | 99, 401, 68 | 5.4, 413, 1,483 | 455, 1,538, 262 |
| 4D14 | 127, 411, 75 | 4.8, 418, 1,273 | re-run: 404, 3,652, 817 |
| 4D15 | 90, 395, 83 | 3.9, 373, 1,099 | 204, 1,525, 707 |

- Every run completed: Li 2012 and `ptrees` on all eight plots at the
  first attempt, AMS3D on six at the first and on 4D12 and 4D14 at a
  re-run.
- **AMS3D on 4D12 and 4D14** was first stopped by the operator's guard on
  that step's memory limit (2,048 MiB for 4D12, 1,946 MiB for 4D14), at
  2,117 MiB and 1,953 MiB. The protocol's author ruled the stops a fault of
  the run's environment (A12 item 10), and each plot was re-run once under a
  guard at 5,722 MiB (the ruling's 6 GB); both completed, peaking at 3,452
  and 3,652 MiB, as the table gives. The re-runs waited 16 and 10 minutes for
  the shared lock, held by the parity check.
  The stopped attempts are kept under `runs/ams3d_stopped/`, and each
  re-run's folder holds `rerun.json` with its reason.
- **Li 2012 labels nearly every row, ground included**: in 4D06, 4D11 and
  4D15, checked by height band, every ground row, every row from 0.5 to 2 m
  and 99.3% to 99.8% of the other rows below 0.5 m belong to one of its
  instances, and 27, 4 and 34 of their instances have most of their rows
  below 2 m. Its `hmin` sets where trees may start, not which
  rows it labels, so A2's description of its masks as rows 2 m or more
  above ground was wrong; A12 item 10 corrects it with the counts over all
  eight plots (150 of its 586 instances mostly below 2 m). The primary
  substrate leaves those rows out; the instance filter, judged on all rows,
  sees them, and so does the sensitivity that keeps rows below 2 m.
- `ptrees` makes 635 to 1,534 instances per plot and labels 60% to 74% of
  the rows; AMS3D labels 49% to 67%. Most `ptrees` instances are small, and
  the instance filter will decide how many are scored.
- Times are 4 to 7 times the central estimates for Li 2012, 4 to 25 times
  for AMS3D and up to twice for `ptrees`, all of which the cost section had
  marked as extrapolated.

### GPU runs

Run on 8 December 2026 after the shared parity check passed (rebuilt image
`sha256:e6b0b5fd…`, identical on every part) and the shared ForestFormer3D
smoke run passed (0.978 of the instances matched, 135 against 134). One
container at a time under the shared lock and memory gate, each built by the
shared `mask_docker` with the parity runs' flags and run by the shared
`mask_run_command`; TreeisoNet on the host under its memory watchdog. Every
output was restored one to one to the released rows by `src_index`.

**Plumbing.** This study's plumbing run passed: SJER_046, staged as the
TEMPL plots are, gave one label per row with `src_index` intact, and its
labels were identical up to renumbering to the arm's route on all 165,324
rows whose coordinates are unique in both outputs (8 repeated rows in the
row-exact output and 20 in the merged one were left out). It took 430 s, its
container peaked at 12.0 GiB and the GPU at 1.2 GiB.

Each cell: time (s), memory (GiB: the container's peak, or TreeisoNet's peak
on the host), the GPU's peak use (GiB, including about 0.3 GiB the desktop
holds), instances:

| Plot | SegmentAnyTree | ForestFormer3D | ForestMamba | TreeisoNet |
| --- | --- | --- | --- | --- |
| 4D06 | 147, 6.2, 1.2, 107 | 64, 2.0, 4.1, 107 | 37, 2.2, 5.5, 89 | 5, 1.4, 1.0, 861 |
| 4D07 | 149, 6.2, 1.2, 117 | 58, 2.0, 3.3, 112 | 36, 2.2, 4.9, 107 | 4, 1.4, 3.1, 238 |
| 4D09 | 151, 6.2, 1.2, 115 | 63, 2.0, 3.6, 116 | 38, 2.2, 5.4, 106 | 4, 1.4, 3.1, 429 |
| 4D11 | 160, 6.3, 1.3, 132 | 76, 2.1, 3.9, 138 | 42, 2.3, 6.7, 142 | 4, 1.5, 3.1, 304 |
| 4D12 | 160, 6.3, 1.3, 118 | 78, 2.2, 4.9, 115 | 42, 2.3, 7.1, 116 | 4, 1.4, 3.1, 199 |
| 4D13 | 160, 6.3, 1.3, 117 | 80, 2.2, 4.0, 117 | 42, 2.3, 6.7, 107 | 4, 1.4, 3.1, 329 |
| 4D14 | 157, 6.3, 1.3, 107 | 77, 2.1, 5.2, 176 | 41, 2.3, 7.2, 125 | 4, 1.4, 3.1, 470 |
| 4D15 | 155, 6.3, 1.4, 116 | 71, 2.1, 4.0, 178 | 39, 2.2, 6.3, 153 | 4, 1.4, 3.1, 592 |

- Every run completed at its first attempt except TreeisoNet's. Its first
  run failed on all eight plots in about a second, at both of the runner's
  attempts, for a fault of the environment, before the method was loaded:
  its driver was run from this branch's checkout, where the TreeAIBox
  checkout it imports (`gpu/TreeAIBox`, not in git) is absent. The driver
  now runs from the main checkout, beside that checkout, after checks that
  it equals this repository's copy and that TreeAIBox is at its pinned
  commit; each plot was then run once more and completed at its first
  attempt. The failed attempts are kept under `runs/treeisonet_failed_env/`
  with their cause; 4D15's was interrupted when the runner was stopped.
- Every output holds one label for each released row once. The four methods
  given the normalised cloud leave out the 3 to 20 rows per plot that the
  height range drops, as declared; the three given the raw cloud leave out
  none.
- SegmentAnyTree's containers peaked at 6.2 to 6.3 GiB, far below the
  containers' cap of 16 GiB (`--memory 16g`). ForestMamba counted heights
  from the lowest ground return, as its arm does.
- GPU memory reserved by PyTorch, in GiB as the cost section gives it:
  ForestFormer3D 3.01 to 4.59, within the estimated band of 2.4 to 4.7 but
  above the central 2.7 to 4.2 on its largest plots; ForestMamba 3.88 to
  6.24, inside the 2.7 to 10.1 that its two estimates span. The times are
  near or under the estimates: ForestFormer3D 58 to 80 s, ForestMamba 36 to
  42 s, SegmentAnyTree 147 to 160 s, TreeisoNet 4 to 5 s.
- The GPU is sampled every 2 s, which a TreeisoNet run of 5 s can miss
  (4D06's 1.0 GiB); its PyTorch peaks are not reported by its driver.
- TreeisoNet makes many small instances (199 to 861 per plot), as on the
  NEON clips; the instance filter will decide how many are scored.

### SegmentAnyTree parity check

Declared in the amendment's A8, corrected by A12 items 5, 8 and 9, before
any rebuild, in the same words in both mask comparisons. One parity script
serves both, and the image passes on three checks only:

- (a) inside the rebuilt image, the checkpoint's SHA-256 equals the
  repository's record;
- (b) SJER_046 at native density (the first plot of the `adopted` population
  at SJER in plot-ID order, read from the sealed NEON root's
  `population.csv` without opening any result) runs twice through the arm's
  own Python entry point, `gpu/run_segmentanytree.py`, with the studies'
  container flags, each run identical to the paper's stored labels up to a
  renumbering of instances;
- (c) the stored input of FGI-EMIT plot 1001 (by rule: the development
  pilot's first plot whose stored row-exact prediction was made by the image
  the NEON arm used) runs, unchanged, through the row-exact route, and its
  labels must be identical to the stored prediction up to renumbering.

After the pass, this study's own plumbing run stages SJER_046 as the TEMPL
plots are staged (LAS 1.4 point format 6, 1 mm grid, `src_index`, its
coordinate system) and must give one label per row, `src_index` intact, and
the labels of the arm's route, up to renumbering, on every row whose
coordinates are unique in both outputs; the rows with repeated coordinates
are counted and reported. It decides whether SegmentAnyTree runs here.
SJER_046's raw clip has 4 rows that repeat another row's coordinates, and
the paper's stored output for it has 16 such rows and 12 rows more than the
clip. The runner refuses SegmentAnyTree without the parity record and the
plumbing record, and ForestFormer3D without the record of its smoke run on
SJER_046 under the same flags. Short of identity, SegmentAnyTree is not
run. The image was rebuilt and passed; see [GPU runs](#gpu-runs).

### Inputs measured before the amendment

Each method is given every row of a plot's released cloud, the 25 m disc
around the plot centre. Measured on the released files:

| Plot | Rows | First returns | Returns per m², core | First returns per m², core | Returns per m², whole disc | Occupied 0.1 m voxels | Occupied 0.2 m voxels | Most 0.2 m voxels in a 16 m disc | Rows sharing coordinates at 1 mm | Raw or normalised input, LAS (MB) | SegmentAnyTree input, PLY (MB) | ForestFormer3D or ForestMamba staging (MB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4D06 | 287,776 | 84,440 | 148.2 | 43.8 | 146.6 | 264,964 | 192,776 | 83,988 | 0 | 9.8 | 6.9 | 8.1 |
| 4D07 | 244,967 | 56,276 | 124.3 | 24.8 | 124.8 | 227,170 | 168,436 | 73,003 | 0 | 8.3 | 5.9 | 6.9 |
| 4D09 | 292,234 | 81,476 | 142.0 | 42.3 | 148.8 | 268,715 | 197,539 | 83,557 | 0 | 9.9 | 7.0 | 8.2 |
| 4D11 | 375,729 | 116,053 | 190.2 | 57.7 | 191.4 | 346,404 | 261,510 | 108,922 | 0 | 12.8 | 9.0 | 10.5 |
| 4D12 | 387,217 | 115,855 | 194.2 | 60.1 | 197.2 | 355,493 | 263,335 | 112,327 | 0 | 13.2 | 9.3 | 10.8 |
| 4D13 | 391,263 | 113,757 | 204.2 | 60.7 | 199.3 | 362,198 | 271,297 | 116,189 | 0 | 13.3 | 9.4 | 11.0 |
| 4D14 | 371,648 | 113,650 | 185.9 | 57.5 | 189.3 | 345,157 | 259,770 | 118,024 | 0 | 12.6 | 8.9 | 10.4 |
| 4D15 | 342,081 | 117,430 | 176.2 | 60.5 | 174.2 | 314,645 | 232,389 | 105,625 | 0 | 11.6 | 8.2 | 9.6 |
| Eight plots | 2,692,915 | 798,937 | | | | | | | 0 | 91.6 | 64.6 | 75.4 |
| 4D08, not admitted, not run | 258,802 | 58,880 | 127.5 | 29.3 | 131.8 | 239,443 | 179,004 | 78,654 | 0 | 8.8 | 6.2 | 7.2 |

- The core densities are the audit's, which these counts reproduce; the
  whole-disc density divides all rows by the disc's 1,963.5 m².
- The voxel counts are the cells of a 0.1 m or 0.2 m grid that hold at
  least one row. SegmentAnyTree, ForestFormer3D and ForestMamba work on a
  0.2 m grid, and TreeisoNet's masks on a 0.1 m grid. ForestFormer3D and
  ForestMamba process the scene in cylinders of 16 m radius; the "most
  voxels in a 16 m disc" column is the largest count over disc centres on a
  2 m grid.
- No two rows of any plot share coordinates once rounded to the 1 mm grid
  that the inputs are written on.
- File sizes are uncompressed: a LAS record of 34 bytes (point format 6 and
  a 4-byte row index), a PLY of three 8-byte coordinates and the
  ForestFormer3D staging arrays of 28 bytes per row. Compressed LAZ files
  would be smaller. Every input is small; none needs special handling.
- The clouds carry return numbers (up to 10) and classes 0 and 1 only; no
  ground class.

### Cost estimates

None of the methods was run. Each estimate scales the benchmark's own
records of the same method to these clouds:

- **Records used.** For ForestFormer3D and ForestMamba, the run receipts of
  all 106 native-density NEON clips (time, peak GPU memory allocated and
  reserved by PyTorch, peak host memory of the driver process). For
  ForestFormer3D and SegmentAnyTree, the ten plots of the FGI-EMIT
  development run, dense scans of 1.6 to 4.0 million points on plots of
  1,256 to 2,827 m². For TreeisoNet,
  Li 2012, `ptrees` and AMS3D, the nine plots of the
  [compute-cost study](compute-cost-results.md). The NEON and FGI-EMIT
  clouds were read to count the same voxels.
- **Scaling.** A straight line through the logarithms: time against
  occupied 0.2 m voxels (0.1 m for TreeisoNet), GPU memory against the most
  0.2 m voxels in a 16 m disc, host memory and the classical methods' time
  against rows. The band given is twice the residual standard deviation on
  either side, on the logarithmic scale.
- **How far it reaches.** For ForestFormer3D the TEMPL values lie inside
  the records' range, between the NEON clips and the FGI-EMIT plots, and the
  fit is tight (residual factor 1.04 for GPU memory, 1.2 for time). The
  FGI-EMIT plot whose cylinder count is nearest TEMPL's, plot 1019 with
  71,892 voxels, took 223 s and 1.7 GiB allocated. For SegmentAnyTree the
  FGI-EMIT plots bracket TEMPL's voxel counts at their low end, and its time
  there hardly varies (97 to 182 s). Every other estimate extrapolates
  beyond the largest record, by 2.2 times in rows for the classical methods,
  2.2 times in 0.1 m voxels for TreeisoNet and 3.6 times in cylinder voxels
  for ForestMamba; those bands understate the uncertainty.

#### Time per plot

Central estimates in seconds, from start to export, model loading and
container start included for the learned methods; detection only for the
classical methods:

| Method | 4D06 | 4D07 | 4D09 | 4D11 | 4D12 | 4D13 | 4D14 | 4D15 | Eight plots (band) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| ForestFormer3D | 142 | 125 | 145 | 189 | 191 | 196 | 188 | 169 | 1,346 (925 to 1,958) |
| ForestMamba, own NEON fit | 64 | 60 | 65 | 75 | 75 | 76 | 75 | 71 | 560 (460 to 682) |
| ForestMamba, 0.62 × ForestFormer3D | 88 | 78 | 90 | 118 | 119 | 122 | 117 | 105 | 837 (721 to 898) |
| SegmentAnyTree, row-preserving export | 132 | 131 | 132 | 134 | 134 | 134 | 134 | 133 | 1,065 (710 to 1,598) |
| TreeisoNet | 9 | 9 | 9 | 10 | 10 | 10 | 10 | 10 | 76 (69 to 85) |
| Li 2012 | 10 | 7 | 10 | 17 | 18 | 18 | 16 | 14 | 109 (50 to 235) |
| `ptrees` | 2 | 2 | 2 | 3 | 3 | 3 | 3 | 3 | 21 (14 to 31) |
| AMS3D | 16 | 13 | 16 | 23 | 24 | 24 | 22 | 20 | 159 (15 to 1,731) |

- ForestMamba took 0.54 to 0.67 times ForestFormer3D's time on the same
  NEON clips (median 0.62); the second row applies that ratio.
- SegmentAnyTree through the benchmark's own NEON driver, whose upstream
  merge the amendment does not use, took 250 to 445 s per NEON clip; it
  would add that merge to the times above.
- TreeisoNet's estimate rests on records between 6 and 9 s and a flat fit;
  10 to 60 s per plot is a fairer range.
- Li 2012's time grew with the square of the rows on NEON. Its cost depends
  on the rows of each tree, which here are several times the NEON clips',
  so its time may exceed the band; seconds to minutes per plot.
- AMS3D's records vary from 0.7 to 51 s on NEON clips of similar size; its
  band is wide and its growth with density is not known. The amendment caps
  every CPU method at 7,200 s per plot.

#### Memory per plot

In GiB (1,024 MiB), as the records give MiB:

| Method | Host memory | GPU memory allocated by PyTorch | GPU memory reserved by PyTorch | GPU memory on the device above idle |
| --- | --- | --- | --- | --- |
| ForestFormer3D | about 3.0 (driver process) | 2.1 to 3.2 (band 1.9 to 3.5) | 2.7 to 4.2 (band 2.4 to 4.7) | about 3.3 to 4.8: reserved plus about 0.6, as on NEON |
| ForestMamba | about 2.8 (driver process) | 1.1 to 2.4 | 2.7 to 10.1, not established | about 3.4 to 10.8: reserved plus about 0.7, as on NEON |
| SegmentAnyTree | 2.8 to 3.2 for the model process on FGI-EMIT; the container's total is not in the records | 0.4 to 0.6 | 0.3 to 0.7 | about 0.85, as on NEON |
| TreeisoNet | 1.25 on NEON | not recorded | not recorded | 2.8 on every NEON clip; its configuration names 4 GB cards |
| Li 2012, `ptrees`, AMS3D | 0.25 to 0.6 on NEON; under 2 expected | | | |

- ForestFormer3D's GPU ranges interpolate within the records: the NEON
  clips hold 8,653 to 33,212 voxels in their fullest 16 m disc and the
  FGI-EMIT plots 71,892 to 396,498; TEMPL's 73,003 to 118,024 lie between.
- ForestMamba's reserved memory grew faster than linearly on NEON (slope
  1.25 on the log scale), so its own fit gives 5.5 to 10.1 GiB; applying its
  NEON ratio to ForestFormer3D (1.0 to 1.4 times the reserved memory) gives
  2.7 to 5.9 GiB. Which holds is not known until it runs. Its allocated
  memory is 1.1 to 1.5 GiB by its own fit and 1.4 to 2.4 GiB by the ratio.
- SegmentAnyTree's container runs outside the timed process, so the cost
  study could not see its total host memory; the amendment caps the
  container at 16 GB when it is started.

### What a GPU phase needs

- **Methods.** SegmentAnyTree, ForestFormer3D, TreeisoNet and
  ForestMamba.
- **Environments.** The `ff3d-sm120` and `forestmamba-sm120` images on the
  machine carry the image IDs of the benchmark's runs
  (`sha256:fd60f5cd…` and `sha256:5de76a1c…`). TreeisoNet runs in the
  benchmark's Python environment (`gpu/.venv`), which is present. The
  SegmentAnyTree image `sat-sm120-test` and its MinkowskiEngine base are no
  longer on the machine and must be rebuilt from `gpu/minkowski-sm120` and
  `gpu/segmentanytree-sm120`; the build time was not measured, and the
  rebuilt image is not the paper's image byte for byte. SegmentAnyTree runs
  only if the rebuilt image passes the parity check above; the rebuild and
  the check are done once, for this study and the Hainan Bawangling
  comparison.
- **Time.** About 40 to 80 minutes of GPU work for the four methods on the
  eight plots, one container at a time: ForestFormer3D 15 to 33 minutes,
  SegmentAnyTree 12 to 27, ForestMamba 8 to 15, TreeisoNet 1 to 8. Add the
  SegmentAnyTree rebuild and the parity check: about 15 minutes for the two
  runs of SJER_046 through the arm's route (419 s for one run in the
  compute-cost study), a few minutes for the plumbing run, and about 2
  minutes for FGI-EMIT plot 1001 (110 s in the pilot).
- **GPU memory.** At most about 4.8 GiB for ForestFormer3D, up to about
  10.8 GiB for ForestMamba by the less favourable estimate, about 0.85 GiB
  for SegmentAnyTree and about 2.8 GiB for TreeisoNet. On 8 December 2026
  another service held 28,620 of the GPU's 32,607 MiB, leaving 3,987 MiB:
  too little for ForestFormer3D and ForestMamba. The GPU runs will be made
  with that service stopped, which the repository owner has allowed.
- **Host memory.** One container at a time, each capped at 16 GB when
  started, after the runner has found 16 GiB available; the CPU methods in
  one R process.
- **CPU phase.** The audit's whole run, four ground settings on nine
  plots included, took under two minutes; Li 2012 and `ptrees` should take
  minutes, and AMS3D under an hour in the worst case.

### Audit outputs the comparison reads

Pinned for the amendment's first check; they live in the audit's job
directory (`templ_audit/`):

| File | SHA-256 |
| --- | --- |
| `trees.csv` | `6d35fe3531344db96e37ed5d0c402e766aed4ba1913f730494c37d40c9e2170e` |
| `plots.csv` | `a5102cd1ec4dca1ca4f2b0775080a27f52afc492b9af6c78b5f7907504d7331e` |
| `shared_pairs.csv` | `fa60d8cb4b43c360e0598d656675f7b9b56245a9a4011007f34426aa8111497d` |
| `ground_settings.csv` | `7a7dfabb5fc29f1800b8ba514e113defed2710e6d683956439b2836ce86335e1` |
| `rings.csv` | `01cf58b6c6ee53d961ded30ed91ec5fee7152e1e9133b7589d8bb15deb22ca73` |
| `inventory_join.csv` | `a26d1e562be8ba632dc84357c9bf738d57a682755fc829e8d6a9dfdd2f2d2391` |
| `audit.json` | `05633f446442dace793fed5378a4a879e9931ae20627fdbe90cd9e4f6de7586e` |

### How the measurements were made

The measurement and fitting scripts are kept with their outputs in the
comparison's job directory (`templ_mask_comparison/tools` and `costs`), not
in the repository: they run no method and the comparison does not depend on
them. They read the nine released clouds, the 106 sealed NEON native clips
named by the ForestFormer3D receipts and the ten FGI-EMIT development
inputs, all read-only, with lidR on one thread in one R process (peak
resident memory 0.7 GiB, 73 s). They count rows, first returns, occupied
voxels and repeated coordinates, read the existing run receipts and the
compute-cost records, and fit the lines above.
