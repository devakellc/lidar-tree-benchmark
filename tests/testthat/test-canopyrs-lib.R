# Unit tests for the CanopyRS imagery arm's pure helpers (scripts/canopyrs_lib.R):
# crop windows and shortfalls, tile geometry and clearance, skipped tiles,
# the pre-run checks, the box adapter and the diagnostics. Synthetic data only.
source(file.path("..", "..", "scripts", "sweep_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "canopyrs_lib.R"), local = TRUE)

ext_m <- function(...) {
  m <- rbind(...); colnames(m) <- c("xmin", "xmax", "ymin", "ymax"); m
}

test_that("windows snap outward to the 0.1 m grid and keep grid coordinates", {
  w <- cr_window(552099.63, 5068021.85)
  expect_equal(unname(w), c(551999.6, 552199.7, 5067921.8, 5068121.9), tolerance = 1e-9)
  w0 <- cr_window(300000, 4100000)
  expect_equal(unname(w0), c(299900, 300100, 4099900, 4100100), tolerance = 1e-9)
  expect_equal(unname(cr_scoring_window(100, 200, 20)), c(76, 124, 176, 224))
})

test_that("shortfall comes from the crop extent and zero-filled gaps from the mask", {
  w <- c(xmin = 0, xmax = 200, ymin = 0, ymax = 200)
  expect_equal(unname(cr_shortfall(c(xmin = 45.1, xmax = 200, ymin = 0, ymax = 200), w)),
               c(45.1, 0, 0, 0))
  expect_equal(unname(cr_shortfall(w, w)), c(0, 0, 0, 0))
  na <- matrix(FALSE, 20, 20); na[1:12, 1:4] <- TRUE        # a corner strip, rows from the top
  ze <- cr_zero_extent(na, c(xmin = 0, xmax = 2, ymin = 0, ymax = 2))
  expect_equal(unname(ze), c(0, 0.4, 0.8, 2), tolerance = 1e-9)
  expect_null(cr_zero_extent(matrix(FALSE, 3, 3), w))
})

test_that("a window is inside only when the tiles cover it", {
  tiles <- ext_m(c(0, 100, 0, 100), c(100, 200, 0, 100))
  expect_true(cr_inside(tiles, c(xmin = 50, xmax = 150, ymin = 10, ymax = 90)))
  expect_false(cr_inside(tiles, c(xmin = 50, xmax = 150, ymin = 10, ymax = 110)))
  expect_false(cr_inside(tiles[1, , drop = FALSE], c(xmin = 50, xmax = 150, ymin = 10, ymax = 90)))
  expect_equal(cr_tiles_hit(tiles, c(xmin = 120, xmax = 130, ymin = 0, ymax = 5)), 2L)
})

test_that("tile geometry follows the presets", {
  expect_equal(cr_resampled_px(2001, 0.045), 4447L)
  expect_equal(cr_resampled_px(2000, 0.06), 3334L)
  expect_equal(cr_tile_starts(4447, 1777, 0.75)[1:3], c(0L, 444L, 888L))
  expect_equal(length(cr_tile_starts(4447, 1777, 0.75)), 11L)
  expect_equal(length(cr_tile_starts(3334, 1333, 0.75)), 11L)
  # Rows stop once the rolling buffer has read the whole raster: the smoke
  # crop (2,000 px at 0.1 m) gave 11 columns and 8 rows for both presets.
  expect_equal(cr_tile_starts(4445, 1777, 0.75, "row"), seq.int(0L, 3108L, by = 444L))
  expect_equal(cr_tile_starts(3334, 1333, 0.75, "row"), seq.int(0L, 2331L, by = 333L))
  expect_equal(length(cr_tile_starts(4445, 1777, 0.75, "col")), 11L)
  expect_equal(cr_tile_starts(1500, 1333, 0.75, "row"), c(0L, 333L))
  expect_equal(cr_tile_starts(1000, 1333, 0.75, "row"), 0L)
  # The last row of tiles always reaches the south edge, by less than a step.
  for (n in 3000:3400) {
    r <- max(cr_tile_starts(n, 1333, 0.75, "row"))
    expect_true(r + 1333 >= n && r + 1333 < n + 333)
  }
})

test_that("clearance flags a padded tile whose kept area reaches the scoring window", {
  # A full 200 m crop and a tower window in its middle: clear by about 20 m.
  crop <- c(xmin = 0, xmax = 200, ymin = 0, ymax = 200)
  ok <- cr_clearance(crop, c(xmin = 76, xmax = 124, ymin = 76, ymax = 124), "multi")
  expect_gt(ok$clearance, 15)
  expect_equal(ok$tiles, 88L)
  expect_gte(ok$min_cover, 3)
  # A 90 m crop: all but the first tile reach past the edge, so the window is
  # not clear, and one tile of imagery covers it.
  short <- cr_clearance(c(xmin = 0, xmax = 90, ymin = 0, ymax = 90),
                        c(xmin = 21, xmax = 69, ymin = 21, ymax = 69), "selvabox")
  expect_lt(short$clearance, 0)
  expect_equal(short$min_cover, 1)
})

test_that("skipped tiles are found and checked against the scoring window", {
  crop <- c(xmin = 0, xmax = 200, ymin = 0, ymax = 200)
  sw <- c(xmin = 76, xmax = 124, ymin = 76, ymax = 124)
  nx <- cr_resampled_px(2000, 0.06)
  grid <- expand.grid(col = cr_tile_starts(nx, 1333, 0.75), row = cr_tile_starts(nx, 1333, 0.75, "row"))
  expect_equal(nrow(grid), 88)
  expect_equal(nrow(cr_skipped_tiles(crop, sw, "selvabox", grid)), 0)
  corner <- grid[!(grid$col == max(grid$col) & grid$row == max(grid$row)), ]
  sk <- cr_skipped_tiles(crop, sw, "selvabox", corner)
  expect_equal(nrow(sk), 1)
  expect_false(sk$overlaps_window)
  centre <- grid[!(grid$col == 1332 & grid$row == 1332), ]
  sk <- cr_skipped_tiles(crop, sw, "selvabox", centre)
  expect_true(sk$overlaps_window)
})

test_that("check 2 compares every pinned file and allows only the arm's own extras", {
  pinned <- c(a = "1", b = "2")
  expect_true(cr_code_check(pinned, c(a = "1", b = "2", own = "9"), own = "own")$ok)
  r <- cr_code_check(pinned, c(a = "1", b = "3", x = "4"), own = "own")
  expect_false(r$ok)
  expect_equal(r$changed, "b"); expect_equal(r$unexpected, "x")
  expect_equal(cr_code_check(pinned, c(a = "1"))$missing, "b")
  expect_true(cr_signature_check(c("t1|1|2", "t2|3|4"), c("t2|3|4", "t1|1|2"))$ok)
  expect_false(cr_signature_check(c("t1|1|2"), c("t1|1|3"))$ok)
})

test_that("the null comparison holds to the tolerance and sums per arm", {
  paper <- data.frame(site = "S", plot = c("p1", "p2"), detector = "deepforest",
                      n_ref = c(10, 5), n_det = c(12.005, 3.5), TP = c(4.1, 1.995), tp_core = c(3, 1))
  same <- paper; same$n_det <- same$n_det + 1e-9
  r <- cr_null_compare(same, paper)
  expect_true(r$ok)
  expect_equal(r$sums$n_det, 15.505, tolerance = 1e-9)
  off <- paper; off$TP[2] <- 2
  expect_false(cr_null_compare(off, paper)$ok)
  expect_false(cr_null_compare(paper[1, ], paper)$ok)          # a missing cell
})

test_that("reference counts must agree across arms and with the population", {
  rows <- data.frame(site = "S", plot = c("p1", "p1", "p2", "p2"), detector = c("a", "b", "a", "b"),
                     n_ref = c(10, 10, 6, 6), n_dominant = c(4, 4, 2, 2))
  pop <- c("S::p1" = 10L, "S::p2" = 6L)
  expect_true(cr_reference_check(rows, pop)$ok)
  rows$n_dominant[2] <- 5
  expect_equal(cr_reference_check(rows, pop)$differ_across_arms, "S::p1")
  rows$n_dominant[2] <- 4; rows$n_ref[3:4] <- 7
  expect_equal(cr_reference_check(rows, pop)$differ_from_population, "S::p2")
})

test_that("boxes are kept within the core half-width plus the radius", {
  b <- data.frame(x = c(100, 113.9, 114.1, 100), y = c(100, 100, 100, 85.9), score = 1, w_m = 2, h_m = 2)
  expect_equal(nrow(cr_plot_boxes(b, 100, 100, 10)), 2)
  expect_equal(nrow(cr_plot_boxes(b[0, ], 100, 100, 10)), 0)
})

test_that("the cap bound when a tile's lowest saved score clears the threshold", {
  cc <- cr_cap(c("t1", "t1", "t2", "t2"), c(0.9, 0.6, 0.9, 0.3), 0.5)
  expect_equal(cc$cap_bound, c(TRUE, FALSE))
  expect_equal(cc$boxes, c(2L, 2L))
  expect_equal(nrow(cr_cap(character(), numeric(), 0.5)), 0)
})

test_that("near-duplicate pairs and repeat pairing count as declared", {
  expect_equal(cr_near_pairs(c(0, 0.5, 3, 3.2), c(0, 0, 0, 0.9)), 2L)
  expect_equal(cr_near_pairs(c(0, 1), c(0, 0)), 0L)
  a <- data.frame(x = c(0, 10, 20), y = 0)
  b <- data.frame(x = c(0.2, 10.5, 40), y = 0)
  r <- cr_repeat_pairs(a, b)
  expect_equal(c(r$pairs, r$unpaired_1, r$unpaired_2), c(2, 1, 1))
  expect_equal(r$max_dist, 0.5)
})

test_that("plots without a successful pass-1 attempt are found", {
  att <- data.frame(plot = c("A", "B", "B", "C", "D"), pass = c(1, 1, 1, 2, 1),
                    status = c("ok", "failed", "ok", "ok", "failed"))
  expect_equal(cr_attempts_missing(att, c("A", "B", "C", "D")), c("C", "D"))
  expect_equal(cr_attempts_missing(att, c("A", "B")), character(0))
  expect_equal(cr_attempts_missing(att[0, ], c("A")), "A")
})

test_that("detector tiles must equal the tiles written, never nothing", {
  expect_true(cr_tiles_match(c("t1", "t1", "t2"), c("t1", "t2")))
  expect_false(cr_tiles_match(character(), character()))
  expect_false(cr_tiles_match(character(), c("t1")))
  expect_false(cr_tiles_match(c("t1", "t3"), c("t1", "t2")))
  expect_false(cr_tiles_match(c("t1"), c("t1", "t1")))
})

test_that("aggregator, detector and cached scores must agree", {
  expect_true(cr_scores_equal(c(0.5, 0.9), c(0.5, 0.9), c(0.5, 0.9)))
  expect_true(cr_scores_equal(numeric(), numeric(), numeric()))
  expect_false(cr_scores_equal(c(0.5, 0.9), c(0.5, 0.8), c(0.5, 0.9)))
  expect_false(cr_scores_equal(c(0.5, 0.9), c(0.5, 0.9), c(0.9, 0.5)))
  expect_false(cr_scores_equal(c(0.5), c(0.5, 0.9), c(0.5)))
  expect_false(cr_scores_equal(c(NA, 0.9), c(NA, 0.9), c(NA, 0.9)))
})

test_that("seam crossings use the core plus the matching radius", {
  expect_equal(cr_straddles_seam(c(500, 990, 500, 1500), c(500, 500, 1010, 1500), 20),
               c(FALSE, TRUE, TRUE, FALSE))
  expect_false(cr_straddles_seam(975, 500, 20))
  expect_true(cr_straddles_seam(977, 500, 20))
})

test_that("only primary contrasts carry a reading", {
  expect_equal(cr_reading(c("primary", "primary", "primary", "secondary 1"),
                          c(0.01, -0.3, -0.01, 0.07), c(0.03, -0.2, 0.02, 0.13)),
               c("higher", "lower", "no measurable difference", ""))
})

test_that("check 2's list of the arm's own files matches the arm's scripts", {
  on_disk <- list.files(file.path("..", "..", "scripts"), "canopyrs")
  expect_true(length(on_disk) >= 9)
  expect_setequal(CR_OWN_SCRIPTS, on_disk)
})
