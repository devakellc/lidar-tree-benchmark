# Pure helpers for sat_semantics.R: SegmentAnyTree's semantic labels and
# instance grouping as the cloud thins, and its background-removal step.
# A binary PLY reader, float32 rounding, the class lookup for the instance
# clouds' truncated coordinates, per-cell counts, the before/after comparison
# of the background step and pooled ratios with plot-bootstrap intervals.
# Sourced after master_tables_lib.R (mt_interval).
suppressMessages(library(data.table))

# NEON rungs (all-return targets, points/m²) and their five-site median
# first-return pulses/m² inside the plot cores, as the paper names them.
SS_NEON_LEVELS <- data.frame(
  rung = c("native", "8", "4", "3.2", "2", "1"),
  pulses = c("9.8", "4.4", "2.2", "1.8", "1.1", "0.6"), stringsAsFactors = FALSE)

# Pooled measures, each a ratio of two summed counts.
SS_NEON_RATIOS <- list(
  tree_share = c("tree", "n"),
  below05_tree = c("tree_low", "n_low"),
  ground_tree = c("tree_ground", "n_ground"),
  above2_tree = c("tree_high", "n_high"),
  tree_below05 = c("tree_low", "tree"),
  tree_grouped = c("tree_grouped", "tree"),
  tree_ground_of_all = c("tree_ground", "n"),
  tree_low_of_all = c("tree_low", "n"))
SS_FGI_RATIOS <- list(
  recall = c("tp", "n_true"),
  specificity = c("tn", "n_false"),
  precision = c("tp", "n_pred"),
  iou = c("tp", "n_union"),
  correct_grouped = c("tp_grouped", "tp"),
  pred_tree_share = c("n_pred", "n"),
  true_tree_share = c("n_true", "n"))

# Binary little-endian PLY with one vertex element, as SegmentAnyTree writes.
ss_read_ply <- function(path) {
  con <- file(path, "rb"); on.exit(close(con))
  if (readLines(con, 1L) != "ply") stop("Not a PLY file: ", path)
  n <- NA_integer_; type <- character(); name <- character()
  repeat {
    l <- readLines(con, 1L)
    if (!length(l)) stop("PLY header has no end: ", path)
    w <- strsplit(trimws(l), " +")[[1]]
    if (w[1] == "format" && w[2] != "binary_little_endian")
      stop("Unsupported PLY format ", w[2], ": ", path)
    if (w[1] == "element") {
      if (w[2] != "vertex") stop("Unexpected PLY element ", w[2], ": ", path)
      n <- as.integer(w[3])
    }
    if (w[1] == "property") { type <- c(type, w[2]); name <- c(name, w[3]) }
    if (w[1] == "end_header") break
  }
  size <- c(float = 4L, double = 8L, int = 4L, uint = 4L, short = 2L, ushort = 2L,
            uchar = 1L, char = 1L)[type]
  if (anyNA(size)) stop("Unsupported PLY property type: ", path)
  raw <- readBin(con, "raw", n * sum(size))
  if (length(raw) != n * sum(size) || length(readBin(con, "raw", 1L)))
    stop("PLY body does not hold ", n, " rows: ", path)
  m <- matrix(raw, nrow = sum(size)); rm(raw)
  off <- c(0L, cumsum(size))
  cols <- lapply(seq_along(type), function(k) {
    b <- as.vector(m[(off[k] + 1L):off[k + 1L], ])
    if (type[k] %in% c("float", "double"))
      readBin(b, "double", n, size = size[[k]], endian = "little")
    else readBin(b, "integer", n, size = size[[k]], endian = "little",
                 signed = !type[k] %in% c("uint", "ushort", "uchar"))
  })
  as.data.frame(setNames(cols, name))
}

# Doubles rounded to the nearest float32, as numpy's astype(float32) does.
ss_float32 <- function(x)
  readBin(writeBin(as.double(x), raw(), size = 4L, endian = "little"), "double",
          length(x), size = 4L, endian = "little")

# Integer millimetre keys of coordinates relative to a common origin.
ss_mm_keys <- function(x, y, z, origin)
  data.table(kx = round((x - origin[1]) * 1000), ky = round((y - origin[2]) * 1000),
             kz = round((z - origin[3]) * 1000))

# Class of the reference row behind each query row. The instance clouds hold
# the clip's coordinates less 0 or 1 mm on each axis (the upstream writer
# truncates to millimetres), so every reference key within +1 mm per axis is a
# candidate; a row gets a class when its candidates agree on one, else NA.
ss_class_lookup <- function(q, r, cls) {
  R <- data.table(r, cls = as.integer(cls))[
    , .(cls = if (uniqueN(cls) == 1L) cls[1] else NA_integer_), by = .(kx, ky, kz)]
  hits <- rbindlist(lapply(0:7, function(o) {
    d <- as.integer(intToBits(o)[1:3])
    Q <- data.table(kx = q$kx + d[1], ky = q$ky + d[2], kz = q$kz + d[3], i = seq_len(nrow(q)))
    R[Q, on = .(kx, ky, kz), nomatch = NULL][, .(i, cls)]
  }))
  h <- hits[, .(cls = if (uniqueN(cls) == 1L) cls[1] else NA_integer_), by = i]
  out <- rep(NA_integer_, nrow(q)); out[h$i] <- h$cls
  list(cls = out, unmatched = nrow(q) - nrow(h), ambiguous = sum(is.na(h$cls)))
}

# Counts of one NEON cell's core points: labelled tree (`tree`), grouped into
# an instance (`grouped`), height above the terrain model (`h`, NA outside it)
# and NEON class (`cls`, NA when not found).
ss_neon_counts <- function(tree, grouped, h, cls) {
  low <- !is.na(h) & h < 0.5; high <- !is.na(h) & h >= 2
  gnd <- !is.na(cls) & cls == 2L
  c(n = length(tree), tree = sum(tree), grouped = sum(grouped),
    tree_grouped = sum(tree & grouped), n_low = sum(low), tree_low = sum(tree & low),
    n_high = sum(high), tree_high = sum(tree & high), n_ground = sum(gnd),
    tree_ground = sum(tree & gnd), no_height = sum(is.na(h)), no_class = sum(is.na(cls)))
}

# Confusion counts of the tree label against the manual labels, and the
# correctly labelled tree points that are grouped into an instance.
ss_fgi_counts <- function(truth, pred, grouped) {
  tp <- sum(truth & pred); fp <- sum(!truth & pred); fn <- sum(truth & !pred)
  c(n = length(truth), n_true = sum(truth), n_false = sum(!truth), n_pred = sum(pred),
    tp = tp, fp = fp, fn = fn, tn = sum(!truth & !pred), n_union = tp + fp + fn,
    tp_grouped = sum(truth & pred & grouped))
}

# Instance labels before the background step (one per row, 0 = none, at the
# row coordinates `xyz`) against those after it (`after`, labels of the rows
# kept, at `xyz_after`). A row's label after the step is the label kept at its
# coordinates, 0 when none is; coordinates that carry two labels after the
# step are ambiguous and not compared.
ss_background_compare <- function(xyz, before, xyz_after, after) {
  A <- data.table(x = xyz_after[, 1], y = xyz_after[, 2], z = xyz_after[, 3],
                  lab = as.integer(after))[
    , .(lab = lab[1], amb = uniqueN(lab) > 1L), by = .(x, y, z)]
  B <- data.table(x = xyz[, 1], y = xyz[, 2], z = xyz[, 3])
  m <- A[B, on = .(x, y, z)]                       # one row per row of B, in order
  lab <- fifelse(is.na(m$lab), 0L, m$lab); amb <- !is.na(m$amb) & m$amb
  c(rows = length(before), changed = sum(!amb & lab != before), ambiguous = sum(amb),
    orphan_after = nrow(A[!B, on = .(x, y, z)]),
    inst_before = length(unique(before[before > 0])), inst_after = length(unique(after)))
}

# Pooled ratios of summed counts with percentile intervals over plot
# resamples. `counts`: one row per plot with the count columns, rownames as
# in W (mt_plot_weights). Returns measure, estimate, lower, upper.
ss_pooled <- function(counts, W, ratios) {
  M <- as.matrix(counts[rownames(W), unique(unlist(ratios)), drop = FALSE])
  if (anyNA(M)) stop("Counts are missing for a resampled plot")
  tot <- colSums(M); bt <- crossprod(W, M)
  do.call(rbind, lapply(names(ratios), function(k) {
    r <- ratios[[k]]
    cbind(data.frame(measure = k, estimate = tot[[r[1]]] / tot[[r[2]]]),
          mt_interval(bt[, r[1]] / bt[, r[2]])[c("lower", "upper")])
  }))
}

# Pooled ratios without intervals (per site).
ss_ratio <- function(counts, ratios) {
  tot <- colSums(as.matrix(counts[, unique(unlist(ratios)), drop = FALSE]))
  vapply(ratios, function(r) tot[[r[1]]] / tot[[r[2]]], numeric(1))
}
