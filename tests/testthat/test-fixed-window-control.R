source(file.path("..", "..", "scripts", "fixed_window_control.R"), local = TRUE)

# The fixed-window control's analysis: job directories, checks, pooled scores,
# differences from the variable window, crown-class recall, chance-corrected F1
# and censused-subplot scores. Synthetic data only: two sites of two plots.

PLOTS <- data.frame(site = c("A", "A", "B", "B"), plot = c("A_1", "A_2", "B_1", "B_2"),
                    n_ref = c(10, 8, 12, 6), frdens = c(5, 7, 3, 4), stringsAsFactors = FALSE)
SC <- list(`five sites` = c("A", "B"), first = "A", second = "B")
N_BOOT <- 50L; SEED <- 1L

# One group's result rows at one rung: true positives, detections and matched
# detections per plot, dominant-class recall `dom` over n_dominant stems and a
# fixed codominant class.
synth_group <- function(group, tp, det, tpc, rung = "4", dom = c(0.7499999, 1 / 3, 0.6, 0.5)) {
  p <- strsplit(group, "|", fixed = TRUE)[[1]]
  x <- data.frame(PLOTS, rung = rung, n_det = det, TP = tp, precision = tpc / det, smoothing = p[1],
                  arm = p[2], window_m = fw_window(p[2]), root_name = "root", stringsAsFactors = FALSE)
  for (k in unique(unlist(MT_STRATA))) { x[[paste0("n_", k)]] <- 0; x[[paste0("rec_", k)]] <- NA_real_ }
  x$n_dominant <- c(4, 3, 5, 2); x$rec_dominant <- dom
  x$n_codominant <- c(3, 2, 4, 1); x$rec_codominant <- c(2 / 3, 0.5, 0.75, 1)
  x$tp_core <- ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)
  x
}
synth_rows <- function(rung = "4") rbind(
  synth_group("declared|variable", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3), rung),
  synth_group("declared|ws2.5", c(7, 5, 8, 4), c(12, 9, 13, 7), c(7, 5, 8, 4), rung,
              dom = c(0.25, 2 / 3, 0.4, 1)),
  synth_group("declared|ws3", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3), rung),     # twin
  synth_group("unsmoothed|variable", c(8, 5, 9, 4), c(14, 10, 15, 8), c(7, 5, 8, 4), rung),
  synth_group("unsmoothed|ws2.5", c(7, 4, 8, 3), c(11, 8, 12, 6), c(7, 4, 8, 3), rung),
  synth_group("unsmoothed|ws3", c(8, 6, 9, 5), c(15, 12, 16, 9), c(8, 6, 8, 5), rung))
weights <- function(x) mt_plot_weights(x$site, x$plot, N_BOOT, SEED)
grp_of <- function(x) paste(x$smoothing, x$arm, sep = "|")
pooled <- function(x) {
  r <- sum(x$TP) / sum(x$n_ref); p <- sum(x$tp_core) / sum(x$n_det)
  c(recall = r, precision = p, F1 = 2 * r * p / (r + p))
}

test_that("the job directories follow the runner's names and roots", {
  cfg <- fw_config(list(FIXED = "/w/fixed"), "/w/paper_runs")
  expect_equal(cfg$nosmooth, "/w/paper_runs_nosmooth")
  expect_equal(cfg$job_ql2, "/w/paper_runs_ql2")
  expect_equal(cfg$nosmooth_ql2, "/w/paper_runs_nosmooth_ql2")
  expect_equal(cfg$root, "/w/paper_runs/neon/frozen_2021")
  expect_equal(cfg$root_ql2, "/w/paper_runs_ql2/neon/frozen_2021_ql2")
  expect_equal(cfg$out, "/w/fixed/analysis")
  expect_equal(cfg$windows, c(2.5, 3, 5)); expect_equal(cfg$primary, 2.5); expect_equal(cfg$tols, c(4, 2))
  expect_false(cfg$allow_missing)
  j <- fw_jobs(cfg)
  expect_equal(nrow(j), 20)
  ctl <- j[j$role == "control", ]
  expect_setequal(ctl$name, as.vector(outer(c("ws2.5", "ws3", "ws5"),
                                            c("", "_nosmooth", "_ql2", "_nosmooth_ql2"), paste0)))
  expect_equal(ctl$job[ctl$smoothing == "unsmoothed" & ctl$part == "ql2" & ctl$arm == "ws2.5"],
               "/w/fixed/ws2.5_nosmooth_ql2")
  expect_equal(ctl$window_m[ctl$arm == "ws3"], rep(3, 4))
  expect_setequal(j$name[j$role == "parity"],
                  c("variable", "variable_nosmooth", "variable_ql2", "variable_nosmooth_ql2"))
  base <- j[j$role == "baseline", ]
  expect_equal(base$job[base$smoothing == "declared" & base$part == "main"], "/w/paper_runs")
  expect_equal(base$job[base$smoothing == "unsmoothed" & base$part == "ql2"], "/w/paper_runs_nosmooth_ql2")
  expect_true(all(is.na(j$window_m[j$arm == "variable"])))
  # Every _ql2 job reads the QL2 root, every other job the 2021 root.
  ql2 <- grepl("_ql2$", j$job)
  expect_true(all(j$root[ql2] == cfg$root_ql2) && all(j$root[!ql2] == cfg$root))
  expect_equal(unique(j$root_name[ql2]), "frozen_2021_ql2")
  # Arguments override the defaults; NOSMOOTH_QL2 follows NOSMOOTH.
  cfg2 <- fw_config(list(FIXED = "/f", NOSMOOTH = "/n/", WINDOWS = "5,3", PRIMARY = "3",
                         FROZEN_ROOT = "/r", ALLOW_MISSING = "1", OUT = "/o"), "/w/paper_runs")
  expect_equal(cfg2$nosmooth_ql2, "/n_ql2"); expect_equal(cfg2$windows, c(3, 5))
  expect_equal(cfg2$root, "/r")
  expect_true(cfg2$allow_missing); expect_equal(cfg2$out, "/o")
  expect_equal(fw_arm(c(2.5, 3, 5)), c("ws2.5", "ws3", "ws5"))
  expect_equal(fw_window(c("variable", "ws2.5", "ws5")), c(NA, 2.5, 5))
  expect_error(fw_config(list(), "/w/p"), "FIXED")
  expect_error(fw_config(list(FIXED = "/f", PRIMARY = "4"), "/w/p"), "PRIMARY")
  expect_error(fw_config(list(FIXED = "/f", WINDOWS = "2.5,-1"), "/w/p"), "WINDOWS")
  expect_error(fw_config(list(FIXED = "/f", ALLOW_MISSING = "yes"), "/w/p"), "ALLOW_MISSING")
  expect_error(fw_config(list(FIXED = "/f", WINDOW = "3"), "/w/p"), "Unknown argument")
})

test_that("OUT may not lie inside a job directory or a root", {
  d <- tempfile(); dir.create(file.path(d, "job"), recursive = TRUE); on.exit(unlink(d, recursive = TRUE))
  expect_true(fw_inside(file.path(d, "job", "new", "deeper"), file.path(d, "job")))
  expect_true(fw_inside(file.path(d, "job"), file.path(d, "job")))
  expect_false(fw_inside(file.path(d, "job_analysis"), file.path(d, "job")))
})

test_that("the window check fails on a wrong, missing or stray ws_fixed or smooth_below", {
  win <- function(ws, sb) data.frame(ws_fixed = ws, smooth_below = sb)
  expect_equal(unname(FW_SMOOTH_BELOW[c("declared", "unsmoothed")]), c(8, 0))
  ok <- fw_check_window(win(c(2.5, 2.5 + 1e-12, 2.5), c(8, 8, 8 - 1e-12)), 2.5, 8)
  expect_equal(c(ok$cells, ok$identical, ok$failed), c(3, 3, 0))
  expect_match(ok$detail, "ws_fixed 2.5 and smooth_below 8 in every row")
  expect_equal(fw_check_window(win(c(2.5, 3, 2.5), 8), 2.5, 8)$failed, 1)
  expect_equal(fw_check_window(win(c(2.5, NA, NA), 8), 2.5, 8)$failed, 2)
  # The smoothing threshold of the run: wrong (the other setting's) or missing.
  wrong <- fw_check_window(win(2.5, c(8, 0, 8)), 2.5, 8)
  expect_equal(wrong$failed, 1); expect_match(wrong$detail, "smooth_below 0")
  expect_equal(fw_check_window(win(2.5, c(0, 0, 8)), 2.5, 0)$failed, 1)
  expect_equal(fw_check_window(win(2.5, rep(NA_real_, 3)), 2.5, 8)$failed, 3)
  # Variable-window rows carry neither column.
  expect_equal(fw_check_window(win(rep(NA_real_, 3), NA), NA)$failed, 0)
  stray <- fw_check_window(win(c(NA, 2.5, NA), NA), NA)
  expect_equal(stray$failed, 1); expect_match(stray$detail, "carry ws_fixed or smooth_below")
  expect_equal(fw_check_window(win(NA_real_, c(NA, 8, NA)), NA)$failed, 1)
  # A results file without the columns reads as NA: it passes as a variable
  # window and fails as a fixed one; with them it passes as the fixed one.
  job <- tempfile("fwjob"); on.exit(unlink(job, recursive = TRUE))
  x <- synth_group("declared|variable", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3))
  x$detector <- "chm_vwf"
  other <- transform(x, detector = "multichm")
  put <- function(z) for (s in c("A", "B")) {
    dir.create(file.path(job, "neon", s), recursive = TRUE, showWarnings = FALSE)
    write.csv(z[z$site == s, ], file.path(job, "neon", s, "lidrplugins_results.csv"), row.names = FALSE)
  }
  put(rbind(x, other))
  rows <- fw_read_job(job, sites = c("A", "B"))
  expect_equal(nrow(rows), 4); expect_type(rows$rung, "character")
  expect_true(all(is.na(rows$smooth_below)))
  expect_equal(fw_check_window(rows, NA)$failed, 0)
  expect_equal(fw_check_window(rows, 2.5, 8)$failed, 4)
  put(transform(x, ws_fixed = 2.5))                       # the first run: no smooth_below
  expect_equal(fw_check_window(fw_read_job(job, sites = c("A", "B")), 2.5, 8)$failed, 4)
  put(transform(x, ws_fixed = 2.5, smooth_below = 0))
  expect_equal(fw_check_window(fw_read_job(job, sites = c("A", "B")), 2.5, 0)$failed, 0)
  expect_equal(fw_check_window(fw_read_job(job, sites = c("A", "B")), 2.5, 8)$failed, 4)
  expect_error(fw_read_job(job, sites = c("A", "C")), "No results")
})

test_that("the root stamp is checked per site and recorded, an unsealed root stops", {
  d <- tempfile(); dir.create(d); on.exit(unlink(d, recursive = TRUE))
  root <- file.path(d, "root"); dir.create(root); writeLines("manifest", file.path(root, "clip_manifest.csv"))
  job <- file.path(d, "job")
  for (s in c("A", "B")) frozen_stamp(file.path(job, "neon", s, "chm_vwf_detections"), root)
  r <- fw_check_stamp(job, root, sites = c("A", "B"))
  expect_equal(c(r$cells, r$identical, r$failed), c(2, 2, 0))
  unlink(file.path(job, "neon", "B", "chm_vwf_detections"), recursive = TRUE)
  r <- fw_check_stamp(job, root, sites = c("A", "B"))
  expect_equal(r$failed, 1); expect_match(r$detail, "at B")
  expect_error(fw_check_stamp(job, file.path(d, "absent"), sites = "A"), "No sealed frozen root")
})

test_that("the parity and native comparisons count identical, within-slack, failed and missing cells", {
  ref <- rbind(synth_group("declared|variable", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3), "native"),
               synth_group("declared|variable", c(5, 3, 6, 2), c(8, 6, 9, 4), c(5, 3, 6, 2), "4"))
  same <- fw_compare_cells(ref, ref, c("native", "4"))
  expect_equal(unlist(same[c("cells", "identical", "within_slack", "failed")]),
               c(cells = 8, identical = 8, within_slack = 0, failed = 0))
  other <- ref
  other$n_det[1] <- 10; other$precision[1] <- 6 / 10      # one more core detection, unmatched
  other$TP[2] <- 5                                         # one more true positive
  other <- other[-8, ]                                     # a cell the re-run lacks
  other <- rbind(other, transform(other[1, ], plot = "A_9"))   # a cell only the re-run holds
  r <- fw_compare_cells(ref, other, c("native", "4"))
  expect_equal(unlist(r[c("cells", "identical", "within_slack", "failed")]),
               c(cells = 9, identical = 5, within_slack = 1, failed = 3))
  f <- attr(r, "failing")
  expect_true(any(grepl("A::A_2::native n_ref 8/8 TP 4/5", f, fixed = TRUE)))
  expect_true(any(grepl("B::B_2::4 only in the first run", f, fixed = TRUE)))
  expect_true(any(grepl("A::A_9::native only in the second run", f, fixed = TRUE)))
  # Two more detections exceed the slack; rungs outside `rungs` are not read.
  two <- ref; two$n_det[1] <- 11; two$precision[1] <- 6 / 11
  expect_equal(fw_compare_cells(ref, two, c("native", "4"))$failed, 1)
  expect_equal(fw_compare_cells(ref, two, "4")$failed, 0)
  expect_equal(fw_compare_cells(ref, ref[ref$rung == "native", ], "native")$cells, 4)
})

test_that("the support check flags a missing plot and a differing reference count and stops", {
  obs <- rbind(synth_rows("4"), synth_rows("2"))
  chk <- fw_check_support(obs)
  expect_equal(nrow(chk), 6); expect_true(all(chk$failed == 0)); expect_true(all(chk$cells == 8))
  expect_true(fw_assert_checks(chk))
  miss <- obs[!(grp_of(obs) == "declared|ws2.5" & obs$rung == "2" & obs$plot == "B_1"), ]
  chk <- fw_check_support(miss)
  expect_equal(chk$failed[chk$arm == "ws2.5" & chk$smoothing == "declared"], 1)
  expect_equal(sum(chk$failed), 1)
  expect_match(attr(chk, "differences"), "B::B_1@2 absent")
  expect_error(fw_assert_checks(chk), "support")
  nref <- obs; nref$n_ref[grp_of(nref) == "unsmoothed|variable" & nref$plot == "A_2" & nref$rung == "4"] <- 9
  chk <- fw_check_support(nref)
  expect_equal(chk$failed[chk$arm == "variable" & chk$smoothing == "unsmoothed"], 1)
  expect_match(attr(chk, "differences"), "A::A_2@4 n_ref 9, 8")
  expect_error(fw_assert_checks(chk), "support")
  extra <- rbind(obs, transform(obs[grp_of(obs) == "unsmoothed|ws3" & obs$plot == "A_1" & obs$rung == "4", ],
                                plot = "A_3"))
  expect_equal(sum(fw_check_support(extra)$failed), 1)
  # The pooling itself refuses unequal plots instead of intersecting them.
  x <- miss[miss$rung == "2", ]
  expect_error(fw_pool_rung(x, weights(x), SC), "does not cover")
})

test_that("pooled scores are sums of counts", {
  x <- synth_rows()
  o <- fw_observed_rung(x, weights(x), SC)
  expect_named(o$est, FW_POOLED_COLS)
  for (g in unique(grp_of(x))) {
    xg <- x[grp_of(x) == g, ]
    e <- o$est[o$est$scope == "five sites" & grp_of(o$est) == g, ]
    expect_equal(e$estimate[match(c("recall", "precision", "F1"), e$metric)], unname(pooled(xg)))
    expect_equal(unique(e$n_ref), sum(xg$n_ref)); expect_equal(unique(e$TP), sum(xg$TP))
    expect_equal(unique(e$n_det), sum(xg$n_det)); expect_equal(unique(e$n_plots), 4)
    f <- o$est[o$est$scope == "second" & grp_of(o$est) == g & o$est$metric == "F1", ]
    expect_equal(f$estimate, unname(pooled(xg[xg$site == "B", ])["F1"])); expect_equal(f$n_plots, 2)
  }
  expect_true(all(o$est$lower <= o$est$estimate + 1e-12 & o$est$estimate <= o$est$upper + 1e-12))
  expect_equal(unique(o$est$pulses_m2[o$est$scope == "five sites"]), median(PLOTS$frdens))
  expect_equal(unique(o$est$pulses_m2[o$est$scope == "first"]), 6)
  expect_equal(unique(o$est$window_m[o$est$arm == "ws2.5"]), 2.5)
})

test_that("a difference is the difference of pooled estimates and a twin differs by exactly zero", {
  x <- synth_rows()
  o <- fw_observed_rung(x, weights(x), SC)
  est <- function(g, m, sc = "five sites") o$est$estimate[o$est$scope == sc & grp_of(o$est) == g &
                                                             o$est$metric == m]
  con <- function(ref, g, m, sc = "five sites") o$con[o$con$scope == sc & o$con$reference == ref &
                                                        grp_of(o$con) == g & o$con$metric == m, ]
  for (m in c("recall", "precision", "F1")) {
    expect_equal(con("declared", "declared|ws2.5", m)$estimate,
                 est("declared|ws2.5", m) - est("declared|variable", m))
    expect_equal(con("unsmoothed", "declared|ws2.5", m)$estimate,
                 est("declared|ws2.5", m) - est("unsmoothed|variable", m))
    tw <- con("declared", "declared|ws3", m)
    expect_equal(c(tw$estimate, tw$lower, tw$upper), c(0, 0, 0))
  }
  expect_equal(con("declared", "declared|ws2.5", "F1")$det_ratio,
               sum(x$n_det[grp_of(x) == "declared|ws2.5"]) / sum(x$n_det[grp_of(x) == "declared|variable"]))
  # Each reference against the five other groups, never against itself.
  expect_equal(nrow(o$con[o$con$scope == "five sites", ]), 2 * 5 * 3)
  expect_false(any(o$con$reference == "declared" & grp_of(o$con) == "declared|variable"))
  expect_equal(o$con$same_smoothing, o$con$smoothing == o$con$reference)
  expect_equal(unique(o$con$n_plots[o$con$scope == "first"]), 2)
})

test_that("the reading is set for the primary window's same-smoothing F1 difference only", {
  # At rung 4 the 2.5 m window finds one more matched tree in every plot under
  # the declared smoothing and one fewer unsmoothed; at rung 2 it repeats the
  # variable window. The 5 m window is not the primary control.
  base <- function(g, r, shift = 0)
    synth_group(g, c(6, 4, 7, 3) + shift, c(9, 7, 10, 5), c(6, 4, 7, 3) + shift, r)
  x <- rbind(base("declared|variable", "4"), base("declared|ws2.5", "4", 1), base("declared|ws5", "4", 1),
             base("unsmoothed|variable", "4"), base("unsmoothed|ws2.5", "4", -1),
             base("unsmoothed|ws5", "4", -1),
             base("declared|variable", "2"), base("declared|ws2.5", "2"), base("declared|ws5", "2"),
             base("unsmoothed|variable", "2"), base("unsmoothed|ws2.5", "2"), base("unsmoothed|ws5", "2"))
  con <- do.call(rbind, lapply(c("4", "2"), function(r) {
    xr <- x[x$rung == r, ]; fw_observed_rung(xr, weights(xr), SC)$con
  }))
  con <- fw_reading(con, primary = 2.5)
  got <- function(sm, r) con$reading[con$scope == "five sites" & con$reference == sm & con$smoothing == sm &
                                       con$arm == "ws2.5" & con$rung == r & con$metric == "F1"]
  expect_equal(got("declared", "4"), "variable window costs F1")
  expect_equal(got("unsmoothed", "4"), "variable window earns F1")
  expect_equal(got("declared", "2"), "no measurable difference")
  expect_equal(got("unsmoothed", "2"), "no measurable difference")
  expect_equal(sum(!is.na(con$reading)), 4)
  set <- !is.na(con$reading)
  expect_true(all(con$same_smoothing[set] & con$metric[set] == "F1" & con$window_m[set] == 2.5 &
                    con$scope[set] == "five sites"))
  # Reading follows the interval, not the point estimate.
  k <- data.frame(scope = "five sites", same_smoothing = TRUE, metric = "F1", window_m = 2.5,
                  lower = c(-0.03, 0.001, -0.01), upper = c(-0.001, 0.02, 0.01))
  expect_equal(fw_reading(k, 2.5)$reading, unname(FW_READINGS[c("earns", "costs", "none")]))
  expect_true(all(is.na(fw_reading(k, 3)$reading)))
})

test_that("crown-class recall pools round(rec * n) per class", {
  x <- synth_rows()
  s <- fw_strata_rung(x, weights(x), SC)
  e <- function(g, k, sc = "five sites") s$est[s$est$scope == sc & grp_of(s$est) == g & s$est$stratum == k, ]
  # 0.7499999 * 4 rounds to 3 (a floor would give 2): 3 + 1 + 3 + 1 of 14.
  d <- e("declared|variable", "dominant")
  expect_equal(c(d$TP, d$n_ref, d$estimate), c(8, 14, 8 / 14))
  expect_equal(e("declared|ws2.5", "dominant")$TP, 1 + 2 + 2 + 2)
  ov <- e("declared|variable", "overstory")
  expect_equal(c(ov$TP, ov$n_ref), c(8 + 2 + 1 + 3 + 1, 14 + 10))
  expect_equal(e("declared|variable", "dominant", "first")$TP, 4)
  expect_setequal(unique(s$est$stratum), names(MT_STRATA))
  expect_true(all(is.na(e("declared|variable", "suppressed")$estimate)))
  sc <- function(g, k) s$con[s$con$scope == "five sites" & s$con$reference == "declared" &
                               grp_of(s$con) == g & s$con$stratum == k, ]
  expect_equal(sc("declared|ws2.5", "dominant")$estimate, 7 / 14 - 8 / 14)
  tw <- sc("declared|ws3", "overstory")
  expect_equal(c(tw$estimate, tw$lower, tw$upper), c(0, 0, 0))
  expect_equal(s$con$same_smoothing, s$con$smoothing == s$con$reference)
  y <- x[, setdiff(names(x), "n_h_tall")]
  expect_error(fw_strata_rung(y, weights(y), SC), "crown-class")
})

# Null cells of three groups at one rung: observed ("baseline") and null
# variants; the 2.5 m window under the declared smoothing repeats the variable
# window's counts.
synth_null <- function() {
  cell <- function(variant, group, tp, det, tpc) {
    p <- strsplit(group, "|", fixed = TRUE)[[1]]
    data.frame(variant = variant, site = PLOTS$site, plot = PLOTS$plot, rung = "4", detector = "chm_vwf",
               n_ref = PLOTS$n_ref, n_det = det, TP = tp, tp_core = tpc, smoothing = p[1], arm = p[2],
               stringsAsFactors = FALSE)
  }
  rbind(cell("baseline", "declared|variable", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3)),
        cell("null", "declared|variable", c(3, 2, 4, 1.5), c(9, 7, 10, 5), c(3, 2, 4, 1.5)),
        cell("baseline", "declared|ws2.5", c(6, 4, 7, 3), c(9, 7, 10, 5), c(6, 4, 7, 3)),
        cell("null", "declared|ws2.5", c(3, 2, 4, 1.5), c(9, 7, 10, 5), c(3, 2, 4, 1.5)),
        cell("baseline", "unsmoothed|variable", c(8, 5, 9, 4), c(14, 10, 15, 8), c(7, 5, 8, 4)),
        cell("null", "unsmoothed|variable", c(4.5, 2.5, 5, 2), c(14, 10, 15, 8), c(4.5, 2.5, 5, 2)))
}

test_that("corrected F1 and the null share come from pooled counts", {
  x <- synth_null()
  res <- fw_corrected_rung(x, scopes = SC, n_boot = N_BOOT, seed = SEED)
  sc <- res$scores; cc <- res$contrasts
  got <- function(g, m, s = "five sites") sc$estimate[sc$scope == s & grp_of(sc) == g & sc$metric == m]
  for (g in unique(grp_of(x))) {
    o <- pooled(x[grp_of(x) == g & x$variant == "baseline", ])[["F1"]]
    n <- pooled(x[grp_of(x) == g & x$variant == "null", ])[["F1"]]
    expect_equal(got(g, "F1"), o); expect_equal(got(g, "null_F1"), n)
    expect_equal(got(g, "null_share"), n / o); expect_equal(got(g, "F1_corrected"), (o - n) / (1 - n))
  }
  a <- x[grp_of(x) == "unsmoothed|variable" & x$site == "A", ]
  expect_equal(got("unsmoothed|variable", "F1", "first"), pooled(a[a$variant == "baseline", ])[["F1"]])
  expect_equal(unique(sc$n_plots[sc$scope == "second"]), 2)
  expect_equal(unique(sc$window_m[sc$arm == "ws2.5"]), 2.5)
  d <- function(ref, g, kind) cc[cc$scope == "five sites" & cc$reference == ref & grp_of(cc) == g &
                                   cc$kind == kind, ]
  expect_equal(d("unsmoothed", "declared|variable", "corrected")$estimate,
               got("declared|variable", "F1_corrected") - got("unsmoothed|variable", "F1_corrected"))
  expect_equal(d("declared", "unsmoothed|variable", "observed")$estimate,
               got("unsmoothed|variable", "F1") - got("declared|variable", "F1"))
  tw <- d("declared", "declared|ws2.5", "corrected")
  expect_equal(c(tw$estimate, tw$lower, tw$upper), c(0, 0, 0))
  expect_true(tw$same_smoothing); expect_false(d("unsmoothed", "declared|ws2.5", "observed")$same_smoothing)
  # Unequal plots stop, between groups, between variants or against the rows.
  drop <- grp_of(x) == "declared|ws2.5" & x$variant == "null" & x$plot == "B_2"
  expect_error(fw_corrected_rung(x[!drop, ], scopes = SC, n_boot = 5), "cover other plots")
  expect_error(fw_corrected_rung(x, plots = c("A::A_1", "A::A_2", "B::B_1"), scopes = SC, n_boot = 5),
               "scored result rows")
  expect_silent(fw_corrected_rung(x, plots = paste(PLOTS$site, PLOTS$plot, sep = "::"), scopes = SC,
                                  n_boot = 5))
})

# Census cells of the primary window and the variable window at one rung.
synth_census <- function() {
  cell <- function(group, tp, det, tpc) {
    p <- strsplit(group, "|", fixed = TRUE)[[1]]
    data.frame(site = PLOTS$site, plot = PLOTS$plot, rung = "4", n_ref = c(5, 4, 6, 3), n_det = det, TP = tp,
               tp_core = tpc, support_id = c("s1", "s1", "s2", "s2"), smoothing = p[1], arm = p[2],
               stringsAsFactors = FALSE)
  }
  rbind(cell("declared|variable", c(3, 2, 4, 1), c(4, 3, 5, 2), c(3, 2, 4, 1)),
        cell("declared|ws2.5", c(4, 2, 5, 2), c(6, 4, 7, 3), c(4, 3, 5, 2)),
        cell("unsmoothed|variable", c(4, 3, 4, 2), c(6, 5, 6, 3), c(4, 3, 4, 2)),
        cell("unsmoothed|ws2.5", c(3, 3, 4, 2), c(5, 4, 6, 3), c(3, 3, 4, 2)))
}

test_that("census scores pool the cells' counts and stop on differing support", {
  x <- synth_census()
  res <- fw_census_rung(x, scopes = SC, n_boot = N_BOOT, seed = SEED)
  for (g in unique(grp_of(x))) {
    e <- res$est[res$est$scope == "five sites" & grp_of(res$est) == g, ]
    expect_equal(e$estimate[match(c("recall", "precision", "F1"), e$metric)],
                 unname(pooled(x[grp_of(x) == g, ])))
  }
  c1 <- res$con[res$con$scope == "five sites" & res$con$reference == "unsmoothed" &
                  grp_of(res$con) == "unsmoothed|ws2.5" & res$con$metric == "F1", ]
  expect_equal(c1$estimate, pooled(x[grp_of(x) == "unsmoothed|ws2.5", ])[["F1"]] -
                 pooled(x[grp_of(x) == "unsmoothed|variable", ])[["F1"]])
  expect_true(c1$same_smoothing)
  expect_named(res$con, FW_CONTRAST_COLS)
  sid <- x; sid$support_id[grp_of(sid) == "unsmoothed|ws2.5" & sid$plot == "B_1"] <- "s9"
  expect_error(capture.output(fw_census_rung(sid, scopes = SC, n_boot = 5)), "differ in support")
  nr <- x; nr$n_ref[grp_of(nr) == "declared|ws2.5" & nr$plot == "A_1"] <- 6
  expect_error(capture.output(fw_census_rung(nr, scopes = SC, n_boot = 5)), "differ in support")
  miss <- x[!(grp_of(x) == "declared|ws2.5" & x$plot == "A_2"), ]
  expect_error(capture.output(fw_census_rung(miss, scopes = SC, n_boot = 5)), "differ in support")
})

test_that("a census job must hold exactly the rungs of its part", {
  job <- tempfile("fwcen"); on.exit(unlink(job, recursive = TRUE))
  expect_null(fw_read_census(job, "4"))
  f <- file.path(job, FW_CENSUS); dir.create(dirname(f), recursive = TRUE)
  x <- synth_census()[1:4, ]
  x$detector <- "chm_vwf"; x$precision <- x$tp_core / x$n_det
  x$rect_n_ref <- x$n_ref + 2; x$rect_n_det <- x$n_det + 3; x$rect_TP <- x$TP + 1
  write.csv(rbind(transform(x, rung = "3.2"), transform(x, detector = "multichm", rung = "1")), f,
            row.names = FALSE)
  got <- fw_read_census(job, "3.2")
  expect_equal(nrow(got), 4); expect_equal(unique(got$rung), "3.2"); expect_type(got$support_id, "character")
  expect_true(all(c("rect_n_ref", "rect_n_det", "rect_TP") %in% names(got)))
  # A rung missing from the job, or one beyond its part, stops.
  expect_error(fw_read_census(job, c("3.2", "native")), "expected exactly 3.2,native")
  write.csv(rbind(x, transform(x, rung = "3.2")), f, row.names = FALSE)
  expect_error(fw_read_census(job, "3.2"), "holds CHM-VWF census scores at rungs 3.2,4")
  write.csv(x[, setdiff(names(x), "rect_TP")], f, row.names = FALSE)
  expect_error(fw_read_census(job, "4"), "lacks rect_TP")
})

test_that("census support needs every group at every rung", {
  x <- rbind(synth_census(), transform(synth_census(), rung = "2"))
  groups <- unique(grp_of(x))
  expect_true(fw_census_support(x, groups, c("4", "2")))
  # A group absent at one rung stops, even though no plot of it differs.
  gone <- x[!(grp_of(x) == "unsmoothed|ws2.5" & x$rung == "2"), ]
  out <- capture.output(err <- tryCatch(fw_census_support(gone, groups, c("4", "2")), error = identity))
  expect_s3_class(err, "error")
  expect_match(out, "unsmoothed\\|ws2.5: no census cells at rung 2", all = FALSE)
  expect_error(capture.output(fw_census_rung(gone[gone$rung == "2", ], groups, scopes = SC, n_boot = 5)),
               "differ in support")
  # A rung no group holds, or the reference missing at a rung, stops as well.
  expect_error(capture.output(fw_census_support(x, groups, c("4", "2", "1"))), "differ in support")
  noref <- x[!(grp_of(x) == "declared|variable" & x$rung == "4"), ]
  expect_error(capture.output(fw_census_support(noref, groups, c("4", "2"))), "differ in support")
  # An unexpected group stops.
  extra <- rbind(x, transform(x[grp_of(x) == "declared|ws2.5", ], arm = "ws5"))
  expect_error(capture.output(fw_census_support(extra, groups, c("4", "2"))), "differ in support")
})

test_that("null and census cells must repeat the result rows' counts", {
  obs <- synth_rows()
  cells <- data.frame(variant = "baseline", obs[c("site", "plot", "rung", "smoothing", "arm", "n_ref",
                                                  "n_det", "TP")], stringsAsFactors = FALSE)
  cols <- c(n_ref = "n_ref", n_det = "n_det", TP = "TP")
  expect_equal(fw_tie(cells, obs, cols, "null"), 24)
  # At another radius the matches differ but the reference and detections do not.
  moved <- cells; moved$TP <- moved$TP - 1
  expect_equal(fw_tie(moved, obs, cols[c("n_ref", "n_det")], "null"), 24)
  expect_error(capture.output(fw_tie(moved, obs, cols, "null")), "24 null cells differ")
  ndet <- cells; ndet$n_det[3] <- ndet$n_det[3] + 1
  out <- capture.output(err <- tryCatch(fw_tie(ndet, obs, cols[c("n_ref", "n_det")], "null"),
                                        error = identity))
  expect_s3_class(err, "error"); expect_match(out, "B::B_1::4 n_det 11, result row n_det 10", all = FALSE)
  # A cell without a result row, and a result row without a cell, stop.
  expect_error(capture.output(fw_tie(rbind(cells, transform(cells[1, ], plot = "A_9")), obs, cols, "null")),
               "differ")
  expect_error(capture.output(fw_tie(cells[-1, ], obs, cols, "null")), "differ")
  # Census cells cover some plots only; their nominal-box counts must match.
  cen <- data.frame(cells[1:2, c("site", "plot", "rung", "smoothing", "arm")], rect_n_ref = obs$n_ref[1:2],
                    rect_n_det = obs$n_det[1:2], rect_TP = obs$TP[1:2])
  rc <- c(rect_n_ref = "n_ref", rect_n_det = "n_det", rect_TP = "TP")
  expect_equal(fw_tie(cen, obs, rc, "census", complete = FALSE), 2)
  cen$rect_TP[2] <- cen$rect_TP[2] + 1
  expect_error(capture.output(fw_tie(cen, obs, rc, "census", complete = FALSE)), "1 census cells differ")
})

test_that("numbers are formatted to three decimals with a Unicode minus sign", {
  m <- "\u2212"
  expect_equal(fw_fmt(c(0.45, 0.4234, -0.0123)), c("0.450", "0.423", paste0(m, "0.012")))
  expect_equal(fw_fmt(c(0.003, -0.002, 0), signed = TRUE), c("+0.003", paste0(m, "0.002"), "+0.000"))
  expect_equal(fw_fmt(c(NA, NaN, Inf)), rep("n/a", 3))
  expect_equal(fw_fmt(1.234, digits = 2), "1.23")
  expect_equal(fw_fmt_ci(0.45, 0.423, 0.478), "0.450 [0.423, 0.478]")
  expect_equal(fw_fmt_ci(0.003, -0.002, 0.009, signed = TRUE), paste0("+0.003 [", m, "0.002, +0.009]"))
  expect_equal(fw_fmt_ci(NaN, NA, NA), "n/a")
  expect_false(any(grepl("-", fw_fmt(c(-1, -0.5), signed = TRUE), fixed = TRUE)))
})

test_that("the markdown tables are made from the written CSV files alone", {
  out <- tempfile("fwmd"); dir.create(out); on.exit(unlink(out, recursive = TRUE))
  sc <- list(`five sites` = c("A", "B"), California = "A", Washington = "B")
  o <- lapply(c("4", "2"), function(r) { x <- synth_rows(r); W <- weights(x)
    list(o = fw_observed_rung(x, W, sc), s = fw_strata_rung(x, W, sc)) })
  cen <- fw_census_rung(synth_census(), scopes = sc, n_boot = N_BOOT, seed = SEED)
  put <- function(x, f) write.csv(x, file.path(out, paste0("fixed_window_", f, ".csv")), row.names = FALSE)
  put(fw_sort(do.call(rbind, lapply(o, function(z) z$o$est)), names(sc)), "pooled")
  put(fw_reading(do.call(rbind, lapply(o, function(z) z$o$con)), 2.5), "contrasts")
  put(do.call(rbind, lapply(o, function(z) z$s$est)), "strata")
  put(do.call(rbind, lapply(o, function(z) z$s$con)), "strata_contrasts")
  put(cen$est, "census"); put(cen$con, "census_contrasts")
  md <- fw_tables_md(fw_read_tables(out))
  expect_true(any(grepl("Primary window: 2.5 m", md, fixed = TRUE)))
  expect_true(any(grepl("Not written: the chance null inputs were missing.", md, fixed = TRUE)))
  # One score row per rung in density order, with the variable window first.
  head <- grep("^\\| Rung \\| Pulses", md)
  expect_length(head, 2)
  expect_match(md[head[1]], "variable F1 .* 2.5 m F1 .* 3 m F1")
  expect_match(md[head[1] + 2], "^\\| 4 \\| 4.50 \\| ")      # median of 5, 7, 3 and 4 first returns/m2
  expect_match(md[head[1] + 3], "^\\| 2 \\| ")
  f1 <- pooled(synth_rows()[grp_of(synth_rows()) == "declared|variable", ])[["F1"]]
  expect_match(md[head[1] + 2], paste0("| ", fw_fmt(f1), " ["), fixed = TRUE)
  expect_true(any(grepl("| 4 | 2.5 m | ", md, fixed = TRUE) & grepl("variable window", md)))
  expect_true(any(grepl("California F1 change | Washington F1 change", md, fixed = TRUE)))
  expect_true(any(grepl("dominant recall | codominant recall", md, fixed = TRUE)))
  expect_false(any(grepl("-[0-9]", md)))
})

# Two rungs of synthetic rows with their contrasts and readings, primary 2.5 m.
synth_two_rungs <- function(n_boot = 1000L) {
  obs <- rbind(synth_rows("4"), synth_rows("2"))
  con <- do.call(rbind, lapply(c("4", "2"), function(r) {
    x <- obs[obs$rung == r, ]
    fw_observed_rung(x, mt_plot_weights(x$site, x$plot, n_boot, SEED), SC)$con
  }))
  list(obs = obs, con = fw_reading(con, 2.5))
}

test_that("the adjusted primary intervals use the number of comparisons and contain the unadjusted ones", {
  z <- synth_two_rungs()
  a <- fw_primary_adjusted(z$obs, z$con, 2.5, n_boot = 4000L, seed = SEED)
  m <- 4                                         # two smoothing settings x two rungs
  expect_equal(nrow(a), m); expect_equal(unique(a$comparisons), m)
  expect_equal(unique(a$adj_level), 1 - 0.05 / m); expect_equal(unique(a$adj_n_boot), 4000L)
  prim <- z$con[!is.na(z$con$reading), ]
  for (i in seq_len(m)) {
    u <- prim[prim$smoothing == a$smoothing[i] & prim$rung == a$rung[i], ]
    expect_equal(c(a$estimate[i], a$lower[i], a$upper[i]), c(u$estimate, u$lower, u$upper))
    expect_true(a$adj_lower[i] <= a$lower[i] + 1e-12 && a$adj_upper[i] >= a$upper[i] - 1e-12)
    expect_true(a$share_below_zero[i] >= 0 && a$share_below_zero[i] <= 1)
  }
  # The adjusted bounds are the alpha / (2m) quantiles of the paired draws.
  x <- z$obs[z$obs$rung == "4", ]
  s <- mt_boot_scores(x, mt_plot_weights(x$site, x$plot, 4000L, SEED), c("smoothing", "arm", "rung"))
  d <- s$draws$F1[, "declared|ws2.5|4"] - s$draws$F1[, "declared|variable|4"]
  got <- a[a$smoothing == "declared" & a$rung == "4", ]
  expect_equal(c(got$adj_lower, got$adj_upper), unname(quantile(d, c(0.05 / 8, 1 - 0.05 / 8), type = 7)))
  expect_equal(got$share_below_zero, mean(d < 0))
  expect_true(all(a$adj_reading %in% FW_READINGS))
  expect_equal(a$adj_reading[a$adj_upper < 0], rep(FW_READINGS[["earns"]], sum(a$adj_upper < 0)))
})

test_that("the native split places plots by the declared threshold and pools their counts", {
  x <- synth_rows("native")
  x$frdens <- c(A_1 = 5, A_2 = 9, B_1 = 7.99, B_2 = 12)[x$plot]
  W <- weights(x)
  sp <- fw_native_split(x, W)
  expect_setequal(unique(sp$est$subset), c("smoothed", "unsmoothed"))
  expect_equal(unique(sp$est$n_plots), 2)
  for (sb in c("smoothed", "unsmoothed")) {
    plots <- if (sb == "smoothed") c("A_1", "B_1") else c("A_2", "B_2")
    for (g in unique(grp_of(x))) {
      xg <- x[grp_of(x) == g & x$plot %in% plots, ]
      e <- sp$est[sp$est$subset == sb & grp_of(sp$est) == g, ]
      expect_equal(e$estimate[match(c("recall", "precision", "F1"), e$metric)], unname(pooled(xg)))
      expect_equal(unique(e$n_ref), sum(xg$n_ref)); expect_equal(unique(e$TP), sum(xg$TP))
    }
    k <- sp$con[sp$con$subset == sb & sp$con$reference == "declared" & grp_of(sp$con) == "declared|ws2.5" &
                  sp$con$metric == "F1", ]
    f <- function(g) sp$est$estimate[sp$est$subset == sb & grp_of(sp$est) == g & sp$est$metric == "F1"]
    expect_equal(k$estimate, f("declared|ws2.5") - f("declared|variable"))
  }
  expect_named(sp$con, c("subset", setdiff(FW_CONTRAST_COLS, "scope")))
  # Every plot on one side gives a single subset; a plot at the threshold stops.
  low <- transform(x, frdens = 3)
  expect_equal(unique(fw_native_split(low, W)$est$subset), "smoothed")
  at <- x; at$frdens[at$plot == "A_2"] <- 8
  expect_error(fw_native_split(at, W), "A::A_2")
  expect_error(fw_native_split(synth_rows("4"), W), "native rung only")
})

test_that("recall above the shifted copies is the observed minus the null difference", {
  x <- synth_null()
  x$n_over <- round(x$n_ref * 0.6); x$tp_over <- pmin(x$n_over, round(x$TP * 0.7, 1))
  x$n_under <- x$n_ref - x$n_over; x$tp_under <- pmin(x$n_under, x$TP - x$tp_over)
  res <- fw_null_recall_rung(x, scopes = SC, n_boot = N_BOOT, seed = SEED)
  e <- res$est; k <- res$con
  rec <- function(g, v, st, sc = "five sites") e$estimate[e$scope == sc & grp_of(e) == g & e$variant == v &
                                                             e$stratum == st]
  cols <- FW_NULL_STRATA$overstory
  xo <- x[grp_of(x) == "unsmoothed|variable" & x$variant == "null", ]
  expect_equal(rec("unsmoothed|variable", "null", "overstory"), sum(xo[[cols[2]]]) / sum(xo[[cols[1]]]))
  for (st in names(FW_NULL_STRATA)) {
    d <- function(kind) k[k$scope == "five sites" & k$reference == "declared" &
                            grp_of(k) == "unsmoothed|variable" & k$stratum == st & k$kind == kind, ]
    expect_equal(d("observed")$estimate,
                 rec("unsmoothed|variable", "baseline", st) - rec("declared|variable", "baseline", st))
    expect_equal(d("null")$estimate,
                 rec("unsmoothed|variable", "null", st) - rec("declared|variable", "null", st))
    expect_equal(d("above_null")$estimate, d("observed")$estimate - d("null")$estimate)
    # The 2.5 m window repeats the declared variable window: zero in every draw.
    tw <- k[k$scope == "five sites" & k$reference == "declared" & grp_of(k) == "declared|ws2.5" &
              k$stratum == st, ]
    expect_equal(nrow(tw), 3)
    expect_equal(c(tw$estimate, tw$lower, tw$upper), rep(0, 9))
  }
  expect_true(all(k$same_smoothing == (k$smoothing == k$reference)))
  expect_named(k, c("scope", "rung", "n_plots", "reference", "smoothing", "arm", "window_m", "same_smoothing",
                    "stratum", "kind", "estimate", "lower", "upper"))
})

test_that("the added markdown sections follow the existing ones, which stay unchanged", {
  out <- tempfile("fwmd2"); dir.create(out); on.exit(unlink(out, recursive = TRUE))
  sc <- list(`five sites` = c("A", "B"), California = "A", Washington = "B", A = "A", B = "B")
  put <- function(x, f) write.csv(x, file.path(out, paste0("fixed_window_", f, ".csv")), row.names = FALSE)
  obs <- rbind(synth_rows("native"), synth_rows("4"))
  obs$frdens <- c(A_1 = 5, A_2 = 9, B_1 = 7, B_2 = 12)[obs$plot]
  o <- lapply(c("native", "4"), function(r) { x <- obs[obs$rung == r, ]; W <- weights(x)
    list(o = fw_observed_rung(x, W, sc), s = fw_strata_rung(x, W, sc[1:3]), W = W) })
  con <- fw_reading(do.call(rbind, lapply(o, function(z) z$o$con)), 2.5)
  put(fw_sort(do.call(rbind, lapply(o, function(z) z$o$est)), names(sc)), "pooled"); put(con, "contrasts")
  put(do.call(rbind, lapply(o, function(z) z$s$est)), "strata")
  put(do.call(rbind, lapply(o, function(z) z$s$con)), "strata_contrasts")
  before <- fw_tables_md(fw_read_tables(out))
  for (f in c("primary_adjusted", "native_split"))
    expect_true(any(grepl(sprintf("Not written: fixed_window_%s.csv is absent.", f), before, fixed = TRUE)))
  put(fw_primary_adjusted(obs, con, 2.5, n_boot = 500L, seed = SEED), "primary_adjusted")
  sp <- fw_native_split(obs[obs$rung == "native", ], o[[1]]$W)
  put(sp$est, "native_split"); put(sp$con, "native_split_contrasts")
  x <- synth_null()
  x$n_over <- x$n_ref; x$tp_over <- x$TP; x$n_under <- 0; x$tp_under <- 0
  nr <- fw_null_recall_rung(x, scopes = sc[1:3], n_boot = N_BOOT, seed = SEED)
  put(cbind(radius_m = 4, nr$est), "null_recall"); put(cbind(radius_m = 4, nr$con), "null_recall_contrasts")
  after <- fw_tables_md(fw_read_tables(out))
  added <- c("## Primary differences adjusted for the comparisons",
             "## Native density by smoothed and unsmoothed plots", "## Change in F1 by site",
             "## Recall of the detections and of their shifted copies")
  at <- match(added, after)
  expect_false(anyNA(at)); expect_true(all(diff(at) > 0))
  # Everything before the added sections is unchanged.
  expect_identical(after[seq_len(at[1] - 1)], before[seq_len(match(added[1], before) - 1)])
  expect_true(at[1] > match("## Censused subplots", after))
  expect_true(any(grepl("Bonferroni-adjusted over 4 comparisons", after, fixed = TRUE)))
  expect_true(any(grepl("^\\| Declared smoothing rule \\| native \\| ", after)))
  expect_true(any(grepl("^\\| smoothed \\| 2.5 m \\| 2 \\| ", after)))
  expect_true(any(grepl("| Rung | A F1 change | B F1 change |", after, fixed = TRUE)))
  expect_true(any(grepl("### 4 m radius, declared smoothing rule, 2.5 m window", after, fixed = TRUE)))
  expect_true(any(grepl("^\\| 4 \\| understory \\| n/a", after)))
  expect_false(any(grepl("-[0-9]", after)))
})

test_that("the interaction is the declared difference minus the unsmoothed one, paired", {
  x <- synth_rows("4")
  W <- weights(x)
  it <- fw_interaction_rung(x, W, SC)
  con <- fw_observed_rung(x, W, SC)$con
  expect_named(it, c("scope", "subset", "rung", "n_plots", "arm", "window_m", "metric", "estimate", "lower",
                     "upper"))
  expect_equal(nrow(it), 3 * 2 * 3)                    # scopes x windows x metrics
  expect_equal(unique(it$subset), "all plots")
  for (sc in names(SC)) for (a in c("ws2.5", "ws3")) for (m in FW_METRICS) {
    d <- function(sm) con$estimate[con$scope == sc & con$reference == sm & con$smoothing == sm &
                                     con$arm == a & con$metric == m]
    got <- it[it$scope == sc & it$arm == a & it$metric == m, ]
    expect_equal(got$estimate, d("declared") - d("unsmoothed"))
    expect_true(got$lower <= got$estimate + 1e-12 && got$estimate <= got$upper + 1e-12)
  }
  expect_equal(unique(it$n_plots[it$scope == "first"]), 2)
  # Two smoothing settings with the same detections interact by exactly zero.
  same <- x
  for (a in c("variable", "ws2.5", "ws3")) {
    from <- same[same$smoothing == "declared" & same$arm == a, ]
    i <- which(same$smoothing == "unsmoothed" & same$arm == a)
    same[i, c("n_det", "TP", "precision", "tp_core")] <- from[match(same$plot[i], from$plot),
                                                             c("n_det", "TP", "precision", "tp_core")]
  }
  z <- fw_interaction_rung(same, W, SC)
  expect_equal(c(z$estimate, z$lower, z$upper), rep(0, 3 * nrow(z)))
  expect_error(fw_interaction_rung(x[x$arm != "ws3" | x$smoothing != "unsmoothed", ], W, SC),
               "unsmoothed\\|ws3\\|4")
  # The native split carries the same interaction per subset.
  nat <- synth_rows("native")
  nat$frdens <- c(A_1 = 5, A_2 = 9, B_1 = 7, B_2 = 12)[nat$plot]
  sp <- fw_native_split(nat, weights(nat))
  expect_setequal(unique(sp$int$subset), c("smoothed", "unsmoothed"))
  expect_equal(unique(sp$int$scope), "five sites"); expect_equal(unique(sp$int$n_plots), 2)
  k <- sp$con[sp$con$subset == "smoothed" & sp$con$arm == "ws2.5" & sp$con$metric == "F1" &
                sp$con$same_smoothing, ]
  expect_equal(sp$int$estimate[sp$int$subset == "smoothed" & sp$int$arm == "ws2.5" & sp$int$metric == "F1"],
               k$estimate[k$smoothing == "declared"] - k$estimate[k$smoothing == "unsmoothed"])
})

test_that("the interaction section is the last section of the markdown", {
  out <- tempfile("fwmd3"); dir.create(out); on.exit(unlink(out, recursive = TRUE))
  sc <- list(`five sites` = c("A", "B"), California = "A", Washington = "B")
  put <- function(x, f) write.csv(x, file.path(out, paste0("fixed_window_", f, ".csv")), row.names = FALSE)
  obs <- rbind(synth_rows("native"), synth_rows("4"))
  obs$frdens <- c(A_1 = 5, A_2 = 9, B_1 = 7, B_2 = 12)[obs$plot]
  o <- lapply(c("native", "4"), function(r) { x <- obs[obs$rung == r, ]; W <- weights(x)
    list(o = fw_observed_rung(x, W, sc), i = fw_interaction_rung(x, W, sc), W = W) })
  put(fw_sort(do.call(rbind, lapply(o, function(z) z$o$est)), names(sc)), "pooled")
  put(fw_reading(do.call(rbind, lapply(o, function(z) z$o$con)), 2.5), "contrasts")
  before <- fw_tables_md(fw_read_tables(out))
  expect_true(any(grepl("Not written: fixed_window_interaction.csv is absent.", before, fixed = TRUE)))
  sp <- fw_native_split(obs[obs$rung == "native", ], o[[1]]$W)
  put(rbind(do.call(rbind, lapply(o, `[[`, "i")), sp$int), "interaction")
  md <- fw_tables_md(fw_read_tables(out))
  heads <- grep("^## ", md)
  expect_equal(md[max(heads)], "## Difference under the rule minus difference without it")
  at <- max(heads)
  expect_identical(md[seq_len(at - 1)], before[seq_len(at - 1)])
  expect_true(any(grepl("^Paired interaction of the smoothing setting with the 2.5 m window", md)))
  expect_true("| Rung | Five sites | California | Washington |" %in% md)
  expect_true(any(grepl("^\\| native \\| [+\u2212]", md[at:length(md)])))
  expect_true("### Native density, by smoothed and unsmoothed plots" %in% md)
  expect_true(any(grepl("^\\| smoothed \\| 2 \\| ", md[at:length(md)])))
  expect_true(any(grepl("^\\| unsmoothed \\| 2 \\| ", md[at:length(md)])))
  expect_false(any(grepl("-[0-9]", md)))
})
