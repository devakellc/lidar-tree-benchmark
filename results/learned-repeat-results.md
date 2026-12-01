# Repeat runs of ForestFormer3D and TreeisoNet

Each cell of the paper's learned detectors was inferred once. ForestFormer3D
seeds its queries by farthest-point sampling from a random start and its
sparse-convolution kernels are outside PyTorch's deterministic control, so its
runs are not expected to repeat bit for bit. ForestMamba, a fork of its code,
moved by up to 0.007 pooled F1 between two runs (Section S23 of the
supplement), but ForestFormer3D's own run-to-run variation, and TreeisoNet's,
were not measured, and the density routing's GPU pick above the QL2 floor
leads ForestFormer3D by margins of that size. This study runs both detectors a
second time at native density and at the sparsest level, 0.6 pulses/m², with
the paper's image, checkpoints, settings, clips and population, and compares
the two runs. It was added after the paper's tables were fixed, in answer to
the pre-submission review, and none of the paper's tables changes.

## Summary

- **ForestFormer3D does not repeat cell by cell, and its pooled scores barely
  move.** The second run gives the first run's counts in 18% of the 106 cells
  at native density and in 15% at 0.6 pulses/m². Pooled over the five sites
  its F1 is 0.493 against 0.498 at native density (−0.006) and 0.422 against
  0.421 at 0.6 pulses/m² (+0.002).
- **No five-site reading changes.** Every five-site contrast with the other
  seven detectors run at every density moves by those amounts and keeps its
  reading at both levels. ForestFormer3D's loss from native density to
  0.6 pulses/m² is 0.070 [0.053, 0.089] in the repeat against 0.078
  [0.060, 0.097].
- **Sites and regions move more.** F1 changes by up to 0.018 at a site (SOAP,
  native density) and by 0.010 in California and 0.004 in Washington at native
  density. Six of the 112 contrasts over the eight scopes change reading, each
  by one step between clear, narrow and level.
- **TreeisoNet repeats exactly.** All 212 cells give the first run's counts,
  so its scores have no run-to-run variation at these settings.
- **The routing's pick above 8 pulses/m² holds; its margin is of the size of
  the variation.** On the 35 California cells of the QL1-or-denser band, all
  at native density, SegmentAnyTree leads ForestFormer3D by 0.009
  [−0.028, +0.043] F1 in the first run and by 0.017 [−0.021, +0.051] with the
  repeat: ForestFormer3D's own F1 on those cells moved by 0.008. The pick
  does not change, and neither margin excludes zero.

## Design

- **Runs.** The repeat ran on 30 November and 1 December 2026 into its own
  job directory, `paper_runs_repeat1`, on the sealed canonical root, for the
  106 plots of the adopted population at native density and at 1 point/m²
  (0.6 pulses/m²): 212 cells per detector. ForestFormer3D ran in the paper's
  image (`ff3d-sm120`, the same image ID) with the same checkpoint (SHA-256
  `01037a64…`), upstream revision and local patch, and the same driver, export
  and sweep code; the runner library differs from the paper run's by a later
  TreeisoNet batching path that ForestFormer3D does not use and, for the 102
  native cells of the paper's first pass (all but ABBY_074 to ABBY_077), by
  running containers without a network. TreeisoNet ran with the paper's
  checkpoints, 0.8 × 0.8 × 2.0 m voxel, confidence 0.22 and code, except that
  its sweep driver now checks the requested rungs against the root's own; its
  212 detection files are byte-identical to the paper run's. Other GPU jobs
  shared the card during the repeat, which changes timing, not results.
- **Comparison.** The analysis reads the paper's first run and the repeat
  from their job directories, on the same cells, and replaces the first run's
  rows of one detector at a time by the repeat's, the other detectors and the
  plot resamples (1,000 draws, plots resampled within site, seed 20261002)
  fixed. It reports each run's pooled scores, the share of cells whose counts
  (core detections, matched stems, matched core detections) repeat, every
  contrast with the other seven detectors run at every density in every scope
  (five sites, two regions, five sites singly), and each detector's change
  from native density. It also recomputes the density routing's GPU pick in
  the QL1-or-denser band, whose cells are all at native density, with the
  repeat in place of the first run, on the routing's own plot resamples; the
  script stops unless the first run reproduces the routing's pick, scores,
  margin and margin interval. As in the paper, a contrast is level when
  its 95% interval includes zero, narrow when it excludes zero but ends within
  0.01 of it, and clear otherwise.

## Pooled scores

Five sites, 106 plots, 2,525 stems, nominal plot cores, 4 m match radius:

| Detector | Run | Level | Cells with the first run's counts | Recall | Precision | F1 |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| ForestFormer3D | first | native (9.8) | 100% | 0.621 | 0.416 | 0.498 |
| ForestFormer3D | repeat | native (9.8) | 18% | 0.616 | 0.410 | 0.493 |
| ForestFormer3D | first | 0.6 pulses/m² | 100% | 0.451 | 0.394 | 0.421 |
| ForestFormer3D | repeat | 0.6 pulses/m² | 15% | 0.455 | 0.394 | 0.422 |
| TreeisoNet | first | native (9.8) | 100% | 0.514 | 0.394 | 0.446 |
| TreeisoNet | repeat | native (9.8) | 100% | 0.514 | 0.394 | 0.446 |
| TreeisoNet | first | 0.6 pulses/m² | 100% | 0.454 | 0.426 | 0.440 |
| TreeisoNet | repeat | 0.6 pulses/m² | 100% | 0.454 | 0.426 | 0.440 |

ForestFormer3D's cells differ by a few detections (by none or one in 69 of the
106 cells at native density and in 67 at 0.6 pulses/m², by up to eight in a
cell), and over 106 plots the differences largely cancel. ForestMamba, run twice
the same way, repeated 21% and 14% of its cells and moved by −0.005 and +0.007
pooled F1 ([ForestMamba
benchmark](forestmamba-results.md#run-to-run-variation)).

## Contrasts with the other detectors

ForestFormer3D minus each detector, five sites, with the first run and with
the repeat on the same plot resamples:

| ForestFormer3D minus | Level | First run | Repeat |
| --- | --- | --- | --- |
| SegmentAnyTree | native | +0.004 [−0.015, +0.023] | −0.002 [−0.021, +0.018] |
| TreeisoNet | native | +0.052 [+0.032, +0.073] | +0.046 [+0.026, +0.068] |
| CHM-VWF | native | +0.048 [+0.028, +0.069] | +0.042 [+0.022, +0.064] |
| `multichm` | native | +0.042 [+0.026, +0.056] | +0.037 [+0.023, +0.050] |
| `lmfauto` | native | +0.112 [+0.080, +0.142] | +0.106 [+0.075, +0.135] |
| `ptrees` | native | +0.167 [+0.138, +0.195] | +0.162 [+0.134, +0.187] |
| AMS3D | native | +0.258 [+0.235, +0.281] | +0.252 [+0.231, +0.276] |
| SegmentAnyTree | 0.6 | +0.293 [+0.265, +0.316] | +0.294 [+0.267, +0.318] |
| TreeisoNet | 0.6 | −0.019 [−0.040, +0.004] | −0.017 [−0.040, +0.007] |
| CHM-VWF | 0.6 | +0.047 [+0.022, +0.069] | +0.049 [+0.024, +0.072] |
| `multichm` | 0.6 | −0.013 [−0.032, +0.003] | −0.011 [−0.031, +0.007] |
| `lmfauto` | 0.6 | +0.152 [+0.114, +0.183] | +0.154 [+0.113, +0.187] |
| `ptrees` | 0.6 | +0.150 [+0.125, +0.174] | +0.151 [+0.125, +0.176] |
| AMS3D | 0.6 | −0.016 [−0.040, +0.009] | −0.014 [−0.040, +0.011] |
| its own F1 at native density | 0.6 | −0.078 [−0.097, −0.060] | −0.070 [−0.089, −0.053] |

The other detectors are fixed, so within a scope and level every contrast
moves by ForestFormer3D's own change of F1:

| Scope | Native density | 0.6 pulses/m² | Contrasts that change reading |
| --- | ---: | ---: | --- |
| Five sites | −0.006 | +0.002 | none |
| California | −0.010 | +0.000 | `multichm` at native density, narrow to level |
| Washington | −0.004 | +0.002 | none |
| SJER | +0.011 | −0.013 | none |
| SOAP | −0.018 | +0.008 | TreeisoNet at native density, clear to narrow |
| TEAK | −0.009 | +0.001 | `multichm` at native density, clear to narrow |
| WREF | −0.009 | −0.001 | `multichm` at native density and TreeisoNet at 0.6, clear to narrow |
| ABBY | +0.002 | +0.007 | TreeisoNet at native density, narrow to level |

Six of the 112 contrasts (seven detectors, eight scopes, two levels) change
reading, all between neighbouring readings and none across zero. Site and
region contrasts that end within about 0.02 of zero, and at SJER and SOAP
within 0.03 (interval ends there moved by 0.030 and 0.026), are therefore
within ForestFormer3D's run-to-run variation; the five-site contrasts are not
affected.

## The routing's pick above 8 pulses/m²

The [density routing](density-routing-results.md) picks, in each band of core
first-return density, the detector with the highest pooled F1 on the
California cells. Its QL1-or-denser band (at least 8 pulses/m²) holds 81 cells,
all at native density, 35 of them in California (567 stems), so the repeat
covers it whole. With the first run the analysis reproduces the routing's own
scores and interval (0.456 and 0.447, margin 0.009 [−0.028, +0.043]):

| Cells | Run | Pick | F1 | Runner-up | F1 | Margin [95% interval] |
| --- | --- | --- | ---: | --- | ---: | --- |
| California, 35 | first | SegmentAnyTree | 0.456 | ForestFormer3D | 0.447 | +0.009 [−0.028, +0.043] |
| California, 35 | repeat | SegmentAnyTree | 0.456 | ForestFormer3D | 0.439 | +0.017 [−0.021, +0.051] |
| Washington, 46 | first | SegmentAnyTree | 0.518 | ForestFormer3D | 0.512 | +0.006 [−0.020, +0.027] |
| Washington, 46 | repeat | SegmentAnyTree | 0.518 | ForestFormer3D | 0.508 | +0.010 [−0.017, +0.033] |
| Five sites, 81 | first | SegmentAnyTree | 0.497 | ForestFormer3D | 0.493 | +0.004 [−0.018, +0.024] |
| Five sites, 81 | repeat | SegmentAnyTree | 0.497 | ForestFormer3D | 0.488 | +0.009 [−0.013, +0.029] |

The pick is SegmentAnyTree in both runs. ForestFormer3D's F1 on the California
cells moved by 0.008 between the runs, as much as the first run's margin, so a
run that moved the other way by the same amount would leave the two detectors
tied there. SegmentAnyTree's output is identical between serial and parallel
workers, so it adds no variation of its own. The band from the QL2 floor to
8 pulses/m², where the routing's margin is 0.002, holds 25 native cells, which
the repeat covers, and cells at 4.4, 2.2 and 1.8 pulses/m², which were not
repeated. With ForestFormer3D's repeat on the band's 8 native California cells
(95 stems), its F1 on the band's 115 California cells goes from 0.431 to 0.430
against SegmentAnyTree's 0.433, and the margin from 0.002 to 0.003.

## Limitations

- One repeat at two of the six levels: a range of two runs, not a
  distribution.
- Corrected, censused and stratum scores were not repeated.
- Outside the reproduction archive.

## Reproduce

`W` is the work directory that holds the sealed root under `neon/` and the
paper's re-run job directory `paper_runs`, with its density routing. The
repeat's job directory links the sites' `ground_truth_stems.csv`,
`plot_centroids.csv` and `vst/`, and the sealed root, as the paper's does:

```sh
J=$W/paper_runs_repeat1; mkdir -p $J/neon; ln -sfn $W/neon/frozen_2021 $J/neon/frozen_2021
for S in SJER SOAP TEAK WREF ABBY; do
  mkdir -p $J/neon/$S
  for f in ground_truth_stems.csv plot_centroids.csv vst; do ln -sfn $W/neon/$S/$f $J/neon/$S/$f; done
done
for S in SJER SOAP TEAK WREF ABBY; do
  CLAUDE_JOB_DIR=$J Rscript scripts/detect_forestformer3d_sweep.R SITE=$S RUNGS=native,1
done
for S in SJER SOAP TEAK WREF ABBY; do
  CLAUDE_JOB_DIR=$J Rscript scripts/detect_treeisonet_sweep.R SITE=$S VOXEL=0.8,0.8,2.0 \
    MASK_VOXEL=0 RUNGS=native,1
done
Rscript scripts/analyze_learned_repeats.R BASE=$W/paper_runs REPEATS=$J
```

The analysis writes `status.csv`, `repeats.csv`, `repeat_contrasts.csv`,
`scope_changes.csv`, `band_a.csv` and `tables.md` under
`$J/neon/learned_repeats`. It does not write the figures of the band from the
QL2 floor to 8 pulses/m²: they pool that band's California cells of the
routing's `routing_cells.csv` from the per-arm results of `paper_runs` and
`paper_runs_ql2`, with ForestFormer3D's 8 native cells taken from the repeat.
