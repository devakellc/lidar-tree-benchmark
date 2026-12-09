# CanopyRS imagery arm: pure helpers for crops, checks, the box-to-tree-top
# adapter and the diagnostics (docs/canopyrs-arm-protocol.md). No I/O beyond
# the arguments, no network, no model code. Sourced after sweep_lib.R and
# model_bench_lib.R by the arm's drivers and by tests/testthat.

CR_HALF     <- 100       # crop half-width, m
CR_GRID     <- 0.1       # mosaic pixel, m
CR_TOL      <- 4         # matching radius, m
CR_EDGE     <- 0.05      # edge band, share of tile width (presets, line 12)
CR_SCORING_COMMIT <- "53e4d924da9c968d5cde327c91121e2ece6ba131"
# The upstream presets (canopyrs/config/pipelines/*, lines 4 to 6 and 10 to 11).
CR_PRESETS <- list(
  multi    = list(tile_px = 1777L, overlap = 0.75, res = 0.045, score = 0.5, nms = 0.7,
                  preset = "preset_det_multi_NQOS_dino_swinL.yaml",
                  config = "dino_swinL_multi_NQOS.yaml"),
  selvabox = list(tile_px = 1333L, overlap = 0.75, res = 0.06, score = 0.4, nms = 0.55,
                  preset = "preset_det_single_S_dino_r50.yaml",
                  config = "dino_r50_single_S.yaml"))
# The ten repeat plots (protocol, "Failures, re-runs and repeatability").
CR_REPEAT_PLOTS <- c("SJER_050", "SJER_053", "SOAP_031", "SOAP_048", "TEAK_044",
                     "TEAK_046", "WREF_002", "WREF_080", "ABBY_067", "ABBY_062")
# The arm's own files under scripts/, which check 2 accepts beside the pinned
# benchmark code. Every file there whose name contains "canopyrs" must be
# listed (a test keeps the two from drifting apart).
CR_OWN_SCRIPTS <- c("analyze_canopyrs.R", "canopyrs_checks.R", "canopyrs_configs.R", "canopyrs_crops.R",
                    "canopyrs_lib.R", "canopyrs_manifest.R", "canopyrs_report_tables.R",
                    "detect_canopyrs_sweep.R", "inventory_canopyrs_sources.py")
CR_SHORT_PLOTS <- c("TEAK_015", "TEAK_043", "ABBY_003", "ABBY_023", "ABBY_076")
# The smoke-test square (UTM 11N), inside 2021_SOAP_5_296000_4100000_image.tif.
CR_SMOKE <- c(xmin = 296100, xmax = 296300, ymin = 4100250, ymax = 4100450)

## ---- crop window -------------------------------------------------------------
# A square of half-width `half` around (cx, cy), edges moved outward to the grid.
# The epsilon keeps a coordinate already on the grid where it is.
cr_window <- function(cx, cy, half = CR_HALF, grid = CR_GRID) {
  eps <- 1e-6
  c(xmin = floor((cx - half) / grid + eps) * grid, xmax = ceiling((cx + half) / grid - eps) * grid,
    ymin = floor((cy - half) / grid + eps) * grid, ymax = ceiling((cy + half) / grid - eps) * grid)
}

# The scoring window of a plot: the core widened by the matching radius.
cr_scoring_window <- function(cx, cy, core_half, tol = CR_TOL)
  c(xmin = cx - core_half - tol, xmax = cx + core_half + tol,
    ymin = cy - core_half - tol, ymax = cy + core_half + tol)

# Tile extents (a matrix or data.frame with xmin, xmax, ymin, ymax) that
# overlap a window.
cr_tiles_hit <- function(ext, w)
  which(ext[, "xmin"] < w[["xmax"]] & ext[, "xmax"] > w[["xmin"]] &
          ext[, "ymin"] < w[["ymax"]] & ext[, "ymax"] > w[["ymin"]])

# Shortfall on each side: how far the crop's extent (the bounding box of the
# tiles inside the window, as dt2_window() returns it) falls short of the
# window. A gap that does not reach across a side (a missing tile corner) leaves
# the extent whole; it shows as zero-filled pixels, whose extent the driver
# records with cr_zero_extent().
cr_shortfall <- function(crop, w) {
  s <- c(west = crop[["xmin"]] - w[["xmin"]], east = w[["xmax"]] - crop[["xmax"]],
         south = crop[["ymin"]] - w[["ymin"]], north = w[["ymax"]] - crop[["ymax"]])
  round(pmax(s, 0), 6)
}

# Extent of the zero-filled pixels of a crop, from a logical matrix (rows from
# the top) of pixels no tile covers; NULL when there are none.
cr_zero_extent <- function(na, crop, grid = CR_GRID) {
  if (!any(na)) return(NULL)
  r <- which(rowSums(na) > 0); k <- which(colSums(na) > 0)
  c(xmin = crop[["xmin"]] + (min(k) - 1) * grid, xmax = crop[["xmin"]] + max(k) * grid,
    ymin = crop[["ymax"]] - max(r) * grid, ymax = crop[["ymax"]] - (min(r) - 1) * grid)
}

# Is a window wholly inside the union of tile extents? Checked on a grid of
# probe points no further apart than `step` m, the window's corners included.
cr_inside <- function(ext, w, step = 0.5) {
  xs <- unique(c(seq(w[["xmin"]], w[["xmax"]], by = step), w[["xmax"]]))
  ys <- unique(c(seq(w[["ymin"]], w[["ymax"]], by = step), w[["ymax"]]))
  g <- expand.grid(x = xs, y = ys)
  hit <- cr_tiles_hit(ext, w)
  if (!length(hit)) return(FALSE)
  all(vapply(seq_len(nrow(g)), function(i) any(
    ext[hit, "xmin"] <= g$x[i] & ext[hit, "xmax"] >= g$x[i] &
      ext[hit, "ymin"] <= g$y[i] & ext[hit, "ymax"] >= g$y[i]), logical(1)))
}

## ---- tile geometry of a preset ------------------------------------------------
# Resampled length in pixels, as geodataset's read_raster: scale factors from the
# target resolution, then int(length_px * scale).
cr_resampled_px <- function(length_px, res, src_res = CR_GRID) {
  target <- ceiling(round(length_px * src_res / res, 6))
  as.integer(floor(length_px * (target / length_px) + 1e-9))
}
# Tile starts along one axis, as geodataset's RasterTilerizer._create_tiles
# lays them out at 423b649 (geodataset/tilerize/raster_tilerizer.py lines 171
# to 256; protocol amendment 8). Columns: every multiple of the step below the
# width (lines 189 and 236), so the last tiles run far past the east edge.
# Rows: row 0, then each multiple of the step while rows remain to be read
# into its rolling buffer (lines 206 to 215): a row start r > 0 is used only
# if r + (tile - step) < height, so the last row of tiles ends less than one
# step past the south edge.
cr_tile_starts <- function(npx, tile_px, overlap, axis = c("col", "row")) {
  axis <- match.arg(axis)
  step <- as.integer(floor((1 - overlap) * tile_px))
  s <- seq.int(0L, npx - 1L, by = step)
  if (axis == "row") s <- s[s == 0L | s + (tile_px - step) < npx]
  s
}

# Along one axis of a crop: the clearance (m) between the scoring window
# [lo, hi] (metres from the crop's near edge) and the kept area of every tile
# that runs past the crop's far edge, and the fewest tiles made wholly of
# imagery whose kept area holds a window point. Negative clearance fails.
cr_axis_clearance <- function(length_px, lo, hi, preset, axis = "col") {
  p <- CR_PRESETS[[preset]]
  npx <- cr_resampled_px(length_px, p$res)
  starts <- cr_tile_starts(npx, p$tile_px, p$overlap, axis)
  band <- CR_EDGE * p$tile_px * p$res
  size <- p$tile_px * p$res
  padded <- starts[starts + p$tile_px > npx] * p$res
  far <- if (length(padded)) min(padded + band) - hi else Inf
  full <- starts[starts + p$tile_px <= npx] * p$res
  probes <- seq(lo, hi, length.out = 25)
  cover <- vapply(probes, function(v) sum(full + band <= v & v <= full + size - band), numeric(1))
  list(npx = npx, tiles = length(starts), clearance = min(far, lo - band),
       min_cover = min(cover))
}

# Both axes of a crop. `crop` holds the crop's extent, `sw` the scoring window.
# The tilerizer starts at the crop's top-left corner: x from xmin, y from ymax.
cr_clearance <- function(crop, sw, preset) {
  nx <- round((crop[["xmax"]] - crop[["xmin"]]) / CR_GRID)
  ny <- round((crop[["ymax"]] - crop[["ymin"]]) / CR_GRID)
  ax <- cr_axis_clearance(nx, sw[["xmin"]] - crop[["xmin"]], sw[["xmax"]] - crop[["xmin"]], preset, "col")
  ay <- cr_axis_clearance(ny, crop[["ymax"]] - sw[["ymax"]], crop[["ymax"]] - sw[["ymin"]], preset, "row")
  data.frame(preset = preset, tiles = ax$tiles * ay$tiles,
             clearance = min(ax$clearance, ay$clearance),
             min_cover = min(ax$min_cover, ay$min_cover), stringsAsFactors = FALSE)
}

## ---- skipped tiles ----------------------------------------------------------------
# Expected tile grid (pixel offsets of each tile's top-left corner, laid out as
# cr_tile_starts() describes) against the tiles the tilerizer wrote (same
# columns). Returns the tiles skipped by the mostly-empty rule with their kept
# area in crop metres and whether it overlaps the scoring window.
cr_skipped_tiles <- function(crop, sw, preset, written) {
  p <- CR_PRESETS[[preset]]
  nx <- cr_resampled_px(round((crop[["xmax"]] - crop[["xmin"]]) / CR_GRID), p$res)
  ny <- cr_resampled_px(round((crop[["ymax"]] - crop[["ymin"]]) / CR_GRID), p$res)
  g <- expand.grid(col = cr_tile_starts(nx, p$tile_px, p$overlap, "col"),
                   row = cr_tile_starts(ny, p$tile_px, p$overlap, "row"))
  key <- paste(g$col, g$row)
  sk <- g[!key %in% paste(written$col, written$row), , drop = FALSE]
  if (!nrow(sk)) return(cbind(sk, overlaps_window = logical(0)))
  band <- CR_EDGE * p$tile_px * p$res
  x0 <- crop[["xmin"]] + sk$col * p$res + band; x1 <- crop[["xmin"]] + (sk$col + p$tile_px) * p$res - band
  y1 <- crop[["ymax"]] - sk$row * p$res - band; y0 <- crop[["ymax"]] - (sk$row + p$tile_px) * p$res + band
  sk$overlaps_window <- x0 < sw[["xmax"]] & x1 > sw[["xmin"]] & y0 < sw[["ymax"]] & y1 > sw[["ymin"]]
  sk
}

## ---- checks -------------------------------------------------------------------------
# Check 2: `pinned` and `disk` are named character vectors of git blob hashes
# (names: paths). Every pinned file must be on disk with the same hash; files on
# disk that the commit lacks must be the arm's own (`own`).
cr_code_check <- function(pinned, disk, own = character()) {
  missing <- setdiff(names(pinned), names(disk))
  common <- intersect(names(pinned), names(disk))
  changed <- common[pinned[common] != disk[common]]
  extra <- setdiff(names(disk), names(pinned))
  list(ok = !length(missing) && !length(changed) && all(extra %in% own),
       missing = missing, changed = changed, extra = extra,
       unexpected = setdiff(extra, own))
}

# Check 5: tile signatures now against those a manifest recorded.
cr_signature_check <- function(now, recorded) {
  list(ok = setequal(now, recorded) && !anyDuplicated(now),
       new = setdiff(now, recorded), gone = setdiff(recorded, now))
}

# The null reproduction: per-plot mean counts against the paper's, to `tol`,
# and the sums. `new` and `paper` hold site, plot, detector and the count
# columns, one row per cell of variant "null" (mean over the shifts).
CR_NULL_COUNTS <- c("n_ref", "n_det", "TP", "tp_core")
cr_null_compare <- function(new, paper, tol = 1e-6) {
  key <- c("site", "plot", "detector")
  m <- merge(new[, c(key, CR_NULL_COUNTS)], paper[, c(key, CR_NULL_COUNTS)],
             by = key, suffixes = c("", "_paper"), all = TRUE)
  d <- vapply(CR_NULL_COUNTS, function(k) abs(m[[k]] - m[[paste0(k, "_paper")]]), numeric(nrow(m)))
  d <- matrix(d, nrow = nrow(m))
  bad <- m[!stats::complete.cases(d) | apply(d, 1, max) > tol, , drop = FALSE]
  sums <- do.call(rbind, lapply(split(m, m$detector), function(x) data.frame(
    detector = x$detector[1], plots = nrow(x),
    t(vapply(CR_NULL_COUNTS, function(k) sum(x[[k]]), numeric(1))),
    t(setNames(vapply(CR_NULL_COUNTS, function(k) sum(x[[paste0(k, "_paper")]]), numeric(1)),
               paste0(CR_NULL_COUNTS, "_paper"))), check.names = FALSE)))
  list(ok = !nrow(bad), bad = bad, sums = sums)
}
# The sums the protocol states (secondary analysis 6).
CR_NULL_SUMS <- data.frame(detector = c("deepforest", "detectree2"), n_ref = c(2525, 2525),
                           n_det = c(3197.255, 1544.345), TP = c(1008.315, 551.995),
                           tp_core = c(890.975, 479.900))

# Check 9: per cell, the reference counts of every arm agree, and n_ref equals
# the population's stem count. `rows` are result rows of several detectors.
CR_REF_COLS <- c("n_ref", paste0("n_", c("dominant", "codominant", "intermediate", "suppressed",
                                       "h_short", "h_mid", "h_tall")))
cr_reference_check <- function(rows, pop_counts) {
  rows <- as.data.frame(rows)
  cols <- intersect(CR_REF_COLS, names(rows))
  key <- paste(rows$site, rows$plot, sep = "::")
  bad <- unique(unlist(lapply(split(seq_len(nrow(rows)), key), function(i) {
    x <- rows[i, cols, drop = FALSE]
    if (nrow(unique(x)) > 1) key[i[1]] else NULL
  })))
  expect <- pop_counts[key]
  off <- unique(key[is.na(expect) | rows$n_ref != expect])
  list(ok = !length(bad) && !length(off), differ_across_arms = bad, differ_from_population = off)
}

## ---- boxes to tree tops -------------------------------------------------------------
# The adapter: the cached box centres of one plot (x, y, score, w_m, h_m) kept
# within the core half-width plus the radius, as the DeepForest arm keeps them,
# then boxes_to_dets() (scripts/coverage_lib.R) for the apex heights.
cr_plot_boxes <- function(boxes, cx, cy, core_half, tol = CR_TOL) {
  if (is.null(boxes) || !nrow(boxes)) return(boxes)
  boxes[abs(boxes$x - cx) <= core_half + tol & abs(boxes$y - cy) <= core_half + tol, , drop = FALSE]
}

## ---- diagnostics ------------------------------------------------------------------
# Cap: per tile of the detector-stage file, boxes saved and the lowest score;
# the cap bound when that lowest score is at or above the preset's threshold.
cr_cap <- function(tile, score, threshold) {
  if (!length(tile)) return(data.frame(tile = character(), boxes = integer(),
                                       min_score = numeric(), cap_bound = logical()))
  s <- split(score, tile)
  data.frame(tile = names(s), boxes = lengths(s), min_score = vapply(s, min, numeric(1)),
             cap_bound = vapply(s, min, numeric(1)) >= threshold, row.names = NULL,
             stringsAsFactors = FALSE)
}

# Near-duplicates: pairs of boxes whose centres lie less than `d` m apart.
cr_near_pairs <- function(x, y, d = 1) {
  n <- length(x)
  if (n < 2) return(0L)
  o <- order(x); x <- x[o]; y <- y[o]
  k <- 0L
  for (i in seq_len(n - 1)) {
    j <- i + 1L
    while (j <= n && x[j] - x[i] < d) {
      if (sqrt((x[j] - x[i])^2 + (y[j] - y[i])^2) < d) k <- k + 1L
      j <- j + 1L
    }
  }
  k
}

# Repeatability: boxes of two passes paired one to one by greedy_match()
# (scripts/sweep_lib.R) on their centres, tolerance `tol`, no height gate.
cr_repeat_pairs <- function(a, b, tol = 1) {
  m <- greedy_match(a$x, a$y, b$x, b$y, tol)
  i <- which(m > 0)
  d <- sqrt((a$x[i] - b$x[m[i]])^2 + (a$y[i] - b$y[m[i]])^2)
  data.frame(boxes_1 = nrow(a), boxes_2 = nrow(b), pairs = length(i),
             unpaired_1 = nrow(a) - length(i), unpaired_2 = nrow(b) - length(i),
             max_dist = if (length(d)) max(d) else NA_real_,
             p95_dist = if (length(d)) unname(stats::quantile(d, 0.95, type = 7)) else NA_real_)
}

## ---- guards on the detector outputs ---------------------------------------------
# The runner (gpu/canopyrs-sm120/run_canopyrs.py, kept as it ran) exits 0 after
# a full pass even when plots failed, and writes an empty detector-box file when
# the detector component's GeoPackage is missing. These guards make the
# analysis refuse both, so that no diagnostic can pass on nothing.

# Plots of `plots` without a successful attempt in pass `pass` of attempts.csv.
cr_attempts_missing <- function(attempts, plots, pass = 1) {
  ok <- attempts$plot[as.character(attempts$pass) == as.character(pass) & attempts$status == "ok"]
  setdiff(plots, ok)
}

# The detector-box file must name exactly the tiles the tilerizer wrote, and
# at least one.
cr_tiles_match <- function(detector_tiles, written_tiles) {
  length(written_tiles) > 0 && !anyDuplicated(written_tiles) &&
    setequal(unique(detector_tiles), written_tiles)
}

# The runner keeps `aggregator_score` (falling back to `detector_score` when it
# is absent). With one score of weight 1.0 the two must be equal, and the cached
# box scores must equal them, in the same order.
cr_scores_equal <- function(aggregator, detector, cached, tol = 1e-6) {
  length(aggregator) == length(detector) && length(aggregator) == length(cached) &&
    !anyNA(aggregator) && !anyNA(detector) &&
    all(abs(aggregator - detector) <= tol) && all(abs(cached - aggregator) <= tol)
}

# Scoring windows (plot core plus the matching radius) that cross a seam of the
# 1 km mosaic tiles, which the DeepForest arm predicted on one at a time.
cr_straddles_seam <- function(cx, cy, core_half, tol = CR_TOL, tile = 1000) {
  h <- core_half + tol
  floor((cx - h) / tile) != floor((cx + h) / tile) | floor((cy - h) / tile) != floor((cy + h) / tile)
}

# Readings are attached to the primary contrasts only.
cr_reading <- function(kind, lower, upper) {
  r <- ifelse(lower > 0, "higher", ifelse(upper < 0, "lower", "no measurable difference"))
  ifelse(kind == "primary", r, "")
}
