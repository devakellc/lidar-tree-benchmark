source(file.path("..", "..", "scripts", "sweep_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "lidartree_lib.R"), local = TRUE)

# The lidaRtRee arm's helpers (docs/lidartree-arm-protocol.md) and the canopy
# model detect_lasr() hands over. Synthetic data only. lidaRtRee lives in its
# own library (R_LIBS); the tests that call it are skipped without it.

synth_stand_file <- function() {
  f <- tempfile(fileext = ".laz")
  suppressWarnings(lidR::writeLAS(synth_closed_stand(1), f))
  f
}
sorted <- function(det) det[order(det$x, det$y), , drop = FALSE]
apex_key <- function(det) paste(det$x, det$y)
untimed <- function(det) { attr(det, "secs") <- NULL; det }

test_that("the four configurations are the protocol's", {
  expect_identical(LT_VERSION, "4.0.9")
  expect_identical(LT_IMAGER_VERSION, "1.0.8")
  expect_identical(names(LT_CONFIGS), c("arm", "hmin", "smooth_below", "res05"))
  expect_identical(LT_CONFIGS$arm, c("lidartree", "lidartree_hmin5", "lidartree_smoothed",
                                     "lidartree_res05"))
  expect_identical(LT_CONFIGS$hmin, c(2, 5, 2, 2))
  expect_identical(LT_CONFIGS$smooth_below, c(0, 0, 8, 0))
  expect_identical(LT_CONFIGS$res05, c(FALSE, FALSE, FALSE, TRUE))
  expect_identical(LT_PRIMARY, "lidartree")
  expect_identical(LT_CONFIGS$arm[1], LT_PRIMARY)
})

test_that("each configuration receives its raster at every density", {
  arms <- LT_CONFIGS$arm
  # Dense: 0.25 m; the smoothing rule does not smooth, so S is U; R is built.
  for (fr in c(8, 8.0001, 12, 40)) {
    p <- lt_cell_rasters(fr)
    expect_identical(p$res, 0.25)
    expect_identical(p$raster, setNames(c("U", "U", "U", "R"), arms))
    expect_identical(p$copied, setNames(c(FALSE, FALSE, TRUE, FALSE), arms))
  }
  # Sparse: 0.5 m; S is smoothed; R is U.
  for (fr in c(7.9999, 5, 1, 0)) {
    p <- lt_cell_rasters(fr)
    expect_identical(p$res, 0.5)
    expect_identical(p$raster, setNames(c("U", "U", "S", "U"), arms))
    expect_identical(p$copied, setNames(c(FALSE, FALSE, FALSE, TRUE), arms))
  }
  # The primary and the 5 m cutoff are never copies.
  expect_false(any(lt_cell_rasters(10)$copied[c("lidartree", "lidartree_hmin5")]))
  expect_false(any(lt_cell_rasters(3)$copied[c("lidartree", "lidartree_hmin5")]))
  for (bad in list(NA_real_, -1, c(5, 10), "8", Inf, NULL))
    expect_error(lt_cell_rasters(bad), "first-return density")
})

test_that("the raster statistics are the empty share and the core's distance to the edge", {
  r <- terra::rast(nrows = 10, ncols = 10, xmin = 0, xmax = 10, ymin = 0, ymax = 10)
  terra::values(r) <- c(rep(NA, 25), rep(1, 75))
  st <- lt_raster_stats(r, cx = 5, cy = 5, half = 2)
  expect_equal(st$chm_na_share, 0.25)
  expect_equal(st$edge_m, 3)
  expect_equal(lt_raster_stats(r, cx = 4, cy = 6.5, half = 2)$edge_m, 1.5)
  expect_equal(lt_raster_stats(r, cx = 9, cy = 5, half = 2)$edge_m, -1)
})

test_that("a job directory keeps one seed salt and one package version", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  f <- file.path(d, "lidartree_results.csv")
  expect_true(lt_result_guard(f, 0))
  rows <- data.frame(site = "A", plot = "A_1", detector = "lidartree", TP = 3, seed = 7L,
                     seed_salt = 0L, lt_version = LT_VERSION, imager_version = LT_IMAGER_VERSION)
  write.csv(rows[0, ], f, row.names = FALSE)
  expect_true(lt_result_guard(f, 1))
  write.csv(rows, f, row.names = FALSE)
  expect_true(lt_result_guard(f, 0))
  expect_true(lt_result_guard(f, 0L))
  expect_error(lt_result_guard(f, 1), "SEED_SALT 0, not 1")
  write.csv(transform(rows, seed_salt = 1L), f, row.names = FALSE)
  expect_true(lt_result_guard(f, 1))
  expect_error(lt_result_guard(f, 0), "SEED_SALT 1, not 0")
  write.csv(rbind(rows, transform(rows, seed_salt = 1L)), f, row.names = FALSE)
  expect_error(lt_result_guard(f, 0), "SEED_SALT 0 and 1, not 0")
  write.csv(transform(rows, lt_version = "4.0.8"), f, row.names = FALSE)
  expect_error(lt_result_guard(f, 0), "lidaRtRee 4.0.8, not 4.0.9")
  write.csv(transform(rows, imager_version = "1.0.5"), f, row.names = FALSE)
  expect_error(lt_result_guard(f, 0), "imager 1.0.5, not 1.0.8")
  # Rows without a salt or version column, or with an empty one, are never
  # continued.
  for (col in c("seed_salt", "lt_version", "imager_version")) {
    write.csv(rows[, setdiff(names(rows), col)], f, row.names = FALSE)
    expect_error(lt_result_guard(f, 0), paste0("not a lidaRtRee results table \\(no column ", col, "\\)"))
    bad <- rows; bad[[col]] <- NA
    write.csv(bad, f, row.names = FALSE)
    expect_error(lt_result_guard(f, 0), paste("record no", col))
  }
})

test_that("a results file that cannot be read stops the run", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  f <- file.path(d, "lidartree_results.csv")
  # An empty file holds nothing.
  file.create(f)
  expect_true(lt_result_guard(f, 0))
  # A file that is not a table.
  writeLines(c("site,plot", "SOAP,SOAP_001,9,9"), f)
  expect_error(lt_result_guard(f, 0), "cannot be read \\(more columns than column names\\)")
  # A directory in the file's place.
  unlink(f); dir.create(f)
  expect_error(lt_result_guard(f, 0), "cannot be read")
  unlink(f, recursive = TRUE)
  # A file the process may not read (not testable where permissions are not
  # enforced, e.g. as root).
  write.csv(data.frame(seed_salt = 0L, lt_version = LT_VERSION, imager_version = LT_IMAGER_VERSION),
            f, row.names = FALSE)
  Sys.chmod(f, "000"); on.exit(Sys.chmod(f, "644"), add = TRUE)
  if (file.access(f, 4) != 0) expect_error(lt_result_guard(f, 0), "cannot be read.*Permission denied")
  Sys.chmod(f, "644")
  expect_true(lt_result_guard(f, 0))
})

test_that("a readable file that is not a results table stops the run", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  f <- file.path(d, "lidartree_results.csv")
  # One line reads as a header without rows; it is not a results table.
  writeLines("old", f)
  expect_error(lt_result_guard(f, 0),
               "not a lidaRtRee results table \\(no column seed_salt, lt_version, imager_version\\)")
  # Another table's header, with or without rows.
  writeLines("site,plot,TP", f)
  expect_error(lt_result_guard(f, 0), "not a lidaRtRee results table")
  writeLines(c("site,plot,TP", "SOAP,SOAP_001,3"), f)
  expect_error(lt_result_guard(f, 1), "not a lidaRtRee results table")
  writeLines(c("site,seed_salt,TP", "SOAP,0,3"), f)
  expect_error(lt_result_guard(f, 0), "no column lt_version, imager_version")
  # A results table's header without rows holds nothing, whatever the salt.
  writeLines("site,plot,detector,seed,seed_salt,lt_version,imager_version", f)
  expect_true(lt_result_guard(f, 0))
  expect_true(lt_result_guard(f, 1))
})

test_that("the preflight checks the package and every site's results before a detect", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  job <- file.path(d, "lidartree"); sites <- c("SJER", "SOAP")
  # The package check is lt_require(); a stand-in passes it here.
  env <- environment(lt_preflight); real <- get("lt_require", envir = env)
  assign("lt_require", function() invisible(TRUE), envir = env)
  on.exit(assign("lt_require", real, envir = env), add = TRUE)
  # A job directory without results (not created yet) passes for any salt.
  expect_true(lt_preflight(job, sites, 0L))
  expect_true(lt_preflight(job, sites, 1L))
  dir.create(file.path(job, "neon", "SOAP"), recursive = TRUE)
  f <- file.path(job, "neon", "SOAP", "lidartree_results.csv")
  write.csv(data.frame(site = "SOAP", seed_salt = 0L, lt_version = LT_VERSION,
                       imager_version = LT_IMAGER_VERSION), f, row.names = FALSE)
  expect_true(lt_preflight(job, sites, 0L))
  expect_error(lt_preflight(job, sites, 1L), "SOAP/lidartree_results.csv holds results made with SEED_SALT 0, not 1")
  writeLines("old", f)
  expect_error(lt_preflight(job, sites, 0L), "not a lidaRtRee results table")
  unlink(f); dir.create(f)
  expect_error(lt_preflight(job, sites, 0L), "cannot be read")
  unlink(f, recursive = TRUE)
  # A missing or mismatched package stops it before any results are read.
  assign("lt_require", function() stop("needs lidaRtRee 4.0.9 (R_LIBS)"), envir = env)
  expect_error(lt_preflight(job, sites, 0L), "R_LIBS")
  assign("lt_require", real, envir = env)
  if (!identical(unname(lt_installed_versions()), c(LT_VERSION, LT_IMAGER_VERSION)))
    expect_error(lt_preflight(job, sites, 0L), "R_LIBS")
  else expect_true(lt_preflight(job, sites, 0L))
})

test_that("the package check names the versions it found and R_LIBS", {
  expect_identical(unname(lt_check_versions(c(lidaRtRee = "4.0.9", imager = "1.0.8"))),
                   c("4.0.9", "1.0.8"))
  expect_error(lt_check_versions(c(lidaRtRee = "4.0.8", imager = "1.0.8")),
               "needs lidaRtRee 4.0.9 and imager 1.0.8; found lidaRtRee 4.0.8 and imager 1.0.8")
  expect_error(lt_check_versions(c(lidaRtRee = "4.0.9", imager = "1.1.0")), "imager 1.1.0")
  expect_error(lt_check_versions(c(lidaRtRee = NA, imager = NA)),
               "found lidaRtRee not installed and imager not installed")
  expect_error(lt_check_versions(c(lidaRtRee = "4.0.8", imager = "1.0.8")), "R_LIBS")
  # lt_require() checks the installed versions the same way.
  inst <- lt_installed_versions()
  expect_identical(names(inst), c("lidaRtRee", "imager"))
  if (identical(unname(inst), c(LT_VERSION, LT_IMAGER_VERSION))) expect_silent(lt_require())
  else expect_error(lt_require(), "R_LIBS")
})

test_that("detect_lasr hands over the raster it searched, held in memory", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  for (case in list(list(res = 0.25, dens = 10), list(res = 0.5, dens = 5))) {
    for (sb in c(8, 0)) {
      tops <- detect_lasr(f, case$res, 0.10, case$dens, smooth_below = sb)
      both <- detect_lasr(f, case$res, 0.10, case$dens, smooth_below = sb, return_chm = TRUE)
      expect_identical(names(both), c("tops", "chm"))
      expect_identical(names(tops), c("x", "y", "z"))
      expect_gt(nrow(tops), 0)
      expect_equal(sorted(both$tops), sorted(tops), ignore_attr = TRUE)
      chm <- both$chm
      expect_s4_class(chm, "SpatRaster")
      expect_equal(terra::nlyr(chm), 1)
      expect_identical(names(chm), "chm")
      expect_true(terra::inMemory(chm))
      expect_identical(terra::sources(chm), "")
      expect_equal(terra::res(chm), c(case$res, case$res))
      expect_false(terra::crs(chm) == "")
      expect_gt(sum(!is.na(terra::values(chm))), 0)
    }
  }
  # Below the smoothing threshold the searched raster is the smoothed one; at
  # or above it the rule does not smooth and the rasters are the same.
  sm  <- detect_lasr(f, 0.5, 0.10, 5, smooth_below = 8, return_chm = TRUE)$chm
  raw <- detect_lasr(f, 0.5, 0.10, 5, smooth_below = 0, return_chm = TRUE)$chm
  expect_equal(as.vector(terra::ext(sm)), as.vector(terra::ext(raw)))
  expect_false(isTRUE(all.equal(terra::values(sm), terra::values(raw))))
  dense8 <- detect_lasr(f, 0.25, 0.10, 8, smooth_below = 8, return_chm = TRUE)$chm
  dense0 <- detect_lasr(f, 0.25, 0.10, 8, smooth_below = 0, return_chm = TRUE)$chm
  expect_equal(terra::values(dense8), terra::values(dense0))
  # The pit-filled raster's tallest cell is the tallest baseline top (apex
  # heights are stored to the millimetre).
  expect_lt(abs(max(terra::values(raw), na.rm = TRUE) -
                  max(detect_lasr(f, 0.5, 0.10, 5, smooth_below = 0)$z)), 0.002)
  for (bad in list(NA, "yes", c(TRUE, FALSE), 1))
    expect_error(detect_lasr(f, 0.25, 0.10, 10, return_chm = bad), "TRUE or FALSE")
})

## ---- lidaRtRee itself ---------------------------------------------------------------
lt_stand_chm <- function(dens = 10) {
  f <- synth_stand_file(); on.exit(unlink(f))
  detect_lasr(f, if (dens >= 8) 0.25 else 0.5, 0.10, dens, smooth_below = 0, return_chm = TRUE)$chm
}

test_that("lt_detect repeats with one seed and returns the contract's columns", {
  testthat::skip_if_not_installed("lidaRtRee")
  chm <- lt_stand_chm()
  a <- lt_detect(chm, hmin = 2, seed = 11L)
  b <- lt_detect(chm, hmin = 2, seed = 11L)
  expect_identical(names(a), c("x", "y", "z", "dom_radius"))
  expect_gt(nrow(a), 0)
  expect_equal(untimed(a), untimed(b))
  expect_true(all(vapply(a, is.numeric, logical(1))))
  expect_type(attr(a, "warnings"), "character")
  expect_true(is.numeric(attr(a, "secs")) && attr(a, "secs") >= 0)
  # Every apex is the centre of a raster cell.
  e <- as.vector(terra::ext(chm)); r <- terra::res(chm)[1]
  expect_true(all(abs(((a$x - e[["xmin"]]) / r) %% 1 - 0.5) < 1e-6))
  expect_true(all(abs(((a$y - e[["ymin"]]) / r) %% 1 - 0.5) < 1e-6))
})

test_that("lt_detect restores the caller's generator", {
  testthat::skip_if_not_installed("lidaRtRee")
  chm <- lt_stand_chm()
  set.seed(99); before <- .Random.seed
  lt_detect(chm, hmin = 2, seed = 1L)
  expect_identical(.Random.seed, before)
  x1 <- runif(3); set.seed(99); x2 <- runif(3)
  expect_identical(x1, x2)
  # Another generator kind is restored too.
  old <- RNGkind(); on.exit(do.call(RNGkind, as.list(old)), add = TRUE)
  RNGkind("L'Ecuyer-CMRG"); set.seed(5); before <- .Random.seed
  a <- lt_detect(chm, hmin = 2, seed = 11L)
  expect_identical(RNGkind()[1], "L'Ecuyer-CMRG")
  expect_identical(.Random.seed, before)
  # The result does not depend on the caller's generator.
  RNGkind("Mersenne-Twister"); set.seed(1)
  expect_equal(untimed(lt_detect(chm, hmin = 2, seed = 11L)), untimed(a))
  # No generator state before the call: none after it.
  if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
    rm(".Random.seed", envir = .GlobalEnv)
  lt_detect(chm, hmin = 2, seed = 11L)
  expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
})

test_that("a 5 m cutoff keeps a subset of the 2 m apexes, all at least 2 m", {
  testthat::skip_if_not_installed("lidaRtRee")
  for (dens in c(10, 5)) {
    chm <- lt_stand_chm(dens)
    before <- terra::values(chm)
    h2 <- lt_detect(chm, hmin = 2, seed = 3L)
    h5 <- lt_detect(chm, hmin = 5, seed = 3L)
    expect_gt(nrow(h5), 0)
    expect_true(all(apex_key(h5) %in% apex_key(h2)))
    # hmin is tested on the highest cell of a top's segment (seg_adjust's
    # min.maxvalue); the top's own cell must reach min.value, 2 m. A top of
    # hmin = 5 can therefore be lower than 5 m (it is on real clips), never
    # lower than 2 m.
    expect_true(all(h2$z >= 2))
    expect_true(all(h5$z >= 2))
    # The package leaves the raster it is given unchanged.
    expect_identical(terra::values(chm), before)
  }
})

test_that("the package's warnings are kept, not printed, and bad apexes stop", {
  testthat::skip_if_not_installed("lidaRtRee")
  chm <- lt_stand_chm()
  fake <- function(rows, warn = character()) function(las, ...) {
    for (w in warn) warning(w)
    rows
  }
  tops <- data.frame(id = 1:2, x = c(1.125, 2.125), y = c(3.125, 4.125), h = c(12, 3),
                     dom_radius = c(2, 1))
  testthat::local_mocked_bindings(tree_detection = fake(tops, c("first", "second", "first")),
                                  .package = "lidaRtRee")
  expect_no_warning(out <- lt_detect(chm, hmin = 2, seed = 1L))
  expect_identical(attr(out, "warnings"), c("first", "second", "first"))
  expect_equal(out[, c("x", "y", "z", "dom_radius")],
               data.frame(x = c(1.125, 2.125), y = c(3.125, 4.125), z = c(12, 3),
                          dom_radius = c(2, 1)), ignore_attr = TRUE)
  testthat::local_mocked_bindings(tree_detection = fake(transform(tops, h = c(12, NA))),
                                  .package = "lidaRtRee")
  expect_error(lt_detect(chm, hmin = 2, seed = 1L), "not finite")
  testthat::local_mocked_bindings(tree_detection = fake(transform(tops, x = c(Inf, 2))),
                                  .package = "lidaRtRee")
  expect_error(lt_detect(chm, hmin = 2, seed = 1L), "not finite")
  testthat::local_mocked_bindings(tree_detection = function(las, ...) stop("package broke"),
                                  .package = "lidaRtRee")
  expect_error(lt_detect(chm, hmin = 2, seed = 1L), "package broke")
  testthat::local_mocked_bindings(tree_detection = fake(tops[0, ]), .package = "lidaRtRee")
  expect_identical(nrow(lt_detect(chm, hmin = 2, seed = 1L)), 0L)
})

test_that("an empty raster gives no apex, and errors propagate", {
  testthat::skip_if_not_installed("lidaRtRee")
  r <- terra::rast(nrows = 40, ncols = 40, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                   crs = "EPSG:32611")
  terra::values(r) <- NA_real_
  out <- lt_detect(r, hmin = 2, seed = 1L)
  expect_identical(nrow(out), 0L)
  expect_identical(names(out), c("x", "y", "z", "dom_radius"))
  terra::values(r) <- 0
  expect_identical(nrow(lt_detect(r, hmin = 2, seed = 1L)), 0L)
  expect_error(lt_detect(r, hmin = NA, seed = 1L), "hmin")
  expect_error(lt_detect(r, hmin = 2, seed = NA), "seed")
  expect_error(lt_detect(c(r, r), hmin = 2, seed = 1L), "one-layer")
  expect_error(lt_detect(matrix(0, 3, 3), hmin = 2, seed = 1L), "one-layer")
})
