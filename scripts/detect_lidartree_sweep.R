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

# lidaRtRee arm (post hoc, outside the paper's twelve arms), as declared in
# docs/lidartree-arm-protocol.md: lidaRtRee::tree_detection() on the
# baseline's own lasR canopy model of every frozen clip (the sealed root and
# its declared population, as detect_lidrplugins_sweep.R reads them), in the
# four configurations of LT_CONFIGS (lidartree_lib.R), scored with the
# benchmark's matcher against the field stems of the plot core.
# Per cell (plot x rung) the canopy models come from detect_lasr(...,
# return_chm = TRUE): U pit-filled at the benchmark's resolution (0.25 m at
# >= 8 first returns/m2, else 0.5 m), S with the baseline's smoothing rule (U
# at >= 8) and R pit-filled at 0.5 m (U where the resolution is 0.5 m; built
# only for lidartree_res05). Every call of a cell is seeded with
# seed_for(site, plot, rung, salt = SEED_SALT). A configuration whose raster
# and hmin are the primary's takes the primary's tops without a second call.
# The baseline tops of the lasR calls that made U and S are scored as
# chm_vwf_unsmoothed and chm_vwf in lidartree_parity.csv (the check that the
# rasters are the baseline's); they are not persisted as detections.
# An error in a canopy-model call, a tree_detection() call or the scoring is
# recorded in lidartree_failures.csv and leaves that configuration without a
# row for the cell; a call that finds no treetop is a row with n_apex = 0.
#
# Usage (lidaRtRee 4.0.9 and imager 1.0.8 in the library named by R_LIBS):
#   R_LIBS=<library> Rscript scripts/detect_lidartree_sweep.R [SITE=SOAP]
#       [PLOTS=ALL] [CORES=1] [TOL=4] [A=0.10] [POP=adopted] [FROZEN_ROOT=...]
#       [ARMS=<subset of lidartree,lidartree_hmin5,lidartree_smoothed,lidartree_res05>]
#       [SEED_SALT=0]
# Output under $CLAUDE_JOB_DIR/neon/<SITE>/:
#   lidartree_results.csv  one row per plot x rung x configuration
#   lidartree_parity.csv   one row per plot x rung x {chm_vwf, chm_vwf_unsmoothed}
#   lidartree_failures.csv site, plot, rung, detector, stage, message (always)
#   lidartree_warnings.csv site, plot, rung, detector, message: each distinct
#                          warning of each tree_detection() call (always)
#   <arm>_detections/<plot>__<rung>.csv  the apexes each configuration scored,
#                          stamped with the sealed root, for re-scoring
# A job directory holds one seed salt and one package version
# (lt_result_guard); a run with others stops before anything is written.
suppressMessages({ library(lidR); library(sf); library(terra); library(data.table) })
options(lidR.progress = FALSE)
d <- .job_dir()
.find <- function(rel) Find(file.exists, c(file.path("scripts", rel),
                                           file.path("..", "..", "scripts", rel),
                                           file.path(getwd(), "scripts", rel)))
source(.find("sweep_lib.R"))
source(.find("model_bench_lib.R"))
source(.find("lidartree_lib.R"))

LT_FAILURE_COLS <- c("site", "plot", "rung", "detector", "stage", "message")
LT_WARNING_COLS <- c("site", "plot", "rung", "detector", "message")
lt_empty <- function(cols)
  as.data.frame(setNames(replicate(length(cols), character(), simplify = FALSE), cols),
                stringsAsFactors = FALSE)
# Row-binds data frames, dropping NULL and 0-row parts; `cols` gives the
# 0-row table returned when nothing is left (NULL: NULL).
lt_bind <- function(parts, cols = NULL) {
  parts <- Filter(function(x) !is.null(x) && nrow(x) > 0, parts)
  if (length(parts)) { out <- do.call(rbind, parts); rownames(out) <- NULL; return(out) }
  if (is.null(cols)) NULL else lt_empty(cols)
}

## ---- one cell -------------------------------------------------------------------------
# Every configuration in `arms` (and the two parity rows) for one plot x rung
# cell of the clip `las_file`. `canopy` makes a raster (detect_lasr) and
# `detect` runs the package (lt_detect); both are arguments so that tests can
# run the cell on a synthetic stand. Returns list(results, parity, failures,
# warnings, dets): dets holds, per configuration with a result row, the x, y, z
# apexes it scored, for persisting.
lt_cell <- function(las_file, frdens, pdens, stems, cx, cy, ph, site, plot, plot_type, rung,
                    arms = LT_CONFIGS$arm, a_vwf = 0.10, tol = 4, seed_salt = 0L,
                    canopy = detect_lasr, detect = lt_detect) {
  plan <- lt_cell_rasters(frdens); res <- plan$res
  rlab <- if (is.na(rung)) "native" else as.character(rung)
  cfg <- LT_CONFIGS[LT_CONFIGS$arm %in% arms, , drop = FALSE]   # primary first
  sb <- function(arm) LT_CONFIGS$smooth_below[LT_CONFIGS$arm == arm]
  fails <- list(); warns <- list(); rows <- list(); parity <- list(); dets <- list()
  fail <- function(detector, stage, msg)
    fails[[length(fails) + 1]] <<- data.frame(site = site, plot = plot, rung = rlab,
                                              detector = detector, stage = stage,
                                              message = msg, stringsAsFactors = FALSE)
  build <- function(r, smooth_below)
    tryCatch(canopy(las_file, r, a_vwf, frdens, smooth_below = smooth_below, return_chm = TRUE),
             error = function(e) e)
  ras <- list(U = build(res, sb(LT_PRIMARY)))
  ras$S <- if (plan$raster[["lidartree_smoothed"]] == "S")
    build(res, sb("lidartree_smoothed")) else ras$U
  if ("lidartree_res05" %in% cfg$arm)
    ras$R <- if (plan$raster[["lidartree_res05"]] == "R")
      build(0.5, sb("lidartree_res05")) else ras$U
  ras_res <- c(U = res, S = res, R = 0.5)
  # Raster statistics before any package call.
  stats <- lapply(ras, function(r) if (inherits(r, "error")) NULL else
    lt_raster_stats(r$chm, cx, cy, ph))
  head_cols <- function(detector, chm_res, n_apex)
    data.frame(site = site, plot = plot, plotType = plot_type, detector = detector, rung = rlab,
               pdens = round(pdens, 2), frdens = round(frdens, 2), chm_res = chm_res,
               n_apex = n_apex, stringsAsFactors = FALSE)
  score <- function(det, detector) {
    sc <- tryCatch(score_plot(stems, det, tol_xy = tol, core_cx = cx, core_cy = cy,
                              core_half = ph), error = function(e) e)
    if (inherits(sc, "error")) { fail(detector, "score", conditionMessage(sc)); return(NULL) }
    sc$tp_core <- if (sc$n_det > 0) round(sc$precision * sc$n_det) else 0
    sc
  }

  # Parity: the baseline tops of the lasR calls that made the rasters.
  for (p in list(c("chm_vwf", "S"), c("chm_vwf_unsmoothed", "U"))) {
    r <- ras[[p[2]]]
    if (inherits(r, "error")) { fail(p[1], "canopy_model", conditionMessage(r)); next }
    sc <- score(r$tops, p[1])
    if (!is.null(sc)) parity[[length(parity) + 1]] <- cbind(head_cols(p[1], res, nrow(r$tops)), sc)
  }

  seed <- seed_for(site, plot, rung, salt = seed_salt)
  primary <- NULL
  for (i in seq_len(nrow(cfg))) {
    arm <- cfg$arm[i]; key <- plan$raster[[arm]]; r <- ras[[key]]
    if (inherits(r, "error")) { fail(arm, "canopy_model", conditionMessage(r)); next }
    copied <- plan$copied[[arm]] && LT_PRIMARY %in% cfg$arm
    if (copied) {
      if (inherits(primary, "error")) {
        fail(arm, "tree_detection", paste0("tops copied from ", LT_PRIMARY, ": ",
                                           conditionMessage(primary)))
        next
      }
      tops <- primary
    } else {
      t0 <- proc.time()[["elapsed"]]
      tops <- tryCatch(detect(r$chm, cfg$hmin[i], seed), error = function(e) e)
      if (!inherits(tops, "error") && is.null(attr(tops, "secs")))
        attr(tops, "secs") <- proc.time()[["elapsed"]] - t0
      if (arm == LT_PRIMARY) primary <- tops
      if (inherits(tops, "error")) { fail(arm, "tree_detection", conditionMessage(tops)); next }
      w <- unique(as.character(attr(tops, "warnings")))
      if (length(w))
        warns[[length(warns) + 1]] <- data.frame(site = site, plot = plot, rung = rlab,
                                                 detector = arm, message = w,
                                                 stringsAsFactors = FALSE)
    }
    det <- data.frame(x = as.numeric(tops$x), y = as.numeric(tops$y), z = as.numeric(tops$z))
    sc <- score(det, arm)
    if (is.null(sc)) next
    rows[[length(rows) + 1]] <- cbind(
      head_cols(arm, ras_res[[key]], nrow(det)), sc,
      data.frame(n_below5 = sum(det$z < 5), chm_na_share = stats[[key]]$chm_na_share,
                 edge_m = stats[[key]]$edge_m, secs = attr(tops, "secs"), copied = copied,
                 n_warnings = length(attr(tops, "warnings")), seed = seed,
                 seed_salt = as.integer(seed_salt), lt_version = LT_VERSION,
                 imager_version = LT_IMAGER_VERSION, stringsAsFactors = FALSE))
    dets[[arm]] <- det
  }
  list(results = lt_bind(rows), parity = lt_bind(parity),
       failures = lt_bind(fails, LT_FAILURE_COLS), warnings = lt_bind(warns, LT_WARNING_COLS),
       dets = dets)
}

## ---- one site's files -----------------------------------------------------------------
# Writes a site run's tables under `nd`. The failure and warning logs are
# always rewritten; the results and parity tables are written when the run has
# rows and otherwise deleted, so that no table of an earlier run survives one
# that scored nothing.
lt_write_site <- function(nd, results, parity, failures, warnings) {
  write.csv(failures, file.path(nd, "lidartree_failures.csv"), row.names = FALSE)
  write.csv(warnings, file.path(nd, "lidartree_warnings.csv"), row.names = FALSE)
  for (t in list(list(rows = parity, file = "lidartree_parity.csv"),
                 list(rows = results, file = "lidartree_results.csv"))) {
    f <- file.path(nd, t$file)
    if (!is.null(t$rows) && nrow(t$rows)) write.csv(t$rows, f, row.names = FALSE)
    else if (file.exists(f) && !file.remove(f)) stop("Could not remove the stale ", f, call. = FALSE)
  }
  invisible(TRUE)
}

## ---- args ----------------------------------------------------------------------------
# Exact lookups (A[["..."]]): A$A would read ARMS=, A$PLOT would read PLOTS=.
args  <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A     <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
SITE  <- if (is.null(A[["SITE"]])) "SOAP" else A[["SITE"]]
PLOTS <- if (is.null(A[["PLOTS"]]) || A[["PLOTS"]] == "ALL") NULL else strsplit(A[["PLOTS"]], ",")[[1]]
CORES <- as.integer(if (is.null(A[["CORES"]])) 1 else A[["CORES"]])
TOL   <- as.numeric(if (is.null(A[["TOL"]])) 4.0 else A[["TOL"]])
A_VWF <- as.numeric(if (is.null(A[["A"]])) 0.10 else A[["A"]])
ARMS  <- LT_CONFIGS$arm
if (!is.null(A[["ARMS"]])) {
  want <- strsplit(A[["ARMS"]], ",")[[1]]
  if (!length(want) || length(setdiff(want, LT_CONFIGS$arm)))
    stop("ARMS must name configurations among ", paste(LT_CONFIGS$arm, collapse = ", "),
         call. = FALSE)
  ARMS <- LT_CONFIGS$arm[LT_CONFIGS$arm %in% want]
}
SEED_SALT <- local({
  s <- if (is.null(A[["SEED_SALT"]])) "0" else A[["SEED_SALT"]]
  v <- suppressWarnings(as.numeric(s))
  if (length(v) != 1L || !is.finite(v) || v != round(v))
    stop("SEED_SALT must be one integer", call. = FALSE)
  as.integer(v)
})

run_main <- function() {
  lt_require()
  nd  <- file.path(d, "neon", SITE)
  gt  <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc  <- read.csv(file.path(nd, "plot_centroids.csv"),     stringsAsFactors = FALSE)
  fz  <- frozen_scope(d, SITE, A, gt)     # declared population + sealed root
  gt  <- fz$gt
  invisible(neon_validate_inputs(gt, pc))
  keep   <- fz$plots
  if (!is.null(PLOTS)) keep <- intersect(keep, PLOTS)
  keep   <- intersect(keep, pc$plotID)
  cat(sprintf("[%s] lidaRtRee plots (%s): %d (%s); configurations: %s; seed salt %d\n", SITE,
              fz$population, length(keep), paste(keep, collapse = ","),
              paste(ARMS, collapse = ","), SEED_SALT))
  # One seed salt and one package version per job directory, checked before
  # any detection file is written; detection directories record the root.
  lt_result_guard(file.path(nd, "lidartree_results.csv"), SEED_SALT)
  for (nm in ARMS) frozen_stamp(file.path(nd, paste0(nm, "_detections")), fz$root)

  run_plot <- function(pid) {
    ci <- pc[pc$plotID == pid, ][1, ]
    cx <- ci$easting; cy <- ci$northing
    ph <- plot_half(ci$plotType)
    stems <- gt[gt$plotID == pid & abs(gt$E - cx) <= ph & abs(gt$N - cy) <= ph, ]
    if (nrow(stems) < 1) return(NULL)
    out <- list(); native_pdens <- NA_real_
    for (rung in c(NA, frozen_root_rungs(fz$root))) {
      prep <- frozen_clip(NULL, SITE, pid, rung, cx, cy, ph, fz$root)
      if (is.null(prep)) next
      pdens <- prep$pdens; frdens <- prep$frdens
      if (is.na(rung)) native_pdens <- pdens
      else if (is.na(native_pdens) || rung >= native_pdens) next
      # An empty clip is skipped, as the other drivers skip it (pdens is the
      # sealed point count of the hash-checked clip over its area).
      if (!(pdens > 0)) next
      cell <- lt_cell(prep$normalized, frdens, pdens, stems, cx, cy, ph, SITE, pid,
                      ci$plotType, rung, arms = ARMS, a_vwf = A_VWF, tol = TOL,
                      seed_salt = SEED_SALT)
      for (nm in ARMS) {
        f <- frozen_detections_file(file.path(nd, paste0(nm, "_detections")), pid, rung)
        if (!is.null(cell$dets[[nm]]))
          persist_detections(file.path(nd, paste0(nm, "_detections")), pid, rung,
                             cell$dets[[nm]][, c("x", "y", "z")])
        else if (file.exists(f)) unlink(f)   # no result row this run: no stale apexes
      }
      out[[length(out) + 1]] <- cell
    }
    # A data frame (as stop_failed_plots expects), the other tables attached.
    structure(lt_bind(lapply(out, `[[`, "results"), character()),
              parity   = lt_bind(lapply(out, `[[`, "parity")),
              failures = lt_bind(lapply(out, `[[`, "failures"), LT_FAILURE_COLS),
              warnings = lt_bind(lapply(out, `[[`, "warnings"), LT_WARNING_COLS))
  }

  res_list <- plot_lapply(keep, function(p)
                tryCatch(run_plot(p), error = function(e) {
                  message("plot ", p, " failed: ", conditionMessage(e)); e }),
                mc.cores = CORES, mc.preschedule = FALSE)
  # A failed plot (e.g. a frozen cell that no longer matches its hash) must not
  # leave the population silently smaller.
  stop_failed_plots(keep, res_list)
  ok <- Filter(Negate(is.null), res_list)
  results  <- lt_bind(lapply(ok, function(r) {
    attributes(r)[c("parity", "failures", "warnings")] <- NULL; r }))
  parity   <- lt_bind(lapply(ok, attr, "parity"))
  failures <- lt_bind(lapply(ok, attr, "failures"), LT_FAILURE_COLS)
  warns    <- lt_bind(lapply(ok, attr, "warnings"), LT_WARNING_COLS)
  lt_write_site(nd, results, parity, failures, warns)
  cat(sprintf("[%s] %d failed configuration-cells, %d distinct warnings (lidartree_failures.csv, lidartree_warnings.csv)\n",
              SITE, nrow(failures), nrow(warns)))
  if (is.null(results) || !nrow(results)) { cat("no lidaRtRee results\n"); return(invisible()) }
  cat(sprintf("[%s] lidaRtRee DONE: %d rows -> %s\n", SITE, nrow(results),
              file.path(nd, "lidartree_results.csv")))

  guarded <- equal_set_guard(results, arms = ARMS)
  if (length(attr(guarded, "dropped")))
    cat(sprintf("equal-set guard dropped %d (plot,rung) cells\n",
                length(attr(guarded, "dropped"))))
  cat("\n=== Pooled recall/precision/F1 by configuration (common cells) ===\n")
  pooled <- do.call(rbind, lapply(ARMS, function(a) {
    s <- guarded[guarded$detector == a, ]; if (!nrow(s)) return(NULL)
    cbind(detector = a, pool(s)) }))
  if (!is.null(pooled))
    print(pooled[, c("detector","n_plots","n_ref","recall","precision","F1",
                     "rec_dominant","rec_understory")], row.names = FALSE, digits = 3)
}

if (sys.nframe() == 0L) run_main()
