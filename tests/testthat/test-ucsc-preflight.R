source(file.path("..", "..", "scripts", "ofo_preflight_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "ucsc_preflight_lib.R"), local = TRUE)
suppressMessages(library(data.table))

# A small stem table in the package's schema: tag 10 has two stems at one
# position, tag 11 two stems apart (primary passes the gate), tag 12 two
# stems apart with a dead primary, tag 13 a random position, tag 14 a
# FERP1-only multi-stem row, tag 15 below the gate.
stem_fixture <- function() {
  data.frame(
    quadrat = c("E000_N000", "E000_N000", "E020_N000", "E020_N000", "E040_N020", "E040_N020",
                "E060_N040", "E060_N040", "E080_N080"),
    tag = c(10L, 10L, 11L, 11L, 12L, 12L, 13L, 14L, 15L),
    stemtag = c(1L, 2L, 1L, 2L, 1L, 2L, 1L, 1L, 1L),
    stemtag1 = c(NA, NA, NA, NA, NA, NA, NA, 102L, NA),
    code6 = c("SEQUSE", "SEQUSE", "LITHDE", "LITHDE", "PSEUME", "PSEUME", "TOXIDI", "QUERAG",
              "UMBECA"),
    east_m = c(5, 5, 25, 27, 45, 47, 65, 70, 85),
    north_m = c(5, 5, 5, 5, 25, 25, 45, 50, 85),
    east_UTM = c(5, 5, 25, 27, 45, 47, 65, 70, 85) + 1000,
    north_UTM = c(5, 5, 5, 5, 25, 25, 45, 50, 85) + 2000,
    dsh1_mm = c(NA, NA, NA, NA, NA, NA, NA, NA, NA),
    dsh2_mm = NA_integer_,
    dsh3_mm = c(250L, 120L, 400L, 150L, 50L, 700L, 300L, NA, 99L),
    dsh1m_mm = c(NA, NA, NA, NA, NA, NA, NA, 200L, NA),
    date1 = c(NA, NA, NA, NA, NA, NA, NA, "12/8/06", NA),
    date2 = NA_character_,
    date3 = c("10/5/17", "10/5/17", "9/28/17", "9/28/17", "11/29/21", "11/29/21", "8/5/17", NA,
              "1/2/19"),
    status1 = c(NA, NA, NA, NA, NA, NA, NA, "living", NA),
    status2 = NA_character_,
    status3 = c("living", "living\t", "living", "living", "dead", "living", "living", NA,
                "living"),
    condition3 = c(NA, NA, "leaning", NA, "standing", NA, NA, NA, NA),
    condition1 = NA_character_, condition2 = NA_character_,
    irreg_dsh = c(NA, NA, NA, "irreg_dsh", NA, NA, NA, NA, NA),
    locfix = c(NA, NA, NA, NA, NA, NA, "loc_rand_inQ", NA, NA),
    stringsAsFactors = FALSE)
}

test_that("species groups and the paper's shrubs and lianas", {
  expect_equal(as.character(ucsc_species_group(c("SEQUSE", "LITHDE", "PSEUME", "QUERPA",
                                                 "UMBECA", NA))),
               c("redwood", "tanoak", "Douglas-fir", "other named trees", "other species",
                 "other species"))
  expect_equal(ucsc_shrub_liana(c("TOXIDI", "RHAMCA", "HEDEHE", "SEQUSE", "VACCOV", "XXXXXX")),
               c(TRUE, TRUE, TRUE, FALSE, TRUE, FALSE))
  expect_equal(ucsc_growth_form(c("HEDEHE", "SALILA", "ERIOJA", "XXXXXX")),
               c("liana", "shrub", "tree", "unclassed"))
  # Table 1 of the Forests paper: the totals the package's description gives.
  expect_equal(as.vector(table(UCSC_GROWTH_FORM)[c("tree", "shrub", "liana")]), c(13L, 18L, 3L))
  expect_length(UCSC_GROWTH_FORM, 34)
  expect_false(anyDuplicated(names(UCSC_GROWTH_FORM)) > 0)
})

test_that("diameter classes include their lower bounds", {
  expect_equal(ucsc_dbh_class(c(99, 100, 299, 300, 599, 600, NA)),
               c(NA, "10-30 cm", "10-30 cm", "30-60 cm", "30-60 cm", ">=60 cm", NA))
})

test_that("dates and statuses parse as stored", {
  expect_equal(ucsc_parse_date(c("12/8/06", "11/29/21", "2020-04-02", NA)),
               as.Date(c("2006-12-08", "2021-11-29", "2020-04-02", NA)))
  expect_equal(ucsc_clean_status(c("living\t", " dead", "", NA)), c("living", "dead", NA, NA))
  expect_equal(ucsc_parse_quadrat(c("E080_N160", "bad"))$qe, c(80, NA))
  expect_equal(ucsc_parse_quadrat("E080_N160")$qn, 160)
})

test_that("census boles carry the gate, the exclusions and FERP1 multi-stem rows", {
  B3 <- ucsc_census_boles(stem_fixture(), 3L)
  expect_equal(nrow(B3), 8)                               # tag 14 is FERP1-only
  expect_equal(B3[bole_id == "10-2", status], "living")   # trailing tab trimmed
  expect_true(B3[bole_id == "10-2", status_trimmed])
  expect_equal(B3$gate, c(TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, FALSE))
  expect_equal(B3$ref, c(TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE))
  expect_equal(B3[tag == 13, exclusion], "random_position")
  B1 <- ucsc_census_boles(stem_fixture(), 1L)
  expect_equal(B1$bole_id, "14-102")
  expect_equal(B1$dsh_mm, 200)
  expect_true(B1$gate)
  expect_equal(B1$date, as.Date("2006-12-08"))
})

test_that("individuals take a shared or primary position, else are unresolved", {
  I <- ucsc_individuals(ucsc_census_boles(stem_fixture(), 3L))
  setkey(I, tag)
  expect_equal(I[J(10L), position_rule], "shared_position")
  expect_equal(I[J(10L), n_gate_boles], 2L)
  expect_equal(I[J(11L), position_rule], "primary_stem")
  expect_equal(I[J(11L), x], 25)
  expect_equal(I[J(12L), position_rule], "shared_position")  # only the live stem passes
  expect_equal(I[J(12L), x], 47)
  expect_equal(I[J(13L), position_rule], "excluded_random_position")
  expect_false(15L %in% I$tag)
  expect_equal(I$ref, c(TRUE, TRUE, TRUE, FALSE))
  expect_equal(I[J(11L), dbh_class], "30-60 cm")             # largest gate-passing bole
  # Two live stems apart without a gate-passing primary: unresolved.
  F <- stem_fixture(); F$status3[5] <- "living"; F$dsh3_mm[5] <- 150L
  F$stemtag[5:6] <- c(3L, 2L)
  U <- ucsc_individuals(ucsc_census_boles(F, 3L))
  expect_equal(U[tag == 12, position_rule], "unresolved")
  expect_false(U[tag == 12, ref])
  # Boles of two species codes, one each: the alphabetically first code wins.
  T2 <- stem_fixture(); T2$code6[1:2] <- c("SEQUSE", "PSEUME")
  expect_equal(ucsc_individuals(ucsc_census_boles(T2, 3L))[tag == 10, code6], "PSEUME")
  T2$code6[1:2] <- c("PSEUME", "SEQUSE")
  expect_equal(ucsc_individuals(ucsc_census_boles(T2, 3L))[tag == 10, code6], "PSEUME")
  expect_equal(ucsc_individuals(ucsc_census_boles(T2, 3L))[tag == 10, n_species], 2L)
})

test_that("live-looking boles outside the gate are counted, not admitted", {
  F <- stem_fixture()
  F$status2 <- c(NA, NA, NA, NA, NA, NA, NA, NA, "living")
  F$dsh2_mm <- c(NA, NA, NA, NA, NA, NA, NA, NA, 120L)
  F$status3[9] <- "nodata"; F$dsh3_mm[9] <- NA
  F$dsh3_mm[3] <- NA                                     # tag 11 stem 1: living, no diameter
  og <- ucsc_outside_gate_live(F, 3L)
  expect_equal(og[["living_without_diameter"]], 1L)
  expect_equal(og[["nodata_after_gate_in_previous_census"]], 1L)
  expect_true(is.na(ucsc_outside_gate_live(F, 1L)[["nodata_after_gate_in_previous_census"]]))
})

test_that("the similarity fit recovers a rotation, scale and shift exactly", {
  set.seed(1)
  x <- runif(50, 0, 400); y <- runif(50, 0, 400)
  th <- -14.1 * pi / 180; s <- 1.0002
  E <- s * (cos(th) * x - sin(th) * y) + 582305.3
  N <- s * (sin(th) * x + cos(th) * y) + 4096649.8
  fit <- ucsc_fit_similarity(x, y, E, N)
  expect_equal(fit$rotation_ccw_deg, -14.1, tolerance = 1e-9)
  expect_equal(fit$scale, s, tolerance = 1e-12)
  expect_lt(fit$max_m, 1e-6)
  back <- ucsc_to_plot(fit, E, N)
  expect_equal(back$x, x, tolerance = 1e-9); expect_equal(back$y, y, tolerance = 1e-9)
  o <- ucsc_to_map(fit, 0, 0)
  expect_equal(c(o$E, o$N), c(582305.3, 4096649.8), tolerance = 1e-9)
})

test_that("the plausibility check compares corner, origin and rotation", {
  tn <- ucsc_true_north_azimuth(UCSC_CORNER$lat, UCSC_CORNER$lon)
  # Pinned to PROJ's grid convergence at the corner (0.55697 degrees, true
  # north west of grid north), computed independently of this helper.
  expect_lt(abs(tn - (-0.55697)), 1e-3)
  th <- -(UCSC_DECLINATION_2006 + tn) * pi / 180
  fit <- list(a = cos(th), b = sin(th), tx = UCSC_CORNER$E, ty = UCSC_CORNER$N, n = 2,
              scale = 1, rotation_ccw_deg = th * 180 / pi, rms_m = 0, p99_m = 0, max_m = 0)
  chk <- ucsc_frame_check(fit)
  expect_equal(chk$origin_vs_corner_m, 0, tolerance = 1e-9)
  expect_equal(chk$rotation_difference_deg, 0, tolerance = 1e-9)
  expect_true(is.finite(chk$corner_latlon_vs_utm_m))
})

test_that("rounding residuals and the projection's scale are as stated", {
  rr <- ucsc_rounding_residuals(0.01)
  expect_equal(unname(rr), c(0.01 * sqrt(1 / 6), 0.01 / sqrt(2)))
  expect_equal(ucsc_decimals(c("582305.3", "582310.25", "582311", NA, "")), 2L)
  sc <- ucsc_scale_check()
  expect_lt(abs(sc$grid_scale_factor - 0.99968), 2e-5)    # 82.5 km east of zone 10's meridian
  expect_lt(sc$combined_scale_factor_335m, sc$combined_scale_factor_296m)
  expect_lt(sc$combined_scale_factor_296m, sc$grid_scale_factor)
})

test_that("GPS times read as UTC and local flight spans", {
  utc <- as.POSIXct(c("2020-04-02 00:36:20", "2020-04-02 01:08:00"), tz = "UTC")
  t <- as.numeric(utc - as.POSIXct("1980-01-06", tz = "UTC"), units = "secs") - 1e9 + 18
  expect_equal(as.numeric(ucsc_gps_utc(t)), as.numeric(utc), tolerance = 1e-6)
  expect_equal(ucsc_flight_spans(t, "UTC"), "2020-04-02 00:36:20-01:08:00")
  expect_equal(ucsc_flight_spans(t, "America/Los_Angeles"), "2020-04-01 17:36:20-18:08:00")
  expect_true(is.na(ucsc_flight_spans(c(5e5, NA))))
})

test_that("a stored cloud is reused only under the transform it was cropped with", {
  fit <- list(a = 0.9674, b = -0.2532, tx = 582305.3, ty = 4096649.8)
  d <- ucsc_transform_digest(fit)
  expect_equal(nchar(d), 64)
  expect_false(identical(d, ucsc_transform_digest(modifyList(fit, list(tx = 582305.4)))))
  expect_equal(ucsc_cloud_reuse(list(transform_sha256 = d), d), "ok")
  expect_match(ucsc_cloud_reuse(list(transform_sha256 = "other"), d), "another transform")
  expect_match(ucsc_cloud_reuse(list(sha256 = "x"), d), "records no transform")
  # Adoption checks the stored pipeline's crop polygon itself.
  fit2 <- c(fit, scale = 1)
  cur <- sf::st_as_text(ucsc_plot_polygon(fit2, buffer = 20)[[1]], digits = 15)
  pipe <- list(list(type = "readers.ept"), list(type = "filters.crop", polygon = cur))
  same <- ucsc_crop_comparison(pipe, cur)
  expect_true(same$found && same$identical && same$matches)
  expect_equal(same$max_distance_m, 0)
  expect_equal(ucsc_cloud_reuse(list(sha256 = "x"), d, adopt = TRUE, crop = same), "adopt")
  moved <- sf::st_as_text(ucsc_plot_polygon(modifyList(fit2, list(tx = fit$tx + 0.01)),
                                            buffer = 20)[[1]], digits = 15)
  off <- ucsc_crop_comparison(list(list(type = "filters.crop", polygon = moved)), cur)
  expect_false(off$matches); expect_equal(off$max_distance_m, 0.01, tolerance = 1e-6)
  expect_match(ucsc_cloud_reuse(list(sha256 = "x"), d, adopt = TRUE, crop = off), "differs")
  expect_match(ucsc_cloud_reuse(list(sha256 = "x"), d, adopt = TRUE), "differs")
  none <- ucsc_crop_comparison(list(list(type = "readers.ept")), cur)
  expect_false(none$found || none$matches)
  sq <- sf::st_as_text(ucsc_plot_polygon(fit2)[[1]], digits = 15)
  expect_false(ucsc_crop_comparison(list(list(type = "filters.crop", polygon = sq)), cur)$matches)
  expect_match(ucsc_cloud_reuse(list(transform_sha256 = "other"), d, adopt = TRUE, crop = same),
               "another transform")
})

test_that("a pull compressed to point format 1 is checked field by field", {
  D <- data.table(X = 582300 + 0:9 + 0.01, Y = 4096600 + 0:9 * 2, Z = 300 + 0:9 / 10,
                  gpstime = 269823020.5 + c(0:8, 200000) * 0.37,   # one return days later
                  Intensity = as.integer(100 + 0:9), ReturnNumber = rep(1:2, 5),
                  NumberOfReturns = 2L, Classification = c(rep(1L, 8), 2L, 7L),
                  Withheld_flag = c(rep(FALSE, 9), TRUE))
  expect_true(ucsc_same_points(D, copy(D)))
  Z2 <- copy(D); Z2$gpstime[10] <- Z2$gpstime[10] + 1e-3
  expect_false(ucsc_same_points(D, Z2))
  expect_false(ucsc_same_points(D, D[1:9]))
  expect_false(ucsc_same_points(D, NULL))
  skip_if(!nzchar(Sys.which("pdal")), "PDAL not installed")
  d <- tempfile("laz1"); dir.create(d)
  las <- file.path(d, "in.las"); laz <- file.path(d, "out.laz")
  # The uncompressed file uses the pull's centimetre grid, as the real pull does.
  crop <- c(582300, 4096600, 582310, 4096620)
  h <- rlas::header_create(D); g <- .ofo_las_grid(crop)
  h[["X offset"]] <- g$offset_x; h[["Y offset"]] <- g$offset_y; h[["Z offset"]] <- g$offset_z
  h[["X scale factor"]] <- h[["Y scale factor"]] <- h[["Z scale factor"]] <- 0.01
  suppressWarnings(rlas::write.las(las, h, D))
  pipe <- ofo_pdal_laz_pipeline(las, laz, crop)
  writeLines(jsonlite::toJSON(pipe, auto_unbox = TRUE, digits = NA), file.path(d, "p.json"))
  rc <- system2("pdal", c("pipeline", shQuote(file.path(d, "p.json"))), stdout = FALSE,
                stderr = FALSE)
  expect_equal(rc, 0L)
  rd <- function(f) suppressWarnings(data.table::as.data.table(rlas::read.las(f, select = "xyztircnw")))
  expect_equal(rlas::read.lasheader(laz)[["Point Data Format ID"]], 1L)
  expect_true(ucsc_same_points(rd(las), rd(laz)))
  expect_equal(rd(laz)$gpstime, D$gpstime)
})

test_that("the decide step refuses stale dates, transforms and clouds", {
  d <- "abc"
  srec <- list(ql1_date_source = "gps", ql1_flight_date = "2020-04-02")
  lrec <- list(transform_sha256 = d)
  clouds <- list(A = list(transform_sha256 = d, sha256 = "s1"),
                 B = list(transform_sha256 = d, sha256 = "s2"))
  fl <- data.frame(flight = c("A", "B"), stored_sha256 = c("s1", "s2"))
  f <- as.Date("2020-04-02")
  expect_length(ucsc_decide_problems(srec, lrec, d, clouds, fl, f), 0)
  expect_match(ucsc_decide_problems(modifyList(srec, list(ql1_date_source = "fallback")), lrec, d,
                                    clouds, fl, f), "flight date")
  expect_match(ucsc_decide_problems(srec, lrec, d, clouds, fl, f + 1), "flight date")
  expect_match(ucsc_decide_problems(srec, list(transform_sha256 = "x"), d, clouds, fl, f),
               "lidar step measured with another transform")
  c2 <- clouds; c2$B$transform_sha256 <- NULL
  expect_match(ucsc_decide_problems(srec, lrec, d, c2, fl, f), "B was cropped")
  c3 <- clouds; c3$A$sha256 <- "s9"
  expect_match(ucsc_decide_problems(srec, lrec, d, c3, fl, f), "not the stored one")
  expect_match(ucsc_decide_problems(srec, lrec, d, clouds["A"], fl, f), "no pull record for B")
  ok <- list(A = list(matches = TRUE), B = list(matches = TRUE))
  expect_length(ucsc_decide_problems(srec, lrec, d, clouds, fl, f, ok), 0)
  expect_match(ucsc_decide_problems(srec, lrec, d, clouds, fl, f,
                                    list(A = list(matches = TRUE), B = list(matches = FALSE))),
               "B: the stored crop polygon")
})

test_that("the IGRF evaluation reproduces a dipole and interpolates epochs", {
  cf <- data.frame(gh = c("g", "g", "h"), n = c(1L, 1L, 1L), m = c(0L, 1L, 1L),
                   value = c(-30000, 0, 1000))
  f <- ucsc_igrf_field(cf, 0, 0, 0)
  expect_equal(f$D, atan2(-1000, 30000) * 180 / pi, tolerance = 1e-10)
  expect_equal(f$X, 30000 * (6371.2 / 6378.137)^3, tolerance = 1e-10)
  expect_equal(ucsc_igrf_field(cf[1, ], 37, -122, 0)$D, 0)          # axial dipole: no declination
  tf <- tempfile(fileext = ".txt")
  writeLines(c("# test", "c/s deg ord IGRF IGRF SV", "g/h n m 2000.0 2005.0 2005-10",
               "g  1  0 -100 -200 -10", "h  1  1 10 20 2"), tf)
  M <- ucsc_read_igrf(tf)
  expect_equal(M$epochs, c(2000, 2005))
  expect_equal(ucsc_igrf_coeffs(M, 2001)$value, c(-120, 12))
  expect_equal(ucsc_igrf_coeffs(M, 2007)$value, c(-220, 24))
  expect_error(ucsc_igrf_coeffs(M, 1999), "first epoch")
  expect_equal(ucsc_decimal_year("2006-07-01"), 2006 + 181 / 365)
})

test_that("cells keep the matching radius from the boundary and pick the best phase", {
  g <- ucsc_cell_grid()
  expect_equal(nrow(g), 81)
  expect_equal(unique(c(g$phase_e, g$phase_n)), 20)
  expect_equal(range(g$x0), c(20, 340))
  expect_true(all(g$x0 >= 4 & g$x1 <= 396 & g$y0 >= 4 & g$y1 <= 396))
  g0 <- ucsc_cell_grid(margin = 0)
  expect_equal(nrow(g0), 100)
  expect_equal(unique(c(g0$phase_e, g0$phase_n)), 0)
  expect_equal(g$cell_id[1], "E020_N020")
})

test_that("cell membership includes lower edges and excludes upper ones", {
  g <- ucsc_cell_grid()
  expect_equal(ucsc_assign_cells(c(20, 59.99, 60, 19.99, 380, NA), c(20, 20, 20, 30, 30, 30), g),
               c("E020_N020", "E020_N020", "E060_N020", NA, NA, NA))
  cc <- ucsc_cell_counts(g[1:2, ], c("E020_N020", "E020_N020", "E060_N020", NA),
                         c("10-30 cm", ">=60 cm", "30-60 cm", "10-30 cm"))
  expect_equal(cc$n, c(2L, 1L))
  expect_equal(cc$n_10_30_cm, c(1L, 0L))
  expect_equal(cc$n_ge60_cm, c(1L, 0L))
  expect_equal(cc$n_30_60_cm, c(0L, 1L))
})

test_that("quadrats without rows are listed", {
  q <- sprintf("E%03d_N%03d", rep(seq(0, 380, 20), 20), rep(seq(0, 380, 20), each = 20))
  expect_length(ucsc_empty_quadrats(q), 0)
  expect_equal(ucsc_empty_quadrats(q[-c(1, 400)]), c("E000_N000", "E380_N380"))
})

test_that("the buffered plot polygon contains the whole 20 m buffer", {
  fit <- list(a = cos(0.3), b = sin(0.3), tx = 582305, ty = 4096650, scale = 1)
  pol <- ucsc_plot_polygon(fit, buffer = 20)
  ang <- seq(0, 2 * pi, length.out = 721)
  # Points 19.99 m from each corner, all around: inside.
  for (cx in c(0, 400)) for (cy in c(0, 400)) {
    m <- ucsc_to_map(fit, cx + 19.99 * cos(ang), cy + 19.99 * sin(ang))
    p <- sf::st_as_sf(data.frame(E = m$E, N = m$N), coords = c("E", "N"), crs = UCSC_EPSG)
    expect_true(all(lengths(sf::st_intersects(p, pol)) > 0))
  }
  expect_equal(ucsc_dist_to_square(c(-3, 200, 403, 410), c(-4, 200, 200, 410), fit),
               c(5, 0, 3, sqrt(200)))
})

test_that("the pull keeps every class and writes uncompressed LAS", {
  p <- ucsc_pull_pipeline("https://x/ept.json", "POLYGON((0 0,1 0,1 1,0 0))", 32610,
                          "POLYGON((0 0,1 0,1 1,0 0))", "out.las",
                          list(scale_x = 0.01, scale_y = 0.01, scale_z = 0.01, offset_x = 0,
                               offset_y = 0, offset_z = 0))
  types <- vapply(p, `[[`, "", "type")
  expect_equal(types, c("readers.ept", "filters.reprojection", "filters.crop", "writers.las"))
  expect_false(any(types %in% c("filters.range", "filters.expression")))
  expect_equal(p[[1]]$polygon, "POLYGON((0 0,1 0,1 1,0 0))")
  expect_equal(p[[4]]$dataformat_id, 6)
  expect_null(p[[4]]$compression)
})

test_that("cloud measurements drop noise and withheld returns and count per cell", {
  fit <- list(a = 1, b = 0, tx = 500000, ty = 4000000, scale = 1)
  g <- expand.grid(x = seq(-19, 419, by = 2), y = seq(-19, 419, by = 2))
  n <- nrow(g)
  t0 <- as.numeric(as.POSIXct("2020-04-02 18:00:00", tz = "UTC") -
                     as.POSIXct("1980-01-06", tz = "UTC"), units = "secs") - 1e9 + 18
  D <- data.table(X = g$x + fit$tx, Y = g$y + fit$ty, gpstime = t0,
                  ReturnNumber = rep(c(1L, 2L), length.out = n), NumberOfReturns = 2L,
                  Classification = 1L, Withheld_flag = FALSE)
  extra <- data.table(X = fit$tx + c(100.5, 101.5, 102.5), Y = fit$ty + 100.5, gpstime = t0,
                      ReturnNumber = 1L, NumberOfReturns = 1L,
                      Classification = c(7L, 18L, 2L), Withheld_flag = c(FALSE, FALSE, TRUE))
  D <- rbind(D, extra)
  cells <- ucsc_cell_grid()
  m <- ucsc_measure_cloud(D, fit, cells)
  s <- m$summary
  in_plot <- sum(g$x >= 0 & g$x <= 400 & g$y >= 0 & g$y <= 400)
  expect_equal(s$n_kept_plot, in_plot)
  expect_equal(s$dens_all, in_plot / 160000)
  expect_equal(s$n_first_kept_plot, sum((g$x >= 0 & g$x <= 400 & g$y >= 0 & g$y <= 400) &
                                          rep(c(TRUE, FALSE), length.out = n)))
  expect_equal(s$noise_share_plot, 2 / (in_plot + 3))
  expect_equal(s$withheld_share_plot, 1 / (in_plot + 3))
  expect_equal(s$coverage_share, 1)
  expect_equal(s$flown_from, "2020-04-02")
  expect_equal(s$n_flight_days, 1L)
  expect_equal(m$cells$n_all[1], 400L)                # 20 x 20 points of a 40 m cell
  expect_equal(m$cells$dens_all[1], 400 / 1600)
  cl <- m$classes[m$classes$area == "plot", ]
  expect_equal(cl$n[cl$class == 7L], 1L)
  expect_equal(cl$n_withheld[cl$class == 2L], 1L)
  # Ground heights come from kept class-2 returns only.
  expect_true(is.na(s$ground_z_median))
  D3 <- copy(D)[, Z := 350]
  D3[Classification == 2L, `:=`(Withheld_flag = FALSE, Z = 300)]
  expect_equal(ucsc_measure_cloud(D3, fit, cells)$summary$ground_z_median, 300)
  # A hole of one 5 m cell inside the plot is seen as an empty coverage cell.
  hole <- D$X >= fit$tx + 200 & D$X < fit$tx + 205 & D$Y >= fit$ty + 200 & D$Y < fit$ty + 205
  m2 <- ucsc_measure_cloud(D[!hole], fit, cells)
  expect_equal(m2$summary$coverage_cells - m2$summary$coverage_cells_hit, 1L)
  expect_true(m2$empty_cells$in_plot)
})

test_that("criteria read as declared and the decision follows them", {
  expect_false(ucsc_criterion_a(TRUE, NA))
  expect_true(ucsc_criterion_a(TRUE, 2))
  expect_false(ucsc_criterion_a(TRUE, 2.5))
  expect_false(ucsc_criterion_a(FALSE, 0.5))
  expect_true(ucsc_criterion_b(c(0.995, 1), c(20, 3)))
  expect_false(ucsc_criterion_b(c(0.98, 1), c(20, 3)))
  expect_false(ucsc_criterion_b(c(1, 1), c(20, NA)))
  c1 <- ucsc_criterion_c(c(rep(6, 30), rep(5, 10)), c(rep(6, 29), rep(9, 1), rep(1, 10)))
  expect_true(c1$holds)
  c2 <- ucsc_criterion_c(rep(10, 40), c(rep(6, 29), rep(5, 11)))
  expect_false(c2$holds); expect_equal(c2$cells_individuals, 29)
  f <- as.Date("2020-04-02")
  expect_true(ucsc_criterion_d(f - 1461, f + 1461, f)$holds)
  expect_false(ucsc_criterion_d(f - 1462, f, f)$holds)
  expect_equal(ucsc_decision(FALSE, TRUE, TRUE, TRUE)$decision, "no-go")
  expect_equal(ucsc_decision(TRUE, TRUE, FALSE, TRUE),
               list(decision = "hold", failed = "c"))
  expect_equal(ucsc_decision(TRUE, TRUE, TRUE, TRUE)$decision, "go")
  expect_equal(ucsc_decision(NA, TRUE, TRUE, TRUE)$decision, "no-go")
})

test_that("the census nearest the flight is chosen by median date", {
  cd <- data.table(census = 1:3, median = as.Date(c("2007-04-01", "2013-01-01", "2019-06-01")))
  expect_equal(ucsc_nearest_census(cd, as.Date("2020-04-02")), 3L)
  expect_equal(ucsc_nearest_census(cd, as.Date("2012-01-01")), 2L)
  expect_equal(ucsc_gap_years(as.Date("2019-04-02"), as.Date("2020-04-01")), 365 / 365.25)
})
