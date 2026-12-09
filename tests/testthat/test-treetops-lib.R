source(file.path("..", "..", "scripts", "treetops_lib.R"), local = TRUE)

# The TREETOPS trial's pure helpers (treetops_lib.R): the pinned package check,
# the configurations and their nesting, the finalize wrapper, the parsing and
# classification of a child's end, and the raster hand-over. A stand-in
# replays finalize_TREETOPS() so that these tests do not need the package;
# the last test runs the package itself in a child process when it is
# installed (R_LIBS).

# A replay of finalize_TREETOPS() at the pinned commit, in base R: markers
# ranked by level and height (descending, stable), the lower-ranked marker of
# every pair within `d` dropped (none kept when no pair lies within `d`, as
# the package's empty negative index does), heights in [h, max] kept; an empty
# result raises the package's error.
replay_finalize <- function(s, d, h) {
  df <- sf::st_drop_geometry(s); xy <- sf::st_coordinates(s)
  o <- order(-df$Z_level, -df$Z)
  df <- df[o, , drop = FALSE]; xy <- xy[o, , drop = FALSE]
  nb <- terra::nearby(terra::vect(xy[, 1:2, drop = FALSE], crs = sf::st_crs(s)$wkt), distance = d)
  to <- unique(nb[, "to"])
  keep <- if (length(to)) setdiff(seq_len(nrow(df)), to) else integer()
  keep <- keep[df$Z[keep] >= h & df$Z[keep] <= max(df$Z)]
  if (!length(keep)) stop("`treeID` must be size 0 or 1, not 2.")
  sf::st_as_sf(data.frame(df[keep, , drop = FALSE], x = xy[keep, 1], y = xy[keep, 2]), coords = c("x", "y"),
               crs = sf::st_crs(s))
}

# Three trees: A (12 m) at the origin, B (10 m) 2 m east, C (4.5 m) 5.2 m east;
# each leaves markers at three levels within 0.4 m of its apex.
synth_markers <- function() {
  tree <- data.frame(x = c(0, 2, 5.2), y = c(0, 0, 0), h = c(12, 10, 4.5))
  do.call(rbind, lapply(seq_len(nrow(tree)), function(i) {
    k <- 0:2
    data.frame(x = tree$x[i] + c(0, 0.3, -0.2), y = tree$y[i] + c(0, 0.2, 0.3),
               Z_level = tree$h[i] - 0.2 - 0.2 * k, marker = as.integer(k + 1), Z = tree$h[i] - 0.1 * k,
               treeID = as.integer(k + 1))
  }))
}
CRS <- sf::st_crs(32610)$wkt
fin <- function(m, d, h) tt_finalize(m, CRS, d, h, fun = replay_finalize)
apexes <- function(t) sort(round(t$x, 3))

test_that("the configurations are the protocol's four, the primary first", {
  expect_identical(TT_CONFIGS$arm, c("treetops", "treetops_hmin5", "treetops_d25", "treetops_d15"))
  expect_identical(TT_CONFIGS$distance, c(5, 5, 2.5, 1.5))
  expect_identical(TT_CONFIGS$min_h, c(2, 5, 2, 2))
  expect_identical(TT_PRIMARY, TT_CONFIGS$arm[1])
  expect_identical(c(TT_CALL_MIN_H, TT_LEVEL_INCREMENT), c(2, 0.2))
  # Each configuration is nested in the next by its spacing or its cutoff.
  expect_identical(TT_NESTING$inner, c("treetops_hmin5", "treetops", "treetops_d25"))
  expect_identical(TT_NESTING$outer, c("treetops", "treetops_d25", "treetops_d15"))
  # Amendment 1: 60 minutes and 8 GiB of address space per call.
  expect_identical(c(TT_TIME_LIMIT_S, TT_MEM_LIMIT_KB), c(3600, 8 * 1024^2))
  expect_identical(TT_SOURCE_SHA256, "1e6c8cc2df2f0da91eaf3955d558bd8d157d0f2f745d256e0c62a8bf40f220ca")
})

test_that("the configurations keep nested tops", {
  m <- synth_markers()
  tops <- lapply(setNames(nm = TT_CONFIGS$arm), function(a) {
    cf <- TT_CONFIGS[TT_CONFIGS$arm == a, ]
    fin(m, cf$distance, cf$min_h)
  })
  expect_identical(apexes(tops$treetops), 0)
  expect_identical(apexes(tops$treetops_hmin5), 0)
  expect_identical(apexes(tops$treetops_d25), c(0, 5.2))
  expect_identical(apexes(tops$treetops_d15), c(0, 2, 5.2))
  expect_identical(tt_nesting_problems(tops), character())
  expect_identical(names(tops$treetops), c("x", "y", "z"))
  expect_identical(tops$treetops$z, 12)
  # A broken nesting is named.
  bad <- tops; bad$treetops_d25 <- bad$treetops_d25[bad$treetops_d25$x > 1, ]
  expect_match(tt_nesting_problems(bad), "1 of 1 tops of treetops are not tops of treetops_d25")
})

test_that("an empty result is no detection, with the reason; other errors propagate", {
  m <- synth_markers()
  t <- fin(m, 5, 20)
  expect_identical(nrow(t), 0L)
  expect_match(attr(t, "note"), "no kept marker at or above 20 m")
  # One marker: no pair within the distance, where the package keeps none.
  t <- fin(m[1, ], 5, 2)
  expect_identical(nrow(t), 0L)
  expect_match(attr(t, "note"), "no two markers within 5 m")
  t <- fin(m[0, ], 5, 2)
  expect_identical(attr(t, "note"), "no marker")
  # Markers without a height are left out and counted.
  mm <- m; mm$Z[9] <- NA
  t <- fin(mm, 1.5, 2)
  expect_identical(attr(t, "n_no_z"), 1L)
  expect_identical(attr(t, "note"), "")
  # An error where the result is not empty is a failure.
  expect_error(tt_finalize(m, CRS, 5, 2, fun = function(s, d, h) stop("boom")), "boom")
  expect_error(tt_finalize(m, CRS, 5, 2, fun = function(s, d, h) { s$Z <- NA_real_; s }), "not finite")
})

test_that("the package check accepts only the pinned installation", {
  good <- list(dir = "/lib/TREETOPS", version = "0.1.0", commit = TT_COMMIT, source_sha256 = TT_SOURCE_SHA256,
               removed_line = "usethis::use_pipe()", installed_sha256 = "x")
  expect_identical(tt_check_installed(good), TT_SOURCE_SHA256)
  expect_error(tt_check_installed(NULL), "needs the TREETOPS package")
  bad <- good; bad$source_sha256 <- "abc"
  expect_error(tt_check_installed(bad), "source_sha256 abc, expected 1e6c8cc2")
  bad <- good; bad$commit <- NULL
  expect_error(tt_check_installed(bad), "commit absent")
  bad <- good; bad$version <- "0.2.0"
  expect_error(tt_check_installed(bad), "install_treetops.sh")
})

test_that("GNU time's report and a child's end are read", {
  f <- tempfile(); on.exit(unlink(f))
  writeLines(c("\tCommand exited with non-zero status 124", "\tElapsed (wall clock) time (h:mm:ss or m:ss): 1:02:03.50",
               "\tMaximum resident set size (kbytes): 2167248", "\tExit status: 124"), f)
  tm <- tt_parse_time(f)
  expect_equal(tm$peak_mb, 2167248 / 1024)
  expect_equal(tm$elapsed_s, 3723.5)
  expect_identical(tm$exit, 124L)
  expect_true(is.na(tm$signal))
  writeLines(c("\tCommand terminated by signal 9", "\tElapsed (wall clock) time (h:mm:ss or m:ss): 0:03.00"), f)
  expect_identical(tt_parse_time(f)$signal, 9L)
  expect_true(is.na(tt_parse_time(tempfile())$peak_mb))
  expect_identical(tt_classify(0, 10, ""), "ok")
  expect_identical(tt_classify(124, 3600, ""), "time")
  expect_identical(tt_classify(137, 3631, "", 3600), "time")
  expect_identical(tt_classify(137, 12, ""), "error")
  expect_identical(tt_classify(1, 3, "Error: cannot allocate vector of size 4.5 Gb"), "memory")
  expect_identical(tt_classify(134, 3, c("x", "terminate called after throwing an instance of 'std::bad_alloc'")),
                   "memory")
  expect_identical(tt_classify(1, 3, "Error in foo(): bar"), "error")
})

test_that("markers become a plain table and the raster round-trips with its layer named Z", {
  s <- sf::st_as_sf(synth_markers()[c("x", "y", "Z_level", "marker")], coords = c("x", "y"), crs = 32610)
  s$Z <- synth_markers()$Z; s$treeID <- synth_markers()$treeID
  m <- tt_markers_frame(s)
  expect_identical(names(m), TT_MARKER_COLS)
  expect_equal(m[c("x", "y", "Z")], synth_markers()[c("x", "y", "Z")])
  expect_identical(nrow(tt_markers_frame(NULL)), 0L)
  expect_error(tt_markers_frame(s[c("Z_level", "marker")]), "lack Z, treeID")
  r <- terra::rast(nrows = 4, ncols = 5, xmin = 0, xmax = 2.5, ymin = 0, ymax = 2, crs = "EPSG:32610")
  terra::values(r) <- c(NA, runif(19, 0, 30)); names(r) <- "chm"
  f <- tempfile(fileext = ".tif"); on.exit(unlink(f), add = TRUE)
  tt_write_chm(r, f)
  b <- tt_read_chm(f)
  expect_identical(names(b), "Z")
  vb <- terra::values(b, mat = FALSE); vr <- terra::values(r, mat = FALSE)
  expect_identical(is.na(vb), is.na(vr))
  expect_identical(vb[!is.na(vb)], vr[!is.na(vr)])
  expect_identical(as.vector(terra::ext(b)), as.vector(terra::ext(r)))
  expect_identical(tt_res(7.99), 0.5)
  expect_identical(tt_res(8), 0.25)
  expect_error(tt_res(NA), "first-return density")
})

test_that("the package itself runs in a child process and keeps nested tops", {
  testthat::skip_if_not_installed("TREETOPS")
  testthat::skip_if(inherits(try(tt_require(), silent = TRUE), "try-error"), "TREETOPS is not the pinned install")
  # Three cones on a 0.5 m raster, up to 9 m.
  r <- terra::rast(nrows = 40, ncols = 40, xmin = 500000, xmax = 500020, ymin = 4100000, ymax = 4100020,
                   crs = "EPSG:32611")
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  cone <- function(x0, y0, h, rad) pmax(0, h * (1 - sqrt((xy[, 1] - x0)^2 + (xy[, 2] - y0)^2) / rad))
  terra::values(r) <- pmax(cone(500005, 4100005, 9, 4), cone(500013, 4100006, 7, 3.5), cone(500010, 4100015, 8, 4))
  dir <- tempfile("ttchild"); dir.create(dir); on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  chm <- file.path(dir, "chm.tif"); tt_write_chm(r, chm)
  cl <- tt_run_child(chm, file.path(dir, "markers.rds"), dir, time_limit = 600,
                     child = normalizePath(file.path("..", "..", "scripts", "treetops_child.R")))
  expect_identical(cl$status, "ok")
  expect_identical(cl$source_sha256, TT_SOURCE_SHA256)
  expect_true(nrow(cl$markers) > 0 && is.finite(cl$peak_mb) && cl$secs >= 0)
  tops <- lapply(setNames(nm = TT_CONFIGS$arm), function(a) {
    cf <- TT_CONFIGS[TT_CONFIGS$arm == a, ]
    tt_finalize(cl$markers, cl$crs, cf$distance, cf$min_h)
  })
  expect_identical(tt_nesting_problems(tops), character())
  expect_true(nrow(tops$treetops_d15) >= 3)
  # The package and its replay keep the same tops.
  for (a in TT_CONFIGS$arm) {
    cf <- TT_CONFIGS[TT_CONFIGS$arm == a, ]
    expect_identical(tt_apex_key(tops[[a]]),
                     tt_apex_key(tt_finalize(cl$markers, cl$crs, cf$distance, cf$min_h, fun = replay_finalize)))
  }
})
