#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: diagnostics and comparisons of
# docs/canopyrs-arm-protocol.md, after detect_canopyrs_sweep.R has scored both
# detectors.
#   STEP=diagnostics  per site and detector: the cap (lowest saved detector
#                     score per tile against the preset's threshold), box pairs
#                     with centres under 1 m apart (crop and scoring window),
#                     tiles the tilerizer skipped and whether their kept area
#                     overlaps the scoring window (a crop failure), and the
#                     repeatability of the ten declared plots. It first refuses
#                     outputs the runner can leave behind without failing: a
#                     plot without a successful pass-1 attempt, a detector-box
#                     file whose tiles differ from the tiles written, and final
#                     boxes whose aggregator, detector and cached scores differ
#                     (writes diagnostics_guards.json)
#   STEP=compare      check 9, equal support, the primary and secondary
#                     comparisons (with each group's scores and leads, and
#                     per-site scores as description), the sensitivity
#                     without the five short-crop plots and the
#                     chance-corrected F1 (the stored null of the
#                     two existing imagery arms is the reproduction written by
#                     scripts/canopyrs_checks.R STEP=null)
# Usage:
#   Rscript scripts/analyze_canopyrs.R STEP=diagnostics|compare \
#     PAPER_JOB=<paper runs job dir> OUT=<arm job dir>
# Writes OUT/analysis/. The paper's arm list (MT_ARMS) is not used or changed.
suppressMessages({ library(data.table); library(sf) })
source(.find("sweep_lib.R")); source(.find("model_bench_lib.R"))
source(.find("master_tables_lib.R")); source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
for (k in c("STEP", "PAPER_JOB", "OUT")) if (is.null(A[[k]])) stop("Missing ", k, "=")
STEP <- match.arg(A[["STEP"]], c("diagnostics", "compare"))
PJ <- normalizePath(A[["PAPER_JOB"]], mustWork = TRUE)
OUT <- normalizePath(A[["OUT"]], mustWork = TRUE)
if (startsWith(OUT, PJ)) stop("OUT must not be inside PAPER_JOB")
AN <- file.path(OUT, "analysis"); dir.create(AN, showWarnings = FALSE)
SITES <- c("SJER", "SOAP", "TEAK", "WREF", "ABBY")
ARMS <- c("deepforest", "detectree2", "canopyrs_multi", "canopyrs_selvabox")
man <- fread(file.path(OUT, "crops", "crop_manifest.csv"))
crop_ext <- function(m) c(xmin = m$crop_xmin, xmax = m$crop_xmax, ymin = m$crop_ymin, ymax = m$crop_ymax)
sw_of <- function(m) cr_scoring_window(m$cx, m$cy, m$core_half)

if (STEP == "diagnostics") {
  cap <- list(); dup <- list(); skip <- list(); rep <- list(); guards <- list()
  for (model in names(CR_PRESETS)) {
    p <- CR_PRESETS[[model]]
    base <- file.path(OUT, "detect", model, "pass1")
    att <- fread(file.path(OUT, "detect", model, "attempts.csv"))
    need <- man$plot[as.logical(man$crop_ok)]
    miss <- cr_attempts_missing(att, need, 1)
    if (length(miss)) stop(model, ": no successful pass-1 attempt for ", paste(miss, collapse = ", "))
    ok_att <- att[as.character(pass) == "1" & status == "ok"]
    n_tiles <- 0L; n_scores <- 0L
    for (i in seq_len(nrow(man))) {
      m <- man[i]
      if (!as.logical(m$crop_ok)) next
      bf <- file.path(base, "boxes", paste0(m$plot, ".csv"))
      if (!file.exists(bf)) stop(model, ": no boxes for ", m$plot)
      d <- fread(file.path(base, "diagnostics", paste0(m$plot, "_detector_boxes.csv")))
      tw0 <- fread(file.path(base, "diagnostics", paste0(m$plot, "_tiles_written.csv")))
      if (!cr_tiles_match(d$tile, tw0$tile))
        stop(model, ": ", m$plot, ": the detector-box tiles differ from the tiles written")
      n_tiles <- n_tiles + nrow(tw0)
      folder <- sub("^/out", file.path(OUT, "detect"), tail(ok_att[plot == m$plot]$folder, 1))
      g <- st_drop_geometry(st_read(Sys.glob(file.path(folder, "*inferfinal*.gpkg")), quiet = TRUE))
      b0 <- fread(bf)
      same <- if (!nrow(g) && !nrow(b0)) TRUE else
        all(c("aggregator_score", "detector_score") %in% names(g)) &&
        cr_scores_equal(g$aggregator_score, g$detector_score, b0$score)
      if (!same) stop(model, ": ", m$plot, ": aggregator, detector and cached scores differ")
      n_scores <- n_scores + nrow(g)
      cc <- cr_cap(d$tile, d$score, p$score)
      cap[[length(cap) + 1]] <- data.frame(model = model, site = m$site, plot = m$plot,
        tiles = nrow(cc), tiles_cap_bound = sum(cc$cap_bound),
        boxes_median = if (nrow(cc)) stats::median(cc$boxes) else NA, boxes_max = if (nrow(cc)) max(cc$boxes) else NA)
      b <- fread(bf); sw <- sw_of(m)
      inw <- b$x >= sw[["xmin"]] & b$x <= sw[["xmax"]] & b$y >= sw[["ymin"]] & b$y <= sw[["ymax"]]
      dup[[length(dup) + 1]] <- data.frame(model = model, site = m$site, plot = m$plot,
        boxes = nrow(b), pairs_under_1m = cr_near_pairs(b$x, b$y),
        boxes_window = sum(inw), pairs_under_1m_window = cr_near_pairs(b$x[inw], b$y[inw]))
      tw <- tw0
      sk <- cr_skipped_tiles(crop_ext(m), sw, model, tw)
      skip[[length(skip) + 1]] <- data.frame(model = model, site = m$site, plot = m$plot,
        tiles_written = nrow(tw), tiles_skipped = nrow(sk), skipped_overlapping_window = sum(sk$overlaps_window),
        crop_failure = any(sk$overlaps_window))
    }
    guards[[model]] <- list(plots_required = length(need), plots_with_ok_attempt = length(intersect(need, ok_att$plot)),
                            tiles_checked = n_tiles, final_boxes_with_equal_scores = n_scores)
    for (pid in CR_REPEAT_PLOTS) {
      f1 <- file.path(base, "boxes", paste0(pid, ".csv"))
      f2 <- file.path(OUT, "detect", model, "pass2", "boxes", paste0(pid, ".csv"))
      if (file.exists(f1) && file.exists(f2))
        rep[[length(rep) + 1]] <- cbind(data.frame(model = model, plot = pid), cr_repeat_pairs(fread(f1), fread(f2)))
    }
  }
  per_site <- function(x, cols) as.data.frame(rbindlist(x)[, lapply(.SD, sum), by = .(model, site), .SDcols = cols])
  out <- list(cap = rbindlist(cap), duplicates = rbindlist(dup), skipped = rbindlist(skip), repeatability = rbindlist(rep))
  for (k in names(out)) fwrite(out[[k]], file.path(AN, paste0("diagnostics_", k, ".csv")))
  jsonlite::write_json(guards, file.path(AN, "diagnostics_guards.json"), auto_unbox = TRUE, pretty = TRUE)
  print(guards)
  if (length(cap)) print(per_site(cap, c("tiles", "tiles_cap_bound")))
  if (length(dup)) print(per_site(dup, c("boxes", "pairs_under_1m", "boxes_window", "pairs_under_1m_window")))
  if (length(skip)) {
    s <- rbindlist(skip); print(per_site(skip, c("tiles_skipped", "skipped_overlapping_window")))
    if (any(s$crop_failure)) cat("crop failures (a skipped tile's kept area overlaps the scoring window):",
                                 paste(unique(s$plot[s$crop_failure]), collapse = ", "), "\n")
  }
  if (length(rep)) print(as.data.frame(rbindlist(rep)))
}

if (STEP == "compare") {
  read_arm <- function(dir, file, det) rbindlist(lapply(SITES, function(site) {
    f <- file.path(dir, "neon", site, file)
    if (!file.exists(f)) return(NULL)
    x <- fread(f); x[detector == det]
  }), fill = TRUE)
  rows <- rbindlist(list(read_arm(PJ, "deepforest_results.csv", "deepforest"),
                         read_arm(PJ, "detectree2_results.csv", "detectree2"),
                         read_arm(OUT, "canopyrs_multi_results.csv", "canopyrs_multi"),
                         read_arm(OUT, "canopyrs_selvabox_results.csv", "canopyrs_selvabox")), fill = TRUE)
  rows$rung <- "rgb"
  # Plots whose crop failed (format, imagery, clearance, or a skipped tile over
  # the scoring window) leave every arm.
  skf <- file.path(AN, "diagnostics_skipped.csv")
  if (!file.exists(skf)) stop("Run STEP=diagnostics first: ", skf, " is missing")
  bad <- unique(c(man$plot[!as.logical(man$crop_ok)], fread(skf)[crop_failure == TRUE, plot]))
  rows <- rows[!plot %in% bad]
  # Check 9.
  pst <- fread(file.path(PJ, "neon", "frozen_2021", "population_stems.csv"))[population == "adopted"]
  pop <- table(paste(pst$site, pst$plotID, sep = "::"))
  ck <- cr_reference_check(rows, setNames(as.integer(pop), names(pop)))
  jsonlite::write_json(ck, file.path(AN, "check9_reference_counts.json"), auto_unbox = TRUE, pretty = TRUE)
  if (!ck$ok) stop("Check 9 failed: reference counts differ; see check9_reference_counts.json")
  eq0 <- equal_set_guard(as.data.frame(rows), ARMS)
  dropped <- attr(eq0, "dropped")
  eq <- as.data.table(eq0)
  n_plots <- length(unique(paste(eq$site, eq$plot)))
  primary_read <- n_plots >= 101
  cat(sprintf("common support: %d plots, %d stems (dropped: %d cells); primary reading %s\n", n_plots,
              sum(eq$n_ref[eq$detector == "deepforest"]), length(dropped),
              if (primary_read) "made" else "NOT made (fewer than 101 plots): descriptive only"))
  analyse <- function(x, tag) {
    W <- mt_plot_weights(x$site, x$plot)
    s <- mt_boot_scores(x, W, c("detector", "rung"))
    g <- function(a) paste(a, "rgb", sep = "|")
    con <- rbind(
      do.call(rbind, lapply(c("canopyrs_multi", "canopyrs_selvabox"), function(a) rbind(
        cbind(set = tag, kind = "primary", mt_contrast(s, g("deepforest"), g(a), "F1")),
        cbind(set = tag, kind = "secondary 1", mt_contrast(s, g("detectree2"), g(a), "F1")),
        cbind(set = tag, kind = "secondary 2", mt_contrast(s, g("deepforest"), g(a), "recall")),
        cbind(set = tag, kind = "secondary 2", mt_contrast(s, g("deepforest"), g(a), "precision"))))))
    con$reading <- cr_reading(con$kind, con$lower, con$upper)
    list(W = W, scores = s, intervals = cbind(set = tag, mt_intervals(s)), contrasts = con)
  }
  main <- analyse(eq, "all plots")
  sens <- analyse(eq[!plot %in% CR_SHORT_PLOTS], "without the five short-crop plots")
  fwrite(rbind(main$intervals, sens$intervals), file.path(AN, "scores.csv"))
  fwrite(rbind(main$contrasts, sens$contrasts), file.path(AN, "contrasts.csv"))
  # Secondary 3: recall by crown class.
  st <- as.data.table(mt_stratum_rows(as.data.frame(eq)))
  sst <- mt_boot_scores(st, main$W, c("detector", "stratum"))
  fwrite(mt_intervals(sst, "recall"), file.path(AN, "recall_by_class.csv"))
  scon <- do.call(rbind, lapply(c("canopyrs_multi", "canopyrs_selvabox"), function(a)
    do.call(rbind, lapply(c("overstory", "understory"), function(k)
      mt_contrast(sst, paste("deepforest", k, sep = "|"), paste(a, k, sep = "|"), "recall")))))
  fwrite(scon, file.path(AN, "recall_by_class_contrasts.csv"))
  # Secondary 4 and 5: regions, and the multi-dataset detector's training sites.
  fwrite(mt_region_leads(as.data.frame(eq), main$W, "deepforest", MT_REGIONS),
         file.path(AN, "region_leads.csv"))
  fwrite(mt_region_leads(as.data.frame(eq), main$W, "deepforest",
                         list(Seen = c("SJER", "TEAK"), Unseen = c("SOAP", "WREF", "ABBY"))),
         file.path(AN, "training_site_leads.csv"))
  # Items 4 and 5 also ask for each arm's F1 per group and each CanopyRS
  # detector's F1 lead over DeepForest per group, with intervals from the same
  # resamples (restricted to the group's plots, as mt_region_leads() does).
  # The same per site is descriptive, not a declared comparison.
  groups <- c(MT_REGIONS, list(Seen = c("SJER", "TEAK"), Unseen = c("SOAP", "WREF", "ABBY")),
              setNames(as.list(SITES), SITES))
  site_of <- sub("::.*", "", rownames(main$W))
  gsc <- list(); gld <- list()
  for (gname in names(groups)) {
    keep <- site_of %in% groups[[gname]]
    s <- mt_boot_scores(as.data.frame(eq[site %in% groups[[gname]]]), main$W[keep, , drop = FALSE],
                        c("detector", "rung"))
    gsc[[gname]] <- cbind(group = gname, mt_intervals(s))
    for (a in c("canopyrs_multi", "canopyrs_selvabox"))
      gld[[length(gld) + 1]] <- cbind(group = gname, mt_contrast(s, "deepforest|rgb", paste0(a, "|rgb"), "F1"))
  }
  fwrite(rbindlist(gsc), file.path(AN, "group_scores.csv"))
  fwrite(rbindlist(gld), file.path(AN, "group_leads.csv"))
  # Descriptive, added after the run: the DeepForest arm predicted on each 1 km
  # mosaic tile separately, CanopyRS on 200 m crops merged across tiles. Scores
  # and the multi-dataset detector's F1 lead on plots whose scoring window
  # crosses a tile seam and on the others, from the same resamples.
  seam <- man[as.logical(crop_ok), .(site, plot, seam = cr_straddles_seam(cx, cy, core_half))]
  key_seam <- paste(seam$site, seam$plot, sep = "::")
  ssc <- list(); sld <- list()
  for (gname in c("straddles a tile seam", "within one tile")) {
    want <- key_seam[seam$seam == (gname == "straddles a tile seam")]
    keep <- rownames(main$W) %in% want
    s <- mt_boot_scores(as.data.frame(eq[paste(site, plot, sep = "::") %in% want]), main$W[keep, , drop = FALSE],
                        c("detector", "rung"))
    ssc[[gname]] <- cbind(group = gname, mt_intervals(s))
    sld[[gname]] <- cbind(group = gname, mt_contrast(s, "deepforest|rgb", "canopyrs_multi|rgb", "F1"))
  }
  fwrite(rbindlist(ssc), file.path(AN, "seam_scores.csv"))
  fwrite(rbindlist(sld), file.path(AN, "seam_leads.csv"))
  # Secondary 6: chance-corrected F1. The two existing arms' null is the
  # reproduction (checked equal to the paper's); the CanopyRS arms' null uses
  # the same shifts on their kept detections.
  K <- 200L
  nr <- fread(file.path(OUT, "checks", "null_reproduction", "null_cells.csv"))[variant == "null"]
  nr$rung <- "rgb"
  nr <- nr[, .(site, plot, rung, detector, n_ref, n_det, TP, tp_core)]
  pc_all <- rbindlist(lapply(SITES, function(s) cbind(site = s, fread(file.path(OUT, "neon", s, "plot_centroids.csv")))),
                      fill = TRUE)
  gt_all <- rbindlist(lapply(SITES, function(s) {
    g <- fread(file.path(OUT, "neon", s, "ground_truth_stems.csv"))
    as.data.table(frozen_reference(as.data.frame(g), "adopted"))[, site := s]
  }), fill = TRUE)
  cn <- rbindlist(lapply(c("canopyrs_multi", "canopyrs_selvabox"), function(a)
    rbindlist(lapply(seq_len(nrow(eq[detector == a])), function(i) {
      r <- eq[detector == a][i]
      ci <- pc_all[plotID == r$plot][1]; ph <- plot_half(ci$plotType)
      stems <- as.data.frame(gt_all[plotID == r$plot & abs(E - ci$easting) <= ph & abs(N - ci$northing) <= ph])
      det <- as.data.frame(fread(file.path(OUT, paste0(a, "_detections"), r$site, paste0(r$plot, ".csv"))))
      if (!nrow(det)) det <- data.frame(x = numeric(), y = numeric(), z = numeric())
      cnt <- t(vapply(seq_len(K), function(k) {
        off <- null_offset(2 * (ph + CR_TOL), seed_for(r$site, r$plot, "null") + k, min_shift = 8)
        sc <- score_plot(stems, shift_detections(det, ci$easting, ci$northing, ph + CR_TOL, off),
                         tol_xy = CR_TOL, core_cx = ci$easting, core_cy = ci$northing, core_half = ph)
        c(sc$n_ref, sc$n_det, sc$TP, ifelse(sc$n_det > 0, round(sc$precision * sc$n_det), 0))
      }, numeric(4)))
      data.table(site = r$site, plot = r$plot, rung = "rgb", detector = a, n_ref = mean(cnt[, 1]),
                 n_det = mean(cnt[, 2]), TP = mean(cnt[, 3]), tp_core = mean(cnt[, 4]))
    }))))
  nul <- rbind(nr[paste(site, plot) %in% paste(eq$site, eq$plot)], cn)
  fwrite(nul, file.path(AN, "null_cells.csv"))
  sn <- mt_boot_scores(as.data.frame(nul), main$W, c("detector", "rung"))
  so <- main$scores
  corr <- function(o, n) (o - n) / (1 - n)
  gs <- paste(ARMS, "rgb", sep = "|")
  est <- corr(so$estimate$F1[match(gs, so$groups)], sn$estimate$F1[match(gs, sn$groups)])
  dr <- corr(so$draws$F1[, gs], sn$draws$F1[, gs])
  cf <- data.frame(detector = ARMS, null_F1 = sn$estimate$F1[match(gs, sn$groups)], corrected_F1 = est,
                   t(apply(dr, 2, function(v) unlist(mt_interval(v)[1:2]))), row.names = NULL)
  fwrite(cf, file.path(AN, "corrected_f1.csv"))
  cl <- do.call(rbind, lapply(c("canopyrs_multi", "canopyrs_selvabox"), function(a) {
    d <- dr[, paste(a, "rgb", sep = "|")] - dr[, "deepforest|rgb"]
    cbind(data.frame(detector = a, versus = "deepforest",
                     estimate = est[match(a, ARMS)] - est[match("deepforest", ARMS)]), mt_interval(d))
  }))
  fwrite(cl, file.path(AN, "corrected_leads.csv"))
  print(main$contrasts[main$contrasts$kind == "primary", ], row.names = FALSE)
  print(cf, row.names = FALSE)
}
