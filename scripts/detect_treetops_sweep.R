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

# TREETOPS trial (post hoc, outside the paper's twelve arms), as declared in
# docs/treetops-trial-protocol.md with its Amendment 1: TREETOPS::get_TREETOPS()
# on the baseline's own unsmoothed lasR canopy model of every thinned frozen
# clip (the sealed root and its declared population, as the other drivers read
# them), once per clip under the limits of the amendment, then the four
# configurations of TT_CONFIGS (treetops_lib.R) from the stored markers, each
# scored with the benchmark's matcher against the field stems of the plot core,
# exactly as detect_lidartree_sweep.R scores. Native density is refused.
# Per cell (plot x thinned rung): one detect_lasr(..., smooth_below = 0,
# return_chm = TRUE) call gives the raster (0.5 m below 8 first returns/m2,
# 0.25 m at or above) and the baseline tops of the same call; the tops are
# scored as chm_vwf_unsmoothed in treetops_parity.csv (check 1 of the
# protocol). The raster goes to a child process (tt_run_child) that runs
# get_TREETOPS(min_H = 2, level_increment = 0.2) under a 60-minute and an
# 8 GiB address-space limit; its markers are stored before any configuration
# is derived from them.
# Modes (MODE=):
#   prepare  for SITES=: checks the package and the job directory's earlier
#            cell records, stamps the detection and cell directories with the
#            sealed root and writes $CLAUDE_JOB_DIR/treetops_cells.tsv, the
#            cells to run (site, plot, plotType, rung): the declared plots with
#            stems in the core, at every thinned rung of the root (or RUNGS=)
#            whose clip is usable and below the plot's native density
#   cell     one cell, SITE= PLOT= RUNG=; skipped when its record exists
#            (cell.rds), unless REDO=1. A cell interrupted after its raster or
#            markers were stored reuses them: the long call is never repeated
#            for stored markers, and markers are reused only with the raster
#            they were made from
#   collect  for SITES=: assembles the site tables below from the cell records
#            of the cells of treetops_cells.tsv
#   site     (default) prepare, every cell of SITE= in turn, then collect
# Usage (TREETOPS installed by install_treetops.sh in the library named by R_LIBS):
#   R_LIBS=<library> Rscript scripts/detect_treetops_sweep.R [MODE=site] [SITE=SOAP]
#       [SITES=SJER,SOAP,TEAK,WREF,ABBY] [PLOT=..] [RUNG=..] [PLOTS=ALL]
#       [RUNGS=<thinned rungs of the root>] [TOL=4] [A=0.10] [POP=adopted]
#       [FROZEN_ROOT=...] [REDO=0] [CORES=1]
# Output under $CLAUDE_JOB_DIR/neon/<SITE>/:
#   treetops_cells/<plot>__<rung>/  chm.tif (the raster given to the package),
#                          baseline_tops.rds (the tops of the same lasR call),
#                          markers.rds (the child's markers, CRS, call seconds,
#                          warnings and package source), time.txt (GNU time),
#                          child.log, child.err, cell.rds (the cell's record,
#                          written last) and status.txt (ok, skipped or
#                          failed:<time|memory|error>)
#   <label>_detections/<plot>__<rung>.csv  the tops each configuration scored
#   treetops_results.csv   one row per plot x rung x configuration (collect)
#   treetops_parity.csv    one row per plot x rung: chm_vwf_unsmoothed (collect)
#   treetops_failures.csv  site, plot, rung, detector, stage, limit, message
#   treetops_calls.csv     one row per cell: the call's status, limit, seconds,
#                          peak memory and markers
#   treetops_missing.csv   cells of treetops_cells.tsv without a record
# A failed call (a limit or an error) leaves its cell without result rows and
# is recorded for every configuration; a call without a marker gives rows with
# no detection. A job directory holds one package source (tt_cells_guard).
suppressMessages({ library(lidR); library(sf); library(terra); library(data.table) })
options(lidR.progress = FALSE)
d <- .job_dir()
.find2 <- function(rel) Find(file.exists, c(file.path("scripts", rel),
                                            file.path("..", "..", "scripts", rel),
                                            file.path(getwd(), "scripts", rel)))
source(.find2("sweep_lib.R"))
source(.find2("model_bench_lib.R"))
source(.find2("treetops_lib.R"))

TT_FAILURE_COLS <- c("site", "plot", "rung", "detector", "stage", "limit", "message")
TT_CALL_COLS <- c("site", "plot", "plotType", "rung", "frdens", "chm_res", "chm_rows", "chm_cols",
                  "chm_max", "status", "limit", "secs", "process_secs", "peak_mb", "exit", "n_markers",
                  "n_levels", "n_warnings", "reused", "message", "source_sha256")
TT_CELL_LIST <- "treetops_cells.tsv"
TT_NATIVE_REFUSAL <- paste("TREETOPS is not run at native density (Amendment 1 of",
                           "docs/treetops-trial-protocol.md)")
tt_empty <- function(cols)
  as.data.frame(setNames(replicate(length(cols), character(), simplify = FALSE), cols),
                stringsAsFactors = FALSE)
tt_bind <- function(parts, cols = NULL) {
  parts <- Filter(function(x) !is.null(x) && nrow(x) > 0, parts)
  if (length(parts)) { out <- do.call(rbind, parts); rownames(out) <- NULL; return(out) }
  if (is.null(cols)) NULL else tt_empty(cols)
}
tt_is_native <- function(rung) length(rung) != 1L || is.na(rung) || identical(as.character(rung), "native")

## ---- one cell -------------------------------------------------------------------------
# The parity row and the four configurations of one plot x thinned rung cell
# of the clip `las_file`, with every file of the cell under `cell_dir`.
# `canopy` makes the raster (detect_lasr), `call` runs the package in a child
# process (tt_run_child) and `finalize` derives a configuration
# (tt_finalize); all three are arguments so that tests can run the cell on a
# synthetic stand. Returns list(results, parity, failures, call, dets): dets
# holds, per configuration with a result row, the x, y, z tops it scored.
tt_cell <- function(las_file, frdens, pdens, stems, cx, cy, ph, site, plot, plot_type, rung, cell_dir,
                    sha, a_vwf = 0.10, tol = 4, canopy = detect_lasr, call = tt_run_child,
                    finalize = tt_finalize, reuse = TRUE) {
  if (tt_is_native(rung)) stop(TT_NATIVE_REFUSAL, call. = FALSE)
  rlab <- as.character(rung)
  res <- tt_res(frdens)
  dir.create(cell_dir, recursive = TRUE, showWarnings = FALSE)
  fp <- setNames(file.path(cell_dir, TT_CELL_FILES), names(TT_CELL_FILES))
  fails <- list(); rows <- list(); dets <- list()
  fail <- function(detector, stage, msg, limit = NA_character_)
    fails[[length(fails) + 1]] <<- data.frame(site = site, plot = plot, rung = rlab, detector = detector,
                                              stage = stage, limit = limit, message = msg,
                                              stringsAsFactors = FALSE)
  head_cols <- function(detector, n_apex)
    data.frame(site = site, plot = plot, plotType = plot_type, detector = detector, rung = rlab,
               pdens = round(pdens, 2), frdens = round(frdens, 2), chm_res = res, n_apex = n_apex,
               stringsAsFactors = FALSE)
  score <- function(det, detector) {
    sc <- tryCatch(score_plot(stems, det, tol_xy = tol, core_cx = cx, core_cy = cy, core_half = ph),
                   error = function(e) e)
    if (inherits(sc, "error")) { fail(detector, "score", conditionMessage(sc)); return(NULL) }
    sc$tp_core <- if (sc$n_det > 0) round(sc$precision * sc$n_det) else 0
    sc
  }
  call_row <- function(status, limit, cl, chm, n_markers, n_levels, reused, msg)
    data.frame(site = site, plot = plot, plotType = plot_type, rung = rlab, frdens = round(frdens, 2),
               chm_res = res, chm_rows = if (is.null(chm)) NA_integer_ else terra::nrow(chm),
               chm_cols = if (is.null(chm)) NA_integer_ else terra::ncol(chm),
               chm_max = if (is.null(chm)) NA_real_ else
                 suppressWarnings(max(terra::values(chm, mat = FALSE), na.rm = TRUE)),
               status = status, limit = limit, secs = cl$secs, process_secs = cl$process_secs,
               peak_mb = cl$peak_mb, exit = cl$exit, n_markers = n_markers, n_levels = n_levels,
               n_warnings = length(cl$warnings), reused = reused, message = msg, source_sha256 = sha,
               stringsAsFactors = FALSE)
  no_call <- list(secs = NA_real_, process_secs = NA_real_, peak_mb = NA_real_, exit = NA_integer_,
                  warnings = character())
  done <- function(call) list(results = tt_bind(rows), parity = parity,
                              failures = tt_bind(fails, TT_FAILURE_COLS), call = call, dets = dets)

  # 1. The raster and the baseline tops of one lasR call, stored; reused when
  # both are stored (the tops are written after the raster).
  reused_raster <- reuse && file.exists(fp[["chm"]]) && file.exists(fp[["tops"]])
  if (reused_raster) {
    tops <- readRDS(fp[["tops"]])
  } else {
    unlink(fp[c("chm", "tops", "markers")])
    r <- tryCatch(canopy(las_file, res, a_vwf, frdens, smooth_below = 0, return_chm = TRUE),
                  error = function(e) e)
    if (inherits(r, "error")) {
      for (a in c("chm_vwf_unsmoothed", TT_CONFIGS$arm)) fail(a, "canopy_model", conditionMessage(r))
      parity <- NULL
      return(done(call_row("failed", NA_character_, no_call, NULL, NA_integer_, NA_integer_, FALSE,
                           paste("canopy model:", conditionMessage(r)))))
    }
    tt_write_chm(r$chm, fp[["chm"]])
    tops <- data.frame(x = as.numeric(r$tops$x), y = as.numeric(r$tops$y), z = as.numeric(r$tops$z))
    tt_save_rds(tops, fp[["tops"]])
    rm(r); invisible(gc(verbose = FALSE))
  }
  chm <- terra::rast(fp[["chm"]])
  if (abs(terra::res(chm)[1] - res) > 1e-9)
    stop(sprintf("%s has resolution %g, not %g", fp[["chm"]], terra::res(chm)[1], res), call. = FALSE)

  # 2. Parity: the unsmoothed baseline's tops of the same lasR call.
  parity <- NULL
  sc <- score(tops, "chm_vwf_unsmoothed")
  if (!is.null(sc)) parity <- cbind(head_cols("chm_vwf_unsmoothed", nrow(tops)), sc)

  # 3. The call, in a child process; stored markers are reused with their raster.
  reused <- reused_raster && file.exists(fp[["markers"]])
  if (reused) {
    rec <- readRDS(fp[["markers"]])
    tm <- tt_parse_time(file.path(cell_dir, "time.txt"))
    cl <- list(status = "ok", limit = NA_character_, markers = rec$markers, crs = rec$crs,
               secs = as.numeric(rec$secs), process_secs = tm$elapsed_s, peak_mb = tm$peak_mb,
               exit = 0L, message = "", warnings = as.character(rec$warnings),
               source_sha256 = rec$source_sha256)
  } else {
    cl <- call(fp[["chm"]], fp[["markers"]], cell_dir)
  }
  if (!identical(cl$status, "ok")) {
    for (a in TT_CONFIGS$arm) fail(a, "get_TREETOPS", cl$message, cl$limit)
    return(done(call_row(paste0("failed:", if (is.na(cl$limit)) "error" else cl$limit), cl$limit, cl,
                         chm, NA_integer_, NA_integer_, reused, cl$message)))
  }
  if (!identical(cl$source_sha256, sha))
    stop(sprintf("The markers of %s were made with TREETOPS source %s, not %s", cell_dir,
                 cl$source_sha256, sha), call. = FALSE)
  mk <- cl$markers
  n_levels <- length(unique(mk$Z_level))

  # 4. The configurations, from the stored markers.
  for (i in seq_len(nrow(TT_CONFIGS))) {
    cf <- TT_CONFIGS[i, ]
    det <- tryCatch(finalize(mk, cl$crs, cf$distance, cf$min_h), error = function(e) e)
    if (inherits(det, "error")) { fail(cf$arm, "finalize", conditionMessage(det)); next }
    note <- attr(det, "note"); n_no_z <- attr(det, "n_no_z")
    det <- data.frame(x = as.numeric(det$x), y = as.numeric(det$y), z = as.numeric(det$z))
    s <- score(det, cf$arm)
    if (is.null(s)) next
    rows[[length(rows) + 1]] <- cbind(
      head_cols(cf$arm, nrow(det)), s,
      data.frame(distance = cf$distance, min_h = cf$min_h, level_increment = TT_LEVEL_INCREMENT,
                 n_markers = nrow(mk), n_levels = n_levels, n_below5 = sum(det$z < TT_LOW_Z),
                 share_below5 = if (nrow(det)) mean(det$z < TT_LOW_Z) else NA_real_, secs = cl$secs,
                 process_secs = cl$process_secs, peak_mb = cl$peak_mb, reused = reused,
                 note = if (is.null(note)) "" else note, n_no_z = if (is.null(n_no_z)) 0L else n_no_z,
                 source_sha256 = sha, stringsAsFactors = FALSE))
    dets[[cf$arm]] <- det
  }
  done(call_row("ok", NA_character_, cl, chm, nrow(mk), n_levels, reused, ""))
}

# The one-word status of a finished cell: ok, or failed:<time|memory|error>
# when any configuration failed (a limit wins over an error).
tt_cell_status <- function(cell) {
  f <- cell$failures
  if (is.null(f) || !nrow(f)) return("ok")
  lim <- intersect(TT_LIMITS, f$limit)
  paste0("failed:", if (length(lim)) lim[1] else "error")
}

## ---- the cells of a job directory -------------------------------------------------------
# Population, stems, centroids and root of one site, as the other drivers read them.
tt_site_scope <- function(d, site, A) {
  nd <- file.path(d, "neon", site)
  gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
  fz <- frozen_scope(d, site, A, gt)
  invisible(neon_validate_inputs(fz$gt, pc))
  list(nd = nd, gt = fz$gt, pc = pc, root = fz$root, plots = intersect(fz$plots, pc$plotID),
       population = fz$population)
}
tt_core_stems <- function(sc, pid) {
  ci <- sc$pc[sc$pc$plotID == pid, ][1, ]
  ph <- plot_half(ci$plotType)
  list(ci = ci, ph = ph, stems = sc$gt[sc$gt$plotID == pid & abs(sc$gt$E - ci$easting) <= ph &
                                         abs(sc$gt$N - ci$northing) <= ph, , drop = FALSE])
}
# The thinned rungs to run: the root's, or the subset RUNGS= names. Native
# density is refused.
tt_rungs <- function(root, wanted = NULL) {
  have <- frozen_root_rungs(root)
  if (is.null(wanted)) return(have)
  w <- strsplit(wanted, ",", fixed = TRUE)[[1]]
  if (any(tolower(w) == "native")) stop(TT_NATIVE_REFUSAL, call. = FALSE)
  v <- suppressWarnings(as.numeric(w))
  if (anyNA(v) || !all(v %in% have))
    stop("RUNGS must name thinned rungs of the root (", paste(have, collapse = ","), ")", call. = FALSE)
  have[have %in% v]
}
# Whether a thinned cell is run, from the root's clip manifest: its clip is
# usable and holds points, the plot's native clip is usable, and the rung lies
# below the native all-return density (the drivers' no-upsampling rule).
tt_runnable <- function(cm, site, plot, rung) {
  nat <- cm[cm$site == site & cm$plot == plot & cm$rung == "native", , drop = FALSE]
  row <- cm[cm$site == site & cm$plot == plot & cm$rung == as.character(rung), , drop = FALSE]
  nrow(nat) == 1L && nrow(row) == 1L && identical(nat$status, "ok") && identical(row$status, "ok") &&
    is.finite(nat$pdens) && rung < nat$pdens && isTRUE(row$pdens > 0)
}

# MODE=prepare: guard, stamps and the list of cells.
tt_prepare <- function(d, sites, A) {
  sha <- tt_require()
  out <- list()
  for (site in sites) {
    sc <- tt_site_scope(d, site, A)
    tt_cells_guard(sc$nd, sha)
    for (nm in TT_CONFIGS$arm) frozen_stamp(file.path(sc$nd, paste0(nm, "_detections")), sc$root)
    frozen_stamp(file.path(sc$nd, TT_CELLS_DIR), sc$root)
    cm <- frozen_clip_manifest(sc$root)
    rungs <- tt_rungs(sc$root, A[["RUNGS"]])
    plots <- sc$plots
    if (!is.null(A[["PLOTS"]]) && A[["PLOTS"]] != "ALL") plots <- intersect(plots, strsplit(A[["PLOTS"]], ",")[[1]])
    for (pid in plots) {
      cs <- tt_core_stems(sc, pid)
      if (!nrow(cs$stems)) next
      for (r in rungs) if (tt_runnable(cm, site, pid, r))
        out[[length(out) + 1]] <- data.frame(site = site, plot = pid, plotType = cs$ci$plotType,
                                             rung = as.character(r), stringsAsFactors = FALSE)
    }
    cat(sprintf("[%s] prepared: population %s, %d plots, rungs %s\n", site, sc$population,
                length(plots), paste(rungs, collapse = ",")))
  }
  cells <- tt_bind(out, c("site", "plot", "plotType", "rung"))
  # Tower plots (the larger rasters) first, for the scheduling of parallel cells.
  cells <- cells[order(cells$plotType != "tower", seq_len(nrow(cells))), , drop = FALSE]
  f <- file.path(d, TT_CELL_LIST)
  write.table(cells, paste0(f, ".part"), sep = "\t", quote = FALSE, row.names = FALSE)
  if (!file.rename(paste0(f, ".part"), f)) stop("Could not write ", f, call. = FALSE)
  cat(sprintf("%d cells -> %s\n", nrow(cells), f))
  invisible(cells)
}

# MODE=cell: one cell, written to its directory and its detection files.
tt_run_cell <- function(d, site, pid, rung, A, redo = FALSE, a_vwf = 0.10, tol = 4) {
  if (tt_is_native(rung)) stop(TT_NATIVE_REFUSAL, call. = FALSE)
  rung <- as.numeric(rung)
  sha <- tt_require()
  sc <- tt_site_scope(d, site, A)
  if (!pid %in% sc$plots) stop(pid, " is not a declared plot of ", site, call. = FALSE)
  cdir <- tt_cell_dir(sc$nd, pid, rung)
  fp <- setNames(file.path(cdir, TT_CELL_FILES), names(TT_CELL_FILES))
  if (!redo && file.exists(fp[["cell"]])) {
    cat(sprintf("cell %s %s %s: stored (%s)\n", site, pid, rung,
                if (file.exists(fp[["status"]])) readLines(fp[["status"]], warn = FALSE)[1] else "?"))
    return(invisible("stored"))
  }
  frozen_stamp_check(file.path(sc$nd, TT_CELLS_DIR), sc$root)
  for (nm in TT_CONFIGS$arm) frozen_stamp_check(file.path(sc$nd, paste0(nm, "_detections")), sc$root)
  if (redo) unlink(cdir, recursive = TRUE)
  dir.create(cdir, recursive = TRUE, showWarnings = FALSE)
  unlink(fp[c("cell", "status")])
  write_status <- function(x) writeLines(x, fp[["status"]])
  cs <- tt_core_stems(sc, pid)
  cm <- frozen_clip_manifest(sc$root)
  prep <- if (nrow(cs$stems) && tt_runnable(cm, site, pid, rung))
    frozen_clip(NULL, site, pid, rung, cs$ci$easting, cs$ci$northing, cs$ph, sc$root) else NULL
  if (is.null(prep)) {
    tt_save_rds(list(results = NULL, parity = NULL, failures = tt_empty(TT_FAILURE_COLS), call = NULL,
                     skipped = TRUE, source_sha256 = sha, site = site, plot = pid, rung = as.character(rung)),
                fp[["cell"]])
    write_status("skipped")
    cat(sprintf("cell %s %s %s: skipped (no stems, unusable clip or upsampled)\n", site, pid, rung))
    return(invisible("skipped"))
  }
  cell <- tt_cell(prep$normalized, prep$frdens, prep$pdens, cs$stems, cs$ci$easting, cs$ci$northing,
                  cs$ph, site, pid, cs$ci$plotType, rung, cdir, sha, a_vwf = a_vwf, tol = tol)
  for (nm in TT_CONFIGS$arm) {
    ddir <- file.path(sc$nd, paste0(nm, "_detections"))
    if (!is.null(cell$dets[[nm]])) persist_detections(ddir, pid, rung, cell$dets[[nm]])
    else unlink(frozen_detections_file(ddir, pid, rung))
  }
  status <- tt_cell_status(cell)
  tt_save_rds(list(results = cell$results, parity = cell$parity, failures = cell$failures, call = cell$call,
                   skipped = FALSE, source_sha256 = sha, site = site, plot = pid, rung = as.character(rung),
                   finished = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")), fp[["cell"]])
  write_status(status)
  k <- cell$call
  cat(sprintf("cell %s %s %s: %s, call %s s, process %s s, peak %s MB, %s markers, tops %s\n", site, pid,
              rung, status, format(round(k$secs, 1)), format(round(k$process_secs, 1)),
              format(round(k$peak_mb)), k$n_markers,
              paste(vapply(TT_CONFIGS$arm, function(a) as.character(NROW(cell$dets[[a]])), ""), collapse = "/")))
  invisible(status)
}

# MODE=collect: the site tables from the cell records.
tt_collect <- function(d, sites) {
  f <- file.path(d, TT_CELL_LIST)
  if (!file.exists(f)) stop("No ", f, "; run MODE=prepare first", call. = FALSE)
  cells <- read.delim(f, colClasses = "character")
  for (site in sites) {
    nd <- file.path(d, "neon", site)
    x <- cells[cells$site == site, , drop = FALSE]
    recs <- lapply(seq_len(nrow(x)), function(i) {
      cf <- file.path(tt_cell_dir(nd, x$plot[i], x$rung[i]), TT_CELL_FILES[["cell"]])
      if (file.exists(cf)) readRDS(cf) else NULL
    })
    have <- !vapply(recs, is.null, logical(1))
    got <- recs[have]
    results <- tt_bind(lapply(got, `[[`, "results"))
    parity <- tt_bind(lapply(got, `[[`, "parity"))
    failures <- tt_bind(lapply(got, `[[`, "failures"), TT_FAILURE_COLS)
    calls <- tt_bind(lapply(got, `[[`, "call"), TT_CALL_COLS)
    missing <- x[!have, c("site", "plot", "rung"), drop = FALSE]
    write.csv(failures, file.path(nd, "treetops_failures.csv"), row.names = FALSE)
    write.csv(calls, file.path(nd, "treetops_calls.csv"), row.names = FALSE)
    write.csv(missing, file.path(nd, "treetops_missing.csv"), row.names = FALSE)
    for (t in list(list(rows = results, file = "treetops_results.csv"),
                   list(rows = parity, file = "treetops_parity.csv"))) {
      p <- file.path(nd, t$file)
      if (!is.null(t$rows) && nrow(t$rows)) write.csv(t$rows, p, row.names = FALSE)
      else if (file.exists(p) && !file.remove(p)) stop("Could not remove the stale ", p, call. = FALSE)
    }
    cat(sprintf("[%s] collected %d of %d cells: %d result rows, %d failure rows, %d missing\n", site,
                sum(have), nrow(x), NROW(results), nrow(failures), nrow(missing)))
  }
  invisible(TRUE)
}

## ---- args ----------------------------------------------------------------------------
# Exact lookups (A[["..."]]): A$A would read ARMS=, A$PLOT would read PLOTS=.
args  <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A     <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
MODE  <- if (is.null(A[["MODE"]])) "site" else A[["MODE"]]
SITE  <- if (is.null(A[["SITE"]])) "SOAP" else A[["SITE"]]
SITES <- strsplit(if (is.null(A[["SITES"]])) "SJER,SOAP,TEAK,WREF,ABBY" else A[["SITES"]], ",")[[1]]
TOL   <- as.numeric(if (is.null(A[["TOL"]])) 4.0 else A[["TOL"]])
A_VWF <- as.numeric(if (is.null(A[["A"]])) 0.10 else A[["A"]])
REDO  <- identical(A[["REDO"]], "1")
CORES <- as.integer(if (is.null(A[["CORES"]])) 1 else A[["CORES"]])

run_main <- function() {
  if (!MODE %in% c("prepare", "cell", "collect", "site")) stop("MODE must be prepare, cell, collect or site")
  if (!identical(CORES, 1L)) stop("CORES must be 1: cells run in parallel as separate processes")
  if (!is.null(A[["RUNG"]]) && tt_is_native(A[["RUNG"]])) stop(TT_NATIVE_REFUSAL, call. = FALSE)
  if (!is.null(A[["RUNGS"]])) invisible(tt_rungs(frozen_root(d, A[["FROZEN_ROOT"]]), A[["RUNGS"]]))
  lidR::set_lidr_threads(1L)
  switch(MODE,
         prepare = tt_prepare(d, SITES, A),
         collect = tt_collect(d, SITES),
         cell = {
           for (k in c("SITE", "PLOT", "RUNG")) if (is.null(A[[k]])) stop("MODE=cell needs ", k, "=")
           tt_run_cell(d, A[["SITE"]], A[["PLOT"]], A[["RUNG"]], A, redo = REDO, a_vwf = A_VWF, tol = TOL)
         },
         site = {
           cells <- tt_prepare(d, SITE, A)
           for (i in seq_len(nrow(cells)))
             tt_run_cell(d, SITE, cells$plot[i], cells$rung[i], A, redo = REDO, a_vwf = A_VWF, tol = TOL)
           tt_collect(d, SITE)
         })
  invisible()
}

if (sys.nframe() == 0L) run_main()
