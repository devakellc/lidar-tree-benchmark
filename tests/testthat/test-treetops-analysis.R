source(file.path("..", "..", "scripts", "analyze_treetops.R"), local = TRUE)

# The TREETOPS trial's analysis (analyze_treetops.R): the protocol's checks,
# which must stop the analysis when one fails, and the tables. Synthetic data
# only: every file the script reads is written to a temporary directory (two
# sites of two plots; levels 8, 4, 2 and 1 from the main part, 3.2 from the
# QL2 part; one cell whose call reached the time limit; one cell with a single
# marker, where the first defect of finalize_TREETOPS() applies). Result rows
# are derived from each arm's persisted detections in the plot core; the
# TREETOPS tops are the repaired filter's on stored synthetic markers, which
# is the package's own result wherever no defect applies.

T_SITES <- c("SJER", "WREF")
T_PLOTS <- data.frame(site = c("SJER", "SJER", "WREF", "WREF"),
                      plot = c("SJER_001", "SJER_002", "WREF_001", "WREF_002"),
                      plotType = c("distributed", "distributed", "distributed", "tower"),
                      easting = c(1000, 1100, 5000, 5200), northing = c(2000, 2000, 6000, 6000),
                      n_ref = c(12, 10, 14, 9), stringsAsFactors = FALSE)
T_PART <- c(`8` = "main", `4` = "main", `2` = "main", `1` = "main", `3.2` = "ql2")
T_FAILED <- c(plot = "WREF_002", rung = "1")
T_DEFECT <- c(plot = "WREF_001", rung = "2")
T_CRS <- sf::st_crs(32610)$wkt
T_CENSUS <- c("SJER_001", "SJER_002", "WREF_001")
T_DIR <- c(chm_vwf_unsmoothed = "chm_vwf_detections", chm_vwf = "chm_vwf_detections",
           multichm = "multichm_detections", lidartree = "lidartree_detections",
           setNames(paste0(TT_CONFIGS$arm, "_detections"), TT_CONFIGS$arm))
T_DET <- c(chm_vwf_unsmoothed = "chm_vwf", chm_vwf = "chm_vwf", multichm = "multichm", lidartree = "lidartree",
           setNames(TT_CONFIGS$arm, TT_CONFIGS$arm))

# Tops of plot i: eight positions around the centroid (two outside the core).
t_base <- function(i, shift, n) {
  dx <- c(-8, -3, 2, 6, 9, 12, -12, 4); dy <- c(5, -6, 1, 8, -2, 3, -9, 11)
  z <- c(3.2, 4.6, 6.1, 12.5, 18.3, 25.7, 9.4, 2.4)
  h <- plot_half(T_PLOTS$plotType[i]) / 10; k <- seq_len(n)
  data.frame(x = T_PLOTS$easting[i] + dx[k] * h + shift, y = T_PLOTS$northing[i] + dy[k] * h + shift / 2,
             z = z[k] + shift / 10)
}
t_defect <- function(i, r) T_PLOTS$plot[i] == T_DEFECT[["plot"]] && r == T_DEFECT[["rung"]]
# Markers of plot i at level r: the eight positions and two trees 2 m and 4 m
# beside two of them, each with markers at three levels within 0.4 m; a single
# marker in the defect cell.
t_markers <- function(i, r) {
  P <- t_base(i, 0.25 + match(r, names(T_PART)) * 0.011, 8)
  if (t_defect(i, r)) return(data.frame(x = P$x[5], y = P$y[5], Z_level = P$z[5] - 0.2, marker = 1L, Z = P$z[5],
                                        treeID = 1L))
  P <- rbind(P, data.frame(x = P$x[4] + 2, y = P$y[4], z = 11), data.frame(x = P$x[5] + 4, y = P$y[5], z = 16))
  do.call(rbind, lapply(seq_len(nrow(P)), function(j)
    data.frame(x = P$x[j] + c(0, 0.3, -0.2), y = P$y[j] + c(0, 0.2, 0.3), Z_level = P$z[j] - 0.2 - 0.2 * (0:2),
               marker = 1:3, Z = P$z[j] - 0.1 * (0:2), treeID = 1:3)))
}
t_tops <- function(arm, i, r) {
  s <- match(r, names(T_PART)) * 0.011
  if (arm %in% TT_CONFIGS$arm) {
    cf <- TT_CONFIGS[TT_CONFIGS$arm == arm, ]
    if (t_defect(i, r)) return(data.frame(x = numeric(), y = numeric(), z = numeric()))
    return(ta_repaired_filter(t_markers(i, r), T_CRS, cf$distance, cf$min_h))
  }
  switch(arm, chm_vwf = t_base(i, 0.5 + s, 6), chm_vwf_unsmoothed = t_base(i, 0.9 + s, 7),
         multichm = t_base(i, 1.3 + s, 5), lidartree = t_base(i, 1.7 + s, 8))
}
# The field stems of plot i in its core, n_ref of them, for the re-score of
# the repaired filter's cells (a stand-in for the driver's stems).
t_stems <- function(i) {
  p <- T_PLOTS[i, ]; h <- plot_half(p$plotType) / 10
  dx <- c(-8, -3, 2, 6, 9, -6, 0, 7, -2, 3, -9, 8, 5, -4); dy <- c(5, -6, 1, 8, -2, -2, -9, 3, 8, -4, -8, -8, 9, 2)
  k <- seq_len(p$n_ref)
  data.frame(E = p$easting + dx[k] * h + 0.6, N = p$northing + dy[k] * h - 0.4, height = 15,
             crown_class = rep(c("dominant", "codominant", "intermediate", "suppressed"), length.out = p$n_ref),
             stringsAsFactors = FALSE)
}
t_stems_reader <- function(part, site, plot) {
  i <- match(plot, T_PLOTS$plot)
  list(stems = t_stems(i), cx = T_PLOTS$easting[i], cy = T_PLOTS$northing[i], ph = plot_half(T_PLOTS$plotType[i]))
}
# A result row of `arm` at plot i and level r, from its tops in the core.
t_row <- function(arm, i, r) {
  p <- T_PLOTS[i, ]; a <- t_tops(arm, i, r); half <- plot_half(p$plotType)
  n_det <- sum(abs(a$x - p$easting) <= half & abs(a$y - p$northing) <= half)
  TP <- max(0, min(p$n_ref, n_det) - (match(arm, TA_ARMS) %% 3))
  n <- c(dominant = 3, codominant = 4, intermediate = 2, suppressed = p$n_ref - 9, h_short = 3, h_mid = 4,
         h_tall = p$n_ref - 7)
  rec <- ifelse(n > 0, round(TP / p$n_ref * n) / n, NA)
  x <- data.frame(site = p$site, plot = p$plot, plotType = p$plotType, detector = T_DET[[arm]], rung = r,
                  pdens = 2 * as.numeric(r), frdens = as.numeric(r), chm_res = 0.5, n_apex = nrow(a), n_ref = p$n_ref,
                  n_det = n_det, TP = TP, precision = if (n_det) TP / n_det else NA_real_, stringsAsFactors = FALSE)
  for (k in names(n)) { x[[paste0("rec_", k)]] <- rec[[k]]; x[[paste0("n_", k)]] <- n[[k]] }
  if (arm %in% TT_CONFIGS$arm) {
    x$n_markers <- 40L + i; x$secs <- 30 * i; x$peak_mb <- 500 + i; x$source_sha256 <- TT_SOURCE_SHA256
    x$note <- if (t_defect(i, r)) sprintf("no two markers within %g m, where the package keeps none",
                                          TT_CONFIGS$distance[TT_CONFIGS$arm == arm]) else ""
  }
  x
}
t_failed <- function(i, r) T_PLOTS$plot[i] == T_FAILED[["plot"]] && r == T_FAILED[["rung"]]

# Null cells of result rows `x` at radius `tol`.
t_null <- function(x, tol) {
  over <- round(x$rec_dominant * x$n_dominant) + round(x$rec_codominant * x$n_codominant)
  und <- round(x$rec_intermediate * x$n_intermediate) + ifelse(x$n_suppressed > 0,
                                                               round(x$rec_suppressed * x$n_suppressed), 0)
  tpc <- ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)
  b <- data.frame(variant = "baseline", x[c("site", "plot", "rung", "detector", "n_ref", "n_det")],
                  TP = if (tol == 4) x$TP else pmax(x$TP - 1, 0), tp_core = if (tol == 4) tpc else pmax(tpc - 1, 0),
                  n_over = 7, tp_over = over, n_under = x$n_ref - 7, tp_under = und, stringsAsFactors = FALSE)
  rbind(b, transform(b, variant = "null", TP = (80 * b$TP + 1) / 200, tp_core = (70 * b$tp_core + 3) / 200,
                     tp_over = (80 * over + 1) / 200, tp_under = (80 * und + 1) / 200))
}
t_census <- function(x) {
  x <- x[x$plot %in% T_CENSUS, ]
  tpc <- ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)
  data.frame(x[c("site", "plot", "rung", "detector")], source = "detections", n_ref = x$n_ref - 2,
             n_det = pmax(x$n_det - 1, 0), TP = pmin(x$TP, x$n_ref - 2), tp_core = pmin(tpc, pmax(x$n_det - 1, 0)),
             support_id = paste0("s_", x$plot), stringsAsFactors = FALSE)
}

# Writes the whole input tree; returns the paths and the analysis settings.
t_world <- function() {
  t <- normalizePath(tempfile("ttana"), mustWork = FALSE); dir.create(t); t <- normalizePath(t)
  w <- file.path(t, "work"); runs <- file.path(t, "runs")
  roots <- c(main = file.path(w, "neon", "frozen_2021"), ql2 = file.path(w, "neon", "frozen_2021_ql2"))
  for (p in names(roots)) { dir.create(roots[[p]], recursive = TRUE); writeLines(p, file.path(roots[[p]], "clip_manifest.csv")) }
  jobs <- list(chm_vwf_unsmoothed = c(main = "paper_runs_nosmooth", ql2 = "paper_runs_nosmooth_ql2"),
               chm_vwf = c(main = "paper_runs", ql2 = "paper_runs_ql2"), multichm = c(main = "paper_runs", ql2 = "paper_runs_ql2"),
               lidartree = c(main = "lidartree_runs/lidartree", ql2 = "lidartree_runs/lidartree_ql2"))
  job_of <- function(arm, part) if (arm %in% TT_CONFIGS$arm) file.path(runs, TA_JOBS[[part]]) else file.path(w, jobs[[arm]][[part]])
  file_of <- function(arm) if (arm %in% TT_CONFIGS$arm) "treetops_results.csv" else if (arm == "lidartree")
    "lidartree_results.csv" else "lidrplugins_results.csv"
  rows <- list()
  for (arm in TA_ARMS) for (r in names(T_PART)) for (i in seq_len(nrow(T_PLOTS))) {
    if (arm %in% TT_CONFIGS$arm && t_failed(i, r)) next
    p <- T_PART[[r]]; j <- job_of(arm, p); nd <- file.path(j, "neon", T_PLOTS$site[i])
    dd <- file.path(nd, T_DIR[[arm]])
    if (!file.exists(file.path(dd, FROZEN_STAMP))) frozen_stamp(dd, roots[[p]])
    persist_detections(dd, T_PLOTS$plot[i], r, t_tops(arm, i, r))
    if (arm == TT_PRIMARY) {
      cd <- file.path(nd, TT_CELLS_DIR)
      if (!file.exists(file.path(cd, FROZEN_STAMP))) frozen_stamp(cd, roots[[p]])
      md <- tt_cell_dir(nd, T_PLOTS$plot[i], r); dir.create(md, recursive = TRUE)
      saveRDS(list(markers = t_markers(i, r), crs = T_CRS), file.path(md, "markers.rds"))
      ras <- terra::rast(nrows = 4, ncols = 4, xmin = 0, xmax = 2, ymin = 0, ymax = 2, crs = "EPSG:32610")
      terra::values(ras) <- c(NA, seq_len(15) + i)
      tt_write_chm(ras, file.path(md, "chm.tif"))
    }
    rows[[length(rows) + 1]] <- cbind(t_row(arm, i, r), .job = j, .file = file_of(arm), .arm = arm, stringsAsFactors = FALSE)
  }
  rows <- as.data.frame(data.table::rbindlist(rows, fill = TRUE))
  tt_only <- c("n_markers", "secs", "peak_mb", "note", "source_sha256")
  for (j in unique(rows$.job)) for (s in T_SITES) {
    nd <- file.path(j, "neon", s); dir.create(nd, recursive = TRUE, showWarnings = FALSE)
    x <- rows[rows$.job == j & rows$site == s, ]
    for (f in unique(x$.file)) {
      z <- x[x$.file == f & !duplicated(paste(x$detector, x$plot, x$rung)), ]
      drop <- c(".job", ".file", ".arm", if (f != "treetops_results.csv") tt_only)
      write.csv(z[setdiff(names(z), drop)], file.path(nd, f), row.names = FALSE)
    }
  }
  for (s in T_SITES) {
    pc <- T_PLOTS[T_PLOTS$site == s, ]
    dir.create(file.path(w, "paper_runs", "neon", s), recursive = TRUE, showWarnings = FALSE)
    write.csv(data.frame(plotID = pc$plot, plotType = pc$plotType, easting = pc$easting, northing = pc$northing),
              file.path(w, "paper_runs", "neon", s, "plot_centroids.csv"), row.names = FALSE)
  }
  # The trial's own tables: parity (the unsmoothed baseline's cells, one
  # detection more in one cell), failures, calls and missing cells.
  for (p in names(TA_JOBS)) for (s in T_SITES) {
    nd <- file.path(runs, TA_JOBS[[p]], "neon", s)
    lv <- names(T_PART)[T_PART == p]
    par <- rows[rows$.arm == "chm_vwf_unsmoothed" & rows$site == s & rows$rung %in% lv, ]
    par$detector <- "chm_vwf_unsmoothed"
    k <- par$plot == "SJER_001" & par$rung == lv[1]
    par$n_det[k] <- par$n_det[k] + 1; par$precision[k] <- par$TP[k] / par$n_det[k]
    write.csv(par[setdiff(names(par), c(".job", ".file", ".arm", tt_only))], file.path(nd, "treetops_parity.csv"),
              row.names = FALSE)
    pl <- T_PLOTS[T_PLOTS$site == s, ]
    fails <- data.frame(site = character(), plot = character(), rung = character(), detector = character(),
                        stage = character(), limit = character(), message = character())
    calls <- do.call(rbind, lapply(lv, function(r) data.frame(
      site = s, plot = pl$plot, plotType = pl$plotType, rung = r, status = "ok", limit = NA, secs = 60 + seq_len(nrow(pl)),
      process_secs = 63 + seq_len(nrow(pl)), peak_mb = 900 + 10 * seq_len(nrow(pl)), n_markers = 400,
      source_sha256 = TT_SOURCE_SHA256)))
    if (s == "WREF" && p == "main") {
      fails <- data.frame(site = s, plot = T_FAILED[["plot"]], rung = T_FAILED[["rung"]], detector = TT_CONFIGS$arm,
                          stage = "get_TREETOPS", limit = "time", message = "stopped at the time limit of 3600 s")
      k <- calls$plot == T_FAILED[["plot"]] & calls$rung == T_FAILED[["rung"]]
      calls$status[k] <- "failed:time"; calls$limit[k] <- "time"; calls$secs[k] <- NA; calls$process_secs[k] <- 3600
    }
    # Cell records (the time each was written: the main part in the run's
    # first part, five calls at a time, the QL2 part in its second, two) and
    # the job directory's cell list.
    for (k in seq_len(nrow(calls))) {
      cd <- tt_cell_dir(nd, calls$plot[k], calls$rung[k]); dir.create(cd, recursive = TRUE, showWarnings = FALSE)
      saveRDS(list(finished = if (p == "main") "2026-12-08T09:30:00+0400" else "2026-12-08T13:30:00+0400"),
              file.path(cd, "cell.rds"))
    }
    tsv <- file.path(runs, TA_JOBS[[p]], "treetops_cells.tsv")
    write.table(calls[c("site", "plot", "plotType", "rung")], tsv, sep = "\t", quote = FALSE, row.names = FALSE,
                col.names = !file.exists(tsv), append = file.exists(tsv))
    write.csv(fails, file.path(nd, "treetops_failures.csv"), row.names = FALSE)
    write.csv(calls, file.path(nd, "treetops_calls.csv"), row.names = FALSE)
    write.csv(data.frame(site = character(), plot = character(), rung = character()),
              file.path(nd, "treetops_missing.csv"), row.names = FALSE)
  }
  # Nulls and censused scores of every job directory, from its result rows.
  for (j in unique(rows$.job)) {
    x <- rows[rows$.job == j & !duplicated(paste(rows$.job, rows$detector, rows$plot, rows$rung)), ]
    dir.create(file.path(j, "sensitivity"), recursive = TRUE)
    for (tol in c(4, 2)) write.csv(t_null(x, tol), bs_null_file(j, tol), row.names = FALSE)
    dir.create(dirname(file.path(j, FW_CENSUS)), recursive = TRUE)
    write.csv(t_census(x), file.path(j, FW_CENSUS), row.names = FALSE)
  }
  write.csv(data.frame(start = c("2026-12-08T08:00:00+0400", "2026-12-08T12:00:00+0400"), parallel = c(5, 2)),
            file.path(runs, "run_parts.csv"), row.names = FALSE)
  A <- list(RUNS = runs, FROZEN_ROOT = roots[["main"]], FROZEN_ROOT_QL2 = roots[["ql2"]], OUT = file.path(t, "out"))
  list(t = t, w = w, runs = runs, roots = roots, A = A, job_of = job_of)
}
t_cfg <- function(world, ...) {
  A <- utils::modifyList(world$A, list(...))
  cfg <- ta_config(A, file.path(world$w, "paper_runs"))
  cfg$sites <- T_SITES
  cfg
}
quiet <- function(expr) { out <- NULL; invisible(capture.output(out <- expr)); out }

world <- t_world()
withr::defer(unlink(world$t, recursive = TRUE), teardown_env())
written <- quiet(ta_run(t_cfg(world), stems = t_stems_reader))
OUT <- world$A$OUT
rd <- function(name) {
  f <- file.path(OUT, paste0("treetops_", name, ".csv"))
  rung <- "rung" %in% names(read.csv(f, nrows = 1))
  read.csv(f, stringsAsFactors = FALSE, colClasses = if (rung) c(rung = "character") else NA)
}

test_that("the checks pass on consistent inputs and say what they left out", {
  chk <- read.csv(file.path(OUT, "treetops_checks.csv"), stringsAsFactors = FALSE)
  expect_true(all(chk$failed[chk$stops] == 0))
  expect_setequal(unique(chk$check), c("complete", "raster", "ql2_native", "root_stamp", "support", "nesting",
                                       "markers", "package", "replay"))
  expect_match(chk$detail[chk$check == "replay" & chk$part == "main"], "60 configuration-cells, 4 where the first")
  expect_match(chk$detail[chk$check == "ql2_native"], "native density is not run")
  expect_identical(chk$within_slack[chk$check == "raster" & chk$part == "main"], 1L)
  expect_match(chk$detail[chk$check == "support" & !chk$stops], "main::WREF::WREF_002::1")
  expect_false(file.exists(file.path(OUT, TA_INCOMPLETE)))
  expect_true(file.exists(file.path(OUT, "treetops_tables.md")))
})

test_that("scores pool summed counts on the cells every arm holds", {
  p <- rd("pooled")
  expect_identical(intersect(TA_ORDER, unique(p$rung)), TA_ORDER)
  for (r in c("4", "1")) for (a in c("treetops", "chm_vwf_unsmoothed")) {
    i <- seq_len(nrow(T_PLOTS)); if (r == "1") i <- i[!vapply(i, t_failed, NA, r = r)]
    x <- do.call(rbind, lapply(i, function(k) t_row(a, k, r)))
    rec <- sum(x$TP) / sum(x$n_ref); pre <- sum(x$TP) / sum(x$n_det)
    z <- p[p$scope == "five sites" & p$rung == r & p$arm == a, ]
    expect_equal(z$estimate[z$metric == "F1"], 2 * rec * pre / (rec + pre))
    expect_identical(z$n_plots[1], length(i))
    expect_identical(z$estimate[z$metric == "n_det"], sum(x$n_det) + 0)
  }
  k <- rd("contrasts")
  prim <- k$scope == "five sites" & k$arm == "treetops" & k$reference == "chm_vwf_unsmoothed" & k$metric == "F1"
  expect_true(all(k$reading[prim] %in% TA_READINGS))
  expect_true(all(is.na(k$reading[!prim]) | k$reading[!prim] == ""))
  expect_setequal(unique(paste(k$arm, k$reference)), paste(TA_PAIRS$arm, TA_PAIRS$reference))
  d <- k[k$scope == "five sites" & k$rung == "4" & k$arm == "treetops" & k$reference == "chm_vwf" & k$metric == "n_det", ]
  e <- p[p$scope == "five sites" & p$rung == "4" & p$metric == "n_det", ]
  expect_equal(d$estimate, e$estimate[e$arm == "treetops"] - e$estimate[e$arm == "chm_vwf"])
  adj <- rd("primary_adjusted")
  expect_identical(adj$rung, TA_ORDER)
  expect_true(all(adj$comparisons == 5 & adj$adj_n_boot == 20000))
  expect_true(all(adj$adj_lower <= adj$lower + 1e-12 & adj$adj_upper >= adj$upper - 1e-12))
})

test_that("chance-corrected F1 and the other tables are written", {
  cc <- rd("corrected")
  z <- cc[cc$tol == 4 & cc$scope == "five sites" & cc$rung == "8" & cc$arm == "treetops", ]
  v <- setNames(z$estimate, z$metric)
  expect_equal(v[["F1_corrected"]], (v[["F1"]] - v[["null_F1"]]) / (1 - v[["null_F1"]]))
  expect_setequal(unique(cc$tol), c(4, 2))
  expect_true(all(c("recall", "null_recall", "recall_above_null") %in% rd("null_recall")$metric))
  ce <- rd("census")
  expect_true(all(ce$n_plots[ce$scope == "five sites"] == 3))
  expect_true(all(ce$n_plots[ce$scope == "Washington"] == 1))
  h <- rd("heights")
  z <- h[h$scope == "five sites" & h$rung == "8" & h$arm == "treetops", ]
  expect_identical(z$n_core, z$n_det)
  calls <- rd("calls")
  expect_identical(calls$time_limit[calls$by == "all"], 1L)
  expect_identical(calls$cells[calls$by == "all"], 20L)
  expect_identical(calls$cells[calls$by == "calls in parallel"], c(4L, 16L))
  expect_identical(calls$value[calls$by == "calls in parallel"], c("2", "5"))
  expect_identical(calls$time_limit[calls$by == "calls in parallel"], c(0L, 1L))
  st <- rd("strata")
  expect_setequal(unique(st$stratum), TA_STRATA)
  expect_identical(nrow(rd("failures_all")), 4L)
  md <- readLines(file.path(OUT, "treetops_tables.md"))
  expect_true(any(grepl("^## Primary comparison", md)))
  expect_true(any(grepl("^\\| 3.2 \\| TREETOPS \\|", md)))
})

test_that("the defects of Amendment 2 are counted and the repaired filter is pooled beside the declared one", {
  df <- rd("defects")
  z <- df[df$rung == "2", ]
  expect_identical(z$defect1_cells, rep(1L, 4)); expect_identical(z$defect2_cells, rep(1L, 4))
  expect_identical(z$repaired_differs_cells, rep(1L, 4))
  expect_true(all(df$defect1_cells[df$rung != "2"] == 0 & df$repaired_differs_cells[df$rung != "2"] == 0))
  re <- rd("repaired"); rc <- rd("repaired_contrasts")
  p <- rd("pooled")
  for (r in c("8", "2")) for (a in TT_CONFIGS$arm) {
    dec <- re[re$scope == "five sites" & re$rung == r & re$arm == a & re$filter == "declared" & re$metric == "F1", ]
    expect_equal(dec$estimate, p$estimate[p$scope == "five sites" & p$rung == r & p$arm == a & p$metric == "F1"])
    k <- rc[rc$scope == "five sites" & rc$rung == r & rc$arm == a & rc$metric == "n_det", ]
    # The single marker of the defect cell lies in the core: one detection more.
    expect_equal(k$estimate, if (r == "2") 1 else 0)
  }
  # In the defect cell the repaired filter's top is scored against the stems.
  st <- t_stems(3); top <- t_markers(3, "2")
  sc <- score_plot(st, data.frame(x = top$x, y = top$y, z = top$Z), tol_xy = 4, core_cx = 5000, core_cy = 6000,
                   core_half = 10)
  x <- rd("repaired")
  z <- x[x$scope == "Washington" & x$rung == "2" & x$arm == "treetops" & x$metric == "recall", ]
  w <- do.call(rbind, lapply(3:4, function(k) t_row("treetops", k, "2")))
  expect_equal(z$estimate[z$filter == "repaired"], (sum(w$TP) + sc$TP - w$TP[1]) / sum(w$n_ref))
  md <- readLines(file.path(OUT, "treetops_tables.md"))
  expect_true(any(grepl("^## The repaired filter", md)))
})

test_that("the repeat compares a second run cell by cell, on the sites it lists", {
  rep_dir <- file.path(world$t, "runs_repeat")
  dir.create(rep_dir)
  file.copy(list.files(world$runs, full.names = TRUE), rep_dir, recursive = TRUE)
  # The repeat covers SJER only, and one of its cells keeps another top.
  for (p in names(TA_JOBS)) {
    f <- file.path(rep_dir, TA_JOBS[[p]], "treetops_cells.tsv")
    z <- read.delim(f, colClasses = "character"); write.table(z[z$site == "SJER", ], f, sep = "\t", quote = FALSE,
                                                             row.names = FALSE)
  }
  # One raster value of SJER_002 at 8 points/m² moves by 0.75 m in the repeat.
  rf <- file.path(tt_cell_dir(file.path(rep_dir, "treetops", "neon", "SJER"), "SJER_002", "8"), "chm.tif")
  ras <- tt_read_chm(rf); v <- terra::values(ras, mat = FALSE); v[5] <- v[5] + 0.75; terra::values(ras) <- v
  unlink(rf); tt_write_chm(ras, rf)
  ddir <- file.path(rep_dir, "treetops", "neon", "SJER", "treetops_d15_detections")
  d <- read.csv(frozen_detections_file(ddir, "SJER_001", "4")); d$x[1] <- d$x[1] + 0.5
  persist_detections(ddir, "SJER_001", "4", d)
  out2 <- file.path(world$t, "out_repeat")
  quiet(ta_run(t_cfg(world, REPEAT = rep_dir, OUT = out2), stems = t_stems_reader))
  x <- read.csv(file.path(out2, "treetops_repeat.csv"), stringsAsFactors = FALSE, colClasses = c(rung = "character"))
  expect_identical(unique(x$sites), "SJER")
  tops <- x[x$what == "tops", ]
  expect_identical(nrow(tops), 20L)
  expect_true(all(tops$cells == 2 & tops$cells_one_run == 0))
  odd <- tops$arm == "treetops_d15" & tops$rung == "4"
  expect_identical(tops$identical_cells[odd], 1L)
  expect_true(all(tops$identical_cells[!odd] == 2))
  expect_true(all(tops$equal_count_cells == 2))
  expect_true(all(tops$F1_difference == 0))
  mk <- x[x$what == "markers", ]
  expect_identical(nrow(mk), 5L)
  expect_true(all(mk$identical_cells == mk$cells & mk$cells == 2))
  expect_identical(x$cells[x$what == "failed cells of the repeat"], 0L)
  cells <- read.csv(file.path(out2, "treetops_repeat_cells.csv"), stringsAsFactors = FALSE,
                    colClasses = c(rung = "character"))
  expect_identical(nrow(cells), 40L)
  expect_identical(cells$plot[!cells$identical_tops], "SJER_001")
  ra <- read.csv(file.path(out2, "treetops_repeat_rasters.csv"), stringsAsFactors = FALSE,
                 colClasses = c(rung = "character"))
  expect_identical(nrow(ra), 10L)
  expect_identical(sum(!ra$raster_identical), 1L)
  z <- ra[!ra$raster_identical, ]
  expect_identical(c(z$plot, z$rung), c("SJER_002", "8"))
  expect_identical(z$raster_cells_differing, 1L)
  expect_equal(z$raster_max_abs_diff_m, 0.75)
  expect_true(all(ra$raster_cells_differing[ra$raster_identical] == 0 & ra$raster_max_abs_diff_m[ra$raster_identical] == 0))
  expect_true(all(ra$markers_identical))
  md <- readLines(file.path(out2, "treetops_tables.md"))
  expect_true(any(grepl("^## Repeat: the rasters \\(added after the first score\\)", md)))
  expect_error(ta_config(utils::modifyList(world$A, list(REPEAT = world$runs)), file.path(world$w, "paper_runs")),
               "REPEAT must name another directory")
})

# Runs the analysis on a copy of the world changed by `edit`; returns the error.
broken <- function(edit) {
  w2 <- t_world(); on.exit(unlink(w2$t, recursive = TRUE))
  edit(w2)
  tryCatch({ quiet(ta_run(t_cfg(w2), stems = t_stems_reader)); NULL }, error = function(e) conditionMessage(e))
}

test_that("each check stops the analysis when it fails", {
  nd <- function(w2, arm, part, site) file.path(w2$job_of(arm, part), "neon", site)
  # nesting: a top of treetops that is not a top of treetops_d25.
  msg <- broken(function(w2) persist_detections(file.path(nd(w2, "treetops", "main", "SJER"), "treetops_detections"),
                                                "SJER_001", "4", data.frame(x = 1000.5, y = 2000.5, z = 7)))
  expect_match(msg, "nesting main treetops configurations")
  # package: another source in one result row.
  msg <- broken(function(w2) {
    f <- file.path(nd(w2, "treetops", "ql2", "WREF"), "treetops_results.csv")
    x <- read.csv(f, stringsAsFactors = FALSE); x$source_sha256[1] <- "abc"; write.csv(x, f, row.names = FALSE)
  })
  expect_match(msg, "package ql2")
  # raster: the parity tops' true positives differ from the unsmoothed baseline's.
  msg <- broken(function(w2) {
    f <- file.path(w2$runs, "treetops", "neon", "SJER", "treetops_parity.csv")
    x <- read.csv(f, stringsAsFactors = FALSE); x$TP[2] <- x$TP[2] + 2; write.csv(x, f, row.names = FALSE)
  })
  expect_match(msg, "raster main")
  # support: a comparator lacks a cell.
  msg <- broken(function(w2) {
    f <- file.path(w2$w, "paper_runs", "neon", "WREF", "lidrplugins_results.csv")
    x <- read.csv(f, stringsAsFactors = FALSE)
    write.csv(x[!(x$detector == "multichm" & x$plot == "WREF_001" & x$rung == 4), ], f, row.names = FALSE)
  })
  expect_match(msg, "support main multichm")
  # complete: a listed cell without a record.
  msg <- broken(function(w2) write.csv(data.frame(site = "SJER", plot = "SJER_002", rung = "2"),
                                       file.path(w2$runs, "treetops", "neon", "SJER", "treetops_missing.csv"),
                                       row.names = FALSE))
  expect_match(msg, "complete both")
  # root_stamp: a detection directory made on another root.
  msg <- broken(function(w2) writeLines("other", file.path(nd(w2, "lidartree", "main", "WREF"), "lidartree_detections",
                                                           FROZEN_STAMP)))
  expect_match(msg, "root_stamp main lidartree")
  # replay: the declared tops of one configuration are not the package's
  # steps on the stored markers (one top of treetops_d15 removed, nesting kept).
  msg <- broken(function(w2) {
    dd <- function(a) file.path(nd(w2, a, "main", "SJER"), paste0(a, "_detections"))
    d15 <- read.csv(frozen_detections_file(dd("treetops_d15"), "SJER_001", "8"))
    d25 <- read.csv(frozen_detections_file(dd("treetops_d25"), "SJER_001", "8"))
    keep <- tt_apex_key(d15) %in% tt_apex_key(d25)
    expect_true(any(!keep))
    persist_detections(dd("treetops_d15"), "SJER_001", "8", d15[keep | seq_along(keep) != which(!keep)[1], ])
  })
  expect_match(msg, "replay main treetops configurations")
  expect_false(grepl("nesting", msg))
  # markers: a scored cell without its stored markers.
  msg <- broken(function(w2) unlink(file.path(tt_cell_dir(nd(w2, "treetops", "main", "SJER"), "SJER_002", "8"),
                                              "markers.rds")))
  expect_match(msg, "markers main")
})

test_that("OUT may not lie in a directory the analysis reads", {
  expect_error(ta_run(t_cfg(world, OUT = file.path(world$runs, "treetops", "x"))), "OUT must lie outside")
  expect_error(ta_config(list(OUT = "x"), "d"), "RUNS=")
  expect_error(ta_config(list(RUNS = "r", BOGUS = 1), "d"), "Unknown argument")
})
