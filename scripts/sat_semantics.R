#!/usr/bin/env Rscript
# SegmentAnyTree's semantic labels as the cloud thins, and its background-
# removal step (post hoc). Reads stored outputs only; no model is run.
#  (a) NEON, the 106 plots of the adopted population, native and the thinned
#      rungs (8, 4, 2 and 1 points/m² from the job directory, 3.2 from the QL2
#      job directory). Inside the nominal plot cores: the share of points the
#      model labels tree (PredSemantic 1) among all points, among points below
#      0.5 m and at least 2 m above the frozen clip's terrain model, and among
#      points of NEON's ground class (2, from the clip's raw cloud); the share
#      of tree-labelled points that lie below 0.5 m, and that are grouped into
#      an instance (PredInstance > 0).
#  (b) FGI-EMIT development plots, native and the five thinned levels: the
#      semantic labels (semantic_result_0.ply) against the manual labels
#      (reference.laz, class 1 = tree), row by row.
#  (c) The same 60 cells: the instance labels before the upstream background-
#      removal step (predictions.laz, row-exact) against those after it
#      (result_0.ply, the points kept with an instance).
# Pooled by summed counts; intervals from 1,000 plot resamples (seed 20261002;
# within site on NEON). Parity, checked before any result is written: every
# NEON cell's core, tree, grouped and grouped-tree counts equal the instance
# audit's (<job>/sensitivity/instance_audit_instances.csv) and its pooled
# shares the published ones; FGI-EMIT's trees with points and median densities
# equal the thinning study's.
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/sat_semantics.R
#     [QL2=<paper_runs_ql2>] [ROOT=<fgiemit root>] [THIN=<thinning out>]
#     [OUT=<dir>] [CORES=4]
# Defaults are siblings of the job directory: paper_runs_ql2,
# external/fgiemit, fgiemit-thinning and paper_runs_checks/sat_semantics.
# Writes checks.txt, neon_cells.csv, neon_pooled.csv, neon_sites.csv,
# fgi_cells.csv, fgi_pooled.csv, background.csv and tables.md under OUT.
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("sweep_lib.R")); source(.find("model_bench_lib.R"))
source(.find("master_tables_lib.R")); source(.find("sat_semantics_lib.R"))
source(.find("out_guard_lib.R"))

SITES <- c("SJER", "SOAP", "TEAK", "WREF", "ABBY")
# Published values this study builds on (results/instance-audit-results.md and
# results/fgiemit-thinning-results.md).
PUB_TREE_SHARE <- c(native = 0.721, `8` = 0.704, `4` = 0.738, `2` = 0.798, `1` = 0.893)
PUB_TREE_GROUPED <- c(native = 0.857, `8` = 0.759, `4` = 0.544, `2` = 0.230, `1` = 0.052)
FGI_LEVELS <- data.frame(
  label = c("native", "pulses_9.8", "pulses_4.7", "pulses_2.5", "pulses_1.3", "pulses_0.6"),
  pulses = c("1309", "11.3", "5.4", "2.9", "1.5", "0.7"),
  trees = c(841L, 822L, 809L, 782L, 722L, 654L), stringsAsFactors = FALSE)
FGI_PLOTS <- c("1001", "1005", "1009", "1013", "1019", "1020", "1022", "1024", "1027", "1031")
FGI_PILOT <- c("1001", "1019", "1027")

read_las <- function(f, select)
  suppressWarnings(suppressMessages(lidR::readLAS(f, select = select)))

neon_cell <- function(job, root, site, ci, rung) {
  cx <- ci$easting; cy <- ci$northing; ph <- plot_half(ci$plotType)
  cell <- frozen_clip(NULL, site, ci$plotID, if (rung == "native") NA_real_ else as.numeric(rung),
                      cx, cy, ph, root)
  if (is.null(cell)) stop("No frozen clip for ", site, "/", ci$plotID, "/", rung)
  s <- read_las(file.path(job, "neon", site, "segmentanytree_instances",
                          sprintf("%s_%s.laz", ci$plotID, rung)), "xyz0")
  r <- read_las(cell$rawground, "xyzc")
  o <- c(min(r$X), min(r$Y), min(r$Z))
  cls <- ss_class_lookup(ss_mm_keys(s$X, s$Y, s$Z, o), ss_mm_keys(r$X, r$Y, r$Z, o),
                         r$Classification)$cls
  core <- abs(s$X - cx) <= ph & abs(s$Y - cy) <= ph
  h <- s$Z[core] - terra::extract(terra::rast(cell$dtm), cbind(s$X[core], s$Y[core]),
                                  method = "bilinear")[[1]]
  data.frame(site = site, plot = ci$plotID, rung = rung,
             t(ss_neon_counts(s$PredSemantic[core] == 1L, s$PredInstance[core] > 0L, h,
                              cls[core])), stringsAsFactors = FALSE)
}

fgi_cell <- function(ROOT, THIN, plot, label) {
  if (label == "native") {
    ref_f <- file.path(ROOT, "development_inputs", plot, "reference.laz")
    mio <- file.path(ROOT, if (plot %in% FGI_PILOT) "development_pilot_v3" else
      "development_detector_run", plot, "segmentanytree", "model_io")
  } else {
    ref_f <- file.path(THIN, "select", plot, label, "reference.laz")
    mio <- file.path(THIN, "run", plot, label, "segmentanytree", "model_io")
  }
  ref <- read_las(ref_f, "xyzc0"); pred <- read_las(file.path(mio, "predictions.laz"), "xyz0")
  res <- file.path(mio, "sat_native", "results")
  sem <- ss_read_ply(file.path(res, "semantic_result_0.ply"))
  n <- lidR::npoints(ref)
  same_rows <- lidR::npoints(pred) == n && nrow(sem) == n
  chk <- c(
    rows = same_rows,
    coordinates = same_rows && identical(ref$X, pred$X) && identical(ref$Y, pred$Y) &&
      identical(ref$Z, pred$Z) && all(pred$sat_row == seq_len(n) - 1L),
    semantic_rows = same_rows && identical(sem$x, ss_float32(ref$X - min(ref$X))) &&
      identical(sem$y, ss_float32(ref$Y - min(ref$Y))) &&
      identical(sem$z, ss_float32(ref$Z - min(ref$Z))),
    labels = all(sem$preds %in% 0:1) && all(ref$Classification %in% 0:4) &&
      identical(ref$Classification == 1L, ref$tree_index > 0L),
    grouped_are_tree = same_rows && all(sem$preds[pred$pred_instance > 0L] == 1L),
    native_link = label != "native" || identical(
      normalizePath(file.path(THIN, "native", plot, "native", "segmentanytree", "model_io",
                              "predictions.laz")), normalizePath(file.path(mio, "predictions.laz"))))
  if (!all(chk[c("rows", "coordinates", "semantic_rows", "labels")]))
    return(list(checks = chk))
  truth <- ref$Classification == 1L
  trees <- length(unique(ref$tree_index[truth])); rm(ref)
  grouped <- pred$pred_instance > 0L
  counts <- ss_fgi_counts(truth, sem$preds == 1L, grouped)
  aft <- ss_read_ply(file.path(res, "result_0.ply"))
  bg <- ss_background_compare(cbind(sem$x, sem$y, sem$z), pred$pred_instance,
                              cbind(aft$x, aft$y, aft$z), aft$preds + 1L)
  list(checks = chk, row = data.frame(plot = plot, label = label, trees = trees, t(counts),
                                      t(bg), stringsAsFactors = FALSE))
}

# Runs f over the rows of `jobs` in parallel and stops on the first failure.
par_rows <- function(jobs, f, cores) {
  out <- parallel::mclapply(seq_len(nrow(jobs)), function(i) f(jobs[i, , drop = FALSE]),
                            mc.cores = cores, mc.preschedule = FALSE)
  bad <- vapply(out, function(x) inherits(x, "try-error") || is.null(x), logical(1))
  if (any(bad)) stop("Cell ", which(bad)[1], " failed: ", out[[which(bad)[1]]])
  out
}

f3 <- function(x) sprintf("%.3f", x)
ci3 <- function(e, l, u) sprintf("%.3f [%.3f, %.3f]", e, l, u)
md_table <- function(df) c(paste("|", paste(names(df), collapse = " | "), "|"),
                           paste("|", paste(rep("---", ncol(df)), collapse = " | "), "|"),
                           apply(df, 1, function(r) paste("|", paste(r, collapse = " | "), "|")))
wide <- function(p, measures, key) {
  x <- p[p$measure %in% measures, ]
  x$v <- ci3(x$estimate, x$lower, x$upper)
  w <- reshape(x[c(key, "measure", "v")], idvar = key, timevar = "measure", direction = "wide")
  names(w) <- sub("^v\\.", "", names(w)); w[c(key, measures)]
}

run_main <- function() {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  d <- .job_dir(create = FALSE); W0 <- dirname(d)
  arg <- function(k, default) if (is.null(A[[k]])) default else A[[k]]
  QL2 <- arg("QL2", file.path(W0, "paper_runs_ql2"))
  ROOT <- arg("ROOT", file.path(W0, "external", "fgiemit"))
  THIN <- arg("THIN", file.path(W0, "fgiemit-thinning"))
  OUT <- arg("OUT", file.path(W0, "paper_runs_checks", "sat_semantics"))
  CORES <- as.integer(arg("CORES", 4))
  stop_if_inside(OUT, c(d, QL2, ROOT, THIN))
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
  lidR::set_lidr_threads(1L)
  checks <- character()
  check <- function(ok, msg) {
    checks <<- c(checks, sprintf("%s  %s", if (isTRUE(ok)) "PASS" else "FAIL", msg))
    writeLines(checks, file.path(OUT, "checks.txt"))
    if (!isTRUE(ok)) stop("Check failed: ", msg, call. = FALSE)
  }

  ## (a) NEON
  root <- frozen_root(d); root_ql2 <- file.path(QL2, "neon", "frozen_2021_ql2")
  jobs <- do.call(rbind, lapply(SITES, function(site) {
    nd <- file.path(d, "neon", site)
    gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
    pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
    plots <- intersect(frozen_scope(d, site, list(), gt)$plots, pc$plotID)
    check(setequal(plots, frozen_population(root_ql2, site)$plotID) &&
            frozen_stamp_check(file.path(nd, "segmentanytree_instances"), root, FALSE) &&
            frozen_stamp_check(file.path(QL2, "neon", site, "segmentanytree_instances"),
                               root_ql2, FALSE),
          sprintf("%s: the QL2 root declares the same %d plots; both instance directories carry their root's stamp",
                  site, length(plots)))
    ci <- pc[match(plots, pc$plotID), c("plotID", "plotType", "easting", "northing")]
    merge(cbind(site = site, ci, stringsAsFactors = FALSE),
          data.frame(rung = SS_NEON_LEVELS$rung, stringsAsFactors = FALSE))
  }))
  check(nrow(jobs) == 106 * 6, sprintf("NEON: %d plots x 6 levels", length(unique(jobs$plotID))))
  cells <- do.call(rbind, par_rows(jobs, function(j) {
    ql2 <- j$rung == "3.2"
    neon_cell(if (ql2) QL2 else d, if (ql2) root_ql2 else root, j$site, j, j$rung)
  }, CORES))
  audit <- read.csv(file.path(d, "sensitivity", "instance_audit_instances.csv"),
                    colClasses = c(rung = "character"), stringsAsFactors = FALSE)
  audit <- audit[audit$detector == "segmentanytree", ]
  m <- merge(cells, audit, by = c("site", "plot", "rung"))
  check(nrow(m) == 530 && nrow(audit) == 530 &&
          with(m, all(n == n_core_points & tree == n_tree & grouped == n_assigned &
                        tree_grouped == n_tree_assigned)),
        sprintf("NEON: core, tree, grouped and grouped-tree counts equal the instance audit's in %d of 530 cells",
                with(m, sum(n == n_core_points & tree == n_tree & grouped == n_assigned &
                              tree_grouped == n_tree_assigned))))
  check(sum(cells$no_height) == 0, "NEON: every core point has a terrain-model height")
  check(sum(cells$no_class) == 0, sprintf(
    "NEON: every core point finds its clip row and one NEON class (%d without)",
    sum(cells$no_class)))
  W <- mt_plot_weights(cells$site, cells$plot)
  pooled <- do.call(rbind, lapply(SS_NEON_LEVELS$rung, function(r) {
    x <- cells[cells$rung == r, ]; rownames(x) <- paste(x$site, x$plot, sep = "::")
    cbind(rung = r, pulses = SS_NEON_LEVELS$pulses[SS_NEON_LEVELS$rung == r],
          ss_pooled(x, W, SS_NEON_RATIOS))
  }))
  for (r in names(PUB_TREE_SHARE)) {
    p <- pooled[pooled$rung == r, ]
    check(round(p$estimate[p$measure == "tree_share"], 3) == PUB_TREE_SHARE[[r]] &&
            round(p$estimate[p$measure == "tree_grouped"], 3) == PUB_TREE_GROUPED[[r]],
          sprintf("NEON rung %s: tree share %.3f and grouped share of tree points %.3f as published",
                  r, PUB_TREE_SHARE[[r]], PUB_TREE_GROUPED[[r]]))
  }
  sites <- do.call(rbind, lapply(split(cells, list(cells$site, cells$rung), drop = TRUE),
    function(x) data.frame(site = x$site[1], rung = x$rung[1], plots = nrow(x),
                           t(ss_ratio(x, SS_NEON_RATIOS)), stringsAsFactors = FALSE)))
  sites <- sites[order(match(sites$site, SITES), match(sites$rung, SS_NEON_LEVELS$rung)), ]

  ## (b) and (c) FGI-EMIT
  dens <- read.csv(file.path(THIN, "select", "thinning_densities.csv"),
                   colClasses = c(plot = "character"), stringsAsFactors = FALSE)
  fj <- expand.grid(plot = FGI_PLOTS, label = FGI_LEVELS$label, stringsAsFactors = FALSE)
  fo <- par_rows(fj, function(j) fgi_cell(ROOT, THIN, j$plot, j$label), CORES)
  for (k in names(fo[[1]]$checks))
    check(all(vapply(fo, function(x) isTRUE(x$checks[[k]]), logical(1))),
          sprintf("FGI-EMIT, 60 cells: %s", c(
            rows = "reference, predictions and semantic output have equal row counts",
            coordinates = "reference and predictions coordinates identical; sat_row is 0..n-1",
            semantic_rows = "semantic output rows are the cloud's rows (float32 of coordinates minus minimum)",
            labels = "semantic labels 0 or 1; reference classes 0 to 4; class 1 iff tree_index > 0",
            grouped_are_tree = "every grouped point is labelled tree",
            native_link = "native cells are the predictions the thinning study linked")[[k]]))
  fc <- do.call(rbind, lapply(fo, `[[`, "row"))
  for (i in seq_len(nrow(FGI_LEVELS))) {
    lv <- FGI_LEVELS[i, ]; x <- fc[fc$label == lv$label, ]; dl <- dens[dens$label == lv$label, ]
    med <- median(dl$frdens)
    check(sum(x$trees) == lv$trees && setequal(dl$plot, FGI_PLOTS) &&
            all(dl$points[match(x$plot, dl$plot)] == x$n) &&
            format(round(med, if (med > 100) 0 else 1), nsmall = if (med > 100) 0 else 1) == lv$pulses,
          sprintf("FGI-EMIT %s: %d trees with points and median %s pulses/m2 as published; row counts equal the selection's",
                  lv$label, lv$trees, lv$pulses))
  }
  Wf <- mt_plot_weights(rep("FGI-EMIT", 10), FGI_PLOTS)
  fp <- do.call(rbind, lapply(FGI_LEVELS$label, function(l) {
    x <- fc[fc$label == l, ]; rownames(x) <- paste("FGI-EMIT", x$plot, sep = "::")
    cbind(label = l, pulses = FGI_LEVELS$pulses[FGI_LEVELS$label == l],
          ss_pooled(x, Wf, SS_FGI_RATIOS))
  }))
  bg <- do.call(rbind, lapply(FGI_LEVELS$label, function(l) {
    x <- fc[fc$label == l, ]
    data.frame(label = l, pulses = FGI_LEVELS$pulses[FGI_LEVELS$label == l], cells = nrow(x),
               cells_unchanged = sum(x$changed == 0 & x$ambiguous == 0), rows = sum(x$rows),
               changed = sum(x$changed), ambiguous = sum(x$ambiguous),
               orphan_after = sum(x$orphan_after), inst_before = sum(x$inst_before),
               inst_after = sum(x$inst_after))
  }))

  write.csv(cells, file.path(OUT, "neon_cells.csv"), row.names = FALSE)
  write.csv(pooled, file.path(OUT, "neon_pooled.csv"), row.names = FALSE)
  write.csv(sites, file.path(OUT, "neon_sites.csv"), row.names = FALSE)
  write.csv(fc, file.path(OUT, "fgi_cells.csv"), row.names = FALSE)
  write.csv(fp, file.path(OUT, "fgi_pooled.csv"), row.names = FALSE)
  write.csv(bg, file.path(OUT, "background.csv"), row.names = FALSE)
  pv <- function(m) setNames(sites[[m]], paste(sites$site, sites$rung))
  site_tab <- function(m) {
    t <- data.frame(Site = SITES)
    for (r in SS_NEON_LEVELS$rung) t[[SS_NEON_LEVELS$pulses[SS_NEON_LEVELS$rung == r]]] <-
      f3(pv(m)[paste(SITES, r)])
    t
  }
  writeLines(c(
    "## NEON, five sites", "",
    md_table(wide(pooled, c("tree_share", "below05_tree", "ground_tree", "above2_tree",
                            "tree_below05", "tree_grouped"), "pulses")), "",
    "## NEON, contributions to the tree share", "",
    md_table(wide(pooled, c("tree_share", "tree_ground_of_all", "tree_low_of_all"), "pulses")), "",
    unlist(lapply(c("below05_tree", "ground_tree", "tree_grouped", "tree_share"), function(m)
      c(paste("## NEON per site:", m), "", md_table(site_tab(m)), ""))),
    "## FGI-EMIT", "",
    md_table(wide(fp, names(SS_FGI_RATIOS), "pulses")), "",
    "## Background step", "", md_table(bg)), file.path(OUT, "tables.md"))
  cat(sprintf("sat_semantics -> %s\n", OUT))
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
