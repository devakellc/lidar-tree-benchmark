source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "soap020_fire_check_lib.R"), local = TRUE)

# A synthetic 0.5 m RGB raster of a 200 m window around (1000, 5000): white
# ash south of northing 4974 (26 m south of the centre), green crowns north
# of it, and one bleached log, a one-pixel-wide bright line, at northing 5030.
synth_window <- function() {
  r <- terra::rast(xmin = 900, xmax = 1100, ymin = 4900, ymax = 5100, resolution = 0.5,
                   nlyrs = 3, crs = "EPSG:32611")
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  ash <- xy[, 2] < 4974
  log_px <- abs(xy[, 2] - 5030.25) < 0.01 & abs(xy[, 1] - 1000) <= 8
  R <- ifelse(ash, 220, 60); G <- ifelse(ash, 221, 120); B <- ifelse(ash, 224, 50)
  R[log_px] <- 205; G[log_px] <- 200; B[log_px] <- 196
  terra::values(r) <- cbind(R, G, B)
  r
}

test_that("pixel features and colour rules follow brightness and saturation", {
  f <- fc_features(c(220, 60, 160, 0), c(220, 120, 130, 0), c(220, 50, 100, 0))
  expect_equal(f$brightness, c(220, 230 / 3, 130, 0))
  expect_equal(f$chroma, c(0, 70, 60, 0))
  expect_equal(f$saturation, c(0, 70 / 120, 60 / 160, 0))
  # white ash; green crown; brown soil; mid grey below the brightness floor
  expect_identical(fc_ash(c(220, 60, 160, 120), c(220, 120, 130, 120), c(224, 50, 100, 120),
                          150, 0.06), c(TRUE, FALSE, FALSE, FALSE))
  # the looser rule takes the mid grey only when it is bright enough
  expect_identical(fc_ash(140, 140, 140, 130, 0.06), TRUE)
  # sunlit char passes; a bluish shadow is dark and neutral but not char;
  # a dark green crown is too chromatic for either
  R <- c(60, 50, 30); G <- c(60, 52, 70); B <- c(55, 60, 25)
  expect_identical(fc_char(R, G, B), c(TRUE, FALSE, FALSE))
  expect_identical(fc_char(R, G, B, not_blue = FALSE), c(TRUE, TRUE, FALSE))
  fl <- fc_flags(R, G, B)
  expect_identical(names(fl), c(FC_ASH_RULES$rule, "char", "dark_neutral"))
})

test_that("the fixed rules and thresholds are the declared ones", {
  expect_identical(FC_ASH_RULES$role[FC_ASH_RULES$rule == "ash"], "primary")
  expect_identical(unname(FC_BAND_THRESHOLDS), c(0.5, 0.3, 0.7))
  expect_identical(unname(FC_SQUARES_M), c(10, 20))
  expect_true(all(FC_REFERENCES$xmax - FC_REFERENCES$xmin > 0))
})

test_that("band profile, squares and rings measure a synthetic burn edge", {
  r <- synth_window()
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r))); v <- terra::values(r)
  fl <- fc_flags(v[, 1], v[, 2], v[, 3])
  prof <- fc_band_profile(xy[, 1], xy[, 2], fl, c(1000, 5000))
  expect_identical(nrow(prof), 100L)
  expect_true(all(prof$n_px == 80L * 4L))                 # 40 m x 2 m of 0.5 m pixels
  expect_true(all(prof$share_ash[prof$dn_hi <= -26] == 1))
  expect_true(all(prof$share_ash[prof$dn_lo >= -26 & prof$dn_lo != 30] == 0))
  # the log covers 16 m of one 0.5 m row in the 40 m strip: 32 of 320 pixels
  expect_equal(prof$share_ash[prof$dn_lo == 30], 32 / 320)
  d <- fc_passing_distance(prof, "share_ash", 0.5)
  expect_identical(d$direction, c("south", "north"))
  expect_equal(d$from_centre_m, c(26, NA))
  expect_equal(d$from_scored_edge_m, c(16, NA))
  expect_equal(d$from_base_edge_m, c(6, NA))
  expect_equal(c(d$band_dn_lo[1], d$band_dn_hi[1]), c(-28, -26))
  # the log passes only a threshold below its band share
  d2 <- fc_passing_distance(prof, "share_ash", 0.09)
  expect_equal(d2$from_centre_m, c(26, 30))
  reg <- fc_region_shares(xy[, 1], xy[, 2], fl, c(1000, 5000))
  expect_identical(reg$region[1:2], c("scored", "base"))
  expect_true(all(reg$share_ash[reg$region %in% c("scored", "base", "ring 0-10 m",
                                                   "ring 10-20 m")] == 0))
  expect_gt(reg$share_ash[reg$region == "ring 20-30 m"], 0)   # the arc 26 to 30 m south
  expect_identical(reg$n_px[1:2], c(40L * 40L, 80L * 80L))     # 20 m and 40 m of 0.5 m pixels
  expect_equal(reg$share_ash[reg$region == "ring 80-100 m"],
               mean(fl$ash[sqrt((xy[, 1] - 1000)^2 + (xy[, 2] - 5000)^2) >= 80 &
                             sqrt((xy[, 1] - 1000)^2 + (xy[, 2] - 5000)^2) < 100]))
})

test_that("strips match the band profile and the corner triangle is the declared one", {
  r <- synth_window()
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r))); v <- terra::values(r)
  fl <- fc_flags(v[, 1], v[, 2], v[, 3])
  prof <- fc_band_profile(xy[, 1], xy[, 2], fl, c(1000, 5000))
  reg <- fc_region_shares(xy[, 1], xy[, 2], fl, c(1000, 5000),
                          rects = list(north = c(-20, 20, 20, 100), south = c(-20, 20, -40, -26)))
  north <- reg[reg$region == "north", ]
  expect_identical(north$kind, "strip")
  expect_identical(north$n_px, sum(prof$n_px[prof$dn_lo >= 20]))
  expect_equal(north$share_ash, mean(prof$share_ash[prof$dn_lo >= 20]))   # the log's band
  expect_equal(reg$share_ash[reg$region == "south"], 1)
  expect_identical(names(FC_STRIPS), "strip 20-100 m north")
  tri <- fc_corner_triangle(c(0.5, 29, 0.5, 14, 16, -1), c(-0.5, -0.5, -35, -18, -18, -1),
                            0, 0, 30, 36)
  expect_identical(tri, c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE))
})

test_that("a band holding the centre is at distance zero, and no pass gives NA", {
  prof <- data.frame(dn_lo = c(-4, -2, 0, 2), dn_hi = c(-2, 0, 2, 4),
                     share_ash = c(0, 0.9, 0, 0))
  d <- fc_passing_distance(prof, "share_ash", 0.5)
  expect_equal(d$from_centre_m, c(0, NA))
  expect_equal(d$from_scored_edge_m, c(-10, NA))
  prof$share_ash <- 0
  expect_true(all(is.na(fc_passing_distance(prof, "share_ash", 0.5)$from_centre_m)))
})

test_that("patch shapes tell a log from a blob", {
  r <- terra::rast(xmin = 0, xmax = 20, ymin = 0, ymax = 20, resolution = 0.1)
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  m <- (abs(xy[, 2] - 5.05) < 0.01 & xy[, 1] > 2 & xy[, 1] < 10) |       # 8 m log
       ((xy[, 1] - 15)^2 + (xy[, 2] - 15)^2 < 1)                          # 1 m radius blob
  terra::values(r) <- ifelse(m, 1, NA)
  lab <- terra::values(terra::patches(r, directions = 8))[, 1]
  s <- fc_patch_shapes(lab, xy[, 1], xy[, 2], 0.1)
  expect_identical(nrow(s), 2L)
  log_row <- s[s$n_px == 80, ]
  expect_gt(log_row$elongation, 20)
  expect_lt(s$elongation[s$n_px != 80], 1.2)
  expect_identical(fc_log_like(s), s$n_px == 80)
  expect_identical(nrow(fc_patch_shapes(rep(NA, 4), 1:4, 1:4, 0.1)), 0L)
})

test_that("leaving one plot out pools by summed counts", {
  rows <- data.frame(site = c("A", "A", "B"), plot = c("A_1", "A_2", "B_1"),
                     detector = "x", rung = "native", n_ref = c(10, 30, 60),
                     n_det = c(20, 30, 50), TP = c(2, 15, 40), tp_core = c(2, 15, 40),
                     stringsAsFactors = FALSE)
  d <- fc_drop_one(rows, "A", "A_1")
  expect_equal(d$recall, 57 / 100)
  expect_equal(d$recall_without, 55 / 90)
  expect_equal(d$precision, 57 / 100)
  expect_equal(d$precision_without, 55 / 80)
  f1 <- function(r, p) 2 * r * p / (r + p)
  expect_equal(d$d_F1, f1(55 / 90, 55 / 80) - f1(0.57, 0.57))
  expect_equal(d$n_ref_without, 90)
  # the recall change obeys the bound from the plot's share of references
  expect_lte(abs(d$d_recall), fc_recall_bound(10, 100))
  expect_equal(fc_recall_bound(10, 2525), 10 / 2515)
  expect_error(fc_drop_one(rows, "A", "A_9"), "not in the rows")
})
