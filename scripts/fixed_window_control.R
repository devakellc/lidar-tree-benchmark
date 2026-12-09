#!/usr/bin/env Rscript
.fw_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
fw_bs <- Find(file.exists, c(
  if (length(.fw_file)) file.path(dirname(sub("^--file=", "", .fw_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(fw_bs)) stop("bootstrap.R not found")
source(fw_bs[1]); rm(fw_bs, .fw_file)
source(.find("baseline_smoothing_sensitivity.R"))

# Fixed-window control of the CHM-VWF baseline, as declared in
# docs/fixed-window-control-protocol.md. The control is the baseline's own
# pipeline with one constant local-maximum window diameter (WINDOWS, metres;
# PRIMARY is the primary control, the others bracket it), run with the declared
# smoothing rule ("declared") and with the smoothing off ("unsmoothed"), on the
# sealed 2021 root and on the QL2 rung's root. run_fixed_window_control.sh
# writes one job directory per run under FIXED=: ws<w>[_nosmooth][_ql2] for the
# windows and variable[_nosmooth][_ql2] for the parity re-runs of the variable
# window through the same driver. The variable-window baselines are the paper's
# job directories: CLAUDE_JOB_DIR (declared), NOSMOOTH= (unsmoothed) and their
# QL2 twins QL2= and NOSMOOTH_QL2=.
# A group is one smoothing setting x one arm ("variable" or ws<w>); the two
# references are the variable window under either smoothing setting.
# Checks run first and are written to fixed_window_checks.csv; the script stops
# when any fails:
#   window      control rows carry ws_fixed equal to their window and
#               smooth_below equal to their smoothing threshold (8 declared, 0
#               off); baseline and parity rows carry neither
#   root_stamp  every job's CHM-VWF detections carry its sealed root's stamp
#   parity      the variable-window re-runs repeat the paper's cells: equal
#               reference and true positives, detections and matched detections
#               within one (bs_native_mismatch); a cell held by one run only fails
#   ql2_native  each group's QL2 job repeats its main job's native cells, to the
#               same tolerance
#   support     at every rung every group scored the same plots with the same
#               reference counts as the declared variable window
# Observed scores (nominal plot core, 4 m) pool summed counts per rung with the
# master-table resamples (one set per rung, shared by every group, scope and
# metric), for five sites, each region and each site: recall, precision and F1
# of every group and each group minus either reference, with the reading of
# the primary window's F1 difference under its own smoothing setting. Crown-
# class recall pools round(rec * n) per class the same way. With the chance
# nulls of every group (paper_sensitivity.R MODE=null in each job directory),
# the null F1, the null share and the corrected F1, (F1 - null F1) / (1 - null
# F1), at each radius of NULL_TOLS, and each group minus either reference in
# observed and corrected F1; the script stops unless the observed F1 equals the
# pooled result rows and every corrected F1 equals its job directory's own null
# summary, to 1e-9. With the censused-subplot scores of the primary window and
# the variable window (score_census_support.R), the same pooled scores and
# differences inside the censused subplot interiors.
# Inputs are never intersected: unequal plots, reference counts or census
# support stop the script. The null cells' observed variant and the census
# scorer's nominal-box scores must repeat the result rows' counts of the same
# cells (reference and detections at every radius, true positives at 4 m and
# in the box), and every census job holds exactly its part's rungs with every
# group present at every rung. A missing null or census input stops the script
# as well, unless ALLOW_MISSING=1, which leaves those tables out and says what
# is missing.
# Added after the first score: the primary differences with Bonferroni-adjusted
# intervals over their number (fixed_window_primary_adjusted.csv), the native
# rung split by the declared rule's threshold into smoothed and unsmoothed
# plots (fixed_window_native_split{,_contrasts}.csv), the paired interaction of
# the smoothing setting with each window, its difference from the variable
# window under the declared rule minus the same difference with the smoothing
# off, per rung and scope and for the native split's subsets
# (fixed_window_interaction.csv) and, with the nulls, the recall of the
# detections and of their shifted copies by crown layer
# (fixed_window_null_recall{,_contrasts}.csv).
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/fixed_window_control.R
#     FIXED=<dir of the fixed-window job directories> [WINDOWS=2.5,3,5]
#     [PRIMARY=2.5] [NOSMOOTH=<job dir>] [QL2=<job dir>] [NOSMOOTH_QL2=<job dir>]
#     [FROZEN_ROOT=<root>] [FROZEN_ROOT_QL2=<root>] [NULL_TOLS=4,2]
#     [OUT=<dir>] [ALLOW_MISSING=0|1]
# NOSMOOTH defaults to <job dir>/../paper_runs_nosmooth, QL2 to
# <job dir>/../paper_runs_ql2, NOSMOOTH_QL2 to <NOSMOOTH>_ql2, FROZEN_ROOT to
# <job dir>/neon/frozen_2021, FROZEN_ROOT_QL2 to <QL2>/neon/frozen_2021_ql2 and
# OUT to <FIXED>/analysis. Writes <OUT>/fixed_window_{checks,pooled,contrasts,
# strata,strata_contrasts}.csv and, with their inputs,
# fixed_window_corrected{,_contrasts}.csv and fixed_window_census{,_contrasts}.csv;
# then fixed_window_tables.md, the five-site tables (and the regional F1
# changes) as markdown, made from those CSV files alone.

# Smoothing settings, the two references, the QL2 root's own rungs, the scopes
# of the observed tables (the corrected, crown-class and census tables pool
# BS_SCOPES: five sites and each region), the window tolerance and the census
# score file of score_census_support.R under a job directory.
FW_SMOOTHING <- c("declared", "unsmoothed")
FW_REFS <- c(declared = "declared|variable", unsmoothed = "unsmoothed|variable")
# The smoothing threshold (first returns/m²) each setting passes to the driver,
# recorded in the fixed-window rows as smooth_below.
FW_SMOOTH_BELOW <- c(declared = 8, unsmoothed = 0)
# The Bonferroni-adjusted intervals of the primary differences: family level and
# resamples.
FW_ALPHA <- 0.05
FW_ADJ_N_BOOT <- 20000L
# Recall strata of the null cells: reference and true-positive columns.
FW_NULL_STRATA <- list(all = c("n_ref", "TP"), overstory = c("n_over", "tp_over"),
                       understory = c("n_under", "tp_under"))
FW_QL2_RUNGS <- setdiff(BS_ORDER, MT_RUNGS)
FW_SCOPES <- c(BS_SCOPES, setNames(as.list(SITES), SITES))
FW_METRICS <- c("recall", "precision", "F1")
FW_WS_TOL <- 1e-9
FW_CENSUS <- file.path("census_support_scores", "nearest_ladder", "census_support_scores.csv")
FW_READINGS <- c(earns = "variable window earns F1", costs = "variable window costs F1",
                 none = "no measurable difference")
FW_POOLED_COLS <- c("scope", "rung", "pulses_m2", "smoothing", "arm", "window_m", "n_plots", "n_ref",
                    "n_det", "TP", "metric", "estimate", "lower", "upper")
FW_CONTRAST_COLS <- c("scope", "rung", "n_plots", "reference", "smoothing", "arm", "window_m",
                      "same_smoothing", "metric", "estimate", "lower", "upper", "det_ratio")
FW_ARGS <- c("FIXED", "WINDOWS", "PRIMARY", "NOSMOOTH", "QL2", "NOSMOOTH_QL2", "FROZEN_ROOT",
             "FROZEN_ROOT_QL2", "NULL_TOLS", "OUT", "ALLOW_MISSING")

## ---- configuration and job directories ---------------------------------------------
# The arm label of a window (ws2.5, ws3, ws5) and the window of an arm label
# (NA for the variable window).
fw_arm <- function(w) paste0("ws", sprintf("%g", w))
fw_window <- function(arm) {
  w <- rep(NA_real_, length(arm)); f <- arm != "variable"
  w[f] <- as.numeric(sub("^ws", "", arm[f])); w
}

# The run's settings from the KEY=VALUE arguments `A` and the job directory
# `d` (the paper's, CLAUDE_JOB_DIR); unknown keys stop.
fw_config <- function(A, d) {
  bad <- setdiff(names(A), FW_ARGS)
  if (length(bad)) stop("Unknown argument(s): ", paste(bad, collapse = ", "))
  num <- function(key, def) as.numeric(strsplit(if (is.null(A[[key]])) def else A[[key]], ",",
                                                fixed = TRUE)[[1]])
  fixed <- A[["FIXED"]]
  if (is.null(fixed) || !nzchar(fixed)) stop("FIXED=<dir of the fixed-window job directories> is required")
  windows <- suppressWarnings(num("WINDOWS", "2.5,3,5"))
  if (!length(windows) || anyNA(windows) || any(!is.finite(windows) | windows <= 0) ||
      anyDuplicated(windows)) stop("WINDOWS must list distinct positive window diameters in metres")
  primary <- suppressWarnings(num("PRIMARY", "2.5"))
  if (length(primary) != 1 || is.na(primary) || !any(abs(windows - primary) < FW_WS_TOL))
    stop("PRIMARY must be one of WINDOWS")
  tols <- suppressWarnings(num("NULL_TOLS", "4,2"))
  if (!length(tols) || anyNA(tols) || any(tols <= 0)) stop("NULL_TOLS must list positive radii in metres")
  allow <- if (is.null(A[["ALLOW_MISSING"]])) "0" else A[["ALLOW_MISSING"]]
  if (!allow %in% c("0", "1")) stop("ALLOW_MISSING must be 0 or 1")
  ns <- if (is.null(A[["NOSMOOTH"]])) file.path(dirname(d), "paper_runs_nosmooth") else A[["NOSMOOTH"]]
  ql2 <- if (is.null(A[["QL2"]])) file.path(dirname(d), "paper_runs_ql2") else A[["QL2"]]
  list(job = d, nosmooth = ns, job_ql2 = ql2,
       nosmooth_ql2 = if (is.null(A[["NOSMOOTH_QL2"]])) paste0(sub("/+$", "", ns), "_ql2") else
         A[["NOSMOOTH_QL2"]],
       fixed = fixed, windows = sort(windows), primary = primary, tols = tols,
       root = frozen_root(d, A[["FROZEN_ROOT"]]),
       root_ql2 = if (is.null(A[["FROZEN_ROOT_QL2"]])) file.path(ql2, "neon", "frozen_2021_ql2") else
         A[["FROZEN_ROOT_QL2"]],
       out = if (is.null(A[["OUT"]])) file.path(fixed, "analysis") else A[["OUT"]],
       allow_missing = allow == "1")
}

# One row per job directory: its role (baseline, control or parity), group,
# window, part (main: the 2021 root's ladder; ql2: the QL2 root), path and
# sealed root.
fw_jobs <- function(cfg) {
  out <- list()
  for (sm in FW_SMOOTHING) for (part in c("main", "ql2")) {
    sfx <- paste0(if (sm == "unsmoothed") "_nosmooth", if (part == "ql2") "_ql2")
    base <- cfg[[paste0(if (sm == "declared") "job" else "nosmooth", if (part == "ql2") "_ql2")]]
    add <- function(role, arm, window, job)
      out[[length(out) + 1]] <<- data.frame(role = role, smoothing = sm, arm = arm, window_m = window,
                                            part = part, job = job, stringsAsFactors = FALSE)
    add("baseline", "variable", NA_real_, base)
    for (w in cfg$windows) add("control", fw_arm(w), w, file.path(cfg$fixed, paste0(fw_arm(w), sfx)))
    add("parity", "variable", NA_real_, file.path(cfg$fixed, paste0("variable", sfx)))
  }
  x <- do.call(rbind, out)
  x$root <- ifelse(x$part == "ql2", cfg$root_ql2, cfg$root)
  x$name <- basename(sub("/+$", "", x$job)); x$root_name <- basename(sub("/+$", "", x$root))
  x
}

# The rungs a part holds (the QL2 root also scores its native cells) and the
# rungs it contributes to the pooled tables.
fw_part_rungs <- function(part) if (part == "ql2") c("native", FW_QL2_RUNGS) else MT_RUNGS
fw_scored_rungs <- function(part) if (part == "ql2") FW_QL2_RUNGS else MT_RUNGS

# TRUE when `path` is, or lies inside, one of `dirs` (paths resolved through
# their deepest existing ancestor, so OUT need not exist yet).
fw_abs <- function(p) {
  p <- path.expand(p); tail <- character()
  while (!file.exists(p) && dirname(p) != p) { tail <- c(basename(p), tail); p <- dirname(p) }
  do.call(file.path, as.list(c(normalizePath(p), tail)))
}
fw_inside <- function(path, dirs)
  any(startsWith(paste0(fw_abs(path), "/"), paste0(vapply(dirs, fw_abs, ""), "/")))

## ---- result rows ---------------------------------------------------------------------
# A job directory's CHM-VWF result rows at every site; ws_fixed and smooth_below
# are NA where the file has no such column. Stops when a site's file or rows
# are missing, a needed column is absent or a cell is repeated.
fw_read_job <- function(job, sites = SITES) {
  keep <- c("site", "plot", "rung", "frdens", "n_ref", "n_det", "TP", "precision", MT_STRATUM_COLS)
  x <- do.call(rbind, lapply(sites, function(s) {
    f <- file.path(job, "neon", s, "lidrplugins_results.csv")
    if (!file.exists(f)) stop("No results at ", f)
    x <- read.csv(f, stringsAsFactors = FALSE, colClasses = c(rung = "character"))
    miss <- setdiff(c(keep, "detector"), names(x))
    if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
    num <- function(col) if (col %in% names(x)) as.numeric(x[[col]]) else rep(NA_real_, nrow(x))
    on <- x$detector == "chm_vwf"
    if (!any(on)) stop("No CHM-VWF rows in ", f)
    cbind(x[on, keep, drop = FALSE], ws_fixed = num("ws_fixed")[on], smooth_below = num("smooth_below")[on])
  }))
  if (anyDuplicated(paste(x$site, x$plot, x$rung))) stop("Repeated CHM-VWF cells under ", job)
  rownames(x) <- NULL
  x
}

# A job's rows at `rungs`, labelled with its group, with the matched core
# detections recovered as round(precision * n_det) (0 without detections).
fw_label_rows <- function(rows, j, rungs) {
  x <- rows[rows$rung %in% rungs, , drop = FALSE]
  x$smoothing <- rep(j$smoothing, nrow(x)); x$arm <- rep(j$arm, nrow(x))
  x$window_m <- rep(j$window_m, nrow(x)); x$root_name <- rep(j$root_name, nrow(x))
  x$tp_core <- ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)
  x
}

## ---- checks --------------------------------------------------------------------------
fw_check_row <- function(check, j, cells, identical, within_slack, failed, detail)
  data.frame(check = check, smoothing = j$smoothing, arm = j$arm, root = j$root_name,
             cells = as.integer(cells), identical = as.integer(identical),
             within_slack = as.integer(within_slack), failed = as.integer(failed), detail = detail,
             stringsAsFactors = FALSE)

# Window: rows of a fixed window (`window` a number) carry ws_fixed equal to it
# and smooth_below equal to the smoothing threshold of their run (`threshold`,
# FW_SMOOTH_BELOW); rows of the variable window (`window` NA) carry neither.
fw_check_window <- function(rows, window, threshold = NA_real_) {
  ws <- rows$ws_fixed; sb <- rows$smooth_below
  is_val <- function(x, v) !is.na(x) & abs(x - v) <= FW_WS_TOL
  ok <- if (is.na(window)) is.na(ws) & is.na(sb) else is_val(ws, window) & is_val(sb, threshold)
  vals <- function(x) paste(unique(format(x[!ok])), collapse = ", ")
  seen <- sprintf("ws_fixed %s; smooth_below %s", vals(ws), vals(sb))
  detail <- if (all(ok)) {
    if (is.na(window)) "no ws_fixed or smooth_below" else
      sprintf("ws_fixed %g and smooth_below %g in every row", window, threshold)
  } else if (is.na(window)) sprintf("%d rows carry ws_fixed or smooth_below (%s)", sum(!ok), seen) else
    sprintf("%d rows without ws_fixed %g and smooth_below %g (%s)", sum(!ok), window, threshold, seen)
  list(cells = length(ok), identical = sum(ok), within_slack = NA, failed = sum(!ok), detail = detail)
}

# Root stamp: the CHM-VWF detections of `job` at every site carry the stamp of
# the sealed `root`; an unsealed root stops.
fw_check_stamp <- function(job, root, sites = SITES) {
  if (!frozen_sealed(root)) stop("No sealed frozen root at ", root)
  ok <- vapply(sites, function(s)
    frozen_stamp_check(file.path(job, "neon", s, "chm_vwf_detections"), root, strict = FALSE), logical(1))
  list(cells = length(ok), identical = sum(ok), within_slack = NA, failed = sum(!ok),
       detail = if (all(ok)) paste("stamped at", paste(sites, collapse = ",")) else
         paste("no stamp of the root at", paste(sites[!ok], collapse = ",")))
}

# Cell-by-cell comparison of two runs' rows at `rungs` with the tolerance of
# bs_native_mismatch (equal reference and true positives; detections and
# matched detections within `slack`). Counts the cells either run holds, those
# identical in all four counts, those within the slack, and the failed ones: a
# cell held by one run only fails. Attribute "failing" lists the failed cells.
fw_compare_cells <- function(ref, other, rungs, slack = 1) {
  cols <- c("site", "plot", "rung", "n_ref", "n_det", "TP", "precision")
  ref <- ref[ref$rung %in% rungs, cols, drop = FALSE]
  other <- other[other$rung %in% rungs, cols, drop = FALSE]
  ref$detector <- rep("chm_vwf", nrow(ref)); other$detector <- rep("chm_vwf", nrow(other))
  key <- function(x) paste(x$site, x$plot, x$rung, sep = "::")
  tpc <- function(p, n) ifelse(n > 0, round(p * n), 0)
  failing <- character(); slack_n <- 0L
  for (r in rungs) {
    m <- bs_native_mismatch(ref, other, rung = r, slack = slack)
    slack_n <- slack_n + attr(m, "within_slack")
    if (nrow(m)) failing <- c(failing, ifelse(
      is.na(m$n_ref.main), sprintf("%s::%s::%s only in the second run", m$site, m$plot, r),
      sprintf("%s::%s::%s n_ref %d/%d TP %d/%d n_det %d/%d tp_core %g/%g", m$site, m$plot, r,
              m$n_ref.main, m$n_ref, m$TP.main, m$TP, m$n_det.main, m$n_det,
              tpc(m$precision.main, m$n_det.main), tpc(m$precision, m$n_det))))
  }
  absent <- setdiff(key(ref), key(other))
  failing <- c(failing, if (length(absent)) paste(absent, "only in the first run"))
  both <- merge(ref, other, by = c("site", "plot", "rung"), suffixes = c(".ref", ""))
  same <- both$n_ref == both$n_ref.ref & both$TP == both$TP.ref & both$n_det == both$n_det.ref &
    tpc(both$precision, both$n_det) == tpc(both$precision.ref, both$n_det.ref)
  structure(list(cells = length(union(key(ref), key(other))), identical = sum(same),
                 within_slack = slack_n, failed = length(failing)), failing = failing)
}

# Support: at every rung each group holds the plots of the reference group with
# the same reference counts. One check row per group and root; attribute
# "differences" lists every absent or extra plot and every differing n_ref.
fw_check_support <- function(obs, ref = FW_REFS[["declared"]]) {
  grp <- paste(obs$smoothing, obs$arm, sep = "|")
  if (!ref %in% grp) stop("No ", ref, " rows to compare support with")
  key <- paste(obs$site, obs$plot, sep = "::")
  rows <- list(); diffs <- character()
  groups <- unique(obs[c("smoothing", "arm")])
  for (i in seq_len(nrow(groups))) for (rn in unique(obs$root_name)) {
    g <- paste(groups$smoothing[i], groups$arm[i], sep = "|")
    cells <- 0L; bad <- character()
    for (r in unique(obs$rung[obs$root_name == rn])) {
      a <- grp == ref & obs$rung == r; b <- grp == g & obs$rung == r
      ka <- key[a]; kb <- key[b]; common <- intersect(ka, kb)
      ne <- obs$n_ref[a][match(common, ka)] != obs$n_ref[b][match(common, kb)]
      cells <- cells + length(union(ka, kb))
      bad <- c(bad, if (!any(b)) sprintf("%s: no cells at rung %s", g, r),
               sprintf("%s: %s@%s absent", g, setdiff(ka, kb), r),
               sprintf("%s: %s@%s not in %s", g, setdiff(kb, ka), r, ref),
               sprintf("%s: %s@%s n_ref %d, %d in %s", g, common[ne], r, obs$n_ref[b][match(common[ne], kb)],
                       obs$n_ref[a][match(common[ne], ka)], ref))
    }
    nb <- length(bad)
    rows[[length(rows) + 1]] <- fw_check_row(
      "support", list(smoothing = groups$smoothing[i], arm = groups$arm[i], root_name = rn), cells,
      cells - nb + sum(grepl(": no cells at rung", bad)), NA, nb,
      if (nb) paste(utils::head(sub("^[^:]*: ", "", bad), 5), collapse = "; ") else
        paste("the plots and reference counts of", ref))
    diffs <- c(diffs, bad)
  }
  structure(do.call(rbind, rows), differences = diffs)
}

# Every check of the job directories in `jobs` given their result rows (a list
# in the order of `jobs`): window, root stamp, parity, QL2 native and support.
fw_checks <- function(jobs, rows, sites = SITES) {
  out <- list(); failing <- character()
  add <- function(check, j, r, detail = r$detail) {
    out[[length(out) + 1]] <<- fw_check_row(check, j, r$cells, r$identical, r$within_slack, r$failed,
                                            detail)
    if (!is.null(attr(r, "failing"))) failing <<- c(failing, attr(r, "failing"))
  }
  for (i in seq_len(nrow(jobs))) {
    r <- fw_check_window(rows[[i]], jobs$window_m[i],
                         if (jobs$role[i] == "control") FW_SMOOTH_BELOW[[jobs$smoothing[i]]] else NA_real_)
    add("window", jobs[i, ], r, paste0(jobs$name[i], ": ", r$detail))
  }
  for (i in seq_len(nrow(jobs))) {
    r <- fw_check_stamp(jobs$job[i], jobs$root[i], sites)
    add("root_stamp", jobs[i, ], r, paste0(jobs$name[i], ": ", r$detail))
  }
  at <- function(role, sm, arm, part)
    which(jobs$role == role & jobs$smoothing == sm & jobs$arm == arm & jobs$part == part)
  cmp_detail <- function(a, b, rungs, r) paste0(
    jobs$name[b], " against ", jobs$name[a], " at ", paste(rungs, collapse = ","),
    if (r$failed) paste0("; ", paste(utils::head(attr(r, "failing"), 3), collapse = "; ")) else "")
  for (sm in FW_SMOOTHING) for (part in c("main", "ql2")) {
    a <- at("baseline", sm, "variable", part); b <- at("parity", sm, "variable", part)
    rungs <- fw_part_rungs(part)
    r <- fw_compare_cells(rows[[a]], rows[[b]], rungs)
    add("parity", jobs[b, ], r, cmp_detail(a, b, rungs, r))
  }
  grp <- unique(jobs[jobs$role != "parity", c("smoothing", "arm")])
  for (k in seq_len(nrow(grp))) {
    role <- if (grp$arm[k] == "variable") "baseline" else "control"
    a <- at(role, grp$smoothing[k], grp$arm[k], "main"); b <- at(role, grp$smoothing[k], grp$arm[k], "ql2")
    r <- fw_compare_cells(rows[[a]], rows[[b]], "native")
    add("ql2_native", jobs[b, ], r, cmp_detail(a, b, "native", r))
  }
  obs <- fw_observed_rows(jobs, rows)
  sup <- fw_check_support(obs)
  chk <- rbind(do.call(rbind, out), sup)
  structure(chk, failing = c(failing, attr(sup, "differences")), observed = obs)
}

# The scored rows of the baseline and control jobs: the main ladder from the
# main jobs and the QL2 root's own rungs from the QL2 jobs.
fw_observed_rows <- function(jobs, rows) {
  use <- which(jobs$role != "parity")
  x <- do.call(rbind, lapply(use, function(i)
    fw_label_rows(rows[[i]], jobs[i, ], fw_scored_rungs(jobs$part[i]))))
  rownames(x) <- NULL
  x
}

# Prints the failed checks and their cells, then stops when any check failed.
fw_assert_checks <- function(chk) {
  bad <- chk[chk$failed > 0, , drop = FALSE]
  if (!nrow(bad)) return(invisible(TRUE))
  f <- attr(chk, "failing")
  if (length(f)) cat("failing cells (first 40):\n", paste0("  ", utils::head(f, 40), "\n"), sep = "")
  stop(nrow(bad), " check(s) failed: ", paste(unique(bad$check), collapse = ", "))
}

## ---- pooled scores and differences ---------------------------------------------------
# Each group minus either reference in `metrics`, paired over the resamples of
# the score set `s` (groups smoothing|arm|rung at rung `r`), with the ratio of
# the two groups' pooled detections.
fw_contrasts <- function(s, r, refs = FW_REFS, metrics = FW_METRICS) {
  E <- s$estimate; gid <- paste(E$smoothing, E$arm, sep = "|")
  out <- list()
  for (rn in names(refs)) {
    ref <- refs[[rn]]; j <- match(ref, gid)
    if (is.na(j)) stop("No reference group ", ref, " at rung ", r)
    for (i in which(gid != ref)) for (m in metrics) {
      ct <- mt_contrast(s, paste(ref, r, sep = "|"), paste(gid[i], r, sep = "|"), m)
      out[[length(out) + 1]] <- data.frame(
        reference = rn, smoothing = E$smoothing[i], arm = E$arm[i], window_m = fw_window(E$arm[i]),
        same_smoothing = E$smoothing[i] == E$smoothing[j], metric = m, estimate = ct$estimate,
        lower = ct$lower, upper = ct$upper, det_ratio = E$n_det[i] / E$n_det[j], stringsAsFactors = FALSE)
    }
  }
  do.call(rbind, out)
}

# Pooled recall, precision and F1 of one rung's rows (every group on the plots
# of W) and each group minus either reference, per scope; W rows are split by
# site so every scope shares the rung's resamples.
fw_pool_rung <- function(x, W, scopes, refs = FW_REFS) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    s <- mt_boot_scores(x[x$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                        c("smoothing", "arm", "rung"))
    e <- mt_intervals(s)
    est[[sc]] <- data.frame(scope = sc, rung = r, smoothing = e$smoothing, arm = e$arm,
                            window_m = fw_window(e$arm), n_plots = e$n_plots, n_ref = e$n_ref,
                            n_det = e$n_det, TP = e$TP, metric = e$metric, estimate = e$estimate,
                            lower = e$lower, upper = e$upper, stringsAsFactors = FALSE)
    con[[sc]] <- cbind(data.frame(scope = sc, rung = r, n_plots = sum(keep), stringsAsFactors = FALSE),
                       fw_contrasts(s, r, refs))
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

# The observed tables of one rung: pooled scores with the median first-return
# density of the declared variable window's plots in each scope, and contrasts.
fw_observed_rung <- function(x, W, scopes = FW_SCOPES, refs = FW_REFS) {
  p <- fw_pool_rung(x, W, scopes, refs)
  ref <- x[paste(x$smoothing, x$arm, sep = "|") == refs[[1]], , drop = FALSE]
  pul <- vapply(scopes, function(s) stats::median(ref$frdens[ref$site %in% s]), numeric(1))
  p$est$pulses_m2 <- unname(pul[p$est$scope])
  list(est = p$est[, FW_POOLED_COLS], con = p$con)
}

# The reading of the primary window's F1 difference from the variable window
# under the same smoothing setting, five sites: the variable window earns F1
# where the interval of (fixed minus variable) lies below zero, costs F1 where
# it lies above, and no measurable difference otherwise; NA in every other row.
fw_reading <- function(con, primary) {
  sel <- con$scope == "five sites" & con$same_smoothing & con$metric == "F1" & !is.na(con$window_m) &
    abs(con$window_m - primary) < FW_WS_TOL
  con$reading <- NA_character_
  con$reading[sel] <- ifelse(con$upper[sel] < 0, FW_READINGS[["earns"]],
                             ifelse(con$lower[sel] > 0, FW_READINGS[["costs"]], FW_READINGS[["none"]]))
  con
}

# Crown-class recall of one rung's rows with the rung's resamples W: per scope
# and stratum of MT_STRATA, each group's recall pooled from round(rec * n) per
# class (mt_stratum_rows) and each group minus either reference.
fw_strata_rung <- function(x, W, scopes = BS_SCOPES, refs = FW_REFS) {
  x$detector <- paste(x$smoothing, x$arm, sep = "|")
  st <- mt_stratum_rows(x)
  if (is.null(st)) stop("The result rows lack the crown-class columns")
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  split_det <- function(det) list(smoothing = sub("\\|.*", "", det), arm = sub(".*\\|", "", det))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    for (k in names(MT_STRATA)) {
      s <- mt_boot_scores(st[st$stratum == k & st$site %in% scopes[[sc]], , drop = FALSE],
                          W[keep, , drop = FALSE], c("detector", "rung"))
      e <- mt_intervals(s, "recall"); g <- split_det(e$detector)
      est[[length(est) + 1]] <- data.frame(
        scope = sc, rung = r, smoothing = g$smoothing, arm = g$arm, window_m = fw_window(g$arm),
        stratum = k, n_ref = e$n_ref, TP = e$TP, estimate = e$estimate, lower = e$lower,
        upper = e$upper, stringsAsFactors = FALSE)
      for (rn in names(refs)) for (d in setdiff(e$detector, refs[[rn]])) {
        ct <- mt_contrast(s, paste(refs[[rn]], r, sep = "|"), paste(d, r, sep = "|"), "recall")
        g <- split_det(d)
        con[[length(con) + 1]] <- data.frame(
          scope = sc, rung = r, smoothing = g$smoothing, arm = g$arm, window_m = fw_window(g$arm),
          stratum = k, reference = rn, same_smoothing = g$smoothing == sub("\\|.*", "", refs[[rn]]),
          estimate = ct$estimate, lower = ct$lower, upper = ct$upper, stringsAsFactors = FALSE)
      }
    }
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

## ---- chance agreement --------------------------------------------------------------
# Corrected F1 of one rung's null cells (variants "baseline" and "null", groups
# smoothing x arm) by bs_corrected_rung, after requiring that every group and
# variant holds the same plots, and those of `plots` ("site::plot") when given.
# Returns the scores (F1, null_F1, null_share, F1_corrected) and each group
# minus either reference in observed and corrected F1.
fw_corrected_rung <- function(x, plots = NULL, scopes = BS_SCOPES, refs = FW_REFS,
                              n_boot = MT_N_BOOT, seed = MT_SEED) {
  key <- paste(x$site, x$plot, sep = "::")
  sets <- split(key, paste(x$variant, x$smoothing, x$arm, sep = "|"))
  want <- if (is.null(plots)) sets[[1]] else plots
  bad <- names(sets)[!vapply(sets, function(s) setequal(s, want), logical(1))]
  if (length(bad)) stop("At rung ", paste(unique(x$rung), collapse = ","), " the null cells of ",
                        paste(bad, collapse = ", "), " cover other plots than ",
                        if (is.null(plots)) names(sets)[1] else "the scored result rows")
  x$detector <- paste(x$smoothing, x$arm, sep = "|")
  res <- bs_corrected_rung(x, refs = refs, scopes = scopes, n_boot = n_boot, seed = seed)
  sc <- res$scores; ld <- res$leads
  sc <- data.frame(scope = sc$scope, rung = sc$rung, n_plots = sc$n_plots,
                   smoothing = sub("\\|.*", "", sc$detector), arm = sub(".*\\|", "", sc$detector),
                   window_m = fw_window(sub(".*\\|", "", sc$detector)), metric = sc$metric,
                   estimate = sc$estimate, lower = sc$lower, upper = sc$upper, stringsAsFactors = FALSE)
  to <- strsplit(ld$to, "|", fixed = TRUE)
  ref <- sub("^lead over ", "", ld$contrast)
  sm <- vapply(to, `[`, "", 1); arm <- vapply(to, `[`, "", 2)
  ld <- data.frame(scope = ld$scope, rung = ld$rung, n_plots = ld$n_plots, reference = ref,
                   smoothing = sm, arm = arm, window_m = fw_window(arm),
                   same_smoothing = sm == sub("\\|.*", "", refs[ref]), kind = ld$kind,
                   estimate = ld$estimate, lower = ld$lower, upper = ld$upper, stringsAsFactors = FALSE)
  list(scores = sc, contrasts = ld)
}

# The chance-null cells of a job directory (paper_sensitivity.R MODE=null) at
# radius `tol`: CHM-VWF's observed ("baseline") and null cells at `rungs`, with
# the crown-class counts bs_read_null leaves out (n_over, tp_over, n_under,
# tp_under). NULL when the file is absent; stops on a missing column or a
# repeated cell.
fw_read_null <- function(job, tol, rungs) {
  f <- bs_null_file(job, tol)
  if (!file.exists(f)) return(NULL)
  x <- read.csv(f, stringsAsFactors = FALSE, colClasses = c(rung = "character"))
  cols <- c("variant", "site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core",
            "n_over", "tp_over", "n_under", "tp_under")
  miss <- setdiff(cols, names(x))
  if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
  x <- x[x$detector == "chm_vwf" & x$rung %in% rungs, cols, drop = FALSE]
  if (anyDuplicated(paste(x$variant, x$site, x$plot, x$rung))) stop("Repeated null cells in ", f)
  if (nrow(x)) x
}

# Ties cells derived from the detections (null re-scores, census scores) to the
# result rows `obs` of the same group, site, plot and rung: `cols` maps a column
# of the cells to the result-row column it must equal. Every cell needs a result
# row and, with `complete`, every result row of the cells' groups and rungs a
# cell. Stops listing the differences; returns the number of cells compared.
fw_tie <- function(cells, obs, cols, what, complete = TRUE) {
  key <- function(z) paste(z$smoothing, z$arm, z$site, z$plot, z$rung, sep = "::")
  kc <- key(cells); ko <- key(obs)
  i <- match(kc, ko)
  bad <- if (anyNA(i)) paste(kc[is.na(i)], "has no result row") else character()
  for (k in names(cols)) {
    d <- !is.na(i) & cells[[k]] != obs[[cols[[k]]]][i]
    if (any(d)) bad <- c(bad, sprintf("%s %s %g, result row %s %g", kc[d], k, cells[[k]][d], cols[[k]],
                                      obs[[cols[[k]]]][i[d]]))
  }
  if (complete) {
    own <- paste(obs$smoothing, obs$arm, obs$rung) %in% unique(paste(cells$smoothing, cells$arm, cells$rung))
    lack <- setdiff(ko[own], kc)
    if (length(lack)) bad <- c(bad, paste(lack, "has no", what, "cell"))
  }
  if (length(bad)) {
    cat(paste0("  ", utils::head(bad, 40), "\n"), sep = "")
    stop(length(bad), " ", what, " cells differ from the result rows")
  }
  length(kc)
}

# Recall of the detections and of their shifted copies, one rung's null cells
# (variants baseline and null, groups smoothing x arm): per scope and stratum
# (all stems, overstory, understory) each group's pooled recall per variant,
# and each group minus either reference in observed recall, in null recall and
# in their difference (above_null), paired over the same resamples.
fw_null_recall_rung <- function(x, scopes = BS_SCOPES, refs = FW_REFS, n_boot = MT_N_BOOT,
                                seed = MT_SEED) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  W <- mt_plot_weights(x$site, x$plot, n_boot, seed)
  site_of <- sub("::.*", "", rownames(W))
  est <- list(); con <- list()
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    xs <- x[x$site %in% scopes[[sc]], , drop = FALSE]
    for (st in names(FW_NULL_STRATA)) {
      xx <- xs; xx$n_ref <- xs[[FW_NULL_STRATA[[st]][1]]]; xx$TP <- xs[[FW_NULL_STRATA[[st]][2]]]
      s <- mt_boot_scores(xx, W[keep, , drop = FALSE], c("variant", "smoothing", "arm", "rung"))
      e <- mt_intervals(s, "recall")
      est[[length(est) + 1]] <- data.frame(
        scope = sc, rung = r, smoothing = e$smoothing, arm = e$arm, window_m = fw_window(e$arm), stratum = st,
        variant = e$variant, n_ref = e$n_ref, TP = e$TP, n_det = e$n_det, estimate = e$estimate,
        lower = e$lower, upper = e$upper, stringsAsFactors = FALSE)
      E <- s$estimate$recall; names(E) <- s$groups; D <- s$draws$recall
      g <- function(v, grp) paste(v, grp, r, sep = "|")
      groups <- unique(paste(e$smoothing, e$arm, sep = "|"))
      for (rn in names(refs)) {
        ref <- refs[[rn]]
        if (!ref %in% groups) stop("No reference group ", ref, " in the null cells at rung ", r)
        for (grp in setdiff(groups, ref)) {
          dv <- function(v) list(e = E[[g(v, grp)]] - E[[g(v, ref)]], d = D[, g(v, grp)] - D[, g(v, ref)])
          ob <- dv("baseline"); nu <- dv("null")
          kinds <- list(observed = ob, null = nu, above_null = list(e = ob$e - nu$e, d = ob$d - nu$d))
          p <- strsplit(grp, "|", fixed = TRUE)[[1]]
          for (k in names(kinds)) con[[length(con) + 1]] <- cbind(data.frame(
            scope = sc, rung = r, n_plots = sum(keep), reference = rn, smoothing = p[1], arm = p[2],
            window_m = fw_window(p[2]), same_smoothing = p[1] == sub("\\|.*", "", ref), stratum = st,
            kind = k, estimate = kinds[[k]]$e, stringsAsFactors = FALSE),
            mt_interval(kinds[[k]]$d)[c("lower", "upper")])
        }
      }
    }
  }
  list(est = do.call(rbind, est), con = do.call(rbind, con))
}

## ---- censused subplots -------------------------------------------------------------
# A job directory's CHM-VWF census scores, which must hold exactly `rungs` (the
# rungs of its part), with the nominal-box scores of the same detections
# (rect_*); NULL when the file is absent. Stops on other rungs, a missing
# column or a repeated cell.
fw_read_census <- function(job, rungs) {
  f <- file.path(job, FW_CENSUS)
  if (!file.exists(f)) return(NULL)
  x <- read.csv(f, stringsAsFactors = FALSE, colClasses = c(rung = "character", support_id = "character"))
  need <- c("site", "plot", "rung", "detector", "n_ref", "n_det", "TP", "tp_core", "support_id",
            "rect_n_ref", "rect_n_det", "rect_TP")
  miss <- setdiff(need, names(x))
  if (length(miss)) stop(f, " lacks ", paste(miss, collapse = ", "))
  x <- x[x$detector == "chm_vwf", setdiff(need, "detector"), drop = FALSE]
  if (!setequal(unique(x$rung), rungs))
    stop(f, " holds CHM-VWF census scores at rungs ", paste(sort(unique(x$rung)), collapse = ","),
         "; expected exactly ", paste(rungs, collapse = ","))
  if (anyDuplicated(paste(x$site, x$plot, x$rung))) stop("Repeated census cells in ", f)
  x
}

# Census support: at every rung of `rungs` every group of `groups` (and no
# other) holds the reference group's censused plots, with the same reference
# counts and support declaration. Stops listing what is missing or differs.
fw_census_support <- function(x, groups = unique(paste(x$smoothing, x$arm, sep = "|")),
                              rungs = unique(x$rung), ref = FW_REFS[["declared"]]) {
  grp <- paste(x$smoothing, x$arm, sep = "|")
  if (!ref %in% groups) stop("The census groups must include ", ref)
  bad <- c(sprintf("%s: census cells of an unexpected group", setdiff(unique(grp), groups)),
           sprintf("rung %s: census cells at an unexpected rung", setdiff(unique(x$rung), rungs)))
  for (r in rungs) for (g in groups)
    if (!any(grp == g & x$rung == r)) bad <- c(bad, sprintf("%s: no census cells at rung %s", g, r))
  cols <- c("site", "plot", "rung", "n_ref", "support_id")
  a <- x[grp == ref, cols, drop = FALSE]
  for (g in setdiff(intersect(groups, unique(grp)), ref)) {
    m <- merge(a, x[grp == g, cols, drop = FALSE], by = c("site", "plot", "rung"), all = TRUE,
               suffixes = c(".ref", ""))
    cell <- sprintf("%s: %s::%s@%s", g, m$site, m$plot, m$rung)
    both <- !is.na(m$n_ref) & !is.na(m$n_ref.ref)
    lab <- function(sel, what) if (any(sel)) paste(cell[sel], what) else character()
    bad <- c(bad, lab(is.na(m$n_ref), "absent"), lab(is.na(m$n_ref.ref), paste("not in", ref)),
             lab(both & m$n_ref != m$n_ref.ref, "differs in n_ref"),
             lab(both & m$support_id != m$support_id.ref, "differs in support_id"))
  }
  if (length(bad)) {
    cat(paste0("  ", utils::head(bad, 40), "\n"), sep = "")
    stop(length(bad), " census cells or groups differ in support from ", ref)
  }
  invisible(TRUE)
}

# Pooled census scores of one rung's cells (resamples over the censused plots)
# and each group minus either reference, after the census support check over
# `groups`, every one of which must be present.
fw_census_rung <- function(x, groups = unique(paste(x$smoothing, x$arm, sep = "|")), scopes = BS_SCOPES,
                           refs = FW_REFS, n_boot = MT_N_BOOT, seed = MT_SEED) {
  fw_census_support(x, groups, unique(x$rung), refs[[1]])
  W <- mt_plot_weights(x$site, x$plot, n_boot, seed)
  fw_pool_rung(x, W, scopes, refs)
}

## ---- added after the first score ---------------------------------------------------
# The primary differences (five sites, the primary window minus the variable
# window under the same smoothing setting, F1) with Bonferroni-adjusted
# percentile intervals: level 1 - alpha / m over the m differences, from
# `n_boot` resamples of each rung's plots (the master-table seed), quantile type
# 7 at alpha / (2m) and 1 - alpha / (2m). The estimate and unadjusted interval
# are those of `con` (fixed_window_contrasts); the share of draws below zero and
# the reading of the adjusted interval are added.
fw_primary_adjusted <- function(obs, con, primary, n_boot = FW_ADJ_N_BOOT, seed = MT_SEED,
                                alpha = FW_ALPHA, refs = FW_REFS) {
  k <- con[con$scope == "five sites" & con$same_smoothing & con$metric == "F1" & !is.na(con$window_m) &
             abs(con$window_m - primary) < FW_WS_TOL, , drop = FALSE]
  m <- nrow(k)
  if (!m) stop("No primary differences to adjust")
  q <- c(alpha / (2 * m), 1 - alpha / (2 * m))
  out <- list()
  for (r in intersect(BS_ORDER, k$rung)) {
    want <- c(refs, paste(names(refs), fw_arm(primary), sep = "|"))
    x <- obs[obs$rung == r & paste(obs$smoothing, obs$arm, sep = "|") %in% want, , drop = FALSE]
    W <- mt_plot_weights(x$site, x$plot, n_boot, seed)
    s <- mt_boot_scores(x, W, c("smoothing", "arm", "rung"))
    for (i in which(k$rung == r)) {
      from <- paste(refs[[k$reference[i]]], r, sep = "|"); to <- paste(k$smoothing[i], k$arm[i], r, sep = "|")
      ct <- mt_contrast(s, from, to, "F1")
      if (abs(ct$estimate - k$estimate[i]) > BS_TOL) stop("The primary difference at rung ", r, " differs")
      d <- s$draws$F1[, to] - s$draws$F1[, from]; d <- d[is.finite(d)]
      adj <- unname(stats::quantile(d, q, type = 7))
      out[[length(out) + 1]] <- data.frame(
        smoothing = k$smoothing[i], rung = r, n_plots = k$n_plots[i], estimate = k$estimate[i],
        lower = k$lower[i], upper = k$upper[i], adj_lower = adj[1], adj_upper = adj[2],
        adj_level = 1 - alpha / m, adj_n_boot = n_boot, comparisons = m, share_below_zero = mean(d < 0),
        adj_reading = if (adj[2] < 0) FW_READINGS[["earns"]] else if (adj[1] > 0) FW_READINGS[["costs"]] else
          FW_READINGS[["none"]], stringsAsFactors = FALSE)
    }
  }
  x <- do.call(rbind, out)
  x <- x[order(match(x$smoothing, FW_SMOOTHING), match(x$rung, BS_ORDER)), , drop = FALSE]
  rownames(x) <- NULL
  x
}

# The native rung (five sites) split by the declared rule's threshold: plots
# whose declared variable-window row has a first-return density below
# `threshold` ("smoothed") and the rest ("unsmoothed"). Per subset, every
# group's pooled scores and each group minus either reference, with the native
# rung's resamples W restricted to the subset's plots, and (element "int") the
# interaction of the smoothing setting with each window (fw_interaction).
# frdens is stored to two decimals, so a plot at exactly the threshold cannot be
# placed and stops.
fw_native_split <- function(x, W, threshold = FW_SMOOTH_BELOW[["declared"]], refs = FW_REFS) {
  if (!identical(unique(x$rung), "native")) stop("The native split takes the native rung only")
  key <- paste(x$site, x$plot, sep = "::")
  ref <- paste(x$smoothing, x$arm, sep = "|") == refs[["declared"]]
  if (any(abs(x$frdens[ref] - threshold) < 1e-9))
    stop("Plots at the threshold of ", threshold, " first returns/m2 cannot be placed: ",
         paste(key[ref][abs(x$frdens[ref] - threshold) < 1e-9], collapse = ", "))
  low <- key[ref][x$frdens[ref] < threshold]
  subsets <- list(smoothed = low, unsmoothed = setdiff(rownames(W), low))
  est <- list(); con <- list(); int <- list()
  for (sb in names(subsets)) {
    keep <- rownames(W) %in% subsets[[sb]]
    if (!any(keep)) next
    s <- mt_boot_scores(x[key %in% subsets[[sb]], , drop = FALSE], W[keep, , drop = FALSE],
                        c("smoothing", "arm", "rung"))
    int[[sb]] <- cbind(data.frame(scope = "five sites", subset = sb, rung = "native", n_plots = sum(keep),
                                  stringsAsFactors = FALSE), fw_interaction(s, "native"))
    e <- mt_intervals(s)
    est[[sb]] <- data.frame(subset = sb, n_plots = e$n_plots, n_ref = e$n_ref, n_det = e$n_det, TP = e$TP,
                            smoothing = e$smoothing, arm = e$arm, window_m = fw_window(e$arm),
                            metric = e$metric, estimate = e$estimate, lower = e$lower, upper = e$upper,
                            stringsAsFactors = FALSE)
    con[[sb]] <- cbind(data.frame(subset = sb, rung = "native", n_plots = sum(keep),
                                  stringsAsFactors = FALSE),
                       fw_contrasts(s, "native", refs))
  }
  ord <- function(z) {
    z <- z[order(match(z$subset, names(subsets)), if ("reference" %in% names(z))
      match(z$reference, FW_SMOOTHING) else rep(0L, nrow(z)), match(z$smoothing, FW_SMOOTHING),
      !is.na(z$window_m), z$window_m, match(z$metric, FW_METRICS)), , drop = FALSE]
    rownames(z) <- NULL; z
  }
  int <- do.call(rbind, int); rownames(int) <- NULL
  list(est = ord(do.call(rbind, est)), con = ord(do.call(rbind, con)), int = int)
}

# Interaction of the smoothing setting with each window, from a score set `s`
# of rung `r` (groups smoothing|arm|rung): per window arm and metric, the
# window's difference from the variable window under the declared rule minus
# the same difference with the smoothing off, paired over the resamples of `s`.
fw_interaction <- function(s, r, metrics = FW_METRICS) {
  arms <- unique(s$estimate$arm[s$estimate$arm != "variable"])
  arms <- arms[order(fw_window(arms))]
  g <- function(sm, a) paste(sm, a, r, sep = "|")
  miss <- setdiff(as.vector(outer(FW_SMOOTHING, c("variable", arms), g)), s$groups)
  if (length(miss)) stop("The interaction needs the scores of ", paste(miss, collapse = ", "))
  do.call(rbind, lapply(arms, function(a) do.call(rbind, lapply(metrics, function(m) {
    E <- s$estimate[[m]]; names(E) <- s$groups; D <- s$draws[[m]]
    dv <- function(sm) list(e = E[[g(sm, a)]] - E[[g(sm, "variable")]],
                            d = D[, g(sm, a)] - D[, g(sm, "variable")])
    dc <- dv("declared"); du <- dv("unsmoothed")
    cbind(data.frame(arm = a, window_m = fw_window(a), metric = m, estimate = dc$e - du$e,
                     stringsAsFactors = FALSE), mt_interval(dc$d - du$d)[c("lower", "upper")])
  }))))
}

# The interaction for one rung's rows (every plot, subset "all plots") per
# scope, with the rung's resamples W split by site as the scopes split them.
fw_interaction_rung <- function(x, W, scopes = BS_SCOPES) {
  r <- unique(x$rung)
  if (length(r) != 1) stop("One rung at a time")
  site_of <- sub("::.*", "", rownames(W))
  do.call(rbind, lapply(names(scopes), function(sc) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) return(NULL)
    s <- mt_boot_scores(x[x$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                        c("smoothing", "arm", "rung"))
    cbind(data.frame(scope = sc, subset = "all plots", rung = r, n_plots = sum(keep),
                     stringsAsFactors = FALSE),
          fw_interaction(s, r))
  }))
}

## ---- output ----------------------------------------------------------------------
# Rows in reading order: scope, rung, reference, smoothing, arm (variable, then
# by window), stratum, metric, kind.
fw_sort <- function(x, scopes = names(FW_SCOPES)) {
  has <- function(col) col %in% names(x)
  key <- list(match(x[["scope"]], scopes), match(x[["rung"]], BS_ORDER))
  if (has("radius_m")) key <- c(list(-x[["radius_m"]]), key)
  if (has("reference")) key <- c(key, list(match(x[["reference"]], FW_SMOOTHING)))
  key <- c(key, list(match(x[["smoothing"]], FW_SMOOTHING), !is.na(x[["window_m"]]), x[["window_m"]]))
  if (has("stratum")) key <- c(key, list(match(x[["stratum"]], names(MT_STRATA))))
  if (has("metric")) key <- c(key, list(match(x[["metric"]], c(FW_METRICS, "null_F1", "null_share",
                                                                 "F1_corrected"))))
  if (has("kind")) key <- c(key, list(match(x[["kind"]], c("observed", "corrected"))))
  x <- x[do.call(order, key), , drop = FALSE]
  rownames(x) <- NULL
  x
}

fw_ci <- function(e, l, u, signed = FALSE) {
  f <- if (signed) "%+.3f [%+.3f, %+.3f]" else "%.3f [%.3f, %.3f]"
  sprintf(f, e, l, u)
}

# Five-site console tables: each group's scores, and each window minus the
# variable window of the same smoothing setting.
fw_print_scores <- function(est, con, title) {
  e <- est[est$scope == "five sites", ]; k <- con[con$scope == "five sites" & con$same_smoothing, ]
  v <- function(z, m, col = "estimate") z[[col]][z$metric == m]
  cat(sprintf("\n== %s, five sites: F1 [interval], recall, precision, detections\n", title))
  cat(sprintf("%-10s %-7s %-8s %-22s %-7s %-9s %s\n", "smoothing", "rung", "arm", "F1", "recall",
              "precision", "detections"))
  for (sm in FW_SMOOTHING) for (r in intersect(BS_ORDER, e$rung)) for (a in unique(e$arm)) {
    z <- e[e$smoothing == sm & e$rung == r & e$arm == a, ]
    if (!nrow(z)) next
    cat(sprintf("%-10s %-7s %-8s %-22s %-7.3f %-9.3f %d\n", sm, r, a,
                fw_ci(v(z, "F1"), v(z, "F1", "lower"), v(z, "F1", "upper")), v(z, "recall"),
                v(z, "precision"), z$n_det[1]))
  }
  cat(sprintf("\n== %s, five sites: window minus variable window, same smoothing\n", title))
  cat(sprintf("%-10s %-7s %-6s %-25s %-8s %-9s %-9s %s\n", "smoothing", "rung", "arm", "F1 difference",
              "recall", "precision", "det ratio", "reading"))
  for (sm in FW_SMOOTHING) for (r in intersect(BS_ORDER, k$rung)) for (a in unique(k$arm)) {
    z <- k[k$smoothing == sm & k$rung == r & k$arm == a, ]
    if (!nrow(z)) next
    rd <- if ("reading" %in% names(z)) z[["reading"]][z$metric == "F1"] else NA
    cat(sprintf("%-10s %-7s %-6s %-25s %+-8.3f %+-9.3f %-9.2f %s\n", sm, r, a,
                fw_ci(v(z, "F1"), v(z, "F1", "lower"), v(z, "F1", "upper"), TRUE), v(z, "recall"),
                v(z, "precision"), z$det_ratio[1], if (is.na(rd)) "" else rd))
  }
}

fw_print_corrected <- function(cc) {
  for (tol in unique(cc$radius_m)) {
    k <- cc[cc$radius_m == tol & cc$scope == "five sites" & cc$same_smoothing, ]
    cat(sprintf("\n== chance-corrected at %g m, five sites: window minus variable window, same smoothing\n",
                tol))
    cat(sprintf("%-10s %-7s %-6s %-25s %s\n", "smoothing", "rung", "arm", "F1 difference",
                "corrected F1 difference"))
    for (sm in FW_SMOOTHING) for (r in intersect(BS_ORDER, k$rung)) for (a in unique(k$arm)) {
      z <- k[k$smoothing == sm & k$rung == r & k$arm == a, ]
      if (!nrow(z)) next
      o <- z[z$kind == "observed", ]; c2 <- z[z$kind == "corrected", ]
      cat(sprintf("%-10s %-7s %-6s %-25s %s\n", sm, r, a, fw_ci(o$estimate, o$lower, o$upper, TRUE),
                  fw_ci(c2$estimate, c2$lower, c2$upper, TRUE)))
    }
  }
}

## ---- markdown tables -----------------------------------------------------------------
# The tables written as CSV, by the short names of fixed_window_<name>.csv.
FW_TABLES <- c("pooled", "contrasts", "strata", "strata_contrasts", "corrected", "corrected_contrasts",
               "census", "census_contrasts", "primary_adjusted", "native_split", "native_split_contrasts",
               "null_recall", "null_recall_contrasts", "interaction")
FW_CLASSES <- c("dominant", "codominant", "intermediate", "suppressed")

# Numbers to `digits` decimals, with a sign when `signed`, negatives with the
# Unicode minus sign and undefined values as "n/a"; an estimate with its
# interval as "0.450 [0.423, 0.478]" or "+0.003 [−0.002, +0.009]".
fw_fmt <- function(x, signed = FALSE, digits = 3) {
  s <- sub("^-", "\u2212", sprintf(paste0("%", if (signed) "+" else "", ".", digits, "f"), x))
  s[!is.finite(x)] <- "n/a"
  s
}
fw_fmt_ci <- function(e, l, u, signed = FALSE)
  ifelse(is.finite(e), sprintf("%s [%s, %s]", fw_fmt(e, signed), fw_fmt(l, signed), fw_fmt(u, signed)),
         "n/a")

# Every CSV table of the analysis under `out`; NULL for a table not written.
fw_read_tables <- function(out)
  setNames(lapply(FW_TABLES, function(f) {
    p <- file.path(out, paste0("fixed_window_", f, ".csv"))
    if (!file.exists(p)) return(NULL)
    rung <- "rung" %in% names(read.csv(p, nrows = 1, check.names = FALSE))
    read.csv(p, stringsAsFactors = FALSE, colClasses = if (rung) c(rung = "character") else NA)
  }), FW_TABLES)

fw_md_table <- function(cols, rows) {
  line <- function(v) paste0("| ", paste(v, collapse = " | "), " |")
  rows <- if (is.null(rows)) matrix(character(), 0, length(cols)) else as.matrix(rows)
  c(line(cols), line(rep("---", length(cols))),
    if (nrow(rows)) apply(rows, 1, line) else character(), "")
}
fw_md_arms <- function(x) {
  a <- unique(x[c("arm", "window_m")])
  a$arm[order(!is.na(a$window_m), a$window_m)]
}
fw_md_label <- function(arm) ifelse(arm == "variable", "variable", paste(sub("^ws", "", arm), "m"))
fw_md_smoothing <- c(declared = "Declared smoothing rule", unsmoothed = "Smoothing off")
fw_md_val <- function(z, col) if (nrow(z)) z[[col]][1] else NA_real_

# One row per rung: (optionally) the median first-return density, then F1 with
# its interval, recall, precision and detections of each arm.
fw_md_scores <- function(est, sm, scope = "five sites", pulses = TRUE) {
  e <- est[est$scope == scope & est$smoothing == sm, , drop = FALSE]
  arms <- fw_md_arms(e); rungs <- intersect(BS_ORDER, e$rung)
  get <- function(r, a, m) e[e$rung == r & e$arm == a & e$metric == m, , drop = FALSE]
  rows <- do.call(rbind, lapply(rungs, function(r) c(
    r, if (pulses) fw_fmt(fw_md_val(get(r, arms[1], "F1"), "pulses_m2"), digits = 2),
    unlist(lapply(arms, function(a) {
      f <- get(r, a, "F1")
      c(fw_fmt_ci(fw_md_val(f, "estimate"), fw_md_val(f, "lower"), fw_md_val(f, "upper")),
        fw_fmt(fw_md_val(get(r, a, "recall"), "estimate")),
        fw_fmt(fw_md_val(get(r, a, "precision"), "estimate")),
        sprintf("%d", as.integer(fw_md_val(f, "n_det"))))
    })))))
  cols <- c("Rung", if (pulses) "Pulses/m\u00b2 (median)",
            unlist(lapply(fw_md_label(arms), paste, c("F1", "recall", "precision", "detections"))))
  fw_md_table(cols, rows)
}

# Each window minus the variable window of the same smoothing setting, one row
# per rung and window: the change in F1, recall and precision, the detection
# ratio and, where set, the reading.
fw_md_changes <- function(con, sm, scope = "five sites") {
  k <- con[con$scope == scope & con$reference == sm & con$same_smoothing & con$arm != "variable", ,
           drop = FALSE]
  get <- function(r, a, m) k[k$rung == r & k$arm == a & k$metric == m, , drop = FALSE]
  has_reading <- "reading" %in% names(k)
  rows <- do.call(rbind, lapply(intersect(BS_ORDER, k$rung), function(r) do.call(rbind, lapply(
    fw_md_arms(k), function(a) {
      ci <- function(m) { z <- get(r, a, m)
        fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper"), TRUE) }
      rd <- if (has_reading) fw_md_val(get(r, a, "F1"), "reading") else NA
      c(r, fw_md_label(a), ci("F1"), ci("recall"), ci("precision"),
        fw_fmt(fw_md_val(get(r, a, "F1"), "det_ratio"), digits = 2),
        if (has_reading) ifelse(is.na(rd), "", rd))
    }))))
  fw_md_table(c("Rung", "Window", "F1 change", "Recall change", "Precision change", "Detection ratio",
                if (has_reading) "Reading"), if (is.null(rows)) matrix(character(), 0, 7) else rows)
}

# The markdown report of the tables in `tabs` (fw_read_tables), five sites
# unless stated; the primary window is the one whose F1 change carries a
# reading. Returns the lines.
fw_tables_md <- function(tabs) {
  primary <- unique(tabs$contrasts$window_m[!is.na(tabs$contrasts$reading)])
  missing <- function(what) c(sprintf("Not written: the %s inputs were missing.", what), "")
  sms <- intersect(FW_SMOOTHING, tabs$pooled$smoothing)
  out <- c("# Fixed-window control of CHM-VWF: tables", "",
           "Five sites unless stated. Intervals are percentile intervals over the paired",
           "plot resamples; a change is a window minus the variable window under the same",
           sprintf("smoothing setting. Primary window: %s.",
                   paste(fw_md_label(fw_arm(primary)), collapse = ", ")),
           "", "## Observed scores (nominal plot core, 4 m)", "")
  for (sm in sms) out <- c(out, paste("###", fw_md_smoothing[[sm]]), "", fw_md_scores(tabs$pooled, sm))
  out <- c(out, "## Window minus variable window", "")
  for (sm in sms) out <- c(out, paste("###", fw_md_smoothing[[sm]]), "", fw_md_changes(tabs$contrasts, sm))
  out <- c(out, "## Chance-corrected F1", "")
  if (is.null(tabs$corrected)) out <- c(out, missing("chance null")) else
    for (tol in sort(unique(tabs$corrected$radius_m), decreasing = TRUE)) for (sm in sms) {
      s <- tabs$corrected[tabs$corrected$radius_m == tol & tabs$corrected$scope == "five sites" &
                            tabs$corrected$smoothing == sm, , drop = FALSE]
      get <- function(r, a, m) s[s$rung == r & s$arm == a & s$metric == m, , drop = FALSE]
      rows <- do.call(rbind, lapply(intersect(BS_ORDER, s$rung), function(r) do.call(rbind, lapply(
        fw_md_arms(s), function(a) {
          z <- get(r, a, "F1_corrected")
          c(r, fw_md_label(a), fw_fmt(fw_md_val(get(r, a, "F1"), "estimate")),
            fw_fmt(fw_md_val(get(r, a, "null_F1"), "estimate")),
            fw_fmt(fw_md_val(get(r, a, "null_share"), "estimate")),
            fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper")))
        }))))
      k <- tabs$corrected_contrasts
      k <- k[k$radius_m == tol & k$scope == "five sites" & k$reference == sm & k$same_smoothing &
               k$arm != "variable", , drop = FALSE]
      ch <- do.call(rbind, lapply(intersect(BS_ORDER, k$rung), function(r) do.call(rbind, lapply(
        fw_md_arms(k), function(a) {
          ci <- function(kind) { z <- k[k$rung == r & k$arm == a & k$kind == kind, , drop = FALSE]
            fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper"), TRUE) }
          c(r, fw_md_label(a), ci("observed"), ci("corrected"))
        }))))
      out <- c(out, sprintf("### %g m radius, %s", tol, tolower(fw_md_smoothing[[sm]])), "",
               fw_md_table(c("Rung", "Arm", "F1", "Null F1", "Null share", "Corrected F1"), rows),
               fw_md_table(c("Rung", "Window", "F1 change", "Corrected F1 change"), ch))
    }
  out <- c(out, "## Change in F1 by region", "")
  for (sm in sms) {
    k <- tabs$contrasts[tabs$contrasts$reference == sm & tabs$contrasts$same_smoothing &
                          tabs$contrasts$arm != "variable" & tabs$contrasts$metric == "F1", , drop = FALSE]
    regions <- intersect(names(MT_REGIONS), k$scope)
    rows <- do.call(rbind, lapply(intersect(BS_ORDER, k$rung), function(r) do.call(rbind, lapply(
      fw_md_arms(k), function(a) c(r, fw_md_label(a), vapply(regions, function(g) {
        z <- k[k$rung == r & k$arm == a & k$scope == g, , drop = FALSE]
        fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper"), TRUE)
      }, ""))))))
    out <- c(out, paste("###", fw_md_smoothing[[sm]]), "",
             fw_md_table(c("Rung", "Window", paste(regions, "F1 change")), rows))
  }
  out <- c(out, "## Crown-class recall", "")
  for (sm in sms) {
    s <- tabs$strata[tabs$strata$scope == "five sites" & tabs$strata$smoothing == sm, , drop = FALSE]
    rows <- do.call(rbind, lapply(intersect(BS_ORDER, s$rung), function(r) do.call(rbind, lapply(
      fw_md_arms(s), function(a) c(r, fw_md_label(a), vapply(FW_CLASSES, function(cl) {
        z <- s[s$rung == r & s$arm == a & s$stratum == cl, , drop = FALSE]
        fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper"))
      }, ""))))))
    k <- tabs$strata_contrasts
    k <- k[k$scope == "five sites" & k$reference == sm & k$same_smoothing & k$arm != "variable", ,
           drop = FALSE]
    ch <- do.call(rbind, lapply(intersect(BS_ORDER, k$rung), function(r) do.call(rbind, lapply(
      fw_md_arms(k), function(a) c(r, fw_md_label(a), vapply(FW_CLASSES, function(cl) {
        z <- k[k$rung == r & k$arm == a & k$stratum == cl, , drop = FALSE]
        fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"), fw_md_val(z, "upper"), TRUE)
      }, ""))))))
    out <- c(out, paste("###", fw_md_smoothing[[sm]]), "",
             fw_md_table(c("Rung", "Arm", paste(FW_CLASSES, "recall")), rows),
             fw_md_table(c("Rung", "Window", paste(FW_CLASSES, "change")), ch))
  }
  out <- c(out, "## Censused subplots", "")
  if (is.null(tabs$census)) out <- c(out, missing("census")) else
    for (sm in intersect(FW_SMOOTHING, tabs$census$smoothing))
      out <- c(out, paste("###", fw_md_smoothing[[sm]]), "", fw_md_scores(tabs$census, sm, pulses = FALSE),
               fw_md_changes(tabs$census_contrasts, sm))
  sub("\\s+$", "", c(out, fw_tables_md_added(tabs, primary, sms)))
}

# The sections added after the first score: the primary differences with
# adjusted intervals, the native rung split by the declared rule's threshold,
# the change in F1 per site and the recall of the detections and of their
# shifted copies.
fw_tables_md_added <- function(tabs, primary, sms) {
  absent <- function(f) c(sprintf("Not written: fixed_window_%s.csv is absent.", f), "")
  ci <- function(z, signed = TRUE) fw_fmt_ci(fw_md_val(z, "estimate"), fw_md_val(z, "lower"),
                                             fw_md_val(z, "upper"), signed)
  pa <- fw_arm(primary)
  out <- c("## Primary differences adjusted for the comparisons", "")
  a <- tabs$primary_adjusted
  if (is.null(a)) out <- c(out, absent("primary_adjusted")) else {
    out <- c(out, sprintf(paste("F1 change of the %s window, Bonferroni-adjusted over %d comparisons",
                                "(level %s, %s resamples)."), fw_md_label(pa), a$comparisons[1],
                          format(a$adj_level[1], digits = 5), format(a$adj_n_boot[1], big.mark = ",")), "")
    rows <- do.call(rbind, lapply(seq_len(nrow(a)), function(i) c(
      fw_md_smoothing[[a$smoothing[i]]], a$rung[i], fw_fmt_ci(a$estimate[i], a$lower[i], a$upper[i], TRUE),
      sprintf("[%s, %s]", fw_fmt(a$adj_lower[i], TRUE), fw_fmt(a$adj_upper[i], TRUE)),
      fw_fmt(a$share_below_zero[i]), a$adj_reading[i])))
    out <- c(out, fw_md_table(c("Smoothing", "Rung", "F1 change", "Adjusted interval",
                                "Share of draws below zero", "Adjusted reading"), rows))
  }
  out <- c(out, "## Native density by smoothed and unsmoothed plots", "")
  if (is.null(tabs$native_split) || is.null(tabs$native_split_contrasts))
    out <- c(out, absent("native_split")) else {
    out <- c(out, sprintf(paste("Native rung, plots split by the declared rule: smoothed where the plot's",
                                "first-return density is below %g per m\u00b2, unsmoothed otherwise."),
                          FW_SMOOTH_BELOW[["declared"]]), "")
    e <- tabs$native_split; k <- tabs$native_split_contrasts
    for (sm in sms) {
      kk <- k[k$reference == sm & k$same_smoothing & k$arm != "variable", , drop = FALSE]
      rows <- do.call(rbind, lapply(intersect(c("smoothed", "unsmoothed"), kk$subset), function(sb)
        do.call(rbind, lapply(fw_md_arms(kk), function(a) {
          f1 <- function(arm) e[e$subset == sb & e$smoothing == sm & e$arm == arm & e$metric == "F1", ,
                               drop = FALSE]
          d <- function(m) kk[kk$subset == sb & kk$arm == a & kk$metric == m, , drop = FALSE]
          c(sb, fw_md_label(a), sprintf("%d", as.integer(fw_md_val(d("F1"), "n_plots"))),
            ci(f1("variable"), FALSE),
            ci(f1(a), FALSE), ci(d("F1")), ci(d("recall")), ci(d("precision")),
            fw_fmt(fw_md_val(d("F1"), "det_ratio"), digits = 2))
        }))))
      out <- c(out, paste("###", fw_md_smoothing[[sm]]), "",
               fw_md_table(c("Subset", "Window", "Plots", "Variable F1", "Window F1", "F1 change",
                             "Recall change", "Precision change", "Detection ratio"), rows))
    }
  }
  out <- c(out, "## Change in F1 by site", "")
  k <- tabs$contrasts
  sites <- setdiff(unique(k$scope), names(BS_SCOPES))
  sites <- sites[order(match(sites, SITES))]
  for (sm in sms) {
    kk <- k[k$reference == sm & k$same_smoothing & k$arm == pa & k$metric == "F1", , drop = FALSE]
    rows <- do.call(rbind, lapply(intersect(BS_ORDER, kk$rung), function(r) c(r, vapply(sites, function(s)
      ci(kk[kk$rung == r & kk$scope == s, , drop = FALSE]), ""))))
    out <- c(out, sprintf("### %s, %s window", fw_md_smoothing[[sm]], fw_md_label(pa)), "",
             fw_md_table(c("Rung", paste(sites, "F1 change")), rows))
  }
  out <- c(out, "## Recall of the detections and of their shifted copies", "")
  k <- tabs$null_recall_contrasts
  if (is.null(k)) out <- c(out, sprintf("Not written: the %s inputs were missing.", "chance null"), "") else
    for (tol in sort(unique(k$radius_m), decreasing = TRUE)) for (sm in sms) {
      kk <- k[k$radius_m == tol & k$scope == "five sites" & k$reference == sm & k$same_smoothing &
                k$arm == pa, , drop = FALSE]
      rows <- do.call(rbind, lapply(intersect(BS_ORDER, kk$rung), function(r)
        do.call(rbind, lapply(intersect(names(FW_NULL_STRATA), kk$stratum), function(st) {
          d <- function(kind) kk[kk$rung == r & kk$stratum == st & kk$kind == kind, , drop = FALSE]
          c(r, st, ci(d("observed")), ci(d("null")), ci(d("above_null")))
        }))))
      out <- c(out, sprintf("### %g m radius, %s, %s window", tol, tolower(fw_md_smoothing[[sm]]),
                            fw_md_label(pa)), "",
               fw_md_table(c("Rung", "Stems", "Recall change of the detections",
                             "Recall change of the shifted copies", "Change above the shifted copies"), rows))
    }
  out <- c(out, "## Difference under the rule minus difference without it", "")
  k <- tabs$interaction
  if (is.null(k)) out <- c(out, absent("interaction")) else {
    out <- c(out, sprintf(paste("Paired interaction of the smoothing setting with the %s window: its F1",
                                "change under the declared rule minus its F1 change with the smoothing off."),
                          fw_md_label(pa)), "")
    a <- k[k$subset == "all plots" & k$arm == pa & k$metric == "F1", , drop = FALSE]
    scopes <- intersect(names(BS_SCOPES), a$scope)
    rows <- do.call(rbind, lapply(intersect(BS_ORDER, a$rung), function(r) c(r, vapply(scopes, function(sc)
      ci(a[a$rung == r & a$scope == sc, , drop = FALSE]), ""))))
    out <- c(out, fw_md_table(c("Rung", paste0(toupper(substring(scopes, 1, 1)), substring(scopes, 2))),
                              rows))
    n <- k[k$subset %in% c("smoothed", "unsmoothed") & k$arm == pa, , drop = FALSE]
    rows <- do.call(rbind, lapply(intersect(c("smoothed", "unsmoothed"), n$subset), function(sb) {
      z <- function(m) n[n$subset == sb & n$metric == m, , drop = FALSE]
      c(sb, sprintf("%d", as.integer(fw_md_val(z("F1"), "n_plots"))), ci(z("F1")), ci(z("recall")),
        ci(z("precision")))
    }))
    out <- c(out, "### Native density, by smoothed and unsmoothed plots", "",
             fw_md_table(c("Subset", "Plots", "F1 interaction", "Recall interaction",
                           "Precision interaction"),
                         rows))
  }
  out
}

## ---- run -----------------------------------------------------------------------------
if (sys.nframe() == 0L) {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  options(width = 200)
  d <- .job_dir()
  cfg <- fw_config(A, d)
  jobs <- fw_jobs(cfg)
  if (fw_inside(cfg$out, c(jobs$job, cfg$root, cfg$root_ql2)))
    stop("OUT must lie outside the job directories and the sealed roots: ", cfg$out)
  dir.create(cfg$out, recursive = TRUE, showWarnings = FALSE)
  written <- character()
  put <- function(x, f) {
    p <- file.path(cfg$out, f); write.csv(x, p, row.names = FALSE); written <<- c(written, p)
  }

  ## Checks, before any score is pooled.
  rows <- lapply(jobs$job, fw_read_job)
  chk <- fw_checks(jobs, rows)
  obs <- attr(chk, "observed")
  put(chk, "fixed_window_checks.csv")
  cat("== checks\n"); print(chk, row.names = FALSE, right = FALSE)
  fw_assert_checks(chk)
  cat(sprintf("all %d checks passed\n", nrow(chk)))

  ## Inputs of the corrected and census tables.
  used <- jobs[jobs$role != "parity", , drop = FALSE]
  cen_jobs <- used[used$arm %in% c("variable", fw_arm(cfg$primary)), , drop = FALSE]
  need <- list(
    corrected = unlist(lapply(cfg$tols, function(t)
      c(bs_null_file(used$job, t), bs_null_file(used$job, t, "delta")))),
    census = file.path(cen_jobs$job, FW_CENSUS))
  tables <- list(corrected = c("fixed_window_corrected.csv", "fixed_window_corrected_contrasts.csv",
                               "fixed_window_null_recall.csv", "fixed_window_null_recall_contrasts.csv"),
                 census = c("fixed_window_census.csv", "fixed_window_census_contrasts.csv"))
  run <- vapply(names(need), function(k) {
    miss <- need[[k]][!file.exists(need[[k]])]
    if (!length(miss)) return(TRUE)
    msg <- sprintf("%d %s input(s) missing:\n  %s", length(miss), k, paste(miss, collapse = "\n  "))
    if (!cfg$allow_missing) stop(msg, "\nALLOW_MISSING=1 leaves the ", k, " tables out")
    old <- file.path(cfg$out, tables[[k]]); old <- old[file.exists(old)]
    message(msg, "\nthe ", k, " tables are left out",
            if (length(old)) paste0("; older copies removed: ", paste(basename(old), collapse = ", ")))
    unlink(old)
    FALSE
  }, logical(1))

  ## Observed scores and crown-class recall, per rung.
  rungs <- intersect(BS_ORDER, unique(obs$rung))
  pooled <- list(); contrasts <- list(); strata <- list(); strata_con <- list(); inter <- list()
  for (r in rungs) {
    x <- obs[obs$rung == r, , drop = FALSE]
    W <- mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED)
    o <- fw_observed_rung(x, W)
    s <- fw_strata_rung(x, W)
    pooled[[r]] <- o$est; contrasts[[r]] <- o$con; strata[[r]] <- s$est; strata_con[[r]] <- s$con
    inter[[r]] <- fw_interaction_rung(x, W)
    if (r == "native") nsplit <- fw_native_split(x, W)
  }
  pooled <- fw_sort(do.call(rbind, pooled))
  contrasts <- fw_sort(fw_reading(do.call(rbind, contrasts), cfg$primary))[, c(FW_CONTRAST_COLS, "reading")]
  strata <- fw_sort(do.call(rbind, strata)); strata_con <- fw_sort(do.call(rbind, strata_con))
  put(pooled, "fixed_window_pooled.csv"); put(contrasts, "fixed_window_contrasts.csv")
  put(strata, "fixed_window_strata.csv"); put(strata_con, "fixed_window_strata_contrasts.csv")
  fw_print_scores(pooled, contrasts, "observed (nominal plot core, 4 m)")

  ## Added after the first score: the primary differences with intervals
  ## adjusted for their number, and the native rung split by the declared rule.
  adjusted <- fw_primary_adjusted(obs, contrasts, cfg$primary)
  put(adjusted, "fixed_window_primary_adjusted.csv")
  put(nsplit$est, "fixed_window_native_split.csv"); put(nsplit$con, "fixed_window_native_split_contrasts.csv")
  # The interaction of the smoothing setting with each window: every rung and
  # scope on all plots, then the native split's two subsets.
  inter <- do.call(rbind, inter)
  inter <- inter[order(match(inter$rung, BS_ORDER), match(inter$scope, names(BS_SCOPES)), inter$window_m,
                       match(inter$metric, FW_METRICS)), , drop = FALSE]
  put(rbind(inter, nsplit$int), "fixed_window_interaction.csv")
  cat(sprintf("\n== %s window minus variable window, five sites, F1: Bonferroni over %d (%s resamples)\n",
              fw_md_label(fw_arm(cfg$primary)), adjusted$comparisons[1],
              format(adjusted$adj_n_boot[1], big.mark = ",")))
  for (i in seq_len(nrow(adjusted))) with(adjusted[i, ], cat(sprintf(
    "%-10s %-7s %s  adjusted [%+.3f, %+.3f]  below zero %.3f  %s\n", smoothing, rung,
    fw_ci(estimate, lower, upper, TRUE), adj_lower, adj_upper, share_below_zero, adj_reading)))

  ## Chance-corrected F1 and the recall of the shifted detections, per radius.
  if (run[["corrected"]]) {
    corr_sc <- list(); corr_con <- list(); nrec <- list(); nrec_con <- list()
    for (tol in cfg$tols) {
      cells <- do.call(rbind, lapply(seq_len(nrow(used)), function(i) {
        rr <- fw_scored_rungs(used$part[i])
        z <- fw_read_null(used$job[i], tol, rr)
        if (is.null(z) || !setequal(unique(z$rung), rr))
          stop("No CHM-VWF null cells at every rung of ", paste(rr, collapse = ","), " in ",
               bs_null_file(used$job[i], tol))
        z$smoothing <- used$smoothing[i]; z$arm <- used$arm[i]; z
      }))
      # The observed cells of the null re-score are the result rows' cells: the
      # same reference and detections at every radius, the same matches at 4 m.
      tie <- c(n_ref = "n_ref", n_det = "n_det", if (tol == 4) c(TP = "TP"))
      n_tied <- fw_tie(cells[cells$variant == "baseline", , drop = FALSE], obs, tie, "null")
      cat(sprintf("\nnull cells at %g m tied to the result rows: %d cells (%s)\n", tol, n_tied,
                  paste(names(tie), collapse = ", ")))
      res <- lapply(intersect(BS_ORDER, unique(cells$rung)), function(r) {
        o <- obs[obs$rung == r, ]
        fw_corrected_rung(cells[cells$rung == r, ], plots = unique(paste(o$site, o$plot, sep = "::")))
      })
      sc <- do.call(rbind, lapply(res, `[[`, "scores")); cc <- do.call(rbind, lapply(res, `[[`, "contrasts"))
      # (a) the observed F1 from the null cells equals the pooled result rows;
      # (b) each job's corrected F1 equals its own null summary.
      d_obs <- if (tol == 4) bs_max_diff(sc[sc$metric == "F1", ], pooled[pooled$metric == "F1", ],
                                         c("scope", "smoothing", "arm", "rung")) else 0
      d_job <- vapply(seq_len(nrow(used)), function(i) {
        rr <- fw_scored_rungs(used$part[i])
        ref <- bs_null_reference(used$job[i], tol, rr)$delta
        ref <- ref[ref$detector == "chm_vwf", , drop = FALSE]
        ours <- sc[sc$metric == "F1_corrected" & sc$smoothing == used$smoothing[i] &
                     sc$arm == used$arm[i] & sc$rung %in% rr & sc$scope %in% ref$scope, , drop = FALSE]
        if (!nrow(ours) || !"five sites" %in% ours$scope) return(Inf)
        bs_max_diff(ours, ref, c("scope", "rung"))
      }, numeric(1))
      w <- which.max(d_job)
      cat(sprintf(paste("\ncheck at %g m: observed F1 against the pooled rows max |diff| %.2g;",
                        "corrected F1 against the %d job summaries max |diff| %.2g (%s)\n"),
                  tol, d_obs, nrow(used), max(d_job), used$name[w]))
      if (d_obs > BS_TOL || any(d_job > BS_TOL)) {
        bad <- used$name[d_job > BS_TOL]
        stop("The corrected tables at ", tol, " m differ from ",
             paste(c(if (d_obs > BS_TOL) "the pooled result rows",
                     if (length(bad)) paste("the null summaries of", paste(bad, collapse = ", "))),
                   collapse = " and "))
      }
      corr_sc[[length(corr_sc) + 1]] <- cbind(radius_m = tol, sc)
      corr_con[[length(corr_con) + 1]] <- cbind(radius_m = tol, cc)
      nr <- lapply(intersect(BS_ORDER, unique(cells$rung)), function(r)
        fw_null_recall_rung(cells[cells$rung == r, ]))
      nrec[[length(nrec) + 1]] <- cbind(radius_m = tol, do.call(rbind, lapply(nr, `[[`, "est")))
      nrec_con[[length(nrec_con) + 1]] <- cbind(radius_m = tol, do.call(rbind, lapply(nr, `[[`, "con")))
    }
    corr_sc <- fw_sort(do.call(rbind, corr_sc)); corr_con <- fw_sort(do.call(rbind, corr_con))
    put(corr_sc, "fixed_window_corrected.csv"); put(corr_con, "fixed_window_corrected_contrasts.csv")
    nrec <- do.call(rbind, nrec)
    nrec <- nrec[order(-nrec$radius_m, match(nrec$scope, names(BS_SCOPES)), match(nrec$rung, BS_ORDER),
                       match(nrec$smoothing, FW_SMOOTHING), !is.na(nrec$window_m), nrec$window_m,
                       match(nrec$stratum, names(FW_NULL_STRATA)),
                       match(nrec$variant, c("baseline", "null"))), ]
    nrec_con <- do.call(rbind, nrec_con)
    nrec_con <- nrec_con[order(-nrec_con$radius_m, match(nrec_con$scope, names(BS_SCOPES)),
                               match(nrec_con$rung, BS_ORDER), match(nrec_con$reference, FW_SMOOTHING),
                               match(nrec_con$smoothing, FW_SMOOTHING), !is.na(nrec_con$window_m),
                               nrec_con$window_m, match(nrec_con$stratum, names(FW_NULL_STRATA)),
                               match(nrec_con$kind, c("observed", "null", "above_null"))), ]
    put(nrec, "fixed_window_null_recall.csv"); put(nrec_con, "fixed_window_null_recall_contrasts.csv")
    fw_print_corrected(corr_con)
  }

  ## Censused subplots: the primary window and the variable window.
  if (run[["census"]]) {
    cen <- do.call(rbind, lapply(seq_len(nrow(cen_jobs)), function(i) {
      z <- fw_read_census(cen_jobs$job[i], fw_scored_rungs(cen_jobs$part[i]))
      z$smoothing <- cen_jobs$smoothing[i]; z$arm <- cen_jobs$arm[i]; z
    }))
    # Every group at every rung, on the same censused plots and support, and the
    # census scorer's nominal-box scores of the same detections equal to the
    # result rows.
    cen_groups <- unique(paste(cen_jobs$smoothing, cen_jobs$arm, sep = "|"))
    cen_rungs <- intersect(BS_ORDER, unlist(lapply(unique(cen_jobs$part), fw_scored_rungs)))
    fw_census_support(cen, cen_groups, cen_rungs)
    n_tied <- fw_tie(cen, obs, c(rect_n_ref = "n_ref", rect_n_det = "n_det", rect_TP = "TP"), "census",
                     complete = FALSE)
    cat(sprintf("\ncensus cells tied to the result rows: %d cells (rect_n_ref, rect_n_det, rect_TP)\n",
                n_tied))
    res <- lapply(cen_rungs, function(r) fw_census_rung(cen[cen$rung == r, ], cen_groups))
    cen_est <- fw_sort(do.call(rbind, lapply(res, `[[`, "est")))
    cen_con <- fw_sort(do.call(rbind, lapply(res, `[[`, "con")))[, FW_CONTRAST_COLS]
    put(cen_est, "fixed_window_census.csv"); put(cen_con, "fixed_window_census_contrasts.csv")
    fw_print_scores(cen_est, cen_con, sprintf("censused subplots (%g m window and variable window)",
                                              cfg$primary))
  }

  ## The same tables as markdown, from the CSVs just written.
  md <- file.path(cfg$out, "fixed_window_tables.md")
  writeLines(fw_tables_md(fw_read_tables(cfg$out)), md, useBytes = TRUE)
  written <- c(written, md)
  cat("\nwrote:\n", paste0("  ", written, "\n"), sep = "")
}
