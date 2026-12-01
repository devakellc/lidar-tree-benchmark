# Thinning by whole pulses against thinning by returns

The paper's density levels thin single returns on a 5 m grid
(`lidR::homogenize`). A sparse acquisition records every return of fewer
pulses. At one first-return (pulse) density, thinning by returns therefore
keeps returns of more distinct pulses, more lines of sight through the canopy,
than an acquisition at that density would record. This study thins the three
sparsest levels again by whole pulses, at the same first-return density: the
QL2 level (3.2 points/m², 1.8 pulses/m² in the plot cores of the five sites),
1.1 pulses/m² and 0.6 pulses/m². It runs the eight detectors run at every
density, and the baseline without its smoothing, on both versions of the same
plots. It was added after the paper's tables were fixed, in answer to the
pre-submission review, and none of the paper's tables changes.

## Summary

- **Coverage.** Pulses can be recovered at three of the five sites: SJER,
  WREF and ABBY, 69 of the 106 plots and 1,920 of the 2,525 stems. In the 2021
  SOAP and TEAK tiles tens of returns of different pulses share each stored
  GPS time, and the times lie less than a nanosecond apart, so pulses cannot
  be told apart there.
- **The two versions differ in lines of sight, not in density.** Plot by
  plot, the pulse-thinned clips hold 0.99 of the first returns of the
  thinned-by-returns clips over the whole clip and 1.00 to 1.02 inside the
  plot core (medians), 1.02 to 1.04 of the returns in the core, and 0.57 to
  0.61 of the lines of sight. Thinning by returns keeps 1.7 to 1.8 distinct
  pulses per first return.
- **Seven of the eight detectors depend little on the scheme.** For CHM-VWF,
  `multichm`, `lmfauto`, `ptrees`, AMS3D, ForestFormer3D and TreeisoNet, and
  for CHM-VWF without its smoothing, F1 with whole pulses differs from F1 with
  thinned returns by −0.015 to +0.025 over the three levels. Three of the 24
  intervals exclude zero, two of them narrowly.
- **SegmentAnyTree scores higher with whole pulses, and still collapses.** Its
  F1 is 0.484 against 0.463 at the QL2 level (+0.021 [+0.002, +0.040],
  narrow), 0.434 against 0.389 at 1.1 pulses/m² (+0.044 [+0.025, +0.064]) and
  0.248 against 0.135 at 0.6 pulses/m² (+0.113 [+0.080, +0.143]). With whole
  pulses it still loses half of its F1 between the QL2 level and
  0.6 pulses/m² and stays 0.131 below the baseline there.
- **Why.** SegmentAnyTree groups more of the points it labels as tree into
  instances when pulses are whole: 0.53 against 0.45 at the QL2 level, 0.36
  against 0.24 at 1.1 pulses/m² and 0.14 against 0.06 at 0.6 pulses/m². Why
  whole pulses help the grouping was not tested.
- **For the paper.** Thinning by returns is not clearly optimistic against
  thinning by pulses for any detector here (for AMS3D at the QL2 level it is,
  narrowly: −0.012 [−0.025, −0.001]); for SegmentAnyTree it is pessimistic. The
  paper's density series therefore understates SegmentAnyTree's scores on
  whole-pulse clouds below the QL2 level by about 0.04 F1 at 1.1 pulses/m² and
  0.11 at 0.6 pulses/m², pooled over these sites; against natively sparse
  flights thinning was optimistic for its recall. The collapse itself, the
  readings of the leads at the QL2 level (except the narrow lead of `ptrees`
  over CHM-VWF, which becomes level) and the loss of rank agreement at 0.6
  pulses/m² are the same under both schemes; at 1.1 pulses/m² the rank agreement
  with native density is 0.31 [0.05, 0.62] with whole pulses against 0.02
  [−0.19, 0.33] with thinned returns.

## Design

- **Pulses.** A pulse is a run of returns with one GPS time in the
  time-sorted clip (`lidR::retrieve_pulses`). In the 2021 tiles of SJER, WREF
  and ABBY the times separate pulses: no pulse of any scored clip holds more
  than one first return, and consecutive pulses are 2.5 µs apart at SJER and
  6 to 7 µs apart at WREF. In the 2021 SOAP and TEAK tiles the times do not: a
  30 m square of a SOAP tile holds 21,448 returns, 13,160 of them first, on
  348 distinct stored times, and one of a TEAK tile 19,061 returns on 276,
  most of the times less than a nanosecond apart; to the microsecond, the
  resolution of the frozen clips, such a square holds 5 to 15 distinct times.
  Pulses cannot be recovered there and the provider refuses such clips. The study
  therefore covers SJER, the smallest California site (6 plots, 57 stems),
  and both Washington sites (WREF 38 plots and 1,063 stems, ABBY 25 plots and
  800 stems): Washington holds 97% of its stems.
- **Thinning.** Each pulse belongs to the 5 m cell of its first return, every
  cell keeps the same number of pulses, q in expectation (all of them if it
  holds fewer), and every return of a kept pulse is kept, wherever it falls.
  q is set per clip so that the clip keeps as many pulses as thinning by
  returns keeps first returns in expectation: a cell of N returns, F of them
  first, keeps min(N, n) · F / N first returns when thinning by returns keeps
  n of its returns (n = 80, 50 and 25 at the three levels). A fractional
  q is rounded per cell at random, so the expectation holds. Pulses are thus
  spread evenly over the clip, as a flight at constant pulse density spreads
  them, at the first-return density that labels the level. About 1.5% of the
  pulses of a clip (0.7% at SJER, 1.1% at ABBY, 1.9% at WREF) have no first
  return in it, mostly pulses at the clip edge whose first return falls
  outside it, so the pulse-thinned clip holds that much fewer first returns
  than the other.
- **Frozen roots.** `freeze_clips.R THIN=pulses` wrote the pulse-thinned clips
  into two sealed roots, `neon/frozen_2021_pulse` (3.2 and 1 points/m²) and
  `neon/frozen_2021_pulse_r2` (2 points/m²), with the canonical root's
  population, clip geometry, seeds and provider. Their native clips are
  byte-identical to the canonical root's (92 of 92 in each), so both schemes
  thin the same points, and they declare the same plots and stems of the
  adopted population at the three sites. A second freeze of each root
  reproduced every clip file byte for byte.
- **Arms.** The eight arms run at every density (CHM-VWF, `multichm`,
  `lmfauto`, `ptrees`, AMS3D, ForestFormer3D, TreeisoNet, SegmentAnyTree) and
  CHM-VWF without its smoothing ran on the pulse-thinned roots with the
  paper's commands, images, checkpoints and settings. The thinned-by-returns
  scores are the paper's own runs on the canonical root (1.1 and
  0.6 pulses/m²) and the QL2 root. On each pulse root's native clips the
  classical arms repeat the paper's native rows (345 of 345; the baseline
  without its smoothing 68 of 69, the other differing by one core detection).
- **Scoring.** The master tables' nominal-core scoring at 4 m: pooled counts,
  and one set of 1,000 paired plot-bootstrap draws per level (plots resampled
  within site, seed 20261002) shared by both schemes, every arm and every
  scope, so that differences between schemes, each arm's lead over the
  baseline under each scheme and the change of that lead are paired. As in
  the paper, a contrast whose interval excludes zero but ends within 0.01 of
  it is called narrow.
- **Density.** For every scored clip the analysis counts, inside the plot
  core and after the provider's height filter, the first returns, all returns
  and the lines of sight: the distinct pulses with a return in the core.

## Density of the two versions

Medians over the 69 scored clips of each level, per m²:

| Level | Thinning | Clip first returns | Core first returns [IQR] | Core returns | Core lines of sight | Lines of sight per first return | Returns per line of sight |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: |
| QL2 | returns | 1.89 | 1.69 [1.59, 1.85] | 3.20 | 2.87 | 1.67 | 1.12 |
| QL2 | pulses | 1.87 | 1.70 [1.64, 1.82] | 3.26 | 1.75 | 1.02 | 1.87 |
| 1.1 | returns | 1.19 | 1.05 [1.01, 1.15] | 2.00 | 1.87 | 1.77 | 1.07 |
| 1.1 | pulses | 1.18 | 1.06 [1.02, 1.14] | 2.04 | 1.09 | 1.02 | 1.88 |
| 0.6 | returns | 0.60 | 0.53 [0.50, 0.58] | 1.00 | 0.97 | 1.82 | 1.04 |
| 0.6 | pulses | 0.59 | 0.54 [0.51, 0.57] | 1.03 | 0.55 | 1.02 | 1.88 |

The levels are named by the five-site medians of the paper; in these plots'
cores they sit at 1.7, 1.1 and 0.5 pulses/m². Each plot's pulse-thinned clip
against its thinned-by-returns clip, as a ratio, median [range]:

| Level | Sites | Plots | Clip first returns | Core first returns | Core returns | Core lines of sight |
| --- | --- | ---: | --- | --- | --- | --- |
| QL2 | all three | 69 | 0.99 [0.95, 1.00] | 1.01 [0.82, 1.50] | 1.02 [0.91, 1.47] | 0.61 [0.53, 0.86] |
| QL2 | SJER | 6 | 0.99 [0.99, 1.00] | 1.06 [0.82, 1.25] | 1.23 [0.95, 1.47] | 0.78 [0.65, 0.86] |
| QL2 | WREF | 38 | 0.98 [0.96, 1.00] | 1.01 [0.90, 1.12] | 1.01 [0.93, 1.10] | 0.61 [0.56, 0.72] |
| QL2 | ABBY | 25 | 0.99 [0.95, 1.00] | 1.00 [0.91, 1.50] | 1.02 [0.91, 1.38] | 0.60 [0.53, 0.79] |
| 1.1 | all three | 69 | 0.99 [0.94, 1.00] | 1.00 [0.85, 1.37] | 1.02 [0.91, 1.50] | 0.59 [0.51, 0.84] |
| 1.1 | SJER | 6 | 0.99 [0.98, 1.00] | 1.06 [0.85, 1.27] | 1.21 [0.97, 1.50] | 0.77 [0.63, 0.84] |
| 1.1 | WREF | 38 | 0.98 [0.94, 1.00] | 1.00 [0.94, 1.09] | 1.02 [0.95, 1.14] | 0.58 [0.54, 0.71] |
| 1.1 | ABBY | 25 | 0.99 [0.97, 1.00] | 1.01 [0.91, 1.37] | 1.01 [0.91, 1.38] | 0.59 [0.51, 0.75] |
| 0.6 | all three | 69 | 0.99 [0.94, 1.01] | 1.02 [0.84, 1.49] | 1.04 [0.90, 1.52] | 0.57 [0.47, 0.83] |
| 0.6 | SJER | 6 | 0.99 [0.99, 1.01] | 1.07 [0.84, 1.23] | 1.22 [0.97, 1.52] | 0.75 [0.61, 0.83] |
| 0.6 | WREF | 38 | 0.98 [0.94, 1.01] | 1.02 [0.85, 1.22] | 1.03 [0.94, 1.13] | 0.56 [0.52, 0.69] |
| 0.6 | ABBY | 25 | 0.99 [0.95, 1.00] | 1.04 [0.86, 1.49] | 1.04 [0.90, 1.47] | 0.57 [0.47, 0.80] |

- Over the whole clip the pulse-thinned clips hold 1.4% fewer first returns
  in the median (2% at WREF, and 5.7% in the most affected clip), because
  pulses at the clip edge whose first return falls outside the clip count
  toward the quota.
- Inside single cores they differ by up to a half, because the schemes spread
  the first returns differently. Thinning by returns keeps the same number of
  returns in every 5 m cell, and so fewer pulses where the canopy returns
  several echoes per pulse; thinning by pulses keeps the same number of
  pulses in every cell. In SJER's open woodland, where the trees stand in the
  cores, the pulse-thinned cores hold 6 to 7% more first returns and about
  22% more returns. In Washington the two differ by 0 to 4%.
- At these densities nearly every return that thinning by returns keeps
  comes from a different pulse (1.04 to 1.12 returns per line of sight), so
  its clouds hold 1.6 to 1.8 times the lines of sight of a pulse-thinned cloud
  with the same first returns.

## Scores under each scheme

Three sites pooled, 69 plots, 1,920 stems. F1 with thinned returns, with whole
pulses, and the paired difference, pulses minus returns:

| Detector | QL2: returns | pulses | difference | 1.1: returns | pulses | difference | 0.6: returns | pulses | difference |
| --- | ---: | ---: | --- | ---: | ---: | --- | ---: | ---: | --- |
| CHM-VWF | 0.403 | 0.412 | +0.009 [−0.002, +0.021] | 0.392 | 0.395 | +0.003 [−0.014, +0.019] | 0.376 | 0.379 | +0.003 [−0.012, +0.020] |
| CHM-VWF without smoothing | 0.465 | 0.467 | +0.002 [−0.010, +0.013] | 0.466 | 0.471 | +0.005 [−0.007, +0.019] | 0.446 | 0.456 | +0.010 [−0.004, +0.025] |
| `multichm` | 0.449 | 0.461 | +0.012 [+0.001, +0.025] | 0.441 | 0.447 | +0.006 [−0.008, +0.020] | 0.431 | 0.442 | +0.011 [−0.003, +0.025] |
| `lmfauto` | 0.256 | 0.263 | +0.007 [−0.004, +0.026] | 0.243 | 0.253 | +0.010 [−0.002, +0.020] | 0.249 | 0.274 | +0.025 [+0.015, +0.034] |
| `ptrees` | 0.428 | 0.426 | −0.002 [−0.019, +0.018] | 0.380 | 0.381 | +0.002 [−0.016, +0.018] | 0.290 | 0.293 | +0.003 [−0.018, +0.024] |
| AMS3D | 0.410 | 0.398 | −0.012 [−0.025, −0.001] | 0.464 | 0.449 | −0.015 [−0.032, +0.004] | 0.451 | 0.462 | +0.011 [−0.012, +0.034] |
| ForestFormer3D | 0.461 | 0.460 | −0.001 [−0.018, +0.014] | 0.446 | 0.458 | +0.011 [−0.003, +0.024] | 0.435 | 0.442 | +0.007 [−0.009, +0.022] |
| TreeisoNet | 0.471 | 0.477 | +0.006 [−0.003, +0.016] | 0.463 | 0.467 | +0.003 [−0.009, +0.016] | 0.449 | 0.451 | +0.001 [−0.013, +0.016] |
| SegmentAnyTree | 0.463 | 0.484 | +0.021 [+0.002, +0.040] | 0.389 | 0.434 | +0.044 [+0.025, +0.064] | 0.135 | 0.248 | +0.113 [+0.080, +0.143] |

- For the seven detectors other than SegmentAnyTree and for the unsmoothed
  baseline the 24 differences run from −0.015 to +0.025. Three exclude zero:
  `multichm` (+0.012) and AMS3D (−0.012) at the QL2 level, both narrowly, and
  `lmfauto` at 0.6 pulses/m² (+0.025). Twenty of the 24 point estimates are
  positive, and the one loss whose interval excludes zero, AMS3D's at the QL2
  level, is narrow.
- The canopy-model detectors read the highest returns, and both schemes hold
  the same first returns. The extra lines of sight of thinning by returns are
  later returns from inside the canopy, which a canopy model does not use.
- Recall rises with whole pulses for the detectors that work on the points,
  ForestFormer3D by 0.017 to 0.034 and AMS3D by 0.003 to 0.070, at lower
  precision, so their F1 barely moves.
- ForestFormer3D's differences include its run-to-run variation, 0.006 pooled
  F1 over the five sites between two runs on the same clips
  ([repeat runs](learned-repeat-results.md)). TreeisoNet repeats exactly.

## SegmentAnyTree

| Level | Thinning | Detections per stem | Recall | Precision | F1 | Plots without a core detection |
| --- | --- | ---: | ---: | ---: | --- | ---: |
| QL2 | returns | 0.99 | 0.487 | 0.441 | 0.463 [0.438, 0.488] | 1 |
| QL2 | pulses | 1.15 | 0.546 | 0.435 | 0.484 [0.455, 0.512] | 0 |
| 1.1 | returns | 0.60 | 0.323 | 0.489 | 0.389 [0.360, 0.418] | 1 |
| 1.1 | pulses | 0.85 | 0.421 | 0.447 | 0.434 [0.406, 0.459] | 1 |
| 0.6 | returns | 0.13 | 0.078 | 0.506 | 0.135 [0.117, 0.157] | 10 |
| 0.6 | pulses | 0.30 | 0.167 | 0.488 | 0.248 [0.216, 0.282] | 5 |

With whole pulses SegmentAnyTree places more detections at every level and
recalls 0.06 to 0.10 more of the stems. Its F1 at native density on these
plots is 0.493. With thinned returns it has lost 0.030 of that at the QL2
level, 0.104 at 1.1 pulses/m² and 0.358 at 0.6; with whole pulses 0.009,
0.060 and 0.245. The fall between 1.1 and 0.6 pulses/m² is 0.25 with thinned
returns and 0.19 with whole pulses.

By site, F1 with thinned returns and with whole pulses, and the difference:

| Level | SJER | WREF | ABBY |
| --- | --- | --- | --- |
| QL2 | 0.333, 0.329; −0.004 [−0.027, +0.032] | 0.396, 0.428; +0.033 [+0.008, +0.059] | 0.552, 0.565; +0.013 [−0.020, +0.044] |
| 1.1 | 0.349, 0.340; −0.009 [−0.108, +0.087] | 0.309, 0.356; +0.047 [+0.020, +0.074] | 0.477, 0.528; +0.051 [+0.024, +0.082] |
| 0.6 | 0.179, 0.387; +0.207 [+0.084, +0.342] | 0.105, 0.156; +0.051 [+0.021, +0.087] | 0.170, 0.331; +0.161 [+0.111, +0.198] |

- At SJER, with whole pulses, SegmentAnyTree does not collapse at all: 0.387
  at 0.6 pulses/m² against 0.329 at the QL2 level. SJER's pulse-thinned cores
  also hold about 22% more returns than its thinned-by-returns cores, so part
  of that gain is density. Its 57 stems give wide intervals.
- At ABBY its F1 at 0.6 pulses/m² doubles and still falls from 0.565 to
  0.331. At WREF, the old-growth site, it collapses under both schemes (0.105
  and 0.156). In Washington the cores of the two versions agree in density to
  0 to 4%, so the gains there are the scheme's.

Its lead over the baseline, in F1:

| Level | Baseline | Lead, returns | Lead, pulses | Change |
| --- | --- | --- | --- | --- |
| QL2 | CHM-VWF | +0.061 [+0.035, +0.084] | +0.072 [+0.041, +0.100] | +0.012 [−0.013, +0.036] |
| QL2 | without smoothing | −0.002 [−0.025, +0.022] | +0.017 [−0.003, +0.036] | +0.019 [−0.005, +0.044] |
| 1.1 | CHM-VWF | −0.003 [−0.029, +0.022] | +0.039 [+0.010, +0.064] | +0.042 [+0.017, +0.064] |
| 1.1 | without smoothing | −0.076 [−0.096, −0.057] | −0.037 [−0.058, −0.018] | +0.039 [+0.018, +0.061] |
| 0.6 | CHM-VWF | −0.240 [−0.265, −0.216] | −0.131 [−0.159, −0.103] | +0.110 [+0.076, +0.140] |
| 0.6 | without smoothing | −0.311 [−0.340, −0.278] | −0.207 [−0.232, −0.182] | +0.103 [+0.066, +0.137] |

At the QL2 level the reading is the same under both schemes: a lead over the
declared baseline and none over the baseline without its smoothing. At
1.1 pulses/m² the scheme changes the reading against the declared baseline,
level with thinned returns and ahead with whole pulses; against the baseline
without its smoothing SegmentAnyTree is behind under both. At 0.6 pulses/m² it
is far behind under both.

### Instance grouping

The share of core points the model labels as tree, the share it groups into
an instance, and the instances, as the paper's
[instance audit](instance-audit-results.md) counts them (pooled over the 69
plots):

| Detector | Level | Thinning | Tree share | Assigned share | Assigned share of tree points | Core instances | Mean points per instance |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| SegmentAnyTree | QL2 | returns | 0.85 | 0.39 | 0.45 | 2,384 | 39 |
| SegmentAnyTree | QL2 | pulses | 0.87 | 0.46 | 0.53 | 2,732 | 43 |
| SegmentAnyTree | 1.1 | returns | 0.88 | 0.21 | 0.24 | 1,394 | 22 |
| SegmentAnyTree | 1.1 | pulses | 0.90 | 0.33 | 0.36 | 1,943 | 26 |
| SegmentAnyTree | 0.6 | returns | 0.94 | 0.05 | 0.06 | 296 | 13 |
| SegmentAnyTree | 0.6 | pulses | 0.96 | 0.13 | 0.14 | 653 | 16 |
| ForestFormer3D | QL2 | returns | — | 0.61 | — | 2,986 | 49 |
| ForestFormer3D | QL2 | pulses | — | 0.64 | — | 3,127 | 51 |
| ForestFormer3D | 1.1 | returns | — | 0.58 | — | 2,754 | 31 |
| ForestFormer3D | 1.1 | pulses | — | 0.62 | — | 2,931 | 33 |
| ForestFormer3D | 0.6 | returns | — | 0.55 | — | 2,335 | 18 |
| ForestFormer3D | 0.6 | pulses | — | 0.60 | — | 2,513 | 19 |

SegmentAnyTree's semantic head labels the same share of points as tree under
both schemes. Its grouping stage, which searches within a fixed radius of
0.3 m, assigns more of them when pulses are whole, and about twice as many
instances at 0.6 pulses/m². Why was not tested: the radius acts on points
shifted toward their predicted tree centres, which the audit does not record,
and in the clouds themselves the returns of one pulse lie a median of about
2 m apart, so whole pulses give a point no more neighbours within 0.3 m than
thinned returns do. With whole pulses the share grouped at 0.6 pulses/m²
(0.14) lies between the shares grouped with thinned returns at 1.1 (0.24) and
at 0.6 (0.06): the grouping still empties, later. ForestFormer3D keeps
grouping under both schemes.

## Rank agreement with native density

Spearman correlation between the eight detectors' F1 at native density and at
each level, on the 69 plots, as the master tables compute it:

| Level | Returns | Pulses |
| --- | --- | --- |
| QL2 | 0.50 [0.38, 0.81] | 0.57 [0.43, 0.81] |
| 1.1 | 0.02 [−0.19, 0.33] | 0.31 [0.05, 0.62] |
| 0.6 | −0.19 [−0.31, 0.17] | −0.19 [−0.31, 0.19] |

The paper's five-site correlations with thinned returns are 0.71, −0.05 and
−0.19. On these three sites the ranking at the QL2 level and its loss at
0.6 pulses/m² are the same under both schemes. At 1.1 pulses/m² some
agreement remains with whole pulses, where SegmentAnyTree has fallen less.
With eight detectors the correlation takes few values.

## Readings for the paper

- **Thinning by returns did not flatter the density series at these levels.**
  No detector scores lower with whole pulses beyond −0.015 F1, and the
  detector the paper's findings below the QL2 level turn on scores higher. The
  check gives no sign that the optimism of thinned clouds against natively
  sparse flights ([native sparse epochs](native-sparse-epoch-results.md))
  comes from thinning returns instead of pulses, but it could not test that
  directly: the optimism was measured on 39 California plots against levels at
  about 4.9 and 2.5 pulses/m², while this check covers the levels at and below
  1.8 pulses/m² on plots that are mostly in Washington. The native comparison
  cannot separate thinning from the other differences between the flights
  (sensor, year, canopy change, swath geometry), which were not tested.
- **SegmentAnyTree's collapse below the QL2 level stands, and pooled over these
  sites the paper's numbers for it are lower than its scores on whole-pulse
  clouds.** With whole pulses it keeps 0.04 more F1 at 1.1 pulses/m² and 0.11
  more at 0.6, is behind the baseline without its smoothing at 1.1 pulses/m² and
  collapses at 0.6 under both schemes. At SJER alone its scores at the QL2 level
  and at 1.1 pulses/m² are not lower with thinned returns, and against natively
  sparse flights thinning was optimistic for its recall, so the paper's numbers
  are not a lower bound on what it would score on a sparse acquisition. How deep
  the collapse is depends on the site: to 0.156 in WREF's old growth, absent in
  SJER's open woodland with whole pulses.
- **At the QL2 level little changes.** Every detector's lead over either
  baseline changes by at most 0.022. Only AMS3D's lead over CHM-VWF changes by
  an amount whose interval excludes zero (−0.022 [−0.038, −0.006]), and only
  the reading of `ptrees` changes, from a narrow lead over CHM-VWF
  (+0.025 [+0.002, +0.050]) to level (+0.014 [−0.007, +0.036]).
  SegmentAnyTree, the routing's GPU pick from the QL2 floor up, is not worse
  with whole pulses.
- **The collapse does not follow first-return density alone.** At one
  first-return density, whole pulses raise the share of tree points grouped
  into instances (0.14 against 0.06 at 0.6 pulses/m²); why was not tested.

## Limitations

- Three of the five sites, and one California site of 57 stems; Washington
  holds 97% of the stems, so the pooled numbers are Washington numbers.
- One seeded realisation per level and scheme, as in the paper.
- Nominal-core scores at 4 m only: the chance null, the censused scoring and
  the strata were not recomputed on the pulse-thinned clips.
- Pulses are spread evenly over 5 m cells. The pulse-thinned clouds still
  lack the swath overlap, scan-angle variation, footprint and detection
  threshold of a sparse sensor.
- Post hoc, after the tables were fixed and the review asked for it; outside
  the reproduction archive.

## Reproduce

`W` is the work directory that holds the NEON tiles and references under
`neon/<SITE>/`, the sealed canonical and QL2 roots under `neon/`, and the
paper's re-run job directories `paper_runs`, `paper_runs_ql2`,
`paper_runs_nosmooth` and `paper_runs_nosmooth_ql2`. Freeze the two
pulse-thinned roots, then run the arms with the paper's commands into job
directories that link the sites' references and their root:

```sh
freeze() {  # root name, rungs
  CLAUDE_JOB_DIR=$W Rscript scripts/freeze_clips.R SITES=SJER,WREF,ABBY RUNGS=$2 \
    THIN=pulses CORES=8 OUT=$W/neon/$1
}
arms() {    # root name, job directory, rungs
  R=$W/neon/$1; J=$W/$2; JN=$W/$2_nosmooth
  for D in $J $JN; do
    mkdir -p $D/neon; ln -sfn $R $D/neon/$1
    for S in SJER WREF ABBY; do
      mkdir -p $D/neon/$S
      for f in ground_truth_stems.csv plot_centroids.csv vst; do ln -sfn $W/neon/$S/$f $D/neon/$S/$f; done
    done
  done
  for S in SJER WREF ABBY; do
    CLAUDE_JOB_DIR=$J Rscript scripts/detect_lidrplugins_sweep.R SITE=$S CORES=8 FROZEN_ROOT=$R
    CLAUDE_JOB_DIR=$J Rscript scripts/detect_ams3d_sweep.R SITE=$S CORES=8 FROZEN_ROOT=$R
    CLAUDE_JOB_DIR=$JN Rscript scripts/detect_lidrplugins_sweep.R SITE=$S ARMS=chm_vwf \
      SMOOTH_BELOW=0 CORES=1 FROZEN_ROOT=$R
    CLAUDE_JOB_DIR=$J Rscript scripts/detect_segmentanytree_sweep.R SITE=$S IMAGE=sat-sm120-test \
      CORES=3 TIMEOUT=3600 RUNGS=$3 FROZEN_ROOT=$R
    CLAUDE_JOB_DIR=$J Rscript scripts/detect_forestformer3d_sweep.R SITE=$S RUNGS=$3 FROZEN_ROOT=$R
    CLAUDE_JOB_DIR=$J Rscript scripts/detect_treeisonet_sweep.R SITE=$S VOXEL=0.8,0.8,2.0 \
      MASK_VOXEL=0 RUNGS=$3 FROZEN_ROOT=$R
  done
}
freeze frozen_2021_pulse 3.2,1;  arms frozen_2021_pulse paper_runs_pulse 3.2,1
freeze frozen_2021_pulse_r2 2;   arms frozen_2021_pulse_r2 paper_runs_pulse_r2 2
P=$W/neon/frozen_2021_pulse; P2=$W/neon/frozen_2021_pulse_r2
C=$W/neon/frozen_2021; Q=$W/neon/frozen_2021_ql2
Rscript scripts/analyze_pulse_thinning.R \
  PULSE=$W/paper_runs_pulse:$P,$W/paper_runs_pulse_r2:$P2 \
  RETURNS=$W/paper_runs:$C,$W/paper_runs_ql2:$Q \
  NOSMOOTH_PULSE=$W/paper_runs_pulse_nosmooth:$P,$W/paper_runs_pulse_r2_nosmooth:$P2 \
  NOSMOOTH_RETURNS=$W/paper_runs_nosmooth:$C,$W/paper_runs_nosmooth_ql2:$Q
```

The classical sweeps also run each root's native clips, which repeat the
canonical root's bytes. The analysis writes its CSV files and `tables.md`
under `$W/paper_runs_pulse/neon/pulse_thinning`.
