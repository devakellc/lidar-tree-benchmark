source(file.path("..", "..", "scripts", "repeat_flight_freeze_lib.R"), local = TRUE)

## ---- digests and tiles ------------------------------------------------------------------
test_that("the digest check flags a changed or missing table of a 2021 root", {
  exp <- RFF_EXPECTED_2021
  obs <- exp[, c("root", "file", "sha256")]
  expect_true(all(rff_digest_check(obs, exp)$ok))
  obs$sha256[obs$root == "frozen_2021" & obs$file == "clip_manifest.csv"] <- strrep("0", 64)
  obs <- obs[!(obs$root == "frozen_2021_ql2" & obs$file == "frozen_record.json"), ]
  chk <- rff_digest_check(obs, exp)
  expect_equal(nrow(chk), 8L)
  expect_equal(sort(paste(chk$root, chk$file)[!chk$ok]),
               c("frozen_2021 clip_manifest.csv", "frozen_2021_ql2 frozen_record.json"))
})

test_that("the digests of files on disk are their SHA-256", {
  dir <- withr::local_tempdir()
  writeLines("a", file.path(dir, "clip_manifest.csv"))
  d <- rff_digests(c(r = dir), files = c("clip_manifest.csv", "absent.csv"))
  expect_equal(d$sha256[1], digest::digest(file = file.path(dir, "clip_manifest.csv"), algo = "sha256"))
  expect_true(is.na(d$sha256[2]))
})

test_that("the tile check names missing, extra, resized and unverified tiles", {
  pinned <- data.frame(name = c("a.laz", "b.laz", "c.laz", "d.laz"), size = c(10, 20, 30, 40),
                       crc32c = c("1", "2", "3", "4"))
  found <- data.frame(name = c("a.laz", "b.laz", "c.laz", "e.laz"), size = c(10, 21, 30, 50))
  tc <- rff_tile_check(pinned, found, verified = c("a.laz", "b.laz"))
  expect_equal(setNames(tc$problem, tc$name),
               c(a.laz = "", b.laz = "size differs", c.laz = "CRC32C not verified",
                 d.laz = "missing", e.laz = "not in the pinned list"))
  ok <- rff_tile_check(pinned[1:2, ], found[1, ], "a.laz")
  expect_equal(ok$problem, c("", "missing"))
})

## ---- roots --------------------------------------------------------------------------------
cm <- function(rung, frdens, status = "ok", plot = paste0("P", seq_along(frdens)))
  data.frame(site = "TEAK", plot = plot, rung = rung, status = status, pdens = 1.5 * frdens,
             frdens = frdens, cx = 0, cy = 0, core_half = 20, stringsAsFactors = FALSE)

test_that("the canopy-model branch switches at 8 first returns per square metre", {
  expect_equal(rff_branch(c(7.99, 8, 12, NA)), c("smoothed", "fine", "fine", NA))
})

test_that("cells pair across epochs with ratios, usability and branch changes", {
  later <- rbind(cm("8", c(7.5, 8.2, 6)), cm("native", c(12, 7.9, 9), status = c("ok", "ok", "ok")))
  c21 <- rbind(cm("8", c(7.0, 7.6, 6), status = c("ok", "ok", "upsampled")),
               cm("native", c(12, 8.4, 9)))
  p <- rff_pair_cells(later, c21)
  r8 <- p[p$rung == "8", ]
  expect_equal(r8$both_ok, c(TRUE, TRUE, FALSE))
  expect_equal(r8$branch_changes, c(FALSE, TRUE, FALSE))
  expect_equal(r8$frdens_ratio[1], 7.5 / 7)
  nat <- p[p$rung == "native", ]
  expect_equal(nat$branch_changes, c(FALSE, TRUE, FALSE))
  expect_equal(p$rung[1:2], c("native", "8"))
})

test_that("the population comparison catches a moved centre and a changed membership", {
  pop <- function(e, ad) data.frame(site = "ABBY", plotID = c("A", "B"), plotType = "tower",
    easting = e, northing = c(100, 200), core_half = 20, in_adopted = ad,
    in_all_mapped = TRUE, in_relaxed = TRUE)
  m <- rff_population_compare(pop(c(10, 20.5), c(TRUE, FALSE)), pop(c(10, 20), c(TRUE, TRUE)))
  expect_equal(m$same_geometry, c(TRUE, FALSE))
  expect_equal(m$centre_shift_m, c(0, 0.5))
  expect_equal(m$in_adopted_later, c(TRUE, FALSE))
})

test_that("QL2 native cells must repeat the canonical root's cells", {
  cell <- function(sha) data.frame(site = "WREF", plot = c("P1", "P2"), rung = "native",
    status = c("ok", "unusable"), rawground_sha256 = c(sha, NA), normalized_sha256 = c("n", NA),
    dtm_sha256 = c("d", NA), manifest_sha256 = c("m", NA))
  expect_true(all(rff_native_identity(cell("r"), cell("r"))$identical))
  expect_equal(rff_native_identity(cell("r"), cell("x"))$identical, c(FALSE, TRUE))
})

## ---- canopy rasters and screens -------------------------------------------------------------
# A canopy of Gaussian crowns on a 40 m core; the later flight sees the same
# crowns moved by (dx, dy).
synth_canopy <- function(dx = 0, dy = 0, seed = 3, n = 6000) {
  set.seed(seed)
  tx <- runif(25, -22, 22); ty <- runif(25, -22, 22); th <- runif(25, 10, 35)
  x <- runif(n, -24, 24); y <- runif(n, -24, 24)
  z <- vapply(seq_len(n), function(i) max(th * exp(-((x[i] - tx)^2 + (y[i] - ty)^2) / 8)), numeric(1))
  list(x = x + dx, y = y + dy, z = z)
}

test_that("the highest-return raster keeps each cell's highest point", {
  m <- rff_max_raster(c(0.5, 0.6, 1.5, 9), c(0.5, 0.4, 0.5, 9), c(3, 7, 2, 1), 0, 0, 2)
  expect_equal(m[1, 1], 7)
  expect_equal(m[2, 1], 2)
  expect_true(is.na(m[1, 2]) && is.na(m[2, 2]))
})

test_that("the best shift recovers a known displacement of the canopy", {
  a <- synth_canopy(); b <- synth_canopy(dx = 1.5, dy = -0.75)
  ref <- rff_max_raster(a$x, a$y, a$z, -20, -20, 40)
  sh <- rff_best_shift(b$x, b$y, b$z, ref, -20, -20)
  expect_equal(c(sh$dx, sh$dy), c(1.5, -0.75), tolerance = 0.26)
  expect_gt(sh$r_best, sh$r_zero)
  same <- rff_best_shift(a$x, a$y, a$z, ref, -20, -20)
  expect_equal(c(same$dx, same$dy, same$offset_m), c(0, 0, 0))
})

test_that("canopy loss is the share of shared cells that fall by more than 5 m", {
  ref <- matrix(c(20, 20, 20, NA), 2); later <- matrix(c(20, 14, 16, 5), 2)
  expect_equal(rff_canopy_loss(ref, later), 1 / 3)
  expect_true(is.na(rff_canopy_loss(matrix(NA_real_, 2, 2), later)))
})

## ---- the primary level ----------------------------------------------------------------------
pairs_for <- function(n_cross, n = 20) {
  later <- cm("8", c(rep(8.4, n_cross), rep(6, n - n_cross)))
  c21 <- cm("8", rep(6, n))
  rff_pair_cells(later, c21)
}
elig <- function(n = 20) data.frame(site = "TEAK", plotID = paste0("P", seq_len(n)))

test_that("rung 8 is primary when fewer than 10% of eligible plots change branch there", {
  one <- rff_primary_level(pairs_for(1), elig())
  expect_equal(one$level, "8"); expect_equal(one$n_cross, 1L); expect_equal(one$share, 0.05)
  two <- rff_primary_level(pairs_for(2), elig())
  expect_equal(two$level, "4")             # 10% is not fewer than 10%
  expect_equal(two$crossing$plot, c("P1", "P2"))
  expect_equal(rff_primary_level(pairs_for(0), elig())$level, "8")
})

test_that("only eligible plots with usable rung-8 cells in both epochs count", {
  p <- pairs_for(3)
  sub <- rff_primary_level(p, elig()[-(1:2), ])     # two crossing plots not eligible
  expect_equal(c(sub$n_rung8, sub$n_cross, sub$level), c("18", "1", "8"))
  expect_error(rff_primary_level(p, elig()[0, ]), "No eligible plot")
})

test_that("eligibility needs the 2021 adoption, the same geometry, native cells and coverage", {
  cmp <- data.frame(site = "WREF", plotID = c("A", "B", "C", "D", "E"),
                    in_adopted_2021 = c(TRUE, TRUE, TRUE, TRUE, FALSE),
                    same_geometry = c(TRUE, FALSE, TRUE, TRUE, TRUE))
  pairs <- data.frame(site = "WREF", plot = c("A", "B", "C", "D", "E"), rung = "native",
                      both_ok = c(TRUE, TRUE, FALSE, TRUE, TRUE))
  cover <- data.frame(site = "WREF", plotID = c("A", "B", "C", "D", "E"),
                      cover_later = c(0.99, 1, 1, 0.94, 1), cover_2021 = 1)
  expect_equal(rff_eligible_plots(cmp, pairs, cover, "WREF")$plotID, "A")
  expect_equal(nrow(rff_eligible_plots(cmp, pairs, cover, "ABBY")), 0L)
})

test_that("an offset on the edge of the search or with a weak correlation is undetermined", {
  expect_equal(rff_offset_determined(dx = c(0, 3, -2.75, 0.25, NA), dy = c(0, 2.5, -3, 0, 0),
                                     r_best = c(0.9, 0.9, 0.9, 0.49, 0.9)),
               c(TRUE, FALSE, FALSE, FALSE, FALSE))
})

test_that("the screens summary leaves undetermined offsets out of the site median and lists them", {
  scr <- data.frame(site = "SOAP", plot = c("A", "B", "C", "D"), in_adopted = c(TRUE, TRUE, TRUE, FALSE),
                    cover_later = c(1, 0.94, 1, 1), cover_2021 = 1, dtm_median_diff_m = 0,
                    dx = c(0.25, 0, 3, 0), dy = c(0, 0.5, 2.5, 0), r_best = c(0.9, 0.8, 0.39, 0.95),
                    r_zero = 0.8, canopy_loss_share = c(0, 0.2, 0.38, 0))
  scr$offset_m <- sqrt(scr$dx^2 + scr$dy^2)
  s <- rff_screens_summary(scr)
  expect_equal(s$adopted_median_offset_m, 0.375)       # A and B; C is undetermined
  expect_equal(s$offset_over_1m, 0L)
  expect_match(s$offset_undetermined, "^C \\(shift \\+3.00, \\+2.50 m; r 0.39\\)$")
  expect_equal(c(s$cover_below, s$loss_flagged, s$adopted_loss_flagged), c(1L, 2L, 2L))
})
