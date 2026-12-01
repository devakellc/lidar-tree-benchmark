#!/usr/bin/env Rscript
# Shared bridge for the NEON model benchmark (#B2). Sourced by every model arm.
# Provides: reduce_instances (universal predictions->detections collapse),
# crown_diameter_table (optional side metric), seed_for + frozen_clip
# (deterministic two-variant clip provider), pool + equal_set_guard (canonical
# pooling), assert_detection_contract (scorer-contract conformance harness).
suppressMessages({ library(data.table); library(lidR); library(terra)
                   library(jsonlite) })
.spatial_ofile <- tryCatch(sys.frame(1)$ofile, error = function(e) NULL)
.spatial_source <- Find(file.exists, c(
  if (!is.null(.spatial_ofile)) file.path(dirname(.spatial_ofile), "neon_spatial_lib.R"),
  file.path("scripts", "neon_spatial_lib.R"),
  file.path("..", "..", "scripts", "neon_spatial_lib.R")))
if (!length(.spatial_source)) stop("neon_spatial_lib.R not found")
source(.spatial_source[1], local = TRUE)
source(file.path(dirname(.spatial_source[1]), "neon_reference_support_lib.R"), local = TRUE)
source(file.path(dirname(.spatial_source[1]), "site_extension_lib.R"), local = TRUE)
rm(.spatial_source, .spatial_ofile)

## ---- universal reducer: labelled points -> data.frame(x,y,z) -------------
# pts: data.frame/data.table with coordinate columns (default X,Y,Z) and an
# instance-id column (default "crown_id"; NA = unassigned, dropped). Apex per
# instance = its max-Z point. Returns a base data.frame with exactly x,y,z.
reduce_instances <- function(pts, id_col = "crown_id",
                             x = "X", y = "Y", z = "Z") {
  empty <- data.frame(x = numeric(), y = numeric(), z = numeric())
  dt <- as.data.table(pts)
  if (!nrow(dt) || !id_col %in% names(dt)) return(empty)
  dt <- dt[!is.na(dt[[id_col]]), c(x, y, z, id_col), with = FALSE]
  if (!nrow(dt)) return(empty)
  setnames(dt, c(x, y, z, id_col), c("X", "Y", "Z", "ID"))
  ap <- dt[, .(x = X[which.max(Z)], y = Y[which.max(Z)], z = max(Z)), by = ID]
  data.frame(x = ap$x, y = ap$y, z = ap$z)
}

## ---- cross-block apex-cluster dedup (#M8) --------------------------------
# Stacked per-cylinder labelled points (block, inst, X, Y, Z; inst 0/NA =
# unassigned) -> the SAME table relabelled with a globally-consistent integer
# `global_id`. Per (block, inst) apex (max-Z); union-find over apexes restricted
# to pairs in DIFFERENT blocks within horizontal `merge_tol` (so the model's own
# within-cylinder over-segmentation is NEVER laundered). The driver then calls
# reduce_instances(id_col = "global_id"). Returns a 0-row frame (with global_id)
# when nothing is assigned.
dedup_blocks <- function(pts, merge_tol = 2.0, block = "block", id = "inst",
                         x = "X", y = "Y", z = "Z") {
  empty <- data.frame(block = integer(), inst = integer(), X = numeric(),
                      Y = numeric(), Z = numeric(), global_id = integer())
  dt <- as.data.table(pts)
  if (!nrow(dt) || !all(c(block, id, x, y, z) %in% names(dt))) return(empty)
  ids <- dt[[id]]
  dt <- dt[!is.na(ids) & ids != 0, c(block, id, x, y, z), with = FALSE]
  if (!nrow(dt)) return(empty)
  setnames(dt, c(block, id, x, y, z), c("block", "inst", "X", "Y", "Z"))
  dt[, key := .GRP, by = .(block, inst)]
  ap <- dt[, .(blk = block[1L], cx = X[which.max(Z)], cy = Y[which.max(Z)]),
           by = key][order(key)]
  n <- nrow(ap)
  parent <- seq_len(n)
  find <- function(i) { r <- i; while (parent[r] != r) r <- parent[r]
                        while (parent[i] != r) { nx <- parent[i]; parent[i] <<- r; i <- nx }
                        r }
  if (n > 1L) for (i in seq_len(n - 1L)) for (j in (i + 1L):n)
    if (ap$blk[i] != ap$blk[j] &&
        (ap$cx[i] - ap$cx[j])^2 + (ap$cy[i] - ap$cy[j])^2 <= merge_tol^2) {
      ri <- find(i); rj <- find(j); if (ri != rj) parent[rj] <- ri
    }
  roots <- vapply(seq_len(n), find, integer(1))
  ap[, global_id := match(roots, sort(unique(roots)))]
  dt <- merge(dt, ap[, .(key, global_id)], by = "key")
  dt[, key := NULL]
  as.data.frame(dt)
}

## ---- optional crown-diameter side metric (NOT in the detection contract) -
# Per instance: d_eq = 2*sqrt(area/pi) from the 2-D convex hull area;
# d_caliper = max pairwise distance among the instance's points. Both NA when
# the instance has fewer than `min_pts` points (a diameter over a few points is
# noise). Returns data.frame(id, n_pts, d_eq, d_caliper).
crown_diameter_table <- function(pts, id_col = "crown_id", min_pts = 5) {
  dt <- as.data.table(pts)
  dt <- dt[!is.na(dt[[id_col]])]
  if (!nrow(dt)) return(data.frame(id = integer(), n_pts = integer(),
                                   d_eq = numeric(), d_caliper = numeric()))
  setnames(dt, id_col, "ID")
  one <- function(s) {
    n <- nrow(s)
    if (n < min_pts) return(list(n_pts = n, d_eq = NA_real_, d_caliper = NA_real_))
    h  <- grDevices::chull(s$X, s$Y)
    hx <- s$X[h]; hy <- s$Y[h]
    area <- abs(sum(hx * c(hy[-1], hy[1]) - c(hx[-1], hx[1]) * hy)) / 2
    cal  <- max(dist(cbind(s$X, s$Y)))
    list(n_pts = n, d_eq = 2 * sqrt(area / pi), d_caliper = cal)
  }
  res <- dt[, one(.SD), by = ID, .SDcols = c("X", "Y")]
  data.frame(id = res$ID, n_pts = res$n_pts, d_eq = res$d_eq,
             d_caliper = res$d_caliper)
}

## ---- per-instance apex keyed by instance id ------------------------------
# Like reduce_instances, but KEEPS the instance id so the apex can be joined
# back to crown_diameter_table (keyed by id) after matching. Apex per instance =
# its max-Z point. Returns data.frame(id, x, y, z); 0-row frame when empty.
instance_apex <- function(pts, id_col = "crown_id",
                          x = "X", y = "Y", z = "Z") {
  empty <- data.frame(id = integer(), x = numeric(), y = numeric(),
                      z = numeric())
  dt <- as.data.table(pts)
  if (!nrow(dt) || !id_col %in% names(dt)) return(empty)
  dt <- dt[!is.na(dt[[id_col]]), c(id_col, x, y, z), with = FALSE]
  if (!nrow(dt)) return(empty)
  setnames(dt, c(id_col, x, y, z), c("ID", "X", "Y", "Z"))
  ap <- dt[, .(x = X[which.max(Z)], y = Y[which.max(Z)], z = max(Z)), by = ID]
  data.frame(id = ap$ID, x = ap$x, y = ap$y, z = ap$z)
}

## ---- FF3D dedup -> crown-diameter glue (#M8 / #34) -----------------------
# Stacked per-cylinder labelled points (block, inst, X, Y, Z) -> the cross-block
# deduped table (dedup_blocks, global_id) -> the SAME two crown artefacts the
# 3-D arm derives from a single labelling, keyed by `global_id`:
#   $diam : crown_diameter_table(id_col = "global_id", min_pts)
#   $apex : instance_apex(id_col = "global_id")
# dedup_blocks merges cross-block apex duplicates ONLY (never launders the
# model's within-cylinder over-segmentation), so the diameters are per-tree
# (one row per global_id), not per-cylinder. Returns 0-row $diam/$apex when
# nothing is assigned. The driver feeds $diam + $apex straight into
# score_crowns_against_field; the test asserts per-global_id diameters.
ff3d_crown_table <- function(pts, merge_tol = 2.0, min_pts = 5) {
  rel <- dedup_blocks(pts, merge_tol = merge_tol)
  list(diam = crown_diameter_table(rel, id_col = "global_id", min_pts = min_pts),
       apex = instance_apex(rel, id_col = "global_id"))
}

## ---- crown-diameter scoring glue (#30) -----------------------------------
# Pure helper shared by the 3-D crown-diameter arms (Li 2012 / ptrees / AMS3D)
# and reusable by any point-instance segmenter. Given:
#   diam_table : crown_diameter_table() output (id, n_pts, d_eq, d_caliper)
#   apex       : instance_apex() output (id, x, y, z) -- the matching geometry
#   stems      : field stems (individualID, E, N, height, crown_class) already
#                restricted to the plot core
#   field_cd   : per-stem field crown diameter (individualID, maxCrownDiameter,
#                ninetyCrownDiameter)
#   tol        : matching radius (m)
# Matches each instance apex to a field stem with greedy_match (global
# nearest-distance 1:1 + the SAME height-consistency gate as the detection
# arms), joins each matched stem's diameter table row and field crown diameter,
# and returns the canonical crown-metrics rows. d_eq / d_caliper carry through
# verbatim (NA when the instance fell below crown_diameter_table's min_pts);
# area is the equivalent-circle area implied by d_eq (NA when d_eq is NA). algo
# and site/plot are stamped by the caller-supplied values. Returns a 0-row
# canonical frame when nothing matches. greedy_match is provided by sweep_lib.R
# (sourced alongside this lib in every arm).
CROWN_COLS <- c("site", "plot", "algo", "crown_class", "individualID",
                "d_eq", "d_caliper", "area", "field_maxCD", "field_ninetyCD")
score_crowns_against_field <- function(diam_table, apex, stems, field_cd,
                                       tol = 4, site = NA_character_,
                                       plot = NA_character_, algo = NA_character_) {
  empty <- data.frame(site = character(), plot = character(), algo = character(),
                      crown_class = character(), individualID = character(),
                      d_eq = numeric(), d_caliper = numeric(), area = numeric(),
                      field_maxCD = numeric(), field_ninetyCD = numeric(),
                      stringsAsFactors = FALSE)
  if (is.null(apex) || !nrow(apex) || is.null(stems) || !nrow(stems))
    return(empty)
  # match field stems -> instance apexes (position tol + height gate); m[i] is
  # the apex-row index matched to stem i (0 = unmatched), mirroring the CHM arm.
  m <- greedy_match(stems$E, stems$N, apex$x, apex$y, tol,
                    az = stems$height, bz = apex$z)
  matched <- which(m > 0)
  if (!length(matched)) return(empty)
  dt <- if (!is.null(diam_table) && nrow(diam_table))
    as.data.table(diam_table) else NULL
  fc <- as.data.table(field_cd)
  rows <- lapply(matched, function(si) {
    a_id <- apex$id[m[si]]
    de <- NA_real_; dc <- NA_real_
    if (!is.null(dt)) { r <- dt[dt$id == a_id, ]
      if (nrow(r)) { de <- r$d_eq[1]; dc <- r$d_caliper[1] } }
    iid <- stems$individualID[si]
    fr  <- fc[fc$individualID == iid, ]
    data.frame(site = site, plot = plot, algo = algo,
               crown_class = stems$crown_class[si], individualID = iid,
               d_eq = de, d_caliper = dc,
               area = if (is.finite(de)) pi * (de / 2)^2 else NA_real_,
               field_maxCD = if (nrow(fr)) fr$maxCrownDiameter[1] else NA_real_,
               field_ninetyCD = if (nrow(fr)) fr$ninetyCrownDiameter[1] else NA_real_,
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  out[, CROWN_COLS, drop = FALSE]
}

## ---- deterministic seed from a (site, plot, rung) key --------------------
# Maps the key string to a stable non-negative 31-bit integer (FNV-1a), so
# decimation is reproducible across arms and runs without external deps.
# All key characters are ASCII (0-127), so XOR only touches the low 7 bits;
# h is kept as a double with %% 2^32 wrapping to avoid R's signed int32 limits.
# A non-zero `salt` draws an independent realization (decimation-noise
# replicates); salt 0 keeps the key, and so every seed, unchanged.
seed_for <- function(site, plot, rung, salt = 0L) {
  key <- paste(site, plot, ifelse(is.na(rung), "native", rung), sep = "|")
  if (!identical(as.integer(salt), 0L)) key <- paste(key, as.integer(salt), sep = "|")
  h <- 2166136261                                  # FNV offset basis (uint32)
  for (b in utf8ToInt(key)) {
    h_low <- as.integer(h %% 128)
    h <- ((h - h_low + bitwXor(h_low, as.integer(b))) * 16777619) %% 2^32
  }
  as.integer(h %% 2^31)
}

## ---- canonical on-disk path for a frozen (site, plot, rung) cell ----------
# SINGLE source of truth for the frozen-clip directory layout, shared by the
# writer (frozen_clip) and every reader (e.g. crown_metrics_sweep's
# frdens_by_rung). out_root is whatever the caller passed to frozen_clip (the
# detection ladder passes d/neon/<SITE>/frozen, so the realized layout is
# out_root/<SITE>/<plot>/<rung> -- the site segment intentionally appears under
# out_root). rung = NA (or "native") collapses to the "native" segment, exactly
# as frozen_clip writes it. Keeping both sides on this one helper means a reader
# path can never silently drift from the writer path again (the bug that left
# the issue #33 density-robustness PNGs un-emitted).
frozen_dir <- function(out_root, site, plot, rung) {
  seg <- if (length(rung) != 1L || is.na(rung) || identical(rung, "native"))
    "native" else as.character(rung)
  file.path(out_root, site, plot, seg)
}

## ---- frozen clip provider: one decimated set -> two variants + DTM -------
# Decimates the plot clip ONCE (seeded by site/plot/rung), then derives both the
# raw-with-ground and the normalized variant from that SAME decimated set, plus
# a TIN DTM and a JSON manifest. Caches under out_root; reuses on re-call.
# rung = NA means native (no decimation). Returns a list with file paths +
# densities, or NULL if the clip is unusable. lidR runs single-threaded here:
# the TIN normalization of a dense native clip differs by up to about 1 cm
# between thread counts, so the bytes would otherwise depend on the machine.
# The clip is made canonical before decimation, because seeded sampling picks
# points by position: repeated reads of one tile region can return gpstime one
# ulp apart, which reorders a gpstime-sorted clip. Coordinates are snapped to
# the LAS grid, gpstime is rounded to the microsecond and points are sorted by
# gpstime, return number and X, Y, Z (unique in NEON clips). Keeping time order
# first keeps the LAZ files about 40% smaller than a purely spatial order.
# A sealed root (frozen_sealed) is read-only: cells come from frozen_read,
# never from the catalog, so every arm reads the bytes the freeze recorded.
FROZEN_LIDR_THREADS <- 1L
FROZEN_POINT_ORDER <- c("gpstime", "ReturnNumber", "X", "Y", "Z")
frozen_canonical <- function(las) {               # modifies las@data by reference
  lidR::las_quantize(las, by_reference = TRUE)
  if ("gpstime" %in% names(las@data))
    data.table::set(las@data, j = "gpstime", value = round(las@data$gpstime, 6))
  data.table::setorderv(las@data, intersect(FROZEN_POINT_ORDER, names(las@data)))
  invisible(las)
}
# Whole-pulse thinning, the alternative to thinning single returns
# (freeze_clips.R THIN=pulses). Point thinning (lidR::homogenize) keeps
# round(rung * res^2) single returns of each 5 m cell, from about as many
# pulses as points, so a thinned cloud samples more lines of sight than its
# first-return density says; a sparse acquisition records every return of
# fewer pulses. Here each pulse belongs to the 5 m cell of its first point,
# every cell keeps the same number of pulses, q in expectation (capped by the
# pulses it holds), and every return of a kept pulse is kept, wherever it
# falls. q is set so that the clip keeps as many pulses as point thinning
# keeps first returns in expectation (a cell of N points and F first returns
# keeps min(N, round(rung * res^2)) * F / N of them), so the pulse density of
# the pulse-thinned clip is the first-return density that labels the
# point-thinned level, and the schemes differ in the lines of sight. A pulse
# whose first return is missing from the clip (1 to 2% in the NEON clips,
# mostly pulses at the clip edge) counts as a pulse, so the clip's
# first-return density falls that much short of the point-thinned clip's. A fractional q is rounded per cell at random,
# so its expectation holds. The grid is aligned to multiples of `res`, as
# homogenize's is. Pulses are runs of equal GPS time in the time-sorted
# canonical clip (lidR::retrieve_pulses); a clip whose times do not separate
# pulses, where more than `max_merged` of the pulses hold several first
# returns (the 2021 SOAP and TEAK tiles), is refused. Draws from the caller's
# RNG state (frozen_clip seeds it).
FROZEN_THINNING <- c("returns", "pulses")
frozen_thin_pulses <- function(las, rung, res = 5, max_merged = 0.01) {
  if (!"gpstime" %in% names(las@data)) stop("Pulse thinning needs GPS time")
  las <- lidR::retrieve_pulses(las)          # stable sort by time: canonical order kept
  D <- las@data
  pid <- D$pulseID
  first <- D$ReturnNumber == 1L
  firsts <- tabulate(pid[first], nbins = max(pid))
  merged <- sum(firsts > 1L) / max(1L, sum(firsts > 0L))
  if (merged > max_merged)
    stop(sprintf("GPS time does not separate pulses: %.1f%% of pulses hold several first returns",
                 100 * merged))
  # First returns that point thinning at the rung keeps in expectation.
  cell_pt <- paste(floor(D$X / res), floor(D$Y / res))
  n_pt <- table(cell_pt)
  f_pt <- table(factor(cell_pt[first], levels = names(n_pt)))
  quota <- round(rung * res^2)
  expected_first <- sum(pmin(as.numeric(n_pt), quota) * as.numeric(f_pt) / as.numeric(n_pt))
  # Pulses per cell by their first point, in canonical order; the uniform
  # quota q that keeps expected_first of them.
  anchor <- !duplicated(pid)
  cell <- paste(floor(D$X[anchor] / res), floor(D$Y[anchor] / res))
  by_cell <- split(pid[anchor], factor(cell, levels = unique(cell)))
  held <- lengths(by_cell)
  gap <- function(q) sum(pmin(q, held)) - expected_first
  q <- if (gap(max(held)) <= 0) max(held) else
    stats::uniroot(gap, c(0, max(held)), tol = 1e-9)$root
  kept <- unlist(lapply(by_cell, function(p) {
    k <- floor(q) + (stats::runif(1) < q - floor(q))
    if (length(p) <= k) p else p[sort(sample.int(length(p), k))]
  }), use.names = FALSE)
  keep <- pid %in% kept
  data.table::set(las@data, j = "pulseID", value = NULL)
  las <- lidR::filter_poi(las, keep)
  list(las = las, points_per_pulse = length(pid) / sum(held), pulse_target = q / res^2,
       expected_first = expected_first, pulses_kept = length(kept), merged_share = merged)
}

frozen_clip <- function(ctg, site, plot, rung, cx, cy, core_half, out_root,
                        buffer = 25, salt = 0L, thinning = "returns") {
  if (frozen_sealed(out_root))
    return(frozen_read(out_root, site, plot, rung, cx, cy, core_half, buffer))
  thinning <- match.arg(thinning, FROZEN_THINNING)
  contract <- neon_clip_contract(ctg, site, plot, rung, cx, cy, core_half, buffer)
  seed <- seed_for(site, plot, rung, salt)
  rdir <- frozen_dir(out_root, site, plot, rung)
  fp <- frozen_files(rdir)
  if (file.exists(fp$manifest)) {                    # cached -> reuse verbatim
    mf <- jsonlite::read_json(fp$manifest, simplifyVector = TRUE)
    neon_verify_clip(mf, contract, unlist(fp[c("rawground", "normalized", "dtm")]))
    if (!identical(as.integer(mf$seed), seed))
      stop("Frozen clip seed differs from the requested realization; use a separate output root")
    cached_thinning <- if (is.null(mf$thinning)) "returns" else mf$thinning
    if (!is.na(rung) && !identical(cached_thinning, thinning))
      stop("Frozen clip thinning differs from the request; use a separate output root")
    return(c(fp, list(pdens = mf$pdens, frdens = mf$frdens, seed = mf$seed)))
  }
  if (any(file.exists(unlist(fp)))) stop("Incomplete frozen cache; use a separate output root")
  threads <- lidR::get_lidr_threads()
  lidR::set_lidr_threads(FROZEN_LIDR_THREADS)
  on.exit(lidR::set_lidr_threads(threads), add = TRUE)
  half <- core_half + buffer
  las  <- lidR::clip_rectangle(ctg, cx - half, cy - half, cx + half, cy + half)
  if (lidR::is.empty(las) || lidR::npoints(las) < 100) return(NULL)
  frozen_canonical(las)
  pulses <- NULL
  if (!is.na(rung)) { set.seed(seed)
    if (thinning == "pulses") {
      pulses <- frozen_thin_pulses(las, rung, res = 5)
      las <- pulses$las
    } else las <- lidR::decimate_points(las, lidR::homogenize(density = rung, res = 5)) }
  if (sum(las$Classification == 2L) < 10) return(NULL)   # need ground for DTM
  dir.create(rdir, showWarnings = FALSE, recursive = TRUE)
  dtm <- lidR::rasterize_terrain(las, res = 1, algorithm = lidR::tin())
  nrm <- lidR::normalize_height(las, lidR::tin(), na.rm = TRUE)
  nrm <- lidR::filter_poi(nrm, Z >= -1, Z < 80)
  area   <- (2 * half)^2
  pdens  <- lidR::npoints(nrm) / area
  frdens <- sum(nrm$ReturnNumber == 1L) / area
  lidR::writeLAS(las, fp$rawground)
  lidR::writeLAS(nrm, fp$normalized)
  terra::writeRaster(dtm, fp$dtm, overwrite = TRUE)
  # Full-precision densities, so a cache hit returns exactly what the first
  # call returned (a rounded frdens could cross the 8 pts/m2 gates). Pulse-
  # thinned cells also record the scheme, the clip's returns per pulse, the
  # pulse target per m2, the first returns point thinning keeps in expectation
  # and the pulses kept; point-thinned cells keep the historical fields only.
  mf <- list(site = site, plot = plot,
             rung = ifelse(is.na(rung), "native", rung),
             seed = seed, seed_salt = as.integer(salt),
             n_raw = lidR::npoints(las),
             n_norm = lidR::npoints(nrm),
             pdens = pdens, frdens = frdens,
             buffer = buffer, core_half = core_half,
             lidr_threads = FROZEN_LIDR_THREADS,
             point_order = FROZEN_POINT_ORDER,
             coordinate_contract = contract)
  if (!is.null(pulses))
    mf <- c(mf, list(thinning = "pulses", points_per_pulse = pulses$points_per_pulse,
                     pulse_target = pulses$pulse_target, expected_first = pulses$expected_first,
                     pulses_kept = pulses$pulses_kept, merged_share = pulses$merged_share))
  jsonlite::write_json(mf, fp$manifest, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  c(fp, list(pdens = pdens, frdens = frdens, seed = seed))
}

frozen_files <- function(rdir)
  list(rawground  = file.path(rdir, "clip_rawground.laz"),
       normalized = file.path(rdir, "clip_normalized.laz"),
       dtm        = file.path(rdir, "ground_dtm.tif"),
       manifest   = file.path(rdir, "manifest.json"))

## ---- the declared frozen root: population + clip manifest ----------------
# freeze_clips.R writes one root holding population.csv (the declared plot
# population), clip_manifest.csv (one row per site x plot x rung, with SHA-256
# of every file) and freeze_contract.json. The clip manifest seals the root.
# Arms take the root from FROZEN_ROOT= (default below) and never write to it.
FROZEN_RUNGS <- c(8, 4, 2, 1)
# The decimated rungs a root holds, from its freeze contract: FROZEN_RUNGS for
# the canonical root, others for a root frozen with RUNGS= (freeze_clips.R).
frozen_root_rungs <- function(root) {
  f <- file.path(root, "freeze_contract.json")
  r <- if (file.exists(f)) jsonlite::read_json(f, simplifyVector = TRUE)$rungs
  if (is.null(r)) FROZEN_RUNGS else as.numeric(r)
}
FROZEN_FILE_KEYS <- c("rawground", "normalized", "dtm", "manifest")
frozen_root <- function(d, root = NULL) {
  if (!is.null(root) && nzchar(root)) return(root)
  file.path(d, "neon", "frozen_2021")
}
frozen_sealed <- function(out_root) file.exists(file.path(out_root, "clip_manifest.csv"))

# Integrity failures of the sealed root carry their own class, so that arms
# which skip a failed plot still stop on them (see skip_failed_plot()).
frozen_stop <- function(fmt, ...)
  stop(structure(class = c("frozen_integrity_error", "error", "condition"),
                 list(message = sprintf(fmt, ...), call = sys.call(-1))))

# Per-process memo of parsed manifests and verified cells, keyed by file path,
# size and modification time, so repeated reads of one cell hash it once.
.frozen_memo <- new.env(parent = emptyenv())
frozen_file_key <- function(paths) {
  info <- file.info(paths)
  paste(paths, info$size, as.numeric(info$mtime), collapse = "|")
}

frozen_clip_manifest <- function(out_root) {
  path <- file.path(out_root, "clip_manifest.csv")
  if (!file.exists(path)) frozen_stop("Frozen root has no clip manifest: %s", out_root)
  key <- frozen_file_key(path)
  if (!is.null(.frozen_memo[[key]])) return(.frozen_memo[[key]])
  cm <- read.csv(path, colClasses = c(rung = "character"), stringsAsFactors = FALSE)
  if (anyDuplicated(paste(cm$site, cm$plot, cm$rung)))
    frozen_stop("Duplicate cells in the clip manifest")
  assign(key, cm, envir = .frozen_memo)
  cm
}

# Reads one sealed cell. The requested geometry must equal the frozen one and
# every file must match its recorded SHA-256; a cell recorded as unusable
# returns NULL, as frozen_clip does when it cannot build the clip.
frozen_read <- function(out_root, site, plot, rung, cx, cy, core_half, buffer = 25,
                        manifest = frozen_clip_manifest(out_root)) {
  seg <- basename(frozen_dir("", site, plot, rung))
  row <- manifest[manifest$site == site & manifest$plot == plot & manifest$rung == seg, ,
                  drop = FALSE]
  if (nrow(row) != 1L)
    frozen_stop("Frozen root is sealed; %s/%s/%s is not in its clip manifest", site, plot, seg)
  if (any(abs(c(row$cx - cx, row$cy - cy, row$core_half - core_half, row$buffer - buffer)) > 1e-6))
    frozen_stop("Frozen clip geometry differs from the request for %s/%s/%s", site, plot, seg)
  if (!identical(row$status, "ok")) return(NULL)
  fp <- frozen_files(frozen_dir(out_root, site, plot, rung))
  key <- frozen_file_key(unlist(fp[FROZEN_FILE_KEYS]))
  if (is.null(.frozen_memo[[key]])) {
    got <- vapply(FROZEN_FILE_KEYS, function(k) frozen_sha256(fp[[k]]), character(1))
    want <- unlist(row[paste0(FROZEN_FILE_KEYS, "_sha256")], use.names = FALSE)
    if (!identical(unname(got), want))
      frozen_stop("Frozen clip bytes differ from the clip manifest for %s/%s/%s", site, plot, seg)
    assign(key, TRUE, envir = .frozen_memo)
  }
  mf <- jsonlite::read_json(fp$manifest, simplifyVector = TRUE)   # full-precision densities
  c(fp, list(pdens = mf$pdens, frdens = mf$frdens, seed = mf$seed))
}

# Hashes every file of the "ok" cells and writes clip_manifest.csv, which seals
# the root. `cells` holds one row per site x plot x rung with status, geometry,
# seed and densities (freeze_clips.R builds it).
frozen_seal <- function(out_root, cells) {
  if (frozen_sealed(out_root)) stop("Frozen root is already sealed: ", out_root)
  if (anyDuplicated(paste(cells$site, cells$plot, cells$rung)))
    stop("Duplicate cells; not sealing")
  for (k in FROZEN_FILE_KEYS) cells[[paste0(k, "_sha256")]] <- NA_character_
  ok <- which(cells$status == "ok")
  for (i in ok) {
    fp <- frozen_files(frozen_dir(out_root, cells$site[i], cells$plot[i], cells$rung[i]))
    for (k in FROZEN_FILE_KEYS) cells[i, paste0(k, "_sha256")] <- frozen_sha256(fp[[k]])
  }
  if (anyNA(cells[ok, paste0(FROZEN_FILE_KEYS, "_sha256")]))
    stop("A frozen file is missing; not sealing")
  cells <- cells[order(cells$site, cells$plot,
                       match(cells$rung, c("native", FROZEN_RUNGS))), , drop = FALSE]
  rownames(cells) <- NULL
  write.csv(cells, file.path(out_root, "clip_manifest.csv"), row.names = FALSE)
  invisible(cells)
}

frozen_sha256 <- function(path)
  if (file.exists(path)) digest::digest(file = path, algo = "sha256") else NA_character_

# Declared populations. `gate` is the stem gate of site_extension_lib.R and
# `min_trees` the whole-plot live-tree gate of the historical sweep, applied
# after the stem gate. Every population also needs one gated stem in the core.
FROZEN_POPULATIONS <- data.frame(
  population = c("adopted", "all_mapped", "relaxed"),
  gate       = c("dbh10", "all_mapped", "dbh10"),
  min_trees  = c(6L, 6L, 1L),
  role       = c("headline", "sensitivity: historical stem gate",
                 "sensitivity: no six-stem plot gate"),
  stringsAsFactors = FALSE)

frozen_population_spec <- function(population) {
  spec <- FROZEN_POPULATIONS[FROZEN_POPULATIONS$population == population, , drop = FALSE]
  if (nrow(spec) != 1L) stop("Unknown population: ", population)
  spec
}

# The live mapped reference of one population: the stem gate of
# site_extension_lib.R. Callers still cut to the plot core, as score_plot does.
frozen_reference <- function(gt, population = "adopted")
  ext_gate(ext_live_trees(gt), frozen_population_spec(population)$gate)

# Entry point for every arm: the sealed root, the declared plots of `site` and
# the gated reference. `A` holds the parsed KEY=VALUE args; FROZEN_ROOT= picks
# another root and POP= a sensitivity population (default "adopted").
frozen_scope <- function(d, site, A, gt) {
  root <- frozen_root(d, A$FROZEN_ROOT)
  if (!frozen_sealed(root))
    stop("No sealed frozen root at ", root, "; run scripts/freeze_clips.R first")
  population <- if (is.null(A$POP)) "adopted" else A$POP
  pop <- frozen_population(root, site, population)
  list(root = root, population = population, plots = pop$plotID,
       gt = frozen_reference(gt, population))
}

# Resumable arms keep cells from earlier runs. A sidecar <result_file>.frozen
# records which sealed root and population produced them; resuming against
# another root or population stops instead of mixing clips. Call once before
# reading the old results; it writes the sidecar for a fresh file.
frozen_resume_guard <- function(result_file, scope) {
  id <- list(clip_manifest_sha256 = frozen_root_id(scope$root), population = scope$population)
  side <- paste0(result_file, ".frozen")
  if (file.exists(result_file)) {
    old <- if (file.exists(side)) jsonlite::read_json(side, simplifyVector = TRUE)
    if (!identical(old, id))
      frozen_stop(paste("Results in %s come from another frozen root or population;",
                        "move them aside to start fresh"), result_file)
  } else jsonlite::write_json(id, side, auto_unbox = TRUE, pretty = TRUE)
  invisible(id)
}

# The same sidecar for arms that rewrite their whole results file each run
# (the RGB arms, whose box caches do not depend on the clips): the results
# take apex heights and plots from the sealed root, so they record it.
frozen_results_stamp <- function(result_file, scope) {
  id <- list(clip_manifest_sha256 = frozen_root_id(scope$root), population = scope$population)
  jsonlite::write_json(id, paste0(result_file, ".frozen"), auto_unbox = TRUE, pretty = TRUE)
  invisible(id)
}

## ---- provenance of per-cell artifacts -------------------------------------
# Instance clouds and detection caches are written per cell by one arm and read
# by others. Each such directory records the sealed root that made it in
# <dir>/frozen_root.sha256 (the SHA-256 of the root's clip manifest).
# Producers call frozen_stamp() before writing: it stamps a new or empty
# directory and stops when the directory holds files made on other clips, so
# historical artifacts are moved aside, never overwritten. Consumers call
# frozen_stamp_check(), which stops (or returns FALSE with strict = FALSE) for
# a directory without the current root's stamp.
FROZEN_STAMP <- "frozen_root.sha256"
frozen_root_id <- function(root) frozen_sha256(file.path(root, "clip_manifest.csv"))

frozen_stamp <- function(dir, root) {
  id <- frozen_root_id(root)
  if (is.na(id)) stop("No sealed frozen root at ", root)
  stamp <- file.path(dir, FROZEN_STAMP)
  held <- setdiff(list.files(dir, recursive = TRUE), FROZEN_STAMP)
  if (length(held) && !frozen_stamp_check(dir, root, strict = FALSE))
    frozen_stop("%s holds artifacts made on other clips; move it aside to start fresh", dir)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(id, stamp)
  invisible(id)
}

frozen_stamp_check <- function(dir, root, strict = TRUE) {
  stamp <- file.path(dir, FROZEN_STAMP)
  ok <- file.exists(stamp) && identical(readLines(stamp, warn = FALSE)[1], frozen_root_id(root))
  if (!ok && strict)
    frozen_stop("%s was not made on the frozen root %s; re-run the arm that writes it", dir, root)
  ok
}

# Per-cell apexes an arm scored, kept so later studies (the censused-subplot
# precision) re-score them without inference. `dir` is <nd>/<arm>_detections,
# stamped with frozen_stamp() before the workers start; one CSV of x, y, z
# (height above ground) per cell, written atomically.
frozen_detections_file <- function(dir, plot, rung)
  file.path(dir, sprintf("%s__%s.csv", plot,
                         if (length(rung) != 1L || is.na(rung)) "native" else as.character(rung)))
persist_detections <- function(dir, plot, rung, det) {
  assert_detection_contract(det)
  f <- frozen_detections_file(dir, plot, rung)
  tmp <- paste0(f, ".part")
  write.csv(det[, c("x", "y", "z")], tmp, row.names = FALSE)
  if (!file.rename(tmp, f)) stop("Could not persist detections to ", f)
  invisible(f)
}

# Consumer check over other arms' artifact directories under `nd`: an absent
# directory means that arm did not run; a present one must carry the stamp.
frozen_check_artifacts <- function(nd, dirs, root) {
  for (x in file.path(nd, dirs)) if (dir.exists(x)) frozen_stamp_check(x, root)
  invisible(TRUE)
}

# Plots of one site in one population, from the root's population.csv.
frozen_population <- function(out_root, site, population = "adopted") {
  frozen_population_spec(population)
  path <- file.path(out_root, "population.csv")
  if (!file.exists(path)) stop("Frozen root has no population: ", out_root)
  pop <- read.csv(path, stringsAsFactors = FALSE)
  col <- paste0("in_", population)
  if (!col %in% names(pop)) stop("Population not declared in ", path, ": ", population)
  pop[pop$site == site & pop[[col]], , drop = FALSE]
}

## ---- canonical pooler: sum counts, never average rates -------------------
# df: long-form scored rows (one per site x plot x rung x detector subset).
# Pools to a single row: recall = sum(TP)/sum(n_ref), precision =
# sum(tp_core)/sum(n_det), F1 from the pooled rates; per-class recall recovered
# from round(rec_<cls> * n_<cls>); understory = intermediate + suppressed. When
# the height-band columns (n_h_short/mid/tall) are present it pools those too,
# by the same summed-count rule; absent, no rec_h_*/n_h_* columns are emitted.
POOL_CLASSES <- c("dominant", "codominant", "intermediate", "suppressed")
pool <- function(df, classes = POOL_CLASSES) {
  neon_check_support_rows(df)
  if (is.null(df$tp_core)) df$tp_core <- round(df$precision * df$n_det)
  out <- data.frame(
    n_plots = length(unique(paste(df$site, df$plot, df$rung, sep = "::"))),
    n_ref = sum(df$n_ref), n_det = sum(df$n_det), TP = sum(df$TP),
    recall = sum(df$TP) / sum(df$n_ref),
    precision = if (sum(df$n_det) > 0) sum(df$tp_core, na.rm = TRUE) / sum(df$n_det) else NA_real_)
  out$F1 <- if (!is.na(out$recall) && !is.na(out$precision) &&
                (out$recall + out$precision) > 0)
    2 * out$recall * out$precision / (out$recall + out$precision) else NA_real_
  # #V5 corrected precision: rows carrying an fp_credited count (isolated core
  # FPs co-detected by other modality families -> probable real unmapped trees)
  # get a de-biased precision whose denominator drops the credited FPs, summed
  # like every other count. The denominator is floored at pooled tp_core so a
  # pathological credit count can never push precision past 1. Raw precision/F1
  # stay untouched alongside, so the bias is visible, never hidden.
  if (!is.null(df$fp_credited) && any(is.finite(df$fp_credited))) {
    cred <- sum(df$fp_credited, na.rm = TRUE)
    tpc  <- sum(df$tp_core, na.rm = TRUE)
    den  <- max(sum(df$n_det) - cred, tpc)
    out$fp_credited    <- as.integer(cred)
    out$precision_cred <- if (den > 0) tpc / den else NA_real_
    out$F1_cred <- if (!is.na(out$recall) && !is.na(out$precision_cred) &&
                       (out$recall + out$precision_cred) > 0)
      2 * out$recall * out$precision_cred / (out$recall + out$precision_cred)
    else NA_real_
  }
  for (cl in classes) {
    nref <- sum(df[[paste0("n_", cl)]], na.rm = TRUE)
    tp   <- sum(ifelse(df[[paste0("n_", cl)]] > 0,
                       round(df[[paste0("rec_", cl)]] * df[[paste0("n_", cl)]]), 0),
                na.rm = TRUE)
    out[[paste0("rec_", cl)]] <- if (nref) tp / nref else NA_real_
    out[[paste0("n_", cl)]]   <- nref
  }
  nref_u <- sum(df$n_intermediate, na.rm = TRUE) + sum(df$n_suppressed, na.rm = TRUE)
  tp_u <- sum(ifelse(df$n_intermediate > 0,
                     round(df$rec_intermediate * df$n_intermediate), 0), na.rm = TRUE) +
          sum(ifelse(df$n_suppressed > 0,
                     round(df$rec_suppressed * df$n_suppressed), 0), na.rm = TRUE)
  out$rec_understory <- if (nref_u) tp_u / nref_u else NA_real_
  out$n_understory   <- nref_u
  hbands <- c("short", "mid", "tall")
  if (all(paste0("n_h_", hbands) %in% names(df))) for (b in hbands) {
    nref <- sum(df[[paste0("n_h_", b)]], na.rm = TRUE)
    tp   <- sum(ifelse(df[[paste0("n_h_", b)]] > 0,
                       round(df[[paste0("rec_h_", b)]] * df[[paste0("n_h_", b)]]), 0),
                na.rm = TRUE)
    out[[paste0("rec_h_", b)]] <- if (nref) tp / nref else NA_real_
    out[[paste0("n_h_", b)]]   <- nref
  }
  if ("support_id" %in% names(df)) {
    out$support_policy <- unique(df$support_policy)
    out$reference_population <- unique(df$reference_population)
    out$support_set_id <- digest::digest(sort(unique(df$support_id)), algo = "sha256")
  }
  out
}

## ---- per-(plot,rung) equal-set guard -------------------------------------
# Keep only (site,plot,rung) cells scored by EVERY arm; drop the rest so a rung's
# cross-arm comparison uses an identical plot population. Returns the filtered
# df with the dropped cell keys in attr(.,"dropped").
equal_set_guard <- function(df, arms, key_cols = c("site", "plot", "rung")) {
  neon_check_support_rows(df)
  k <- do.call(paste, c(df[key_cols], sep = "::"))
  df$.k <- k
  have_all <- tapply(df$detector, k, function(v) all(arms %in% v))
  common <- names(have_all)[have_all]
  dropped <- setdiff(unique(k), common)
  out <- df[df$.k %in% common, setdiff(names(df), ".k"), drop = FALSE]
  attr(out, "dropped") <- dropped
  out
}

## ---- scorer-contract conformance harness ---------------------------------
# Asserts `det` satisfies what score_plot consumes: a base data.frame (not sf),
# with exactly numeric columns x, y, z (lowercase). Empty must be a 0-row frame,
# never NULL. Returns TRUE invisibly or stops with a specific message.
assert_detection_contract <- function(det) {
  if (is.null(det)) stop("detection table is NULL; return a 0-row data.frame instead")
  if (!is.data.frame(det)) stop("detection table must be a base data.frame")
  if (inherits(det, "sf")) stop("detection table must not be an sf object")
  if (!identical(names(det), c("x", "y", "z")))
    stop("detection table must have exactly columns x, y, z (lowercase)")
  if (!all(vapply(det, is.numeric, logical(1))))
    stop("detection columns x, y, z must be numeric")
  invisible(TRUE)
}

## ==========================================================================
## #V1 point-set IoU / Coverage / Panoptic-Quality scorer ===================
## ==========================================================================
# The whole benchmark is graded by greedy_match apex-distance 1:1 matching,
# which model-benchmark-results.md flags as blind to point-level IoU and crown
# shape. These pure helpers add the mask-aware suite the external leaderboards
# (FGI-EMIT, FOR-instanceV2) use -- point-set IoU>=0.5 matching, Coverage, and
# Panoptic Quality -- alongside that distance matching (NOT replacing it).
#
# All five helpers below are pure set-algebra / geometry over a SHARED point
# substrate: `pred` and `ref` are equal-length integer label vectors (one entry
# per substrate point; NA = unassigned), so they are unit-testable with no NEON
# data. The driver (score_instances_iou.R) builds those vectors -- ref = the
# Voronoi-on-stems partition of the frozen normalized cloud (assign_points_to_
# stems), pred = the model's per-point labels projected onto that SAME cloud
# (transfer_labels) -- then accumulates per (plot, rung, crown_class) and pools
# by SUMMING the accumulators (sum matched-IoU, sum TP/FP/FN), mirroring the
# sum(TP)/sum(n_ref) rule in pool().

## ---- pairwise point-set IoU ----------------------------------------------
# pred, ref: equal-length integer label vectors over the shared substrate (NA =
# unassigned, dropped). Returns one row per (pred instance, ref instance) pair
# that shares >=1 point: inter = shared points; pred_size/ref_size = each label's
# TOTAL point count over the whole substrate (so the union counts points the
# other partition left unassigned); union = pred_size + ref_size - inter;
# iou = inter / union. Pairs with zero intersection have IoU 0 and are omitted
# (they never match and never raise Coverage). 0-row frame when nothing overlaps.
point_set_iou <- function(pred, ref) {
  stopifnot(length(pred) == length(ref))
  empty <- data.frame(pred_id = integer(), ref_id = integer(), inter = integer(),
                      pred_size = integer(), ref_size = integer(),
                      union = integer(), iou = numeric())
  pred <- as.integer(pred); ref <- as.integer(ref)
  if (!length(pred)) return(empty)
  psz <- table(pred[!is.na(pred)])                  # total size of each pred label
  rsz <- table(ref[!is.na(ref)])                    # total size of each ref label
  both <- !is.na(pred) & !is.na(ref)
  if (!any(both)) return(empty)
  agg <- as.data.table(list(p = pred[both], r = ref[both]))[, .(inter = .N),
                                                            by = .(p, r)]
  agg[, pred_size := as.integer(psz[as.character(p)])]
  agg[, ref_size  := as.integer(rsz[as.character(r)])]
  agg[, union := pred_size + ref_size - inter]
  agg[, iou := inter / union]
  data.frame(pred_id = agg$p, ref_id = agg$r, inter = agg$inter,
             pred_size = agg$pred_size, ref_size = agg$ref_size,
             union = agg$union, iou = agg$iou)
}

## ---- greedy max-IoU 1:1 matcher with an IoU>=gate gate --------------------
# Sibling of greedy_match (sweep_lib.R), but ranks candidate (pred, ref) pairs by
# DESCENDING IoU instead of ascending distance: the best-IoU pair is claimed
# first, so a dominant crown's prediction is matched before a worse overlap can
# steal either side. 1:1 (each pred and each ref used once); only pairs with
# IoU >= gate (default 0.5, the FGI-EMIT/FOR-instance threshold) are accepted.
# iou_df: point_set_iou() output. Returns the matched pairs (pred_id, ref_id, iou)
# = the true positives; 0-row frame when none clear the gate.
iou_match <- function(iou_df, gate = 0.5) {
  empty <- data.frame(pred_id = integer(), ref_id = integer(), iou = numeric())
  if (is.null(iou_df) || !nrow(iou_df)) return(empty)
  d <- as.data.frame(iou_df)[, c("pred_id", "ref_id", "iou"), drop = FALSE]
  d <- d[d$iou >= gate, , drop = FALSE]
  if (!nrow(d)) return(empty)
  d <- d[order(-d$iou), , drop = FALSE]
  seen_p <- integer(0); seen_r <- integer(0); keep <- logical(nrow(d))
  for (k in seq_len(nrow(d))) {
    if (!(d$pred_id[k] %in% seen_p) && !(d$ref_id[k] %in% seen_r)) {
      keep[k] <- TRUE
      seen_p <- c(seen_p, d$pred_id[k]); seen_r <- c(seen_r, d$ref_id[k])
    }
  }
  out <- d[keep, , drop = FALSE]; rownames(out) <- NULL
  out
}

## ---- Coverage: per-reference max IoU over predictions ---------------------
# For every reference instance, the maximum IoU against ANY predicted instance
# (0 when no prediction overlaps it). Coverage = mean(max_iou) over references is
# the ungated companion to recall@0.5: how well each tree's points are captured
# by its best-matching prediction, regardless of the 0.5 cutoff. Returns one row
# per reference id (zero-overlap refs included with max_iou 0); 0-row frame when
# there are no references.
coverage_table <- function(pred, ref) {
  empty <- data.frame(ref_id = integer(), max_iou = numeric())
  ref <- as.integer(ref)
  ref_ids <- sort(unique(ref[!is.na(ref)]))
  if (!length(ref_ids)) return(empty)
  io <- point_set_iou(pred, ref)
  mx <- if (nrow(io)) tapply(io$iou, io$ref_id, max) else numeric(0)
  out <- data.frame(ref_id = ref_ids,
                    max_iou = as.numeric(mx[as.character(ref_ids)]))
  out$max_iou[is.na(out$max_iou)] <- 0                # refs with no overlap -> 0
  out
}

## ---- Panoptic Quality (PQ = SQ * RQ) -------------------------------------
# matched: iou_match() output (the TP pairs + their IoUs). n_pred / n_ref: the
# number of predicted / reference instances on the substrate. Accumulators (TP,
# FP, FN, sum_iou) are returned RAW so the driver pools them by summing, then
# recomputes the rates from the pooled sums:
#   SQ (segmentation quality) = mean IoU over matched pairs = sum_iou / TP
#   RQ (recognition quality)  = TP / (TP + 0.5 FP + 0.5 FN)  (== F1 over matches)
#   PQ                        = SQ * RQ
# SQ is NA when there are no matches (mean over nothing); PQ is 0 then (RQ 0).
panoptic_quality <- function(matched, n_pred, n_ref) {
  TP <- if (is.null(matched)) 0L else nrow(matched)
  sum_iou <- if (TP > 0) sum(matched$iou) else 0
  FP <- n_pred - TP; FN <- n_ref - TP
  SQ <- if (TP > 0) sum_iou / TP else NA_real_
  denom <- TP + 0.5 * FP + 0.5 * FN
  RQ <- if (denom > 0) TP / denom else NA_real_
  PQ <- if (TP > 0 && is.finite(SQ) && is.finite(RQ)) SQ * RQ else 0
  precision <- if (n_pred > 0) TP / n_pred else NA_real_
  recall    <- if (n_ref > 0)  TP / n_ref  else NA_real_
  F1 <- if (!is.na(precision) && !is.na(recall) && (precision + recall) > 0)
    2 * precision * recall / (precision + recall) else NA_real_
  data.frame(TP = TP, FP = FP, FN = FN, sum_iou = sum_iou,
             n_pred = n_pred, n_ref = n_ref,
             SQ = SQ, RQ = RQ, PQ = PQ,
             precision = precision, recall = recall, F1 = F1)
}

## ---- reference instances: Voronoi-on-stems within a per-stem crown radius -
# Builds the ground-truth point partition the IoU suite scores against. Each
# substrate point (px, py) is assigned to the NEAREST field stem, but only if it
# falls within THAT stem's crown radius (radius = field maxCrownDiameter / 2,
# per stem); otherwise it is left unassigned (NA). This is an explicit
# Voronoi-on-stems PROXY for true field crown masks -- it is the best reference
# obtainable from stem points + a measured crown width, and is documented as such
# in results/instance-iou-pq-results.md. radius may be a scalar or a per-stem
# vector (recycled to length(sx)). Ties go to the first stem (which.min). Returns
# an integer vector (stem index 1..n, or NA) of length(px).
assign_points_to_stems <- function(px, py, sx, sy, radius) {
  n <- length(px); out <- rep(NA_integer_, n); ns <- length(sx)
  if (!n || !ns) return(out)
  radius <- rep_len(radius, ns)
  best_d2 <- rep(Inf, n); best_s <- rep(NA_integer_, n)
  for (s in seq_len(ns)) {
    d2  <- (px - sx[s])^2 + (py - sy[s])^2
    upd <- d2 < best_d2                              # strict -> first stem wins ties
    best_d2[upd] <- d2[upd]; best_s[upd] <- s
  }
  r <- radius[best_s]                                 # NA for unmatched/NA-radius stems
  ok <- !is.na(best_s) & is.finite(r) & best_d2 <= r^2
  out[ok] <- best_s[ok]
  out
}

## ---- dependency-free nearest-neighbour label transfer --------------------
# Projects a model's per-point instance labels onto the reference substrate so
# both partitions live on the SAME points (the standard instance-IoU evaluation
# uses one fixed eval cloud). The persisted model clouds are NOT the frozen
# normalized cloud point-for-point (different Z datum, container voxel
# downsampling, FF3D cylinder overlap), so each substrate point (dx, dy) takes
# the label of the nearest SOURCE point (sx, sy, sid) within `tol` metres in XY;
# beyond tol it stays NA (the prediction did not reach that point). Implemented
# as a grid hash (cell = tol; each source serves its own cell + 8 neighbours, so
# any source within tol of a destination is in the searched 3x3 block) to avoid a
# new spatial-index dependency (RANN/FNN are not installed). Deterministic.
# Returns an integer vector of length(dx).
transfer_labels <- function(sx, sy, sid, dx, dy, tol = 0.5) {
  n <- length(dx); out <- rep(NA_integer_, n)
  if (!n || !length(sx)) return(out)
  cs  <- tol
  src <- data.table(sx = sx, sy = sy, sid = as.integer(sid),
                    cx = floor(sx / cs), cy = floor(sy / cs))
  ns  <- nrow(src)
  off <- expand.grid(ox = -1:1, oy = -1:1)           # 3x3 serving offsets
  srv <- src[rep(seq_len(ns), 9L)]
  srv[, kx := cx + rep(off$ox, each = ns)]
  srv[, ky := cy + rep(off$oy, each = ns)]
  dst <- data.table(di = seq_len(n), dx = dx, dy = dy,
                    kx = floor(dx / cs), ky = floor(dy / cs))
  j <- merge(dst, srv, by = c("kx", "ky"), allow.cartesian = TRUE)
  if (!nrow(j)) return(out)
  j[, d2 := (dx - sx)^2 + (dy - sy)^2]
  j <- j[d2 <= tol^2]
  if (!nrow(j)) return(out)
  setorder(j, di, d2)
  best <- j[, .(sid = sid[1L]), by = di]             # nearest source per dest
  out[best$di] <- best$sid
  out
}

## ---- one (plot x rung x model) accumulator row ---------------------------
# Scores ONE predicted partition against the reference partition on a shared
# substrate and returns a single long-form row of SUMMABLE accumulators (the
# rate columns are per-cell convenience; pool_pq recomputes them from the sums).
# pred, ref: integer label vectors over the substrate (NA = unassigned).
# ref_class: named character vector keyed by ref id (as character) giving each
# reference instance's crown_class (a ref id absent from it -> NA class: counted
# in the cell totals but in no per-class bucket). n_ref counts reference
# instances that captured >=1 substrate point (the natural denominator for a
# point-set metric -- a stem with no canopy points has no mask to detect).
# Per class cl: n_ (ref instances), tp_ (matched), fn_, sumiou_ (matched-IoU sum
# = the class SQ numerator), sumcov_ (max-IoU sum = the class Coverage numerator).
score_instance_cell <- function(pred, ref, ref_class, gate = 0.5,
                               classes = POOL_CLASSES) {
  io  <- point_set_iou(pred, ref)
  mt  <- iou_match(io, gate = gate)
  cov <- coverage_table(pred, ref)
  n_pred <- length(unique(pred[!is.na(pred)]))
  n_ref  <- nrow(cov)
  pq <- panoptic_quality(mt, n_pred = n_pred, n_ref = n_ref)
  sum_maxiou <- if (nrow(cov)) sum(cov$max_iou) else 0
  out <- data.frame(
    n_pred = n_pred, n_ref = n_ref, TP = pq$TP, FP = pq$FP, FN = pq$FN,
    sum_iou = pq$sum_iou, sum_maxiou = sum_maxiou,
    SQ = pq$SQ, RQ = pq$RQ, PQ = pq$PQ, precision = pq$precision,
    recall = pq$recall, F1 = pq$F1,
    coverage = if (n_ref > 0) sum_maxiou / n_ref else NA_real_)
  rc <- function(id) if (length(ref_class)) ref_class[as.character(id)] else
    rep(NA_character_, length(id))
  matched_cls <- if (nrow(mt))  rc(mt$ref_id)  else character(0)
  cov_cls     <- if (nrow(cov)) rc(cov$ref_id) else character(0)
  for (cl in classes) {
    n_c  <- sum(cov_cls == cl, na.rm = TRUE)
    tp_c <- sum(matched_cls == cl, na.rm = TRUE)
    out[[paste0("n_",  cl)]]     <- n_c
    out[[paste0("tp_", cl)]]     <- tp_c
    out[[paste0("fn_", cl)]]     <- n_c - tp_c
    out[[paste0("sumiou_", cl)]] <- if (nrow(mt))
      sum(mt$iou[matched_cls == cl], na.rm = TRUE) else 0
    out[[paste0("sumcov_", cl)]] <- if (nrow(cov))
      sum(cov$max_iou[cov_cls == cl], na.rm = TRUE) else 0
  }
  out
}

## ---- canonical PQ pooler: SUM accumulators, recompute rates ---------------
# The IoU-suite sibling of pool(): pools long-form score_instance_cell rows to a
# single row by SUMMING the panoptic accumulators (TP/FP/FN, sum_iou, sum_maxiou,
# per-class counts) -- never averaging the per-cell rates, the same rule that
# makes pool() recall sum(TP)/sum(n_ref). Pooled rates are then recomputed from
# the sums: SQ = sum_iou/TP, RQ = TP/(TP+0.5FP+0.5FN), PQ = SQ*RQ, precision =
# TP/n_pred, recall = TP/n_ref, Coverage = sum_maxiou/n_ref; per class rec_ =
# tp/n, SQ_ = sumiou/tp, cov_ = sumcov/n. understory = intermediate + suppressed.
pool_pq <- function(df, classes = POOL_CLASSES) {
  s <- function(col) if (is.null(df[[col]])) 0 else sum(df[[col]], na.rm = TRUE)
  TP <- s("TP"); FP <- s("FP"); FN <- s("FN")
  sum_iou <- s("sum_iou"); sum_maxiou <- s("sum_maxiou")
  n_pred <- s("n_pred"); n_ref <- s("n_ref")
  SQ <- if (TP > 0) sum_iou / TP else NA_real_
  denom <- TP + 0.5 * FP + 0.5 * FN
  RQ <- if (denom > 0) TP / denom else NA_real_
  precision <- if (n_pred > 0) TP / n_pred else NA_real_
  recall    <- if (n_ref  > 0) TP / n_ref  else NA_real_
  F1 <- if (!is.na(precision) && !is.na(recall) && (precision + recall) > 0)
    2 * precision * recall / (precision + recall) else NA_real_
  out <- data.frame(
    n_cells = nrow(df), n_pred = n_pred, n_ref = n_ref,
    TP = TP, FP = FP, FN = FN, sum_iou = sum_iou, sum_maxiou = sum_maxiou,
    SQ = SQ, RQ = RQ,
    PQ = if (TP > 0 && is.finite(SQ) && is.finite(RQ)) SQ * RQ else 0,
    precision = precision, recall = recall, F1 = F1,
    coverage = if (n_ref > 0) sum_maxiou / n_ref else NA_real_)
  for (cl in classes) {
    n_c  <- s(paste0("n_", cl)); tp_c <- s(paste0("tp_", cl))
    out[[paste0("n_",   cl)]] <- n_c
    out[[paste0("rec_", cl)]] <- if (n_c  > 0) tp_c / n_c else NA_real_
    out[[paste0("SQ_",  cl)]] <- if (tp_c > 0) s(paste0("sumiou_", cl)) / tp_c else NA_real_
    out[[paste0("cov_", cl)]] <- if (n_c  > 0) s(paste0("sumcov_", cl)) / n_c else NA_real_
  }
  n_u  <- s("n_intermediate") + s("n_suppressed")
  tp_u <- s("tp_intermediate") + s("tp_suppressed")
  out$n_understory   <- n_u
  out$rec_understory <- if (n_u  > 0) tp_u / n_u else NA_real_
  out$SQ_understory  <- if (tp_u > 0)
    (s("sumiou_intermediate") + s("sumiou_suppressed")) / tp_u else NA_real_
  out$cov_understory <- if (n_u  > 0)
    (s("sumcov_intermediate") + s("sumcov_suppressed")) / n_u else NA_real_
  out
}

## ==========================================================================
## #P1 cross-arm detector fusion =============================================
## ==========================================================================
# Every arm is scored in isolation today; nothing combines them. The per-class
# table shows complementarity to exploit (CHM-VWF/multichm carry overstory,
# SegmentAnyTree carries understory), so a consensus/NMS layer should trade recall
# against precision. These helpers cluster per-cell apexes across arms and emit
# the union / majority / height-layered operating points the fusion driver scores.

## ---- cross-arm apex clustering (single-linkage, height-gated) -------------
# Stacked per-cell apexes from N detector arms (arm, x, y, z) -> fused trees.
# Union-find over apex pairs from DIFFERENT arms within horizontal merge_tol AND
# |dz| <= z_tol (the dedup_blocks union-find + a fusion height gate, so an
# overstory CHM apex and an understory point apex at the same x,y stay SEPARATE
# trees). Same-arm apexes never merge directly (each arm's detections are distinct
# trees), though single-linkage can transitively chain through a cross-arm bridge.
# Per cluster: representative = the max-Z member; votes = number of DISTINCT arms;
# arms = sorted comma string. Returns data.frame(cluster,x,y,z,votes,arms); 0-row
# when empty.
fuse_apexes <- function(arm, x, y, z, merge_tol = 2.0, z_tol = 5.0, weights = NULL) {
  empty <- data.frame(cluster = integer(), x = numeric(), y = numeric(),
                      z = numeric(), votes = integer(), arms = character(),
                      stringsAsFactors = FALSE)
  n <- length(x)
  if (!is.null(weights)) {
    if (length(weights) != n || any(!is.finite(weights)) || any(weights < 0))
      stop("fusion weights must be finite, non-negative, and match the detections")
    empty$weight <- numeric()
  }
  if (!n) return(empty)
  arm <- as.character(arm)
  parent <- seq_len(n)
  find <- function(i) { r <- i; while (parent[r] != r) r <- parent[r]
                        while (parent[i] != r) { nx <- parent[i]; parent[i] <<- r; i <- nx }
                        r }
  if (n > 1L) for (i in seq_len(n - 1L)) for (j in (i + 1L):n)
    if (arm[i] != arm[j] &&
        (x[i] - x[j])^2 + (y[i] - y[j])^2 <= merge_tol^2 &&
        abs(z[i] - z[j]) <= z_tol) {
      ri <- find(i); rj <- find(j); if (ri != rj) parent[rj] <- ri
    }
  roots <- vapply(seq_len(n), find, integer(1))
  cl <- match(roots, sort(unique(roots)))
  dt <- as.data.table(list(cluster = cl, arm = arm, x = x, y = y, z = z))
  agg <- dt[, { k <- which.max(z)
                .(x = x[k], y = y[k], z = z[k],
                  votes = length(unique(arm)),
                  arms = paste(sort(unique(arm)), collapse = ",")) },
            by = cluster][order(cluster)]
  if (!is.null(weights)) {
    dt[, weight := weights]
    by_arm <- dt[, .(weight = max(weight)), by = .(cluster, arm)]
    sw <- by_arm[, .(weight = sum(weight)), by = cluster]
    agg$weight <- sw$weight[match(agg$cluster, sw$cluster)]
  }
  as.data.frame(agg)
}

## ---- fusion operating points: union / majority / layered -----------------
# Three operating points over the stacked per-cell apexes:
#   union    -- every fused cluster (k>=1): recall-max.
#   majority -- clusters seen by >= ceil(n_arms/2) arms: precision-max.
#   layered  -- height-stratified: chm-family apexes in the overstory band
#               (z >= overstory_frac * max z) + point/deep apexes in the
#               understory band (z < that split), then fused -- trusting the CHM
#               for the overstory and the point/deep arms for the understory.
# n_arms = the number of arms actually scored in this cell (the majority
# denominator). Returns list(union, majority, layered), each data.frame(x,y,z,votes).
fusion_points <- function(arm, x, y, z, n_arms, merge_tol = 2.0, z_tol = 5.0,
                          chm_arms = c("chm_vwf", "multichm"),
                          overstory_frac = 0.5) {
  cols <- function(f) f[, c("x", "y", "z", "votes"), drop = FALSE]
  f_all <- fuse_apexes(arm, x, y, z, merge_tol, z_tol)
  union <- cols(f_all)
  majority <- cols(f_all[f_all$votes >= ceiling(n_arms / 2), , drop = FALSE])
  layered <- if (!length(x)) cols(f_all) else {
    H <- overstory_frac * max(z)
    is_chm <- arm %in% chm_arms
    keep <- (is_chm & z >= H) | (!is_chm & z < H)
    cols(fuse_apexes(arm[keep], x[keep], y[keep], z[keep], merge_tol, z_tol))
  }
  list(union = union, majority = majority, layered = layered)
}

# Greedy detection-level NMS suppresses neighbors of a retained apex only,
# avoiding the transitive chaining of the union operating point.
apex_nms <- function(x, y, z, score, merge_tol = 2, z_tol = 5) {
  order <- order(-score, -z, x, y)
  kept <- integer()
  for (i in order) {
    overlap <- (x[kept] - x[i])^2 + (y[kept] - y[i])^2 <= merge_tol^2 &
      abs(z[kept] - z[i]) <= z_tol
    if (!any(overlap)) kept <- c(kept, i)
  }
  data.frame(x = x[kept], y = y[kept], z = z[kept])
}

# Optical ablation: LiDAR votes stay at one; DeepForest contributes its
# held-out calibrated probability. Full per-arm weighting is deferred.
rgb_fusion_points <- function(lidar, optical, probability = NULL,
                              merge_tol = 2, z_tol = 5, weight_min = 1.5) {
  if (is.null(optical)) return(list())
  stack <- rbind(lidar[, c("arm", "x", "y", "z")],
    data.frame(arm = rep("deepforest", nrow(optical)), optical[, c("x", "y", "z")]))
  fused <- fuse_apexes(stack$arm, stack$x, stack$y, stack$z, merge_tol, z_tol)
  rgb <- grepl("(^|,)deepforest(,|$)", fused$arms)
  xyz <- c("x", "y", "z")
  out <- list(deepforest = optical[, xyz], rgb_union = fused[, xyz],
              rgb_agreement = fused[rgb & fused$votes >= 2, xyz])
  if (is.null(probability)) return(out)
  if (length(probability) != nrow(optical) || any(!is.finite(probability)))
    stop("RGB fusion requires one held-out probability per optical detection")
  weights <- c(rep(1, nrow(lidar)), probability)
  weighted <- fuse_apexes(stack$arm, stack$x, stack$y, stack$z, merge_tol, z_tol, weights)
  raw <- c(rep(1, nrow(lidar)), optical$score)
  uncal <- fuse_apexes(stack$arm, stack$x, stack$y, stack$z, merge_tol, z_tol, raw)
  out$rgb_weighted <- weighted[weighted$weight >= weight_min, xyz]
  out$rgb_weighted_raw <- uncal[uncal$weight >= weight_min, xyz]
  out$rgb_nms <- apex_nms(stack$x, stack$y, stack$z, weights, merge_tol, z_tol)
  out
}

## ==========================================================================
## #P4 per-detection confidence calibration =================================
## ==========================================================================
# Weighted consensus in #P1 needs each detection to carry a TRUSTWORTHY
# probability, but raw scores are not comparable across arms (a CNN's 0.6 != a
# watershed prominence of 0.6). These pure helpers turn a per-arm raw score +
# TP/FP labels into a reliability diagram, an Expected Calibration Error, and a
# monotone isotonic calibrator that maps raw scores to empirical precision -- so
# a calibrated 0.7 means ~70% precision for EVERY arm and fuse_detectors() can
# compare them. precision_at_recall measures the ensemble payoff: ranking the
# pooled multi-arm detections by calibrated (comparable) score vs raw score.

## ---- reliability table (equal-width bins over [0,1]) ----------------------
# prob: predicted probability in [0,1]; label: 0/1 (TP=1). Splits [0,1] into
# `bins` equal-width bins; per bin reports n, mean predicted prob, and observed
# accuracy (TP rate). Empty bins are kept (n=0, NaN stats) so the table is a
# stable length. The companion to expected_calibration_error.
reliability_table <- function(prob, label, bins = 10) {
  prob <- as.numeric(prob); label <- as.numeric(label)
  br <- seq(0, 1, length.out = bins + 1L)
  idx <- findInterval(pmin(pmax(prob, 0), 1), br, rightmost.closed = TRUE,
                      all.inside = TRUE)
  out <- data.frame(bin = seq_len(bins), n = 0L,
                    mean_prob = NA_real_, obs_acc = NA_real_)
  if (length(prob)) for (b in seq_len(bins)) {
    sel <- idx == b
    if (any(sel)) { out$n[b] <- sum(sel)
      out$mean_prob[b] <- mean(prob[sel]); out$obs_acc[b] <- mean(label[sel]) }
  }
  out
}

## ---- Expected Calibration Error ------------------------------------------
# The n-weighted mean gap between predicted confidence and observed accuracy
# across the reliability bins: ECE = sum_b (n_b/N) * |obs_acc_b - mean_prob_b|.
# 0 = perfectly calibrated. NA when there are no observations.
expected_calibration_error <- function(prob, label, bins = 10) {
  rt <- reliability_table(prob, label, bins = bins)
  rt <- rt[rt$n > 0, , drop = FALSE]
  N <- sum(rt$n)
  if (!N) return(NA_real_)
  sum(rt$n / N * abs(rt$obs_acc - rt$mean_prob))
}

## ---- isotonic (monotone) post-hoc calibrator ------------------------------
# Fits a non-decreasing step mapping raw score -> P(TP) via stats::isoreg (PAVA),
# then returns a function that interpolates it to arbitrary new scores (constant
# extrapolation past the trained range). Monotone, so it never reverses a single
# arm's score ordering, but may introduce ties. Its value is making scores
# COMPARABLE across arms. With no positives it calibrates everything to 0
# (and to 1 with no negatives). NA scores map to NA.
isotonic_calibrate <- function(score, label) {
  score <- as.numeric(score); label <- as.numeric(label)
  ok <- is.finite(score) & is.finite(label)
  s <- score[ok]; y <- label[ok]
  if (!length(s)) return(function(z) rep(NA_real_, length(z)))
  if (all(y == y[1])) { const <- y[1]; return(function(z) ifelse(is.na(z), NA_real_, const)) }
  o <- order(s); ss <- s[o]
  fit <- stats::isoreg(ss, y[o])
  yf  <- fit$yf                                   # fitted, in ss order, non-decreasing
  # collapse ties in ss to the last fitted value, then linear-interpolate
  ux <- !duplicated(ss, fromLast = TRUE)
  kx <- ss[ux]; ky <- yf[ux]
  if (length(kx) == 1L) {
    base <- mean(y)
    return(function(z) ifelse(is.na(z), NA_real_, base))
  }
  function(z) {
    z <- as.numeric(z)
    out <- approx(kx, ky, xout = z, rule = 2, ties = "ordered")$y
    out[is.na(z)] <- NA_real_
    pmin(pmax(out, 0), 1)
  }
}

normalize_confidence <- function(raw, raw_min, raw_max) {
  if (!is.finite(raw_min) || !is.finite(raw_max) || raw_max < raw_min)
    stop("invalid confidence normalization range", call. = FALSE)
  if (raw_max == raw_min) return(ifelse(is.finite(raw), 0.5, NA_real_))
  out <- pmin(pmax((raw - raw_min) / (raw_max - raw_min), 0), 1)
  out[!is.finite(raw)] <- NA_real_
  out
}

# Persist both the fitted knots and their raw-score scale for deployment.
confidence_lookup <- function(raw, label) {
  keep <- is.finite(raw) & is.finite(label)
  raw <- raw[keep]; label <- label[keep]
  if (!length(raw)) stop("no finite confidence training data", call. = FALSE)
  lo <- min(raw); hi <- max(raw)
  prob <- normalize_confidence(raw, lo, hi)
  cal <- isotonic_calibrate(prob, label)
  knots <- sort(unique(prob))
  data.frame(raw_min = lo, raw_max = hi, raw_prob = knots,
             calibrated = cal(knots))
}

apply_confidence_lookup <- function(raw, lookup) {
  required <- c("raw_min", "raw_max", "raw_prob", "calibrated")
  if (!all(required %in% names(lookup)) || !nrow(lookup))
    stop("confidence lookup lacks normalization metadata; regenerate it", call. = FALSE)
  if (length(unique(lookup$raw_min)) != 1L || length(unique(lookup$raw_max)) != 1L)
    stop("confidence lookup must contain one arm and density rung", call. = FALSE)
  groups <- intersect(c("arm", "rung", "rgb_year"), names(lookup))
  if (any(vapply(lookup[groups], function(x) length(unique(x)) != 1L, logical(1))))
    stop("confidence lookup contains multiple arms, rungs, or RGB years", call. = FALSE)
  prob <- normalize_confidence(raw, lookup$raw_min[1], lookup$raw_max[1])
  if (nrow(lookup) == 1L)
    return(ifelse(is.na(prob), NA_real_, lookup$calibrated[1]))
  approx(lookup$raw_prob, lookup$calibrated, xout = prob, rule = 2)$y
}

# A plot's detections from every arm and density rung share one held-out fold.
# Arms present only in the held-out plot have no training data and stay NA.
oos_calibrated <- function(res) {
  res <- as.data.frame(res)
  required <- c("site", "plot", "arm", "raw", "label")
  if (!all(required %in% names(res))) stop("calibration requires site/plot groups")
  key <- paste(res$site, res$plot, sep = "::")
  res$fold <- match(key, sort(unique(key)))
  res$prob_cv <- res$cal <- NA_real_
  group <- if ("rung" %in% names(res)) paste(res$arm, res$rung, sep = "::") else res$arm
  for (arm in unique(group)) {
    ix <- which(group == arm)
    for (f in unique(res$fold[ix])) {
      te <- ix[res$fold[ix] == f]
      tr <- ix[res$fold[ix] != f & is.finite(res$raw[ix]) & is.finite(res$label[ix])]
      if (!length(tr)) next
      lookup <- confidence_lookup(res$raw[tr], res$label[tr])
      res$prob_cv[te] <- normalize_confidence(res$raw[te], lookup$raw_min[1],
                                            lookup$raw_max[1])
      res$cal[te] <- apply_confidence_lookup(res$raw[te], lookup)
    }
  }
  res
}

## ---- precision at a fixed recall over a scored detection set --------------
# Rank detections by DESCENDING score, walk the threshold down, and return the
# precision at the first point where cumulative recall (TP_kept / total_TP)
# reaches target_recall. This is the ensemble calibration payoff: comparing the
# pooled multi-arm ranking under raw vs calibrated scores. NA if no positives.
# A threshold includes the entire tied-score group. Isotonic fits often have
# plateaus, so stopping partway through a tie gives an unattainable precision.
precision_at_recall <- function(score, label, target_recall = 0.8) {
  score <- as.numeric(score); label <- as.numeric(label)
  keep <- is.finite(score) & is.finite(label)
  score <- score[keep]; label <- label[keep]
  P <- sum(label == 1)
  if (!P) return(NA_real_)
  o <- order(-score)
  y <- label[o]
  tp <- cumsum(y == 1); kept <- seq_along(y)
  recall <- tp / P; precision <- tp / kept
  thresholds <- c(which(diff(score[o]) != 0), length(o))
  hit <- thresholds[recall[thresholds] >= target_recall]
  if (!length(hit)) return(NA_real_)
  precision[hit[1]]
}
