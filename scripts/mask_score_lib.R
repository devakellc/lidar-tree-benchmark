# Shared library of crown-mask scoring: one method's instance labels against a
# reference's tree labels on the same rows, under a study's declared sets of
# scored and ignored trees. The Hainan Bawangling comparison
# (docs/hainan-mask-audit-protocol.md, Amendment 2) and the TEMPL crown-label
# comparison use it; neither keeps a scorer of its own. Each study decides its
# sets, its excluded rows, its classes and its instance filter; the rules below
# are common.
#
# Rows. `pred` and `ref` hold one integer per row: an instance or tree number,
# or 0 or NA for a row the method left unassigned or the reference left
# unlabelled. Rows flagged in `excluded` (given explicitly; all FALSE is
# allowed) are removed from both sides before anything is computed.
# Instance filter. With min_points or min_extent above 0, a prediction with
# fewer rows, or a smaller range of `z` over its rows, is filtered: its rows
# become unassigned before anything else. It is judged on all of the
# prediction's rows, before exclusion.
# Trees. Every reference tree with rows must be scored or ignored. A scored
# tree without rows (after exclusion) stays in every denominator, as a false
# negative with coverage 0, and is listed. An ignored tree without rows is
# only counted as absent.
# Overlap. IoU is point_set_iou. With unlabelled = "drop", rows the reference
# leaves unlabelled are removed from every prediction before its IoU is
# computed; with "keep" they stay in it.
# Matching. iou_match: predictions are matched one to one with scored and
# ignored trees alike by descending IoU, at or above the gate; equal IoUs go
# to the lower prediction number, then the lower tree number. So a prediction
# with an IoU of exactly 0.5 with both a scored and an ignored tree is matched
# to whichever has the lower number. A match with a scored tree is a true
# positive, a match with an ignored tree counts for nothing, a scored tree
# left unmatched is a false negative.
# Commission. An unmatched prediction is a false positive when its rows on
# scored trees are more than `share` of all its rows, unlabelled rows included
# whatever the overlap choice; otherwise it is left out and reported. The
# sensitivity counts every unmatched prediction as a false positive.
# Measures. F1 = 2 TP / (2 TP + FP + FN), which is 0, not missing, when there
# is no true positive; it cannot be undefined, since every call has a scored
# tree. Precision = TP / (TP + FP), missing when no prediction is counted.
# Recall = TP / scored trees. Coverage is each scored tree's best IoU with any
# prediction, averaged over scored trees only (coverage_table).
# Classes. One class per scored tree; a study with several class dimensions
# (for example live or snag, and diameter bands) scores one call per
# dimension.
# Splits and merges (descriptive; the TEMPL amendment's definition): a scored
# tree is merged when one prediction holds more than half of its rows and
# more than half of another scored tree's; split when no prediction holds more
# than half of its rows but predictions together hold more than half; missed
# when predictions together hold at most half; otherwise single.
#
# Sourced, not run. No side effects. The caller sources model_bench_lib.R
# (point_set_iou, iou_match, coverage_table, panoptic_quality, pool_pq) first.

MASK_GATE       <- 0.5               # IoU a match needs, at least
MASK_SHARE      <- 0.5               # commission: rows on scored trees above this share
MASK_UNLABELLED <- c("drop", "keep") # the first is the default
MASK_SETTINGS   <- c("unlabelled", "gate", "share", "filter_min_points", "filter_min_extent")

## ---- inputs --------------------------------------------------------------------------------
# One side's labels as integers with NA unassigned: 0 and NA become NA. Stops
# on anything that is not a number (a vector that is entirely NA is allowed),
# and on a value that is not 0 or a positive whole number within R's integer
# range.
mask_labels <- function(v, what = "labels") {
  if (!(is.numeric(v) || (is.logical(v) && all(is.na(v)))) || is.factor(v))
    stop("mask: ", what, " must be numbers", call. = FALSE)
  x <- as.numeric(v)
  bad <- !is.na(x) & (!is.finite(x) | x < 0 | x != floor(x) | x > .Machine$integer.max)
  if (any(is.nan(x))) bad <- bad | is.nan(x)
  if (any(bad))
    stop(sprintf("mask: %d %s are neither 0, NA nor a positive whole number in range",
                 sum(bad), what), call. = FALSE)
  x[!is.na(x) & x == 0] <- NA
  as.integer(x)
}

# A set of tree numbers: distinct positive whole numbers.
.mask_ids <- function(v, what) {
  if (!length(v)) return(integer())
  if (!is.numeric(v)) stop("mask: ", what, " must be numbers", call. = FALSE)
  x <- as.numeric(v)
  if (anyNA(x) || any(!is.finite(x) | x <= 0 | x != floor(x) | x > .Machine$integer.max) ||
      anyDuplicated(x))
    stop("mask: ", what, " must be distinct positive whole numbers", call. = FALSE)
  as.integer(x)
}

# Predictions filtered out by size: the ids of instances with fewer than
# min_points rows or a range of z under min_extent, over all their rows.
mask_filtered_ids <- function(pred, z, min_points, min_extent) {
  p <- mask_labels(pred, "prediction labels")
  has <- !is.na(p)
  if (!any(has)) return(integer())
  d <- data.table::data.table(p = p[has], z = z[has])[, list(n = .N, ext = max(z) - min(z)),
                                                      by = "p"]
  sort(d$p[d$n < min_points | d$ext < min_extent])
}

## ---- scorer --------------------------------------------------------------------------------
# Scores one method on one plot. pred, ref: one label per row (0 or NA
# unassigned). scored, ignored: tree numbers (ignored may be empty). excluded:
# one TRUE or FALSE per row, required. classes: NULL, or the class of each
# scored tree, as a vector named by tree number or a data.frame(tree_id,
# class), one entry per tree. z, min_points, min_extent: the instance filter
# (z needed when either is above 0). Returns list(
#   row: summable counts and their rates: n_rows, n_excluded, n_points (rows
#     scored), n_unlabelled, n_assigned, n_ref_trees, n_scored, n_ignored,
#     n_scored_absent, n_ignored_absent, n_pred_filtered, n_pred_all, n_pred
#     (TP + FP), n_ref (= n_scored), TP, FP, FN, matched_ignored, left_out,
#     left_out_points, left_out_unlabelled_points, sum_iou, sum_maxiou, SQ, RQ,
#     PQ, precision, recall, F1, coverage, FP_all, RQ_all, PQ_all,
#     precision_all, F1_all, and the settings (MASK_SETTINGS);
#   predictions: pred_id, n_points, n_scored_points, n_ignored_points,
#     n_unlabelled_points, scored_share, ref_id and iou of its match, status
#     (tp, matched_ignored, fp, left_out);
#   trees: tree_id, n_points, scored, absent, class, pred_id and iou of its
#     match, max_iou, status (tp, fn, matched_ignored, ignored);
#   per_class: class, n, TP, FN, sum_iou, sum_maxiou of the scored trees;
#   overlap: every (prediction, tree) pair sharing a row: point_set_iou's
#     columns, role (scored or ignored) and matched;
#   splits: mask_split_merge() of this plot).
mask_score_plot <- function(pred, ref, scored, ignored, excluded,
                            unlabelled = MASK_UNLABELLED, classes = NULL,
                            gate = MASK_GATE, share = MASK_SHARE,
                            z = NULL, min_points = 0, min_extent = 0) {
  unlabelled <- match.arg(unlabelled)
  n_rows <- length(ref)
  if (!n_rows) stop("mask: the reference labels no row", call. = FALSE)
  if (length(pred) != n_rows)
    stop(sprintf("mask: the prediction labels %d rows, the reference %d", length(pred), n_rows),
         call. = FALSE)
  if (!is.numeric(gate) || length(gate) != 1L || !(gate > 0 && gate <= 1))
    stop("mask: the gate must lie in (0, 1]", call. = FALSE)
  if (!is.numeric(share) || length(share) != 1L || !(share >= 0 && share < 1))
    stop("mask: the commission share must lie in [0, 1)", call. = FALSE)
  if (!is.logical(excluded) || length(excluded) != n_rows || anyNA(excluded))
    stop("mask: excluded needs one TRUE or FALSE per row", call. = FALSE)
  if (!is.numeric(min_points) || length(min_points) != 1L || min_points < 0 ||
      !is.numeric(min_extent) || length(min_extent) != 1L || min_extent < 0)
    stop("mask: the instance filter needs one non-negative min_points and min_extent",
         call. = FALSE)
  r_all <- mask_labels(ref, "reference labels")
  p_all <- mask_labels(pred, "prediction labels")
  filtered <- integer()
  if (min_points > 0 || min_extent > 0) {
    if (!is.numeric(z) || length(z) != n_rows || anyNA(z))
      stop("mask: the instance filter needs one z per row", call. = FALSE)
    filtered <- mask_filtered_ids(p_all, z, min_points, min_extent)
    p_all[!is.na(p_all) & p_all %in% filtered] <- NA_integer_
  }
  r <- r_all[!excluded]; p <- p_all[!excluded]
  if (!length(r)) stop("mask: every row is excluded", call. = FALSE)
  s <- .mask_ids(scored, "scored trees")
  g <- .mask_ids(ignored, "ignored trees")
  if (!length(s)) stop("mask: no scored tree; nothing could be scored", call. = FALSE)
  if (length(intersect(s, g))) stop("mask: a tree is both scored and ignored", call. = FALSE)
  present <- sort(unique(r[!is.na(r)]))
  stray <- setdiff(present, c(s, g))
  if (length(stray))
    stop(sprintf("mask: %d reference trees are neither scored nor ignored (first: %s)",
                 length(stray), stray[1]), call. = FALSE)
  s_in <- intersect(s, present); g_in <- intersect(g, present)
  if (!length(s_in)) stop("mask: no scored tree has a row; nothing could be scored",
                          call. = FALSE)
  cls <- .mask_classes(classes, s)

  # Each row's reference role, and the partition the overlaps are computed on.
  role <- ifelse(is.na(r), "unlabelled", ifelse(r %in% s, "scored", "ignored"))
  pe <- p
  if (unlabelled == "drop") pe[is.na(r)] <- NA_integer_
  io <- point_set_iou(pe, r)
  io <- io[order(io$pred_id, io$ref_id), , drop = FALSE]   # ties: prediction, then tree
  mt <- iou_match(io, gate = gate)                          # stable in descending IoU
  tp <- mt[mt$ref_id %in% s, , drop = FALSE]
  mi <- mt[!mt$ref_id %in% s, , drop = FALSE]

  # Predictions, over all their rows whatever the overlap choice.
  has <- !is.na(p)
  pt <- data.table::data.table(pred_id = p[has], c = role[has])[, list(
    n_points = .N, n_scored_points = sum(c == "scored"), n_ignored_points = sum(c == "ignored"),
    n_unlabelled_points = sum(c == "unlabelled")), by = "pred_id"]
  data.table::setorderv(pt, "pred_id")
  pt <- as.data.frame(pt)
  pt$scored_share <- if (nrow(pt)) pt$n_scored_points / pt$n_points else numeric()
  k <- match(pt$pred_id, mt$pred_id)
  pt$ref_id <- mt$ref_id[k]
  pt$iou <- mt$iou[k]
  pt$status <- ifelse(pt$pred_id %in% tp$pred_id, "tp",
               ifelse(pt$pred_id %in% mi$pred_id, "matched_ignored",
               ifelse(pt$scored_share > share, "fp", "left_out")))

  # Trees: those with rows, and the scored trees without rows.
  cov <- coverage_table(pe, r)
  rt <- data.table::data.table(tree_id = r[!is.na(r)])[, list(n_points = .N), by = "tree_id"]
  rt <- as.data.frame(rt)
  absent <- setdiff(s, s_in)
  if (length(absent)) rt <- rbind(rt, data.frame(tree_id = absent, n_points = 0L))
  rt <- rt[order(rt$tree_id), , drop = FALSE]
  rownames(rt) <- NULL
  rt$scored <- rt$tree_id %in% s
  rt$absent <- rt$tree_id %in% absent
  rt$class <- unname(cls[as.character(rt$tree_id)])
  k <- match(rt$tree_id, mt$ref_id)
  rt$pred_id <- mt$pred_id[k]
  rt$iou <- mt$iou[k]
  rt$max_iou <- cov$max_iou[match(rt$tree_id, cov$ref_id)]
  rt$max_iou[is.na(rt$max_iou)] <- 0
  rt$status <- ifelse(rt$scored, ifelse(is.na(rt$pred_id), "fn", "tp"),
                      ifelse(is.na(rt$pred_id), "ignored", "matched_ignored"))

  TP <- nrow(tp); FP <- sum(pt$status == "fp"); left <- pt$status == "left_out"
  n_scored <- length(s)
  FN <- n_scored - TP
  pq <- panoptic_quality(tp, n_pred = TP + FP, n_ref = n_scored)
  pq_all <- panoptic_quality(tp, n_pred = TP + FP + sum(left), n_ref = n_scored)
  sum_maxiou <- sum(rt$max_iou[rt$scored])
  stopifnot(pq$FN == FN, nrow(pt) == TP + nrow(mi) + FP + sum(left),
            sum(rt$status == "matched_ignored") == nrow(mi), 2 * TP + FP + FN > 0)

  st <- rt[rt$scored, , drop = FALSE]
  per_class <- do.call(rbind, lapply(sort(unique(st$class)), function(cl) {
    x <- st[st$class == cl, , drop = FALSE]
    data.frame(class = cl, n = nrow(x), TP = sum(x$status == "tp"), FN = sum(x$status == "fn"),
               sum_iou = sum(x$iou[x$status == "tp"]), sum_maxiou = sum(x$max_iou),
               stringsAsFactors = FALSE)
  }))

  io$role <- ifelse(io$ref_id %in% s, "scored", "ignored")
  io$matched <- paste(io$pred_id, io$ref_id) %in% paste(mt$pred_id, mt$ref_id)
  rownames(io) <- NULL

  row <- data.frame(
    unlabelled = unlabelled, gate = gate, share = share,
    filter_min_points = min_points, filter_min_extent = min_extent,
    n_rows = n_rows, n_excluded = sum(excluded), n_points = length(r),
    n_unlabelled = sum(is.na(r)), n_assigned = sum(has),
    n_ref_trees = length(present), n_scored = n_scored, n_ignored = length(g_in),
    n_scored_absent = length(absent), n_ignored_absent = length(g) - length(g_in),
    n_pred_filtered = length(filtered), n_pred_all = nrow(pt), n_pred = TP + FP,
    n_ref = n_scored, TP = TP, FP = FP, FN = FN, matched_ignored = nrow(mi),
    left_out = sum(left), left_out_points = sum(pt$n_points[left]),
    left_out_unlabelled_points = sum(pt$n_unlabelled_points[left]),
    sum_iou = pq$sum_iou, sum_maxiou = sum_maxiou,
    SQ = pq$SQ, RQ = pq$RQ, PQ = pq$PQ,
    precision = if (TP + FP > 0) TP / (TP + FP) else NA_real_, recall = TP / n_scored,
    F1 = 2 * TP / (2 * TP + FP + FN), coverage = sum_maxiou / n_scored,
    FP_all = FP + sum(left), RQ_all = pq_all$RQ, PQ_all = pq_all$PQ,
    precision_all = if (TP + FP + sum(left) > 0) TP / (TP + FP + sum(left)) else NA_real_,
    F1_all = 2 * TP / (2 * TP + FP + sum(left) + FN),
    stringsAsFactors = FALSE)
  out <- list(row = row, predictions = pt, trees = rt, per_class = per_class, overlap = io)
  out$splits <- mask_split_merge(out)
  out
}

# The class of each scored tree, named by tree number; "all" when no classes
# are given. Stops on a tree listed twice, and on a scored tree without class.
.mask_classes <- function(classes, ids) {
  if (is.null(classes)) return(stats::setNames(rep("all", length(ids)), ids))
  if (is.data.frame(classes)) {
    if (!all(c("tree_id", "class") %in% names(classes)))
      stop("mask: classes need columns tree_id and class", call. = FALSE)
    if (anyDuplicated(classes$tree_id))
      stop("mask: a tree has more than one class row", call. = FALSE)
    classes <- stats::setNames(as.character(classes$class), classes$tree_id)
  } else if (anyDuplicated(names(classes))) {
    stop("mask: a tree has more than one class entry", call. = FALSE)
  }
  out <- classes[as.character(ids)]
  if (anyNA(out))
    stop(sprintf("mask: %d scored trees have no class", sum(is.na(out))), call. = FALSE)
  stats::setNames(as.character(out), ids)
}

# Splits and merges of one scored plot (descriptive), by the TEMPL amendment's
# majority definition, from mask_score_plot()'s trees and overlap: for every
# scored tree, the largest share of its rows one prediction holds (held_max)
# and the share all predictions hold together (held_total), and its category:
# merged (one prediction holds more than half of its rows and more than half
# of another scored tree's), split (no prediction holds more than half, all
# together more than half), missed (all together at most half; a tree without
# rows is missed), single (otherwise). Returns list(trees, n_merged, n_split,
# n_missed, n_single).
mask_split_merge <- function(score) {
  tr <- score$trees[score$trees$scored, c("tree_id", "n_points"), drop = FALSE]
  o <- score$overlap[score$overlap$role == "scored", , drop = FALSE]
  o$frac <- o$inter / o$ref_size
  tr$held_max <- vapply(tr$tree_id, function(t) {
    f <- o$frac[o$ref_id == t]; if (length(f)) max(f) else 0 }, numeric(1))
  tr$held_total <- vapply(tr$tree_id, function(t) sum(o$frac[o$ref_id == t]), numeric(1))
  major <- o[o$frac > 0.5, , drop = FALSE]
  merging <- as.integer(names(which(table(major$pred_id) >= 2)))
  merged_trees <- unique(major$ref_id[major$pred_id %in% merging])
  tr$category <- ifelse(tr$tree_id %in% merged_trees, "merged",
                 ifelse(tr$held_max > 0.5, "single",
                 ifelse(tr$held_total > 0.5, "split", "missed")))
  rownames(tr) <- NULL
  list(trees = tr, n_merged = sum(tr$category == "merged"), n_split = sum(tr$category == "split"),
       n_missed = sum(tr$category == "missed"), n_single = sum(tr$category == "single"))
}

## ---- pooling and comparisons ---------------------------------------------------------------
.MASK_SUM <- c("n_rows", "n_excluded", "n_points", "n_unlabelled", "n_assigned", "n_ref_trees",
               "n_scored", "n_ignored", "n_scored_absent", "n_ignored_absent",
               "n_pred_filtered", "n_pred_all", "n_pred", "n_ref", "TP", "FP", "FN",
               "matched_ignored", "left_out", "left_out_points", "left_out_unlabelled_points",
               "sum_iou", "sum_maxiou", "FP_all")

# Rows of one setting: stops when rows differ in a setting (MASK_SETTINGS),
# or, where the columns exist, in method, variant or filter name.
.mask_one_setting <- function(rows, what = "pooled") {
  for (col in c(MASK_SETTINGS, "method", "variant")) {
    if (col %in% names(rows) && length(unique(rows[[col]])) > 1L)
      stop(sprintf("mask: rows of more than one %s cannot be %s", col, what), call. = FALSE)
  }
  miss <- setdiff(c(.MASK_SUM, MASK_SETTINGS), names(rows))
  if (length(miss)) stop("mask: rows lack ", paste(miss, collapse = ", "), call. = FALSE)
  invisible(TRUE)
}

# Sums of the counts and the rates recomputed from them (no plot check).
.mask_pool_sums <- function(rows) {
  sums <- as.data.frame(lapply(rows[.MASK_SUM], sum))
  main <- pool_pq(sums, classes = character())
  alt <- pool_pq(transform(sums, FP = FP_all, n_pred = TP + FP_all), classes = character())
  out <- cbind(rows[1, MASK_SETTINGS, drop = FALSE], data.frame(n_plots = nrow(rows)), sums,
               main[c("SQ", "RQ", "PQ", "precision", "recall", "coverage")])
  out$F1 <- 2 * sums$TP / (2 * sums$TP + sums$FP + sums$FN)
  out$RQ_all <- alt$RQ; out$PQ_all <- alt$PQ; out$precision_all <- alt$precision
  out$F1_all <- 2 * sums$TP / (2 * sums$TP + sums$FP_all + sums$FN)
  rownames(out) <- NULL
  out
}

# Pools the rows of one method and one setting over the declared plots by
# summing their counts and IoU sums (pool_pq), never by averaging rates, and
# adds the sensitivity that counts every unmatched prediction as a false
# positive. rows need a plot column; plots: the plot set the caller declares,
# which the rows must cover exactly, once each.
mask_pool <- function(rows, plots) {
  if (!nrow(rows)) stop("mask: nothing to pool", call. = FALSE)
  if (missing(plots) || !length(plots)) stop("mask: declare the plots to pool", call. = FALSE)
  if (!"plot" %in% names(rows)) stop("mask: rows need a plot column", call. = FALSE)
  if (anyDuplicated(rows$plot)) stop("mask: a plot appears twice", call. = FALSE)
  if (!setequal(rows$plot, plots))
    stop("mask: the rows' plots are not the declared plots", call. = FALSE)
  .mask_one_setting(rows)
  .mask_pool_sums(rows)
}

# Pools per-class tables (mask_score_plot()$per_class, stacked over plots) by
# summing, then recall = TP / n, SQ = sum_iou / TP and coverage =
# sum_maxiou / n per class. Refuses missing columns or counts, counts that do
# not add up (TP + FN = n), a class twice in one plot, and rows of several
# methods, variants or settings where those columns are present.
mask_pool_classes <- function(per_class) {
  if (!is.data.frame(per_class) || !nrow(per_class)) stop("mask: nothing to pool", call. = FALSE)
  need <- c("class", "n", "TP", "FN", "sum_iou", "sum_maxiou")
  miss <- setdiff(need, names(per_class))
  if (length(miss)) stop("mask: per-class rows lack ", paste(miss, collapse = ", "), call. = FALSE)
  v <- per_class[c("n", "TP", "FN", "sum_iou", "sum_maxiou")]
  if (anyNA(per_class$class) || anyNA(v) || any(v < 0) ||
      any(per_class$TP + per_class$FN != per_class$n) || any(per_class$TP > per_class$n))
    stop("mask: per-class rows hold missing, negative or inconsistent counts", call. = FALSE)
  if ("plot" %in% names(per_class) && anyDuplicated(per_class[c("plot", "class")]))
    stop("mask: a class appears twice in one plot", call. = FALSE)
  for (col in c("method", "variant", MASK_SETTINGS))
    if (col %in% names(per_class) && length(unique(per_class[[col]])) > 1L)
      stop(sprintf("mask: per-class rows of more than one %s cannot be pooled", col),
           call. = FALSE)
  d <- data.table::as.data.table(per_class)[, list(n = sum(n), TP = sum(TP), FN = sum(FN),
    sum_iou = sum(sum_iou), sum_maxiou = sum(sum_maxiou)), by = "class"]
  data.table::setorderv(d, "class")
  d <- as.data.frame(d)
  d$recall <- d$TP / d$n
  d$SQ <- ifelse(d$TP > 0, d$sum_iou / pmax(d$TP, 1), NA_real_)
  d$coverage <- d$sum_maxiou / d$n
  d
}

# Runs expr with R's generators fixed to Mersenne-Twister, Inversion and
# Rejection and seeded with `seed`, then restores the caller's generator kind
# and state, so that an interval never changes the caller's random numbers.
.mask_with_seed <- function(seed, expr) {
  had <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  old_seed <- if (had) get(".Random.seed", envir = globalenv()) else NULL
  old_kind <- RNGkind()
  on.exit({
    do.call(RNGkind, as.list(old_kind))
    if (had) assign(".Random.seed", old_seed, envir = globalenv()) else
      if (exists(".Random.seed", envir = globalenv(), inherits = FALSE))
        rm(".Random.seed", envir = globalenv())
  }, add = TRUE)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  force(expr)
}

.mask_draws <- function(B, seed) {
  if (missing(B) || missing(seed)) stop("mask: declare the number of draws and the seed",
                                        call. = FALSE)
  if (!is.numeric(B) || length(B) != 1L || B < 1 || !is.numeric(seed) || length(seed) != 1L)
    stop("mask: B must be a positive number and seed one number", call. = FALSE)
  invisible(TRUE)
}

# A pooled measure with an interval from resampling whole plots with
# replacement: B draws from `seed`, both declared by the study, drawn with
# Mersenne-Twister, Inversion and Rejection, the caller's random state left
# as it was; the
# percentile interval at `level`. A draw whose measure is undefined stops the
# interval rather than being dropped. The interval describes the spread among
# these plots and is not a confidence statement about other plots.
mask_pooled_interval <- function(rows, measure, B, seed, plots, level = 0.95) {
  .mask_draws(B, seed)
  est <- mask_pool(rows, plots)[[measure]]
  if (is.null(est)) stop("mask: no pooled measure ", measure, call. = FALSE)
  k <- nrow(rows)
  draws <- .mask_with_seed(seed, vapply(seq_len(B), function(i)
    .mask_pool_sums(rows[sample.int(k, k, replace = TRUE), , drop = FALSE])[[measure]],
    numeric(1)))
  if (anyNA(draws))
    stop(sprintf("mask: %s is undefined in %d of %d draws; it cannot be resampled", measure,
                 sum(is.na(draws)), B), call. = FALSE)
  a <- (1 - level) / 2
  data.frame(measure = measure, estimate = est,
             lo = unname(stats::quantile(draws, a)), hi = unname(stats::quantile(draws, 1 - a)),
             B = B, seed = seed, level = level, n_plots = k)
}

# Paired comparison of methods a and b on `measure`: rows hold columns method
# and plot (one row per method and plot). Both methods must cover the declared
# plots and be scored under the same settings (MASK_SETTINGS and, where
# present, variant). Returns list(per_plot (plot, a, b, diff = a - b),
# summary: the pooled values of each method and their difference, the
# percentile interval of the pooled difference from B paired whole-plot
# resamples (the same plots drawn for both methods; seeded; both declared),
# the plots where a is above, below and level with b, and the exact two-sided
# sign-flip p of the mean per-plot difference over all 2^k sign patterns).
mask_paired <- function(rows, a, b, measure, B, seed, plots, level = 0.95) {
  .mask_draws(B, seed)
  ra <- rows[rows$method == a, , drop = FALSE]
  rb <- rows[rows$method == b, , drop = FALSE]
  if (!nrow(ra) || !nrow(rb)) stop("mask: both methods need rows", call. = FALSE)
  both <- rbind(ra, rb); both$method <- NULL
  .mask_one_setting(both, "compared")
  pa <- mask_pool(ra, plots)[[measure]]; pb <- mask_pool(rb, plots)[[measure]]
  if (is.null(pa)) stop("mask: no pooled measure ", measure, call. = FALSE)
  rb <- rb[match(ra$plot, rb$plot), , drop = FALSE]
  d <- ra[[measure]] - rb[[measure]]
  if (anyNA(d)) stop("mask: ", measure, " is undefined on a plot", call. = FALSE)
  k <- length(d)
  if (k > 16L) stop("mask: the exact sign-flip test enumerates at most 16 plots",
                    call. = FALSE)
  signs <- as.matrix(expand.grid(rep(list(c(-1, 1)), k)))
  stat <- abs(as.vector(signs %*% d) / k)
  p <- mean(stat >= abs(mean(d)) - 1e-12)
  draws <- .mask_with_seed(seed, vapply(seq_len(B), function(i) {
    j <- sample.int(k, k, replace = TRUE)
    .mask_pool_sums(ra[j, , drop = FALSE])[[measure]] -
      .mask_pool_sums(rb[j, , drop = FALSE])[[measure]]
  }, numeric(1)))
  if (anyNA(draws))
    stop(sprintf("mask: the difference in %s is undefined in %d of %d draws", measure,
                 sum(is.na(draws)), B), call. = FALSE)
  q <- (1 - level) / 2
  list(per_plot = data.frame(plot = ra$plot, a = ra[[measure]], b = rb[[measure]], diff = d,
                             stringsAsFactors = FALSE),
       summary = data.frame(a = a, b = b, measure = measure, pooled_a = pa, pooled_b = pb,
                            pooled_diff = pa - pb, lo = unname(stats::quantile(draws, q)),
                            hi = unname(stats::quantile(draws, 1 - q)), B = B, seed = seed,
                            mean_plot_diff = mean(d), above = sum(d > 0), below = sum(d < 0),
                            level = sum(d == 0), n_plots = k, p_signflip = p,
                            stringsAsFactors = FALSE))
}
