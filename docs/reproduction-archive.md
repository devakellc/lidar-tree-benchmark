# Reproduction archive

This archive holds everything needed to rebuild the tables of the NEON
frozen-clip benchmark without repeating detector inference: the sealed frozen
clips and plot populations (the 2021 root and the QL2-rung root), every arm's
per-cell results and persisted detections, the census-support bundles, the
native sparse-epoch roots, the June 2026 artifacts that the adapter comparison
re-scores, and the native 3DEP clouds of the QL2 cross-check. The code is the
[lidar-tree-benchmark
repository](https://github.com/devakellc/lidar-tree-benchmark) at the commit in
`CODE_COMMIT`, the commit the archive was staged from; the deposit carries a
source snapshot of that commit beside the archive.

## Rebuild the tables

From the unpacked source snapshot, which is the repository at `CODE_COMMIT`,
with the environment of `reproduce/Dockerfile` (R 4.3.3 with pinned lidR, lasR
and geometry packages):

```sh
docker build -t lidar-tree-benchmark-reproduce reproduce
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":/repo:ro \
  -v /path/to/archive:/archive:ro -v /path/to/scratch:/out \
  lidar-tree-benchmark-reproduce \
  bash scripts/reproduce_paper_tables.sh ARCHIVE=/archive OUT=/out/run CORES=8
```

The script verifies `SHA256SUMS`, copies the archive, deletes every output it
rebuilds, runs the scoring and table steps in dependency order, and compares
each rebuilt file with the archived one. It writes `reproduction_report.csv` and
exits non-zero on any difference. It needs no GPU, network or NEON token, and
takes about three hours on 8 cores, of which about 50 minutes go to the chance
null inside censused subplots and 50 to the chance-correction simulation.
Rebuild from `CODE_COMMIT` itself: the contract files
`core_density_contract.json`, `routing_contract.json` and the master tables'
`master_contract.json` record checksums of the scripts that wrote them, so a
later commit that changes those scripts fails their comparison although every
table matches.

Counts, rates and text must match exactly. Lengths in metres (coordinates, apex
heights, diameters and their errors) may differ by up to 1 cm: lasR's
canopy-model maxima vary by about a millimetre from run to run, even
single-threaded, which moves apex heights and height errors. In repeated runs of
the CHM-VWF baseline the variation also changed one tree top in 12 of 1,184 cell
configurations and a scored count in one (measured in the source snapshot's
`results/baseline-smoothing-sensitivity-results.md`). Most strictly compared
tables re-score persisted detections; those of the coverage-gap ladder, the
fusion and the crown steps draw on classical detectors that the rebuild re-runs,
and are compared strictly too. Summed crown overlaps measured on the canopy
model (`iou_sum_*` in the fusion tables) inherit that noise and may differ by up
to 0.01. The report marks such files `length` and gives the largest difference.
The treetop caches the export step re-detects are intermediate: lasR can break a
tie between equal canopy maxima differently in another build, moving one apex by
a cell, so differences there are reported as `intermediate` and do not fail the
run; the tables built from them are held to the rules above. The native QL2
cross-check's per-plot rows and their pooled table are intermediate too: on the
dense 3DEP clouds (medians of 42 and 29 pulses/m² at SOAP and TEAK) lasR moves
apex heights by a few centimetres between runs and can break a canopy-maximum
tie differently in another build (one detection at one SOAP plot in the clean
container). The paired table the report cites reads only the decimated rows and
is strict. The figure images are intermediate; the numbers each figure plots are
in its strict CSV.

## Rebuild record

The deposit carries, beside the archive, a source snapshot of the commit in
`CODE_COMMIT` and the report of this archive's own clean-container rebuild.
The snapshot leaves out the manuscript of the benchmark paper and the files
that only serve it, which `scripts/snapshot_exclude.txt` lists; the rebuild
reads none of them.
The stagings and rebuilds of the archive, from the archive of 5 October 2026
on, are recorded in `docs/reproduction-rebuilds.md` of the source snapshot.

## Layout

The layout mirrors the benchmark's working directory, so the commands in the
study reports run unchanged with `CLAUDE_JOB_DIR` pointing into a copy.

| Path | Contents |
|---|---|
| `neon/frozen_2021/` | Sealed frozen clips (five density rungs per plot), `clip_manifest.csv` with the SHA-256 of every clip, `population.csv` and `population_stems.csv` |
| `neon/frozen_2021_ql2/` | Sealed QL2-rung root: the same population and native clips with one seeded rung at 3.2 points/m² (about 2 pulses/m²), and its manifest |
| `neon/<SITE>/` | June 2026 ForestFormer3D clouds and TreeisoNet rows (SJER, SOAP, TEAK), re-scored by the adapter comparison |
| `neon/<SITE>/ql2/` | Native USGS 3DEP clouds over the plots (SJER, SOAP, TEAK) with their provenance sidecars, the EPT candidates and the EPT's recorded SRS, read by the QL2 cross-check |
| `paper_runs/` | Headline population (`adopted`): per-site field stems, plot centroids, every arm's results and persisted detections or instance clouds, optical box caches, RGB tile extents, census-support bundles and scores, master tables, scoring sensitivities (with the censused null, the plot-subset null and the chance-correction simulation), core densities, the density routing, the reference audit with its cached fire perimeters, the paper's figures with the numbers each plots |
| `paper_runs_ql2/` | Every full-ladder arm on the QL2 rung, with its census bundle and scores |
| `paper_runs_nosmooth/`, `paper_runs_nosmooth_ql2/` | CHM-VWF run with its sub-8 pulses/m² smoothing disabled, on the 2021 root and on the QL2-rung root, with its chance null and censused scores: the baseline smoothing sensitivity |
| `paper_runs_all_mapped/`, `paper_runs_relaxed/` | Sensitivity populations on the same root |
| `paper_runs_new_relaxed/`, `paper_runs_new_allmapped/` | Learned-arm runs on the plots only the sensitivity populations hold |
| `paper_runs_voxel0/`, `paper_runs_maskvoxel/` | TreeisoNet voxel and mask-voxel sensitivity runs |
| `sparse_2017/`, `sparse_2018/`, `sparse_compare_2021/` | Native sparse-epoch frozen roots, their arm results, and the matched 2021 comparison |
| `model-provenance.json` | Checkpoint hashes, image IDs and source commits of the learned arms; R environment |
| `CODE_COMMIT` | Repository commit the archive was staged with |
| `SHA256SUMS` | SHA-256 of every file |

Each job directory links `neon/frozen_2021` to the archive's sealed root;
`paper_runs_ql2` and `paper_runs_nosmooth_ql2` link `neon/frozen_2021_ql2`
instead.

## Edits made at staging

The archive copies the benchmark's working directory with two edits, neither
of which changes a table that the rebuild compares:

- Every `.rds` file is rewritten as plain R vectors. neonUtilities stores
  NEON's tables through arrow, and arrow's string columns read back empty
  where arrow is not installed.
- E-mail addresses are removed. In the cached NEON woody-vegetation tables
  (`vst/`), each address of NEON's field staff in `measuredBy`,
  `recordedBy`, `identifiedBy` and `remarks`, including four that remarks
  give without their domain suffix, is replaced by a pseudonym such as
  `neon-staff-07`, the same for the same spelling in every table: a handle
  without its domain suffix, or an address in other letter case, has a
  pseudonym of its own. NEON's RELEASE-2026 of the data product
  (DP1.10098.001) carries the addresses. In the reference audit's cached
  response of the CAL FIRE perimeter layer, a contact address in the layer's
  description is replaced by `[e-mail address removed]`, and the cache
  manifest gives the edited file's size and SHA-256.

Of the ways NEON's tables name its staff, only e-mail addresses are edited.
From 2019 on, and in six SJER records of 2016, NEON identifies its field staff
in `measuredBy`, `recordedBy` and `identifiedBy` by ORCID iD instead of an
e-mail address. The iDs are kept as NEON publishes them, in the `vst/` tables,
in each non-empty `support_bundles.rds` and in the bundles'
`reference_audit.csv`: the support identities that the census-support
declarations admit are digests of bundles that hold them. A few remarks keep
staff initials, most of them signing a correction or a taxon check; they are
kept too, in the `vst/` tables and in the ABBY 2020 bundles and their audits.

The input contracts of the reference-support bundles (`input_contract.json`,
also held in each non-empty `support_bundles.rds`) and the sparse epochs'
`reference_manifest.json` record the MD5 of the NEON tables as downloaded,
so they do not match the rewritten copies. The bundles' completion records
give the MD5 of each bundle's outputs. Rewriting the `.rds` files changed the
`support_bundles.rds` of ABBY 2024, SJER 2022, TEAK 2022 and WREF 2020 in
`paper_runs/reference_support_census_event/`,
`paper_runs/reference_support_measurement_year/` and
`paper_runs_ql2/reference_support_census_event/`, so those 12 records do not
match either.

Provenance records keep the absolute paths of the machine that wrote them:
the frozen clips' `manifest.json`, which the sealed roots' `clip_manifest.csv`
covers; the reference-support bundles' input contracts (also held in each
non-empty `support_bundles.rds`) and completion records; the optical arms'
`coordinate_manifest.json`; the tree-top export's
`best_treetop_selection.csv` and `best_treetop_export_manifest.csv`; and the
sparse comparison's `run_compare.sh` and `run_compare_2015.sh`. They are kept
as written, and no step of the rebuild needs the paths to exist.

## Not included

- NEON RGB camera mosaics and raw LiDAR tiles: public NEON data under CC0,
  about 16 GB. The frozen clips replace the LiDAR tiles. `rgb_tiles.csv`
  replaces the mosaics for the optical arms, which only read tile extents
  when scoring their cached boxes.
- Model weights and images: third-party licences. `model-provenance.json`
  gives their sources and hashes.
- FGI-EMIT data (CC BY-NC-SA 4.0) and the historical studies outside the
  frozen-root benchmark.
- Logs, scratch figures and superseded copies of re-run outputs.
- Runs added after the tables were fixed: the SegmentAnyTree grouping-radius
  check of Section S18 of the supplement, the ForestMamba arm of Section
  S23, the pulse-thinned clips and their runs of Section S29 and the repeat
  runs of ForestFormer3D and TreeisoNet of Section S30. Their reports in the
  source snapshot, `results/segmentanytree-radius-results.md`,
  `results/forestmamba-results.md`, `results/pulse-thinning-results.md` and
  `results/learned-repeat-results.md`, give the commands that regenerate them
  with a GPU.

## Licence

The data in this archive are derived from NEON data products released under
CC0 1.0 and from USGS 3DEP point clouds in the public domain, and are released
under CC0 1.0, the licence of the archive's Zenodo record. The exception is
the reference audit's cached responses of the CAL FIRE and NIFC
fire-perimeter services (`paper_runs/reference_audit/fire_cache/`): they are
kept as the services returned them, but for the address removed above, and
stay under their publishers' terms. The code is MIT-licensed (`LICENSE` in the
source snapshot).
