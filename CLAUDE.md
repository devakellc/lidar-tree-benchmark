# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with
code in this repository.

## What this repo is

A **research/benchmark** repository (not an application): R scripts that detect
tree-tops and delineate crowns from airborne LiDAR, then quantify how detection
accuracy responds to point density. There is no build system or package; most
analysis entry points are standalone `Rscript` runs, and the deliverables are the
markdown result documents under [`results/`](results/) plus CSVs/figures
regenerated under the working directory. A lightweight unit-test harness lives at
[`tests/run_tests.R`](tests/run_tests.R).

The central methodology lives in [treetop-detection-approach.md](docs/treetop-detection-approach.md):
**measure density first, then derive parameters from it** (Step 0). CHM
resolution, the variable-window-filter (VWF) `ws` function, and the Step-5
pre-LM smoothing are all functions of measured first-return density — never
hardcoded. Read that doc before changing any detection parameter; the result
docs ([treetop-lasr-vs-lidr-comparison.md](results/treetop-lasr-vs-lidr-comparison.md),
[density-ladder-sweep-results.md](results/density-ladder-sweep-results.md)) record the
findings each script produced and must stay consistent with the code.

## Running scripts

Every script reads a **`CLAUDE_JOB_DIR`** environment variable — the working
directory where input `*.laz` lives and all outputs are written. It defaults to
`./work` when unset.

```sh
export CLAUDE_JOB_DIR=$(pwd)/work && mkdir -p "$CLAUDE_JOB_DIR"
Rscript scripts/detect_lasr.R          # toy tile; no data download
```

Scripts that take parameters parse **`KEY=VALUE` positional args** (not flags),
e.g. `Rscript scripts/run_sweep.R SITE=SOAP PLOTS=ALL CORES=8 TOL=4.0`. The
parsing idiom is `strsplit(commandArgs(TRUE), "=")` → a named list `A`.
Rscript reads a script one top-level expression at a time, so never edit a
script while it runs (R reads on from its old position when the main call
returns); the mask-comparison drivers end with
`if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }`.

All generated data (`*.laz`, `*.las`, `*.tif`, `*.csv`, `*.gpkg`, `tiles/`,
`work/`) is **gitignored** — regenerate it; never assume it is present. The
README's script table is the canonical per-script reference for the toy/AOI
pipelines.

## Dependencies (critical)

- **lasR must be the `r-lidar/lasR@pre-devel` build**, not CRAN. The scripts use
  `ws`-as-a-function (variable-window `local_maximum`) and parallel EPT
  acquisition, which CRAN 0.21.0 broke. Installing CRAN lasR will make detection
  scripts fail at the `local_maximum` call.
- rlas 1.9.2 writes R's compact sequences (`seq_len()`, `1:n`) wrongly as LAS
  extra attributes: materialise them (`+ 0L`) first and check the read-back.
- **lidR** (clip/decimate/normalize/segmentation/catalog), **terra**, **sf**,
  **data.table**; **neonUtilities** + **jsonlite** for NEON ground truth;
  **PDAL ≥ 2.9** CLI for EPT extraction (`scripts/extract*.json`).
- Markdown is linted with **rumdl** ([.rumdl.toml](.rumdl.toml)): 80-char prose
  line limit, tables and code blocks exempt. Keep result docs within it.
  Run `rumdl check --no-cache .` on the final worktree and fix all findings
  before creating or updating a PR; linting only changed documents is not enough.
- Reports and user-facing documentation must stand alone: use descriptive study
  names and document links instead of issue numbers, PR numbers, or internal
  tracker IDs. Keep tracking references in GitHub discussions and commit messages.
- Before finalizing any issue or implementation, review `README.md` against the
  completed changes and results. Update affected method summaries, eligibility
  limits, commands, requirements, script entries, and report links. If no update
  is needed, record that in the completion summary. Keep historical,
  training-only, and held-out results distinct.
- Unit tests are run with `Rscript tests/run_tests.R`; they cover the benchmark
  bridge, extractors, I/O helpers, pooling guards, and synthesis helpers.

## Engine split (lasR vs lidR)

This is the architectural backbone — most scripts come in `_lasr` / `_lidr`
pairs that implement the *same* pipeline two ways so the engines can be matched:

- **lasR** builds CHMs (`triangulate` → `rasterize` → `pit_fill`), does
  raster + point-cloud `local_maximum`, region-growing crowns, and streams
  wall-to-wall via auto-buffering. It has **no point-cloud segmenter**.
- **lidR** does clip/decimate/normalize, `dalponte2016` CHM segmentation, **Li
  2012 point-cloud segmentation** (the only path to sub-canopy/regen trees), and
  `LAScatalog` streaming with `opt_chunk_buffer`.

Two findings to preserve when editing: (1) given the *same* CHM the two
local-maximum detectors are near-identical — the CHM construction drives the
difference, so `shared_chm*.R` isolate that; (2) lasR's `pit_fill` is a
TIN+post-hoc fill, **not** the Khosravipour pit-free algorithm in
`lidR::pitfree()` — don't describe them as equivalent.

## The NEON density-ladder sweep (the active workstream)

This is the largest pipeline and spans several files. Flow:

1. [scripts/neon_ground_truth.R](scripts/neon_ground_truth.R) — builds field-stem
   ground truth from NEON woody-veg (DP1.10098.001). Reimplements
   `geoNEON::getLocTOS()` against the public NEON locations API (polar offset
   from named grid points); classifies crown class; writes
   `ground_truth_stems.csv` + `plot_centroids.csv` under `work/neon/<SITE>/`.
   `YEAR` defaults to 2021 and `MAX_YEAR_GAP` to 4; the retired eastern preflight
   used 2022 and exact-year references in a separate job directory. Downloads
   require `NEON_TOKEN` from outside the repository.
2. [scripts/freeze_clips.R](scripts/freeze_clips.R) — declares the plot
   population and freezes one seeded clip per site × plot × **density rung**
   (8/4/2/1 pts/m² + native) under `work/neon/frozen_2021`, sealed by
   `clip_manifest.csv` (SHA-256 of every file). See the
   [frozen-clip study](results/frozen-clips-results.md).
3. [scripts/run_sweep.R](scripts/run_sweep.R) + [scripts/sweep_lib.R](scripts/sweep_lib.R)
   — for each plot of the declared population and each frozen rung, runs
   `detect_lasr` over a grid of `chm_res` × `vwf_a` and scores against
   stems. Output is **long-form**: one row per (plot × rung × chm_res × vwf_a).
4. [scripts/analyze_sweep.R](scripts/analyze_sweep.R) — per-site pooling + figures.
5. [scripts/compare_sites.R](scripts/compare_sites.R) — cross-site structure
   gradient SJER → SOAP → TEAK.

Sweep invariants — get these wrong and the metrics are silently misleading:

- **One population, one frozen root**: every arm takes its plots, stem gate
  and clips from `frozen_scope()` and `frozen_clip(NULL, ...)` on the sealed
  root. The headline population is `adopted` (live mapped stems with DBH
  ≥ 10 cm in plots holding ≥ 6 of them); `all_mapped` (the historical D17
  population) and `relaxed` (no six-stem gate) are sensitivity rows chosen
  with `POP=`. Arms never decimate, read tiles or write to the root; a new
  freeze goes to a new `OUT=`. The provider runs lidR single-threaded because
  native TIN normalization changes by up to ~1 cm with the thread count.
- **Pool by summing counts, not averaging rates**: site/rung recall is
  `sum(TP) / sum(n_ref)`, never `mean(per-plot recall)` (small plots would
  dominate). Per-class TP is recovered as `round(rec_class * n_class)`.
- **Nominal bounds are not census support**: historical `plot_half()` uses
  tower ±20 m and distributed ±10 m. Eastern census metadata samples only
  800 m² of each candidate 1600 m² tower box. Preserve historical outputs,
  but require event-specific sampled-subplot and growth-form support before
  new evaluation. Do not count detections in unmapped areas as commission.
- **Two density units**: first-return/pulse density (`frdens`) gates CHM
  resolution and the <8 pts/m² smoothing branch; all-return density (`pdens`)
  is the decimation/no-upsampling guard. Don't conflate them.
- **Pulse thinning needs pulse identity**: `freeze_clips.R THIN=pulses`
  thins whole pulses (runs of equal GPS time) to point thinning's expected
  first-return density, into its own `OUT=`. In the 2021 SOAP and TEAK tiles
  tens of returns of different pulses share each stored GPS time (5 to 15
  distinct times to the microsecond in a 30 m square), so the provider
  refuses them; the pulse-thinned roots hold SJER, WREF and ABBY only.
- **A fixed window keeps the baseline's label**: `detect_lidrplugins_sweep.R
  WS_FIXED=<m>` runs CHM-VWF with one constant window and still writes
  `chm_vwf` rows (with `ws_fixed` and `smooth_below` columns), so it needs
  `ARMS=chm_vwf` and its own job directory; the driver refuses a directory
  that holds another window's or smoothing threshold's results. See the
  [fixed-window control](results/fixed-window-control-results.md).
- **Post hoc arms are registered apart from the paper's twelve**: `MT_ARMS`
  is the paper's arm table and its table scripts iterate it; a later arm
  goes in `MT_POSTHOC_ARMS`, which `paper_sensitivity.R` scores only when
  `ARMS=` names it. The lidaRtRee arm (`detect_lidartree_sweep.R`, four
  labels) is the first: it needs lidaRtRee 4.0.9 in a library named by
  `R_LIBS`, takes each raster from `detect_lasr(return_chm = TRUE)`, so
  that it is the raster the baseline searched in that call, and writes to
  its own job directories. See the
  [lidaRtRee arm](results/lidartree-arm-results.md).
- **Matching** is global nearest-distance greedy 1:1 with a height-consistency
  gate (`greedy_match`), so a short understory stem can't steal a tall
  neighbour's apex. The matcher-robustness study (`matcher_robustness.R`) adds
  hardened drop-ins in `sweep_lib.R`: `match_tol` (per-stem size/uncertainty-scaled
  tolerance),
  `optimal_match` (Hungarian optimal assignment), and a soft 3-D cost, all
  threaded through `score_plot` with the flat-4 m greedy path as the back-compat
  default.

The [HARV/BART expansion is retired](docs/harv-bart-closeout.md), while the
broader benchmark and pipeline remain active. Preserve existing artifacts and
merged safeguards; do not resume acquisition, inquiries or evaluation without
a new explicit decision. The [archived protocol](docs/eastern-preflight-protocol.md)
proposed HARV development and BART held-out validation, but no eligible split
or detector result was produced. Public metadata is not proof of reference
coverage, native density or leaf-on status. Retirement does not clear blockers.
Authenticated field and file inventories plus a HARV-only spatial smoke test
are now complete; all ten count/tile candidates have partial census support.
See the [preflight findings](results/eastern-broadleaf-results.md). Matching
headers do not independently establish field-to-AOP datum accuracy, and no
BART spatial tile or detector result has been inspected.
`neon_spatial_lib.R` derives site frames from metadata and checks LiDAR/RGB
headers. HARV and BART are not UTM 11N. New reference, acquisition, frozen-clip
and RGB-box runs reject unversioned or incompatible caches; use fresh output
roots, preserving historical artifacts. The native QL2 workflow remains
D17-only, and historical crown joins remain restricted to 2021 references.

The [event-specific support audit](results/neon-reference-support-results.md)
reconstructs measured subplot corners, joins exact census events and exposes
target/boundary exclusions. `score_neon_support()` requires explicit detection
CRS and admitted support; all prepared eastern bundles remain diagnostic-only.
The optional polygon path preserves default rectangular scoring. Pooling and
equal-set checks reject mixed support; do not strip provenance to bypass them.
Historical D17 event auditing is read-only and does not regenerate metrics.
The [record-resolution audit](results/neon-reference-resolution-results.md)
explains expected per-bole gaps without changing support. Do not copy related
height/location values, substitute break height, or collapse records without
an explicit individual-level reference policy. Flight candidates are not
verified point contributions when the source-ID crosswalk is unavailable.
The [individual-reference comparison](results/neon-individual-reference-results.md)
applies a declared policy to separate diagnostic rows with explicit measurement
donors. It preserves original bole records and geometry; individual and bole
populations must not be mixed in pooling. No admission blockers are cleared.

The [Open Forest Observatory preflight](results/ofo-preflight-results.md)
checked catalogue stem maps against public 3DEP clouds without running any
detector. It ended no-go for every plot group: no registration method passed
its known-truth test on NEON plots, and the
[protocol](docs/ofo-preflight-protocol.md) allows no further redesign. Do not
write reference tables, freeze clips or run detectors on these plots without
a new protocol; `prepare_ofo_reference.R` refuses groups that are not go. All
outputs live under `<job>/ofo`, and nothing may be written under `<job>/neon`:
the registration stages read the sealed root and check that it is unchanged.
The confirmation stage runs once and refuses a second run. In PDAL pipelines
drop classes with `filters.expression`; `filters.range` joins ranges on one
dimension with "or" and keeps every point. Write 3DEP clouds in LAS point
format 1 when flight dates matter, because compressed formats 6 to 10
corrupted GPS times there.

The [second preflight](results/ofo-preflight-2-results.md) covers the two
groups complete from 10 cm diameter and ended in hold: its test of the same
frozen method against hand-drawn crowns had five credible units per signal
where the [second protocol](docs/ofo-preflight-protocol-2.md) asks for ten.
Hold is the preflight's reading of an inconclusive test; read strictly the
groups are no-go. Either way nothing is authorised: no plot is registered,
and the rules above still apply. Its outputs live under
`<job>/ofo/preflight2`; the first preflight's outputs under
`<job>/ofo/preflight` are read, never rewritten. Niwot Ridge (NIWO) data
there is test-only and is not a benchmark site. The registration constants
(`OFO_REG2`) are frozen by digest; neither protocol allows a redesign. The
study was closed on 18 November 2026 with that decision standing. Preserve
its documents, scripts and outputs; do not resume registration, clip
freezing or evaluation on these plots without a new explicit decision and a
new protocol.

The [HJ Andrews preflight](results/hj-andrews-preflight-results.md) ended in
hold: no public stem positions can be placed, and every tree table of the
Andrews catalogue sits behind a registration form. Registering or writing to
the plot investigators is the repository owner's decision; never decode the
catalogue's download links to step around the form. LAS point format 1 holds
at most seven returns, so keep clouds with more as uncompressed point format
6; the 2020 Forest Service flight over the Andrews records up to nine.

The [UC Santa Cruz plot preflight](results/ucsc-plot-preflight-results.md)
ended no-go: no positional accuracy for the stem map is stated in the two
sources that could be read, and the 2010 paper, which describes how the
plot was set up, could not be read. Do not freeze clips or run detectors on
the plot without a new protocol. Its UTM columns are the plot frame rotated
by the 2006 declination about one published corner (to 7 mm), not an
independent survey of each stem, and every bole that passes the gate
carries its individual's position. Dryad's per-file API route needs a
token; `preflight_ucsc_plot.R` fetches the version archive and checks each
file against the API's SHA-256 digest. Outputs live in their own job
directory (`OUT=`, default `<job>/ucsc_plot_preflight`).

The [repeat-flight preflight](results/repeat-flight-preflight-results.md)
read go for SOAP, TEAK, WREF and ABBY and hold for SJER under its
[protocol](docs/repeat-flight-preflight-protocol.md). A go allows only a
freeze of the later flight's clips to a new root with `OUT=`; no arm runs and
nothing is scored until NEON releases the corrected sampled-area values of
`vst_perplotperyear` (announced for RELEASE-2027). Its outputs live under
`<job>/repeat_flight_preflight`. At SOAP the go is qualified; read the
report's reference reading before any freeze there. Read a NEON flight's
sensor from its L3 processing report, not the product's sensor field. NEON
headers store GPS week time, and the six point-format-7 tiles it read whole
do not separate pulses (see the pulse-thinning bullet above).
The later flights' clips are frozen under the
[comparison protocol](docs/repeat-flight-comparison-protocol.md) to
`<job>/repeat_flight_stage2/neon/frozen_2022`, `frozen_2023` and their `_ql2`
roots, with references of their own reference years in the same job
directory. No arm runs on them before RELEASE-2027 and the protocol's check
B2. The comparison takes its plots from the 2021 adopted population and the
census records, never as plots adopted in both roots: the later references
adopt by census year (ABBY gains four plots and loses one).

## Analyses that branch off the sweep

Five follow-on studies reuse the sweep's ground truth and scoring; each is one
script + one result doc under [`results/`](results/). The
README script table stays canonical — these are the non-obvious invariants
worth knowing before touching them:

- **Calibration/validation split** ([scripts/calval_split.R](scripts/calval_split.R)
  → [calibration-validation-results.md](results/calibration-validation-results.md)):
  tune `(chm_res, vwf_a)` per rung on a stratified calibration subset, then
  report **held-out** F1 — never tune and score on the same plots.
- **Native QL2 cross-check** ([scripts/native_ql2_crosscheck.R](scripts/native_ql2_crosscheck.R)
  → [native-ql2-crosscheck-results.md](results/native-ql2-crosscheck-results.md)):
  pulls the *native* 3DEP cloud per plot (PDAL, 3857 → UTM 11N) to test whether
  decimation-as-simulation holds; [scripts/ept_discovery.R](scripts/ept_discovery.R)
  finds the covering EPT.
- **Temporal sensitivity** ([scripts/temporal_sensitivity.R](scripts/temporal_sensitivity.R) +
  [scripts/validate_heights.R](scripts/validate_heights.R)
  → [temporal-sensitivity-results.md](results/temporal-sensitivity-results.md)):
  `MEAS_YEAR=2021` restricts ground truth to exact-year stems; run it into a
  **distinct `OUT=`** so the ±4 yr baseline survives for the delta.
- **Point-cloud detector arm** ([scripts/detect_pc_sweep.R](scripts/detect_pc_sweep.R)
  → [pointcloud-detector-results.md](results/pointcloud-detector-results.md)):
  lidR lmf-on-points, Li 2012, and lasR point `local_maximum` vs the CHM-VWF
  baseline at native density, scored by crown class for understory recall.
- **Crown-diameter RMSE** ([scripts/crown_metrics_sweep.R](scripts/crown_metrics_sweep.R)
  → [crown-segmentation-results.md](results/crown-segmentation-results.md)):
  five segmenters seeded from shared tree-tops, scored against NEON field
  `maxCrownDiameter`/`ninetyCrownDiameter` (both now carried in
  `ground_truth_stems.csv`).

The post hoc [CanopyRS imagery arm](results/canopyrs-arm-results.md) adds one
invariant: its published checkpoints are never passed to an unrestricted
unpickler. Upstream, which loads with `weights_only=False`, reads only the
`model_only.pth` that `gpu/canopyrs-sm120/extract_model.py` re-saves, first
checked with a `weights_only=True` load.

The [TEMPL crown-mask comparison](results/templ-mask-comparison-results.md)
was scored once into a sealed `<job>/templ_comparison/scores`, which
`score_templ_comparison.R` refuses to overwrite; its labels cover inventoried
trees only, so commission over unlabelled canopy is never counted. TreeisoNet's
driver imports `gpu/TreeAIBox`, which is not in git, so a worktree runs it from
the main checkout's `gpu/`.

## Coordinate-system gotcha

The USGS 3DEP EPT is **EPSG:3857** (Web Mercator); distances there are inflated
~1.32× at this latitude. Window sizes, CHM resolution, and density are all
metric-sensitive, so the PDAL extract reprojects to UTM (`extract.json` →
EPSG:32610) before detection. The lasR-only EPT path stays in 3857 for a fully
native acquisition demo — use it for acquisition benchmarking, not for
metric-faithful parameterization.
