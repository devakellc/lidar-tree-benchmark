# Score-blind checks of the repeat-flight freeze (Part A of
# docs/repeat-flight-comparison-protocol.md, section A10): the sealed 2021
# roots unchanged, the acquired tiles against the pinned list, the new roots'
# contracts and populations against 2021, density per plot and level beside
# 2021, core coverage, the frame and canopy screens, and the rule that picks
# the comparison's primary level. No detector runs and no stem is read; the
# functions see manifests, tile headers and normalized clips only. Pure
# functions; driver: check_repeat_flight_freeze.R.

# First-return density (per m², over the whole clip) at and above which both
# arms build a 0.25 m canopy model and below which a 0.5 m one
# (run_sweep.R, detect_multichm_sweep.R). Only CHM-VWF also smooths its
# 0.5 m model; multichm switches resolution alone. The branch labels "fine"
# and "smoothed" name CHM-VWF's two branches.
RFF_BRANCH_FR <- 8
# Decision D2: rung 8 is primary when fewer than this share of the eligible
# plots change branch between the epochs at rung 8; otherwise rung 4.
RFF_MAX_BRANCH_SHARE <- 0.10
RFF_PRIMARY_RUNGS <- c(first = "8", fallback = "4")
# Share of a core's 2 m cells that must hold a first return in both epochs.
RFF_MIN_CORE_COVER <- 0.95
# Frame and canopy screens (decision D6): 1 m highest-return rasters over the
# core, shifts searched over +-3 m in 0.25 m steps; canopy loss is a fall of
# more than 5 m in a cell, and a plot is flagged above 10% of its cells.
RFF_RASTER_RES <- 1
RFF_SHIFT_MAX <- 3
RFF_SHIFT_STEP <- 0.25
RFF_LOSS_DROP <- 5
RFF_LOSS_SHARE <- 0.10
RFF_MAX_OFFSET <- 1        # B11 item 5: site median offset that invalidates
# Protocol amendment 1: an offset whose best shift lies on the edge of the
# search, or whose best correlation is below 0.5, is undetermined; it is left
# out of its site's median and listed.
RFF_MIN_SHIFT_COR <- 0.5

# The sealed 2021 roots' tables, recorded on 8 December 2026 (protocol A10).
RFF_ROOT_FILES <- c("clip_manifest.csv", "population.csv", "population_stems.csv",
                    "frozen_record.json")
RFF_EXPECTED_2021 <- data.frame(
  root = rep(c("frozen_2021", "frozen_2021_ql2"), each = 4),
  file = rep(RFF_ROOT_FILES, 2),
  sha256 = c("4567a247a6dd6d9630d6cea5427da3e262b1dcaac4a07a1173b3764e8a63c8d4",
             "f1abbee19d2c11f0de607bfb906a0c51802aa17c8adac8f9b9750e2b820dad04",
             "e7de5071cbb91ffd217577eca8868cc6243d8890f975416ab0e27b53ea9a2bfb",
             "691755ccce0882c4749fec298e4414789554a9d303717c473f1149608fa54a1c",
             "cde679e1266067bfcf7acfd2b908a9c18c4fde44b6277a932a724215698c4b8a",
             "f1abbee19d2c11f0de607bfb906a0c51802aa17c8adac8f9b9750e2b820dad04",
             "e7de5071cbb91ffd217577eca8868cc6243d8890f975416ab0e27b53ea9a2bfb",
             "51017bc23e04a420fa92f8cd9c020c168fa26d226e6e79c7081ef143f5f84a72"),
  stringsAsFactors = FALSE)

## ---- digests and tiles --------------------------------------------------------
# SHA-256 of each table of each root; `roots` is a named vector of paths.
rff_digests <- function(roots, files = RFF_ROOT_FILES) {
  do.call(rbind, lapply(names(roots), function(r) data.frame(
    root = r, file = files,
    sha256 = vapply(file.path(roots[[r]], files), function(f)
      if (file.exists(f)) digest::digest(file = f, algo = "sha256") else NA_character_,
      character(1), USE.NAMES = FALSE),
    stringsAsFactors = FALSE)))
}

# Observed digests against the expected ones: one row per expected file with
# `ok`; a missing or differing digest is not ok.
rff_digest_check <- function(observed, expected = RFF_EXPECTED_2021) {
  m <- merge(expected, observed, by = c("root", "file"), all.x = TRUE,
             suffixes = c("_expected", "_observed"))
  m$ok <- !is.na(m$sha256_observed) & m$sha256_observed == m$sha256_expected
  m[order(m$root, m$file), , drop = FALSE]
}

# The tiles on disk against the pinned list of one site. `pinned` holds name,
# size and crc32c; `found` holds name and size of the files on disk, and
# `verified` (from downloaded_tiles.csv) names the files whose CRC32C matched.
# One row per name in either, with the reason a row fails.
rff_tile_check <- function(pinned, found, verified = character()) {
  names_all <- sort(union(pinned$name, found$name))
  p <- pinned[match(names_all, pinned$name), , drop = FALSE]
  f <- found[match(names_all, found$name), , drop = FALSE]
  out <- data.frame(name = names_all, pinned = !is.na(p$size), on_disk = !is.na(f$size),
                    size_pinned = as.numeric(p$size), size_on_disk = as.numeric(f$size),
                    crc32c_verified = names_all %in% verified, stringsAsFactors = FALSE)
  out$problem <- ifelse(!out$pinned, "not in the pinned list",
                 ifelse(!out$on_disk, "missing",
                 ifelse(out$size_pinned != out$size_on_disk, "size differs",
                 ifelse(!out$crc32c_verified, "CRC32C not verified", ""))))
  out
}

## ---- roots ----------------------------------------------------------------------
# The canopy-model branch a clip's first-return density selects.
rff_branch <- function(frdens, threshold = RFF_BRANCH_FR)
  ifelse(is.na(frdens), NA_character_, ifelse(frdens >= threshold, "fine", "smoothed"))

# One row per site, plot and rung present in either clip manifest, with each
# epoch's status and whole-clip densities, their ratios (later over 2021),
# whether both cells are usable and each epoch's canopy-model branch.
rff_pair_cells <- function(cm_later, cm_2021) {
  keep <- c("site", "plot", "rung", "status", "pdens", "frdens", "cx", "cy", "core_half")
  a <- cm_later[, keep]; b <- cm_2021[, keep]
  a$rung <- as.character(a$rung); b$rung <- as.character(b$rung)
  m <- merge(a, b, by = c("site", "plot", "rung"), all = TRUE, suffixes = c("_later", "_2021"))
  m$both_ok <- m$status_later %in% "ok" & m$status_2021 %in% "ok"
  m$pdens_ratio <- m$pdens_later / m$pdens_2021
  m$frdens_ratio <- m$frdens_later / m$frdens_2021
  m$rpp_later <- m$pdens_later / m$frdens_later
  m$rpp_2021 <- m$pdens_2021 / m$frdens_2021
  m$branch_later <- rff_branch(ifelse(m$status_later %in% "ok", m$frdens_later, NA))
  m$branch_2021 <- rff_branch(ifelse(m$status_2021 %in% "ok", m$frdens_2021, NA))
  m$branch_changes <- m$both_ok & m$branch_later != m$branch_2021
  m[order(m$site, m$plot, match(m$rung, c("native", "8", "4", "3.2", "2", "1"))), , drop = FALSE]
}

# Plot by plot, the later root's population against the 2021 root's: presence,
# plot type, centre shift, core size and membership in each population.
rff_population_compare <- function(pop_later, pop_2021,
                                   populations = c("adopted", "all_mapped", "relaxed")) {
  cols <- c("site", "plotID", "plotType", "easting", "northing", "core_half",
            paste0("in_", populations))
  m <- merge(pop_later[, cols], pop_2021[, cols], by = c("site", "plotID"), all = TRUE,
             suffixes = c("_later", "_2021"))
  m$in_later <- !is.na(m$easting_later); m$in_2021 <- !is.na(m$easting_2021)
  m$centre_shift_m <- sqrt((m$easting_later - m$easting_2021)^2 +
                           (m$northing_later - m$northing_2021)^2)
  m$same_geometry <- m$in_later & m$in_2021 & m$centre_shift_m <= 1e-6 &
    m$core_half_later == m$core_half_2021 & m$plotType_later == m$plotType_2021
  m
}

# The native cells of a canonical root (`a`) and of its QL2 root (`b`), one
# row per site and plot: identical when both hold the same status and the
# same SHA-256 for each file (both missing counts as the same).
RFF_CELL_FILES <- c("rawground", "normalized", "dtm", "manifest")
rff_native_identity <- function(a, b, files = RFF_CELL_FILES) {
  cols <- c("site", "plot", "status", paste0(files, "_sha256"))
  m <- merge(a[a$rung == "native", cols], b[b$rung == "native", cols], by = c("site", "plot"),
             all = TRUE, suffixes = c("_canonical", "_ql2"))
  same <- function(x, y) (is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & x == y)
  m$identical <- same(m$status_canonical, m$status_ql2) &
    Reduce(`&`, lapply(files, function(k)
      same(m[[paste0(k, "_sha256_canonical")]], m[[paste0(k, "_sha256_ql2")]])))
  m[, c("site", "plot", "status_canonical", "status_ql2", "identical")]
}

## ---- canopy rasters and screens ---------------------------------------------------
# Highest return per `res` m cell of the square of n cells whose south-west
# corner is (x0, y0); a matrix n x n (row = x cell, column = y cell), NA where
# a cell holds no point. Points are sorted by height so that the last value
# assigned to a cell, which R keeps, is its highest.
rff_max_raster <- function(x, y, z, x0, y0, n, res = RFF_RASTER_RES) {
  i <- floor((x - x0) / res); j <- floor((y - y0) / res)
  k <- i >= 0 & i < n & j >= 0 & j < n & is.finite(z)
  o <- order(z[k])
  m <- rep(NA_real_, n * n)
  m[(i[k] + n * j[k] + 1)[o]] <- z[k][o]
  matrix(m, n, n)
}

# Pearson correlation over the cells both rasters hold.
rff_cor <- function(a, b) {
  k <- is.finite(a) & is.finite(b)
  if (sum(k) < 10 || stats::sd(a[k]) == 0 || stats::sd(b[k]) == 0) return(NA_real_)
  stats::cor(a[k], b[k])
}

# The horizontal displacement (dx, dy) of the later canopy against the 2021
# canopy: the later points are moved back by (dx, dy) and rasterized on the
# 2021 grid, and the shift that maximises the correlation of the two highest-
# return rasters wins; ties go to the smaller shift. `ref` is the 2021
# raster from rff_max_raster(x0, y0, n, res).
rff_best_shift <- function(x, y, z, ref, x0, y0, res = RFF_RASTER_RES,
                           max_shift = RFF_SHIFT_MAX, step = RFF_SHIFT_STEP) {
  n <- nrow(ref)
  s <- seq(-max_shift, max_shift, by = step)
  grid <- expand.grid(dx = s, dy = s)
  grid$r <- vapply(seq_len(nrow(grid)), function(g)
    rff_cor(ref, rff_max_raster(x - grid$dx[g], y - grid$dy[g], z, x0, y0, n, res)), numeric(1))
  if (all(is.na(grid$r))) return(data.frame(dx = NA_real_, dy = NA_real_, offset_m = NA_real_,
                                            r_best = NA_real_, r_zero = NA_real_))
  grid$d <- sqrt(grid$dx^2 + grid$dy^2)
  best <- grid[order(-grid$r, grid$d), , drop = FALSE][1, ]
  data.frame(dx = best$dx, dy = best$dy, offset_m = best$d, r_best = best$r,
             r_zero = grid$r[grid$dx == 0 & grid$dy == 0])
}

# Share of the cells both rasters hold whose highest return falls by more
# than `drop` metres from the 2021 raster to the later one.
rff_canopy_loss <- function(ref, later, drop = RFF_LOSS_DROP) {
  k <- is.finite(ref) & is.finite(later)
  if (!any(k)) return(NA_real_)
  mean(later[k] < ref[k] - drop)
}

# Whether each plot's offset is determined (amendment 1): its best shift lies
# inside the search square and its best correlation reaches `min_r`.
rff_offset_determined <- function(dx, dy, r_best, max_shift = RFF_SHIFT_MAX,
                                  min_r = RFF_MIN_SHIFT_COR) {
  is.finite(dx) & is.finite(dy) & is.finite(r_best) &
    abs(dx) < max_shift - 1e-9 & abs(dy) < max_shift - 1e-9 & r_best >= min_r
}

# Per site, the screens over its plots and over its 2021 adopted plots: core
# coverage below the threshold, terrain difference, offsets (the median over
# the adopted plots whose offset is determined, with the undetermined ones
# listed with shift and correlation) and canopy loss. `scr` is one row per
# plot with site, plot, in_adopted, cover_later, cover_2021,
# dtm_median_diff_m, dx, dy, offset_m, r_best, r_zero and canopy_loss_share.
rff_screens_summary <- function(scr) {
  scr$offset_determined <- rff_offset_determined(scr$dx, scr$dy, scr$r_best)
  scr$canopy_loss_flag <- scr$canopy_loss_share > RFF_LOSS_SHARE
  do.call(rbind, lapply(split(scr, scr$site), function(x) {
    ad <- x[x$in_adopted %in% TRUE, ]
    und <- x[!x$offset_determined, ]
    data.frame(site = x$site[1], plots = nrow(x), adopted = nrow(ad),
      cover_below = sum(pmin(x$cover_later, x$cover_2021) < RFF_MIN_CORE_COVER),
      adopted_cover_below = sum(pmin(ad$cover_later, ad$cover_2021) < RFF_MIN_CORE_COVER),
      dtm_median_diff_m = rff_mid(x$dtm_median_diff_m),
      offset_m = rff_mid(x$offset_m[x$offset_determined]),
      adopted_median_offset_m = stats::median(ad$offset_m[ad$offset_determined]),
      offset_over_1m = sum(x$offset_determined & x$offset_m > RFF_MAX_OFFSET),
      offset_undetermined = if (nrow(und)) paste(sprintf("%s (shift %+.2f, %+.2f m; r %.2f)",
        und$plot, und$dx, und$dy, und$r_best), collapse = "; ") else "",
      r_best = rff_mid(x$r_best), r_zero = rff_mid(x$r_zero),
      canopy_loss_share = rff_mid(x$canopy_loss_share),
      loss_flagged = sum(x$canopy_loss_flag, na.rm = TRUE),
      adopted_loss_flagged = sum(ad$canopy_loss_flag, na.rm = TRUE), stringsAsFactors = FALSE)
  }))
}

## ---- the primary level -------------------------------------------------------------
# Plots eligible for the rule of decision D2: 2021 adopted plots of `sites`
# with the same geometry in both roots, a usable native cell in both epochs
# and at least `min_cover` of the core's 2 m cells holding a first return in
# both. `cmp` is rff_population_compare(), `pairs` rff_pair_cells() and
# `cover` one row per site and plot with cover_later and cover_2021.
rff_eligible_plots <- function(cmp, pairs, cover, sites, min_cover = RFF_MIN_CORE_COVER) {
  ad <- cmp[cmp$site %in% sites & cmp$in_adopted_2021 %in% TRUE & cmp$same_geometry %in% TRUE,
            c("site", "plotID")]
  nat <- pairs[pairs$rung == "native" & pairs$both_ok, c("site", "plot")]
  ad <- ad[paste(ad$site, ad$plotID) %in% paste(nat$site, nat$plot), , drop = FALSE]
  cv <- cover[cover$cover_later >= min_cover & cover$cover_2021 >= min_cover, ]
  ad[paste(ad$site, ad$plotID) %in% paste(cv$site, cv$plotID), , drop = FALSE]
}

# Decision D2: among the eligible plots holding a usable rung-8 cell in both
# epochs, the share whose two cells take different canopy-model branches.
# Rung 8 is primary when that share is below `max_share`, rung 4 otherwise.
rff_primary_level <- function(pairs, eligible, max_share = RFF_MAX_BRANCH_SHARE) {
  r8 <- pairs[pairs$rung == RFF_PRIMARY_RUNGS[["first"]] & pairs$both_ok &
                paste(pairs$site, pairs$plot) %in% paste(eligible$site, eligible$plotID), ,
              drop = FALSE]
  if (!nrow(r8)) stop("No eligible plot holds a usable rung-8 cell in both epochs")
  n_cross <- sum(r8$branch_changes)
  share <- n_cross / nrow(r8)
  list(level = if (share < max_share) RFF_PRIMARY_RUNGS[["first"]] else RFF_PRIMARY_RUNGS[["fallback"]],
       n_eligible = nrow(eligible), n_rung8 = nrow(r8), n_cross = n_cross, share = share,
       max_share = max_share,
       crossing = r8[r8$branch_changes, c("site", "plot", "frdens_2021", "frdens_later"),
                     drop = FALSE])
}

# Per site, the median over plots of a numeric column with its range, as text.
rff_mid <- function(v) {
  v <- v[is.finite(v)]
  if (!length(v)) return(NA_character_)
  sprintf("%.2f (%.2f-%.2f)", stats::median(v), min(v), max(v))
}
