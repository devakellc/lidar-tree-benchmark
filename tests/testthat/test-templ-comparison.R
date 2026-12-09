# Unit tests for the TEMPL crown-mask comparison's inputs, reference bundles
# and method adapters (scripts/templ_comparison_lib.R; Amendment 1 of
# docs/templ-crown-audit-protocol.md): ground and heights on a synthetic cloud,
# the input round trip with src_index (order restored exactly, coordinates,
# the coordinate system, refusal to overwrite, rlas's compact sequences),
# sealed roots, restoring labels to source rows and refusing every mismatch,
# the read-back of each driver's export schema, the three CPU arms run end to
# end through their own detector functions, the reference rows and tree roles,
# the scorer's inputs for every variant, the GPU commands and the scorer's
# bundle in the shared scorer's arguments and through the shared scorer
# (scripts/mask_score_lib.R) for every variant, its instance filter, the
# declared contrast through the shared paired comparison, the reading of the one declared contrast,
# the hardened GPU commands, SegmentAnyTree's parity record, host memory, the
# shared lock, peak memory, and the parity helpers. Synthetic data only;
# nothing here reads the release or runs a GPU.
suppressMessages({ library(lidR); library(data.table) })
source(file.path("..", "..", "scripts", "templ_comparison_lib.R"), local = TRUE)

# A small forest: three cones over a sloping ground, every row a first
# return, classes 0, and one registered extra attribute standing for the
# release's nine.
tc_cloud <- function(seed = 7) {
  set.seed(seed)
  cone <- function(cx, cy, h, r, n) {
    z <- h * (1 - sqrt(runif(n))); rr <- r * (1 - z / h) * sqrt(runif(n)); a <- runif(n, 0, 2 * pi)
    data.frame(X = cx + rr * cos(a), Y = cy + rr * sin(a), Z = z)
  }
  g <- expand.grid(X = seq(0, 30, 0.5), Y = seq(0, 30, 0.5)); g$Z <- 0
  df <- rbind(g, cone(10, 10, 18, 4, 1500), cone(22, 12, 14, 3.5, 1200), cone(15, 22, 12, 3, 1000))
  df$Z <- df$Z + 0.1 * df$X                                  # slope
  df$X <- 497000 + df$X + 0.0000123; df$Y <- 4476000 + df$Y + 0.0000456; df$Z <- 180 + df$Z
  df$Classification <- 0L; df$ReturnNumber <- 1L; df$NumberOfReturns <- 1L
  df$Intensity <- 20L; df$gpstime <- seq_len(nrow(df)) / 10
  las <- suppressWarnings(suppressMessages(LAS(df)))
  las <- add_lasattribute(las, runif(nrow(df)), "Amplitude", "a release extra")
  las
}

# A normalised input with src_index registered, written to a temporary file.
tc_input <- function(dir, n_drop = 0L) {
  g <- tcmp_ground(tc_cloud())
  las <- g$normalized
  if (n_drop) las <- filter_poi(las, !(src_index %in% seq_len(n_drop)))
  f <- file.path(dir, "input.las")
  tcmp_write_las(tcmp_register(las), f)
  list(path = f, n = nrow(g$raw@data), index = as.integer(las@data$src_index))
}

# An output written as a driver would: the input's rows with fields added.
tc_output <- function(input, path, fields, transform = identity) {
  b <- readLAS(input)
  for (nm in names(fields)) {
    v <- fields[[nm]](nrow(b@data))
    if (nm %in% c("PointSourceID", "UserData")) b@data[[nm]] <- as.integer(v) else
      b <- add_lasattribute(b, as.integer(v) + 0L, nm, nm)
  }
  b <- transform(b)
  writeLAS(b, path)
  path
}

## ---- ground, heights and inputs ---------------------------------------------------------------
test_that("ground and heights follow the declared filter on a 1 mm copy", {
  las <- tc_cloud()
  g <- tcmp_ground(las)
  n <- nrow(las@data)
  expect_identical(g$dropped_extras, "Amplitude")
  expect_false("Amplitude" %in% names(g$raw@data))
  expect_identical(g$raw@data$src_index, seq_len(n))
  expect_true(all(g$raw@data$Classification %in% c(0L, 2L)))
  expect_gt(g$n_ground, 0.8 * 61^2)
  expect_length(g$hag, n)
  expect_lt(stats::median(abs(g$hag[seq_len(61^2)])), 0.05)
  expect_lte(g$max_move_m, sqrt(3) * 0.0005 + 1e-9)
  expect_equal(nrow(g$normalized@data), n - g$n_tin_dropped - g$n_range_dropped)
  expect_true(all(g$normalized@data$Z >= -1 & g$normalized@data$Z < 80))
  expect_identical(templ_ground_args(TCMP_GROUND_VARIANT)$csf, list(sloop_smooth = TRUE))
  las2 <- las; las2@data$Classification[1] <- 2L
  expect_error(tcmp_ground(las2), "already holds class 2")
})

test_that("an input round trip keeps every row, its src_index and the coordinate system", {
  d <- withr::local_tempdir()
  las <- tc_cloud(); n <- nrow(las@data)
  xyz <- data.frame(X = las@data$X, Y = las@data$Y, Z = las@data$Z)
  g <- tcmp_ground(las)
  f <- file.path(d, "raw.las")
  tcmp_write_las(tcmp_register(g$raw), f)
  ck <- tcmp_check_input(f, seq_len(n), xyz)
  expect_true(ck$ok); expect_lte(ck$max_coord_error, 0.0005 + 1e-9)
  b <- readLAS(f)
  expect_identical(b@data$src_index, seq_len(n))
  expect_identical(tcmp_extra_names(b), "src_index")
  expect_error(tcmp_write_las(tcmp_register(g$raw), f), "refusing to overwrite")
  # the checks refuse a wrong order, a moved row and an unexpected attribute
  expect_false(tcmp_check_input(f, rev(seq_len(n)), xyz)$ok)
  moved <- xyz; moved$Z[5] <- moved$Z[5] + 0.01
  expect_match(tcmp_check_input(f, seq_len(n), moved)$problems, "off", all = FALSE)
  f2 <- file.path(d, "extra.las")
  writeLAS(add_lasattribute(tcmp_register(g$raw), rep(1L, n), "tree", "a label"), f2)
  expect_match(tcmp_check_input(f2, seq_len(n), xyz)$problems, "extra attributes",
               all = FALSE)
  # the normalised input: heights within half the grid, rows by src_index
  fn <- file.path(d, "normalized.las")
  tcmp_write_las(tcmp_register(g$normalized), fn)
  k <- g$normalized@data$src_index
  expect_true(tcmp_check_input(fn, k, data.frame(X = xyz$X[k], Y = xyz$Y[k], Z = g$hag[k]))$ok)
})

test_that("a compact src_index sequence is materialised before it is written", {
  d <- withr::local_tempdir()
  g <- tcmp_ground(tc_cloud())
  las <- g$raw; n <- nrow(las@data)
  las@data$src_index <- seq_len(n)                 # an ALTREP compact sequence
  f <- file.path(d, "raw.las")
  expect_silent(tcmp_write_las(tcmp_register(las), f))
  expect_identical(readLAS(f)@data$src_index, seq_len(n))
})

## ---- sealed roots ----------------------------------------------------------------------------
test_that("a sealed root is written once and any change to it is found", {
  d <- withr::local_tempdir()
  dir.create(file.path(d, "4D06"))
  writeLines("a", file.path(d, "4D06", "x.txt")); writeLines("b", file.path(d, "y.txt"))
  m <- tcmp_seal(d)
  expect_identical(m$file, c("4D06/x.txt", "y.txt"))
  expect_error(tcmp_seal(d), "already sealed")
  expect_silent(tcmp_check_root(d))
  writeLines("c", file.path(d, "y.txt"))
  expect_error(tcmp_check_root(d), "differs from the manifest")
  expect_silent(tcmp_check_root(d, "4D06/x.txt"))
  writeLines("b", file.path(d, "y.txt")); writeLines("z", file.path(d, "z.txt"))
  expect_error(tcmp_check_root(d), "not in the manifest")
  expect_error(tcmp_check_root(file.path(d, "4D06")), "not sealed")
})

## ---- restoring labels to source rows ---------------------------------------------------------
test_that("labels are restored to the released rows exactly, and every mismatch is refused", {
  ix <- c(3L, 1L, 5L, 2L, 4L); lb <- c(30L, 10L, 0L, 20L, 40L)
  expect_identical(tcmp_restore(ix, lb, 5L), c(10L, 20L, 30L, 40L, 0L))
  expect_identical(tcmp_restore(c(3L, 1L), c(7L, 9L), 3L, absent = 2L), c(9L, 0L, 7L))
  expect_error(tcmp_restore(c(1L, 2L), c(1L, 1L), 3L), "missing from the output")
  expect_error(tcmp_restore(c(1L, 1L, 2L), c(1L, 1L, 1L), 2L), "repeats")
  expect_error(tcmp_restore(c(1L, 4L), c(1L, 1L), 3L), "no valid src_index")
  expect_error(tcmp_restore(c(1L, NA), c(1L, 1L), 2L), "no valid src_index")
  expect_error(tcmp_restore(c(1L, 2L, 3L), c(1L, 1L, 1L), 3L, absent = 2L), "did not hold")
  expect_error(tcmp_restore(1:2, c(1, -1), 2L), "whole numbers")
  expect_error(tcmp_restore(1:2, c(1, 1.5), 2L), "whole numbers")
  expect_error(tcmp_restore(1:2, 1L, 2L), "differ in length")
})

test_that("ForestFormer3D and ForestMamba exports are read back by their row field", {
  d <- withr::local_tempdir()
  inp <- tc_input(d)
  m <- length(inp$index)
  lab <- function(n) rep_len(c(0L, 1L, 2L, 3L), n)
  ok <- tc_output(inp$path, file.path(d, "ok.laz"),
                  list(PointSourceID = lab, UserData = function(n) integer(n),
                       ff3d_row = function(n) seq_len(n) - 1L))
  for (meth in c("forestformer3d", "forestmamba")) {
    rb <- tcmp_read_output(meth, ok, inp$path, inp$n)
    want <- integer(inp$n); want[inp$index] <- lab(m)
    expect_identical(rb$pred, want)
    expect_identical(rb$n_instances, 3L)
    expect_identical(rb$n_absent, inp$n - m)
  }
  shuffled <- tc_output(inp$path, file.path(d, "shuffled.laz"),
                        list(PointSourceID = lab, UserData = function(n) integer(n),
                             ff3d_row = function(n) rev(seq_len(n) - 1L)))
  expect_error(tcmp_read_output("forestformer3d", shuffled, inp$path, inp$n), "not the input rows")
  block <- tc_output(inp$path, file.path(d, "block.laz"),
                     list(PointSourceID = lab, UserData = function(n) rep(1L, n),
                          ff3d_row = function(n) seq_len(n) - 1L))
  expect_error(tcmp_read_output("forestformer3d", block, inp$path, inp$n), "single block")
  moved <- tc_output(inp$path, file.path(d, "moved.laz"),
                     list(PointSourceID = lab, UserData = function(n) integer(n),
                          ff3d_row = function(n) seq_len(n) - 1L),
                     transform = function(b) { b@data$X[1] <- b@data$X[1] + 0.01; b })
  expect_error(tcmp_read_output("forestformer3d", moved, inp$path, inp$n), "moved")
  short <- tc_output(inp$path, file.path(d, "short.laz"),
                     list(PointSourceID = lab, UserData = function(n) integer(n),
                          ff3d_row = function(n) seq_len(n) - 1L),
                     transform = function(b) filter_poi(b, src_index != inp$index[1]))
  expect_error(tcmp_read_output("forestformer3d", short, inp$path, inp$n), "rows for")
  expect_error(tcmp_read_output("forestformer3d", file.path(d, "none.laz"), inp$path, inp$n),
               "no output")
})

test_that("the SegmentAnyTree and TreeisoNet exports are read back by src_index", {
  d <- withr::local_tempdir()
  inp <- tc_input(d, n_drop = 5L)
  lab <- function(n) rep_len(c(0L, 4L, 9L), n)
  sat <- tc_output(inp$path, file.path(d, "sat.laz"),
                   list(pred_instance = lab, sat_row = function(n) seq_len(n) - 1L))
  rb <- tcmp_read_output("segmentanytree", sat, inp$path, inp$n)
  expect_identical(rb$pred[inp$index], lab(length(inp$index)))
  expect_true(all(rb$pred[setdiff(seq_len(inp$n), inp$index)] == 0L))
  tin <- tc_output(inp$path, file.path(d, "tin.las"), list(tree_pred = lab))
  expect_identical(tcmp_read_output("treeisonet", tin, inp$path, inp$n)$pred, rb$pred)
  nolabel <- tc_output(inp$path, file.path(d, "nolabel.las"), list(other = lab))
  expect_error(tcmp_read_output("treeisonet", nolabel, inp$path, inp$n), "no tree_pred")
})

test_that("a reordered output without a row field is restored by src_index; a lost index is refused", {
  d <- withr::local_tempdir()
  inp <- tc_input(d)
  b <- readLAS(inp$path)
  lab <- as.integer(b@data$src_index %% 7L)
  b <- add_lasattribute(b, lab, "treeID", "treeID")
  perm <- b; perm@data <- perm@data[rev(seq_len(nrow(perm@data)))]
  writeLAS(perm, file.path(d, "perm.laz"))
  rb <- tcmp_read_output("li2012", file.path(d, "perm.laz"), inp$path, inp$n)
  want <- integer(inp$n); want[b@data$src_index] <- lab
  expect_identical(rb$pred, want)
  lost <- remove_lasattribute(b, "src_index")
  writeLAS(lost, file.path(d, "lost.laz"))
  expect_error(tcmp_read_output("li2012", file.path(d, "lost.laz"), inp$path, inp$n), "lost src_index")
})

## ---- the CPU arms, end to end ---------------------------------------------------------------
test_that("Li 2012, ptrees and AMS3D run through their arms' functions and map back to every row", {
  d <- withr::local_tempdir()
  inp <- tc_input(d)
  for (meth in c("li2012", "ptrees", "ams3d")) {
    o <- file.path(d, paste0(meth, ".laz"))
    suppressMessages(tcmp_run_cpu(meth, inp$path, o))
    rb <- tcmp_read_output(meth, o, inp$path, inp$n)
    expect_length(rb$pred, inp$n)
    expect_gte(rb$n_instances, 1L)
    expect_identical(rb$n_rows, length(inp$index))
    expect_true(all(rb$pred >= 0L))
    expect_error(tcmp_run_cpu(meth, inp$path, o), "refusing to overwrite")
  }
  expect_error(tcmp_cpu_detector("forestformer3d"), "not a CPU method")
  expect_error(tcmp_run_cpu("li2012", inp$path, file.path(d, "x.laz"),
                            detector = function(las, inst_path) NULL), "crash signal")
})

## ---- reference rows, tree roles and the scorer's inputs ---------------------------------------
tc_map <- function() {
  # rows 1-8: 1-2 tree 1, 3 trees 1 and 2, 4-5 tree 2, 6 tree 9 (rooted
  # outside), 7-8 unlabelled
  rows <- data.table(row = 1:8, gid = 1:8, n_claims = c(1L, 1L, 2L, 1L, 1L, 1L, 0L, 0L),
                     tree = c(1L, 1L, NA, 2L, 2L, 9L, NA, NA))
  points <- data.table(tree = c(1L, 1L, 1L, 2L, 2L, 2L, 9L), i = c(1:3, 1:3, 1L),
                       status = "exact", gid = c(1L, 2L, 3L, 3L, 4L, 5L, 6L), dist = 0,
                       second = NA_real_)
  list(rows = rows, points = points, n_dup_rows = 0L)
}
tc_field <- function() data.frame(plot = "4D99", tree = c(1L, 2L, 9L, 12L),
                                  dbh_cm = c(20, 45, 30, 15), species = c("WHO", "SNS", "BLO", "SUM"),
                                  E = c(100, 105, 120, 101), N = c(100, 100, 100, 100),
                                  stringsAsFactors = FALSE)

test_that("tree roles: scored in the core, ignored outside, classes and the inner circle", {
  tt <- tcmp_tree_table(tc_field(), c(1L, 2L, 9L), list(x = 100, y = 100))
  expect_identical(tt$tree, c(1L, 2L, 9L))                 # tree 12 has no airborne label
  expect_identical(tt$status, c("scored", "scored", "ignored"))
  expect_identical(tt$class, c("live", "snag", "live"))
  expect_identical(tt$dbh_class, c("dbh_lt25", "dbh_ge40", "dbh_25_40"))
  expect_identical(tt$inner, c(TRUE, TRUE, FALSE))
  expect_identical(tcmp_tree_table(tc_field(), 2L, list(x = 89, y = 100))$status, "scored")
  expect_identical(tcmp_tree_table(tc_field(), 2L, list(x = 88.99, y = 100))$status, "ignored")
  expect_error(tcmp_tree_table(tc_field(), c(1L, 77L), list(x = 100, y = 100)), "without a field row")
})

# The shared scorer of this branch, with the functions it needs.
TC_SC <- new.env()
sys.source(file.path("..", "..", "scripts", "model_bench_lib.R"), envir = TC_SC)
sys.source(file.path("..", "..", "scripts", "mask_score_lib.R"), envir = TC_SC)
TC_ARGS <- c("pred", "ref", "scored", "ignored", "excluded", "unlabelled", "classes", "gate",
             "share", "z", "min_points", "min_extent")

test_that("reference rows and every scorer variant carry exactly the scorer's arguments", {
  tt <- tcmp_tree_table(tc_field(), c(1L, 2L, 9L), list(x = 100, y = 100))
  hag <- c(5, 1.5, 6, 7, 8, 9, 3, NA)
  rr <- tcmp_reference_rows(tc_map(), hag, tt)
  expect_identical(rr$tree, c(1L, 1L, NA, 2L, 2L, 9L, NA, NA))
  expect_identical(rr$ambiguous, c(FALSE, FALSE, TRUE, rep(FALSE, 5)))
  expect_identical(rr$below, c(FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE))
  pred <- c(1L, 1L, 2L, 2L, 0L, NA, 3L, 3L)
  p <- tcmp_scorer_inputs(rr, tt, pred, z = 0:7)
  expect_identical(names(p), TC_ARGS)
  expect_true(all(names(p) %in% names(formals(TC_SC$mask_score_plot))))
  expect_identical(attr(p, "variant"), "primary"); expect_identical(attr(p, "class_by"), "class")
  expect_identical(p$pred, c(1L, 1L, 2L, 2L, NA, NA, 3L, 3L))   # the scorer filters
  expect_identical(c(p$min_points, p$min_extent), c(40, 1.5))
  expect_identical(p$z, as.numeric(0:7))
  expect_identical(p$scored, c(1L, 2L)); expect_identical(p$ignored, 9L)
  expect_identical(p$excluded, c(FALSE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, TRUE))
  expect_identical(p$unlabelled, "drop"); expect_identical(p$gate, 0.5)
  expect_identical(p$share, 0.5)
  expect_identical(p$classes, data.frame(tree_id = c(1L, 2L), class = c("live", "snag"),
                                         stringsAsFactors = FALSE))
  pd <- tcmp_scorer_inputs(rr, tt, pred, z = 0:7, class_by = "dbh_class")
  expect_identical(pd$classes$class, c("dbh_lt25", "dbh_ge40"))
  nf <- tcmp_scorer_inputs(rr, tt, pred, variant = "no_filter")
  expect_identical(c(nf$min_points, nf$min_extent), c(0L, 0)); expect_null(nf$z)
  expect_error(tcmp_scorer_inputs(rr, tt, pred), "elevations")
  expect_error(tcmp_scorer_inputs(rr, tt, pred, z = c(0:6, NA)), "finite")
  expect_identical(tcmp_scorer_inputs(rr, tt, pred, z = 0:7, variant = "rows_all")$excluded,
                   rr$ambiguous)
  expect_identical(tcmp_scorer_inputs(rr, tt, pred, z = 0:7, variant = "keep_unlabelled")$unlabelled,
                   "keep")
  tt2 <- tt; tt2$inner[2] <- FALSE
  i12 <- tcmp_scorer_inputs(rr, tt2, pred, z = 0:7, variant = "inner12")
  expect_identical(i12$scored, 1L); expect_identical(i12$ignored, c(2L, 9L))
  expect_identical(i12$classes$tree_id, 1L)
  expect_error(tcmp_scorer_inputs(rr, tt, pred[-1], variant = "no_filter"), "labels for")
  expect_error(tcmp_scorer_inputs(rr, tt, replace(pred, 1, -2L), variant = "no_filter"),
               "whole numbers")
  expect_error(tcmp_scorer_inputs(rr, tt, pred, variant = "bogus"))
  expect_error(tcmp_reference_rows(tc_map(), hag, tt[tt$tree != 9L, ]), "not in the tree table")
  expect_error(tcmp_reference_rows(tc_map(), hag[-1], tt), "every row")
})

test_that("the bundle passes into the shared scorer unchanged, for every variant and class", {
  tt <- tcmp_tree_table(tc_field(), c(1L, 2L, 9L), list(x = 100, y = 100))
  rr <- tcmp_reference_rows(tc_map(), c(5, 1.5, 6, 7, 8, 9, 3, NA), tt)
  oracle_pred <- ifelse(is.na(rr$tree), 0L, rr$tree)
  for (v in TCMP_VARIANTS) for (cb in c("class", "dbh_class")) {
    b <- tcmp_scorer_inputs(rr, tt, oracle_pred, z = 0:7, variant = v, class_by = cb)
    s <- do.call(TC_SC$mask_score_plot, b)
    expect_s3_class(s$row, "data.frame")
    expect_equal(s$row$filter_min_points, if (v == "no_filter") 0 else 40)
    expect_identical(sort(unique(s$per_class$class)), sort(unique(b$classes$class)))
    expect_true(is.list(s$splits))
  }
  # with the filter off the reference partition scores perfectly; with it on,
  # these tiny instances are all filtered and nothing is matched
  s0 <- do.call(TC_SC$mask_score_plot, tcmp_scorer_inputs(rr, tt, oracle_pred, variant = "no_filter"))
  expect_equal(s0$row$coverage, 1); expect_equal(s0$row$TP, s0$row$n_scored)
  expect_identical(s0$row$n_pred_filtered, 0L)
  s1 <- do.call(TC_SC$mask_score_plot, tcmp_scorer_inputs(rr, tt, oracle_pred, z = 0:7))
  expect_equal(s1$row$TP, 0); expect_equal(s1$row$F1, 0)
  expect_gt(s1$row$n_pred_filtered, 0)
  none <- do.call(TC_SC$mask_score_plot, tcmp_scorer_inputs(rr, tt, integer(8), variant = "no_filter"))
  expect_equal(none$row$TP, 0); expect_equal(none$row$coverage, 0)
  # a scored tree whose rows are all excluded stays in the denominators
  tt3 <- tt; rr3 <- data.table::copy(rr); rr3$below[rr3$tree %in% 2L] <- TRUE
  s3 <- do.call(TC_SC$mask_score_plot, tcmp_scorer_inputs(rr3, tt3, oracle_pred,
                                                          variant = "no_filter"))
  expect_identical(s3$row$n_scored_absent, 1L); expect_equal(s3$row$FN, 1)
})

test_that("the instance filter keeps instances of 40 rows and 1.5 m of elevation, before exclusion", {
  n <- 40 + 39 + 45 + 6
  tt <- data.frame(tree = 1L, status = "scored", class = "live", dbh_cm = 20,
                   dbh_class = "dbh_lt25", dist_centre = 1, inner = TRUE)
  rr <- data.table(src_index = seq_len(n), n_claims = 1L, tree = 1L, hag = 5,
                   ambiguous = FALSE, below = c(rep(TRUE, 20), rep(FALSE, n - 20)))
  pred <- c(rep(1L, 40), rep(2L, 39), rep(3L, 45), rep(0L, 6))
  z <- c(seq(0, 1.5, length.out = 40), seq(0, 5, length.out = 39), seq(0, 1.49, length.out = 45),
         rep(0, 6))
  s <- do.call(TC_SC$mask_score_plot, tcmp_scorer_inputs(rr, tt, pred, z = z))
  # instance 1 is kept although 20 of its 40 rows are excluded: judged before exclusion
  expect_identical(s$row$n_pred_filtered, 2L)
  expect_identical(s$predictions$pred_id, 1L)
})

test_that("the declared contrast runs through the shared paired comparison", {
  sc <- TC_SC
  mk <- function(method, cov) {
    do.call(rbind, lapply(seq_along(TCMP_PLOTS), function(i) {
      tt <- tcmp_tree_table(tc_field(), c(1L, 2L, 9L), list(x = 100, y = 100))
      rr <- tcmp_reference_rows(tc_map(), c(5, 1.5, 6, 7, 8, 9, 3, NA), tt)
      pred <- if (cov[i]) ifelse(is.na(rr$tree), 0L, rr$tree) else integer(8)
      r <- do.call(sc$mask_score_plot, tcmp_scorer_inputs(rr, tt, pred, variant = "no_filter"))$row
      cbind(data.frame(method = method, plot = TCMP_PLOTS[i], variant = "primary"), r)
    }))
  }
  rows <- rbind(mk("forestformer3d", rep(TRUE, 8)), mk("segmentanytree", rep(FALSE, 8)),
                mk("li2012", rep(TRUE, 8)))
  ct <- tcmp_contrast(rows, parity = TRUE, paired = sc$mask_paired)
  expect_identical(ct$paired$summary$n_plots, 8L)
  expect_identical(ct$paired$summary$B, 1000L); expect_identical(ct$paired$summary$seed, 20261208L)
  expect_identical(ct$reading$reading, "differ")
  expect_identical(tcmp_contrast(rows, parity = FALSE, paired = sc$mask_paired)$reading$reading,
                   "not read")
  few <- rows[!(rows$method == "segmentanytree" & rows$plot %in% TCMP_PLOTS[1:3]), ]
  expect_match(tcmp_contrast(few, parity = TRUE, paired = sc$mask_paired)$reading$reason,
               "5 common plots")
  seven <- rows[!(rows$method == "segmentanytree" & rows$plot == TCMP_PLOTS[8]), ]
  ct7 <- tcmp_contrast(seven, parity = TRUE, paired = sc$mask_paired)
  expect_identical(ct7$paired$summary$n_plots, 7L); expect_identical(ct7$reading$reading, "differ")
})

test_that("the scorer's bundle reads the sealed roots and the run's labels", {
  out <- withr::local_tempdir()
  tt <- tcmp_tree_table(tc_field(), c(1L, 2L, 9L), list(x = 100, y = 100))
  rr <- tcmp_reference_rows(tc_map(), c(5, 1.5, 6, 7, 8, 9, 3, NA), tt)
  dir.create(file.path(out, "reference", "4D99"), recursive = TRUE)
  fwrite(rr, file.path(out, "reference", "4D99", "rows.csv.gz"))
  utils::write.csv(tt, file.path(out, "reference", "4D99", "trees.csv"), row.names = FALSE)
  tcmp_seal(file.path(out, "reference"))
  dir.create(file.path(out, "inputs", "4D99"), recursive = TRUE)
  raw <- suppressWarnings(suppressMessages(LAS(data.frame(X = 1:8 + 0.5, Y = 1:8 + 0.25, Z = c(0, 1, 2, 3,
                                                                                         4, 5, 6, 7)))))
  raw@data$src_index <- 1:8
  tcmp_write_las(tcmp_register(raw), file.path(out, "inputs", "4D99", "raw.las"))
  tcmp_seal(file.path(out, "inputs"))
  dir.create(file.path(out, "runs", "li2012", "4D99"), recursive = TRUE)
  fwrite(data.table(src_index = 1:8, label = c(1L, 1L, 2L, 2L, 0L, 0L, 3L, 3L)),
         file.path(out, "runs", "li2012", "4D99", "pred.csv.gz"))
  b <- tcmp_bundle(out, "4D99", "li2012")
  expect_identical(names(b), TC_ARGS)
  expect_identical(b$z, c(0, 1, 2, 3, 4, 5, 6, 7))   # the raw input's elevations
  expect_identical(b$pred, c(1L, 1L, 2L, 2L, NA, NA, 3L, 3L))
  expect_s3_class(do.call(TC_SC$mask_score_plot, b)$row, "data.frame")
  b0 <- tcmp_bundle(out, "4D99", "li2012", variant = "no_filter", class_by = "dbh_class")
  expect_null(b0$z)
  expect_identical(b0$ref, rr$tree); expect_identical(b0$classes$class, c("dbh_lt25", "dbh_ge40"))
  fwrite(data.table(src_index = c(2:8, 1L), label = 0L),
         file.path(out, "runs", "li2012", "4D99", "pred.csv.gz"))
  expect_error(tcmp_bundle(out, "4D99", "li2012"), "in order")
  utils::write.csv(tt[1, ], file.path(out, "reference", "4D99", "trees.csv"), row.names = FALSE)
  expect_error(tcmp_bundle(out, "4D99", "li2012"), "differs from the manifest")
})

test_that("the one declared contrast is read by its rule, and only with SegmentAnyTree's parity", {
  sm <- function(lo, hi, pooled, n) data.frame(lo = lo, hi = hi, pooled_diff = pooled, n_plots = n)
  d8 <- c(0.1, 0.2, 0.05, 0.1, 0.3, 0.1, 0.02, -0.01)
  expect_identical(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 8), d8, TRUE)$reading, "differ")
  expect_identical(tcmp_contrast_reading(sm(-0.01, 0.2, 0.1, 8), d8, TRUE)$reading,
                   "not separated")
  d8b <- replace(d8, 1, -0.1)                          # six of eight agree
  expect_identical(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 8), d8b, TRUE)$reading,
                   "not separated")
  d6 <- d8[1:6]
  expect_identical(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 6), d6, TRUE)$reading, "differ")
  expect_identical(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 7), c(d6, -0.01), TRUE)$reading,
                   "not separated")                     # seven plots: all must agree
  expect_identical(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 5), d8[1:5], TRUE)$reading,
                   "not read")
  expect_match(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 8), d8, FALSE)$reason, "parity")
  expect_identical(tcmp_contrast_reading(sm(-0.3, -0.01, -0.1, 8), -d8, TRUE)$reading, "differ")
  expect_error(tcmp_contrast_reading(sm(0.01, 0.2, 0.1, 8), d6, TRUE), "do not match")
  expect_identical(unname(TCMP_CONTRAST), c("forestformer3d", "segmentanytree"))
  expect_identical(c(TCMP_CONTRAST_MEASURE, TCMP_B, TCMP_SEED), c("coverage", "1000", "20261208"))
})

## ---- GPU commands ----------------------------------------------------------------------------
test_that("the GPU commands are the shared mask_docker's: read-only code, a user, a cap, no host IPC", {
  cfg <- tcmp_config("/repo", store = "/store")
  run <- "/job/templ_comparison/runs/x/4D06"
  inp <- file.path(run, "input", "raw.las"); od <- file.path(run, "output")
  outp <- file.path(od, "output.laz")
  vols <- function(a) a[which(a == "-v") + 1L]
  sat <- tcmp_command("segmentanytree", inp, outp, cfg, user = "1000:1000")
  expect_identical(sat$program, "docker")
  expect_identical(c(sat$program, sat$args),
                   mask_docker(cfg$sat_image, c("python3", "/repo/gpu/run_fgiemit_segmentanytree.py",
                                                inp, outp),
                               ro = c(file.path(run, "input"), "/repo/gpu"), rw = od,
                               user = "1000:1000", cidfile = file.path(od, "container_1.cid")))
  expect_true(all(c("--memory", "16g", "--shm-size", "8g", "--user", "1000:1000",
                    "PYTHONDONTWRITEBYTECODE=1", "HOME=/tmp") %in% sat$args))
  expect_false("--ipc=host" %in% sat$args)
  expect_identical(sat$args[match("--network", sat$args) + 1L], "none")
  expect_true(all(c(paste0(file.path(run, "input"), ":", file.path(run, "input"), ":ro"),
                    "/repo/gpu:/repo/gpu:ro", paste0(od, ":", od)) %in% vols(sat$args)))
  expect_identical(sat$cidfile, file.path(od, "container_1.cid"))
  expect_identical(tcmp_command("segmentanytree", inp, outp, cfg, user = "1:1",
                                attempt = 2L)$cidfile, file.path(od, "container_2.cid"))
  ws <- file.path(od, "model_1")
  ff <- tcmp_command("forestformer3d", inp, outp, cfg, work = ws, user = "1000:1000")
  expect_true(all(c("ff3d-sm120", "--memory", "PYTHONDONTWRITEBYTECODE=1") %in% ff$args))
  ro <- sub(":.*$", "", vols(ff$args)[endsWith(vols(ff$args), ":ro")])
  expect_true(all(c(dirname(cfg$ff3d_ckpt), dirname(cfg$ff3d_entry), file.path(run, "input")) %in% ro))
  rw <- vols(ff$args)[!endsWith(vols(ff$args), ":ro")]
  expect_identical(rw, paste0(od, ":", od))                       # the only writable mount
  expect_identical(tail(ff$args, 6), c(inp, outp, cfg$ff3d_ckpt, ws, cfg$ff3d_patch,
                                       cfg$ff3d_driver))
  expect_error(tcmp_command("forestformer3d", inp, outp, cfg, user = "1:1"), "workspace")
  expect_error(tcmp_command("forestformer3d", inp, outp, cfg, work = file.path(run, "model_1"),
                            user = "1:1"), "output folder")
  fm <- tcmp_command("forestmamba", inp, outp, cfg, work = ws, user = "1000:1000")
  expect_identical(tail(fm$args, 1), "0")
  expect_true(all(c("forestmamba-sm120", "--user", "--memory") %in% fm$args))
  expect_true(paste0(dirname(cfg$fm_ckpt), ":", dirname(cfg$fm_ckpt), ":ro") %in% vols(fm$args))
  tin <- tcmp_command("treeisonet", file.path(run, "input", "normalized.las"),
                      file.path(od, "output.las"), cfg)
  expect_identical(tin$program, "env")
  expect_identical(tin$args[1:7], c("PYTHONDONTWRITEBYTECODE=1", "bash", cfg$watchdog, "4194304",
                                    tin$peak_file, "--", cfg$tin_venv))
  expect_identical(tin$peak_file, file.path(od, "output.las.peak_kib"))
  expect_false(any(grepl("ulimit|prlimit|--memory", tin$args)))  # no address-space limit
  expect_identical(tail(tin$args, 4), c("0", "0.22", "2", file.path(od, "output.las")))
  expect_identical(tin$timeout, 900)
  for (cmd in list(sat, ff, fm, tin))
    expect_false(any(grepl("/reference", cmd$args, fixed = TRUE)))
  expect_error(tcmp_command("segmentanytree", inp, file.path(run, "input", "o.laz"), cfg,
                            user = "1:1"), "separate folders")
  expect_error(tcmp_command("li2012", inp, outp, cfg), "runs in R")
  expect_error(tcmp_command("bogus", inp, outp, cfg), "unknown method")
})

# Stand-ins for the shared records, in the shapes sat_parity_lib.R writes.
tc_parity <- function(image = "sha256:rebuilt") {
  ok <- data.frame(rows_new = 10, rows_stored = 10, coordinates_identical = TRUE, n_a = 3,
                   n_b = 3, matched = 3, matched_share = 1, point_share = 1, identical = TRUE)
  list(image_id = image, pass = TRUE, checkpoint_sha256 = SAT_PARITY$checkpoint_sha256, a = TRUE,
       b_run1 = ok, b_run2 = ok,
       c = data.frame(rows_new = 10, one_label_per_row = TRUE, n_a = 3, n_b = 3, matched = 3,
                      matched_share = 1, point_share = 1, identical = TRUE))
}
tc_plumb <- function(image = "sha256:rebuilt")
  list(image_id = image, study = "templ", cell = "SJER_046", rows = 10, one_label_per_row = TRUE,
       compared_rows = 8, repeated_rows_rowexact = 2, repeated_rows_merged = 2,
       unmatched_rows = 0, identical = TRUE, pass = TRUE)
tc_smoke <- function() list(image_id = TCMP_PINS$forestformer3d$image_id, cell = "SJER_046",
                            one_label_per_row = TRUE, pass = TRUE, n_a = 132, n_b = 134,
                            matched = 125, matched_share = 0.92)

test_that("SegmentAnyTree needs the shared parity record and this study's plumbing record", {
  cfg <- tcmp_config("/repo", store = "/store")
  img <- function(image) "sha256:rebuilt"
  env <- function(...) tcmp_environment("segmentanytree", cfg, image_id = img, ...)
  expect_true(env(parity = tc_parity(), plumbing = tc_plumb())$ok)
  # the same shapes after a round trip through JSON, as the runner reads them
  f <- tempfile(fileext = ".json")
  jsonlite::write_json(tc_parity(), f, auto_unbox = TRUE, digits = NA)
  expect_true(env(parity = jsonlite::read_json(f, simplifyVector = TRUE), plumbing = tc_plumb())$ok)
  expect_identical(env()$problems, c("no parity record", "no plumbing record"))
  expect_identical(env(parity = tc_parity())$problems, "no plumbing record")
  bad <- tc_parity(); bad$b_run2$identical <- FALSE
  expect_match(env(parity = bad, plumbing = tc_plumb())$problems, "every check")
  c1 <- tc_parity(); c1$c$one_label_per_row <- FALSE
  expect_match(env(parity = c1, plumbing = tc_plumb())$problems, "every check")
  np <- tc_parity(); np$pass <- FALSE
  expect_true("the parity record does not pass" %in% env(parity = np, plumbing = tc_plumb())$problems)
  expect_match(env(parity = tc_parity("sha256:older"), plumbing = tc_plumb())$problems,
               "another image")
  ck <- tc_parity(); ck$checkpoint_sha256 <- "00"
  expect_match(env(parity = ck, plumbing = tc_plumb())$problems, "checkpoint")
  pf <- tc_plumb(); pf$identical <- FALSE; pf$pass <- FALSE
  expect_match(env(parity = tc_parity(), plumbing = pf)$problems, "did not pass")
  expect_match(env(parity = tc_parity(), plumbing = tc_plumb("sha256:x"))$problems,
               "plumbing record names another image")
  hs <- tc_plumb(); hs$study <- "hainan"
  expect_match(env(parity = tc_parity(), plumbing = hs)$problems, "another study")
  expect_identical(TCMP_PINS$segmentanytree$checkpoint, SAT_PARITY$checkpoint_sha256)
})

test_that("ForestFormer3D needs a smoke record that meets the declared rule", {
  expect_identical(tcmp_smoke_problems(tc_smoke()), character())
  expect_identical(tcmp_smoke_problems(NULL), "no smoke-run record")
  for (bad in list(within(tc_smoke(), matched_share <- 0.79), within(tc_smoke(), n_a <- 120),
                   within(tc_smoke(), one_label_per_row <- FALSE),
                   within(tc_smoke(), image_id <- "sha256:other"), within(tc_smoke(), pass <- FALSE)))
    expect_identical(tcmp_smoke_problems(bad), "the smoke run did not pass with the pinned image")
  expect_identical(tcmp_smoke_problems(within(tc_smoke(), n_a <- 147)), character())  # 9.7%
  expect_identical(c(SAT_PARITY$ff3d_min_matched_share, SAT_PARITY$ff3d_max_count_change),
                   c(0.80, 0.10))
})

test_that("the plumbing run stages the cell as the plots are and passes through the shared rule", {
  d <- withr::local_tempdir()
  set.seed(5)
  xy <- round(cbind(runif(60, 0, 20), runif(60, 0, 20)), 2)
  df <- data.frame(X = 256000 + xy[, 1], Y = 4110000 + xy[, 2], Z = round(100 + runif(60, 0, 15), 2),
                   Classification = 1L, ReturnNumber = 1L, NumberOfReturns = 1L,
                   ScanAngleRank = 0L, R = 1L, G = 1L, B = 1L)
  df[2, c("X", "Y", "Z")] <- df[1, c("X", "Y", "Z")]          # one repeated coordinate
  clip <- file.path(d, "clip.laz")
  writeLAS(suppressWarnings(suppressMessages(LAS(df))), clip)
  input <- file.path(d, "plumbing", "input", "raw.las")
  n <- tcmp_plumbing_stage(clip, input)
  expect_identical(n, 60L)
  h <- readLASheader(input)
  expect_identical(c(h@PHB[["Version Minor"]], h@PHB[["Point Data Format ID"]]), c(4L, 6L))
  od <- file.path(d, "plumbing", "run")
  fake <- file.path(d, "fake.laz")
  stand <- file.path(d, "docker")                  # a stand-in: copies the fake output into place
  writeLines(c("#!/usr/bin/env bash", sprintf('cp "%s" "${@: -1}"', fake)), stand)
  Sys.chmod(stand, "0755")
  cm <- tcmp_plumbing_command("sha256:rebuilt", input, od, "/repo/gpu", "1:1", docker = stand)
  a <- cm$plumbing$argv
  expect_true(all(c("sha256:rebuilt", "/repo/gpu/run_fgiemit_segmentanytree.py", "--user", "1:1",
                    "16g", "8g") %in% a))
  expect_false("--ipc=host" %in% a)
  expect_true(paste0(dirname(input), ":", dirname(input), ":ro") %in% a)
  expect_true(paste0(od, ":", od) %in% a)
  # a stand-in output as the row-exact driver writes it, and part (b)'s merged output
  b <- readLAS(input)
  lab <- rep(c(1L, 2L, 3L, 0L), length.out = n)
  b <- add_lasattribute(b, lab + 0L, "pred_instance", "pred_instance")
  b <- add_lasattribute(b, seq_len(n) - 1L + 0L, "sat_row", "sat_row")
  writeLAS(b, fake)
  m <- readLAS(input); m@data <- m@data[rev(seq_len(n))]
  m <- add_lasattribute(m, (c(0L, 7L, 8L, 9L)[lab + 1L])[rev(seq_len(n))] + 0L, "PredInstance",
                        "PredInstance")
  merged <- file.path(d, "b_run1", "merged.las"); dir.create(dirname(merged)); writeLAS(m, merged)
  rc <- parity_run(cm, file.path(d, "locks", "mask.lock"), min_gb = 0, owner = "templ plumbing",
                   gpu_idle_mib = Inf)
  expect_identical(rc$plumbing$status, "ok")
  rec <- file.path(d, "sat_plumbing.json")
  r <- tcmp_plumbing_evaluate(cm$plumbing$output, merged, n, "sha256:rebuilt", rec)
  expect_true(r$pass); expect_identical(r$study, "templ")
  expect_identical(r$compared_rows, 58L); expect_identical(r$repeated_rows_rowexact, 2L)
  expect_identical(tcmp_plumbing_problems(jsonlite::read_json(rec, simplifyVector = TRUE),
                                          "sha256:rebuilt"), character())
  expect_error(tcmp_plumbing_evaluate(cm$plumbing$output, merged, n, "sha256:rebuilt", rec),
               "exists")
})

test_that("memory is read from the kernel, the shared lock is exclusive, and peaks are read", {
  d <- withr::local_tempdir()
  writeLines(c("MemTotal:       65525012 kB", "MemAvailable:   20971520 kB"),
             file.path(d, "meminfo"))
  expect_equal(tcmp_mem_available_gib(file.path(d, "meminfo")), 20)
  expect_gt(tcmp_mem_available_gib(), 0)
  lk <- file.path(d, "locks", "mask.lock")
  tcmp_lock(lk, "first")
  expect_error(tcmp_lock(lk, "second"), "held by first")
  tcmp_unlock(lk)
  expect_silent(tcmp_lock(lk, "third")); tcmp_unlock(lk)
  expect_identical(tcmp_lock_path(),
                   "/home/alex/projects/lidar_tree_benchmarks/work/locks/mask-comparison.lock")
  expect_identical(tcmp_lock_path(), mask_lock_path(TCMP_ROOT))
  tcmp_lock(lk, "held")
  expect_error(tcmp_lock_wait(lk, "waiter", wait_s = 2, poll_s = 1), "held by held")
  tcmp_unlock(lk)
  expect_lt(tcmp_lock_wait(lk, "free", wait_s = 2, poll_s = 1), 1); tcmp_unlock(lk)
  expect_type(tcmp_peak_reset(), "logical")
  expect_gt(tcmp_peak_rss_kib(), 0)
})

test_that("the parity cell can be staged as the plots are, and partitions compare up to renumbering", {
  d <- withr::local_tempdir()
  df <- data.frame(X = 256000 + c(0.01, 0.02, 0.03, 0.04), Y = 4110000 + c(0.01, 0.02, 0.03, 0.04),
                   Z = c(100.01, 100.02, 100.03, 100.04), Classification = c(2L, 1L, 1L, 1L),
                   ReturnNumber = 1L, NumberOfReturns = 1L, ScanAngleRank = -3L,
                   R = 1L, G = 2L, B = 3L)
  las <- suppressWarnings(suppressMessages(LAS(df)))
  las <- add_lasattribute(las, c(1, 2, 3, 4), "RangeErr", "an extra")
  st <- tcmp_stage_like_plots(las, 32611L)
  expect_identical(c(st@header@PHB[["Version Minor"]], st@header@PHB[["Point Data Format ID"]]),
                   c(4L, 6L))
  f <- file.path(d, "staged.las")
  tcmp_write_las(st, f)
  ck <- tcmp_check_input(f, 1:4, data.frame(X = df$X, Y = df$Y, Z = df$Z), epsg = 32611L)
  expect_true(ck$ok)
  expect_identical(readLAS(f)@data$Classification, c(2L, 1L, 1L, 1L))
  a <- data.frame(X = c(1, 2, 3, 4, 4), Y = 0, Z = 0, label = c(1L, 1L, 2L, 0L, 5L))
  b <- data.frame(X = c(1, 2, 3, 4), Y = 0, Z = 0, label = c(7L, 7L, 9L, 0L))
  r <- tcmp_partition_identity(a, b)
  expect_true(r$identical_up_to_renumbering); expect_false(r$identical_numbers)
  expect_identical(c(r$compared, r$repeated_a, r$only_b), c(3L, 2L, 1L))
  b2 <- b; b2$label[2] <- 9L
  r2 <- tcmp_partition_identity(a, b2)
  expect_false(r2$identical_up_to_renumbering); expect_identical(r2$disagree, 1L)
  b3 <- b; b3$label[1:2] <- 0L
  expect_false(tcmp_partition_identity(a, b3)$identical_up_to_renumbering)  # 0 stays 0
  expect_true(tcmp_partition_identity(transform(a, row = seq_len(5)), transform(a, row = seq_len(5)),
                                      key = "row")$identical_numbers)
})

test_that("model files come from the store checkout, and the environment is checked against its pins", {
  cfg <- tcmp_config("/repo", store = "/store")
  expect_true(startsWith(cfg$ff3d_ckpt, "/store/gpu/store/"))
  expect_true(startsWith(cfg$tin_venv, "/store/gpu/.venv/"))
  expect_true(startsWith(cfg$ff3d_entry, "/repo/gpu/"))
  d <- withr::local_tempdir()
  for (k in c("ff3d_repo", "ff3d_entry", "ff3d_patch", "ff3d_driver")) {
    cfg[[k]] <- file.path(d, k); writeLines(k, cfg[[k]])
  }
  cfg$ff3d_ckpt <- file.path(d, "ckpt"); writeLines("not the checkpoint", cfg$ff3d_ckpt)
  pinned <- function(image) TCMP_PINS$forestformer3d$image_id
  e <- tcmp_environment("forestformer3d", cfg, image_id = pinned, smoke = tc_smoke())
  expect_false(e$ok); expect_identical(e$problems, "ff3d_ckpt differs from its pin")
  e1 <- tcmp_environment("forestformer3d", cfg, image_id = pinned)
  expect_true("no smoke-run record" %in% e1$problems)
  e5 <- tcmp_environment("forestformer3d", cfg, image_id = pinned,
                         smoke = within(tc_smoke(), pass <- FALSE))
  expect_true("the smoke run did not pass with the pinned image" %in% e5$problems)
  e2 <- tcmp_environment("forestformer3d", cfg, image_id = function(image) "sha256:other")
  expect_true("image ff3d-sm120 is not the one the benchmark ran" %in% e2$problems)
  e3 <- tcmp_environment("segmentanytree", cfg, image_id = function(image) NA_character_)
  expect_true("image sat-sm120-test is not on the machine" %in% e3$problems)
  e4 <- tcmp_environment("segmentanytree", cfg, image_id = function(image) "sha256:rebuilt")
  expect_identical(e4$problems, c("no parity record", "no plumbing record"))
  expect_true(tcmp_environment("li2012", cfg)$ok)
  expect_true(all(c("tin_loc is missing", "tin_venv is missing") %in%
                    tcmp_environment("treeisonet", cfg)$problems))
})

test_that("the memory watchdog records the peak and stops a command below its floor", {
  d <- withr::local_tempdir()
  wd <- file.path("..", "..", "scripts", "templ_memory_watchdog.sh")
  pk <- file.path(d, "peak")
  st <- system2("bash", c(wd, "0", pk, "--", "true"), stdout = FALSE, stderr = FALSE)
  expect_identical(st, 0L)
  expect_gt(tcmp_read_peak(pk), 0)
  expect_false(file.exists(paste0(pk, ".stopped")))
  st <- system2("bash", c(wd, "999999999999", pk, "--", "sleep", "30"), stdout = FALSE,
                stderr = FALSE)
  expect_identical(st, 137L)
  expect_true(file.exists(paste0(pk, ".stopped")))
  expect_gt(tcmp_read_peak(pk), 0)                 # the last number, after the signal line
  expect_identical(system2("bash", c(wd, "x", pk, "--", "true"), stdout = FALSE,
                           stderr = FALSE), 2L)
  expect_identical(tcmp_read_peak(file.path(d, "none")), NA_real_)
  writeLines(c("Command terminated by signal 15", "1988"), file.path(d, "p2"))
  expect_identical(tcmp_read_peak(file.path(d, "p2")), 1988)
  expect_identical(c(TCMP_TIN_PEAK_EST_GIB, TCMP_TIN_FLOOR_GIB), c(3, 4))
})

test_that("the runner takes the lock, passes the gate and writes a receipt for a CPU method", {
  out <- withr::local_tempdir()
  dir.create(file.path(out, "inputs", "4D06"), recursive = TRUE)
  g <- tcmp_ground(tc_cloud())
  n <- nrow(g$raw@data)
  tcmp_write_las(tcmp_register(g$normalized), file.path(out, "inputs", "4D06", "normalized.las"))
  jsonlite::write_json(list(rows = n), file.path(out, "inputs", "4D06", "input.json"),
                       auto_unbox = TRUE)
  tcmp_seal(file.path(out, "inputs"))
  R <- new.env()
  suppressMessages(sys.source(file.path("..", "..", "scripts", "run_templ_comparison.R"), envir = R))
  lock <- file.path(out, "locks", "mask-comparison.lock")
  rb <- suppressMessages(R$run_plot("li2012", "4D06", out, tcmp_config(), lock))
  expect_false(dir.exists(lock))                                  # released
  rc <- jsonlite::read_json(file.path(out, "runs", "li2012", "4D06", "receipt.json"))
  expect_identical(rc$status, "ok")
  expect_identical(length(rc$attempts), 1L)
  expect_identical(rc$attempts[[1]]$status, "ok")
  expect_true(rc$attempts[[1]]$peak_rss_kib > 0)
  expect_true(rc$attempts[[1]]$lock_wait_s >= 0)
  pr <- fread(file.path(out, "runs", "li2012", "4D06", "pred.csv.gz"))
  expect_identical(pr$src_index, seq_len(n)); expect_identical(pr$label, rb$pred)
  expect_error(R$run_plot("li2012", "4D06", out, tcmp_config(), lock), "run once")
  # a method that fails is recorded, not re-run, and the lock is released
  R$tcmp_run_cpu <- function(...) stop("synthetic failure")
  expect_error(R$run_plot("ptrees", "4D06", out, tcmp_config(), lock), "failed on 4D06")
  rf <- jsonlite::read_json(file.path(out, "runs", "ptrees", "4D06", "receipt.json"))
  expect_identical(rf$status, "failed"); expect_identical(length(rf$attempts), 1L)
  expect_false(dir.exists(lock))
})

test_that("the runner runs a GPU method through the shared runner and records its peaks", {
  out <- withr::local_tempdir()
  dir.create(file.path(out, "inputs", "4D06"), recursive = TRUE)
  g <- tcmp_ground(tc_cloud())
  n <- nrow(g$raw@data)
  raw <- file.path(out, "inputs", "4D06", "raw.las")
  tcmp_write_las(tcmp_register(g$raw), raw)
  jsonlite::write_json(list(rows = n), file.path(out, "inputs", "4D06", "input.json"),
                       auto_unbox = TRUE)
  tcmp_seal(file.path(out, "inputs"))
  # what the row-exact driver writes: the input's rows with its labels and row counter
  b <- readLAS(raw)
  b <- add_lasattribute(b, rep_len(c(0L, 5L, 6L), n) + 0L, "pred_instance", "pred_instance")
  b <- add_lasattribute(b, seq_len(n) - 1L + 0L, "sat_row", "sat_row")
  fake <- file.path(out, "fake.laz"); writeLAS(b, fake)
  stand <- file.path(out, "docker")
  writeLines(c("#!/usr/bin/env bash", sprintf('cp "%s" "${@: -1}"', fake)), stand)
  Sys.chmod(stand, "0755")
  R <- new.env()
  suppressMessages(sys.source(file.path("..", "..", "scripts", "run_templ_comparison.R"), envir = R))
  cfg <- tcmp_config(); cfg$docker <- stand; cfg$gpu_idle_mib <- Inf; cfg$sat_image <- "sha256:x"
  lock <- file.path(out, "locks", "mask-comparison.lock")
  rb <- suppressMessages(R$run_plot("segmentanytree", "4D06", out, cfg, lock))
  expect_false(dir.exists(lock))
  rc <- jsonlite::read_json(file.path(out, "runs", "segmentanytree", "4D06", "receipt.json"))
  expect_identical(rc$status, "ok"); expect_identical(rc$attempts[[1]]$status, "ok")
  expect_true("--cidfile" %in% unlist(rc$attempts[[1]]$args))
  expect_true(is.numeric(rc$attempts[[1]]$peak_rss_mib))
  expect_identical(rb$n_instances, 2L)
  pr <- fread(file.path(out, "runs", "segmentanytree", "4D06", "pred.csv.gz"))
  expect_identical(pr$label, rep_len(c(0L, 5L, 6L), n))
})

test_that("a failed GPU attempt is re-run only for a fault of the machine or environment", {
  out <- withr::local_tempdir()
  g <- tcmp_ground(tc_cloud())
  n <- nrow(g$raw@data)
  for (p in c("4D06", "4D07")) {
    dir.create(file.path(out, "inputs", p), recursive = TRUE)
    tcmp_write_las(tcmp_register(g$raw), file.path(out, "inputs", p, "raw.las"))
    jsonlite::write_json(list(rows = n), file.path(out, "inputs", p, "input.json"),
                         auto_unbox = TRUE)
  }
  tcmp_seal(file.path(out, "inputs"))
  stand <- file.path(out, "docker")
  R <- new.env()
  suppressMessages(sys.source(file.path("..", "..", "scripts", "run_templ_comparison.R"), envir = R))
  cfg <- tcmp_config(); cfg$docker <- stand; cfg$gpu_idle_mib <- Inf; cfg$sat_image <- "sha256:x"
  lock <- file.path(out, "locks", "mask-comparison.lock")
  receipt <- function(p) jsonlite::read_json(file.path(out, "runs", "segmentanytree", p,
                                                       "receipt.json"))
  # the method's own error (exit 1): one attempt, recorded, not re-run
  writeLines(c("#!/usr/bin/env bash", "exit 1"), stand); Sys.chmod(stand, "0755")
  expect_error(suppressMessages(R$run_plot("segmentanytree", "4D06", out, cfg, lock)),
               "failed on 4D06")
  rc <- receipt("4D06")
  expect_identical(length(rc$attempts), 1L)
  expect_identical(rc$attempts[[1]]$exit, 1L)
  expect_false(dir.exists(lock))
  # a container that does not start (exit 125): re-run once, then recorded
  writeLines(c("#!/usr/bin/env bash", "exit 125"), stand)
  expect_error(suppressMessages(R$run_plot("segmentanytree", "4D07", out, cfg, lock)),
               "failed on 4D07")
  rc <- receipt("4D07")
  expect_identical(length(rc$attempts), 2L)
  expect_match(rc$attempts[[1]]$retry_reason, "did not start")
  expect_false(dir.exists(lock))
})

test_that("the retry rule names only faults of the machine or environment", {
  a <- function(...) list(...)
  expect_identical(tcmp_retry_reason(a(status = "ok", exit = 0L), "docker"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 1L), "docker"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 1L), "python"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 1L), "r"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 137L), "r"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "not run: memory"), "docker"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "stopped: time", exit = 137L), "docker"),
                   NA_character_)
  for (e in 125:127)
    expect_match(tcmp_retry_reason(a(status = "failed", exit = e), "docker"), "did not start")
  expect_match(tcmp_retry_reason(a(status = "failed", exit = 127L), "python"), "process")
  expect_match(tcmp_retry_reason(a(status = "failed", exit = 137L), "docker"), "memory cap")
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 137L), "python"), NA_character_)
  est <- TCMP_TIN_PEAK_EST_GIB * 1024^2
  expect_match(tcmp_retry_reason(a(status = "failed", exit = 137L, stopped_by_watchdog = TRUE,
                                   peak_rss_kib = est), "python"), "watchdog")
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 137L, stopped_by_watchdog = TRUE,
                                       peak_rss_kib = est + 1), "python"), NA_character_)
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 137L, stopped_by_watchdog = TRUE,
                                       peak_rss_kib = NA), "python"), NA_character_)
  expect_match(tcmp_retry_reason(a(status = "failed", exit = 1L), "docker", input_intact = FALSE),
               "staged input")
  expect_identical(tcmp_retry_reason(a(status = "failed", exit = 1L), "r", input_intact = FALSE),
                   NA_character_)
})

## ---- the score stage, end to end on a synthetic root ----------------------------------------
# Eight plots named as the admitted ones, each the same small cloud: trees 1
# and 2 scored (tree 2 a snag in 4D06, 45 cm in 4D07), tree 3 ignored, two rows
# claimed twice; Li 2012 and ForestFormer3D return the reference partition,
# SegmentAnyTree misses tree 2. Records, receipts and seals as the runs write them.
tc_score_root <- function(out, methods) {
  plots <- TCMP_PLOTS
  g <- tcmp_ground(tc_cloud())
  n <- nrow(g$raw@data)
  k <- c(3721L, 1500L, 1200L, 1000L)                    # ground, then the three cones
  tree <- c(rep(NA_integer_, k[1]), rep(1L, k[2]), rep(2L, k[3]), rep(3L, k[4]))
  amb <- seq_len(n) %in% (k[1] + 1:2)
  tree[amb] <- NA_integer_
  rr <- data.table(src_index = seq_len(n), n_claims = ifelse(amb, 2L, as.integer(!is.na(tree))),
                   tree = tree, hag = g$hag, ambiguous = amb, below = is.na(g$hag) | g$hag < 2)
  for (p in plots) {
    dir.create(file.path(out, "reference", p), recursive = TRUE)
    dir.create(file.path(out, "inputs", p), recursive = TRUE)
    fwrite(rr, file.path(out, "reference", p, "rows.csv.gz"))
    tt <- data.frame(tree = 1:3, status = c("scored", "scored", "ignored"),
                     class = c("live", if (p == "4D06") "snag" else "live", "live"),
                     dbh_cm = c(20, if (p == "4D07") 45 else 30, 30),
                     dbh_class = c("dbh_lt25", if (p == "4D07") "dbh_ge40" else "dbh_25_40",
                                   "dbh_25_40"),
                     dist_centre = c(5, 13, 20), inner = c(TRUE, FALSE, FALSE))
    utils::write.csv(tt, file.path(out, "reference", p, "trees.csv"), row.names = FALSE)
    tcmp_write_las(tcmp_register(g$raw), file.path(out, "inputs", p, "raw.las"))
    tcmp_write_las(tcmp_register(g$normalized), file.path(out, "inputs", p, "normalized.las"))
  }
  utils::write.csv(data.frame(plot = plots, rows = n, scored = 2L,
                              snags = as.integer(plots == "4D06"), ignored = 1L,
                              ambiguous_rows = 2L,
                              substrate_rows_primary = sum(!(rr$ambiguous | rr$below)),
                              map_matches_audit = TRUE, reference_matches_audit = TRUE,
                              counts_match_audit = TRUE, share_matches_audit = TRUE),
                   file.path(out, "reference", "reference.csv"), row.names = FALSE)
  utils::write.csv(data.frame(plot = plots, rows = n, rows_tin_dropped = g$n_tin_dropped,
                              rows_range_dropped = g$n_range_dropped),
                   file.path(out, "inputs", "inputs.csv"), row.names = FALSE)
  tcmp_seal(file.path(out, "reference")); tcmp_seal(file.path(out, "inputs"))
  full <- ifelse(is.na(rr$tree), 0L, rr$tree)
  for (m in methods) for (p in plots) {
    mi <- TCMP_METHODS[TCMP_METHODS$method == m, ]
    d <- file.path(out, "runs", m, p)
    dir.create(file.path(d, "input"), recursive = TRUE); dir.create(file.path(d, "output"))
    staged <- file.path(d, "input", paste0(mi$input, ".las"))
    file.copy(file.path(out, "inputs", p, paste0(mi$input, ".las")), staged)
    idx <- readLAS(staged)@data$src_index
    lab <- if (m == "segmentanytree") replace(full, full == 2L, 0L)[idx] else full[idx]
    rows0 <- function(n) seq_len(n) - 1L
    fields <- switch(m,
      li2012 = list(treeID = function(n) lab),
      segmentanytree = list(pred_instance = function(n) lab, sat_row = rows0),
      forestformer3d = list(PointSourceID = function(n) lab, UserData = function(n) integer(n),
                            ff3d_row = rows0))
    o <- tc_output(staged, file.path(d, "output", "output.laz"), fields)
    fwrite(data.table(src_index = seq_len(n), label = tcmp_read_output(m, o, staged, n)$pred),
           file.path(d, "pred.csv.gz"))
    rc <- list(method = m, plot = p, status = "ok", input_sha256 = tcmp_sha256(staged),
               output_sha256 = tcmp_sha256(o),
               attempts = list(list(attempt = 1L, status = "ok", method_seconds = 1.5,
                                    peak_rss_kib = 1000)))
    if (m == "segmentanytree") rc$image_id <- "sha256:test"
    jsonlite::write_json(rc, file.path(d, "receipt.json"), auto_unbox = TRUE, digits = NA)
  }
  jsonlite::write_json(list(pass = TRUE, image_id = "sha256:test",
                            checkpoint_sha256 = TCMP_PINS$segmentanytree$checkpoint, a = TRUE,
                            b_run1 = list(identical = TRUE), b_run2 = list(identical = TRUE),
                            c = list(identical = TRUE, one_label_per_row = TRUE)),
                       file.path(out, "parity.json"), auto_unbox = TRUE)
  jsonlite::write_json(list(study = "templ", pass = TRUE, one_label_per_row = TRUE,
                            identical = TRUE, image_id = "sha256:test"),
                       file.path(out, "plumbing.json"), auto_unbox = TRUE)
  list(expect = list(scored = stats::setNames(rep(2L, 8), plots), snags = 1L, ignored = 8L,
                     ambiguous = 16L, inner = 8L,
                     dbh = c(dbh_lt25 = 8L, dbh_25_40 = 7L, dbh_ge40 = 1L)))
}

test_that("the score stage checks everything, scores every variant and reads the contrast", {
  out <- withr::local_tempdir()
  meths <- c("li2012", "segmentanytree", "forestformer3d")
  fx <- tc_score_root(out, meths)
  S <- new.env()
  suppressMessages(sys.source(file.path("..", "..", "scripts", "score_templ_comparison.R"),
                              envir = S))
  run <- function(sub) suppressMessages(S$score_stage(
    out, file.path(out, sub), file.path(out, "parity.json"), file.path(out, "plumbing.json"),
    methods = meths, expect = fx$expect, B = 50L))
  res <- run("scores")
  sd <- file.path(out, "scores")
  for (f in c("checks.csv", "reference_checks.csv", "totals_checks.csv", "receipts.csv",
              "plot_rows.csv", "pooled.csv", "per_class.csv", "trees.csv", "predictions.csv.gz",
              "overlap_primary.csv.gz", "pairs.csv", "pairs_per_plot.csv",
              "contrast_sensitivities.csv", "contrast.json", "score.json"))
    expect_true(file.exists(file.path(sd, f)), info = f)
  ck <- fread(file.path(sd, "checks.csv"))
  expect_true(all(ck$pass)); expect_gt(nrow(ck), 60L)
  rows <- fread(file.path(sd, "plot_rows.csv"))
  expect_identical(nrow(rows), 3L * 5L * 8L)
  po <- fread(file.path(sd, "pooled.csv"))
  expect_identical(nrow(po), 3L * 6L)
  pp <- po[variant == "primary"]
  expect_equal(pp[method == "forestformer3d"]$coverage, 1)
  expect_equal(pp[method == "segmentanytree"]$recall, 0.5)
  expect_equal(pp[method == "segmentanytree"]$coverage, 0.5)
  expect_true(all(c("coverage_lo", "coverage_hi", "F1_all_lo", "PQ_all_hi") %in% names(po)))
  expect_identical(po[variant == "inner12"]$n_scored, rep(8L, 3))
  expect_identical(po[variant == "primary_without_4D06"]$n_plots, rep(7L, 3))
  pc <- fread(file.path(sd, "per_class.csv"))
  expect_identical(pc[method == "li2012" & class_by == "class"]$n, c(15L, 1L))
  pr <- fread(file.path(sd, "pairs.csv"))
  expect_identical(nrow(pr), 3L * 4L); expect_identical(sum(pr$declared), 1L)
  dc <- pr[declared == TRUE]
  expect_identical(c(dc$a, dc$b, dc$measure), c("forestformer3d", "segmentanytree", "coverage"))
  cj <- jsonlite::read_json(file.path(sd, "contrast.json"))
  expect_identical(cj$reading, "differ")
  expect_identical(res$contrast$reading$reading, "differ")
  tr <- fread(file.path(sd, "trees.csv"))
  expect_true(all(tr[method == "segmentanytree" & tree_id == 2L]$category == "missed"))
  # the stage is run once into a folder that does not exist
  expect_error(run("scores"), "scored once")
  # a changed prediction file stops the stage at its check, and the checks are kept
  p1 <- file.path(out, "runs", "li2012", "4D09", "pred.csv.gz")
  x <- fread(p1); x$label[x$label == 1L] <- 0L; fwrite(x, p1)
  expect_error(run("scores_2"), "check failed: output read back")
  ck2 <- fread(file.path(out, "scores_2", "checks.csv"))
  expect_false(all(ck2$pass))
})

test_that("the totals check finds a count that does not reconcile", {
  rows <- data.frame(method = "m", variant = "primary", plot = c("4D06", "4D07"),
                     n_scored = c(2L, 2L), n_points = c(10L, 12L), TP = c(1L, 2L),
                     FP = c(1L, 0L), FN = c(1L, 0L), left_out = c(0L, 1L),
                     matched_ignored = c(0L, 0L), n_pred_all = c(2L, 3L))
  expect <- data.frame(variant = "primary", plot = c("4D06", "4D07"), n_scored = 2L,
                       n_points = c(10L, 12L))
  ck <- tcmp_check_totals(rows, expect, list(primary = 4L))
  expect_true(all(ck$pass))
  rows$n_pred_all[2] <- 4L
  ck <- tcmp_check_totals(rows, expect, list(primary = 4L))
  expect_identical(ck$check[!ck$pass], "TP + FP + left out + matched ignored = predictions")
  expect_false(all(tcmp_check_totals(rows, expect, list(primary = 5L))$pass))
  expect_error(tcmp_check_totals(rows, expect[1, ], list(primary = 4L)), "no expected counts")
})
