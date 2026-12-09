#!/usr/bin/env Rscript
.bs_ofile <- tryCatch(sys.frame(1)$ofile, error = function(e) NULL)
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (!is.null(.bs_ofile) && length(.bs_ofile) && nzchar(.bs_ofile))
    file.path(dirname(.bs_ofile), "bootstrap.R"),
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])),
                                  "bootstrap.R"),
  file.path("scripts", "bootstrap.R"),
  file.path("..", "..", "scripts", "bootstrap.R"),
  file.path(getwd(), "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found", call. = FALSE)
source(bs[1]); rm(bs, .bs_ofile, .bs_file)

# Comparison of the benchmark's methods with the manual crown labels of the
# Hainan Bawangling release (docs/hainan-mask-audit-protocol.md, Amendment 2
# and its corrections, is the contract). The comparison runs SegmentAnyTree
# and ForestFormer3D, with the bundled predictions as their own row. Stages:
# costs, inputs, gpu (the two methods' containers, one at a time; PRINT=1
# only builds the commands) and score. The stages terrain, heights and cpu
# are refused: the six methods that need heights above ground are not run on
# these plots (terrain source not established). The first two stages run no
# method and read no label:
#
# STAGE=inputs checks the sealed detector inputs, then stages once, under OUT
# (default $CLAUDE_JOB_DIR/hainan/comparison/inputs), the inputs of the runs
# that need no terrain: forestformer3d/<plot>/cloud.laz (a byte copy) and
# segmentanytree/<plot>/geometry.las (the same points uncompressed), each read
# back and described by input.json, and seals OUT with freeze_manifest.csv. It
# writes the staging table next to OUT (staging.csv, staging.json) and stops
# if OUT exists or less than MIN_GB (default 10) GB of memory is available
# before a plot is loaded.
#
# STAGE=costs checks the audit's sealed detector inputs against their seal,
# then measures from their coordinates only (no label field exists in them)
# what each eligible method would be given, measures the same on the nine
# NEON clips of the benchmark's compute-cost record, and scales that record
# to the six plots. It writes under OUT:
#   costs_plots.csv      per plot: points, rectangle, hull area, relief, density,
#                        input sizes, occupied voxels at the models' grids, the
#                        sliding-cylinder load, TreeisoNet's mask blocks, the
#                        points left by Treeiso's 0.05 m decimation
#   costs_anchors.csv    the same measures of the NEON clips, with each arm's
#                        recorded wall time, detection time, peak resident
#                        memory and peak GPU memory
#   costs_estimates.csv  per method and plot: the estimate of wall time, host
#                        and GPU memory, with the scaling rule and its range
#   costs.json           the run record (time, versions, seal check, inputs)
#
# Usage:
#   Rscript scripts/compare_hainan_masks.R STAGE=costs INPUTS=<sealed root>
#     AUDIT=<audit dir> [OUT=<dir>] [NEON_ROOT=<frozen root>]
#     [COST_CELLS=<csv>] [FM_CELLS=<csv>]
#   Rscript scripts/compare_hainan_masks.R STAGE=inputs INPUTS=<sealed root>
#     AUDIT=<audit dir> [OUT=<dir>] [MIN_GB=10]
#   Rscript scripts/compare_hainan_masks.R STAGE=gpu METHOD=forestformer3d AUDIT=...
#     IMAGES=<json> [STORE=<gpu/store>] [PRINT=1]
#   Rscript scripts/compare_hainan_masks.R STAGE=score METHODS=segmentanytree,forestformer3d
#     AUDIT=... RAW=<raw v2 dir>
# Every run takes the lock shared with the TEMPL comparison,
# <repository>/work/locks/mask-comparison.lock (mask_lock_path; LOCK= to
# override in tests only).
# Defaults: OUT = $CLAUDE_JOB_DIR/hainan/comparison/costs; NEON_ROOT, COST_CELLS
# and FM_CELLS under the repository's work directory (work/neon/frozen_2021,
# work/paper_runs/compute_cost/compute_cost_cells.csv,
# work/compute_cost_forestmamba/compute_cost_cells.csv).
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))
source(.find("io_bridge.R"))                 # ff3d_scene_check, for STAGE=check
source(.find("newfor_lib.R"))
source(.find("hainan_lib.R"))
source(.find("mask_score_lib.R"))
source(.find("mask_run_lib.R"))
source(.find("sat_parity_lib.R"))
source(.find("hainan_compare_lib.R"))

# The compute-cost record's plots (results/compute-cost-results.md): site,
# plot and clip side (m); every arm was given the whole buffered clip.
COST_PLOTS <- data.frame(
  site = c("SJER", "SOAP", "SOAP", "TEAK", "TEAK", "WREF", "WREF", "ABBY", "ABBY"),
  plot = c("SJER_046", "SOAP_031", "SOAP_001", "TEAK_043", "TEAK_001", "WREF_070", "WREF_001",
           "ABBY_061", "ABBY_001"),
  side = c(90, 90, 70, 90, 70, 90, 70, 90, 70), stringsAsFactors = FALSE)

# Rates read from the benchmark's dense records (results named), used where
# the NEON clips cannot anchor a method:
DENSE <- list(
  # Treeiso on the FGI-EMIT test plots: wall seconds per vertex of its 0.05 m
  # decimated graph, 262 s / 1,069,764 to 623 s / 2,120,406 (file times).
  treeiso_s_per_vertex = c(2.4e-4, 2.9e-4),
  # ForestFormer3D on FGI-EMIT plot 1001: its fullest cylinder held about
  # 383,000 sampled points at 9,954 MiB allocated and 13,690 MiB reserved.
  ff3d_cyl_max = 383000, ff3d_reserved_mib = 13690,
  # SegmentAnyTree on the dense FGI-EMIT plots: model process 2,885 to 3,444
  # MiB resident, at most 958 MiB GPU reserved.
  sat_rss_mib = c(2885, 3444), sat_gpu_mib = 958)

stage_costs <- function(A) {
  inputs <- A[["INPUTS"]]; audit <- A[["AUDIT"]]
  if (is.null(inputs) || is.null(audit)) stop("costs: INPUTS= and AUDIT= are required",
                                              call. = FALSE)
  work <- file.path(.ROOT, "work")
  out <- if (is.null(A[["OUT"]])) file.path(job_dir(), "hainan", "comparison", "costs") else
    A[["OUT"]]
  neon_root <- if (is.null(A[["NEON_ROOT"]])) file.path(work, "neon", "frozen_2021") else
    A[["NEON_ROOT"]]
  cost_cells <- if (is.null(A[["COST_CELLS"]]))
    file.path(work, "paper_runs", "compute_cost", "compute_cost_cells.csv") else A[["COST_CELLS"]]
  fm_cells <- if (is.null(A[["FM_CELLS"]]))
    file.path(work, "compute_cost_forestmamba", "compute_cost_cells.csv") else A[["FM_CELLS"]]
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  started <- format(Sys.time(), tz = "UTC", usetz = TRUE)
  seal <- hainan_check_seal(inputs)
  plots_csv <- utils::read.csv(file.path(audit, "plots.csv"), stringsAsFactors = FALSE)

  measure <- function(x, y, z) {
    cl <- hainan_cylinder_load(x, y, z, size = 0.2, radius = 16, step = 4)
    bt <- hainan_block_tiles(x, y, z)
    list(vox02 = hainan_voxel_count(x, y, z, 0.2),
         vox_tin = hainan_voxel_count(x, y, z, c(0.1, 0.1, 0.2)),
         dec005 = hainan_voxel_count(x, y, z, 0.05),
         cyl_centres = cl$centres, cyl_total = cl$total, cyl_max = cl$max,
         tiles = bt$tiles, tiles_over_cap = bt$over_cap)
  }
  xyz <- function(path) {
    las <- lidR::readLAS(path, select = "xyz")
    d <- list(x = las@data$X, y = las@data$Y, z = las@data$Z)
    rm(las); gc(verbose = FALSE)
    d
  }

  # The six plots, one at a time, coordinates only.
  rows <- list()
  for (p in plots_csv$plot) {
    laz <- file.path(inputs, p, "cloud.laz")
    d <- suppressWarnings(xyz(laz))
    cm <- hainan_cell_minima(d$x, d$y, d$z)
    m <- measure(d$x, d$y, d$z)
    a <- plots_csv[plots_csv$plot == p, ]
    rows[[p]] <- data.frame(plot = p, points = length(d$x),
      side_x = diff(range(d$x)), side_y = diff(range(d$y)),
      rect_m2 = diff(range(d$x)) * diff(range(d$y)), hull_m2 = a$hull_m2,
      z_range = diff(range(d$z)), relief = diff(range(cm$zmin)),
      points_m2 = length(d$x) / a$hull_m2, laz_bytes = file.size(laz),
      ply_bytes = 24 * length(d$x), m, stringsAsFactors = FALSE)
    rm(d); gc(verbose = FALSE)
  }
  hp <- do.call(rbind, rows)
  if (!all(hp$points == plots_csv$n_points[match(hp$plot, plots_csv$plot)]))
    stop("costs: a plot's point count differs from the audit's", call. = FALSE)

  # The NEON anchors: the same measures on each native raw clip (read only).
  cc <- utils::read.csv(cost_cells, stringsAsFactors = FALSE)
  fm <- utils::read.csv(fm_cells, stringsAsFactors = FALSE)
  arow <- list()
  for (i in seq_len(nrow(COST_PLOTS))) {
    cp <- COST_PLOTS[i, ]
    dir <- file.path(neon_root, cp$site, cp$plot, "native")
    d <- suppressWarnings(xyz(file.path(dir, "clip_rawground.laz")))
    mf <- jsonlite::read_json(file.path(dir, "manifest.json"))
    arow[[i]] <- data.frame(site = cp$site, plot = cp$plot, area_m2 = cp$side^2,
                            points = length(d$x), points_norm = mf$n_norm,
                            points_m2 = mf$pdens, measure(d$x, d$y, d$z),
                            stringsAsFactors = FALSE)
    rm(d); gc(verbose = FALSE)
  }
  an <- do.call(rbind, arow)
  rec <- function(arm, col, src = cc) src[[col]][match(paste(arm, an$plot),
                                                       paste(src$arm, src$plot))]
  for (arm in c("segmentanytree", "forestformer3d", "treeisonet", "li2012", "ptrees", "ams3d")) {
    an[[paste0(arm, "_wall_s")]] <- rec(arm, "wall_s")
    an[[paste0(arm, "_detect_s")]] <- rec(arm, "detect_s")
    an[[paste0(arm, "_rss_mib")]] <- rec(arm, "max_rss_kib") / 1024
    an[[paste0(arm, "_gpu_mib")]] <- rec(arm, "gpu_peak_mib")
  }
  an$forestmamba_wall_s <- rec("forestmamba", "wall_s", fm)
  an$forestmamba_gpu_mib <- rec("forestmamba", "gpu_peak_mib", fm)

  # Estimates. Each rule is stated with the row; `lo` and `hi` bound it.
  est <- list()
  add <- function(method, gpu, rule, wall, lo, hi, rss, gpu_mib, gpu_hi = 1, note = "")
    est[[length(est) + 1L]] <<- data.frame(method = method, plot = hp$plot, gpu = gpu,
      rule = rule, wall_s = round(wall), wall_lo_s = round(lo), wall_hi_s = round(hi),
      host_mib = round(rss), gpu_mib = round(gpu_mib), gpu_hi_mib = round(gpu_hi * gpu_mib),
      note = note, stringsAsFactors = FALSE)
  # SegmentAnyTree: wall time follows area (NEON line).
  f <- stats::lm(segmentanytree_wall_s ~ area_m2, an)
  w <- stats::predict(f, data.frame(area_m2 = hp$hull_m2))
  add("SegmentAnyTree", TRUE, "NEON wall ~ area (line), at the hull area; range x0.75 to x1.5",
      w, 0.75 * w, 1.5 * w, rep(max(DENSE$sat_rss_mib), nrow(hp)),
      rep(max(DENSE$sat_gpu_mib, an$segmentanytree_gpu_mib), nrow(hp)), 1.5,
      "host: model process; the whole container peaked near 11 GB in an earlier run")
  # ForestFormer3D and ForestMamba: wall time follows the sliding-cylinder
  # load; GPU memory follows the fullest cylinder, between NEON and FGI-EMIT.
  gpu_cyl <- function(nmax, neon_mib) pmax(max(neon_mib),
                                            DENSE$ff3d_reserved_mib * nmax / DENSE$ff3d_cyl_max)
  f <- stats::lm(forestformer3d_wall_s ~ cyl_total, an)
  w <- stats::predict(f, data.frame(cyl_total = hp$cyl_total))
  add("ForestFormer3D", TRUE,
      "NEON wall ~ total cylinder load (line); GPU: reserved memory in proportion to the fullest cylinder, FGI-EMIT plot 1001 as anchor; range x0.5 to x2",
      w, 0.5 * w, 2 * w, rep(6000, nrow(hp)), gpu_cyl(hp$cyl_max, an$forestformer3d_gpu_mib),
      2, "host: container 3.7 to 5.8 GB on dense FGI-EMIT plots")
  f <- stats::lm(forestmamba_wall_s ~ cyl_total, an)
  w <- stats::predict(f, data.frame(cyl_total = hp$cyl_total))
  add("ForestMamba", TRUE,
      "NEON wall ~ total cylinder load (line); GPU as ForestFormer3D (no dense record); range x0.5 to x3",
      w, 0.5 * w, 3 * w, rep(6000, nrow(hp)), gpu_cyl(hp$cyl_max, an$forestmamba_gpu_mib),
      2, "conditional on the terrain test; no ForestMamba record beyond NEON clips")
  # TreeisoNet: wall time follows its mask blocks; GPU memory is constant.
  r <- stats::median(an$treeisonet_wall_s / an$tiles)
  w <- r * hp$tiles
  # Its NEON resident memory is mostly fixed (Python, PyTorch, the CUDA
  # context); 1 KiB per point is a generous allowance for its per-point arrays.
  add("TreeisoNet", TRUE,
      "NEON median wall per 12.8 m mask block x blocks; range x0.5 to x3; host: NEON peak + 1 KiB per point",
      w, 0.5 * w, 3 * w, max(an$treeisonet_rss_mib) + hp$points / 1024,
      rep(max(an$treeisonet_gpu_mib), nrow(hp)), 1, "conditional on the terrain test")
  # Treeiso: the FGI-EMIT rate per decimated vertex.
  w <- mean(DENSE$treeiso_s_per_vertex) * hp$dec005
  add("Treeiso", FALSE, "FGI-EMIT wall per 0.05 m vertex x vertices; range x0.75 to x2",
      w, 0.75 * w, 2 * w, NA, NA,
      note = "conditional on the terrain test; memory never recorded; see the merge defect")
  # Classical R segmenters: NEON detection time per point, scaled by points
  # with exponents 1 (lo) and 1.7 (hi), plus R and reading the plot.
  n_med <- stats::median(an$points_norm)
  for (arm in c("li2012", "ptrees", "ams3d")) {
    det <- an[[paste0(arm, "_detect_s")]]; rss <- an[[paste0(arm, "_rss_mib")]]
    t1 <- stats::median(det) * hp$points / n_med
    t2 <- stats::median(det) * (hp$points / n_med)^1.7
    if (arm == "ams3d") t2 <- t2 * hp$points_m2 / stats::median(an$points_m2)
    over <- stats::median(an[[paste0(arm, "_wall_s")]] - det)
    nm <- c(li2012 = "Li 2012", ptrees = "ptrees", ams3d = "AMS3D")[[arm]]
    add(nm, FALSE,
        paste("NEON median detection time x (points ratio)^p, p = 1 (lo) to 1.7 (hi)",
              if (arm == "ams3d") "x density ratio (hi)" else "", "+ start-up"),
        over + sqrt(t1 * t2), over + t1, over + t2,
        230 + (max(rss) - 230) * hp$points / n_med, NA,
        note = "conditional on the terrain test")
  }
  es <- do.call(rbind, est)

  utils::write.csv(hp, file.path(out, "costs_plots.csv"), row.names = FALSE)
  utils::write.csv(an, file.path(out, "costs_anchors.csv"), row.names = FALSE)
  utils::write.csv(es, file.path(out, "costs_estimates.csv"), row.names = FALSE)
  git <- tryCatch(system2("git", c("-C", .ROOT, "rev-parse", "HEAD"), stdout = TRUE),
                  error = function(e) NA_character_)
  jsonlite::write_json(list(stage = "costs", started_utc = started,
    finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), git_head = git,
    r = R.version.string, lidR = as.character(utils::packageVersion("lidR")),
    inputs = normalizePath(inputs), inputs_manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256,
    inputs_files_verified = nrow(seal), audit = normalizePath(audit),
    neon_root = normalizePath(neon_root), cost_cells = normalizePath(cost_cells),
    fm_cells = normalizePath(fm_cells), fields_read = c("X", "Y", "Z"),
    methods_run = 0L, labels_read = 0L),
    file.path(out, "costs.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat(sprintf("costs: %d plots, %d anchors -> %s\n", nrow(hp), nrow(an), out))
  invisible(list(plots = hp, anchors = an, estimates = es))
}

stage_inputs <- function(A) {
  inputs <- A[["INPUTS"]]; audit <- A[["AUDIT"]]
  if (is.null(inputs) || is.null(audit)) stop("inputs: INPUTS= and AUDIT= are required",
                                              call. = FALSE)
  out <- if (is.null(A[["OUT"]])) file.path(job_dir(), "hainan", "comparison", "inputs") else
    A[["OUT"]]
  min_gb <- if (is.null(A[["MIN_GB"]])) 10 else as.numeric(A[["MIN_GB"]])
  plots <- utils::read.csv(file.path(audit, "plots.csv"), stringsAsFactors = FALSE)
  plots <- plots$plot[plots$admitted]
  started <- format(Sys.time(), tz = "UTC", usetz = TRUE)
  tab <- hainan_stage_detector(inputs, out, plots, min_gb = min_gb)
  utils::write.csv(tab, file.path(dirname(out), "staging.csv"), row.names = FALSE)
  git <- tryCatch(system2("git", c("-C", .ROOT, "rev-parse", "HEAD"), stdout = TRUE),
                  error = function(e) NA_character_)
  jsonlite::write_json(list(stage = "inputs", started_utc = started,
    finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), git_head = git,
    r = R.version.string, lidR = as.character(utils::packageVersion("lidR")),
    rlas = as.character(utils::packageVersion("rlas")), inputs = normalizePath(inputs),
    inputs_manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256, out = normalizePath(out),
    out_manifest_sha256 = frozen_sha256(file.path(out, "freeze_manifest.csv")),
    plots = plots, methods_run = 0L, labels_read = 0L),
    file.path(dirname(out), "staging.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat(sprintf("inputs: %d staged files -> %s\n", nrow(tab), out))
  invisible(tab)
}

job_dir <- function() Sys.getenv("CLAUDE_JOB_DIR", file.path(getwd(), "work"))

# Paths shared by the later stages; every default lies under the job's
# hainan/comparison directory.
.paths <- function(A) {
  cmp <- file.path(job_dir(), "hainan", "comparison")
  arg <- function(k, d) if (is.null(A[[k]])) d else A[[k]]
  list(inputs = arg("INPUTS", NA), audit = arg("AUDIT", NA), raw = arg("RAW", NA),
       files = arg("FILES", file.path(.ROOT, "docs", "hainan-release-files.json")),
       terrain = arg("TERRAIN", file.path(cmp, "terrain")),
       heights = arg("HEIGHTS", file.path(cmp, "height_inputs")),
       staged = arg("STAGED", file.path(cmp, "inputs")),
       runs = arg("RUNS", file.path(cmp, "runs")), out = arg("OUT", NA),
       lock = arg("LOCK", mask_lock_path(.ROOT)),
       min_gb = as.numeric(arg("MIN_GB", 10)))
}
.need <- function(P, keys) for (k in keys) if (is.na(P[[k]]))
  stop("compare_hainan_masks: ", toupper(k), "= is required", call. = FALSE)
.admitted_plots <- function(P) {
  pl <- utils::read.csv(file.path(P$audit, "plots.csv"), stringsAsFactors = FALSE)
  pl$plot[pl$admitted]
}

# The six methods that need heights above ground or a ground class are not
# run on these plots, and the terrain test is not run (Amendment 2, the
# correction of 8 December 2026 on the second review): the release holds no
# ground class and few ground returns, and the synthetic evidence shows that
# no test, label-free or reading the labels, can establish that a derived
# terrain is right on these plots. The stages are refused so that nothing
# runs them by accident; their library code and tests remain as the record.
HAINAN_NO_TERRAIN <- paste("terrain source not established: the six methods that need heights",
  "above ground are not run on these plots and the terrain test is not run (Amendment 2,",
  "correction of 8 December 2026 on the second review)")
stage_refused <- function(A) stop("compare_hainan_masks: ", HAINAN_NO_TERRAIN, call. = FALSE)

# The methods this comparison runs.
HAINAN_RUN_METHODS <- c("segmentanytree", "forestformer3d")

# STAGE=gpu METHOD=segmentanytree|forestformer3d: runs the method's container
# on every plot, one at a time, under the shared lock and the memory gate,
# with its timeout and a receipt per plot (hainan_run_gpu); with PRINT=1 the
# commands are only built, written and printed. IMAGES= a JSON of image IDs;
# STORE= the main checkout's gpu/store. SegmentAnyTree also needs the passing
# parity record (sat_parity_record_path) and this study's passing plumbing
# record for the same image.
stage_gpu <- function(A) {
  P <- .paths(A); .need(P, "audit")
  m <- A[["METHOD"]]
  if (is.null(m) || !m %in% HAINAN_RUN_METHODS) {
    if (!is.null(m) && m %in% HAINAN_HEIGHT_METHODS) stop("compare_hainan_masks: ", HAINAN_NO_TERRAIN,
                                                         call. = FALSE)
    stop("compare_hainan_masks: METHOD= segmentanytree or forestformer3d", call. = FALSE)
  }
  rd <- function(k) if (is.null(A[[k]])) NULL else jsonlite::read_json(A[[k]], simplifyVector = TRUE)
  cfg <- list(gpu = file.path(.ROOT, "gpu"),
              store = if (is.null(A[["STORE"]])) file.path(.ROOT, "gpu", "store") else A[["STORE"]],
              user = mask_user(), images = unlist(rd("IMAGES")),
              parity = sat_parity_record(sat_parity_record_path(.ROOT)),
              plumbing = if (file.exists(hainan_plumbing_path(job_dir())))
                jsonlite::read_json(hainan_plumbing_path(job_dir()), simplifyVector = TRUE),
              smoke = sat_parity_record(if (is.null(A[["SMOKE"]])) ff3d_smoke_record_path(.ROOT)
                                        else A[["SMOKE"]]))
  route <- HAINAN_ROUTES[HAINAN_ROUTES$method == m, ]
  cmds <- lapply(.admitted_plots(P), function(p)
    c(list(plot = p), hainan_gpu_command(m, file.path(P$staged, m, p, route$staged),
                                         file.path(P$runs, m, p), cfg)))
  dir.create(file.path(dirname(P$runs), "commands"), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(cmds, file.path(dirname(P$runs), "commands", paste0(m, ".json")),
                       auto_unbox = TRUE, pretty = TRUE)
  if (identical(A[["PRINT"]], "1")) {
    for (cm in cmds) cat(cm$plot, ":", paste(shQuote(cm$argv), collapse = " "), "\n")
    return(invisible(cmds))
  }
  seal <- .check_staged(P$staged)
  cat(sprintf("staged inputs: %d files sealed by %s\n", nrow(seal), substr(seal_sha(P$staged), 1, 12)))
  rec <- hainan_run_gpu(cmds, m, P$lock)
  for (r in rec) cat(sprintf("%s %s: %s (exit %s, %.0f s)\n", m, r$plot, r$status,
                             format(r$exit), r$seconds))
  .check_staged(P$staged)
  cat("staged inputs unchanged after the runs\n")
  invisible(rec)
}

seal_sha <- function(root) frozen_sha256(file.path(root, "freeze_manifest.csv"))

# Checks the staged root before and after the GPU runs: it is the root the
# staging record (staging.json beside it) names, its manifest hashes to the
# value recorded there, and every sealed file is unchanged; the audit's own
# sealed root it was copied from still hashes to the audit's record.
.check_staged <- function(staged) {
  rec <- file.path(dirname(staged), "staging.json")
  if (!file.exists(rec)) stop("compare_hainan_masks: no staging record ", rec, call. = FALSE)
  st <- jsonlite::read_json(rec, simplifyVector = TRUE)
  if (!identical(normalizePath(staged), st$out))
    stop("compare_hainan_masks: the staging record names ", st$out, ", not ", staged,
         call. = FALSE)
  if (!identical(st$inputs_manifest_sha256, HAINAN_INPUTS_MANIFEST_SHA256))
    stop("compare_hainan_masks: the staging record's source is not the audit's", call. = FALSE)
  hainan_check_seal(st$inputs, HAINAN_INPUTS_MANIFEST_SHA256)
  hainan_check_seal(staged, st$out_manifest_sha256)
}

# STAGE=check METHOD=<method>: Amendment 2's checks on the method's runs,
# without the labels (hainan_check_runs); writes checks/<method>.csv beside
# the runs and stops when a run failed or its output does not give one label
# per source point.
stage_check <- function(A) {
  P <- .paths(A); .need(P, "audit")
  m <- A[["METHOD"]]
  if (is.null(m) || !m %in% HAINAN_RUN_METHODS)
    stop("compare_hainan_masks: METHOD= segmentanytree or forestformer3d", call. = FALSE)
  route <- HAINAN_ROUTES[HAINAN_ROUTES$method == m, ]
  given <- function(m, p) .hainan_read_input(file.path(P$staged, m, p, route$staged))@data[
    , c("X", "Y", "Z", HAINAN_INDEX_FIELD), with = FALSE]
  ck <- hainan_check_runs(P$runs, m, .admitted_plots(P), given,
                          input = function(m, p) file.path(P$staged, m, p, route$staged))
  if (m == "segmentanytree") {      # its checkpoint is inside the image: part (a) read it
    pr <- sat_parity_record(sat_parity_record_path(.ROOT))
    ok <- !is.null(pr) && isTRUE(pr$pass) & ck$image_id %in% pr$image_id
    ck$checkpoint_sha256[ok] <- paste0("PointGroup-PAPER.pt=", pr$checkpoint_sha256, " (in the image)")
  }
  out <- file.path(dirname(P$runs), "checks"); dir.create(out, showWarnings = FALSE)
  utils::write.csv(ck, file.path(out, paste0(m, ".csv")), row.names = FALSE)
  print(ck[, c("plot", "status", "seconds", "container_peak_mib", "gpu_peak_used_mib", "points",
               "rows_labelled", "n_missing", "assigned", "instances", "problem")], row.names = FALSE)
  bad <- ck$status != "ok" | !is.na(ck$problem) | is.na(ck$rows_labelled) |
    ck$rows_labelled != ck$points | is.na(ck$n_missing) | ck$n_missing > 0
  if (any(bad)) stop("compare_hainan_masks: runs fail the checks: ",
                     paste(ck$plot[bad], collapse = ", "), call. = FALSE)
  invisible(ck)
}

# STAGE=score METHODS=<list>: scores every stored run and the bundled
# predictions under the four variants, pools over the declared plots with the
# plot-bootstrap intervals, and makes the declared contrast and the
# descriptions (hainan_stage_score). Before anything is read: the release
# files against the pinned list, the staged inputs' seal, the six declared
# plots admitted, and every run's checks clean (STAGE=check). Writes
# score.json beside the tables (settings, plots, checks, git head, times).
# OUT defaults to <job>/hainan/comparison/scores and must not hold a scoring.
stage_score <- function(A) {
  P <- .paths(A); .need(P, c("audit", "raw"))
  methods <- if (is.null(A[["METHODS"]])) character() else strsplit(A[["METHODS"]], ",")[[1]]
  if (length(setdiff(methods, HAINAN_RUN_METHODS)))
    stop("compare_hainan_masks: only segmentanytree and forestformer3d are scored; ",
         HAINAN_NO_TERRAIN, call. = FALSE)
  given <- function(m, p) {
    r <- HAINAN_ROUTES[HAINAN_ROUTES$method == m, ]
    f <- if (r$input == "detector") file.path(P$staged, sub("_heights$", "", m), p, r$staged) else
      file.path(P$heights, p, "height.laz")
    .hainan_read_input(f)@data[, c("X", "Y", "Z", HAINAN_INDEX_FIELD), with = FALSE]
  }
  out <- if (is.na(P$out)) file.path(dirname(P$runs), "scores") else P$out
  plots <- .admitted_plots(P)
  if (!setequal(plots, HAINAN_PLOTS))
    stop("compare_hainan_masks: the admitted plots are not the six declared", call. = FALSE)
  t0 <- Sys.time()
  hainan_check_raw(P$raw, plots, hainan_release_files(P$files))
  seal <- .check_staged(P$staged)
  for (m in methods) {
    f <- file.path(dirname(P$runs), "checks", paste0(m, ".csv"))
    if (!file.exists(f)) stop("compare_hainan_masks: no run checks for ", m, call. = FALSE)
    ck <- utils::read.csv(f, stringsAsFactors = FALSE)
    if (!setequal(ck$plot, plots) || any(ck$status != "ok") || any(!is.na(ck$problem)) ||
        any(ck$n_missing != 0) || any(ck$rows_labelled != ck$points))
      stop("compare_hainan_masks: the run checks of ", m, " are not clean", call. = FALSE)
    now <- vapply(file.path(P$runs, m, ck$plot,
                            HAINAN_ROUTES$output[HAINAN_ROUTES$method == m]), frozen_sha256, "")
    if (any(now != ck$output_sha256))
      stop("compare_hainan_masks: an output of ", m, " changed since its check", call. = FALSE)
  }
  res <- hainan_stage_score(P$raw, P$audit, P$runs, methods, out, plots, given)
  .check_staged(P$staged)
  head <- tryCatch(system2("git", c("-C", .ROOT, "rev-parse", "HEAD"), stdout = TRUE),
                   error = function(e) NA_character_)
  jsonlite::write_json(list(
    stage = "score", methods = methods, plots = plots, draws = HAINAN_DRAWS, seed = HAINAN_SEED,
    filter = HAINAN_FILTER, gate = HAINAN_IOU_GATE, commission_share = HAINAN_COMMISSION,
    unlabelled = HAINAN_UNLABELLED, contrast = as.list(HAINAN_CONTRAST),
    checks = list(raw_files = "match the pinned list", staged_seal = nrow(seal),
                  reconcile = "every plot reconciles with the audit; totals equal",
                  run_checks = "clean", scorer_identities = "held (the scorer stops otherwise)"),
    missing_runs = res$missing, git_head = head,
    started_utc = format(t0, tz = "UTC", usetz = TRUE),
    finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)),
    file.path(out, "score.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat(sprintf("score: %d rows -> %s; missing runs: %s\n", nrow(res$scores), out,
              paste(res$missing, collapse = ", ")))
  if (!is.null(res$contrast))
    print(res$contrast[, c("variant", "unlabelled", "declared", "reading", "pooled_a", "pooled_b",
                           "pooled_diff", "lo", "hi", "above", "below", "p_signflip")],
          row.names = FALSE)
  invisible(res)
}

run_main <- function() {
  A <- hainan_args(commandArgs(TRUE), c("STAGE", "INPUTS", "AUDIT", "OUT", "NEON_ROOT",
                                        "COST_CELLS", "FM_CELLS", "MIN_GB", "RAW", "FILES",
                                        "TERRAIN", "HEIGHTS", "STAGED", "RUNS", "LOCK", "METHOD",
                                        "METHODS", "PYTHON", "IMAGES", "STORE", "PRINT", "SMOKE"),
                   "compare_hainan_masks")
  stage <- if (is.null(A[["STAGE"]])) "costs" else A[["STAGE"]]
  f <- list(costs = stage_costs, inputs = stage_inputs, terrain = stage_refused,
            heights = stage_refused, cpu = stage_refused, gpu = stage_gpu, check = stage_check,
            score = stage_score)[[stage]]
  if (is.null(f)) stop("compare_hainan_masks: STAGE= costs, inputs, terrain, heights, cpu, gpu",
                       " or score", call. = FALSE)
  f(A)
}

# R reads a script one top-level expression at a time, so a script edited
# while it runs is read on from the old byte offset when run_main() returns
# (on 8 December 2026 that raised a parse error after the SegmentAnyTree
# runs). Ending the process in the same expression reads nothing further.
if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
