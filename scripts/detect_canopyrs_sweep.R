#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: score one detector's boxes against the field stems
# (docs/canopyrs-arm-protocol.md, "From boxes to tree tops"). The boxes come
# from gpu/canopyrs-sm120/run_canopyrs.py (pass 1; pass 2 is never scored).
# Per plot of the declared population whose crop passed its checks: keep the
# boxes within the core half-width plus 4 m, read apex heights with
# boxes_to_dets() from the plot's native canopy model built by the DeepForest
# arm's plot_chm() (parsed from scripts/detect_deepforest_sweep.R), and call
# score_plot() with the DeepForest arm's arguments. A plot without boxes (a
# failed run), without a usable native clip, or with a failed crop is left out
# and listed. Detections are kept for the chance null.
#
# Usage:
#   Rscript scripts/detect_canopyrs_sweep.R MODEL=multi|selvabox \
#     PAPER_JOB=<paper runs job dir> OUT=<arm job dir> [SITES=...] [POP=adopted]
# Reads PAPER_JOB (stems, centroids, sealed root) and OUT/detect, OUT/crops;
# writes OUT/neon/<SITE>/canopyrs_<MODEL>_results.csv (+ .frozen), the kept
# detections and copies of the two reference files (SHA-256 checked).
suppressMessages({ library(lidR); library(terra); library(data.table) })
options(lidR.progress = FALSE, lidR.verbose = FALSE)
source(.find("sweep_lib.R")); source(.find("model_bench_lib.R"))
source(.find("coverage_lib.R")); source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
for (k in c("MODEL", "PAPER_JOB", "OUT")) if (is.null(A[[k]])) stop("Missing ", k, "=")
MODEL <- match.arg(A[["MODEL"]], names(CR_PRESETS))
PJ <- normalizePath(A[["PAPER_JOB"]], mustWork = TRUE)
OUT <- normalizePath(A[["OUT"]], mustWork = TRUE)
if (startsWith(OUT, PJ)) stop("OUT must not be inside PAPER_JOB")
SITES <- strsplit(if (is.null(A[["SITES"]])) "SJER,SOAP,TEAK,WREF,ABBY" else A[["SITES"]], ",")[[1]]
DET <- paste0("canopyrs_", MODEL)
if (is.null(A[["FROZEN_ROOT"]])) A[["FROZEN_ROOT"]] <- file.path(PJ, "neon", "frozen_2021")
CHM_RES <- 0.5

# plot_chm() of the DeepForest arm, unchanged. eval() runs only that one
# function definition, parsed from this repository's own sweep script.
df_env <- new.env(parent = globalenv())
for (x in parse(.find("detect_deepforest_sweep.R"))) {
  lhs <- if (is.call(x) && identical(x[[1]], as.name("<-"))) as.character(x[[2]]) else ""
  if (lhs == "plot_chm") eval(x, df_env)
}
assign("CHM_RES", CHM_RES, envir = df_env)

sha256 <- function(f) strsplit(system2("sha256sum", shQuote(f), stdout = TRUE), " ")[[1]][1]
man <- fread(file.path(OUT, "crops", "crop_manifest.csv"))
left_out <- list()
for (site in SITES) {
  src <- file.path(PJ, "neon", site); nd <- file.path(OUT, "neon", site)
  dir.create(nd, recursive = TRUE, showWarnings = FALSE)
  for (f in c("ground_truth_stems.csv", "plot_centroids.csv")) {
    if (!file.exists(file.path(nd, f))) file.copy(file.path(src, f), file.path(nd, f))
    if (sha256(file.path(nd, f)) != sha256(file.path(src, f))) stop("Copy differs: ", file.path(nd, f))
  }
  gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
  fz <- frozen_scope(OUT, site, A, gt)
  gt <- fz$gt
  epsg <- neon_validate_inputs(gt, pc)
  ddir <- file.path(OUT, paste0(DET, "_detections"), site)
  dir.create(ddir, recursive = TRUE, showWarnings = FALSE)
  rows <- list()
  for (pid in intersect(fz$plots, pc$plotID)) {
    ci <- pc[pc$plotID == pid, ][1, ]; cx <- ci$easting; cy <- ci$northing; ph <- plot_half(ci$plotType)
    stems <- gt[gt$plotID == pid & abs(gt$E - cx) <= ph & abs(gt$N - cy) <= ph, , drop = FALSE]
    if (!nrow(stems)) next
    why <- NULL
    m <- man[man$plot == pid]
    if (!nrow(m) || !isTRUE(as.logical(m$crop_ok[1]))) why <- "crop failed its checks"
    bf <- file.path(OUT, "detect", MODEL, "pass1", "boxes", paste0(pid, ".csv"))
    if (is.null(why) && !file.exists(bf)) why <- "no boxes (the detector run failed)"
    chm <- if (is.null(why)) df_env$plot_chm(frozen_clip(NULL, site, pid, NA, cx, cy, ph, fz$root), epsg)
    if (is.null(why) && is.null(chm)) why <- "no native frozen canopy model"
    if (!is.null(why)) {
      left_out[[length(left_out) + 1]] <- data.frame(site = site, plot = pid, reason = why)
      cat(sprintf("[%s] %s: left out: %s\n", site, pid, why)); next
    }
    b <- read.csv(bf, stringsAsFactors = FALSE)
    det <- boxes_to_dets(cr_plot_boxes(b, cx, cy, ph), chm)
    fwrite(det, file.path(ddir, paste0(pid, ".csv")))
    sc <- score_plot(stems, det, tol_xy = CR_TOL, core_cx = cx, core_cy = cy, core_half = ph)
    rows[[length(rows) + 1]] <- cbind(
      data.frame(site = site, plot = pid, plotType = ci$plotType, detector = DET, rung = "rgb",
                 frdens = NA_real_, n_apex = nrow(det), stringsAsFactors = FALSE), sc)
  }
  res <- rbindlist(rows, fill = TRUE)
  o <- file.path(nd, paste0(DET, "_results.csv"))
  write.csv(res, o, row.names = FALSE)
  frozen_results_stamp(o, fz)
  if (nrow(res)) {
    p <- pool(res)
    cat(sprintf("[%s] %s: %d plots, n_ref=%d recall=%.3f prec=%.3f F1=%.3f\n", site, DET,
                nrow(res), p$n_ref, p$recall, p$precision, p$F1))
  }
}
lo <- rbindlist(left_out)
fwrite(lo, file.path(OUT, paste0(DET, "_left_out.csv")))
cat(sprintf("%s: %d plot(s) left out\n", DET, nrow(lo)))
