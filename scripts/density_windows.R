#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("master_tables_lib.R"))
source(.find("density_routing_lib.R"))
source(.find("density_windows_lib.R")); source(.find("out_guard_lib.R"))

# Density windows: SegmentAnyTree near the QL2 floor, and what running one
# detector at every density costs. Post hoc; no detector is re-run. Each cell
# (one plot at one density level) is placed by the first-return density
# measured in its plot core (the density routing's cell table) in the windows
# of DW_WINDOWS, lower edge included. Counts are the chance-agreement
# re-scores (observed, and each cell's mean over the random shifts) at the
# 4 m and 2 m match radii, summed over the cells of a window, of a window at
# one level, or of a level, on the master tables' plot resamples (1,000
# draws, seed 20261002, plots resampled within site), drawn once over the 106
# plots; a window or a region takes the resampled plots it holds. It gives
#  (a) SegmentAnyTree's F1 and its paired F1 difference to ForestFormer3D,
#      TreeisoNet, multichm, CHM-VWF without smoothing and CHM-VWF in every
#      window: five sites and each region at 4 m, five sites at 2 m;
#  (b) the same in every window split by density level;
#  (c) Washington below 2 pulses/m²: multichm minus SegmentAnyTree in
#      observed, excess (F1 - null F1) and corrected F1, below 1, 1 to 2 and
#      below 2;
#  (d) at every level, each detector's shortfall from the best of the eight
#      run at every density, with the best chosen once and again in every
#      draw, and the share of draws in which each is the best; and
#      ForestFormer3D's second run against SegmentAnyTree.
# It stops unless it reproduces, to 1e-9: the master tables' F1 of the eight
# detectors at every level in each scope (Table 4 of the manuscript, also
# checked against its printed values); the chance-agreement re-scores of all
# nine detectors at both radii; the density routing's Washington band-C gain
# (its report's native-only choice by band, also against the printed values)
# and its band sizes; and the repeat study's scores of the second run.
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/density_windows.R [OUT=<dir>]
# Reads the job directory's sensitivity/, density_routing/ and
# master_tables/, and next to it paper_runs_ql2 (the QL2 level),
# paper_runs_nosmooth and paper_runs_nosmooth_ql2 (CHM-VWF without
# smoothing), each's sensitivity/null{,_tol2}_{cells,pooled}.csv, and
# paper_runs_repeat1 (neon/<SITE>/forestformer3d_results.csv and
# neon/learned_repeats/). Writes checks.txt, windows.csv, window_scores.csv,
# washington_switch.csv, fixed_choice.csv, second_run.csv and tables.md to
# OUT (default <job dir>/../paper_runs_checks/density_windows), which must
# lie outside every input directory.

DW_GPU <- DR_CANDIDATES$gpu            # the eight detectors run at every density
DW_SAT <- "segmentanytree"
DW_NOSMOOTH <- "chm_vwf_unsmoothed"
DW_RUN2 <- "forestformer3d_run2"
DW_VERSUS <- c("forestformer3d", "treeisonet", "multichm", DW_NOSMOOTH, "chm_vwf")
DW_LEVELS <- c("native", "8", "4", "3.2", "2", "1")
DW_SCOPES <- c(list(`five sites` = unlist(MT_REGIONS, use.names = FALSE)), MT_REGIONS)
DW_NAMES <- c(forestformer3d = "ForestFormer3D", segmentanytree = "SegmentAnyTree",
              treeisonet = "TreeisoNet", multichm = "`multichm`", chm_vwf = "CHM-VWF",
              chm_vwf_unsmoothed = "CHM-VWF without smoothing", ams3d = "AMS3D",
              ptrees = "`ptrees`", lmfauto = "`lmfauto`",
              forestformer3d_run2 = "ForestFormer3D, second run")
# Table 4 of the manuscript as printed: F1 at the six levels and the interval
# at the QL2 level (3.2 points/m²).
TABLE4 <- read.table(header = TRUE, check.names = FALSE, stringsAsFactors = FALSE, text = "
detector        native 8     4     3.2   2     1     lower upper
forestformer3d  0.498  0.487 0.457 0.452 0.438 0.421 0.431 0.473
segmentanytree  0.495  0.487 0.469 0.449 0.376 0.128 0.426 0.471
treeisonet      0.446  0.452 0.453 0.449 0.444 0.440 0.422 0.473
multichm        0.456  0.451 0.441 0.449 0.440 0.434 0.431 0.469
chm_vwf         0.450  0.395 0.396 0.392 0.383 0.374 0.365 0.416
ams3d           0.240  0.313 0.389 0.412 0.459 0.437 0.388 0.437
ptrees          0.331  0.444 0.414 0.405 0.360 0.271 0.383 0.427
lmfauto         0.386  0.340 0.284 0.273 0.262 0.269 0.243 0.309")
# The density-routing report's native-only choice by band, as printed:
# Washington below 2 pulses/m², multichm (the route) minus SegmentAnyTree (the
# native-only choice) in F1 and corrected F1.
ROUTE_GAIN <- c(0.080, 0.058, 0.103, 0.012, -0.006, 0.031)

run_main <- function() {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  if (length(setdiff(names(A), "OUT")))
    stop("Unknown arguments: ", paste(setdiff(names(A), "OUT"), collapse = ", "))
  d <- .job_dir(FALSE)
  JOB <- c(main = d, setNames(file.path(dirname(d), paste0("paper_runs_", c(
    "ql2", "nosmooth", "nosmooth_ql2", "repeat1"))), c("ql2", "nosmooth", "nosmooth_ql2", "repeat1")))
  if (!all(dir.exists(JOB))) stop("Missing job directories: ", paste(JOB[!dir.exists(JOB)], collapse = ", "))
  OUT <- if (is.null(A[["OUT"]])) file.path(dirname(d), "paper_runs_checks", "density_windows") else A[["OUT"]]
  stop_if_inside(OUT, JOB)
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

  ## ---- inputs ----------------------------------------------------------------------
  # One file of the four parts; the unsmoothed runs' CHM-VWF is relabelled.
  read_all <- function(file, cols) do.call(rbind, lapply(names(JOB)[1:4], function(p) {
    x <- read.csv(file.path(JOB[[p]], "sensitivity", file), stringsAsFactors = FALSE,
                  colClasses = c(rung = "character"))
    names(x)[names(x) == "rung"] <- "level"
    if (startsWith(p, "nosmooth")) {
      x <- x[x$detector == "chm_vwf", , drop = FALSE]
      x$detector <- rep(DW_NOSMOOTH, nrow(x))
    } else x <- x[x$detector %in% DW_GPU, , drop = FALSE]
    x[cols]
  }))
  dens <- read.csv(file.path(d, "density_routing", "routing_cells.csv"), stringsAsFactors = FALSE,
                   colClasses = c(level = "character"))
  plots <- sort(unique(paste(dens$site, dens$plot, sep = "::")))
  if (!setequal(dens$level, DW_LEVELS) || nrow(dens) != length(plots) * length(DW_LEVELS))
    stop("The routing's cell table must hold every plot at every level once")
  cell_key <- paste(dens$site, dens$plot, dens$level)
  cells <- lapply(c(`4` = "null_cells.csv", `2` = "null_tol2_cells.csv"), function(f) {
    x <- read_all(f, c("variant", "site", "plot", "level", "detector", DR_COUNTS))
    g <- expand.grid(v = c("baseline", "null"), k = cell_key, a = c(DW_GPU, DW_NOSMOOTH),
                     stringsAsFactors = FALSE)
    have <- paste(x$variant, x$site, x$plot, x$level, x$detector)
    if (anyDuplicated(have) || !setequal(have, paste(g$v, g$k, g$a)))
      stop(f, " does not hold every detector and variant at every cell of the routing's table")
    if (any(tapply(x$n_ref, paste(x$site, x$plot), function(v) length(unique(v))) != 1))
      stop(f, ": a plot's reference differs between detectors, variants or levels")
    x
  })
  c4 <- cells[["4"]]
  cell <- dw_join_density(unique(c4[c4$variant == "baseline" & c4$detector == DW_SAT,
                                    c("site", "plot", "level", "n_ref")]), dens)
  sl <- dw_slices(cell)

  # ForestFormer3D's second run, at native density and 1 point/m².
  rep <- do.call(rbind, lapply(DW_SCOPES[[1]], function(s) read.csv(file.path(
    JOB[["repeat1"]], "neon", s, "forestformer3d_results.csv"), stringsAsFactors = FALSE,
    colClasses = c(rung = "character"))))
  names(rep)[names(rep) == "rung"] <- "level"
  rep <- rep[rep$level %in% c("native", "1"), , drop = FALSE]
  rep$tp_core[rep$n_det == 0] <- 0
  first <- c4[c4$variant == "baseline" & c4$detector == "forestformer3d" & c4$level %in% c("native", "1"), ]
  k <- function(x) paste(x$site, x$plot, x$level)
  if (anyDuplicated(k(rep)) || !setequal(k(rep), k(first)) ||
      any(rep$n_ref != first$n_ref[match(k(rep), k(first))]))
    stop("The second run does not cover the first run's cells with the same reference")
  rep <- data.frame(variant = "baseline", rep[c("site", "plot", "level")], detector = DW_RUN2,
                    rep[DR_COUNTS], slice = paste("level", rep$level), stringsAsFactors = FALSE)

  ## ---- scores ------------------------------------------------------------------------
  key <- c("site", "plot", "level")
  rows <- lapply(cells, function(x) merge(x, sl[c(key, "slice")], by = key))
  rows[["4"]] <- rbind(rows[["4"]], rep[names(rows[["4"]])])
  W <- mt_plot_weights(sub("::.*$", "", plots), sub("^[^:]*::", "", plots))
  S4 <- lapply(DW_SCOPES, function(s) dw_score(rows[["4"]], W, s))
  S2 <- dw_score(rows[["2"]], W, DW_SCOPES[[1]])
  desc <- do.call(rbind, lapply(names(DW_SCOPES), function(sc)
    cbind(scope = sc, dw_describe(sl[sl$site %in% DW_SCOPES[[sc]], ], DW_LEVELS))))
  desc <- merge(unique(sl[c("slice", "slice_window", "slice_level")]), desc, by = "slice")

  ## ---- parity --------------------------------------------------------------------------
  report <- character(); ok <- TRUE
  check <- function(what, diff, n, tol = 1e-9) {
    pass <- length(diff) == n && n > 0 && !anyNA(diff) && max(diff) <= tol
    report <<- c(report, sprintf("%s: %d of %d values, largest difference %s (tolerance %g): %s", what,
                           length(diff), n, if (length(diff) && !anyNA(diff)) sprintf("%.1e", max(diff))
                           else "NA", tol, if (pass) "ok" else "FAILED"))
    ok <<- ok && pass
  }
  gap <- function(ref, f) unlist(lapply(seq_len(nrow(ref)), function(i) {
    h <- f(ref[i, ])
    abs(c(h$estimate - ref$estimate[i], h$lower - ref$lower[i], h$upper - ref$upper[i]))
  }))
  ml <- read.csv(file.path(d, "master_tables", "master_long.csv"), stringsAsFactors = FALSE,
                 colClasses = c(rung = "character"))
  ml <- ml[ml$table == "nominal box" & ml$population == "adopted" & ml$metric == "F1" &
             ml$status == "included" & ml$scope %in% names(DW_SCOPES) & ml$detector %in% DW_GPU, ]
  check("Master tables (Table 4): F1 of the eight detectors at six levels in three scopes",
        gap(ml, function(r) dw_estimate(S4[[r$scope]], r$detector, paste("level", r$rung))),
        3 * 8 * 6 * 3)
  t4 <- TABLE4[match(DW_GPU, TABLE4$detector), ]
  f4 <- sapply(DW_LEVELS, function(l) sapply(DW_GPU, function(a) dw_metric(S4[[1]], a, paste("level", l))$e))
  q4 <- do.call(rbind, lapply(DW_GPU, function(a) dw_estimate(S4[[1]], a, "level 3.2")))
  check("Table 4 as printed: F1 at six levels and the QL2 level's interval",
        abs(c(f4 - as.matrix(t4[DW_LEVELS]), q4$lower - t4$lower, q4$upper - t4$upper)), 64, 5e-4 + 1e-12)
  for (r in c("4", "2")) {
    np <- read_all(sprintf("null%s_pooled.csv", if (r == "2") "_tol2" else ""),
                   c("scope", "variant", "detector", "level", "metric", "estimate", "lower", "upper"))
    np <- np[np$metric == "F1" & np$scope %in% if (r == "4") names(DW_SCOPES) else "five sites", ]
    check(sprintf("Chance-agreement re-scores at %s m: F1 and null F1 of nine detectors at six levels", r),
          gap(np, function(x) dw_estimate(if (r == "4") S4[[x$scope]] else S2, x$detector,
                                          paste("level", x$level), if (x$variant == "null") "F1_null" else "F1")),
          3 * 9 * 6 * 2 * if (r == "4") 3 else 1)
  }
  wa <- function(m) dw_estimate(S4$Washington, "multichm", "0-2", m, DW_SAT)
  rc <- read.csv(file.path(d, "density_routing", "routing_contrasts.csv"), stringsAsFactors = FALSE)
  rc <- rc[rc$scope == "Washington" & rc$slice == "C" & rc$policy == "gpu_route" & rc$versus == DW_SAT, ]
  check("Density routing: Washington below 2, multichm minus SegmentAnyTree",
        gap(rc, function(x) wa(x$metric)), 6)
  g <- rbind(wa("F1"), wa("F1_corrected"))
  check("The same gain as printed", abs(c(t(as.matrix(g[c("estimate", "lower", "upper")]))) - ROUTE_GAIN),
        6, 5e-4 + 1e-12)
  rb <- read.csv(file.path(d, "density_routing", "routing_bands.csv"), stringsAsFactors = FALSE)
  rb <- rb[rb$band %in% c("A", "C") & rb$scope %in% names(DW_SCOPES), ]
  check("Density routing bands A and C (windows 8-Inf and 0-2): cells, plots, stems",
        unlist(lapply(seq_len(nrow(rb)), function(i) {
          x <- desc[desc$scope == rb$scope[i] & desc$slice == c(A = "8-Inf", C = "0-2")[[rb$band[i]]], ]
          abs(unlist(x[c("cells", "plots", "stems")]) - unlist(rb[i, c("cells", "plots", "stems")]))
        })), 18, 0)
  lrd <- file.path(JOB[["repeat1"]], "neon", "learned_repeats")
  rp <- read.csv(file.path(lrd, "repeats.csv"), stringsAsFactors = FALSE, colClasses = c(rung = "character"))
  rp <- rp[rp$arm == "forestformer3d" & rp$run == "repeat1", ]
  rr <- unique(read.csv(file.path(lrd, "repeat_contrasts.csv"), stringsAsFactors = FALSE))
  rr <- rr[rr$focus == "forestformer3d" & rr$run == "repeat1" & rr$kind == "contrast" &
             rr$scope == "five sites" & rr$from == "segmentanytree|native" & rr$metric == "F1", ]
  check("Learned repeats: second run's F1 at two levels and its native difference to SegmentAnyTree",
        c(abs(vapply(rp$rung, function(l) dw_metric(S4[[1]], DW_RUN2, paste("level", l))$e, 1) - rp$F1),
          gap(rr, function(x) dw_estimate(S4[[1]], DW_RUN2, "level native", "F1", DW_SAT))), 5)
  writeLines(report, file.path(OUT, "checks.txt"))
  cat(report, sep = "\n")
  if (!ok) stop("The parity checks failed; see ", file.path(OUT, "checks.txt"))

  ## ---- outputs ---------------------------------------------------------------------------
  write.csv(desc[order(match(desc$scope, names(DW_SCOPES)), desc$slice), ],
            file.path(OUT, "windows.csv"), row.names = FALSE)
  win <- function(sc) desc$slice[desc$scope == sc & desc$slice_window != "all"]
  ws <- do.call(rbind, lapply(c(names(DW_SCOPES), "five sites, 2 m"), function(sc) {
    s <- if (sc == "five sites, 2 m") S2 else S4[[sc]]
    sc0 <- sub(", 2 m$", "", sc)
    do.call(rbind, lapply(win(sc0), function(k) do.call(rbind, lapply(c(NA, DW_VERSUS), function(v)
      cbind(data.frame(radius_m = if (sc == sc0) 4 else 2, scope = sc0, slice = k, detector = DW_SAT,
                       versus = v, metric = "F1", stringsAsFactors = FALSE),
            dw_estimate(s, DW_SAT, k, "F1", if (is.na(v)) NULL else v))))))
  }))
  write.csv(ws, file.path(OUT, "window_scores.csv"), row.names = FALSE)
  sw <- do.call(rbind, lapply(c("0-1", "1-2", "0-2"), function(k) do.call(rbind, lapply(
    c("F1", "F1_excess", "F1_corrected"), function(m) cbind(data.frame(
      scope = "Washington", slice = k, detector = "multichm", versus = DW_SAT, metric = m,
      stringsAsFactors = FALSE), dw_estimate(S4$Washington, "multichm", k, m, DW_SAT))))))
  write.csv(sw, file.path(OUT, "washington_switch.csv"), row.names = FALSE)
  alt <- c(setdiff(DW_GPU, "forestformer3d"), DW_RUN2)
  fc <- rbind(
    do.call(rbind, lapply(DW_LEVELS, function(l) cbind(run = "first", level = l, dw_shortfall(
      S4[[1]], c(DW_GPU, DW_NOSMOOTH), DW_GPU, paste("level", l))))),
    do.call(rbind, lapply(c("native", "1"), function(l) cbind(
      run = "ForestFormer3D second run", level = l, dw_shortfall(S4[[1]], alt, alt, paste("level", l))))))
  write.csv(fc, file.path(OUT, "fixed_choice.csv"), row.names = FALSE)
  sr <- do.call(rbind, lapply(c("native", "1"), function(l) do.call(rbind, lapply(
    c("forestformer3d", DW_RUN2), function(a) {
      f <- dw_estimate(S4[[1]], a, paste("level", l)); x <- dw_estimate(S4[[1]], a, paste("level", l), "F1", DW_SAT)
      data.frame(level = l, detector = a, F1 = f$estimate, F1_lower = f$lower, F1_upper = f$upper,
                 minus_segmentanytree = x$estimate, lower = x$lower, upper = x$upper)
    }))))
  write.csv(sr, file.path(OUT, "second_run.csv"), row.names = FALSE)
  writeLines(dw_tables(desc, ws, sw, fc, sr, dens), file.path(OUT, "tables.md"))
  cat("density windows ->", OUT, "\n")
}

# Markdown tables for the report, from the outputs above.
dw_tables <- function(desc, ws, sw, fc, sr, dens) {
  lab <- setNames(sprintf("%.1f", tapply(dens$core_frdens, dens$level, median)[DW_LEVELS]), DW_LEVELS)
  wl <- setNames(DW_WINDOWS$label, DW_WINDOWS$window)
  row <- function(v) paste0("| ", paste(v, collapse = " | "), " |")
  head <- function(v) c(row(v), row(rep("---", length(v))))
  sg <- function(v) gsub("-", "−", sprintf("%+.3f", v), fixed = TRUE)
  ci <- function(x, signed = TRUE) dr_fmt(x$estimate, x$lower, x$upper, signed)
  slab <- function(x) ifelse(x$slice_level == "all", wl[x$slice_window],
                             paste0(wl[x$slice_window], ", level ", lab[x$slice_level]))
  leads <- function(title, radius, scopes, slices) {
    out <- c(paste("###", title), "", head(c("Scope", "Window", "Cells", "Median pulses/m²",
      "Median points/m²", "SegmentAnyTree F1", paste("minus", DW_NAMES[DW_VERSUS]))))
    for (sc in scopes) for (k in slices) {
      x <- desc[desc$scope == sc & desc$slice == k, ]
      if (!nrow(x)) next
      y <- ws[ws$radius_m == radius & ws$scope == sc & ws$slice == k, ]
      out <- c(out, row(c(sc, slab(x), x$cells, sprintf("%.2f", x$frdens_median),
        sprintf("%.2f", x$pdens_median), ci(y[is.na(y$versus), ], FALSE),
        ci(y[match(DW_VERSUS, y$versus), ]))))
    }
    c(out, "")
  }
  main <- DW_WINDOWS$window
  inner <- c("1-1.25", "1.25-1.5", "1.5-2", "1-2")
  md <- c("### Windows, five sites", "", head(c("Window", "Cells", "Plots", "Stems",
    "Median pulses/m²", "Median points/m²", paste("Cells at", lab))))
  for (k in main) {
    x <- desc[desc$scope == "five sites" & desc$slice == k, ]
    if (nrow(x)) md <- c(md, row(c(wl[[k]], x$cells, x$plots, format(x$stems, big.mark = ","),
      sprintf("%.2f", x$frdens_median), sprintf("%.2f", x$pdens_median),
      unlist(x[paste0("cells_", DW_LEVELS)]))))
  }
  md <- c(md, "", leads("SegmentAnyTree by window, 4 m", 4, names(DW_SCOPES), main),
          leads("SegmentAnyTree by window, 2 m", 2, "five sites", main),
          leads("SegmentAnyTree by window and level, 4 m", 4, names(DW_SCOPES),
                as.vector(t(outer(inner, paste("@", DW_LEVELS), paste)))))
  md <- c(md, "### Washington, multichm minus SegmentAnyTree, 4 m", "",
          head(c("Window", "Cells", "F1", "Excess F1", "Corrected F1")))
  for (k in unique(sw$slice)) {
    x <- sw[sw$slice == k, ]
    md <- c(md, row(c(wl[[k]], desc$cells[desc$scope == "Washington" & desc$slice == k],
                      ci(x[match(c("F1", "F1_excess", "F1_corrected"), x$metric), ]))))
  }
  f1 <- fc[fc$run == "first", ]
  md <- c(md, "", "### Shortfall from the best of the eight at each level, five sites, 4 m", "",
          head(c("Detector", lab, "Largest", "Mean over the thinned levels", "Best at native density")),
          row(c("Best of the eight", sapply(DW_LEVELS, function(l) {
            x <- f1[f1$level == l, ][1, ]
            sprintf("%s %.3f", DW_NAMES[[x$best]], x$F1 + x$shortfall)
          }), "", "", "")))
  for (a in unique(f1$detector)) {
    x <- f1[f1$detector == a, ][match(DW_LEVELS, f1$level[f1$detector == a]), ]
    md <- c(md, row(c(DW_NAMES[[a]], sprintf("%.3f", x$shortfall), sprintf("%.3f", max(x$shortfall)),
      sprintf("%.3f", mean(x$shortfall[-1])),
      if (is.na(x$share_best[1])) "—" else sprintf("%.0f%%", 100 * x$share_best[1]))))
  }
  md <- c(md, "", "### ForestFormer3D's shortfall with the best chosen in every resample", "",
          head(c("Level", "Best", "ForestFormer3D F1", "Shortfall", "ForestFormer3D best")))
  for (l in DW_LEVELS) {
    x <- f1[f1$level == l & f1$detector == "forestformer3d", ]
    md <- c(md, row(c(lab[[l]], DW_NAMES[[x$best]], sprintf("%.3f", x$F1),
      sprintf("%.3f [%.3f, %.3f]", x$shortfall, x$shortfall_lower, x$shortfall_upper),
      sprintf("%.0f%%", 100 * x$share_best))))
  }
  md <- c(md, "", "### ForestFormer3D's two runs against SegmentAnyTree, five sites, 4 m", "",
          head(c("Level", "Run", "ForestFormer3D F1", "SegmentAnyTree F1", "Difference",
                 "ForestFormer3D best")))
  for (i in seq_len(nrow(sr))) {
    two <- sr$detector[i] == DW_RUN2
    sh <- fc[fc$run == (if (two) "ForestFormer3D second run" else "first") & fc$level == sr$level[i] &
               fc$detector == sr$detector[i], "share_best"]
    sat <- f1$F1[f1$level == sr$level[i] & f1$detector == DW_SAT]
    md <- c(md, row(c(lab[[sr$level[i]]], if (two) "second" else "first", sprintf("%.4f", sr$F1[i]),
      sprintf("%.4f", sat), dr_fmt(sr$minus_segmentanytree[i], sr$lower[i], sr$upper[i], TRUE),
      sprintf("%.0f%%", 100 * sh))))
  }
  md
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
