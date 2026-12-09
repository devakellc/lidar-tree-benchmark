#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: one 200 m crop per plot of the declared population, and
# the smoke-test square, cut from the 2021 camera mosaic tiles the DeepForest and
# Detectree2 arms read (docs/canopyrs-arm-protocol.md, "Inputs").
#
# The window is the 200 m square around the plot centroid, its edges moved
# outward to the 0.1 m grid here, then cut and merged across tiles by the
# Detectree2 arm's dt2_window(), parsed from scripts/detect_detectree2_sweep.R
# as tests/testthat/test-detectree2-crop.R does. Pixels no tile covers become 0
# in all bands; the file is an uncompressed three-band 8-bit RGB GeoTIFF without
# a nodata value. Per crop the manifest records the window, source tiles,
# shortfall per side, pixel size, zero-filled pixels, SHA-256, whether the
# scoring window lies inside the tiles, the pixel identity with the tiles, and
# per preset the clearance of the scoring window from every tile that runs past
# the crop's edge. A crop that fails a check is marked and its plot is left out
# for every arm.
#
# Usage:
#   Rscript scripts/canopyrs_crops.R PAPER_JOB=<paper runs job dir> OUT=<job dir> \
#     [SITES=SJER,SOAP,TEAK,WREF,ABBY] [PLOTS=...] [POP=adopted] [SMOKE=1]
# Reads PAPER_JOB (never writes there); writes OUT/crops/.
suppressMessages({ library(terra); library(data.table) })
source(.find("sweep_lib.R")); source(.find("model_bench_lib.R")); source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
for (k in c("PAPER_JOB", "OUT")) if (is.null(A[[k]])) stop("Missing ", k, "=")
PJ <- normalizePath(A[["PAPER_JOB"]], mustWork = TRUE)
OUT <- normalizePath(A[["OUT"]], mustWork = FALSE)
if (startsWith(OUT, PJ)) stop("OUT must not be inside PAPER_JOB")
SITES <- strsplit(if (is.null(A[["SITES"]])) "SJER,SOAP,TEAK,WREF,ABBY" else A[["SITES"]], ",")[[1]]
PLOTS <- if (is.null(A[["PLOTS"]])) NULL else strsplit(A[["PLOTS"]], ",")[[1]]
SMOKE <- !identical(A[["SMOKE"]], "0")
CROPS <- file.path(OUT, "crops")
dir.create(CROPS, recursive = TRUE, showWarnings = FALSE)

# dt2_window() from the Detectree2 arm, unchanged. eval() runs only that one
# function definition, parsed from this repository's own sweep script (no
# external input), as tests/testthat/test-detectree2-crop.R does.
dt2 <- new.env(parent = globalenv())
for (x in parse(.find("detect_detectree2_sweep.R"))) {
  lhs <- if (is.call(x) && identical(x[[1]], as.name("<-"))) as.character(x[[2]]) else ""
  if (lhs == "dt2_window") eval(x, dt2)
}

tile_ext <- function(tifs) {
  m <- t(vapply(tifs, function(t) as.vector(ext(rast(t))), numeric(4)))
  colnames(m) <- c("xmin", "xmax", "ymin", "ymax")
  m
}
sha256 <- function(f) strsplit(system2("sha256sum", shQuote(f), stdout = TRUE), " ")[[1]][1]

# One crop: cut, fill, write, check. `sw` is the scoring window (NULL for the
# smoke test, which scores nothing).
make_crop <- function(tifs, ext, w, path, sw) {
  r <- dt2$dt2_window(tifs, w[["xmin"]], w[["xmax"]], w[["ymin"]], w[["ymax"]])
  if (is.null(r)) stop("No tile overlaps the window")
  e <- as.vector(ext(r)); names(e) <- c("xmin", "xmax", "ymin", "ymax")
  if (any(abs(res(r) - CR_GRID) > 1e-9)) stop("Unexpected pixel size")
  if (any(abs(round(e / CR_GRID) * CR_GRID - e) > 1e-6)) stop("Crop is off the 0.1 m grid")
  nam <- matrix(is.na(values(r[[1]])), nrow = nrow(r), byrow = TRUE)
  na <- sum(nam)
  ze <- cr_zero_extent(nam, e)
  r[is.na(r)] <- 0
  tmp <- paste0(path, ".part.tif")
  writeRaster(r, tmp, datatype = "INT1U", overwrite = TRUE,
              gdal = c("PHOTOMETRIC=RGB", "COMPRESS=NONE"))
  st <- system2("gdal_edit.py", c("-unsetnodata", shQuote(tmp)))
  if (!identical(as.integer(st), 0L)) stop("gdal_edit.py failed")
  file.rename(tmp, path)
  # Format and identity checks on the file as written.
  info <- system2("gdalinfo", shQuote(path), stdout = TRUE)
  fmt_ok <- sum(grepl("Type=Byte", info)) == 3 && !any(grepl("NoData", info)) &&
    all(vapply(c("Red", "Green", "Blue"), function(k) any(grepl(paste0("ColorInterp=", k), info)), TRUE)) &&
    !any(grepl("COMPRESSION=", info))
  back <- rast(path)
  same <- all(vapply(cr_tiles_hit(ext, e), function(i) {
    piece <- crop(rast(rownames(ext)[i]), ext(e[["xmin"]], e[["xmax"]], e[["ymin"]], e[["ymax"]]))
    isTRUE(all(values(crop(back, ext(piece))) == values(piece)))
  }, logical(1)))
  short <- cr_shortfall(e, w)
  row <- data.frame(xmin = w[["xmin"]], xmax = w[["xmax"]], ymin = w[["ymin"]], ymax = w[["ymax"]],
                    crop_xmin = e[["xmin"]], crop_xmax = e[["xmax"]], crop_ymin = e[["ymin"]],
                    crop_ymax = e[["ymax"]], ncol = ncol(back), nrow = nrow(back),
                    short_west = short[["west"]], short_east = short[["east"]],
                    short_south = short[["south"]], short_north = short[["north"]],
                    zero_filled = na,
                    zero_extent = if (is.null(ze)) "" else paste(format(ze, nsmall = 1), collapse = " "),
                    sha256 = sha256(path), format_ok = fmt_ok,
                    pixels_equal_tiles = same,
                    tiles = paste(basename(rownames(ext)[cr_tiles_hit(ext, e)]), collapse = ";"),
                    stringsAsFactors = FALSE)
  if (!is.null(sw)) {
    row$window_inside <- cr_inside(ext, sw)
    for (p in names(CR_PRESETS)) {
      cl <- cr_clearance(e, sw, p)
      row[[paste0("tiles_", p)]] <- cl$tiles
      row[[paste0("clearance_", p)]] <- cl$clearance
      row[[paste0("min_cover_", p)]] <- cl$min_cover
    }
    row$crop_ok <- fmt_ok && same && row$window_inside &&
      all(unlist(row[paste0("clearance_", names(CR_PRESETS))]) > 0)
  }
  row
}

rows <- list()
for (site in SITES) {
  nd <- file.path(PJ, "neon", site)
  gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
  fz <- frozen_scope(PJ, site, A, gt)
  tifs <- normalizePath(list.files(file.path(nd, "rgb"), "image[.]tif$", recursive = TRUE, full.names = TRUE))
  ext <- tile_ext(tifs)
  keep <- intersect(fz$plots, pc$plotID)
  if (!is.null(PLOTS)) keep <- intersect(keep, PLOTS)
  dir.create(file.path(CROPS, site), showWarnings = FALSE)
  for (pid in keep) {
    ci <- pc[pc$plotID == pid, ][1, ]
    ph <- plot_half(ci$plotType)
    w <- cr_window(ci$easting, ci$northing)
    sw <- cr_scoring_window(ci$easting, ci$northing, ph)
    path <- file.path(CROPS, site, paste0(pid, ".tif"))
    r <- tryCatch(make_crop(tifs, ext, w, path, sw), error = function(e) {
      cat(sprintf("[%s] %s: crop failed: %s\n", site, pid, conditionMessage(e))); NULL })
    if (is.null(r)) next
    rows[[length(rows) + 1]] <- cbind(data.frame(site = site, plot = pid, plotType = ci$plotType,
                                                 cx = ci$easting, cy = ci$northing, core_half = ph,
                                                 stringsAsFactors = FALSE), r)
    cat(sprintf("[%s] %s: %d x %d px, short W%.1f E%.1f S%.1f N%.1f, zero %d, ok %s\n", site, pid,
                r$ncol, r$nrow, r$short_west, r$short_east, r$short_south, r$short_north,
                r$zero_filled, r$crop_ok))
  }
}
man <- rbindlist(rows, fill = TRUE)
man$population <- if (is.null(A[["POP"]])) "adopted" else A[["POP"]]
man$frozen_root_clip_manifest <- frozen_root_id(frozen_root(PJ, A[["FROZEN_ROOT"]]))
fwrite(man, file.path(CROPS, "crop_manifest.csv"))
short <- man$short_west + man$short_east + man$short_south + man$short_north > 0
cat(sprintf("\n%d crops; %d full squares; %d with a shortfall; %d with zero-filled pixels; %d failing a check\n",
            nrow(man), sum(!short & man$zero_filled == 0), sum(short), sum(man$zero_filled > 0),
            sum(!man$crop_ok)))

if (SMOKE) {
  nd <- file.path(PJ, "neon", "SOAP")
  tifs <- normalizePath(list.files(file.path(nd, "rgb"), "image[.]tif$", recursive = TRUE, full.names = TRUE))
  dir.create(file.path(CROPS, "smoke"), showWarnings = FALSE)
  s <- make_crop(tifs, tile_ext(tifs), CR_SMOKE, file.path(CROPS, "smoke", "SOAP_smoke.tif"), NULL)
  fwrite(cbind(data.frame(site = "SOAP", plot = "smoke"), s), file.path(CROPS, "smoke_manifest.csv"))
  cat(sprintf("smoke crop: %d x %d px, tiles %s, format %s, pixels equal %s\n", s$ncol, s$nrow,
              s$tiles, s$format_ok, s$pixels_equal_tiles))
}
