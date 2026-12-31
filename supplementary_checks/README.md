# Three checks of the leads, the density windows and the semantic labels

Scripts, unit tests, reports and outputs of three checks that are newer than the
archive of the benchmark (<https://doi.org/10.5281/zenodo.24963430>) and its
source snapshot. They re-score stored outputs; no detector runs.

The scripts, tests and reports are under the MIT licence in `LICENSE`, as the
rest of the repository. The outputs derived from NEON data are under CC0 1.0, as
the archive's data. The FGI-EMIT outputs in `sat_semantics/` (`fgi_cells.csv`,
`fgi_pooled.csv`, `background.csv` and the FGI-EMIT and background-step tables
of `tables.md`) are counts and scores derived from the dataset of Ruoppa and
others (<https://doi.org/10.5281/zenodo.19351234>, CC BY-NC-SA 4.0), which is
not included. They keep its licence, as do the same tables in the report on the
semantic labels.

| In the supplement | Report | Script | Outputs |
| --- | --- | --- | --- |
| Section S5, Table S6 | [lead-sensitivity-results.md](../results/lead-sensitivity-results.md) | [lead_sensitivity.R](../scripts/lead_sensitivity.R) | `lead_sensitivity/` |
| Table S9a, Section S10 | [density-window-results.md](../results/density-window-results.md) | [density_windows.R](../scripts/density_windows.R) | `density_windows/` |
| Table S9b, Section S9 | [segmentanytree-semantics-results.md](../results/segmentanytree-semantics-results.md) | [sat_semantics.R](../scripts/sat_semantics.R) | `sat_semantics/` |

The scripts, their unit tests and the reports are in this repository's
`scripts/`, `tests/testthat/` and `results/`, beside the libraries that the
scripts source; this folder holds the outputs. To run a check, follow the last
section of its report. In the reports and logs, `W` is the folder that holds the
archive's job directories. The lead sensitivity needs the archive only. The
density windows also need the repeat run of ForestFormer3D, and the semantic
labels the FGI-EMIT dataset, its prepared inputs and SegmentAnyTree's runs on
it. None of these is in the archive, and the runs need a GPU; the reports of the
repeat runs and of the FGI-EMIT studies in `results/` give their commands.
`checks.txt` in each output folder lists the comparisons with published values
that the script made before it wrote a table.

`seed_spread/ladder_pooled_runs.csv` holds the scores of the CHM-VWF baseline on
eleven thinning seeds (Section 3.3 of the manuscript): its spread is the sample
standard deviation of `F1` over the rows with `config` headline and a `source`
other than cached, for one thinned `rung` (8, 4, 2 or 1 points/m²) and one
`site`, where D17 is the three California sites pooled.
