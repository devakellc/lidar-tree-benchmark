# Unit tests for density_windows_lib.R: windows of measured core density and
# their edges, the slices a cell is pooled in and their description, pooling
# on the plot resamples with zero counts outside a slice or region, excess
# and corrected F1, and shortfalls from the best detector. Synthetic counts.
source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "density_routing_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "density_windows_lib.R"), local = TRUE)

dw_f1 <- function(TP, n_ref, tp_core, n_det) {
  r <- TP / n_ref; p <- tp_core / n_det; 2 * r * p / (r + p) }

# Three plots in two sites at two levels; densities on the windows' edges.
dw_fix <- function() data.frame(
  site = c("S", "S", "T", "S", "S", "T"), plot = c("p1", "p2", "p3", "p1", "p2", "p3"),
  level = rep(c("4", "2"), each = 3), n_ref = c(10, 8, 6, 10, 8, 6),
  core_frdens = c(2.0, 1.99, 1.5, 1.0, 1.2, 0.99), core_pdens = c(4, 4.1, 3.9, 2, 2.1, 1.9),
  stringsAsFactors = FALSE)

# Counts of detectors a and b (observed, and null at a quarter of them) in
# every slice of the fixture, and resamples of the three plots (three draws).
dw_rows <- function() {
  cells <- dw_fix()
  sl <- dw_slices(cells)
  counts <- do.call(rbind, lapply(c("baseline", "null"), function(v) do.call(rbind, lapply(
    c("a", "b"), function(a) {
      tp <- c(5, 4, 3, 6, 5, 2) - (a == "b") * 1
      if (v == "null") tp <- tp / 4
      data.frame(variant = v, cells[c("site", "plot", "level", "n_ref")], detector = a, TP = tp,
                 tp_core = tp, n_det = c(9, 7, 8, 9, 6, 5), stringsAsFactors = FALSE)
    }))))
  merge(counts, sl[c("site", "plot", "level", "slice")], by = c("site", "plot", "level"))
}
dw_W <- function() matrix(c(1, 1, 1, 2, 0, 1, 0, 2, 1), 3,
                          dimnames = list(c("S::p1", "S::p2", "T::p3"), NULL))
# Pooled F1 of one detector and variant over the given cells, plots weighted.
dw_pool <- function(rows, det, w, variant = "baseline") {
  x <- rows[rows$detector == det & rows$variant == variant, ]
  ww <- w[x$plot]
  dw_f1(sum(ww * x$TP), sum(ww * x$n_ref), sum(ww * x$tp_core), sum(ww * x$n_det))
}

test_that("densities join by site, plot and level; a missing or repeated cell stops", {
  cells <- data.frame(site = "S", plot = "p1", level = c("4", "2"), stringsAsFactors = FALSE)
  dens <- data.frame(site = "S", plot = "p1", level = c("2", "4"), core_frdens = c(1.1, 2.2),
                     core_pdens = c(2, 4), stringsAsFactors = FALSE)
  j <- dw_join_density(cells, dens)
  expect_equal(j$core_frdens, c(2.2, 1.1))
  expect_equal(j$core_pdens, c(4, 2))
  expect_error(dw_join_density(transform(cells, level = c("4", "1")), dens), "No measured density for 1 cells")
  expect_error(dw_join_density(cells, rbind(dens, dens)), "Duplicate")
})

test_that("windows hold their lower edge, not their upper edge, and split by level", {
  sl <- dw_slices(dw_fix())
  in_w <- function(w) sort(paste(sl$plot, sl$level)[sl$slice == w])
  expect_equal(in_w("2-2.5"), "p1 4")
  expect_equal(in_w("1.5-2"), c("p2 4", "p3 4"))
  expect_equal(in_w("1-1.25"), c("p1 2", "p2 2"))
  expect_equal(in_w("0-1"), "p3 2")
  expect_equal(in_w("1-2"), c("p1 2", "p2 2", "p2 4", "p3 4"))
  expect_equal(in_w("0-2"), c("p1 2", "p2 2", "p2 4", "p3 2", "p3 4"))
  expect_equal(in_w("1.5-2 @ 4"), c("p2 4", "p3 4"))
  expect_equal(in_w("1-2 @ 2"), c("p1 2", "p2 2"))
  expect_equal(in_w("level 2"), c("p1 2", "p2 2", "p3 2"))
  expect_false(any(c("1.25-1.5", "8-Inf") %in% sl$slice))
  k <- sl[sl$slice == "1-2 @ 2", ][1, ]
  expect_identical(c(k$slice_window, k$slice_level), c("1-2", "2"))
  k <- sl[sl$slice == "level 4", ][1, ]
  expect_identical(c(k$slice_window, k$slice_level), c("all", "4"))
})

test_that("a slice is described by its cells, plots, stems and median densities", {
  d <- dw_describe(dw_slices(dw_fix()), c("4", "2"))
  x <- d[d$slice == "1-2", ]
  expect_equal(c(x$cells, x$plots, x$stems), c(4, 3, 10 + 8 + 8 + 6))
  expect_equal(x$frdens_median, median(c(1.0, 1.2, 1.99, 1.5)))
  expect_equal(x$pdens_median, median(c(2, 2.1, 4.1, 3.9)))
  expect_equal(c(x$cells_4, x$cells_2), c(2, 2))
})

test_that("a slice pools the counts it holds on every resample, zero elsewhere", {
  rows <- dw_rows(); W <- dw_W()
  s <- dw_score(rows, W, c("S", "T"))
  r12 <- rows[rows$slice == "1-2", ]
  m <- dw_metric(s, "a", "1-2")
  expect_equal(m$e, dw_pool(r12, "a", c(p1 = 1, p2 = 1, p3 = 1)))
  expect_equal(m$d, sapply(1:3, function(b) dw_pool(r12, "a", setNames(W[, b], c("p1", "p2", "p3")))))
  # p1 has no cell in 1.5 to 2, so the draw that holds only p1 and p3 pools p3 alone
  r15 <- rows[rows$slice == "1.5-2", ]
  expect_equal(dw_metric(s, "a", "1.5-2")$d[2], dw_pool(r15, "a", c(p1 = 2, p2 = 0, p3 = 1)))
  # a region takes its own plots' rows of the resamples
  sS <- dw_score(rows, W, "S")
  expect_equal(dw_metric(sS, "a", "1-2")$d,
               sapply(1:3, function(b) dw_pool(r12[r12$site == "S", ], "a", setNames(W[, b], c("p1", "p2", "p3")))))
})

test_that("differences are paired, and excess and corrected F1 use the null variant", {
  rows <- dw_rows(); s <- dw_score(rows, dw_W(), c("S", "T"))
  r <- rows[rows$slice == "0-2", ]
  one <- c(p1 = 1, p2 = 1, p3 = 1)
  o <- dw_pool(r, "a", one); n <- dw_pool(r, "a", one, "null")
  expect_equal(dw_estimate(s, "a", "0-2", "F1_excess")$estimate, o - n)
  expect_equal(dw_estimate(s, "a", "0-2", "F1_corrected")$estimate, (o - n) / (1 - n))
  d <- dw_estimate(s, "a", "0-2", "F1", versus = "b")
  expect_equal(d$estimate, o - dw_pool(r, "b", one))
  expect_equal(d$defined_draws, 3)
  dd <- dw_metric(s, "a", "0-2")$d - dw_metric(s, "b", "0-2")$d
  expect_equal(c(d$lower, d$upper), unname(quantile(dd, c(0.025, 0.975))))
})

test_that("shortfalls are measured from the best candidate, chosen once and in every draw", {
  s <- list(groups = paste("baseline", c("x", "y", "z"), "level 1", sep = "|"),
            estimate = list(F1 = c(0.5, 0.4, 0.45)),
            draws = list(F1 = cbind(c(0.5, 0.3, 0.6, 0.5), c(0.4, 0.45, 0.5, 0.2),
                                    c(0.45, 0.5, 0.4, 0.55))))
  f <- dw_shortfall(s, c("x", "y", "z"), c("x", "y"), "level 1")
  expect_equal(f$best, rep("x", 3))
  expect_equal(f$shortfall, c(0, 0.1, 0.05))
  expect_equal(f$share_best, c(0.75, 0.25, NA))
  expect_equal(c(f$shortfall_lower[3], f$shortfall_upper[3]),
               unname(quantile(c(0.05, -0.05, 0.2, -0.05), c(0.025, 0.975))))
  expect_equal(f$shortfall_upper[1], unname(quantile(c(0, 0.15, 0, 0), 0.975)))
  expect_error(dw_shortfall(s, c("x", "y"), c("x", "w"), "level 1"), "Every candidate")
})
