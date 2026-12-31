# How the leads over CHM-VWF depend on the form of the chance correction, the
# scored area and the reference: pure helpers for lead_sensitivity.R. Sourced
# after sweep_lib.R (greedy_match, shift_detections, neon_support_inside),
# master_tables_lib.R (mt_boot_scores, mt_interval) and census_null_lib.R
# (cn_corrected).

# The forms of a lead of detector a over the baseline b, from F1 series
# (estimate first, then the paired draws) of each one's observed and null
# (mean over the shifts) score: observed F1, null F1, excess F1 (F1 - null
# F1), corrected F1 ((F1 - null F1) / (1 - null F1), the paper's measure), and
# the excess lead scaled by the baseline's headroom (shared).
ls_forms <- function(fa, na, fb, nb) cbind(
  observed = fa - fb, null = na - nb, excess = (fa - na) - (fb - nb),
  corrected = cn_corrected(fa, na) - cn_corrected(fb, nb),
  shared = ((fa - na) - (fb - nb)) / (1 - nb))

# Estimate and 95% percentile interval of a series (estimate, then draws).
ls_ci <- function(v)
  data.frame(estimate = v[1], mt_interval(v[-1])[c("lower", "upper")])

# Pools cells (scheme, variant observed or null, site, plot, detector and the
# four counts) in every scope on the plot resamples W, a scope taking W's rows
# of its sites. Returns per scope, scheme and detector the pooled counts and
# scores with the ranks by observed and corrected F1 (scores); every form of
# each detector's lead over `base` (leads); and for each pair (from, to) of
# `changes` the paired change of every lead from one scheme to the other
# (changes). Forms that need the null are NA where a scheme has none.
ls_pool <- function(x, W, scopes, base = "chm_vwf", changes = list()) {
  site_of <- sub("::.*", "", rownames(W))
  arms <- unique(x$detector); schemes <- unique(x$scheme)
  out <- list(scores = list(), leads = list(), changes = list())
  add <- function(k, df) out[[k]][[length(out[[k]]) + 1]] <<- df
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    if (!any(keep)) next
    s <- mt_boot_scores(x[x$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                        c("scheme", "variant", "detector"))
    f1 <- function(sch, v, a) {
      i <- match(paste(sch, v, a, sep = "|"), s$groups)
      if (is.na(i)) rep(NA_real_, ncol(W) + 1) else c(s$estimate$F1[i], s$draws$F1[, i])
    }
    lead <- function(sch, a) ls_forms(f1(sch, "observed", a), f1(sch, "null", a),
                                      f1(sch, "observed", base), f1(sch, "null", base))
    long <- function(L, key) do.call(rbind, lapply(colnames(L), function(f)
      cbind(key, versus = base, form = f, ls_ci(L[, f]), row.names = NULL)))
    for (sch in schemes) {
      rows <- do.call(rbind, lapply(arms, function(a) {
        e <- s$estimate[match(paste(sch, "observed", a, sep = "|"), s$groups), ]
        o <- f1(sch, "observed", a); n <- f1(sch, "null", a)
        ci <- function(v, p) setNames(ls_ci(v), paste0(p, c("", "_lower", "_upper")))
        data.frame(scope = sc, scheme = sch, detector = a, n_plots = e$n_plots, n_ref = e$n_ref,
                   n_det = e$n_det, TP = e$TP, tp_core = round(e$precision * e$n_det, 6),
                   recall = e$recall, precision = e$precision, ci(o, "F1"), null_F1 = n[1],
                   ci(o - n, "excess"), ci(cn_corrected(o, n), "corrected"))
      }))
      rows$rank_F1 <- rank(-rows$F1, ties.method = "min")
      rows$rank_corrected <- rank(-rows$corrected, ties.method = "min")
      add("scores", rows)
      if (base %in% arms) for (a in setdiff(arms, base))
        add("leads", long(lead(sch, a), data.frame(scope = sc, scheme = sch, detector = a)))
    }
    if (base %in% arms) for (cg in changes) for (a in setdiff(arms, base))
      add("changes", long(lead(cg[2], a) - lead(cg[1], a),
                          data.frame(scope = sc, from = cg[1], to = cg[2], detector = a)))
  }
  lapply(out, function(z) if (length(z)) do.call(rbind, z) else NULL)
}

# "Margin in both": a matched detection outside the precision area also
# enters both precision terms, so it counts for precision as for recall.
ls_margin_in_both <- function(x) {
  x$n_det <- x$n_det + x$TP - x$tp_core
  x$tp_core <- x$TP
  x
}

## ---- re-scoring stored detections -----------------------------------------------
# Counts of one scoring of detections (x, y, z) against references (E, N,
# height): score_plot()'s greedy matcher with its height gate on the
# detections inside `region`; n_det counts the detections in the precision
# area (`core`, inside `region`) and tp_core the matched ones among them.
ls_counts <- function(E, N, h, x, y, z, region, core, tol) {
  i <- which(region)
  m <- greedy_match(E, N, x[i], y[i], tol, az = h, bz = z[i], tol_z_up = 8)
  hit <- m > 0
  c(n_ref = length(E), n_det = sum(core), TP = sum(hit), tp_core = sum(core[i][m[hit]]))
}

# Observed and null counts of one detector's detections on one plot under
# each scored area. The null shifts the detections inside the nominal box
# plus `tol` by each of `offs` (shift_detections, as the paper's null) and
# averages the counts. On the nominal box, against the plot's core stems:
# "nominal" matches detections within the box plus tol and counts precision
# in the box (the paper's scoring); "nominal_inside" drops the detections
# outside the box before matching. With a censused interior `core` (sf
# polygon) and its references `refs`, the same on the interior and its
# buffer ("census", "census_inside"), and "interior_nominal": the census
# scoring with the core stems inside the interior as the reference.
ls_plot_counts <- function(stems, det, cx, cy, ph, offs, tol, core = NULL, refs = NULL) {
  copies <- c(list(det), lapply(offs, function(o) shift_detections(det, cx, cy, ph + tol, o)))
  k <- rep(seq_along(copies), vapply(copies, nrow, 1L))
  X <- unlist(lapply(copies, `[[`, "x")); Y <- unlist(lapply(copies, `[[`, "y"))
  Z <- unlist(lapply(copies, `[[`, "z"))
  box <- function(h) abs(X - cx) <= h & abs(Y - cy) <= h
  sch <- list(nominal = list(ref = stems, region = box(ph + tol), core = box(ph)),
              nominal_inside = list(ref = stems, region = box(ph), core = box(ph)))
  if (!is.null(core)) {
    inC <- neon_support_inside(X, Y, core)
    inB <- neon_support_inside(X, Y, sf::st_buffer(core, tol))
    s1 <- stems[neon_support_inside(stems$E, stems$N, core), , drop = FALSE]
    sch$census <- list(ref = refs, region = inB, core = inC)
    sch$census_inside <- list(ref = refs, region = inC, core = inC)
    sch$interior_nominal <- list(ref = s1, region = inB, core = inC)
  }
  do.call(rbind, lapply(names(sch), function(nm) {
    s <- sch[[nm]]
    m <- t(vapply(seq_along(copies), function(c) {
      i <- k == c
      ls_counts(s$ref$E, s$ref$N, s$ref$height, X[i], Y[i], Z[i], s$region[i], s$core[i], tol)
    }, numeric(4)))
    data.frame(scheme = nm, variant = c("observed", "null"),
               rbind(m[1, ], colMeans(m[-1, , drop = FALSE])), row.names = NULL)
  }))
}

## ---- tied field records -------------------------------------------------------------
# The records of each stem in `ids` equally near `year`: among its dated
# records (vst_apparentindividual) those of the nearest year, of which the
# reference keeps the first (neon_nearest_measurements). Returns one row per
# stem with several such records: their number, census events, whether
# height or stem diameter differ, and whether one would fail the reference's
# gate (live, a tree, DBH of at least 10 cm).
ls_tied_records <- function(ai, ids, year = 2021L) {
  ai <- ai[ai$individualID %in% ids & !is.na(ai$date), , drop = FALSE]
  gap <- abs(as.integer(substr(as.character(ai$date), 1, 4)) - year)
  near <- ai[gap == ave(gap, ai$individualID, FUN = min), , drop = FALSE]
  ok <- grepl("Live", near$plantStatus) & is.finite(near$stemDiameter) &
    near$stemDiameter >= 10 & (is.na(near$growthForm) |
                                 grepl("tree", near$growthForm, ignore.case = TRUE))
  per <- split(seq_len(nrow(near)), near$individualID)
  per <- per[lengths(per) > 1L]
  differ <- function(col) vapply(per, function(i) length(unique(near[[col]][i])) > 1L, NA)
  data.frame(individualID = names(per), records = lengths(per),
             events = vapply(per, function(i) length(unique(near$eventID[i])), 1L),
             height_differs = differ("height"), diameter_differs = differ("stemDiameter"),
             eligibility_changes = vapply(per, function(i) any(!ok[i]), NA), row.names = NULL)
}

## ---- the chance simulation -----------------------------------------------------------
# Every form of each simulated detector's lead over the baseline in each
# setting (pattern, D, p, ref, tol) of the structured chance simulation, with
# the oracle F1 lead (oracle F1 counts only a stem's own detection), and per
# detector the mean absolute difference of each form from the oracle lead and
# the mean difference of the two detectors' null F1. Detectors without an
# oracle score (no skill) are left out.
ls_simulation <- function(x) {
  k <- c("pattern", "D", "p", "ref", "tol")
  if (anyDuplicated(x[c(k, "detector")])) stop("A simulated setting appears twice")
  b <- x[x$detector == "baseline", , drop = FALSE]
  z <- x[x$detector != "baseline" & is.finite(x$oracle_F1), , drop = FALSE]
  i <- match(do.call(paste, z[k]), do.call(paste, b[k]))
  if (anyNA(i)) stop("A setting has no baseline")
  L <- ls_forms(z$F1, z$null_F1, b$F1[i], b$null_F1[i])
  leads <- data.frame(z[c(k, "detector")], L, oracle = z$oracle_F1 - b$oracle_F1[i],
                      null_difference = z$null_F1 - b$null_F1[i])
  forms <- c("observed", "excess", "corrected", "shared")
  summary <- do.call(rbind, lapply(split(leads, leads$detector), function(d)
    data.frame(detector = d$detector[1], settings = nrow(d),
               null_difference = mean(d$null_difference), oracle = mean(d$oracle),
               t(vapply(forms, function(f) mean(abs(d[[f]] - d$oracle)), 1)))))
  list(leads = leads, summary = summary)
}

# A detector of fixed skill against nulls of rising size: recall s + (1 - s) n
# and precision q + (1 - q) n for null recall and precision n (so null F1 is
# n), with its F1, excess F1 and corrected F1.
ls_fixed_skill <- function(s, q, n) {
  r <- s + (1 - s) * n; p <- q + (1 - q) * n
  f <- 2 * r * p / (r + p)
  data.frame(s = s, q = q, null_F1 = n, recall = r, precision = p, F1 = f,
             excess = f - n, corrected = (f - n) / (1 - n))
}
