source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "master_tables_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "analyze_learned_repeats.R"), local = TRUE)
source(file.path("..", "..", "scripts", "analyze_pulse_thinning.R"), local = TRUE)
suppressMessages({ library(lidR); library(data.table) })

# Rows as the sweeps write them: counts per cell plus the crown-class columns.
lrp_cells <- function(arm, site, plots, rung, TP, n_det, tp_core, n_ref = 10) {
  x <- data.frame(site = site, plot = plots, rung = rung, detector = arm,
                  n_ref = n_ref, n_det = n_det, TP = TP,
                  precision = ifelse(n_det > 0, tp_core / n_det, NA_real_),
                  tp_core = tp_core, stringsAsFactors = FALSE)
  for (k in MT_STRATUM_COLS) x[[k]] <- NA_real_
  x
}
f1 <- function(TP, n_ref, tp_core, n_det) {
  r <- TP / n_ref; p <- tp_core / n_det; 2 * r * p / (r + p) }

test_that("the band-A pick pools summed counts and swaps in the repeated arm", {
  rows <- rbind(lrp_cells("segmentanytree", "SJER", c("P1", "P2"), "native", c(6, 5), c(9, 9), c(6, 5)),
                lrp_cells("forestformer3d", "SJER", c("P1", "P2"), "native", c(5, 5), c(9, 8), c(5, 5)),
                lrp_cells("chm_vwf", "SJER", c("P1", "P2"), "native", c(3, 3), c(5, 5), c(3, 3)))
  first <- lr_pick(rows, list(), c("segmentanytree", "forestformer3d", "chm_vwf"))
  expect_identical(first$detector[1], "segmentanytree")
  expect_equal(first$F1[1], f1(11, 20, 11, 18))
  expect_equal(first$F1[first$detector == "forestformer3d"], f1(10, 20, 10, 17))
  rep_ff <- lrp_cells("forestformer3d", "SJER", c("P1", "P2"), "native", c(7, 6), c(9, 8), c(7, 6))
  swapped <- lr_pick(rows, list(forestformer3d = rep_ff), c("segmentanytree", "forestformer3d", "chm_vwf"))
  expect_identical(swapped$detector[1], "forestformer3d")
  expect_equal(swapped$F1[1], f1(13, 20, 13, 17))
  routing <- data.frame(site = "SJER", plot = c("P1", "P2"), level = "native", band = "A")
  ids <- c("SJER::P1", "SJER::P2")
  ba <- lr_band_a(rows, list(repeat1 = list(forestformer3d = rep_ff)), routing, ids,
                  regions = list(California = "SJER"), n_boot = 100, seed = 1,
                  candidates = c("segmentanytree", "forestformer3d", "chm_vwf"))
  b1 <- ba[ba$scope == "California" & ba$run == "first", ]
  expect_equal(b1$margin[1], f1(11, 20, 11, 18) - f1(10, 20, 10, 17))
  expect_true(b1$margin_lower[1] <= b1$margin[1] && b1$margin[1] <= b1$margin_upper[1])
  expect_identical(ba$detector[ba$scope == "California" & ba$run == "repeat1"][1], "forestformer3d")
  routing$level[2] <- "8"
  expect_error(lr_band_a(rows, list(), routing, ids, regions = list(California = "SJER")),
               "not at native density")
})

test_that("pulse-minus-return contrasts, leads and lead changes share draws", {
  mk <- function(scheme, sam, base) rbind(
    lrp_cells(paste0("segmentanytree@", scheme), c("S1", "S1", "S2"), c("P1", "P2", "P3"), "1",
              sam, c(9, 9, 9), sam),
    lrp_cells(paste0("chm_vwf@", scheme), c("S1", "S1", "S2"), c("P1", "P2", "P3"), "1",
              base, c(8, 8, 8), base))
  eq <- rbind(mk("returns", c(6, 5, 7), c(5, 5, 5)), mk("pulses", c(3, 2, 4), c(5, 4, 5)))
  sc <- pt_scores(eq, c("S1", "S2"), "segmentanytree", "chm_vwf", n_boot = 200, seed = 3,
                  regions = list())
  s <- sc$schemes[sc$schemes$scope == "all sites" & sc$schemes$arm == "segmentanytree" &
                    sc$schemes$metric == "F1", ]
  sam_r <- f1(18, 30, 18, 27); sam_p <- f1(9, 30, 9, 27)
  vwf_r <- f1(15, 30, 15, 24); vwf_p <- f1(14, 30, 14, 24)
  expect_equal(s$estimate, sam_p - sam_r)
  ld <- sc$leads[sc$leads$scope == "all sites", ]
  expect_equal(ld$estimate[ld$scheme == "returns"], sam_r - vwf_r)
  expect_equal(ld$estimate[ld$scheme == "pulses"], sam_p - vwf_p)
  ch <- sc$changes[sc$changes$scope == "all sites", ]
  expect_equal(ch$estimate, (sam_p - vwf_p) - (sam_r - vwf_r))
  expect_true(ch$lower <= ch$estimate && ch$estimate <= ch$upper)
  expect_setequal(unique(sc$long$scope), c("all sites", "S1", "S2"))
  expect_error(pt_scores(rbind(eq, transform(eq, rung = "3.2")), c("S1", "S2"),
                         "segmentanytree", "chm_vwf"), "One rung")
})

test_that("roots must declare the same plots and stems", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE))
  mk_root <- function(name, stems) {
    r <- file.path(d, name); dir.create(r)
    write.csv(data.frame(site = "S1", plotID = c("P1", "P2"), core_half = 20,
                         in_adopted = c(TRUE, TRUE)), file.path(r, "population.csv"), row.names = FALSE)
    write.csv(data.frame(site = "S1", population = "adopted", plotID = "P1",
                         individualID = stems), file.path(r, "population_stems.csv"), row.names = FALSE)
    r
  }
  a <- pt_population(mk_root("a", c("T1", "T2")), "S1", "adopted")
  b <- pt_population(mk_root("b", c("T2", "T1")), "S1", "adopted")
  c <- pt_population(mk_root("c", c("T1", "T3")), "S1", "adopted")
  expect_true(pt_same_population(a, b))
  expect_false(pt_same_population(a, c))
})

test_that("core lines of sight count distinct pulses with a return in the core", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE))
  # three pulses inside a 10 m core: two with two returns, one single; one pulse outside
  pts <- data.frame(X = 500000 + c(1, 1.2, 2, 3, 3.1, 14), Y = 4700000 + c(1, 1, 2, 3, 3, 14),
                    Z = c(20, 5, 12, 18, 2, 10), gpstime = c(1, 1, 2, 3, 3, 4),
                    ReturnNumber = c(1L, 2L, 1L, 1L, 2L, 1L), NumberOfReturns = c(2L, 2L, 1L, 2L, 2L, 1L))
  las <- LAS(pts); sf::st_crs(las) <- 32610L
  f <- file.path(d, "n.laz"); writeLAS(las, f)
  cnt <- pt_density_cell(f, 500000, 4700000, core_half = 10, buffer = 5)
  expect_equal(cnt$n_los_core, 3)
  expect_equal(cnt$n_fr_core, 3)
  expect_equal(cnt$n_all_core, 5)
  expect_equal(cnt$core_los, 3 / 400)
  expect_equal(cnt$merged_share, 0)
})

test_that("paired density ratios are pulse-thinned over point-thinned, per plot", {
  den <- data.frame(site = "S1", plot = rep(c("P1", "P2"), each = 2), rung = "1",
                    scheme = rep(c("pulses", "returns"), 2),
                    clip_frdens = c(0.6, 0.6, 0.5, 0.6), core_frdens = c(0.66, 0.6, 0.6, 0.6),
                    core_pdens = c(1.2, 1.0, 1.0, 1.0), core_los = c(0.66, 0.9, 0.6, 0.9))
  dp <- pt_density_paired(den)
  a <- dp[dp$scope == "all sites", ]
  expect_equal(a$median[a$quantity == "core_frdens"], median(c(0.66 / 0.6, 1)))
  expect_equal(a$max[a$quantity == "core_pdens"], 1.2)
  expect_equal(a$median[a$quantity == "core_los"], median(c(0.66 / 0.9, 0.6 / 0.9)))
  expect_setequal(unique(dp$scope), c("all sites", "S1"))
})

test_that("scope changes give the arm's F1 change and the contrasts whose reading changes", {
  expect_identical(lr_reading(c(-0.02, 0.004, 0.03, -0.05), c(0.01, 0.02, 0.06, -0.002)),
                   c("level", "narrow", "clear", "narrow"))
  rc <- data.frame(focus = "forestformer3d", run = rep(c("first", "repeat1"), each = 2),
                   kind = "contrast", scope = "five sites", rung = "native",
                   from = rep(c("chm_vwf|native", "segmentanytree|native"), 2),
                   to = "forestformer3d|native", metric = "F1",
                   estimate = c(0.048, 0.004, 0.040, -0.004),
                   lower = c(0.012, -0.02, -0.001, -0.03), upper = c(0.07, 0.03, 0.06, 0.02),
                   stringsAsFactors = FALSE)
  sc <- lr_scope_changes(rc)
  expect_equal(nrow(sc), 1L)
  expect_equal(sc$f1_change, -0.008)
  expect_equal(sc$contrasts, 2L)
  expect_equal(sc$reading_changes, 1L)
  expect_identical(sc$which, "chm_vwf: clear to level")
})

test_that("instance assignment pools core points over the cells both schemes hold", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE))
  pts <- data.frame(X = 500000 + c(1, 2, 3, 4, 30), Y = 4700000 + c(1, 2, 3, 4, 30), Z = 5,
                    PredSemantic = c(1L, 1L, 1L, 0L, 1L), PredInstance = c(1L, 1L, 0L, 0L, 2L))
  las <- LAS(pts[, c("X", "Y", "Z")]); sf::st_crs(las) <- 32610L
  las <- add_lasattribute(las, pts$PredSemantic, "PredSemantic", "semantic")
  las <- add_lasattribute(las, pts$PredInstance, "PredInstance", "instance")
  f <- file.path(d, "P1_1.laz"); writeLAS(las, f)
  x <- pt_instance_cell(f, "segmentanytree", 500000, 4700000, core_half = 10)
  expect_equal(unlist(x), c(n_core_points = 4, n_tree = 3, n_assigned = 2, n_tree_assigned = 2,
                            n_instances = 1, pts_sum = 2))
  inst <- rbind(cbind(site = "S", plot = "P1", rung = "1", scheme = "returns", arm = "segmentanytree", x),
                cbind(site = "S", plot = "P1", rung = "1", scheme = "pulses", arm = "segmentanytree",
                      transform(x, n_assigned = 3, n_tree_assigned = 3, pts_sum = 3)),
                cbind(site = "S", plot = "P2", rung = "1", scheme = "pulses", arm = "segmentanytree", x))
  s <- pt_instance_summary(inst)
  expect_equal(s$cells, c(1L, 1L))                      # P2 has no point-thinned cloud
  expect_equal(s$assigned_of_tree[s$scheme == "pulses"], 1)
  expect_equal(s$assigned_of_tree[s$scheme == "returns"], 2 / 3)
  expect_equal(s$mean_points[s$scheme == "pulses"], 3)
})

test_that("band-A margin intervals are drawn on the routing's resamples", {
  # Two sites, one plot of each outside band A: the interval must come from one
  # draw over every plot, the plots outside the band counting zero.
  sites <- rep(c("SJER", "SOAP"), each = 4); plots <- paste0("P", 1:8)
  sam <- c(6, 5, 7, 4, 6, 8, 3, 5); ff <- c(5, 6, 6, 5, 7, 5, 4, 6)
  rows <- rbind(lrp_cells("segmentanytree", sites, plots, "native", sam, rep(9, 8), sam),
                lrp_cells("forestformer3d", sites, plots, "native", ff, rep(10, 8), ff))
  routing <- data.frame(site = sites, plot = plots, level = "native",
                        band = ifelse(plots %in% c("P4", "P8"), "B", "A"),
                        stringsAsFactors = FALSE)
  ids <- sort(paste(sites, plots, sep = "::"))
  W <- mt_plot_weights(sub("::.*", "", ids), sub(".*::", "", ids), 200, 7)
  f1d <- function(det) {
    x <- rows[rows$detector == det & !rows$plot %in% c("P4", "P8"), ]
    M <- W[paste(x$site, x$plot, sep = "::"), , drop = FALSE]
    r <- colSums(M * x$TP) / colSums(M * x$n_ref)
    p <- colSums(M * x$tp_core) / colSums(M * x$n_det)
    2 * r * p / (r + p)
  }
  want <- unname(quantile(f1d("segmentanytree") - f1d("forestformer3d"), c(0.025, 0.975)))
  ba <- lr_band_a(rows, list(), routing, ids, regions = list(California = c("SJER", "SOAP")),
                  n_boot = 200, seed = 7, candidates = c("segmentanytree", "forestformer3d"))
  b <- ba[ba$scope == "California", ][1, ]
  expect_equal(c(b$margin_lower, b$margin_upper), want)
  # One region per site: each scope takes its rows of the same draw, not a
  # draw of its own plots.
  f1s <- function(det, site) {
    x <- rows[rows$detector == det & rows$site == site & !rows$plot %in% c("P4", "P8"), ]
    M <- W[paste(x$site, x$plot, sep = "::"), , drop = FALSE]
    r <- colSums(M * x$TP) / colSums(M * x$n_ref)
    p <- colSums(M * x$tp_core) / colSums(M * x$n_det)
    2 * r * p / (r + p)
  }
  ba2 <- lr_band_a(rows, list(), routing, ids, regions = list(California = "SJER", Washington = "SOAP"),
                   n_boot = 200, seed = 7, candidates = c("segmentanytree", "forestformer3d"))
  for (rg in c(California = "SJER", Washington = "SOAP")) {
    b2 <- ba2[ba2$scope == names(which(c(California = "SJER", Washington = "SOAP") == rg)), ][1, ]
    d <- if (b2$detector == "segmentanytree") f1s("segmentanytree", rg) - f1s("forestformer3d", rg) else
      f1s("forestformer3d", rg) - f1s("segmentanytree", rg)
    expect_equal(c(b2$margin_lower, b2$margin_upper), unname(quantile(d[is.finite(d)], c(0.025, 0.975))))
  }
  expect_error(lr_band_a(rows, list(), routing, ids[-1], regions = list(California = c("SJER", "SOAP"))),
               "outside the resampled plots")
})

test_that("the first run must reproduce the routing's band-A pick and intervals", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE))
  ba <- data.frame(scope = rep(c("California", "five sites"), each = 2), run = "first",
                   detector = rep(c("segmentanytree", "forestformer3d"), 2), rank = rep(1:2, 2),
                   F1 = c(0.456, 0.447, 0.497, 0.493), margin = rep(c(0.009, 0.004), each = 2),
                   margin_lower = rep(c(-0.028, -0.018), each = 2),
                   margin_upper = rep(c(0.043, 0.024), each = 2), stringsAsFactors = FALSE)
  write.csv(data.frame(route = "gpu", band = "A", pick = "segmentanytree", ca_F1 = 0.456,
                       ca_runner_up = "forestformer3d", ca_runner_up_F1 = 0.447, ca_margin = 0.009),
            file.path(d, "routing_picks.csv"), row.names = FALSE)
  rc <- data.frame(scope = c("California", "five sites"), slice = "A", policy = "gpu_route",
                   versus = "forestformer3d", metric = "F1", estimate = c(0.009, 0.004),
                   lower = c(-0.028, -0.018), upper = c(0.043, 0.024))
  write.csv(rc, file.path(d, "routing_contrasts.csv"), row.names = FALSE)
  expect_true(lr_check_routing(ba, d))
  pk <- read.csv(file.path(d, "routing_picks.csv"), stringsAsFactors = FALSE)
  for (k in list(list("pick", "forestformer3d"), list("ca_F1", 0.455), list("ca_margin", 0.008))) {
    bad <- pk; bad[[k[[1]]]] <- k[[2]]
    write.csv(bad, file.path(d, "routing_picks.csv"), row.names = FALSE)
    expect_error(lr_check_routing(ba, d), "does not reproduce the routing's band-A pick")
  }
  write.csv(pk, file.path(d, "routing_picks.csv"), row.names = FALSE)
  rc$lower[1] <- -0.025
  write.csv(rc, file.path(d, "routing_contrasts.csv"), row.names = FALSE)
  expect_error(lr_check_routing(ba, d), "differs from routing_contrasts.csv")
})
