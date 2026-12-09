# Library of the Hainan Bawangling crown-mask comparison
# (docs/hainan-mask-audit-protocol.md, Amendment 2, is the contract): the
# Hainan side of scoring (the release's labels, the audit's scored and ignored
# trees, the reconciliation with the audit's counts) over the shared scorer
# of mask_score_lib.R, the adapters that carry a plot's points to a method and
# its labels back to the source points, the staging of every method's input,
# the terrain admission test, and the cost measures.
#
# Scoring rules are those of mask_score_lib.R, applied with this study's
# choices: every point of the plot's source file is a row, in source order;
# -1 in gt_tree_id is unlabelled; trees with at least 100 points and no point
# within 1 m of a side of the plot's rectangle are scored, every other tree is
# ignored; no row is excluded; there is one class.
#
# Sourced, not run. No side effects. The caller sources model_bench_lib.R,
# mask_score_lib.R, mask_run_lib.R and hainan_lib.R (hainan_tree_table, hainan_bbox,
# hainan_write_las, the constants) first; newfor_lib.R for sealing; the LAS
# functions need lidR.

## ---- constants -----------------------------------------------------------------------------
HAINAN_IOU_GATE   <- 0.5     # IoU a match needs, at least (iou_match)
HAINAN_COMMISSION <- 0.5     # an unmatched prediction is a false positive above this share
HAINAN_UNLABELLED <- c("drop", "keep")   # the -1 overlap choice; the first is the primary

## ---- partitions ----------------------------------------------------------------------------
# The reference partition of one plot from its gt_tree_id: positive ids kept,
# -1 turned into NA (unlabelled), as point_set_iou reads it. Stops on an empty
# vector, a missing label (NA), any value that is neither -1 nor a positive
# whole number, and a plot without any reference tree.
hainan_reference_partition <- function(ref) {
  if (!length(ref)) stop("hainan: the reference labels no point", call. = FALSE)
  v <- suppressWarnings(as.numeric(ref))
  if (anyNA(v))
    stop("hainan: the reference has missing labels; every point needs -1 or a tree id",
         call. = FALSE)
  ok <- v == -1 | (v > 0 & v == floor(v))
  if (!all(ok))
    stop(sprintf("hainan: %d reference labels are neither -1 nor a positive whole number",
                 sum(!ok)), call. = FALSE)
  if (all(v == -1)) stop("hainan: the reference holds no tree", call. = FALSE)
  out <- as.integer(v)
  out[out == -1L] <- NA_integer_
  out
}

# One method's partition of n points: NA unassigned, every other value a
# positive whole number. Stops on another length or any other value, so that a
# method's own unassigned value (0 or -1) is mapped explicitly by its adapter.
hainan_prediction_partition <- function(pred, n) {
  if (length(pred) != n)
    stop(sprintf("hainan: the prediction labels %d points, the reference %d",
                 length(pred), n), call. = FALSE)
  v <- suppressWarnings(as.numeric(pred))
  bad <- !is.na(v) & !(v > 0 & v == floor(v))
  if (any(bad))
    stop(sprintf(paste("hainan: %d prediction labels are not a positive whole number or NA;",
                       "map the method's unassigned value to NA first"), sum(bad)), call. = FALSE)
  as.integer(v)
}

# A method's labels with its own unassigned value(s) turned into NA.
hainan_unassigned_to_na <- function(label, unassigned = 0L) {
  v <- as.numeric(label)
  v[!is.na(v) & v %in% unassigned] <- NA
  v
}

# The reference trees of one plot under the audit's rules, on the plot's
# rectangle spanned by all its points: data.frame tree_id, n_points,
# touches_edge, scored (hainan_tree_table).
hainan_reference_trees <- function(x, y, ref, edge = HAINAN_EDGE,
                                   min_points = HAINAN_MIN_POINTS) {
  if (length(x) != length(ref) || length(y) != length(ref))
    stop("hainan: coordinates and reference labels differ in length", call. = FALSE)
  r <- hainan_reference_partition(ref)
  hainan_tree_table(x, y, ifelse(is.na(r), -1L, r), bbox = hainan_bbox(x, y), edge = edge,
                    min_points = min_points)
}

## ---- scorer --------------------------------------------------------------------------------
# The study's declared plots, draws and seed for intervals, and instance filter
# (Amendment 2 and its corrections of 8 December 2026).
HAINAN_PLOTS  <- paste0("region_", 1:6)
HAINAN_DRAWS  <- 10000L
HAINAN_SEED   <- 20261208L
HAINAN_FILTER <- list(min_points = 40, min_extent = 1.5)   # primary; none is the sensitivity

# Scores one method's partition of one plot through the shared scorer
# (mask_score_lib.R, mask_score_plot), after the Hainan checks: ref is the
# release's gt_tree_id (-1 unlabelled), pred one positive id or NA per point,
# scored_ids the plot's scored trees (hainan_reference_trees()$tree_id[scored]);
# every other tree of the reference is ignored, no row is excluded and there
# is one class. The instance filter applies when z (the source elevations) and
# min_points or min_extent are given; the scoring stage passes HAINAN_FILTER
# for the primary rows and no filter for the sensitivity. Returns
# mask_score_plot()'s list (row, predictions, trees, per_class, overlap,
# splits).
hainan_score_plot <- function(pred, ref, scored_ids, unlabelled = HAINAN_UNLABELLED,
                              gate = HAINAN_IOU_GATE, share = HAINAN_COMMISSION,
                              z = NULL, min_points = 0, min_extent = 0) {
  unlabelled <- match.arg(unlabelled)
  r <- hainan_reference_partition(ref)
  p <- hainan_prediction_partition(pred, length(r))
  ref_ids <- sort(unique(r[!is.na(r)]))
  s <- suppressWarnings(as.numeric(scored_ids))
  if (!length(s)) stop("hainan: no scored reference tree; nothing could be scored", call. = FALSE)
  if (anyNA(s) || any(s != floor(s)) || anyDuplicated(s))
    stop("hainan: scored ids must be distinct whole numbers", call. = FALSE)
  if (length(setdiff(s, ref_ids)))
    stop("hainan: scored trees absent from the reference: ",
         paste(utils::head(setdiff(s, ref_ids), 5), collapse = ", "), call. = FALSE)
  mask_score_plot(p, ifelse(is.na(r), 0L, r), scored = s, ignored = setdiff(ref_ids, s),
                  excluded = rep(FALSE, length(r)), unlabelled = unlabelled, gate = gate,
                  share = share, z = z, min_points = min_points, min_extent = min_extent)
}

## ---- reconciliation with the audit ---------------------------------------------------------
# The scorer's view of one plot against the audit's record: the point count
# and the numbers of reference, scored and ignored trees against plots.csv
# (n_points, n_trees, n_scored, n_edge_or_lt100), and every tree's id, point
# count and scored flag against trees.csv. score: hainan_score_plot() of the
# plot; audit_plot: its row of plots.csv; audit_trees: its rows of trees.csv.
# Returns data.frame(check, scorer, audit, ok).
hainan_reconcile <- function(score, audit_plot, audit_trees) {
  if (nrow(audit_plot) != 1L) stop("hainan: reconcile needs one audit row of the plot",
                                   call. = FALSE)
  rw <- score$row; tr <- score$trees
  at <- audit_trees[order(audit_trees$tree_id), , drop = FALSE]
  same_trees <- nrow(tr) == nrow(at) && all(tr$tree_id == at$tree_id) &&
    all(tr$n_points == at$n_points) && all(tr$scored == as.logical(at$scored))
  chk <- data.frame(
    check = c("points", "reference trees", "scored trees", "ignored trees",
              "trees, point counts and scored flags"),
    scorer = c(rw$n_points, rw$n_ref_trees, rw$n_scored, rw$n_ignored, nrow(tr)),
    audit = c(audit_plot$n_points, audit_plot$n_trees, audit_plot$n_scored,
              audit_plot$n_edge_or_lt100, nrow(at)),
    stringsAsFactors = FALSE)
  chk$ok <- chk$scorer == chk$audit
  chk$ok[5] <- same_trees
  chk
}

## ---- pooling and comparisons ---------------------------------------------------------------
# The shared pooling and comparisons (mask_score_lib.R) with this study's
# declared plots, draws and seed.
hainan_pool <- function(rows, plots = HAINAN_PLOTS) mask_pool(rows, plots)
hainan_pooled_interval <- function(rows, measure = "F1", B = HAINAN_DRAWS, seed = HAINAN_SEED,
                                   plots = HAINAN_PLOTS, level = 0.95)
  mask_pooled_interval(rows, measure, B = B, seed = seed, plots = plots, level = level)
hainan_paired <- function(rows, a, b, measure = "F1", B = HAINAN_DRAWS, seed = HAINAN_SEED,
                          plots = HAINAN_PLOTS, level = 0.95)
  mask_paired(rows, a, b, measure, B = B, seed = seed, plots = plots, level = level)

## ---- adapters ------------------------------------------------------------------------------
# A method's labels joined back to the source points by row. row: each output
# point's source row (1-based src_index, or a driver's 0-based row with
# base = 0). Returns one label per source point in source order, NA where the
# output holds no row for the point or gives the method's unassigned value;
# attr "n_missing" counts the source points the output lacks. Stops on a row
# that is not a whole number, lies outside 1..n, or appears twice.
hainan_restore_by_row <- function(row, label, n, base = 1L, unassigned = 0L) {
  if (length(row) != length(label)) stop("hainan: rows and labels differ in length",
                                         call. = FALSE)
  v <- suppressWarnings(as.numeric(row)) - base + 1
  if (anyNA(v) || any(v != floor(v))) stop("hainan: output rows must be whole numbers",
                                          call. = FALSE)
  if (any(v < 1 | v > n)) stop("hainan: output rows lie outside the source's 1..", n,
                               call. = FALSE)
  if (anyDuplicated(v)) stop(sprintf("hainan: %d source rows appear more than once",
                                     sum(duplicated(v))), call. = FALSE)
  out <- rep(NA_real_, n)
  out[v] <- hainan_unassigned_to_na(label, unassigned)
  attr(out, "n_missing") <- n - length(v)
  out
}

# A method's labelled output (a data.frame of its points: a LAS's @data, or a
# table read from its export) joined back to the n source points. The join
# uses the output's src_index, which the staged inputs carry and the
# benchmark's exports keep; row_field names the method's own 0-based row
# counter (ff3d_row, sat_row), which must then agree with src_index. Without
# src_index, an output whose X, Y and Z repeat those of `src` (the points the
# method was given) row for row is taken row for row: its source rows are
# src's src_index when src has one (a staged copy that left points out), else
# 1..n. Any other output stops. Returns hainan_restore_by_row()'s labels (NA
# unassigned, attr n_missing).
hainan_restore_output <- function(out, n, label_field, unassigned = 0L, row_field = NULL,
                                  src = NULL) {
  if (!label_field %in% names(out))
    stop("hainan: the output has no label field ", label_field, call. = FALSE)
  if (HAINAN_INDEX_FIELD %in% names(out)) {
    row <- as.numeric(out[[HAINAN_INDEX_FIELD]])
    if (!is.null(row_field)) {
      # The counter numbers the rows the method was given: src's rows when
      # src is given (a staged copy may hold a subset), else 1..n.
      if (!row_field %in% names(out)) stop("hainan: the output has no ", row_field, call. = FALSE)
      given <- if (!is.null(src) && HAINAN_INDEX_FIELD %in% names(src))
        as.numeric(src[[HAINAN_INDEX_FIELD]]) else seq_len(n)
      k <- as.numeric(out[[row_field]]) + 1
      if (anyNA(k) || any(k < 1 | k > length(given) | k != floor(k)) ||
          !isTRUE(all(given[k] == row)))
        stop("hainan: ", row_field, " and ", HAINAN_INDEX_FIELD, " disagree", call. = FALSE)
    }
  } else {
    same <- !is.null(src) && nrow(out) == nrow(src) &&
      identical(as.numeric(out$X), as.numeric(src$X)) &&
      identical(as.numeric(out$Y), as.numeric(src$Y)) &&
      identical(as.numeric(out$Z), as.numeric(src$Z))
    if (!same) stop("hainan: the output carries no ", HAINAN_INDEX_FIELD,
                    " and does not repeat the given points in order", call. = FALSE)
    row <- if (HAINAN_INDEX_FIELD %in% names(src)) as.numeric(src[[HAINAN_INDEX_FIELD]]) else {
      if (nrow(src) != n) stop("hainan: the given points need ", HAINAN_INDEX_FIELD,
                               " when they are not all n source points", call. = FALSE)
      seq_len(n)
    }
  }
  hainan_restore_by_row(row, out[[label_field]], n, base = 1L, unassigned = unassigned)
}

# A method's labels joined back to the source points by coordinates, for an
# output that keeps coordinates but not rows. Each point is keyed by its x, y
# and z on the grid of `scale` m counted from the source minima, so an output
# coordinate within scale / 2 of its source keeps its key. src, out:
# data.frames with x, y, z. Every output point must find a source key. Source
# points sharing a key take the label of that key when all output points there
# agree, and the join stops otherwise. Returns one label per source point in
# source order (NA where no output point has its key, or the label is the
# unassigned value), with attributes n_missing (source points without an
# output point), n_shared (source points whose key holds another source point)
# and n_repeated (output points beyond the first on a key).
hainan_restore_by_xyz <- function(src, out, label, scale, unassigned = 0L) {
  if (nrow(out) != length(label)) stop("hainan: output points and labels differ in length",
                                       call. = FALSE)
  if (!is.numeric(scale) || length(scale) != 1L || !(scale > 0))
    stop("hainan: scale must be one positive number", call. = FALSE)
  o <- c(min(src$x), min(src$y), min(src$z))
  key <- function(d) {
    k <- cbind(round((d$x - o[1]) / scale), round((d$y - o[2]) / scale),
               round((d$z - o[3]) / scale))
    if (any(abs(k) > 2^52)) stop("hainan: coordinates too far apart for this scale",
                                 call. = FALSE)
    paste(k[, 1], k[, 2], k[, 3])
  }
  ks <- key(src); ko <- key(out)
  lab <- hainan_unassigned_to_na(label, unassigned)
  if (!all(ko %in% ks))
    stop(sprintf("hainan: %d output points match no source point at %g m",
                 sum(!ko %in% ks), scale), call. = FALSE)
  byk <- data.table::data.table(k = ko, l = lab)[, list(
    n = .N, l = l[1L], agree = data.table::uniqueN(l) == 1L), by = "k"]
  if (!all(byk$agree))
    stop(sprintf("hainan: %d coordinates carry conflicting labels", sum(!byk$agree)),
         call. = FALSE)
  res <- byk$l[match(ks, byk$k)]
  attr(res, "n_missing") <- sum(!ks %in% byk$k)
  attr(res, "n_shared") <- sum(duplicated(ks) | duplicated(ks, fromLast = TRUE))
  attr(res, "n_repeated") <- sum(byk$n - 1L)
  res
}

# A detector input staged for a method: its points in source order with their
# src_index, keeping only the points flagged in `keep` (all when NULL), with Z
# replaced by `z` (heights above a terrain model) and the class by
# `classification` when given (both one value per input point). The input's
# src_index must be 1..n or an increasing subset of it. Written through
# hainan_write_las and read back: the kept points' count and src_index, X and
# Y unchanged, z within half the coordinate scale and the classes. Returns the
# staged src_index invisibly.
hainan_stage_las <- function(las, path, z = NULL, classification = NULL, keep = NULL) {
  n <- lidR::npoints(las)
  if (!HAINAN_INDEX_FIELD %in% names(las@data))
    stop("hainan: the input carries no ", HAINAN_INDEX_FIELD, call. = FALSE)
  idx <- as.numeric(las@data[[HAINAN_INDEX_FIELD]])
  if (anyNA(idx) || any(idx < 1 | idx != floor(idx)) || (n > 1 && any(diff(idx) <= 0)))
    stop("hainan: the input's ", HAINAN_INDEX_FIELD, " is not 1..n or an increasing subset",
         call. = FALSE)
  if (!is.null(z) && (length(z) != n || anyNA(z)))
    stop("hainan: z needs one value per point", call. = FALSE)
  if (!is.null(classification) && (length(classification) != n || anyNA(classification)))
    stop("hainan: one class per point", call. = FALSE)
  if (is.null(keep)) keep <- rep(TRUE, n)
  if (!is.logical(keep) || length(keep) != n || anyNA(keep) || !any(keep))
    stop("hainan: keep needs one TRUE or FALSE per point and at least one TRUE", call. = FALSE)
  scale <- las@header@PHB[["Z scale factor"]]
  las <- las[which(keep)]
  if (!is.null(z)) {
    zk <- as.numeric(z[keep])
    las@data$Z <- zk
    las <- suppressMessages(lidR::las_reoffset(las, xoffset = las@header@PHB[["X offset"]],
                                               yoffset = las@header@PHB[["Y offset"]],
                                               zoffset = floor(min(zk))))
    las <- lidR::las_quantize(las, by_reference = FALSE)
    las <- lidR::las_update(las)
  }
  if (!is.null(classification))
    las@data$Classification <- as.integer(classification[keep]) + 0L
  # The index is rewritten as an ordinary vector: rlas 1.9.2 writes compact
  # sequences wrongly as extra attributes.
  las@data[[HAINAN_INDEX_FIELD]] <- as.integer(las@data[[HAINAN_INDEX_FIELD]]) + 0L
  hainan_write_las(las, path)
  b <- .hainan_read_input(path)
  if (lidR::npoints(b) != sum(keep)) stop("hainan: the staged copy lost points", call. = FALSE)
  if (!identical(as.numeric(b@data[[HAINAN_INDEX_FIELD]]), idx[keep]))
    stop("hainan: the staged copy's ", HAINAN_INDEX_FIELD, " differs", call. = FALSE)
  if (!identical(b@data$X, las@data$X) || !identical(b@data$Y, las@data$Y))
    stop("hainan: the staged copy moved x or y", call. = FALSE)
  want <- if (is.null(z)) las@data$Z else as.numeric(z[keep])
  if (max(abs(b@data$Z - want)) > scale / 2 + 1e-9)
    stop("hainan: the staged copy moved z by more than half the scale", call. = FALSE)
  if (!is.null(classification) &&
      !identical(as.integer(b@data$Classification), as.integer(classification[keep])))
    stop("hainan: the staged copy changed classes", call. = FALSE)
  invisible(idx[keep])
}

## ---- costs (measured from coordinates only) ------------------------------------------------
# The number of occupied voxels of size `size` (one number, or x, y and z sizes)
# counted from the minima: the points a grid-sampling model keeps.
hainan_voxel_count <- function(x, y, z, size) {
  s <- rep_len(size, 3L)
  if (!length(x)) return(0L)
  k <- data.table::data.table(i = floor((x - min(x)) / s[1]), j = floor((y - min(y)) / s[2]),
                              k = floor((z - min(z)) / s[3]))
  nrow(unique(k))
}

# The load of a sliding-cylinder model (ForestFormer3D's and ForestMamba's test
# route: cylinders of `radius` m centred on a grid of `step` m from the minima
# over the rectangle), from the occupied voxels of `size` m: list(centres
# (number of cylinder centres), total (voxels summed over all cylinders), max
# (voxels in the fullest cylinder)). Voxel centres are counted on 1 m cells.
hainan_cylinder_load <- function(x, y, z, size = 0.2, radius = 16, step = 4) {
  v <- unique(data.table::data.table(i = floor((x - min(x)) / size),
                                     j = floor((y - min(y)) / size),
                                     k = floor((z - min(z)) / size)))
  cx <- floor((v$i + 0.5) * size); cy <- floor((v$j + 0.5) * size)
  cells <- data.table::data.table(cx = cx, cy = cy)[, list(n = .N), by = c("cx", "cy")]
  gx <- seq(0, max(x) - min(x), by = step); gy <- seq(0, max(y) - min(y), by = step)
  g <- expand.grid(gx = gx, gy = gy)
  load <- vapply(seq_len(nrow(g)), function(i)
    sum(cells$n[(cells$cx + 0.5 - g$gx[i])^2 + (cells$cy + 0.5 - g$gy[i])^2 <= radius^2]),
    numeric(1))
  list(centres = nrow(g), total = sum(load), max = max(load))
}

# TreeisoNet's mask blocks: XY tiles of `tile` m from the minima, list(tiles
# (occupied tiles), over_cap (tiles whose z range exceeds `cap` m, the
# block's height at its native voxel size)).
hainan_block_tiles <- function(x, y, z, tile = 12.8, cap = 25.6) {
  t <- data.table::data.table(i = floor((x - min(x)) / tile), j = floor((y - min(y)) / tile),
                              z = z)[, list(span = max(z) - min(z)), by = c("i", "j")]
  list(tiles = nrow(t), over_cap = sum(t$span > cap))
}

## ---- the sealed detector inputs ------------------------------------------------------------
# The audit's sealed detector-input root, checked before anything reads it:
# the manifest's own SHA-256 against the audit's record (`manifest_sha256`),
# then every listed file's size and SHA-256, and no file outside the list.
# Returns the manifest; stops on any difference.
HAINAN_INPUTS_MANIFEST_SHA256 <- "0b42afcf1ec3ed0d58a084c1ac37983c8be1ddd808aee751574fa60179728845"
hainan_check_seal <- function(root, manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256) {
  mf <- file.path(root, "freeze_manifest.csv")
  if (!file.exists(mf)) stop("hainan: no sealed root at ", root, call. = FALSE)
  if (!identical(frozen_sha256(mf), manifest_sha256))
    stop("hainan: the manifest of ", root, " is not the audit's", call. = FALSE)
  m <- utils::read.csv(mf, stringsAsFactors = FALSE)
  p <- file.path(root, m$file)
  ok <- file.exists(p) & file.size(p) == m$bytes &
    vapply(p, frozen_sha256, character(1), USE.NAMES = FALSE) == m$sha256
  if (!all(ok)) stop("hainan: sealed files differ: ", paste(m$file[!ok], collapse = ", "),
                     call. = FALSE)
  extra <- setdiff(list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE),
                   c(m$file, "freeze_manifest.csv"))
  if (length(extra)) stop("hainan: files outside the seal: ", paste(extra, collapse = ", "),
                          call. = FALSE)
  m
}

## ---- methods: what each is given and how its labels come back ----------------------------
# One row per run of Amendment 2: the input it is given (a copy of the
# detector input, or a height copy made after the terrain test), the staged
# file's name, and its route back: the label field of its output, the
# method's unassigned value, and the method's own 0-based row counter (NA when
# the output keeps src_index only).
HAINAN_ROUTES <- data.frame(
  method = c("segmentanytree", "forestformer3d", "forestformer3d_heights", "forestmamba",
             "treeisonet", "treeiso", "li2012", "ams3d", "ptrees"),
  input = c("detector", "detector", "height", "height", "height", "height", "height", "height",
            "height"),
  staged = c("geometry.las", "cloud.laz", "height.laz", "height.laz", "height.laz", "height.laz",
             "height.laz", "height.laz", "height.laz"),
  label = c("pred_instance", "PointSourceID", "PointSourceID", "PointSourceID", "tree_pred",
            "treeiso", "treeID", "crown_id", "treeID"),
  unassigned = 0L,
  row_field = c("sat_row", "ff3d_row", "ff3d_row", "ff3d_row", NA, NA, NA, NA, NA),
  output = c("predictions.laz", "scene.laz", "scene.laz", "scene.laz", "aligned.laz",
             "output.laz", "output.laz", "output.laz", "output.laz"),
  route = c("row-exact export of the FGI-EMIT development pilot onto the staged LAS rows",
            "the arm's whole-scene export onto the input rows",
            "the arm's whole-scene export onto the height copy's rows",
            "the arm's whole-scene export onto the height copy's rows",
            "the arm's aligned mask LAZ: every input row with tree_pred",
            "the runner's non-ground rows with treeiso",
            "lidR segment_trees on the height copy, written by write_instances_laz",
            "crownsegmentr on the height copy, written by write_instances_laz",
            "lidRplugins ptrees on the height copy, written by write_instances_laz"),
  stringsAsFactors = FALSE)

# A method's output read back to one label per source point (n of them), in
# source order. given: the points the method was given (a data.frame with X,
# Y, Z and src_index, e.g. the staged file's @data), used for its row counter
# and when the output lacks src_index. Returns hainan_restore_output()'s
# labels with attributes n_missing and route.
hainan_read_route <- function(method, path, n, given = NULL) {
  r <- HAINAN_ROUTES[HAINAN_ROUTES$method == method, , drop = FALSE]
  if (nrow(r) != 1L) stop("hainan: no route for ", method, call. = FALSE)
  out <- .hainan_read_input(path)@data
  lab <- hainan_restore_output(out, n, r$label, unassigned = r$unassigned,
                               row_field = if (is.na(r$row_field)) NULL else r$row_field,
                               src = given)
  attr(lab, "route") <- r$route
  lab
}

# Stages the inputs of the runs that need no terrain (SegmentAnyTree and
# ForestFormer3D) from the sealed detector inputs, once, and seals them:
# OUT/forestformer3d/<plot>/cloud.laz, a byte copy of the detector input, as
# the arm stages a copy of its clip; OUT/segmentanytree/<plot>/geometry.las,
# the same points written uncompressed, as the row-exact export was given its
# input; each with input.json. Every staged file is read back (points,
# src_index 1..n, X, Y and Z identical to the detector input's). OUT must not
# exist; before each plot `min_gb` GB of memory must be available. Returns one
# row per plot and method: plot, method, file, points, bytes, sha256,
# source_sha256.
hainan_stage_detector <- function(inputs, out, plots,
                                  manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256, min_gb = 0) {
  if (file.exists(out)) stop("hainan: ", out, " exists; a staged root is written once",
                             call. = FALSE)
  seal <- hainan_check_seal(inputs, manifest_sha256)
  dir.create(out, recursive = TRUE)
  rows <- list()
  for (p in plots) {
    hainan_require_memory(min_gb)
    src <- file.path(inputs, p, "cloud.laz")
    src_sha <- seal$sha256[seal$file == file.path(p, "cloud.laz")]
    if (length(src_sha) != 1L) stop("hainan: the seal lists no ", p, "/cloud.laz", call. = FALSE)
    a <- .hainan_read_input(src)
    n <- lidR::npoints(a)
    if (!identical(as.numeric(a@data[[HAINAN_INDEX_FIELD]]), as.numeric(seq_len(n))))
      stop("hainan: ", p, ": the detector input's src_index is not 1..n", call. = FALSE)
    for (m in c("forestformer3d", "segmentanytree")) {
      d <- file.path(out, m, p); dir.create(d, recursive = TRUE)
      f <- file.path(d, HAINAN_ROUTES$staged[HAINAN_ROUTES$method == m])
      if (m == "forestformer3d") {
        if (!file.copy(src, f)) stop("hainan: cannot copy ", src, call. = FALSE)
        if (!identical(frozen_sha256(f), src_sha)) stop("hainan: the copy of ", p, " differs",
                                                        call. = FALSE)
      } else {
        a@data[[HAINAN_INDEX_FIELD]] <- as.integer(a@data[[HAINAN_INDEX_FIELD]]) + 0L
        hainan_write_las(a, f)
      }
      b <- .hainan_read_input(f)
      if (lidR::npoints(b) != n ||
          !identical(as.numeric(b@data[[HAINAN_INDEX_FIELD]]), as.numeric(seq_len(n))) ||
          !identical(b@data$X, a@data$X) || !identical(b@data$Y, a@data$Y) ||
          !identical(b@data$Z, a@data$Z))
        stop("hainan: ", m, "/", p, ": the staged file does not read back as its source",
             call. = FALSE)
      rm(b)
      sha <- frozen_sha256(f)
      jsonlite::write_json(list(plot = p, method = m, file = basename(f), points = n,
        source = file.path(p, "cloud.laz"), source_sha256 = src_sha,
        route = HAINAN_ROUTES$route[HAINAN_ROUTES$method == m],
        fields = names(a@data)), file.path(d, "input.json"), auto_unbox = TRUE, pretty = TRUE)
      rows[[length(rows) + 1L]] <- data.frame(plot = p, method = m, file = basename(f),
        points = n, bytes = file.size(f), sha256 = sha, source_sha256 = src_sha,
        stringsAsFactors = FALSE)
    }
    rm(a); gc(verbose = FALSE)
  }
  newfor_seal(out)
  do.call(rbind, rows)
}

# A height copy (Amendment 2, item 4): the detector input with Z replaced by
# the height above the terrain, class 2 for ground and 1 otherwise, and only
# the points from -1 m up to 80 m, as the frozen clips' normalised copy keeps.
# Returns the kept src_index invisibly (hainan_stage_las).
hainan_height_copy <- function(las, hag, ground, path, keep_range = HAINAN_TERRAIN$keep) {
  if (length(hag) != lidR::npoints(las) || length(ground) != lidR::npoints(las))
    stop("hainan: heights and ground flags need one value per point", call. = FALSE)
  hainan_stage_las(las, path, z = hag, classification = ifelse(ground, 2L, 1L),
                   keep = hag >= keep_range[1] & hag < keep_range[2])
}

## ---- the terrain admission test (Amendment 2, item 3) --------------------------------------
HAINAN_TERRAIN <- list(
  first = "declared",             # the ground run the heights come from
  below = -0.5, below_max = 0.01, # at most this share of points lies below this height
  cover_min = 0.5,                # occupied 5 m cells holding a ground point, at least
  canopy_q = 0.99, canopy = c(10, 60),  # m: this quantile of heights lies in this range
  # Criterion 5 (correction of 8 December 2026), fixed on synthetic terrain:
  # at least label_share of the scored trees' lowest labelled points lie
  # within label_window m of the terrain, and their median within label_median.
  label_window = c(-0.5, 1), label_share = 0.8, label_median = c(-0.25, 0.5),
  keep = c(-1, 80))               # m: heights a height copy keeps, as the frozen clips do
# Criterion 3 (stability against a second ground run) was dropped by the
# correction of 8 December 2026: no second run passed correct synthetic
# terrain at 11 and 31 degrees and rejected terrain resting on understorey.
# Its statistic and its 1 m threshold remain for that evidence only.
HAINAN_STABILITY_Q <- 0.95
HAINAN_STABILITY_TESTED <- 1

# Ground runs: a lidR ground algorithm and its arguments. "declared" is the
# test's first run (Amendment 2, item 3); the others are the candidates for
# its second run that were evaluated on synthetic terrain.
HAINAN_GROUND_RUNS <- list(
  declared       = list(algorithm = "csf", args = list(sloop_smooth = TRUE)),
  csf_1m         = list(algorithm = "csf", args = list(sloop_smooth = TRUE, cloth_resolution = 1)),
  csf_no_slope   = list(algorithm = "csf", args = list(sloop_smooth = FALSE)),
  csf_rigid2     = list(algorithm = "csf", args = list(sloop_smooth = TRUE, rigidness = 2L)),
  csf_rigid3     = list(algorithm = "csf", args = list(sloop_smooth = TRUE, rigidness = 3L)),
  csf_threshold1 = list(algorithm = "csf", args = list(sloop_smooth = TRUE, class_threshold = 1)),
  mcc            = list(algorithm = "mcc", args = list(s = 1.5, t = 0.3)))

# The lidR algorithm object of a ground run of HAINAN_GROUND_RUNS.
hainan_ground_algorithm <- function(run) {
  r <- HAINAN_GROUND_RUNS[[run]]
  if (is.null(r)) stop("hainan: no ground run ", run, call. = FALSE)
  do.call(getExportedValue("lidR", r$algorithm), r$args)
}

# Ground by one run of HAINAN_GROUND_RUNS (the declared one by default): every
# point used (the files hold no return numbers), one lidR thread. Returns one
# logical per point.
hainan_ground <- function(las, run = HAINAN_TERRAIN$first) {
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  las@data$Classification <- rep(0L, lidR::npoints(las))
  g <- suppressMessages(lidR::classify_ground(las, hainan_ground_algorithm(run),
                                              last_returns = FALSE))
  g@data$Classification == 2L
}

# Heights above a triangulation of the ground points (normalize_height with
# tin(), as the frozen clips), in the input's row order, on one lidR thread.
# If lidR refuses the coordinate scale, the heights are computed on a copy
# rounded to `grid` m and the largest move is returned. Warnings are kept.
# Returns list(hag, max_move_m, warnings), or NULL with fewer than 3 ground
# points.
hainan_heights <- function(las, ground, grid = 0.001) {
  if (sum(ground) < 3L) return(NULL)
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  warn <- character()
  keep <- function(expr) withCallingHandlers(expr, warning = function(w) {
    warn <<- c(warn, conditionMessage(w)); invokeRestart("muffleWarning")
  })
  las@data$Classification <- ifelse(ground, 2L, 1L)
  z0 <- las@data$Z; move <- 0
  nl <- tryCatch(keep(lidR::normalize_height(las, lidR::tin())), error = function(e) e)
  if (inherits(nl, "error")) {
    if (!grepl("converted to integer", conditionMessage(nl))) stop(nl)
    x0 <- las@data$X; y0 <- las@data$Y
    las <- suppressMessages(lidR::las_rescale(las, xscale = grid, yscale = grid, zscale = grid))
    move <- sqrt(max((las@data$X - x0)^2 + (las@data$Y - y0)^2 + (las@data$Z - z0)^2))
    nl <- keep(lidR::normalize_height(las, lidR::tin()))
  }
  list(hag = nl@data$Z, max_move_m = move, warnings = unique(warn))
}

# The criteria of one plot (Amendment 2, item 3, as corrected on 8 December
# 2026) from coordinates, the ground flags and the heights of the declared
# run; no label is read. Criterion 1, coverage: at least cover_min of the
# occupied 5 m cells hold a ground point and every occupied cell has one in
# its 3 by 3 neighbourhood; criterion 2: at most below_max of the points lie
# more than 0.5 m below the terrain; criterion 4: the canopy_q quantile of
# heights lies in the canopy range. With hag_alt, the heights over another
# run, the distance between the two terrains is reported as description; it
# decides nothing. Returns one row: the measured values, a flag per criterion
# and geometric_ok (criteria 1, 2 and 4); criterion 5 needs the labels and is
# added by hainan_terrain_plot.
hainan_terrain_criteria <- function(x, y, ground, hag, hag_alt = NULL, bbox = hainan_bbox(x, y),
                                    cell = HAINAN_CELL, rules = HAINAN_TERRAIN) {
  n <- length(x)
  if (length(y) != n || length(ground) != n || length(hag) != n ||
      (!is.null(hag_alt) && length(hag_alt) != n))
    stop("hainan: the terrain criteria need one value per point", call. = FALSE)
  k <- hainan_cells(x, y, bbox, cell)
  cells <- data.table::data.table(ix = k$ix, iy = k$iy, g = ground)[, list(g = any(g)),
                                                                     by = c("ix", "iy")]
  gkey <- paste(cells$ix[cells$g], cells$iy[cells$g])
  near <- vapply(seq_len(nrow(cells)), function(i)
    any(paste(cells$ix[i] + rep(-1:1, 3), cells$iy[i] + rep(-1:1, each = 3)) %in% gkey),
    logical(1))
  stab <- if (is.null(hag_alt)) NA_real_ else
    unname(stats::quantile(abs(hag_alt - hag), HAINAN_STABILITY_Q))
  can <- unname(stats::quantile(hag, rules$canopy_q))
  out <- data.frame(points = n, ground_points = sum(ground), cells = nrow(cells),
                    cells_with_ground = sum(cells$g), cover_share = mean(cells$g),
                    cells_without_near_ground = sum(!near),
                    below_share = mean(hag < rules$below), stability_m = stab,
                    canopy_m = can)
  out$c1_coverage <- out$cover_share >= rules$cover_min && all(near)
  out$c2_below <- out$below_share <= rules$below_max
  out$c4_canopy <- can >= rules$canopy[1] && can <= rules$canopy[2]
  out$geometric_ok <- out$c1_coverage && out$c2_below && out$c4_canopy
  out
}

# The terrain test of one plot: ground by the declared run, heights over it,
# criteria 1, 2 and 4, and criterion 5 from the reference labels (gt_tree_id)
# and the plot's scored trees. Without labels criterion 5 is missing and the
# plot is not usable. Fewer than three ground points leave the plot unusable.
# Returns list(criteria (with c5_labels and usable), ground, hag, lowest (the
# scored trees' lowest-point heights), max_move_m, warnings).
hainan_terrain_plot <- function(las, labels = NULL, scored = NULL, rules = HAINAN_TERRAIN) {
  g1 <- hainan_ground(las, rules$first)
  h1 <- hainan_heights(las, g1)
  x <- las@data$X; y <- las@data$Y
  none <- data.frame(label_trees = NA_integer_, label_within = NA_real_, label_median = NA_real_,
                     c5_labels = NA)
  if (is.null(h1)) {
    crit <- hainan_terrain_criteria(x, y, g1, rep(0, length(x)), rules = rules)
    crit$geometric_ok <- FALSE
    crit <- cbind(crit, none); crit$usable <- FALSE
    return(list(criteria = crit, ground = g1, hag = NULL, lowest = NULL, max_move_m = NA_real_,
                warnings = "fewer than three ground points"))
  }
  crit <- hainan_terrain_criteria(x, y, g1, h1$hag, rules = rules)
  lowest <- NULL; lab <- none
  if (!is.null(labels) && length(scored)) {
    lowest <- hainan_lowest_heights(las@data$Z, h1$hag, labels, scored)
    lab <- hainan_label_check(lowest, rules)
  }
  crit <- cbind(crit, lab)
  crit$usable <- crit$geometric_ok && isTRUE(crit$c5_labels)
  list(criteria = crit, ground = g1, hag = h1$hag, lowest = lowest,
       max_move_m = h1$max_move_m, warnings = h1$warnings)
}

# Criterion 5 (correction of 8 December 2026): for each scored tree, the
# height above the declared terrain of its lowest labelled point (the point of
# the tree with the lowest z), the terrain interpolated beneath that point.
# It reads the reference labels to decide admission only; nothing from the
# labels enters any method's input. hag: heights over the declared terrain,
# one per point; labels: gt_tree_id (-1 unlabelled); scored: the scored
# trees. Returns data.frame(tree_id, height).
hainan_lowest_heights <- function(z, hag, labels, scored) {
  if (length(hag) != length(z) || length(labels) != length(z))
    stop("hainan: heights and labels need one value per point", call. = FALSE)
  k <- !is.na(labels) & labels %in% scored
  d <- data.table::data.table(t = labels[k], z = z[k], h = hag[k])
  data.table::setorderv(d, c("t", "z"))
  d <- d[, list(height = h[1L]), by = "t"]
  out <- data.frame(tree_id = d$t, height = d$height)
  if (length(setdiff(scored, out$tree_id)))
    stop("hainan: a scored tree has no labelled point", call. = FALSE)
  out
}

# The decision of criterion 5 on one plot: at least label_share of the scored
# trees have heights within label_window, and the median lies within
# label_median. Returns one row.
hainan_label_check <- function(heights, rules = HAINAN_TERRAIN) {
  h <- heights$height
  within <- mean(h >= rules$label_window[1] & h <= rules$label_window[2])
  med <- stats::median(h)
  data.frame(label_trees = length(h), label_within = within, label_median = med,
             c5_labels = within >= rules$label_share && med >= rules$label_median[1] &&
               med <= rules$label_median[2])
}

# The decision over plots (item 3 and decision 4): the six methods run only
# when every plot's terrain is usable and all `n_plots` plots were tested.
hainan_terrain_decision <- function(criteria, n_plots = 6L)
  nrow(criteria) == n_plots && all(criteria$usable)

## ---- memory ----------------------------------------------------------------------------------
# Memory available now (GB, from /proc/meminfo), and a stop below `min_gb`.
hainan_mem_available_gb <- function() mask_mem_available_gb()
hainan_require_memory <- function(min_gb) mask_require_memory(min_gb)

## ---- synthetic terrain (evidence for the terrain test; never a plot of the release) --------
# A synthetic plot of side x side m. The terrain is `surface` (a function of
# x and y in metres from the corner) or, by default, a plane rising `slope` m
# per m with undulations of 1.5 and 1 m. A closed canopy of trees 15 to 30 m
# tall stands on a jittered 8 m grid over an understorey layer `understorey`
# m above the ground (density 0 for none). With stem_from a number, each tree
# also has a stem of 40 points of 0.15 m radius from that height above the
# ground up to half its height (0: stems reaching the ground). With gap_share
# NA, ground returns lie everywhere beneath. Otherwise ground returns lie only
# in gaps (circles of 3 to 6 m radius covering about gap_share of the area),
# where neither understorey nor crowns nor stems stand. Densities are points
# per m2 of crowns, understorey and ground (0 for none). Returns list(las (a
# detector input as the audit writes it), terrain (the true terrain under
# every point), is_ground, labels (the tree of every crown and stem point,
# -1 for ground and understorey), gap_share).
hainan_synthetic_plot <- function(slope, gap_share = NA, side = 100, crown_density = 30,
                                  understorey_density = 10, ground_density = 3, seed = 1,
                                  surface = NULL, understorey = c(1, 3), stem_from = NA) {
  set.seed(seed)
  if (is.null(surface)) surface <- function(x, y) 400 + slope * x + 1.5 * sin(2 * pi * y / 40) +
    1.0 * sin(2 * pi * x / 25)
  in_gap <- function(x, y) rep(FALSE, length(x))
  share <- 0
  if (!is.na(gap_share)) {
    g <- expand.grid(x = seq(0.5, side - 0.5, 1), y = seq(0.5, side - 0.5, 1))
    cov <- rep(FALSE, nrow(g)); gc_ <- data.frame(x = numeric(), y = numeric(), r = numeric())
    while (mean(cov) < gap_share) {
      c1 <- data.frame(x = runif(1, 0, side), y = runif(1, 0, side), r = runif(1, 3, 6))
      gc_ <- rbind(gc_, c1)
      cov <- cov | (g$x - c1$x)^2 + (g$y - c1$y)^2 <= c1$r^2
    }
    share <- mean(cov)
    in_gap <- function(x, y) {
      hit <- rep(FALSE, length(x))
      for (i in seq_len(nrow(gc_))) hit <- hit | (x - gc_$x[i])^2 + (y - gc_$y[i])^2 <= gc_$r[i]^2
      hit
    }
  }
  area <- side^2
  # Ground returns.
  ng <- round(ground_density * area)
  gx <- runif(ng, 0, side); gy <- runif(ng, 0, side)
  if (!is.na(gap_share)) { k <- in_gap(gx, gy); gx <- gx[k]; gy <- gy[k] }
  # Understorey, outside the gaps.
  nu <- round(understorey_density * area)
  ux <- runif(nu, 0, side); uy <- runif(nu, 0, side)
  k <- !in_gap(ux, uy); ux <- ux[k]; uy <- uy[k]
  # Crowns: cones from half their height to the top; stems below them.
  tg <- expand.grid(cx = seq(4, side - 4, 8), cy = seq(4, side - 4, 8))
  tg$cx <- tg$cx + runif(nrow(tg), -2, 2); tg$cy <- tg$cy + runif(nrow(tg), -2, 2)
  tg$h <- runif(nrow(tg), 15, 30)
  per <- round(crown_density * area / nrow(tg))
  cr <- do.call(rbind, lapply(seq_len(nrow(tg)), function(i) {
    h <- runif(per, 0.5, 1) * tg$h[i]
    r <- sqrt(runif(per)) * 0.25 * tg$h[i] * (tg$h[i] - h) / (0.5 * tg$h[i])
    a <- runif(per, 0, 2 * pi)
    out <- data.frame(x = tg$cx[i] + r * cos(a), y = tg$cy[i] + r * sin(a), h = h, tree = i)
    if (!is.na(stem_from) && stem_from < 0.5 * tg$h[i]) {
      a <- runif(40, 0, 2 * pi)
      out <- rbind(out, data.frame(x = tg$cx[i] + 0.15 * cos(a), y = tg$cy[i] + 0.15 * sin(a),
                                   h = runif(40, stem_from, 0.5 * tg$h[i]), tree = i))
    }
    out
  }))
  cr <- cr[cr$x >= 0 & cr$x <= side & cr$y >= 0 & cr$y <= side & !in_gap(cr$x, cr$y), ]
  x <- c(gx, ux, cr$x); y <- c(gy, uy, cr$y)
  h <- c(rnorm(length(gx), 0, 0.03), runif(length(ux), understorey[1], understorey[2]), cr$h)
  terrain <- surface(x, y)
  d <- data.frame(x = 310000 + x, y = 2110000 + y, z = terrain + h)
  list(las = hainan_input_las(d)$las, terrain = terrain,
       is_ground = seq_along(x) <= length(gx),
       labels = c(rep(-1L, length(gx) + length(ux)), as.integer(cr$tree)), gap_share = share)
}

# One candidate second run against the first on a synthetic plot: the 95th
# percentile distance between the two terrains (criterion 3's statistic), each
# terrain's distance from the truth (median and 95th percentile), and the
# outcome of the four criteria with that candidate as the second run, criterion
# 3 at the 1 m it was declared with (the evidence for dropping it).
# first: list(ground, hag) of the first run. Returns one row.
hainan_terrain_candidate <- function(syn, first, run, rules = HAINAN_TERRAIN) {
  las <- syn$las
  g2 <- hainan_ground(las, run)
  h2 <- hainan_heights(las, g2)
  t1 <- las@data$Z - first$hag
  if (is.null(h2)) {
    t2 <- rep(NA_real_, length(t1)); hag2 <- rep(Inf, length(t1))
  } else { t2 <- las@data$Z - h2$hag; hag2 <- h2$hag }
  cr <- hainan_terrain_criteria(las@data$X, las@data$Y, first$ground, first$hag, hag2,
                                rules = rules)
  cr$c3_stability <- isTRUE(cr$stability_m <= HAINAN_STABILITY_TESTED)
  cr$usable <- cr$geometric_ok && cr$c3_stability
  q <- function(v, p) unname(stats::quantile(abs(v), p, na.rm = TRUE))
  data.frame(run = run, ground_share = mean(g2), true_ground_found = mean(g2[syn$is_ground]),
             other_as_ground = mean(g2[!syn$is_ground]),
             between_p95 = q(t2 - t1, 0.95),
             first_truth_median = q(t1 - syn$terrain, 0.5),
             first_truth_p95 = q(t1 - syn$terrain, 0.95),
             second_truth_median = q(t2 - syn$terrain, 0.5),
             second_truth_p95 = q(t2 - syn$terrain, 0.95),
             c1 = cr$c1_coverage, c2 = cr$c2_below, c3 = cr$c3_stability, c4 = cr$c4_canopy,
             usable = cr$usable, stringsAsFactors = FALSE)
}

## ---- the raw labels -------------------------------------------------------------------------
# One verified v2 plot's source rows: x, y, z, gt_tree_id and pred_tree_id in
# source order (hainan_read_ply; the bundled predictions are read only to be
# scored as their own row).
hainan_raw_plot <- function(raw_v2, plot) {
  f <- file.path(raw_v2, paste0(plot, "_GT_Pred_RGB.ply"))
  if (!file.exists(f)) stop("hainan: no raw file for ", plot, call. = FALSE)
  hainan_read_ply(f, fields = c("x", "y", "z", HAINAN_REF_FIELD, HAINAN_PRED_FIELD))
}

# The raw v2 files of `plots` against the pinned list (data.frame filename,
# sha256, e.g. hainan_release_files()): stops on a missing or changed file.
hainan_check_raw <- function(raw_v2, plots, pinned) {
  f <- paste0(plots, "_GT_Pred_RGB.ply")
  want <- pinned$sha256[match(f, pinned$filename)]
  got <- vapply(file.path(raw_v2, f), frozen_sha256, character(1), USE.NAMES = FALSE)
  bad <- is.na(want) | is.na(got) | got != want
  if (any(bad)) stop("hainan: raw files differ from the pinned list: ",
                     paste(f[bad], collapse = ", "), call. = FALSE)
  invisible(TRUE)
}

# A detector input and its raw file describe the same rows in the same order:
# the input's src_index is 1..n and its coordinates lie within half the scale
# of the raw ones. Stops otherwise.
hainan_check_alignment <- function(raw, las, scale = HAINAN_XYZ_SCALE) {
  n <- nrow(raw)
  if (lidR::npoints(las) != n) stop("hainan: the input and the raw file differ in rows",
                                    call. = FALSE)
  if (!identical(as.numeric(las@data[[HAINAN_INDEX_FIELD]]), as.numeric(seq_len(n))))
    stop("hainan: the input's src_index is not 1..n", call. = FALSE)
  err <- max(abs(las@data$X - raw$x), abs(las@data$Y - raw$y), abs(las@data$Z - raw$z))
  if (err > scale / 2 + 1e-9)
    stop(sprintf("hainan: the input lies %.6f m from its raw rows", err), call. = FALSE)
  invisible(err)
}

# A plot's scored trees under the audit's rules, checked against the audit's
# trees.csv (every tree's id, point count and scored flag).
hainan_scored_from_audit <- function(raw, audit_trees, plot) {
  tt <- hainan_reference_trees(raw$x, raw$y, raw[[HAINAN_REF_FIELD]])
  at <- audit_trees[audit_trees$plot == plot, , drop = FALSE]
  at <- at[order(at$tree_id), , drop = FALSE]
  if (nrow(tt) != nrow(at) || any(tt$tree_id != at$tree_id) || any(tt$n_points != at$n_points) ||
      any(tt$scored != as.logical(at$scored)))
    stop("hainan: ", plot, ": the reference trees do not reconcile with the audit",
         call. = FALSE)
  tt$tree_id[tt$scored]
}

## ---- the terrain and height-copy stages -------------------------------------------------------
# Writes the terrain test (Amendment 2, item 3, as corrected) once into `out`:
# criteria.csv (one row per plot), lowest_heights.csv (each scored tree's
# lowest labelled point's height; the labels serve admission only) and
# decision.json. The sealed inputs are checked first; before each plot
# `min_gb` GB of memory must be available. Stops if `out` exists: the outcome
# cannot be revisited. Returns the decision list.
hainan_stage_terrain <- function(inputs, raw_v2, audit, out, plots, pinned, min_gb = 10,
                                 manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256) {
  if (file.exists(out)) stop("hainan: ", out, " exists; the terrain test runs once",
                             call. = FALSE)
  hainan_check_seal(inputs, manifest_sha256)
  hainan_check_raw(raw_v2, plots, pinned)
  trees <- utils::read.csv(file.path(audit, "trees.csv"), stringsAsFactors = FALSE)
  dir.create(out, recursive = TRUE)
  crit <- list(); low <- list()
  for (p in plots) {
    hainan_require_memory(min_gb)
    raw <- hainan_raw_plot(raw_v2, p)
    las <- .hainan_read_input(file.path(inputs, p, "cloud.laz"))
    hainan_check_alignment(raw, las)
    scored <- hainan_scored_from_audit(raw, trees, p)
    r <- hainan_terrain_plot(las, raw[[HAINAN_REF_FIELD]], scored)
    crit[[p]] <- cbind(data.frame(plot = p, stringsAsFactors = FALSE), r$criteria,
                       max_move_m = r$max_move_m,
                       warnings = paste(r$warnings, collapse = " | "))
    if (!is.null(r$lowest)) low[[p]] <- cbind(plot = p, r$lowest)
    rm(raw, las, r); gc(verbose = FALSE)
  }
  cr <- do.call(rbind, crit)
  utils::write.csv(cr, file.path(out, "criteria.csv"), row.names = FALSE)
  if (length(low)) utils::write.csv(do.call(rbind, low), file.path(out, "lowest_heights.csv"),
                                    row.names = FALSE)
  dec <- list(admitted = hainan_terrain_decision(cr, length(plots)), plots = plots,
              usable = stats::setNames(as.list(cr$usable), cr$plot),
              rules = HAINAN_TERRAIN[setdiff(names(HAINAN_TERRAIN), "first")],
              ground_run = HAINAN_GROUND_RUNS[[HAINAN_TERRAIN$first]],
              finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE))
  jsonlite::write_json(dec, file.path(out, "decision.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA)
  dec
}

# Writes the height copies once into `out` (one height.laz per plot, with
# input.json) and seals them, only when the terrain decision in `terrain`
# admitted every plot; otherwise the six methods are recorded as "terrain
# source not established" and nothing is written. Each plot's ground and
# heights are computed again by the declared run and must give the recorded
# criteria. Returns the staging table, or NULL when not admitted.
hainan_stage_heights <- function(inputs, terrain, out, plots, min_gb = 10,
                                 manifest_sha256 = HAINAN_INPUTS_MANIFEST_SHA256) {
  dec <- jsonlite::read_json(file.path(terrain, "decision.json"))
  if (!isTRUE(dec$admitted)) {
    message("hainan: terrain source not established; no height copy is written")
    return(invisible(NULL))
  }
  if (file.exists(out)) stop("hainan: ", out, " exists; height copies are written once",
                             call. = FALSE)
  hainan_check_seal(inputs, manifest_sha256)
  rec <- utils::read.csv(file.path(terrain, "criteria.csv"), stringsAsFactors = FALSE)
  dir.create(out, recursive = TRUE)
  rows <- list()
  for (p in plots) {
    hainan_require_memory(min_gb)
    las <- .hainan_read_input(file.path(inputs, p, "cloud.laz"))
    g <- hainan_ground(las); h <- hainan_heights(las, g)
    cr <- hainan_terrain_criteria(las@data$X, las@data$Y, g, h$hag)
    r0 <- rec[rec$plot == p, , drop = FALSE]
    if (nrow(r0) != 1L || r0$ground_points != cr$ground_points ||
        abs(r0$canopy_m - cr$canopy_m) > 1e-9)
      stop("hainan: ", p, ": the terrain does not reproduce the recorded test", call. = FALSE)
    d <- file.path(out, p); dir.create(d)
    kept <- hainan_height_copy(las, h$hag, g, file.path(d, "height.laz"))
    jsonlite::write_json(list(plot = p, points = length(kept), left_out = lidR::npoints(las) -
      length(kept), ground_points = sum(g), keep_range = HAINAN_TERRAIN$keep),
      file.path(d, "input.json"), auto_unbox = TRUE, pretty = TRUE)
    rows[[p]] <- data.frame(plot = p, method = "height copy", file = "height.laz",
                            points = length(kept), sha256 = frozen_sha256(file.path(d, "height.laz")))
    rm(las, g, h); gc(verbose = FALSE)
  }
  newfor_seal(out)
  do.call(rbind, rows)
}

## ---- runs: lock, memory, receipts ------------------------------------------------------------
# Every run takes the one lock of both comparisons, mask_lock_path() of
# mask_run_lib.R: <repository>/work/locks/mask-comparison.lock.

HAINAN_RUN_LIMITS <- list(
  gpu_min_gb = 14, cpu_min_gb = 8,       # available host memory before a run starts
  container_memory = "16g",              # every container's memory cap
  shm = "8g",                            # /dev/shm of every container; no --ipc=host
  host_floor_gb = 6,                     # TreeisoNet and Treeiso stop below this
  lock_wait_s = 6 * 3600,                # a held lock is waited for, up to this
  gpu_idle_mib = 1024,                   # GPU memory in use allowed before a container
  timeout_s = c(segmentanytree = 1800, forestformer3d = 3600, forestformer3d_heights = 3600,
                forestmamba = 3600, treeisonet = 1800, treeiso = 7200, li2012 = 7200,
                ams3d = 7200, ptrees = 7200))

# Writes a run's receipt (JSON) next to its output.
hainan_receipt <- function(path, ...) {
  jsonlite::write_json(list(...), path, auto_unbox = TRUE, pretty = TRUE, digits = NA,
                       null = "null")
  invisible(path)
}

# Peak resident memory of this R process: reset (Linux clear_refs) and read
# (VmHWM, MiB).
hainan_reset_peak <- function() invisible(tryCatch(cat("5", file = "/proc/self/clear_refs"),
                                                   error = function(e) NULL))
hainan_peak_mib <- function() {
  v <- grep("^VmHWM:", tryCatch(readLines("/proc/self/status"), error = function(e) ""),
            value = TRUE)
  if (!length(v)) NA_real_ else as.numeric(gsub("[^0-9]", "", v)) / 1024
}

## ---- CPU runs (R methods on the height copies) ----------------------------------------------------
# The detector of an R method, sourced from its benchmark driver with the
# arm's settings: li2012 (det_li2012, hmin 2), ams3d (det_ams3d) and ptrees
# (det_ptrees, hmin 2, k 30 and 15). Returns function(las, inst_path).
hainan_cpu_detector <- function(method) {
  file <- c(li2012 = "detect_li2012_native.R", ams3d = "detect_ams3d_sweep.R",
            ptrees = "detect_lidrplugins_sweep.R")[method]
  if (is.na(file)) stop("hainan: no CPU detector ", method, call. = FALSE)
  env <- new.env()
  suppressMessages(sys.source(.find(file), envir = env, keep.source = FALSE))
  f <- get(paste0("det_", method), envir = env)
  function(las, inst_path) f(las, inst_path = inst_path)
}

# Runs one R method on one height copy into out_dir: the instance cloud
# (output.laz, the route's label field, 0 unassigned) and receipt.json
# (seconds, this process's peak memory, the outcome). An empty result is
# written as a copy with every label 0. A failure is recorded, not retried.
hainan_run_cpu <- function(method, input, out_dir, detector = hainan_cpu_detector(method)) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out <- file.path(out_dir, "output.laz")
  if (file.exists(out)) stop("hainan: ", out, " exists", call. = FALSE)
  field <- HAINAN_ROUTES$label[HAINAN_ROUTES$method == method]
  las <- .hainan_read_input(input)
  hainan_reset_peak(); t0 <- proc.time()[["elapsed"]]
  det <- tryCatch(detector(las, out), error = function(e) e)
  secs <- proc.time()[["elapsed"]] - t0; peak <- hainan_peak_mib()
  outcome <- if (inherits(det, "error")) paste("failed:", conditionMessage(det)) else
    if (is.null(det)) "failed: the detector returned nothing" else
    if (file.exists(out)) "ok" else "empty"
  if (outcome == "empty") {
    las@data[[field]] <- rep(0L, lidR::npoints(las))
    las <- lidR::add_lasattribute(las, las@data[[field]] + 0L, field, field)
    hainan_write_las(las, out)
  }
  hainan_receipt(file.path(out_dir, "receipt.json"), method = method, input = input,
                 input_sha256 = frozen_sha256(input), output = if (file.exists(out)) out else NULL,
                 outcome = outcome, seconds = secs, peak_rss_mib = peak,
                 workspace = normalizePath(out_dir))
  outcome
}

## ---- host processes under a memory watchdog ----------------------------------------------------
# Host processes (Treeiso, TreeisoNet) run through mask_run_command of
# mask_run_lib.R with floor_gb = HAINAN_RUN_LIMITS$host_floor_gb.

## ---- GPU commands and the GPU runner --------------------------------------------------------------
# Containers are built by mask_docker of mask_run_lib.R (the calling user, no
# network, PYTHONDONTWRITEBYTECODE=1, a 16 GB memory cap, an 8 GB /dev/shm
# without --ipc=host, read-only mounts except the run's own output directory).

# The command of one GPU run: segmentanytree (the row-exact export; also the
# parity cell's plumbing run and parity part c), segmentanytree_arm (the arm's
# own route; parity part b), forestformer3d, forestformer3d_heights,
# forestmamba (containers) and treeisonet (the host environment, run under
# hainan_run_watched). cfg: list(gpu (the repository's gpu directory), store
# (the main checkout's gpu/store), host_gpu (the checkout whose gpu directory
# holds TreeAIBox and the .venv; its TreeisoNet driver must hash as this
# branch's), user ("uid:gid"), images (named image IDs),
# parity (the parity record, required for both SegmentAnyTree routes in the
# study; NULL allowed only with parity_run = TRUE), plumbing (this study's
# plumbing record, required likewise), smoke (the ForestFormer3D smoke record,
# required for forestformer3d in the study)). Returns list(argv,
# workspace, output, host (TRUE for a host process), env).
hainan_gpu_command <- function(method, input, out_dir, cfg, parity_run = FALSE) {
  g <- cfg$gpu
  if (method %in% c("segmentanytree", "segmentanytree_arm") && !parity_run) {
    pr <- cfg$parity; pl <- cfg$plumbing
    img <- if ("segmentanytree" %in% names(cfg$images)) cfg$images[["segmentanytree"]] else NA
    if (is.null(pr) || !isTRUE(pr$pass) || !identical(pr$image_id, img))
      stop("hainan: SegmentAnyTree needs a passing parity record for its image", call. = FALSE)
    if (is.null(pl) || !isTRUE(pl$pass) || !identical(pl$image_id, img))
      stop("hainan: SegmentAnyTree needs this study's passing plumbing record for its image",
           call. = FALSE)
  }
  if (method %in% c("forestformer3d", "forestformer3d_heights") && !parity_run) {
    sm <- cfg$smoke
    img <- if ("forestformer3d" %in% names(cfg$images)) cfg$images[["forestformer3d"]] else NA
    if (is.null(sm) || !isTRUE(sm$pass) || !identical(sm$image_id, img))
      stop("hainan: ForestFormer3D needs a passing smoke record for its image", call. = FALSE)
  }
  out_dir <- normalizePath(out_dir, mustWork = FALSE)
  if (method == "segmentanytree") {
    out <- file.path(out_dir, "predictions.laz")
    argv <- mask_docker(cfg$images[["segmentanytree"]],
      c("python3", file.path(g, "run_fgiemit_segmentanytree.py"), input, out),
      ro = c(input, g), rw = out_dir, user = cfg$user,
      cidfile = file.path(out_dir, "container.cid"))
    return(list(argv = argv, workspace = file.path(out_dir, "sat_native"), output = out,
                host = FALSE))
  }
  if (method == "segmentanytree_arm") {
    out <- file.path(out_dir, "merged.las")
    argv <- mask_docker(cfg$images[["segmentanytree"]],
      c("python3", file.path(g, "run_segmentanytree.py"), input, out),
      ro = c(input, g), rw = out_dir, user = cfg$user,
      cidfile = file.path(out_dir, "container.cid"))
    return(list(argv = argv, workspace = out_dir, output = out, host = FALSE))
  }
  if (method %in% c("forestformer3d", "forestformer3d_heights")) {
    d <- file.path(g, "forestformer3d-sm120")
    ckpt <- file.path(cfg$store, "forestformer3d", "ForestFormer3D", "work_dirs",
                      "clean_forestformer", "epoch_3000_fix.pth")
    ws <- file.path(out_dir, "workspace"); out <- file.path(out_dir, "scene.laz")
    argv <- mask_docker(cfg$images[["forestformer3d"]],
      c("bash", file.path(d, "ff3d_entry.sh"), input, out, ckpt, ws,
        file.path(d, "ff3d_repo.patch"), file.path(d, "ff3d_arm.py")),
      ro = c(input, dirname(ckpt), d), rw = out_dir, user = cfg$user,
      cidfile = file.path(out_dir, "container.cid"))
    return(list(argv = argv, workspace = ws, output = out, host = FALSE,
                prepare = list(copy_from = file.path(cfg$store, "forestformer3d",
                                                     "ForestFormer3D"), copy_to = ws)))
  }
  if (method == "forestmamba") {
    d <- file.path(g, "forestmamba-sm120")
    ckpt <- file.path(cfg$store, "forestmamba", "v6_epoch_1500_fix.pth")
    ws <- file.path(out_dir, "workspace"); out <- file.path(out_dir, "scene.laz")
    argv <- mask_docker(cfg$images[["forestmamba"]],
      c("bash", file.path(d, "fm_entry.sh"), input, out, ckpt, ws, file.path(d, "fm_arm.py"),
        "0"),
      ro = c(input, dirname(ckpt), d, file.path(g, "forestformer3d-sm120")), rw = out_dir,
      user = cfg$user, cidfile = file.path(out_dir, "container.cid"))
    return(list(argv = argv, workspace = ws, output = out, host = FALSE,
                prepare = list(copy_from = file.path(cfg$store, "forestmamba", "ForestMamba"),
                               copy_to = ws)))
  }
  if (method == "treeisonet") {
    s <- file.path(cfg$store, "treeaibox")
    w <- c(file.path(s, "als_treeloc.pth"),
           Sys.glob(file.path(s, "*reclamation*treeloc*.json"))[1],
           file.path(s, "als_treeoff.pth"),
           Sys.glob(file.path(s, "*reclamation*treeoff*.json"))[1])
    out <- file.path(out_dir, "aligned.laz")
    hg <- cfg$host_gpu
    for (f in c("run_treeisonet_crowns.py", "treeisonet_export.py"))
      if (!identical(frozen_sha256(file.path(hg, f)), frozen_sha256(file.path(g, f))))
        stop("hainan: the host checkout's ", f, " differs from this branch's", call. = FALSE)
    argv <- c(file.path(hg, ".venv", "bin", "python"),
              file.path(hg, "run_treeisonet_crowns.py"), input,
              file.path(out_dir, "crowns.csv"), w, "0", "0.22", "2", out)
    return(list(argv = argv, workspace = out_dir, output = out, host = TRUE,
                env = c(PYTHONDONTWRITEBYTECODE = "1")))
  }
  stop("hainan: no GPU command for ", method, call. = FALSE)
}

# The study's plumbing record: <job>/hainan/comparison/sat_plumbing.json.
hainan_plumbing_path <- function(job) file.path(job, "hainan", "comparison", "sat_plumbing.json")

# Runs GPU commands (hainan_gpu_command's lists, each with its plot) one at a
# time: before each, the memory gate (HAINAN_RUN_LIMITS$gpu_min_gb) and the
# shared lock; then the workspace is prepared, the command runs with the
# method's timeout, and a receipt (receipt.json in its output directory)
# records the command, workspace, exit status, seconds, the peak memory of the
# processes it started on the host, the container's own peak memory (its
# cgroup's), the GPU memory in use before and at most during the run (the
# whole card, polled every 2 s), the least host memory available, whether the
# output exists and its SHA-256. A run that exists is refused. The
# runner stops at the first run that fails; a failure goes back to the
# protocol's author and is not retried with other flags. Returns the receipts.
hainan_run_gpu <- function(cmds, method, lock, limits = HAINAN_RUN_LIMITS) {
  receipts <- list()
  for (cm in cmds) {
    od <- dirname(cm$output)
    if (file.exists(file.path(od, "receipt.json")))
      stop("hainan: ", od, " has a receipt; a run is made once", call. = FALSE)
    mask_lock(lock, paste("hainan", method, cm$plot, Sys.getpid()), wait_s = limits$lock_wait_s)
    tryCatch({ mask_require_memory(limits$gpu_min_gb); mask_require_gpu_idle(limits$gpu_idle_mib) },
             error = function(e) { mask_unlock(lock); stop(e) })
    r <- tryCatch({
      dir.create(od, recursive = TRUE, showWarnings = FALSE)
      mask_prepare_workspace(cm$prepare, od)
      mask_run_command(cm$argv, file.path(od, "run.log"), limits$timeout_s[[method]],
                       floor_gb = if (isTRUE(cm$host)) limits$host_floor_gb else NA,
                       env = if (is.null(cm$env)) character() else cm$env,
                       cidfile = mask_cidfile(cm$argv), gpu = TRUE)
    }, finally = mask_unlock(lock))
    r <- c(list(plot = cm$plot, method = method, argv = cm$argv, workspace = cm$workspace,
                output = cm$output), r,
           list(output_exists = file.exists(cm$output),
                output_sha256 = if (file.exists(cm$output)) frozen_sha256(cm$output) else NA))
    jsonlite::write_json(r, file.path(od, "receipt.json"), auto_unbox = TRUE, pretty = TRUE,
                         digits = NA)
    receipts[[length(receipts) + 1L]] <- r
    if (r$status != "ok" || !r$output_exists) break
  }
  receipts
}

## ---- checks on the runs, before scoring -------------------------------------------------------
# Amendment 2's checks after the runs, made without the labels: each run's
# output read back to the points its method was given (one label per source
# row, in source order, by hainan_read_route) and its receipt's measures. One
# row per plot: status, seconds, the container's peak memory (with page
# cache, and anonymous plus shared memory alone where recorded), the GPU's,
# the least host memory available, points given, rows labelled, rows missing,
# rows assigned to an instance, raw instances (before the declared instance
# filter), the output's SHA-256, the image ID, checkpoint and code its command
# named (SHA-256 of each file on its command line: .pth for the checkpoint;
# .py, .sh and .patch for the code) and, when a check fails, why. given(m, p)
# returns the points the method was given (X, Y, Z, src_index); input(m, p)
# their file, for ForestFormer3D's whole-scene check (ff3d_scene_check).
hainan_check_runs <- function(runs, method, plots, given, input = NULL) {
  r <- HAINAN_ROUTES[HAINAN_ROUTES$method == method, , drop = FALSE]
  if (nrow(r) != 1L) stop("hainan: no route for ", method, call. = FALSE)
  num <- function(x) if (is.null(x)) NA_real_ else as.numeric(x)
  do.call(rbind, lapply(plots, function(p) {
    d <- file.path(runs, method, p); rc <- file.path(d, "receipt.json")
    row <- data.frame(plot = p, method = method, status = "not run", seconds = NA_real_,
                      container_peak_mib = NA_real_, container_anon_shmem_peak_mib = NA_real_,
                      gpu_used_before_mib = NA_real_,
                      gpu_peak_used_mib = NA_real_, min_available_gb = NA_real_,
                      points = NA_integer_, rows_labelled = NA_integer_, n_missing = NA_integer_,
                      assigned = NA_integer_, instances = NA_integer_, output_sha256 = NA_character_,
                      image_id = NA_character_, checkpoint_sha256 = NA_character_,
                      code_sha256 = NA_character_, problem = NA_character_,
                      stringsAsFactors = FALSE)
    if (!file.exists(rc)) return(row)
    x <- jsonlite::read_json(rc)
    argv <- unlist(x$argv)
    row$image_id <- utils::head(grep("^sha256:[0-9a-f]{64}$", argv, value = TRUE), 1)
    files <- argv[file.exists(argv) & !dir.exists(argv)]
    sha <- function(f) paste0(basename(f), "=", vapply(f, frozen_sha256, "", USE.NAMES = FALSE),
                              collapse = ";")
    ck <- grep("[.]pth$", files, value = TRUE); co <- grep("[.](py|sh|patch)$", files, value = TRUE)
    if (length(ck)) row$checkpoint_sha256 <- sha(ck)
    if (length(co)) row$code_sha256 <- sha(co)
    row$status <- x$status; row$seconds <- num(x$seconds)
    row$container_peak_mib <- num(x$container_peak_mib)
    row$container_anon_shmem_peak_mib <- num(x$container_anon_shmem_peak_mib)
    row$gpu_used_before_mib <- num(x$gpu_used_before_mib)
    row$gpu_peak_used_mib <- num(x$gpu_peak_used_mib)
    row$min_available_gb <- num(x$min_available_gb)
    f <- file.path(d, r$output)
    if (!file.exists(f)) { row$problem <- "no output"; return(row) }
    row$output_sha256 <- frozen_sha256(f)
    if (!identical(row$output_sha256, x$output_sha256)) row$problem <- "output changed since the run"
    g <- given(method, p); n <- nrow(g); row$points <- n
    lab <- tryCatch(hainan_read_route(method, f, n, given = g), error = function(e) e)
    if (inherits(lab, "error")) {
      row$problem <- paste(stats::na.omit(c(row$problem, conditionMessage(lab))), collapse = "; ")
      return(row)
    }
    row$rows_labelled <- length(lab); row$n_missing <- attr(lab, "n_missing")
    row$assigned <- sum(!is.na(lab)); row$instances <- length(unique(lab[!is.na(lab)]))
    if (row$n_missing > 0)
      row$problem <- paste(stats::na.omit(c(row$problem, paste(row$n_missing,
                                                                "source points lack a label"))),
                           collapse = "; ")
    if (method == "forestformer3d" && !is.null(input)) {
      sc <- tryCatch({ ff3d_scene_check(f, input(method, p)); NULL },
                     error = function(e) conditionMessage(e))
      if (!is.null(sc)) row$problem <- paste(stats::na.omit(c(row$problem, sc)), collapse = "; ")
    }
    row
  }))
}

## ---- scoring --------------------------------------------------------------------------------
# Scores one method on one plot under the four declared variants (the
# instance filter of HAINAN_FILTER as primary and none, each with -1 rows
# dropped and kept): labels: one per source point (NA unassigned); raw: the
# plot's raw rows; scored: its scored trees. Returns list(rows (one per
# variant, with method, plot and variant), splits (primary variant)).
hainan_score_variants <- function(labels, raw, scored, method, plot,
                                  terrain_caveat = FALSE) {
  rows <- list(); sp <- NULL; primary <- NULL
  for (v in c("filter", "nofilter")) for (u in HAINAN_UNLABELLED) {
    f <- if (v == "filter") HAINAN_FILTER else list(min_points = 0, min_extent = 0)
    s <- hainan_score_plot(labels, raw[[HAINAN_REF_FIELD]], scored, unlabelled = u, z = raw$z,
                           min_points = f$min_points, min_extent = f$min_extent)
    rows[[length(rows) + 1L]] <- cbind(data.frame(method = method, plot = plot, variant = v,
      terrain_caveat = terrain_caveat, stringsAsFactors = FALSE), s$row)
    if (v == "filter" && u == "drop") {
      sp <- cbind(data.frame(method = method, plot = plot), s$splits$trees)
      primary <- s
    }
  }
  list(rows = do.call(rbind, rows), splits = sp, primary = primary)
}

## ---- description: elevation halves ---------------------------------------------------------
# Each scored tree's elevation (the z of its lowest labelled point) and its
# half of the plot's elevation (Amendment 2, item 2): lower at or below the
# midpoint between the lowest and highest elevation of the plot's scored
# trees, upper above it. This reading of "the lower and upper halves of each
# plot's elevation" was fixed before any score was computed. Returns
# data.frame(tree_id, elevation, midpoint, half).
hainan_tree_halves <- function(z, ref, scored_ids) {
  r <- hainan_reference_partition(ref)
  if (length(z) != length(r)) stop("hainan: z and the reference differ in length", call. = FALSE)
  k <- !is.na(r) & r %in% scored_ids
  e <- tapply(z[k], r[k], min)
  d <- data.frame(tree_id = as.integer(names(e)), elevation = as.numeric(e))
  if (!setequal(d$tree_id, scored_ids))
    stop("hainan: a scored tree has no labelled point", call. = FALSE)
  mid <- (min(d$elevation) + max(d$elevation)) / 2
  d$midpoint <- mid
  d$half <- ifelse(d$elevation <= mid, "lower", "upper")
  d[order(d$tree_id), , drop = FALSE]
}

# Recall of the scored trees in each half, from a score's trees table (status
# tp or fn): data.frame(half, n, TP, recall). Description, not a test.
hainan_half_recall <- function(trees, halves) {
  st <- trees[trees$scored, c("tree_id", "status"), drop = FALSE]
  m <- merge(halves, st, by = "tree_id")
  if (nrow(m) != nrow(halves) || nrow(st) != nrow(halves))
    stop("hainan: the halves and the scored trees differ", call. = FALSE)
  do.call(rbind, lapply(c("lower", "upper"), function(h) {
    x <- m[m$half == h, , drop = FALSE]
    data.frame(half = h, n = nrow(x), TP = sum(x$status == "tp"),
               recall = if (nrow(x)) sum(x$status == "tp") / nrow(x) else NA_real_,
               stringsAsFactors = FALSE)
  }))
}

# The audit's totals over the six plots (Amendment 2, item 10), which the
# scorer's reconciliation must reproduce.
HAINAN_AUDIT_TOTALS <- c(points = 5281405, trees = 1025, scored = 762, ignored = 263)

# The measures given an interval (the correction of the independent review,
# item 1) and the declared contrast (decision 11).
HAINAN_INTERVAL_MEASURES <- c("F1", "recall", "precision", "coverage")
HAINAN_CONTRAST <- c(a = "forestformer3d", b = "segmentanytree", measure = "F1")

# The declared reading of a paired comparison (decision 11): a difference
# only when the interval excludes zero and all plots agree in sign, "not
# established" otherwise.
hainan_contrast_reading <- function(summary, n_plots) {
  if (summary$lo > 0 && summary$above == n_plots) return("a difference: a above b")
  if (summary$hi < 0 && summary$below == n_plots) return("a difference: b above a")
  "not established"
}

# The methods that run on height copies carry the terrain caveat beside every
# number and are kept out of every paired statement.
HAINAN_HEIGHT_METHODS <- c("forestformer3d_heights", "forestmamba", "treeisonet", "treeiso",
                           "li2012", "ams3d", "ptrees")

# Scores the stored runs of `methods` (each under runs/<method>/<plot>/ with
# the route's output file) and the bundled predictions, for every plot, into
# `out`, which must not hold a scoring yet (a scoring is made once). Before
# any method's output is read, each plot's reference trees are reconciled with
# the audit's trees.csv and plots.csv (hainan_reconcile on the bundled
# predictions' primary score), and over the six declared plots their totals
# with HAINAN_AUDIT_TOTALS; a method's output must give every source point a
# label (n_missing 0). The scorer itself stops when its identities fail.
# Writes:
#   scores.csv     one row per method, plot and variant (four variants);
#   reconcile.csv  the reconciliation, per plot and check;
#   splits.csv     the primary variant's split and merge category per tree;
#   split_summary.csv  their counts per method and plot, and summed (plot "all");
#   pooled.csv     per method and variant, summed over the declared plots
#                  (only for methods with a result on every plot);
#   intervals.csv  the plot-bootstrap interval of each pooled measure in
#                  HAINAN_INTERVAL_MEASURES (B draws from `seed`);
#   contrast.csv, contrast_plots.csv  the declared contrast (HAINAN_CONTRAST)
#                  under the primary variant, with its declared reading, and
#                  the same pair under the sensitivities as description;
#   halves.csv     recall of the scored trees in each elevation half, per
#                  method and plot (primary variant), and summed (plot "all").
# given: function(method, plot) giving the points the method was given (the
# staged file's @data). Returns list(scores, missing, contrast).
hainan_stage_score <- function(raw_v2, audit, runs, methods, out, plots, given,
                               B = HAINAN_DRAWS, seed = HAINAN_SEED,
                               totals = if (setequal(plots, HAINAN_PLOTS)) HAINAN_AUDIT_TOTALS) {
  if (dir.exists(out) && length(list.files(out)))
    stop("hainan: ", out, " holds a scoring; a scoring is made once", call. = FALSE)
  trees <- utils::read.csv(file.path(audit, "trees.csv"), stringsAsFactors = FALSE)
  pf <- file.path(audit, "plots.csv")
  if (!file.exists(pf)) stop("hainan: no plots.csv in ", audit, call. = FALSE)
  audit_plots <- utils::read.csv(pf, stringsAsFactors = FALSE)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  rows <- list(); sps <- list(); recs <- list(); halves <- list(); missing <- character()
  for (p in plots) {
    raw <- hainan_raw_plot(raw_v2, p)
    scored <- hainan_scored_from_audit(raw, trees, p)
    n <- nrow(raw)
    hv <- hainan_tree_halves(raw$z, raw[[HAINAN_REF_FIELD]], scored)
    b <- hainan_score_variants(hainan_unassigned_to_na(raw[[HAINAN_PRED_FIELD]], -1L), raw,
                               scored, "bundled predictions", p)
    rc <- hainan_reconcile(b$primary, audit_plots[audit_plots$plot == p, , drop = FALSE],
                           trees[trees$plot == p, , drop = FALSE])
    recs[[length(recs) + 1L]] <- cbind(plot = p, rc)
    if (!all(rc$ok)) {
      utils::write.csv(do.call(rbind, recs), file.path(out, "reconcile.csv"), row.names = FALSE)
      stop("hainan: ", p, " does not reconcile with the audit: ",
           paste(rc$check[!rc$ok], collapse = ", "), call. = FALSE)
    }
    rows[[length(rows) + 1L]] <- b$rows; sps[[length(sps) + 1L]] <- b$splits
    halves[[length(halves) + 1L]] <- cbind(method = "bundled predictions", plot = p,
                                           hainan_half_recall(b$primary$trees, hv),
                                           midpoint = hv$midpoint[1])
    for (m in methods) {
      r <- HAINAN_ROUTES[HAINAN_ROUTES$method == m, , drop = FALSE]
      if (nrow(r) != 1L) stop("hainan: no route for ", m, call. = FALSE)
      f <- file.path(runs, m, p, r$output)
      if (!file.exists(f)) { missing <- c(missing, paste(m, p)); next }
      lab <- hainan_read_route(m, f, n, given = given(m, p))
      if (m %in% c("segmentanytree", "forestformer3d") && attr(lab, "n_missing") > 0)
        stop(sprintf("hainan: %s on %s lacks %d source points; 0 is expected", m, p,
                     attr(lab, "n_missing")), call. = FALSE)
      s <- hainan_score_variants(as.numeric(lab), raw, scored, m, p,
                                 terrain_caveat = m %in% HAINAN_HEIGHT_METHODS)
      s$rows$n_missing <- attr(lab, "n_missing")
      rows[[length(rows) + 1L]] <- s$rows; sps[[length(sps) + 1L]] <- s$splits
      halves[[length(halves) + 1L]] <- cbind(method = m, plot = p,
                                             hainan_half_recall(s$primary$trees, hv),
                                             midpoint = hv$midpoint[1])
    }
    rm(raw, b); gc(verbose = FALSE)
  }
  rc <- do.call(rbind, recs)
  utils::write.csv(rc, file.path(out, "reconcile.csv"), row.names = FALSE)
  if (!is.null(totals)) {
    got <- c(points = sum(rc$scorer[rc$check == "points"]),
             trees = sum(rc$scorer[rc$check == "reference trees"]),
             scored = sum(rc$scorer[rc$check == "scored trees"]),
             ignored = sum(rc$scorer[rc$check == "ignored trees"]))
    want <- as.numeric(totals[names(got)])            # counts compared as numbers, not types
    if (anyNA(want) || any(as.numeric(got) != want))
      stop("hainan: the totals over the plots are not the audit's: ",
           paste(names(got), got, collapse = ", "), call. = FALSE)
  }
  sc <- data.table::rbindlist(rows, fill = TRUE)
  utils::write.csv(sc, file.path(out, "scores.csv"), row.names = FALSE)
  spl <- do.call(rbind, sps)
  utils::write.csv(spl, file.path(out, "splits.csv"), row.names = FALSE)
  cats <- c("single", "split", "merged", "missed")
  ss <- do.call(rbind, lapply(split(spl, list(spl$method, spl$plot), drop = TRUE), function(x)
    cbind(data.frame(method = x$method[1], plot = x$plot[1], stringsAsFactors = FALSE),
          as.data.frame(as.list(stats::setNames(vapply(cats, function(k)
            sum(x$category == k), numeric(1)), cats))))))
  ss <- rbind(ss, do.call(rbind, lapply(split(ss, ss$method), function(x)
    cbind(data.frame(method = x$method[1], plot = "all", stringsAsFactors = FALSE),
          as.data.frame(lapply(x[cats], sum))))))
  rownames(ss) <- NULL
  utils::write.csv(ss, file.path(out, "split_summary.csv"), row.names = FALSE)
  hv <- do.call(rbind, halves)
  hv <- rbind(hv[, c("method", "plot", "half", "n", "TP", "recall", "midpoint")],
              do.call(rbind, lapply(split(hv, list(hv$method, hv$half), drop = TRUE), function(x)
                data.frame(method = x$method[1], plot = "all", half = x$half[1], n = sum(x$n),
                           TP = sum(x$TP), recall = sum(x$TP) / sum(x$n), midpoint = NA_real_,
                           stringsAsFactors = FALSE))))
  rownames(hv) <- NULL
  utils::write.csv(hv, file.path(out, "halves.csv"), row.names = FALSE)
  sc <- as.data.frame(sc)
  pooled <- list(); ivs <- list()
  for (m in unique(sc$method)) for (v in unique(sc$variant)) for (u in HAINAN_UNLABELLED) {
    x <- sc[sc$method == m & sc$variant == v & sc$unlabelled == u, , drop = FALSE]
    if (!setequal(x$plot, plots)) next
    x <- x[, setdiff(names(x), c("method", "variant", "terrain_caveat", "n_missing"))]
    pooled[[length(pooled) + 1L]] <- cbind(data.frame(method = m, variant = v,
      terrain_caveat = m %in% HAINAN_HEIGHT_METHODS, stringsAsFactors = FALSE),
      hainan_pool(x, plots))
    for (ms in HAINAN_INTERVAL_MEASURES)
      ivs[[length(ivs) + 1L]] <- cbind(data.frame(method = m, variant = v, unlabelled = u,
                                                  stringsAsFactors = FALSE),
        hainan_pooled_interval(x, ms, B = B, seed = seed, plots = plots))
  }
  if (length(pooled)) utils::write.csv(do.call(rbind, pooled), file.path(out, "pooled.csv"),
                                       row.names = FALSE)
  if (length(ivs)) utils::write.csv(do.call(rbind, ivs), file.path(out, "intervals.csv"),
                                    row.names = FALSE)
  ct <- NULL
  pair <- HAINAN_CONTRAST
  have <- function(m) setequal(sc$plot[sc$method == m & sc$variant == "filter" &
                                         sc$unlabelled == "drop"], plots)
  if (have(pair[["a"]]) && have(pair[["b"]])) {
    cts <- list(); cpp <- list()
    for (v in c("filter", "nofilter")) for (u in HAINAN_UNLABELLED) {
      x <- sc[sc$method %in% pair[c("a", "b")] & sc$variant == v & sc$unlabelled == u, ,
              drop = FALSE]
      x$variant <- NULL; x$terrain_caveat <- NULL; x$n_missing <- NULL
      pc <- hainan_paired(x, pair[["a"]], pair[["b"]], pair[["measure"]], B = B, seed = seed,
                          plots = plots)
      declared <- v == "filter" && u == "drop"
      reading <- if (declared) hainan_contrast_reading(pc$summary, length(plots)) else
        "description"
      cts[[length(cts) + 1L]] <- cbind(data.frame(variant = v, unlabelled = u,
                                                  declared = declared, reading = reading,
                                                  stringsAsFactors = FALSE), pc$summary)
      cpp[[length(cpp) + 1L]] <- cbind(data.frame(variant = v, unlabelled = u,
                                                  stringsAsFactors = FALSE), pc$per_plot)
    }
    ct <- do.call(rbind, cts)
    utils::write.csv(ct, file.path(out, "contrast.csv"), row.names = FALSE)
    utils::write.csv(do.call(rbind, cpp), file.path(out, "contrast_plots.csv"), row.names = FALSE)
  }
  invisible(list(scores = sc, missing = missing, contrast = ct))
}
