# Unit tests for the TEMPL airborne crown-label audit: the catalogue's asset
# list, the archive's central directory (stored and zip64 entries) read through
# an injected range fetcher, the pinned file list and its checks, identifiers
# and the platform join (felled trees, files without a field row), the field
# and per-tree file readers, the plot centre, the source-point map (exact,
# nearest within 1 mm, ties, coarse precision, duplicate rows, trees claiming
# the same row), the per-plot and per-tree counts, the stem-slice offsets, the
# ground check under the stems, the mapping and its tie rule at the release's
# offset and scale, duplicate lines, core membership at its boundary, the
# arguments of the cloth filter and heights from it, ring shares, shared pairs,
# other ambiguity definitions, the stem-slice shift, the admission rules at
# their edges, the inputs by method, and the download driver
# with an injected fetcher. Synthetic data only; nothing here reads the release.
suppressMessages({ library(data.table) })
source(file.path("..", "..", "scripts", "templ_lib.R"), local = TRUE)
TJ_JOB <- withr::local_tempdir("templ-job-")
withr::local_envvar(CLAUDE_JOB_DIR = TJ_JOB)
DL <- new.env()
source(file.path("..", "..", "scripts", "download_external_templ.R"), local = DL)

## ---- a synthetic zip archive ----------------------------------------------------------------
le16 <- function(v) as.raw(c(v %% 256, (v %/% 256) %% 256))
le32 <- function(v) c(le16(v %% 65536), le16(v %/% 65536))
le64 <- function(v) c(le32(v %% 2^32), le32(v %/% 2^32))
crc_raw <- function(b) {
  h <- formatC(digest::digest(b, algo = "crc32", serialize = FALSE), width = 8, flag = "0")
  as.raw(strtoi(substring(h, c(7, 5, 3, 1), c(8, 6, 4, 2)), 16L))
}
zip_date <- function(y, m, d) (y - 1980) * 512 + m * 32 + d
# A stored (uncompressed) archive of named raw contents, as one raw vector.
make_zip <- function(entries) {
  body <- raw(); cd <- raw()
  for (nm in names(entries)) {
    b <- entries[[nm]]; n <- charToRaw(nm); off <- length(body)
    common <- c(le16(0), le16(0), le16(0), le16(zip_date(2026, 7, 22)), crc_raw(b),
                le32(length(b)), le32(length(b)), le16(length(n)), le16(0))
    body <- c(body, as.raw(c(0x50, 0x4b, 0x03, 0x04)), le16(20), common, n, b)
    cd <- c(cd, as.raw(c(0x50, 0x4b, 0x01, 0x02)), le16(20), le16(20), common, le16(0), le16(0),
            le16(0), le32(0), le32(off), n)
  }
  c(body, cd, as.raw(c(0x50, 0x4b, 0x05, 0x06)), le16(0), le16(0), le16(length(entries)),
    le16(length(entries)), le32(length(cd)), le32(length(body)), le16(0))
}
mem_fetch <- function(z) function(from, to) z[(from + 1):(to + 1)]

test_that("the archive's listing is read from its central directory", {
  ent <- list("CFI_Plots/" = raw(), "CFI_Plots/4D06/Field_Inventory/4D06.csv" = charToRaw("abc"),
              "CFI_Plots/plot_tree.txt" = charToRaw("hello world"))
  z <- make_zip(ent)
  lst <- templ_zip_listing(mem_fetch(z), length(z))
  expect_identical(lst$name, names(ent))
  expect_identical(lst$bytes, c(0, 3, 11))
  expect_identical(lst$crc32, c("00000000", "352441c2", "0d4a1185"))
  expect_identical(lst$date, rep("2026-07-22", 3))
  # the tail read is capped at the archive's size, and a short tail without an
  # end record stops
  expect_error(templ_zip_end(z[1:30], 0), "no end-of-central-directory")
})

test_that("zip64 sizes, offsets and end records are read", {
  big <- 6e9; off <- 5e9
  n <- charToRaw("CFI_Plots/4D09/Point_cloud/BLS/E2_HDL32/4D09.las")
  extra <- c(le16(1), le16(24), le64(big), le64(big / 2), le64(off))
  cd <- c(as.raw(c(0x50, 0x4b, 0x01, 0x02)), le16(45), le16(45), le16(0), le16(8),
          le16(0), le16(zip_date(2026, 9, 30)), as.raw(c(0x78, 0x56, 0x34, 0x12)),
          le32(2^32 - 1), le32(2^32 - 1), le16(length(n)), le16(length(extra)), le16(0),
          le16(0), le16(0), le32(0), le32(2^32 - 1), n, extra)
  e <- templ_zip_parse_cd(cd)
  expect_identical(e$bytes, big)
  expect_identical(e$compressed, big / 2)
  expect_identical(e$offset, off)
  expect_identical(e$crc32, "12345678")
  expect_identical(e$date, "2026-09-30")
  rec <- c(as.raw(c(0x50, 0x4b, 0x06, 0x06)), le64(44), le16(45), le16(45), le32(0), le32(0),
           le64(1251), le64(1251), le64(123456), le64(15636000000))
  expect_identical(templ_zip_end64(rec), list(n = 1251, cd_size = 123456, cd_offset = 15636000000))
  tail <- c(raw(10), as.raw(c(0x50, 0x4b, 0x06, 0x07)), le32(0), le64(15636100000), le32(1),
            as.raw(c(0x50, 0x4b, 0x05, 0x06)), le16(0), le16(0), le16(65535), le16(65535),
            le32(2^32 - 1), le32(2^32 - 1), le16(0))
  expect_identical(templ_zip_end(tail, 0)$zip64_offset, 15636100000)
  expect_error(templ_zip_end64(raw(56)), "not a zip64")
})

## ---- catalogue -------------------------------------------------------------------------------
syn_items <- function(base = TEMPL_FILE_BASE) list(features = list(
  list(id = "P1-als", properties = list(plot_id = "P1", acquisition_method = "ALS"),
       assets = list(`point-cloud` = list(href = paste0(base, "P1/Point_cloud/ALS/P1.las"),
                                          `file:size` = 100),
                     `tree-01` = list(href = paste0(base, "P1/Point_cloud/ALS/Individual_Trees/P1_01.xyz"),
                                      `file:size` = 10))),
  list(id = "P1-uls", properties = list(plot_id = "P1", acquisition_method = "ULS",
                                        `proj:bbox` = list(0, 10, 100, 50, 60, 200)),
       assets = list(`point-cloud` = list(href = paste0(base, "P1/Point_cloud/ULS/P1.las"),
                                          `file:size` = 1000))),
  list(id = "P1-field-inventory", properties = list(plot_id = "P1",
                                                    `proj:bbox` = list(1, 2, 3, 4)),
       assets = list(inventory = list(href = paste0(base, "P1/Field_Inventory/P1.csv"),
                                      `file:size` = 5)))))

test_that("catalogue assets are listed and the audit's files selected", {
  a <- templ_stac_assets(syn_items())
  expect_identical(nrow(a), 4L)
  expect_identical(a$path[1], "P1/Point_cloud/ALS/P1.las")
  sel <- templ_audit_assets(a)
  expect_identical(sel$path, c("P1/Field_Inventory/P1.csv", "P1/Point_cloud/ALS/Individual_Trees/P1_01.xyz",
                               "P1/Point_cloud/ALS/P1.las"))
  expect_identical(templ_item_bbox_centre(syn_items(), "P1-uls"), c(x = 25, y = 35))
  expect_identical(templ_item_bbox_centre(syn_items(), "P1-field-inventory"), c(x = 2, y = 3))
  expect_null(templ_item_bbox_centre(syn_items(), "P2-uls"))
  expect_error(templ_stac_assets(syn_items("https://elsewhere.org/")), "outside")
})

## ---- pinned files ----------------------------------------------------------------------------
write_pin <- function(dir, files) {
  p <- file.path(dir, "pin.json")
  jsonlite::write_json(list(n_files = nrow(files), files = files), p, auto_unbox = TRUE,
                       digits = NA)
  p
}

test_that("the pinned list is validated and files are checked against it", {
  d <- withr::local_tempdir()
  dir.create(file.path(d, "raw", "P1"), recursive = TRUE)
  writeBin(charToRaw("abc"), file.path(d, "raw", "P1", "a.csv"))
  sha <- digest::digest(file = file.path(d, "raw", "P1", "a.csv"), algo = "sha256")
  expect_identical(templ_crc32(file.path(d, "raw", "P1", "a.csv")), "352441c2")
  files <- data.frame(path = c("P1/a.csv", "P1/b.csv"), bytes = c(3, 3),
                      crc32 = c("352441C2", "352441c2"), sha256 = c(sha, sha))
  f <- templ_release_files(write_pin(d, files))
  expect_identical(f$crc32, c("352441c2", "352441c2"))
  v <- templ_verify_raw(file.path(d, "raw"), f)
  expect_identical(v$present, c(TRUE, FALSE))
  expect_identical(v$sha256_ok, c(TRUE, FALSE))
  expect_error(templ_release_files(write_pin(d, files[c(1, 1), ])), "duplicate")
  bad <- files; bad$path[2] <- "../x.csv"
  expect_error(templ_release_files(write_pin(d, bad)), "leaves")
  bad <- files; bad$crc32[2] <- "xyz"
  expect_error(templ_release_files(write_pin(d, bad)), "hex")
})

## ---- identifiers and readers -----------------------------------------------------------------
test_that("tree names, platforms and the join find felled trees and orphans", {
  expect_identical(templ_tree_name(c("a/4D06_01.xyz", "4D11_14.mat", "4D06.las")),
                   data.frame(plot = c("4D06", "4D11", NA), tree = c(1L, 14L, NA),
                              stringsAsFactors = FALSE))
  m <- c("P1/Point_cloud/ALS/Individual_Trees/P1_01.xyz",
         "P1/Point_cloud/ALS/Individual_Trees/P1_02.xyz",
         "P1/Point_cloud/ALS/Individual_Trees/P1_09.xyz",
         "P1/Point_cloud/ULS/Individual_Trees/P1_01.xyz",
         "P1/Point_cloud/ULS/Individual_Trees/P1_02.xyz",
         "P1/Point_cloud/ULS/Individual_Trees/P1_03.xyz",
         "P1/Point_cloud/BLS/E2_HDL32/Individual_Trees/P1_03.xyz",
         "P1/Point_cloud/BLS/Hovermap_STX/Individual_Trees/P1_03.xyz",
         "P1/QSM/BLS/E2_HDL32/SmartQSM/P1_03.mat", "P1/Point_cloud/ALS/P1.las",
         "P1/Field_Inventory/P1.csv")
  expect_identical(templ_member_platform(m),
                   c("als", "als", "als", "uls", "uls", "uls", "bls_e2", "bls_hovermap", "qsm",
                     NA, NA))
  field <- data.frame(plot = "P1", tree = 1:3, dbh_cm = 20, species = "WHO", E = 0, N = 0)
  j <- templ_join(field, m)
  expect_identical(j$tree, c(1L, 2L, 3L, 9L))
  expect_identical(j$felled, c(FALSE, FALSE, TRUE, FALSE))
  expect_identical(j$no_field, c(FALSE, FALSE, FALSE, TRUE))
  expect_identical(j$qsm, c(FALSE, FALSE, TRUE, FALSE))
})

test_that("field tables and per-tree files are read with their precision", {
  d <- withr::local_tempdir()
  p <- file.path(d, "P1.csv")
  writeLines(c("plot_id,tree_tag,field_dbh_cm,species_common_name_code,X,Y",
               "P1,1,25,WHO,10.5,20.25", "P1,2,17.3,SNS,11,21"), p)
  f <- templ_read_field(p, "P1")
  expect_identical(f$tree, 1:2); expect_identical(f$E, c(10.5, 11))
  expect_error(templ_read_field(p, "P2"), "plot_id")
  writeLines(c("plot_id,tree_tag,field_dbh_cm,species_common_name_code,X,Y",
               "P1,1,25,WHO,10.5,20.25", "P1,1,17.3,SNS,11,21"), p)
  expect_error(templ_read_field(p, "P1"), "repeated")
  x <- file.path(d, "t.xyz")
  writeLines(c("//X Y Z R", "1.5 2.25 3.125 7", "", "4,5,6", "a b c"), x)
  r <- templ_read_xyz(x)
  expect_identical(r$xyz$X, c(1.5, 4)); expect_identical(r$d, 3L)
  expect_identical(r$n_skipped, 2L); expect_identical(r$n_cols, 4L)
  writeLines("1e2 2 3", x)
  expect_true(is.na(templ_read_xyz(x)$d))
  expect_identical(templ_decimals(c("1", "1.50", "2.123456")), c(0L, 2L, 6L))
})

test_that("the centre is the midpoint of the ranges", {
  a <- seq(0, 2 * pi, length.out = 361)
  c0 <- templ_centre(100 + 25 * cos(a), 200 + 25 * sin(a))
  expect_equal(c0$x, 100); expect_equal(c0$y, 200); expect_equal(c0$max_dist, 25)
})

## ---- source-point map ------------------------------------------------------------------------
# Eight rows at a 1 mm scale; rows 1 and 2 share their coordinates. Tree 1
# (3 decimals) holds rows 1-2 and 3 exactly; tree 2 (4 decimals) holds row 4 by
# nearest neighbour (0.3 mm), row 3 exactly, a point far from any row and one
# 1 mm from both rows 7 and 8 (a tie); tree 3 holds row 5 exactly; tree 4 (no
# decimals) hits two groups with its rounded key and takes row 7 by nearest
# neighbour. Row 6 and row 8 stay unlabelled.
syn_cloud <- function() data.frame(
  X = c(10, 10, 11, 12, 13, 14, 15, 15.002), Y = 20, Z = c(5, 5, 6, 7, 8, 1, 9, 9))
syn_trees <- function() list(
  list(tree = 1L, d = 3L, xyz = data.table(X = c(10, 11), Y = 20, Z = c(5, 6))),
  list(tree = 2L, d = 4L, xyz = data.table(X = c(12.0003, 11, 30, 15.001), Y = 20,
                                           Z = c(7, 6, 1, 9))),
  list(tree = 3L, d = 1L, xyz = data.table(X = 13, Y = 20, Z = 8)),
  list(tree = 4L, d = 0L, xyz = data.table(X = 15, Y = 20, Z = 9)))
syn_map <- function() templ_map_points(syn_cloud(), rep(0.001, 3), c(0, 0, 0), syn_trees())

test_that("tree points map exactly, by nearest neighbour, or not at all", {
  m <- syn_map()
  expect_identical(m$points$status, c("exact", "exact", "nearest", "exact", "unmatched",
                                      "unmatched", "exact", "nearest"))
  expect_equal(m$points$dist[3], 3e-4, tolerance = 1e-9)
  expect_identical(m$rows$n_claims, c(1L, 1L, 2L, 1L, 1L, 0L, 1L, 0L))
  expect_identical(m$rows$tree, c(1L, 1L, NA, 2L, 3L, NA, 4L, NA))
  expect_identical(m$n_dup_rows, 2L)
  # beyond 1 mm a point stays unmatched
  far <- list(list(tree = 9L, d = 4L, xyz = data.table(X = 12.0011, Y = 20, Z = 7)))
  expect_identical(templ_map_points(syn_cloud(), rep(0.001, 3), c(0, 0, 0), far)$points$status,
                   "unmatched")
  # a file in exponent notation goes straight to the nearest-neighbour step
  ex <- list(list(tree = 9L, d = NA_integer_, xyz = data.table(X = 12, Y = 20, Z = 7)))
  expect_identical(templ_map_points(syn_cloud(), rep(0.001, 3), c(0, 0, 0), ex)$points$status,
                   "nearest")
})

syn_counts_cloud <- function() cbind(syn_cloud(), hag = syn_cloud()$Z,
                                     first = c(TRUE, FALSE, rep(TRUE, 6)),
                                     excluded = c(rep(FALSE, 7), TRUE))

test_that("plot counts follow the protocol's definitions", {
  m <- syn_map()
  k <- templ_plot_counts(m, syn_counts_cloud(), list(x = 12, y = 20), reference = c(1L, 2L),
                         core_r = 2, context_r = 3)
  expect_identical(c(k$n_rows, k$n_context, k$n_beyond_context, k$n_excluded), c(8L, 7L, 1L, 1L))
  expect_identical(c(k$n_tree_points, k$n_exact, k$n_nearest, k$n_unmatched), c(8L, 4L, 2L, 2L))
  expect_identical(c(k$rows_one_tree, k$rows_several, k$n_ambiguous), c(5L, 1L, 3L))
  expect_equal(k$ambiguous_share, 3 / 8)
  expect_identical(c(k$unlabelled_below2, k$unlabelled_2plus), c(1L, 0L))
  expect_identical(c(k$n_core, k$n_core_first), c(6L, 5L))
  expect_equal(k$pdens_core, 6 / (pi * 4)); expect_equal(k$frdens_core, 5 / (pi * 4))
  expect_identical(c(k$n_core_canopy, k$core_canopy_reference, k$core_canopy_other_tree,
                     k$core_canopy_several, k$core_canopy_unlabelled), c(5L, 3L, 1L, 1L, 0L))
  expect_equal(k$unlabelled_canopy_share, 0)
  expect_identical(c(k$reference_rows, k$reference_rows_outside_core), c(3L, 0L))
  t <- templ_tree_counts(m, syn_counts_cloud(), list(x = 12, y = 20), core_r = 2)
  expect_identical(t$tree, 1:4)
  expect_identical(t$rows_alone, c(2L, 1L, 1L, 1L))
  expect_identical(t$rows_shared, c(1L, 1L, 0L, 0L))
  expect_identical(t$rows_alone_core, c(2L, 1L, 1L, 0L))
  expect_identical(t$n_unmatched, c(0L, 2L, 0L, 0L))
  expect_equal(t$label_top_m, c(5, 7, 8, 9))
  expect_equal(t$label_base_m, c(5, 7, 8, 9))
  expect_equal(k$max_match_dist_m, 3e-4, tolerance = 1e-9)
})

test_that("the ground check takes the lowest height within 0.5 m of each stem", {
  cloud <- data.frame(X = c(0, 0.3, 0.6, 5, 5.2), Y = 0, hag = c(2, 0.1, -3, 3, 4),
                      excluded = c(FALSE, FALSE, FALSE, FALSE, TRUE))
  g <- templ_ground_check(cloud, data.frame(E = c(0, 5, 50), N = 0))
  expect_equal(unname(g), c(2, 1.55, 3, 1))     # n, median, max, stems over 0.5 m
})

test_that("stem-slice offsets need three labelled rows between 1 and 2 m", {
  cloud <- data.frame(X = c(0, 1, 2, 5, 6, 9), Y = c(0, 0, 0, 5, 5, 9),
                      hag = c(1.5, 1, 2, 1.5, 1.5, 1.5), excluded = FALSE)
  map <- list(rows = data.table(row = 1:6, gid = 1:6, n_claims = c(1L, 1L, 1L, 1L, 1L, 2L),
                                tree = c(1L, 1L, 1L, 2L, 2L, NA)))
  so <- templ_stem_offsets(map, cloud, data.frame(tree = 1:3, E = c(1, 5, 0), N = c(1, 5, 0)))
  expect_identical(so$n_slice, c(3L, 2L, 0L))
  expect_equal(so$stem_offset_m, c(1, NA, NA))
})

## ---- the release's scale and offset ----------------------------------------------------------
REAL_OFF <- c(495885, 4468854, 475); REAL_SC <- rep(1e-5, 3)
real_xy <- function(ix, iy, iz) data.frame(X = REAL_OFF[1] + ix * REAL_SC[1],
                                           Y = REAL_OFF[2] + iy * REAL_SC[2],
                                           Z = REAL_OFF[3] + iz * REAL_SC[3])
# a coordinate written to a file with d decimals and read back
as_text <- function(v, d) as.numeric(sprintf(paste0("%.", d, "f"), v))

test_that("exact ties at the release's offset and scale stay unmatched", {
  set.seed(1)
  st <- vapply(1:400, function(k) {
    ix <- sample(1e7:1.3e8, 1); iy <- sample(1e8:8e8, 1); iz <- sample(1e6:5e6, 1)
    # two rows 1 grid step either side, along easting or along northing (the
    # larger coordinate, where doubles are coarsest)
    cloud <- if (k %% 2L) real_xy(c(ix - 1, ix + 1), iy, iz) else real_xy(ix, c(iy - 1, iy + 1), iz)
    q <- real_xy(ix, iy, iz)
    q <- data.table(X = as_text(q$X, 8), Y = as_text(q$Y, 8), Z = as_text(q$Z, 8))
    templ_map_points(cloud, REAL_SC, REAL_OFF, list(list(tree = 1L, d = 8L, xyz = q)))$points$status
  }, "")
  expect_true(all(st == "unmatched"))
})

test_that("mapping at the release's offset and scale finds exact and nearest rows", {
  cloud <- real_xy(c(1e8, 1e8 + 2, 1e8 + 300), 7.9e8, 3e6)
  # row 1 written with 6 decimals; row 2 moved 30 micrometres north, 8 decimals;
  # a point 1 grid step from row 1 and 2 steps from row 2 (no tie)
  q <- data.table(X = c(as_text(cloud$X[1], 6), as_text(cloud$X[2], 8),
                        as_text(REAL_OFF[1] + (1e8 + 1) * 1e-5 - 0.4e-5, 8)),
                  Y = c(as_text(cloud$Y[1], 6), as_text(cloud$Y[2] + 3e-5, 8), as_text(cloud$Y[1], 8)),
                  Z = c(as_text(cloud$Z[1], 6), as_text(cloud$Z[2], 8), as_text(cloud$Z[1], 8)))
  m6 <- templ_map_points(cloud, REAL_SC, REAL_OFF, list(list(tree = 1L, d = 6L, xyz = q[1])))
  expect_identical(m6$points$status, "exact"); expect_identical(m6$points$gid, 1L)
  m8 <- templ_map_points(cloud, REAL_SC, REAL_OFF, list(list(tree = 2L, d = 8L, xyz = q[2:3])))
  expect_identical(m8$points$status, c("nearest", "nearest"))
  expect_identical(m8$points$gid, c(2L, 1L))
  expect_equal(m8$points$dist[1], 3e-5, tolerance = 1e-6)
  expect_equal(m8$points$second[1], 2e-5 * sqrt(1 + 2.25), tolerance = 1e-3)
})

test_that("duplicate lines in a file are counted and land on one row", {
  d <- withr::local_tempdir()
  x <- file.path(d, "dup.xyz")
  writeLines(c("10.000 20.000 5.000", "11.000 20.000 6.000", "10.000 20.000 5.000",
               "10.000 20.000 5.000"), x)
  r <- templ_read_xyz(x)
  expect_identical(r$n_duplicate, 2L)
  m <- templ_map_points(syn_cloud(), rep(0.001, 3), c(0, 0, 0),
                        list(list(tree = 1L, d = r$d, xyz = r$xyz)))
  k <- templ_plot_counts(m, syn_counts_cloud(), list(x = 12, y = 20), reference = 1L)
  expect_identical(k$n_tree_points, 4L)
  expect_identical(k$rows_one_tree, 3L)        # rows 1 and 2 (one group) and row 3
  expect_identical(k$n_tree_points, k$rows_one_tree + 2L * k$rows_several + r$n_duplicate - 1L)
})

test_that("core membership includes its boundary and widens by the tolerance", {
  expect_identical(templ_in_core(c(15.999, 16, 16 + 1e-9, 16.05, NA)),
                   c(TRUE, TRUE, FALSE, FALSE, FALSE))
  expect_identical(templ_in_core(c(16.1, 16.1000001), tol = 0.1), c(TRUE, FALSE))
  expect_identical(templ_in_core(c(16.93, 17.01), tol = 1), c(TRUE, FALSE))
  expect_identical(templ_in_core(25, TEMPL_CONTEXT_R), TRUE)
})

test_that("the declared ground run passes nothing, so lidR's defaults apply", {
  expect_identical(templ_ground_args("declared"), list(csf = list(), classify = list()))
  expect_true(isTRUE(formals(lidR::classify_ground)$last_returns))
  expect_false(isTRUE(formals(lidR::csf)$sloop_smooth))
  expect_identical(templ_ground_args("slope"),
                   list(csf = list(sloop_smooth = TRUE), classify = list(last_returns = TRUE)))
  expect_identical(templ_ground_args("slope_last_false"),
                   list(csf = list(sloop_smooth = TRUE), classify = list(last_returns = FALSE)))
  expect_identical(templ_ground_args("last_false")$classify, list(last_returns = FALSE))
  expect_error(templ_ground_args("bogus"), "unknown ground variant")
  expect_identical(TEMPL_GROUND_VARIANTS$variant[1], "declared")
})

test_that("heights come from the cloth filter on a 1 mm copy, with warnings kept", {
  set.seed(3)
  g <- expand.grid(x = seq(0, 30, 0.5), y = seq(0, 30, 0.5))
  tr <- data.frame(x = runif(400, 5, 25), y = runif(400, 5, 25))
  dt <- data.table::data.table(X = 500000 + c(g$x, tr$x) + 0.000123,
                               Y = 4470000 + c(g$y, tr$y) + 0.000456,
                               Z = 200 + 0.1 * c(g$x, tr$x) + c(rep(0, nrow(g)), runif(400, 5, 20)),
                               Classification = 0L, ReturnNumber = 1L, NumberOfReturns = 1L)
  las <- suppressWarnings(lidR::LAS(dt))
  h <- templ_heights(las)
  expect_identical(h$ground, "csf")
  expect_true(h$n_ground > 0.8 * nrow(g))
  expect_lt(stats::median(abs(h$hag[seq_len(nrow(g))])), 0.05)
  expect_type(h$warnings, "character")
  expect_lte(h$max_move_m, sqrt(3) * 0.0005 + 1e-9)
  expect_equal(nrow(las@data), length(h$hag))
})

## ---- descriptive tables ----------------------------------------------------------------------
test_that("ring shares, shared pairs and other ambiguity definitions follow their rules", {
  m <- syn_map(); cl <- syn_counts_cloud()
  rs <- templ_ring_shares(m, cl, list(x = 12, y = 20), breaks = c(0, 1, 2, 3.5))
  expect_identical(rs$n_canopy, c(3L, 2L, 1L))     # rows 3-5 | rows 1-2 | row 7 (row 8 excluded)
  expect_identical(rs$n_unlabelled, c(0L, 0L, 0L))
  pr <- templ_shared_pairs(m)
  expect_identical(pr$tree_a, 1L); expect_identical(pr$tree_b, 2L); expect_identical(pr$rows, 1L)
  tc <- templ_tree_counts(m, cl, list(x = 12, y = 20), core_r = 2)
  a <- templ_ambiguity_alternatives(m, tc, reference = c(1L, 2L))
  expect_equal(a$share_rows, 3 / 8)
  expect_equal(a$share_label_points, (2 + 2) / 8)  # points 2 (tree 1) and 4 (tree 2) on row 3
  expect_equal(a$share_all_rows, 3 / 8)
  expect_identical(a$trees_over_1pct, 2L)
  expect_identical(a$top_pair, "1-2"); expect_equal(a$share_without_pair, 2 / 8)
})

test_that("a plot's shift and the pooled residual use each plot's own mean", {
  so <- data.frame(plot = rep(c("A", "B"), each = 3), dx = c(-0.3, -0.3, -0.3, 0.3, 0.3, 0.3),
                   dy = c(0.1, 0, -0.1, 0.1, 0, -0.1), stem_offset_m = c(0.3, 0.3, 0.3, 0.3, 0.3, 12))
  a <- templ_stem_shift(so[so$plot == "A", ])
  expect_equal(c(a$mean_dx, a$mean_dy), c(-0.3, 0)); expect_equal(a$median_residual, 0.1)
  p <- templ_stem_shift_pooled(so)
  expect_identical(p$n, 5L); expect_identical(p$n_left_out, 1L)
  # residuals 0.1, 0, 0.1 in A and 0.05, 0.05 in B (B's mean over its two kept trees)
  expect_equal(p$median_residual, 0.05)
})

## ---- admission and inputs --------------------------------------------------------------------
test_that("admission rules hold at their edges", {
  a <- templ_admission(c(0.01, 0.0100001, 0, 0, 0, NA), c(6, 6, 5, 6, 6, 6),
                       c(25.05, 25, 25, 25.06, 25, 25), c(0.1, 0, 0, 0, NA, 0))
  expect_identical(a$rule_map, c(TRUE, FALSE, TRUE, TRUE, TRUE, FALSE))
  expect_identical(a$rule_trees, c(TRUE, TRUE, FALSE, TRUE, TRUE, TRUE))
  expect_identical(a$rule_centre, c(TRUE, TRUE, TRUE, FALSE, FALSE, TRUE))
  expect_identical(a$admitted, c(TRUE, FALSE, FALSE, FALSE, FALSE, FALSE))
})

test_that("inputs by method follow the ground class and return numbers", {
  all <- templ_method_inputs(c(full_cloud = TRUE, coords = TRUE, ground = TRUE, first = TRUE))
  expect_true(all(all$present))
  ng <- templ_method_inputs(c(full_cloud = TRUE, coords = TRUE, ground = FALSE, first = TRUE))
  expect_identical(ng$present, c(FALSE, FALSE, FALSE, TRUE, TRUE, FALSE, TRUE))
  nf <- templ_method_inputs(c(full_cloud = TRUE, coords = TRUE, ground = TRUE, first = FALSE))
  expect_identical(nf$present, c(FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE))
})

## ---- download driver -------------------------------------------------------------------------
dl_server <- function(dir) {
  paths <- c("P1/Field_Inventory/P1.csv", "P1/Point_cloud/ALS/P1.las")
  for (i in seq_along(paths)) {
    dir.create(dirname(file.path(dir, paths[i])), recursive = TRUE, showWarnings = FALSE)
    writeBin(as.raw((seq_len(300 * i) * 7L + i) %% 256L), file.path(dir, paths[i]))
  }
  p <- file.path(dir, paths)
  data.frame(path = paths, bytes = as.numeric(file.size(p)),
             crc32 = vapply(p, templ_crc32, ""),
             sha256 = vapply(p, function(x) digest::digest(file = x, algo = "sha256"), ""),
             stringsAsFactors = FALSE, row.names = NULL)
}
dl_fetcher <- function(server, bad = character()) {
  log <- new.env(); log$urls <- character()
  f <- function(url, dest) {
    log$urls <- c(log$urls, url)
    rel <- substring(url, nchar(TEMPL_FILE_BASE) + 1L)
    b <- readBin(file.path(server, rel), "raw", file.size(file.path(server, rel)))
    if (rel %in% bad) b[1] <- as.raw((as.integer(b[1]) + 1L) %% 256L)
    writeBin(b, dest)
  }
  list(fetch = f, log = log)
}

test_that("files are downloaded, verified, kept, and refused when they differ", {
  d <- withr::local_tempdir()
  files <- dl_server(file.path(d, "server"))
  raw <- file.path(d, "raw")
  f <- dl_fetcher(file.path(d, "server"))
  got <- DL$templ_download(raw, files, fetch = f$fetch, pause = 0)
  expect_identical(got$status, c("downloaded", "downloaded"))
  expect_identical(f$log$urls[1], paste0(TEMPL_FILE_BASE, "P1/Field_Inventory/P1.csv"))
  again <- DL$templ_download(raw, files, fetch = f$fetch, pause = 0)
  expect_identical(again$status, c("present", "present"))
  unlink(file.path(raw, files$path[2]))
  b <- dl_fetcher(file.path(d, "server"), bad = files$path[2])
  expect_error(suppressMessages(DL$templ_download(raw, files, fetch = b$fetch, pause = 0)),
               "1 of 2 files failed after 3 attempts")
  expect_false(file.exists(file.path(raw, files$path[2])))
  expect_false(file.exists(paste0(file.path(raw, files$path[2]), ".part")))
  # while pinning (no sha256 yet) size and CRC-32 still decide
  pin <- files; pin$sha256 <- NA_character_
  unlink(raw, recursive = TRUE)
  expect_identical(DL$templ_download(raw, pin, fetch = f$fetch, pause = 0)$status,
                   c("downloaded", "downloaded"))
})

test_that("pin candidates must match the archive, and arguments are strict", {
  listing <- data.frame(path = c("P1/Point_cloud/ALS/P1.las", "P1/Field_Inventory/P1.csv",
                                 "P1/Point_cloud/ALS/Individual_Trees/P1_01.xyz"),
                        bytes = c(100, 5, 10), crc32 = c("00000001", "00000002", "00000003"),
                        date = "2026-07-22", stringsAsFactors = FALSE)
  pc <- DL$templ_pin_candidates(syn_items(), listing)
  expect_identical(pc$crc32, c("00000002", "00000003", "00000001"))
  listing$bytes[1] <- 99
  expect_error(DL$templ_pin_candidates(syn_items(), listing), "sizes differ")
  expect_error(DL$templ_pin_candidates(syn_items(), listing[-1, ]), "not in the archive")
  expect_error(DL$.templ_dl_args(c("RAW=x", "BOGUS=1")), "unknown argument")
  expect_error(DL$.templ_dl_args(c("PIN=a", "FILES=b")), "give one")
  expect_error(DL$.templ_dl_args("RAW"), "KEY=VALUE")
  expect_identical(DL$.templ_dl_args(c("RAW=a=b"))[["RAW"]], "a=b")
})
