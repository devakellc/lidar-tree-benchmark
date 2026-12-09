#!/usr/bin/env Rscript
.lt_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
lt_bs <- Find(file.exists, c(
  if (length(.lt_file)) file.path(dirname(sub("^--file=", "", .lt_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(lt_bs)) stop("bootstrap.R not found")
source(lt_bs[1]); rm(lt_bs, .lt_file)
# fixed_window_control.R brings baseline_smoothing_sensitivity.R (BS_*, bs_*),
# sweep_lib.R (plot_half), model_bench_lib.R (seed_for, frozen_*) and
# master_tables_lib.R (mt_*, MT_*); its own run block does not execute here.
source(.find("fixed_window_control.R"))
# The arm's configurations and package versions (LT_CONFIGS, LT_PRIMARY,
# LT_VERSION, LT_IMAGER_VERSION).
source(.find("lidartree_lib.R"))

# Pooling and tables of the lidaRtRee arm, as declared in
# docs/lidartree-arm-protocol.md: lidaRtRee::tree_detection() on the
# baseline's lasR canopy model in four fixed configurations (LT_CONFIGS; the
# primary is `lidartree`), against three comparators read from the paper's job
# directories and never re-run: CHM-VWF as declared (chm_vwf, CLAUDE_JOB_DIR
# and QL2=), CHM-VWF with its smoothing off (chm_vwf_unsmoothed, detector
# chm_vwf of NOSMOOTH= and NOSMOOTH_QL2=) and stock multichm (multichm). Six
# levels (BS_ORDER): native, 8, 4, 2 and 1 from the 2021 root's job
# directories (<RUNS>/lidartree and the paper's main ones), 3.2 from the QL2
# root's (<RUNS>/lidartree_ql2 and the paper's _ql2 ones), whose native cells
# serve the checks only.
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/analyze_lidartree.R RUNS=<dir> [NOSMOOTH=..] [QL2=..]
#     [NOSMOOTH_QL2=..] [FROZEN_ROOT=..] [FROZEN_ROOT_QL2=..] [NULL_TOLS=4,2] [REPEAT=<dir>] [OTHER_SEED=<dir>]
#     [OUT=<dir>] [ALLOW_MISSING=0|1]
# NOSMOOTH defaults to <job dir>/../paper_runs_nosmooth, QL2 to
# <job dir>/../paper_runs_ql2, NOSMOOTH_QL2 to <NOSMOOTH>_ql2, FROZEN_ROOT to
# <job dir>/neon/frozen_2021, FROZEN_ROOT_QL2 to <QL2>/neon/frozen_2021_ql2
# and OUT to <RUNS>/analysis. REPEAT= and OTHER_SEED= name RUNS-like
# directories (lidartree and lidartree_ql2 inside) made by the detect stage
# alone with seed salt 0 and 1. ALLOW_MISSING=1 leaves the chance-null or
# census tables out when their inputs are missing (otherwise the script stops).
# Unknown KEY=VALUE names stop, and so do REPEAT= or OTHER_SEED= naming the
# directory of RUNS or of each other. Reads only; writes nothing outside OUT
# and refuses an OUT inside a job directory read or a sealed root. Before it
# reads anything it deletes its own earlier outputs in OUT (the files named
# below) and writes the marker OUT/ANALYSIS_INCOMPLETE, which it removes as its
# very last step, after lidartree_tables.md: a stopped run leaves no table of
# an earlier run, only what it wrote before the stop, beside the marker.
#
# Checks run first and are written to lidartree_checks.csv, one row per check
# x item x part x arm; the script stops after writing it when any row with
# stops = TRUE has failed > 0 (rows with stops = FALSE are reported only):
#   raster       lidartree_parity.csv (baseline tops of the very lasR calls that
#                made the rasters) repeats the paper's cells: chm_vwf against
#                the paper's CHM-VWF, chm_vwf_unsmoothed against NOSMOOTH's, at
#                every rung of both parts: equal n_ref and TP, n_det and tp_core
#                within one (fw_compare_cells); a cell held by one side fails;
#                reported only: the cells whose apex count in the clip (n_apex)
#                differs between the parity rows and the paper's rows
#   ql2_native   the QL2 job's native parity rows repeat the main job's (same
#                tolerance); reported only: the native parity cells whose
#                n_apex differs between the two job directories, and lidaRtRee
#                native cells with equal n_det, TP and tp_core in both
#   root_stamp   every apex directory read (<label>_detections of both
#                lidaRtRee jobs; chm_vwf_detections and multichm_detections of
#                the paper's jobs, chm_vwf_detections of NOSMOOTH's) carries its
#                sealed root's stamp, per site
#   support      at every level every arm holds the plots of chm_vwf with its
#                n_ref per cell; cells of lidartree_failures.csv are first
#                removed for every arm and listed (reported row "failed cells")
#   consistency  apex files (x, y, z rounded to 1 mm): each lidartree_hmin5 apex
#                is a lidartree apex; lidartree_smoothed equals lidartree where
#                frdens >= 8 and lidartree_res05 where frdens < 8 (frdens is
#                stored to 2 decimals: at 8.00 the primary's chm_res decides);
#                `copied` TRUE exactly there for those two, FALSE elsewhere; the
#                rasters' chm_res follow the same rule
#   package      lt_version 4.0.9, imager_version 1.0.8, seed_salt 0 and
#                seed == seed_for(site, plot, rung) in every lidaRtRee row
#   ties         the null cells' observed variant repeats the result rows
#                (n_ref, n_det at every radius; TP, tp_core at 4 m) and holds a
#                null variant for each cell; each arm's corrected F1 recomputed
#                here from its job's null cells (on the plots every detector and
#                variant of that job holds, as paper_sensitivity.R pools) equals
#                the job's null_delta.csv F1_scaled to 1e-9 for five sites and
#                each region; the census scorer's rect_n_ref, rect_n_det and
#                rect_TP repeat the result rows; each census job holds each arm
#                at exactly its part's levels on chm_vwf's plots, n_ref and
#                support_id
#   rescore      (added after the first score) every persisted apex of
#                chm_vwf, chm_vwf_unsmoothed, multichm, lidartree and
#                lidartree_hmin5 re-scored as the drivers score it (the declared
#                population's stems of frozen_scope(<job>, ...)$gt in the plot
#                core box of the job's centroids, score_plot at 4 m, tp_core =
#                round(precision * n_det)) repeats the arm's result row: n_ref,
#                n_det, TP and tp_core in every analysis cell; an apex directory
#                without its root's stamp or a missing apex file fails the cell
#   null_shifts  every null cells file read (each job directory and radius)
#                holds means over exactly 200 shifts (the K of every null): the
#                null variant's eight counts (n_ref, n_det, TP, tp_core, n_over,
#                tp_over, n_under, tp_under) of the arms read from it, at its
#                part's scored rungs, times 200 are whole numbers, and these
#                integers have greatest common divisor 1 (means over K shifts,
#                K a proper divisor of 200, share the divisor 200 / K; K not
#                dividing 200 fails the first condition); one row per file, arm
#                listing its arms, failed = the cells not whole numbers, or
#                every cell when the divisor is not 1
# raster, ql2_native, root_stamp, support and consistency are the protocol's
# five checks; package, ties, rescore and null_shifts are additional.
# Columns: check, item, part (main|ql2), arm, job, cells, identical,
# within_slack, failed, stops, detail.
#
# Pooling (as fixed_window_control.R): per level one set of master-table
# resamples W = mt_plot_weights(site, plot, MT_N_BOOT, MT_SEED) over that
# level's plots, shared by every arm, scope and metric; a scope uses W's rows
# of its sites. Summed counts: recall = sum(TP) / sum(n_ref), precision =
# sum(tp_core) / sum(n_det) with tp_core = round(precision * n_det) (0 without
# detections), F1 their harmonic mean; percentile intervals (mt_intervals);
# differences paired over the same draws (mt_contrast). Pairs (LT_PAIRS):
# every configuration minus chm_vwf, chm_vwf_unsmoothed and multichm, and each
# secondary configuration minus lidartree. Inputs are never intersected.
# Outputs under OUT (long format):
#   lidartree_checks.csv            see above
#   lidartree_pooled.csv            scope, rung, pulses_m2 (median frdens of the
#                                   primary's cells in the scope), arm, n_plots,
#                                   n_ref, n_det, TP, tp_core, metric
#                                   (recall|precision|F1), estimate, lower, upper
#   lidartree_contrasts.csv         scope, rung, n_plots, reference, arm, metric,
#                                   estimate, lower, upper, det_ratio (n_det of arm
#                                   / n_det of reference), reading (set only for
#                                   lidartree minus chm_vwf, F1, five sites)
#   lidartree_primary_adjusted.csv  rung, n_plots, estimate, lower, upper (the
#                                   95% ones of the contrasts), adj_lower,
#                                   adj_upper, adj_level, adj_n_boot, comparisons,
#                                   share_below_zero, adjusted_reading: Bonferroni
#                                   over the six primary differences from 20,000
#                                   resamples (seed MT_SEED)
#   lidartree_strata.csv            scope, rung, arm, stratum (dominant,
#                                   codominant, intermediate, suppressed,
#                                   overstory, understory), n_plots, n_ref, TP,
#                                   estimate, lower, upper (recall; per-class TP
#                                   round(rec * n), mt_stratum_rows)
#   lidartree_strata_contrasts.csv  scope, rung, n_plots, reference, arm, stratum,
#                                   estimate, lower, upper
#   lidartree_corrected.csv         tol, scope, rung, arm, metric (F1|null_F1|
#                                   null_share|F1_corrected), estimate, lower,
#                                   upper; null counts are the cell means over the
#                                   shifts, corrected F1 = (F1 - null F1) /
#                                   (1 - null F1) per draw (bs_corrected_rung)
#   lidartree_corrected_contrasts.csv  tol, scope, rung, reference, arm, metric
#                                   (F1|F1_corrected), estimate, lower, upper
#   lidartree_null_recall.csv       tol, scope, rung, arm, stratum (all|
#                                   overstory|understory), metric (recall|
#                                   null_recall|recall_above_null), estimate,
#                                   lower, upper
#   lidartree_null_recall_contrasts.csv  tol, scope, rung, reference, arm,
#                                   stratum, metric, estimate, lower, upper
#   lidartree_census.csv            scope, rung, arm, n_plots, n_ref, n_det, TP,
#                                   tp_core, metric, estimate, lower, upper:
#                                   censused subplot interiors, pooled by
#                                   lt_pool_rung on resamples drawn afresh over
#                                   each level's censused plots
#                                   (mt_plot_weights with MT_N_BOOT and MT_SEED,
#                                   the same draw fw_census_rung makes)
#   lidartree_census_contrasts.csv  scope, rung, n_plots, reference, arm, metric,
#                                   estimate, lower, upper, det_ratio
#   lidartree_heights.csv           scope, rung, arm, n_plots, n_core (persisted
#                                   apexes inside the plot core box), n_below5
#                                   (of them with z < 5), share_below5, n_det
#                                   (the result rows' core detections, for
#                                   comparison with n_core)
#   lidartree_calls.csv             kind "call": arm, rung, cells, copied_cells,
#                                   zero_apex_cells, secs_median and secs_max (the
#                                   calls made, copied == FALSE),
#                                   chm_na_share_median, edge_m_min, n_warnings
#                                   (summed over the calls made); kind "warning":
#                                   one line per distinct message of
#                                   lidartree_warnings.csv, n_warnings = its rows,
#                                   arm and rung the configurations and levels
#                                   that raised it, message
#   lidartree_failures_all.csv      part, site, plot, rung, detector, stage,
#                                   message: every lidartree_failures.csv row
#   lidartree_cutoff.csv            (added after the first score) scope
#                                   (BS_SCOPES), rung, arm (the five of the
#                                   rescore check), cutoff (2: every apex, the
#                                   pooled result rows again; 5: the apexes with
#                                   z >= 5 only), n_plots, n_ref, n_det, TP,
#                                   tp_core, metric, estimate, lower, upper, on the
#                                   level's resamples; no chance null
#   lidartree_cutoff_contrasts.csv  (added after the first score) scope, rung,
#                                   n_plots, reference, reference_cutoff, arm,
#                                   arm_cutoff, metric, estimate, lower, upper,
#                                   det_ratio: each arm at 5 minus itself at 2;
#                                   lidartree_hmin5 as run (cutoff 2) minus each
#                                   comparator at 5 and minus lidartree at 5;
#                                   lidartree at 5 minus each comparator at 5
#   lidartree_interaction.csv       (added after the first score) scope
#                                   (BS_SCOPES), rung, n_plots, metric
#                                   (recall|precision|F1), estimate, lower, upper:
#                                   (lidartree minus chm_vwf_unsmoothed) minus
#                                   (lidartree_smoothed minus chm_vwf), paired per
#                                   draw on the level's resamples
#   lidartree_repeat.csv            (REPEAT=/OTHER_SEED=) comparison, arm, rung,
#                                   cells (held by both runs), cells_one_run,
#                                   identical_apex_cells, equal_count_cells,
#                                   apexes_one_run, apexes_one_run_core, F1_first,
#                                   F1_second, F1_difference (second minus first,
#                                   five sites, on the cells both runs hold),
#                                   part (main|ql2: the job directory) and
#                                   equal_n_apex_cells (cells with an equal apex
#                                   count; NA when an apex count is missing). The configurations' rows come first;
#                                   then, added after the first score, the
#                                   baseline tops of the parity rows, arm
#                                   chm_vwf_tops and chm_vwf_unsmoothed_tops, at
#                                   the six levels and then the QL2 job's native
#                                   cells (part ql2, rung native), with
#                                   identical_apex_cells and the apex columns NA
#                                   (their apexes are not persisted)
#   lidartree_tables.md             the tables as markdown, from these CSV files
#                                   alone (lt_tables_md(lt_read_tables(OUT)))
# The calls, warnings and repeat tables use the lidaRtRee rows as written
# (failed cells are not removed there).

## ---- constants -------------------------------------------------------------------------
LT_COMPARATORS <- c("chm_vwf", "chm_vwf_unsmoothed", "multichm")
LT_ARMS <- c(LT_COMPARATORS, LT_CONFIGS$arm)
LT_ARM_LABELS <- c(chm_vwf = "CHM-VWF", chm_vwf_unsmoothed = "CHM-VWF, smoothing off", multichm = "multichm",
                   lidartree = "lidaRtRee", lidartree_hmin5 = "lidaRtRee, 5 m cutoff",
                   lidartree_smoothed = "lidaRtRee, smoothed raster", lidartree_res05 = "lidaRtRee, 0.5 m raster")
LT_SECONDARY <- setdiff(LT_CONFIGS$arm, LT_PRIMARY)
# Differences reported: arm minus reference.
LT_PAIRS <- rbind(
  data.frame(arm = rep(LT_CONFIGS$arm, each = length(LT_COMPARATORS)),
             reference = rep(LT_COMPARATORS, nrow(LT_CONFIGS)), stringsAsFactors = FALSE),
  data.frame(arm = LT_SECONDARY, reference = LT_PRIMARY, stringsAsFactors = FALSE))
LT_REFERENCE <- "chm_vwf"          # the support reference and the primary comparison's reference
LT_PARTS <- c("main", "ql2")
LT_JOBS <- c(main = "lidartree", ql2 = "lidartree_ql2")
LT_RESULTS <- "lidartree_results.csv"
LT_PARITY <- "lidartree_parity.csv"
LT_FAILURES <- "lidartree_failures.csv"
LT_WARNINGS <- "lidartree_warnings.csv"
LT_SCOPES <- FW_SCOPES             # five sites, each region, each site
LT_STRATA <- c("dominant", "codominant", "intermediate", "suppressed", "overstory", "understory")
LT_CLASSES <- c("dominant", "codominant", "intermediate", "suppressed")
LT_METRICS <- FW_METRICS
LT_METRIC_ORDER <- c("recall", "precision", "F1", "null_F1", "null_share", "F1_corrected", "null_recall",
                     "recall_above_null")
LT_READINGS <- c(higher = "lidaRtRee scores higher", lower = "lidaRtRee scores lower",
                 none = "no measurable difference")
LT_ALPHA <- FW_ALPHA
LT_ADJ_N_BOOT <- FW_ADJ_N_BOOT
# First returns/m2 at which the benchmark rasters at 0.25 m and stops smoothing.
LT_THRESHOLD <- 8
LT_RES <- c(high = 0.25, low = 0.5)
LT_LOW_Z <- 5                      # heights table: detections below this height (m)
LT_SLACK <- 1                      # parity tolerance in detections and matched detections
LT_ARGS <- c("RUNS", "NOSMOOTH", "QL2", "NOSMOOTH_QL2", "FROZEN_ROOT", "FROZEN_ROOT_QL2", "NULL_TOLS",
             "REPEAT", "OTHER_SEED", "OUT", "ALLOW_MISSING")
LT_ROW_COLS <- c("site", "plot", "rung", "frdens", "n_ref", "n_det", "TP", "precision", MT_STRATUM_COLS)
LT_LT_COLS <- c("chm_res", "n_apex", "n_below5", "chm_na_share", "edge_m", "secs", "copied", "n_warnings",
                "seed", "seed_salt", "lt_version", "imager_version")
LT_NULL_COLS <- c("variant", "site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core",
                  "n_over", "tp_over", "n_under", "tp_under")
LT_CENSUS_COLS <- c("site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core", "support_id",
                    "rect_n_ref", "rect_n_det", "rect_TP")
LT_CHAR_COLS <- c("site", "plot", "plotType", "plotID", "detector", "rung", "variant", "lt_version",
                  "imager_version", "support_id", "stage", "message")
LT_CHECKS <- c("raster", "ql2_native", "root_stamp", "support", "consistency", "package", "ties", "rescore",
               "null_shifts")
# The protocol's five checks; the others are additional.
LT_PROTOCOL_CHECKS <- c("raster", "ql2_native", "root_stamp", "support", "consistency")
# Added after the first score: the two pairs of the interaction with the
# smoothing rule (arm, reference), each searching one raster.
LT_INTERACTION <- list(pit_filled = c("lidartree", "chm_vwf_unsmoothed"), smoothed = c("lidartree_smoothed", "chm_vwf"))
LT_INTERACTION_COLS <- c("scope", "rung", "n_plots", "metric", "estimate", "lower", "upper")
LT_NULL_K <- 200                   # shifts per cell of the chance null (paper_sensitivity.R K=200)
LT_INCOMPLETE <- "ANALYSIS_INCOMPLETE"
LT_CHECK_COLS <- c("check", "item", "part", "arm", "job", "cells", "identical", "within_slack", "failed",
                   "stops", "detail")
LT_CHECK_TEXT <- c(
  raster = "Baseline tops of the lasR calls that made the rasters against the paper's CHM-VWF cells",
  ql2_native = "Native baseline tops of the QL2 job directory against the main one",
  root_stamp = "Apex directories carry their sealed root's stamp (one per site)",
  support = "Plots and reference counts of every arm against CHM-VWF, per level",
  consistency = "Apex sets of the configurations (1 mm), copied flags and raster resolutions",
  package = "lidaRtRee 4.0.9, imager 1.0.8, seed salt 0 and the cell's seed in every row",
  ties = "Null and census cells against the result rows; corrected F1 against each job's null summary",
  rescore = "Persisted apexes re-scored against the field stems repeat the result rows (added after the first score)",
  null_shifts = "Null counts are means over exactly 200 shifts: times 200 whole numbers with common divisor 1")
LT_POOLED_COLS <- c("scope", "rung", "pulses_m2", "arm", "n_plots", "n_ref", "n_det", "TP", "tp_core", "metric",
                    "estimate", "lower", "upper")
LT_CONTRAST_COLS <- c("scope", "rung", "n_plots", "reference", "arm", "metric", "estimate", "lower", "upper",
                      "det_ratio")
LT_TABLES <- c("checks", "pooled", "contrasts", "primary_adjusted", "strata", "strata_contrasts", "corrected",
               "corrected_contrasts", "null_recall", "null_recall_contrasts", "census", "census_contrasts",
               "heights", "calls", "failures_all", "repeat", "cutoff", "cutoff_contrasts", "interaction")
# Added after the first score: the matched height cutoff. The arms whose
# persisted apexes are re-scored, the height below which apexes are dropped
# (cutoff 5; cutoff 2 keeps every apex, each arm's own 2 m rule, and for
# lidartree_hmin5 its rows as run), the matching radius of the drivers, and the
# differences reported: arm at arm_cutoff minus reference at reference_cutoff.
LT_CUTOFF_ARMS <- c(LT_COMPARATORS, LT_PRIMARY, "lidartree_hmin5")
LT_CUTOFF_Z <- 5
LT_CUTOFFS <- c(2, LT_CUTOFF_Z)
LT_CUTOFF_TOL <- 4
LT_CUTOFF_PAIRS <- rbind(
  data.frame(arm = LT_CUTOFF_ARMS, arm_cutoff = 5, reference = LT_CUTOFF_ARMS, reference_cutoff = 2),
  data.frame(arm = "lidartree_hmin5", arm_cutoff = 2, reference = LT_COMPARATORS, reference_cutoff = 5),
  data.frame(arm = LT_PRIMARY, arm_cutoff = 5, reference = LT_COMPARATORS, reference_cutoff = 5),
  data.frame(arm = "lidartree_hmin5", arm_cutoff = 2, reference = LT_PRIMARY, reference_cutoff = 5),
  stringsAsFactors = FALSE)
LT_CUTOFF_COLS <- c("scope", "rung", "arm", "cutoff", "n_plots", "n_ref", "n_det", "TP", "tp_core", "metric",
                    "estimate", "lower", "upper")
LT_CUTOFF_CONTRAST_COLS <- c("scope", "rung", "n_plots", "reference", "reference_cutoff", "arm", "arm_cutoff",
                             "metric", "estimate", "lower", "upper", "det_ratio")
LT_ADDED <- "added after the first score"
LT_NONE <- "\u2013"                # a table cell without a value

## ---- configuration ---------------------------------------------------------------------
# KEY=VALUE arguments as a named list (read with A[["NAME"]], never A$NAME).
lt_args <- function(args = commandArgs(TRUE)) {
  a <- strsplit(args, "=", fixed = TRUE)
  setNames(lapply(a, function(x) paste(x[-1], collapse = "=")), vapply(a, function(x) x[1], ""))
}

# The run's settings from the arguments `A` and the paper's job directory `d`
# (CLAUDE_JOB_DIR); unknown names stop. `rungs` are the rungs each part holds
# (the QL2 part's native cells are read for the checks only).
lt_config <- function(A, d) {
  bad <- setdiff(names(A), LT_ARGS)
  if (length(bad)) stop("Unknown argument(s): ", paste(bad, collapse = ", "))
  get <- function(k) { v <- A[[k]]; if (is.null(v) || !nzchar(v)) NULL else v }
  runs <- get("RUNS")
  if (is.null(runs)) stop("RUNS=<dir holding lidartree and lidartree_ql2> is required")
  tols <- suppressWarnings(as.numeric(strsplit(if (is.null(get("NULL_TOLS"))) "4,2" else get("NULL_TOLS"),
                                               ",", fixed = TRUE)[[1]]))
  if (!length(tols) || anyNA(tols) || any(tols <= 0) || anyDuplicated(tols))
    stop("NULL_TOLS must list distinct positive radii in metres")
  allow <- if (is.null(get("ALLOW_MISSING"))) "0" else get("ALLOW_MISSING")
  if (!allow %in% c("0", "1")) stop("ALLOW_MISSING must be 0 or 1")
  ns <- if (is.null(get("NOSMOOTH"))) file.path(dirname(d), "paper_runs_nosmooth") else get("NOSMOOTH")
  ql2 <- if (is.null(get("QL2"))) file.path(dirname(d), "paper_runs_ql2") else get("QL2")
  # The second runs must be other directories than RUNS and each other.
  runs2 <- c(RUNS = runs, REPEAT = get("REPEAT"), OTHER_SEED = get("OTHER_SEED"))
  same <- duplicated(vapply(runs2, function(p) sub("/+$", "", fw_abs(p)), ""))
  if (any(same)) stop(paste(names(runs2)[same], collapse = ", "),
                      " must name another directory than RUNS, REPEAT and OTHER_SEED")
  list(job = d, nosmooth = ns, job_ql2 = ql2,
       nosmooth_ql2 = if (is.null(get("NOSMOOTH_QL2"))) paste0(sub("/+$", "", ns), "_ql2") else
         get("NOSMOOTH_QL2"),
       runs = runs, root = frozen_root(d, get("FROZEN_ROOT")),
       root_ql2 = if (is.null(get("FROZEN_ROOT_QL2"))) file.path(ql2, "neon", "frozen_2021_ql2") else
         get("FROZEN_ROOT_QL2"),
       tols = tols, repeat_dir = get("REPEAT"), other_dir = get("OTHER_SEED"),
       out = if (is.null(get("OUT"))) file.path(runs, "analysis") else get("OUT"),
       allow_missing = allow == "1", sites = SITES,
       rungs = list(main = MT_RUNGS, ql2 = c("native", FW_QL2_RUNGS)))
}

# The rungs a part contributes to the pooled levels.
lt_scored <- function(cfg, part) if (part == "ql2") setdiff(cfg$rungs$ql2, "native") else cfg$rungs$main
lt_levels <- function(cfg) intersect(BS_ORDER, c(lt_scored(cfg, "main"), lt_scored(cfg, "ql2")))
lt_job <- function(runs, part) file.path(runs, LT_JOBS[[part]])
lt_name <- function(p) basename(sub("/+$", "", p))

# The directories OUT may not lie in: every job directory read and both roots.
lt_guarded_dirs <- function(cfg) {
  extra <- unlist(lapply(c(cfg$repeat_dir, cfg$other_dir), function(r) c(lt_job(r, "main"), lt_job(r, "ql2"))))
  c(cfg$job, cfg$nosmooth, cfg$job_ql2, cfg$nosmooth_ql2, cfg$root, cfg$root_ql2,
    lt_job(cfg$runs, "main"), lt_job(cfg$runs, "ql2"), extra)
}

# One row per arm and part: the job directory, results file and detector label
# its rows are read from, its apex directory and its sealed root.
lt_sources <- function(cfg, runs = cfg$runs) {
  rows <- list()
  for (part in LT_PARTS) {
    q <- part == "ql2"
    add <- function(arm, job, file, detector, det_dir)
      rows[[length(rows) + 1]] <<- data.frame(arm = arm, part = part, job = job, file = file,
                                              detector = detector, det_dir = det_dir, stringsAsFactors = FALSE)
    add("chm_vwf", if (q) cfg$job_ql2 else cfg$job, "lidrplugins_results.csv", "chm_vwf", "chm_vwf_detections")
    add("chm_vwf_unsmoothed", if (q) cfg$nosmooth_ql2 else cfg$nosmooth, "lidrplugins_results.csv", "chm_vwf",
        "chm_vwf_detections")
    add("multichm", if (q) cfg$job_ql2 else cfg$job, "lidrplugins_results.csv", "multichm", "multichm_detections")
    for (a in LT_CONFIGS$arm) add(a, lt_job(runs, part), LT_RESULTS, a, paste0(a, "_detections"))
  }
  x <- do.call(rbind, rows)
  x$root <- ifelse(x$part == "ql2", cfg$root_ql2, cfg$root)
  x$name <- vapply(x$job, lt_name, "", USE.NAMES = FALSE)
  x
}

## ---- readers ---------------------------------------------------------------------------
# A CSV file with the identifier columns read as character; NULL for a file of
# zero bytes. Stops when the file is absent.
lt_read_csv <- function(f, chars = LT_CHAR_COLS) {
  if (!file.exists(f)) stop("No file at ", f)
  if (!file.size(f)) return(NULL)
  hdr <- names(utils::read.csv(f, nrows = 1, check.names = FALSE))
  cc <- intersect(chars, hdr)
  utils::read.csv(f, stringsAsFactors = FALSE, check.names = FALSE,
                  colClasses = if (length(cc)) setNames(rep("character", length(cc)), cc) else NA)
}

lt_tp_core <- function(precision, n_det) ifelse(n_det > 0, round(precision * n_det), 0)
lt_key <- function(x, cols = c("site", "plot", "rung")) do.call(paste, c(unname(as.list(x[cols])), sep = "::"))

# Result rows of every arm in `src` at every site: the common columns and, for
# the lidaRtRee configurations, the call columns (NA for the comparators), with
# tp_core recovered as round(precision * n_det). Stops on a missing file or
# column or a repeated cell.
lt_read_results <- function(src, sites = SITES) {
  files <- unique(src[c("job", "file", "part")])
  out <- list()
  for (i in seq_len(nrow(files))) for (s in sites) {
    f <- file.path(files$job[i], "neon", s, files$file[i])
    x <- lt_read_csv(f)
    if (is.null(x)) stop("Empty results file ", f)
    lt <- files$file[i] == LT_RESULTS
    miss <- setdiff(c("detector", LT_ROW_COLS, if (lt) LT_LT_COLS), names(x))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    my <- src[src$job == files$job[i] & src$file == files$file[i] & src$part == files$part[i], , drop = FALSE]
    for (k in seq_len(nrow(my))) {
      z <- x[x$detector == my$detector[k], , drop = FALSE]
      if (!nrow(z)) next
      y <- z[LT_ROW_COLS]
      for (col in LT_LT_COLS) y[[col]] <- if (lt || (col == "n_apex" && col %in% names(z))) z[[col]] else
        rep(NA, nrow(z))
      y$arm <- my$arm[k]; y$part <- my$part[k]
      out[[length(out) + 1]] <- y
    }
  }
  x <- do.call(rbind, out)
  if (is.null(x)) stop("No result rows")
  x$copied <- as.logical(x$copied)
  for (col in c("lt_version", "imager_version")) x[[col]] <- as.character(x[[col]])
  x$tp_core <- lt_tp_core(x$precision, x$n_det)
  dup <- duplicated(paste(x$part, x$arm, lt_key(x)))
  if (any(dup)) stop("Repeated result cells: ", paste(utils::head(paste(x$part, x$arm, lt_key(x))[dup], 5),
                                                     collapse = ", "))
  rownames(x) <- NULL
  x
}

# The parity rows (detectors chm_vwf and chm_vwf_unsmoothed) of both lidaRtRee
# job directories, labelled with their part.
lt_read_parity <- function(cfg, sites = cfg$sites, runs = cfg$runs) {
  need <- c("site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "precision")
  x <- do.call(rbind, lapply(LT_PARTS, function(part) do.call(rbind, lapply(sites, function(s) {
    f <- file.path(lt_job(runs, part), "neon", s, LT_PARITY)
    z <- lt_read_csv(f)
    if (is.null(z)) stop("Empty parity file ", f)
    miss <- setdiff(need, names(z))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    z <- z[z$detector %in% c("chm_vwf", "chm_vwf_unsmoothed"), , drop = FALSE]
    z <- cbind(z[need], n_apex = if ("n_apex" %in% names(z)) z$n_apex else rep(NA_real_, nrow(z)))
    z$part <- rep(part, nrow(z)); z
  }))))
  if (anyDuplicated(paste(x$part, x$detector, lt_key(x)))) stop("Repeated parity cells")
  x$tp_core <- lt_tp_core(x$precision, x$n_det)
  rownames(x) <- NULL
  x
}

# Reported, not checked: cells whose apex count in the clip (n_apex) differs
# between two frames of the same detector (`a` the reference, `b` the other),
# over the cells both hold with an apex count.
lt_apex_count_row <- function(check, item, part, arm, job, a, b) {
  m <- merge(a[c("site", "plot", "rung", "n_apex")], b[c("site", "plot", "rung", "n_apex")],
             by = c("site", "plot", "rung"), suffixes = c(".a", ".b"))
  m <- m[!is.na(m$n_apex.a) & !is.na(m$n_apex.b), , drop = FALSE]
  d <- m$n_apex.a != m$n_apex.b
  lt_check_row(check, item, part, arm, job, nrow(m), sum(!d), NA, sum(d),
               paste0(sprintf("%d of %d cells with another apex count", sum(d), nrow(m)),
                      lt_head(sprintf("%s %g/%g", lt_key(m[d, , drop = FALSE]), m$n_apex.a[d], m$n_apex.b[d]))),
               stops = FALSE)
}

# The failure or warning logs of both lidaRtRee job directories (always
# written by the driver, zero rows when nothing happened).
lt_read_log <- function(cfg, file, cols, sites = cfg$sites) {
  empty <- as.data.frame(setNames(replicate(length(cols) + 1, character(), simplify = FALSE), c("part", cols)),
                         stringsAsFactors = FALSE)
  x <- do.call(rbind, c(list(empty), lapply(LT_PARTS, function(part) do.call(rbind, lapply(sites, function(s) {
    f <- file.path(lt_job(cfg$runs, part), "neon", s, file)
    z <- lt_read_csv(f)
    if (is.null(z) || !nrow(z)) return(NULL)
    miss <- setdiff(cols, names(z))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    z <- z[cols]; for (k in cols) z[[k]] <- as.character(z[[k]])
    cbind(part = part, z, stringsAsFactors = FALSE)
  })))))
  rownames(x) <- NULL
  x
}

# The paper's plot centroids (<job>/neon/<site>/plot_centroids.csv).
lt_read_centroids <- function(job, sites = SITES)
  do.call(rbind, lapply(sites, function(s) {
    z <- lt_read_csv(file.path(job, "neon", s, "plot_centroids.csv"))
    miss <- setdiff(c("plotID", "plotType", "easting", "northing"), names(z))
    if (length(miss)) stop("plot_centroids.csv of ", s, " lacks ", paste(miss, collapse = ", "))
    data.frame(site = s, plot = z$plotID, plotType = z$plotType, easting = z$easting, northing = z$northing,
               stringsAsFactors = FALSE)
  }))

# Memoised readers of whole files shared by several arms.
lt_memo <- function(read) {
  memo <- new.env(hash = TRUE, parent = emptyenv())
  function(f) {
    if (exists(f, envir = memo, inherits = FALSE)) return(get(f, envir = memo, inherits = FALSE))
    v <- read(f); assign(f, v, envir = memo); v
  }
}
lt_read_null_file <- function(f) {
  x <- lt_read_csv(f)
  miss <- setdiff(LT_NULL_COLS, names(x))
  if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
  x[LT_NULL_COLS]
}
lt_read_census_file <- function(f) {
  x <- lt_read_csv(f)
  miss <- setdiff(LT_CENSUS_COLS, names(x))
  if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
  x[LT_CENSUS_COLS]
}

# Apexes of one cell (x, y, z) from a persisted detection file, or NULL when
# the file is absent; memoised by path.
lt_apex_reader <- function() lt_memo(function(f) {
  if (!file.exists(f)) return(NULL)
  x <- utils::read.csv(f)
  if (!all(c("x", "y", "z") %in% names(x))) stop(f, " lacks x, y or z")
  data.frame(x = as.numeric(x$x), y = as.numeric(x$y), z = as.numeric(x$z))
})
lt_apex_path <- function(job, site, det_dir, plot, rung)
  frozen_detections_file(file.path(job, "neon", site, det_dir), plot, rung)
# An apex's identity: its coordinates rounded to 1 mm.
lt_apex_key <- function(a) if (is.null(a) || !nrow(a)) character() else
  unique(sprintf("%.3f|%.3f|%.3f", a$x, a$y, a$z))

# The chance-null and census input files the analysis needs.
lt_inputs <- function(cfg, src) {
  jobs <- unique(src$job)
  list(null = unlist(lapply(cfg$tols, function(t) c(bs_null_file(jobs, t), bs_null_file(jobs, t, "delta")))),
       census = file.path(jobs, FW_CENSUS))
}

# Every arm's null cells at radius `tol` at its part's scored rungs, labelled.
# A repeated cell stops.
lt_read_null <- function(src, cfg, tol, reader) {
  x <- do.call(rbind, lapply(seq_len(nrow(src)), function(i) {
    z <- reader(bs_null_file(src$job[i], tol))
    z <- z[z$detector == src$detector[i] & z$rung %in% lt_scored(cfg, src$part[i]), , drop = FALSE]
    z$arm <- rep(src$arm[i], nrow(z)); z$part <- rep(src$part[i], nrow(z)); z
  }))
  dup <- duplicated(paste(x$part, x$arm, x$variant, lt_key(x)))
  if (any(dup)) stop("Repeated null cells at ", tol, " m: ", paste(utils::head(lt_key(x)[dup], 5), collapse = ", "))
  rownames(x) <- NULL
  x
}

# Every arm's census cells (all rungs its file holds), labelled.
lt_read_census <- function(src, reader) {
  x <- do.call(rbind, lapply(seq_len(nrow(src)), function(i) {
    z <- reader(file.path(src$job[i], FW_CENSUS))
    z <- z[z$detector == src$detector[i], setdiff(LT_CENSUS_COLS, "detector"), drop = FALSE]
    z$arm <- rep(src$arm[i], nrow(z)); z$part <- rep(src$part[i], nrow(z)); z
  }))
  dup <- duplicated(paste(x$part, x$arm, lt_key(x)))
  if (any(dup)) stop("Repeated census cells: ", paste(utils::head(lt_key(x)[dup], 5), collapse = ", "))
  rownames(x) <- NULL
  x
}

# Everything the checks and tables read. A missing null or census input stops
# unless ALLOW_MISSING=1, which leaves those inputs out (element `missing`).
lt_load <- function(cfg) {
  src <- lt_sources(cfg)
  D <- list(cfg = cfg, src = src, rows = lt_read_results(src, cfg$sites), parity = lt_read_parity(cfg),
            failures = lt_read_log(cfg, LT_FAILURES, c("site", "plot", "rung", "detector", "stage", "message")),
            warnings = lt_read_log(cfg, LT_WARNINGS, c("site", "plot", "rung", "detector", "message")),
            centroids = lt_read_centroids(cfg$job, cfg$sites), apex = lt_apex_reader(),
            read_null = lt_memo(lt_read_null_file), missing = list())
  need <- lt_inputs(cfg, src)
  for (k in names(need)) {
    miss <- need[[k]][!file.exists(need[[k]])]
    if (!length(miss)) next
    msg <- sprintf("%d %s input(s) missing:\n  %s", length(miss), k, paste(miss, collapse = "\n  "))
    if (!cfg$allow_missing) stop(msg, "\nALLOW_MISSING=1 leaves the ", k, " tables out")
    message(msg, "\nthe ", k, " tables are left out")
    D$missing[[k]] <- miss
  }
  if (is.null(D$missing[["null"]]))
    D$null_cells <- setNames(lapply(cfg$tols, function(t) lt_read_null(src, cfg, t, D$read_null)),
                             as.character(cfg$tols))
  if (is.null(D$missing[["census"]])) D$census <- lt_read_census(src, lt_memo(lt_read_census_file))
  D
}

## ---- failed cells ----------------------------------------------------------------------
# Cells of the failure log ("part::site::plot::rung"); cells of `x` listed there
# are removed for every arm.
lt_fkeys <- function(failures, parts = LT_PARTS)
  unique(lt_key(failures[failures$part %in% parts, , drop = FALSE], c("part", "site", "plot", "rung")))
lt_drop_failed <- function(x, failures) {
  if (!nrow(failures) || !nrow(x)) return(x)
  x[!lt_key(x, c("part", "site", "plot", "rung")) %in% lt_fkeys(failures), , drop = FALSE]
}
# The same cells in another part's frame (the QL2 native check reads both).
lt_drop_cells <- function(x, cells) x[!lt_key(x) %in% cells, , drop = FALSE]

# The analysis rows: every arm at its part's scored rungs, failed cells removed.
lt_observed_rows <- function(D, cfg = D$cfg) {
  x <- D$rows[(D$rows$part == "main" & D$rows$rung %in% lt_scored(cfg, "main")) |
                (D$rows$part == "ql2" & D$rows$rung %in% lt_scored(cfg, "ql2")), , drop = FALSE]
  x <- lt_drop_failed(x, D$failures)
  rownames(x) <- NULL
  x
}

## ---- checks ----------------------------------------------------------------------------
lt_check_row <- function(check, item, part, arm, job, cells, identical, within_slack, failed, detail, stops = TRUE)
  data.frame(check = check, item = item, part = part, arm = arm, job = job, cells = as.integer(cells),
             identical = as.integer(identical), within_slack = as.integer(within_slack),
             failed = as.integer(failed), stops = stops, detail = detail, stringsAsFactors = FALSE)
lt_head <- function(x, n = 3) if (length(x)) paste0("; ", paste(utils::head(x, n), collapse = "; ")) else ""
lt_tag <- function(prefix, x) if (length(x)) paste0(prefix, ": ", x) else character()

# 1. The parity rows repeat the paper's cells of the same raster at every rung
# of both parts (failed cells left out on both sides).
lt_check_raster <- function(D, cfg = D$cfg) {
  out <- list(); failing <- character()
  for (part in LT_PARTS) {
    rungs <- cfg$rungs[[part]]
    gone <- lt_fkeys(D$failures, part)
    for (a in c("chm_vwf", "chm_vwf_unsmoothed")) {
      s <- D$src[D$src$arm == a & D$src$part == part, ]
      ref <- D$rows[D$rows$arm == a & D$rows$part == part, , drop = FALSE]
      oth <- D$parity[D$parity$detector == a & D$parity$part == part, , drop = FALSE]
      ref <- lt_drop_failed(ref, D$failures); oth <- lt_drop_failed(oth, D$failures)
      r <- fw_compare_cells(ref, oth, rungs, LT_SLACK)
      f <- attr(r, "failing")
      out[[length(out) + 1]] <- lt_check_row(
        "raster", paste("parity", a, "against", s$name), part, a, lt_name(lt_job(cfg$runs, part)), r$cells,
        r$identical, r$within_slack, r$failed,
        paste0(sprintf("%s parity %s against %s at %s", LT_JOBS[[part]], a, s$name, paste(rungs, collapse = ",")),
               if (length(gone)) sprintf("; %d failed cells left out", length(gone)) else "", lt_head(f)))
      failing <- c(failing, lt_tag(paste("raster", part, a), f))
      out[[length(out) + 1]] <- lt_apex_count_row(
        "raster", paste("apex count n_apex of the parity", a, "against", s$name, "(reported)"), part, a,
        lt_name(lt_job(cfg$runs, part)), ref[ref$rung %in% rungs, , drop = FALSE],
        oth[oth$rung %in% rungs, , drop = FALSE])
    }
  }
  structure(do.call(rbind, out), failing = failing)
}

# 2. The QL2 job's native parity rows repeat the main job's; reported only:
# the lidaRtRee configurations' native cells in both job directories.
lt_check_ql2_native <- function(D, cfg = D$cfg) {
  gone <- sub("^[^:]*::", "", lt_fkeys(D$failures))
  out <- list(); failing <- character()
  for (a in c("chm_vwf", "chm_vwf_unsmoothed")) {
    m <- lt_drop_cells(D$parity[D$parity$detector == a & D$parity$part == "main", , drop = FALSE], gone)
    q <- lt_drop_cells(D$parity[D$parity$detector == a & D$parity$part == "ql2", , drop = FALSE], gone)
    r <- fw_compare_cells(m, q, "native", LT_SLACK)
    f <- attr(r, "failing")
    out[[length(out) + 1]] <- lt_check_row(
      "ql2_native", paste("native parity", a, "of the QL2 job against the main job"), "ql2", a,
      LT_JOBS[["ql2"]], r$cells, r$identical, r$within_slack, r$failed,
      paste0(sprintf("%s parity %s against %s at native", LT_JOBS[["ql2"]], a, LT_JOBS[["main"]]), lt_head(f)))
    failing <- c(failing, lt_tag(paste("ql2_native", a), f))
    out[[length(out) + 1]] <- lt_apex_count_row(
      "ql2_native",
      paste("apex count n_apex of the native parity", a, "of the QL2 job against the main job (reported)"),
      "ql2", a, LT_JOBS[["ql2"]], m[m$rung == "native", , drop = FALSE], q[q$rung == "native", , drop = FALSE])
  }
  for (a in LT_CONFIGS$arm) {
    pick <- function(part) lt_drop_cells(D$rows[D$rows$arm == a & D$rows$part == part & D$rows$rung == "native",
                                                c("site", "plot", "rung", "n_det", "TP", "tp_core"), drop = FALSE],
                                         gone)
    m <- merge(pick("main"), pick("ql2"), by = c("site", "plot", "rung"), suffixes = c(".main", ".ql2"))
    eq <- m$n_det.main == m$n_det.ql2 & m$TP.main == m$TP.ql2 & m$tp_core.main == m$tp_core.ql2
    one <- length(setdiff(union(lt_key(pick("main")), lt_key(pick("ql2"))), lt_key(m)))
    out[[length(out) + 1]] <- lt_check_row(
      "ql2_native", paste("native cells of", a, "in both job directories (reported)"), "ql2", a, LT_JOBS[["ql2"]],
      nrow(m), sum(eq), NA, sum(!eq),
      sprintf("%d of %d native cells with equal n_det, TP and tp_core; %d in one job only", sum(eq), nrow(m), one),
      stops = FALSE)
  }
  structure(do.call(rbind, out), failing = failing)
}

# 3. An apex directory per site carries the stamp of the sealed root; an
# unsealed root stops.
lt_check_stamp <- function(job, det_dir, root, sites = SITES) {
  if (!frozen_sealed(root)) stop("No sealed frozen root at ", root)
  ok <- vapply(sites, function(s) frozen_stamp_check(file.path(job, "neon", s, det_dir), root, strict = FALSE),
               logical(1))
  list(cells = length(ok), identical = sum(ok), failed = sum(!ok),
       detail = sprintf("%s/neon/<site>/%s %s", lt_name(job), det_dir,
                        if (all(ok)) paste("stamped at", paste(sites, collapse = ",")) else
                          paste("without the stamp of", lt_name(root), "at", paste(sites[!ok], collapse = ","))))
}
lt_check_stamps <- function(D, cfg = D$cfg) {
  out <- lapply(seq_len(nrow(D$src)), function(i) {
    s <- D$src[i, ]
    r <- lt_check_stamp(s$job, s$det_dir, s$root, cfg$sites)
    lt_check_row("root_stamp", paste(s$det_dir, "of", s$name), s$part, s$arm, s$name, r$cells, r$identical, NA,
                 r$failed, r$detail)
  })
  structure(do.call(rbind, out), failing = character())
}

# 4. Support of one part's analysis rows (failed cells already removed): at
# every rung each arm holds the plots of `ref` with the same reference counts.
# Attribute "differences" lists every absent, extra or differing cell.
lt_support_rows <- function(obs, part, rungs, arms = LT_ARMS, ref = LT_REFERENCE) {
  key <- paste(obs$site, obs$plot, sep = "::")
  rows <- list(); diffs <- character()
  for (a in arms) {
    cells <- 0L; bad <- character()
    for (r in rungs) {
      ia <- obs$arm == ref & obs$rung == r; ib <- obs$arm == a & obs$rung == r
      ka <- key[ia]; kb <- key[ib]; common <- intersect(ka, kb)
      ne <- obs$n_ref[ia][match(common, ka)] != obs$n_ref[ib][match(common, kb)]
      cells <- cells + length(union(ka, kb))
      bad <- c(bad, if (!length(ka)) sprintf("%s: no cells of %s at rung %s", a, ref, r),
               sprintf("%s: %s@%s absent", a, setdiff(ka, kb), r),
               sprintf("%s: %s@%s not held by %s", a, setdiff(kb, ka), r, ref),
               sprintf("%s: %s@%s n_ref %g, %g for %s", a, common[ne], r, obs$n_ref[ib][match(common[ne], kb)],
                       obs$n_ref[ia][match(common[ne], ka)], ref))
    }
    nb <- length(bad)
    rows[[length(rows) + 1]] <- lt_check_row(
      "support", paste("plots and n_ref against", ref), part, a, "", cells, max(cells - nb, 0L), NA, nb,
      if (nb) paste(utils::head(sub("^[^:]*: ", "", bad), 5), collapse = "; ") else
        sprintf("the plots and reference counts of %s at %s", ref, paste(rungs, collapse = ",")))
    diffs <- c(diffs, lt_tag(paste("support", part), bad))
  }
  structure(do.call(rbind, rows), failing = diffs)
}
lt_check_support <- function(obs, D, cfg = D$cfg) {
  out <- list(); failing <- character()
  for (part in LT_PARTS) {
    f <- D$failures[D$failures$part == part, , drop = FALSE]
    cells <- unique(lt_key(f))
    what <- vapply(cells, function(k) {
      z <- f[lt_key(f) == k, , drop = FALSE]
      sprintf("%s (%s)", k, paste(unique(paste(z$detector, z$stage)), collapse = ", "))
    }, "", USE.NAMES = FALSE)
    out[[length(out) + 1]] <- lt_check_row(
      "support", "failed cells removed for every arm (reported)", part, "all arms", LT_JOBS[[part]], length(cells),
      NA, NA, length(cells),
      if (length(cells)) paste("removed for every arm:", paste(what, collapse = "; ")) else "no failed cells",
      stops = FALSE)
    s <- lt_support_rows(obs[obs$part == part, , drop = FALSE], part, lt_scored(cfg, part))
    out[[length(out) + 1]] <- s
    failing <- c(failing, attr(s, "failing"))
  }
  structure(do.call(rbind, out), failing = failing)
}

# Whether a cell is above the benchmark's threshold (0.25 m raster, no
# smoothing): frdens >= 8, except at a stored 8.00, where the primary's
# raster resolution decides (frdens is rounded to 2 decimals).
lt_high <- function(frdens, chm_res) {
  at <- !is.na(frdens) & abs(frdens - LT_THRESHOLD) < 1e-9
  ifelse(at, !is.na(chm_res) & abs(chm_res - LT_RES[["high"]]) < 1e-9, frdens >= LT_THRESHOLD)
}

# 5. The configurations' apex sets, copied flags and raster resolutions in one
# part, cell by cell (failed cells left out). A configuration's raster is the
# primary's where its smoothing (smooth_below > 0) would not apply or its
# 0.5 m raster (res05) is the benchmark's: there it must be copied and its
# apexes the primary's; a configuration on the primary's raster with a higher
# hmin keeps a subset of the primary's apexes and is never copied.
lt_check_consistency <- function(D, part, cfg = D$cfg) {
  lt <- lt_drop_failed(D$rows[D$rows$part == part & D$rows$arm %in% LT_CONFIGS$arm, , drop = FALSE], D$failures)
  src <- D$src[D$src$part == part, , drop = FALSE]
  prim <- lt[lt$arm == LT_PRIMARY, , drop = FALSE]
  pk <- lt_key(prim)
  pc <- LT_CONFIGS[LT_CONFIGS$arm == LT_PRIMARY, ]
  apex_keys <- function(arm, site, plot, rung) {
    s <- src[src$arm == arm, ]
    a <- D$apex(lt_apex_path(s$job, site, s$det_dir, plot, rung))
    if (is.null(a)) NULL else lt_apex_key(a)
  }
  out <- list(); failing <- character()
  for (a in LT_CONFIGS$arm) {
    cf <- LT_CONFIGS[LT_CONFIGS$arm == a, ]
    x <- lt[lt$arm == a, , drop = FALSE]
    bad <- character()
    for (i in seq_len(nrow(x))) {
      cell <- lt_key(x[i, ]); j <- match(cell, pk)
      fr <- if (is.na(j)) x$frdens[i] else prim$frdens[j]
      high <- isTRUE(lt_high(fr, if (is.na(j)) NA else prim$chm_res[j]))
      shared <- (cf$smooth_below > 0 && high) || (cf$res05 && !high) ||
        (cf$smooth_below == 0 && !cf$res05)                 # the raster is the primary's
      want_copied <- a != LT_PRIMARY && shared && cf$hmin == pc$hmin
      want_res <- if (cf$res05) LT_RES[["low"]] else if (high) LT_RES[["high"]] else LT_RES[["low"]]
      own <- apex_keys(a, x$site[i], x$plot[i], x$rung[i])
      why <- c(if (is.na(fr)) "no frdens", if (is.null(own)) "no apex file",
               if (is.na(x$copied[i]) || x$copied[i] != want_copied) sprintf("copied %s, expected %s",
                                                                              x$copied[i], want_copied),
               if (is.na(x$chm_res[i]) || abs(x$chm_res[i] - want_res) > 1e-9)
                 sprintf("chm_res %s, expected %g (frdens %s)", x$chm_res[i], want_res, fr))
      if (a != LT_PRIMARY && shared) {
        pri <- if (is.na(j)) NULL else apex_keys(LT_PRIMARY, x$site[i], x$plot[i], x$rung[i])
        if (is.null(pri)) why <- c(why, "no primary apexes to compare") else if (!is.null(own)) {
          if (want_copied && !setequal(own, pri))
            why <- c(why, sprintf("apex set differs from %s (%d and %d apexes, %d shared)", LT_PRIMARY,
                                  length(own), length(pri), length(intersect(own, pri))))
          if (!want_copied && cf$hmin > pc$hmin && !all(own %in% pri))
            why <- c(why, sprintf("%d of %d apexes are not apexes of %s", sum(!own %in% pri), length(own),
                                  LT_PRIMARY))
        }
      }
      if (length(why)) bad <- c(bad, sprintf("%s %s", cell, paste(why, collapse = ", ")))
    }
    rule <- if (a == LT_PRIMARY) "never copied" else if (cf$hmin > pc$hmin)
      sprintf("apexes within %s's, never copied", LT_PRIMARY) else if (cf$smooth_below > 0)
        sprintf("copied with %s's apexes where frdens >= %g, else not copied", LT_PRIMARY, LT_THRESHOLD) else
          sprintf("copied with %s's apexes where frdens < %g, else not copied", LT_PRIMARY, LT_THRESHOLD)
    out[[length(out) + 1]] <- lt_check_row(
      "consistency", rule, part, a, LT_JOBS[[part]], nrow(x), nrow(x) - length(bad), NA, length(bad),
      paste0(sprintf("%d cells", nrow(x)), lt_head(bad)))
    failing <- c(failing, lt_tag(paste("consistency", part, a), bad))
  }
  structure(do.call(rbind, out), failing = failing)
}

# 6. Package versions, seed salt and seeds of lidaRtRee rows, per row; the
# seed of a cell is seed_for(site, plot, rung, salt) with rung NA for native.
lt_package_bad <- function(x, salt = 0L) {
  want <- mapply(function(s, p, r) seed_for(s, p, if (r == "native") NA else r, salt = salt), x$site, x$plot,
                 x$rung, USE.NAMES = FALSE)
  why <- paste0(
    ifelse(x$lt_version %in% LT_VERSION, "", sprintf(" lt_version %s;", x$lt_version)),
    ifelse(x$imager_version %in% LT_IMAGER_VERSION, "", sprintf(" imager_version %s;", x$imager_version)),
    ifelse(!is.na(x$seed_salt) & x$seed_salt == salt, "", sprintf(" seed_salt %s;", x$seed_salt)),
    ifelse(!is.na(x$seed) & x$seed == want, "", sprintf(" seed %s, expected %s;", x$seed, want)))
  ifelse(nzchar(why), paste0(lt_key(x), why), NA_character_)
}
lt_check_package <- function(D, cfg = D$cfg) {
  out <- list(); failing <- character()
  for (part in LT_PARTS) for (a in LT_CONFIGS$arm) {
    x <- D$rows[D$rows$part == part & D$rows$arm == a, , drop = FALSE]
    bad <- stats::na.omit(lt_package_bad(x, 0L))
    out[[length(out) + 1]] <- lt_check_row(
      "package", sprintf("lidaRtRee %s, imager %s, seed salt 0, seeds", LT_VERSION, LT_IMAGER_VERSION), part, a,
      LT_JOBS[[part]], nrow(x), nrow(x) - length(bad), NA, length(bad), paste0(sprintf("%d rows", nrow(x)),
                                                                                 lt_head(bad)))
    failing <- c(failing, lt_tag(paste("package", part, a), bad))
  }
  structure(do.call(rbind, out), failing = failing)
}

# Ties cells derived from the persisted apexes (`cells`: null or census) to the
# result rows `obs` of the same arm, site, plot and rung: `cols` maps a column
# of the cells to the result-row column it must equal. With `complete`, every
# row of `obs` needs a cell. Counts the cells compared, those that tie and the
# failed ones (attribute "failing" lists them).
lt_tie <- function(cells, obs, cols, complete = TRUE) {
  key <- function(z) paste(z$arm, lt_key(z), sep = "::")
  kc <- key(cells); ko <- key(obs)
  i <- match(kc, ko)
  bad <- is.na(i); msg <- if (any(bad)) paste(kc[bad], "has no result row") else character()
  for (k in names(cols)) {
    a <- cells[[k]]; b <- obs[[cols[[k]]]][i]
    d <- !is.na(i) & (is.na(a) | is.na(b) | abs(a - b) > 1e-9)
    if (any(d)) msg <- c(msg, sprintf("%s %s %g, result row %s %g", kc[d], k, a[d], cols[[k]], b[d]))
    bad <- bad | d
  }
  lack <- if (complete) setdiff(ko, kc) else character()
  if (length(lack)) msg <- c(msg, paste(lack, "has no cell"))
  structure(list(cells = length(kc) + length(lack), identical = sum(!bad), failed = sum(bad) + length(lack)),
            failing = msg)
}

# The corrected F1 of `detectors` recomputed from a job directory's null cells
# at radius `tol` as paper_sensitivity.R pools them: per rung, on the plots
# every detector and variant of the file holds, with the resamples of those
# plots (bs_corrected_rung; one call per rung for all the detectors, which
# changes nothing since they share the plots). Rows scope, rung, detector,
# estimate, lower, upper of F1_corrected.
lt_null_scores <- function(job, tol, rungs, detectors, reader) {
  all <- reader(bs_null_file(job, tol))
  out <- do.call(rbind, lapply(rungs, function(r) {
    x <- all[all$rung == r, , drop = FALSE]
    key <- paste(x$site, x$plot, sep = "::")
    common <- Reduce(intersect, lapply(split(key, paste(x$variant, x$detector)), unique))
    xa <- x[x$detector %in% detectors & key %in% common, , drop = FALSE]
    both <- vapply(split(xa$variant, xa$detector), function(v) setequal(v, c("baseline", "null")), logical(1))
    xa <- xa[xa$detector %in% names(both)[both], , drop = FALSE]
    if (!nrow(xa)) return(NULL)
    sc <- bs_corrected_rung(xa, refs = character(), scopes = BS_SCOPES)$scores
    sc[sc$metric == "F1_corrected", c("scope", "rung", "detector", "estimate", "lower", "upper")]
  }))
  if (is.null(out)) data.frame(scope = character(), rung = character(), detector = character(),
                               estimate = numeric(), lower = numeric(), upper = numeric()) else out
}

# One arm's corrected F1 (`scores`, lt_null_scores of its job) against the
# job's own summary (null*_delta.csv, stratum all, F1_scaled) for every scope
# of BS_SCOPES the summary holds; five sites is required at every rung.
lt_null_summary <- function(s, tol, rungs, scores) {
  ref <- bs_null_reference(s$job, tol, rungs, label = if (s$detector == "chm_vwf") s$arm else "chm_vwf")$delta
  ref <- ref[ref$detector == s$arm & ref$scope %in% names(BS_SCOPES), c("scope", "rung", "estimate", "lower",
                                                                         "upper"), drop = FALSE]
  ours <- scores[scores$detector == s$detector, c("scope", "rung", "estimate", "lower", "upper"), drop = FALSE]
  m <- merge(ours, ref, by = c("scope", "rung"), all = TRUE, suffixes = c("", ".ref"))
  d <- pmax(abs(m$estimate - m$estimate.ref), abs(m$lower - m$lower.ref), abs(m$upper - m$upper.ref))
  ok <- !is.na(d) & d <= BS_TOL
  msg <- sprintf("%s %s@%s corrected F1 %s, summary %s", s$arm, m$scope, m$rung, format(m$estimate, digits = 12),
                 format(m$estimate.ref, digits = 12))[!ok]
  five <- setdiff(rungs, m$rung[m$scope == "five sites" & !is.na(m$estimate) & !is.na(m$estimate.ref)])
  msg <- c(msg, if (length(five)) sprintf("%s: no five-site corrected F1 on both sides at rung %s", s$arm, five))
  structure(list(cells = nrow(m), identical = sum(ok), failed = sum(!ok) + length(five),
                 max_diff = if (any(!is.na(d))) max(d, na.rm = TRUE) else NA_real_), failing = msg)
}

# Census support of one arm in one part (failed cells removed): exactly the
# part's levels, at each the plots, n_ref and support_id of `ref`.
lt_census_support <- function(cen, a, rungs, ref = LT_REFERENCE) {
  x <- cen[cen$arm == a, , drop = FALSE]; y <- cen[cen$arm == ref, , drop = FALSE]
  bad <- sprintf("%s: census cells at an unexpected rung %s", a, setdiff(unique(x$rung), rungs))
  cells <- 0L
  for (r in rungs) {
    xr <- x[x$rung == r, , drop = FALSE]; yr <- y[y$rung == r, , drop = FALSE]
    if (!nrow(xr)) bad <- c(bad, sprintf("%s: no census cells at rung %s", a, r))
    m <- merge(yr[c("site", "plot", "n_ref", "support_id")], xr[c("site", "plot", "n_ref", "support_id")],
               by = c("site", "plot"), all = TRUE, suffixes = c(".ref", ""))
    cells <- cells + nrow(m)
    cell <- sprintf("%s: %s::%s@%s", a, m$site, m$plot, r)
    both <- !is.na(m$n_ref) & !is.na(m$n_ref.ref)
    lab <- function(sel, what) if (any(sel)) paste(cell[sel], what) else character()
    bad <- c(bad, lab(is.na(m$n_ref), "absent"), lab(is.na(m$n_ref.ref), paste("not held by", ref)),
             lab(both & m$n_ref != m$n_ref.ref, "differs in n_ref"),
             lab(both & m$support_id != m$support_id.ref, "differs in support_id"))
  }
  structure(list(cells = cells, identical = max(cells - length(bad), 0L), failed = length(bad)), failing = bad)
}

# 7. Ties of the null and census cells to the result rows, the null summaries
# and the census support. Rows with stops = FALSE name inputs left out.
lt_check_ties <- function(D, obs, cfg = D$cfg) {
  out <- list(); failing <- character()
  add <- function(item, part, arm, job, r, detail) {
    out[[length(out) + 1]] <<- lt_check_row("ties", item, part, arm, job, r$cells, r$identical, NA, r$failed,
                                            paste0(detail, lt_head(attr(r, "failing"))))
    failing <<- c(failing, lt_tag(paste("ties", item, part, arm), attr(r, "failing")))
  }
  for (k in names(D$missing))
    out[[length(out) + 1]] <- lt_check_row("ties", paste(k, "inputs missing (reported)"), "", "all arms", "",
                                           length(D$missing[[k]]), NA, NA, length(D$missing[[k]]),
                                           paste("left out (ALLOW_MISSING=1):", paste(D$missing[[k]], collapse = "; ")),
                                           stops = FALSE)
  for (tol in names(D[["null_cells"]])) {
    t <- as.numeric(tol)
    cells <- lt_drop_failed(D[["null_cells"]][[tol]], D$failures)
    cols <- c(n_ref = "n_ref", n_det = "n_det", if (t == 4) c(TP = "TP", tp_core = "tp_core"))
    jobs <- unique(D$src[c("job", "part")])
    scores <- lapply(seq_len(nrow(jobs)), function(i)
      lt_null_scores(jobs$job[i], t, lt_scored(cfg, jobs$part[i]),
                     unique(D$src$detector[D$src$job == jobs$job[i]]), D$read_null))
    for (part in LT_PARTS) for (a in LT_ARMS) {
      s <- D$src[D$src$arm == a & D$src$part == part, ]
      cc <- cells[cells$arm == a & cells$part == part, , drop = FALSE]
      base <- cc[cc$variant == "baseline", , drop = FALSE]
      r <- lt_tie(base, obs[obs$arm == a & obs$part == part, , drop = FALSE], cols)
      # Every observed cell has its null variant, and no null cell lacks one.
      kb <- lt_key(base); kn <- lt_key(cc[cc$variant == "null", , drop = FALSE])
      nv <- c(lt_tag(paste(a, "no null variant"), setdiff(kb, kn)), lt_tag(paste(a, "null without observed"),
                                                                          setdiff(kn, kb)))
      attr(r, "failing") <- c(attr(r, "failing"), nv)
      r$failed <- r$failed + length(nv); r$identical <- max(r$identical - length(nv), 0L)
      add(sprintf("null cells at %g m against the result rows", t), part, a, s$name, r,
          sprintf("%s of %s (%s)", basename(bs_null_file(s$job, t)), s$name, paste(names(cols), collapse = ", ")))
      rs <- lt_null_summary(s, t, lt_scored(cfg, part), scores[[which(jobs$job == s$job & jobs$part == part)]])
      add(sprintf("corrected F1 at %g m against the job's null summary", t), part, a, s$name, rs,
          sprintf("%s of %s: max |diff| %.2g", basename(bs_null_file(s$job, t, "delta")), s$name, rs$max_diff))
    }
  }
  if (!is.null(D[["census"]])) {
    cen <- lt_drop_failed(D[["census"]], D$failures)
    for (part in LT_PARTS) for (a in LT_ARMS) {
      s <- D$src[D$src$arm == a & D$src$part == part, ]
      cp <- cen[cen$part == part, , drop = FALSE]
      r <- lt_tie(cp[cp$arm == a, , drop = FALSE], obs[obs$arm == a & obs$part == part, , drop = FALSE],
                  c(rect_n_ref = "n_ref", rect_n_det = "n_det", rect_TP = "TP"), complete = FALSE)
      add("census nominal-box counts against the result rows", part, a, s$name, r,
          sprintf("%s of %s (rect_n_ref, rect_n_det, rect_TP)", basename(FW_CENSUS), s$name))
      add("census support against chm_vwf", part, a, s$name, lt_census_support(cp, a, lt_scored(cfg, part)),
          sprintf("levels %s; plots, n_ref and support_id of %s", paste(lt_scored(cfg, part), collapse = ","),
                  LT_REFERENCE))
    }
  }
  structure(if (length(out)) do.call(rbind, out) else
    lt_check_row("ties", "", "", "", "", 0, 0, NA, 0, "")[0, ], failing = failing)
}

## ---- added after the first score: the matched height cutoff ------------------------
# One cell's counts as the drivers score them: score_plot at radius `tol` on the
# nominal core, tp_core = round(precision * n_det) (0 without detections).
lt_score_cell <- function(stems, det, cx, cy, ph, tol = LT_CUTOFF_TOL) {
  sc <- score_plot(stems, det, tol_xy = tol, core_cx = cx, core_cy = cy, core_half = ph)
  c(n_ref = sc$n_ref, n_det = sc$n_det, TP = sc$TP, tp_core = if (sc$n_det > 0) round(sc$precision * sc$n_det) else 0)
}

# Re-scores the persisted apexes of the analysis cells of `arms` against the
# field stems, as the drivers score them: the stems of the declared population
# (frozen_scope(<job>, site, A, gt)$gt, from the job's ground_truth_stems.csv
# and its sealed root) inside the plot core box of the job's plot centroids,
# once with every apex (cutoff 2) and once with the apexes of z >= z_min only
# (cutoff 5). An apex directory without its root's stamp, or a missing apex
# file, gives NA counts and a `problem` instead of a score. Returns one row per
# cell and cutoff: arm, part, site, plot, rung, cutoff, n_ref, n_det, TP,
# tp_core, problem.
lt_rescore <- function(obs, D, arms = LT_CUTOFF_ARMS, z_min = LT_CUTOFF_Z, tol = LT_CUTOFF_TOL) {
  x <- obs[obs$arm %in% arms, , drop = FALSE]
  key <- function(...) paste(..., sep = "\r")
  part_of <- function(k) strsplit(k, "\r", fixed = TRUE)[[1]]
  stems_of <- lt_memo(function(k) {
    p <- part_of(k)
    gt <- utils::read.csv(file.path(p[1], "neon", p[2], "ground_truth_stems.csv"), stringsAsFactors = FALSE)
    frozen_scope(p[1], p[2], list(FROZEN_ROOT = p[3]), gt)$gt
  })
  centroids_of <- lt_memo(function(k) { p <- part_of(k); lt_read_centroids(p[1], p[2]) })
  stamped <- lt_memo(function(k) { p <- part_of(k); frozen_stamp_check(p[1], p[2], strict = FALSE) })
  si <- match(paste(x$arm, x$part), paste(D$src$arm, D$src$part))
  if (nrow(x)) cat(sprintf("re-scoring %d cells of %d arms at cutoffs %s\n", nrow(x), length(unique(x$arm)),
                           paste(LT_CUTOFFS, collapse = " and ")))
  out <- lapply(seq_len(nrow(x)), function(i) {
    s <- D$src[si[i], ]
    dir <- file.path(s$job, "neon", x$site[i], s$det_dir)
    row <- function(counts, problem) data.frame(
      arm = x$arm[i], part = x$part[i], site = x$site[i], plot = x$plot[i], rung = x$rung[i], cutoff = LT_CUTOFFS,
      n_ref = counts[, "n_ref"], n_det = counts[, "n_det"], TP = counts[, "TP"], tp_core = counts[, "tp_core"],
      problem = problem, stringsAsFactors = FALSE)
    none <- matrix(NA_real_, 2, 4, dimnames = list(NULL, c("n_ref", "n_det", "TP", "tp_core")))
    if (!stamped(key(dir, s$root))) return(row(none, paste(dir, "lacks the stamp of", lt_name(s$root))))
    det <- D$apex(lt_apex_path(s$job, x$site[i], s$det_dir, x$plot[i], x$rung[i]))
    if (is.null(det)) return(row(none, "no apex file"))
    ce <- centroids_of(key(s$job, x$site[i]))
    j <- match(x$plot[i], ce$plot)
    if (is.na(j)) return(row(none, "no plot centroid"))
    cx <- ce$easting[j]; cy <- ce$northing[j]; ph <- plot_half(ce$plotType[j])
    gt <- stems_of(key(s$job, x$site[i], s$root))
    stems <- gt[gt$plotID == x$plot[i] & abs(gt$E - cx) <= ph & abs(gt$N - cy) <= ph, , drop = FALSE]
    row(rbind(lt_score_cell(stems, det, cx, cy, ph, tol),
              lt_score_cell(stems, det[det$z >= z_min, , drop = FALSE], cx, cy, ph, tol)), NA_character_)
  })
  x <- do.call(rbind, out)
  if (is.null(x)) x <- data.frame(arm = character(), part = character(), site = character(), plot = character(),
                                  rung = character(), cutoff = numeric(), n_ref = numeric(), n_det = numeric(),
                                  TP = numeric(), tp_core = numeric(), problem = character())
  rownames(x) <- NULL
  x
}

# 8. The cutoff 2 re-score (every apex) repeats each arm's result rows, cell by
# cell: n_ref, n_det, TP and tp_core.
lt_check_rescore <- function(rs, obs) {
  out <- list(); failing <- character()
  c2 <- rs[rs$cutoff == 2, , drop = FALSE]
  for (part in LT_PARTS) for (a in LT_CUTOFF_ARMS) {
    z <- c2[c2$arm == a & c2$part == part, , drop = FALSE]
    r <- lt_tie(z, obs[obs$arm == a & obs$part == part, , drop = FALSE],
                c(n_ref = "n_ref", n_det = "n_det", TP = "TP", tp_core = "tp_core"))
    # A cell that could not be scored is listed with its reason, first.
    bad <- z[!is.na(z$problem), , drop = FALSE]
    pk <- paste(a, lt_key(bad), sep = "::")
    f <- attr(r, "failing")
    f <- c(if (nrow(bad)) paste(pk, bad$problem), f[!sub(" .*", "", f) %in% pk])
    out[[length(out) + 1]] <- lt_check_row(
      "rescore", paste("every persisted apex re-scored against the result rows,", LT_ADDED), part, a,
      LT_JOBS[[part]], r$cells, r$identical, NA, r$failed,
      paste0(sprintf("%d cells (n_ref, n_det, TP, tp_core)", r$cells), lt_head(f)))
    failing <- c(failing, lt_tag(paste("rescore", part, a), f))
  }
  structure(do.call(rbind, out), failing = failing)
}

# Greatest common divisor of whole numbers (NA left out; 0 when all are 0).
lt_gcd <- function(v) {
  v <- abs(round(v[!is.na(v)]))
  Reduce(function(a, b) { while (b > 0) { r <- a %% b; a <- b; b <- r }; a }, v, 0)
}

# 9. The null cells hold means over exactly LT_NULL_K shifts: in every null
# cells file read (each job directory and radius), each of the eight counts of
# the null variant of the arms read from it, at the part's scored rungs, times
# LT_NULL_K is a whole number, and the greatest common divisor of these whole
# numbers over the file is 1. Means over K shifts with K a proper divisor of
# LT_NULL_K share the divisor LT_NULL_K / K; K not dividing LT_NULL_K fails the
# first condition. One row per file: failed counts the cells that are not whole
# numbers, or every cell when the divisor is not 1.
lt_check_null_shifts <- function(D, cfg = D$cfg, k = LT_NULL_K) {
  if (is.null(D[["null_cells"]])) return(NULL)
  cols <- c("n_ref", "n_det", "TP", "tp_core", "n_over", "tp_over", "n_under", "tp_under")
  jobs <- unique(D$src[c("job", "part", "name")])
  out <- list(); failing <- character()
  for (tol in cfg$tols) for (i in seq_len(nrow(jobs))) {
    f <- bs_null_file(jobs$job[i], tol)
    s <- D$src[D$src$job == jobs$job[i] & D$src$part == jobs$part[i], , drop = FALSE]
    x <- D$read_null(f)
    x <- x[x$variant == "null" & x$detector %in% s$detector & x$rung %in% lt_scored(cfg, jobs$part[i]), ,
           drop = FALSE]
    off <- vapply(cols, function(cl) abs(x[[cl]] * k - round(x[[cl]] * k)) > 1e-6 | is.na(x[[cl]]),
                  logical(nrow(x)))
    off <- matrix(off, nrow(x))
    bad <- rowSums(off) > 0
    msg <- if (any(bad)) sprintf("%s::%s %s", x$detector[bad], lt_key(x[bad, , drop = FALSE]),
                                 apply(off[bad, , drop = FALSE], 1, function(r) paste(cols[r], collapse = ","))) else
      character()
    div <- lt_gcd(unlist(lapply(cols, function(cl) x[[cl]] * k)))
    if (div != 1) msg <- c(sprintf("the null counts times %d share the divisor %g", k, div), msg)
    out[[length(out) + 1]] <- lt_check_row(
      "null_shifts", sprintf("null counts times %d are whole numbers with common divisor 1 (%s)", k, basename(f)),
      jobs$part[i], paste(unique(s$arm), collapse = ","), jobs$name[i], nrow(x),
      if (div == 1) sum(!bad) else 0L, NA, if (div == 1) sum(bad) else nrow(x),
      paste0(sprintf("%s of %s: %d null cells, %d not whole numbers times %d; common divisor %g", basename(f),
                     jobs$name[i], nrow(x), sum(bad), k, div), lt_head(msg)))
    failing <- c(failing, lt_tag(paste("null_shifts", jobs$name[i], tol), msg))
  }
  structure(do.call(rbind, out), failing = failing)
}

# Every check; attribute "observed" holds the analysis rows, "rescored" the
# re-scored cells of the matched cutoff, "failing" the failing cells.
lt_checks <- function(D, cfg = D$cfg) {
  obs <- lt_observed_rows(D, cfg)
  rs <- lt_rescore(obs, D)
  parts <- list(lt_check_raster(D, cfg), lt_check_ql2_native(D, cfg), lt_check_stamps(D, cfg),
                lt_check_support(obs, D, cfg), lt_check_consistency(D, "main", cfg),
                lt_check_consistency(D, "ql2", cfg), lt_check_package(D, cfg), lt_check_ties(D, obs, cfg),
                lt_check_rescore(rs, obs), lt_check_null_shifts(D, cfg))
  chk <- do.call(rbind, parts)
  rownames(chk) <- NULL
  structure(chk[LT_CHECK_COLS], failing = unlist(lapply(parts, attr, "failing")), observed = obs, rescored = rs)
}

# Pooled scores of one rung's re-scored cells (every arm and cutoff on the
# plots of W) per scope, and the differences of LT_CUTOFF_PAIRS; a group is
# arm@cutoff, and W is the rung's resamples, so everything pairs with the
# observed tables.
lt_cutoff_rung <- function(x, W, scopes = BS_SCOPES, pairs = LT_CUTOFF_PAIRS) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  x$grp <- paste0(x$arm, "@", x$cutoff)
  x$tp_core[x$n_det == 0] <- 0
  site_of <- sub("::.*", "", rownames(W))
  g <- function(a, k) paste0(a, "@", k, "|", r)
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    s <- mt_boot_scores(xs, W[keep, , drop = FALSE], c("grp", "rung"))
    e <- mt_intervals(s)
    tpc <- tapply(xs$tp_core, xs$grp, sum)
    est[[sc]] <- data.frame(scope = sc, rung = r, arm = sub("@.*", "", e$grp),
                            cutoff = as.numeric(sub(".*@", "", e$grp)), n_plots = e$n_plots, n_ref = e$n_ref,
                            n_det = e$n_det, TP = e$TP,
                            tp_core = as.numeric(tpc[e$grp]), metric = e$metric, estimate = e$estimate,
                            lower = e$lower, upper = e$upper, stringsAsFactors = FALSE)
    nd <- setNames(s$estimate$n_det, s$groups)
    con[[sc]] <- do.call(rbind, lapply(seq_len(nrow(pairs)), function(i) do.call(rbind, lapply(LT_METRICS, function(m) {
      p <- pairs[i, ]
      from <- g(p$reference, p$reference_cutoff); to <- g(p$arm, p$arm_cutoff)
      ct <- mt_contrast(s, from, to, m)
      data.frame(scope = sc, rung = r, n_plots = sum(keep), reference = p$reference,
                 reference_cutoff = p$reference_cutoff, arm = p$arm, arm_cutoff = p$arm_cutoff, metric = m,
                 estimate = ct$estimate, lower = ct$lower, upper = ct$upper, det_ratio = unname(nd[to] / nd[from]),
                 stringsAsFactors = FALSE)
    }))))
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

# Prints the failed checks' cells and stops when any check failed.
lt_assert_checks <- function(chk) {
  bad <- chk[chk$stops & chk$failed > 0, , drop = FALSE]
  if (!nrow(bad)) return(invisible(TRUE))
  f <- attr(chk, "failing")
  if (length(f)) cat("failing cells (first 40):\n", paste0("  ", utils::head(f, 40), "\n"), sep = "")
  stop(nrow(bad), " check row(s) failed: ", paste(unique(paste(bad$check, bad$part, bad$arm)), collapse = ", "))
}

## ---- pooled scores and differences -----------------------------------------------------
# Each pair of `pairs` present in the score set `s` (groups arm|rung at rung
# `r`): arm minus reference in `metrics`, paired over the draws, with the ratio
# of their pooled detections. A pair whose groups are missing stops.
lt_contrasts <- function(s, r, pairs = LT_PAIRS, metrics = LT_METRICS) {
  nd <- setNames(s$estimate$n_det, s$estimate$arm)
  do.call(rbind, lapply(seq_len(nrow(pairs)), function(i) do.call(rbind, lapply(metrics, function(m) {
    a <- pairs$arm[i]; ref <- pairs$reference[i]
    ct <- mt_contrast(s, paste(ref, r, sep = "|"), paste(a, r, sep = "|"), m)
    data.frame(reference = ref, arm = a, metric = m, estimate = ct$estimate, lower = ct$lower, upper = ct$upper,
               det_ratio = unname(nd[a] / nd[ref]), stringsAsFactors = FALSE)
  }))))
}

# Pooled recall, precision and F1 of one rung's rows (every arm on the plots of
# W) per scope, with the summed matched core detections, and the differences of
# `pairs`; a scope takes W's rows of its sites.
lt_pool_rung <- function(x, W, scopes, pairs = LT_PAIRS) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  x$tp_core[x$n_det == 0] <- 0
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    s <- mt_boot_scores(xs, W[keep, , drop = FALSE], c("arm", "rung"))
    e <- mt_intervals(s)
    tpc <- tapply(xs$tp_core, xs$arm, sum)
    est[[sc]] <- data.frame(scope = sc, rung = r, arm = e$arm, n_plots = e$n_plots, n_ref = e$n_ref,
                            n_det = e$n_det, TP = e$TP, tp_core = as.numeric(tpc[e$arm]), metric = e$metric,
                            estimate = e$estimate, lower = e$lower, upper = e$upper, stringsAsFactors = FALSE)
    con[[sc]] <- cbind(data.frame(scope = sc, rung = r, n_plots = sum(keep), stringsAsFactors = FALSE),
                       lt_contrasts(s, r, pairs))
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

# The observed tables of one rung, with the median first-return density of the
# primary configuration's cells in each scope.
lt_observed_rung <- function(x, W, scopes = LT_SCOPES, pairs = LT_PAIRS) {
  p <- lt_pool_rung(x, W, scopes, pairs)
  prim <- x[x$arm == LT_PRIMARY, , drop = FALSE]
  pul <- vapply(scopes, function(s) stats::median(prim$frdens[prim$site %in% s]), numeric(1))
  p$est$pulses_m2 <- unname(pul[p$est$scope])
  list(est = p$est[LT_POOLED_COLS], con = p$con)
}

# The reading of an interval of lidaRtRee minus a reference.
lt_read_interval <- function(lower, upper)
  ifelse(is.na(lower) | is.na(upper), NA_character_,
         ifelse(lower > 0, LT_READINGS[["higher"]], ifelse(upper < 0, LT_READINGS[["lower"]], LT_READINGS[["none"]])))

# The reading column: set for the primary comparison only (lidartree minus
# chm_vwf, F1, five sites), "" elsewhere.
lt_reading <- function(con) {
  sel <- con$scope == "five sites" & con$arm == LT_PRIMARY & con$reference == LT_REFERENCE & con$metric == "F1"
  con$reading <- ""
  con$reading[sel] <- lt_read_interval(con$lower[sel], con$upper[sel])
  con
}

# The six primary differences with Bonferroni-adjusted percentile intervals:
# level 1 - alpha / m over the m differences, from `n_boot` resamples of each
# level's plots (seed MT_SEED), quantile type 7 at alpha / (2m) and
# 1 - alpha / (2m); the estimate and 95% interval are those of `con`.
lt_primary_adjusted <- function(obs, con, n_boot = LT_ADJ_N_BOOT, seed = MT_SEED, alpha = LT_ALPHA) {
  k <- con[con$scope == "five sites" & con$arm == LT_PRIMARY & con$reference == LT_REFERENCE &
             con$metric == "F1", , drop = FALSE]
  m <- nrow(k)
  if (!m) stop("No primary differences to adjust")
  q <- c(alpha / (2 * m), 1 - alpha / (2 * m))
  out <- lapply(intersect(BS_ORDER, k$rung), function(r) {
    i <- which(k$rung == r)
    x <- obs[obs$rung == r & obs$arm %in% c(LT_REFERENCE, LT_PRIMARY), , drop = FALSE]
    W <- mt_plot_weights(x$site, x$plot, n_boot, seed)
    s <- mt_boot_scores(x, W, c("arm", "rung"))
    from <- paste(LT_REFERENCE, r, sep = "|"); to <- paste(LT_PRIMARY, r, sep = "|")
    if (abs(mt_contrast(s, from, to, "F1")$estimate - k$estimate[i]) > BS_TOL)
      stop("The primary difference at level ", r, " differs from the contrasts")
    d <- s$draws$F1[, to] - s$draws$F1[, from]; d <- d[is.finite(d)]
    adj <- unname(stats::quantile(d, q, type = 7))
    data.frame(rung = r, n_plots = k$n_plots[i], estimate = k$estimate[i], lower = k$lower[i],
               upper = k$upper[i], adj_lower = adj[1], adj_upper = adj[2], adj_level = 1 - alpha / m,
               adj_n_boot = n_boot, comparisons = m, share_below_zero = mean(d < 0),
               adjusted_reading = lt_read_interval(adj[1], adj[2]), stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

# Crown-class recall of one rung's rows with the rung's resamples W: per scope
# and stratum, each arm's recall pooled from round(rec * n) per class
# (mt_stratum_rows), and the differences of `pairs`.
lt_strata_rung <- function(x, W, scopes = BS_SCOPES, pairs = LT_PAIRS, strata = LT_STRATA) {
  x$detector <- x$arm
  st <- mt_stratum_rows(x)
  if (is.null(st)) stop("The result rows lack the crown-class columns")
  st$arm <- st$detector
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    for (k in strata) {
      s <- mt_boot_scores(st[st$stratum == k & st$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                          c("arm", "rung"))
      e <- mt_intervals(s, "recall")
      est[[length(est) + 1]] <- data.frame(scope = sc, rung = r, arm = e$arm, stratum = k, n_plots = e$n_plots,
                                           n_ref = e$n_ref, TP = e$TP, estimate = e$estimate, lower = e$lower,
                                           upper = e$upper, stringsAsFactors = FALSE)
      con[[length(con) + 1]] <- do.call(rbind, lapply(seq_len(nrow(pairs)), function(i) {
        ct <- mt_contrast(s, paste(pairs$reference[i], r, sep = "|"), paste(pairs$arm[i], r, sep = "|"), "recall")
        data.frame(scope = sc, rung = r, n_plots = sum(keep), reference = pairs$reference[i], arm = pairs$arm[i],
                   stratum = k, estimate = ct$estimate, lower = ct$lower, upper = ct$upper,
                   stringsAsFactors = FALSE)
      }))
    }
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

# Added after the first score: the interaction of the detector with the
# baseline's smoothing rule, per scope and metric on the level's resamples W,
# paired per draw: (lidartree minus chm_vwf_unsmoothed) minus
# (lidartree_smoothed minus chm_vwf), each pair searching one raster.
lt_interaction_rung <- function(x, W, scopes = BS_SCOPES, metrics = LT_METRICS) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  g <- function(a) paste(a, r, sep = "|")
  do.call(rbind, lapply(names(scopes), function(sc) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) return(NULL)
    s <- mt_boot_scores(x[x$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE], c("arm", "rung"))
    do.call(rbind, lapply(metrics, function(m) {
      E <- s$estimate[[m]]; names(E) <- s$groups; D <- s$draws[[m]]
      dd <- function(a, b) list(e = E[[g(a)]] - E[[g(b)]], d = D[, g(a)] - D[, g(b)])
      p <- dd(LT_INTERACTION[["pit_filled"]][1], LT_INTERACTION[["pit_filled"]][2])
      q <- dd(LT_INTERACTION[["smoothed"]][1], LT_INTERACTION[["smoothed"]][2])
      cbind(data.frame(scope = sc, rung = r, n_plots = sum(keep), metric = m, estimate = p$e - q$e,
                       stringsAsFactors = FALSE), mt_interval(p$d - q$d)[c("lower", "upper")])
    }))
  }))
}

## ---- chance agreement --------------------------------------------------------------
# Every arm's null cells of one rung must cover exactly `plots` ("site::plot")
# in both variants; stops otherwise.
lt_null_cover <- function(x, plots, arms = LT_ARMS) {
  r <- paste(unique(x$rung), collapse = ",")
  key <- paste(x$site, x$plot, sep = "::")
  want <- as.vector(outer(c("baseline", "null"), arms, paste, sep = "|"))
  sets <- split(key, factor(paste(x$variant, x$arm, sep = "|"), levels = want))
  bad <- names(sets)[!vapply(sets, function(s) setequal(s, plots), logical(1))]
  if (length(bad)) stop("At level ", r, " the null cells of ", paste(bad, collapse = ", "),
                        " cover other plots than the scored result rows")
  invisible(TRUE)
}

# Corrected F1 of one rung's null cells (bs_corrected_rung: the resamples of
# the level's plots, null counts the cell means over the shifts, corrected F1
# (F1 - null F1) / (1 - null F1) per draw) and the differences of `pairs` in
# observed and corrected F1, after the coverage check.
lt_corrected_rung <- function(x, plots, scopes = BS_SCOPES, pairs = LT_PAIRS, n_boot = MT_N_BOOT,
                              seed = MT_SEED) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  lt_null_cover(x, plots, unique(c(pairs$arm, pairs$reference)))
  x$detector <- x$arm
  refs <- unique(pairs$reference)
  res <- bs_corrected_rung(x, refs = setNames(refs, refs), scopes = scopes, n_boot = n_boot, seed = seed)
  sc <- res$scores
  sc <- data.frame(scope = sc$scope, rung = sc$rung, arm = sc$detector, metric = sc$metric,
                   estimate = sc$estimate, lower = sc$lower, upper = sc$upper, stringsAsFactors = FALSE)
  ld <- res$leads
  ref <- sub("\\|.*", "", ld$from); arm <- sub("\\|.*", "", ld$to)
  keep <- paste(arm, ref) %in% paste(pairs$arm, pairs$reference)
  ld <- data.frame(scope = ld$scope, rung = ld$rung, reference = ref, arm = arm,
                   metric = ifelse(ld$kind == "observed", "F1", "F1_corrected"), estimate = ld$estimate,
                   lower = ld$lower, upper = ld$upper, stringsAsFactors = FALSE)[keep, , drop = FALSE]
  list(scores = sc, contrasts = ld)
}

# Recall of the detections and of their shifted copies of one rung's null
# cells with the level's resamples W: per scope and stratum (all, overstory,
# understory), each arm's recall (observed variant), null recall (null
# variant) and recall above the null (their difference per draw), and the
# differences of `pairs` in each, paired over the same draws.
lt_null_recall_rung <- function(x, W, scopes = BS_SCOPES, pairs = LT_PAIRS) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  arms <- intersect(LT_ARMS, unique(x$arm))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    for (st in names(FW_NULL_STRATA)) {
      xx <- xs; xx$n_ref <- xs[[FW_NULL_STRATA[[st]][1]]]; xx$TP <- xs[[FW_NULL_STRATA[[st]][2]]]
      s <- mt_boot_scores(xx, W[keep, , drop = FALSE], c("variant", "arm", "rung"))
      E <- s$estimate$recall; names(E) <- s$groups; D <- s$draws$recall
      g <- function(v, a) paste(v, a, r, sep = "|")
      val <- function(a) {
        o <- list(e = unname(E[g("baseline", a)]), d = D[, g("baseline", a)])
        n <- list(e = unname(E[g("null", a)]), d = D[, g("null", a)])
        list(recall = o, null_recall = n, recall_above_null = list(e = o$e - n$e, d = o$d - n$d))
      }
      v <- lapply(setNames(nm = arms), val)
      for (a in arms) for (m in names(v[[a]]))
        est[[length(est) + 1]] <- cbind(data.frame(scope = sc, rung = r, arm = a, stratum = st, metric = m,
                                                   estimate = v[[a]][[m]]$e, stringsAsFactors = FALSE),
                                        mt_interval(v[[a]][[m]]$d)[c("lower", "upper")])
      for (i in seq_len(nrow(pairs))) for (m in names(v[[1]])) {
        a <- v[[pairs$arm[i]]][[m]]; b <- v[[pairs$reference[i]]][[m]]
        con[[length(con) + 1]] <- cbind(data.frame(scope = sc, rung = r, reference = pairs$reference[i],
                                                   arm = pairs$arm[i], stratum = st, metric = m,
                                                   estimate = a$e - b$e, stringsAsFactors = FALSE),
                                        mt_interval(a$d - b$d)[c("lower", "upper")])
      }
    }
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

## ---- descriptive tables ----------------------------------------------------------------
# Persisted apexes inside each analysis cell's plot core box and those below
# LT_LOW_Z, pooled per arm, level and scope. A missing apex file or centroid
# stops.
lt_heights <- function(obs, D, scopes = LT_SCOPES) {
  ce <- D$centroids
  j <- match(paste(obs$site, obs$plot), paste(ce$site, ce$plot))
  if (anyNA(j)) stop("No plot centroid for ", paste(utils::head(lt_key(obs)[is.na(j)], 5), collapse = ", "))
  si <- match(paste(obs$arm, obs$part), paste(D$src$arm, D$src$part))
  half <- plot_half(ce$plotType[j])
  per <- t(vapply(seq_len(nrow(obs)), function(i) {
    f <- lt_apex_path(D$src$job[si[i]], obs$site[i], D$src$det_dir[si[i]], obs$plot[i], obs$rung[i])
    a <- D$apex(f)
    if (is.null(a)) stop("No persisted apexes at ", f)
    core <- abs(a$x - ce$easting[j[i]]) <= half[i] & abs(a$y - ce$northing[j[i]]) <= half[i]
    c(sum(core), sum(core & a$z < LT_LOW_Z))
  }, numeric(2)))
  obs$n_core <- per[, 1]; obs$n_below5 <- per[, 2]
  out <- list()
  for (sc in names(scopes)) for (r in intersect(BS_ORDER, obs$rung)) for (a in intersect(LT_ARMS, obs$arm)) {
    z <- obs[obs$site %in% scopes[[sc]] & obs$rung == r & obs$arm == a, , drop = FALSE]
    if (!nrow(z)) next
    out[[length(out) + 1]] <- data.frame(scope = sc, rung = r, arm = a, n_plots = nrow(z), n_core = sum(z$n_core),
                                         n_below5 = sum(z$n_below5),
                                         share_below5 = if (sum(z$n_core)) sum(z$n_below5) / sum(z$n_core) else NA,
                                         n_det = sum(z$n_det), stringsAsFactors = FALSE)
  }
  do.call(rbind, out)
}

# The calls of each configuration at each level (rows as written, the QL2
# job's native rows left out), then one line per distinct warning message.
lt_calls <- function(D, cfg = D$cfg) {
  x <- D$rows[D$rows$arm %in% LT_CONFIGS$arm &
                ((D$rows$part == "main" & D$rows$rung %in% lt_scored(cfg, "main")) |
                   (D$rows$part == "ql2" & D$rows$rung %in% lt_scored(cfg, "ql2"))), , drop = FALSE]
  med <- function(v) if (length(v) && any(!is.na(v))) stats::median(v, na.rm = TRUE) else NA_real_
  ext <- function(f, v) if (length(v) && any(!is.na(v))) f(v, na.rm = TRUE) else NA_real_
  calls <- list()
  for (r in intersect(BS_ORDER, x$rung)) for (a in intersect(LT_CONFIGS$arm, x$arm)) {
    z <- x[x$rung == r & x$arm == a, , drop = FALSE]
    made <- !is.na(z$copied) & !z$copied
    calls[[length(calls) + 1]] <- data.frame(
      kind = "call", arm = a, rung = r, cells = nrow(z), copied_cells = sum(z$copied, na.rm = TRUE),
      zero_apex_cells = sum(z$n_apex == 0, na.rm = TRUE), secs_median = med(z$secs[made]),
      secs_max = ext(max, z$secs[made]), chm_na_share_median = med(z$chm_na_share),
      edge_m_min = ext(min, z$edge_m), n_warnings = sum(z$n_warnings[made], na.rm = TRUE), message = NA_character_,
      stringsAsFactors = FALSE)
  }
  w <- D$warnings[(D$warnings$part == "main" & D$warnings$rung %in% lt_scored(cfg, "main")) |
                    (D$warnings$part == "ql2" & D$warnings$rung %in% lt_scored(cfg, "ql2")), , drop = FALSE]
  msgs <- unique(w$message)
  warn <- lapply(msgs, function(m) {
    z <- w[w$message == m, , drop = FALSE]
    data.frame(kind = "warning", arm = paste(intersect(LT_CONFIGS$arm, z$detector), collapse = ","),
               rung = paste(intersect(BS_ORDER, z$rung), collapse = ","), cells = NA_integer_,
               copied_cells = NA_integer_, zero_apex_cells = NA_integer_, secs_median = NA_real_,
               secs_max = NA_real_, chm_na_share_median = NA_real_, edge_m_min = NA_real_, n_warnings = nrow(z),
               message = m, stringsAsFactors = FALSE)
  })
  do.call(rbind, c(calls, warn))
}

## ---- repeatability ---------------------------------------------------------------------
# The number of equal pairs of a and b, NA when any of them is missing.
lt_equal_count <- function(a, b) if (anyNA(a) || anyNA(b)) NA_integer_ else sum(a == b)

lt_f1 <- function(x) {
  r <- sum(x$TP) / sum(x$n_ref); p <- if (sum(x$n_det)) sum(x$tp_core) / sum(x$n_det) else NA_real_
  if (is.finite(r) && is.finite(p) && r + p > 0) 2 * r * p / (r + p) else NA_real_
}

# A second detect-stage run (`dir`, RUNS-like) against the first, per
# configuration and level: the cells both runs hold, their apex sets (1 mm)
# and counts, the apexes present in one run only (and of them inside the plot
# core box) and the five-site pooled F1 of both runs on those cells. The second
# run's rows must carry `salt` and its seeds, the package versions and its
# root's stamps; the script stops otherwise.
lt_repeat <- function(D, dir, comparison, salt, cfg = D$cfg) {
  src2 <- lt_sources(cfg, runs = dir)
  src2 <- src2[src2$arm %in% LT_CONFIGS$arm, , drop = FALSE]
  for (i in seq_len(nrow(src2))) {
    r <- lt_check_stamp(src2$job[i], src2$det_dir[i], src2$root[i], cfg$sites)
    if (r$failed) stop(comparison, ": ", r$detail)
  }
  second <- lt_read_results(src2, cfg$sites)
  bad <- stats::na.omit(lt_package_bad(second, salt))
  if (length(bad)) stop(comparison, " rows must carry seed_salt ", salt, ", its seeds and lidaRtRee ", LT_VERSION,
                        " with imager ", LT_IMAGER_VERSION, ": ", paste(utils::head(bad, 5), collapse = "; "))
  pick <- function(x) x[x$arm %in% LT_CONFIGS$arm &
                          ((x$part == "main" & x$rung %in% lt_scored(cfg, "main")) |
                             (x$part == "ql2" & x$rung %in% lt_scored(cfg, "ql2"))), , drop = FALSE]
  first <- pick(D$rows); second <- pick(second)
  ce <- D$centroids
  apexes <- function(src, a, part, site, plot, rung) {
    s <- src[src$arm == a & src$part == part, ]
    D$apex(lt_apex_path(s$job, site, s$det_dir, plot, rung))
  }
  out <- list()
  for (r in intersect(BS_ORDER, first$rung)) for (a in LT_CONFIGS$arm) {
    f <- first[first$rung == r & first$arm == a, , drop = FALSE]
    s <- second[second$rung == r & second$arm == a, , drop = FALSE]
    kf <- lt_key(f); ks <- lt_key(s); both <- intersect(kf, ks)
    f <- f[match(both, kf), , drop = FALSE]; s <- s[match(both, ks), , drop = FALSE]
    same <- 0L; one <- 0L; one_core <- 0L
    for (i in seq_along(both)) {
      ap1 <- apexes(D$src, a, f$part[i], f$site[i], f$plot[i], r)
      ap2 <- apexes(src2, a, s$part[i], s$site[i], s$plot[i], r)
      if (is.null(ap1) || is.null(ap2)) stop(comparison, ": no apex file for ", a, " at ", both[i])
      ka <- sprintf("%.3f|%.3f|%.3f", ap1$x, ap1$y, ap1$z); kb <- sprintf("%.3f|%.3f|%.3f", ap2$x, ap2$y, ap2$z)
      only <- rbind(ap1[!ka %in% kb, , drop = FALSE], ap2[!kb %in% ka, , drop = FALSE])
      j <- match(paste(f$site[i], f$plot[i]), paste(ce$site, ce$plot))
      if (is.na(j)) stop("No plot centroid for ", both[i])
      h <- plot_half(ce$plotType[j])
      same <- same + setequal(ka, kb); one <- one + nrow(only)
      one_core <- one_core + sum(abs(only$x - ce$easting[j]) <= h & abs(only$y - ce$northing[j]) <= h)
    }
    eq <- f$n_det == s$n_det & f$TP == s$TP & f$tp_core == s$tp_core
    f1a <- lt_f1(f); f1b <- lt_f1(s)
    out[[length(out) + 1]] <- data.frame(
      comparison = comparison, arm = a, rung = r, cells = length(both),
      cells_one_run = length(union(kf, ks)) - length(both), identical_apex_cells = same,
      equal_count_cells = sum(eq), apexes_one_run = one, apexes_one_run_core = one_core, F1_first = f1a,
      F1_second = f1b, F1_difference = f1b - f1a, part = if (r %in% lt_scored(cfg, "ql2")) "ql2" else "main",
      equal_n_apex_cells = lt_equal_count(f$n_apex, s$n_apex), stringsAsFactors = FALSE)
  }
  list(configs = do.call(rbind, out), tops = lt_repeat_tops(D$parity, lt_read_parity(cfg, cfg$sites, runs = dir),
                                                             comparison, cfg))
}

# Added after the first score: the baseline tops of the lasR calls that made
# the rasters (the parity rows, detectors chm_vwf and chm_vwf_unsmoothed,
# labelled <detector>_tops) of a second run against the first, per part and
# rung each part holds (the QL2 job's native cells included, after the six
# levels): the cells both runs hold, those with equal scored counts (n_det,
# TP, tp_core) and with an equal apex count n_apex, and the five-site pooled
# F1 of both runs on those cells. Apex sets are not persisted for these tops.
lt_repeat_tops <- function(p1, p2, comparison, cfg) {
  one <- function(part, r, det) {
    f <- p1[p1$part == part & p1$rung == r & p1$detector == det, , drop = FALSE]
    s <- p2[p2$part == part & p2$rung == r & p2$detector == det, , drop = FALSE]
    kf <- lt_key(f); ks <- lt_key(s); both <- intersect(kf, ks)
    f <- f[match(both, kf), , drop = FALSE]; s <- s[match(both, ks), , drop = FALSE]
    eq <- f$n_det == s$n_det & f$TP == s$TP & f$tp_core == s$tp_core
    f1a <- lt_f1(f); f1b <- lt_f1(s)
    data.frame(comparison = comparison, arm = paste0(det, "_tops"), rung = r, cells = length(both),
               cells_one_run = length(union(kf, ks)) - length(both), identical_apex_cells = NA_integer_,
               equal_count_cells = sum(eq), apexes_one_run = NA_integer_, apexes_one_run_core = NA_integer_,
               F1_first = f1a, F1_second = f1b, F1_difference = f1b - f1a, part = part,
               equal_n_apex_cells = lt_equal_count(f$n_apex, s$n_apex), stringsAsFactors = FALSE)
  }
  dets <- c("chm_vwf", "chm_vwf_unsmoothed")
  cells <- c(lapply(lt_levels(cfg), function(r) list(part = if (r %in% lt_scored(cfg, "ql2")) "ql2" else "main",
                                                     rung = r)),
             lapply(setdiff(cfg$rungs$ql2, lt_scored(cfg, "ql2")), function(r) list(part = "ql2", rung = r)))
  do.call(rbind, lapply(cells, function(z) do.call(rbind, lapply(dets, function(d) one(z$part, z$rung, d)))))
}

## ---- output ----------------------------------------------------------------------------
# Rows in reading order: radius (descending), comparison, scope, level,
# reference, arm, stratum, variant, metric.
lt_sort <- function(x) {
  if (is.null(x) || !nrow(x)) return(x)
  has <- function(col) col %in% names(x)
  key <- list()
  if (has("tol")) key <- c(key, list(-x[["tol"]]))
  if (has("comparison")) key <- c(key, list(match(x[["comparison"]], c("repeat", "other_seed"))))
  if (has("scope")) key <- c(key, list(match(x[["scope"]], names(LT_SCOPES))))
  if (has("rung")) key <- c(key, list(match(x[["rung"]], BS_ORDER)))
  if (has("reference")) key <- c(key, list(match(x[["reference"]], LT_ARMS)))
  if (has("reference_cutoff")) key <- c(key, list(x[["reference_cutoff"]]))
  if (has("arm")) key <- c(key, list(match(x[["arm"]], LT_ARMS)))
  if (has("arm_cutoff")) key <- c(key, list(x[["arm_cutoff"]]))
  if (has("cutoff")) key <- c(key, list(x[["cutoff"]]))
  if (has("stratum")) key <- c(key, list(match(x[["stratum"]], c(names(FW_NULL_STRATA), LT_STRATA))))
  if (has("metric")) key <- c(key, list(match(x[["metric"]], LT_METRIC_ORDER)))
  x <- x[do.call(order, key), , drop = FALSE]
  rownames(x) <- NULL
  x
}

## ---- markdown tables -------------------------------------------------------------------
# Numbers to `digits` decimals with the Unicode minus sign (fw_fmt); a cell
# without a value is an en dash.
lt_fmt <- function(x, signed = FALSE, digits = 3) {
  s <- fw_fmt(x, signed, digits); s[s == "n/a"] <- LT_NONE; s
}
lt_fmt_ci <- function(e, l, u, signed = FALSE) gsub("n/a", LT_NONE, fw_fmt_ci(e, l, u, signed), fixed = TRUE)
lt_int <- function(x) ifelse(is.finite(x), sprintf("%d", as.integer(round(x))), LT_NONE)
lt_md_cell <- function(s)
  ifelse(is.na(s) | !nzchar(s), LT_NONE, gsub("|", "\\|", gsub("[\r\n]+", " ", s), fixed = TRUE))
lt_lab <- function(a) unname(ifelse(a %in% names(LT_ARM_LABELS), LT_ARM_LABELS[a], a))
lt_rows <- function(z) if (is.null(z) || !nrow(z)) NULL else z
lt_val <- function(z, col) if (!is.null(z) && nrow(z)) z[[col]][1] else NA
lt_ci <- function(z, signed = FALSE) lt_fmt_ci(lt_val(z, "estimate"), lt_val(z, "lower"), lt_val(z, "upper"), signed)
lt_mat <- function(rows, n) if (is.null(rows) || !length(rows)) matrix(character(), 0, n) else
  do.call(rbind, rows)
lt_missing <- function(what) c(sprintf("Not written: the %s inputs were missing (ALLOW_MISSING=1).", what), "")

# Every CSV table under `out` (NULL for a table not written).
lt_read_tables <- function(out)
  setNames(lapply(LT_TABLES, function(f) {
    p <- file.path(out, paste0("lidartree_", f, ".csv"))
    if (!file.exists(p)) return(NULL)
    lt_read_csv(p, c("rung", "reading", "adjusted_reading", "message", "detail", "item", "arm", "reference",
                     "scope", "part", "job", "site", "plot", "detector", "stage", "comparison", "metric",
                     "stratum", "kind", "check"))
  }), LT_TABLES)

lt_md_checks <- function(chk) {
  st <- chk[chk$stops, , drop = FALSE]
  rows <- lapply(intersect(LT_CHECKS, st$check), function(k) {
    z <- st[st$check == k, , drop = FALSE]
    c(k, if (k %in% LT_PROTOCOL_CHECKS) "protocol" else "additional", LT_CHECK_TEXT[[k]], lt_int(sum(z$cells)),
      lt_int(sum(z$identical, na.rm = TRUE)),
      if (all(is.na(z$within_slack))) LT_NONE else lt_int(sum(z$within_slack, na.rm = TRUE)), lt_int(sum(z$failed)))
  })
  rep <- chk[!chk$stops, , drop = FALSE]
  c("## Checks", "", "Every check passed before a score was pooled; counts summed over the rows of",
    "lidartree_checks.csv that stop the analysis. Protocol: one of the protocol's",
    "five checks; additional: added to them. In the cell comparisons identical",
    "means equal scored counts (reference, true positives, detections and matched",
    "detections in the plot core), not equal apex sets.", "",
    fw_md_table(c("Check", "Protocol", "What was compared", "Cells", "Identical", "Within one", "Failed"),
                lt_mat(rows, 7)),
    if (nrow(rep)) c("Reported, not checked:", "",
                     sprintf("- %s, %s, %s: %s", rep$check, rep$part, rep$arm, lt_md_cell(rep$detail)), ""))
}

lt_md_observed <- function(p) {
  e <- p[p$scope == "five sites", , drop = FALSE]
  get <- function(r, a, m) e[e$rung == r & e$arm == a & e$metric == m, , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, e$rung)) for (a in intersect(LT_ARMS, e$arm[e$rung == r])) {
    f <- get(r, a, "F1")
    rows[[length(rows) + 1]] <- c(r, lt_fmt(lt_val(f, "pulses_m2"), digits = 2), lt_lab(a), lt_ci(f),
                                  lt_fmt(lt_val(get(r, a, "recall"), "estimate")),
                                  lt_fmt(lt_val(get(r, a, "precision"), "estimate")), lt_int(lt_val(f, "n_det")),
                                  lt_int(lt_val(f, "TP")))
  }
  c("## Observed scores", "", "Nominal plot core, 4 m matching radius.", "",
    fw_md_table(c("Level", "Pulses/m\u00b2 (median)", "Arm", "F1 [interval]", "Recall", "Precision", "Detections",
                  "Matched (TP)"), lt_mat(rows, 8)))
}

# One row per level (and arm and reference where given) of the differences
# in `k`: F1, recall and precision changes with intervals and the detection
# ratio.
lt_md_changes <- function(k, arms, refs, scope = "five sites", show_arm = FALSE, show_ref = FALSE,
                          extra = NULL) {
  k <- k[k$scope == scope & k$arm %in% arms & k$reference %in% refs, , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, k$rung)) for (a in intersect(arms, k$arm)) for (rf in intersect(refs, k$reference)) {
    d <- function(m) k[k$rung == r & k$arm == a & k$reference == rf & k$metric == m, , drop = FALSE]
    if (!nrow(d("F1"))) next
    rows[[length(rows) + 1]] <- c(r, if (show_arm) lt_lab(a), if (show_ref) lt_lab(rf), lt_ci(d("F1"), TRUE),
                                  lt_ci(d("recall"), TRUE), lt_ci(d("precision"), TRUE),
                                  lt_fmt(lt_val(d("F1"), "det_ratio"), digits = 2),
                                  if (!is.null(extra)) extra(r, d("F1")))
  }
  rows
}

lt_md_primary <- function(k, adj) {
  get_adj <- function(r) if (is.null(adj)) NULL else adj[adj$rung == r, , drop = FALSE]
  rows <- lt_md_changes(k, LT_PRIMARY, LT_REFERENCE, extra = function(r, f1) {
    a <- get_adj(r)
    c(lt_md_cell(lt_val(f1, "reading")),
      if (is.null(a) || !nrow(a)) LT_NONE else
        sprintf("[%s, %s]", lt_fmt(a$adj_lower, TRUE), lt_fmt(a$adj_upper, TRUE)),
      lt_md_cell(lt_val(a, "adjusted_reading")))
  })
  note <- if (!is.null(adj) && nrow(adj))
    c(sprintf("Adjusted intervals: Bonferroni over %d comparisons, two-sided level %s,", adj$comparisons[1],
              format(adj$adj_level[1], digits = 5)),
      sprintf("from %s resamples.", format(adj$adj_n_boot[1], big.mark = ",")), "") else
      c("Not written: lidartree_primary_adjusted.csv is absent.", "")
  c("## lidaRtRee minus CHM-VWF", "", "The primary comparison: lidaRtRee minus CHM-VWF as declared.", "", note,
    fw_md_table(c("Level", "F1 change [95%]", "Recall change [95%]", "Precision change [95%]", "Detection ratio",
                  "Reading", "Adjusted interval", "Adjusted reading"), lt_mat(rows, 8)))
}

# Pairs that search the same raster: lidaRtRee and the unsmoothed baseline on
# the pit-filled raster, the smoothed-raster configuration and the declared
# baseline on the raster with the smoothing rule; observed changes with the
# detection ratio and the corrected F1 changes at 4 m and 2 m.
LT_SAME_RASTER <- data.frame(arm = c(LT_PRIMARY, "lidartree_smoothed", "lidartree_hmin5"),
                             reference = c("chm_vwf_unsmoothed", "chm_vwf", "chm_vwf_unsmoothed"),
                             label = c("lidaRtRee minus CHM-VWF with its smoothing off",
                                       "lidaRtRee on the smoothed raster minus CHM-VWF",
                                       "lidaRtRee with the 5 m cutoff minus CHM-VWF with its smoothing off"),
                             stringsAsFactors = FALSE)
lt_md_same_raster <- function(k, kc, it = NULL) {
  rows <- list()
  for (r in intersect(BS_ORDER, k$rung)) for (i in seq_len(nrow(LT_SAME_RASTER))) {
    a <- LT_SAME_RASTER$arm[i]; rf <- LT_SAME_RASTER$reference[i]
    corr <- function(tol) if (is.null(kc)) NULL else
      kc[kc$tol == tol & kc$scope == "five sites" & kc$rung == r & kc$arm == a & kc$reference == rf &
           kc$metric == "F1_corrected", , drop = FALSE]
    ch <- lt_md_changes(k[k$rung == r, , drop = FALSE], a, rf)
    if (!length(ch)) next
    rows[[length(rows) + 1]] <- c(r, LT_SAME_RASTER$label[i], ch[[1]][-1], lt_ci(corr(4), TRUE), lt_ci(corr(2), TRUE))
  }
  scopes <- names(BS_SCOPES)
  ir <- if (is.null(it)) list() else lapply(intersect(BS_ORDER, it$rung), function(r) c(r, vapply(scopes, function(sc)
    lt_ci(it[it$rung == r & it$scope == sc & it$metric == "F1", , drop = FALSE], TRUE), "")))
  c("## On the same raster", "", "Pairs that search the same raster: lidaRtRee, and lidaRtRee with the 5 m",
    "cutoff, against CHM-VWF with its smoothing off on the pit-filled raster;",
    "lidaRtRee on the smoothed raster against CHM-VWF as declared on the raster",
    "with the smoothing rule.", "",
    fw_md_table(c("Level", "Pair", "F1 change", "Recall change", "Precision change", "Detection ratio",
                  "Corrected F1 change, 4 m", "Corrected F1 change, 2 m"), lt_mat(rows, 8)),
    "### Added after the first score: the detector and the smoothing rule", "",
    "(lidaRtRee minus CHM-VWF with its smoothing off) minus (lidaRtRee on the",
    "smoothed raster minus CHM-VWF), in F1 [interval], paired over the same",
    "resamples. Scope: five sites and each region.", "",
    if (is.null(it)) c("Not written: lidartree_interaction.csv is absent.", "") else
      fw_md_table(c("Level", "Five sites", "California", "Washington"), lt_mat(ir, 4)))
}

# Every configuration against every comparator, five sites: one table per
# kind of difference, one row per level and configuration, one column per
# comparator.
lt_md_every <- function(k, kc, ck) {
  tab <- function(z, caption, metric) {
    if (is.null(z)) return(c(caption, "", "Not written: its inputs were missing (ALLOW_MISSING=1).", ""))
    z <- z[z$scope == "five sites" & z$metric == metric, , drop = FALSE]
    rows <- list()
    for (r in intersect(BS_ORDER, z$rung)) for (a in LT_CONFIGS$arm)
      rows[[length(rows) + 1]] <- c(r, lt_lab(a), vapply(LT_COMPARATORS, function(rf)
        lt_ci(z[z$rung == r & z$arm == a & z$reference == rf, , drop = FALSE], TRUE), ""))
    c(caption, "", fw_md_table(c("Level", "Configuration", lt_lab(LT_COMPARATORS)), lt_mat(rows, 5)))
  }
  sub_tol <- function(t) if (is.null(kc)) NULL else kc[kc$tol == t, , drop = FALSE]
  c("## Every configuration against every comparator", "", "Five sites, each cell an estimate [interval].", "",
    tab(k, "F1 change on the nominal plot cores, the configuration minus the comparator.", "F1"),
    tab(sub_tol(4), "Corrected F1 change at 4 m, the configuration minus the comparator.", "F1_corrected"),
    tab(sub_tol(2), "Corrected F1 change at 2 m, the configuration minus the comparator.", "F1_corrected"),
    tab(ck, "F1 change inside the censused subplots, the configuration minus the comparator.", "F1"))
}

lt_md_tables_changes <- function(k) {
  hm <- lt_md_changes(k, "lidartree_hmin5", LT_REFERENCE)
  ag <- lt_md_changes(k, c(LT_PRIMARY, "lidartree_hmin5"), c("multichm", "chm_vwf_unsmoothed"), show_arm = TRUE,
                      show_ref = TRUE)
  cf <- lt_md_changes(k, LT_SECONDARY, LT_PRIMARY, show_arm = TRUE)
  cols <- c("F1 change", "Recall change", "Precision change", "Detection ratio")
  c("## The 5 m cutoff minus CHM-VWF", "", fw_md_table(c("Level", cols), lt_mat(hm, 5)),
    "## Against multichm and the unsmoothed baseline", "",
    fw_md_table(c("Level", "Arm", "Reference", cols), lt_mat(ag, 7)),
    "## Configurations against the primary", "", "Each secondary configuration minus lidaRtRee.", "",
    fw_md_table(c("Level", "Configuration", cols), lt_mat(cf, 6)))
}

lt_md_corrected <- function(sc, k) {
  out <- c("## Chance-corrected F1", "")
  if (is.null(sc) || is.null(k)) return(c(out, lt_missing("chance-null")))
  out <- c(out, "Corrected F1 is (F1 \u2212 null F1) / (1 \u2212 null F1), the null the mean over the",
           "shifted copies of each cell's detections.", "")
  for (tol in sort(unique(sc$tol), decreasing = TRUE)) {
    s <- sc[sc$tol == tol & sc$scope == "five sites", , drop = FALSE]
    get <- function(r, a, m) s[s$rung == r & s$arm == a & s$metric == m, , drop = FALSE]
    rows <- list()
    for (r in intersect(BS_ORDER, s$rung)) for (a in intersect(LT_ARMS, s$arm))
      rows[[length(rows) + 1]] <- c(r, lt_lab(a), lt_fmt(lt_val(get(r, a, "F1"), "estimate")),
                                    lt_fmt(lt_val(get(r, a, "null_F1"), "estimate")), lt_ci(get(r, a, "F1_corrected")))
    kk <- k[k$tol == tol & k$scope == "five sites" & k$metric == "F1_corrected" & k$arm %in% LT_CONFIGS$arm &
              k$reference %in% LT_COMPARATORS, , drop = FALSE]
    ch <- list()
    for (r in intersect(BS_ORDER, kk$rung)) for (a in intersect(LT_CONFIGS$arm, kk$arm))
      for (rf in intersect(LT_COMPARATORS, kk$reference)) {
        z <- kk[kk$rung == r & kk$arm == a & kk$reference == rf, , drop = FALSE]
        if (nrow(z)) ch[[length(ch) + 1]] <- c(r, lt_lab(a), lt_lab(rf), lt_ci(z, TRUE))
      }
    out <- c(out, sprintf("### %g m", tol), "",
             fw_md_table(c("Level", "Arm", "F1", "Null F1", "Corrected F1 [interval]"), lt_mat(rows, 5)),
             fw_md_table(c("Level", "Arm", "Reference", "Corrected F1 change [interval]"), lt_mat(ch, 4)))
  }
  out
}

# The F1 change per scope of `scopes` (columns), one table per pair of
# `pairs` (arm, reference, title): by default lidartree and lidartree_hmin5
# against chm_vwf, titled by the arm.
LT_SCOPE_PAIRS <- data.frame(arm = c(LT_PRIMARY, "lidartree_hmin5"), reference = LT_REFERENCE,
                             title = c("lidaRtRee minus CHM-VWF", "lidaRtRee, 5 m cutoff minus CHM-VWF"),
                             stringsAsFactors = FALSE)
lt_md_by_scope <- function(k, title, scopes, note, pairs = LT_SCOPE_PAIRS) {
  k <- k[k$metric == "F1", , drop = FALSE]
  scopes <- intersect(scopes, k$scope)
  out <- c(paste("##", title), "", note, "")
  for (i in seq_len(nrow(pairs))) {
    z <- k[k$arm == pairs$arm[i] & k$reference == pairs$reference[i], , drop = FALSE]
    rows <- lapply(intersect(BS_ORDER, z$rung), function(r)
      c(r, vapply(scopes, function(s) lt_ci(z[z$rung == r & z$scope == s, , drop = FALSE], TRUE), "")))
    out <- c(out, paste("###", pairs$title[i]), "", fw_md_table(c("Level", scopes), lt_mat(rows, 1 + length(scopes))))
  }
  out
}

# The region section: the F1 change of lidartree and lidartree_hmin5 against
# chm_vwf, of lidartree against the unsmoothed baseline and against multichm,
# then lidartree's corrected F1 change at 4 m against each comparator.
lt_md_region <- function(k, kc) {
  pairs <- rbind(LT_SCOPE_PAIRS, data.frame(
    arm = LT_PRIMARY, reference = c("chm_vwf_unsmoothed", "multichm"),
    title = c("lidaRtRee minus CHM-VWF, smoothing off", "lidaRtRee minus multichm"), stringsAsFactors = FALSE))
  regions <- intersect(names(MT_REGIONS), k$scope)
  out <- c(lt_md_by_scope(k, "Change in F1 by region", names(MT_REGIONS),
                          "Scope: each region. F1 change [interval].", pairs),
           "### Corrected F1 at 4 m: lidaRtRee minus each comparator", "")
  z <- if (is.null(kc)) NULL else kc[kc$tol == 4 & kc$arm == LT_PRIMARY & kc$metric == "F1_corrected" &
                                       kc$reference %in% LT_COMPARATORS, , drop = FALSE]
  if (is.null(z) || !nrow(z)) return(c(out, lt_missing("4 m chance-null")))
  rows <- list()
  for (r in intersect(BS_ORDER, z$rung)) for (rf in intersect(LT_COMPARATORS, z$reference))
    rows[[length(rows) + 1]] <- c(r, lt_lab(rf), vapply(regions, function(g)
      lt_ci(z[z$rung == r & z$reference == rf & z$scope == g, , drop = FALSE], TRUE), ""))
  c(out, fw_md_table(c("Level", "Reference", regions), lt_mat(rows, 2 + length(regions))))
}

lt_md_strata <- function(s, k) {
  s <- s[s$scope == "five sites", , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, s$rung)) for (a in intersect(LT_ARMS, s$arm))
    rows[[length(rows) + 1]] <- c(r, lt_lab(a), vapply(LT_CLASSES, function(cl)
      lt_ci(s[s$rung == r & s$arm == a & s$stratum == cl, , drop = FALSE]), ""))
  k <- k[k$scope == "five sites", , drop = FALSE]
  pairs <- data.frame(arm = rep(c(LT_PRIMARY, "lidartree_hmin5"), each = length(LT_COMPARATORS)),
                      reference = rep(LT_COMPARATORS, 2), stringsAsFactors = FALSE)
  cls <- c("overstory", "understory", LT_CLASSES)
  ch <- list()
  for (r in intersect(BS_ORDER, k$rung)) for (i in seq_len(nrow(pairs))) {
    z <- k[k$rung == r & k$arm == pairs$arm[i] & k$reference == pairs$reference[i], , drop = FALSE]
    if (nrow(z)) ch[[length(ch) + 1]] <- c(r, lt_lab(pairs$arm[i]), lt_lab(pairs$reference[i]), vapply(cls,
      function(cl) lt_ci(z[z$stratum == cl, , drop = FALSE], TRUE), ""))
  }
  c("## Crown-class recall", "", "Recall per crown class [interval].", "",
    fw_md_table(c("Level", "Arm", LT_CLASSES), lt_mat(rows, 2 + length(LT_CLASSES))),
    "Change in recall against the reference [interval].", "",
    fw_md_table(c("Level", "Arm", "Reference", cls), lt_mat(ch, 3 + length(cls))))
}

lt_md_null_recall <- function(e, k = NULL) {
  out <- c("## Recall of the detections and of their shifted copies", "")
  if (is.null(e)) return(c(out, lt_missing("chance-null")))
  tol <- if (4 %in% e$tol) 4 else max(e$tol)
  ch <- list()
  if (!is.null(k)) {
    k <- k[k$tol == tol & k$scope == "five sites" & k$stratum == "all" &
             k$arm %in% c(LT_PRIMARY, "lidartree_hmin5") & k$metric == "recall_above_null" &
             k$reference %in% LT_COMPARATORS, , drop = FALSE]
    for (r in intersect(BS_ORDER, k$rung)) for (a in intersect(c(LT_PRIMARY, "lidartree_hmin5"), k$arm))
      for (rf in intersect(LT_COMPARATORS, k$reference))
        ch[[length(ch) + 1]] <- c(r, lt_lab(a), lt_lab(rf),
                                  lt_ci(k[k$rung == r & k$arm == a & k$reference == rf, , drop = FALSE], TRUE))
  }
  e <- e[e$tol == tol & e$scope == "five sites" & e$stratum == "all", , drop = FALSE]
  get <- function(r, a, m) e[e$rung == r & e$arm == a & e$metric == m, , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, e$rung)) for (a in intersect(LT_ARMS, e$arm))
    rows[[length(rows) + 1]] <- c(r, lt_lab(a), lt_fmt(lt_val(get(r, a, "recall"), "estimate")),
                                  lt_fmt(lt_val(get(r, a, "null_recall"), "estimate")),
                                  lt_ci(get(r, a, "recall_above_null"), TRUE))
  c(out, sprintf("%g m matching radius, every stem.", tol), "",
    fw_md_table(c("Level", "Arm", "Recall", "Recall of shifted copies", "Above the copies [interval]"),
                lt_mat(rows, 5)),
    "The arm minus the reference in recall above the shifted copies.", "",
    fw_md_table(c("Level", "Arm", "Reference", "Difference in recall above the copies [interval]"), lt_mat(ch, 4)))
}

lt_md_census <- function(e, k) {
  out <- c("## Censused subplots", "")
  if (is.null(e) || is.null(k)) return(c(out, lt_missing("census")))
  e <- e[e$scope == "five sites", , drop = FALSE]
  get <- function(r, a, m) e[e$rung == r & e$arm == a & e$metric == m, , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, e$rung)) for (a in intersect(LT_ARMS, e$arm)) {
    f <- get(r, a, "F1")
    rows[[length(rows) + 1]] <- c(r, lt_lab(a), lt_int(lt_val(f, "n_plots")), lt_ci(f),
                                  lt_fmt(lt_val(get(r, a, "recall"), "estimate")),
                                  lt_fmt(lt_val(get(r, a, "precision"), "estimate")))
  }
  ch <- lt_md_changes(k, LT_CONFIGS$arm, LT_REFERENCE, show_arm = TRUE)
  ot <- lt_md_changes(k, c(LT_PRIMARY, "lidartree_hmin5"), c("chm_vwf_unsmoothed", "multichm"), show_arm = TRUE,
                      show_ref = TRUE)
  c(out, "Five sites, inside the censused subplot interiors of the admitted plots.", "",
    fw_md_table(c("Level", "Arm", "Plots", "F1 [interval]", "Recall", "Precision"), lt_mat(rows, 6)),
    "Each configuration minus CHM-VWF in the censused subplots.", "",
    fw_md_table(c("Level", "Arm", "F1 change", "Recall change", "Precision change", "Detection ratio"),
                lt_mat(ch, 6)),
    "lidaRtRee and the 5 m cutoff configuration minus the unsmoothed baseline and",
    "minus multichm in the censused subplots.", "",
    fw_md_table(c("Level", "Arm", "Reference", "F1 change", "Recall change", "Precision change", "Detection ratio"),
                lt_mat(ot, 7)))
}

lt_md_heights <- function(h) {
  h <- h[h$scope == "five sites", , drop = FALSE]
  rows <- list()
  for (r in intersect(BS_ORDER, h$rung)) for (a in intersect(LT_ARMS, h$arm)) {
    z <- h[h$rung == r & h$arm == a, , drop = FALSE]
    rows[[length(rows) + 1]] <- c(r, lt_lab(a), lt_int(z$n_core), lt_int(z$n_below5), lt_fmt(z$share_below5))
  }
  c("## Detections below 5 m", "", "Persisted apexes inside the plot cores, from the apex files.", "",
    fw_md_table(c("Level", "Arm", "Detections in the cores", "Below 5 m", "Share"), lt_mat(rows, 5)))
}

# Added after the first score: every arm re-scored without its apexes below
# 5 m (lidartree_hmin5 printed as run), and the 5 m comparisons.
lt_md_cutoff <- function(e, k) {
  out <- c("## A 5 m cutoff for every detector", "",
           "Added after the first score, and no chance null was computed for it: every",
           "arm's persisted apexes re-scored with the apexes below 5 m dropped.", "")
  if (is.null(e) || is.null(k)) return(c(out, "Not written: lidartree_cutoff.csv is absent.", ""))
  e <- e[e$scope == "five sites", , drop = FALSE]; k <- k[k$scope == "five sites", , drop = FALSE]
  shown <- function(a) if (a == "lidartree_hmin5") 2 else LT_CUTOFF_Z
  rows <- list()
  for (r in intersect(BS_ORDER, e$rung)) for (a in intersect(LT_CUTOFF_ARMS, e$arm)) {
    get <- function(m) e[e$rung == r & e$arm == a & e$cutoff == shown(a) & e$metric == m, , drop = FALSE]
    d <- k[k$rung == r & k$arm == a & k$arm_cutoff == LT_CUTOFF_Z & k$reference == a & k$reference_cutoff == 2 &
             k$metric == "F1", , drop = FALSE]
    rows[[length(rows) + 1]] <- c(r, lt_lab(a), lt_ci(get("F1")), lt_fmt(lt_val(get("recall"), "estimate")),
                                  lt_fmt(lt_val(get("precision"), "estimate")), lt_int(lt_val(get("F1"), "n_det")),
                                  if (a == "lidartree_hmin5") LT_NONE else lt_ci(d, TRUE))
  }
  pairs <- rbind(data.frame(arm = "lidartree_hmin5", arm_cutoff = 2, label = "lidaRtRee, 5 m cutoff (as run)"),
                 data.frame(arm = LT_PRIMARY, arm_cutoff = LT_CUTOFF_Z, label = "lidaRtRee (at 5 m)"))
  ch <- list()
  for (r in intersect(BS_ORDER, k$rung)) for (i in seq_len(nrow(pairs))) for (rf in LT_COMPARATORS) {
    d <- function(m) k[k$rung == r & k$arm == pairs$arm[i] & k$arm_cutoff == pairs$arm_cutoff[i] &
                         k$reference == rf & k$reference_cutoff == LT_CUTOFF_Z & k$metric == m, , drop = FALSE]
    if (nrow(d("F1"))) ch[[length(ch) + 1]] <- c(r, pairs$label[i], lt_lab(rf), lt_ci(d("F1"), TRUE),
                                                 lt_ci(d("recall"), TRUE), lt_ci(d("precision"), TRUE),
                                                 lt_fmt(lt_val(d("F1"), "det_ratio"), digits = 2))
  }
  c(out, fw_md_table(c("Level", "Arm", "F1 [interval]", "Recall", "Precision", "Detections",
                       "Change in F1 from the arm's own cutoff [interval]"), lt_mat(rows, 7)),
    "lidaRtRee, 5 m cutoff is printed as run: the package applies its 5 m cutoff to",
    "each apex's segment, not to the apex, so its row is not re-filtered.", "",
    "The 5 m cutoff configuration as run, and lidaRtRee with its apexes below 5 m",
    "dropped, against each comparator with its apexes below 5 m dropped.", "",
    fw_md_table(c("Level", "Arm", "Reference (at 5 m)", "F1 change", "Recall change", "Precision change",
                  "Detection ratio"), lt_mat(ch, 7)))
}

lt_md_calls <- function(calls, fail) {
  cl <- calls[calls$kind == "call", , drop = FALSE]
  cl <- cl[order(match(cl$rung, BS_ORDER), match(cl$arm, LT_ARMS)), , drop = FALSE]
  rows <- lapply(seq_len(nrow(cl)), function(i) with(cl[i, ], c(
    rung, lt_lab(arm), lt_int(cells), lt_int(copied_cells), lt_int(zero_apex_cells), lt_fmt(secs_median, digits = 2),
    lt_fmt(secs_max, digits = 2), lt_fmt(chm_na_share_median), lt_fmt(edge_m_min, digits = 2), lt_int(n_warnings))))
  w <- calls[calls$kind == "warning", , drop = FALSE]
  wr <- lapply(seq_len(nrow(w)), function(i) c(lt_md_cell(w$message[i]), lt_int(w$n_warnings[i]), lt_md_cell(w$arm[i]),
                                               lt_md_cell(w$rung[i])))
  fr <- if (is.null(fail)) list() else lapply(seq_len(nrow(fail)), function(i) with(fail[i, ], c(
    part, site, plot, rung, detector, stage, lt_md_cell(message))))
  c("## Calls", "", "Every cell of the lidaRtRee job directories at the six levels, failed cells",
    "included; seconds and warnings of the calls made (not copied from the primary).", "",
    fw_md_table(c("Level", "Configuration", "Cells", "Copied", "No apex", "Median secs", "Max secs",
                  "Median share of empty cells", "Min edge (m)", "Warnings"), lt_mat(rows, 10)),
    "### Warnings", "",
    if (length(wr)) fw_md_table(c("Message", "Count", "Configurations", "Levels"), lt_mat(wr, 4)) else
      c("None.", ""),
    "### Failures", "",
    if (length(fr)) fw_md_table(c("Part", "Site", "Plot", "Level", "Configuration", "Stage", "Message"),
                                lt_mat(fr, 7)) else c("None.", ""))
}

lt_md_repeat <- function(x) {
  tops <- x[!x$arm %in% LT_CONFIGS$arm, , drop = FALSE]
  x <- x[x$arm %in% LT_CONFIGS$arm, , drop = FALSE]
  rows <- lapply(seq_len(nrow(x)), function(i) with(x[i, ], c(
    comparison, rung, lt_lab(arm), lt_int(cells), lt_int(identical_apex_cells), lt_int(equal_count_cells),
    lt_int(apexes_one_run), lt_int(apexes_one_run_core), lt_fmt(F1_first), lt_fmt(F1_second),
    lt_fmt(F1_difference, TRUE))))
  c("## Repeatability", "", "A second detect-stage run against the first, on the cells both hold; F1 of",
    "five sites. repeat: same seeds; other_seed: seed salt 1.", "",
    fw_md_table(c("Comparison", "Level", "Configuration", "Cells", "Identical apex sets", "Equal counts",
                  "Apexes in one run only", "Of them in the cores", "F1 first run", "F1 second run",
                  "Difference"), lt_mat(rows, 11)), lt_md_repeat_tops(tops))
}

# Added after the first score: the baseline tops of the same lasR calls, at the
# six levels (the QL2 job's native cells in a note).
lt_md_repeat_tops <- function(x) {
  out <- c("### Baseline tops of the same lasR calls", "",
           "Added after the first score: the baseline tops that the lasR calls making the",
           "rasters return (CHM-VWF on the raster with the smoothing rule, CHM-VWF with",
           "its smoothing off on the pit-filled raster), second run against the first.", "")
  if (!nrow(x)) return(c(out, "Not written: lidartree_repeat.csv holds no baseline tops.", ""))
  lab <- function(a) lt_lab(sub("_tops$", "", a))
  six <- x[!(x$part == "ql2" & !x$rung %in% FW_QL2_RUNGS), , drop = FALSE]
  rows <- lapply(seq_len(nrow(six)), function(i) with(six[i, ], c(
    comparison, rung, lab(arm), lt_int(cells), lt_int(equal_count_cells), lt_int(equal_n_apex_cells))))
  q <- x[x$part == "ql2" & !x$rung %in% FW_QL2_RUNGS, , drop = FALSE]
  note <- if (nrow(q)) c("Native cells of the QL2 job directory, not in the table:", "",
                         sprintf("- %s, %s: %d cells, %d with equal counts, %d with an equal apex count",
                                 q$comparison, lab(q$arm), q$cells, q$equal_count_cells, q$equal_n_apex_cells), "")
  c(out, fw_md_table(c("Comparison", "Level", "Tops", "Cells", "Equal counts", "Equal apex count"), lt_mat(rows, 6)),
    note)
}

# The markdown report of the tables in `tabs` (lt_read_tables). Returns the
# lines.
lt_tables_md <- function(tabs) {
  k <- tabs$contrasts
  out <- c("# lidaRtRee on the frozen density ladder: tables", "",
           "Five sites unless stated. Intervals are percentile intervals (2.5% and",
           "97.5%) over the paired plot resamples; a change is an arm minus its",
           "reference on the same resamples. Every number comes from the CSV files",
           "written beside this one.", "",
           lt_md_checks(tabs$checks), lt_md_observed(tabs$pooled), lt_md_primary(k, tabs$primary_adjusted),
           lt_md_same_raster(k, tabs$corrected_contrasts, tabs$interaction),
           lt_md_tables_changes(k), lt_md_every(k, tabs$corrected_contrasts, tabs$census_contrasts),
           lt_md_corrected(tabs$corrected, tabs$corrected_contrasts),
           lt_md_region(k, tabs$corrected_contrasts),
           lt_md_by_scope(k, "Change in F1 by site", SITES, "Scope: each site. F1 change [interval]."),
           lt_md_strata(tabs$strata, tabs$strata_contrasts),
           lt_md_null_recall(tabs$null_recall, tabs$null_recall_contrasts),
           lt_md_census(tabs$census, tabs$census_contrasts), lt_md_heights(tabs$heights),
           lt_md_cutoff(tabs$cutoff, tabs$cutoff_contrasts), lt_md_calls(tabs$calls, tabs$failures_all),
           if (!is.null(tabs[["repeat"]])) lt_md_repeat(tabs[["repeat"]]))
  sub("\\s+$", "", out)
}

## ---- run -----------------------------------------------------------------------------
lt_print_primary <- function(pooled, con, adj) {
  e <- pooled[pooled$scope == "five sites" & pooled$metric == "F1", , drop = FALSE]
  cat("\n== F1 [interval], five sites\n")
  for (r in intersect(BS_ORDER, e$rung)) for (a in intersect(LT_ARMS, e$arm)) {
    z <- e[e$rung == r & e$arm == a, ]
    cat(sprintf("%-7s %-20s %s  detections %d\n", r, a, fw_ci(z$estimate, z$lower, z$upper), as.integer(z$n_det)))
  }
  cat("\n== lidartree minus chm_vwf, F1, five sites (Bonferroni over", nrow(adj), "levels)\n")
  for (i in seq_len(nrow(adj))) with(adj[i, ], cat(sprintf(
    "%-7s %s  %s | adjusted [%+.3f, %+.3f] %s\n", rung, fw_ci(estimate, lower, upper, TRUE),
    con$reading[con$scope == "five sites" & con$arm == LT_PRIMARY & con$reference == LT_REFERENCE &
                  con$metric == "F1" & con$rung == rung], adj_lower, adj_upper, adjusted_reading)))
}

# The whole analysis for the settings `cfg` (lt_config): checks, pooled
# tables and markdown under cfg$out.
lt_run <- function(cfg) {
  if (fw_inside(cfg$out, lt_guarded_dirs(cfg)))
    stop("OUT must lie outside the job directories read and the sealed roots: ", cfg$out)
  # Every table this script writes is regenerated: older copies go before
  # anything is read, so no stale table survives a stop, and a marker says the
  # analysis is incomplete until its very last step.
  dir.create(cfg$out, recursive = TRUE, showWarnings = FALSE)
  unlink(file.path(cfg$out, c(paste0("lidartree_", LT_TABLES, ".csv"), "lidartree_tables.md")))
  marker <- file.path(cfg$out, LT_INCOMPLETE)
  writeLines(c(sprintf("analyze_lidartree.R started at %s and has not finished.", format(Sys.time())),
               "The script removes this file as its last step, after lidartree_tables.md is written."), marker)
  D <- lt_load(cfg)
  chk <- lt_checks(D, cfg)
  written <- character()
  put <- function(x, name) {
    p <- file.path(cfg$out, paste0("lidartree_", name, ".csv"))
    utils::write.csv(x, p, row.names = FALSE); written <<- c(written, p)
  }
  put(chk, "checks")
  cat("== checks\n")
  print(chk[c("check", "part", "arm", "cells", "identical", "within_slack", "failed", "stops")], row.names = FALSE)
  lt_assert_checks(chk)
  cat(sprintf("all %d check rows passed (%d reported only)\n", sum(chk$stops), sum(!chk$stops)))
  obs <- attr(chk, "observed")
  levels <- intersect(BS_ORDER, unique(obs$rung))

  ## Observed scores and crown-class recall: one set of resamples per level.
  Ws <- list(); pooled <- list(); con <- list(); strata <- list(); strata_con <- list(); inter <- list()
  for (r in levels) {
    x <- obs[obs$rung == r, , drop = FALSE]
    Ws[[r]] <- mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED)
    o <- lt_observed_rung(x, Ws[[r]]); s <- lt_strata_rung(x, Ws[[r]])
    pooled[[r]] <- o$est; con[[r]] <- o$con; strata[[r]] <- s$est; strata_con[[r]] <- s$con
    inter[[r]] <- lt_interaction_rung(x, Ws[[r]])         # added after the first score
  }
  pooled <- lt_sort(do.call(rbind, pooled))[LT_POOLED_COLS]
  contrasts <- lt_sort(lt_reading(do.call(rbind, con)))[c(LT_CONTRAST_COLS, "reading")]
  put(pooled, "pooled"); put(contrasts, "contrasts")
  put(lt_sort(do.call(rbind, strata)), "strata"); put(lt_sort(do.call(rbind, strata_con)), "strata_contrasts")
  adjusted <- lt_primary_adjusted(obs, contrasts)
  put(adjusted, "primary_adjusted")
  put(lt_sort(do.call(rbind, inter))[LT_INTERACTION_COLS], "interaction")
  lt_print_primary(pooled, contrasts, adjusted)

  ## Added after the first score: the matched height cutoff, on the level's
  ## resamples. Its cutoff 2 rows are the pooled result rows.
  rs <- attr(chk, "rescored")
  cut_est <- list(); cut_con <- list()
  for (r in levels) {
    p <- lt_cutoff_rung(rs[rs$rung == r, , drop = FALSE], Ws[[r]])
    cut_est[[r]] <- p$est; cut_con[[r]] <- p$con
  }
  cut_est <- lt_sort(do.call(rbind, cut_est))[LT_CUTOFF_COLS]
  cut_con <- lt_sort(do.call(rbind, cut_con))[LT_CUTOFF_CONTRAST_COLS]
  ref <- pooled[pooled$scope %in% names(BS_SCOPES) & pooled$arm %in% LT_CUTOFF_ARMS, , drop = FALSE]
  two <- cut_est[cut_est$cutoff == 2, , drop = FALSE]
  by <- c("scope", "rung", "arm", "metric")
  m <- merge(two, ref, by = by, suffixes = c("", ".pooled"))
  d <- if (nrow(two) == nrow(ref) && nrow(m) == nrow(ref)) bs_max_diff(two, ref, by) else Inf
  same <- nrow(m) == nrow(ref) && all(m$n_ref == m$n_ref.pooled & m$n_det == m$n_det.pooled &
                                        m$TP == m$TP.pooled & m$tp_core == m$tp_core.pooled)
  cat(sprintf("cutoff 2 rows against the pooled rows (%s): max |diff| %.2g, counts %s\n", LT_ADDED, d,
              if (same) "equal" else "differ"))
  if (d > BS_TOL || !same) stop("The cutoff 2 rows differ from the pooled result rows")
  put(cut_est, "cutoff"); put(cut_con, "cutoff_contrasts")

  ## Chance agreement at each radius.
  if (!is.null(D[["null_cells"]])) {
    cs <- list(); cc <- list(); nr <- list(); nc <- list()
    for (tol in names(D[["null_cells"]])) {
      t <- as.numeric(tol)
      cells <- lt_drop_failed(D[["null_cells"]][[tol]], D$failures)
      for (r in levels) {
        x <- cells[cells$rung == r, , drop = FALSE]
        o <- obs[obs$rung == r, , drop = FALSE]
        res <- lt_corrected_rung(x, unique(paste(o$site, o$plot, sep = "::")))
        rec <- lt_null_recall_rung(x, Ws[[r]])
        cs[[length(cs) + 1]] <- cbind(tol = t, res$scores); cc[[length(cc) + 1]] <- cbind(tol = t, res$contrasts)
        nr[[length(nr) + 1]] <- cbind(tol = t, rec$est); nc[[length(nc) + 1]] <- cbind(tol = t, rec$con)
      }
    }
    cs <- lt_sort(do.call(rbind, cs)); cc <- lt_sort(do.call(rbind, cc))
    # The observed F1 of the null cells at 4 m is the pooled result rows' F1.
    if (4 %in% cfg$tols) {
      d <- bs_max_diff(cs[cs$tol == 4 & cs$metric == "F1", , drop = FALSE],
                       pooled[pooled$metric == "F1" & pooled$scope %in% names(BS_SCOPES), , drop = FALSE],
                       c("scope", "arm", "rung"))
      cat(sprintf("\nobserved F1 of the 4 m null cells against the pooled rows: max |diff| %.2g\n", d))
      if (d > BS_TOL) stop("The observed F1 of the null cells differs from the pooled result rows")
    }
    put(cs, "corrected"); put(cc, "corrected_contrasts")
    put(lt_sort(do.call(rbind, nr)), "null_recall"); put(lt_sort(do.call(rbind, nc)), "null_recall_contrasts")
  }

  ## Censused subplots: resamples over each level's censused plots.
  if (!is.null(D[["census"]])) {
    cen <- lt_drop_failed(D[["census"]], D$failures)
    est <- list(); cco <- list()
    for (r in levels) {
      part <- if (r %in% lt_scored(cfg, "ql2")) "ql2" else "main"
      x <- cen[cen$part == part & cen$rung == r, , drop = FALSE]
      p <- lt_pool_rung(x, mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED), BS_SCOPES)
      est[[r]] <- p$est; cco[[r]] <- p$con
    }
    put(lt_sort(do.call(rbind, est)), "census"); put(lt_sort(do.call(rbind, cco))[LT_CONTRAST_COLS],
                                                     "census_contrasts")
  }

  ## Descriptive tables.
  h <- lt_heights(obs, D)
  off <- h[h$n_core != h$n_det, , drop = FALSE]
  if (nrow(off)) message(nrow(off), " heights rows count other core apexes than the result rows' n_det")
  put(lt_sort(h), "heights")
  put(lt_calls(D, cfg), "calls")
  put(D$failures, "failures_all")
  # The configurations' rows first, in the order of the first version, then
  # the baseline tops (added after the first score).
  reps <- list()
  if (!is.null(cfg$repeat_dir)) reps$`repeat` <- lt_repeat(D, cfg$repeat_dir, "repeat", 0L, cfg)
  if (!is.null(cfg$other_dir)) reps$other_seed <- lt_repeat(D, cfg$other_dir, "other_seed", 1L, cfg)
  if (length(reps)) put(rbind(lt_sort(do.call(rbind, lapply(reps, `[[`, "configs"))),
                              do.call(rbind, lapply(reps, `[[`, "tops"))), "repeat")

  md <- file.path(cfg$out, "lidartree_tables.md")
  writeLines(lt_tables_md(lt_read_tables(cfg$out)), md, useBytes = TRUE)
  written <- c(written, md)
  unlink(marker)
  cat("\nwrote:\n", paste0("  ", written, "\n"), sep = "")
  invisible(written)
}

main <- function() {
  options(width = 200)
  cfg <- lt_config(lt_args(commandArgs(TRUE)), .job_dir(create = FALSE))
  lt_run(cfg)
}

if (sys.nframe() == 0L) main()
