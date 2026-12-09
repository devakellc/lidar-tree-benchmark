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

# lidRplugins competitor arm (#C9) of the NEON model benchmark.
# Runs three classical LiDAR-native detectors (lmfauto + multichm via
# locate_trees; ptrees via segment_trees + reduce_instances) plus the CHM-VWF
# baseline on the SAME frozen normalized clip per plot x density rung (the
# sealed root from freeze_clips.R, over its declared population), scoring
# each against field stems with the existing harness.
# lmfauto/multichm return treetops directly -> st_coordinates + .tops_to_det;
# ptrees returns per-point treeID -> reduce_instances. All -> assert_detection_contract.
#
# Usage:
#   Rscript scripts/detect_lidrplugins_sweep.R [SITE=SOAP] [PLOTS=ALL]
#       [CORES=6] [TOL=4] [A=0.10] [POP=adopted] [FROZEN_ROOT=...]
#       [ARMS=...] [SMOOTH_BELOW=8] [WS_FIXED=<m>]
# Install: lidRplugins from a patched source clone (rgeos/rgdal/EBImage stripped
#   from DESCRIPTION) -- see docs/superpowers/plans/2026-06-07-lidrplugins-competitor-arm.md Task 1.
# Output: $CLAUDE_JOB_DIR/neon/<SITE>/lidrplugins_results.csv (one row per
#         plot x rung x detector), plus the apexes each detector scored per
#         cell in <detector>_detections/<plot>__<rung>.csv (stamped with the
#         sealed root) for re-scoring without inference. chm_vwf here is the
#         model benchmark's CHM-VWF configuration: density-derived res (0.25 m
#         at >= 8 first returns per m2, else 0.5 m) and a = 0.10.
#         WS_FIXED=<m> (with ARMS=chm_vwf, in its own job directory) is the
#         fixed-window control: the same canopy model, smoothing rule and
#         height cutoff with one constant window diameter; its rows keep the
#         chm_vwf label and carry the window in a ws_fixed column and the
#         smoothing threshold of the run in a smooth_below column.
suppressMessages({ library(lidR); library(lidRplugins); library(sf)
                   library(data.table); library(parallel) })
options(lidR.progress = FALSE)
d <- .job_dir()
# Locate the two libs robustly across run contexts (Rscript from root vs
# source()-d under testthat where cwd = tests/testthat).
.find <- function(rel) Find(file.exists, c(file.path("scripts", rel),
                                           file.path("..", "..", "scripts", rel),
                                           file.path(getwd(), "scripts", rel)))
source(.find("sweep_lib.R"))
source(.find("model_bench_lib.R"))
source(.find("io_bridge.R"))        # write_instances_laz (#V6)

## ---- tops sf -> (x,y,z) detection contract -------------------------------
# Pull lowercase x,y,z from a locate_trees() sf. Prefer 3D geometry; fall back
# to the Z attribute column if the geometry is 2D (multichm). assert_detection_contract
# enforces the exact shape score_plot consumes.
.tops_to_det <- function(tt) {
  empty <- data.frame(x = numeric(), y = numeric(), z = numeric())
  if (is.null(tt) || nrow(tt) == 0) { assert_detection_contract(empty); return(empty) }
  co <- sf::st_coordinates(tt)
  z  <- if (ncol(co) >= 3) co[, 3] else if (!is.null(tt$Z)) tt$Z else co[, 2] * 0
  det <- data.frame(x = co[, 1], y = co[, 2], z = z)
  assert_detection_contract(det)
  det
}

# lmfauto: parameter-free variable-window LMF (plot mode for plot-scale clips).
det_lmfauto <- function(las, hmin = 2) {
  tt <- tryCatch(lidR::locate_trees(las, lidRplugins::lmfauto(plot = TRUE, hmin = hmin)),
                 error = function(e) NULL)
  if (is.null(tt)) return(NULL)            # crash -> skip (equal-set guard drops it)
  .tops_to_det(tt)
}

# multichm: multi-layer CHM; pass our clamped variable window (same allometry as
# CHM-VWF) through ... to the internal lmf for a fair comparison.
det_multichm <- function(las, res = 0.5, a = 0.10) {
  tt <- tryCatch(lidR::locate_trees(las, lidRplugins::multichm(res = res,
                                                               ws = ws_factory(a))),
                 error = function(e) NULL)
  if (is.null(tt)) return(NULL)
  .tops_to_det(tt)
}

# ptrees: point-based PTrees (Vega 2014). Its locate_trees path is broken under
# lidR 4.3.2 ("object not a >= 2-column array"), but segment_trees works and
# returns per-point treeID -- an instance segmentation -- which collapses through
# the bridge's reduce_instances() exactly like the AMS3D crown_id arm.
# inst_path (#V6): when set, the segmented cloud is persisted (treeID as an
# integer extra dim, 0 = unassigned) BEFORE the apex collapse.
det_ptrees <- function(las, hmin = 2, k = c(30, 15), inst_path = NULL) {
  # ptrees' C routine (C_lastrees_ptrees) hard-segfaults -- uncatchable by the
  # tryCatch below -- when there are too few returns above hmin (e.g. a treeless
  # clip on a sparse rung). Such a segfault kills the plot's worker and stops
  # the run (all rungs + all arms). Skip safely: too few canopy points means
  # ptrees would detect nothing anyway, so return a 0-row frame (legit recall=0)
  # without entering C, keeping the other detectors' results for the cell intact.
  if (sum(las$Z >= hmin) < min(k)) {
    empty <- data.frame(x = numeric(), y = numeric(), z = numeric())
    assert_detection_contract(empty)
    return(empty)
  }
  seg <- tryCatch(lidR::segment_trees(las, lidRplugins::ptrees(k = k, hmin = hmin)),
                  error = function(e) NULL)
  if (is.null(seg)) return(NULL)            # crash -> skip (equal-set guard drops it)
  if (!"treeID" %in% names(seg@data)) return(NULL)
  if (!is.null(inst_path))
    tryCatch(write_instances_laz(seg, inst_path, id_col = "treeID"),
             error = function(e) warning("instance persist failed: ",
                                         conditionMessage(e), call. = FALSE))
  det <- reduce_instances(seg@data, id_col = "treeID", x = "X", y = "Y", z = "Z")
  assert_detection_contract(det)
  det
}

## ---- fixed-window control -------------------------------------------------
# WS_FIXED=<metres> replaces the chm_vwf arm's variable window by one constant
# window diameter. Returns NULL (variable window) or the diameter. It changes
# that arm only and keeps its label, so it runs alone.
fixed_window_arg <- function(value, arms) {
  if (is.null(value)) return(NULL)
  ws <- suppressWarnings(as.numeric(value))
  if (length(ws) != 1L || !is.finite(ws) || ws <= 0)
    stop("WS_FIXED must be one positive window diameter in metres", call. = FALSE)
  if (!identical(arms, "chm_vwf"))
    stop("WS_FIXED changes the chm_vwf arm only: run it with ARMS=chm_vwf in its ",
         "own job directory", call. = FALSE)
  ws
}

# A job directory holds one window configuration. Results written with another
# one (the variable window, or another WS_FIXED) stop the run before anything
# is overwritten. A fixed-window directory also keeps one smoothing threshold:
# its rows record the SMOOTH_BELOW of their run, and a run with another
# threshold, or on rows that record none, stops as well.
fixed_window_guard <- function(result_file, ws, smooth_below = NULL) {
  if (!file.exists(result_file)) return(invisible(TRUE))
  old <- tryCatch(read.csv(result_file, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(old) || !nrow(old)) return(invisible(TRUE))
  label <- function(w) if (is.na(w)) "the variable window" else sprintf("WS_FIXED=%g", w)
  held <- if ("ws_fixed" %in% names(old)) unique(as.numeric(old$ws_fixed)) else NA_real_
  want <- if (is.null(ws)) NA_real_ else as.numeric(ws)
  if (length(held) != 1L || !identical(is.na(held), is.na(want)) ||
      (!is.na(want) && !isTRUE(all.equal(held, want))))
    stop(sprintf("%s holds results made with %s, not %s; use another job directory",
                 result_file, paste(vapply(held, label, ""), collapse = " and "), label(want)),
         call. = FALSE)
  if (!is.na(want)) {
    if (is.null(smooth_below)) stop("A fixed-window run needs its smoothing threshold", call. = FALSE)
    sb <- if ("smooth_below" %in% names(old)) unique(as.numeric(old$smooth_below)) else NA_real_
    if (length(sb) != 1L || is.na(sb) || !isTRUE(all.equal(sb, as.numeric(smooth_below))))
      stop(sprintf("%s holds results made with SMOOTH_BELOW=%s, not %g; use another job directory",
                   result_file, if (length(sb) == 1L && is.na(sb)) "unrecorded" else
                     paste(sprintf("%g", sb), collapse = " and "), smooth_below), call. = FALSE)
  }
  invisible(TRUE)
}

## ---- args ----------------------------------------------------------------
args  <- strsplit(commandArgs(TRUE), "=")
A     <- setNames(lapply(args, `[`, 2), sapply(args, `[`, 1))
SITE  <- if (is.null(A$SITE))  "SOAP" else A$SITE
PLOTS <- if (is.null(A$PLOTS) || A$PLOTS == "ALL") NULL else strsplit(A$PLOTS, ",")[[1]]
CORES <- as.integer(if (is.null(A$CORES)) 6 else A$CORES)
TOL   <- as.numeric(if (is.null(A$TOL)) 4.0 else A$TOL)
A_VWF <- as.numeric(if (is.null(A[["A"]])) 0.10 else A[["A"]])  # exact match: A$A would read ARMS=
# SMOOTH_BELOW= passes the baseline's smoothing threshold to detect_lasr (first
# returns/m² below which the 0.5 m canopy model is smoothed; 8 is the paper
# rule, 0 disables the smoothing for the sensitivity run).
SMOOTH_BELOW <- as.numeric(if (is.null(A$SMOOTH_BELOW)) 8 else A$SMOOTH_BELOW)
ARMS  <- c("lmfauto", "multichm", "ptrees", "chm_vwf")
# ARMS= runs a subset (the compute-cost timings run each detector alone).
if (!is.null(A$ARMS)) {
  ARMS <- intersect(ARMS, strsplit(A$ARMS, ",")[[1]])
  if (!length(ARMS)) stop("ARMS must name lmfauto, multichm, ptrees and/or chm_vwf")
}
WS_FIXED <- fixed_window_arg(A[["WS_FIXED"]], ARMS)

run_main <- function() {
  nd  <- file.path(d, "neon", SITE)
  gt  <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc  <- read.csv(file.path(nd, "plot_centroids.csv"),     stringsAsFactors = FALSE)
  fz  <- frozen_scope(d, SITE, A, gt)     # declared population + sealed root
  gt  <- fz$gt
  invisible(neon_validate_inputs(gt, pc))
  keep   <- fz$plots
  if (!is.null(PLOTS)) keep <- intersect(keep, PLOTS)
  keep   <- intersect(keep, pc$plotID)
  cat(sprintf("[%s] lidRplugins plots (%s): %d (%s)\n", SITE, fz$population, length(keep),
              paste(keep, collapse = ",")))
  # ptrees instance clouds record the sealed root that made them; a directory
  # made on other clips must be moved aside first.
  fixed_window_guard(file.path(nd, "lidrplugins_results.csv"), WS_FIXED, SMOOTH_BELOW)
  frozen_stamp(file.path(nd, "ptrees_instances"), fz$root)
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
      las <- tryCatch(readLAS(prep$normalized), error = function(e) NULL)
      if (is.null(las) || is.empty(las)) next
      res <- if (frdens >= 8) 0.25 else 0.5     # density-derived, like CHM-VWF
      rlab <- ifelse(is.na(rung), "native", as.character(rung))
      run_det <- list(
        lmfauto  = function() det_lmfauto(las, hmin = 2),
        multichm = function() det_multichm(las, res = res, a = A_VWF),
        ptrees   = function() det_ptrees(las, hmin = 2,
                              inst_path = file.path(nd, "ptrees_instances",
                                                    paste0(pid, "_", rlab, ".laz"))),
        chm_vwf  = function() tryCatch(detect_lasr(prep$normalized, res, A_VWF, frdens,
                                                   smooth_below = SMOOTH_BELOW,
                                                   ws = WS_FIXED),
                                       error = function(e) NULL))
      dets <- lapply(run_det[ARMS], function(f) f())
      for (nm in names(dets)) {
        det <- dets[[nm]]
        if (is.null(det)) next                  # crash -> skip this detector/cell
        persist_detections(file.path(nd, paste0(nm, "_detections")), pid, rung, det)
        sc <- tryCatch(score_plot(stems, det, tol_xy = TOL, core_cx = cx,
                                  core_cy = cy, core_half = ph),
                       error = function(e) NULL)
        if (is.null(sc)) next
        sc <- cbind(data.frame(site = SITE, plot = pid, plotType = ci$plotType,
                               detector = nm,
                               rung = ifelse(is.na(rung), "native", as.character(rung)),
                               pdens = round(pdens, 2), frdens = round(frdens, 2),
                               chm_res = if (nm %in% c("multichm","chm_vwf")) res else NA_real_,
                               n_apex = nrow(det)), sc)
        out[[length(out) + 1]] <- sc
      }
    }
    if (!length(out)) return(NULL)
    do.call(rbind, out)
  }

  res_list <- plot_lapply(keep, function(p)
                tryCatch(run_plot(p), error = function(e) {
                  message("plot ", p, " failed: ", conditionMessage(e)); e }),
                mc.cores = CORES, mc.preschedule = FALSE)
  # A failed plot (e.g. a frozen cell that no longer matches its hash) must not
  # leave the population silently smaller.
  stop_failed_plots(keep, res_list)
  results <- do.call(rbind, Filter(Negate(is.null), res_list))
  if (is.null(results) || !nrow(results)) { cat("no lidRplugins results\n"); return(invisible()) }
  results$tp_core <- round(results$precision * results$n_det)
  if (!is.null(WS_FIXED)) { results$ws_fixed <- WS_FIXED; results$smooth_below <- SMOOTH_BELOW }
  write.csv(results, file.path(nd, "lidrplugins_results.csv"), row.names = FALSE)
  cat(sprintf("[%s] lidRplugins DONE: %d rows -> %s\n", SITE, nrow(results),
              file.path(nd, "lidrplugins_results.csv")))

  guarded <- equal_set_guard(results, arms = ARMS)
  if (length(attr(guarded, "dropped")))
    cat(sprintf("equal-set guard dropped %d (plot,rung) cells\n",
                length(attr(guarded, "dropped"))))
  cat("\n=== Pooled recall/precision/F1 by detector (common cells) ===\n")
  pooled <- do.call(rbind, lapply(ARMS, function(a) {
    s <- guarded[guarded$detector == a, ]; if (!nrow(s)) return(NULL)
    cbind(detector = a, pool(s)) }))
  print(pooled[, c("detector","n_plots","n_ref","recall","precision","F1",
                   "rec_dominant","rec_understory")], row.names = FALSE, digits = 3)
}

if (sys.nframe() == 0L) run_main()
