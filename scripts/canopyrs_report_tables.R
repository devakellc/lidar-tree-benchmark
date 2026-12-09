#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: the tables and figures of results/canopyrs-arm-results.md,
# printed as Markdown from the run's files so that every figure is rounded once,
# from full precision. Reads only; computes nothing the analysis did not, except
# the descriptive summaries marked as such (box counts, scores, times, raw-score
# shares and edge-band counts).
# Usage: Rscript scripts/canopyrs_report_tables.R RUN=<arm job dir>/run
suppressMessages(library(data.table))
source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
if (is.null(A[["RUN"]])) stop("Missing RUN=")
RUN <- normalizePath(A[["RUN"]], mustWork = TRUE)
AN <- file.path(RUN, "analysis")
SITES <- c("SJER", "SOAP", "TEAK", "WREF", "ABBY")
ARMS <- c(canopyrs_multi = "CanopyRS multi-dataset", deepforest = "DeepForest",
          detectree2 = "Detectree2", canopyrs_selvabox = "CanopyRS SelvaBox-only")

minus <- function(s) gsub("-", "−", s, fixed = TRUE)
f3 <- function(x) minus(sprintf("%.3f", x))
s3 <- function(x) minus(sprintf("%+.3f", x))
ci <- function(est, lo, hi, signed = FALSE) {
  g <- if (signed) s3 else f3
  sprintf("%s [%s, %s]", g(est), g(lo), g(hi))
}
big <- function(x) formatC(x, format = "d", big.mark = ",")
tab <- function(header, rows) {
  cat("| ", paste(header, collapse = " | "), " |\n", sep = "")
  cat("|", paste(rep(" --- |", length(header)), collapse = ""), "\n", sep = "")
  for (r in rows) cat("| ", paste(r, collapse = " | "), " |\n", sep = "")
  cat("\n")
}
section <- function(x) cat("\n## ", x, "\n\n", sep = "")
rd <- function(f) fread(file.path(AN, f))

sc <- rd("scores.csv"); con <- rd("contrasts.csv"); cf <- rd("corrected_f1.csv"); cl <- rd("corrected_leads.csv")
gs <- rd("group_scores.csv"); gl <- rd("group_leads.csv")
rl <- rd("region_leads.csv"); tl <- rd("training_site_leads.csv")
rc <- rd("recall_by_class.csv"); rcc <- rd("recall_by_class_contrasts.csv")
ss <- rd("seam_scores.csv"); sl <- rd("seam_leads.csv")
get <- function(d, ...) { k <- list(...); x <- d; for (n in names(k)) x <- x[x[[n]] == k[[n]]]
  if (nrow(x) != 1) stop("expected one row: ", paste(names(k), unlist(k), collapse = ", ")); x }
cic <- function(x, signed = FALSE) ci(x$estimate, x$lower, x$upper, signed)

section("Pooled scores (scores.csv, all plots)")
tab(c("Arm", "Core detections (per stem)", "True positives", "Recall", "Precision", "F1"),
    lapply(names(ARMS), function(a) {
      r <- get(sc, set = "all plots", detector = a, metric = "F1")
      c(ARMS[[a]], sprintf("%s (%.2f)", big(r$n_det), r$n_det / r$n_ref), big(r$TP),
        cic(get(sc, set = "all plots", detector = a, metric = "recall")),
        cic(get(sc, set = "all plots", detector = a, metric = "precision")), cic(r))
    }))

section("Chance agreement (corrected_f1.csv, corrected_leads.csv)")
tab(c("Arm", "Null F1", "Corrected F1", "Corrected lead over DeepForest"),
    lapply(names(ARMS), function(a) {
      r <- get(cf, detector = a)
      lead <- if (a %in% cl$detector) cic(get(cl, detector = a), TRUE) else if (a == "deepforest") "—" else "not declared"
      c(ARMS[[a]], f3(r$null_F1), ci(r$corrected_F1, r$lower, r$upper), lead)
    }))

section("Contrasts (contrasts.csv)")
for (st in unique(con$set)) {
  cat("Set:", st, "\n\n")
  tab(c("Kind", "From", "To", "Metric", "Estimate [95%]", "Reading"),
      lapply(seq_len(nrow(con[set == st])), function(i) {
        r <- con[set == st][i]
        c(r$kind, r$from, r$to, r$metric, cic(r, TRUE), if (is.na(r$reading) || r$reading == "") "" else r$reading)
      }))
}

section("Pooled F1 without the five short-crop plots (scores.csv)")
for (a in names(ARMS)) cat("-", ARMS[[a]], cic(get(sc, set = "without the five short-crop plots", detector = a, metric = "F1")), "\n")

section("Recall by crown class (recall_by_class.csv, recall_by_class_contrasts.csv)")
cls <- c(dominant = "Dominant", codominant = "Codominant", intermediate = "Intermediate",
         suppressed = "Suppressed", overstory = "Overstory", understory = "Understory")
tab(c("Class (stems)", ARMS),
    lapply(names(cls), function(k) {
      n <- get(rc, detector = "deepforest", stratum = k)$n_ref
      c(sprintf("%s (%s)", cls[[k]], big(n)), vapply(names(ARMS), function(a) cic(get(rc, detector = a, stratum = k)), ""))
    }))
for (i in seq_len(nrow(rcc))) cat("-", rcc$from[i], "->", rcc$to[i], cic(rcc[i], TRUE), "\n")

group_table <- function(groups, labels) {
  tab(c("Group (plots, stems)", "DeepForest F1", "Detectree2 F1", "Multi-dataset F1", "Its lead",
        "SelvaBox-only F1", "Its lead"),
      lapply(seq_along(groups), function(i) {
        g <- groups[i]
        r0 <- get(gs, group = g, detector = "deepforest", metric = "F1")
        c(sprintf("%s (%d, %s)", labels[i], r0$n_plots, big(r0$n_ref)), cic(r0),
          cic(get(gs, group = g, detector = "detectree2", metric = "F1")),
          cic(get(gs, group = g, detector = "canopyrs_multi", metric = "F1")),
          cic(get(gl, group = g, to = "canopyrs_multi|rgb"), TRUE),
          cic(get(gs, group = g, detector = "canopyrs_selvabox", metric = "F1")),
          cic(get(gl, group = g, to = "canopyrs_selvabox|rgb"), TRUE))
      }))
}
section("Groups (group_scores.csv, group_leads.csv)")
group_table(c("California", "Washington", "Seen", "Unseen"), c("California", "Washington", "Seen in training", "Not seen"))
diffs <- function(d, a, g1, g2, lab) {
  r <- get(d, arm = a)
  e <- function(det, g) get(gs, group = g, detector = det, metric = "F1")$estimate
  own <- e(a, g1) - e(a, g2); df <- e("deepforest", g1) - e("deepforest", g2)
  cat(sprintf("- %s, %s: difference of leads %s; own F1 difference %s, DeepForest's F1 difference %s (lead difference = own - DeepForest's)\n",
              lab, a, ci(r$estimate, r$lower, r$upper, TRUE), s3(own), s3(df)))
}
for (a in c("canopyrs_multi", "canopyrs_selvabox", "detectree2")) {
  diffs(rl, a, "California", "Washington", "California minus Washington")
  diffs(tl, a, "Seen", "Unseen", "Seen minus not seen")
}

section("By site, descriptive (group_scores.csv, group_leads.csv)")
group_table(SITES, SITES)
for (s in SITES) for (a in c("deepforest", "canopyrs_multi")) {
  r <- get(gs, group = s, detector = a, metric = "recall"); p <- get(gs, group = s, detector = a, metric = "precision")
  cat(sprintf("- %s %s: core detections %s, recall %s, precision %s\n", s, a, big(r$n_det), cic(r), cic(p)))
}

section("Tile seams, descriptive, made after the run (seam_scores.csv, seam_leads.csv)")
tab(c("Plots", "Plots, stems", "DeepForest F1", "Multi-dataset F1", "Multi-dataset lead over DeepForest"),
    lapply(unique(ss$group), function(g) {
      r0 <- get(ss, group = g, detector = "deepforest", metric = "F1")
      c(g, sprintf("%d, %s", r0$n_plots, big(r0$n_ref)), cic(r0),
        cic(get(ss, group = g, detector = "canopyrs_multi", metric = "F1")), cic(get(sl, group = g), TRUE))
    }))

## ---- descriptive summaries from the run's raw files --------------------------
man <- fread(file.path(RUN, "crops", "crop_manifest.csv"))
site_of <- setNames(man$site, man$plot)
q <- function(x) sprintf("%s to %s (median %s)", format(min(x), nsmall = 0), format(max(x), nsmall = 0),
                         format(stats::median(x), nsmall = 0))
section("Boxes, scores and times, descriptive (run/detect)")
for (model in names(CR_PRESETS)) {
  bdir <- file.path(RUN, "detect", model, "pass1", "boxes")
  n <- sapply(man$plot, function(p) nrow(fread(file.path(bdir, paste0(p, ".csv")))))
  scs <- unlist(lapply(man$plot, function(p) fread(file.path(bdir, paste0(p, ".csv")))$score))
  att <- fread(file.path(RUN, "detect", model, "attempts.csv"))[as.character(pass) == "1" & status == "ok"]
  cat(sprintf("- %s: %s boxes in %d crops; per crop %s; crops without a box %d; scores %s to %s (median %s); seconds per crop %s\n",
              model, big(sum(n)), length(n), q(n), sum(n == 0), sprintf("%.2f", min(scs)), sprintf("%.2f", max(scs)),
              sprintf("%.2f", stats::median(scs)), q(round(att$seconds, 1))))
  raw <- rbindlist(lapply(man$plot, function(p) {
    d <- fread(file.path(RUN, "detect", model, "pass1", "diagnostics", paste0(p, "_detector_boxes.csv")))
    data.table(site = site_of[[p]], n = nrow(d), hi = sum(d$score >= CR_PRESETS[[model]]$score))
  }))
  r <- raw[, .(n = sum(n), hi = sum(hi)), by = site]
  cat(sprintf("  raw boxes %s, at or above the threshold %s (%.1f%%); by site %s\n", big(sum(r$n)), big(sum(r$hi)),
              100 * sum(r$hi) / sum(r$n), paste(sprintf("%s %.1f%%", r$site, 100 * r$hi / r$n), collapse = ", ")))
  logs <- Sys.glob(file.path(RUN, "detect", model, "pass1", "*", "*", "attempt_1", "log.txt"))
  eb <- sum(vapply(logs, function(f) {
    m <- regmatches(paste(readLines(f, warn = FALSE), collapse = "\n"),
                    regexpr("Filtered [0-9]+ polygons that were too close to the tile edge", paste(readLines(f, warn = FALSE), collapse = "\n")))
    if (length(m)) as.numeric(sub("Filtered ([0-9]+) .*", "\\1", m)) else NA_real_
  }, numeric(1)))
  cat(sprintf("  edge band removed %s of %s raw boxes (%.0f%%), from %d attempt logs\n", big(eb), big(sum(r$n)),
              100 * eb / sum(r$n), length(logs)))
}

section("SelvaBox-only by site, descriptive")
res <- rbindlist(lapply(SITES, function(s) fread(file.path(RUN, "neon", s, "canopyrs_selvabox_results.csv"))))
bd <- file.path(RUN, "detect", "selvabox", "pass1", "boxes")
tab(c("Site", "Crops", "Boxes in the crops", "Detections in the plot cores", "Plot cores without a detection",
      "True positives", "Reference stems"),
    c(lapply(SITES, function(s) {
      p <- man$plot[man$site == s]; x <- res[site == s]
      c(s, length(p), big(sum(sapply(p, function(q) nrow(fread(file.path(bd, paste0(q, ".csv"))))))),
        big(sum(x$n_det)), sum(x$n_det == 0), big(sum(x$TP)), big(sum(x$n_ref)))
    }), list(c("All", nrow(man), big(sum(sapply(man$plot, function(q) nrow(fread(file.path(bd, paste0(q, ".csv"))))))),
               big(sum(res$n_det)), sum(res$n_det == 0), big(sum(res$TP)), big(sum(res$n_ref))))))

section("Cap and near-duplicates (diagnostics_cap.csv, diagnostics_duplicates.csv)")
cap <- rd("diagnostics_cap.csv")[, .(tiles = sum(tiles), bound = sum(tiles_cap_bound)), by = .(model, site)]
tab(c("Site", "Tiles per detector", "Multi-dataset tiles where the cap bound", "SelvaBox-only"),
    lapply(SITES, function(s) c(s, big(cap[model == "multi" & site == s]$tiles),
                                big(cap[model == "multi" & site == s]$bound), big(cap[model == "selvabox" & site == s]$bound))))
dup <- rd("diagnostics_duplicates.csv")[, lapply(.SD, sum), by = .(model, site),
                                        .SDcols = c("boxes", "pairs_under_1m", "boxes_window", "pairs_under_1m_window")]
tab(c("Site", "Multi-dataset boxes in the crops (pairs)", "In the scoring windows (pairs)",
      "SelvaBox-only boxes in the crops (pairs)", "In the scoring windows (pairs)"),
    lapply(SITES, function(s) {
      a <- dup[model == "multi" & site == s]; b <- dup[model == "selvabox" & site == s]
      c(s, sprintf("%s (%s)", big(a$boxes), big(a$pairs_under_1m)), sprintf("%s (%s)", big(a$boxes_window), big(a$pairs_under_1m_window)),
        sprintf("%s (%s)", big(b$boxes), big(b$pairs_under_1m)), sprintf("%s (%s)", big(b$boxes_window), big(b$pairs_under_1m_window)))
    }))

section("Repeatability (diagnostics_repeatability.csv)")
rp <- rd("diagnostics_repeatability.csv")
tab(c("Plot", "Detector", "Boxes, pass 1", "Boxes, pass 2", "Pairs", "Unpaired, pass 1", "Unpaired, pass 2",
      "Largest distance (m)", "95th percentile (m)"),
    lapply(seq_len(nrow(rp)), function(i) {
      r <- rp[i]
      c(r$plot, c(multi = "Multi-dataset", selvabox = "SelvaBox-only")[[r$model]], big(r$boxes_1), big(r$boxes_2),
        big(r$pairs), r$unpaired_1, r$unpaired_2, sprintf("%.3f", r$max_dist), sprintf("%.3f", r$p95_dist))
    }))
