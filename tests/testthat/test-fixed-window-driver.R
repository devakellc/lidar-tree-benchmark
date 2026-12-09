source(file.path("..", "..", "scripts", "detect_lidrplugins_sweep.R"), local = TRUE)

# The fixed-window control of the CHM-VWF baseline: the WS_FIXED= argument of
# the sweep driver, its job-directory guard and the constant window of
# detect_lasr(). Synthetic data only.

synth_stand_file <- function() {
  f <- tempfile(fileext = ".laz")
  suppressWarnings(lidR::writeLAS(synth_closed_stand(1), f))
  f
}
sorted <- function(det) det[order(det$x, det$y), , drop = FALSE]

test_that("WS_FIXED is one positive diameter and runs with the chm_vwf arm alone", {
  expect_null(fixed_window_arg(NULL, c("lmfauto", "multichm", "ptrees", "chm_vwf")))
  expect_equal(fixed_window_arg("2.5", "chm_vwf"), 2.5)
  expect_equal(fixed_window_arg("5", "chm_vwf"), 5)
  for (bad in c("0", "-1", "abc", "", "Inf"))
    expect_error(fixed_window_arg(bad, "chm_vwf"), "positive window diameter")
  expect_error(fixed_window_arg("2.5", c("multichm", "chm_vwf")), "chm_vwf arm only")
  expect_error(fixed_window_arg("2.5", "multichm"), "chm_vwf arm only")
})

test_that("a job directory keeps one window configuration", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  f <- file.path(d, "lidrplugins_results.csv")
  # No results yet, or an empty file: any configuration may start.
  expect_true(fixed_window_guard(f, NULL))
  expect_true(fixed_window_guard(f, 2.5))
  rows <- data.frame(site = "A", plot = "A_1", detector = "chm_vwf", TP = 3)
  write.csv(rows[0, ], f, row.names = FALSE)
  expect_true(fixed_window_guard(f, 2.5))
  # Results of the variable window: only the variable window may run again.
  write.csv(rows, f, row.names = FALSE)
  expect_true(fixed_window_guard(f, NULL))
  expect_error(fixed_window_guard(f, 2.5), "the variable window, not WS_FIXED=2.5")
  # Results of one fixed window: only that window, with the same smoothing
  # threshold, may run again.
  write.csv(cbind(rows, ws_fixed = 2.5, smooth_below = 8), f, row.names = FALSE)
  expect_true(fixed_window_guard(f, 2.5, 8))
  expect_error(fixed_window_guard(f, 3, 8), "WS_FIXED=2.5, not WS_FIXED=3")
  expect_error(fixed_window_guard(f, NULL), "WS_FIXED=2.5, not the variable window")
  expect_error(fixed_window_guard(f, 2.5, 0), "SMOOTH_BELOW=8, not 0")
  expect_error(fixed_window_guard(f, 2.5), "needs its smoothing threshold")
  write.csv(cbind(rows, ws_fixed = 2.5, smooth_below = 0), f, row.names = FALSE)
  expect_true(fixed_window_guard(f, 2.5, 0))
  expect_error(fixed_window_guard(f, 2.5, 8), "SMOOTH_BELOW=0, not 8")
  # Fixed-window rows that record no threshold are never continued.
  write.csv(cbind(rows, ws_fixed = 2.5), f, row.names = FALSE)
  expect_error(fixed_window_guard(f, 2.5, 8), "SMOOTH_BELOW=unrecorded, not 8")
  # Mixed rows are never continued.
  write.csv(cbind(rows[c(1, 1), ], ws_fixed = c(2.5, 3), smooth_below = 8), f, row.names = FALSE)
  expect_error(fixed_window_guard(f, 2.5, 8), "another job directory")
  write.csv(cbind(rows[c(1, 1), ], ws_fixed = 2.5, smooth_below = c(8, 0)), f, row.names = FALSE)
  expect_error(fixed_window_guard(f, 2.5, 8), "SMOOTH_BELOW=8 and 0, not 8")
})

test_that("a constant window equals the variable window that never varies", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  # ws_factory(0) is 3 m at every height, so the function path and the
  # numeric path must return the same tops, with and without the smoothing.
  for (dens in c(10, 5)) {
    res <- if (dens >= 8) 0.25 else 0.5
    via_function <- detect_lasr(f, res, a = 0, dens = dens)
    via_number   <- detect_lasr(f, res, a = 0.10, dens = dens, ws = 3)
    expect_gt(nrow(via_number), 0)
    expect_identical(names(via_number), c("x", "y", "z"))
    expect_equal(sorted(via_number), sorted(via_function), ignore_attr = TRUE)
  }
})

test_that("the default call builds the variable window and a number does not", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  # detect_lasr() looks ws_factory up in the environment it was sourced into,
  # so a recording stand-in there shows which branch ran and with which slope.
  env <- environment(detect_lasr)
  real <- get("ws_factory", envir = env); calls <- numeric()
  assign("ws_factory", function(a, ...) { calls <<- c(calls, a); real(a, ...) }, envir = env)
  on.exit(assign("ws_factory", real, envir = env), add = TRUE)
  by_default <- detect_lasr(f, 0.25, 0.10, 10)
  expect_identical(calls, 0.10)
  expect_equal(sorted(detect_lasr(f, 0.25, 0.10, 10, ws = NULL)), sorted(by_default),
               ignore_attr = TRUE)
  expect_identical(calls, c(0.10, 0.10))
  # The slope given is the slope used, not a constant.
  detect_lasr(f, 0.25, 0.07, 10)
  expect_identical(calls, c(0.10, 0.10, 0.07))
  detect_lasr(f, 0.25, 0.10, 10, ws = 2.5)
  expect_identical(calls, c(0.10, 0.10, 0.07))
})

test_that("a wider constant window never finds more tops", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  n <- vapply(c(2.5, 3, 5, 12), function(w) nrow(detect_lasr(f, 0.25, 0.10, 10, ws = w)), 0L)
  expect_true(all(diff(n) <= 0))
  # Two crowns 4 m apart merge under a 12 m window.
  expect_lt(n[4], n[1])
})

test_that("detect_lasr refuses a window that is not one positive number", {
  f <- synth_stand_file(); on.exit(unlink(f), add = TRUE)
  for (bad in list(0, -2, c(2.5, 3), NA_real_, "2.5", function(h) 3))
    expect_error(detect_lasr(f, 0.25, 0.10, 10, ws = bad), "one positive window diameter")
})
