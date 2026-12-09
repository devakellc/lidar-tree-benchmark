#!/usr/bin/env Rscript
# Keep GDAL from writing .aux.xml sidecars next to the read-only mosaic tiles.
Sys.setenv(GDAL_PAM_ENABLED = "NO")
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("master_tables_lib.R"))
source(.find("soap020_fire_check_lib.R"))

# Was plot SOAP_020 burned before the 2021 flight? Post hoc, read-only check
# of two kinds of evidence, each a STEP:
#   image    NEON's 2021 camera mosaic (DP3.30010.001, 10 cm pixels) around
#            the plot: shares of ash- and char-coloured pixels in 2 m bands of
#            northing across a 40 m strip through the plot centre, in the
#            scored square (+-10 m), in NEON's 40 m base plot (+-20 m) and in
#            rings around the centre; the distance to the nearest band whose
#            ash share passes each threshold; the same measures in the two
#            reference squares that fixed the rules (soap020_fire_check_lib.R),
#            and the share of ash-coloured pixels in log-shaped patches. CAL
#            FIRE's cached perimeter of the Blue Fire (from the reference-
#            population audit's cache) is overlaid and its share of each band
#            reported. Writes image_profile.csv, image_regions.csv,
#            image_distances.csv, image_references.csv (+ shares by 40 m
#            column in image_reference_columns.csv; the burned square's darker
#            source image against its rest in image_reference_subregions.csv),
#            image_inputs.csv and the figure soap020_fire_check.png.
#   dropone  pooled recall, precision and F1 of every paper arm and density
#            level with and without the plot, at all five sites and at SOAP
#            alone, from the stored per-plot results (read only), pooled by
#            summed counts with master_tables_lib.R; the full-population
#            estimates must reproduce the stored master tables. Also at
#            California (SJER, SOAP, TEAK). Writes drop_one.csv,
#            drop_one_arms.csv and drop_one_census_files.csv (every stored
#            censused-subplot score file and the plot's rows in it).
#
#   CLAUDE_JOB_DIR=work Rscript scripts/soap020_fire_check.R \
#     [STEPS=image,dropone] [SITE=SOAP] [PLOT=SOAP_020] [PAPER=$JOB/paper_runs] \
#     [QL2_JOB=$JOB/paper_runs_ql2] [FROZEN_ROOT=$JOB/neon/frozen_2021] \
#     [QL2_ROOT=$JOB/neon/frozen_2021_ql2] [FIRE_CACHE=$PAPER/reference_audit/fire_cache] \
#     [OUT=$JOB/soap020_fire_check]
# Reads the mosaic tiles under PAPER/neon/SITE/rgb, the sealed roots, the
# stored results and master tables, and checks that every tile it reads has
# the same SHA-256 after the run; writes only under OUT.

args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
arg <- function(k, d) if (is.null(A[[k]]) || !nzchar(A[[k]])) d else A[[k]]
d <- .job_dir()
STEPS <- strsplit(arg("STEPS", "image,dropone"), ",")[[1]]
SITE <- arg("SITE", "SOAP")
PLOT <- arg("PLOT", "SOAP_020")
PAPER <- arg("PAPER", file.path(d, "paper_runs"))
QL2_JOB <- arg("QL2_JOB", file.path(d, "paper_runs_ql2"))
ROOT <- arg("FROZEN_ROOT", file.path(d, "neon", "frozen_2021"))
QL2_ROOT <- arg("QL2_ROOT", file.path(d, "neon", "frozen_2021_ql2"))
FIRE_CACHE <- arg("FIRE_CACHE", file.path(PAPER, "reference_audit", "fire_cache"))
OUT <- arg("OUT", file.path(d, "soap020_fire_check"))
if (!all(STEPS %in% c("image", "dropone"))) stop("STEPS are image and/or dropone")
for (p in c(PAPER, ROOT)) if (!dir.exists(p)) stop("Missing input directory: ", p)
if (startsWith(normalizePath(OUT, mustWork = FALSE), normalizePath(PAPER)) ||
    startsWith(normalizePath(OUT, mustWork = FALSE), normalizePath(ROOT)))
  stop("OUT must not lie under the paper's runs or the sealed root")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
EPSG <- 32611L

pop <- read.csv(file.path(ROOT, "population.csv"), stringsAsFactors = FALSE)
prow <- pop[pop$site == SITE & pop$plotID == PLOT, , drop = FALSE]
if (nrow(prow) != 1L) stop("Plot not in the sealed root's population: ", PLOT)
if (prow$epsg != EPSG) stop("Plot is not in UTM 11N")
CENTRE <- c(prow$easting, prow$northing)
pc <- read.csv(file.path(PAPER, "neon", SITE, "plot_centroids.csv"), stringsAsFactors = FALSE)
pc <- pc[pc$plotID == PLOT, , drop = FALSE]
if (nrow(pc) != 1L || max(abs(c(pc$easting, pc$northing) - CENTRE)) > 0.01)
  stop("The root's plot centre differs from plot_centroids.csv")
if (prow$core_half != FC_SQUARES_M[["scored"]])
  stop("The plot's scored core is not +-", FC_SQUARES_M[["scored"]], " m")
cat(sprintf("%s centre %.2f E %.2f N (EPSG:%d), %s plot, core +-%g m\n", PLOT, CENTRE[1],
            CENTRE[2], EPSG, prow$plotType, prow$core_half))

## ---- image -----------------------------------------------------------------------
if ("image" %in% STEPS) {
  suppressMessages({ library(terra); library(sf) })
  terra::setGDALconfig("GDAL_PAM_ENABLED", "NO")
  terraOptions(memfrac = 0.2, todisk = FALSE, progress = 0)
  rgb_dir <- file.path(PAPER, "neon", SITE, "rgb")
  find_tile <- function(name) {
    f <- list.files(rgb_dir, pattern = paste0("^", gsub(".", "[.]", name, fixed = TRUE), "$"),
                    recursive = TRUE, full.names = TRUE)
    if (length(f) != 1L) stop("Expected one mosaic tile ", name, " under ", rgb_dir)
    f
  }
  plot_tile <- sprintf("2021_%s_5_%d_%d_image.tif", SITE, floor(CENTRE[1] / 1000) * 1000,
                       floor(CENTRE[2] / 1000) * 1000)
  tiles <- unique(c(plot_tile, FC_REFERENCES$tile))
  paths <- setNames(vapply(tiles, find_tile, ""), tiles)
  sha <- function(f) digest::digest(file = f, algo = "sha256")
  hash_before <- vapply(paths, sha, "")

  # Window around the centre must lie inside one tile.
  win <- c(CENTRE[1] - FC_WINDOW_HALF_M, CENTRE[1] + FC_WINDOW_HALF_M,
           CENTRE[2] - FC_WINDOW_HALF_M, CENTRE[2] + FC_WINDOW_HALF_M)
  read_crop <- function(file, e) {
    r <- terra::rast(file)
    if (terra::nlyr(r) != 3L || any(terra::res(r) != 0.1)) stop("Unexpected mosaic layout: ", file)
    if (!grepl("32611", terra::crs(r, describe = TRUE)$code)) stop("Mosaic is not EPSG:32611: ", file)
    te <- as.vector(terra::ext(r))
    if (e[1] < te[1] || e[2] > te[2] || e[3] < te[3] || e[4] > te[4])
      stop("Requested window leaves the tile ", basename(file))
    terra::crop(r, terra::ext(e), snap = "out")
  }

  # Perimeters: CAL FIRE's cached response of the reference-population audit.
  man <- read.csv(file.path(FIRE_CACHE, "manifest.csv"), stringsAsFactors = FALSE,
                  colClasses = "character")
  pf <- man$file[grepl(sprintf("^calfire_frap_%s_p[0-9]+_", SITE), man$file)]
  if (!length(pf)) stop("No cached CAL FIRE perimeter page for ", SITE, " in ", FIRE_CACHE)
  for (f in pf) if (!identical(sha(file.path(FIRE_CACHE, f)), man$sha256[man$file == f]))
    stop("Fire cache file differs from its manifest hash: ", f)
  per <- do.call(rbind, lapply(pf, function(f) {
    x <- sf::st_read(file.path(FIRE_CACHE, f), quiet = TRUE)
    x[, c("FIRE_NAME", "YEAR_")]
  }))
  per <- sf::st_make_valid(sf::st_transform(per, EPSG))
  fire <- function(name, year) {
    g <- per[per$FIRE_NAME == name & per$YEAR_ == year, ]
    if (!nrow(g)) stop("No cached perimeter of ", name, " ", year)
    sf::st_union(sf::st_geometry(g))
  }
  blue <- fire("BLUE", 2021); creek <- fire("CREEK", 2020)
  centre_pt <- sf::st_sfc(sf::st_point(CENTRE), crs = EPSG)
  blue_edge_m <- as.numeric(sf::st_distance(centre_pt, sf::st_boundary(blue)))
  centre_in_blue <- lengths(sf::st_intersects(centre_pt, blue)) > 0
  cat(sprintf("Blue Fire perimeter (CAL FIRE): centre %s, %.1f m from its edge\n",
              if (centre_in_blue) "inside" else "outside", blue_edge_m))
  square_sfc <- function(e) sf::st_sfc(sf::st_polygon(list(matrix(
    c(e[1], e[3], e[2], e[3], e[2], e[4], e[1], e[4], e[1], e[3]), ncol = 2, byrow = TRUE))),
    crs = EPSG)
  inside_share <- function(geom, poly) {
    a <- sf::st_area(sf::st_intersection(geom, poly))
    if (!length(a)) 0 else as.numeric(sum(a)) / as.numeric(sf::st_area(geom))
  }

  # Flags of one crop, with the primary-rule ash pixels split by patch shape.
  crop_flags <- function(r) {
    v <- terra::values(r, mat = TRUE)
    fl <- fc_flags(v[, 1], v[, 2], v[, 3])
    m <- terra::rast(r, nlyrs = 1); terra::values(m) <- ifelse(fl$ash, 1, NA)
    lab <- terra::values(terra::patches(m, directions = 8))[, 1]
    xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
    shp <- fc_patch_shapes(lab, xy[, 1], xy[, 2], terra::res(r)[1])
    loglike <- shp$patch[fc_log_like(shp)]
    fl$ash_loglike <- fl$ash & !is.na(lab) & lab %in% loglike
    fl$ash_other <- fl$ash & !fl$ash_loglike
    list(xy = xy, flags = fl)
  }

  ## References: overall shares and the distribution of 2 m x 40 m band shares.
  ref_cols <- list(); ref_sub <- list()
  refs <- do.call(rbind, lapply(seq_len(nrow(FC_REFERENCES)), function(i) {
    g <- FC_REFERENCES[i, ]
    e <- c(g$xmin, g$xmax, g$ymin, g$ymax)
    cf <- crop_flags(read_crop(paths[[g$tile]], e))
    sq <- square_sfc(e)
    cols <- seq(g$xmin + FC_STRIP_HALF_M, g$xmax - FC_STRIP_HALF_M, by = 2 * FC_STRIP_HALF_M)
    half <- (g$ymax - g$ymin) / 2
    bands <- do.call(rbind, lapply(cols, function(cx)
      fc_band_profile(cf$xy[, 1], cf$xy[, 2], cf$flags, c(cx, g$ymin + half),
                      window_half = half)))
    row <- data.frame(reference = g$name, tile = g$tile, xmin = g$xmin, xmax = g$xmax,
                      ymin = g$ymin, ymax = g$ymax,
                      distance_to_plot_centre_m = as.numeric(sf::st_distance(centre_pt, sq)),
                      share_inside_blue = inside_share(sq, blue),
                      share_inside_creek = inside_share(sq, creek),
                      distance_to_blue_edge_m = as.numeric(sf::st_distance(sq, sf::st_boundary(blue))),
                      distance_to_creek_edge_m = as.numeric(sf::st_distance(sq, sf::st_boundary(creek))),
                      n_px = nrow(cf$flags), n_bands = nrow(bands), stringsAsFactors = FALSE)
    for (v in names(cf$flags)) row[[paste0("share_", v)]] <- mean(cf$flags[[v]])
    for (rule in FC_ASH_RULES$rule) {
      s <- bands[[paste0("share_", rule)]]
      q <- quantile(s, c(0, 0.5, 0.99, 1), names = FALSE)
      row[[paste0("band_min_", rule)]] <- q[1]; row[[paste0("band_median_", rule)]] <- q[2]
      row[[paste0("band_p99_", rule)]] <- q[3]; row[[paste0("band_max_", rule)]] <- q[4]
      for (k in names(FC_BAND_THRESHOLDS))
        row[[sprintf("bands_passing_%s_%s", k, rule)]] <- mean(s >= FC_BAND_THRESHOLDS[[k]])
    }
    # Shares by 40 m column, west to east: a source image of the mosaic
    # exposed differently shows as a column apart.
    col <- floor((cf$xy[, 1] - g$xmin) / (2 * FC_STRIP_HALF_M))
    keep <- col < length(cols)
    ref_cols[[g$name]] <<- do.call(rbind, lapply(sort(unique(col[keep])), function(k) {
      sel <- keep & col == k
      out <- data.frame(reference = g$name, column = k + 1L,
                        xmin = g$xmin + k * 2 * FC_STRIP_HALF_M,
                        xmax = g$xmin + (k + 1) * 2 * FC_STRIP_HALF_M, n_px = sum(sel))
      for (v in names(cf$flags)) out[[paste0("share_", v)]] <- mean(cf$flags[[v]][sel])
      out
    }))
    # Added after review, descriptive: the burned square's darker source image
    # (FC_BURNED_DARK_TRIANGLE) against the rest of the square; the median
    # brightness of its achromatic pixels shows how exposure moves ash
    # against the brightness floor.
    if (g$name == "burned") {
      t <- FC_BURNED_DARK_TRIANGLE
      tri <- fc_corner_triangle(cf$xy[, 1], cf$xy[, 2], t[["x0"]], t[["y0"]], t[["ax"]], t[["ay"]])
      v <- terra::values(read_crop(paths[[g$tile]], e), mat = TRUE)
      f <- fc_features(v[, 1], v[, 2], v[, 3]); rm(v)
      achrom <- f$saturation <= FC_ASH_RULES$max_saturation[FC_ASH_RULES$role == "primary"]
      ref_sub[[g$name]] <<- do.call(rbind, lapply(c(TRUE, FALSE), function(inside) {
        sel <- if (inside) tri else !tri
        out <- data.frame(reference = g$name,
                          subregion = if (inside) "darker source image (north-west triangle)" else
                            "rest of the square", n_px = sum(sel),
                          median_brightness_all = median(f$brightness[sel]),
                          median_brightness_saturation_le_006 = median(f$brightness[sel & achrom]),
                          share_saturation_le_006 = mean(achrom[sel]), stringsAsFactors = FALSE)
        for (vv in names(cf$flags)) out[[paste0("share_", vv)]] <- mean(cf$flags[[vv]][sel])
        out
      }))
      rm(f, tri, achrom)
    }
    rm(cf); invisible(gc())
    row
  }))
  write.csv(refs, file.path(OUT, "image_references.csv"), row.names = FALSE)
  write.csv(do.call(rbind, ref_cols), file.path(OUT, "image_reference_columns.csv"),
            row.names = FALSE)
  write.csv(do.call(rbind, ref_sub), file.path(OUT, "image_reference_subregions.csv"),
            row.names = FALSE)

  ## The plot's window.
  r <- read_crop(paths[[plot_tile]], win)
  cf <- crop_flags(r)
  prof <- fc_band_profile(cf$xy[, 1], cf$xy[, 2], cf$flags, CENTRE)
  prof$share_inside_blue <- vapply(seq_len(nrow(prof)), function(i) inside_share(square_sfc(c(
    CENTRE[1] - FC_STRIP_HALF_M, CENTRE[1] + FC_STRIP_HALF_M,
    CENTRE[2] + prof$dn_lo[i], CENTRE[2] + prof$dn_hi[i])), blue), 0)
  prof <- cbind(northing_lo = CENTRE[2] + prof$dn_lo, northing_hi = CENTRE[2] + prof$dn_hi, prof)
  write.csv(prof, file.path(OUT, "image_profile.csv"), row.names = FALSE)
  reg <- fc_region_shares(cf$xy[, 1], cf$xy[, 2], cf$flags, CENTRE, rects = FC_STRIPS)
  reg$share_inside_blue <- vapply(seq_len(nrow(reg)), function(i) {
    if (reg$kind[i] == "strip") {
      b <- FC_STRIPS[[reg$region[i]]]
      return(inside_share(square_sfc(c(CENTRE[1] + b[1], CENTRE[1] + b[2], CENTRE[2] + b[3],
                                       CENTRE[2] + b[4])), blue))
    }
    if (reg$kind[i] == "square") {
      h <- reg$outer_m[i]
      return(inside_share(square_sfc(c(CENTRE[1] - h, CENTRE[1] + h, CENTRE[2] - h, CENTRE[2] + h)), blue))
    }
    outer <- sf::st_buffer(centre_pt, reg$outer_m[i], nQuadSegs = 90)
    ring <- if (reg$inner_m[i] > 0)
      sf::st_difference(outer, sf::st_buffer(centre_pt, reg$inner_m[i], nQuadSegs = 90)) else outer
    inside_share(ring, blue)
  }, 0)
  write.csv(reg, file.path(OUT, "image_regions.csv"), row.names = FALSE)
  dist <- do.call(rbind, lapply(FC_ASH_RULES$rule, function(rule)
    do.call(rbind, lapply(names(FC_BAND_THRESHOLDS), function(k)
      cbind(rule = rule, threshold_name = k,
            fc_passing_distance(prof, paste0("share_", rule), FC_BAND_THRESHOLDS[[k]]))))))
  # The perimeter's own edge on the same strip: the nearest band at least half
  # inside the mapped perimeter, measured as the ash bands are.
  dist <- rbind(dist, cbind(rule = "blue_perimeter_half", threshold_name = "perimeter",
                            fc_passing_distance(prof, "share_inside_blue", 0.5)))
  dist$centre_to_blue_edge_m <- blue_edge_m
  write.csv(dist, file.path(OUT, "image_distances.csv"), row.names = FALSE)

  ## Figure: the window with both squares, the strip and the perimeter, and the
  ## profile beside it.
  stems <- read.csv(file.path(ROOT, "population_stems.csv"), stringsAsFactors = FALSE)
  stems <- stems[stems$site == SITE & stems$plotID == PLOT & stems$population == "adopted", ]
  # 0.5 m display pixels; a partial block at the window's edge averages what it holds.
  disp <- terra::aggregate(r, fact = 5, fun = "mean", na.rm = TRUE)
  img <- as.raster(terra::as.array(disp) / 255)
  ex <- as.vector(terra::ext(disp))
  fig <- file.path(OUT, "soap020_fire_check.png")
  png(fig, width = 1700, height = 1000, res = 110)
  layout(matrix(1:2, 1), widths = c(1, 0.62))
  par(mar = c(4, 4.5, 3, 1))
  rel <- function(v, c0) v - c0
  plot(NA, xlim = rel(ex[1:2], CENTRE[1]), ylim = rel(ex[3:4], CENTRE[2]), asp = 1,
       xlab = "Easting from plot centre (m)", ylab = "Northing from plot centre (m)",
       main = sprintf("%s: NEON 2021 camera mosaic, %s", PLOT, plot_tile), cex.main = 0.9)
  rasterImage(img, rel(ex[1], CENTRE[1]), rel(ex[3], CENTRE[2]), rel(ex[2], CENTRE[1]),
              rel(ex[4], CENTRE[2]), interpolate = FALSE)
  bl <- sf::st_intersection(sf::st_boundary(blue), square_sfc(win))
  if (length(bl) && !all(sf::st_is_empty(bl)))
    for (g in sf::st_geometry(sf::st_cast(sf::st_sf(geometry = bl), "LINESTRING"))) {
      cc <- sf::st_coordinates(g)
      lines(cc[, 1] - CENTRE[1], cc[, 2] - CENTRE[2], col = "orange", lwd = 2.5)
    }
  for (h in FC_SQUARES_M) rect(-h, -h, h, h, border = c("yellow", "cyan")[match(h, FC_SQUARES_M)],
                               lwd = 2)
  rect(-FC_STRIP_HALF_M, -FC_WINDOW_HALF_M, FC_STRIP_HALF_M, FC_WINDOW_HALF_M, border = "white",
       lty = 2)
  points(stems$E - CENTRE[1], stems$N - CENTRE[2], pch = 3, col = "magenta", cex = 1.1, lwd = 2)
  legend("topleft", bg = "white", cex = 0.8,
         legend = c("scored square (+-10 m)", "base plot (+-20 m)", "40 m strip of the profile",
                    "CAL FIRE Blue Fire perimeter", "adopted stems (2019)"),
         col = c("yellow", "cyan", "white", "orange", "magenta"), lty = c(1, 1, 2, 1, NA),
         pch = c(NA, NA, NA, NA, 3), lwd = 2)
  par(mar = c(4, 1, 3, 1))
  vstep <- function(s, ...) lines(rep(s, each = 2), as.vector(rbind(prof$dn_lo, prof$dn_hi)), ...)
  plot(NA, xlim = c(0, 1), ylim = rel(ex[3:4], CENTRE[2]),
       xlab = "Share of the band's pixels", ylab = "", yaxt = "n",
       main = "2 m bands of northing across the 40 m strip", cex.main = 0.9)
  axis(2, labels = FALSE)
  vstep(prof$share_inside_blue, col = "orange", lwd = 2)
  vstep(prof$share_ash_stricter, col = "grey70")
  vstep(prof$share_ash_looser, col = "grey45")
  vstep(prof$share_char, col = "sienna", lty = 2, lwd = 1.5)
  vstep(prof$share_ash, lwd = 2)
  abline(v = FC_BAND_THRESHOLDS, col = "steelblue", lty = c(1, 3, 3))
  abline(h = c(-1, 1) * FC_SQUARES_M[["scored"]], col = "goldenrod", lty = 2)
  abline(h = c(-1, 1) * FC_SQUARES_M[["base"]], col = "cyan3", lty = 2)
  legend("topright", bg = "white", cex = 0.75,
         legend = c("ash, primary rule", "ash, looser rule", "ash, stricter rule",
                    "char rule (not separated from shadow)", "share inside the perimeter",
                    "band thresholds 0.5 (0.3, 0.7)", "scored square / base plot edges"),
         col = c("black", "grey45", "grey70", "sienna", "orange", "steelblue", "goldenrod"),
         lty = c(1, 1, 1, 2, 1, 1, 2), lwd = c(2, 1, 1, 1.5, 2, 1, 1))
  dev.off()

  hash_after <- vapply(paths, sha, "")
  if (!identical(hash_before, hash_after)) stop("A mosaic tile changed while it was read")
  write.csv(data.frame(input = c(paths, file.path(FIRE_CACHE, pf)),
                       sha256 = c(hash_after, man$sha256[match(pf, man$file)]),
                       stringsAsFactors = FALSE),
            file.path(OUT, "image_inputs.csv"), row.names = FALSE)
  cat("Image step written under", OUT, "\n")
  rm(r, cf, disp, img); invisible(gc())
}

## ---- dropone ---------------------------------------------------------------------
if ("dropone" %in% STEPS) {
  SITES <- MT_REGIONS |> unlist(use.names = FALSE)
  pst <- read.csv(file.path(ROOT, "population_stems.csv"), stringsAsFactors = FALSE)
  pst <- pst[pst$population == "adopted", , drop = FALSE]
  inpop <- pop[pop$site %in% SITES & pop$in_adopted, , drop = FALSE]
  nref_plot <- table(paste(pst$site, pst$plotID, sep = "::"))
  manifest <- function(root) read.csv(file.path(root, "clip_manifest.csv"),
                                      colClasses = c(rung = "character"), stringsAsFactors = FALSE)
  parts <- list(list(name = "headline", dir = PAPER, cm = manifest(ROOT), rungs = NULL))
  if (dir.exists(QL2_ROOT) && dir.exists(QL2_JOB)) {
    cm2 <- manifest(QL2_ROOT)
    parts[[2]] <- list(name = "ql2", dir = QL2_JOB, cm = cm2,
                       rungs = setdiff(unique(cm2$rung), MT_RUNGS))
  }
  load_part <- function(a, part, rungs) {
    need <- part$cm[part$cm$status == "ok" & part$cm$rung %in% rungs &
                      paste(part$cm$site, part$cm$plot) %in% paste(inpop$site, inpop$plotID), ]
    need_key <- paste(need$site, need$plot, need$rung, sep = "::")
    files <- file.path(part$dir, "neon", SITES, a$file)
    rows <- do.call(rbind, lapply(SITES[file.exists(files)], function(site) {
      x <- read.csv(file.path(part$dir, "neon", site, a$file), stringsAsFactors = FALSE,
                    colClasses = c(rung = "character"))
      x <- x[x$detector == a$detector, , drop = FALSE]
      if (!is.na(a$result_rung)) x$rung[x$rung == a$result_rung] <- "native"
      if (nrow(x) && is.null(x$site)) x$site <- site
      if (is.null(x$tp_core)) x$tp_core <- ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)
      x[, c("site", "plot", "rung", "n_ref", "n_det", "TP", "tp_core")]
    }))
    have <- if (is.null(rows)) character() else paste(rows$site, rows$plot, rows$rung, sep = "::")
    miss <- setdiff(need_key, have)
    status <- if (any(!file.exists(files))) sprintf("not read: %d of %d results files missing",
                                                    sum(!file.exists(files)), length(files)) else
      if (length(miss)) sprintf("not read: %d of %d cells missing", length(miss), length(need_key)) else
        "read"
    if (status == "read") {
      rows <- rows[have %in% need_key, , drop = FALSE]
      if (anyDuplicated(paste(rows$site, rows$plot, rows$rung))) stop("Duplicate cells for ", a$arm)
      if (any(rows$n_ref != as.integer(nref_plot[paste(rows$site, rows$plot, sep = "::")])))
        stop("Reference of ", a$arm, " differs from the adopted population")
      rows$detector <- a$arm
    }
    list(status = data.frame(arm = a$arm, part = part$name, file = a$file,
                             rungs = paste(rungs, collapse = ","), status = status,
                             cells = length(need_key), stringsAsFactors = FALSE),
         rows = if (status == "read") rows else NULL)
  }
  got <- list()
  for (i in seq_len(nrow(MT_ARMS))) {
    a <- MT_ARMS[i, ]
    rungs <- strsplit(a$rungs, ",")[[1]]
    got[[length(got) + 1]] <- load_part(a, parts[[1]], rungs)
    if ("1" %in% rungs) for (part in parts[-1]) got[[length(got) + 1]] <- load_part(a, part, part$rungs)
  }
  arm_status <- do.call(rbind, lapply(got, `[[`, "status"))
  rows <- do.call(rbind, lapply(got, `[[`, "rows"))
  write.csv(arm_status, file.path(OUT, "drop_one_arms.csv"), row.names = FALSE)
  print(arm_status, row.names = FALSE)
  if (!any(rows$site == SITE & rows$plot == PLOT)) stop(PLOT, " has no scored rows")

  plot_rows <- rows[rows$site == SITE & rows$plot == PLOT, ]
  scopes <- c(list("five sites" = SITES), MT_REGIONS["California"], setNames(list(SITE), SITE))
  scopes <- scopes[vapply(scopes, function(x) SITE %in% x, logical(1))]
  res <- do.call(rbind, lapply(names(scopes), function(s) {
    x <- rows[rows$site %in% scopes[[s]], , drop = FALSE]
    out <- fc_drop_one(x, SITE, PLOT)
    pr <- plot_rows[match(paste(out$detector, out$rung), paste(plot_rows$detector, plot_rows$rung)), ]
    cbind(scope = s, out, plot_n_ref = pr$n_ref, plot_TP = pr$TP, plot_n_det = pr$n_det,
          plot_tp_core = pr$tp_core,
          recall_bound = fc_recall_bound(pr$n_ref, out$n_ref))
  }))
  # The estimates with the plot must reproduce the stored master tables.
  ml <- read.csv(file.path(PAPER, "master_tables", "master_long.csv"), stringsAsFactors = FALSE,
                 colClasses = c(rung = "character"))
  ml <- ml[ml$table == "nominal box" & ml$population == "adopted", ]
  res$master_check <- 0
  for (m in c("recall", "precision", "F1")) {
    k <- match(paste(res$scope, res$detector, res$rung, m),
               paste(ml$scope, ml$detector, ml$rung, ml$metric))
    if (anyNA(k)) stop("No stored master-table estimate for some arm, level and scope")
    res$master_check <- pmax(res$master_check, abs(res[[m]] - ml$estimate[k]))
  }
  if (max(res$master_check) > 1e-12)
    stop("Pooled estimates do not reproduce the stored master tables")
  # The stored 95% plot-bootstrap interval of F1 with the plot, for proportion.
  k <- match(paste(res$scope, res$detector, res$rung, "F1"),
             paste(ml$scope, ml$detector, ml$rung, ml$metric))
  res$F1_lower <- ml$lower[k]; res$F1_upper <- ml$upper[k]
  # Rank of each arm by F1 within a scope and level, with and without the plot.
  cell <- paste(res$scope, res$rung)
  res$rank_F1 <- ave(-res$F1, cell, FUN = function(v) rank(v, ties.method = "min"))
  res$rank_F1_without <- ave(-res$F1_without, cell, FUN = function(v) rank(v, ties.method = "min"))
  res <- res[order(match(res$scope, names(scopes)), res$detector, match(res$rung, c(MT_RUNGS, "3.2"))), ]
  write.csv(res, file.path(OUT, "drop_one.csv"), row.names = FALSE)
  for (s in names(scopes)) {
    x <- res[res$scope == s, ]
    cat(sprintf("%s: %d arm x level cells; largest |change| recall %.4f, precision %.4f, F1 %.4f; recall bound %.4f; %d ranks by F1 change\n",
                s, nrow(x), max(abs(x$d_recall)), max(abs(x$d_precision)), max(abs(x$d_F1)),
                x$recall_bound[1], sum(x$rank_F1 != x$rank_F1_without)))
  }
  # The censused-subplot scores are separate tables: list every stored score
  # file and the plot's rows in it.
  cdirs <- unlist(lapply(c(PAPER, QL2_JOB), function(dd)
    list.files(dd, pattern = "^census_support_scores", full.names = TRUE)))
  cfiles <- unlist(lapply(cdirs[dir.exists(cdirs)], function(dd) list.files(dd,
    pattern = "^census_support_scores[.]csv$", recursive = TRUE, full.names = TRUE)))
  cens <- data.frame(file = cfiles, rows_of_plot = vapply(cfiles, function(f) {
    x <- read.csv(f, stringsAsFactors = FALSE)
    sum(x$site == SITE & x$plot == PLOT)
  }, integer(1)), stringsAsFactors = FALSE)
  write.csv(cens, file.path(OUT, "drop_one_census_files.csv"), row.names = FALSE)
  cat(sprintf("censused-subplot score files: %d, holding %d rows of %s\n", nrow(cens),
              sum(cens$rows_of_plot), PLOT))
  cat("Drop-one step written under", OUT, "\n")
}
