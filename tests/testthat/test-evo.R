# Unit tests for the Evo native sparse study, stage 1: plot numbers and the
# pinned file list, file verification, flight dates from both GPS time
# encodings, footprints and the disc-in-hull test, the geometry joins and the
# crosswalk, point drops, densities, pulse identity, the cloud checks, the
# vertical offset between flights, the seeded thinning (reproducible, the
# caller's RNG restored), the reference admission and the reading; then the
# download with an injected fetcher and the freeze of a synthetic two-plot
# release end to end (the seal, a second run refused, two runs giving the same
# manifest bytes). Synthetic data only, no network. CLAUDE_JOB_DIR is a fresh
# temporary folder while this file runs.
suppressMessages({ library(lidR); library(data.table); library(sf); library(terra)
                   library(jsonlite) })
EV_JOB <- withr::local_tempdir("evo-job-")
withr::local_envvar(CLAUDE_JOB_DIR = EV_JOB)
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "newfor_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "evo_lib.R"), local = TRUE)
FZ <- new.env(); source(file.path("..", "..", "scripts", "freeze_evo.R"), local = FZ)
DL <- new.env(); source(file.path("..", "..", "scripts", "download_external_evo.R"), local = DL)
CD <- new.env(); source(file.path("..", "..", "scripts", "check_evo_datum.R"), local = CD)
AN <- new.env(); source(file.path("..", "..", "scripts", "analyze_evo_stage1.R"), local = AN)

## ---- synthetic clouds ------------------------------------------------------------------------
EV_X0 <- 380000; EV_Y0 <- 6785000
ev_terrain <- function(x, y) 150 + 0.02 * (x - EV_X0) - 0.01 * (y - EV_Y0)
# Adjusted standard GPS time of a UTC time, and GPS week seconds of a UTC time.
ev_adjusted <- function(utc) as.numeric(difftime(as.POSIXct(utc, tz = "UTC"),
                                                 as.POSIXct("1980-01-06", tz = "UTC"),
                                                 units = "secs")) + 16 - 1e9
ev_week <- function(utc) {
  t <- as.POSIXct(utc, tz = "UTC")
  as.POSIXlt(t)$wday * 86400 + as.numeric(difftime(t, as.POSIXct(format(t, "%Y-%m-%d"),
                                                                tz = "UTC"), units = "secs")) + 16
}
# A disc of radius 25 m around (cx, cy) on a square grid of `step` m: each
# node is one pulse; every third pulse also has a second return; nodes on a
# 4-step sub-grid are ground (class 2, at the terrain plus dz), the others
# canopy. Two noise points (class 7) and one withheld point are added.
ev_cloud <- function(cx, cy, step, t0, adjusted = TRUE, dz = 0, seed = 1) {
  set.seed(seed)
  g <- expand.grid(x = seq(-25, 25, step), y = seq(-25, 25, step))
  g <- g[g$x^2 + g$y^2 <= 25^2, ]
  n <- nrow(g)
  x <- round(cx + g$x + runif(n, -step / 4, step / 4), 2)
  y <- round(cy + g$y + runif(n, -step / 4, step / 4), 2)
  x <- pmin(pmax(x, cx - 25), cx + 25); y <- pmin(pmax(y, cy - 25), cy + 25)
  keep <- (x - cx)^2 + (y - cy)^2 <= 25^2
  x <- x[keep]; y <- y[keep]; n <- length(x)
  ground <- seq_len(n) %% 4L == 0L
  t <- t0 + seq_len(n) * 1e-4
  second <- !ground & seq_len(n) %% 3L == 0L
  z1 <- ev_terrain(x, y) + ifelse(ground, dz, 12 + 3 * sin(x / 5))
  df <- data.frame(X = c(x, x[second]), Y = c(y, y[second]),
                   Z = c(z1, z1[second] - 6), gpstime = c(t, t[second]),
                   ReturnNumber = c(rep(1L, n), rep(2L, sum(second))),
                   NumberOfReturns = c(ifelse(second, 2L, 1L), rep(2L, sum(second))),
                   Classification = c(ifelse(ground, 2L, 1L), rep(1L, sum(second))),
                   Withheld_flag = FALSE, ScanAngleRank = c(rep(-7L, n), rep(9L, sum(second))))
  df <- rbind(df, data.frame(X = cx + c(1, 2, 3), Y = cy, Z = 400, gpstime = t0 + 99,
                             ReturnNumber = 1L, NumberOfReturns = 1L,
                             Classification = c(7L, 7L, 1L), Withheld_flag = c(FALSE, FALSE, TRUE),
                             ScanAngleRank = 0L))
  las <- suppressWarnings(suppressMessages(lidR::LAS(df)))
  las@header@PHB[["Global Encoding"]][["GPS Time Type"]] <- adjusted
  las
}

## ---- plot numbers and the pinned list --------------------------------------------------------
test_that("plot numbers come from both naming schemes", {
  expect_identical(evo_plot_id(c("evo_als_2014_900m_1001.laz", "evo_als_2014_2500m_2113.laz",
                                 "1002_hnorm.laz", "1002_hnorm.las", "readme.txt",
                                 "evo_als_2014_900m_101.laz")),
                   c("1001", "2113", "1002", NA, NA, NA))
})

ev_write_files_json <- function(path, rows, releases) {
  jsonlite::write_json(list(n_files = nrow(rows), total_bytes = sum(rows$bytes),
                            releases = releases, files = rows),
                       path, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  path
}
ev_rows <- function() data.frame(
  release = c("dense", "sparse"), plot = c("1001", "1001"),
  filename = c("evo_als_2014_900m_1001.laz", "evo_als_2014_2500m_1001.laz"),
  pathname = c("/d/evo_als_2014_900m_1001.laz", "/s/evo_als_2014_2500m_1001.laz"),
  metax_id = c("a", "b"), bytes = c(10, 20), sha256 = c(strrep("a", 64), strrep("B", 64)),
  stringsAsFactors = FALSE)
ev_rels <- function() data.frame(release = c("dense", "sparse"), dataset = c("D", "S"),
                                 doi = c("x", "y"), version = 1L, n_files = 1L,
                                 total_bytes = c(10, 20))

test_that("the pinned list is read and checked", {
  p <- ev_write_files_json(tempfile(fileext = ".json"), ev_rows(), ev_rels())
  f <- evo_release_files(p)
  expect_identical(f$sha256[2], strrep("b", 64))
  expect_identical(f$dataset, c("D", "S"))
  expect_identical(attr(f, "releases")$release, c("dense", "sparse"))
  r <- ev_rows(); r$plot[1] <- "1002"
  expect_error(evo_release_files(ev_write_files_json(tempfile(), r, ev_rels())),
               "does not match its file name")
  r <- ev_rows(); r$sha256[1] <- "zz"
  expect_error(evo_release_files(ev_write_files_json(tempfile(), r, ev_rels())), "in hex")
  r <- ev_rows(); r$release[1] <- "lidar"
  expect_error(evo_release_files(ev_write_files_json(tempfile(), r, ev_rels())), "unknown release")
  rl <- ev_rels(); rl$total_bytes[1] <- 11
  expect_error(evo_release_files(ev_write_files_json(tempfile(), ev_rows(), rl)), "total_bytes")
})

test_that("raw files are verified by size and SHA-256", {
  raw <- withr::local_tempdir()
  dir.create(file.path(raw, "dense"))
  writeBin(as.raw(1:10), file.path(raw, "dense", "evo_als_2014_900m_1001.laz"))
  f <- ev_rows()
  f$bytes[1] <- 10; f$sha256[1] <- frozen_sha256(file.path(raw, "dense",
                                                          "evo_als_2014_900m_1001.laz"))
  f$sha256[2] <- tolower(f$sha256[2])
  v <- evo_verify_raw(raw, f)
  expect_identical(v$present, c(TRUE, FALSE))
  expect_identical(v$sha256_ok, c(TRUE, FALSE))
  f$sha256[1] <- strrep("0", 64)
  expect_false(evo_verify_raw(raw, f)$sha256_ok[1])
})

## ---- dates ------------------------------------------------------------------------------------
test_that("flight dates come from adjusted standard time and from week time", {
  t <- ev_adjusted(c("2014-09-05 08:00:00", "2014-09-05 23:59:50", "2014-09-06 00:00:10"))
  expect_identical(evo_gps_dates(t, TRUE, "2014-09-05"),
                   c("2014-09-05", "2014-09-05", "2014-09-06"))
  st <- EVO_STATED_DATES$sparse
  w <- ev_week(c("2014-05-22 10:00:00", "2014-09-08 07:00:00", "2014-09-07 07:00:00"))
  expect_identical(evo_gps_dates(w, FALSE, st), c("2014-05-22", "2014-09-08", NA))
  # two stated dates on one weekday cannot be told apart
  expect_true(is.na(evo_gps_dates(ev_week("2014-05-22 10:00:00"), FALSE,
                                  c("2014-05-22", "2014-05-29"))))
  d <- evo_cloud_date(c(w[1], w[1], w[1], w[3]), FALSE, st)
  expect_identical(d$date, "2014-05-22")
  expect_equal(d$share, 0.75); expect_equal(d$unresolved_share, 0.25)
  expect_equal(d$other_share, 0)
  expect_identical(d$dates, "2014-05-22:3;NA:1")
  expect_identical(evo_gap_days("2014-09-05", c("2014-05-22", "2014-09-08")), c(106L, -3L))
  # under adjusted standard time a date the release does not state stops
  expect_identical(evo_cloud_date(t[1:2], TRUE, "2014-09-05")$date, "2014-09-05")
  expect_error(evo_cloud_date(t, TRUE, "2014-09-05"), "not on the stated flight dates")
})

## ---- footprints and joins ----------------------------------------------------------------------
test_that("a footprint has the disc's centre and radius, and a disc is tested against a hull", {
  a <- seq(0, 2 * pi, length.out = 400)
  x <- 100 + 25 * cos(a); y <- 200 + 25 * sin(a)
  fp <- evo_footprint(c(x, 100), c(y, 200))
  expect_equal(c(fp$cx, fp$cy, fp$radius), c(100, 200, 25), tolerance = 1e-4)
  expect_equal(fp$hull_area, pi * 25^2, tolerance = 0.01)
  expect_true(evo_disc_in_hull(fp$hull, 100, 200, 20))
  expect_true(evo_disc_in_hull(fp$hull, 103, 200, 20))
  expect_false(evo_disc_in_hull(fp$hull, 106, 200, 20))
  expect_false(evo_disc_in_hull(fp$hull, 200, 200, 1))     # centre outside
  sq <- cbind(c(0, 10, 10, 0, 0), c(0, 0, 10, 10, 0))      # counter-clockwise
  expect_true(evo_disc_in_hull(sq, 5, 5, 5))               # touching counts
  expect_true(evo_disc_in_hull(sq[5:1, ], 5, 5, 4))        # clockwise too
  expect_false(evo_disc_in_hull(sq, 5, 5, 5.01))
})

test_that("geometry joins need mutual nearest centres within the tolerance", {
  a <- data.frame(plot = c("1", "2", "3"), cx = c(0, 100, 1000), cy = 0)
  b <- data.frame(plot = c("1", "2", "9"), cx = c(1, 106, 600), cy = 0)
  m <- evo_mutual_nearest(a, b, 5)
  expect_identical(m$b_plot, c("1", "2", "9"))
  expect_identical(m$mutual, c(TRUE, TRUE, TRUE))
  expect_identical(m$joined, c(TRUE, FALSE, FALSE))
  expect_false(any(evo_mutual_nearest(a, b[0, ], 5)$joined))
  boxes <- data.frame(plot = c("1", "2"), xmin = c(-16, 84), xmax = c(16, 116),
                      ymin = -16, ymax = 16)
  dense <- data.frame(plot = c("1", "2"), cx = c(0.5, 120), cy = 0)
  j <- evo_tls_join(boxes, dense)
  expect_true(attr(j, "frame_ok"))
  expect_identical(j$joined, c(TRUE, FALSE))               # 2: dense centre outside its box
  local <- data.frame(plot = "1", xmin = 0, xmax = 32, ymin = 0, ymax = 32)
  far <- data.frame(plot = "1", cx = 380000, cy = 6785000)
  jl <- evo_tls_join(local, far)
  expect_false(attr(jl, "frame_ok"))
  expect_true(is.na(jl$joined))
})

test_that("the crosswalk joins by number and geometry and flags the September plots", {
  ids <- data.frame(release = c("dense", "dense", "sparse", "sparse", "tls", "dense"),
                    plot = c("1001", "1002", "1001", "1002", "1001", "1003"))
  fd <- data.frame(plot = c("1001", "1002", "1003"), cx = c(0, 500, 1000), cy = 0,
                   radius = 25)
  fs <- data.frame(plot = c("1001", "1002"), cx = c(0.4, 1000.2), cy = 0, radius = 25)
  tls <- evo_tls_join(data.frame(plot = "1001", xmin = -16, xmax = 16, ymin = -16, ymax = 16),
                      fd)
  dates <- data.frame(plot = c("1001", "1002", "1003"),
                      dense_date = "2014-09-05", sparse_date = c("2014-09-08", "2014-05-22", NA))
  cw <- evo_crosswalk(ids, fd, fs, tls, dates)
  expect_identical(cw$plot, c("1001", "1002", "1003"))
  expect_identical(cw$in_tls, c(TRUE, FALSE, FALSE))
  # 1002's sparse cloud sits on dense 1003: joined by geometry to another number
  expect_identical(cw$sparse_geom_plot, c("1001", "1003", NA))
  expect_identical(cw$geom_joined, c(TRUE, TRUE, FALSE))
  expect_identical(cw$id_geometry_agree, c(TRUE, FALSE, TRUE))
  expect_identical(cw$tls_joined, c(TRUE, NA, NA))
  expect_identical(cw$gap_days, c(-3L, 106L, NA))
  expect_identical(cw$september, c(TRUE, FALSE, FALSE))
})

## ---- cloud contents ----------------------------------------------------------------------------
test_that("drops, densities, pulse identity and checks read a cloud as the protocol says", {
  las <- ev_cloud(EV_X0, EV_Y0, 0.5, ev_adjusted("2014-09-05 10:00:00"))
  d <- evo_drop(las)
  expect_identical(d$dropped, c(class = 2L, withheld = 1L))
  expect_false(any(d$las@data$Classification == 7L))
  D <- d$las@data
  den <- evo_density(D$X, D$Y, D$ReturnNumber == 1L, EV_X0, EV_Y0, 20)
  inside <- (D$X - EV_X0)^2 + (D$Y - EV_Y0)^2 <= 400
  expect_identical(den$n, sum(inside))
  expect_equal(den$pdens, sum(inside) / (pi * 400))
  expect_equal(den$frdens, sum(inside & D$ReturnNumber == 1L) / (pi * 400))
  expect_equal(evo_density(c(0, 20, 20.001), c(0, 0, 0), c(TRUE, FALSE, TRUE), 0, 0, 20)$n, 2L)
  expect_equal(evo_merged_share(D$gpstime, D$ReturnNumber), 0)
  expect_equal(evo_merged_share(c(1, 1, 2, 3, 3), c(1L, 1L, 1L, 1L, 2L)), 1 / 3)
  expect_true(is.na(evo_merged_share(NULL, 1L)))
  ck <- evo_cloud_checks(d$las, d$dropped)
  expect_identical(ck$n_points, nrow(D))
  expect_identical(ck$dropped_class, 2L)
  expect_true(ck$gps_adjusted)
  expect_identical(c(ck$rn_min, ck$rn_max, ck$nr_min, ck$nr_max), c(1L, 2L, 1L, 2L))
  expect_equal(ck$bad_returns_share, 0)
  expect_equal(c(ck$scan_min, ck$scan_max), c(-7, 9))
  expect_true(ck$pulses_separated)
  expect_true(is.na(ck$epsg))
  expect_match(ck$classes, "^1:[0-9]+;2:[0-9]+$")
  las@header@PHB[["Global Encoding"]][["GPS Time Type"]] <- FALSE
  expect_false(evo_gps_adjusted(las@header))
  gk <- evo_geokeys(las@header)
  expect_true(is.na(gk$projected_cs)); expect_false(gk$vertical)
  suppressWarnings(sf::st_crs(las) <- 3067)
  gk <- evo_geokeys(las@header)
  expect_identical(gk$projected_cs, 3067L)
  expect_false(gk$vertical)
})

test_that("the vertical offset is the sparse ground minus the denser ground surface", {
  dl <- evo_drop(ev_cloud(EV_X0, EV_Y0, 0.5, 0))$las
  sl <- evo_drop(ev_cloud(EV_X0 + 0.3, EV_Y0, 1.2, 0, dz = 0.3, seed = 2))$las
  off <- evo_ground_offset(dl, sl, EV_X0, EV_Y0, 20)
  expect_equal(off$offset, 0.3, tolerance = 0.01)
  expect_gt(off$n, 10)
  none <- dl; none@data$Classification <- 1L
  expect_true(is.na(evo_ground_offset(none, sl, EV_X0, EV_Y0, 20)$offset))
})

test_that("thinning is seeded per plot, reproducible and restores the caller's RNG", {
  expect_identical(evo_seed("1001"), seed_for("EVO", "1001", "matched"))
  expect_false(identical(evo_seed("1001"), evo_seed("1002")))
  las <- evo_drop(ev_cloud(EV_X0, EV_Y0, 0.4, 0))$las
  frozen_canonical(las)
  set.seed(42); before <- .Random.seed
  a <- evo_thin(las, 0.8, evo_seed("1001"))
  expect_identical(.Random.seed, before)
  b <- evo_thin(las, 0.8, evo_seed("1001"))
  expect_identical(a@data$gpstime, b@data$gpstime)
  c2 <- evo_thin(las, 0.8, evo_seed("1002"))
  expect_false(identical(a@data$gpstime, c2@data$gpstime))
  D <- a@data
  den <- evo_density(D$X, D$Y, D$ReturnNumber == 1L, EV_X0, EV_Y0)
  expect_equal(den$pdens, 0.8, tolerance = 0.05)      # 20 points per 5 m cell
  expect_error(evo_thin(las, 0, 1L), "positive")
  # the thinning is the benchmark's: the same seed and call as frozen_clip()
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(evo_seed("1001"))
  ref <- lidR::decimate_points(las, lidR::homogenize(density = 0.8, res = 5))
  expect_identical(a@data, ref@data)
  body_txt <- gsub("\\s+", " ", paste(deparse(body(frozen_clip)), collapse = " "))
  expect_match(body_txt, "lidR::decimate_points(las, lidR::homogenize(density = rung, res = 5))",
               fixed = TRUE)
  expect_identical(EVO_THIN_RES, 5)
})

test_that("pulses, points per pulse and strips are counted on the footprint", {
  # pulse 3 has no first return; pulse 5 lies outside; pulse 6 has its first
  # return outside and its second inside, so it touches the footprint but is
  # placed outside
  ps <- evo_pulse_stats(c(1, 1, 2, 3, 3, 4, 5, 6, 6), c(1L, 2L, 1L, 2L, 3L, 1L, 1L, 2L, 1L),
                        c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE))
  expect_identical(c(ps$n, ps$n_first, ps$pulses, ps$pulses_touching, ps$pulses_no_first),
                   c(7L, 3L, 4L, 5L, 1L))
  expect_equal(c(ps$points_per_pulse, ps$first_share, ps$no_first_share), c(7 / 4, 3 / 7, 0.25))
  expect_true(is.na(evo_pulse_stats(1, 1L, FALSE)$points_per_pulse))
  st <- evo_strips(c(rep(7L, 60), rep(9L, 39), 4L),
                   c(seq(0, 5, length.out = 60), 100 + seq(0, 5, length.out = 39), 500))
  expect_identical(c(st$strips, st$passes, st$top_id), c(2L, 2L, 7L))
  expect_equal(st$top_share, 0.6)
  expect_identical(evo_strips(integer(), numeric())$strips, 0L)
})

test_that("the datum check differences a reference ground against ALS surfaces", {
  las <- evo_drop(ev_cloud(EV_X0, EV_Y0, 0.5, 0))$las
  low <- evo_lowest_surface(las, 1)
  expect_equal(terra::res(low), c(1, 1))
  # the lowest return of a cell is at or above the ground (canopy or ground)
  xy <- cbind(EV_X0 + c(-3.3, 2.7), EV_Y0 + c(1.2, -4.4))
  v <- terra::extract(low, xy)[, 1]
  expect_true(all(v >= ev_terrain(xy[, 1], xy[, 2]) - 0.05))
  g <- lidR::filter_poi(las, Classification == 2L)
  surf <- suppressWarnings(lidR::rasterize_terrain(g, res = 0.5, algorithm = lidR::tin()))
  gx <- EV_X0 + c(-5, 0, 5, 10); gy <- EV_Y0 + c(0, 3, -6, 2)
  off <- evo_datum_offset(gx, gy, ev_terrain(gx, gy) + 18, surf)
  expect_equal(off$median, 18, tolerance = 1e-3)
  expect_identical(off$n, 4L)
  expect_identical(evo_datum_offset(EV_X0 + 900, EV_Y0, 1, surf)$n, 0L)
  expect_identical(CD$evo_hag_attribute(las@header), character())
  las2 <- lidR::add_lasattribute(las, rep(1, lidR::npoints(las)), "h", "above ground [cm]")
  las2 <- lidR::add_lasattribute(las2, rep(2, lidR::npoints(las)), "treeid", "from segmentation")
  expect_identical(CD$evo_hag_attribute(las2@header), "h")
})

## ---- reference admission and the reading ---------------------------------------------------
ev_sources <- function(path, open_table = NULL, table_sha = strrep("a", 64)) {
  s <- list(list(id = "closed", title = "t", link = "l", open_access = FALSE,
                 access_route = "request", positions_published = FALSE, crs_documented = NULL,
                 survey_method_stated = TRUE, position_source = "terrestrial scans",
                 height_source = "field", dbh_field_years = c(2014, 2014), plots = list(),
                 table = NULL))
  if (!is.null(open_table))
    s[[2]] <- list(id = "open", title = "t", link = "l", open_access = TRUE, access_route = "x",
                   positions_published = TRUE, crs_documented = TRUE,
                   survey_method_stated = TRUE, position_source = "field survey",
                   height_source = "field", dbh_field_years = c(2013, 2015),
                   plots = list("1001"), table = open_table,
                   table_sha256 = if (is.null(open_table)) NULL else table_sha)
  jsonlite::write_json(list(sources = s), path, auto_unbox = TRUE, pretty = TRUE, null = "null")
  path
}

test_that("a plot is admissible only with an open, documented, field-measured reference", {
  expect_error(evo_reference_sources(ev_sources(tempfile(), "t.csv", "zz")), "table_sha256")
  src <- evo_reference_sources(ev_sources(tempfile(), "t.csv"))
  expect_identical(src$id, c("closed", "open"))
  expect_true(is.na(src$crs_documented[1]))
  expect_identical(src$plots, c("", "1001"))
  trees <- data.frame(plot = "1001", dbh_cm = c(12, 15, 10, 30, 22, 11, 9.9, 40, NA),
                      live = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE),
                      inside = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE))
  expect_identical(evo_count_trees(trees, "1001"), 5L)
  adm <- evo_reference_admission(c("1001", "1002"), src, list(open = trees))
  expect_identical(paste(adm$plot, adm$source), c("1001 closed", "1001 open", "1002 closed"))
  expect_identical(adm$failed, c("rule_open;rule_positions;rule_trees", "rule_trees",
                                 "rule_open;rule_positions;rule_trees"))
  trees$live[6] <- TRUE
  adm <- evo_reference_admission(c("1001", "1002"), src, list(open = trees))
  expect_identical(adm$admissible, c(FALSE, TRUE, FALSE))
  src$dbh_year_max[2] <- 2016
  expect_false(evo_reference_admission("1001", src, list(open = trees))$rule_field_dbh[2])
  cross <- data.frame(plot = c("1001", "1002"), common = TRUE, september = c(TRUE, FALSE))
  r <- evo_reading(cross, adm)
  expect_identical(c(r$n_common, r$n_admissible, r$n_common_admissible, r$n_september,
                     r$n_september_admissible), c(2L, 1L, 1L, 1L, 1L))
  expect_false(r$stage2_possible)
  expect_identical(r$outcome, "fewer than ten admissible plots")
  closed <- evo_reference_admission(c("1001", "1002"), src[1, ], list())
  expect_identical(evo_reading(cross, closed)$outcome, "reference not accessible")
  # an open table without field diameters of 2013 to 2015 is no field reference
  scan <- src[2, ]; scan$dbh_year_min <- NA; scan$dbh_year_max <- NA
  sa <- evo_reference_admission(c("1001", "1002"), scan, list(open = trees))
  expect_identical(evo_reading(cross, sa)$outcome, "reference not accessible")
  expect_identical(evo_reading(cross, sa)$n_open_field_sources, 0L)
  many <- data.frame(plot = sprintf("%04d", 1:10), common = TRUE, september = FALSE)
  okadm <- data.frame(plot = many$plot, admissible = TRUE, rule_open = TRUE)
  expect_true(evo_reading(many, okadm)$stage2_possible)
})

## ---- download ----------------------------------------------------------------------------------
# A fake release on disk and a fetcher serving it by pathname; `fail` names
# pathnames that fail once after writing half the file; `bad` ones served with
# one byte changed.
ev_server <- function(dir) {
  dir.create(dir, recursive = TRUE)
  fn <- c("evo_als_2014_900m_1001.laz", "evo_als_2014_2500m_1001.laz", "1001_hnorm.laz")
  rel <- c("dense", "sparse", "tls")
  for (i in seq_along(fn)) writeBin(as.raw((seq_len(300 * i) * 5L + i) %% 256L),
                                    file.path(dir, fn[i]))
  p <- file.path(dir, fn)
  data.frame(release = rel, plot = "1001", filename = fn, pathname = paste0("/", rel, "/", fn),
             metax_id = c("a", "b", "c"), bytes = as.numeric(file.size(p)),
             sha256 = vapply(p, frozen_sha256, ""), dataset = c("D", "S", "T"),
             stringsAsFactors = FALSE, row.names = NULL)
}
ev_fetcher <- function(server, fail = character(), bad = character()) {
  log <- new.env(); log$calls <- character(); log$fail <- fail
  f <- function(row, dest) {
    log$calls <- c(log$calls, row$pathname)
    b <- readBin(file.path(server, row$filename), "raw", 1e6)
    if (row$pathname %in% log$fail) {
      log$fail <- setdiff(log$fail, row$pathname)
      writeBin(b[seq_len(length(b) %/% 2)], dest)
      stop("connection reset")
    }
    if (row$pathname %in% bad) b[1] <- as.raw((as.integer(b[1]) + 1L) %% 256L)
    writeBin(b, dest)
  }
  list(fetch = f, log = log)
}

test_that("the download fetches, verifies, keeps and dates files, and refuses bad ones", {
  root <- withr::local_tempdir()
  files <- ev_server(file.path(root, "server"))
  raw <- file.path(root, "evo", "raw")
  fx <- ev_fetcher(file.path(root, "server"), fail = files$pathname[2])
  m <- suppressMessages(capture.output(DL$evo_download(raw, files, fetch = fx$fetch, pause = 0,
                                                       today = "2026-12-01"), type = "output"))
  man <- utils::read.csv(file.path(root, "evo", "download_manifest.csv"),
                         stringsAsFactors = FALSE, colClasses = c(plot = "character"))
  expect_identical(man$status, rep("downloaded", 3))
  expect_identical(man$landing[1], "https://etsin.fairdata.fi/dataset/D")
  expect_identical(length(fx$log$calls), 4L)                 # one retry
  expect_true(all(evo_verify_raw(raw, files)$sha256_ok))
  expect_length(list.files(raw, pattern = "\\.part$", recursive = TRUE), 0)
  fx2 <- ev_fetcher(file.path(root, "server"))
  invisible(capture.output(DL$evo_download(raw, files, fetch = fx2$fetch, pause = 0,
                                           today = "2026-12-05")))
  man <- utils::read.csv(file.path(root, "evo", "download_manifest.csv"),
                         stringsAsFactors = FALSE)
  expect_identical(man$status, rep("present", 3))
  expect_identical(man$accessed, rep("2026-12-01", 3))       # carried over
  expect_length(fx2$log$calls, 0)
  unlink(evo_raw_path(raw, "tls", files$filename[3]))
  fx3 <- ev_fetcher(file.path(root, "server"), bad = files$pathname[3])
  expect_error(suppressMessages(capture.output(
    DL$evo_download(raw, files, fetch = fx3$fetch, pause = 0))), "sha256 differs")
  expect_false(file.exists(file.path(root, "evo", "download_manifest.csv")))
  expect_false(file.exists(evo_raw_path(raw, "tls", files$filename[3])))
})

test_that("download arguments are KEY=VALUE and RELEASES= selects releases", {
  expect_identical(DL$.evo_dl_args(c("RAW=/a=b", "RELEASES=dense"))[["RAW"]], "/a=b")
  expect_error(DL$.evo_dl_args("RAW"), "KEY=VALUE")
  expect_error(DL$.evo_dl_args("OUT=x"), "unknown argument")
  expect_error(DL$.evo_dl_args(c("RAW=a", "RAW=b")), "twice")
  files <- ev_server(file.path(withr::local_tempdir(), "s"))
  expect_identical(DL$evo_select_releases(files, "tls,dense")$release, c("dense", "tls"))
  expect_error(DL$evo_select_releases(files, "dense,dense"), "distinct")
  expect_error(DL$evo_select_releases(files, "lidar"), "distinct")
})

## ---- freeze, end to end --------------------------------------------------------------------
# Plots 1001 and 1002 in both flights and 1001 in the terrestrial release (in
# a local frame). 1002's sparse cloud is 12 m off, so it fails the geometry
# join. The dense flight carries adjusted standard time (5 September), the
# sparse week time (1001 on Monday 8 September, 1002 on Thursday 22 May).
ev_release <- function(dir, job) {
  for (r in c("dense", "sparse", "tls")) dir.create(file.path(dir, r), recursive = TRUE)
  w <- function(las, r, fn) {
    p <- file.path(dir, r, fn)
    lidR::writeLAS(las, p)
    data.frame(release = r, plot = evo_plot_id(fn), filename = fn,
               pathname = paste0("/", r, "/", fn), metax_id = fn,
               bytes = as.numeric(file.size(p)), sha256 = frozen_sha256(p),
               stringsAsFactors = FALSE)
  }
  rows <- rbind(
    w(ev_cloud(EV_X0, EV_Y0, 0.4, ev_adjusted("2014-09-05 10:00:00")), "dense",
      "evo_als_2014_900m_1001.laz"),
    w(ev_cloud(EV_X0 + 600, EV_Y0, 0.4, ev_adjusted("2014-09-05 11:00:00"), seed = 3), "dense",
      "evo_als_2014_900m_1002.laz"),
    w(ev_cloud(EV_X0 + 0.2, EV_Y0, 1.2, ev_week("2014-09-08 09:00:00"), adjusted = FALSE,
               dz = 0.1, seed = 4), "sparse", "evo_als_2014_2500m_1001.laz"),
    w(ev_cloud(EV_X0 + 612, EV_Y0, 1.2, ev_week("2014-05-22 09:00:00"), adjusted = FALSE,
               seed = 5), "sparse", "evo_als_2014_2500m_1002.laz"),
    w(suppressWarnings(suppressMessages(lidR::LAS(data.frame(
      X = c(0, 32, 16), Y = c(0, 32, 16), Z = c(0, 20, 5), gpstime = 1, ReturnNumber = 1L,
      NumberOfReturns = 1L, Classification = 1L)))), "tls", "1001_hnorm.laz"))
  rels <- data.frame(release = c("dense", "sparse", "tls"), dataset = c("D", "S", "T"),
                     doi = c("d", "s", "t"), version = 1L,
                     n_files = as.integer(table(factor(rows$release,
                                                       levels = c("dense", "sparse", "tls")))),
                     total_bytes = vapply(c("dense", "sparse", "tls"), function(r)
                       sum(rows$bytes[rows$release == r]), 0, USE.NAMES = FALSE))
  files <- ev_write_files_json(file.path(job, "files.json"), rows, rels)
  dir.create(file.path(job, "ref"))
  utils::write.csv(data.frame(plot = "1001", dbh_cm = c(12, 15, 18, 21, 24, 27),
                              live = TRUE, inside = TRUE),
                   file.path(job, "ref", "trees.csv"), row.names = FALSE)
  sources <- ev_sources(file.path(job, "sources.json"), "ref/trees.csv",
                        frozen_sha256(file.path(job, "ref", "trees.csv")))
  protocol <- file.path(job, "protocol.md"); writeLines("# protocol", protocol)
  list(files = files, sources = sources, protocol = protocol)
}

test_that("the freeze writes, seals and reproduces stage 1 of a synthetic release", {
  job <- withr::local_tempdir()
  raw <- file.path(job, "raw")
  inp <- ev_release(raw, job)
  out <- file.path(job, "frozen_a")
  res <- NULL
  invisible(capture.output(res <- FZ$evo_freeze(raw, out, inp$files, inp$sources, inp$protocol,
                                                job = job)))
  cw <- res$cross
  expect_identical(cw$plot, c("1001", "1002"))
  expect_identical(cw$common, c(TRUE, FALSE))
  expect_identical(cw$id_geometry_agree, c(TRUE, FALSE))
  expect_identical(cw$dense_date, rep("2014-09-05", 2))
  expect_identical(cw$sparse_date, c("2014-09-08", "2014-05-22"))
  expect_identical(cw$september, c(TRUE, FALSE))
  expect_false(cw$tls_frame_ok[1])
  expect_true(is.na(cw$tls_joined[1]))
  d <- res$density
  expect_identical(d$plot, "1001")
  expect_identical(d$status, "ok")
  expect_identical(d$seed, evo_seed("1001"))
  expect_gt(d$sparse_pdens_0908, 0)
  expect_identical(d$sparse_pdens_0522, 0)
  expect_equal(d$sparse_pdens_0908, d$sparse_pdens)
  expect_identical(cw$sparse_date_share, c(1, 1))
  expect_equal(d$target, d$sparse_pdens)
  expect_equal(d$thinned_pdens, d$target, tolerance = 0.1)
  expect_equal(d$ground_offset, 0.1, tolerance = 0.02)
  expect_true(all(file.exists(file.path(out, "1001", .EVO_PLOT_FILES))))
  expect_false(dir.exists(file.path(out, "1002")))
  expect_true(newfor_sealed(out))
  man <- utils::read.csv(file.path(out, .EVO_MANIFEST), stringsAsFactors = FALSE)
  expect_true(all(c("crosswalk.csv", "checks.csv", "density.csv", "freeze.json",
                    "reference_admission.csv", "tls_headers.csv",
                    "1001/thinned.laz") %in% man$file))
  rec <- jsonlite::read_json(file.path(out, "freeze.json"), simplifyVector = TRUE)
  expect_identical(rec$reading$n_common_admissible, 1L)
  expect_identical(rec$reading$outcome, "fewer than ten admissible plots")
  expect_identical(names(rec$code_sha256), FZ$.FREEZE_CODE)
  expect_identical(rec$constants$EVO_FOOTPRINT_R, 17.5)
  # the thinned cloud read back is the dense cloud thinned with the plot's seed
  th <- lidR::readLAS(file.path(out, "1001", "thinned.laz"))
  dl <- lidR::readLAS(file.path(out, "1001", "dense.laz"))
  expect_identical(th@data$gpstime, evo_thin(dl, d$target, d$seed)@data$gpstime)
  # a second freeze into the same root is refused; a fresh root gives the same bytes
  expect_error(FZ$evo_freeze(raw, out, inp$files, inp$sources, inp$protocol, job = job),
               "new root")
  out2 <- file.path(job, "frozen_b")
  invisible(capture.output(FZ$evo_freeze(raw, out2, inp$files, inp$sources, inp$protocol,
                                         job = job)))
  expect_identical(unname(tools::md5sum(file.path(out, .EVO_MANIFEST))),
                   unname(tools::md5sum(file.path(out2, .EVO_MANIFEST))))
  # a tree table that differs from its pinned SHA-256 stops the freeze
  tf <- file.path(job, "ref", "trees.csv")
  keep <- readLines(tf); writeLines(c(keep, keep[2]), tf)
  expect_error(FZ$evo_freeze(raw, file.path(job, "frozen_t"), inp$files, inp$sources,
                             inp$protocol, job = job), "pinned SHA-256")
  expect_false(dir.exists(file.path(job, "frozen_t")))
  writeLines(keep, tf)
  # a corrupted raw file is not read and its plot is not common
  f <- file.path(raw, "sparse", "evo_als_2014_2500m_1001.laz")
  b <- readBin(f, "raw", file.size(f))
  b[length(b)] <- as.raw((as.integer(b[length(b)]) + 1L) %% 256L)
  writeBin(b, f)
  out3 <- file.path(job, "frozen_c")
  res3 <- NULL
  invisible(capture.output(res3 <- FZ$evo_freeze(raw, out3, inp$files, inp$sources,
                                                 inp$protocol, job = job)))
  expect_false(any(res3$cross$common))
  rec3 <- jsonlite::read_json(file.path(out3, "freeze.json"), simplifyVector = TRUE)
  expect_identical(rec3$files_not_read$filename, "evo_als_2014_2500m_1001.laz")
})

test_that("the datum check and the analysis refuse empty and unknown arguments", {
  expect_error(CD$.datum_args("ROOT="), "needs a value")
  expect_error(CD$.datum_args("TLS=x"), "unknown argument")
  expect_identical(CD$.datum_args("OUT=/o")[["OUT"]], "/o")
  expect_error(AN$.analysis_args("ROOT_ID="), "needs a value")
  expect_error(AN$.analysis_args("AREAS=1"), "unknown argument")
  expect_identical(AN$.analysis_args("ROOT_ID=ab")[["ROOT_ID"]], "ab")
})

test_that("freeze arguments are KEY=VALUE with known keys", {
  expect_identical(FZ$.freeze_args(c("OUT=/x", "RAW=/y"))[["OUT"]], "/x")
  expect_error(FZ$.freeze_args("AREAS=1"), "unknown argument")
  x <- FZ$.freeze_inputs(list())
  expect_match(x$out, "evo/frozen_v1$")
  expect_match(x$files, "evo-release-files\\.json$")
})
