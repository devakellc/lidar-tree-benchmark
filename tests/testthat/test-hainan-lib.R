# Unit tests for the Hainan Bawangling crown-mask admission audit: arguments,
# the pinned file list and its check, the PLY reader (types, aliases, refusals),
# identifier domains, the reference-tree table with the edge and 100-point
# rules, cells and the height-datum reading, units and density, the version 1
# checks (return fields, correspondence), admission, method eligibility, the
# detector-input copy and its read-back check, the download with an injected
# fetcher, and both stages of the audit driver on a synthetic release.
# Synthetic data only; nothing here reads the release.
suppressMessages({ library(lidR); library(data.table) })
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "newfor_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_lib.R"), local = TRUE)
DL <- new.env(); source(file.path("..", "..", "scripts", "download_external_hainan.R"), local = DL)
AU <- new.env(); source(file.path("..", "..", "scripts", "audit_hainan_reference.R"), local = AU)

## ---- a synthetic PLY writer -------------------------------------------------------------------
# Writes df as a PLY: `types` gives each column's type as written in the header
# (aliases allowed), little-endian binary unless `format` says otherwise.
.ply_size <- c(char = 1, int8 = 1, uchar = 1, uint8 = 1, short = 2, int16 = 2, ushort = 2,
               uint16 = 2, int = 4, int32 = 4, uint = 4, uint32 = 4, float = 4, float32 = 4,
               double = 8, float64 = 8)
.ply_bytes <- function(v, type) {
  s <- .ply_size[[type]]
  if (type %in% c("float", "float32", "double", "float64"))
    return(writeBin(as.double(v), raw(), size = s, endian = "little"))
  if (type %in% c("uint", "uint32")) {
    v <- as.double(v)
    return(as.vector(rbind(as.raw(v %% 256), as.raw((v %/% 256) %% 256),
                           as.raw((v %/% 65536) %% 256), as.raw((v %/% 16777216) %% 256))))
  }
  if (s == 1) return(as.raw(bitwAnd(as.integer(v), 255L)))
  if (s == 2) { iv <- as.integer(v); iv[iv < 0] <- iv[iv < 0] + 65536L
    return(as.vector(rbind(as.raw(iv %% 256L), as.raw(iv %/% 256L)))) }
  writeBin(as.integer(v), raw(), size = 4, endian = "little")
}
write_test_ply <- function(path, df, types, format = "binary_little_endian",
                           comments = "made by the unit tests", extra_header = character()) {
  n <- nrow(df)
  hdr <- c("ply", paste("format", format, "1.0"), paste("comment", comments),
           paste("element vertex", n), paste("property", types[names(df)], names(df)),
           extra_header, "end_header")
  cols <- lapply(names(df), function(f)
    matrix(.ply_bytes(df[[f]], types[[f]]), nrow = .ply_size[[types[[f]]]]))
  body <- as.vector(do.call(rbind, cols))
  con <- file(path, "wb"); on.exit(close(con))
  writeBin(charToRaw(paste0(paste(hdr, collapse = "\n"), "\n")), con)
  writeBin(body, con)
  invisible(path)
}
V2_TYPES <- c(x = "double", y = "double", z = "double", red = "uchar", green = "uchar",
              blue = "uchar", gt_tree_id = "int", pred_tree_id = "int")

# A synthetic v2 plot of 100 m x 100 m: ground points every 2 m at z = 0
# (labelled -1), and trees on a grid with cones of points labelled by tree; the
# tree at (99.5, 50) touches the edge, the one at (50, 80) has 60 points.
syn_plot <- function(x0 = 700000, y0 = 2100000, zbase = 0, seed = 1) {
  set.seed(seed)
  g <- expand.grid(x = seq(0, 100, 2), y = seq(0, 100, 2))
  ground <- data.frame(x = g$x, y = g$y, z = zbase, gt = -1L, pred = -1L)
  centres <- rbind(expand.grid(cx = seq(10, 90, 20), cy = seq(10, 70, 20)),
                   data.frame(cx = c(99.5, 50), cy = c(50, 80)))
  trees <- do.call(rbind, lapply(seq_len(nrow(centres)), function(i) {
    k <- if (i == nrow(centres)) 60L else 150L
    r <- runif(k, 0, 0.4); a <- runif(k, 0, 2 * pi)
    data.frame(x = pmin(100, centres$cx[i] + r * cos(a)), y = centres$cy[i] + r * sin(a),
               z = zbase + 5 + runif(k, 0, 15), gt = i, pred = if (i %% 2) i else -1L)
  }))
  p <- rbind(ground, trees)
  data.frame(x = x0 + p$x, y = y0 + p$y, z = p$z, red = sample(0:255, nrow(p), TRUE),
             green = sample(0:255, nrow(p), TRUE), blue = sample(0:255, nrow(p), TRUE),
             gt_tree_id = p$gt, pred_tree_id = p$pred)
}

## ---- arguments and the file list -----------------------------------------------------------
test_that("hainan_args parses KEY=VALUE and refuses anything else", {
  A <- hainan_args(c("RAW=/a=b", "OUT=x"), c("RAW", "OUT", "FILES"))
  expect_identical(A[["RAW"]], "/a=b"); expect_identical(A[["OUT"]], "x")
  expect_null(A[["FILES"]])
  expect_error(hainan_args("RAW", c("RAW")), "KEY=VALUE")
  expect_error(hainan_args("FOO=1", c("RAW")), "unknown argument FOO=")
  expect_error(hainan_args(c("RAW=1", "RAW=2"), c("RAW")), "given twice")
  expect_error(hainan_args("RAW=", c("RAW")), "needs a value")
})

test_that("the pinned file list reads both versions with their URLs", {
  f <- hainan_release_files(file.path("..", "..", "docs", "hainan-release-files.json"))
  expect_identical(nrow(f), 12L)
  expect_identical(sum(f$version == "v2"), 6L)
  expect_identical(hainan_plot_id(f$filename[f$version == "v2"]), paste0("region_", 1:6))
  expect_true(all(is.na(hainan_plot_id(f$filename[f$version == "v1"]))))
  expect_identical(sort(unique(hainan_v1_split(f$filename[f$version == "v1"]))),
                   c("test", "train", "val"))
  expect_identical(f$url[1], paste0("https://zenodo.org/api/records/22315895/files/",
                                    "region_1_GT_Pred_RGB.ply/content"))
  j <- jsonlite::read_json(file.path("..", "..", "docs", "hainan-release-files.json"))
  expect_equal(sum(f$bytes), j$total_bytes)
  tmp <- tempfile(fileext = ".json")
  j$n_files <- 11; jsonlite::write_json(j, tmp, auto_unbox = TRUE)
  expect_error(hainan_release_files(tmp), "says n_files")
  j$n_files <- 12; j$files[[1]]$md5 <- "xyz"; jsonlite::write_json(j, tmp, auto_unbox = TRUE)
  expect_error(hainan_release_files(tmp), "md5 and a sha256")
})

# A pinned list for files written under raw/<version>/.
pin_files <- function(raw, rows) {
  do.call(rbind, lapply(seq_len(nrow(rows)), function(i) {
    p <- file.path(raw, rows$version[i], rows$filename[i])
    data.frame(filename = rows$filename[i], version = rows$version[i], record = 1,
               bytes = file.size(p), md5 = unname(tools::md5sum(p)), sha256 = frozen_sha256(p),
               downloaded_utc = NA_character_,
               url = hainan_download_url(1, rows$filename[i]), stringsAsFactors = FALSE)
  }))
}

test_that("hainan_verify checks each file under its version's folder", {
  raw <- tempfile(); dir.create(file.path(raw, "v2"), recursive = TRUE)
  dir.create(file.path(raw, "v1"))
  writeLines("a", file.path(raw, "v2", "region_1_GT_Pred_RGB.ply"))
  writeLines("b", file.path(raw, "v1", "Hainan_plot_0001_001_test.ply"))
  files <- pin_files(raw, data.frame(filename = c("region_1_GT_Pred_RGB.ply",
                                                  "Hainan_plot_0001_001_test.ply"),
                                     version = c("v2", "v1"), stringsAsFactors = FALSE))
  v <- hainan_verify(raw, files)
  expect_identical(v$filename, files$filename); expect_true(all(v$ok))
  writeLines("changed", file.path(raw, "v1", "Hainan_plot_0001_001_test.ply"))
  v <- hainan_verify(raw, files)
  expect_identical(v$ok, c(TRUE, FALSE))
  unlink(file.path(raw, "v2", "region_1_GT_Pred_RGB.ply"))
  expect_false(hainan_verify(raw, files)$present[1])
})

## ---- the PLY reader --------------------------------------------------------------------------
test_that("hainan_ply_header and hainan_read_ply read every type exactly", {
  d <- syn_plot()[1:500, ]
  p <- tempfile(fileext = ".ply")
  write_test_ply(p, d, V2_TYPES, extra_header = "element face 0\nproperty list uchar int vertex_indices")
  h <- hainan_ply_header(p)
  expect_identical(h$format, "binary_little_endian"); expect_identical(h$n, 500)
  expect_identical(h$vertex$name, names(d))
  expect_identical(h$vertex$offset, c(0L, 8L, 16L, 24L, 25L, 26L, 27L, 31L))
  expect_identical(h$row_bytes, 35L)
  expect_identical(h$comments, "made by the unit tests")
  expect_identical(h$elements$name, c("vertex", "face"))
  r <- hainan_read_ply(p)
  expect_identical(r$x, d$x); expect_identical(r$z, d$z)
  expect_identical(r$red, as.integer(d$red))
  expect_identical(r$gt_tree_id, as.integer(d$gt_tree_id))
  expect_identical(attr(r, "ply_types")[["gt_tree_id"]], "int")
  r2 <- hainan_read_ply(p, c("pred_tree_id", "y"))
  expect_identical(names(r2), c("pred_tree_id", "y"))
  expect_identical(r2$y, d$y)
  expect_error(hainan_read_ply(p, "intensity"), "has no field intensity")
  # aliases and the unsigned and short types
  a <- data.frame(x = c(1.5, -2.25), c = c(250L, 3L), s = c(-3L, 7L), u16 = c(65535L, 1L),
                  u32 = c(4294967295, 5), i8 = c(-128L, 127L), f = c(0.5, 2))
  ta <- c(x = "float64", c = "uint8", s = "int16", u16 = "uint16", u32 = "uint32",
          i8 = "int8", f = "float32")
  pa <- tempfile(fileext = ".ply"); write_test_ply(pa, a, ta)
  ra <- hainan_read_ply(pa)
  expect_equal(ra$x, a$x); expect_identical(ra$c, a$c); expect_identical(ra$s, a$s)
  expect_identical(ra$u16, a$u16); expect_equal(ra$u32, a$u32); expect_identical(ra$i8, a$i8)
  expect_equal(ra$f, a$f)
})

test_that("the PLY reader refuses what it cannot read safely", {
  d <- data.frame(x = 1:3, y = 1:3)
  p <- tempfile(fileext = ".ply")
  write_test_ply(p, d, c(x = "float", y = "float"), format = "ascii")
  expect_error(hainan_read_ply(p), "only binary_little_endian")
  write_test_ply(p, d, c(x = "float", y = "float"))
  sz <- file.size(p)
  writeBin(readBin(p, "raw", sz)[seq_len(sz - 4L)], p)          # one value short
  expect_error(hainan_read_ply(p), "the header declares")
  writeLines(c("ply", "format binary_little_endian 1.0", "element vertex 1",
               "property list uchar int idx", "end_header"), p)
  expect_error(hainan_ply_header(p), "scalar properties only")
  writeLines(c("ply", "format binary_little_endian 1.0", "element face 0",
               "property float a", "element vertex 1", "property float x", "end_header"), p)
  expect_error(hainan_ply_header(p), "first element must be vertex")
  writeLines(c("ply", "format binary_little_endian 1.0", "element vertex 1",
               "property float128 x", "end_header"), p)
  expect_error(hainan_ply_header(p), "unknown property type")
  writeLines("not a ply", p)
  expect_error(hainan_ply_header(p), "not a PLY file")
})

## ---- identifiers, trees, cells and readings -------------------------------------------------
test_that("hainan_id_check accepts -1 and positive whole numbers only", {
  ok <- hainan_id_check(c(-1, 1, 2, 2, 7, -1))
  expect_true(ok$ok); expect_identical(ok$n_ids, 3L); expect_identical(ok$n_neg1, 2L)
  expect_identical(ok$n_positive, 4L)
  bad <- hainan_id_check(c(-1, 0, 3.5, NA, -2, 4))
  expect_false(bad$ok); expect_identical(bad$n_other, 4L); expect_identical(bad$n_ids, 1L)
})

test_that("hainan_tree_table applies the 1 m edge rule and the 100-point rule", {
  d <- syn_plot()
  bb <- hainan_bbox(d$x, d$y)
  expect_equal(unname(bb[["xmax"]] - bb[["xmin"]]), 100)
  t <- hainan_tree_table(d$x, d$y, d$gt_tree_id, bb)
  expect_identical(nrow(t), 22L)
  expect_identical(t$tree_id[t$touches_edge], 21L)                 # the tree at x = 99.5
  expect_identical(t$n_points[t$tree_id == 22], 60L)
  expect_identical(sum(t$scored), 20L)
  expect_false(t$scored[t$tree_id == 22])
  # exactly 1 m from a side touches; just over does not
  x <- c(0, 10, 1.0001, 1, 30); y <- c(0, 10, 10, 5, 30); id <- c(-1, 1, 2, 3, -1)
  bb2 <- hainan_bbox(x, y)
  t2 <- hainan_tree_table(x, y, id, bb2, min_points = 1)
  expect_identical(t2$touches_edge, c(FALSE, FALSE, TRUE))
  expect_identical(nrow(hainan_tree_table(1:3, 1:3, c(-1, -1, -1))), 0L)
})

test_that("cells, cell minima and the height proxy follow the rectangle's corner", {
  x <- c(0, 4.9, 5, 10, 10); y <- c(0, 0, 0, 10, 0); z <- c(1, 3, 2, 7, 5)
  bb <- hainan_bbox(x, y)
  k <- hainan_cells(x, y, bb, 5)
  expect_identical(k$ix, c(0L, 0L, 1L, 1L, 1L))                   # the far side joins the last cell
  expect_identical(k$iy, c(0L, 0L, 0L, 1L, 0L))
  cm <- hainan_cell_minima(x, y, z, bb, 5)
  expect_identical(nrow(cm), 3L)
  expect_identical(cm$zmin, c(1, 2, 7)); expect_identical(cm$n, c(2L, 2L, 1L))
  expect_equal(hainan_height_above_cell_min(x, y, z, bb, 5), c(0, 2, 0, 0, 3))
})

test_that("hainan_z_reading applies its three outcomes in the written order", {
  expect_identical(hainan_z_reading(-0.2, c(rep(0.1, 95), rep(3, 5)))$reading,
                   "height above ground")
  expect_identical(hainan_z_reading(-0.2, c(rep(0.1, 85), rep(3, 15)))$reading,
                   "not established")
  expect_identical(hainan_z_reading(612, 612 + runif(100, 0, 30))$reading,
                   "elevation or another datum")
  expect_identical(hainan_z_reading(-3, rep(0, 100))$reading, "height above ground")
  expect_equal(hainan_z_reading(0, c(0, 0, 1, 1))$share_at_ground, 0.5)
})

test_that("units, quantiles and density", {
  expect_identical(hainan_units_reading(c(xmin = 0, xmax = 100, ymin = 0, ymax = 118)), "metres")
  expect_identical(hainan_units_reading(c(xmin = 0, xmax = 328, ymin = 0, ymax = 328)),
                   "not established")
  q <- hainan_quantiles(0:100)
  expect_identical(names(q), c("q0", "q5", "q25", "q50", "q75", "q95", "q100"))
  expect_equal(unname(q), c(0, 5, 25, 50, 75, 95, 100))
  expect_true(all(is.na(hainan_quantiles(numeric()))))
  den <- hainan_density(2e5, c(xmin = 0, xmax = 100, ymin = 0, ymax = 80), 7000)
  expect_equal(unname(den[c("rect_m2", "per_m2_rect", "per_m2_hull", "per_m2_nominal")]),
               c(8000, 25, 2e5 / 7000, 20))
})

## ---- version 1 checks, admission and eligibility --------------------------------------------
test_that("return fields are matched by name and verified on every point", {
  rf <- hainan_return_fields(c("x", "scalar_Return_Number", "scalar_Number_Of_Returns"))
  expect_identical(rf$return_number, "scalar_Return_Number")
  expect_identical(rf$number_of_returns, "scalar_Number_Of_Returns")
  rf2 <- hainan_return_fields(c("x", "return_number", "number_of_returns", "returns"))
  expect_identical(unlist(rf2), c(return_number = "return_number",
                                  number_of_returns = "number_of_returns"))
  expect_true(all(is.na(unlist(hainan_return_fields(c("x", "y", "Tree_ID"))))))
  expect_true(hainan_returns_verified(c(1, 2, 1), c(2, 2, 1)))
  expect_false(hainan_returns_verified(c(1, 0, 1), c(2, 2, 1)))
  expect_false(hainan_returns_verified(c(1, 3), c(2, 2)))
  expect_false(hainan_returns_verified(NULL, NULL))
})

test_that("rectangles correspond when they share half of the smaller one", {
  a <- c(xmin = 0, xmax = 100, ymin = 0, ymax = 100)
  expect_equal(hainan_rect_overlap(a, c(xmin = 50, xmax = 150, ymin = 0, ymax = 100)), 0.5)
  expect_equal(hainan_rect_overlap(a, c(xmin = 200, xmax = 300, ymin = 0, ymax = 100)), 0)
  expect_equal(hainan_rect_overlap(a, c(xmin = 10, xmax = 20, ymin = 10, ymax = 20)), 1)
  from <- list(f1 = c(xmin = 5, xmax = 95, ymin = 5, ymax = 95),
               f2 = c(xmin = 160, xmax = 260, ymin = 0, ymax = 100),
               f3 = c(xmin = 1000, xmax = 1100, ymin = 0, ymax = 100))
  to <- list(r1 = a, r2 = c(xmin = 200, xmax = 300, ymin = 0, ymax = 100))
  co <- hainan_correspond(from, to)
  expect_identical(co$to, c("r1", "r2", NA))                      # f2 shares 60 of 100 m with r2
  expect_equal(co$share, c(1, 0.6, 0))
  expect_identical(hainan_correspond(from["f2"], to, min_share = 0.7)$to, NA_character_)
})

test_that("hainan_admission needs all three rules", {
  expect_true(hainan_admission(TRUE, TRUE, 30)$admitted)
  expect_false(hainan_admission(TRUE, TRUE, 29)$admitted)
  expect_false(hainan_admission(FALSE, TRUE, 100)$admitted)
  expect_false(hainan_admission(TRUE, FALSE, 100)$admitted)
  expect_false(hainan_admission(TRUE, TRUE, NA)$admitted)
})

test_that("hainan_eligibility takes the most restrictive rule, as amended", {
  ex <- c(segmentanytree = "not listed", forestformer3d = "not listed",
          treeisonet = "not listed", forestmamba = "could not be established",
          sam2point = "not listed")
  e <- hainan_eligibility(HAINAN_METHODS, returns_source = FALSE, agl_all = FALSE,
                          density = c(18.8, 170.3), exposure = ex,
                          source_note = "few ground points")
  el <- stats::setNames(e$eligibility, e$method)
  expect_identical(nrow(e), 12L)
  for (m in c("CHM-VWF", "multichm", "lmfauto", "SAM2Point")) expect_identical(el[[m]], "no")
  for (m in c("Li 2012", "AMS3D", "ptrees", "Treeiso", "TreeisoNet", "ForestMamba"))
    expect_identical(el[[m]], "only with a stated deviation", info = m)
  expect_identical(el[["SegmentAnyTree"]], "yes"); expect_identical(el[["ForestFormer3D"]], "yes")
  r <- stats::setNames(e$reason, e$method)
  expect_match(r[["CHM-VWF"]], "no source with verified returns")
  expect_match(r[["lmfauto"]], "tree tops, not point masks")
  expect_match(r[["SAM2Point"]], "prompted with the baseline's tree tops")
  expect_match(r[["Treeiso"]], "removes ground points by class 2")
  expect_match(r[["ForestMamba"]], "peaks of at least 1.5 m")
  cn <- stats::setNames(e$condition, e$method)
  expect_identical(cn[["Li 2012"]], "conditional on a terrain source: few ground points")
  expect_identical(cn[["Treeiso"]], "conditional on a ground source: few ground points")
  for (m in c("CHM-VWF", "multichm", "lmfauto", "SAM2Point", "SegmentAnyTree", "ForestFormer3D"))
    expect_identical(cn[[m]], "", info = m)                       # no condition on yes or no
  expect_false(any(grepl("conditional", e$reason)))
  expect_match(e$caveat[e$method == "Treeiso"], "lowest elevation")
  expect_false(any(grepl("density not stated", e$density_note)))
  expect_match(e$caveat[e$method == "ForestFormer3D"], "one scene shifted by its lowest z")
  expect_match(e$density_note[1], "18.8 to 170.3 points per m2 \\(all points\\)")
  e2 <- hainan_eligibility(HAINAN_METHODS, returns_source = TRUE, agl_all = TRUE,
                           density = c(1, 2), ground_class_all = TRUE,
                           exposure = c(ex, forestformer3d = "listed")[-2])
  el2 <- stats::setNames(e2$eligibility, e2$method)
  expect_identical(el2[["CHM-VWF"]], "no")                            # tree tops, no masks
  expect_identical(e2$rule_returns[e2$method == "CHM-VWF"], "deviation")
  expect_identical(el2[["Li 2012"]], "yes"); expect_identical(el2[["Treeiso"]], "yes")
  expect_identical(el2[["ForestMamba"]], "yes")
  expect_identical(el2[["SAM2Point"]], "only with a stated deviation")  # seeds need the returns source
  expect_identical(el2[["ForestFormer3D"]], "no")
})

## ---- ground points and the edge (Amendment 1) ------------------------------------------------
test_that("the lowest point of each cell keeps its label", {
  x <- c(1, 2, 3, 6, 7, 8); y <- c(1, 1, 1, 1, 1, 9); z <- c(5, 1, 1, 3, 2, 4)
  lab <- c(-1, 7, -1, 7, 8, -1)
  low <- hainan_cell_lowest(x, y, z, lab, hainan_bbox(x, y), 5)
  expect_identical(low$low_label, c(7, 8, -1))                    # tie in z: first in file order
  expect_identical(low$zmin, c(1, 2, 4)); expect_identical(low$n, c(3L, 2L, 1L))
})

test_that("the neighbour-maximum proxy and the rise between cells", {
  cells <- data.frame(ix = c(0L, 1L, 2L, 0L, 1L), iy = c(0L, 0L, 0L, 1L, 1L),
                      zmin = c(10, 12, 20, 11, 15))
  expect_identical(hainan_neighbour_max(cells), c(15, 20, 20, 15, 20))
  expect_equal(sort(hainan_adjacent_rise(cells)), sort(c(2, 8, 4, 1, 3)))
  # points on a slope: the stricter proxy is lower than the cell's own
  x <- c(1, 4, 6, 9); y <- c(1, 1, 1, 1); z <- c(0, 3, 5, 8)
  bb <- hainan_bbox(x, y)
  expect_equal(hainan_height_above_cell_min(x, y, z, bb, 5), c(0, 3, 0, 3))
  expect_equal(hainan_height_above_neighbour_max(x, y, z, bb, 5), c(-5, -2, 0, 3))
})

test_that("edge distances and the edge rule's sensitivity", {
  x <- c(0, 100, 0.005, 50, 52, 98.5, 30, 70); y <- c(0, 100, 50, 0.6, 50, 50, 30, 97.5)
  id <- c(-1, -1, 1, 2, 2, 3, 4, 5)
  dist <- hainan_tree_edge_distance(x, y, id)
  expect_equal(dist$min_edge_distance, c(0.005, 0.6, 1.5, 30, 2.5))
  s <- hainan_edge_sensitivity(dist, steps = c(0.01, 1, 2, 3), min_points = 1)
  expect_identical(s$n_edge, c(1L, 2L, 3L, 4L)); expect_identical(s$n_scored, c(4L, 3L, 2L, 1L))
  # at 1 m the counts are those of hainan_tree_table
  t <- hainan_tree_table(x, y, id, min_points = 1)
  expect_identical(sum(t$touches_edge), s$n_edge[2]); expect_identical(sum(t$scored), s$n_scored[2])
})

## ---- detector inputs ------------------------------------------------------------------------
test_that("the detector input drops the identifiers and keeps a reversible index", {
  d <- syn_plot()
  p <- tempfile(fileext = ".ply"); write_test_ply(p, d, V2_TYPES)
  src <- hainan_read_ply(p, c("x", "y", "z", "red", "green", "blue"))
  li <- hainan_input_las(src)
  expect_identical(li$colour_factor, 257L)
  expect_false(any(HAINAN_ID_FIELDS %in% names(li$las@data)))
  out <- tempfile(fileext = ".laz")
  hainan_write_las(li$las, out)
  chk <- hainan_check_input(out, src, li$colour_factor)
  expect_true(chk$ok)
  expect_lte(chk$max_coord_error, HAINAN_XYZ_SCALE / 2 + 1e-9)
  b <- .hainan_read_input(out)
  expect_identical(b$src_index, seq_len(nrow(d)))
  # joining the reference back by the index reproduces it point for point
  expect_identical(d$gt_tree_id[b$src_index], d$gt_tree_id)
  expect_true(all(b$ReturnNumber == 0L & b$NumberOfReturns == 0L & b$Classification == 0L &
                    b$Intensity == 0L))
  expect_identical(as.integer(b$R / 257L), as.integer(d$red))
  # a copy that still carries an identifier, or other points, fails the check
  bad <- li$las; bad <- lidR::add_lasattribute(bad, d$gt_tree_id + 0L, "gt_tree_id", "id")
  out2 <- tempfile(fileext = ".laz"); hainan_write_las(bad, out2)
  expect_match(paste(hainan_check_input(out2, src, 257L)$problems, collapse = " "),
               "identifier field")
  moved <- src; moved$x <- moved$x + 0.01
  expect_match(paste(hainan_check_input(out, moved, 257L)$problems, collapse = " "),
               "coordinate moved")
})

test_that("the input check refuses a wrong index, colour, return fields or count", {
  d <- syn_plot()[1:300, ]
  attr(d, "ply_types") <- V2_TYPES
  src <- d[, c("x", "y", "z", "red", "green", "blue")]
  attr(src, "ply_types") <- V2_TYPES[c("x", "y", "z", "red", "green", "blue")]
  mk <- function() hainan_input_las(src)$las                      # a fresh copy each time
  probs <- function(las, s = src, f = 257L) {
    out <- tempfile(fileext = ".laz"); hainan_write_las(las, out)
    paste(hainan_check_input(out, s, f)$problems, collapse = "; ")
  }
  expect_identical(probs(mk()), "")
  rev_idx <- mk(); rev_idx@data[[HAINAN_INDEX_FIELD]] <- rev(seq_len(nrow(src)))
  expect_match(probs(rev_idx), "src_index is not 1..n in order")
  expect_match(probs(mk(), f = 1L), "colour differs")
  ret <- mk(); ret@data$ReturnNumber <- rep(1L, nrow(src))
  ret@data$NumberOfReturns <- rep(1L, nrow(src))
  expect_match(probs(ret), "return, class or intensity fields are not 0")
  expect_match(probs(mk(), s = src[-1, ]), "the point count differs")
})

test_that("compact sequences never reach a LAZ file silently", {
  # rlas 1.9.2 writes R's compact sequences wrongly as extra attributes. The
  # guarded writer must either refuse such a file or, once rlas is fixed,
  # write it so that it reads back unchanged.
  dd <- data.frame(X = (1:50) * 0.5, Y = (1:50) * 0.5, Z = (1:50) * 0.25)
  las <- suppressWarnings(suppressMessages(lidR::LAS(dd)))
  las <- lidR::add_lasattribute(las, seq_len(50), "idx", "row")       # a compact sequence
  out <- tempfile(fileext = ".laz")
  res <- tryCatch(hainan_write_las(las, out), error = function(e) conditionMessage(e))
  if (is.character(res) && length(res) == 1L && grepl("^hainan:", res)) {
    expect_match(res, "subscript out of bounds")
    expect_false(file.exists(out))                       # the refused file is not left behind
  } else {
    expect_identical(suppressWarnings(lidR::readLAS(out))$idx, seq_len(50))
  }
  # the input builder materialises its index, so its round trip holds
  src <- data.frame(x = 700000 + 1:2000 / 7, y = 2100000 + 1:2000 / 11, z = 400 + 1:2000 / 13)
  li <- hainan_input_las(src, types = c(x = "double", y = "double", z = "double"))
  out2 <- tempfile(fileext = ".laz"); hainan_write_las(li$las, out2)
  expect_identical(.hainan_read_input(out2)$src_index, seq_len(2000))
})

test_that("offsets at the source minima keep coordinates on a shifted grid", {
  k <- 0:999
  src <- data.frame(x = 310004.09365 + k * 0.001, y = 2112090.30465 + (k %% 97) * 0.001,
                    z = 1015.96555 + (k %% 13) * 0.001)
  types <- c(x = "double", y = "double", z = "double")
  err <- function(offset) {
    li <- hainan_input_las(src, types = types, offset = offset)
    out <- tempfile(fileext = ".laz"); hainan_write_las(li$las, out)
    hainan_check_input(out, src)$max_coord_error
  }
  expect_lt(err("min"), 1e-8)
  expect_gt(err("floor"), 1e-5)              # 0.09365 m lies half a step off the 0.1 mm grid
  expect_lte(err("floor"), HAINAN_XYZ_SCALE / 2 + 1e-9)
})

## ---- download ------------------------------------------------------------------------------
test_that("hainan_download fetches, verifies, retries and writes the manifest last", {
  src <- tempfile(); dir.create(file.path(src, "v2"), recursive = TRUE)
  dir.create(file.path(src, "v1"))
  writeLines("plot one", file.path(src, "v2", "region_1_GT_Pred_RGB.ply"))
  writeLines("first version", file.path(src, "v1", "Hainan_plot_0001_001_test.ply"))
  files <- pin_files(src, data.frame(filename = c("region_1_GT_Pred_RGB.ply",
                                                  "Hainan_plot_0001_001_test.ply"),
                                     version = c("v2", "v1"), stringsAsFactors = FALSE))
  log <- character()
  fetch <- function(url, dest) {
    log <<- c(log, url)
    f <- sub("^.*/files/(.*)/content$", "\\1", url)
    v <- if (grepl("^region", f)) "v2" else "v1"
    file.copy(file.path(src, v, f), dest, overwrite = TRUE)
  }
  raw <- file.path(tempfile(), "raw")
  m <- suppressMessages(capture.output(r <- DL$hainan_download(raw, files, fetch = fetch,
                                                                pause = 0)))
  expect_identical(r$status, c("downloaded", "downloaded"))
  expect_true(file.exists(file.path(raw, "v1", "Hainan_plot_0001_001_test.ply")))
  expect_true(file.exists(file.path(dirname(raw), "download_manifest.csv")))
  expect_identical(log, files$url)
  # present files are kept; a corrupt one is fetched again
  writeLines("corrupt", file.path(raw, "v2", "region_1_GT_Pred_RGB.ply"))
  log <- character()
  capture.output(r <- DL$hainan_download(raw, files, fetch = fetch, pause = 0))
  expect_identical(r$status, c("downloaded", "present")); expect_length(log, 1L)
  # a fetch that always returns the wrong bytes fails after three attempts, no manifest
  wrong <- function(url, dest) writeLines("wrong", dest)
  unlink(file.path(raw, "v1", "Hainan_plot_0001_001_test.ply"))
  expect_error(suppressMessages(capture.output(
    DL$hainan_download(raw, files, fetch = wrong, pause = 0))), "1 of 2 pinned files failed")
  expect_false(file.exists(file.path(dirname(raw), "download_manifest.csv")))
  expect_false(file.exists(file.path(raw, "v1", "Hainan_plot_0001_001_test.ply.part")))
  expect_error(DL$hainan_download(raw, files, fetch = NULL), "fetch must be a function")
})

## ---- the audit driver on a synthetic release -------------------------------------------------
test_that("the audit and input stages run end to end on a synthetic release", {
  raw <- tempfile(); dir.create(file.path(raw, "v2"), recursive = TRUE)
  dir.create(file.path(raw, "v1"))
  d1 <- syn_plot(seed = 1); d2 <- syn_plot(x0 = 701000, zbase = 640, seed = 2)
  write_test_ply(file.path(raw, "v2", "region_1_GT_Pred_RGB.ply"), d1, V2_TYPES)
  write_test_ply(file.path(raw, "v2", "region_2_GT_Pred_RGB.ply"), d2, V2_TYPES)
  v1 <- data.frame(x = d2$x[1:200], y = d2$y[1:200], z = d2$z[1:200],
                   return_number = 1L, number_of_returns = 1L, Tree_ID = 0L)
  write_test_ply(file.path(raw, "v1", "Hainan_plot_0001_001_test.ply"), v1,
                 c(x = "double", y = "double", z = "double", return_number = "uchar",
                   number_of_returns = "uchar", Tree_ID = "int"))
  files <- pin_files(raw, data.frame(filename = c("region_1_GT_Pred_RGB.ply",
                                                  "region_2_GT_Pred_RGB.ply",
                                                  "Hainan_plot_0001_001_test.ply"),
                                     version = c("v2", "v2", "v1"), stringsAsFactors = FALSE))
  out <- file.path(tempfile(), "audit")
  capture.output(res <- AU$run_audit(raw, files, out))
  pl <- res$plots
  expect_identical(pl$plot, c("region_1", "region_2"))
  expect_identical(pl$n_trees, c(22L, 22L)); expect_identical(pl$n_scored, c(20L, 20L))
  expect_identical(pl$n_edge, c(1L, 1L)); expect_identical(pl$n_trees_lt100, c(1L, 1L))
  expect_identical(pl$z_reading, c("height above ground", "elevation or another datum"))
  expect_identical(pl$units, c("metres", "metres"))
  expect_true(all(pl$gt_ok & pl$pred_ok))
  expect_identical(pl$admitted, c(FALSE, FALSE))                   # 20 scored trees < 30
  expect_equal(pl$share_neg1, c(51^2, 51^2) / (51^2 + 20 * 150 + 150 + 60))
  expect_identical(res$v1$corresponds_to, "region_2")
  expect_true(res$v1$returns_verified)
  for (f in c("inventory.csv", "schema.csv", "plots.csv", "trees.csv", "cells.csv", "v1.csv",
              "exposure.csv", "eligibility.csv", "audit.json", "ground.csv",
              "edge_sensitivity.csv", "edge_strip.csv", "tree_edge.csv"))
    expect_true(file.exists(file.path(out, f)), info = f)
  # the synthetic ground grid is labelled -1, so every cell's lowest point is -1
  gr <- read.csv(file.path(out, "ground.csv"))
  expect_equal(gr$share_cells_low_neg1, c(1, 1)); expect_equal(gr$share_cells_low_ref, c(0, 0))
  es <- read.csv(file.path(out, "edge_sensitivity.csv"))
  expect_identical(es$n_edge[es$plot == "all" & es$edge_m == 1], 2L)
  expect_identical(es$n_scored[es$plot == "all" & es$edge_m == 1], sum(pl$n_scored))
  st <- read.csv(file.path(out, "edge_strip.csv"))
  expect_identical(st$n_edge, c(1L, 1L))
  expect_identical(st$n_crop_line, c(0L, 0L))            # the edge tree ends 0.1 m short of x = 100
  expect_identical(jsonlite::read_json(file.path(out, "audit.json"))$rlas,
                   as.character(utils::packageVersion("rlas")))
  el <- stats::setNames(res$eligibility$eligibility, res$eligibility$method)
  expect_identical(el[["CHM-VWF"]], "no")                           # region_1 has no returns source
  expect_identical(el[["Li 2012"]], "only with a stated deviation") # region_2 is not normalised
  # the input stage writes, checks and seals; it never rewrites a root
  root <- file.path(tempfile(), "inputs")
  capture.output(m <- AU$run_inputs(raw, files, root))
  expect_true(newfor_sealed(root))
  expect_identical(sort(m$file), sort(c("region_1/cloud.laz", "region_1/input.json",
                                        "region_2/cloud.laz", "region_2/input.json")))
  rec <- jsonlite::read_json(file.path(root, "region_2", "input.json"))
  expect_identical(unlist(rec$fields_dropped), c("gt_tree_id", "pred_tree_id"))
  expect_identical(rec$code$rlas, as.character(utils::packageVersion("rlas")))
  expect_match(rec$code$code_sha256$hainan_lib.R, "^[0-9a-f]{64}$")
  expect_lt(rec$max_coordinate_error_m, HAINAN_XYZ_SCALE / 2 + 1e-9)
  b <- suppressWarnings(lidR::readLAS(file.path(root, "region_2", "cloud.laz")))
  expect_identical(b$src_index, seq_len(nrow(d2)))
  expect_error(AU$run_inputs(raw, files, root), "never rewritten")
})
