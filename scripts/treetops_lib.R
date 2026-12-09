# TREETOPS trial (post hoc, outside the paper's twelve arms), as declared in
# docs/treetops-trial-protocol.md and its Amendment 1: TREETOPS::get_TREETOPS()
# on the baseline's own unsmoothed lasR canopy model of each thinned frozen
# clip, once per clip, then finalize_TREETOPS() in the four configurations of
# TT_CONFIGS. Pure helpers, the package check and the child-process runner.
# Sourced after sweep_lib.R and model_bench_lib.R by detect_treetops_sweep.R,
# and on its own by treetops_child.R (the child process) and the runner's
# preflight. The package lives in its own library, installed by
# install_treetops.sh: run R with R_LIBS naming it.

## ---- the pinned package -----------------------------------------------------------
TT_PACKAGE <- "TREETOPS"
TT_VERSION <- "0.1.0"
TT_COMMIT <- "bb2a18642f512e4b44843307ad4f3fa86e4e659c"
TT_SOURCE_SHA256 <- "1e6c8cc2df2f0da91eaf3955d558bd8d157d0f2f745d256e0c62a8bf40f220ca"
TT_REMOVED_LINE <- "usethis::use_pipe()"
TT_RECORD <- "treetops_source.dcf"      # written by install_treetops.sh

## ---- the calls and the configurations ----------------------------------------------
# get_TREETOPS(<canopy model>, min_H = 2, level_increment = 0.2), once per clip.
TT_CALL_MIN_H <- 2
TT_LEVEL_INCREMENT <- 0.2
# finalize_TREETOPS(<markers>, distance, min_H): one row per configuration,
# the primary first.
TT_CONFIGS <- data.frame(
  arm      = c("treetops", "treetops_hmin5", "treetops_d25", "treetops_d15"),
  distance = c(5, 5, 2.5, 1.5),
  min_h    = c(2, 5, 2, 2),
  stringsAsFactors = FALSE)
TT_PRIMARY <- "treetops"
# Check 5 of the protocol: every top of `inner` is a top of `outer`.
TT_NESTING <- data.frame(inner = c("treetops_hmin5", "treetops", "treetops_d25"),
                         outer = c("treetops", "treetops_d25", "treetops_d15"),
                         stringsAsFactors = FALSE)
# The benchmark's resolution rule (0.25 m at >= 8 first returns/m2, else 0.5 m)
# and the height below which a top counts as low in the tables.
TT_RES_GATE <- 8
TT_LOW_Z <- 5

## ---- the limits of Amendment 1 -------------------------------------------------------
# One call per child process, stopped at 60 minutes (TERM, then KILL 30 s
# later) and refused more than 8 GiB of address space (ulimit -v, KiB). A call
# that reaches either limit is a failed cell; the run stops when more than 5%
# of its cells reached a limit.
TT_TIME_LIMIT_S <- 3600
TT_MEM_LIMIT_KB <- 8 * 1024 * 1024
TT_KILL_AFTER_S <- 30
TT_FAIL_SHARE <- 0.05
TT_LIMITS <- c("time", "memory")
# Messages of an allocation refused under the address-space limit (R, C++,
# GDAL and the C library).
TT_MEMORY_PATTERN <- paste0("cannot allocate|bad_alloc|memory exhausted|out of memory|",
                            "could not allocate|failed to allocate|allocation fail")

## ---- the package check ----------------------------------------------------------------
# What is installed: the package's version and its installation record, or
# NULL when the package is not found. Nothing is loaded.
tt_installed <- function() {
  dir <- tryCatch(find.package(TT_PACKAGE, quiet = TRUE), error = function(e) character())
  if (!length(dir)) return(NULL)
  desc <- read.dcf(file.path(dir[1], "DESCRIPTION"), fields = "Version")
  rec_file <- file.path(dir[1], TT_RECORD)
  rec <- if (file.exists(rec_file)) as.list(read.dcf(rec_file)[1, ]) else list()
  list(dir = dir[1], version = unname(desc[1, "Version"]), commit = rec[["Commit"]],
       source_sha256 = rec[["SourceSHA256"]], removed_line = rec[["RemovedFirstLine"]],
       installed_sha256 = rec[["InstalledSourceSHA256"]])
}

# Stops unless `info` (tt_installed) is the pinned package installed by
# install_treetops.sh; returns the SHA-256 of the source file it was installed
# from.
tt_check_installed <- function(info) {
  how <- paste("Install it with scripts/install_treetops.sh RLIB=<library> and name that",
               "library in R_LIBS (R_LIBS=<library> Rscript ...).")
  if (is.null(info)) stop("The TREETOPS trial needs the TREETOPS package. ", how, call. = FALSE)
  want <- list(version = TT_VERSION, commit = TT_COMMIT, source_sha256 = TT_SOURCE_SHA256,
               removed_line = TT_REMOVED_LINE)
  bad <- names(want)[!vapply(names(want), function(k) identical(info[[k]], want[[k]]), logical(1))]
  if (length(bad))
    stop(sprintf("TREETOPS at %s is not the pinned installation (%s). %s", info$dir,
                 paste(sprintf("%s %s, expected %s", bad,
                               vapply(bad, function(k) if (is.null(info[[k]])) "absent" else
                                 as.character(info[[k]]), ""), unlist(want[bad])), collapse = "; "), how),
         call. = FALSE)
  info$source_sha256
}

tt_require <- function() tt_check_installed(tt_installed())

## ---- the raster handed to the package -----------------------------------------------
# The benchmark's raster resolution for a cell of `frdens` first returns/m2.
tt_res <- function(frdens) {
  if (!is.numeric(frdens) || length(frdens) != 1L || !is.finite(frdens) || frdens < 0)
    stop("frdens must be one first-return density", call. = FALSE)
  if (frdens >= TT_RES_GATE) 0.25 else 0.5
}

# Writes a one-layer raster as the GeoTIFF the child reads, in double
# precision, with its layer named Z (the package reads the layer by that name).
tt_write_chm <- function(chm, file) {
  if (!inherits(chm, "SpatRaster") || terra::nlyr(chm) != 1L)
    stop("tt_write_chm needs a one-layer SpatRaster", call. = FALSE)
  names(chm) <- "Z"
  tmp <- paste0(file, ".part")
  terra::writeRaster(chm, tmp, filetype = "GTiff", datatype = "FLT8S", overwrite = TRUE)
  if (!file.rename(tmp, file)) stop("Could not write ", file, call. = FALSE)
  invisible(file)
}

# Reads the GeoTIFF back as an in-memory one-layer raster named Z, as
# detect_lasr(return_chm = TRUE) returns its raster.
tt_read_chm <- function(file) {
  src <- terra::rast(file)
  if (terra::nlyr(src) != 1L) stop(file, " is not a one-layer raster", call. = FALSE)
  chm <- terra::rast(src)
  terra::values(chm) <- terra::values(src)
  names(chm) <- "Z"
  chm
}

## ---- markers -------------------------------------------------------------------------
TT_MARKER_COLS <- c("x", "y", "Z_level", "marker", "Z", "treeID")
tt_empty_markers <- function()
  data.frame(x = numeric(), y = numeric(), Z_level = numeric(), marker = integer(), Z = numeric(),
             treeID = integer())

# get_TREETOPS()'s sf points (NULL when it found none) as a plain table in the
# package's row order: coordinates, level, marker and tree numbers and the
# canopy height at the marker.
tt_markers_frame <- function(mk) {
  if (is.null(mk) || !nrow(mk)) return(tt_empty_markers())
  miss <- setdiff(c("Z_level", "marker", "Z", "treeID"), names(mk))
  if (length(miss)) stop("The markers lack ", paste(miss, collapse = ", "), call. = FALSE)
  xy <- sf::st_coordinates(mk)
  data.frame(x = unname(xy[, 1]), y = unname(xy[, 2]), Z_level = as.numeric(mk$Z_level),
             marker = as.integer(mk$marker), Z = as.numeric(mk$Z), treeID = as.integer(mk$treeID))
}

# Saves an R object atomically.
tt_save_rds <- function(x, file) {
  tmp <- paste0(file, ".part")
  saveRDS(x, tmp)
  if (!file.rename(tmp, file)) stop("Could not write ", file, call. = FALSE)
  invisible(file)
}

## ---- the child process ---------------------------------------------------------------
# The child's work (treetops_child.R): one get_TREETOPS() call on the raster
# in A[["CHM"]], saved to A[["OUT"]] as list(markers, crs, secs, warnings,
# source_sha256, min_h, level_increment). `detect` is the call (a stand-in in
# tests). A call without a marker saves an empty marker table.
tt_child_main <- function(A, detect = function(chm, min_h, inc)
  TREETOPS::get_TREETOPS(chm, min_H = min_h, level_increment = inc), check = tt_require) {
  for (k in c("CHM", "OUT", "MIN_H", "INC"))
    if (is.null(A[[k]]) || !nzchar(A[[k]])) stop(k, "= is required", call. = FALSE)
  sha <- check()
  Sys.setenv(OMP_NUM_THREADS = "1")
  if (requireNamespace("data.table", quietly = TRUE)) data.table::setDTthreads(1L)
  min_h <- as.numeric(A[["MIN_H"]]); inc <- as.numeric(A[["INC"]])
  chm <- tt_read_chm(A[["CHM"]])
  warns <- character()
  t0 <- proc.time()[["elapsed"]]
  mk <- withCallingHandlers(detect(chm, min_h, inc), warning = function(w) {
    warns <<- c(warns, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  secs <- proc.time()[["elapsed"]] - t0
  crs <- if (!is.null(mk) && inherits(mk, "sf")) sf::st_crs(mk)$wkt else terra::crs(chm)
  tt_save_rds(list(markers = tt_markers_frame(mk), crs = crs, secs = secs, warnings = unique(warns),
                   source_sha256 = sha, min_h = min_h, level_increment = inc), A[["OUT"]])
  cat(sprintf("get_TREETOPS %.1f s, %d markers\n", secs, if (is.null(mk)) 0L else nrow(mk)))
  invisible(TRUE)
}

# GNU time's -v report: peak resident memory (MB), wall time (s), the exit
# status and the signal that ended the command (NA where absent).
tt_parse_time <- function(file) {
  out <- list(peak_mb = NA_real_, elapsed_s = NA_real_, exit = NA_integer_, signal = NA_integer_)
  if (!file.exists(file)) return(out)
  x <- readLines(file, warn = FALSE)
  # The value follows the first colon that a space follows.
  val <- function(pat) { h <- grep(pat, x, value = TRUE); if (length(h)) sub("^.*?:\\s+", "", h[1], perl = TRUE) else NA }
  kb <- suppressWarnings(as.numeric(val("Maximum resident set size")))
  out$peak_mb <- kb / 1024
  el <- val("Elapsed \\(wall clock\\)")
  if (!is.na(el)) {
    p <- rev(as.numeric(strsplit(el, ":", fixed = TRUE)[[1]]))
    out$elapsed_s <- sum(p * c(1, 60, 3600)[seq_along(p)])
  }
  out$exit <- suppressWarnings(as.integer(val("^\\s*Exit status")))
  sig <- grep("terminated by signal", x, value = TRUE)
  if (length(sig)) out$signal <- as.integer(sub(".*signal ([0-9]+).*", "\\1", sig[1]))
  out
}

# What ended a child: "ok", or the limit it reached ("time": timeout's 124, or
# a KILL at or after the time limit; "memory": an allocation refused under the
# address-space limit, by its message), or "error" for anything else.
tt_classify <- function(exit, elapsed_s, err_text, time_limit = TT_TIME_LIMIT_S) {
  if (identical(as.integer(exit), 0L)) return("ok")
  if (identical(as.integer(exit), 124L)) return("time")
  if (identical(as.integer(exit), 137L) && isTRUE(elapsed_s >= time_limit)) return("time")
  if (any(grepl(TT_MEMORY_PATTERN, err_text, ignore.case = TRUE))) return("memory")
  "error"
}

# The last non-empty lines of a log, for a failure message.
tt_tail <- function(file, n = 6) {
  if (!file.exists(file)) return("")
  x <- trimws(gsub("\r", "\n", readLines(file, warn = FALSE), fixed = TRUE))
  x <- unlist(strsplit(x, "\n", fixed = TRUE)); x <- x[nzchar(x)]
  substr(paste(utils::tail(x, n), collapse = " | "), 1, 800)
}

# Runs one call in a child process under the limits: bash sets the
# address-space limit (ulimit -v) and execs GNU time, which runs timeout, which
# runs `child` (treetops_child.R; a stand-in in tests) with CHM=, OUT=, MIN_H=
# and INC=. The child's output goes to <dir>/child.log and child.err, GNU
# time's report to <dir>/time.txt. Returns list(status ("ok" or "failed"),
# limit ("time", "memory" or NA), markers (NULL unless ok), crs, secs (the
# call itself, as the child timed it), process_secs, peak_mb, exit, message,
# warnings, source_sha256 (the package source the child checked)).
tt_run_child <- function(chm_file, out_file, dir, min_h = TT_CALL_MIN_H, inc = TT_LEVEL_INCREMENT,
                         time_limit = TT_TIME_LIMIT_S, mem_limit_kb = TT_MEM_LIMIT_KB,
                         kill_after = TT_KILL_AFTER_S, child = tt_child_script(),
                         rscript = file.path(R.home("bin"), "Rscript")) {
  for (tool in c("bash", "timeout")) if (!nzchar(Sys.which(tool))) stop(tool, " is required", call. = FALSE)
  if (!file.exists("/usr/bin/time")) stop("GNU time (/usr/bin/time) is required", call. = FALSE)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  f <- function(x) file.path(dir, x)
  unlink(c(out_file, paste0(out_file, ".part"), f("time.txt")))
  script <- paste('ulimit -v "$1" || exit 125; tf=$2; secs=$3; kill=$4; shift 4;',
                  'exec /usr/bin/time -v -o "$tf" timeout --foreground -s TERM -k "$kill" "$secs" "$@"')
  args <- c("-c", shQuote(script), "tt_child",
            shQuote(c(format(as.integer(mem_limit_kb), scientific = FALSE), f("time.txt"),
                      format(as.integer(time_limit), scientific = FALSE),
                      format(as.integer(kill_after), scientific = FALSE), rscript, child,
                      paste0("CHM=", chm_file), paste0("OUT=", out_file), paste0("MIN_H=", min_h),
                      paste0("INC=", inc))))
  t0 <- proc.time()[["elapsed"]]
  exit <- suppressWarnings(system2("bash", args, stdout = f("child.log"), stderr = f("child.err"),
                                   env = "OMP_NUM_THREADS=1"))
  wall <- proc.time()[["elapsed"]] - t0
  tm <- tt_parse_time(f("time.txt"))
  elapsed <- if (is.na(tm$elapsed_s)) wall else tm$elapsed_s
  err <- c(if (file.exists(f("child.err"))) readLines(f("child.err"), warn = FALSE),
           if (file.exists(f("child.log"))) readLines(f("child.log"), warn = FALSE))
  kind <- tt_classify(exit, elapsed, err, time_limit)
  res <- if (kind == "ok" && file.exists(out_file)) readRDS(out_file) else NULL
  if (kind == "ok" && (is.null(res) || !is.data.frame(res$markers) ||
                       !identical(names(res$markers), TT_MARKER_COLS))) kind <- "error"
  msg <- switch(kind,
                ok = "",
                time = sprintf("stopped at the time limit of %g s (exit %d)", time_limit, as.integer(exit)),
                memory = sprintf("an allocation failed under the address-space limit of %g GiB: %s",
                                 mem_limit_kb / 1024^2, tt_tail(f("child.err"))),
                sprintf("exit %s%s: %s", exit, if (!is.na(tm$signal)) sprintf(" (signal %d)", tm$signal) else "",
                        if (identical(as.integer(exit), 0L)) "no marker table was written" else
                          tt_tail(f("child.err"))))
  list(status = if (kind == "ok") "ok" else "failed", limit = if (kind %in% TT_LIMITS) kind else NA_character_,
       markers = if (kind == "ok") res$markers else NULL, crs = if (kind == "ok") res$crs else NA_character_,
       secs = if (kind == "ok") as.numeric(res$secs) else NA_real_, process_secs = elapsed,
       peak_mb = tm$peak_mb, exit = as.integer(exit), message = msg,
       warnings = if (kind == "ok") as.character(res$warnings) else character(),
       source_sha256 = if (kind == "ok") res$source_sha256 else NA_character_)
}

# The child script beside this library.
tt_child_script <- function() {
  here <- Find(function(p) !is.null(p) && file.exists(p), list(
    if (exists(".find", mode = "function")) .find("treetops_child.R"),
    file.path("scripts", "treetops_child.R"), file.path("..", "..", "scripts", "treetops_child.R")))
  if (is.null(here)) stop("treetops_child.R not found", call. = FALSE)
  normalizePath(here)
}

## ---- configurations from the markers --------------------------------------------------
# Why finalize_TREETOPS() keeps no marker, replaying its steps: markers ranked
# by level and then height, both descending; the lower-ranked marker of every
# pair within `distance` dropped; heights between min_h and the highest marker
# kept. The package drops every marker when no pair lies within `distance`
# (it removes rows by an empty negative index). NA when it keeps some.
tt_empty_reason <- function(m, crs, distance, min_h) {
  if (!nrow(m)) return("no marker")
  s <- m[order(-m$Z_level, -m$Z), , drop = FALSE]
  nb <- terra::nearby(terra::vect(as.matrix(s[c("x", "y")]), crs = crs), distance = distance)
  to <- unique(nb[, "to"])
  if (!length(to)) return(sprintf("no two markers within %g m, where the package keeps none", distance))
  k <- s[-to, , drop = FALSE]
  if (!any(k$Z >= min_h & k$Z <= max(s$Z))) return(sprintf("no kept marker at or above %g m", min_h))
  NA_character_
}

# finalize_TREETOPS(<markers>, distance, min_H) as x, y, z (z the canopy height
# at the marker), from the stored marker table and its CRS. Markers without a
# height are left out first (their count is attribute "n_no_z"). The package
# stops with an error where its result is empty; there the tops are an empty
# table and attribute "note" says why (tt_empty_reason). Any other error
# propagates. `fun` is the package's function (a stand-in in tests).
tt_finalize <- function(markers, crs, distance, min_h, fun = function(s, d, h)
  TREETOPS::finalize_TREETOPS(s, distance = d, min_H = h)) {
  empty <- data.frame(x = numeric(), y = numeric(), z = numeric())
  m <- markers[!is.na(markers$Z), , drop = FALSE]
  out <- function(x, note = "") structure(x, note = note, n_no_z = sum(is.na(markers$Z)))
  if (!nrow(m)) return(out(empty, "no marker"))
  s <- sf::st_as_sf(m[TT_MARKER_COLS], coords = c("x", "y"), crs = crs)
  f <- tryCatch(fun(s, distance, min_h), error = function(e) e)
  if (inherits(f, "error")) {
    why <- tt_empty_reason(m, crs, distance, min_h)
    if (is.na(why)) stop(f)
    return(out(empty, why))
  }
  if (is.null(f) || !nrow(f)) return(out(empty, "the package returned no top"))
  xy <- sf::st_coordinates(f)
  tops <- data.frame(x = unname(xy[, 1]), y = unname(xy[, 2]), z = as.numeric(f$Z))
  if (!all(is.finite(tops$x) & is.finite(tops$y) & is.finite(tops$z)))
    stop("finalize_TREETOPS returned a coordinate or height that is not finite", call. = FALSE)
  out(tops)
}

# An apex's identity for the nesting check: its coordinates rounded to 1 mm.
tt_apex_key <- function(a) if (is.null(a) || !nrow(a)) character() else
  unique(sprintf("%.3f|%.3f|%.3f", a$x, a$y, a$z))

# Check 5 on one cell: `tops` a named list of x, y, z tables, one per
# configuration. Returns one line per broken nesting (character(0) when all
# hold; a configuration absent from `tops` is skipped).
tt_nesting_problems <- function(tops) {
  out <- character()
  for (i in seq_len(nrow(TT_NESTING))) {
    a <- TT_NESTING$inner[i]; b <- TT_NESTING$outer[i]
    if (is.null(tops[[a]]) || is.null(tops[[b]])) next
    ka <- tt_apex_key(tops[[a]]); kb <- tt_apex_key(tops[[b]])
    if (!all(ka %in% kb))
      out <- c(out, sprintf("%d of %d tops of %s are not tops of %s", sum(!ka %in% kb), length(ka), a, b))
  }
  out
}

## ---- one job directory, one package -----------------------------------------------------
# A cell's directory under <job>/neon/<site>/treetops_cells and its files.
TT_CELLS_DIR <- "treetops_cells"
tt_cell_dir <- function(nd, plot, rung)
  file.path(nd, TT_CELLS_DIR, sprintf("%s__%s", plot, if (is.na(rung)) "native" else as.character(rung)))
TT_CELL_FILES <- c(chm = "chm.tif", tops = "baseline_tops.rds", markers = "markers.rds", cell = "cell.rds",
                   status = "status.txt")

# Stops before anything is written when a cell record under `nd` was made with
# another package source than the installed one (`sha`), or records none.
tt_cells_guard <- function(nd, sha) {
  files <- Sys.glob(file.path(nd, TT_CELLS_DIR, "*", TT_CELL_FILES[["cell"]]))
  for (f in files) {
    rec <- tryCatch(readRDS(f), error = function(e) NULL)
    held <- if (is.null(rec)) NULL else rec$source_sha256
    if (!identical(held, sha))
      stop(sprintf("%s was made with TREETOPS source %s, not %s; use another job directory", f,
                   if (is.null(held)) "unknown" else held, sha), call. = FALSE)
  }
  invisible(length(files))
}

# The runner's preflight of one job directory, before anything is deleted or
# linked: the pinned package and, at every site, the cell records' package.
tt_preflight <- function(job, sites) {
  sha <- tt_require()
  for (s in sites) tt_cells_guard(file.path(job, "neon", s), sha)
  invisible(sha)
}
