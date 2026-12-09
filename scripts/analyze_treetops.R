#!/usr/bin/env Rscript
.ta_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
ta_bs <- Find(file.exists, c(
  if (length(.ta_file)) file.path(dirname(sub("^--file=", "", .ta_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(ta_bs)) stop("bootstrap.R not found")
source(ta_bs[1]); rm(ta_bs, .ta_file)
# fixed_window_control.R brings baseline_smoothing_sensitivity.R (BS_*, bs_*),
# sweep_lib.R (plot_half, score_plot), model_bench_lib.R (frozen_*) and
# master_tables_lib.R (mt_*, MT_*); its own run block does not execute here.
source(.find("fixed_window_control.R"))
# The trial's configurations and pinned package (TT_*).
source(.find("treetops_lib.R"))

# Pooling and tables of the TREETOPS trial, as declared in
# docs/treetops-trial-protocol.md with its Amendment 1: get_TREETOPS() on the
# baseline's unsmoothed lasR canopy model at the five thinned levels (8, 4,
# 3.2, 2 and 1 points/m2), four configurations of finalize_TREETOPS()
# (TT_CONFIGS; the primary is `treetops`), against four comparators read from
# their own job directories and never re-run: CHM-VWF with its smoothing off
# (chm_vwf_unsmoothed, detector chm_vwf of NOSMOOTH= and NOSMOOTH_QL2=; the
# primary comparator), CHM-VWF as declared (chm_vwf, CLAUDE_JOB_DIR and QL2=),
# stock multichm (multichm, the same) and the lidaRtRee arm's primary
# configuration (lidartree, LIDARTREE=<dir>/lidartree and lidartree_ql2).
# Levels 8, 4, 2 and 1 come from the 2021 root's job directories (part main,
# <RUNS>/treetops), 3.2 from the QL2 root's (part ql2, <RUNS>/treetops_ql2).
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/analyze_treetops.R RUNS=<dir> [NOSMOOTH=..] [QL2=..]
#     [NOSMOOTH_QL2=..] [LIDARTREE=..] [FROZEN_ROOT=..] [FROZEN_ROOT_QL2=..] [NULL_TOLS=4,2]
#     [REPEAT=<dir>] [OUT=<dir>] [ALLOW_MISSING=0|1]
# NOSMOOTH defaults to <job dir>/../paper_runs_nosmooth, QL2 to
# <job dir>/../paper_runs_ql2, NOSMOOTH_QL2 to <NOSMOOTH>_ql2, LIDARTREE to
# <job dir>/../lidartree_runs, FROZEN_ROOT to <job dir>/neon/frozen_2021,
# FROZEN_ROOT_QL2 to <QL2>/neon/frozen_2021_ql2 and OUT to <RUNS>/analysis.
# REPEAT= names the RUNS of a second detect run. ALLOW_MISSING=1 leaves the
# chance-null or census tables out when their inputs are missing (otherwise the
# script stops). Unknown names stop. Reads only; writes nothing outside OUT and
# refuses an OUT inside a directory it reads. Its earlier outputs in OUT are
# deleted first and OUT/ANALYSIS_INCOMPLETE marks a run that has not finished.
#
# Checks run first and go to treetops_checks.csv (check, item, part, arm,
# cells, identical, within_slack, failed, stops, detail); the script stops
# after writing it when a row with stops = TRUE failed. The protocol's six:
#   raster      the baseline tops of the lasR call that made each raster
#               (treetops_parity.csv) repeat the unsmoothed baseline's cells of
#               NOSMOOTH (NOSMOOTH_QL2 at 3.2): equal n_ref and TP, n_det and
#               tp_core within one (fw_compare_cells); failed cells left out
#   ql2_native  not applicable: native density is not run (reported row)
#   root_stamp  every detection directory read carries its sealed root's stamp
#   support     at every level every arm holds the plots of chm_vwf with its
#               n_ref per cell, after the failed cells of the trial are removed
#               for every arm
#   nesting     in every cell each top of treetops_hmin5 is a top of
#               treetops, of treetops one of treetops_d25, and of that one of
#               treetops_d15 (persisted tops, 1 mm)
#   package     every TREETOPS result row and call record carries the pinned
#               source SHA-256
# Additional, also stopping: complete (every cell of treetops_cells.tsv has a
# record), markers (every scored cell's markers are stored), replay (the
# repaired filter of Amendment 2, replayed on the stored markers, keeps the
# package's own tops in every cell where neither defect applied) and, with
# the nulls, the observed F1 of the 4 m null cells equals the pooled result
# rows.
#
# Pooling: per level one set of master-table resamples W (mt_plot_weights,
# 1,000 draws, plots within site, seed MT_SEED) shared by every arm, scope
# and metric; summed counts (recall = sum TP / sum n_ref, precision = sum
# tp_core / sum n_det); differences paired over the same draws. Pairs: each
# configuration minus each comparator, and each other configuration minus the
# primary. Outputs under OUT (prefix treetops_):
#   pooled             scope, rung, pulses_m2, arm, n_plots, n_ref, n_det, TP,
#                      tp_core, metric (recall|precision|F1|n_det), estimate,
#                      lower, upper; scopes five sites, each region, each site
#   contrasts          scope, rung, n_plots, reference, arm, metric (recall|
#                      precision|F1|n_det), estimate, lower, upper, det_ratio,
#                      reading (the primary comparison only: treetops minus
#                      chm_vwf_unsmoothed, F1, five sites)
#   primary_adjusted   the primary differences with Bonferroni intervals over
#                      the levels run (20,000 resamples, seed MT_SEED)
#   strata, strata_contrasts  recall by crown class and layer (round(rec * n)
#                      per class), five sites and each region
#   corrected, corrected_contrasts  tol, scope, rung, arm, metric (F1|null_F1|
#                      null_share|F1_corrected): the chance null of 200 shifts
#                      per cell, corrected F1 = (F1 - null F1) / (1 - null F1)
#                      per draw; differences in F1 and F1_corrected
#   null_recall        tol, scope, rung, arm, stratum (all|overstory|
#                      understory), metric (recall|null_recall|recall_above_null)
#   census, census_contrasts  inside the censused subplot interiors of the
#                      headline declaration, resamples drawn over each level's
#                      censused plots
#   heights            scope, rung, arm: persisted detections in the plot core
#                      box and the share of them below 5 m
#   calls              time and peak memory of the calls by level, site, plot
#                      type and level x plot type, with the failures by limit
#   notes              cells where finalize_TREETOPS() kept no top, and why
#   defects            Amendment 2: per configuration and level, the cells in
#                      which each defect of finalize_TREETOPS() applied (1: no
#                      two markers within the distance, so nothing is kept; 2:
#                      an empty result, which stops with an error) and those in
#                      which the repaired filter keeps other tops
#   repaired, repaired_contrasts  Amendment 2's sensitivity: each configuration
#                      with the repaired filter beside the declared one (scope
#                      five sites and each region, the level's resamples) and
#                      repaired minus declared; a cell where the two keep other
#                      tops is scored as the driver scores
#   failures_all       every failure row of both job directories
#   repeat, repeat_cells  (REPEAT=) the second run against the first, on the
#                      sites and cells the second run lists (the protocol's
#                      repeat may cover two sites only): per configuration and
#                      level, then cell by cell
#   repeat_rasters     (REPEAT=; added after the first score) per cell, the
#                      rasters handed to the package in both runs: identical
#                      files (SHA-256), raster cells differing, largest
#                      difference, and whether the markers are identical
#   tables.md          the tables as markdown, from these CSV files alone
# With <RUNS>/run_parts.csv (start, parallel: the time each part of the
# detection run started and its calls in parallel), the calls table adds the
# calls of each part, placed by the time their cell record was written.

## ---- constants -------------------------------------------------------------------------
TA_COMPARATORS <- c("chm_vwf_unsmoothed", "chm_vwf", "multichm", "lidartree")
TA_REFERENCE <- "chm_vwf_unsmoothed"   # the primary comparator
TA_SUPPORT_REF <- "chm_vwf"            # the reference of the support check
TA_ARMS <- c(TA_COMPARATORS, TT_CONFIGS$arm)
TA_LABELS <- c(chm_vwf_unsmoothed = "CHM-VWF, smoothing off", chm_vwf = "CHM-VWF", multichm = "multichm",
               lidartree = "lidaRtRee", treetops = "TREETOPS", treetops_hmin5 = "TREETOPS, 5 m cutoff",
               treetops_d25 = "TREETOPS, 2.5 m spacing", treetops_d15 = "TREETOPS, 1.5 m spacing")
TA_SECONDARY <- setdiff(TT_CONFIGS$arm, TT_PRIMARY)
TA_PAIRS <- rbind(
  data.frame(arm = rep(TT_CONFIGS$arm, each = length(TA_COMPARATORS)),
             reference = rep(TA_COMPARATORS, nrow(TT_CONFIGS)), stringsAsFactors = FALSE),
  data.frame(arm = TA_SECONDARY, reference = TT_PRIMARY, stringsAsFactors = FALSE))
TA_PARTS <- c("main", "ql2")
TA_JOBS <- c(main = "treetops", ql2 = "treetops_ql2")
TA_PART_RUNGS <- list(main = c("8", "4", "2", "1"), ql2 = "3.2")
TA_ORDER <- c("8", "4", "3.2", "2", "1")
TA_SCOPES <- FW_SCOPES                  # five sites, each region, each site
TA_STRATA <- c("dominant", "codominant", "intermediate", "suppressed", "overstory", "understory")
TA_METRICS <- c("recall", "precision", "F1")
TA_SLACK <- 1
TA_ARGS <- c("RUNS", "NOSMOOTH", "QL2", "NOSMOOTH_QL2", "LIDARTREE", "FROZEN_ROOT", "FROZEN_ROOT_QL2",
             "NULL_TOLS", "REPEAT", "OUT", "ALLOW_MISSING")
TA_ROW_COLS <- c("site", "plot", "rung", "frdens", "n_ref", "n_det", "TP", "precision", MT_STRATUM_COLS)
TA_TT_COLS <- c("n_apex", "n_markers", "secs", "peak_mb", "note", "source_sha256")
TA_CENSUS_COLS <- c("site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core", "support_id")
TA_NULL_COLS <- c("variant", "site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core",
                  "n_over", "tp_over", "n_under", "tp_under")
TA_CHECK_COLS <- c("check", "item", "part", "arm", "cells", "identical", "within_slack", "failed", "stops",
                   "detail")
TA_READINGS <- c(higher = "TREETOPS scores higher", lower = "TREETOPS scores lower",
                 none = "no measurable difference")
TA_TABLES <- c("checks", "pooled", "contrasts", "primary_adjusted", "strata", "strata_contrasts", "corrected",
               "corrected_contrasts", "null_recall", "census", "census_contrasts", "heights", "calls", "notes",
               "failures_all", "defects", "repaired", "repaired_contrasts", "repeat", "repeat_cells", "repeat_rasters")
TA_INCOMPLETE <- "ANALYSIS_INCOMPLETE"
TA_NONE <- "–"

## ---- configuration ---------------------------------------------------------------------
ta_args <- function(args = commandArgs(TRUE)) {
  a <- strsplit(args, "=", fixed = TRUE)
  setNames(lapply(a, function(x) paste(x[-1], collapse = "=")), vapply(a, function(x) x[1], ""))
}

ta_config <- function(A, d) {
  bad <- setdiff(names(A), TA_ARGS)
  if (length(bad)) stop("Unknown argument(s): ", paste(bad, collapse = ", "))
  get <- function(k) { v <- A[[k]]; if (is.null(v) || !nzchar(v)) NULL else v }
  runs <- get("RUNS")
  if (is.null(runs)) stop("RUNS=<dir holding treetops and treetops_ql2> is required")
  tols <- suppressWarnings(as.numeric(strsplit(if (is.null(get("NULL_TOLS"))) "4,2" else get("NULL_TOLS"),
                                               ",", fixed = TRUE)[[1]]))
  if (!length(tols) || anyNA(tols) || any(tols <= 0) || anyDuplicated(tols))
    stop("NULL_TOLS must list distinct positive radii in metres")
  allow <- if (is.null(get("ALLOW_MISSING"))) "0" else get("ALLOW_MISSING")
  if (!allow %in% c("0", "1")) stop("ALLOW_MISSING must be 0 or 1")
  rep_dir <- get("REPEAT")
  if (!is.null(rep_dir) && identical(sub("/+$", "", fw_abs(rep_dir)), sub("/+$", "", fw_abs(runs))))
    stop("REPEAT must name another directory than RUNS")
  ns <- if (is.null(get("NOSMOOTH"))) file.path(dirname(d), "paper_runs_nosmooth") else get("NOSMOOTH")
  ql2 <- if (is.null(get("QL2"))) file.path(dirname(d), "paper_runs_ql2") else get("QL2")
  list(job = d, nosmooth = ns, job_ql2 = ql2,
       nosmooth_ql2 = if (is.null(get("NOSMOOTH_QL2"))) paste0(sub("/+$", "", ns), "_ql2") else get("NOSMOOTH_QL2"),
       lidartree = if (is.null(get("LIDARTREE"))) file.path(dirname(d), "lidartree_runs") else get("LIDARTREE"),
       runs = runs, root = frozen_root(d, get("FROZEN_ROOT")),
       root_ql2 = if (is.null(get("FROZEN_ROOT_QL2"))) file.path(ql2, "neon", "frozen_2021_ql2") else
         get("FROZEN_ROOT_QL2"),
       tols = tols, repeat_dir = rep_dir, out = if (is.null(get("OUT"))) file.path(runs, "analysis") else get("OUT"),
       allow_missing = allow == "1", sites = SITES)
}

ta_job <- function(runs, part) file.path(runs, unname(TA_JOBS[part]))
ta_name <- function(p) basename(sub("/+$", "", p))

# One row per arm and part: job directory, results file, detector label,
# detection directory and sealed root.
ta_sources <- function(cfg, runs = cfg$runs) {
  rows <- list()
  for (part in TA_PARTS) {
    q <- part == "ql2"
    add <- function(arm, job, file, detector, det_dir)
      rows[[length(rows) + 1]] <<- data.frame(arm = arm, part = part, job = job, file = file, detector = detector,
                                              det_dir = det_dir, stringsAsFactors = FALSE)
    add("chm_vwf_unsmoothed", if (q) cfg$nosmooth_ql2 else cfg$nosmooth, "lidrplugins_results.csv", "chm_vwf",
        "chm_vwf_detections")
    add("chm_vwf", if (q) cfg$job_ql2 else cfg$job, "lidrplugins_results.csv", "chm_vwf", "chm_vwf_detections")
    add("multichm", if (q) cfg$job_ql2 else cfg$job, "lidrplugins_results.csv", "multichm", "multichm_detections")
    add("lidartree", file.path(cfg$lidartree, if (q) "lidartree_ql2" else "lidartree"), "lidartree_results.csv",
        "lidartree", "lidartree_detections")
    for (a in TT_CONFIGS$arm) add(a, ta_job(runs, part), "treetops_results.csv", a, paste0(a, "_detections"))
  }
  x <- do.call(rbind, rows)
  x$root <- ifelse(x$part == "ql2", cfg$root_ql2, cfg$root)
  x$name <- vapply(x$job, ta_name, "", USE.NAMES = FALSE)
  x
}

## ---- readers ---------------------------------------------------------------------------
ta_read_csv <- function(f) {
  if (!file.exists(f)) stop("No file at ", f)
  if (!file.size(f)) return(NULL)
  hdr <- names(utils::read.csv(f, nrows = 1, check.names = FALSE))
  cc <- intersect(c("site", "plot", "plotType", "detector", "rung", "variant", "support_id", "stage", "limit",
                    "message", "note", "status", "source_sha256"), hdr)
  utils::read.csv(f, stringsAsFactors = FALSE, check.names = FALSE,
                  colClasses = if (length(cc)) setNames(rep("character", length(cc)), cc) else NA)
}
ta_key <- function(x, cols = c("site", "plot", "rung")) do.call(paste, c(unname(as.list(x[cols])), sep = "::"))
ta_tp_core <- function(precision, n_det) ifelse(n_det > 0, round(precision * n_det), 0)

# Result rows of every arm at its part's levels (TREETOPS rows with their call
# columns), labelled with arm and part.
ta_read_results <- function(src, sites = SITES) {
  out <- list()
  files <- unique(src[c("job", "file", "part")])
  for (i in seq_len(nrow(files))) for (s in sites) {
    f <- file.path(files$job[i], "neon", s, files$file[i])
    x <- ta_read_csv(f)
    if (is.null(x)) stop("Empty results file ", f)
    tt <- files$file[i] == "treetops_results.csv"
    miss <- setdiff(c("detector", TA_ROW_COLS, if (tt) TA_TT_COLS), names(x))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    my <- src[src$job == files$job[i] & src$file == files$file[i] & src$part == files$part[i], , drop = FALSE]
    for (k in seq_len(nrow(my))) {
      z <- x[x$detector == my$detector[k] & x$rung %in% TA_PART_RUNGS[[files$part[i]]], , drop = FALSE]
      if (!nrow(z)) next
      y <- z[TA_ROW_COLS]
      for (col in TA_TT_COLS) y[[col]] <- if (tt) z[[col]] else rep(NA, nrow(z))
      y$arm <- my$arm[k]; y$part <- my$part[k]
      out[[length(out) + 1]] <- y
    }
  }
  x <- do.call(rbind, out)
  if (is.null(x)) stop("No result rows")
  x$tp_core <- ta_tp_core(x$precision, x$n_det)
  dup <- duplicated(paste(x$part, x$arm, ta_key(x)))
  if (any(dup)) stop("Repeated result cells: ", paste(utils::head(ta_key(x)[dup], 5), collapse = ", "))
  rownames(x) <- NULL
  x
}

# A per-site table of both TREETOPS job directories (parity, failures, calls,
# missing), labelled with its part; `need` columns must be present.
ta_read_tt <- function(runs, file, need, sites = SITES, empty_ok = TRUE) {
  x <- do.call(rbind, lapply(TA_PARTS, function(part) do.call(rbind, lapply(sites, function(s) {
    f <- file.path(ta_job(runs, part), "neon", s, file)
    if (!file.exists(f)) stop("No file at ", f, "; run the detect stage (MODE=collect)")
    z <- ta_read_csv(f)
    if (is.null(z) || !nrow(z)) return(NULL)
    miss <- setdiff(need, names(z))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    z$part <- part; z
  }))))
  if (is.null(x)) x <- as.data.frame(setNames(replicate(length(need) + 1, character(), simplify = FALSE),
                                              c(need, "part")), stringsAsFactors = FALSE)
  rownames(x) <- NULL
  x
}

# Persisted tops of one cell (x, y, z), or NULL when the file is absent.
ta_apex_reader <- function() {
  memo <- new.env(hash = TRUE, parent = emptyenv())
  function(f) {
    if (exists(f, envir = memo, inherits = FALSE)) return(get(f, envir = memo, inherits = FALSE))
    v <- if (!file.exists(f)) NULL else {
      a <- utils::read.csv(f)
      if (!all(c("x", "y", "z") %in% names(a))) stop(f, " lacks x, y or z")
      data.frame(x = as.numeric(a$x), y = as.numeric(a$y), z = as.numeric(a$z))
    }
    assign(f, v, envir = memo); v
  }
}
ta_apex_path <- function(job, site, det_dir, plot, rung)
  frozen_detections_file(file.path(job, "neon", site, det_dir), plot, rung)

ta_read_centroids <- function(job, sites = SITES)
  do.call(rbind, lapply(sites, function(s) {
    z <- ta_read_csv(file.path(job, "neon", s, "plot_centroids.csv"))
    data.frame(site = s, plot = z$plotID, plotType = z$plotType, easting = z$easting, northing = z$northing,
               stringsAsFactors = FALSE)
  }))

# Every arm's null cells at radius `tol` at its part's levels, labelled.
ta_read_null <- function(src, tol, memo) {
  x <- do.call(rbind, lapply(seq_len(nrow(src)), function(i) {
    f <- bs_null_file(src$job[i], tol)
    if (is.null(memo[[f]])) {
      z <- ta_read_csv(f)
      miss <- setdiff(TA_NULL_COLS, names(z))
      if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
      memo[[f]] <- z[TA_NULL_COLS]
    }
    z <- memo[[f]]
    z <- z[z$detector == src$detector[i] & z$rung %in% TA_PART_RUNGS[[src$part[i]]], , drop = FALSE]
    z$arm <- rep(src$arm[i], nrow(z)); z$part <- rep(src$part[i], nrow(z)); z
  }))
  if (anyDuplicated(paste(x$part, x$arm, x$variant, ta_key(x)))) stop("Repeated null cells at ", tol, " m")
  x
}

ta_read_census <- function(src) {
  x <- do.call(rbind, lapply(seq_len(nrow(src)), function(i) {
    z <- ta_read_csv(file.path(src$job[i], FW_CENSUS))
    miss <- setdiff(TA_CENSUS_COLS, names(z))
    if (length(miss)) stop(file.path(src$job[i], FW_CENSUS), " lacks ", paste(miss, collapse = ", "))
    z <- z[z$detector == src$detector[i] & z$rung %in% TA_PART_RUNGS[[src$part[i]]],
           setdiff(TA_CENSUS_COLS, "detector"), drop = FALSE]
    z$arm <- rep(src$arm[i], nrow(z)); z$part <- rep(src$part[i], nrow(z)); z
  }))
  if (anyDuplicated(paste(x$part, x$arm, ta_key(x)))) stop("Repeated census cells")
  x
}

# The time each call's cell record was written (cell.rds) and, with
# <runs>/run_parts.csv (start, parallel), the part of the detection run it
# belongs to and that part's calls in parallel (NA without the file).
ta_time <- function(x) as.POSIXct(sub("([+-][0-9]{2}):([0-9]{2})$", "\\1\\2", x),
                                  format = "%Y-%m-%dT%H:%M:%S%z", tz = "UTC")
ta_call_parts <- function(calls, runs) {
  calls$finished <- vapply(seq_len(nrow(calls)), function(i) {
    f <- file.path(tt_cell_dir(file.path(ta_job(runs, calls$part[i]), "neon", calls$site[i]), calls$plot[i],
                               calls$rung[i]), TT_CELL_FILES[["cell"]])
    if (!file.exists(f)) return(NA_character_)
    v <- readRDS(f)$finished
    if (is.null(v)) NA_character_ else as.character(v)
  }, "")
  calls$parallel <- NA_integer_
  pf <- file.path(runs, "run_parts.csv")
  if (nrow(calls) && file.exists(pf)) {
    rp <- utils::read.csv(pf, stringsAsFactors = FALSE, colClasses = "character")
    st <- ta_time(rp$start)
    if (anyNA(st) || is.unsorted(st)) stop(pf, " must list run parts in time order (start, parallel)")
    i <- findInterval(as.numeric(ta_time(calls$finished)), as.numeric(st))
    calls$parallel <- ifelse(!is.na(i) & i > 0, as.integer(rp$parallel[pmax(i, 1)]), NA_integer_)
  }
  calls
}

# The field stems a cell is scored against, as the driver reads them: the
# declared population (frozen_scope on the job directory and its sealed root)
# in the plot core box. Returns list(stems, cx, cy, ph); memoised per site.
ta_stems_reader <- function(cfg) {
  memo <- new.env(hash = TRUE, parent = emptyenv())
  function(part, site, plot) {
    key <- paste(part, site)
    if (!exists(key, envir = memo, inherits = FALSE)) {
      job <- ta_job(cfg$runs, part); nd <- file.path(job, "neon", site)
      gt <- utils::read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
      pc <- utils::read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
      fz <- frozen_scope(job, site, list(FROZEN_ROOT = if (part == "ql2") cfg$root_ql2 else cfg$root), gt)
      assign(key, list(gt = fz$gt, pc = pc), envir = memo)
    }
    z <- get(key, envir = memo, inherits = FALSE)
    ci <- z$pc[z$pc$plotID == plot, , drop = FALSE][1, ]
    ph <- plot_half(ci$plotType)
    list(stems = z$gt[z$gt$plotID == plot & abs(z$gt$E - ci$easting) <= ph & abs(z$gt$N - ci$northing) <= ph, ,
                      drop = FALSE], cx = ci$easting, cy = ci$northing, ph = ph)
  }
}

ta_load <- function(cfg) {
  src <- ta_sources(cfg)
  D <- list(cfg = cfg, src = src, rows = ta_read_results(src, cfg$sites),
            parity = ta_read_tt(cfg$runs, "treetops_parity.csv",
                                c("site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "precision"),
                                cfg$sites),
            failures = ta_read_tt(cfg$runs, "treetops_failures.csv",
                                  c("site", "plot", "rung", "detector", "stage", "limit", "message"), cfg$sites),
            calls = ta_read_tt(cfg$runs, "treetops_calls.csv",
                               c("site", "plot", "plotType", "rung", "status", "limit", "secs", "process_secs",
                                 "peak_mb", "n_markers", "source_sha256"), cfg$sites),
            missing = ta_read_tt(cfg$runs, "treetops_missing.csv", c("site", "plot", "rung"), cfg$sites),
            centroids = ta_read_centroids(cfg$job, cfg$sites), apex = ta_apex_reader(), inputs_missing = list())
  D$parity$tp_core <- ta_tp_core(as.numeric(D$parity$precision), as.numeric(D$parity$n_det))
  D$calls <- ta_call_parts(D$calls, cfg$runs)
  D$stems <- ta_stems_reader(cfg)
  jobs <- unique(src$job)
  need <- list(null = unlist(lapply(cfg$tols, function(t) bs_null_file(jobs, t))),
               census = file.path(jobs, FW_CENSUS))
  for (k in names(need)) {
    miss <- need[[k]][!file.exists(need[[k]])]
    if (!length(miss)) next
    msg <- sprintf("%d %s input(s) missing:\n  %s", length(miss), k, paste(miss, collapse = "\n  "))
    if (!cfg$allow_missing) stop(msg, "\nALLOW_MISSING=1 leaves the ", k, " tables out")
    message(msg, "\nthe ", k, " tables are left out")
    D$inputs_missing[[k]] <- miss
  }
  if (is.null(D$inputs_missing[["null"]])) {
    memo <- new.env()
    D$null_cells <- setNames(lapply(cfg$tols, function(t) ta_read_null(src, t, memo)), as.character(cfg$tols))
  }
  if (is.null(D$inputs_missing[["census"]])) D$census <- ta_read_census(src)
  D
}

## ---- failed cells ----------------------------------------------------------------------
# Cells of the trial's failure log ("part::site::plot::rung"), removed for every arm.
ta_fkeys <- function(failures) unique(ta_key(failures, c("part", "site", "plot", "rung")))
ta_drop_failed <- function(x, failures) {
  if (!nrow(failures) || !nrow(x)) return(x)
  x[!ta_key(x, c("part", "site", "plot", "rung")) %in% ta_fkeys(failures), , drop = FALSE]
}

## ---- checks ----------------------------------------------------------------------------
ta_check_row <- function(check, item, part, arm, cells, identical, within_slack, failed, detail, stops = TRUE)
  data.frame(check = check, item = item, part = part, arm = arm, cells = as.integer(cells),
             identical = as.integer(identical), within_slack = as.integer(within_slack),
             failed = as.integer(failed), stops = stops, detail = detail, stringsAsFactors = FALSE)
ta_head <- function(x, n = 3) if (length(x)) paste0("; ", paste(utils::head(x, n), collapse = "; ")) else ""

# Every cell of treetops_cells.tsv has a record (additional).
ta_check_complete <- function(D) {
  n <- nrow(D$missing)
  ta_check_row("complete", "every listed cell has a record (treetops_missing.csv)", "both", "treetops", n, 0, NA, n,
               if (n) paste0(n, " cells without a record", ta_head(ta_key(D$missing))) else "no missing cell")
}

# 1. The parity rows repeat the unsmoothed baseline's cells (failed cells out).
ta_check_raster <- function(D) {
  out <- list()
  for (part in TA_PARTS) {
    s <- D$src[D$src$arm == TA_REFERENCE & D$src$part == part, ]
    ref <- ta_drop_failed(D$rows[D$rows$arm == TA_REFERENCE & D$rows$part == part, , drop = FALSE], D$failures)
    oth <- D$parity[D$parity$detector == "chm_vwf_unsmoothed" & D$parity$part == part, , drop = FALSE]
    for (col in c("n_ref", "n_det", "TP", "precision")) oth[[col]] <- as.numeric(oth[[col]])
    oth <- ta_drop_failed(oth, D$failures)
    r <- fw_compare_cells(ref, oth, TA_PART_RUNGS[[part]], TA_SLACK)
    out[[part]] <- ta_check_row("raster", paste("parity tops against", s$name), part, TA_REFERENCE, r$cells,
                                r$identical, r$within_slack, r$failed,
                                paste0(sprintf("%s/treetops_parity.csv against %s at %s", TA_JOBS[[part]], s$name,
                                               paste(TA_PART_RUNGS[[part]], collapse = ",")),
                                       ta_head(attr(r, "failing"))))
  }
  do.call(rbind, out)
}

# 2. Not applicable under Amendment 1.
ta_check_ql2_native <- function()
  ta_check_row("ql2_native", "the QL2 runs' native cells", "ql2", "all arms", 0, 0, NA, 0,
               "not applicable: native density is not run (Amendment 1 of the protocol)", stops = FALSE)

# 3. Root stamps of every detection directory read, and of the cell directories.
ta_check_stamps <- function(D, sites = D$cfg$sites) {
  dirs <- rbind(D$src[c("arm", "part", "job", "det_dir", "root", "name")],
                data.frame(arm = "treetops cells", part = TA_PARTS, job = ta_job(D$cfg$runs, TA_PARTS),
                           det_dir = TT_CELLS_DIR, root = c(D$cfg$root, D$cfg$root_ql2),
                           name = unname(TA_JOBS[TA_PARTS]), stringsAsFactors = FALSE))
  do.call(rbind, lapply(seq_len(nrow(dirs)), function(i) {
    s <- dirs[i, ]
    if (!frozen_sealed(s$root)) stop("No sealed frozen root at ", s$root)
    ok <- vapply(sites, function(z) frozen_stamp_check(file.path(s$job, "neon", z, s$det_dir), s$root,
                                                         strict = FALSE), logical(1))
    ta_check_row("root_stamp", paste(s$det_dir, "of", s$name), s$part, s$arm, length(ok), sum(ok), NA, sum(!ok),
                 if (all(ok)) paste("stamped with", ta_name(s$root), "at", paste(sites, collapse = ",")) else
                   paste("without the stamp of", ta_name(s$root), "at", paste(sites[!ok], collapse = ",")))
  }))
}

# 4. Support: at every level each arm holds the plots of the reference with the
# same reference counts (`obs`: failed cells already removed).
ta_check_support <- function(obs, D) {
  out <- list(ta_check_row("support", "failed cells removed for every arm (reported)", "both", "all arms",
                           length(ta_fkeys(D$failures)), NA, NA, length(ta_fkeys(D$failures)),
                           if (nrow(D$failures)) paste("removed:", paste(ta_fkeys(D$failures), collapse = "; ")) else
                             "no failed cells", stops = FALSE))
  for (part in TA_PARTS) {
    x <- obs[obs$part == part, , drop = FALSE]
    key <- paste(x$site, x$plot, sep = "::")
    for (a in TA_ARMS) {
      bad <- character(); cells <- 0L
      for (r in TA_PART_RUNGS[[part]]) {
        ia <- x$arm == TA_SUPPORT_REF & x$rung == r; ib <- x$arm == a & x$rung == r
        ka <- key[ia]; kb <- key[ib]; common <- intersect(ka, kb)
        ne <- x$n_ref[ia][match(common, ka)] != x$n_ref[ib][match(common, kb)]
        cells <- cells + length(union(ka, kb))
        bad <- c(bad, if (!length(ka)) sprintf("no cells of %s at %s", TA_SUPPORT_REF, r),
                 sprintf("%s@%s absent", setdiff(ka, kb), r), sprintf("%s@%s not held by %s", setdiff(kb, ka), r,
                                                                      TA_SUPPORT_REF),
                 sprintf("%s@%s n_ref differs", common[ne], r))
      }
      out[[length(out) + 1]] <- ta_check_row(
        "support", paste("plots and n_ref against", TA_SUPPORT_REF), part, a, cells, max(cells - length(bad), 0L),
        NA, length(bad), if (length(bad)) paste(utils::head(bad, 5), collapse = "; ") else
          sprintf("the plots and reference counts of %s at %s", TA_SUPPORT_REF,
                  paste(TA_PART_RUNGS[[part]], collapse = ",")))
    }
  }
  do.call(rbind, out)
}

# 5. Nesting of the configurations' persisted tops, cell by cell, and the
# stored markers of every scored cell (additional).
ta_check_nesting <- function(obs, D) {
  out <- list()
  for (part in TA_PARTS) {
    x <- obs[obs$part == part & obs$arm == TT_PRIMARY, , drop = FALSE]
    src <- D$src[D$src$part == part, , drop = FALSE]
    bad <- character(); nomark <- character()
    for (i in seq_len(nrow(x))) {
      tops <- lapply(setNames(nm = TT_CONFIGS$arm), function(a) {
        s <- src[src$arm == a, ]
        D$apex(ta_apex_path(s$job, x$site[i], s$det_dir, x$plot[i], x$rung[i]))
      })
      lack <- names(tops)[vapply(tops, is.null, logical(1))]
      p <- c(if (length(lack)) paste("no detection file of", paste(lack, collapse = ", ")), tt_nesting_problems(tops))
      if (length(p)) bad <- c(bad, paste(ta_key(x[i, ]), paste(p, collapse = "; ")))
      mf <- file.path(tt_cell_dir(file.path(ta_job(D$cfg$runs, part), "neon", x$site[i]), x$plot[i], x$rung[i]),
                      TT_CELL_FILES[["markers"]])
      if (!file.exists(mf)) nomark <- c(nomark, ta_key(x[i, ]))
    }
    out[[length(out) + 1]] <- ta_check_row(
      "nesting", "hmin5 within treetops within d25 within d15 (tops at 1 mm)", part, "treetops configurations",
      nrow(x), nrow(x) - length(bad), NA, length(bad), paste0(sprintf("%d cells", nrow(x)), ta_head(bad)))
    out[[length(out) + 1]] <- ta_check_row(
      "markers", "the markers of every scored cell are stored (additional)", part, TT_PRIMARY, nrow(x),
      nrow(x) - length(nomark), NA, length(nomark), paste0(sprintf("%d cells", nrow(x)), ta_head(nomark)))
  }
  do.call(rbind, out)
}

# 6. The pinned package source in every TREETOPS result row and call record.
ta_check_package <- function(D) {
  tt <- D$rows[D$rows$arm %in% TT_CONFIGS$arm, , drop = FALSE]
  out <- list()
  for (part in TA_PARTS) {
    for (what in c("result rows", "call records")) {
      z <- if (what == "result rows") tt[tt$part == part, , drop = FALSE] else D$calls[D$calls$part == part, , drop = FALSE]
      bad <- !(z$source_sha256 %in% TT_SOURCE_SHA256)
      out[[length(out) + 1]] <- ta_check_row(
        "package", paste("TREETOPS source SHA-256 of the", what), part, "treetops configurations", nrow(z),
        sum(!bad), NA, sum(bad), paste0(sprintf("%d %s; expected %s", nrow(z), what, TT_SOURCE_SHA256),
                                        ta_head(unique(z$source_sha256[bad]))))
    }
  }
  do.call(rbind, out)
}

## ---- Amendment 2: the defects of the final filter and the repaired filter ----------
TA_DEFECT1 <- "^no two markers within"
TA_EMPTY <- "^(no two markers within|no kept marker at or above)"
TA_FILTERS <- c("declared", "repaired")

# finalize_TREETOPS()'s steps with both defects repaired, on a stored marker
# table: markers without a height left out; ranked by level and then height,
# both descending (a stable order); the lower-ranked marker of every pair
# within `d` dropped, nothing dropped when no pair lies within `d`; heights
# between `h` and the highest marker kept; an empty result is an empty table.
ta_repaired_filter <- function(m, crs, d, h) {
  m <- m[!is.na(m$Z), , drop = FALSE]
  if (!nrow(m)) return(data.frame(x = numeric(), y = numeric(), z = numeric()))
  s <- m[order(-m$Z_level, -m$Z), , drop = FALSE]
  to <- unique(terra::nearby(terra::vect(as.matrix(s[c("x", "y")]), crs = crs), distance = d)[, "to"])
  k <- if (length(to)) s[-to, , drop = FALSE] else s
  k <- k[k$Z >= h & k$Z <= max(s$Z), , drop = FALSE]
  data.frame(x = k$x, y = k$y, z = k$Z)
}

# For every scored cell and configuration: whether each defect applied (from
# the result row's note), the repaired filter's tops from the stored markers,
# and whether they are the declared tops (1 mm). Returns one row per cell and
# configuration with the repaired tops in attribute "tops" (only where they
# differ).
ta_replay <- function(obs, D) {
  tt <- obs[obs$arm %in% TT_CONFIGS$arm, , drop = FALSE]
  cells <- unique(tt[c("part", "site", "plot", "rung")])
  rows <- list(); differ <- list()
  for (i in seq_len(nrow(cells))) {
    c0 <- cells[i, ]
    mf <- file.path(tt_cell_dir(file.path(ta_job(D$cfg$runs, c0$part), "neon", c0$site), c0$plot, c0$rung),
                    TT_CELL_FILES[["markers"]])
    rec <- if (file.exists(mf)) readRDS(mf) else NULL
    for (a in TT_CONFIGS$arm) {
      z <- tt[tt$arm == a & tt$part == c0$part & tt$site == c0$site & tt$plot == c0$plot & tt$rung == c0$rung, ,
              drop = FALSE]
      if (!nrow(z)) next
      note <- if (is.na(z$note[1])) "" else z$note[1]
      cf <- TT_CONFIGS[TT_CONFIGS$arm == a, ]
      s <- D$src[D$src$arm == a & D$src$part == c0$part, ]
      dec <- D$apex(ta_apex_path(s$job, c0$site, s$det_dir, c0$plot, c0$rung))
      rep <- if (is.null(rec)) NULL else ta_repaired_filter(rec$markers, rec$crs, cf$distance, cf$min_h)
      same <- !is.null(dec) && !is.null(rep) && setequal(tt_apex_key(dec), tt_apex_key(rep))
      rows[[length(rows) + 1]] <- data.frame(part = c0$part, site = c0$site, plot = c0$plot, rung = c0$rung, arm = a,
                                             defect1 = grepl(TA_DEFECT1, note), defect2 = grepl(TA_EMPTY, note),
                                             markers = !is.null(rec), same = same,
                                             n_repaired = if (is.null(rep)) NA_integer_ else nrow(rep),
                                             stringsAsFactors = FALSE)
      if (!same && !is.null(rep)) differ[[paste(c0$part, ta_key(c0), a, sep = "::")]] <- rep
    }
  }
  structure(do.call(rbind, rows), tops = differ)
}

# Additional check: the repaired filter keeps the package's own tops wherever
# neither defect applied, so the replay of the package's steps is faithful.
ta_check_replay <- function(rp) {
  do.call(rbind, lapply(TA_PARTS, function(part) {
    x <- rp[rp$part == part, , drop = FALSE]
    bad <- x[!x$same & !x$defect1, , drop = FALSE]
    ta_check_row("replay", "the repaired filter keeps the declared tops where no defect applied (additional)",
                 part, "treetops configurations", nrow(x), sum(x$same), NA, nrow(bad),
                 paste0(sprintf("%d configuration-cells, %d where the first defect applied", nrow(x), sum(x$defect1)),
                        ta_head(paste(ta_key(bad), bad$arm))))
  }))
}

# The repaired filter's result rows: the declared row where the two filters
# keep the same tops, otherwise its tops scored as the driver scores them
# (score_plot at 4 m on the plot core, tp_core = round(precision * n_det)).
ta_repaired_rows <- function(obs, rp, D) {
  tt <- obs[obs$arm %in% TT_CONFIGS$arm, , drop = FALSE]
  tops <- attr(rp, "tops")
  out <- tt
  for (k in names(tops)) {
    p <- strsplit(k, "::", fixed = TRUE)[[1]]
    i <- which(tt$part == p[1] & tt$site == p[2] & tt$plot == p[3] & tt$rung == p[4] & tt$arm == p[5])
    st <- D$stems(p[1], p[2], p[3])
    sc <- score_plot(st$stems, tops[[k]], tol_xy = 4, core_cx = st$cx, core_cy = st$cy, core_half = st$ph)
    if (sc$n_ref != tt$n_ref[i]) stop("The repaired filter's cell ", k, " has another reference count")
    out$n_det[i] <- sc$n_det; out$TP[i] <- sc$TP; out$precision[i] <- sc$precision
    out$tp_core[i] <- if (sc$n_det > 0) round(sc$precision * sc$n_det) else 0
  }
  rbind(cbind(tt, filter = "declared", stringsAsFactors = FALSE), cbind(out, filter = "repaired", stringsAsFactors = FALSE))
}

# The defects per configuration and level.
ta_defects <- function(rp) {
  do.call(rbind, lapply(intersect(TA_ORDER, rp$rung), function(r) do.call(rbind, lapply(TT_CONFIGS$arm, function(a) {
    z <- rp[rp$rung == r & rp$arm == a, , drop = FALSE]
    data.frame(arm = a, rung = r, cells = nrow(z), defect1_cells = sum(z$defect1), defect2_cells = sum(z$defect2),
               repaired_differs_cells = sum(!z$same), stringsAsFactors = FALSE)
  }))))
}

# Pooled scores of both filters at one level, with the level's resamples W,
# and repaired minus declared per configuration.
ta_repaired_rung <- function(x, W) {
  x$grp <- paste(x$arm, x$filter, sep = "@")
  pairs <- data.frame(arm = paste(TT_CONFIGS$arm, "repaired", sep = "@"),
                      reference = paste(TT_CONFIGS$arm, "declared", sep = "@"), stringsAsFactors = FALSE)
  p <- ta_pool_rung(x, W, BS_SCOPES, pairs, group = "grp")
  e <- p$est; e$filter <- sub(".*@", "", e$arm); e$arm <- sub("@.*", "", e$arm)
  k <- p$con; k$arm <- sub("@.*", "", k$arm); k$reference <- "declared"; names(k)[names(k) == "reference"] <- "from"
  list(est = e, con = k)
}

# Every check; attribute "observed" holds the analysis rows, "replay" the
# repaired filter's cell table.
ta_checks <- function(D) {
  obs <- ta_drop_failed(D$rows, D$failures)
  rp <- ta_replay(obs, D)
  chk <- rbind(ta_check_complete(D), ta_check_raster(D), ta_check_ql2_native(), ta_check_stamps(D),
               ta_check_support(obs, D), ta_check_nesting(obs, D), ta_check_package(D), ta_check_replay(rp))
  rownames(chk) <- NULL
  structure(chk[TA_CHECK_COLS], observed = obs, replay = rp)
}
ta_assert_checks <- function(chk) {
  bad <- chk[chk$stops & chk$failed > 0, , drop = FALSE]
  if (!nrow(bad)) return(invisible(TRUE))
  print(bad[c("check", "part", "arm", "failed", "detail")], row.names = FALSE)
  stop(nrow(bad), " check row(s) failed: ", paste(unique(paste(bad$check, bad$part, bad$arm)), collapse = ", "))
}

## ---- pooled scores and differences -----------------------------------------------------
# Pooled recall, precision, F1 and detection count of one level's rows (every
# arm on the plots of W) per scope, and the differences of `pairs`, all paired
# over the draws of W.
ta_pool_rung <- function(x, W, scopes = TA_SCOPES, pairs = TA_PAIRS, group = "arm") {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One level at a time")
  x$tp_core[x$n_det == 0] <- 0
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    Wk <- W[keep, , drop = FALSE]
    s <- mt_boot_scores(xs, Wk, c(group, "rung"))
    e <- mt_intervals(s)
    g <- paste(xs[[group]], xs$rung, sep = "|")
    M <- matrix(0, nrow(Wk), length(s$groups), dimnames = list(rownames(Wk), s$groups))
    M[cbind(match(paste(xs$site, xs$plot, sep = "::"), rownames(Wk)), match(g, s$groups))] <- xs$n_det
    ND <- crossprod(Wk, M)
    nd <- colSums(M)
    tpc <- tapply(xs$tp_core, xs[[group]], sum)
    base <- function(arm) data.frame(scope = sc, rung = r, arm = arm, n_plots = nrow(Wk),
                                     n_ref = s$estimate$n_ref[match(paste(arm, r, sep = "|"), s$groups)],
                                     n_det = unname(nd[paste(arm, r, sep = "|")]), TP = s$estimate$TP[
                                       match(paste(arm, r, sep = "|"), s$groups)],
                                     tp_core = as.numeric(tpc[arm]), stringsAsFactors = FALSE)
    arms <- unique(xs[[group]])
    est[[sc]] <- rbind(
      cbind(base(e[[group]]), metric = e$metric, estimate = e$estimate, lower = e$lower, upper = e$upper),
      do.call(rbind, lapply(arms, function(a) {
        iv <- mt_interval(ND[, paste(a, r, sep = "|")])
        cbind(base(a), metric = "n_det", estimate = unname(nd[paste(a, r, sep = "|")]), lower = iv$lower,
              upper = iv$upper)
      })))
    pp <- pairs[pairs$arm %in% arms & pairs$reference %in% arms, , drop = FALSE]
    con[[sc]] <- do.call(rbind, lapply(seq_len(nrow(pp)), function(i) {
      ga <- paste(pp$arm[i], r, sep = "|"); gr <- paste(pp$reference[i], r, sep = "|")
      rows <- lapply(TA_METRICS, function(m) {
        ct <- mt_contrast(s, gr, ga, m)
        data.frame(metric = m, estimate = ct$estimate, lower = ct$lower, upper = ct$upper)
      })
      iv <- mt_interval(ND[, ga] - ND[, gr])
      rows[[length(rows) + 1]] <- data.frame(metric = "n_det", estimate = unname(nd[ga] - nd[gr]),
                                             lower = iv$lower, upper = iv$upper)
      cbind(data.frame(scope = sc, rung = r, n_plots = nrow(Wk), reference = pp$reference[i], arm = pp$arm[i],
                       stringsAsFactors = FALSE), do.call(rbind, rows), det_ratio = unname(nd[ga] / nd[gr]))
    }))
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

ta_read_interval <- function(lower, upper)
  ifelse(is.na(lower) | is.na(upper), NA_character_,
         ifelse(lower > 0, TA_READINGS[["higher"]], ifelse(upper < 0, TA_READINGS[["lower"]], TA_READINGS[["none"]])))
ta_is_primary <- function(con) con$scope == "five sites" & con$arm == TT_PRIMARY & con$reference == TA_REFERENCE &
  con$metric == "F1"
ta_reading <- function(con) {
  con$reading <- ""
  sel <- ta_is_primary(con)
  con$reading[sel] <- ta_read_interval(con$lower[sel], con$upper[sel])
  con
}

# The primary differences with Bonferroni-adjusted percentile intervals over
# the m levels run, from `n_boot` resamples of each level's plots.
ta_primary_adjusted <- function(obs, con, n_boot = FW_ADJ_N_BOOT, seed = MT_SEED, alpha = FW_ALPHA) {
  k <- con[ta_is_primary(con), , drop = FALSE]
  m <- nrow(k)
  if (!m) stop("No primary differences to adjust")
  q <- c(alpha / (2 * m), 1 - alpha / (2 * m))
  do.call(rbind, lapply(intersect(TA_ORDER, k$rung), function(r) {
    i <- which(k$rung == r)
    x <- obs[obs$rung == r & obs$arm %in% c(TA_REFERENCE, TT_PRIMARY), , drop = FALSE]
    W <- mt_plot_weights(x$site, x$plot, n_boot, seed)
    s <- mt_boot_scores(x, W, c("arm", "rung"))
    from <- paste(TA_REFERENCE, r, sep = "|"); to <- paste(TT_PRIMARY, r, sep = "|")
    if (abs(mt_contrast(s, from, to, "F1")$estimate - k$estimate[i]) > BS_TOL)
      stop("The primary difference at level ", r, " differs from the contrasts")
    d <- s$draws$F1[, to] - s$draws$F1[, from]; d <- d[is.finite(d)]
    adj <- unname(stats::quantile(d, q, type = 7))
    data.frame(rung = r, n_plots = k$n_plots[i], estimate = k$estimate[i], lower = k$lower[i], upper = k$upper[i],
               reading = ta_read_interval(k$lower[i], k$upper[i]), adj_lower = adj[1], adj_upper = adj[2],
               adj_level = 1 - alpha / m, adj_n_boot = n_boot, comparisons = m, share_below_zero = mean(d < 0),
               adjusted_reading = ta_read_interval(adj[1], adj[2]), stringsAsFactors = FALSE)
  }))
}

# Crown-class recall of one level's rows with the level's resamples W.
ta_strata_rung <- function(x, W, scopes = BS_SCOPES, pairs = TA_PAIRS) {
  x$detector <- x$arm
  st <- mt_stratum_rows(x)
  if (is.null(st)) stop("The result rows lack the crown-class columns")
  st$arm <- st$detector
  r <- unique(x$rung)
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    for (k in TA_STRATA) {
      s <- mt_boot_scores(st[st$stratum == k & st$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                          c("arm", "rung"))
      e <- mt_intervals(s, "recall")
      est[[length(est) + 1]] <- data.frame(scope = sc, rung = r, arm = e$arm, stratum = k, n_plots = e$n_plots,
                                           n_ref = e$n_ref, TP = e$TP, estimate = e$estimate, lower = e$lower,
                                           upper = e$upper, stringsAsFactors = FALSE)
      con[[length(con) + 1]] <- do.call(rbind, lapply(seq_len(nrow(pairs)), function(i) {
        ct <- mt_contrast(s, paste(pairs$reference[i], r, sep = "|"), paste(pairs$arm[i], r, sep = "|"), "recall")
        data.frame(scope = sc, rung = r, n_plots = sum(keep), reference = pairs$reference[i], arm = pairs$arm[i],
                   stratum = k, estimate = ct$estimate, lower = ct$lower, upper = ct$upper, stringsAsFactors = FALSE)
      }))
    }
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

## ---- chance agreement ------------------------------------------------------------------
# One level's null cells (variants baseline and null; failed cells removed)
# must cover exactly `plots` for every arm and variant.
ta_null_cover <- function(x, plots, arms = TA_ARMS) {
  key <- paste(x$site, x$plot, sep = "::")
  want <- as.vector(outer(c("baseline", "null"), arms, paste, sep = "|"))
  sets <- split(key, factor(paste(x$variant, x$arm, sep = "|"), levels = want))
  bad <- names(sets)[!vapply(sets, function(s) setequal(s, plots), logical(1))]
  if (length(bad)) stop("At level ", paste(unique(x$rung), collapse = ","), " the null cells of ",
                        paste(bad, collapse = ", "), " cover other plots than the scored result rows")
  invisible(TRUE)
}

# Corrected F1 and the recall of the detections beside that of their shifted
# copies, for one level's null cells on its resamples W, per scope; and the
# differences of `pairs` in observed and corrected F1.
ta_null_rung <- function(x, W, scopes = BS_SCOPES, pairs = TA_PAIRS) {
  r <- unique(x$rung)
  ta_null_cover(x, rownames(W))
  site_of <- sub("::.*", "", rownames(W))
  g <- function(v, a) paste(v, a, r, sep = "|")
  arms <- intersect(TA_ARMS, unique(x$arm))
  sc_rows <- list(); con <- list(); rec <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    for (st in names(FW_NULL_STRATA)) {
      xx <- xs; xx$n_ref <- xs[[FW_NULL_STRATA[[st]][1]]]; xx$TP <- xs[[FW_NULL_STRATA[[st]][2]]]
      s <- mt_boot_scores(xx, W[keep, , drop = FALSE], c("variant", "arm", "rung"))
      v <- function(m, vv, a) {
        E <- s$estimate[[m]]; names(E) <- s$groups
        list(e = unname(E[g(vv, a)]), d = s$draws[[m]][, g(vv, a)])
      }
      for (a in arms) {
        o <- v("recall", "baseline", a); n <- v("recall", "null", a)
        for (m in list(list("recall", o), list("null_recall", n),
                       list("recall_above_null", list(e = o$e - n$e, d = o$d - n$d))))
          rec[[length(rec) + 1]] <- cbind(data.frame(scope = sc, rung = r, arm = a, stratum = st, metric = m[[1]],
                                                     estimate = m[[2]]$e, stringsAsFactors = FALSE),
                                          mt_interval(m[[2]]$d)[c("lower", "upper")])
      }
      if (st != "all") next
      val <- lapply(setNames(nm = arms), function(a) {
        o <- v("F1", "baseline", a); n <- v("F1", "null", a)
        list(F1 = o, null_F1 = n, null_share = list(e = n$e / o$e, d = n$d / o$d),
             F1_corrected = list(e = (o$e - n$e) / (1 - n$e), d = (o$d - n$d) / (1 - n$d)))
      })
      for (a in arms) for (m in names(val[[a]]))
        sc_rows[[length(sc_rows) + 1]] <- cbind(
          data.frame(scope = sc, rung = r, n_plots = sum(keep), arm = a, metric = m, estimate = val[[a]][[m]]$e,
                     stringsAsFactors = FALSE), mt_interval(val[[a]][[m]]$d)[c("lower", "upper")])
      for (i in seq_len(nrow(pairs))) for (m in c("F1", "F1_corrected")) {
        a <- val[[pairs$arm[i]]][[m]]; b <- val[[pairs$reference[i]]][[m]]
        con[[length(con) + 1]] <- cbind(
          data.frame(scope = sc, rung = r, n_plots = sum(keep), reference = pairs$reference[i], arm = pairs$arm[i],
                     metric = m, estimate = a$e - b$e, stringsAsFactors = FALSE),
          mt_interval(a$d - b$d)[c("lower", "upper")])
      }
    }
  }
  list(scores = do.call(rbind, sc_rows), con = do.call(rbind, con), recall = do.call(rbind, rec))
}

## ---- censused subplots -----------------------------------------------------------------
# At every level every arm holds the reference's censused plots, n_ref and
# support declaration; stops listing what differs.
ta_census_support <- function(x, levels) {
  bad <- character()
  ref <- x[x$arm == TA_SUPPORT_REF, , drop = FALSE]
  for (r in levels) for (a in TA_ARMS) {
    m <- merge(ref[ref$rung == r, c("site", "plot", "n_ref", "support_id")],
               x[x$arm == a & x$rung == r, c("site", "plot", "n_ref", "support_id")],
               by = c("site", "plot"), all = TRUE, suffixes = c(".ref", ""))
    if (!nrow(m)) bad <- c(bad, sprintf("%s: no census cells at %s", a, r))
    cell <- sprintf("%s: %s::%s@%s", a, m$site, m$plot, r)
    both <- !is.na(m$n_ref) & !is.na(m$n_ref.ref)
    bad <- c(bad, cell[is.na(m$n_ref)], cell[is.na(m$n_ref.ref)],
             cell[both & (m$n_ref != m$n_ref.ref | m$support_id != m$support_id.ref)])
  }
  if (length(bad)) stop(length(bad), " census cells differ in support from ", TA_SUPPORT_REF, ": ",
                        paste(utils::head(bad, 10), collapse = "; "))
  invisible(TRUE)
}

## ---- descriptive tables ----------------------------------------------------------------
# Persisted detections inside each analysis cell's plot core box and those
# below TT_LOW_Z, pooled per arm, level and scope.
ta_heights <- function(obs, D, scopes = TA_SCOPES) {
  ce <- D$centroids
  j <- match(paste(obs$site, obs$plot), paste(ce$site, ce$plot))
  if (anyNA(j)) stop("No plot centroid for ", paste(utils::head(ta_key(obs)[is.na(j)], 5), collapse = ", "))
  si <- match(paste(obs$arm, obs$part), paste(D$src$arm, D$src$part))
  half <- plot_half(ce$plotType[j])
  per <- t(vapply(seq_len(nrow(obs)), function(i) {
    f <- ta_apex_path(D$src$job[si[i]], obs$site[i], D$src$det_dir[si[i]], obs$plot[i], obs$rung[i])
    a <- D$apex(f)
    if (is.null(a)) stop("No persisted detections at ", f)
    core <- abs(a$x - ce$easting[j[i]]) <= half[i] & abs(a$y - ce$northing[j[i]]) <= half[i]
    c(sum(core), sum(core & a$z < TT_LOW_Z))
  }, numeric(2)))
  obs$n_core <- per[, 1]; obs$n_below5 <- per[, 2]
  out <- list()
  for (sc in names(scopes)) for (r in intersect(TA_ORDER, obs$rung)) for (a in intersect(TA_ARMS, obs$arm)) {
    z <- obs[obs$site %in% scopes[[sc]] & obs$rung == r & obs$arm == a, , drop = FALSE]
    if (!nrow(z)) next
    out[[length(out) + 1]] <- data.frame(scope = sc, rung = r, arm = a, n_plots = nrow(z), n_core = sum(z$n_core),
                                         n_below5 = sum(z$n_below5),
                                         share_below5 = if (sum(z$n_core)) sum(z$n_below5) / sum(z$n_core) else NA,
                                         n_det = sum(z$n_det), stringsAsFactors = FALSE)
  }
  do.call(rbind, out)
}

# Time and peak memory of the calls (every cell of both job directories,
# failures included) grouped by level, site, plot type and level x plot type,
# and, where the run's parts are known (ta_call_parts), by the calls that ran
# in parallel and by that and plot type.
ta_calls <- function(calls) {
  x <- calls
  for (col in c("secs", "process_secs", "peak_mb", "n_markers")) x[[col]] <- suppressWarnings(as.numeric(x[[col]]))
  med <- function(v) if (any(!is.na(v))) stats::median(v, na.rm = TRUE) else NA_real_
  mx <- function(v) if (any(!is.na(v))) max(v, na.rm = TRUE) else NA_real_
  one <- function(by, value, z) data.frame(
    by = by, value = value, cells = nrow(z), ok = sum(z$status == "ok"),
    time_limit = sum(z$status == "failed:time"), memory_limit = sum(z$status == "failed:memory"),
    error = sum(z$status %in% c("failed:error", "failed")), secs_median = med(z$secs), secs_max = mx(z$secs),
    secs_total = sum(z$secs, na.rm = TRUE), process_secs_total = sum(z$process_secs, na.rm = TRUE),
    peak_mb_median = med(z$peak_mb), peak_mb_max = mx(z$peak_mb), markers_median = med(z$n_markers),
    stringsAsFactors = FALSE)
  out <- list(one("all", "all", x))
  for (r in intersect(TA_ORDER, x$rung)) out[[length(out) + 1]] <- one("level", r, x[x$rung == r, ])
  for (s in intersect(SITES, x$site)) out[[length(out) + 1]] <- one("site", s, x[x$site == s, ])
  for (p in sort(unique(x$plotType))) out[[length(out) + 1]] <- one("plot type", p, x[x$plotType == p, ])
  for (r in intersect(TA_ORDER, x$rung)) for (p in sort(unique(x$plotType))) {
    z <- x[x$rung == r & x$plotType == p, ]
    if (nrow(z)) out[[length(out) + 1]] <- one("level x plot type", paste(r, p), z)
  }
  if (!is.null(x$parallel) && any(!is.na(x$parallel))) {
    if (anyNA(x$parallel)) stop(sum(is.na(x$parallel)), " calls lie outside the run's parts")
    for (k in sort(unique(x$parallel))) {
      out[[length(out) + 1]] <- one("calls in parallel", as.character(k), x[x$parallel == k, ])
      for (p in sort(unique(x$plotType))) {
        z <- x[x$parallel == k & x$plotType == p, ]
        if (nrow(z)) out[[length(out) + 1]] <- one("calls in parallel x plot type", paste(k, p), z)
      }
    }
  }
  do.call(rbind, out)
}

# Cells where a configuration kept no top, and the reason recorded.
ta_notes <- function(rows) {
  x <- rows[rows$arm %in% TT_CONFIGS$arm & !is.na(rows$note) & nzchar(rows$note), , drop = FALSE]
  if (!nrow(x)) return(data.frame(arm = character(), rung = character(), note = character(), cells = integer()))
  stats::aggregate(list(cells = rep(1L, nrow(x))), x[c("arm", "rung", "note")], sum)
}

## ---- repeatability ---------------------------------------------------------------------
ta_f1 <- function(x) {
  r <- sum(x$TP) / sum(x$n_ref); p <- if (sum(x$n_det)) sum(x$tp_core) / sum(x$n_det) else NA_real_
  if (is.finite(r) && is.finite(p) && r + p > 0) 2 * r * p / (r + p) else NA_real_
}
# A second detect run (`dir`, RUNS-like) against the first, on the sites and
# cells the second run lists in its treetops_cells.tsv (the protocol's repeat
# may cover two sites only), which must all have a record. Returns list(summary,
# cells). The summary has, per configuration and level, the cells both runs
# hold, those with identical tops (1 mm) and with equal counts, and the F1 of
# both runs pooled over those cells; then per level the stored markers
# (identical tables at 1 mm) with the call seconds of both runs, the parity
# tops (equal counts) and the second run's failed cells. The cells table has
# one row per cell and configuration.
ta_repeat <- function(D, dir) {
  cfg <- D$cfg
  listed <- do.call(rbind, lapply(TA_PARTS, function(p) {
    f <- file.path(ta_job(dir, p), "treetops_cells.tsv")
    if (!file.exists(f)) stop("The repeat has no cell list at ", f)
    z <- utils::read.delim(f, colClasses = "character"); z$part <- rep(p, nrow(z)); z
  }))
  sites <- intersect(cfg$sites, unique(listed$site))
  if (!length(sites)) stop("The repeat lists no cell")
  miss <- ta_read_tt(dir, "treetops_missing.csv", c("site", "plot", "rung"), sites)
  if (nrow(miss)) stop("The repeat has ", nrow(miss), " listed cells without a record")
  src2 <- ta_sources(cfg, runs = dir)
  src2 <- src2[src2$arm %in% TT_CONFIGS$arm, , drop = FALSE]
  for (i in seq_len(nrow(src2))) for (s in sites)
    frozen_stamp_check(file.path(src2$job[i], "neon", s, src2$det_dir[i]), src2$root[i])
  second <- ta_read_results(src2, sites)
  if (any(!second$source_sha256 %in% TT_SOURCE_SHA256)) stop("The repeat's rows carry another package source")
  lk <- paste(listed$part, ta_key(listed))
  first <- D$rows[D$rows$arm %in% TT_CONFIGS$arm & paste(D$rows$part, ta_key(D$rows)) %in% lk, , drop = FALSE]
  out <- list(); cells <- list()
  for (r in intersect(TA_ORDER, unique(c(first$rung, second$rung)))) for (a in TT_CONFIGS$arm) {
    f <- first[first$rung == r & first$arm == a, , drop = FALSE]; s <- second[second$rung == r & second$arm == a, , drop = FALSE]
    kf <- ta_key(f); ks <- ta_key(s); both <- intersect(kf, ks)
    f <- f[match(both, kf), , drop = FALSE]; s <- s[match(both, ks), , drop = FALSE]
    same <- logical(length(both))
    for (i in seq_along(both)) {
      s1 <- D$src[D$src$arm == a & D$src$part == f$part[i], ]; s2 <- src2[src2$arm == a & src2$part == s$part[i], ]
      t1 <- D$apex(ta_apex_path(s1$job, f$site[i], s1$det_dir, f$plot[i], r))
      t2 <- D$apex(ta_apex_path(s2$job, s$site[i], s2$det_dir, s$plot[i], r))
      if (is.null(t1) || is.null(t2)) stop("repeat: no detection file of ", a, " at ", both[i])
      same[i] <- setequal(tt_apex_key(t1), tt_apex_key(t2))
    }
    eq <- f$n_det == s$n_det & f$TP == s$TP & f$tp_core == s$tp_core
    cells[[length(cells) + 1]] <- data.frame(
      part = f$part, site = f$site, plot = f$plot, rung = rep(r, length(both)), arm = rep(a, length(both)),
      identical_tops = same, n_det_first = f$n_det, n_det_second = s$n_det, TP_first = f$TP, TP_second = s$TP,
      tp_core_first = f$tp_core, tp_core_second = s$tp_core, stringsAsFactors = FALSE)
    out[[length(out) + 1]] <- data.frame(what = "tops", arm = a, rung = r, cells = length(both),
                                         cells_one_run = length(union(kf, ks)) - length(both),
                                         identical_cells = sum(same), equal_count_cells = sum(eq),
                                         F1_first = ta_f1(f), F1_second = ta_f1(s), F1_difference = ta_f1(s) - ta_f1(f),
                                         secs_first = NA_real_, secs_second = NA_real_, stringsAsFactors = FALSE)
  }
  # Markers and call seconds, per level, on the cells both runs called.
  c1 <- D$calls[paste(D$calls$part, ta_key(D$calls)) %in% lk, , drop = FALSE]
  c2 <- ta_read_tt(dir, "treetops_calls.csv", c("site", "plot", "rung", "status", "secs"), sites)
  mkey <- function(m) sort(sprintf("%.3f|%.3f|%.2f|%.3f", m$x, m$y, m$Z_level, m$Z))
  mk_rows <- lapply(intersect(TA_ORDER, c(c1$rung, c2$rung)), function(r) {
    a <- c1[c1$rung == r & c1$status == "ok", ]; b <- c2[c2$rung == r & c2$status == "ok", ]
    both <- intersect(ta_key(a), ta_key(b)); same <- 0L
    for (k in both) {
      i <- match(k, ta_key(a)); p <- a$part[i]
      m1 <- readRDS(file.path(tt_cell_dir(file.path(ta_job(cfg$runs, p), "neon", a$site[i]), a$plot[i], r),
                              TT_CELL_FILES[["markers"]]))$markers
      m2 <- readRDS(file.path(tt_cell_dir(file.path(ta_job(dir, p), "neon", a$site[i]), a$plot[i], r),
                              TT_CELL_FILES[["markers"]]))$markers
      same <- same + identical(mkey(m1), mkey(m2))
    }
    a <- a[match(both, ta_key(a)), ]; b <- b[match(both, ta_key(b)), ]
    data.frame(what = "markers", arm = "get_TREETOPS", rung = r, cells = length(both),
               cells_one_run = length(union(ta_key(c1[c1$rung == r, ]), ta_key(c2[c2$rung == r, ]))) - length(both),
               identical_cells = same, equal_count_cells = NA_integer_, F1_first = NA_real_, F1_second = NA_real_,
               F1_difference = NA_real_, secs_first = sum(as.numeric(a$secs)), secs_second = sum(as.numeric(b$secs)),
               stringsAsFactors = FALSE)
  })
  p1 <- D$parity[paste(D$parity$part, ta_key(D$parity)) %in% lk, , drop = FALSE]
  p2 <- ta_read_tt(dir, "treetops_parity.csv", c("site", "plot", "rung", "n_ref", "n_det", "TP", "precision"), sites)
  par_rows <- lapply(intersect(TA_ORDER, c(p1$rung, p2$rung)), function(r) {
    a <- p1[p1$rung == r, ]; b <- p2[p2$rung == r, ]
    for (col in c("n_ref", "n_det", "TP", "precision")) { a[[col]] <- as.numeric(a[[col]]); b[[col]] <- as.numeric(b[[col]]) }
    a$tp_core <- ta_tp_core(a$precision, a$n_det); b$tp_core <- ta_tp_core(b$precision, b$n_det)
    both <- intersect(ta_key(a), ta_key(b))
    one <- length(union(ta_key(a), ta_key(b))) - length(both)
    a <- a[match(both, ta_key(a)), ]; b <- b[match(both, ta_key(b)), ]
    data.frame(what = "parity tops", arm = "chm_vwf_unsmoothed", rung = r, cells = length(both), cells_one_run = one,
               identical_cells = NA_integer_,
               equal_count_cells = sum(a$n_det == b$n_det & a$TP == b$TP & a$tp_core == b$tp_core),
               F1_first = ta_f1(a), F1_second = ta_f1(b), F1_difference = ta_f1(b) - ta_f1(a), secs_first = NA_real_,
               secs_second = NA_real_, stringsAsFactors = FALSE)
  })
  f2 <- ta_read_tt(dir, "treetops_failures.csv", c("site", "plot", "rung", "detector", "stage", "limit"), sites)
  fail_row <- data.frame(what = "failed cells of the repeat", arm = "all", rung = "all",
                         cells = length(unique(ta_key(f2))), cells_one_run = NA_integer_, identical_cells = NA_integer_,
                         equal_count_cells = NA_integer_, F1_first = NA_real_, F1_second = NA_real_,
                         F1_difference = NA_real_, secs_first = NA_real_, secs_second = NA_real_, stringsAsFactors = FALSE)
  list(summary = cbind(sites = paste(sites, collapse = ","), do.call(rbind, c(out, mk_rows, par_rows, list(fail_row)))),
       cells = do.call(rbind, cells), rasters = ta_repeat_rasters(listed, cfg$runs, dir))
}

# Added after the first score was read: the raster handed to the package in
# both runs, per cell the repeat lists. raster_identical compares the two
# GeoTIFF files by SHA-256; raster_cells_differing counts the raster cells
# whose value differs or is missing in one run only, and raster_max_abs_diff_m
# is the largest absolute difference where both have a value (0 when none
# differs); markers_identical compares the stored markers at 1 mm, as the
# repeat summary does. A cell without a raster in either run gives NA.
ta_repeat_rasters <- function(listed, runs, dir) {
  mkey <- function(m) sort(sprintf("%.3f|%.3f|%.2f|%.3f", m$x, m$y, m$Z_level, m$Z))
  do.call(rbind, lapply(seq_len(nrow(listed)), function(i) {
    c0 <- listed[i, ]
    path <- function(r, f) file.path(tt_cell_dir(file.path(ta_job(r, c0$part), "neon", c0$site), c0$plot, c0$rung),
                                     TT_CELL_FILES[[f]])
    r1 <- path(runs, "chm"); r2 <- path(dir, "chm")
    out <- data.frame(part = c0$part, site = c0$site, plot = c0$plot, rung = c0$rung, raster_identical = NA,
                      raster_cells_differing = NA_integer_, raster_max_abs_diff_m = NA_real_, markers_identical = NA,
                      stringsAsFactors = FALSE)
    if (file.exists(r1) && file.exists(r2)) {
      out$raster_identical <- identical(frozen_sha256(r1), frozen_sha256(r2))
      a <- terra::rast(r1); b <- terra::rast(r2)
      if (!isTRUE(terra::compareGeom(a, b, stopOnError = FALSE))) stop("repeat: the rasters of ", ta_key(c0),
                                                                        " differ in geometry")
      v1 <- terra::values(a, mat = FALSE); v2 <- terra::values(b, mat = FALSE)
      both <- !is.na(v1) & !is.na(v2)
      out$raster_cells_differing <- sum(xor(is.na(v1), is.na(v2)) | (both & v1 != v2))
      out$raster_max_abs_diff_m <- if (any(both)) max(abs(v1[both] - v2[both])) else NA_real_
    }
    m1 <- path(runs, "markers"); m2 <- path(dir, "markers")
    if (file.exists(m1) && file.exists(m2))
      out$markers_identical <- identical(mkey(readRDS(m1)$markers), mkey(readRDS(m2)$markers))
    out
  }))
}

## ---- output ----------------------------------------------------------------------------
ta_sort <- function(x) {
  if (is.null(x) || !nrow(x)) return(x)
  key <- list()
  has <- function(col) col %in% names(x)
  if (has("tol")) key <- c(key, list(-x[["tol"]]))
  if (has("scope")) key <- c(key, list(match(x[["scope"]], names(TA_SCOPES))))
  if (has("rung")) key <- c(key, list(match(x[["rung"]], TA_ORDER)))
  if (has("reference")) key <- c(key, list(match(x[["reference"]], TA_ARMS)))
  if (has("arm")) key <- c(key, list(match(x[["arm"]], TA_ARMS)))
  if (has("stratum")) key <- c(key, list(match(x[["stratum"]], c(names(FW_NULL_STRATA), TA_STRATA))))
  if (has("metric")) key <- c(key, list(match(x[["metric"]], c(TA_METRICS, "n_det", "null_F1", "null_share",
                                                               "F1_corrected", "null_recall", "recall_above_null"))))
  x <- x[do.call(order, key), , drop = FALSE]
  rownames(x) <- NULL
  x
}

## ---- markdown tables -------------------------------------------------------------------
ta_fmt <- function(x, signed = FALSE, digits = 3) { s <- fw_fmt(x, signed, digits); s[s == "n/a"] <- TA_NONE; s }
ta_ci <- function(e, l, u, signed = FALSE) gsub("n/a", TA_NONE, fw_fmt_ci(e, l, u, signed), fixed = TRUE)
ta_int <- function(x) ifelse(is.finite(x), sprintf("%d", as.integer(round(x))), TA_NONE)
ta_lab <- function(a) unname(ifelse(a %in% names(TA_LABELS), TA_LABELS[a], a))
ta_read_tables <- function(out)
  setNames(lapply(TA_TABLES, function(f) {
    p <- file.path(out, paste0("treetops_", f, ".csv"))
    if (!file.exists(p)) return(NULL)
    hdr <- names(read.csv(p, nrows = 1, check.names = FALSE))
    cc <- intersect(c("rung", "value"), hdr)
    read.csv(p, stringsAsFactors = FALSE, check.names = FALSE,
             colClasses = if (length(cc)) setNames(rep("character", length(cc)), cc) else NA)
  }), TA_TABLES)
ta_md_table <- function(cols, rows) fw_md_table(cols, if (length(rows)) do.call(rbind, rows) else NULL)

# Markdown of the five-site tables (and regions and sites for the primary
# comparison), made from the CSV files alone.
ta_tables_md <- function(tabs) {
  md <- c("# TREETOPS trial: tables", "",
          "Generated by `scripts/analyze_treetops.R` from the CSV files beside this file.", "")
  levels <- function(x) intersect(TA_ORDER, unique(x$rung))
  ck <- tabs$checks
  if (!is.null(ck)) md <- c(md, "## Checks", "", ta_md_table(
    c("Check", "Item", "Part", "Arm", "Cells", "Failed", "Stops"),
    lapply(seq_len(nrow(ck)), function(i) with(ck[i, ], c(check, item, part, arm, ta_int(cells), ta_int(failed),
                                                          if (stops) "yes" else "no")))))
  p <- tabs$pooled
  if (!is.null(p)) {
    e <- p[p$scope == "five sites", ]
    md <- c(md, "## F1 and detections, five sites", "", ta_md_table(
      c("Level", "Arm", "F1 [95% interval]", "Recall", "Precision", "Detections"),
      unlist(lapply(levels(e), function(r) lapply(intersect(TA_ARMS, e$arm), function(a) {
        z <- e[e$rung == r & e$arm == a, ]; v <- function(m) z[z$metric == m, ]
        c(r, ta_lab(a), ta_ci(v("F1")$estimate, v("F1")$lower, v("F1")$upper), ta_fmt(v("recall")$estimate),
          ta_fmt(v("precision")$estimate), ta_int(v("n_det")$estimate))
      })), recursive = FALSE)))
  }
  adj <- tabs$primary_adjusted
  if (!is.null(adj)) md <- c(md, "## Primary comparison: TREETOPS minus CHM-VWF with its smoothing off, F1", "",
                             ta_md_table(c("Level", "Plots", "Difference [95%]", "Reading", "Adjusted interval",
                                           "Adjusted reading"),
                                         lapply(seq_len(nrow(adj)), function(i) with(adj[i, ], c(
                                           rung, ta_int(n_plots), ta_ci(estimate, lower, upper, TRUE), reading,
                                           sprintf("[%s, %s]", ta_fmt(adj_lower, TRUE), ta_fmt(adj_upper, TRUE)),
                                           adjusted_reading)))))
  k <- tabs$contrasts
  if (!is.null(k)) {
    e <- k[k$scope == "five sites", ]
    md <- c(md, "## Differences, five sites (arm minus reference)", "", ta_md_table(
      c("Level", "Arm", "Reference", "F1", "Recall", "Precision", "Detections"),
      unlist(lapply(levels(e), function(r) lapply(seq_len(nrow(TA_PAIRS)), function(i) {
        z <- e[e$rung == r & e$arm == TA_PAIRS$arm[i] & e$reference == TA_PAIRS$reference[i], ]
        if (!nrow(z)) return(NULL)
        v <- function(m) z[z$metric == m, ]
        c(r, ta_lab(TA_PAIRS$arm[i]), ta_lab(TA_PAIRS$reference[i]), ta_ci(v("F1")$estimate, v("F1")$lower,
                                                                          v("F1")$upper, TRUE),
          ta_ci(v("recall")$estimate, v("recall")$lower, v("recall")$upper, TRUE),
          ta_ci(v("precision")$estimate, v("precision")$lower, v("precision")$upper, TRUE),
          sprintf("%s [%s, %s]", ta_int(v("n_det")$estimate), ta_int(v("n_det")$lower), ta_int(v("n_det")$upper)))
      })), recursive = FALSE)))
    s <- k[k$arm == TT_PRIMARY & k$reference == TA_REFERENCE & k$metric == "F1", ]
    md <- c(md, "## Primary difference in F1 by region and site", "", ta_md_table(
      c("Scope", "Level", "Plots", "Difference [95%]"),
      unlist(lapply(intersect(names(TA_SCOPES), s$scope), function(sc) lapply(levels(s), function(r) {
        z <- s[s$scope == sc & s$rung == r, ]
        if (!nrow(z)) NULL else c(sc, r, ta_int(z$n_plots), ta_ci(z$estimate, z$lower, z$upper, TRUE))
      })), recursive = FALSE)))
  }
  cc <- tabs$corrected
  if (!is.null(cc)) {
    e <- cc[cc$scope == "five sites" & cc$metric %in% c("F1", "null_F1", "F1_corrected"), ]
    md <- c(md, "## Chance-corrected F1, five sites", "", ta_md_table(
      c("Radius (m)", "Level", "Arm", "F1", "Null F1", "Corrected F1 [95%]"),
      unlist(lapply(sort(unique(e$tol), decreasing = TRUE), function(t) unlist(lapply(levels(e), function(r)
        lapply(intersect(TA_ARMS, e$arm), function(a) {
          z <- e[e$tol == t & e$rung == r & e$arm == a, ]; v <- function(m) z[z$metric == m, ]
          c(ta_fmt(t, digits = 0), r, ta_lab(a), ta_fmt(v("F1")$estimate), ta_fmt(v("null_F1")$estimate),
            ta_ci(v("F1_corrected")$estimate, v("F1_corrected")$lower, v("F1_corrected")$upper))
        })), recursive = FALSE)), recursive = FALSE)))
  }
  st <- tabs$strata
  if (!is.null(st)) {
    e <- st[st$scope == "five sites", ]
    md <- c(md, "## Recall by crown class, five sites", "", ta_md_table(
      c("Level", "Arm", TA_STRATA),
      unlist(lapply(levels(e), function(r) lapply(intersect(TA_ARMS, e$arm), function(a) {
        z <- e[e$rung == r & e$arm == a, ]
        c(r, ta_lab(a), vapply(TA_STRATA, function(k) ta_fmt(z$estimate[z$stratum == k]), ""))
      })), recursive = FALSE)))
  }
  ce <- tabs$census
  if (!is.null(ce)) {
    e <- ce[ce$scope == "five sites" & ce$metric == "F1", ]
    md <- c(md, "## Censused subplots, five sites", "", ta_md_table(
      c("Level", "Arm", "Plots", "F1 [95%]", "Detections"),
      unlist(lapply(levels(e), function(r) lapply(intersect(TA_ARMS, e$arm), function(a) {
        z <- e[e$rung == r & e$arm == a, ]
        c(r, ta_lab(a), ta_int(z$n_plots), ta_ci(z$estimate, z$lower, z$upper), ta_int(z$n_det))
      })), recursive = FALSE)))
  }
  h <- tabs$heights
  if (!is.null(h)) {
    e <- h[h$scope == "five sites", ]
    md <- c(md, "## Detections below 5 m in the plot cores, five sites", "", ta_md_table(
      c("Level", "Arm", "Core detections", "Below 5 m", "Share"),
      unlist(lapply(levels(e), function(r) lapply(intersect(TA_ARMS, e$arm), function(a) {
        z <- e[e$rung == r & e$arm == a, ]
        c(r, ta_lab(a), ta_int(z$n_core), ta_int(z$n_below5), ta_fmt(z$share_below5))
      })), recursive = FALSE)))
  }
  cl <- tabs$calls
  if (!is.null(cl)) md <- c(md, "## The calls", "", ta_md_table(
    c("By", "Value", "Cells", "Time limit", "Memory limit", "Error", "Median s", "Max s", "Total h",
      "Median peak MB", "Max peak MB"),
    lapply(seq_len(nrow(cl)), function(i) with(cl[i, ], c(by, value, ta_int(cells), ta_int(time_limit),
                                                          ta_int(memory_limit), ta_int(error), ta_int(secs_median),
                                                          ta_int(secs_max), ta_fmt(secs_total / 3600, digits = 1),
                                                          ta_int(peak_mb_median), ta_int(peak_mb_max))))))
  nt <- tabs$notes
  if (!is.null(nt) && nrow(nt)) md <- c(md, "## Cells without a top", "", ta_md_table(
    c("Arm", "Level", "Reason", "Cells"),
    lapply(seq_len(nrow(nt)), function(i) with(nt[i, ], c(ta_lab(arm), rung, note, ta_int(cells))))))
  df <- tabs$defects
  if (!is.null(df)) md <- c(md, "## The defects of the final filter (Amendment 2)", "", ta_md_table(
    c("Arm", "Level", "Cells", "Defect 1", "Defect 2", "Repaired filter differs"),
    lapply(seq_len(nrow(df)), function(i) with(df[i, ], c(ta_lab(arm), rung, ta_int(cells), ta_int(defect1_cells),
                                                          ta_int(defect2_cells), ta_int(repaired_differs_cells))))))
  re <- tabs$repaired; rc <- tabs$repaired_contrasts
  if (!is.null(re) && !is.null(rc)) {
    e <- re[re$scope == "five sites" & re$metric == "F1", ]; k <- rc[rc$scope == "five sites" & rc$metric == "F1", ]
    md <- c(md, "## The repaired filter, F1, five sites (Amendment 2)", "", ta_md_table(
      c("Level", "Arm", "Declared", "Repaired", "Repaired minus declared [95%]"),
      unlist(lapply(levels(e), function(r) lapply(TT_CONFIGS$arm, function(a) {
        z <- e[e$rung == r & e$arm == a, ]; c2 <- k[k$rung == r & k$arm == a, ]
        c(r, ta_lab(a), ta_fmt(z$estimate[z$filter == "declared"]), ta_fmt(z$estimate[z$filter == "repaired"]),
          ta_ci(c2$estimate, c2$lower, c2$upper, TRUE))
      })), recursive = FALSE)))
  }
  rr <- tabs[["repeat_rasters"]]
  rp <- tabs[["repeat"]]
  if (!is.null(rp)) md <- c(md, "## Repeat", "", paste("Sites of the repeat:", rp$sites[1]), "", ta_md_table(
    c("What", "Arm", "Level", "Cells", "In one run only", "Identical", "Equal counts", "F1 first", "F1 second"),
    lapply(seq_len(nrow(rp)), function(i) with(rp[i, ], c(what, ta_lab(arm), rung, ta_int(cells), ta_int(cells_one_run),
                                                          ta_int(identical_cells), ta_int(equal_count_cells),
                                                          ta_fmt(F1_first), ta_fmt(F1_second))))))
  if (!is.null(rr)) {
    grp <- function(sel) {
      z <- rr[sel, , drop = FALSE]
      c(ta_int(nrow(z)), ta_int(sum(z$markers_identical, na.rm = TRUE)),
        if (nrow(z) && any(z$raster_cells_differing > 0, na.rm = TRUE))
          sprintf("%s to %s", ta_int(min(z$raster_cells_differing)), ta_int(max(z$raster_cells_differing))) else TA_NONE,
        if (nrow(z) && any(z$raster_cells_differing > 0, na.rm = TRUE)) ta_fmt(max(z$raster_max_abs_diff_m)) else TA_NONE)
    }
    md <- c(md, "## Repeat: the rasters (added after the first score)", "", ta_md_table(
      c("Cells", "Count", "Markers identical", "Raster cells differing", "Largest difference (m)"),
      list(c("All", grp(rep(TRUE, nrow(rr)))), c("Identical raster files", grp(rr$raster_identical %in% TRUE)),
           c("Other raster files", grp(rr$raster_identical %in% FALSE)),
           c("Other raster files, other markers", grp(rr$raster_identical %in% FALSE & rr$markers_identical %in% FALSE)))))
  }
  md
}

## ---- run -----------------------------------------------------------------------------
ta_guarded_dirs <- function(cfg) {
  extra <- if (is.null(cfg$repeat_dir)) character() else c(ta_job(cfg$repeat_dir, "main"), ta_job(cfg$repeat_dir, "ql2"))
  c(cfg$job, cfg$nosmooth, cfg$job_ql2, cfg$nosmooth_ql2, cfg$root, cfg$root_ql2, cfg$lidartree,
    ta_job(cfg$runs, "main"), ta_job(cfg$runs, "ql2"), extra)
}

# `stems` replaces the reader of the field stems (ta_stems_reader) in tests.
ta_run <- function(cfg, stems = NULL) {
  if (fw_inside(cfg$out, ta_guarded_dirs(cfg)))
    stop("OUT must lie outside the directories read and the sealed roots: ", cfg$out)
  dir.create(cfg$out, recursive = TRUE, showWarnings = FALSE)
  unlink(file.path(cfg$out, c(paste0("treetops_", TA_TABLES, ".csv"), "treetops_tables.md")))
  marker <- file.path(cfg$out, TA_INCOMPLETE)
  writeLines(sprintf("analyze_treetops.R started at %s and has not finished.", format(Sys.time())), marker)
  written <- character()
  put <- function(x, name) {
    p <- file.path(cfg$out, paste0("treetops_", name, ".csv"))
    utils::write.csv(x, p, row.names = FALSE); written <<- c(written, p)
  }
  D <- ta_load(cfg)
  if (!is.null(stems)) D$stems <- stems
  chk <- ta_checks(D)
  put(chk, "checks")
  cat("== checks\n")
  print(chk[c("check", "part", "arm", "cells", "identical", "within_slack", "failed", "stops")], row.names = FALSE)
  ta_assert_checks(chk)
  obs <- attr(chk, "observed")
  levels <- intersect(TA_ORDER, unique(obs$rung))

  Ws <- list(); pooled <- list(); con <- list(); strata <- list(); strata_con <- list()
  for (r in levels) {
    x <- obs[obs$rung == r, , drop = FALSE]
    Ws[[r]] <- mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED)
    p <- ta_pool_rung(x, Ws[[r]])
    prim <- x[x$arm == TT_PRIMARY, , drop = FALSE]
    pul <- vapply(TA_SCOPES, function(s) stats::median(prim$frdens[prim$site %in% s]), numeric(1))
    p$est$pulses_m2 <- unname(pul[p$est$scope])
    pooled[[r]] <- p$est; con[[r]] <- p$con
    s <- ta_strata_rung(x, Ws[[r]]); strata[[r]] <- s$est; strata_con[[r]] <- s$con
  }
  pooled <- ta_sort(do.call(rbind, pooled))
  pooled <- pooled[c("scope", "rung", "pulses_m2", setdiff(names(pooled), c("scope", "rung", "pulses_m2")))]
  contrasts <- ta_sort(ta_reading(do.call(rbind, con)))
  put(pooled, "pooled"); put(contrasts, "contrasts")
  adj <- ta_primary_adjusted(obs, contrasts)
  put(adj, "primary_adjusted")
  put(ta_sort(do.call(rbind, strata)), "strata"); put(ta_sort(do.call(rbind, strata_con)), "strata_contrasts")
  # Amendment 2: the defects of the final filter and the repaired filter, on
  # the level's resamples; its declared rows must be the pooled table's.
  rp <- attr(chk, "replay")
  put(ta_defects(rp), "defects")
  rr <- ta_repaired_rows(obs, rp, D)
  rep_est <- list(); rep_con <- list()
  for (r in levels) {
    z <- ta_repaired_rung(rr[rr$rung == r, , drop = FALSE], Ws[[r]])
    rep_est[[r]] <- z$est; rep_con[[r]] <- z$con
  }
  rep_est <- ta_sort(do.call(rbind, rep_est))
  d <- bs_max_diff(rep_est[rep_est$filter == "declared" & rep_est$metric %in% TA_METRICS, , drop = FALSE],
                   pooled[pooled$scope %in% names(BS_SCOPES), , drop = FALSE], c("scope", "rung", "arm", "metric"))
  if (d > BS_TOL) stop("The repaired table's declared rows differ from the pooled rows")
  put(rep_est, "repaired"); put(ta_sort(do.call(rbind, rep_con)), "repaired_contrasts")
  cat("\n== treetops minus chm_vwf_unsmoothed, F1, five sites (Bonferroni over", nrow(adj), "levels)\n")
  for (i in seq_len(nrow(adj))) with(adj[i, ], cat(sprintf("%-4s %s %s | adjusted [%+.3f, %+.3f] %s\n", rung,
                                                           fw_ci(estimate, lower, upper, TRUE), reading, adj_lower,
                                                           adj_upper, adjusted_reading)))

  if (!is.null(D[["null_cells"]])) {
    cs <- list(); cc <- list(); nr <- list()
    for (tol in names(D[["null_cells"]])) {
      cells <- ta_drop_failed(D[["null_cells"]][[tol]], D$failures)
      for (r in levels) {
        res <- ta_null_rung(cells[cells$rung == r, , drop = FALSE], Ws[[r]])
        t <- as.numeric(tol)
        cs[[length(cs) + 1]] <- cbind(tol = t, res$scores); cc[[length(cc) + 1]] <- cbind(tol = t, res$con)
        nr[[length(nr) + 1]] <- cbind(tol = t, res$recall)
      }
    }
    cs <- ta_sort(do.call(rbind, cs))
    if (4 %in% cfg$tols) {
      d <- bs_max_diff(cs[cs$tol == 4 & cs$metric == "F1", , drop = FALSE],
                       pooled[pooled$metric == "F1" & pooled$scope %in% names(BS_SCOPES), , drop = FALSE],
                       c("scope", "arm", "rung"))
      cat(sprintf("\nobserved F1 of the 4 m null cells against the pooled rows: max |diff| %.2g\n", d))
      if (d > BS_TOL) stop("The observed F1 of the null cells differs from the pooled result rows")
    }
    put(cs, "corrected"); put(ta_sort(do.call(rbind, cc)), "corrected_contrasts")
    put(ta_sort(do.call(rbind, nr)), "null_recall")
  }

  if (!is.null(D[["census"]])) {
    cen <- ta_drop_failed(D[["census"]], D$failures)
    ta_census_support(cen, levels)
    est <- list(); cco <- list()
    for (r in levels) {
      x <- cen[cen$rung == r, , drop = FALSE]
      p <- ta_pool_rung(x, mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED), BS_SCOPES)
      est[[r]] <- p$est; cco[[r]] <- p$con
    }
    put(ta_sort(do.call(rbind, est)), "census"); put(ta_sort(do.call(rbind, cco)), "census_contrasts")
  }

  put(ta_sort(ta_heights(obs, D)), "heights")
  put(ta_calls(D$calls), "calls")
  put(ta_notes(D$rows), "notes")
  put(D$failures, "failures_all")
  if (!is.null(cfg$repeat_dir)) {
    rpt <- ta_repeat(D, cfg$repeat_dir)
    put(rpt$summary, "repeat"); put(rpt$cells, "repeat_cells")
    put(rpt$rasters, "repeat_rasters")                 # added after the first score
  }
  md <- file.path(cfg$out, "treetops_tables.md")
  writeLines(ta_tables_md(ta_read_tables(cfg$out)), md, useBytes = TRUE)
  written <- c(written, md)
  unlink(marker)
  cat("\nwrote:\n", paste0("  ", written, "\n"), sep = "")
  invisible(written)
}

main <- function() {
  options(width = 200)
  ta_run(ta_config(ta_args(commandArgs(TRUE)), .job_dir(create = FALSE)))
}

if (sys.nframe() == 0L) main()
