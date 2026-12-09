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

# Analysis of the sealed Evo stage 1 root, added after the review of stage 1
# (docs/evo-native-sparse-protocol.md, Amendment 2). It measures what the
# protocol's first-return densities cannot show, from the sealed clouds only:
# no detector runs, nothing is matched or scored, and nothing is written to
# the root, whose every file read is first checked against its manifest.
#
# Per common plot, on its 17.5 m footprint:
#   pulses.csv  for the denser, sparse and thinned clouds: points, first
#               returns, pulses (distinct GPS times, which separate pulses in
#               both flights, each placed at its point of lowest return number:
#               evo_pulse_stats), pulses per m², points per pulse, first-return
#               share and the share of pulses without a first return; the
#               thinned-to-sparse pulse ratio, also with pulses counted as the
#               distinct GPS times among the points inside; and, over the whole
#               released disc, the share of pulses without a first return
#   strips.csv  for both flights: strips (point source IDs holding more than
#               2% of the points inside), passes (runs of GPS time without a
#               gap above 30 s, holding more than 2%), the largest strip's share
#               and its all-return, first-return and pulse densities
#   dates.csv   the sparse flight's date of most points on the whole disc (the
#               protocol's rule, as the root records it) and on the footprint,
#               their shares, plots within 1% of a tie, and the September
#               points on the footprint with their densities
#   tables.md   the per-plot tables and summaries quoted in the report
#   summary.json  the root's id, the SHA-256 of this script and evo_lib.R,
#               package versions and the summaries
#
# Usage:
#   Rscript scripts/analyze_evo_stage1.R [ROOT=<sealed root>] [ROOT_ID=<sha256>] [OUT=<dir>]
# ROOT_ID=, when given, must be the root's id (the SHA-256 of its manifest).
# Defaults: ROOT = $CLAUDE_JOB_DIR/evo/frozen_v1,
#           OUT = $CLAUDE_JOB_DIR/evo/after_review (must not exist or be empty).
suppressMessages({ library(lidR); library(data.table); library(jsonlite) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))   # frozen_sha256
source(.find("newfor_lib.R"))        # newfor_root_id, .newfor_check_sealed
source(.find("evo_lib.R"))           # evo_pulse_stats, evo_strips, evo_cloud_date, EVO_*

.analysis_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("evo: arguments are KEY=VALUE", call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), c("ROOT", "OUT", "ROOT_ID"))
  if (length(bad)) stop("evo: unknown argument ", paste0(bad, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("evo: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("evo: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

# Median and range, formatted.
.mr <- function(x, d = 2) {
  x <- x[is.finite(x)]
  if (!length(x)) return("—")
  f <- function(v) formatC(v, format = "f", digits = d)
  sprintf("%s (%s–%s)", f(stats::median(x)), f(min(x)), f(max(x)))
}

# The measurements of one plot of the root. Each cloud's GPS time convention
# is read from its header.
.analyse_plot <- function(root, p, cx, cy) {
  R <- EVO_FOOTPRINT_R; area <- pi * R^2
  rd <- function(k) suppressWarnings(lidR::readLAS(file.path(root, p, paste0(k, ".laz"))))
  las <- list(dense = rd("dense"), sparse = rd("sparse"), thinned = rd("thinned"))
  cl <- lapply(las, function(x) x@data)
  adjusted <- vapply(las, function(x) evo_gps_adjusted(x@header), logical(1))
  inside <- lapply(cl, function(D) (D$X - cx)^2 + (D$Y - cy)^2 <= R^2)
  pu <- list(plot = p)
  for (k in names(cl)) {
    s <- evo_pulse_stats(cl[[k]]$gpstime, cl[[k]]$ReturnNumber, inside[[k]])
    pu[[paste0(k, "_points")]] <- s$n
    pu[[paste0(k, "_first")]] <- s$n_first
    pu[[paste0(k, "_pulses")]] <- s$pulses
    pu[[paste0(k, "_pulses_touching")]] <- s$pulses_touching
    pu[[paste0(k, "_pulses_m2")]] <- s$pulses / area
    pu[[paste0(k, "_points_per_pulse")]] <- s$points_per_pulse
    pu[[paste0(k, "_first_share")]] <- s$first_share
    pu[[paste0(k, "_no_first_share")]] <- s$no_first_share
    pu[[paste0(k, "_touching_over_anchored")]] <- s$pulses_touching / s$pulses
    f <- inside[[k]] & cl[[k]]$ReturnNumber == 1L
    pu[[paste0(k, "_first_nr_mean")]] <- mean(cl[[k]]$NumberOfReturns[f])
  }
  pu$pulse_ratio <- pu$thinned_pulses / pu$sparse_pulses
  pu$pulse_ratio_touching <- pu$thinned_pulses_touching / pu$sparse_pulses_touching
  pu$first_ratio <- pu$thinned_first / pu$sparse_first
  pu$first_share_ratio <- pu$dense_first_share / pu$sparse_first_share
  pu$thinned_share_of_dense <- pu$thinned_points / pu$dense_points
  for (k in c("dense", "sparse")) {
    D <- cl[[k]]
    w <- evo_pulse_stats(D$gpstime, D$ReturnNumber, rep(TRUE, nrow(D)))
    pu[[paste0(k, "_disc_no_first_share")]] <- w$no_first_share
    pu[[paste0(k, "_disc_points_per_pulse")]] <- w$points_per_pulse
    # radius of the points of the pulses without a first return
    u <- unique(D$gpstime)
    hf <- tabulate(match(D$gpstime[D$ReturnNumber == 1L], u), nbins = length(u)) > 0L
    nf <- !hf[match(D$gpstime, u)]
    pu[[paste0(k, "_no_first_radius")]] <-
      if (any(nf)) stats::median(sqrt((D$X[nf] - cx)^2 + (D$Y[nf] - cy)^2)) else NA_real_
  }
  st <- list(plot = p)
  for (k in c("dense", "sparse")) {
    D <- cl[[k]]; f <- inside[[k]]
    s <- evo_strips(D$PointSourceID[f], D$gpstime[f])
    st[[paste0(k, "_strips")]] <- s$strips
    st[[paste0(k, "_passes")]] <- s$passes
    st[[paste0(k, "_top_share")]] <- s$top_share
    t <- f & D$PointSourceID %in% s$top_id
    st[[paste0(k, "_top_pdens")]] <- sum(t) / area
    st[[paste0(k, "_top_frdens")]] <- sum(t & D$ReturnNumber == 1L) / area
    st[[paste0(k, "_top_pulses_m2")]] <- length(unique(D$gpstime[t])) / area
  }
  S <- cl$sparse; adj <- adjusted[["sparse"]]
  disc <- evo_cloud_date(S$gpstime, adj, EVO_STATED_DATES$sparse)
  fp <- evo_cloud_date(S$gpstime[inside$sparse], adj, EVO_STATED_DATES$sparse)
  d <- evo_gps_dates(S$gpstime, adj, EVO_STATED_DATES$sparse)
  sep <- inside$sparse & d %in% "2014-09-08"
  dt <- list(plot = p, gps_adjusted = adj, disc_date = disc$date, disc_share = disc$share,
             fp_date = fp$date, fp_share = fp$share, switched = !identical(disc$date, fp$date),
             tie_disc = abs(disc$share - 0.5) <= 0.01, tie_fp = abs(fp$share - 0.5) <= 0.01,
             sept_points_fp = sum(sep), sept_pdens_fp = sum(sep) / area,
             sept_frdens_fp = sum(sep & S$ReturnNumber == 1L) / area,
             sept_pulses_m2_fp = length(unique(S$gpstime[sep])) / area)
  list(pulses = as.data.frame(pu, stringsAsFactors = FALSE),
       strips = as.data.frame(st, stringsAsFactors = FALSE),
       dates = as.data.frame(dt, stringsAsFactors = FALSE))
}

# The one per-plot table of the report: the root's crosswalk and densities
# with the measurements above.
.per_plot_table <- function(cw, dn, pu, st, dt) {
  f2 <- function(x, d = 2) ifelse(is.finite(x), formatC(x, format = "f", digits = d), "—")
  pct <- function(x) ifelse(is.finite(x), sprintf("%.1f%%", 100 * x), "—")
  head <- c(paste("| Plot | Scans of 2014 | Sparse date, disc | Sparse date, footprint |",
                  "Strips, denser / sparse | All returns per m², denser / sparse / thinned |",
                  "First returns per m², denser / sparse / thinned |",
                  "Thinned pulses per m² (over native) | Points per pulse, sparse / thinned |",
                  "Pulses without a first return on the disc, denser / sparse |"),
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
  rows <- vapply(seq_len(nrow(cw)), function(i) {
    p <- cw$plot[i]; d <- match(p, dn$plot); u <- match(p, pu$plot)
    s <- match(p, st$plot); t <- match(p, dt$plot)
    date <- function(x, sh) sprintf("%s (%d%%)", substr(x, 6, 10), round(100 * sh))
    sprintf(paste("| %s | %s | %s | %s%s | %d / %d | %s / %s / %s | %s / %s / %s |",
                  "%s (%s) | %s / %s | %s / %s |"),
            p, if (cw$in_tls[i]) "yes" else "no", date(cw$sparse_date[i], cw$sparse_date_share[i]),
            date(dt$fp_date[t], dt$fp_share[t]), if (dt$switched[t]) ", switched" else "",
            st$dense_strips[s], st$sparse_strips[s],
            f2(dn$dense_pdens[d]), f2(dn$sparse_pdens[d]), f2(dn$thinned_pdens[d]),
            f2(dn$dense_frdens[d]), f2(dn$sparse_frdens[d]), f2(dn$thinned_frdens[d]),
            f2(pu$thinned_pulses_m2[u]), f2(pu$pulse_ratio[u]),
            f2(pu$sparse_points_per_pulse[u]), f2(pu$thinned_points_per_pulse[u]),
            pct(pu$dense_disc_no_first_share[u]), pct(pu$sparse_disc_no_first_share[u]))
  }, character(1))
  c(head, rows)
}

run_main <- function() {
  A <- .analysis_args()
  job <- .job_dir()
  root <- if (is.null(A[["ROOT"]])) file.path(job, "evo", "frozen_v1") else A[["ROOT"]]
  out <- if (is.null(A[["OUT"]])) file.path(job, "evo", "after_review") else A[["OUT"]]
  if (dir.exists(out) && length(list.files(out, all.files = TRUE, no.. = TRUE)))
    stop("evo: OUT already holds something: ", out, call. = FALSE)
  root_id <- newfor_root_id(root)
  if (!is.null(A[["ROOT_ID"]]) && !identical(root_id, A[["ROOT_ID"]]))
    stop("evo: the root's id is ", root_id, ", not the ROOT_ID= given", call. = FALSE)
  .newfor_check_sealed(root, c("density.csv", "crosswalk.csv", "checks.csv"))
  dn <- utils::read.csv(file.path(root, "density.csv"), colClasses = c(plot = "character"))
  cw <- utils::read.csv(file.path(root, "crosswalk.csv"), colClasses = c(plot = "character"))
  ck <- utils::read.csv(file.path(root, "checks.csv"), colClasses = c(plot = "character"))
  for (p in dn$plot)
    .newfor_check_sealed(root, file.path(p, c("dense.laz", "sparse.laz", "thinned.laz")))
  lidR::set_lidr_threads(1L)
  res <- lapply(seq_len(nrow(dn)), function(i)
    .analyse_plot(root, dn$plot[i], dn$cx[i], dn$cy[i]))
  pu <- do.call(rbind, lapply(res, `[[`, "pulses"))
  st <- do.call(rbind, lapply(res, `[[`, "strips"))
  dt <- do.call(rbind, lapply(res, `[[`, "dates"))
  sc <- ck[ck$release == "sparse", ]
  pu$sparse_scan_med_abs <- sc$scan_med_abs[match(pu$plot, sc$plot)]
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(pu, file.path(out, "pulses.csv"), row.names = FALSE)
  utils::write.csv(st, file.path(out, "strips.csv"), row.names = FALSE)
  utils::write.csv(dt, file.path(out, "dates.csv"), row.names = FALSE)

  single_date <- dn$sparse_date_share == 1
  one_s <- st$sparse_strips == 1L; one_d <- st$dense_strips == 1L
  outl <- pu[order(-pu$first_ratio)[1:2], ]
  summ <- list(
    pulse_ratio = .mr(pu$pulse_ratio),
    pulse_ratio_single_date = .mr(pu$pulse_ratio[single_date]),
    pulse_ratio_touching = .mr(pu$pulse_ratio_touching),
    touching_over_anchored = list(dense = .mr(pu$dense_touching_over_anchored),
                                  sparse = .mr(pu$sparse_touching_over_anchored),
                                  thinned = .mr(pu$thinned_touching_over_anchored)),
    sparse_first_over_pulses = .mr(pu$sparse_first / pu$sparse_pulses, 3),
    first_ratio = .mr(pu$first_ratio, 4),
    cor_first_ratio_first_share_ratio = stats::cor(pu$first_ratio, pu$first_share_ratio),
    thinned_share_of_dense_points = .mr(pu$thinned_share_of_dense, 3),
    thinned_no_first_share = .mr(pu$thinned_no_first_share, 3),
    points_per_pulse = list(dense = .mr(pu$dense_points_per_pulse),
                            sparse = .mr(pu$sparse_points_per_pulse),
                            thinned = .mr(pu$thinned_points_per_pulse)),
    first_share = list(dense = .mr(pu$dense_first_share, 3),
                       sparse = .mr(pu$sparse_first_share, 3),
                       thinned = .mr(pu$thinned_first_share, 3)),
    pulses_m2 = list(dense = .mr(pu$dense_pulses_m2), sparse = .mr(pu$sparse_pulses_m2),
                     thinned = .mr(pu$thinned_pulses_m2)),
    no_first_share_fp = list(dense = .mr(pu$dense_no_first_share, 3),
                             sparse = .mr(pu$sparse_no_first_share, 3)),
    no_first_share_disc = list(dense = .mr(pu$dense_disc_no_first_share, 3),
                               sparse = .mr(pu$sparse_disc_no_first_share, 3)),
    no_first_radius = list(dense = .mr(pu$dense_no_first_radius, 1),
                           sparse = .mr(pu$sparse_no_first_radius, 1)),
    spearman_sparse_no_first_scan = stats::cor(pu$sparse_disc_no_first_share,
                                               pu$sparse_scan_med_abs, method = "spearman"),
    plots_sparse_scan_19_or_more = sum(pu$sparse_scan_med_abs >= 19),
    largest_first_ratios = lapply(split(outl, outl$plot), function(x) list(
      first_ratio = x$first_ratio, sparse_disc_no_first_share = x$sparse_disc_no_first_share,
      sparse_scan_med_abs = x$sparse_scan_med_abs,
      sparse_touching_over_anchored = x$sparse_touching_over_anchored,
      sparse_first_share_fp = x$sparse_first_share,
      sparse_points_per_pulse_fp = x$sparse_points_per_pulse,
      sparse_first_nr_mean_fp = x$sparse_first_nr_mean,
      dense_first_nr_mean_fp = x$dense_first_nr_mean,
      sparse_disc_points_per_pulse = x$sparse_disc_points_per_pulse,
      sparse_no_first_radius = x$sparse_no_first_radius)),
    first_nr_mean = list(dense = .mr(pu$dense_first_nr_mean),
                         sparse = .mr(pu$sparse_first_nr_mean)),
    strips = list(dense = as.list(table(st$dense_strips)),
                  sparse = as.list(table(st$sparse_strips)),
                  sparse_single_date_multi = sum(single_date & !one_s),
                  sparse_mixed_multi = sum(!single_date & !one_s), sparse_mixed = sum(!single_date),
                  strips_equal_passes = list(dense = sum(st$dense_strips == st$dense_passes),
                                             sparse = sum(st$sparse_strips == st$sparse_passes))),
    one_strip = list(dense_n = sum(one_d), dense_frdens = .mr(dn$dense_frdens[one_d]),
                     dense_pdens = .mr(dn$dense_pdens[one_d]),
                     dense_pulses_m2 = .mr(pu$dense_pulses_m2[one_d]),
                     sparse_n = sum(one_s), sparse_frdens = .mr(dn$sparse_frdens[one_s]),
                     sparse_pdens = .mr(dn$sparse_pdens[one_s]),
                     sparse_pulses_m2 = .mr(pu$sparse_pulses_m2[one_s])),
    dates = list(gps_adjusted = all(dt$gps_adjusted),
                 disc_september = sum(dt$disc_date == "2014-09-08"),
                 fp_september = sum(dt$fp_date == "2014-09-08"),
                 switched = dt$plot[dt$switched], tie_disc = dt$plot[dt$tie_disc],
                 tie_fp = dt$plot[dt$tie_fp],
                 with_september_fp = sum(dt$sept_points_fp > 0),
                 september_frdens_fp = .mr(dt$sept_frdens_fp[dt$sept_points_fp > 0])))
  writeLines(c("<!-- generated by scripts/analyze_evo_stage1.R -->", "",
               .per_plot_table(cw, dn, pu, st, dt)), file.path(out, "tables.md"))
  rec <- list(root_id = root_id, root_id_checked = !is.null(A[["ROOT_ID"]]),
              added = "after the review of stage 1",
              footprint_radius = EVO_FOOTPRINT_R, strip_min_share = 0.02, pass_gap_s = 30,
              tie_tolerance = 0.01,
              code_sha256 = list(
                analyze_evo_stage1.R = frozen_sha256(.find("analyze_evo_stage1.R")),
                evo_lib.R = frozen_sha256(.find("evo_lib.R"))),
              versions = list(R = paste(R.version$major, R.version$minor, sep = "."),
                              lidR = as.character(utils::packageVersion("lidR"))),
              summary = summ)
  jsonlite::write_json(rec, file.path(out, "summary.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA)
  cat(jsonlite::toJSON(summ, auto_unbox = TRUE, pretty = TRUE, digits = NA), "\n")
  invisible(rec)
}

if (sys.nframe() == 0L) run_main()
