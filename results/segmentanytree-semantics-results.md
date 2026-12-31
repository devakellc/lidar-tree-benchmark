# SegmentAnyTree's semantic labels on thinned clouds

The [instance audit](instance-audit-results.md) read SegmentAnyTree's collapse
on sparse clouds as a failure of its instance grouping and not of its learned
semantics, because its semantic head keeps labelling 70 to 89% of the core
points as tree. A stable or rising tree share does not show that the labels
are right. This study checks the labels against the terrain model and NEON's
ground class on NEON, and against manual point labels on FGI-EMIT, and asks
whether SegmentAnyTree's background-removal step changes its instances.

The study is post hoc: it was added in December 2026, after the paper's
tables were fixed and its archive was deposited, in answer to a review of the
draft, and it reads stored outputs only. Its outputs, under
`work/paper_runs_checks/sat_semantics/`, are not in the archive.

## Summary

- **Both stages degrade, and grouping degrades more.** On FGI-EMIT the share
  of true non-tree points labelled non-tree falls from 0.970 at 11.3
  pulses/m² to 0.783 at 1.5 and 0.334 at 0.7, and the precision of the tree
  label from 0.965 to 0.790 and 0.554. Over the same levels the share of the
  correctly labelled tree points that are grouped into an instance falls from
  0.925 to 0.432 and 0.119.
- **Trees are lost at grouping, because true tree points are still labelled
  tree.** The share of true tree points labelled tree is 0.984 to 1.000 at
  every FGI-EMIT level. Whether the label errors near the ground feed the
  grouping failure was not tested.
- **The rising tree share is mostly ground labelled as tree.** On NEON the
  tree share rises from 0.721 at native density to 0.893 at 0.6 pulses/m².
  Over the same range the share of NEON ground-class points labelled tree
  rises from 0.034 to 0.590, and of points below 0.5 m from 0.043 to 0.616.
  Ground-class points labelled tree make up 0.007 of the core points at native
  density and 0.147 at 0.6 pulses/m²: 0.14 of the rise of 0.17. On
  FGI-EMIT the labelled tree share rises from 0.462 to 0.817 between 11.3 and
  0.7 pulses/m², while the true share stays at 0.45.
- **On NEON the near-ground labels are probable errors, not verified ones.**
  NEON has no point labels. At ABBY they are frequent at native density
  already: 0.260 of the core points below 0.5 m and 0.251 of the ground-class
  points are labelled tree. At the three California sites the shares are at
  most 0.002 at native density.
- **Reading the instance labels before or after the background step makes no
  difference to the development cells.** In all 60 FGI-EMIT cells no row
  changes its instance label, and the instances number 819, 584, 519, 459,
  254 and 58 per level, before and after.

## Design

**NEON.** The 106 plots of the `adopted` population, at native density and
five thinned levels, named by their five-site median first-return density in
the plot cores: 9.8 (native), 4.4, 2.2, 1.8 (the QL2 level), 1.1 and 0.6
pulses/m², from all-return targets of 8, 4, 3.2, 2 and 1 points/m². The
paper runs' stored clouds, `<job>/neon/<site>/segmentanytree_instances/`,
give each point's semantic label (`PredSemantic` 1 = tree) and instance
(`PredInstance` above zero = grouped); the 1.8 level comes from the QL2 job
directory and its own frozen root. Only points in the nominal plot core
(±20 m tower, ±10 m distributed) count. Each frozen clip is read through its
sealed root, which checks every file against its SHA-256. Height is elevation
minus the clip's 1 m terrain model (bilinear). The class comes from the
point's row in the clip's raw cloud: the instance clouds hold the clip
coordinates truncated to the millimetre, so the join accepts rows up to 1 mm
higher on each axis. Every core point found its row and one class.

**FGI-EMIT.** The ten development plots at native density (1,309 pulses/m²,
median) and the five levels of the [thinning study](fgiemit-thinning-results.md):
11.3, 5.4, 2.9, 1.5 and 0.7 pulses/m². The model's labels
(`semantic_result_0.ply`, `preds` 1 = tree) are set against the manual labels
(`reference.laz`, class 1 = tree, classes 0, 2, 3 and 4 non-tree) row by row.
In all 60 cells the row counts are equal, `reference.laz` and
`predictions.laz` have identical coordinates, and the PLY rows equal the
reference rows' local coordinates as 32-bit floats. A point is grouped when
`predictions.laz` gives it an instance; every grouped point is labelled tree.

**Background step.** SegmentAnyTree has a step that removes the points without
an instance and writes the rest to `result_0.ply`. The benchmark reads the
instance labels before it on FGI-EMIT (`predictions.laz`, the row-exact
export) and after it on NEON. A row's label after the step is the label
`result_0.ply` holds at the row's coordinates, or none.

**Pooling, intervals and parity.** Every share is a ratio of counts summed over
plots. Intervals are the 2.5 and 97.5 percentiles over 1,000 plot resamples
(seed 20261002), within site on NEON and over the ten plots on FGI-EMIT; the
per-site values have none. Before writing any result the script reproduces
what it builds on (`checks.txt`, 26 checks, all passed): the core, tree,
grouped and grouped-tree counts of all 530 NEON cells of the instance audit,
its pooled tree and grouped shares, and FGI-EMIT's trees with points (841,
822, 809, 782, 722 and 654) and median densities.

## NEON, five sites

Shares of the core points labelled tree (`PredSemantic` 1), by height above
the terrain model and NEON class, and shares of the tree-labelled points
(`neon_pooled.csv`).

| Pulses/m² | Tree share | Below 0.5 m, labelled tree | Ground class, labelled tree | At least 2 m, labelled tree | Tree points below 0.5 m | Tree points grouped |
| --- | --- | --- | --- | --- | --- | --- |
| 9.8 | 0.721 [0.693, 0.749] | 0.043 [0.032, 0.056] | 0.034 [0.025, 0.044] | 0.980 [0.974, 0.984] | 0.014 [0.011, 0.018] | 0.857 [0.839, 0.874] |
| 4.4 | 0.704 [0.674, 0.733] | 0.091 [0.073, 0.110] | 0.076 [0.060, 0.092] | 0.986 [0.983, 0.989] | 0.035 [0.030, 0.041] | 0.759 [0.739, 0.780] |
| 2.2 | 0.738 [0.708, 0.766] | 0.169 [0.138, 0.200] | 0.145 [0.118, 0.172] | 0.995 [0.993, 0.996] | 0.063 [0.055, 0.071] | 0.544 [0.516, 0.574] |
| 1.8 | 0.754 [0.723, 0.783] | 0.205 [0.168, 0.241] | 0.179 [0.146, 0.210] | 0.997 [0.996, 0.998] | 0.075 [0.066, 0.084] | 0.449 [0.419, 0.482] |
| 1.1 | 0.798 [0.767, 0.824] | 0.319 [0.270, 0.367] | 0.290 [0.244, 0.337] | 0.999 [0.999, 1.000] | 0.110 [0.098, 0.122] | 0.230 [0.208, 0.255] |
| 0.6 | 0.893 [0.867, 0.914] | 0.616 [0.554, 0.673] | 0.590 [0.526, 0.650] | 1.000 [1.000, 1.000] | 0.188 [0.171, 0.205] | 0.052 [0.046, 0.058] |

Points at least 2 m up are labelled tree almost without exception, and more so
as the cloud thins. Near the ground the tree label spreads with each step down
the ladder. The share of tree points grouped falls by 0.805 between native
density and 0.6 pulses/m², more than any of the label shares changes.

The tree share split by where the tree-labelled points lie (shares of all
core points):

| Pulses/m² | Tree share | Ground-class points labelled tree | Points below 0.5 m labelled tree |
| --- | --- | --- | --- |
| 9.8 | 0.721 [0.693, 0.749] | 0.007 [0.006, 0.009] | 0.010 [0.008, 0.013] |
| 4.4 | 0.704 [0.674, 0.733] | 0.019 [0.016, 0.022] | 0.025 [0.021, 0.029] |
| 2.2 | 0.738 [0.708, 0.766] | 0.036 [0.032, 0.041] | 0.046 [0.040, 0.053] |
| 1.8 | 0.754 [0.723, 0.783] | 0.045 [0.039, 0.050] | 0.056 [0.049, 0.064] |
| 1.1 | 0.798 [0.767, 0.824] | 0.072 [0.063, 0.082] | 0.088 [0.077, 0.098] |
| 0.6 | 0.893 [0.867, 0.914] | 0.147 [0.133, 0.160] | 0.168 [0.153, 0.182] |

Without the ground-class points labelled tree the tree share would be 0.714
at native density and 0.746 at 0.6 pulses/m², against 0.721 and 0.893.

## NEON, by site

Share of the core points below 0.5 m labelled tree (`neon_sites.csv`):

| Site | 9.8 | 4.4 | 2.2 | 1.8 | 1.1 | 0.6 |
| --- | --- | --- | --- | --- | --- | --- |
| SJER | 0.000 | 0.006 | 0.033 | 0.051 | 0.114 | 0.416 |
| SOAP | 0.002 | 0.017 | 0.065 | 0.103 | 0.263 | 0.606 |
| TEAK | 0.001 | 0.005 | 0.024 | 0.036 | 0.095 | 0.432 |
| WREF | 0.059 | 0.176 | 0.346 | 0.417 | 0.615 | 0.877 |
| ABBY | 0.260 | 0.434 | 0.657 | 0.719 | 0.810 | 0.970 |

Share of the tree-labelled core points grouped into an instance:

| Site | 9.8 | 4.4 | 2.2 | 1.8 | 1.1 | 0.6 |
| --- | --- | --- | --- | --- | --- | --- |
| SJER | 0.933 | 0.852 | 0.673 | 0.544 | 0.282 | 0.055 |
| SOAP | 0.903 | 0.783 | 0.521 | 0.421 | 0.204 | 0.038 |
| TEAK | 0.957 | 0.863 | 0.568 | 0.449 | 0.198 | 0.040 |
| WREF | 0.802 | 0.700 | 0.458 | 0.363 | 0.166 | 0.046 |
| ABBY | 0.865 | 0.792 | 0.652 | 0.571 | 0.338 | 0.072 |

The near-ground share is highest at the two Washington sites at every level;
the share of ground-class points labelled tree is within 0.012 of it at every
site and level (`neon_sites.csv`). Grouping fails at all five sites, also at
the California sites, where the near-ground share stays below 0.07 down to
2.2 pulses/m².

## FGI-EMIT, pooled over the ten development plots (`fgi_pooled.csv`)

| Pulses/m² | True tree labelled tree | True non-tree labelled non-tree | Precision of tree | IoU of tree | Correct tree points grouped | Labelled tree share | True tree share |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1,309 | 0.984 [0.976, 0.990] | 0.980 [0.953, 0.992] | 0.982 [0.961, 0.994] | 0.966 [0.942, 0.982] | 0.998 [0.997, 0.999] | 0.526 [0.385, 0.661] | 0.524 [0.381, 0.664] |
| 11.3 | 0.985 [0.973, 0.993] | 0.970 [0.933, 0.989] | 0.965 [0.928, 0.985] | 0.950 [0.905, 0.976] | 0.925 [0.891, 0.962] | 0.462 [0.330, 0.605] | 0.453 [0.320, 0.597] |
| 5.4 | 0.990 [0.982, 0.995] | 0.947 [0.893, 0.976] | 0.939 [0.895, 0.967] | 0.930 [0.882, 0.960] | 0.891 [0.865, 0.916] | 0.477 [0.338, 0.623] | 0.453 [0.318, 0.597] |
| 2.9 | 0.995 [0.993, 0.997] | 0.907 [0.831, 0.952] | 0.898 [0.848, 0.935] | 0.894 [0.845, 0.930] | 0.764 [0.732, 0.798] | 0.501 [0.356, 0.651] | 0.453 [0.319, 0.597] |
| 1.5 | 0.999 [0.998, 1.000] | 0.783 [0.671, 0.857] | 0.790 [0.725, 0.840] | 0.789 [0.724, 0.840] | 0.432 [0.393, 0.460] | 0.568 [0.417, 0.721] | 0.449 [0.313, 0.593] |
| 0.7 | 1.000 [1.000, 1.000] | 0.334 [0.232, 0.413] | 0.554 [0.434, 0.671] | 0.554 [0.434, 0.671] | 0.119 [0.091, 0.148] | 0.817 [0.729, 0.898] | 0.453 [0.320, 0.595] |

The semantic head keeps the tree points and adds non-tree points to them as
the cloud thins. At 0.7 pulses/m² two thirds of the non-tree points are
labelled tree. The grouping stage, given tree points that are correctly
labelled, drops most of them below 2 pulses/m².

## Background step

FGI-EMIT development cells, instance labels before the step
(`predictions.laz`) and after it (`result_0.ply`), summed over the ten plots
(`background.csv`):

| Pulses/m² | Cells without a changed row | Rows | Rows changed | Instances before | Instances after |
| --- | --- | --- | --- | --- | --- |
| 1,309 | 10 of 10 | 32,445,937 | 0 | 819 | 819 |
| 11.3 | 10 of 10 | 274,610 | 0 | 584 | 584 |
| 5.4 | 10 of 10 | 131,704 | 0 | 519 | 519 |
| 2.9 | 10 of 10 | 70,030 | 0 | 459 | 459 |
| 1.5 | 10 of 10 | 36,436 | 0 | 254 | 254 |
| 0.7 | 10 of 10 | 16,807 | 0 | 58 | 58 |

No coordinates carry two labels after the step, and every point of
`result_0.ply` is a row of the cloud. For NEON one earlier record exists:
`work/hainan_mask_comparison/hainan/comparison/sat_plumbing.json`, for plot
SJER_046 at native density. It records 165,332 rows, of which 165,324 were
compared; 8 repeated rows in the row-exact route and 20 in the merged route;
no unmatched row; and `identical` and `pass` as true.

## Limits

- NEON has no point labels. Its ground class is itself an automated
  classification, and the terrain model of each thinned clip is built from
  that clip's own ground points. Near-ground tree labels on NEON are
  therefore probable errors, not verified ones.
- Whether the errors near the ground feed the grouping failure was not
  tested. That needs the grouping run again on corrected labels.
- FGI-EMIT is ten plots of one dataset; the plots differ widely in how much
  of the cloud is tree, which widens the intervals of the shares. Plot by
  plot, the share of non-tree points labelled non-tree ranges from 0.135 to
  0.494 at 0.7 pulses/m² (`fgi_cells.csv`).
- Both datasets were thinned by returns. SegmentAnyTree groups more of its
  tree points with whole pulses ([pulse thinning](pulse-thinning-results.md)).
- The 1.8 level has no published audit value to check against; its plots and
  clips are checked against its own sealed root.
- The background step was compared on the FGI-EMIT development cells only.
  On NEON one plot was compared before this study.
- Intervals reflect the sampling of plots, not the thinning seed.

## Reproduce

```sh
CLAUDE_JOB_DIR=$(pwd)/work/paper_runs Rscript scripts/sat_semantics.R CORES=4
```

The defaults are siblings of the job directory (`QL2=work/paper_runs_ql2`,
`ROOT=work/external/fgiemit`, `THIN=work/fgiemit-thinning`,
`OUT=work/paper_runs_checks/sat_semantics`); FGI-EMIT is licensed CC BY-NC-SA
4.0 and is not redistributed. The run took under 3 minutes with four
processes; a native FGI-EMIT cell needs about 1.4 GB of memory.
