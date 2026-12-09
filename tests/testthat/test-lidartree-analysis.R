source(file.path("..", "..", "scripts", "analyze_lidartree.R"), local = TRUE)

# The lidaRtRee arm's analysis: checks, pooled scores, differences, readings,
# adjusted intervals, chance-corrected F1, census scores, repeatability, the
# matched height cutoff (added after the first score) and the markdown.
# Synthetic data only: every input file the script reads is written to a
# temporary directory (two sites of two plots; levels native and 4 from the
# main part, 3.2 from the QL2 part, whose native cells repeat the main ones).
# Each result row is its arm's apexes scored against the plot's field stems
# with score_plot, as the drivers score them, so the re-score can repeat it.

T_SITES <- c("SJER", "WREF")
T_PLOTS <- data.frame(site = c("SJER", "SJER", "WREF", "WREF"),
                      plot = c("SJER_001", "SJER_002", "WREF_001", "WREF_002"),
                      plotType = c("distributed", "distributed", "distributed", "tower"),
                      easting = c(1000, 1100, 5000, 5200), northing = c(2000, 2000, 6000, 6000),
                      n_ref = c(12, 10, 14, 9), stringsAsFactors = FALSE)
T_RUNGS <- list(main = c("native", "4"), ql2 = c("native", "3.2"))
# First returns/m2 per level and plot: WREF_001 sits at a stored 8.00, where
# the primary's 0.25 m raster places it above the threshold.
T_FRDENS <- list(native = c(12, 6, 8, 20), `4` = c(2.5, 2.4, 2.6, 2.5), `3.2` = c(2.0, 1.9, 2.1, 2.0))
T_CENSUS <- c("SJER_001", "SJER_002", "WREF_001")
T_DET <- c(chm_vwf = "chm_vwf", chm_vwf_unsmoothed = "chm_vwf", multichm = "multichm",
           lidartree = "lidartree", lidartree_hmin5 = "lidartree_hmin5", lidartree_smoothed = "lidartree_smoothed",
           lidartree_res05 = "lidartree_res05")
T_DIR <- c(chm_vwf = "chm_vwf_detections", chm_vwf_unsmoothed = "chm_vwf_detections",
           multichm = "multichm_detections", setNames(paste0(LT_CONFIGS$arm, "_detections"), LT_CONFIGS$arm))

t_high <- function(r, i) T_FRDENS[[r]][i] >= 8

# Apexes of plot i: eight positions around the centroid (two outside the core
# box), shifted per arm and level.
t_base <- function(i, shift, n) {
  dx <- c(-8, -3, 2, 6, 9, 12, -12, 4); dy <- c(5, -6, 1, 8, -2, 3, -9, 11)
  z <- c(3.2, 4.6, 6.1, 12.5, 18.3, 25.7, 9.4, 2.4)
  h <- plot_half(T_PLOTS$plotType[i]) / 10; k <- seq_len(n)
  data.frame(x = T_PLOTS$easting[i] + dx[k] * h + shift, y = T_PLOTS$northing[i] + dy[k] * h + shift / 2,
             z = z[k] + shift / 10)
}
t_apex <- function(arm, i, r) {
  rs <- match(r, c("native", "4", "3.2")) * 0.011
  P <- t_base(i, 0.25 + rs, 8)
  switch(arm,
         lidartree = P,
         lidartree_hmin5 = P[P$z >= 5, ],
         lidartree_smoothed = if (t_high(r, i)) P else rbind(P[-(1:2), ], data.frame(x = P$x[1] + 1.5, y = P$y[1],
                                                                                       z = 7.7)),
         lidartree_res05 = if (!t_high(r, i)) P else rbind(P[c(2, 4, 6, 8), ], data.frame(x = P$x[3] - 1.1,
                                                                                           y = P$y[3], z = 8.8)),
         chm_vwf = t_base(i, 0.5 + rs, 6), chm_vwf_unsmoothed = t_base(i, 0.9 + rs, 7),
         multichm = t_base(i, 1.3 + rs, 5))
}

# Field stems of plot i: n_ref live stems of at least 10 cm in the core box
# (five beside the in-core apex positions, the rest elsewhere; crown classes
# by order: 3 dominant, 4 codominant, 2 intermediate, the rest suppressed),
# plus two outside the box, a dead one and a thin one, which the population
# gate and the core box leave out.
t_stems <- function(i) {
  p <- T_PLOTS[i, ]; h <- plot_half(p$plotType) / 10
  near <- cbind(c(-8, -3, 2, 6, 9) + 0.8, c(5, -6, 1, 8, -2) - 0.6)
  far <- cbind(c(-6, 0, 7, -2, 3, -9, 8, 5, -4), c(-2, -9, 3, 8, -4, -8, -8, 9, 2))
  xy <- rbind(near, far)[seq_len(p$n_ref), , drop = FALSE]
  ht <- c(c(3.2, 4.6, 6.1, 12.5, 18.3) + 1.5, 8, 10, 16, 20, 6, 12, 9, 22, 5)[seq_len(p$n_ref)]
  cls <- c(rep("dominant", 3), rep("codominant", 4), rep("intermediate", 2), rep("suppressed", 5))[seq_len(p$n_ref)]
  extra <- data.frame(dx = c(12, 0, 1, -1), dy = c(0, -13, 1, -1), live = c(TRUE, TRUE, FALSE, TRUE),
                      dbh = c(20, 20, 20, 5))
  data.frame(individualID = paste0(p$plot, "_", seq_len(p$n_ref + 4)), plotID = p$plot,
             E = p$easting + c(xy[, 1], extra$dx) * h, N = p$northing + c(xy[, 2], extra$dy) * h,
             pos_unc = 0.5, height = c(ht, 10, 10, 10, 10), stemDiameter = c(rep(25, p$n_ref), extra$dbh),
             crown_class = c(cls, rep("codominant", 4)), live = c(rep(TRUE, p$n_ref), extra$live), is_tree = TRUE,
             stringsAsFactors = FALSE)
}
# The stems a driver scores at plot i: live trees of at least 10 cm in the box.
t_core_stems <- function(i) {
  g <- t_stems(i); p <- T_PLOTS[i, ]; half <- plot_half(p$plotType)
  g[g$live & g$is_tree & g$stemDiameter >= 10 & abs(g$E - p$easting) <= half & abs(g$N - p$northing) <= half, ]
}

# One result row of `arm` at plot i and level r: its apexes scored against the
# plot's stems as the drivers score them.
t_row <- function(arm, i, r, salt = 0L) {
  a <- t_apex(arm, i, r); p <- T_PLOTS[i, ]
  half <- plot_half(p$plotType)
  st <- t_core_stems(i)
  stopifnot(nrow(st) == p$n_ref)
  sc <- score_plot(st, a, tol_xy = 4, core_cx = p$easting, core_cy = p$northing, core_half = half)
  ai <- match(arm, LT_ARMS)
  high <- t_high(r, i); cf <- LT_CONFIGS[LT_CONFIGS$arm == arm, ]
  x <- cbind(data.frame(site = p$site, plot = p$plot, plotType = p$plotType, detector = T_DET[[arm]], rung = r,
                        pdens = T_FRDENS[[r]][i] * 2, frdens = T_FRDENS[[r]][i],
                        chm_res = if (nrow(cf) && cf$res05) 0.5 else if (high) 0.25 else 0.5, n_apex = nrow(a),
                        stringsAsFactors = FALSE), sc)
  x$tp_core <- if (sc$n_det > 0) round(sc$precision * sc$n_det) else 0
  if (nrow(cf)) {
    x$n_below5 <- sum(a$z < 5); x$chm_na_share <- 0.01 * ai; x$edge_m <- 5 + i; x$secs <- 0.5 + 0.1 * ai + 0.01 * i
    x$copied <- (arm == "lidartree_smoothed" && high) || (arm == "lidartree_res05" && !high)
    x$n_warnings <- as.integer(arm == "lidartree" && i == 1)
    x$seed <- seed_for(p$site, p$plot, if (r == "native") NA else r, salt = salt); x$seed_salt <- salt
    x$lt_version <- LT_VERSION; x$imager_version <- LT_IMAGER_VERSION
  }
  x
}
t_rows <- function(arms, part, salt = 0L)
  do.call(rbind, lapply(T_RUNGS[[part]], function(r) do.call(rbind, lapply(arms, function(a)
    do.call(rbind, lapply(seq_len(nrow(T_PLOTS)), function(i) t_row(a, i, r, salt)))))))

# Null cells of result rows `x` at radius `tol` and the job's own summary,
# pooled as paper_sensitivity.R pools them.
t_null <- function(x, tol) {
  over <- round(x$rec_dominant * x$n_dominant) + round(x$rec_codominant * x$n_codominant)
  und <- round(x$rec_intermediate * x$n_intermediate) + ifelse(x$n_suppressed > 0,
                                                               round(x$rec_suppressed * x$n_suppressed), 0)
  b <- data.frame(variant = "baseline", x[c("site", "plot", "rung", "detector", "n_ref", "n_det")],
                  TP = if (tol == 4) x$TP else pmax(x$TP - 1, 0),
                  tp_core = if (tol == 4) x$tp_core else pmax(x$tp_core - 1, 0),
                  n_over = 7, tp_over = over, n_under = x$n_ref - 7, tp_under = und, stringsAsFactors = FALSE)
  # Means over 200 shifts: sums over the shifts divided by 200, odd sums among
  # them so that the counts times 200 have no common divisor.
  rbind(b, transform(b, variant = "null", TP = (80 * x$TP + 1) / 200, tp_core = (70 * x$tp_core + 3) / 200,
                     tp_over = (80 * over + 1) / 200, tp_under = (80 * und + 1) / 200))
}
t_delta <- function(cells) do.call(rbind, lapply(unique(cells$rung), function(r) {
  x <- cells[cells$rung == r, ]
  key <- paste(x$site, x$plot, sep = "::")
  common <- Reduce(intersect, lapply(split(key, paste(x$variant, x$detector)), unique))
  do.call(rbind, lapply(unique(x$detector), function(det) {
    sc <- bs_corrected_rung(x[x$detector == det & key %in% common, ], refs = character(), scopes = BS_SCOPES)$scores
    sc <- sc[sc$metric == "F1_corrected", ]
    data.frame(scope = sc$scope, stratum = "all", detector = det, rung = r, from = paste("null", det, r, sep = "|"),
               to = paste("baseline", det, r, sep = "|"), metric = "F1_scaled", estimate = sc$estimate,
               lower = sc$lower, upper = sc$upper, defined_draws = 1000, stringsAsFactors = FALSE)
  }))
}))
t_census <- function(x) {
  x <- x[x$plot %in% T_CENSUS, ]
  data.frame(x[c("site", "plot", "rung", "detector")], source = "detections", n_ref = x$n_ref - 2,
             n_det = pmax(x$n_det - 1, 0), TP = pmin(x$TP, x$n_ref - 2),
             tp_core = pmin(x$tp_core, pmax(x$n_det - 1, 0)),
             support_id = paste0("s_", x$plot), rect_n_ref = x$n_ref, rect_n_det = x$n_det, rect_TP = x$TP,
             stringsAsFactors = FALSE)
}

t_put <- function(x, f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE); write.csv(x, f, row.names = FALSE)
}

# One job directory: results file, apexes (stamped), nulls and census scores
# of `arms` relabelled to their detectors in that job.
t_job <- function(job, arms, part, file, root, salt = 0L, nulls = TRUE) {
  x <- t_rows(arms, part, salt)
  for (s in T_SITES) t_put(x[x$site == s, ], file.path(job, "neon", s, file))
  for (a in arms) for (s in T_SITES) {
    dd <- file.path(job, "neon", s, T_DIR[[a]])
    if (!file.exists(file.path(dd, FROZEN_STAMP))) frozen_stamp(dd, root)
    for (r in T_RUNGS[[part]]) for (i in which(T_PLOTS$site == s))
      write.csv(t_apex(a, i, r), frozen_detections_file(dd, T_PLOTS$plot[i], r), row.names = FALSE)
  }
  if (nulls) {
    scored <- x[x$rung %in% setdiff(T_RUNGS[[part]], if (part == "ql2") "native"), ]
    for (tol in c(4, 2)) {
      cells <- t_null(scored, tol)
      t_put(cells, bs_null_file(job, tol)); t_put(t_delta(cells), bs_null_file(job, tol, "delta"))
    }
    t_put(t_census(scored), file.path(job, FW_CENSUS))
  }
  x
}

# Ground truth (every plot's stems) and plot centroids under a job directory.
t_truth <- function(job)
  for (s in T_SITES) {
    t_put(do.call(rbind, lapply(which(T_PLOTS$site == s), t_stems)),
          file.path(job, "neon", s, "ground_truth_stems.csv"))
    t_put(transform(T_PLOTS[T_PLOTS$site == s, c("plot", "plotType", "easting", "northing")], plotID = plot,
                    utmZone = "11N"), file.path(job, "neon", s, "plot_centroids.csv"))
  }

# The lidaRtRee job directories of one run under `runs`.
t_lt_run <- function(runs, roots, salt = 0L, nulls = TRUE, warn = TRUE) {
  for (part in LT_PARTS) {
    job <- file.path(runs, LT_JOBS[[part]])
    t_job(job, LT_CONFIGS$arm, part, LT_RESULTS, roots[[part]], salt, nulls)
    t_truth(job)
    for (s in T_SITES) {
      par <- rbind(t_rows("chm_vwf", part), transform(t_rows("chm_vwf_unsmoothed", part),
                                                      detector = "chm_vwf_unsmoothed"))
      t_put(par[par$site == s, ], file.path(job, "neon", s, LT_PARITY))
      t_put(data.frame(site = character(), plot = character(), rung = character(), detector = character(),
                       stage = character(), message = character()), file.path(job, "neon", s, LT_FAILURES))
      w <- if (warn && s == "SJER") data.frame(site = s, plot = "SJER_001", rung = T_RUNGS[[part]][2],
                                               detector = c("lidartree", "lidartree_hmin5"),
                                               message = c("a | warning", "a | warning")) else
        data.frame(site = character(), plot = character(), rung = character(), detector = character(),
                   message = character())
      t_put(w, file.path(job, "neon", s, LT_WARNINGS))
    }
  }
}

# The whole fixture: roots, the paper's four job directories, the lidaRtRee
# run; returns its settings.
t_fixture <- function(dir = tempfile("ltfix")) {
  roots <- list(main = file.path(dir, "roots", "frozen_2021"), ql2 = file.path(dir, "roots", "frozen_2021_ql2"))
  for (p in LT_PARTS) {
    dir.create(roots[[p]], recursive = TRUE); writeLines(p, file.path(roots[[p]], "clip_manifest.csv"))
    t_put(data.frame(site = T_PLOTS$site, plotID = T_PLOTS$plot, plotType = T_PLOTS$plotType, in_adopted = TRUE,
                     in_all_mapped = TRUE, in_relaxed = TRUE), file.path(roots[[p]], "population.csv"))
  }
  job <- file.path(dir, "paper_runs")
  for (part in LT_PARTS) {
    sfx <- if (part == "ql2") "_ql2" else ""
    t_job(paste0(job, sfx), c("chm_vwf", "multichm"), part, "lidrplugins_results.csv", roots[[part]])
    t_job(paste0(job, "_nosmooth", sfx), "chm_vwf_unsmoothed", part, "lidrplugins_results.csv", roots[[part]])
    t_truth(paste0(job, sfx)); t_truth(paste0(job, "_nosmooth", sfx))
  }
  t_lt_run(file.path(dir, "runs"), roots)
  t_cfg(dir)
}
t_cfg <- function(dir, ...) {
  A <- c(list(RUNS = file.path(dir, "runs"), FROZEN_ROOT = file.path(dir, "roots", "frozen_2021"),
              FROZEN_ROOT_QL2 = file.path(dir, "roots", "frozen_2021_ql2")), list(...))
  cfg <- lt_config(A, file.path(dir, "paper_runs"))
  cfg$sites <- T_SITES; cfg$rungs <- T_RUNGS
  cfg
}
t_copy <- function(cfg) {
  d <- tempfile("ltcopy"); dir.create(d)
  file.copy(dirname(cfg$job), d, recursive = TRUE)
  t_cfg(file.path(d, basename(dirname(cfg$job))))
}
quiet <- function(expr) { utils::capture.output(v <- suppressMessages(expr)); v }
t_checks <- function(D) quiet(lt_checks(D))
# One check row; without `item`, the stopping row when the check has one for
# that part and arm (reported rows share them).
row_of <- function(chk, check, part, arm, item = NULL) {
  z <- chk[chk$check == check & chk$part == part & chk$arm == arm, , drop = FALSE]
  if (!is.null(item)) z <- z[grepl(item, z$item, fixed = TRUE), , drop = FALSE] else
    if (any(z$stops)) z <- z[z$stops, , drop = FALSE]
  z
}
pooled_sums <- function(x) {
  r <- sum(x$TP) / sum(x$n_ref); p <- sum(x$tp_core) / sum(x$n_det)
  c(recall = r, precision = p, F1 = 2 * r * p / (r + p))
}

FIX <- t_fixture()
OUT <- file.path(dirname(FIX$job), "analysis")
FIX$out <- OUT
quiet(lt_run(FIX))
TABS <- lt_read_tables(OUT)

test_that("the settings follow the runner's layout and refuse bad arguments", {
  cfg <- lt_config(list(RUNS = "/w/lt"), "/w/paper_runs")
  expect_equal(cfg$nosmooth, "/w/paper_runs_nosmooth"); expect_equal(cfg$job_ql2, "/w/paper_runs_ql2")
  expect_equal(cfg$nosmooth_ql2, "/w/paper_runs_nosmooth_ql2")
  expect_equal(cfg$root, "/w/paper_runs/neon/frozen_2021")
  expect_equal(cfg$root_ql2, "/w/paper_runs_ql2/neon/frozen_2021_ql2")
  expect_equal(cfg$out, "/w/lt/analysis"); expect_equal(cfg$tols, c(4, 2)); expect_false(cfg$allow_missing)
  expect_null(cfg$repeat_dir); expect_null(cfg$other_dir)
  expect_equal(lt_levels(cfg), BS_ORDER)
  s <- lt_sources(cfg)
  expect_equal(nrow(s), 14)
  expect_equal(s$job[s$arm == "chm_vwf_unsmoothed" & s$part == "ql2"], "/w/paper_runs_nosmooth_ql2")
  expect_equal(s$detector[s$arm == "chm_vwf_unsmoothed"], c("chm_vwf", "chm_vwf"))
  expect_equal(s$job[s$arm == "lidartree_res05" & s$part == "main"], "/w/lt/lidartree")
  expect_equal(s$det_dir[s$arm == "multichm"][1], "multichm_detections")
  cfg2 <- lt_config(list(RUNS = "/r", NOSMOOTH = "/n/", NULL_TOLS = "2", ALLOW_MISSING = "1", OUT = "/o",
                         REPEAT = "/rep", OTHER_SEED = "/oth"), "/w/paper_runs")
  expect_equal(cfg2$nosmooth_ql2, "/n_ql2"); expect_equal(cfg2$tols, 2); expect_true(cfg2$allow_missing)
  expect_equal(cfg2$out, "/o"); expect_equal(cfg2$repeat_dir, "/rep")
  expect_true(all(c("/rep/lidartree", "/oth/lidartree_ql2") %in% lt_guarded_dirs(cfg2)))
  expect_error(lt_config(list(), "/w/p"), "RUNS")
  expect_error(lt_config(list(RUNS = "/r", RUN = "x"), "/w/p"), "Unknown argument")
  expect_error(lt_config(list(RUNS = "/r", ALLOW_MISSING = "yes"), "/w/p"), "ALLOW_MISSING")
  expect_error(lt_config(list(RUNS = "/r", NULL_TOLS = "4,-2"), "/w/p"), "NULL_TOLS")
  # The second runs must be other directories than RUNS and each other.
  expect_error(lt_config(list(RUNS = "/r", REPEAT = "/r/"), "/w/p"), "REPEAT must name another directory")
  expect_error(lt_config(list(RUNS = "/r", REPEAT = "/q", OTHER_SEED = "/q"), "/w/p"),
               "OTHER_SEED must name another directory")
  expect_error(lt_config(list(RUNS = FIX$runs, OTHER_SEED = file.path(FIX$runs, "..", basename(FIX$runs))), "/w/p"),
               "OTHER_SEED")
  expect_silent(lt_config(list(RUNS = "/r", REPEAT = "/q", OTHER_SEED = "/s"), "/w/p"))
  expect_equal(lt_args(c("RUNS=/a=b", "OUT=/o"))[["RUNS"]], "/a=b")
  # OUT inside a job directory read or a root is refused before anything is read.
  bad <- FIX; bad$out <- file.path(FIX$runs, "lidartree", "analysis")
  expect_error(lt_run(bad), "OUT must lie outside")
  bad$out <- file.path(FIX$root, "x")
  expect_error(lt_run(bad), "OUT must lie outside")
})

test_that("a consistent fixture passes every check and writes every table", {
  chk <- TABS$checks
  expect_true(all(chk$failed[chk$stops] == 0))
  expect_setequal(unique(chk$check), LT_CHECKS)
  expect_true(all(c("pooled", "contrasts", "primary_adjusted", "strata", "strata_contrasts", "corrected",
                    "corrected_contrasts", "null_recall", "null_recall_contrasts", "census", "census_contrasts",
                    "heights", "calls", "failures_all") %in% names(Filter(Negate(is.null), TABS))))
  expect_null(TABS[["repeat"]])
  expect_true(file.exists(file.path(OUT, "lidartree_tables.md")))
  # Raster parity of both parts, every cell identical.
  r <- chk[chk$check == "raster" & chk$stops, ]
  expect_equal(nrow(r), 4); expect_equal(r$cells, rep(8, 4)); expect_equal(r$identical, rep(8, 4))
  expect_equal(sum(chk$check == "root_stamp"), 14)
  expect_equal(row_of(chk, "support", "main", "multichm")$cells, 8)
  expect_equal(row_of(chk, "consistency", "ql2", "lidartree_res05")$cells, 8)
  expect_equal(row_of(chk, "package", "main", "lidartree")$cells, 8)
  # Ties: each arm's null cells at both radii, its null summary and census.
  t <- chk[chk$check == "ties", ]
  expect_equal(nrow(t), 2 * 7 * 2 * 2 + 2 * 7 * 2)
  expect_equal(row_of(chk, "ties", "main", "chm_vwf_unsmoothed", "null cells at 4 m")$cells, 8)
  expect_equal(row_of(chk, "ties", "main", "lidartree", "corrected F1 at 2 m")$cells, 2 * 3)
  expect_equal(row_of(chk, "ties", "ql2", "multichm", "census support")$cells, 3)
  # Reported rows: the QL2 job's native lidaRtRee cells equal the main ones.
  q <- chk[chk$check == "ql2_native" & !chk$stops & chk$arm %in% LT_CONFIGS$arm, ]
  expect_equal(nrow(q), 4); expect_equal(q$identical, rep(4, 4))
  expect_match(row_of(chk, "support", "main", "all arms")$detail, "no failed cells")
})

test_that("the raster check fails on a parity cell two detections off and passes one off", {
  D <- quiet(lt_load(FIX))
  i <- which(D$parity$part == "main" & D$parity$detector == "chm_vwf" & D$parity$plot == "SJER_002" &
               D$parity$rung == "4")
  tpc <- round(D$parity$precision[i] * D$parity$n_det[i])
  one <- D; one$parity$n_det[i] <- one$parity$n_det[i] + 1; one$parity$precision[i] <- tpc / one$parity$n_det[i]
  chk <- t_checks(one)
  r <- row_of(chk, "raster", "main", "chm_vwf")
  expect_equal(c(r$cells, r$identical, r$within_slack, r$failed), c(8, 7, 1, 0))
  two <- D; two$parity$n_det[i] <- two$parity$n_det[i] + 2; two$parity$precision[i] <- tpc / two$parity$n_det[i]
  chk <- t_checks(two)
  expect_equal(row_of(chk, "raster", "main", "chm_vwf")$failed, 1)
  expect_equal(sum(chk$failed[chk$stops]), 1)
  expect_match(row_of(chk, "raster", "main", "chm_vwf")$detail, "SJER::SJER_002::4")
  expect_error(quiet(lt_assert_checks(chk)), "raster main chm_vwf")
  # A parity cell missing on one side fails as well.
  gone <- D; gone$parity <- gone$parity[-which(gone$parity$part == "ql2" & gone$parity$detector ==
                                                   "chm_vwf_unsmoothed" & gone$parity$rung == "3.2")[1], ]
  chk <- t_checks(gone)
  expect_equal(row_of(chk, "raster", "ql2", "chm_vwf_unsmoothed")$failed, 1)
})

test_that("the QL2 native check fails on a QL2 native cell that differs from the main one", {
  D <- quiet(lt_load(FIX))
  # The same change in the QL2 parity row and the paper's QL2 row: the raster
  # check of that part still passes, the native comparison does not.
  ip <- which(D$parity$part == "ql2" & D$parity$detector == "chm_vwf_unsmoothed" & D$parity$rung == "native" &
                D$parity$plot == "WREF_001")
  ir <- which(D$rows$part == "ql2" & D$rows$arm == "chm_vwf_unsmoothed" & D$rows$rung == "native" &
                D$rows$plot == "WREF_001")
  D$parity$TP[ip] <- D$parity$TP[ip] + 1; D$rows$TP[ir] <- D$rows$TP[ir] + 1
  chk <- t_checks(D)
  expect_equal(row_of(chk, "raster", "ql2", "chm_vwf_unsmoothed")$failed, 0)
  expect_equal(row_of(chk, "ql2_native", "ql2", "chm_vwf_unsmoothed")$failed, 1)
  expect_equal(sum(chk$failed[chk$stops]), 1)
  # A lidaRtRee native cell that differs between the jobs is reported only.
  E <- quiet(lt_load(FIX))
  j <- which(E$rows$part == "ql2" & E$rows$arm == "lidartree_hmin5" & E$rows$rung == "native")[2]
  E$rows$n_det[j] <- E$rows$n_det[j] + 1
  E$rows$tp_core[j] <- lt_tp_core(E$rows$precision[j], E$rows$n_det[j])
  chk <- t_checks(E)
  rep <- row_of(chk, "ql2_native", "ql2", "lidartree_hmin5")
  expect_false(rep$stops); expect_equal(c(rep$cells, rep$identical, rep$failed), c(4, 3, 1))
  expect_true(lt_assert_checks(chk))
})

test_that("the root stamp check marks a directory without its root's stamp", {
  cfg <- t_copy(FIX)
  unlink(file.path(cfg$runs, "lidartree_ql2", "neon", "WREF", "lidartree_res05_detections", FROZEN_STAMP))
  chk <- t_checks(quiet(lt_load(cfg)))
  r <- row_of(chk, "root_stamp", "ql2", "lidartree_res05")
  expect_equal(c(r$cells, r$identical, r$failed), c(2, 1, 1)); expect_match(r$detail, "at WREF")
  expect_equal(sum(chk$failed[chk$check == "root_stamp"]), 1)
  # A stamp of the other root fails too; an unsealed root stops.
  dd <- file.path(cfg$job, "neon", "SJER", "multichm_detections")
  writeLines(frozen_root_id(cfg$root_ql2), file.path(dd, FROZEN_STAMP))
  chk <- t_checks(quiet(lt_load(cfg)))
  expect_equal(row_of(chk, "root_stamp", "main", "multichm")$failed, 1)
  unlink(file.path(cfg$root, "clip_manifest.csv"))
  expect_error(t_checks(quiet(lt_load(cfg))), "No sealed frozen root")
})

test_that("the support check marks a plot missing for one arm and a differing reference count", {
  D <- quiet(lt_load(FIX))
  D$rows <- D$rows[!(D$rows$arm == "multichm" & D$rows$part == "main" & D$rows$rung == "4" &
                       D$rows$plot == "WREF_002"), ]
  chk <- t_checks(D)
  r <- row_of(chk, "support", "main", "multichm")
  expect_equal(c(r$cells, r$failed), c(8, 1)); expect_match(r$detail, "WREF::WREF_002@4 absent")
  expect_equal(sum(chk$failed[chk$check == "support" & chk$stops]), 1)
  E <- quiet(lt_load(FIX))
  E$rows$n_ref[E$rows$arm == "lidartree_smoothed" & E$rows$part == "ql2" & E$rows$plot == "SJER_001" &
                 E$rows$rung == "3.2"] <- 13
  chk <- t_checks(E)
  expect_equal(row_of(chk, "support", "ql2", "lidartree_smoothed")$failed, 1)
  expect_match(row_of(chk, "support", "ql2", "lidartree_smoothed")$detail, "n_ref 13, 12")
  # The pooling refuses unequal plots rather than intersecting them.
  obs <- attr(t_checks(D), "observed"); x <- obs[obs$rung == "4", ]
  expect_error(lt_pool_rung(x, mt_plot_weights(x$site, x$plot, 20, 1), BS_SCOPES), "does not cover")
})

test_that("the consistency check marks an hmin5 apex outside the primary and a wrong copied flag", {
  cfg <- t_copy(FIX)
  f <- frozen_detections_file(file.path(cfg$runs, "lidartree", "neon", "SJER", "lidartree_hmin5_detections"),
                              "SJER_002", "native")
  a <- read.csv(f); write.csv(rbind(a, data.frame(x = a$x[1] + 0.4, y = a$y[1], z = a$z[1])), f, row.names = FALSE)
  chk <- t_checks(quiet(lt_load(cfg)))
  r <- row_of(chk, "consistency", "main", "lidartree_hmin5")
  expect_equal(c(r$cells, r$failed), c(8, 1)); expect_match(r$detail, "SJER::SJER_002::native 1 of 6 apexes")
  expect_equal(sum(chk$failed[chk$check == "consistency"]), 1)
  # An apex moved by less than 1 mm is the same apex.
  write.csv(transform(a, x = x + 2e-4), f, row.names = FALSE)
  expect_equal(row_of(t_checks(quiet(lt_load(cfg))), "consistency", "main", "lidartree_hmin5")$failed, 0)
  # The copied flag: smoothed is copied above the threshold (WREF_001 at a
  # stored 8.00 included, by its 0.25 m raster), res05 below it.
  D <- quiet(lt_load(FIX))
  i <- which(D$rows$arm == "lidartree_smoothed" & D$rows$part == "main" & D$rows$plot == "WREF_001" &
               D$rows$rung == "native")
  expect_true(D$rows$copied[i])
  D$rows$copied[i] <- FALSE
  chk <- t_checks(D)
  expect_equal(row_of(chk, "consistency", "main", "lidartree_smoothed")$failed, 1)
  expect_match(row_of(chk, "consistency", "main", "lidartree_smoothed")$detail, "copied FALSE, expected TRUE")
  E <- quiet(lt_load(FIX))
  E$rows$copied[E$rows$arm == "lidartree_hmin5" & E$rows$part == "ql2" & E$rows$rung == "3.2" &
                  E$rows$plot == "SJER_001"] <- TRUE
  expect_equal(row_of(t_checks(E), "consistency", "ql2", "lidartree_hmin5")$failed, 1)
  # A copied configuration whose apexes are not the primary's.
  cfg2 <- t_copy(FIX)
  g <- frozen_detections_file(file.path(cfg2$runs, "lidartree", "neon", "SJER", "lidartree_res05_detections"),
                              "SJER_002", "4")
  write.csv(read.csv(g)[-1, ], g, row.names = FALSE)
  r <- row_of(t_checks(quiet(lt_load(cfg2))), "consistency", "main", "lidartree_res05")
  expect_equal(r$failed, 1); expect_match(r$detail, "apex set differs")
  expect_true(lt_high(8, 0.25)); expect_false(lt_high(8, 0.5)); expect_true(lt_high(8.01, 0.5))
  expect_false(lt_high(7.99, 0.25))
})

test_that("the package check marks another version, seed or salt", {
  D <- quiet(lt_load(FIX))
  D$rows$lt_version[D$rows$arm == "lidartree" & D$rows$part == "main"][2] <- "4.0.8"
  k <- which(D$rows$arm == "lidartree_res05" & D$rows$part == "ql2")[3]
  D$rows$seed[k] <- D$rows$seed[k] + 1
  chk <- t_checks(D)
  expect_equal(row_of(chk, "package", "main", "lidartree")$failed, 1)
  expect_match(row_of(chk, "package", "main", "lidartree")$detail, "lt_version 4.0.8")
  expect_equal(row_of(chk, "package", "ql2", "lidartree_res05")$failed, 1)
  expect_equal(sum(chk$failed[chk$check == "package"]), 2)
  E <- quiet(lt_load(FIX))
  E$rows$seed_salt[E$rows$arm == "lidartree_hmin5" & E$rows$part == "main"][1] <- 1
  E$rows$imager_version[E$rows$arm == "lidartree_smoothed" & E$rows$part == "main"][1] <- "1.0.7"
  chk <- t_checks(E)
  expect_equal(row_of(chk, "package", "main", "lidartree_hmin5")$failed, 1)
  expect_equal(row_of(chk, "package", "main", "lidartree_smoothed")$failed, 1)
  # The seed of a native cell is seed_for(site, plot, NA).
  x <- data.frame(site = "SJER", plot = "SJER_001", rung = c("native", "3.2"), lt_version = LT_VERSION,
                  imager_version = LT_IMAGER_VERSION, seed_salt = 0,
                  seed = c(seed_for("SJER", "SJER_001", NA), seed_for("SJER", "SJER_001", 3.2)))
  expect_true(all(is.na(lt_package_bad(x))))
  expect_false(anyNA(lt_package_bad(x, salt = 1L)))
})

test_that("the ties check marks null and census cells that do not repeat the result rows", {
  D <- quiet(lt_load(FIX))
  i <- which(D$null_cells[["4"]]$arm == "multichm" & D$null_cells[["4"]]$variant == "baseline" &
               D$null_cells[["4"]]$part == "main")[3]
  D$null_cells[["4"]]$n_det[i] <- D$null_cells[["4"]]$n_det[i] + 1
  chk <- t_checks(D)
  r <- row_of(chk, "ties", "main", "multichm", "null cells at 4 m")
  expect_equal(c(r$cells, r$failed), c(8, 1)); expect_match(r$detail, "n_det")
  expect_equal(sum(chk$failed[chk$check == "ties"]), 1)
  # At 2 m the matches differ from the 4 m rows by design; n_ref and n_det do not.
  E <- quiet(lt_load(FIX))
  j <- E$null_cells[["2"]]$variant == "baseline" & E$null_cells[["2"]]$arm == "lidartree"
  expect_true(any(E$null_cells[["2"]]$TP[j] != 0))
  E$null_cells[["2"]]$tp_core[which(j)[1]] <- 99
  expect_equal(sum(t_checks(E)$failed[t_checks(E)$check == "ties"]), 0)
  E$null_cells[["2"]]$n_ref[which(j)[1]] <- 99
  expect_equal(row_of(t_checks(E), "ties", "main", "lidartree", "null cells at 2 m")$failed, 1)
  # A cell without its null variant.
  G <- quiet(lt_load(FIX))
  G$null_cells[["4"]] <- G$null_cells[["4"]][-which(G$null_cells[["4"]]$variant == "null" &
                                                       G$null_cells[["4"]]$arm == "lidartree_hmin5")[1], ]
  expect_equal(row_of(t_checks(G), "ties", "main", "lidartree_hmin5", "null cells at 4 m")$failed, 1)
  # Census: a nominal-box count and a support identity.
  H <- quiet(lt_load(FIX))
  k <- which(H$census$arm == "lidartree_res05" & H$census$part == "ql2")[1]
  H$census$rect_TP[k] <- H$census$rect_TP[k] + 1
  chk <- t_checks(H)
  expect_equal(row_of(chk, "ties", "ql2", "lidartree_res05", "census nominal-box")$failed, 1)
  expect_equal(sum(chk$failed[chk$check == "ties"]), 1)
  H$census$support_id[which(H$census$arm == "chm_vwf_unsmoothed" & H$census$part == "main")[2]] <- "s_other"
  expect_equal(row_of(t_checks(H), "ties", "main", "chm_vwf_unsmoothed", "census support")$failed, 1)
  # An arm missing from the census at one level.
  I <- quiet(lt_load(FIX))
  I$census <- I$census[!(I$census$arm == "multichm" & I$census$part == "main" & I$census$rung == "4"), ]
  r <- row_of(t_checks(I), "ties", "main", "multichm", "census support")
  expect_equal(r$failed, 4); expect_match(r$detail, "no census cells at rung 4")
})

test_that("the ties check marks a corrected F1 that differs from the job's null summary", {
  cfg <- t_copy(FIX)
  f <- bs_null_file(file.path(cfg$runs, "lidartree"), 2, "delta")
  d <- read.csv(f, colClasses = c(rung = "character"))
  d$estimate[d$detector == "lidartree_smoothed" & d$scope == "five sites" & d$rung == "4"] <-
    d$estimate[d$detector == "lidartree_smoothed" & d$scope == "five sites" & d$rung == "4"] + 1e-7
  write.csv(d, f, row.names = FALSE)
  chk <- t_checks(quiet(lt_load(cfg)))
  r <- row_of(chk, "ties", "main", "lidartree_smoothed", "corrected F1 at 2 m")
  expect_equal(c(r$cells, r$failed), c(6, 1))
  expect_equal(sum(chk$failed[chk$check == "ties"]), 1)
  # A summary without the arm's five-site rows fails at every level.
  write.csv(d[!(d$detector == "lidartree_smoothed" & d$scope == "five sites"), ], f, row.names = FALSE)
  r <- row_of(t_checks(quiet(lt_load(cfg))), "ties", "main", "lidartree_smoothed", "corrected F1 at 2 m")
  expect_equal(r$failed, 4)
})

test_that("missing null or census inputs stop unless ALLOW_MISSING=1", {
  cfg <- t_copy(FIX)
  unlink(file.path(cfg$nosmooth_ql2, FW_CENSUS))
  expect_error(quiet(lt_load(cfg)), "census input")
  cfg$allow_missing <- TRUE; cfg$out <- file.path(dirname(cfg$job), "analysis")
  quiet(lt_run(cfg))
  tabs <- lt_read_tables(cfg$out)
  expect_null(tabs$census); expect_null(tabs$census_contrasts); expect_false(is.null(tabs$corrected))
  expect_true(any(tabs$checks$item == "census inputs missing (reported)"))
  md <- readLines(file.path(cfg$out, "lidartree_tables.md"))
  expect_true("Not written: the census inputs were missing (ALLOW_MISSING=1)." %in% md)
})

test_that("pooled scores are sums of counts and contrasts differences of pooled estimates", {
  obs <- lt_observed_rows(quiet(lt_load(FIX)))
  p <- TABS$pooled; k <- TABS$contrasts
  for (r in c("native", "4", "3.2")) for (a in LT_ARMS) {
    x <- obs[obs$rung == r & obs$arm == a, ]
    # Hand sums from the fixture's own rows, independent of the reader.
    part <- if (r == "3.2") "ql2" else "main"
    raw <- t_rows(a, part); raw <- raw[raw$rung == r, ]
    expect_equal(sum(x$TP), sum(raw$TP)); expect_equal(sum(x$tp_core), sum(raw$tp_core))
    e <- p[p$scope == "five sites" & p$rung == r & p$arm == a, ]
    expect_equal(e$estimate[match(c("recall", "precision", "F1"), e$metric)], unname(pooled_sums(raw)))
    expect_equal(unique(e$n_ref), sum(raw$n_ref)); expect_equal(unique(e$n_det), sum(raw$n_det))
    expect_equal(unique(e$TP), sum(raw$TP)); expect_equal(unique(e$tp_core), sum(raw$tp_core))
    expect_equal(unique(e$n_plots), 4)
    w <- p[p$scope == "Washington" & p$rung == r & p$arm == a & p$metric == "F1", ]
    expect_equal(w$estimate, unname(pooled_sums(raw[raw$site == "WREF", ])[["F1"]])); expect_equal(w$n_plots, 2)
    expect_equal(p$estimate[p$scope == "SJER" & p$rung == r & p$arm == a & p$metric == "recall"],
                 sum(raw$TP[raw$site == "SJER"]) / sum(raw$n_ref[raw$site == "SJER"]))
  }
  expect_true(all(p$lower <= p$estimate + 1e-12 & p$estimate <= p$upper + 1e-12, na.rm = TRUE))
  expect_equal(unique(p$pulses_m2[p$scope == "five sites" & p$rung == "native"]), median(T_FRDENS$native))
  expect_equal(unique(p$pulses_m2[p$scope == "Washington" & p$rung == "3.2"]), median(T_FRDENS$`3.2`[3:4]))
  expect_named(p, LT_POOLED_COLS)
  # Every pair at every scope and level, three metrics each.
  expect_equal(nrow(k), length(LT_SCOPES[c("five sites", "California", "Washington", "SJER", "WREF")]) * 3 *
                 nrow(LT_PAIRS) * 3)
  est <- function(sc, r, a, m) p$estimate[p$scope == sc & p$rung == r & p$arm == a & p$metric == m]
  nd <- function(sc, r, a) unique(p$n_det[p$scope == sc & p$rung == r & p$arm == a])
  for (i in seq_len(nrow(k))) {
    expect_equal(k$estimate[i], est(k$scope[i], k$rung[i], k$arm[i], k$metric[i]) -
                   est(k$scope[i], k$rung[i], k$reference[i], k$metric[i]))
    expect_equal(k$det_ratio[i], nd(k$scope[i], k$rung[i], k$arm[i]) / nd(k$scope[i], k$rung[i], k$reference[i]))
  }
  # One set of resamples per level: an arm against an identical copy of
  # itself differs by zero in every draw.
  x <- obs[obs$rung == "4" & obs$arm %in% c("chm_vwf", "lidartree"), ]
  x <- rbind(x, transform(x[x$arm == "chm_vwf", ], arm = "lidartree_hmin5"))
  s <- lt_pool_rung(x, mt_plot_weights(x$site, x$plot, 200, 3), BS_SCOPES,
                    data.frame(arm = "lidartree_hmin5", reference = "chm_vwf"))
  z <- s$con[s$con$metric == "F1", ]
  expect_equal(c(z$estimate, z$lower, z$upper), rep(0, 3 * nrow(z)))
})

test_that("the reading follows the interval: touching zero is no measurable difference", {
  con <- data.frame(scope = "five sites", rung = c("native", "8", "4", "3.2", "2", "1"), arm = LT_PRIMARY,
                    reference = LT_REFERENCE, metric = "F1", lower = c(0, -0.1, 0.001, -0.2, -0.05, -0.01),
                    upper = c(0.1, 0, 0.2, -0.001, 0.05, 0.02))
  got <- lt_reading(rbind(con, transform(con[1, ], arm = "lidartree_hmin5"), transform(con[3, ], metric = "recall"),
                          transform(con[3, ], scope = "California"), transform(con[3, ], reference = "multichm")))
  expect_equal(got$reading[1:6], unname(LT_READINGS[c("none", "none", "higher", "lower", "none", "none")]))
  expect_equal(got$reading[7:10], rep("", 4))
  w <- TABS$contrasts
  set <- nzchar(w$reading) & !is.na(w$reading)
  expect_equal(sum(set), 3)
  expect_true(all(w$arm[set] == LT_PRIMARY & w$reference[set] == LT_REFERENCE & w$metric[set] == "F1" &
                    w$scope[set] == "five sites"))
  expect_equal(w$reading[set], lt_read_interval(w$lower[set], w$upper[set]))
})

test_that("the adjusted primary intervals are wider than the 95% ones and reproducible", {
  obs <- lt_observed_rows(quiet(lt_load(FIX)))
  a <- TABS$primary_adjusted
  expect_equal(a$rung, c("native", "4", "3.2"))
  expect_equal(unique(a$comparisons), 3); expect_equal(unique(a$adj_level), 1 - 0.05 / 3)
  expect_equal(unique(a$adj_n_boot), 20000)
  k <- TABS$contrasts[TABS$contrasts$scope == "five sites" & TABS$contrasts$arm == LT_PRIMARY &
                        TABS$contrasts$reference == LT_REFERENCE & TABS$contrasts$metric == "F1", ]
  expect_equal(a$estimate, k$estimate[match(a$rung, k$rung)]); expect_equal(a$lower, k$lower[match(a$rung, k$rung)])
  expect_true(all(a$adj_lower <= a$lower + 1e-12 & a$adj_upper >= a$upper - 1e-12))
  expect_equal(a$adjusted_reading, lt_read_interval(a$adj_lower, a$adj_upper))
  b <- lt_primary_adjusted(obs, TABS$contrasts)
  expect_equal(names(b), names(a))
  for (col in c("estimate", "lower", "upper", "adj_lower", "adj_upper", "share_below_zero"))
    expect_equal(b[[col]], a[[col]], tolerance = 1e-12)
  expect_identical(lt_primary_adjusted(obs, TABS$contrasts), b)
  # The bounds are the alpha / (2m) quantiles of the paired draws.
  x <- obs[obs$rung == "4" & obs$arm %in% c(LT_REFERENCE, LT_PRIMARY), ]
  s <- mt_boot_scores(x, mt_plot_weights(x$site, x$plot, 20000, MT_SEED), c("arm", "rung"))
  d <- s$draws$F1[, "lidartree|4"] - s$draws$F1[, "chm_vwf|4"]
  expect_equal(c(a$adj_lower[2], a$adj_upper[2]), unname(quantile(d, c(0.05 / 6, 1 - 0.05 / 6), type = 7)))
  expect_equal(a$share_below_zero[2], mean(d < 0))
})

test_that("corrected F1 is (F1 - null F1) / (1 - null F1) of the pooled null cells", {
  cc <- TABS$corrected; k <- TABS$corrected_contrasts
  for (tol in c(4, 2)) for (r in c("native", "4", "3.2")) for (a in c("chm_vwf", "lidartree", "lidartree_res05")) {
    part <- if (r == "3.2") "ql2" else "main"
    raw <- t_null(transform(t_rows(a, part), detector = a), tol); raw <- raw[raw$rung == r, ]
    o <- pooled_sums(raw[raw$variant == "baseline", ])[["F1"]]; n <- pooled_sums(raw[raw$variant == "null", ])[["F1"]]
    got <- function(m) cc$estimate[cc$tol == tol & cc$scope == "five sites" & cc$rung == r & cc$arm == a &
                                     cc$metric == m]
    expect_equal(got("F1"), o); expect_equal(got("null_F1"), n); expect_equal(got("null_share"), n / o)
    expect_equal(got("F1_corrected"), (o - n) / (1 - n))
  }
  # At 4 m the observed F1 of the null cells is the pooled F1 of the rows.
  p <- TABS$pooled
  f <- cc[cc$tol == 4 & cc$metric == "F1", ]
  expect_equal(f$estimate, p$estimate[match(paste(f$scope, f$rung, f$arm, "F1"),
                                            paste(p$scope, p$rung, p$arm, p$metric))])
  g <- function(tol, r, a, m) cc$estimate[cc$tol == tol & cc$scope == "five sites" & cc$rung == r & cc$arm == a &
                                            cc$metric == m]
  z <- k[k$tol == 2 & k$scope == "five sites" & k$rung == "4" & k$arm == "lidartree_hmin5" & k$reference ==
           "multichm" & k$metric == "F1_corrected", ]
  expect_equal(z$estimate, g(2, "4", "lidartree_hmin5", "F1_corrected") - g(2, "4", "multichm", "F1_corrected"))
  expect_setequal(unique(paste(k$arm, k$reference)), paste(LT_PAIRS$arm, LT_PAIRS$reference))
  expect_setequal(unique(cc$scope), c("five sites", "California", "Washington"))
  # Recall above the shifted copies is the observed minus the null recall.
  nr <- TABS$null_recall
  v <- function(m) nr$estimate[nr$tol == 4 & nr$scope == "five sites" & nr$rung == "native" & nr$arm == "multichm" &
                                 nr$stratum == "all" & nr$metric == m]
  expect_equal(v("recall_above_null"), v("recall") - v("null_recall"))
  raw <- t_null(t_rows("multichm", "main"), 4); raw <- raw[raw$rung == "native" & raw$variant == "null", ]
  expect_equal(v("null_recall"), sum(raw$TP) / sum(raw$n_ref))
  nk <- TABS$null_recall_contrasts
  w <- function(a, m) nr$estimate[nr$tol == 2 & nr$scope == "California" & nr$rung == "3.2" & nr$arm == a &
                                    nr$stratum == "overstory" & nr$metric == m]
  expect_equal(nk$estimate[nk$tol == 2 & nk$scope == "California" & nk$rung == "3.2" & nk$arm == "lidartree" &
                             nk$reference == "chm_vwf_unsmoothed" & nk$stratum == "overstory" &
                             nk$metric == "null_recall"],
               w("lidartree", "null_recall") - w("chm_vwf_unsmoothed", "null_recall"))
})

test_that("crown-class recall pools round(rec * n) per class", {
  s <- TABS$strata; k <- TABS$strata_contrasts
  raw <- t_rows("lidartree_hmin5", "main"); raw <- raw[raw$rung == "native", ]
  tp <- sum(round(raw$rec_dominant * raw$n_dominant))
  d <- s[s$scope == "five sites" & s$rung == "native" & s$arm == "lidartree_hmin5" & s$stratum == "dominant", ]
  expect_equal(c(d$TP, d$n_ref, d$estimate), c(tp, 12, tp / 12))
  expect_setequal(unique(s$stratum), LT_STRATA)
  o <- s[s$scope == "five sites" & s$rung == "native" & s$arm == "lidartree_hmin5" & s$stratum == "overstory", ]
  expect_equal(o$n_ref, 4 * 7)
  e <- function(a, st) s$estimate[s$scope == "Washington" & s$rung == "4" & s$arm == a & s$stratum == st]
  expect_equal(k$estimate[k$scope == "Washington" & k$rung == "4" & k$arm == "lidartree" & k$reference == "chm_vwf" &
                            k$stratum == "understory"], e("lidartree", "understory") - e("chm_vwf", "understory"))
})

test_that("census scores pool the census counts on the censused plots", {
  e <- TABS$census; k <- TABS$census_contrasts
  for (a in c("chm_vwf", "lidartree")) {
    raw <- t_census(t_rows(a, "main")); raw <- raw[raw$rung == "4", ]
    z <- e[e$scope == "five sites" & e$rung == "4" & e$arm == a, ]
    expect_equal(z$estimate[match(c("recall", "precision", "F1"), z$metric)], unname(pooled_sums(raw)))
    expect_equal(unique(z$n_plots), 3); expect_equal(unique(z$tp_core), sum(raw$tp_core))
  }
  f <- function(a) e$estimate[e$scope == "five sites" & e$rung == "3.2" & e$arm == a & e$metric == "F1"]
  expect_equal(k$estimate[k$scope == "five sites" & k$rung == "3.2" & k$arm == "lidartree_res05" &
                            k$reference == "lidartree" & k$metric == "F1"], f("lidartree_res05") - f("lidartree"))
  expect_named(k, LT_CONTRAST_COLS)
})

test_that("a failed cell is removed for every arm and reported", {
  cfg <- t_copy(FIX)
  job <- file.path(cfg$runs, "lidartree")
  # lidartree_hmin5 failed at SJER_002, level 4: no result row, apexes, null
  # or census cells for it, one failure row.
  f <- file.path(job, "neon", "SJER", LT_RESULTS)
  x <- read.csv(f, colClasses = c(rung = "character", lt_version = "character", imager_version = "character"))
  drop <- function(z) z[!(z$detector == "lidartree_hmin5" & z$plot == "SJER_002" & z$rung == "4"), ]
  write.csv(drop(x), f, row.names = FALSE)
  unlink(frozen_detections_file(file.path(job, "neon", "SJER", "lidartree_hmin5_detections"), "SJER_002", "4"))
  for (p in c(bs_null_file(job, 4), bs_null_file(job, 2), file.path(job, FW_CENSUS))) {
    z <- read.csv(p, colClasses = c(rung = "character")); write.csv(drop(z), p, row.names = FALSE)
  }
  # The job's own summaries pool the plots every configuration holds.
  for (tol in c(4, 2)) {
    cells <- read.csv(bs_null_file(job, tol), colClasses = c(rung = "character"))
    write.csv(t_delta(cells), bs_null_file(job, tol, "delta"), row.names = FALSE)
  }
  write.csv(data.frame(site = "SJER", plot = "SJER_002", rung = "4", detector = "lidartree_hmin5",
                       stage = "tree_detection", message = "boom"),
            file.path(job, "neon", "SJER", LT_FAILURES), row.names = FALSE)
  # Without the failure row the missing cell is a support failure.
  D <- quiet(lt_load(cfg))
  nofail <- D; nofail$failures <- nofail$failures[0, ]
  expect_equal(row_of(t_checks(nofail), "support", "main", "lidartree_hmin5")$failed, 1)
  chk <- t_checks(D)
  expect_true(all(chk$failed[chk$stops] == 0))
  rep <- row_of(chk, "support", "main", "all arms")
  expect_false(rep$stops); expect_equal(rep$cells, 1)
  expect_match(rep$detail, "SJER::SJER_002::4 (lidartree_hmin5 tree_detection)", fixed = TRUE)
  expect_equal(row_of(chk, "support", "main", "chm_vwf")$cells, 7)
  cfg$out <- file.path(dirname(cfg$job), "analysis")
  quiet(lt_run(cfg))
  tabs <- lt_read_tables(cfg$out)
  p <- tabs$pooled[tabs$pooled$scope == "five sites", ]
  expect_equal(unique(p$n_plots[p$rung == "4"]), 3); expect_equal(unique(p$n_plots[p$rung != "4"]), 4)
  raw <- t_rows("multichm", "main"); raw <- raw[raw$rung == "4" & raw$plot != "SJER_002", ]
  expect_equal(p$estimate[p$rung == "4" & p$arm == "multichm" & p$metric == "F1"], pooled_sums(raw)[["F1"]])
  expect_equal(nrow(tabs$failures_all), 1)
  expect_equal(unique(tabs$census$n_plots[tabs$census$rung == "4" & tabs$census$scope == "five sites"]), 2)
  md <- readLines(file.path(cfg$out, "lidartree_tables.md"))
  expect_true(any(grepl("| main | SJER | SJER_002 | 4 | lidartree_hmin5 | tree_detection | boom |", md,
                        fixed = TRUE)))
})

test_that("the repeat comparison counts differing cells and apexes, and checks the seed salt", {
  base <- dirname(FIX$job)
  roots <- list(main = FIX$root, ql2 = FIX$root_ql2)
  rep_dir <- file.path(base, "repeat"); oth_dir <- file.path(base, "other_seed")
  t_lt_run(rep_dir, roots, salt = 0L, nulls = FALSE)
  t_lt_run(oth_dir, roots, salt = 1L, nulls = FALSE)
  # In the repeat, one lidartree apex of SJER_001 at level 4 moves 0.5 m inside
  # the core and its cell loses a match; in the other seed one of the three
  # res05 apexes of WREF_002 at 3.2 outside the core box (tower plot, 20 m) is
  # dropped.
  f <- frozen_detections_file(file.path(rep_dir, "lidartree", "neon", "SJER", "lidartree_detections"), "SJER_001", "4")
  a <- read.csv(f); a$x[3] <- a$x[3] + 0.5; write.csv(a, f, row.names = FALSE)
  g <- file.path(rep_dir, "lidartree", "neon", "SJER", LT_RESULTS)
  x <- read.csv(g, colClasses = c(rung = "character", lt_version = "character", imager_version = "character"))
  w <- x$detector == "lidartree" & x$plot == "SJER_001" & x$rung == "4"
  x$TP[w] <- x$TP[w] - 1; write.csv(x, g, row.names = FALSE)
  h <- frozen_detections_file(file.path(oth_dir, "lidartree_ql2", "neon", "WREF", "lidartree_res05_detections"),
                              "WREF_002", "3.2")
  b <- read.csv(h); out <- which(abs(b$x - 5200) > 20 | abs(b$y - 6000) > 20)
  expect_length(out, 3); write.csv(b[-out[1], ], h, row.names = FALSE)
  # The baseline tops: in the repeat one CHM-VWF top of WREF_002 at 4 changes
  # its apex count only; in the QL2 job one native top of SJER_001 without
  # smoothing gains a core detection and an apex.
  pf <- file.path(rep_dir, "lidartree", "neon", "WREF", LT_PARITY)
  pp <- read.csv(pf, colClasses = c(rung = "character"))
  w <- pp$detector == "chm_vwf" & pp$plot == "WREF_002" & pp$rung == "4"
  pp$n_apex[w] <- pp$n_apex[w] + 2; write.csv(pp, pf, row.names = FALSE)
  qf <- file.path(rep_dir, "lidartree_ql2", "neon", "SJER", LT_PARITY)
  qq <- read.csv(qf, colClasses = c(rung = "character"))
  w <- qq$detector == "chm_vwf_unsmoothed" & qq$plot == "SJER_001" & qq$rung == "native"
  tpc <- round(qq$precision[w] * qq$n_det[w])
  qq$n_det[w] <- qq$n_det[w] + 1; qq$precision[w] <- tpc / qq$n_det[w]; qq$n_apex[w] <- qq$n_apex[w] + 1
  write.csv(qq, qf, row.names = FALSE)
  D <- quiet(lt_load(FIX))
  rr <- lt_repeat(D, rep_dir, "repeat", 0L)
  r1 <- rr$configs
  tp <- rr$tops
  expect_equal(nrow(tp), (3 + 1) * 2)
  expect_equal(tp$arm[1:2], c("chm_vwf_tops", "chm_vwf_unsmoothed_tops"))
  expect_equal(paste(tp$part, tp$rung), rep(c("main native", "main 4", "ql2 3.2", "ql2 native"), each = 2))
  expect_true(all(tp$cells == 4 & tp$cells_one_run == 0 & is.na(tp$identical_apex_cells)))
  g <- function(a, part, r) tp[tp$arm == a & tp$part == part & tp$rung == r, ]
  expect_equal(c(g("chm_vwf_tops", "main", "4")$equal_count_cells, g("chm_vwf_tops", "main", "4")$equal_n_apex_cells),
               c(4, 3))
  z <- g("chm_vwf_unsmoothed_tops", "ql2", "native")
  expect_equal(c(z$equal_count_cells, z$equal_n_apex_cells), c(3, 3))
  ok <- tp[!(tp$arm == "chm_vwf_tops" & tp$rung == "4") & !(tp$part == "ql2" & tp$rung == "native" &
                                                              tp$arm == "chm_vwf_unsmoothed_tops"), ]
  expect_true(all(ok$equal_count_cells == 4 & ok$equal_n_apex_cells == 4 & ok$F1_difference == 0))
  expect_true(all(r1$equal_n_apex_cells == 4)); expect_equal(unique(r1$part[r1$rung == "3.2"]), "ql2")
  expect_equal(nrow(r1), 3 * 4); expect_true(all(r1$cells == 4)); expect_true(all(r1$cells_one_run == 0))
  z <- r1[r1$arm == "lidartree" & r1$rung == "4", ]
  expect_equal(c(z$identical_apex_cells, z$equal_count_cells, z$apexes_one_run, z$apexes_one_run_core),
               c(3, 3, 2, 2))
  raw <- t_rows("lidartree", "main"); raw <- raw[raw$rung == "4", ]
  raw2 <- raw; raw2$TP[raw2$plot == "SJER_001"] <- raw2$TP[raw2$plot == "SJER_001"] - 1
  expect_equal(c(z$F1_first, z$F1_second), c(pooled_sums(raw)[["F1"]], pooled_sums(raw2)[["F1"]]))
  expect_equal(z$F1_difference, z$F1_second - z$F1_first)
  rest <- r1[!(r1$arm == "lidartree" & r1$rung == "4"), ]
  expect_true(all(rest$identical_apex_cells == 4 & rest$apexes_one_run == 0 & rest$F1_difference == 0))
  r2 <- lt_repeat(D, oth_dir, "other_seed", 1L)$configs
  z <- r2[r2$arm == "lidartree_res05" & r2$rung == "3.2", ]
  expect_equal(c(z$identical_apex_cells, z$equal_count_cells, z$apexes_one_run, z$apexes_one_run_core),
               c(3, 4, 1, 0))
  # The seed salt must be that of the comparison.
  expect_error(lt_repeat(D, oth_dir, "repeat", 0L), "seed_salt 0")
  expect_error(lt_repeat(D, rep_dir, "other_seed", 1L), "seed_salt 1")
  # With both directories the tables and the markdown carry the comparison.
  cfg <- FIX; cfg$repeat_dir <- rep_dir; cfg$other_dir <- oth_dir; cfg$out <- file.path(base, "analysis_rep")
  quiet(lt_run(cfg))
  tabs <- lt_read_tables(cfg$out)
  x <- tabs[["repeat"]]
  expect_equal(nrow(x), 24 + 2 * 8)
  # The configurations' rows first, as before; then the baseline tops.
  expect_true(all(x$arm[1:24] %in% LT_CONFIGS$arm)); expect_true(all(grepl("_tops$", x$arm[25:40])))
  expect_equal(unique(x$comparison), c("repeat", "other_seed"))
  expect_equal(names(x)[13:14], c("part", "equal_n_apex_cells"))
  md <- readLines(file.path(cfg$out, "lidartree_tables.md"))
  expect_true("## Repeatability" %in% md)
  expect_true(any(grepl("^\\| repeat \\| 4 \\| lidaRtRee \\| 4 \\| 3 \\| 3 \\| 2 \\| 2 \\| ", md)))
  expect_true("### Baseline tops of the same lasR calls" %in% md)
  i <- match("| Comparison | Level | Tops | Cells | Equal counts | Equal apex count |", md)
  k <- i + 2; while (startsWith(md[k], "|")) k <- k + 1
  tb <- md[(i + 2):(k - 1)]
  expect_length(tb, 2 * 3 * 2)
  expect_true("| repeat | 4 | CHM-VWF | 4 | 4 | 3 |" %in% tb)
  expect_false(any(grepl("^\\| repeat \\| native \\| CHM-VWF, smoothing off \\| 4 \\| 3 ", tb)))
  expect_true("- repeat, CHM-VWF, smoothing off: 4 cells, 3 with equal counts, 3 with an equal apex count" %in% md)
  expect_false("## Repeatability" %in% readLines(file.path(OUT, "lidartree_tables.md")))
})

test_that("an apex count that is missing gives no count of equal apex counts", {
  expect_true(is.na(lt_equal_count(c(1, 2), c(1, NA)))); expect_true(is.na(lt_equal_count(c(NA, 2), c(1, 2))))
  expect_equal(lt_equal_count(c(1, 2, 3), c(1, 5, 3)), 2)
  D <- quiet(lt_load(FIX))
  p2 <- D$parity
  p2$n_apex[p2$part == "main" & p2$detector == "chm_vwf" & p2$rung == "4"][2] <- NA
  tp <- lt_repeat_tops(D$parity, p2, "repeat", FIX)
  z <- tp[tp$arm == "chm_vwf_tops" & tp$part == "main" & tp$rung == "4", ]
  expect_true(is.na(z$equal_n_apex_cells)); expect_equal(z$equal_count_cells, 4)
  expect_true(all(tp$equal_n_apex_cells[!(tp$arm == "chm_vwf_tops" & tp$rung == "4")] == 4))
  md <- lt_md_repeat_tops(tp)
  expect_true("| repeat | 4 | CHM-VWF | 4 | 4 | \u2013 |" %in% md)
  # The same for the configurations' rows of the comparison.
  rows <- D$rows; rows$n_apex[rows$arm == "lidartree_hmin5" & rows$rung == "native"][1] <- NA
  expect_true(is.na(lt_equal_count(rows$n_apex[rows$arm == "lidartree_hmin5" & rows$rung == "native"],
                                   D$rows$n_apex[D$rows$arm == "lidartree_hmin5" & D$rows$rung == "native"])))
})

test_that("heights and calls describe the persisted apexes and the calls", {
  h <- TABS$heights
  z <- h[h$scope == "five sites" & h$rung == "native" & h$arm == "lidartree", ]
  core <- below <- 0
  for (i in seq_len(nrow(T_PLOTS))) {
    a <- t_apex("lidartree", i, "native"); half <- plot_half(T_PLOTS$plotType[i])
    k <- abs(a$x - T_PLOTS$easting[i]) <= half & abs(a$y - T_PLOTS$northing[i]) <= half
    core <- core + sum(k); below <- below + sum(k & a$z < 5)
  }
  expect_equal(c(z$n_core, z$n_below5, z$share_below5), c(core, below, below / core))
  expect_true(all(h$n_core == h$n_det))
  expect_setequal(unique(h$scope), c("five sites", "California", "Washington", "SJER", "WREF"))
  cl <- TABS$calls
  calls <- cl[cl$kind == "call", ]
  expect_equal(nrow(calls), 3 * 4)
  sm <- calls[calls$arm == "lidartree_smoothed" & calls$rung == "native", ]
  expect_equal(c(sm$cells, sm$copied_cells), c(4, 3))       # 12, 8.00 and 20 first returns/m2
  expect_equal(sm$secs_max, t_row("lidartree_smoothed", 2, "native")$secs)
  r5 <- calls[calls$arm == "lidartree_res05" & calls$rung == "4", ]
  expect_equal(r5$copied_cells, 4); expect_true(is.na(r5$secs_median))
  expect_equal(calls$n_warnings[calls$arm == "lidartree" & calls$rung == "native"], 1)
  w <- cl[cl$kind == "warning", ]
  expect_equal(nrow(w), 1); expect_equal(w$n_warnings, 4); expect_equal(w$message, "a | warning")
  expect_equal(w$arm, "lidartree,lidartree_hmin5"); expect_equal(w$rung, "4,3.2")
  expect_equal(nrow(TABS$failures_all), 0)
})

test_that("the re-score at the arms' own cutoff repeats every result row and marks an altered apex file", {
  r <- TABS$checks[TABS$checks$check == "rescore", ]
  expect_equal(nrow(r), 2 * 5); expect_true(all(r$stops)); expect_true(all(r$failed == 0))
  expect_equal(r$cells[r$part == "main"], rep(8, 5)); expect_equal(r$cells[r$part == "ql2"], rep(4, 5))
  expect_equal(r$identical, r$cells)
  expect_true(all(grepl("added after the first score", r$item, fixed = TRUE)))
  # The stems are the declared population's in the core box: the ground truth
  # also holds two stems outside the box, a dead one and a thin one.
  rs <- attr(t_checks(quiet(lt_load(FIX))), "rescored")
  expect_equal(nrow(read.csv(file.path(FIX$job, "neon", "SJER", "ground_truth_stems.csv"))), 12 + 10 + 2 * 4)
  expect_equal(unique(rs$n_ref[rs$plot == "SJER_001"]), 12); expect_equal(unique(rs$n_ref[rs$plot == "WREF_002"]), 9)
  expect_true(all(is.na(rs$problem)))
  cfg <- t_copy(FIX)
  f <- frozen_detections_file(file.path(cfg$job, "neon", "WREF", "chm_vwf_detections"), "WREF_001", "4")
  a <- read.csv(f); a$x[1] <- a$x[1] + 30                    # one core apex moved out of the plot
  write.csv(a, f, row.names = FALSE)
  unlink(frozen_detections_file(file.path(cfg$runs, "lidartree_ql2", "neon", "SJER", "lidartree_hmin5_detections"),
                                "SJER_002", "3.2"))
  chk <- t_checks(quiet(lt_load(cfg)))
  r <- row_of(chk, "rescore", "main", "chm_vwf")
  expect_equal(c(r$cells, r$identical, r$failed), c(8, 7, 1)); expect_match(r$detail, "WREF::WREF_001::4 n_det")
  r <- row_of(chk, "rescore", "ql2", "lidartree_hmin5")
  expect_equal(r$failed, 1); expect_match(r$detail, "no apex file")
  expect_equal(sum(chk$failed[chk$check == "rescore"]), 2)
  expect_error(quiet(lt_assert_checks(chk)), "rescore main chm_vwf")
  # A directory without its root's stamp fails its cells instead of stopping.
  writeLines("other", file.path(cfg$job, "neon", "SJER", "multichm_detections", FROZEN_STAMP))
  r <- row_of(t_checks(quiet(lt_load(cfg))), "rescore", "main", "multichm")
  expect_equal(r$failed, 4); expect_match(r$detail, "lacks the stamp")
})

test_that("dropping the apexes below 5 m changes the detections as expected", {
  rs <- attr(t_checks(quiet(lt_load(FIX))), "rescored")
  expect_setequal(unique(rs$arm), LT_CUTOFF_ARMS); expect_setequal(unique(rs$cutoff), c(2, 5))
  for (a in LT_CUTOFF_ARMS) for (i in seq_len(nrow(T_PLOTS))) for (r in c("native", "4", "3.2")) {
    ap <- t_apex(a, i, r); p <- T_PLOTS[i, ]; half <- plot_half(p$plotType)
    core <- abs(ap$x - p$easting) <= half & abs(ap$y - p$northing) <= half
    z <- rs[rs$arm == a & rs$plot == p$plot & rs$rung == r, ]
    expect_equal(z$n_det[z$cutoff == 2], sum(core)); expect_equal(z$n_det[z$cutoff == 5], sum(core & ap$z >= 5))
    sc <- score_plot(t_core_stems(i), ap[ap$z >= 5, ], tol_xy = 4, core_cx = p$easting, core_cy = p$northing,
                     core_half = half)
    expect_equal(z$TP[z$cutoff == 5], sc$TP); expect_equal(z$n_ref, rep(p$n_ref, 2))
  }
  # Every lidartree cell has apexes below 5 m in its core; lidartree_hmin5 none.
  d <- function(a) { z <- rs[rs$arm == a, ]; z$n_det[z$cutoff == 2] - z$n_det[z$cutoff == 5] }
  expect_true(all(d("lidartree") > 0)); expect_true(all(d("lidartree_hmin5") == 0))
})

test_that("the cutoff tables pool the re-scored counts on the level's resamples", {
  e <- TABS$cutoff; k <- TABS$cutoff_contrasts; p <- TABS$pooled
  expect_named(e, LT_CUTOFF_COLS); expect_named(k, LT_CUTOFF_CONTRAST_COLS)
  expect_setequal(unique(e$scope), names(BS_SCOPES)); expect_setequal(unique(e$arm), LT_CUTOFF_ARMS)
  # Cutoff 2 repeats the pooled result rows, intervals included.
  two <- e[e$cutoff == 2, ]
  m <- merge(two, p, by = c("scope", "rung", "arm", "metric"), suffixes = c("", ".p"))
  expect_equal(nrow(m), nrow(two)); expect_equal(nrow(two), 3 * 3 * 5 * 3)
  for (col in c("estimate", "lower", "upper", "n_ref", "n_det", "TP", "tp_core", "n_plots"))
    expect_equal(m[[col]], m[[paste0(col, ".p")]])
  # Cutoff 5 pools the re-scored counts.
  rs <- attr(t_checks(quiet(lt_load(FIX))), "rescored")
  for (a in LT_CUTOFF_ARMS) for (r in c("native", "4", "3.2")) {
    raw <- rs[rs$arm == a & rs$rung == r & rs$cutoff == 5, ]
    z <- e[e$scope == "five sites" & e$rung == r & e$arm == a & e$cutoff == 5, ]
    expect_equal(z$estimate[match(c("recall", "precision", "F1"), z$metric)], unname(pooled_sums(raw)))
    expect_equal(unique(z$n_det), sum(raw$n_det)); expect_equal(unique(z$tp_core), sum(raw$tp_core))
    w <- raw[raw$site == "WREF", ]
    expect_equal(e$estimate[e$scope == "Washington" & e$rung == r & e$arm == a & e$cutoff == 5 & e$metric == "recall"],
                 sum(w$TP) / sum(w$n_ref))
  }
  # Every pair at every scope and level, a difference of pooled estimates.
  expect_equal(nrow(k), 3 * 3 * nrow(LT_CUTOFF_PAIRS) * 3)
  est <- function(sc, r, a, c, m) e$estimate[e$scope == sc & e$rung == r & e$arm == a & e$cutoff == c & e$metric == m]
  nd <- function(sc, r, a, c) unique(e$n_det[e$scope == sc & e$rung == r & e$arm == a & e$cutoff == c])
  for (i in seq_len(nrow(k))) with(k[i, ], {
    expect_equal(estimate, est(scope, rung, arm, arm_cutoff, metric) - est(scope, rung, reference, reference_cutoff,
                                                                           metric))
    expect_equal(det_ratio, nd(scope, rung, arm, arm_cutoff) / nd(scope, rung, reference, reference_cutoff))
    expect_true(lower <= estimate + 1e-12 && estimate <= upper + 1e-12)
  })
  # lidartree_hmin5 has no apex below 5 m: at 5 it differs from itself at 2 by
  # zero in every draw.
  z <- k[k$arm == "lidartree_hmin5" & k$reference == "lidartree_hmin5", ]
  expect_equal(c(z$estimate, z$lower, z$upper), rep(0, 3 * nrow(z)))
})

test_that("a stopped run leaves no table of an earlier run, and the marker stays until the end", {
  cfg <- t_copy(FIX); cfg$out <- file.path(dirname(cfg$job), "analysis")
  unlink(cfg$out, recursive = TRUE); dir.create(cfg$out); writeLines("kept", file.path(cfg$out, "notes.txt"))
  quiet(lt_run(cfg))
  expect_false(file.exists(file.path(cfg$out, LT_INCOMPLETE)))
  expect_true(all(file.exists(file.path(cfg$out, c("lidartree_pooled.csv", "lidartree_tables.md")))))
  # A failing check: the run stops after writing the checks, nothing older stays.
  pf <- file.path(cfg$runs, "lidartree", "neon", "SJER", LT_PARITY)
  pp <- read.csv(pf, colClasses = c(rung = "character"))
  w <- which(pp$detector == "chm_vwf" & pp$rung == "4")[1]
  tpc <- round(pp$precision[w] * pp$n_det[w]); pp$n_det[w] <- pp$n_det[w] + 2; pp$precision[w] <- tpc / pp$n_det[w]
  write.csv(pp, pf, row.names = FALSE)
  expect_error(quiet(lt_run(cfg)), "check row")
  expect_setequal(list.files(cfg$out), c(LT_INCOMPLETE, "lidartree_checks.csv", "notes.txt"))
  chk <- read.csv(file.path(cfg$out, "lidartree_checks.csv"))
  expect_equal(sum(chk$failed[chk$stops]), 1)
  # A stop while reading the inputs leaves only the marker of this script.
  unlink(file.path(cfg$runs, "lidartree_ql2", "neon", "WREF", LT_RESULTS))
  expect_error(quiet(lt_run(cfg)), "No file at")
  expect_setequal(list.files(cfg$out), c(LT_INCOMPLETE, "notes.txt"))
  expect_match(readLines(file.path(cfg$out, LT_INCOMPLETE))[1], "has not finished")
})

test_that("the null-shifts check marks a null count that is not a whole number of 200 shifts", {
  r <- TABS$checks[TABS$checks$check == "null_shifts", ]
  expect_equal(nrow(r), 2 * 6); expect_true(all(r$stops & r$failed == 0))
  expect_equal(sort(unique(r$job)), sort(c("paper_runs", "paper_runs_ql2", "paper_runs_nosmooth",
                                           "paper_runs_nosmooth_ql2", "lidartree", "lidartree_ql2")))
  expect_equal(r$cells[r$job == "paper_runs" & grepl("null_cells.csv", r$item, fixed = TRUE)], 2 * 2 * 4)
  expect_equal(r$arm[r$job == "paper_runs"][1], "chm_vwf,multichm")
  cfg <- t_copy(FIX)
  f <- bs_null_file(cfg$nosmooth_ql2, 2)
  x <- read.csv(f, colClasses = c(rung = "character"))
  i <- which(x$variant == "null")[2]
  x$TP[i] <- x$TP[i] + 1 / 400                                  # half a shift
  write.csv(x, f, row.names = FALSE)
  chk <- t_checks(quiet(lt_load(cfg)))
  z <- chk[chk$check == "null_shifts" & chk$job == "paper_runs_nosmooth_ql2" &
             grepl("null_tol2_cells.csv", chk$item, fixed = TRUE), ]
  expect_equal(c(z$cells, z$identical, z$failed), c(4, 3, 1))
  expect_match(z$detail, sprintf("chm_vwf::%s::%s::%s TP", x$site[i], x$plot[i], x$rung[i]), fixed = TRUE)
  expect_equal(sum(chk$failed[chk$check == "null_shifts"]), 1)
  expect_error(quiet(lt_assert_checks(chk)), "null_shifts ql2")
  expect_match(TABS$checks$detail[TABS$checks$check == "null_shifts"][1], "common divisor 1", fixed = TRUE)
})

test_that("the null-shifts check fails means over another number of shifts than 200", {
  expect_equal(lt_gcd(c(400, 600, 0, NA, 1000)), 200); expect_equal(lt_gcd(c(81, 200)), 1)
  expect_equal(lt_gcd(c(0, 0)), 0)
  cols <- c("n_ref", "n_det", "TP", "tp_core", "n_over", "tp_over", "n_under", "tp_under")
  # Rewrites the null variant of one file as means over K shifts.
  over_k <- function(K, job = "lidartree", tol = 4) {
    cfg <- t_copy(FIX)
    f <- bs_null_file(file.path(cfg$runs, job), tol)
    x <- read.csv(f, colClasses = c(rung = "character"))
    nu <- x$variant == "null"
    for (cl in cols) x[[cl]][nu] <- round(x[[cl]][nu] * K) / K
    write.csv(x, f, row.names = FALSE)
    chk <- t_checks(quiet(lt_load(cfg)))
    z <- chk[chk$check == "null_shifts", ]
    list(z = z[z$job == job & grepl(basename(f), z$item, fixed = TRUE), ], chk = chk)
  }
  for (K in c(100, 40, 8)) {
    r <- over_k(K)
    z <- r$z
    expect_equal(c(z$cells, z$identical, z$failed), c(4 * 4 * 2, 0, 4 * 4 * 2), info = K)   # 4 arms, 2 levels
    div <- as.numeric(sub(".*share the divisor ([0-9]+).*", "\\1", z$detail))
    expect_true(div > 1 && div %% (200 / K) == 0, info = K)
    expect_match(z$detail, sprintf("0 not whole numbers times 200; common divisor %g", div), fixed = TRUE)
    expect_equal(sum(r$chk$failed[r$chk$check == "null_shifts"]), 32, info = K)    # that file only
    expect_error(quiet(lt_assert_checks(r$chk)), "null_shifts main lidartree")
  }
  # Means over a number of shifts that does not divide 200 are not whole numbers.
  z <- over_k(3, "lidartree_ql2", 2)$z
  expect_true(z$failed > 0); expect_match(z$detail, "not whole numbers times 200")
  expect_false(grepl("^0 not whole", sub(".*null cells, ", "", z$detail)))
})

test_that("apex counts that differ are reported beside the raster and QL2 native checks", {
  r <- TABS$checks[TABS$checks$check %in% c("raster", "ql2_native") & grepl("n_apex", TABS$checks$item), ]
  expect_equal(nrow(r), 4 + 2); expect_false(any(r$stops)); expect_true(all(r$failed == 0))
  expect_equal(r$cells[r$check == "raster" & r$part == "main"], c(8, 8))
  D <- quiet(lt_load(FIX))
  i <- which(D$parity$part == "main" & D$parity$detector == "chm_vwf_unsmoothed" & D$parity$plot == "WREF_002" &
               D$parity$rung == "native")
  D$parity$n_apex[i] <- D$parity$n_apex[i] + 3
  # The same change in the QL2 parity row and the paper's QL2 row: only the
  # comparison of the two job directories reports it.
  j <- which(D$parity$part == "ql2" & D$parity$detector == "chm_vwf" & D$parity$plot == "SJER_002" &
               D$parity$rung == "native")
  k <- which(D$rows$part == "ql2" & D$rows$arm == "chm_vwf" & D$rows$plot == "SJER_002" & D$rows$rung == "native")
  D$parity$n_apex[j] <- D$parity$n_apex[j] + 1; D$rows$n_apex[k] <- D$rows$n_apex[k] + 1
  chk <- t_checks(D)
  a <- row_of(chk, "raster", "main", "chm_vwf_unsmoothed", "n_apex")
  expect_equal(c(a$cells, a$identical, a$failed), c(8, 7, 1)); expect_false(a$stops)
  expect_match(a$detail, "WREF::WREF_002::native")
  expect_equal(row_of(chk, "raster", "ql2", "chm_vwf", "n_apex")$failed, 0)
  b <- row_of(chk, "ql2_native", "ql2", "chm_vwf", "n_apex")
  expect_equal(c(b$cells, b$failed), c(4, 1)); expect_match(b$detail, "SJER::SJER_002::native")
  expect_equal(row_of(chk, "ql2_native", "ql2", "chm_vwf_unsmoothed", "n_apex")$failed, 1)  # main changed too
  expect_true(lt_assert_checks(chk))
})

test_that("the interaction with the smoothing rule is a paired difference of differences", {
  it <- TABS$interaction; p <- TABS$pooled
  expect_named(it, LT_INTERACTION_COLS)
  expect_equal(nrow(it), 3 * 3 * 3)
  est <- function(sc, r, a, m) p$estimate[p$scope == sc & p$rung == r & p$arm == a & p$metric == m]
  obs <- lt_observed_rows(quiet(lt_load(FIX)))
  for (r in c("native", "4", "3.2")) {
    x <- obs[obs$rung == r, ]
    W <- mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED)
    for (sc in names(BS_SCOPES)) for (m in c("recall", "precision", "F1")) {
      z <- it[it$scope == sc & it$rung == r & it$metric == m, ]
      expect_equal(z$estimate, (est(sc, r, "lidartree", m) - est(sc, r, "chm_vwf_unsmoothed", m)) -
                     (est(sc, r, "lidartree_smoothed", m) - est(sc, r, "chm_vwf", m)))
      keep <- sub("::.*", "", rownames(W)) %in% BS_SCOPES[[sc]]
      s <- mt_boot_scores(x[x$site %in% BS_SCOPES[[sc]], ], W[keep, , drop = FALSE], c("arm", "rung"))
      D <- s$draws[[m]]; g <- function(a) paste(a, r, sep = "|")
      d <- (D[, g("lidartree")] - D[, g("chm_vwf_unsmoothed")]) - (D[, g("lidartree_smoothed")] - D[, g("chm_vwf")])
      expect_equal(c(z$lower, z$upper), unname(quantile(d[is.finite(d)], c(0.025, 0.975), type = 7)))
      expect_equal(z$n_plots, sum(keep))
    }
  }
})

test_that("the markdown holds every section and repeats the CSV values", {
  md <- readLines(file.path(OUT, "lidartree_tables.md"), encoding = "UTF-8")
  titles <- c("Checks", "Observed scores", "lidaRtRee minus CHM-VWF", "On the same raster",
              "The 5 m cutoff minus CHM-VWF", "Against multichm and the unsmoothed baseline",
              "Configurations against the primary", "Every configuration against every comparator",
              "Chance-corrected F1", "Change in F1 by region",
              "Change in F1 by site", "Crown-class recall", "Recall of the detections and of their shifted copies",
              "Censused subplots", "Detections below 5 m", "A 5 m cutoff for every detector", "Calls")
  at <- match(paste("##", titles), md)
  expect_false(anyNA(at)); expect_true(all(diff(at) > 0))
  expect_true(all(c("### 4 m", "### 2 m") %in% md))
  expect_identical(md, lt_tables_md(lt_read_tables(OUT)))
  # A table's body: the lines after a header until the blank line.
  body <- function(header) {
    i <- match(header, md); j <- i + 2
    k <- j; while (k <= length(md) && startsWith(md[k], "|")) k <- k + 1
    md[seq_len(k - j) + j - 1]
  }
  p <- TABS$pooled
  obs <- body(paste("| Level | Pulses/m\u00b2 (median) | Arm | F1 [interval] | Recall | Precision | Detections |",
                    "Matched (TP) |"))
  f1 <- p[p$scope == "five sites" & p$metric == "F1", ]
  expect_length(obs, nrow(f1))
  for (i in seq_len(nrow(f1))) {
    rc <- p$estimate[p$scope == "five sites" & p$rung == f1$rung[i] & p$arm == f1$arm[i] & p$metric == "recall"]
    want <- sprintf("| %s | %s | %s | %s | %s | ", f1$rung[i], fw_fmt(f1$pulses_m2[i], digits = 2), lt_lab(f1$arm[i]),
                    fw_fmt_ci(f1$estimate[i], f1$lower[i], f1$upper[i]), fw_fmt(rc))
    expect_true(startsWith(obs[i], want), info = obs[i])
    expect_true(endsWith(obs[i], sprintf("| %d | %d |", f1$n_det[i], f1$TP[i])), info = obs[i])
  }
  k <- TABS$contrasts; a <- TABS$primary_adjusted
  prim <- body(paste("| Level | F1 change [95%] | Recall change [95%] | Precision change [95%] | Detection ratio |",
                     "Reading | Adjusted interval | Adjusted reading |"))
  expect_length(prim, 3)
  for (i in seq_len(nrow(a))) {
    z <- k[k$scope == "five sites" & k$rung == a$rung[i] & k$arm == LT_PRIMARY & k$reference == LT_REFERENCE &
             k$metric == "F1", ]
    expect_true(startsWith(prim[i], sprintf("| %s | %s | ", a$rung[i], fw_fmt_ci(z$estimate, z$lower, z$upper, TRUE))))
    expect_true(grepl(sprintf("| %s | %s | [%s, %s] | %s |", fw_fmt(z$det_ratio, digits = 2), z$reading,
                              fw_fmt(a$adj_lower[i], TRUE), fw_fmt(a$adj_upper[i], TRUE), a$adjusted_reading[i]),
                      prim[i], fixed = TRUE))
  }
  expect_true("Adjusted intervals: Bonferroni over 3 comparisons, two-sided level 0.98333," %in% md)
  expect_true("from 20,000 resamples." %in% md)
  # One row per level and pair in the comparator table, one per level and
  # secondary configuration against the primary.
  ag <- body("| Level | Arm | Reference | F1 change | Recall change | Precision change | Detection ratio |")
  expect_length(ag, 3 * 2 * 2)
  expect_length(body("| Level | Configuration | F1 change | Recall change | Precision change | Detection ratio |"),
                3 * 3)
  cc <- TABS$corrected
  ct <- grep("^\\| Level \\| Arm \\| F1 \\| Null F1 \\| Corrected F1 \\[interval\\] \\|$", md)
  expect_length(ct, 2)
  z <- cc[cc$tol == 4 & cc$scope == "five sites" & cc$rung == "3.2" & cc$arm == "lidartree_hmin5" &
            cc$metric == "F1_corrected", ]
  expect_true(any(grepl(sprintf("| 3.2 | lidaRtRee, 5 m cutoff | %s | %s | %s |",
                                fw_fmt(cc$estimate[cc$tol == 4 & cc$scope == "five sites" & cc$rung == "3.2" &
                                                     cc$arm == "lidartree_hmin5" & cc$metric == "F1"]),
                                fw_fmt(cc$estimate[cc$tol == 4 & cc$scope == "five sites" & cc$rung == "3.2" &
                                                     cc$arm == "lidartree_hmin5" & cc$metric == "null_F1"]),
                                fw_fmt_ci(z$estimate, z$lower, z$upper)), md[ct[1]:length(md)], fixed = TRUE)))
  expect_true("| Level | California | Washington |" %in% md)
  expect_true("| Level | SJER | WREF |" %in% md)
  expect_true(any(grepl("^Scope: each region", md))); expect_true(any(grepl("^Scope: each site", md)))
  h <- TABS$heights[TABS$heights$scope == "five sites", ]
  expect_length(body("| Level | Arm | Detections in the cores | Below 5 m | Share |"), nrow(h))
  expect_true("| Message | Count | Configurations | Levels |" %in% md)
  expect_true(any(grepl("| a \\| warning | 4 |", md, fixed = TRUE)))
  expect_true(any(md == "None."))                                    # no failures
  expect_false(any(grepl("-[0-9]", md)))                             # Unicode minus signs only
  expect_false(any(grepl("n/a", md, fixed = TRUE)))
  # A cell without a value is an en dash.
  expect_equal(lt_fmt(c(NA, 0.1234)), c("\u2013", "0.123")); expect_equal(lt_fmt_ci(NA, NA, NA), "\u2013")
  expect_equal(lt_md_cell(c("", NA, "a|b")), c("\u2013", "\u2013", "a\\|b"))
})

test_that("the markdown's added tables repeat the CSV values to the printed precision", {
  md <- readLines(file.path(OUT, "lidartree_tables.md"), encoding = "UTF-8")
  rows_after <- function(header, from = 1) {
    i <- which(md == header); i <- i[i >= from][1]; j <- i + 2
    k <- j; while (k <= length(md) && startsWith(md[k], "|")) k <- k + 1
    md[seq_len(k - j) + j - 1]
  }
  sec <- function(title) match(paste("##", title), md)
  ci <- function(z, signed = TRUE) fw_fmt_ci(z$estimate, z$lower, z$upper, signed)
  k <- TABS$contrasts; kc <- TABS$corrected_contrasts
  # On the same raster: three pairs per level, named unambiguously.
  same <- rows_after(paste("| Level | Pair | F1 change | Recall change | Precision change | Detection ratio |",
                           "Corrected F1 change, 4 m | Corrected F1 change, 2 m |"))
  expect_length(same, 3 * 3)
  pick <- function(x, ...) { f <- list(...); for (n in names(f)) x <- x[x[[n]] == f[[n]], , drop = FALSE]; x }
  prs <- list(c("lidartree", "chm_vwf_unsmoothed", "lidaRtRee minus CHM-VWF with its smoothing off"),
              c("lidartree_smoothed", "chm_vwf", "lidaRtRee on the smoothed raster minus CHM-VWF"),
              c("lidartree_hmin5", "chm_vwf_unsmoothed",
                "lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off"))
  for (r in c("native", "4", "3.2")) for (pr in prs) {
    o <- function(m) pick(k, scope = "five sites", rung = r, arm = pr[1], reference = pr[2], metric = m)
    c4 <- pick(kc, tol = 4, scope = "five sites", rung = r, arm = pr[1], reference = pr[2], metric = "F1_corrected")
    c2 <- pick(kc, tol = 2, scope = "five sites", rung = r, arm = pr[1], reference = pr[2], metric = "F1_corrected")
    want <- sprintf("| %s | %s | %s | %s | %s | %s | %s | %s |", r, pr[3], ci(o("F1")), ci(o("recall")),
                    ci(o("precision")), fw_fmt(o("F1")$det_ratio, digits = 2), ci(c4), ci(c2))
    expect_true(want %in% same, info = want)
  }
  # The interaction with the smoothing rule closes the section.
  it <- TABS$interaction
  expect_true("### Added after the first score: the detector and the smoothing rule" %in% md)
  ir <- rows_after("| Level | Five sites | California | Washington |")
  expect_length(ir, 3)
  for (r in c("native", "4", "3.2"))
    expect_true(sprintf("| %s | %s | %s | %s |", r, ci(pick(it, rung = r, scope = "five sites", metric = "F1")),
                        ci(pick(it, rung = r, scope = "California", metric = "F1")),
                        ci(pick(it, rung = r, scope = "Washington", metric = "F1"))) %in% ir)
  expect_true(match("### Added after the first score: the detector and the smoothing rule", md) <
                sec("The 5 m cutoff minus CHM-VWF"))
  # Every configuration against every comparator: four tables of 3 levels x 4.
  ev <- md[sec("Every configuration against every comparator"):(sec("Chance-corrected F1") - 1)]
  hd <- "| Level | Configuration | CHM-VWF | CHM-VWF, smoothing off | multichm |"
  expect_equal(sum(ev == hd), 4)
  at <- which(md == hd)
  body_at <- function(i) { k <- i + 2; while (startsWith(md[k], "|")) k <- k + 1; md[(i + 2):(k - 1)] }
  for (i in at) expect_length(body_at(i), 3 * 4)
  cen <- TABS$census_contrasts
  srcs <- list(pick(k, metric = "F1"), pick(kc, tol = 4, metric = "F1_corrected"),
               pick(kc, tol = 2, metric = "F1_corrected"), pick(cen, metric = "F1"))
  for (j in 1:4) {
    z <- function(a, rf) pick(srcs[[j]], scope = "five sites", rung = "3.2", arm = a, reference = rf)
    expect_true(sprintf("| 3.2 | lidaRtRee, 0.5 m raster | %s | %s | %s |", ci(z("lidartree_res05", "chm_vwf")),
                        ci(z("lidartree_res05", "chm_vwf_unsmoothed")), ci(z("lidartree_res05", "multichm"))) %in%
                  body_at(at[j]))
    expect_true(grepl("the configuration minus the comparator.$", md[at[j] - 2]))
  }
  h2 <- grep("^## ", md)
  expect_equal(sec("Every configuration against every comparator"),
               h2[match(sec("Configurations against the primary"), h2) + 1])
  heads <- grep("^## ", md)
  expect_equal(sec("On the same raster"), heads[match(sec("lidaRtRee minus CHM-VWF"), heads) + 1])
  # Region: five tables, each titled by its pair, the last the corrected F1
  # change at 4 m; the site tables are titled by their pairs as well.
  reg <- md[sec("Change in F1 by region"):(sec("Change in F1 by site") - 1)]
  expect_equal(grep("^### ", reg, value = TRUE),
               c("### lidaRtRee minus CHM-VWF", "### lidaRtRee, 5 m cutoff minus CHM-VWF",
                 "### lidaRtRee minus CHM-VWF, smoothing off", "### lidaRtRee minus multichm",
                 "### Corrected F1 at 4 m: lidaRtRee minus each comparator"))
  expect_false(any(grepl("the first two tables are against", md, fixed = TRUE)))
  sit <- md[sec("Change in F1 by site"):(sec("Crown-class recall") - 1)]
  expect_equal(grep("^### ", sit, value = TRUE),
               c("### lidaRtRee minus CHM-VWF", "### lidaRtRee, 5 m cutoff minus CHM-VWF"))
  cr <- rows_after("| Level | Reference | California | Washington |", sec("Change in F1 by region"))
  expect_length(cr, 3 * 3)
  z <- function(r, rf, g) pick(kc, tol = 4, scope = g, rung = r, arm = "lidartree", reference = rf,
                               metric = "F1_corrected")
  expect_true(sprintf("| 4 | multichm | %s | %s |", ci(z("4", "multichm", "California")),
                      ci(z("4", "multichm", "Washington"))) %in% cr)
  mm <- rows_after("| Level | California | Washington |", which(reg == "### lidaRtRee minus multichm") +
                     sec("Change in F1 by region") - 1)
  expect_true(sprintf("| 3.2 | %s | %s |",
                      ci(pick(k, scope = "California", rung = "3.2", arm = "lidartree", reference = "multichm",
                              metric = "F1")),
                      ci(pick(k, scope = "Washington", rung = "3.2", arm = "lidartree", reference = "multichm",
                              metric = "F1"))) %in% mm)
  # Crown classes: lidaRtRee and the 5 m cutoff against the three comparators.
  st <- rows_after(paste("| Level | Arm | Reference | overstory | understory | dominant | codominant |",
                         "intermediate | suppressed |"))
  expect_length(st, 3 * 2 * 3)
  s <- TABS$strata_contrasts
  for (a in c("lidartree", "lidartree_hmin5")) {
    u <- pick(s, scope = "five sites", rung = "native", arm = a, reference = "multichm")
    expect_true(any(startsWith(st, sprintf("| native | %s | multichm | %s | %s |", lt_lab(a),
                                           ci(u[u$stratum == "overstory", ]), ci(u[u$stratum == "understory", ])))))
  }
  # Recall above the shifted copies: lidaRtRee and the 5 m cutoff minus each comparator.
  nr <- rows_after("| Level | Arm | Reference | Difference in recall above the copies [interval] |")
  expect_length(nr, 3 * 2 * 3)
  nk <- TABS$null_recall_contrasts
  for (a in c("lidartree", "lidartree_hmin5"))
    expect_true(sprintf("| 3.2 | %s | CHM-VWF, smoothing off | %s |", lt_lab(a),
                        ci(pick(nk, tol = 4, scope = "five sites", rung = "3.2", arm = a,
                                reference = "chm_vwf_unsmoothed", stratum = "all",
                                metric = "recall_above_null"))) %in% nr)
  # Census: the second change table.
  ce <- rows_after("| Level | Arm | Reference | F1 change | Recall change | Precision change | Detection ratio |",
                   sec("Censused subplots"))
  expect_length(ce, 3 * 2 * 2)
  cc <- TABS$census_contrasts
  o <- function(m) pick(cc, scope = "five sites", rung = "4", arm = "lidartree_hmin5", reference = "multichm",
                        metric = m)
  expect_true(sprintf("| 4 | lidaRtRee, 5 m cutoff | multichm | %s | %s | %s | %s |", ci(o("F1")), ci(o("recall")),
                      ci(o("precision")), fw_fmt(o("F1")$det_ratio, digits = 2)) %in% ce)
  # The cutoff section: opening sentence, table rows, the as-run note.
  cs <- sec("A 5 m cutoff for every detector")
  expect_true(cs > sec("Detections below 5 m") && cs < sec("Calls"))
  expect_true(grepl("^Added after the first score, and no chance null was computed for it", md[cs + 2]))
  e <- TABS$cutoff; kk <- TABS$cutoff_contrasts
  t1 <- rows_after(paste("| Level | Arm | F1 [interval] | Recall | Precision | Detections |",
                         "Change in F1 from the arm's own cutoff [interval] |"))
  expect_length(t1, 3 * 5)
  f <- function(r, a, c, m) pick(e, scope = "five sites", rung = r, arm = a, cutoff = c, metric = m)
  d <- pick(kk, scope = "five sites", rung = "native", arm = "multichm", arm_cutoff = 5, reference = "multichm",
            reference_cutoff = 2, metric = "F1")
  expect_true(sprintf("| native | multichm | %s | %s | %s | %d | %s |", ci(f("native", "multichm", 5, "F1"), FALSE),
                      fw_fmt(f("native", "multichm", 5, "recall")$estimate),
                      fw_fmt(f("native", "multichm", 5, "precision")$estimate),
                      f("native", "multichm", 5, "F1")$n_det, ci(d)) %in% t1)
  expect_true(sprintf("| 4 | lidaRtRee, 5 m cutoff | %s | %s | %s | %d | \u2013 |",
                      ci(f("4", "lidartree_hmin5", 2, "F1"), FALSE),
                      fw_fmt(f("4", "lidartree_hmin5", 2, "recall")$estimate),
                      fw_fmt(f("4", "lidartree_hmin5", 2, "precision")$estimate),
                      f("4", "lidartree_hmin5", 2, "F1")$n_det) %in% t1)
  expect_true(any(grepl("lidaRtRee, 5 m cutoff is printed as run", md[cs:length(md)], fixed = TRUE)))
  t2 <- rows_after(paste("| Level | Arm | Reference (at 5 m) | F1 change | Recall change | Precision change |",
                         "Detection ratio |"))
  expect_length(t2, 3 * 2 * 3)
  o <- function(m) pick(kk, scope = "five sites", rung = "3.2", arm = "lidartree", arm_cutoff = 5,
                        reference = "chm_vwf", reference_cutoff = 5, metric = m)
  expect_true(sprintf("| 3.2 | lidaRtRee (at 5 m) | CHM-VWF | %s | %s | %s | %s |", ci(o("F1")), ci(o("recall")),
                      ci(o("precision")), fw_fmt(o("F1")$det_ratio, digits = 2)) %in% t2)
  # The checks table names each check's origin; detection ratios print two
  # decimals and the edge distance of the calls two as well.
  expect_true(any(startsWith(md, "| rescore | additional | ")))
  for (ck in c("raster", "ql2_native", "root_stamp", "support", "consistency"))
    expect_true(any(startsWith(md, sprintf("| %s | protocol | ", ck))))
  for (ck in c("package", "ties", "rescore", "null_shifts"))
    expect_true(any(startsWith(md, sprintf("| %s | additional | ", ck))))
  expect_true(any(grepl("not equal apex sets", md, fixed = TRUE)))
  expect_true("| Check | Protocol | What was compared | Cells | Identical | Within one | Failed |" %in% md)
  cl <- rows_after(paste("| Level | Configuration | Cells | Copied | No apex | Median secs | Max secs |",
                         "Median share of empty cells | Min edge (m) | Warnings |"))
  expect_true(all(grepl("^[0-9]+\\.[0-9]{2}$", vapply(strsplit(cl, " | ", fixed = TRUE), `[`, "", 9))))
  dr <- unlist(lapply(strsplit(rows_after(paste("| Level | Configuration | F1 change | Recall change |",
                                                 "Precision change | Detection ratio |")), " | ", fixed = TRUE),
                      function(v) sub(" \\|$", "", v[6])))
  expect_true(all(grepl("^[0-9]+\\.[0-9]{2}$", dr)))
})

test_that("the helpers reused from the fixed-window control are unchanged", {
  expect_equal(fw_fmt(-0.0123, TRUE), "\u22120.012")
  r <- fw_compare_cells(data.frame(site = "A", plot = "p", rung = "4", n_ref = 5, n_det = 4, TP = 3, precision = 0.5),
                        data.frame(site = "A", plot = "p", rung = "4", n_ref = 5, n_det = 6, TP = 3, precision = 2 / 6),
                        "4")
  expect_equal(r$failed, 1)
  x <- data.frame(arm = "a", site = "S", plot = "p", rung = "4", n_ref = 5, n_det = 4)
  expect_equal(lt_tie(x, x, c(n_ref = "n_ref", n_det = "n_det"))$failed, 0)
  expect_equal(lt_tie(transform(x, n_det = 5), x, c(n_ref = "n_ref", n_det = "n_det"))$failed, 1)
  expect_equal(lt_tie(x[0, ], x, c(n_ref = "n_ref"))$failed, 1)
  expect_equal(lt_tie(x[0, ], x, c(n_ref = "n_ref"), complete = FALSE)$failed, 0)
})
