source(file.path("..", "..", "scripts", "detect_lidartree_sweep.R"), local = TRUE)
source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)

# The lidaRtRee arm's driver (detect_lidartree_sweep.R) and its registry entry
# for the re-scoring scripts. The cell function runs on the synthetic stand
# with a stand-in for the package, so these tests do not need lidaRtRee; the
# last one runs the package itself when it is installed (R_LIBS).

synth_stand_file <- function() {
  f <- tempfile(fileext = ".laz")
  suppressWarnings(lidR::writeLAS(synth_closed_stand(1), f))
  f
}
# The contract with the analysis (lidartree_results.csv, lidartree_parity.csv).
SCORE_COLS <- names(score_plot(synth_closed_stems(), data.frame(x = 8, y = 8, z = 24),
                               core_cx = 16, core_cy = 16, core_half = 16))
HEAD_COLS <- c("site", "plot", "plotType", "detector", "rung", "pdens", "frdens", "chm_res", "n_apex")
RESULT_COLS <- c(HEAD_COLS, SCORE_COLS, "tp_core", "n_below5", "chm_na_share", "edge_m", "secs",
                 "copied", "n_warnings", "seed", "seed_salt", "lt_version", "imager_version")
PARITY_COLS <- c(HEAD_COLS, SCORE_COLS, "tp_core")

# A stand-in for lt_detect: the raster's cells above hmin that are the highest
# within 1.5 m, with one warning; records every call.
stub_calls <- NULL
stub_detect <- function(chm, hmin, seed) {
  stub_calls[[length(stub_calls) + 1]] <<- list(hmin = hmin, seed = seed, res = terra::res(chm)[1])
  w <- terra::focal(chm, w = 2 * round(1.5 / terra::res(chm)[1]) + 1, fun = "max", na.rm = TRUE)
  xy <- terra::crds(chm, na.rm = FALSE); v <- terra::values(chm, mat = FALSE)
  m <- !is.na(v) & v >= hmin & v >= terra::values(w, mat = FALSE)
  out <- data.frame(x = xy[m, 1], y = xy[m, 2], z = v[m], dom_radius = 1)
  attr(out, "warnings") <- c("stand-in warning", "stand-in warning")
  out
}
run_cell <- function(f, frdens, ..., detect = stub_detect, canopy = detect_lasr) {
  m <- synth_closed_meta()
  stub_calls <<- NULL
  lt_cell(f, frdens = frdens, pdens = frdens * 1.4, stems = synth_closed_stems(), cx = m$cx,
          cy = m$cy, ph = m$half, site = m$site, plot = m$plot, plot_type = m$plotType,
          rung = NA, ..., detect = detect, canopy = canopy)
}

test_that("the post hoc arms are registered beside the paper's twelve, not among them", {
  expect_identical(MT_ARMS$arm, c("chm_vwf", "multichm", "lmfauto", "ptrees", "ams3d", "li2012",
                                  "forestformer3d", "treeisonet", "segmentanytree", "deepforest",
                                  "detectree2", "sam2point"))
  expect_identical(names(MT_POSTHOC_ARMS), names(MT_ARMS))
  expect_identical(vapply(MT_POSTHOC_ARMS, class, ""), vapply(MT_ARMS, class, ""))
  # The lidaRtRee rows (later post hoc arms follow them).
  lt <- MT_POSTHOC_ARMS[MT_POSTHOC_ARMS$file == "lidartree_results.csv", ]
  expect_identical(lt$arm, LT_CONFIGS$arm)
  expect_identical(lt$detector, LT_CONFIGS$arm)
  expect_true(all(lt$rungs == "native,8,4,2,1"))
  expect_identical(lt$provenance, paste0(LT_CONFIGS$arm, "_detections"))
  expect_true(all(is.na(lt$result_rung)))
  expect_length(intersect(MT_POSTHOC_ARMS$arm, MT_ARMS$arm), 0)
})

test_that("a sparse cell gives the contract's rows and copies the primary into res05", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  cell <- run_cell(f, frdens = 5)
  r <- cell$results
  expect_identical(names(r), RESULT_COLS)
  expect_identical(r$detector, LT_CONFIGS$arm)
  expect_identical(r$rung, rep("native", 4))
  expect_identical(r$chm_res, rep(0.5, 4))
  expect_identical(r$copied, c(FALSE, FALSE, FALSE, TRUE))
  # Three calls: the primary, the 5 m cutoff and the smoothed raster.
  expect_identical(vapply(stub_calls, `[[`, 0, "hmin"), c(2, 5, 2))
  seed <- seed_for("SYN", "SYN_002", NA)
  expect_true(all(vapply(stub_calls, `[[`, 0L, "seed") == seed))
  expect_true(all(r$seed == seed) && all(r$seed_salt == 0L))
  expect_identical(cell$dets$lidartree_res05, cell$dets$lidartree)
  expect_false(isTRUE(all.equal(cell$dets$lidartree_smoothed, cell$dets$lidartree)))
  expect_identical(r$secs[4], r$secs[1])
  expect_identical(r$n_warnings, rep(2L, 4))
  expect_identical(r$n_apex, vapply(cell$dets[r$detector], nrow, 0L, USE.NAMES = FALSE))
  expect_identical(r$n_below5, vapply(cell$dets[r$detector], function(d) sum(d$z < 5), 0L,
                                      USE.NAMES = FALSE))
  expect_identical(r$tp_core, ifelse(r$n_det > 0, round(r$precision * r$n_det), 0))
  expect_true(all(r$lt_version == LT_VERSION & r$imager_version == LT_IMAGER_VERSION))
  expect_true(all(r$chm_na_share >= 0 & r$chm_na_share < 1))
  expect_true(all(is.finite(r$edge_m)))
  # One row per distinct warning of each call; none for the copied tops.
  expect_identical(cell$warnings$detector, c("lidartree", "lidartree_hmin5", "lidartree_smoothed"))
  expect_identical(names(cell$warnings), c("site", "plot", "rung", "detector", "message"))
  expect_identical(nrow(cell$failures), 0L)
  expect_identical(names(cell$failures), c("site", "plot", "rung", "detector", "stage", "message"))
  # Parity: the baseline tops of the two lasR calls, scored as the baseline.
  p <- cell$parity
  expect_identical(names(p), PARITY_COLS)
  expect_identical(p$detector, c("chm_vwf", "chm_vwf_unsmoothed"))
  expect_identical(p$n_apex, c(nrow(detect_lasr(f, 0.5, 0.10, 5, smooth_below = 8)),
                               nrow(detect_lasr(f, 0.5, 0.10, 5, smooth_below = 0))))
  sc <- score_plot(synth_closed_stems(), detect_lasr(f, 0.5, 0.10, 5), core_cx = 16,
                   core_cy = 16, core_half = 16)
  expect_equal(p[1, SCORE_COLS], sc, ignore_attr = TRUE)
  # Every row and detection table has the scorer's contract.
  for (d in cell$dets) expect_true(assert_detection_contract(d))
})

test_that("a dense cell copies the primary into the smoothed configuration", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  cell <- run_cell(f, frdens = 8, seed_salt = 1L)
  r <- cell$results
  expect_identical(r$chm_res, c(0.25, 0.25, 0.25, 0.5))
  expect_identical(r$copied, c(FALSE, FALSE, TRUE, FALSE))
  expect_identical(vapply(stub_calls, `[[`, 0, "res"), c(0.25, 0.25, 0.5))
  expect_identical(cell$dets$lidartree_smoothed, cell$dets$lidartree)
  expect_true(all(r$seed == seed_for("SYN", "SYN_002", NA, salt = 1L) & r$seed_salt == 1L))
  # The smoothing rule does not smooth here: both parity rows are one call's.
  keep <- names(cell$parity) != "detector"
  expect_identical(as.list(cell$parity[1, keep]), as.list(cell$parity[2, keep]))
})

test_that("without the primary each configuration runs on its own raster", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  cell <- run_cell(f, frdens = 5, arms = c("lidartree_res05", "lidartree_hmin5"))
  expect_identical(cell$results$detector, c("lidartree_hmin5", "lidartree_res05"))
  expect_identical(cell$results$copied, c(FALSE, FALSE))
  expect_identical(vapply(stub_calls, `[[`, 0, "hmin"), c(5, 2))
  expect_identical(names(cell$dets), c("lidartree_hmin5", "lidartree_res05"))
  # Parity rows are kept whatever the configurations.
  expect_identical(cell$parity$detector, c("chm_vwf", "chm_vwf_unsmoothed"))
})

test_that("failures are recorded per configuration, never silent and never fatal", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  # The package fails for the 5 m cutoff only.
  flaky <- function(chm, hmin, seed) if (hmin == 5) stop("forced failure") else stub_detect(chm, hmin, seed)
  cell <- run_cell(f, frdens = 5, detect = flaky)
  expect_identical(cell$results$detector, c("lidartree", "lidartree_smoothed", "lidartree_res05"))
  expect_null(cell$dets$lidartree_hmin5)
  expect_identical(cell$failures$detector, "lidartree_hmin5")
  expect_identical(cell$failures$stage, "tree_detection")
  expect_match(cell$failures$message, "forced failure")
  # The primary fails: its copies fail with it, without a second call.
  cell <- run_cell(f, frdens = 5, detect = function(chm, hmin, seed)
    if (hmin == 2 && terra::res(chm)[1] == 0.5 && length(stub_calls) == 0) {
      stub_calls[[1]] <<- "primary"; stop("primary broke") } else stub_detect(chm, hmin, seed))
  expect_identical(cell$results$detector, c("lidartree_hmin5", "lidartree_smoothed"))
  expect_identical(cell$failures$detector, c("lidartree", "lidartree_res05"))
  expect_match(cell$failures$message[2], "copied from lidartree: primary broke")
  # The canopy model fails for the smoothed raster only.
  broken <- function(las_file, res, a, dens, smooth_below = 8, ...)
    if (smooth_below > 0) stop("lasR broke") else detect_lasr(las_file, res, a, dens, smooth_below, ...)
  cell <- run_cell(f, frdens = 5, canopy = broken)
  expect_identical(cell$results$detector, c("lidartree", "lidartree_hmin5", "lidartree_res05"))
  expect_identical(cell$failures$detector, c("chm_vwf", "lidartree_smoothed"))
  expect_identical(cell$failures$stage, c("canopy_model", "canopy_model"))
  expect_identical(cell$parity$detector, "chm_vwf_unsmoothed")
  # Every canopy model fails: no row, every detector recorded.
  cell <- run_cell(f, frdens = 10, canopy = function(...) stop("no canopy"))
  expect_null(cell$results)
  expect_null(cell$parity)
  expect_setequal(cell$failures$detector, c("chm_vwf", "chm_vwf_unsmoothed", LT_CONFIGS$arm))
  expect_true(all(cell$failures$stage == "canopy_model"))
  # Scoring fails (stems without crown classes): recorded at the score stage.
  m <- synth_closed_meta()
  cell <- lt_cell(f, 5, 7, synth_closed_stems()[, c("E", "N", "height")], m$cx, m$cy, m$half,
                  m$site, m$plot, m$plotType, NA, detect = stub_detect)
  expect_null(cell$results)
  expect_true(all(cell$failures$stage == "score"))
  expect_setequal(cell$failures$detector, c("chm_vwf", "chm_vwf_unsmoothed", LT_CONFIGS$arm))
})

test_that("a call without a treetop is a row with no apex, not a failure", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  none <- function(chm, hmin, seed)
    structure(data.frame(x = numeric(), y = numeric(), z = numeric(), dom_radius = numeric()),
              warnings = character())
  cell <- run_cell(f, frdens = 5, detect = none)
  expect_identical(cell$results$n_apex, rep(0L, 4))
  expect_identical(cell$results$n_det, rep(0L, 4))
  expect_identical(cell$results$tp_core, rep(0, 4))
  expect_identical(nrow(cell$failures), 0L)
  expect_identical(nrow(cell$warnings), 0L)
  expect_identical(nrow(cell$dets$lidartree), 0L)
})

test_that("the driver's arguments are parsed exactly", {
  expect_identical(ARMS, LT_CONFIGS$arm)
  expect_identical(SEED_SALT, 0L)
  expect_identical(CORES, 1L)
})

test_that("the cell runs the package itself", {
  testthat::skip_if_not_installed("lidaRtRee")
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  for (fr in c(5, 10)) {
    a <- run_cell(f, frdens = fr, detect = lt_detect)
    b <- run_cell(f, frdens = fr, detect = lt_detect)
    expect_identical(names(a$results), RESULT_COLS)
    expect_identical(a$dets, b$dets)
    expect_true(all(do.call(paste, a$dets$lidartree_hmin5[c("x", "y")]) %in%
                      do.call(paste, a$dets$lidartree[c("x", "y")])))
    expect_true(all(a$results$secs >= 0))
    expect_identical(nrow(a$failures), 0L)
  }
})

test_that("a site run without rows leaves no results or parity of an earlier run", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  nd <- tempfile(); dir.create(nd); on.exit(unlink(nd, recursive = TRUE), add = TRUE)
  out <- function(x) file.path(nd, paste0("lidartree_", x, ".csv"))
  rows_of <- function(x) nrow(read.csv(out(x)))
  stale <- function() for (x in c("results", "parity", "failures", "warnings")) writeLines("old", out(x))
  # Every canopy model fails: no result and no parity row.
  stale()
  cell <- run_cell(f, frdens = 10, canopy = function(...) stop("no canopy"))
  lt_write_site(nd, cell$results, cell$parity, cell$failures, cell$warnings)
  expect_false(file.exists(out("results")))
  expect_false(file.exists(out("parity")))
  expect_identical(rows_of("failures"), nrow(cell$failures))
  expect_identical(names(read.csv(out("failures"))), c("site", "plot", "rung", "detector", "stage", "message"))
  expect_identical(rows_of("warnings"), 0L)
  expect_identical(names(read.csv(out("warnings"))), c("site", "plot", "rung", "detector", "message"))
  # Parity rows but no configuration row: the results table goes, parity stays.
  stale()
  cell <- run_cell(f, frdens = 5, detect = function(...) stop("package broke"))
  lt_write_site(nd, cell$results, cell$parity, cell$failures, cell$warnings)
  expect_false(file.exists(out("results")))
  expect_identical(rows_of("parity"), 2L)
  # A run with rows writes them all.
  stale()
  cell <- run_cell(f, frdens = 5)
  lt_write_site(nd, cell$results, cell$parity, cell$failures, cell$warnings)
  expect_identical(rows_of("results"), 4L)
  expect_identical(names(read.csv(out("results"))), RESULT_COLS)
  expect_identical(rows_of("parity"), 2L)
  expect_identical(rows_of("failures"), 0L)
  expect_identical(rows_of("warnings"), 3L)
})

## ---- the runner (scripts/run_lidartree_arm.sh), through bash -----------------------
RUNNER <- normalizePath(file.path("..", "..", "scripts", "run_lidartree_arm.sh"))
skip_without_shell <- function() {
  testthat::skip_if(!nzchar(Sys.which("bash")), "bash is not available")
  testthat::skip_if(!nzchar(Sys.which("realpath")), "realpath is not available")
}
# A throwaway WORK: the paper's job directory with its ground-truth files, a
# sibling, a paper job directory that lives elsewhere behind a symlink, and two
# sealed roots holding only a clip manifest.
fake_work <- function() {
  t <- normalizePath(tempfile("ltrun"), mustWork = FALSE); dir.create(t)
  t <- normalizePath(t)
  w <- file.path(t, "work")
  for (s in c("SJER", "SOAP", "TEAK", "WREF", "ABBY")) {
    dir.create(file.path(w, "paper_runs", "neon", s), recursive = TRUE)
    for (f in c("ground_truth_stems.csv", "plot_centroids.csv"))
      writeLines("plotID", file.path(w, "paper_runs", "neon", s, f))
  }
  dir.create(file.path(w, "paper_runs_nosmooth"))
  for (r in c("frozen_2021", "frozen_2021_ql2")) {
    dir.create(file.path(w, "neon", r), recursive = TRUE)
    writeLines("site", file.path(w, "neon", r, "clip_manifest.csv"))
  }
  dir.create(file.path(t, "elsewhere", "ql2_real"), recursive = TRUE)
  file.symlink(file.path(t, "elsewhere", "ql2_real"), file.path(w, "paper_runs_ql2"))
  # A stand-in for Rscript that records each call (job directory | arguments)
  # and starts no process. It answers the detect stage's preflight (Rscript -e
  # <expr> <lib> <salt> <job> <sites>) as STUB_PREFLIGHT says: "pass", "fail"
  # (every job directory) or "fail_ql2" (the QL2 job directory only).
  dir.create(file.path(t, "bin"))
  writeLines(c("#!/usr/bin/env bash",
               "printf '%s|%s\\n' \"${CLAUDE_JOB_DIR:-none}\" \"$*\" >> \"$STUB_LOG\"",
               "case \"${STUB_PREFLIGHT:-pass}:$1:$5\" in",
               "  fail:-e:*|fail_ql2:-e:*_ql2) echo \"stub refuses the preflight of $5\" >&2; exit 1 ;;",
               "esac",
               "exit 0"),
             file.path(t, "bin", "Rscript"))
  Sys.chmod(file.path(t, "bin", "Rscript"), "755")
  list(t = t, work = w, log = file.path(t, "calls.log"))
}
run_runner <- function(fw, ..., preflight = "pass") {
  env <- c(paste0("PATH=", shQuote(paste(file.path(fw$t, "bin"), Sys.getenv("PATH"), sep = ":"))),
           paste0("STUB_LOG=", shQuote(fw$log)), paste0("STUB_PREFLIGHT=", preflight))
  out <- suppressWarnings(system2("bash", c(shQuote(RUNNER), shQuote(c(...))),
                                  stdout = TRUE, stderr = TRUE, env = env))
  list(status = if (is.null(attr(out, "status"))) 0L else as.integer(attr(out, "status")),
       out = out)
}
calls <- function(fw) if (file.exists(fw$log)) readLines(fw$log) else character()

test_that("the runner refuses an OUT among the paper's directories and bad arguments", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work
  refused <- list(
    paper_runs     = file.path(w, "paper_runs", "x"),
    paper_runs_own = file.path(w, "paper_runs"),
    nosmooth       = file.path(w, "paper_runs_nosmooth", "lt"),
    root           = file.path(w, "neon", "frozen_2021", "x"),
    root_ql2       = file.path(w, "neon", "frozen_2021_ql2", "x"),
    # paper_runs_ql2 is a symlink: refused by its name and by its target.
    via_link_name  = file.path(w, "paper_runs_ql2", "x"),
    via_link_dest  = file.path(fw$t, "elsewhere", "ql2_real", "x"))
  for (nm in names(refused)) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", refused[[nm]]), "STAGES=detect")
    expect_identical(r$status, 2L, label = nm)
    expect_match(paste(r$out, collapse = "\n"), "OUT must lie outside", label = nm)
    if (nm != "paper_runs_own") expect_false(file.exists(refused[[nm]]), label = nm)
  }
  expect_identical(list.files(file.path(fw$t, "elsewhere", "ql2_real")), character())
  ok_out <- file.path(fw$t, "runs")
  bad <- list(c("STAGES=detect,bogus"), c("JOBS=0"), c("JOBS=two"), c("SEED_SALT=1", "STAGES=detect,null"),
              c("SEED_SALT=1"), c("SEED_SALT=-1", "STAGES=detect"), c("FOO=1"))
  for (b in bad) {
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", ok_out), b)
    expect_identical(r$status, 2L, label = paste(b, collapse = " "))
    expect_false(file.exists(ok_out), label = paste(b, collapse = " "))
  }
  expect_identical(calls(fw), character())
})

test_that("the runner runs its stages in the canonical order, each once", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs),
                  "STAGES=analyze,census,null,detect,null", "JOBS=3", "CORES=2")
  expect_identical(r$status, 0L)
  expect_identical(sub(" \\(.*", "", grep("^== ", r$out, value = TRUE)),
                   c("== detect", "== null", "== census", "== analyze", "== done"))
  cl <- calls(fw)
  script <- sub(" .*", "", sub("^[^|]*\\|", "", cl))
  # The preflight (Rscript -e) of both job directories comes first.
  kinds <- c("-e", "scripts/detect_lidartree_sweep.R", "scripts/paper_sensitivity.R",
             "scripts/score_census_support.R", "scripts/analyze_lidartree.R")
  expect_false(anyNA(match(script, kinds)))
  expect_identical(as.vector(table(factor(script, kinds))), c(2L, 10L, 4L, 2L, 1L))
  stage <- match(script, kinds)
  expect_false(is.unsorted(stage))
  pre <- cl[stage == 1]
  lib <- normalizePath(file.path("..", "..", "scripts", "lidartree_lib.R"))
  expect_true(all(grepl(paste0(" ", lib, " 0 "), pre, fixed = TRUE)))
  expect_true(all(endsWith(pre, " SJER SOAP TEAK WREF ABBY")))
  expect_true(grepl(paste0(" ", file.path(runs, "lidartree"), " SJER"), pre[1], fixed = TRUE))
  expect_true(grepl(paste0(" ", file.path(runs, "lidartree_ql2"), " SJER"), pre[2], fixed = TRUE))
  expect_true(all(startsWith(pre, "none|")))
  # Detection and analysis name the same roots.
  root <- file.path(w, "neon", "frozen_2021"); root_ql2 <- file.path(w, "neon", "frozen_2021_ql2")
  det <- cl[stage == 2]
  expect_true(all(grepl(paste0("FROZEN_ROOT=", root, "( |$)"), det[startsWith(det, file.path(runs, "lidartree|"))])))
  expect_true(all(grepl(paste0("FROZEN_ROOT=", root_ql2, "( |$)"), det[startsWith(det, file.path(runs, "lidartree_ql2|"))])))
  expect_true(all(grepl("CORES=1 ", det) & grepl("SEED_SALT=0", det)))
  ana <- cl[stage == 5]
  expect_match(ana, paste0("^", file.path(w, "paper_runs"), "\\|"))
  expect_match(ana, paste0("RUNS=", runs, " "))
  expect_match(ana, paste0("FROZEN_ROOT=", root, " "))
  expect_match(ana, paste0("FROZEN_ROOT_QL2=", root_ql2, "( |$)"))
  nul <- cl[stage == 3]
  expect_identical(grepl("RUNGS=3.2", nul), startsWith(nul, file.path(runs, "lidartree_ql2|")))
})

test_that("detecting deletes the nulls and censused scores of earlier apexes, and nothing else", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  derived <- c(file.path(runs, "lidartree", "sensitivity", "null_cells.csv"),
               file.path(runs, "lidartree", "census_support_scores", "nearest_ladder", "census_support_scores.csv"),
               file.path(runs, "lidartree_ql2", "sensitivity", "null_tol2_cells.csv"))
  kept <- c(file.path(runs, c("lidartree", "lidartree_ql2"), "logs", "old.log"),
            file.path(runs, "lidartree", "neon", "SOAP", "lidartree_detections", "SOAP_001__native.csv"),
            file.path(runs, "other", "sensitivity", "keep.csv"),
            file.path(runs, "analysis", "keep.csv"))
  for (p in c(derived, kept)) { dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); writeLines("x", p) }
  # The other stages leave them.
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=null,census")
  expect_identical(r$status, 0L)
  expect_true(all(file.exists(derived)))
  # The detect stage deletes them, and only them.
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect")
  expect_identical(r$status, 0L)
  expect_false(any(dir.exists(file.path(runs, c("lidartree", "lidartree_ql2"), "sensitivity"))))
  expect_false(any(dir.exists(file.path(runs, c("lidartree", "lidartree_ql2"), "census_support_scores"))))
  expect_true(all(file.exists(kept)))
  # A job directory that is a symlink to another place is not cleared.
  victim <- file.path(fw$t, "victim"); dir.create(file.path(victim, "sensitivity"), recursive = TRUE)
  writeLines("x", file.path(victim, "sensitivity", "keep.csv"))
  runs2 <- file.path(fw$t, "runs2"); dir.create(runs2)
  file.symlink(victim, file.path(runs2, "lidartree"))
  n_before <- length(calls(fw))
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs2), "STAGES=detect")
  expect_identical(r$status, 2L)
  expect_true(file.exists(file.path(victim, "sensitivity", "keep.csv")))
  expect_identical(length(calls(fw)), n_before)
})

test_that("a failed preflight deletes, links and detects nothing", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work; runs <- file.path(fw$t, "runs")
  derived <- file.path(runs, c("lidartree", "lidartree_ql2"),
                       rep(c("sensitivity/null_cells.csv", "census_support_scores/nearest_ladder/scores.csv"),
                           each = 2))
  for (p in c(derived, file.path(runs, c("lidartree", "lidartree_ql2"), "logs", "old.log"))) {
    dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); writeLines("x", p)
  }
  linked <- c(file.path(runs, "lidartree", "neon", "frozen_2021"),
              file.path(runs, "lidartree_ql2", "neon", "frozen_2021_ql2"),
              file.path(runs, c("lidartree", "lidartree_ql2"), "neon", "SOAP", "plot_centroids.csv"))
  kinds <- function() sub(" .*", "", sub("^[^|]*\\|", "", calls(fw)))
  # Refused at the first job directory, or at the second after the first
  # passed: either way nothing is deleted or linked and no detection starts.
  for (pf in c("fail", "fail_ql2")) {
    unlink(fw$log)
    r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect,null", preflight = pf)
    expect_identical(r$status, 2L, label = pf)
    msg <- paste(r$out, collapse = "\n")
    expect_match(msg, "preflight of .* failed; nothing was deleted or linked", label = pf)
    expect_match(msg, "stub refuses the preflight", label = pf)
    expect_true(all(file.exists(derived)), label = pf)
    expect_false(any(file.exists(linked)), label = pf)
    expect_identical(kinds(), rep("-e", if (pf == "fail") 1L else 2L), label = pf)
    expect_false(any(grepl("^== null", r$out)), label = pf)
  }
  # A passing preflight clears and detects as before.
  unlink(fw$log)
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "STAGES=detect")
  expect_identical(r$status, 0L)
  expect_false(any(file.exists(derived)))
  expect_true(all(file.exists(linked)))
  expect_identical(as.vector(table(kinds())[c("-e", "scripts/detect_lidartree_sweep.R")]), c(2L, 10L))
})

test_that("another seed salt needs its own OUT and reaches the preflight and the driver", {
  skip_without_shell()
  fw <- fake_work(); on.exit(unlink(fw$t, recursive = TRUE), add = TRUE)
  w <- fw$work
  r <- run_runner(fw, paste0("WORK=", w), "SEED_SALT=1", "STAGES=detect")
  expect_identical(r$status, 2L)
  expect_match(paste(r$out, collapse = "\n"), "needs an explicit OUT=")
  expect_false(file.exists(file.path(w, "lidartree_runs")))
  expect_identical(calls(fw), character())
  runs <- file.path(fw$t, "runs_seed1")
  r <- run_runner(fw, paste0("WORK=", w), paste0("OUT=", runs), "SEED_SALT=1", "STAGES=detect")
  expect_identical(r$status, 0L)
  cl <- calls(fw)
  lib <- normalizePath(file.path("..", "..", "scripts", "lidartree_lib.R"))
  expect_true(all(grepl(paste0(" ", lib, " 1 ", runs), cl[startsWith(cl, "none|-e ")], fixed = TRUE)))
  det <- cl[grepl("detect_lidartree_sweep.R", cl, fixed = TRUE)]
  expect_length(det, 10)
  expect_true(all(grepl("SEED_SALT=1$", det)))
})
