source(file.path("..", "..", "scripts", "neon_spatial_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "neon_acquisition_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "site_extension_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "repeat_flight_lib.R"), local = TRUE)

# A LAS public header block with the fields the parser reads; the rest zero.
las_bytes <- function(minor = 3L, fmt = 3L, n = 1000, by_ret = c(600, 300, 100, 0, 0),
                      ext = NULL, encoding = 1L, vlrs = raw(0), n_vlr = 0L,
                      bbox = c(0, 1000, 0, 1000)) {
  size <- if (minor >= 4L) 375L else if (minor == 3L) 235L else 227L
  r <- raw(size)
  put <- function(off, bytes) r[off + seq_along(bytes)] <<- bytes
  u <- function(x, n) as.raw(as.numeric(x) %/% 256^(0:(n - 1)) %% 256)
  put(0, charToRaw("LASF")); put(6, u(encoding, 2))
  put(24, as.raw(c(1L, minor)))
  put(26, charToRaw("Fixture system")); put(58, charToRaw("Fixture software"))
  put(90, u(200, 2)); put(92, u(2022, 2)); put(94, u(size, 2))
  put(96, u(size + length(vlrs), 4)); put(100, u(n_vlr, 4))
  put(104, as.raw(fmt + 128L)); put(107, u(if (is.null(ext)) n else 0, 4))
  for (i in 1:5) put(111 + 4 * (i - 1), u(if (is.null(ext)) by_ret[i] else 0, 4))
  put(179, writeBin(bbox[2], raw(), size = 8, endian = "little"))
  put(187, writeBin(bbox[1], raw(), size = 8, endian = "little"))
  put(195, writeBin(bbox[4], raw(), size = 8, endian = "little"))
  put(203, writeBin(bbox[3], raw(), size = 8, endian = "little"))
  if (minor >= 4L) {
    put(247, u(n, 8))
    e <- c(ext, rep(0, 15 - length(ext)))
    for (i in 1:15) put(255 + 8 * (i - 1), u(e[i], 8))
  }
  c(r, vlrs)
}
vlr_bytes <- function(user, id, data) {
  u <- function(x, n) as.raw(as.numeric(x) %/% 256^(0:(n - 1)) %% 256)
  h <- raw(54)
  h[3:(2 + nchar(user))] <- charToRaw(user)
  h[19:20] <- u(id, 2); h[21:22] <- u(length(data), 2)
  c(h, data)
}
geokey_bytes <- function(keys) {         # keys: matrix of key, location, count, value
  v <- c(1, 1, 0, nrow(keys), t(keys))
  unlist(lapply(v, function(x) as.raw(x %/% 256^(0:1) %% 256)))
}

test_that("LAS 1.3 headers are parsed from their first bytes", {
  h <- rf_las_header(las_bytes())
  expect_equal(h$version, "1.3")
  expect_equal(h$point_format, 3L)
  expect_true(h$compressed)
  expect_equal(h$n_points, 1000)
  expect_equal(h$by_return, c(600, 300, 100, 0, 0))
  expect_true(h$adjusted_gps)
  expect_equal(h$system_identifier, "Fixture system")
  expect_equal(c(h$min_x, h$max_x), c(0, 1000))
  expect_false(rf_las_header(las_bytes(encoding = 0L))$adjusted_gps)
  expect_error(rf_las_header(charToRaw("not a las file")), "Not a LAS header")
})

test_that("LAS 1.4 headers use the 64-bit counts, not the zero legacy fields", {
  h <- rf_las_header(las_bytes(minor = 4L, fmt = 6L, n = 5e9, ext = c(3e9, 1.5e9, 0.5e9)))
  expect_equal(h$n_points, 5e9)
  expect_equal(h$by_return[1:3], c(3e9, 1.5e9, 0.5e9))
  expect_length(h$by_return, 15)
  expect_error(rf_las_header(las_bytes(minor = 4L)[1:300]), "truncated")
})

test_that("coordinate systems come from GeoTIFF keys or a compound WKT record", {
  gk <- geokey_bytes(rbind(c(1024, 0, 1, 1), c(3072, 0, 1, 32610), c(4096, 0, 1, 5703)))
  raw <- las_bytes(vlrs = vlr_bytes("LASF_Projection", 34735, gk), n_vlr = 1L)
  h <- rf_las_header(raw)
  crs <- rf_crs(rf_vlrs(raw, h$header_size, h$n_vlr))
  expect_equal(crs$horizontal_epsg, 32610L)
  expect_equal(crs$vertical_epsg, 5703L)
  expect_equal(crs$crs_source, "geokeys")
  wkt <- paste0('COMPD_CS["WGS 84 / UTM zone 11N + NAVD88 height",PROJCS["WGS 84 / UTM zone 11N",',
                'GEOGCS["WGS 84",DATUM["WGS_1984",AUTHORITY["EPSG","6326"]],AUTHORITY["EPSG","4326"]],',
                'UNIT["metre",1,AUTHORITY["EPSG","9001"]],AUTHORITY["EPSG","32611"]],',
                'VERT_CS["NAVD88 height",VERT_DATUM["North American Vertical Datum 1988",2005],',
                'UNIT["metre",1],AUTHORITY["EPSG","5703"]]]')
  raw <- las_bytes(vlrs = vlr_bytes("LASF_Projection", 2112, charToRaw(wkt)), n_vlr = 1L)
  crs <- rf_crs(rf_vlrs(raw, rf_las_header(raw)$header_size, 1))
  expect_equal(crs$horizontal_epsg, 32611L)
  expect_equal(crs$vertical_epsg, 5703L)
  expect_equal(crs$vertical_name, "NAVD88 height")
  expect_equal(crs$crs_source, "wkt")
  none <- rf_crs(list())
  expect_equal(none$crs_source, "none")
  expect_true(is.na(none$horizontal_epsg))
})

test_that("a WKT block without its own authority yields no EPSG code", {
  b <- rf_wkt_block('PROJCS["local",UNIT["metre",1,AUTHORITY["EPSG","9001"]]]', "PROJCS")
  expect_true(is.na(rf_wkt_id(b)$epsg))
  expect_equal(rf_wkt_id(b)$name, "local")
  expect_true(is.na(rf_wkt_block("GEOGCS[]", "PROJCS")))
})

test_that("header densities divide by the nominal tile and by the bounding box", {
  h <- rf_las_header(las_bytes(n = 2e7, by_ret = c(1e7, 6e6, 4e6, 0, 0), bbox = c(0, 1000, 0, 500)))
  row <- rf_header_row(h, rf_crs(list()))
  expect_equal(row$all_density, 20)
  expect_equal(row$first_density, 10)
  expect_equal(row$first_density_bbox, 20)
  expect_equal(row$creation, "2022-200")
})

test_that("the L3 sensor statement is read, ligature loss and date forms included", {
  s <- rf_report_statement(c("ing the site termed 2023 SOAP 7, flown with Teledyne Optech Galaxy",
                             "Prime 5060445 as part of payload P1C1 on dates", "2023070615, 2023070714. The"))
  expect_equal(s$instrument, "Teledyne Optech Galaxy Prime 5060445")
  expect_equal(s$payload, "P1C1")
  expect_equal(s$dates, c("2023070615", "2023070714"))
  s <- rf_report_statement("the site, own with RIEGL LASER MEASUREMENT SYSTEMS Q780 2220855 as part of payload P3C1 on dates 2018070816.")
  expect_equal(s$instrument, "RIEGL LASER MEASUREMENT SYSTEMS Q780 2220855")
  s <- rf_report_statement("flown with Optech Galaxy as part of payload P1 on date(s) 2022071215, 2022071415, 2022071121.")
  expect_equal(s$dates, c("2022071215", "2022071415", "2022071121"))
  s <- rf_report_statement("flown with Riegl Q780 as part of payload P3 on date(s) .")
  expect_equal(s$instrument, "Riegl Q780"); expect_length(s$dates, 0)
  expect_true(is.na(rf_report_statement("no statement here")$instrument))
})

test_that("sensor models drop maker and serial number", {
  expect_equal(rf_sensor_split("Teledyne Optech Galaxy Prime 5060445"), list(model = "Galaxy Prime", unit = "5060445"))
  expect_equal(rf_sensor_split("RIEGL LASER MEASUREMENT SYSTEMS Q780 2220855")$model, "Q780")
  expect_equal(rf_sensor_split("Optech, Inc Gemini 12SEN311"), list(model = "Gemini", unit = "12SEN311"))
  expect_equal(rf_sensor_split("Riegl Q780"), list(model = "Q780", unit = NA_character_))
  expect_equal(rf_sensor_split("Optech Galaxy"), list(model = "Galaxy", unit = NA_character_))
  expect_true(rf_same_model("Galaxy Prime", "GALAXY PRIME"))
  expect_false(rf_same_model("Galaxy", "Galaxy Prime"))
  expect_false(rf_same_model(NA, "Q780"))
})

test_that("a statement without serial takes the instrument of a flight sharing a mission", {
  f <- data.frame(label = c("WREF 2022-07", "ABBY 2022-07", "SOAP 2023-07"),
                  instrument = c("Optech Galaxy", "Teledyne Optech Galaxy Prime 5060445", "Riegl Q780 2220855"),
                  missions = c("2022071121_P1C1;2022071215_P1C1", "2022071115_P1C1;2022071215_P1C1",
                               "2023070615_P1C1"), stringsAsFactors = FALSE)
  r <- rf_resolve_instruments(f)
  expect_equal(r$instrument_used, c("Teledyne Optech Galaxy Prime 5060445",
                                    "Teledyne Optech Galaxy Prime 5060445", "Riegl Q780 2220855"))
  expect_match(r$instrument_source[1], "2022071215_P1C1 with ABBY 2022-07")
  f$missions[2] <- "2022071115_P1C1"          # no shared mission: left as stated
  expect_equal(rf_resolve_instruments(f)$instrument_used[1], "Optech Galaxy")
})

test_that("datum statements and the vertical correction are read", {
  d <- rf_report_datum(c("All products are referenced to the ITRF00 datum and projected.",
                         "LMS output coordinate system: ITRF00_UTM11N_Geoid12a Flight plan: x",
                         "Vertical datum correction (m)", "", "0.614"))
  expect_equal(d$datum, "ITRF00")
  expect_equal(d$output_crs, "ITRF00_UTM11N_Geoid12a")
  expect_equal(d$vertical_correction_m, 0.614)
  expect_true(is.na(rf_report_datum("nothing")$vertical_correction_m))
  expect_equal(rf_report_device("LMS instrument folder: D:\\2021\\LMS\\Galaxy5060445\nnext"),
               "folder Galaxy5060445")
})

test_that("classified tiles keep the colorized cloud of a key and drop flight lines", {
  f <- data.frame(name = c("NEON_D17_SJER_DP1_256000_4106000_classified_point_cloud_colorized.laz",
                           "NEON_D17_SJER_DP1_256000_4106000_classified_point_cloud.laz",
                           "NEON_D17_SJER_DP1_257000_4106000_classified_point_cloud.laz",
                           "NEON_D17_SJER_DP1_L001-1_2021033118_unclassified_point_cloud.laz",
                           "2021_SJER_5_L3_discrete_lidar_processing.pdf"),
                  size = 1:5, crc32c = letters[1:5], stringsAsFactors = FALSE)
  k <- rf_classified_files(f)
  expect_equal(k$name, f$name[c(1, 3)])
  expect_equal(neon_tile_index(k, "DP1.30003.001")$key, c("256000_4106000", "257000_4106000"))
})

test_that("the later flight is the earliest year's month covering most clips", {
  expect_equal(rf_later_months(c("2019-07", "2021-07", "2023-07", "2023-06", "2024-06")),
               c("2023-06", "2023-07"))
  expect_length(rf_later_months(c("2019-07", "2021-07")), 0)
  expect_equal(rf_choose_month(data.frame(month = c("2023-06", "2023-07"), plots_covered = c(0, 18))), "2023-07")
  expect_equal(rf_choose_month(data.frame(month = c("2023-07", "2023-06"), plots_covered = c(5, 5))), "2023-06")
})

test_that("cores crossing a tile edge list both tiles", {
  pop <- data.frame(plotID = c("A", "B"), easting = c(256990, 256500), northing = c(4106500, 4106500),
                    core_half = c(20, 10))
  ct <- rf_core_tiles(pop)
  expect_equal(ct$key[ct$plotID == "A"], c("256000_4106000", "257000_4106000"))
  expect_equal(ct$key[ct$plotID == "B"], "256000_4106000")
  expect_equal(rf_centre_key(256990, 4106500), "256000_4106000")
})

test_that("GPS times convert to UTC dates only for adjusted standard time", {
  utc <- as.POSIXct("2022-07-12 15:30:00", tz = "UTC")
  gps <- as.numeric(utc) - as.numeric(as.POSIXct("1980-01-06", tz = "UTC")) + RF_LEAP_SECONDS - 1e9
  expect_equal(rf_gps_utc(gps, TRUE), utc)
  dd <- rf_gps_dates(c(gps, gps + 86400, gps + 86400), TRUE)
  expect_equal(dd$date, c("2022-07-12", "2022-07-13"))
  expect_equal(dd$points, c(1, 2))
  expect_true(is.na(rf_gps_dates(c(1, 2), FALSE)$date))
})

test_that("merged pulses are distinct times holding several first returns", {
  expect_equal(rf_merged_share(c(1, 1, 2, 3), c(1L, 2L, 1L, 1L)), 0)
  expect_equal(rf_merged_share(c(1, 1, 2, 2), c(1L, 1L, 1L, 2L)), 0.5)
  expect_equal(rf_merged_share(c(1.0000001, 1.0000004), c(1L, 1L)), 1)   # same microsecond
  expect_true(is.na(rf_merged_share(c(1, 2), c(2L, 2L))))
})

test_that("core density counts returns inside the square core", {
  d <- rf_core_density(c(0, 5, 10.5, 0), c(0, 0, 0, 9), c(1L, 2L, 1L, 1L), 0, 0, 10)
  expect_equal(d[["n"]], 3)
  expect_equal(d[["all"]], 3 / 400)
  expect_equal(d[["first"]], 2 / 400)
})

test_that("plant statuses are grouped, and a tree is live when any bole is", {
  expect_equal(rf_status_group(c("Live", "Live, broken bole", "Dead, broken bole", "Standing dead",
                                 "Downed", "Removed", "Lost, burned", "No longer qualifies", NA, "x")),
               c("live", "live", "dead", "dead", "dead", "removed", "lost", "no_longer_qualifies",
                 "missing", "other"))
  ai <- data.frame(individualID = c("a", "a", "b", "b"), date = c("2022-08-01", "2022-08-01", "2022-08-01", "2023-08-01"),
                   eventID = "e", plantStatus = c("Standing dead", "Live", "Removed", "Live"),
                   release = c("RELEASE-2026", "RELEASE-2026", "RELEASE-2026", "PROVISIONAL"))
  days <- rf_tree_days(ai, c("a", "b"))
  expect_equal(days$group, c("live", "removed", "live"))
  expect_equal(days$release, c("RELEASE-2026", "RELEASE-2026", "PROVISIONAL"))
})

test_that("stem changes are placed between the flights or after the later one", {
  days <- data.frame(individualID = c("a", "a", "b", "b", "c", "d"),
                     d = as.Date(c("2021-09-01", "2022-08-01", "2021-09-01", "2024-08-01", "2019-08-01", "2022-08-01")),
                     eventID = "e", group = c("live", "dead", "live", "dead", "live", "live"), release = "R")
  stems <- data.frame(individualID = c("a", "b", "c", "d"), plotID = "P")
  ch <- rf_stem_changes(days, stems, as.Date("2021-07-01"), as.Date("2023-07-01"))
  expect_equal(ch$timing, c("changed_between_flights", "changed_after_later_flight_start",
                            "no_record_after_flight", "live_at_every_record"))
  expect_equal(ch$first_not_live_status, c("dead", "dead", NA, NA))
})

test_that("the confirming census is the earliest event with enough live 2021 stems", {
  ids <- paste0("s", 1:7)
  days <- rbind(data.frame(individualID = ids, d = as.Date("2023-08-01"), eventID = "e23",
                           group = c(rep("live", 5), "dead", "dead"), release = "R"),
                data.frame(individualID = ids, d = as.Date("2024-08-01"), eventID = "e24",
                           group = "live", release = "R"),
                data.frame(individualID = ids, d = as.Date("2022-08-01"), eventID = "e22",
                           group = "live", release = "R"))
  stems <- data.frame(individualID = ids, plotID = "P")
  cc <- rf_confirming_census(days, stems, 2023)
  expect_equal(cc$events_from_year, 2L)
  expect_equal(cc$confirming_event, "e24")
  expect_equal(cc$n_live_confirm, 7L)
  cc <- rf_confirming_census(days, rbind(stems, data.frame(individualID = "z", plotID = "Q")), 2025)
  expect_true(all(is.na(cc$confirming_event)))
  expect_equal(cc$events_from_year, c(0L, 0L))
})

test_that("disturbance records count only inside each plot's window", {
  ai <- data.frame(plotID = c("P", "P", "P", "Q", "Q"), individualID = c("a", "b", "c", "d", "e"),
                   date = c("2022-08-01", "2020-08-01", "2022-09-01", "2022-08-01", "2025-08-01"),
                   remarks = c("Thinning in plot", "Harvested", NA, "Self-thinning", NA),
                   plantStatus = c("Live", "Live", "Removed", "Live", "Lost, burned"))
  end <- as.Date(c(P = "2023-07-31", Q = "2023-07-31"))
  d <- rf_plot_disturbance(ai, c("P", "Q"), as.Date("2021-07-01"), end)
  expect_equal(d$remark_records, c(1L, 0L))
  expect_equal(d$removed_individuals, c(1L, 0L))
  expect_equal(d$burned_individuals, c(0L, 0L))
  end[["Q"]] <- as.Date("2025-12-31")
  expect_equal(rf_plot_disturbance(ai, "Q", as.Date("2021-07-01"), end)$burned_individuals, 1L)
})

test_that("the flight reading follows the declared factor and sensor rule", {
  expect_equal(rf_flight_reading("Galaxy Prime", "Galaxy Prime", 10, 12), "like-for-like")
  expect_equal(rf_flight_reading("Galaxy Prime", "Galaxy Prime", 10, 15), "like-for-like")
  expect_equal(rf_flight_reading("Galaxy Prime", "Galaxy Prime", 15, 10), "like-for-like")
  expect_equal(rf_flight_reading("Q780", "Galaxy Prime", 9, 11), "repeat with a sensor change")
  expect_equal(rf_flight_reading("Q780", "Galaxy Prime", 9, 14), "different density")
  expect_equal(rf_flight_reading("Galaxy Prime", "Galaxy Prime", 10, 6.5), "different density")
  expect_equal(rf_flight_reading(NA, "Galaxy Prime", 10, 10), "not determined")
  expect_equal(rf_flight_reading("Q780", "Q780", NA, 10), "not determined")
  expect_equal(rf_supported_rungs(18, 30), c(8, 4, 3.2, 2, 1))
  expect_equal(rf_supported_rungs(5, 30), c(4, 3.2, 2, 1))
})

test_that("the reference and site readings follow the declared thresholds", {
  p <- data.frame(undisturbed = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE),
                  n_live_confirm = c(6, 7, 6, 9, 5, 20))
  r <- rf_reference_reading(p)
  expect_equal(r$plots_confirmed, 4L)
  expect_equal(r$reading, "not confirmed for the later epoch")
  p$n_live_confirm[5] <- 6
  expect_equal(rf_reference_reading(p)$reading, "confirmed")
  expect_equal(rf_reference_reading(data.frame(undisturbed = TRUE, n_live_confirm = NA))$plots_confirmed, 0L)
  expect_equal(rf_site_decision("like-for-like", "confirmed"), list(decision = "go", reason = NA_character_))
  expect_equal(rf_site_decision("repeat with a sensor change", "confirmed")$decision, "go")
  h <- rf_site_decision("different density", "not confirmed for the later epoch")
  expect_equal(h$decision, "hold")
  expect_match(h$reason, "flight reading: different density; reference reading")
})

test_that("released and corrected fields compare by value, numbers numerically", {
  rel <- data.frame(plotID = c("P", "Q"), eventID = c("e1", "e2"), totalSampledAreaTrees = c(800, 400),
                    subplotsSampled = c("21_400|23_400", "31_400"), stringsAsFactors = FALSE)
  cor <- data.frame(plotID = "P", eventID = "e1", totalSampledAreaTrees = "800.0",
                    subplotsSampled = "21_400", stringsAsFactors = FALSE)
  x <- rf_compare_fields(rel, cor, c("totalSampledAreaTrees", "subplotsSampled", "absentField"))
  expect_equal(x$status, c("same", "differs", "same", "no corrected row", "no corrected row",
                           "no corrected row"))
  expect_equal(nrow(rf_compare_fields(rel, cor[0, ], "subplotsSampled")), 2)
})

test_that("extended variable-length records carry a coordinate system too", {
  u <- function(x, n) as.raw(as.numeric(x) %/% 256^(0:(n - 1)) %% 256)
  wkt <- charToRaw('PROJCS["WGS 84 / UTM zone 10N",UNIT["metre",1],AUTHORITY["EPSG","32610"]]')
  h <- raw(60)
  h[3:(2 + nchar("LASF_Projection"))] <- charToRaw("LASF_Projection")
  h[19:20] <- u(2112, 2); h[21:28] <- u(length(wkt), 8)
  ev <- rf_vlrs(c(h, wkt), 0, 1, extended = TRUE)
  expect_equal(ev[[1]]$record_id, 2112)
  expect_equal(rf_crs(ev)$horizontal_epsg, 32610L)
  expect_error(rf_vlrs(c(h, wkt[1:5]), 0, 1, extended = TRUE), "truncated")
})

test_that("site-management rows count for a plot through any of its sampling locations", {
  loc <- "SOAP, SOAP_002.basePlot.all, SOAP_020.tickPlot.tck, SOAP_0201.basePlot.all"
  expect_equal(rf_named_locations("SOAP_020", loc), "SOAP_020.tickPlot.tck")
  expect_equal(rf_named_locations("SOAP_002", loc), "SOAP_002.basePlot.all")
  expect_equal(rf_named_locations("SOAP_003", loc), "")
  expect_equal(rf_named_locations("ABBY_014", "ABBY_014.mammalGrid.mam"), "ABBY_014.mammalGrid.mam")
  expect_equal(rf_named_locations("SOAP_020", NA), "")
})

test_that("the disturbance window ends at the later flight's month or the confirming census", {
  expect_equal(rf_window_end("2022-07", NA), as.Date("2022-07-31"))
  expect_equal(rf_window_end("2023-04", c("2023-11-29", "2023-02-01", NA)),
               as.Date(c("2023-11-29", "2023-04-30", "2023-04-30")))
  expect_equal(rf_window_end("2024-02", NA), as.Date("2024-02-29"))
})

test_that("a negative vertical datum correction is read", {
  expect_equal(rf_report_datum("Vertical datum correction (m) −0.25")$vertical_correction_m, -0.25)
  expect_equal(rf_report_datum("Vertical datum correction (m) -0.6")$vertical_correction_m, -0.6)
  expect_equal(rf_report_datum("Vertical datum correction (m)  0.614")$vertical_correction_m, 0.614)
})

test_that("acquisition settings are summarised from the L1 report tables", {
  optech <- c("LMS lcp file used: 5060445_20230328_B10F_P1C1_LMS46.lcp", "Flight plan: D17_X.xml",
              "Table 9: LiDAR acquisition settings", "  Scan Freq   Beam Div",
              "  Line   Start Time (s)  End Time (s)  PRF (kHz)  Scan Angle (o )",
              "  L0017‐1   499117   499381   200   18   52   0.25",
              "  L0018-1   499537   499803   350   18   60   0.25", "Page 15 of 28",
              "  L0019-1   499600   499900   350   18   55   0.25",
              "Table 10: Laser shot statistics", "  L0017-1  51662035 19617658 5040598 841615 107569 10830 811 39")
  s <- rf_report_settings(optech)
  expect_equal(s$lines, 3L)
  expect_equal(s$prf_khz, "200 (1); 350 (2)")
  expect_equal(s$scan_angle_deg, "18 (3)")
  expect_equal(s$scan_freq_hz, "52 to 60")
  expect_equal(s$calibration_files, "5060445_20230328_B10F_P1C1_LMS46.lcp")
  expect_equal(s$flight_plan, "D17_X.xml")
  riegl <- c("Beam divergence is 0.25 mRad for all lines.", "  PRR   Power", "  Line Name  Record Name  (kHz)  (%)",
             "  210331_184459_1   Record001   400   6", "  210331_185021_1   Record002_Line2   400   24",
             "5    Line Statistics")
  r <- rf_report_settings(riegl)
  expect_equal(r$lines, 2L)
  expect_equal(r$prf_khz, "400 (2)")
  expect_true(is.na(r$scan_angle_deg))
  expect_equal(r$beam_div_mrad, "0.25")
  expect_equal(rf_report_settings("no table")$lines, 0L)
})

test_that("trajectory reports name their flight plans and base stations", {
  t <- c("  Figure 3    Trajectory error for flight plan D16 ABBY R2 P1 v2 PRM fltlines . . . 8",
         "  Figure 4    Trajectory error for flight plan D16 WREF C1 P1 P2 v3 PRM fltlines . . . 9",
         "  WREF      Original       OK   0.013 m", "  ABBY      Original       OK   0.024 m",
         "    7/12/2022   JIME      64.54       GNSS")
  sc <- rf_sbet_contents(t)
  expect_equal(sc$flight_plans, "D16 ABBY R2 P1 v2 PRM; D16 WREF C1 P1 P2 v3 PRM")
  expect_equal(sc$base_stations, "WREF;ABBY")
})

test_that("status changes are split around the later flight", {
  days <- data.frame(individualID = c("a", "a", "b", "b", "c", "c", "c", "d", "d", "d"),
                     d = as.Date(c("2021-09-01", "2022-08-01", "2021-09-01", "2024-08-01",
                                   "2021-09-01", "2023-09-01", "2024-08-01",
                                   "2021-09-01", "2022-08-01", "2024-09-01")),
                     eventID = "e", group = c("live", "dead", "live", "dead", "live", "live", "dead",
                                              "live", "dead", "live"), release = "R")
  stems <- data.frame(individualID = c("a", "b", "c", "d"), plotID = "P")
  ch <- rf_stem_changes(days, stems, as.Date("2021-07-01"), as.Date("2023-07-01"))
  expect_equal(ch$change, c("before_later_flight", "straddles_later_flight", "live_at_both_flights",
                            "before_later_flight"))
  expect_equal(ch$live_after_not_live, c(FALSE, FALSE, FALSE, TRUE))
})

test_that("the reference sensitivity separates stems measured in the confirming census", {
  ids <- paste0("s", 1:8)
  stems <- data.frame(plotID = "P", individualID = ids, meas_year = c(rep(2021L, 3), rep(2023L, 5)))
  days <- data.frame(individualID = ids, d = as.Date("2023-09-01"), eventID = "e23", group = "live",
                     release = "R")
  conf <- rf_confirming_census(days, stems, 2023)
  s <- rf_reference_sensitivity(days, stems, conf, 2023)
  expect_equal(conf$n_live_confirm, 8L)
  expect_equal(s$n_own, 5L)
  expect_true(s$needs_own)
  expect_equal(s$n_strict, 3L)
  expect_equal(s$share_rerecorded, 3 / 8)
  stems$meas_year <- 2021L
  s <- rf_reference_sensitivity(days, stems, conf, 2023)
  expect_false(s$needs_own); expect_equal(s$n_strict, 8L)
})

test_that("each stem is dated by its latest record in its reference year", {
  ai <- data.frame(individualID = c("a", "a", "a", "b"),
                   date = c("2021-10-01", "2021-11-05", "2023-08-01", "2019-06-01"))
  st <- data.frame(individualID = c("a", "b", "c"), meas_year = c(2021L, 2019L, 2020L))
  expect_equal(rf_reference_dates(ai, st), as.Date(c("2021-11-05", "2019-06-01", NA)))
})

test_that("a stem's size at the 2021 flight is its largest diameter recorded by then", {
  ai <- data.frame(individualID = c("a", "a", "a", "b", "c"),
                   date = c("2019-06-01", "2021-07-01", "2023-08-01", "2023-08-01", "2020-01-01"),
                   stemDiameter = c(8.2, 9.6, 11.0, 12.0, NA))
  expect_equal(rf_max_dbh_before(ai, c("a", "b", "c"), "2021-07-13"), c(9.6, NA, NA))
})
