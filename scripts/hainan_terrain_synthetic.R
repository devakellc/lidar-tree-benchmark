#!/usr/bin/env Rscript
.bs_ofile <- tryCatch(sys.frame(1)$ofile, error = function(e) NULL)
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (!is.null(.bs_ofile) && length(.bs_ofile) && nzchar(.bs_ofile))
    file.path(dirname(.bs_ofile), "bootstrap.R"),
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])),
                                  "bootstrap.R"),
  file.path("scripts", "bootstrap.R"),
  file.path("..", "..", "scripts", "bootstrap.R"),
  file.path(getwd(), "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found", call. = FALSE)
source(bs[1]); rm(bs, .bs_ofile, .bs_file)

# Evidence for the second ground run of the Hainan terrain test
# (docs/hainan-mask-audit-protocol.md, Amendment 2, item 3 and its correction),
# on synthetic terrain only: no plot of the release is read.
#
# MODE=evaluate builds nine synthetic plots of 100 m x 100 m (slopes of 11,
# 31 and 45 degrees; ground returns everywhere, or only in gaps covering about
# 10% or 30% of the area under a canopy over an understorey 1 to 3 m high),
# runs the declared first ground run and every candidate second run of
# HAINAN_GROUND_RUNS, and writes OUT/terrain_synthetic.csv: per case and
# candidate, the distance between the two terrains, each terrain's distance
# from the truth, and the four criteria; and OUT/terrain_first_run.csv: the
# first run alone on steep ground with sparse ground returns (45 degrees) and
# steeper (52 degrees), with criteria 1, 2 and 4.
# MODE=labels builds the synthetic plots of criterion 5 (correct terrain with
# stems reaching the ground, and every case where the cloth can only rest on
# understorey) and writes OUT/terrain_labels.csv (per case: the terrain's
# error, criteria 1, 2 and 4, and the quantiles of the scored trees' lowest
# labelled points' heights) and OUT/terrain_label_heights.csv (per tree).
# MODE=timing RUN=<run> times one ground run and its heights on a synthetic
# plot of about 1.7 million points (100 m x 100 m at about 170 points per m2,
# the densest plot's size) and prints one line; run it under /usr/bin/time for
# its peak memory, one process at a time.
#
# Usage:
#   Rscript scripts/hainan_terrain_synthetic.R MODE=evaluate [OUT=<dir>]
#   Rscript scripts/hainan_terrain_synthetic.R MODE=labels [OUT=<dir>]
#   Rscript scripts/hainan_terrain_synthetic.R MODE=timing RUN=<run>
# Default OUT: $CLAUDE_JOB_DIR/hainan/comparison/terrain_synthetic.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))
source(.find("hainan_lib.R"))
source(.find("mask_score_lib.R"))
source(.find("mask_run_lib.R"))
source(.find("hainan_compare_lib.R"))

CASES <- expand.grid(gap_share = c(NA, 0.1, 0.3), slope = c(0.2, 0.6, 1.0))
# The first run alone, on steep ground with ground returns everywhere but
# sparse, and steeper than 45 degrees: does it hold, and do criteria 1, 2 and
# 4 react when it does not?
FIRST_CASES <- data.frame(slope = c(1.0, 1.0, 1.0, 1.3, 1.3),
                          ground_density = c(0.5, 1, 3, 1, 3),
                          understorey_density = c(10, 10, 10, 10, 10))

evaluate <- function(out) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  rows <- list()
  for (i in seq_len(nrow(CASES))) {
    cs <- CASES[i, ]
    syn <- hainan_synthetic_plot(cs$slope, cs$gap_share, seed = 100 + i)
    t0 <- proc.time()[["elapsed"]]
    g1 <- hainan_ground(syn$las, "declared"); h1 <- hainan_heights(syn$las, g1)
    t_first <- proc.time()[["elapsed"]] - t0
    first <- list(ground = g1, hag = h1$hag)
    for (run in setdiff(names(HAINAN_GROUND_RUNS), "declared")) {
      t0 <- proc.time()[["elapsed"]]
      r <- hainan_terrain_candidate(syn, first, run)
      r$seconds <- proc.time()[["elapsed"]] - t0
      rows[[length(rows) + 1L]] <- cbind(data.frame(
        case = if (is.na(cs$gap_share)) "ground everywhere" else
          sprintf("ground in gaps, %.0f%%", 100 * syn$gap_share),
        slope = cs$slope, degrees = round(atan(cs$slope) * 180 / pi), points =
          lidR::npoints(syn$las), points_m2 = lidR::npoints(syn$las) / 1e4,
        ground_returns = sum(syn$is_ground), first_seconds = t_first,
        first_ground_found = mean(g1[syn$is_ground]),
        first_other_as_ground = mean(g1[!syn$is_ground]), stringsAsFactors = FALSE), r)
      cat(sprintf("%-26s %2d deg %-15s between %.2f  truth %.2f/%.2f  c1-4 %d%d%d%d\n",
                  rows[[length(rows)]]$case, rows[[length(rows)]]$degrees, run,
                  r$between_p95, r$first_truth_p95, r$second_truth_p95, r$c1, r$c2, r$c3, r$c4))
    }
    rm(syn); gc(verbose = FALSE)
  }
  tab <- do.call(rbind, rows)
  utils::write.csv(tab, file.path(out, "terrain_synthetic.csv"), row.names = FALSE)
  first <- do.call(rbind, lapply(seq_len(nrow(FIRST_CASES)), function(i) {
    fc <- FIRST_CASES[i, ]
    syn <- hainan_synthetic_plot(fc$slope, NA, ground_density = fc$ground_density,
                                 understorey_density = fc$understorey_density, seed = 31)
    g <- hainan_ground(syn$las, "declared"); h <- hainan_heights(syn$las, g)
    err <- abs(syn$las@data$Z - h$hag - syn$terrain)
    cr <- hainan_terrain_criteria(syn$las@data$X, syn$las@data$Y, g, h$hag, h$hag)
    data.frame(degrees = round(atan(fc$slope) * 180 / pi), ground_density = fc$ground_density,
               understorey_density = fc$understorey_density,
               first_ground_found = mean(g[syn$is_ground]),
               first_truth_median = stats::median(err),
               first_truth_p95 = unname(stats::quantile(err, 0.95)),
               ground_off_2m = mean(err[syn$is_ground] > 2), cover_share = cr$cover_share,
               cells_without_near_ground = cr$cells_without_near_ground,
               below_share = cr$below_share, canopy_m = cr$canopy_m, c1 = cr$c1_coverage,
               c2 = cr$c2_below, c4 = cr$c4_canopy)
  }))
  utils::write.csv(first, file.path(out, "terrain_first_run.csv"), row.names = FALSE)
  print(first, digits = 3)
  invisible(tab)
}

# Criterion 5's cases: kind "correct" has ground returns beneath the whole
# canopy (the terrain test should admit it), kind "understorey" has a cloth
# that can only rest on vegetation over most of the plot (it should reject),
# kind "information" is reported without a wanted outcome.
plane <- function(s) function(x, y) 400 + s * x + 1.5 * sin(2 * pi * y / 40) +
  1.0 * sin(2 * pi * x / 25)
# The reviewer's ravine and ridge: a 31 degree plane with a ravine 12 m deep
# and 20 m wide and a ridge 8 m high (side slopes near 50 degrees).
rugged <- function(x, y) 400 + 0.6 * x + 1.5 * sin(2 * pi * y / 40) -
  12 * pmax(0, 1 - abs(y - 35) / 10) + 8 * pmax(0, 1 - abs(y - 75) / 7)
LABEL_CASES <- list(
  list(name = "ground everywhere, stems to the ground", kind = "correct", slope = 0.2),
  list(name = "ground everywhere, stems to the ground", kind = "correct", slope = 0.6),
  list(name = "ground everywhere, stems to the ground", kind = "correct", slope = 1.0),
  list(name = "ground everywhere, stems to the ground, ravine and ridge", kind = "information",
       slope = 0.6, surface = rugged),
  list(name = "ground everywhere 1/m2, stems to the ground, ravine and ridge",
       kind = "information", slope = 0.6, surface = rugged, ground = 1),
  list(name = "sparse ground 0.5/m2, stems to the ground", kind = "information", slope = 1.0,
       ground = 0.5),
  list(name = "ground in gaps 10%, stems to the ground", kind = "understorey", slope = 0.2, gap = 0.1),
  list(name = "ground in gaps 10%, stems to the ground", kind = "understorey", slope = 0.6, gap = 0.1),
  list(name = "ground in gaps 30%, stems to the ground", kind = "understorey", slope = 0.6, gap = 0.3),
  list(name = "ground in gaps 10%, understorey 2-6 m, stems to the ground", kind = "understorey",
       slope = 0.6, gap = 0.1, und = c(2, 6)),
  list(name = "no ground, stems to the ground", kind = "understorey", slope = 0.2, ground = 0),
  list(name = "no ground, stems to the ground", kind = "understorey", slope = 0.6, ground = 0),
  list(name = "no ground, stems to the ground", kind = "understorey", slope = 1.0, ground = 0),
  list(name = "no ground, understorey 2-6 m, stems to the ground", kind = "understorey",
       slope = 0.6, ground = 0, und = c(2, 6)),
  list(name = "sparse ground 0.2/m2, stems to the ground", kind = "understorey", slope = 0.6,
       ground = 0.2),
  list(name = "sparse ground 0.05/m2, stems to the ground", kind = "understorey", slope = 0.6,
       ground = 0.05),
  list(name = "no returns near the ground: no ground, understorey 2-6 m, stems from 5 m",
       kind = "understorey", slope = 0.6, ground = 0, und = c(2, 6), stem_from = 5),
  list(name = "no ground, crowns only", kind = "understorey", slope = 0.6, ground = 0,
       stem_from = NA),
  list(name = "no ground, no understorey, stems from 4 m", kind = "information", slope = 0.6,
       ground = 0, understorey_density = 0, stem_from = 4))

labels_evidence <- function(out) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  rows <- list(); trees <- list()
  for (i in seq_along(LABEL_CASES)) {
    cs <- LABEL_CASES[[i]]
    syn <- hainan_synthetic_plot(cs$slope, if (is.null(cs$gap)) NA else cs$gap,
      ground_density = if (is.null(cs$ground)) 3 else cs$ground,
      understorey_density = if (is.null(cs$understorey_density)) 10 else cs$understorey_density,
      understorey = if (is.null(cs$und)) c(1, 3) else cs$und,
      stem_from = if ("stem_from" %in% names(cs)) cs$stem_from else 0,
      surface = cs$surface, seed = 700 + i)
    las <- syn$las
    tt <- hainan_reference_trees(las@data$X, las@data$Y, syn$labels)
    scored <- tt$tree_id[tt$scored]
    g <- hainan_ground(las, "declared"); h <- hainan_heights(las, g)
    deg <- round(atan(cs$slope) * 180 / pi)
    if (is.null(h)) {
      rows[[i]] <- data.frame(case = cs$name, kind = cs$kind, degrees = deg, ground_points = sum(g),
                              stringsAsFactors = FALSE)
      next
    }
    err <- las@data$Z - h$hag - syn$terrain            # terrain minus truth
    cr <- hainan_terrain_criteria(las@data$X, las@data$Y, g, h$hag)
    lh <- hainan_lowest_heights(las@data$Z, h$hag, syn$labels, scored)
    q <- stats::quantile(lh$height, c(0.05, 0.25, 0.5, 0.75, 0.95), names = FALSE)
    rows[[i]] <- data.frame(case = cs$name, kind = cs$kind, degrees = deg,
      points_m2 = lidR::npoints(las) / 1e4, ground_returns = sum(syn$is_ground),
      ground_points = sum(g), terrain_err_median = stats::median(err),
      terrain_err_p95 = unname(stats::quantile(abs(err), 0.95)), scored_trees = length(scored),
      h_q05 = q[1], h_q25 = q[2], h_median = q[3], h_q75 = q[4], h_q95 = q[5],
      c1 = cr$c1_coverage, c2 = cr$c2_below, c4 = cr$c4_canopy, stringsAsFactors = FALSE)
    trees[[i]] <- data.frame(case_id = i, case = cs$name, kind = cs$kind, degrees = deg, lh)
    cat(sprintf("%-70s %2d deg %-11s median %6.2f q05 %6.2f q95 %6.2f  terrain %5.2f/%5.2f c1%d c2%d c4%d\n",
                cs$name, deg, cs$kind, q[3], q[1], q[5], stats::median(err),
                stats::quantile(abs(err), 0.95), cr$c1_coverage, cr$c2_below, cr$c4_canopy))
    rm(syn, las, g, h); gc(verbose = FALSE)
  }
  utils::write.csv(data.table::rbindlist(rows, fill = TRUE),
                   file.path(out, "terrain_labels.csv"), row.names = FALSE)
  utils::write.csv(do.call(rbind, trees), file.path(out, "terrain_label_heights.csv"),
                   row.names = FALSE)
}

timing <- function(run) {
  syn <- hainan_synthetic_plot(0.6, NA, crown_density = 120, understorey_density = 40,
                               ground_density = 10, seed = 7)
  n <- lidR::npoints(syn$las)
  t0 <- proc.time()[["elapsed"]]
  g <- hainan_ground(syn$las, run)
  t1 <- proc.time()[["elapsed"]]
  h <- hainan_heights(syn$las, g)
  t2 <- proc.time()[["elapsed"]]
  cat(sprintf("TIMING run=%s points=%d ground_s=%.1f heights_s=%.1f\n", run, n, t1 - t0,
              t2 - t1))
}

run_main <- function() {
  A <- hainan_args(commandArgs(TRUE), c("MODE", "OUT", "RUN"), "hainan_terrain_synthetic")
  mode <- if (is.null(A[["MODE"]])) "evaluate" else A[["MODE"]]
  if (mode == "labels") {
    out <- if (is.null(A[["OUT"]])) file.path(Sys.getenv("CLAUDE_JOB_DIR", "work"), "hainan",
                                              "comparison", "terrain_synthetic") else A[["OUT"]]
    labels_evidence(out)
  } else if (mode == "evaluate") {
    out <- if (is.null(A[["OUT"]])) file.path(Sys.getenv("CLAUDE_JOB_DIR", "work"), "hainan",
                                              "comparison", "terrain_synthetic") else A[["OUT"]]
    evaluate(out)
  } else if (mode == "timing") {
    if (is.null(A[["RUN"]])) stop("timing needs RUN=", call. = FALSE)
    timing(A[["RUN"]])
  } else stop("MODE is evaluate, labels or timing", call. = FALSE)
}

if (sys.nframe() == 0L) run_main()
