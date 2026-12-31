# Density windows: pure helpers for density_windows.R. Cells (one plot at one
# density level) are pooled by windows of their measured first-return density
# in the plot core, by level inside a window, and by level, each slice on the
# master tables' plot resamples, so that a window or a region uses the
# resampled plots it holds and counts zero elsewhere, as the density routing
# pools its bands. Sourced after master_tables_lib.R (mt_boot_scores,
# mt_interval) and density_routing_lib.R (dr_plot_rows, dr_metric).

# Windows of core first-return density, pulses/m²: lower edge included, upper
# excluded. The last two span several of the others: "1-2" is the window just
# below the QL2 floor and "0-2" the routing's band C.
DW_WINDOWS <- data.frame(
  window = c("0-1", "1-1.25", "1.25-1.5", "1.5-2", "2-2.5", "2.5-4", "4-8", "8-Inf", "1-2", "0-2"),
  lower  = c(0, 1, 1.25, 1.5, 2, 2.5, 4, 8, 1, 0),
  upper  = c(1, 1.25, 1.5, 2, 2.5, 4, 8, Inf, 2, 2),
  label  = c("< 1.0", "1.0–1.25", "1.25–1.5", "1.5–2.0", "2.0–2.5", "2.5–4.0", "4.0–8.0",
             "≥ 8.0", "1.0–2.0", "< 2.0"),
  stringsAsFactors = FALSE)

# Adds each cell's core densities (core_frdens, first returns; core_pdens, all
# returns) from `dens`, one row per site, plot and level.
dw_join_density <- function(cells, dens) {
  key <- function(x) paste(x$site, x$plot, x$level, sep = "/")
  if (anyDuplicated(key(dens))) stop("Duplicate cells in the density table")
  i <- match(key(cells), key(dens))
  if (anyNA(i)) stop("No measured density for ", sum(is.na(i)), " cells, e.g. ",
                     paste(utils::head(key(cells)[is.na(i)], 3), collapse = ", "))
  cells$core_frdens <- dens$core_frdens[i]
  cells$core_pdens <- dens$core_pdens[i]
  cells
}

# The slices each cell is pooled in, one row per cell and slice: every window
# that holds it ("<window>"), that window at the cell's level
# ("<window> @ <level>") and the level alone ("level <level>"), with the
# slice's window and level ("all" when it spans them).
dw_slices <- function(cells, windows = DW_WINDOWS) {
  tag <- function(x, slice, w, l) transform(x, slice = slice, slice_window = w, slice_level = l)
  out <- list(tag(cells, paste("level", cells$level), "all", cells$level))
  for (i in seq_len(nrow(windows))) {
    x <- cells[cells$core_frdens >= windows$lower[i] & cells$core_frdens < windows$upper[i], ,
               drop = FALSE]
    if (!nrow(x)) next
    w <- windows$window[i]
    out <- c(out, list(tag(x, w, w, "all"), tag(x, paste(w, "@", x$level), w, x$level)))
  }
  res <- do.call(rbind, out)
  rownames(res) <- NULL
  res
}

# Cells, plots, stems (the reference summed over the cells, so a stem counts
# once per level), median core densities and cells per level of every slice.
# `sl` holds one row per cell and slice, with n_ref.
dw_describe <- function(sl, levels) {
  res <- do.call(rbind, lapply(split(sl, factor(sl$slice, unique(sl$slice))), function(x) {
    out <- data.frame(slice = x$slice[1], cells = nrow(x),
                      plots = length(unique(paste(x$site, x$plot))), stems = sum(x$n_ref),
                      frdens_median = median(x$core_frdens), pdens_median = median(x$core_pdens),
                      stringsAsFactors = FALSE)
    for (l in levels) out[[paste0("cells_", l)]] <- sum(x$level == l)
    out
  }))
  rownames(res) <- NULL
  res
}

# Pooled scores of every variant, detector and slice in one scope: the rows of
# the plot resamples W ("site::plot" x draws) of the scope's sites, every
# slice summed over the cells it holds with zero counts in its other plots.
dw_score <- function(rows, W, sites) {
  Ws <- W[sub("::.*$", "", rownames(W)) %in% sites, , drop = FALSE]
  g <- c("variant", "detector", "slice")
  mt_boot_scores(dr_plot_rows(rows[rows$site %in% sites, , drop = FALSE], g, rownames(Ws)),
                 Ws, g)
}

# Estimate and draws of a metric of one detector in one slice: dr_metric()'s
# metrics (F1, F1_null, F1_corrected, ...) and F1_excess, F1 minus null F1.
dw_metric <- function(s, detector, slice, metric = "F1") {
  key <- paste(detector, slice, sep = "|")
  if (metric != "F1_excess") return(dr_metric(s, key, metric))
  o <- dr_metric(s, key, "F1"); n <- dr_metric(s, key, "F1_null")
  list(e = o$e - n$e, d = o$d - n$d)
}

# The metric with its 95% percentile interval; with `versus`, the paired
# difference detector minus versus on the same draws.
dw_estimate <- function(s, detector, slice, metric = "F1", versus = NULL) {
  a <- dw_metric(s, detector, slice, metric)
  if (!is.null(versus)) {
    b <- dw_metric(s, versus, slice, metric)
    a <- list(e = a$e - b$e, d = a$d - b$d)
  }
  cbind(data.frame(estimate = a$e), mt_interval(a$d))
}

# F1 of each detector in one slice and its shortfall from the best of
# `candidates`: on the estimate (best chosen once) and with the best chosen
# again in every draw (interval), with the share of draws in which a
# candidate is the best. Detectors outside `candidates` are measured against
# them but never chosen.
dw_shortfall <- function(s, detectors, candidates, slice) {
  if (!all(candidates %in% detectors)) stop("Every candidate must be among the detectors")
  m <- setNames(lapply(detectors, function(a) dw_metric(s, a, slice)), detectors)
  e <- vapply(m, `[[`, numeric(1), "e")
  D <- vapply(m, `[[`, numeric(length(m[[1]]$d)), "d")
  if (is.null(dim(D))) D <- matrix(D, nrow = 1, dimnames = list(NULL, detectors))
  best_d <- apply(D[, candidates, drop = FALSE], 1, max)
  res <- do.call(rbind, lapply(detectors, function(a) {
    iv <- mt_interval(best_d - D[, a])
    data.frame(detector = a, F1 = e[[a]], best = candidates[which.max(e[candidates])],
               shortfall = max(e[candidates]) - e[[a]], shortfall_lower = iv$lower,
               shortfall_upper = iv$upper,
               share_best = if (a %in% candidates) mean(D[, a] == best_d) else NA_real_,
               stringsAsFactors = FALSE)
  }))
  rownames(res) <- NULL
  res
}
