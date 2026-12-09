source(file.path("..", "..", "scripts", "detect_treetops_sweep.R"), local = TRUE)
source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)

# The TREETOPS trial's driver (detect_treetops_sweep.R), its child-process
# limits, its registry entry for the re-scoring scripts and its runner
# (run_treetops_arm.sh). The cell runs on the synthetic stand with stand-ins
# for the child call and for finalize_TREETOPS(), and the limits are tested
# with stand-in child scripts, so these tests do not need the package.

synth_stand_file <- function() {
  f <- tempfile(fileext = ".laz")
  suppressWarnings(lidR::writeLAS(synth_closed_stand(1), f))
  f
}
SCORE_COLS <- names(score_plot(synth_closed_stems(), data.frame(x = 8, y = 8, z = 24),
                               core_cx = 16, core_cy = 16, core_half = 16))
HEAD_COLS <- c("site", "plot", "plotType", "detector", "rung", "pdens", "frdens", "chm_res", "n_apex")
RESULT_COLS <- c(HEAD_COLS, SCORE_COLS, "tp_core", "distance", "min_h", "level_increment", "n_markers", "n_levels",
                 "n_below5", "share_below5", "secs", "process_secs", "peak_mb", "reused", "note", "n_no_z",
                 "source_sha256")
SHA <- TT_SOURCE_SHA256

# A replay of finalize_TREETOPS() (see test-treetops-lib.R).
replay_finalize <- function(s, d, h) {
  df <- sf::st_drop_geometry(s); xy <- sf::st_coordinates(s)
  o <- order(-df$Z_level, -df$Z)
  df <- df[o, , drop = FALSE]; xy <- xy[o, , drop = FALSE]
  to <- unique(terra::nearby(terra::vect(xy[, 1:2, drop = FALSE], crs = sf::st_crs(s)$wkt), distance = d)[, "to"])
  keep <- if (length(to)) setdiff(seq_len(nrow(df)), to) else integer()
  keep <- keep[df$Z[keep] >= h & df$Z[keep] <= max(df$Z)]
  if (!length(keep)) stop("`treeID` must be size 0 or 1, not 2.")
  sf::st_as_sf(data.frame(df[keep, , drop = FALSE], x = xy[keep, 1], y = xy[keep, 2]), coords = c("x", "y"),
               crs = sf::st_crs(s))
}
stub_finalize <- function(m, crs, d, h) tt_finalize(m, crs, d, h, fun = replay_finalize)

# A stand-in for the child call: markers at the raster's cells above 2 m that
# are the highest within 1.5 m, at three levels each, saved as the child saves
# them; counts its calls.
n_calls <- 0L
stub_call <- function(chm_file, out_file, dir, result = "ok") {
  n_calls <<- n_calls + 1L
  if (result != "ok")
    return(list(status = "failed", limit = if (result == "error") NA_character_ else result, markers = NULL,
                crs = NA_character_, secs = NA_real_, process_secs = 3600.2, peak_mb = 2000, exit = 124L,
                message = paste("stand-in", result), warnings = character(), source_sha256 = NA_character_))
  chm <- tt_read_chm(chm_file)
  w <- terra::focal(chm, w = 7, fun = "max", na.rm = TRUE)
  xy <- terra::crds(chm, na.rm = FALSE); v <- terra::values(chm, mat = FALSE)
  pk <- which(!is.na(v) & v >= 2 & v >= terra::values(w, mat = FALSE))
  mk <- do.call(rbind, lapply(0:2, function(k)
    data.frame(x = xy[pk, 1] + 0.1 * k, y = xy[pk, 2], Z_level = floor(v[pk] * 5) / 5 - 0.2 * k,
               marker = seq_along(pk), Z = v[pk] - 0.05 * k, treeID = seq_along(pk))))
  rec <- list(markers = mk, crs = terra::crs(chm), secs = 0.5, warnings = character(), source_sha256 = SHA,
              min_h = 2, level_increment = 0.2)
  tt_save_rds(rec, out_file)
  list(status = "ok", limit = NA_character_, markers = mk, crs = rec$crs, secs = 0.5, process_secs = 1.5,
       peak_mb = 120, exit = 0L, message = "", warnings = character(), source_sha256 = SHA)
}
run_cell <- function(f, cdir, ..., call = stub_call, canopy = detect_lasr, rung = 4) {
  m <- synth_closed_meta()
  tt_cell(f, frdens = 5, pdens = 7, stems = synth_closed_stems(), cx = m$cx, cy = m$cy, ph = m$half,
          site = m$site, plot = m$plot, plot_type = m$plotType, rung = rung, cell_dir = cdir, sha = SHA, ...,
          canopy = canopy, call = call, finalize = stub_finalize)
}

test_that("the trial's labels are registered beside the paper's twelve, at the thinned levels", {
  tt <- MT_POSTHOC_ARMS[MT_POSTHOC_ARMS$file == "treetops_results.csv", ]
  expect_identical(tt$arm, TT_CONFIGS$arm)
  expect_identical(tt$detector, TT_CONFIGS$arm)
  expect_identical(tt$provenance, paste0(TT_CONFIGS$arm, "_detections"))
  expect_true(all(is.na(tt$result_rung)))
  # paper_sensitivity.R scores a rung of an arm when the arm's rungs list it:
  # the four thinned rungs of the 2021 root and the QL2 root's 3.2, not native.
  for (r in c("8", "4", "3.2", "2", "1")) expect_true(all(vapply(strsplit(tt$rungs, ","), `%in%`, NA, x = r)))
  expect_false(any(vapply(strsplit(tt$rungs, ","), `%in%`, NA, x = "native")))
  expect_length(intersect(MT_POSTHOC_ARMS$arm, MT_ARMS$arm), 0)
  expect_false(anyDuplicated(MT_POSTHOC_ARMS$arm) > 0)
})

test_that("a thinned cell gives the contract's rows, stores its raster and markers, and nests its tops", {
  f <- synth_stand_file(); cdir <- tempfile("cell")
  on.exit(unlink(c(f, cdir), recursive = TRUE), add = TRUE)
  n_calls <<- 0L
  cell <- run_cell(f, cdir)
  r <- cell$results
  expect_identical(names(r), RESULT_COLS)
  expect_identical(r$detector, TT_CONFIGS$arm)
  expect_identical(r$rung, rep("4", 4))
  expect_identical(r$chm_res, rep(0.5, 4))
  expect_identical(r$distance, TT_CONFIGS$distance)
  expect_identical(r$min_h, TT_CONFIGS$min_h)
  expect_true(all(r$source_sha256 == SHA & r$secs == 0.5 & r$peak_mb == 120 & !r$reused))
  expect_identical(n_calls, 1L)
  expect_identical(r$n_apex, vapply(cell$dets[r$detector], nrow, 0L, USE.NAMES = FALSE))
  expect_identical(r$n_below5, vapply(cell$dets[r$detector], function(d) sum(d$z < 5), 0L, USE.NAMES = FALSE))
  expect_identical(r$tp_core, ifelse(r$n_det > 0, round(r$precision * r$n_det), 0))
  expect_identical(tt_nesting_problems(cell$dets), character())
  for (d in cell$dets) expect_true(assert_detection_contract(d))
  expect_identical(nrow(cell$failures), 0L)
  expect_identical(names(cell$failures), TT_FAILURE_COLS)
  expect_identical(tt_cell_status(cell), "ok")
  # Stored: the raster handed over (0.5 m, layer Z), the tops of the same lasR
  # call and the markers.
  expect_true(all(file.exists(file.path(cdir, c("chm.tif", "baseline_tops.rds", "markers.rds")))))
  chm <- terra::rast(file.path(cdir, "chm.tif"))
  expect_identical(names(chm), "Z"); expect_identical(terra::res(chm), c(0.5, 0.5))
  # Parity: the unsmoothed baseline's tops of that call, scored as the baseline.
  p <- cell$parity
  expect_identical(p$detector, "chm_vwf_unsmoothed")
  tops <- detect_lasr(f, 0.5, 0.10, 5, smooth_below = 0)
  expect_identical(p$n_apex, nrow(tops))
  sc <- score_plot(synth_closed_stems(), tops, core_cx = 16, core_cy = 16, core_half = 16)
  expect_equal(p[1, SCORE_COLS], sc, ignore_attr = TRUE)
  k <- cell$call
  expect_identical(names(k), TT_CALL_COLS)
  expect_identical(c(k$chm_rows, k$chm_cols), c(terra::nrow(chm), terra::ncol(chm)))
  expect_identical(k$status, "ok")
  expect_identical(k$n_markers, nrow(readRDS(file.path(cdir, "markers.rds"))$markers))
})

test_that("a call that reaches a limit leaves no rows and is recorded for every configuration", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  for (lim in c("time", "memory", "error")) {
    cdir <- tempfile("cell")
    cell <- run_cell(f, cdir, call = function(...) stub_call(..., result = lim))
    expect_null(cell$results, label = lim)
    expect_identical(cell$failures$detector, TT_CONFIGS$arm, label = lim)
    expect_true(all(cell$failures$stage == "get_TREETOPS"), label = lim)
    expect_identical(unique(cell$failures$limit), if (lim == "error") NA_character_ else lim, label = lim)
    expect_identical(tt_cell_status(cell), paste0("failed:", lim), label = lim)
    expect_identical(cell$call$status, paste0("failed:", lim), label = lim)
    expect_identical(cell$parity$detector, "chm_vwf_unsmoothed", label = lim)
    expect_length(cell$dets, 0)
    unlink(cdir, recursive = TRUE)
  }
})

test_that("an interrupted cell reuses its stored raster and markers, never the long call", {
  f <- synth_stand_file(); cdir <- tempfile("cell")
  on.exit(unlink(c(f, cdir), recursive = TRUE), add = TRUE)
  first <- run_cell(f, cdir)
  never <- function(...) stop("must not be called")
  again <- run_cell(f, cdir, canopy = never, call = never)
  expect_identical(again$dets, first$dets)
  expect_identical(again$parity, first$parity)
  expect_true(all(again$results$reused) && isTRUE(again$call$reused))
  cols <- setdiff(RESULT_COLS, c("reused", "process_secs", "peak_mb"))
  expect_identical(again$results[cols], first$results[cols])
  # Raster and tops stored, markers not: the call runs on the stored raster.
  unlink(file.path(cdir, "markers.rds")); n_calls <<- 0L
  third <- run_cell(f, cdir, canopy = never)
  expect_identical(n_calls, 1L)
  expect_identical(third$dets, first$dets)
  # Without the stored tops the raster is made again and stale markers go.
  unlink(file.path(cdir, "baseline_tops.rds")); n_calls <<- 0L
  fourth <- run_cell(f, cdir)
  expect_identical(n_calls, 1L)
  expect_identical(fourth$dets, first$dets)
})

test_that("canopy-model, finalize and scoring failures are recorded, never silent", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  cdir <- tempfile("cell")
  cell <- run_cell(f, cdir, canopy = function(...) stop("lasR broke"))
  expect_null(cell$results); expect_null(cell$parity)
  expect_identical(cell$failures$detector, c("chm_vwf_unsmoothed", TT_CONFIGS$arm))
  expect_true(all(cell$failures$stage == "canopy_model"))
  expect_identical(tt_cell_status(cell), "failed:error")
  unlink(cdir, recursive = TRUE)
  # finalize fails for one configuration only.
  cdir <- tempfile("cell")
  m <- synth_closed_meta()
  cell <- tt_cell(f, 5, 7, synth_closed_stems(), m$cx, m$cy, m$half, m$site, m$plot, m$plotType, 2, cdir, SHA,
                  call = stub_call, finalize = function(mk, crs, d, h) if (d == 2.5) stop("forced") else
                    stub_finalize(mk, crs, d, h))
  expect_identical(cell$results$detector, setdiff(TT_CONFIGS$arm, "treetops_d25"))
  expect_identical(cell$failures$stage, "finalize")
  expect_identical(cell$failures$detector, "treetops_d25")
  expect_identical(tt_cell_status(cell), "failed:error")
  unlink(cdir, recursive = TRUE)
  # Markers of another package source stop the cell.
  cdir <- tempfile("cell"); on.exit(unlink(cdir, recursive = TRUE), add = TRUE)
  other <- function(...) { r <- stub_call(...); r$source_sha256 <- "other"; r }
  expect_error(run_cell(f, cdir, call = other), "made with TREETOPS source other")
})

test_that("a call without a marker gives rows with no detection", {
  f <- synth_stand_file(); cdir <- tempfile("cell")
  on.exit(unlink(c(f, cdir), recursive = TRUE), add = TRUE)
  none <- function(chm_file, out_file, dir) {
    r <- stub_call(chm_file, out_file, dir); r$markers <- tt_empty_markers(); r
  }
  cell <- run_cell(f, cdir, call = none)
  expect_identical(cell$results$n_apex, rep(0L, 4))
  expect_identical(cell$results$n_det, rep(0L, 4))
  expect_identical(cell$results$note, rep("no marker", 4))
  expect_identical(nrow(cell$failures), 0L)
})

test_that("native density is refused", {
  f <- synth_stand_file(); cdir <- tempfile("cell")
  on.exit(unlink(c(f, cdir), recursive = TRUE), add = TRUE)
  expect_error(run_cell(f, cdir, rung = NA), "not run at native density")
  expect_error(run_cell(f, cdir, rung = "native"), "not run at native density")
  expect_false(dir.exists(cdir))
  root <- tempfile("root"); dir.create(root); on.exit(unlink(root, recursive = TRUE), add = TRUE)
  expect_identical(tt_rungs(root), c(8, 4, 2, 1))
  expect_identical(tt_rungs(root, "4,1"), c(4, 1))
  expect_error(tt_rungs(root, "native,8"), "not run at native density")
  expect_error(tt_rungs(root, "3.2"), "RUNGS must name thinned rungs")
  out <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
                                  c(normalizePath(file.path("..", "..", "scripts", "detect_treetops_sweep.R")),
                                    "MODE=cell", "SITE=SOAP", "PLOT=SOAP_009", "RUNG=native"),
                                  stdout = TRUE, stderr = TRUE, env = paste0("CLAUDE_JOB_DIR=", tempdir())))
  expect_identical(attr(out, "status"), 1L)
  expect_match(paste(out, collapse = "\n"), "not run at native density")
})

test_that("a job directory holds one package source", {
  nd <- tempfile("nd"); on.exit(unlink(nd, recursive = TRUE), add = TRUE)
  expect_identical(tt_cells_guard(nd, SHA), 0L)
  d1 <- tt_cell_dir(nd, "SOAP_001", 4); dir.create(d1, recursive = TRUE)
  tt_save_rds(list(source_sha256 = SHA), file.path(d1, "cell.rds"))
  expect_identical(tt_cells_guard(nd, SHA), 1L)
  d2 <- tt_cell_dir(nd, "SOAP_001", 2); dir.create(d2, recursive = TRUE)
  tt_save_rds(list(source_sha256 = "abc"), file.path(d2, "cell.rds"))
  expect_error(tt_cells_guard(nd, SHA), "made with TREETOPS source abc")
})

test_that("collect assembles the site tables from the cell records and lists missing cells", {
  f <- synth_stand_file(); d <- tempfile("job")
  on.exit(unlink(c(f, d), recursive = TRUE), add = TRUE)
  nd <- file.path(d, "neon", "SYN"); dir.create(nd, recursive = TRUE)
  write.table(data.frame(site = "SYN", plot = c("SYN_002", "SYN_002", "SYN_002"), plotType = "tower",
                         rung = c("4", "2", "1")), file.path(d, TT_CELL_LIST), sep = "\t", quote = FALSE,
              row.names = FALSE)
  ok <- run_cell(f, tt_cell_dir(nd, "SYN_002", 4))
  bad <- run_cell(f, tt_cell_dir(nd, "SYN_002", 2), rung = 2, call = function(...) stub_call(..., result = "time"))
  for (x in list(list(cell = ok, rung = 4), list(cell = bad, rung = 2)))
    tt_save_rds(c(x$cell[c("results", "parity", "failures", "call")], source_sha256 = SHA),
                file.path(tt_cell_dir(nd, "SYN_002", x$rung), "cell.rds"))
  invisible(capture.output(tt_collect(d, "SYN")))
  rd <- function(x) read.csv(file.path(nd, paste0("treetops_", x, ".csv")), colClasses = c(rung = "character"))
  expect_identical(nrow(rd("results")), 4L)
  expect_identical(names(rd("results")), RESULT_COLS)
  expect_identical(rd("parity")$rung, c("4", "2"))
  expect_identical(rd("failures")$limit, rep("time", 4))
  expect_identical(rd("calls")$status, c("ok", "failed:time"))
  expect_identical(rd("missing")$rung, "1")
})

## ---- the child-process limits, with stand-in child scripts ------------------------------
stub_child <- function(body) {
  f <- tempfile(fileext = ".R")
  writeLines(c('A <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)',
               'A <- setNames(lapply(A, `[`, 2), vapply(A, `[`, "", 1))', body), f)
  f
}
test_that("a child past the time or the memory limit is a failed cell with that limit", {
  testthat::skip_if(!nzchar(Sys.which("timeout")) || !file.exists("/usr/bin/time"), "timeout or GNU time missing")
  dir <- tempfile("child"); dir.create(dir); on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  chm <- file.path(dir, "chm.tif"); out <- file.path(dir, "markers.rds")
  writeLines("not read by the stand-ins", chm)
  go <- function(body, ...) tt_run_child(chm, out, dir, child = stub_child(body), ...)
  # Sleeps past a 2 s limit.
  t0 <- proc.time()[["elapsed"]]
  r <- go("Sys.sleep(30)", time_limit = 2, kill_after = 2)
  expect_lt(proc.time()[["elapsed"]] - t0, 20)
  expect_identical(c(r$status, r$limit), c("failed", "time"))
  expect_identical(r$exit, 124L)
  expect_match(r$message, "time limit of 2 s")
  expect_true(is.finite(r$process_secs) && r$process_secs >= 2)
  expect_null(r$markers)
  # Allocates past a 1.5 GiB address-space limit.
  r <- go("x <- numeric(4e8); cat(sum(x))", mem_limit_kb = 1.5 * 1024^2, time_limit = 60)
  expect_identical(c(r$status, r$limit), c("failed", "memory"))
  expect_match(r$message, "address-space limit of 1.5 GiB.*cannot allocate")
  expect_true(is.finite(r$peak_mb))
  # Another error is neither limit.
  r <- go('stop("stand-in failure")', time_limit = 60)
  expect_identical(c(r$status, r$limit), c("failed", NA))
  expect_match(r$message, "stand-in failure")
  # Ends without writing its markers.
  r <- go("invisible(1)", time_limit = 60)
  expect_identical(c(r$status, r$limit), c("failed", NA))
  expect_match(r$message, "no marker table was written")
  # Writes markers as the child does: ok, with what it saved.
  r <- go(c('saveRDS(list(markers = data.frame(x = 1, y = 2, Z_level = 3, marker = 1L, Z = 3.1, treeID = 1L),',
            '  crs = "EPSG:32611", secs = 0.25, warnings = "w", source_sha256 = "s"), A[["OUT"]])',
            'stopifnot(A[["MIN_H"]] == "2", A[["INC"]] == "0.2", file.exists(A[["CHM"]]))'), time_limit = 60)
  expect_identical(c(r$status, r$limit), c("ok", NA))
  expect_identical(c(r$secs, nrow(r$markers)), c(0.25, 1))
  expect_identical(c(r$crs, r$warnings, r$source_sha256), c("EPSG:32611", "w", "s"))
  expect_true(file.exists(file.path(dir, "time.txt")))
})

## ---- the runner (scripts/run_treetops_arm.sh), through bash -----------------------
RUNNER <- normalizePath(file.path("..", "..", "scripts", "run_treetops_arm.sh"))
skip_without_shell <- function() {
  testthat::skip_if(!nzchar(Sys.which("bash")), "bash is not available")
  testthat::skip_if(!nzchar(Sys.which("realpath")), "realpath is not available")
}
# A throwaway WORK: the paper's job directory with its ground-truth files, a
# sibling, the lidaRtRee arm's runs and two sealed roots holding only a clip
# manifest, and a stand-in for Rscript that records each call and plays the
# driver: MODE=prepare lists two cells per job directory, MODE=cell writes the
# cell's record with the status STUB_STATUS (default ok), the preflight passes
# unless STUB_PREFLIGHT=fail.
fake_work <- function() {
  t <- normalizePath(tempfile("ttrun"), mustWork = FALSE); dir.create(t); t <- normalizePath(t)
  w <- file.path(t, "work")
  for (s in c("SJER", "SOAP", "TEAK", "WREF", "ABBY")) {
    dir.create(file.path(w, "paper_runs", "neon", s), recursive = TRUE)
    for (f in c("ground_truth_stems.csv", "plot_centroids.csv"))
      writeLines("plotID", file.path(w, "paper_runs", "neon", s, f))
  }
  dir.create(file.path(w, "paper_runs_nosmooth")); dir.create(file.path(w, "lidartree_runs"))
  for (r in c("frozen_2021", "frozen_2021_ql2")) {
    dir.create(file.path(w, "neon", r), recursive = TRUE)
    writeLines("site", file.path(w, "neon", r, "clip_manifest.csv"))
  }
  dir.create(file.path(t, "bin"))
  writeLines(c("#!/usr/bin/env bash",
               "printf '%s|%s\\n' \"${CLAUDE_JOB_DIR:-none}\" \"$*\" >> \"$STUB_LOG\"",
               "if [ \"$1\" = -e ]; then",
               "  [ \"${STUB_PREFLIGHT:-pass}\" = fail ] && { echo \"stub refuses the preflight of $4\" >&2; exit 1; }",
               "  exit 0",
               "fi",
               "SITE=; PLOT=; RUNG=; SL=",
               "for a in \"$@\"; do case \"$a\" in SITE=*) SITE=${a#SITE=} ;; PLOT=*) PLOT=${a#PLOT=} ;; RUNG=*) RUNG=${a#RUNG=} ;; SITES=*) SL=${a#SITES=} ;; esac; done",
               "case \" $* \" in",
               "  *' MODE=prepare '*) printf 'site\\tplot\\tplotType\\trung\\nSOAP\\tSOAP_001\\tdistributed\\t4\\nWREF\\tWREF_001\\ttower\\t2\\n' | awk -F'\\t' -v s=\",$SL,\" 'NR == 1 || s == \",,\" || index(s, \",\" $1 \",\")' > \"$CLAUDE_JOB_DIR/treetops_cells.tsv\"; echo prepared ;;",
               "  *' MODE=cell '*) c=\"$CLAUDE_JOB_DIR/neon/$SITE/treetops_cells/${PLOT}__$RUNG\"; mkdir -p \"$c\"; echo \"${STUB_STATUS:-ok}\" > \"$c/status.txt\"; : > \"$c/cell.rds\"; echo \"cell $SITE $PLOT $RUNG: ${STUB_STATUS:-ok}\" ;;",
               "  *' MODE=collect '*) echo collected ;;",
               "esac",
               "exit 0"), file.path(t, "bin", "Rscript"))
  Sys.chmod(file.path(t, "bin", "Rscript"), "755")
  list(t = t, work = w, log = file.path(t, "calls.log"))
}
run_runner <- function(fw, ..., env = character()) {
  e <- c(paste0("PATH=", shQuote(paste(file.path(fw$t, "bin"), Sys.getenv("PATH"), sep = ":"))),
         paste0("STUB_LOG=", shQuote(fw$log)), env)
  out <- suppressWarnings(system2("bash", c(shQuote(RUNNER), shQuote(c(...))), stdout = TRUE, stderr = TRUE, env = e))
  list(status = if (is.null(attr(out, "status"))) 0L else as.integer(attr(out, "status")), out = out)
}
calls <- function(fw) if (file.exists(fw$log)) readLines(fw$log) else character()
kinds <- function(fw) {
  cl <- sub("^[^|]*\\|", "", calls(fw))
  ifelse(startsWith(cl, "-e"), "preflight",
         ifelse(grepl(" MODE=", cl), sub(".* MODE=([a-z]+).*", "\\1", cl), sub(" .*", "", cl)))
}

test_that("the runner refuses an OUT among the directories it reads and bad arguments", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work
  refused <- c(file.path(w, "paper_runs", "x"), file.path(w, "paper_runs_nosmooth", "tt"),
               file.path(w, "lidartree_runs", "x"), file.path(w, "neon", "frozen_2021", "x"),
               file.path(w, "neon", "frozen_2021_ql2", "x"))
  for (o in refused) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", o), "STAGES=detect")
    expect_identical(r$status, 2L, label = o)
    expect_match(paste(r$out, collapse = "\n"), "OUT must lie outside", label = o)
    expect_false(file.exists(o), label = o)
  }
  ok <- file.path(fw$t, "runs")
  for (b in list("STAGES=detect,bogus", "JOBS=0", "JOBS=two", "REDO=2", "MIN_AVAIL_MB=x", "FOO=1")) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", ok), b)
    expect_identical(r$status, 2L, label = b)
    expect_false(file.exists(ok), label = b)
  }
  expect_identical(calls(fw), character())
})

test_that("the runner runs its stages in order and every cell once, then resumes", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=analyze,census,null,detect", "JOBS=2",
                  "MIN_AVAIL_MB=0")
  expect_identical(r$status, 0L)
  expect_identical(sub(" \\(.*", "", grep("^== ", r$out, value = TRUE)),
                   c("== detect", "== null", "== census", "== analyze", "== done"))
  cl <- calls(fw)
  k <- kinds(fw)
  expect_identical(k[1:4], c("preflight", "preflight", "prepare", "prepare"))
  expect_identical(sum(k == "cell"), 4L)
  # Tower plots first, single-threaded, each on its job directory's root.
  cells <- cl[k == "cell"]
  expect_true(all(grepl("PLOT=WREF_001", cells[1:2])))
  expect_true(all(grepl("CORES=1 ", cells)))
  ql2 <- startsWith(cells, file.path(runs, "treetops_ql2|"))
  expect_true(all(grepl(file.path(w, "neon", "frozen_2021_ql2"), cells[ql2], fixed = TRUE)))
  expect_true(all(grepl(paste0("FROZEN_ROOT=", file.path(w, "neon", "frozen_2021"), " "), cells[!ql2])))
  pre <- cl[k == "prepare"]
  expect_match(pre[1], "RUNGS=8,4,2,1"); expect_match(pre[2], "RUNGS=3.2")
  nul <- cl[grepl("paper_sensitivity.R", cl)]
  expect_length(nul, 4)
  expect_true(all(grepl("ARMS=treetops,treetops_hmin5,treetops_d25,treetops_d15", nul)))
  expect_identical(grepl("RUNGS=3.2", nul), startsWith(nul, file.path(runs, "treetops_ql2|")))
  expect_true(all(grepl("RUNGS=8,4,2,1", nul[!grepl("RUNGS=3.2", nul)])))
  ana <- cl[grepl("analyze_treetops.R", cl)]
  expect_match(ana, paste0("^", file.path(w, "paper_runs"), "\\|"))
  expect_match(ana, paste0("LIDARTREE=", file.path(w, "lidartree_runs")))
  expect_true(any(grepl("4 cells: 0 stored, 4 to run", r$out)))
  # A second detect run starts no stored cell.
  n <- length(cl)
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 0L)
  expect_true(any(grepl("4 cells: 4 stored, 0 to run", r$out)))
  expect_false(any(kinds(fw)[-seq_len(n)] == "cell"))
})

test_that("detecting deletes only the earlier nulls and censused scores, after the preflight", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  derived <- file.path(runs, c("treetops", "treetops_ql2"), c("sensitivity/null_cells.csv",
                                                              "census_support_scores/nearest_ladder/x.csv"))
  kept <- file.path(runs, c("treetops/neon/SOAP/treetops_detections/SOAP_001__4.csv", "analysis/keep.csv"))
  for (p in c(derived, kept)) { dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); writeLines("x", p) }
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect", env = "STUB_PREFLIGHT=fail")
  expect_identical(r$status, 2L)
  expect_match(paste(r$out, collapse = "\n"), "preflight of .* failed; nothing was deleted or linked")
  expect_true(all(file.exists(c(derived, kept))))
  expect_identical(unique(kinds(fw)), "preflight")
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 0L)
  expect_false(any(file.exists(derived)))
  expect_true(all(file.exists(kept)))
})

test_that("the run stops starting cells when more than 5% of them reached a limit", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect,null", "JOBS=1", "MIN_AVAIL_MB=0",
                  env = "STUB_STATUS=failed:time")
  expect_identical(r$status, 3L)
  expect_match(paste(r$out, collapse = "\n"), "NO-GO on cost")
  expect_identical(sum(kinds(fw) == "cell"), 1L)
  expect_identical(sum(kinds(fw) == "collect"), 2L)
  expect_false(any(grepl("^== null", r$out)))
})

test_that("a subset of the sites is refused in an OUT holding other sites, counts each site once and is not the full set in another order", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work
  # The main run's OUT: WREF holds a cell record; the TEAK cells are only listed.
  main <- file.path(fw$t, "runs")
  keep <- c(file.path(main, "treetops", "sensitivity", "null_cells.csv"),
            file.path(main, "treetops", "neon", "WREF", "treetops_cells", "WREF_001__8", "cell.rds"))
  for (p in keep) { dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); writeLines("x", p) }
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", main), "SITES=SJER,SOAP", "STAGES=detect", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 2L)
  expect_match(paste(r$out, collapse = "\n"), "OUT holds cells of WREF in treetops")
  expect_true(all(file.exists(keep)))
  unlink(file.path(main, "treetops", "neon", "WREF"), recursive = TRUE)
  dir.create(file.path(main, "treetops_ql2"))
  writeLines(c("site\tplot\tplotType\trung", "TEAK\tTEAK_001\ttower\t8"), file.path(main, "treetops_ql2", "treetops_cells.tsv"))
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", main), "SITES=SJER,SOAP", "STAGES=detect", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 2L)
  expect_match(paste(r$out, collapse = "\n"), "OUT holds cells of TEAK in treetops_ql2")
  expect_true(file.exists(keep[1]))
  expect_identical(calls(fw), character())
  # A site named twice counts once, and a subset resumes in its own OUT.
  rep_out <- file.path(fw$t, "runs_repeat")
  for (k in 1:2) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", rep_out), "SITES=SOAP,SJER,SOAP", "STAGES=detect",
                    "MIN_AVAIL_MB=0")
    expect_identical(r$status, 0L, label = paste("run", k))
  }
  cl <- calls(fw); k <- kinds(fw)
  expect_true(all(grepl("SITES=SJER,SOAP( |$)", cl[k %in% c("prepare", "collect")])))
  expect_true(all(grepl(" SJER SOAP$", cl[k == "preflight"])))
  expect_identical(sum(k == "cell"), 2L)          # SOAP_001 in each job directory, once
  # The five sites in another order are the full set: every stage may run.
  unlink(fw$log)
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", file.path(fw$t, "runs_full")),
                  "SITES=ABBY,WREF,TEAK,SOAP,SJER", "STAGES=detect,null", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 0L)
  cl <- calls(fw); k <- kinds(fw)
  expect_true(all(grepl("SITES=SJER,SOAP,TEAK,WREF,ABBY", cl[k %in% c("prepare", "collect")])))
  expect_identical(sum(k == "null"), 4L)
})

test_that("a repeat on two sites prepares and collects those sites only, and only detects", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs_repeat")
  for (b in list(c("SITES=SJER,SOAP", "STAGES=detect,null"), c("SITES=SJER,XYZ", "STAGES=detect"), "SITES=")) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), b)
    expect_identical(r$status, 2L, label = paste(b, collapse = " "))
    expect_false(file.exists(runs), label = paste(b, collapse = " "))
  }
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "SITES=SJER,SOAP", "STAGES=detect", "MIN_AVAIL_MB=0")
  expect_identical(r$status, 0L)
  cl <- calls(fw); k <- kinds(fw)
  expect_true(all(grepl(" SJER SOAP$", cl[k == "preflight"])))
  expect_true(all(grepl("SITES=SJER,SOAP", cl[k %in% c("prepare", "collect")])))
  expect_identical(sum(k == "prepare"), 2L); expect_identical(sum(k == "collect"), 2L)
  # Only the repeat's sites are linked: no site outside SITES= gets its
  # inputs.
  expect_false(file.exists(file.path(runs, "treetops", "neon", "WREF", "plot_centroids.csv")))
  expect_true(file.exists(file.path(runs, "treetops", "neon", "SOAP", "plot_centroids.csv")))
})
