#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("neon_spatial_lib.R"))
source(.find("neon_acquisition_lib.R"))
source(.find("site_extension_lib.R"))
source(.find("sparse_epoch_lib.R"))
source(.find("core_density_lib.R"))
source(.find("repeat_flight_freeze_lib.R"))

# Score-blind checks of the repeat-flight freeze (protocol A10, decisions D2
# and D6 of docs/repeat-flight-comparison-protocol.md). Run in the stage's job
# directory. Reads the sealed 2021 roots, the later roots
# <job>/neon/frozen_<year>[_ql2], the tiles under <job>/neon/<SITE>/lidar and
# the pinned tile list; writes only under OUT (default <job>/checks). Runs no
# detector and reads no stem. STAGES (comma list, in this order):
#   digests  SHA-256 of the 2021 roots' tables against the recorded digests,
#            written as root_digests_<LABEL>.csv; stops on a difference
#   tiles    the tiles against the pin (name, size, CRC32C verified by the
#            acquisition, archived list digest), each tile's SHA-256 and
#            header fields (tile_sha256.csv); stops on any problem
#   roots    each later root's contract, its QL2 root's native cells against
#            the canonical root's, its population against 2021
#            (root_contracts.csv, ql2_native_identity.csv,
#            population_vs_2021.csv); stops on a moved centre or a native
#            cell that differs
#   density  whole-clip and core densities of both epochs per plot and level
#            (density.csv, density_summary.csv)
#   screens  native core coverage, terrain difference, canopy offset and
#            canopy loss per plot (screens.csv, screens_summary.csv)
#   frame    screens_summary.csv again from screens.csv, with the offsets that
#            protocol amendment 1 calls undetermined, without reading clips
#   primary  the rule of decision D2 (primary_level.csv, primary_level.json)
#   Rscript scripts/check_repeat_flight_freeze.R STAGES=digests LABEL=after
#     [EPOCHS=SOAP:2023,TEAK:2023,WREF:2022,ABBY:2022] [PRIMARY_SITES=TEAK,WREF,ABBY]
#     [ROOT2021=<work>/neon/frozen_2021] [PIN=docs/repeat-flight-tiles.json] [OUT=...]
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
arg <- function(k, default) if (is.null(A[[k]])) default else A[[k]]
d <- .job_dir()
stages <- strsplit(arg("STAGES", "digests,tiles,roots,density,screens,primary"), ",")[[1]]
ep <- do.call(rbind, lapply(strsplit(strsplit(arg("EPOCHS", "SOAP:2023,TEAK:2023,WREF:2022,ABBY:2022"),
                                              ",")[[1]], ":"), function(x)
  data.frame(site = x[1], year = as.integer(x[2]), stringsAsFactors = FALSE)))
primary_sites <- strsplit(arg("PRIMARY_SITES", "TEAK,WREF,ABBY"), ",")[[1]]
root21 <- arg("ROOT2021", file.path(dirname(d), "neon", "frozen_2021"))
root21_ql2 <- paste0(root21, "_ql2")
pin_path <- arg("PIN", file.path("docs", "repeat-flight-tiles.json"))
out <- arg("OUT", file.path(d, "checks"))
dir.create(out, recursive = TRUE, showWarnings = FALSE)
later_root <- function(year, ql2 = FALSE) file.path(d, "neon", sprintf("frozen_%d%s", year, if (ql2) "_ql2" else ""))
years <- sort(unique(ep$year))
save <- function(x, f) { write.csv(x, file.path(out, f), row.names = FALSE); invisible(x) }
manifest <- function(root) read.csv(file.path(root, "clip_manifest.csv"),
                                    colClasses = c(rung = "character"), stringsAsFactors = FALSE)
say <- function(...) cat(sprintf(...), "\n", sep = "")

## ---- digests ---------------------------------------------------------------------
if ("digests" %in% stages) {
  label <- arg("LABEL", "after")
  chk <- rff_digest_check(rff_digests(c(frozen_2021 = root21, frozen_2021_ql2 = root21_ql2)))
  chk$label <- label; chk$taken <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")
  save(chk, sprintf("root_digests_%s.csv", label))
  say("digests (%s): %d of %d tables unchanged", label, sum(chk$ok), nrow(chk))
  if (!all(chk$ok)) stop("A 2021 root table differs from its recorded digest; stopping")
}

## ---- tiles -----------------------------------------------------------------------
if ("tiles" %in% stages) {
  pin <- jsonlite::read_json(pin_path, simplifyVector = TRUE)
  rows <- list(); problems <- list()
  for (s in ep$site) {
    ps <- pin$sites[pin$sites$site == s, ]
    pinned <- ps$tiles[[1]]
    nd <- file.path(d, "neon", s)
    files <- list.files(file.path(nd, "lidar"), "[.]laz$", full.names = TRUE)
    found <- data.frame(name = basename(files), size = file.size(files), stringsAsFactors = FALSE)
    au <- read.csv(file.path(nd, "downloaded_tiles.csv"), stringsAsFactors = FALSE)
    tc <- rff_tile_check(pinned, found, au$name[au$verified %in% TRUE])
    listing_sha <- digest::digest(file = file.path(nd, "lidar_files.json"), algo = "sha256")
    if (!identical(listing_sha, ps$listing_sha256))
      problems[[s]] <- sprintf("%s: archived file list SHA-256 %s differs from the pin", s, listing_sha)
    if (any(nzchar(tc$problem)))
      problems[[paste(s, "tiles")]] <- paste(s, tc$name[nzchar(tc$problem)], tc$problem[nzchar(tc$problem)],
                                             collapse = "; ")
    epsg <- as.integer(unique(read.csv(file.path(nd, "plot_centroids.csv"))$epsg))
    for (f in files) {
      h <- lidR::readLASheader(f)
      phb <- h@PHB
      by_ret <- phb[["Number of points by return"]]
      n <- phb[["Number of point records"]]
      crs_ok <- tryCatch({ neon_assert_crs(h, epsg, basename(f)); TRUE }, error = function(e) FALSE)
      if (!crs_ok) problems[[basename(f)]] <- paste(basename(f), "header frame differs from EPSG", epsg)
      rows[[f]] <- data.frame(site = s, name = basename(f), size = file.size(f),
        sha256 = digest::digest(file = f, algo = "sha256"),
        las_version = sprintf("%d.%d", phb[["Version Major"]], phb[["Version Minor"]]),
        point_format = phb[["Point Data Format ID"]], points = n, first_returns = by_ret[1],
        epsg = epsg, header_frame_ok = crs_ok, stringsAsFactors = FALSE)
    }
  }
  tiles <- save(do.call(rbind, rows), "tile_sha256.csv")
  say("tiles: %d files, %.2f GB, %d header frames ok", nrow(tiles), sum(tiles$size) / 1e9,
      sum(tiles$header_frame_ok))
  if (length(problems)) stop("Tile check failed: ", paste(unlist(problems), collapse = " | "))
}

## ---- roots -----------------------------------------------------------------------
pop21 <- read.csv(file.path(root21, "population.csv"), stringsAsFactors = FALSE)
pop_later <- function() do.call(rbind, lapply(years, function(y)
  read.csv(file.path(later_root(y), "population.csv"), stringsAsFactors = FALSE)))
if ("roots" %in% stages) {
  c21 <- jsonlite::read_json(file.path(root21, "freeze_contract.json"), simplifyVector = TRUE)
  rows <- list(); ident <- list()
  for (y in years) for (ql2 in c(FALSE, TRUE)) {
    r <- later_root(y, ql2)
    cn <- jsonlite::read_json(file.path(r, "freeze_contract.json"), simplifyVector = TRUE)
    rows[[r]] <- data.frame(root = basename(r), sites = paste(cn$sites, collapse = ","),
      year = cn$year, rungs = paste(cn$rungs, collapse = ","), seed_salt = cn$seed_salt,
      thinning = if (is.null(cn$thinning)) "returns" else cn$thinning,
      lidr_threads = cn$lidr_threads, buffer = cn$buffer,
      versions = paste(names(cn$versions), unlist(cn$versions), collapse = "; "),
      versions_as_2021 = identical(cn$versions[c("lidR", "rlas", "terra")],
                                   c21$versions[c("lidR", "rlas", "terra")]),
      clip_manifest_sha256 = digest::digest(file = file.path(r, "clip_manifest.csv"), algo = "sha256"),
      cells = nrow(manifest(r)), ok_cells = sum(manifest(r)$status == "ok"),
      stringsAsFactors = FALSE)
    if (!identical(as.integer(cn$year), as.integer(y)) || cn$seed_salt != 0L || cn$lidr_threads != 1L)
      stop(basename(r), ": freeze contract differs from the protocol")
  }
  save(do.call(rbind, rows), "root_contracts.csv")
  for (y in years)
    ident[[as.character(y)]] <- data.frame(year = y, rff_native_identity(
      manifest(later_root(y)), manifest(later_root(y, TRUE))))
  idt <- save(do.call(rbind, ident), "ql2_native_identity.csv")
  cmp <- rff_population_compare(pop_later(), pop21[pop21$site %in% ep$site, ])
  save(cmp, "population_vs_2021.csv")
  say("roots: QL2 native cells identical %d of %d; plots later %d, 2021 %d, both %d, moved centres %d",
      sum(idt$identical %in% TRUE), nrow(idt), sum(cmp$in_later), sum(cmp$in_2021),
      sum(cmp$in_later & cmp$in_2021), sum(cmp$in_later & cmp$in_2021 & !cmp$same_geometry))
  if (!all(idt$identical %in% TRUE)) stop("A QL2 native cell differs from the canonical root's")
  if (any(cmp$in_later & cmp$in_2021 & !cmp$same_geometry)) stop("A plot's centre or core differs from 2021")
}

## ---- density ---------------------------------------------------------------------
cells_both <- function() {
  later <- do.call(rbind, lapply(years, function(y) rbind(
    manifest(later_root(y)), { m <- manifest(later_root(y, TRUE)); m[m$rung != "native", ] })))
  c21 <- rbind(manifest(root21), { m <- manifest(root21_ql2); m[m$rung != "native", ] })
  c21 <- c21[c21$site %in% ep$site, ]
  rff_pair_cells(later, c21)
}
root_of <- function(site, rung, epoch) {
  ql2 <- identical(as.character(rung), "3.2")
  if (epoch == "2021") return(if (ql2) root21_ql2 else root21)
  later_root(ep$year[ep$site == site], ql2)
}
read_norm <- function(site, plot, rung, epoch, cm) {
  r <- cm[cm$site == site & cm$plot == plot & cm$rung == rung, ]
  clip <- frozen_read(root_of(site, rung, epoch), site, plot, rung, r$cx, r$cy, r$core_half, r$buffer)
  if (is.null(clip)) return(NULL)
  list(las = lidR::readLAS(clip$normalized, select = "xyzr"), row = r, dtm = clip$dtm)
}
if (any(c("density", "screens") %in% stages)) {
  suppressMessages(library(lidR))
  source(.find("model_bench_lib.R"))
  options(lidR.progress = FALSE)
  # Canonical rows first, so that the QL2 roots' repeated native rows drop out.
  dedup <- function(m) m[!duplicated(m[, c("site", "plot", "rung")]), ]
  manifests <- list(later = dedup(do.call(rbind, lapply(years, function(y)
                      rbind(manifest(later_root(y)), manifest(later_root(y, TRUE)))))),
                    `2021` = dedup(rbind(manifest(root21), manifest(root21_ql2))))
}
if ("density" %in% stages) {
  pairs <- cells_both()
  pairs <- pairs[!is.na(pairs$status_later) & !is.na(pairs$status_2021), ]
  core <- do.call(rbind, lapply(seq_len(nrow(pairs)), function(i) {
    p <- pairs[i, ]
    one <- function(epoch) {
      if (!(p[[paste0("status_", if (epoch == "2021") "2021" else "later")]] %in% "ok"))
        return(c(NA_real_, NA_real_))
      x <- read_norm(p$site, p$plot, p$rung, epoch, manifests[[epoch]])
      if (is.null(x)) return(c(NA_real_, NA_real_))
      k <- cd_counts_las(x$las, x$row$cx, x$row$cy, x$row$core_half, x$row$buffer)
      if (abs(k$clip_pdens - x$row$pdens) > 1e-9 * max(1, x$row$pdens))
        stop("Recounted whole-clip density differs from the manifest: ", p$site, " ", p$plot, " ", p$rung)
      c(k$core_pdens, k$core_frdens)
    }
    a <- one("later"); b <- one("2021")
    data.frame(core_pdens_later = a[1], core_frdens_later = a[2],
               core_pdens_2021 = b[1], core_frdens_2021 = b[2])
  }))
  dens <- cbind(pairs, core)
  dens$core_frdens_ratio <- dens$core_frdens_later / dens$core_frdens_2021
  dens <- merge(dens, pop21[, c("site", "plotID", "plotType", "in_adopted")],
                by.x = c("site", "plot"), by.y = c("site", "plotID"), all.x = TRUE)
  save(dens, "density.csv")
  summ <- do.call(rbind, lapply(split(dens, list(dens$site, dens$rung), drop = TRUE), function(x) {
    b <- x[x$both_ok, ]
    data.frame(site = x$site[1], rung = x$rung[1], plots = nrow(x),
      ok_later = sum(x$status_later %in% "ok"), ok_2021 = sum(x$status_2021 %in% "ok"),
      upsampled_later = sum(x$status_later %in% "upsampled"),
      upsampled_2021 = sum(x$status_2021 %in% "upsampled"), both_ok = nrow(b),
      pdens_2021 = rff_mid(b$pdens_2021), pdens_later = rff_mid(b$pdens_later),
      frdens_2021 = rff_mid(b$frdens_2021), frdens_later = rff_mid(b$frdens_later),
      frdens_ratio = rff_mid(b$frdens_ratio),
      core_frdens_2021 = rff_mid(b$core_frdens_2021), core_frdens_later = rff_mid(b$core_frdens_later),
      core_frdens_ratio = rff_mid(b$core_frdens_ratio),
      rpp_2021 = rff_mid(b$rpp_2021), rpp_later = rff_mid(b$rpp_later),
      fine_2021 = sum(b$branch_2021 == "fine"), fine_later = sum(b$branch_later == "fine"),
      branch_changes = sum(b$branch_changes), stringsAsFactors = FALSE)
  }))
  summ <- summ[order(summ$site, match(summ$rung, c("native", "8", "4", "3.2", "2", "1"))), ]
  save(summ, "density_summary.csv")
  print(summ[, c("site", "rung", "both_ok", "frdens_2021", "frdens_later", "branch_changes")], row.names = FALSE)
}

## ---- screens ---------------------------------------------------------------------
if ("screens" %in% stages) {
  pairs <- cells_both()
  nat <- pairs[pairs$rung == "native" & pairs$both_ok, ]
  scr <- do.call(rbind, lapply(seq_len(nrow(nat)), function(i) {
    p <- nat[i, ]
    a <- read_norm(p$site, p$plot, "native", "later", manifests$later)
    b <- read_norm(p$site, p$plot, "native", "2021", manifests$`2021`)
    cx <- b$row$cx; cy <- b$row$cy; h <- b$row$core_half
    cover <- function(x) { f <- x$las$ReturnNumber == 1L
      se_core_cover(x$las$X[f], x$las$Y[f], cx, cy, h) }
    dtm_diff <- {
      e <- terra::ext(cx - h, cx + h, cy - h, cy + h)
      va <- terra::values(terra::crop(terra::rast(a$dtm), e), mat = FALSE)
      vb <- terra::values(terra::crop(terra::rast(b$dtm), e), mat = FALSE)
      if (length(va) == length(vb)) stats::median(va - vb, na.rm = TRUE) else NA_real_
    }
    n <- as.integer(round(2 * h / RFF_RASTER_RES))
    ref <- rff_max_raster(b$las$X, b$las$Y, b$las$Z, cx - h, cy - h, n)
    lat0 <- rff_max_raster(a$las$X, a$las$Y, a$las$Z, cx - h, cy - h, n)
    near <- abs(a$las$X - cx) <= h + RFF_SHIFT_MAX + 1 & abs(a$las$Y - cy) <= h + RFF_SHIFT_MAX + 1
    sh <- rff_best_shift(a$las$X[near], a$las$Y[near], a$las$Z[near], ref, cx - h, cy - h)
    data.frame(site = p$site, plot = p$plot, cover_later = cover(a), cover_2021 = cover(b),
               dtm_median_diff_m = dtm_diff, sh,
               canopy_loss_share = rff_canopy_loss(ref, lat0), stringsAsFactors = FALSE)
  }))
  scr <- merge(scr, pop21[, c("site", "plotID", "plotType", "in_adopted")],
               by.x = c("site", "plot"), by.y = c("site", "plotID"), all.x = TRUE)
  scr$canopy_loss_flag <- scr$canopy_loss_share > RFF_LOSS_SHARE
  scr$offset_determined <- rff_offset_determined(scr$dx, scr$dy, scr$r_best)
  save(scr, "screens.csv")
  ss <- rff_screens_summary(scr)
  save(ss, "screens_summary.csv")
  print(ss, row.names = FALSE)
}

## ---- frame: the screens summary from screens.csv, without reading clips -----------
if ("frame" %in% stages) {
  scr <- read.csv(file.path(out, "screens.csv"), stringsAsFactors = FALSE)
  scr$offset_determined <- rff_offset_determined(scr$dx, scr$dy, scr$r_best)
  save(scr, "screens.csv")
  ss <- save(rff_screens_summary(scr), "screens_summary.csv")
  print(ss[, c("site", "adopted_median_offset_m", "offset_over_1m", "offset_undetermined")],
        row.names = FALSE)
}

## ---- primary ---------------------------------------------------------------------
if ("primary" %in% stages) {
  pairs <- cells_both()
  cmp <- rff_population_compare(pop_later(), pop21[pop21$site %in% ep$site, ])
  scr <- read.csv(file.path(out, "screens.csv"), stringsAsFactors = FALSE)
  cover <- data.frame(site = scr$site, plotID = scr$plot, cover_later = scr$cover_later,
                      cover_2021 = scr$cover_2021)
  elig <- rff_eligible_plots(cmp, pairs, cover, primary_sites)
  pl <- rff_primary_level(pairs, elig)
  r8 <- pairs[pairs$rung == "8" & paste(pairs$site, pairs$plot) %in% paste(elig$site, elig$plotID),
              c("site", "plot", "status_2021", "status_later", "frdens_2021", "frdens_later",
                "branch_2021", "branch_later", "branch_changes")]
  save(r8, "primary_level.csv")
  rec <- list(rule = "rung 8 if fewer than 10% of the eligible plots change canopy-model branch at rung 8, otherwise rung 4",
              primary_sites = primary_sites, threshold_first_returns = RFF_BRANCH_FR,
              n_adopted_2021 = sum(cmp$site %in% primary_sites & cmp$in_adopted_2021 %in% TRUE),
              n_eligible = pl$n_eligible, n_rung8_both = pl$n_rung8, n_cross = pl$n_cross,
              share = pl$share, level = pl$level,
              crossing = pl$crossing, decided = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"))
  jsonlite::write_json(rec, file.path(out, "primary_level.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA)
  say("primary level: rung %s (%d of %d eligible plots with rung-8 cells in both epochs change branch, %.1f%%)",
      pl$level, pl$n_cross, pl$n_rung8, 100 * pl$share)
}
