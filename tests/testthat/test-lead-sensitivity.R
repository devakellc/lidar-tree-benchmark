source(file.path("..", "..", "scripts", "sweep_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "census_null_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "lead_sensitivity_lib.R"), local = TRUE)

f1 <- function(TP, n_ref, tp_core, n_det) {
  r <- TP / n_ref; p <- tp_core / n_det; 2 * r * p / (r + p) }
cells <- function(scheme, variant, detector, TP, tp_core, n_det, n_ref = 10)
  data.frame(scheme = scheme, variant = variant, site = c("S1", "S1", "S2"),
             plot = c("P1", "P2", "P3"), detector = detector, n_ref = n_ref, n_det = n_det,
             TP = TP, tp_core = tp_core, stringsAsFactors = FALSE)

test_that("the forms of a lead follow their definitions", {
  L <- ls_forms(0.6, 0.4, 0.5, 0.3)
  expect_equal(unname(L[, "observed"]), 0.1)
  expect_equal(unname(L[, "null"]), 0.1)
  expect_equal(unname(L[, "excess"]), 0)
  expect_equal(unname(L[, "corrected"]), (0.2 / 0.6) - (0.2 / 0.7))
  L <- ls_forms(0.7, 0.4, 0.5, 0.3)
  expect_equal(unname(L[, "shared"]), 0.1 / 0.7)
  v <- ls_ci(c(1, seq(0, 2, length.out = 101)))
  expect_equal(v$estimate, 1)
  expect_equal(c(v$lower, v$upper), c(0.05, 1.95))
})

test_that("pooling sums counts, pairs the leads and their changes", {
  x <- rbind(cells("A", "observed", "chm_vwf", c(5, 4, 6), c(5, 3, 6), c(8, 8, 9)),
             cells("A", "null", "chm_vwf", c(3, 2, 2), c(2, 2, 2), c(8, 8, 9)),
             cells("A", "observed", "sat", c(7, 6, 6), c(6, 5, 6), c(9, 9, 9)),
             cells("A", "null", "sat", c(4, 3, 3), c(3, 3, 3), c(9, 9, 9)),
             cells("B", "observed", "chm_vwf", c(6, 4, 6), c(5, 4, 6), c(7, 8, 9)),
             cells("B", "null", "chm_vwf", c(3, 3, 2), c(2, 2, 2), c(7, 8, 9)),
             cells("B", "observed", "sat", c(8, 6, 7), c(7, 6, 7), c(9, 8, 9)),
             cells("B", "null", "sat", c(4, 4, 3), c(3, 3, 3), c(9, 8, 9)))
  W <- mt_plot_weights(x$site, x$plot, 200, 1)
  p <- ls_pool(x, W, list(all = c("S1", "S2"), one = "S1"), changes = list(c("A", "B")))
  s <- p$scores[p$scores$scope == "all" & p$scores$scheme == "A", ]
  fa <- f1(19, 30, 17, 27); na <- f1(10, 30, 9, 27)
  fb <- f1(15, 30, 14, 25); nb <- f1(7, 30, 6, 25)
  expect_equal(s$F1[s$detector == "sat"], fa)
  expect_equal(s$null_F1[s$detector == "sat"], na)
  expect_equal(s$corrected[s$detector == "sat"], (fa - na) / (1 - na))
  expect_equal(s$tp_core[s$detector == "sat"], 17)
  expect_equal(s$rank_F1[s$detector == "sat"], 1)
  l <- p$leads[p$leads$scope == "all" & p$leads$scheme == "A", ]
  expect_equal(l$estimate[l$form == "excess"], (fa - na) - (fb - nb))
  expect_equal(l$estimate[l$form == "shared"], ((fa - na) - (fb - nb)) / (1 - nb))
  expect_true(all(l$lower <= l$estimate & l$estimate <= l$upper))
  lb <- p$leads[p$leads$scope == "all" & p$leads$scheme == "B", ]
  ch <- p$changes[p$changes$scope == "all", ]
  expect_equal(ch$estimate, lb$estimate - l$estimate)
  expect_equal(unique(p$scores$n_plots[p$scores$scope == "one"]), 2)
  # Without a null only the observed form is defined.
  o <- ls_pool(x[x$variant == "observed", ], W, list(all = c("S1", "S2")))
  expect_equal(o$leads$estimate[o$leads$form == "observed" & o$leads$scheme == "A"], fa - fb)
  expect_true(all(is.na(o$leads$estimate[o$leads$form != "observed"])))
})

test_that("margin in both moves matched margin detections into precision", {
  x <- ls_margin_in_both(data.frame(n_det = 10, TP = 7, tp_core = 5))
  expect_equal(c(x$n_det, x$tp_core), c(12, 7))
})

test_that("re-scoring matches score_plot in every scored area, observed and shifted", {
  stems <- data.frame(individualID = paste0("s", 1:5), E = c(2, 8, -5, 9.5, 0),
                      N = c(3, -6, 4, 9.5, -9), height = c(20, 15, 18, 12, 25),
                      crown_class = "dominant", stringsAsFactors = FALSE)
  det <- data.frame(x = c(2.5, 8, -4, 11.5, 1, 6, -12, 13),
                    y = c(3, -5, 4.5, 10, -8, 6, 0, -13), z = c(19, 14, 17, 11, 24, 16, 15, 13))
  core <- sf::st_sfc(sf::st_polygon(list(rbind(c(-10, -10), c(0, -10), c(0, 10), c(-10, 10),
                                                c(-10, -10)))), crs = 32610)
  refs <- data.frame(E = c(-5, -1, 0), N = c(4, -9, 5), height = c(18, 25, 10),
                     crown_class = "dominant")
  offs <- list(c(9, 3), c(14, 20))
  x <- ls_plot_counts(stems, det, 0, 0, 10, offs, 4, core, refs)
  cnt <- function(sp) c(sp$n_ref, sp$n_det, sp$TP, if (sp$n_det) round(sp$precision * sp$n_det) else 0)
  inbox <- function(d) d[abs(d$x) <= 10 & abs(d$y) <= 10, ]
  incore <- function(d) d[neon_support_inside(d$x, d$y, core), ]
  s1 <- stems[neon_support_inside(stems$E, stems$N, core), ]
  repo <- function(d) list(
    nominal = cnt(score_plot(stems, d, 4, 0, 0, 10)),
    nominal_inside = cnt(score_plot(stems, inbox(d), 4, 0, 0, 10)),
    census = unlist(score_plot(refs, d, 4, NA, NA, core_geometry = core)[CN_COUNTS]),
    census_inside = unlist(score_plot(refs, incore(d), 4, NA, NA, core_geometry = core)[CN_COUNTS]),
    interior_nominal = unlist(score_plot(s1, d, 4, NA, NA, core_geometry = core)[CN_COUNTS]))
  obs <- repo(det)
  shifted <- lapply(offs, function(o) repo(shift_detections(det, 0, 0, 14, o)))
  for (nm in names(obs)) {
    row <- function(v) unname(unlist(x[x$scheme == nm & x$variant == v, CN_COUNTS]))
    expect_equal(row("observed"), unname(obs[[nm]]))
    expect_equal(row("null"), unname(shifted[[1]][[nm]] + shifted[[2]][[nm]]) / 2)
  }
  # The inside area loses the match of the stem whose apex lies outside the box.
  expect_lt(obs$nominal_inside[3], obs$nominal[3])
  expect_identical(unique(x$scheme[!grepl("^census|interior", x$scheme)]),
                   c("nominal", "nominal_inside"))
  expect_identical(nrow(ls_plot_counts(stems, det, 0, 0, 10, offs, 4)), 4L)
})

test_that("tied records are counted with their events, values and eligibility", {
  ai <- data.frame(
    individualID = c("a", "b", "b", "c", "c", "d", "d", "e", "e"),
    date = c("2021-06-01", "2021-06-01", "2021-09-01", "2020-05-01", "2022-05-01",
             "2019-05-01", "2023-05-01", "2021-05-01", "2018-05-01"),
    eventID = c("e1", "e1", "e2", "e3", "e4", "e5", "e6", "e1", "e7"),
    height = c(10, 12, 13, 20, 20, 8, 9, 5, 4),
    stemDiameter = c(15, 30, 30, 25, 25, 12, 9.5, 11, 11),
    plantStatus = "Live", growthForm = "single bole tree", stringsAsFactors = FALSE)
  t <- ls_tied_records(ai, c("a", "b", "c", "d", "e"))
  expect_identical(t$individualID, c("b", "c", "d"))
  expect_identical(t$events, c(2L, 2L, 2L))
  expect_identical(t$height_differs, c(TRUE, FALSE, TRUE))
  expect_identical(t$diameter_differs, c(FALSE, FALSE, TRUE))
  expect_identical(t$eligibility_changes, c(FALSE, FALSE, TRUE))
  ai$plantStatus[5] <- "Standing dead"
  expect_true(ls_tied_records(ai, "c")$eligibility_changes)
  expect_identical(nrow(ls_tied_records(ai, "a")), 0L)
})

test_that("the simulation compares each form with the oracle lead", {
  x <- data.frame(pattern = "p", D = 240, p = 1, ref = "complete", tol = c(4, 2, 4, 2, 4, 2),
                  detector = rep(c("baseline", "b_more_skill", "zero_skill"), each = 2),
                  F1 = c(0.5, 0.4, 0.6, 0.45, 0.3, 0.2), null_F1 = c(0.3, 0.2, 0.32, 0.21, 0.3, 0.2),
                  oracle_F1 = c(0.4, 0.3, 0.45, 0.33, NA, NA), stringsAsFactors = FALSE)
  s <- ls_simulation(x)
  expect_identical(unique(s$leads$detector), "b_more_skill")
  l <- s$leads[s$leads$tol == 4, ]
  expect_equal(l$excess, (0.6 - 0.32) - (0.5 - 0.3))
  expect_equal(l$oracle, 0.05)
  expect_equal(s$summary$null_difference, mean(c(0.02, 0.01)))
  expect_equal(s$summary$observed, mean(abs(c(0.1 - 0.05, 0.05 - 0.03))))
  expect_equal(s$summary$shared, mean(abs(c(0.08 / 0.7 - 0.05, 0.04 / 0.8 - 0.03))))
  expect_error(ls_simulation(rbind(x, x[2, ])), "appears twice")
})

test_that("at fixed skill excess F1 falls with the null and corrected F1 does not", {
  eq <- ls_fixed_skill(0.45, 0.45, c(0.3, 0.4, 0.5))
  expect_equal(eq$corrected, rep(0.45, 3))
  expect_true(all(diff(eq$excess) < 0))
  un <- ls_fixed_skill(0.3, 0.6, c(0.3, 0.4, 0.5))
  expect_true(all(diff(un$corrected) > 0))
  expect_true(all(diff(un$excess) < 0))
  expect_equal(un$recall[1], 0.3 + 0.7 * 0.3)
})
