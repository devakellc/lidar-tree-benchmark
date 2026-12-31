source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "sat_semantics_lib.R"), local = TRUE)
suppressMessages(library(data.table))

# A binary PLY as SegmentAnyTree writes it: float x, y, z and short labels.
write_ply <- function(path, x, y, z, preds, n_header = length(x)) {
  con <- file(path, "wb"); on.exit(close(con))
  writeLines(c("ply", "format binary_little_endian 1.0", sprintf("element vertex %d", n_header),
               "property float x", "property float y", "property float z",
               "property short preds", "end_header"), con, sep = "\n")
  for (i in seq_along(x)) {
    writeBin(c(x[i], y[i], z[i]), con, size = 4L, endian = "little")
    writeBin(as.integer(preds[i]), con, size = 2L, endian = "little")
  }
}

test_that("the PLY reader returns float32 coordinates and signed labels row by row", {
  f <- tempfile(fileext = ".ply")
  write_ply(f, c(0.1, 2.5, 90.123), c(1, 0, 3.3), c(0, 40.004, 1e-3), c(1L, -1L, 7L))
  p <- ss_read_ply(f)
  expect_identical(names(p), c("x", "y", "z", "preds"))
  expect_identical(p$x, ss_float32(c(0.1, 2.5, 90.123)))
  expect_identical(p$preds, c(1L, -1L, 7L))
  write_ply(f, 1, 2, 3, 0L, n_header = 2L)
  expect_error(ss_read_ply(f), "does not hold 2 rows")
})

test_that("float32 rounding keeps representable values and rounds the rest", {
  expect_identical(ss_float32(c(0, 0.5, -2, 1024.25)), c(0, 0.5, -2, 1024.25))
  expect_equal(ss_float32(0.1), 0.100000001490116, tolerance = 1e-15)
  expect_false(ss_float32(0.1) == 0.1)
})

test_that("classes are found under millimetre truncation and refused when ambiguous", {
  o <- c(100, 200, 10)
  r <- ss_mm_keys(c(100.01, 100.05, 100.05, 100.200, 100.201, 101), c(200, 200, 200, 200, 200, 201),
                  c(10, 10.5, 10.5, 11, 11, 12), o)
  cls <- c(2L, 5L, 5L, 1L, 2L, 3L)
  # Rows 1-2 are the clip rows less 0 or 1 mm; row 2 matches two clip rows of
  # one class; row 3 sits 1 mm from two rows of different classes; row 4 has
  # no clip row within 1 mm.
  q <- ss_mm_keys(c(100.009, 100.05, 100.200, 100.5), c(199.999, 200, 199.999, 200),
                  c(10, 10.499, 10.999, 10), o)
  x <- ss_class_lookup(q, r, cls)
  expect_identical(x$cls, c(2L, 5L, NA, NA))
  expect_identical(x$unmatched, 1L)
  expect_identical(x$ambiguous, 1L)
})

test_that("NEON cell counts split the core points by label, height and class", {
  tree <- c(TRUE, TRUE, FALSE, TRUE, FALSE, TRUE)
  grouped <- c(TRUE, FALSE, FALSE, TRUE, FALSE, FALSE)
  h <- c(0.1, 0.6, 0.2, 2, 5, NA)
  cls <- c(2L, 1L, 2L, 1L, NA, 2L)
  k <- ss_neon_counts(tree, grouped, h, cls)
  expect_equal(unname(k[c("n", "tree", "grouped", "tree_grouped")]), c(6, 4, 2, 2))
  expect_equal(unname(k[c("n_low", "tree_low", "n_high", "tree_high")]), c(2, 1, 2, 1))
  expect_equal(unname(k[c("n_ground", "tree_ground", "no_height", "no_class")]), c(3, 2, 1, 1))
})

test_that("FGI-EMIT counts give the confusion table and the grouped correct points", {
  truth <- c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE)
  pred <- c(TRUE, TRUE, FALSE, TRUE, FALSE, FALSE)
  grouped <- c(TRUE, FALSE, FALSE, TRUE, FALSE, FALSE)
  k <- ss_fgi_counts(truth, pred, grouped)
  expect_equal(unname(k[c("tp", "fp", "fn", "tn", "n_union", "tp_grouped")]), c(2, 1, 1, 2, 4, 1))
  expect_equal(unname(k[c("n", "n_true", "n_false", "n_pred")]), c(6, 3, 3, 3))
})

test_that("the background comparison finds changed, ambiguous and orphan rows", {
  xyz <- cbind(c(1, 2, 3, 4, 4), c(0, 0, 0, 0, 0), c(5, 6, 7, 8, 8))
  before <- c(1L, 0L, 2L, 3L, 3L)
  same <- ss_background_compare(xyz, before, xyz[c(1, 3, 4, 5), ], c(1L, 2L, 3L, 3L))
  expect_equal(unname(same[c("rows", "changed", "ambiguous", "orphan_after")]), c(5, 0, 0, 0))
  expect_equal(unname(same[c("inst_before", "inst_after")]), c(3, 3))
  # Row 2 gains a label, row 3 loses one; rows 4-5 share coordinates that
  # carry two labels after the step; one kept point is not a row of the cloud.
  diff <- ss_background_compare(xyz, before, rbind(xyz[c(1, 2, 4, 5), ], c(9, 9, 9)),
                                c(1L, 4L, 3L, 5L, 6L))
  expect_equal(unname(diff[c("changed", "ambiguous", "orphan_after")]), c(2, 2, 1))
  expect_equal(unname(diff[c("inst_before", "inst_after")]), c(3, 5))
})

test_that("pooled ratios sum counts over plots and resample plots within site", {
  counts <- data.frame(tp = c(9, 1, 5), n = c(10, 10, 100),
                       row.names = c("A::p1", "A::p2", "B::p3"))
  W <- mt_plot_weights(c("A", "A", "B"), c("p1", "p2", "p3"), n_boot = 200, seed = 7)
  p <- ss_pooled(counts, W, list(rate = c("tp", "n")))
  expect_equal(p$estimate, 15 / 120)
  expect_true(p$lower <= p$estimate && p$estimate <= p$upper)
  expect_true(all(colSums(W[c("A::p1", "A::p2"), ]) == 2) && all(W["B::p3", ] == 1))
  expect_equal(unname(ss_ratio(counts, list(rate = c("tp", "n")))), 15 / 120)
  expect_error(ss_pooled(counts[1:2, ], W, list(rate = c("tp", "n"))), "missing")
})
