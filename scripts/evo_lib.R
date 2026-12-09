# Library of the Evo native sparse study, stage 1
# (docs/evo-native-sparse-protocol.md is the contract): the pinned file list of
# the three Fairdata releases (denser flight, sparse flight, terrestrial
# scans), plot numbers, flight dates from GPS time, footprints and the two
# joins (by plot number and by geometry), the checks on each cloud, point
# densities on the common footprint, the vertical offset between the flights,
# the seeded point thinning of the denser flight, the reference admission and
# the stage 1 reading. No detector runs and no tree is matched or scored.
#
# Releases are named "dense" (900 m, about 6 points/m2, 5 September 2014),
# "sparse" (2,500 m, about 0.7 points/m2, 22 May and 8 September 2014) and
# "tls" (terrestrial scans of 37 plots, spring and summer 2014). Raw files sit
# under <raw>/<release>/<filename>.
#
# Two density units, as everywhere in the repository: all-return density
# (pdens, every point kept) sets the thinning target; first-return density
# (frdens, ReturnNumber 1) is recorded beside it.
#
# Sourced, not run. No side effects. The caller sources model_bench_lib.R
# (seed_for, frozen_canonical, frozen_sha256) first and attaches lidR,
# data.table and jsonlite.

## ---- constants -----------------------------------------------------------------------------
EVO_SITE             <- "EVO"          # the site part of every seed key
EVO_RELEASES         <- c("dense", "sparse", "tls")
EVO_FOOTPRINT_R      <- 17.5           # m, radius of the common footprint (protocol, amended)
EVO_GEOM_TOL         <- 5              # m, largest centre distance of a dense-sparse join
EVO_TLS_FRAME_TOL    <- 1000           # m, a scan box this near an ALS centre shares the frame
EVO_DROP_CLASSES     <- c(7L, 18L)     # noise classes, dropped with withheld points
EVO_THIN_RES         <- 5              # m, cell of the seeded point thinning
EVO_SEED_RUNG        <- "matched"      # the rung part of every seed key
EVO_MAX_MERGED       <- 0.01           # pulses with several first returns, at most (pulse identity)
EVO_LEAP_SECONDS     <- 16             # GPS minus UTC in 2014 (s)
EVO_GPS_EPOCH        <- "1980-01-06"
EVO_STATED_DATES     <- list(dense = "2014-09-05", sparse = c("2014-05-22", "2014-09-08"))
EVO_DTM_RES          <- 0.5            # m, the denser flight's ground surface for the offset
EVO_MIN_GROUND       <- 10             # ground points needed for a ground surface
EVO_MIN_TREES        <- 6              # live trees of at least EVO_MIN_DBH_CM in a plot
EVO_MIN_DBH_CM       <- 10
EVO_FIELD_YEARS      <- c(2013L, 2015L)
EVO_MIN_STAGE2_PLOTS <- 10
.EVO_MANIFEST        <- "freeze_manifest.csv"   # the seal, as newfor_seal() writes it
.EVO_PLOT_FILES      <- c("dense.laz", "sparse.laz", "thinned.laz", "cell.json")
.EVO_REF_RULES       <- c("rule_open", "rule_positions", "rule_field_dbh", "rule_trees")

## ---- pinned files and plot numbers ---------------------------------------------------------
# The plot number of a release file name: the four digits before ".laz" in the
# ALS names (evo_als_2014_900m_1001.laz) or before "_hnorm.laz" in the
# terrestrial ones (1002_hnorm.laz); NA for any other name.
evo_plot_id <- function(filename) {
  als <- regmatches(filename, regexec("_([0-9]{4})\\.laz$", filename))
  tls <- regmatches(filename, regexec("^([0-9]{4})_hnorm\\.laz$", filename))
  vapply(seq_along(filename), function(i)
    if (length(als[[i]]) == 2L) als[[i]][2] else if (length(tls[[i]]) == 2L) tls[[i]][2] else
      NA_character_, character(1))
}

# The pinned file list (docs/evo-release-files.json) as a data.frame: release,
# plot, filename, pathname, metax_id, bytes, sha256 (lower case) and dataset
# (the release's catalogue id), with the release records as attribute
# "releases". Stops on an unknown release, a plot number that does not match
# the file name, a duplicate file of a release, a checksum that is not hex, a
# release without a dataset id, or counts and totals that disagree.
evo_release_files <- function(path) {
  if (!file.exists(path)) stop("evo: file list not found: ", path, call. = FALSE)
  j <- jsonlite::read_json(path, simplifyVector = TRUE)
  bad <- function(...) stop("evo: ", path, ": ", ..., call. = FALSE)
  f <- j$files
  need <- c("release", "plot", "filename", "pathname", "metax_id", "bytes", "sha256")
  if (!is.data.frame(f) || !all(need %in% names(f)))
    bad("files need ", paste(need, collapse = ", "))
  r <- j$releases
  if (!is.data.frame(r) || !all(c("release", "dataset", "n_files", "total_bytes") %in% names(r)))
    bad("releases need release, dataset, n_files and total_bytes")
  f <- data.frame(release = as.character(f$release), plot = as.character(f$plot),
                  filename = as.character(f$filename), pathname = as.character(f$pathname),
                  metax_id = as.character(f$metax_id), bytes = as.numeric(f$bytes),
                  sha256 = tolower(as.character(f$sha256)), stringsAsFactors = FALSE)
  if (!all(f$release %in% EVO_RELEASES))
    bad("unknown release ", paste(setdiff(f$release, EVO_RELEASES), collapse = ", "))
  if (anyDuplicated(r$release) || !all(unique(f$release) %in% r$release))
    bad("every release of the files needs one release record")
  if (anyNA(r$dataset) || any(!nzchar(r$dataset))) bad("every release needs a dataset id")
  if (!identical(f$plot, evo_plot_id(f$filename))) bad("a plot number does not match its file name")
  if (anyDuplicated(paste(f$release, f$filename))) bad("duplicate files")
  if (!all(grepl("^[0-9a-f]{64}$", f$sha256))) bad("every file needs a sha256 in hex")
  if (any(!is.finite(f$bytes)) || any(f$bytes <= 0)) bad("every file needs a positive size")
  if (!is.null(j$n_files) && j$n_files != nrow(f)) bad(sprintf("%d files listed, n_files %s",
                                                               nrow(f), j$n_files))
  if (!is.null(j$total_bytes) && j$total_bytes != sum(f$bytes)) bad("total_bytes differs")
  per <- table(factor(f$release, levels = r$release))
  if (any(as.numeric(per) != r$n_files)) bad("a release's n_files differs from its files")
  tb <- vapply(r$release, function(k) sum(f$bytes[f$release == k]), numeric(1))
  if (any(tb != r$total_bytes)) bad("a release's total_bytes differs from its files")
  f$dataset <- r$dataset[match(f$release, r$release)]
  attr(f, "releases") <- r
  f
}

# Where a pinned file sits under raw.
evo_raw_path <- function(raw, release, filename) file.path(raw, release, filename)

# Presence, size and SHA-256 of the pinned files `files` (evo_release_files
# rows) under raw: data.frame release, filename, present, bytes_ok, sha256_ok
# (FALSE for an absent file).
evo_verify_raw <- function(raw, files) {
  p <- evo_raw_path(raw, files$release, files$filename)
  present <- file.exists(p) & !dir.exists(p)
  size <- ifelse(present, file.size(p), NA_real_)
  bytes_ok <- present & !is.na(size) & size == files$bytes
  sha <- vapply(seq_along(p), function(i)
    if (bytes_ok[i]) frozen_sha256(p[i]) else NA_character_, character(1))
  data.frame(release = files$release, filename = files$filename, present = present,
             bytes_ok = bytes_ok, sha256_ok = bytes_ok & !is.na(sha) & sha == files$sha256,
             stringsAsFactors = FALSE)
}

## ---- flight dates --------------------------------------------------------------------------
# The UTC date of each GPS time. adjusted = TRUE: adjusted standard GPS time
# (GPS seconds minus 1e9), dated after removing EVO_LEAP_SECONDS. adjusted =
# FALSE: GPS week seconds, whose UTC weekday (0 = Sunday) is matched to the
# stated dates; a weekday that matches none or more than one of them gives NA.
evo_gps_dates <- function(t, adjusted, stated) {
  out <- rep(NA_character_, length(t))
  ok <- is.finite(t)
  if (!any(ok)) return(out)
  if (isTRUE(adjusted)) {
    day <- floor((t[ok] + 1e9 - EVO_LEAP_SECONDS) / 86400)
    u <- unique(day)
    lab <- format(as.Date(EVO_GPS_EPOCH) + u, "%Y-%m-%d")
    out[ok] <- lab[match(day, u)]
    return(out)
  }
  wd <- floor((t[ok] - EVO_LEAP_SECONDS) / 86400) %% 7
  sw <- as.POSIXlt(as.Date(stated))$wday
  lab <- vapply(0:6, function(k) { hit <- stated[sw == k]
    if (length(hit) == 1L) hit else NA_character_ }, character(1))
  out[ok] <- lab[wd + 1L]
  out
}

# One cloud's flight date: list(date = the date of most points (NA when the
# unresolved points are the most), share = that date's share of the points,
# other_share = the share on other resolved dates, unresolved_share, dates =
# "date:count" pairs joined by ";" in date order, NA last). Under adjusted
# standard time every date is read from the time itself, so a date that the
# release does not state means a wrong time flag or a wrong file: it stops.
# (Added after the review of stage 1; no cloud of the sealed root is affected.)
evo_cloud_date <- function(t, adjusted, stated) {
  d <- evo_gps_dates(t, adjusted, stated)
  if (isTRUE(adjusted) && any(!is.na(d) & !d %in% stated))
    stop("evo: GPS times read as adjusted standard time fall on ",
         paste(sort(unique(d[!is.na(d) & !d %in% stated])), collapse = ", "),
         ", not on the stated flight dates ", paste(stated, collapse = ", "), call. = FALSE)
  n <- length(d)
  if (!n) return(list(date = NA_character_, share = NA_real_, other_share = NA_real_,
                      unresolved_share = NA_real_, dates = ""))
  tab <- table(d, useNA = "always")
  tab <- tab[tab > 0]
  key <- names(tab)
  ord <- order(is.na(key), key)
  tab <- tab[ord]; key <- key[ord]
  top <- which.max(as.numeric(tab))
  unres <- sum(is.na(d)) / n
  main <- key[top]
  list(date = main, share = as.numeric(tab[top]) / n,
       other_share = if (is.na(main)) 1 - unres else 1 - unres - as.numeric(tab[top]) / n,
       unresolved_share = unres,
       dates = paste(sprintf("%s:%d", ifelse(is.na(key), "NA", key), as.integer(tab)),
                     collapse = ";"))
}

# Days from the sparse flight to the denser flight (dense minus sparse).
evo_gap_days <- function(dense_date, sparse_date)
  as.integer(as.Date(dense_date) - as.Date(sparse_date))

## ---- footprints and joins ------------------------------------------------------------------
# One ALS cloud's footprint: centre = the midpoint of the X and Y range,
# radius = the largest distance of a point from it, hull = the convex hull as
# a closed matrix (x, y) in counter-clockwise order, hull_area (m2).
evo_footprint <- function(x, y) {
  if (length(x) < 3L) stop("evo: a footprint needs at least three points", call. = FALSE)
  cx <- (min(x) + max(x)) / 2; cy <- (min(y) + max(y)) / 2
  h <- rev(grDevices::chull(x, y))                       # chull is clockwise
  hx <- x[h]; hy <- y[h]
  rx <- hx - hx[1]; ry <- hy - hy[1]
  area <- abs(sum(rx * c(ry[-1], ry[1]) - c(rx[-1], rx[1]) * ry)) / 2
  list(cx = cx, cy = cy, radius = sqrt(max((x - cx)^2 + (y - cy)^2)),
       hull = cbind(x = c(hx, hx[1]), y = c(hy, hy[1])), hull_area = area)
}

# TRUE when the disc (cx, cy, r) lies inside the convex polygon `hull` (a
# closed matrix as evo_footprint gives, either orientation): the centre is
# inside and no edge is nearer than r. Touching the boundary counts as inside.
evo_disc_in_hull <- function(hull, cx, cy, r) {
  n <- nrow(hull) - 1L
  if (n < 3L) return(FALSE)
  x0 <- hull[seq_len(n), 1]; y0 <- hull[seq_len(n), 2]
  x1 <- hull[seq_len(n) + 1L, 1]; y1 <- hull[seq_len(n) + 1L, 2]
  cr <- (x1 - x0) * (cy - y0) - (y1 - y0) * (cx - x0)
  if (!(all(cr >= -1e-9) || all(cr <= 1e-9))) return(FALSE)
  dx <- x1 - x0; dy <- y1 - y0; L2 <- dx^2 + dy^2
  s <- pmin(1, pmax(0, ((cx - x0) * dx + (cy - y0) * dy) / ifelse(L2 > 0, L2, 1)))
  d <- sqrt((x0 + s * dx - cx)^2 + (y0 + s * dy - cy)^2)
  all(d >= r - 1e-9)
}

# The geometry join of two sets of centres a and b (data.frames plot, cx, cy):
# one row per plot of a with its nearest plot of b (b_plot), their distance,
# mutual (each is the other's nearest) and joined (mutual and dist <= tol).
# Ties go to the first row. An empty b gives NA.
evo_mutual_nearest <- function(a, b, tol) {
  if (!nrow(a)) return(data.frame(plot = character(), b_plot = character(), dist = numeric(),
                                  mutual = logical(), joined = logical()))
  if (!nrow(b)) return(data.frame(plot = a$plot, b_plot = NA_character_, dist = NA_real_,
                                  mutual = FALSE, joined = FALSE, stringsAsFactors = FALSE))
  D <- sqrt(outer(a$cx, b$cx, "-")^2 + outer(a$cy, b$cy, "-")^2)
  ia <- apply(D, 1, which.min); ib <- apply(D, 2, which.min)
  d <- D[cbind(seq_len(nrow(a)), ia)]
  mutual <- ib[ia] == seq_len(nrow(a))
  data.frame(plot = a$plot, b_plot = b$plot[ia], dist = d, mutual = mutual,
             joined = mutual & d <= tol, stringsAsFactors = FALSE)
}

# The terrestrial geometry join: boxes (plot, xmin, ymin, xmax, ymax) against
# dense centres (plot, cx, cy). frame_ok is TRUE when some box centre lies
# within frame_tol of some ALS centre; otherwise the join is impossible and
# every row has joined = NA. Else one row per box: its nearest dense plot by
# centre, the distance, mutual, inside (the dense centre lies in the box,
# edges included) and joined (mutual and inside).
evo_tls_join <- function(boxes, dense, frame_tol = EVO_TLS_FRAME_TOL) {
  ctr <- data.frame(plot = boxes$plot, cx = (boxes$xmin + boxes$xmax) / 2,
                    cy = (boxes$ymin + boxes$ymax) / 2, stringsAsFactors = FALSE)
  m <- evo_mutual_nearest(ctr, dense, Inf)
  frame_ok <- nrow(m) > 0 && any(m$dist <= frame_tol, na.rm = TRUE)
  k <- match(m$b_plot, dense$plot)
  inside <- !is.na(k) & dense$cx[k] >= boxes$xmin & dense$cx[k] <= boxes$xmax &
    dense$cy[k] >= boxes$ymin & dense$cy[k] <= boxes$ymax
  out <- data.frame(plot = m$plot, dense_plot = m$b_plot, dist = m$dist, mutual = m$mutual,
                    inside = inside, joined = if (frame_ok) m$mutual & inside else NA,
                    stringsAsFactors = FALSE)
  attr(out, "frame_ok") <- frame_ok
  out
}

# The crosswalk: one row per plot number in any release, sorted. ids: a
# data.frame release, plot (the pinned files); fp_dense, fp_sparse: plot, cx,
# cy, radius (one row per cloud read); tls: evo_tls_join() rows (or NULL);
# dates: plot, dense_date, sparse_date. Adds in_<release>, the geometry join of
# sparse to dense (sparse_geom_plot, centre_dist, geom_joined), the terrestrial
# join (tls_geom_plot, tls_joined, NA when impossible), id_geometry_agree
# (both joins, where made, pair the plot with its own number), gap_days and
# september (the sparse flight's date is in September).
evo_crosswalk <- function(ids, fp_dense, fp_sparse, tls, dates) {
  plots <- sort(unique(ids$plot), method = "radix")
  has <- function(r) plots %in% ids$plot[ids$release == r]
  out <- data.frame(plot = plots, in_dense = has("dense"), in_sparse = has("sparse"),
                    in_tls = has("tls"), stringsAsFactors = FALSE)
  k <- match(plots, fp_dense$plot)
  out$dense_cx <- fp_dense$cx[k]; out$dense_cy <- fp_dense$cy[k]
  out$dense_radius <- fp_dense$radius[k]
  k <- match(plots, fp_sparse$plot)
  out$sparse_cx <- fp_sparse$cx[k]; out$sparse_cy <- fp_sparse$cy[k]
  out$sparse_radius <- fp_sparse$radius[k]
  g <- evo_mutual_nearest(fp_sparse[, c("plot", "cx", "cy")], fp_dense[, c("plot", "cx", "cy")],
                          EVO_GEOM_TOL)
  k <- match(plots, g$plot)
  out$sparse_geom_plot <- g$b_plot[k]
  out$centre_dist <- g$dist[k]
  out$geom_joined <- !is.na(k) & g$joined[k] %in% TRUE
  if (is.null(tls) || !nrow(tls)) {
    out$tls_geom_plot <- NA_character_; out$tls_joined <- NA
  } else {
    k <- match(plots, tls$plot)
    out$tls_geom_plot <- tls$dense_plot[k]
    out$tls_joined <- tls$joined[k]
  }
  geo_ok <- !out$in_sparse | !out$in_dense | (out$geom_joined & out$sparse_geom_plot == out$plot)
  tls_ok <- !out$in_tls | is.na(out$tls_joined) | (out$tls_joined & out$tls_geom_plot == out$plot)
  out$id_geometry_agree <- geo_ok %in% TRUE & tls_ok %in% TRUE
  k <- match(plots, dates$plot)
  out$dense_date <- dates$dense_date[k]; out$sparse_date <- dates$sparse_date[k]
  out$gap_days <- evo_gap_days(out$dense_date, out$sparse_date)
  out$september <- !is.na(out$sparse_date) & substr(out$sparse_date, 6, 7) == "09"
  out
}

## ---- cloud contents ------------------------------------------------------------------------
# Drops classes EVO_DROP_CLASSES and withheld points: list(las, dropped =
# c(class, withheld)) (a withheld noise point counts as class).
evo_drop <- function(las) {
  D <- las@data
  cls <- D$Classification %in% EVO_DROP_CLASSES
  wh <- if ("Withheld_flag" %in% names(D)) D$Withheld_flag %in% TRUE else logical(nrow(D))
  las@data <- D[!cls & !wh]
  list(las = lidR::las_update(las), dropped = c(class = sum(cls), withheld = sum(wh & !cls)))
}

# Point counts and densities inside the disc (cx, cy, r), boundary included:
# list(n, n_first, area = pi r^2, pdens, frdens). first: logical, the first
# returns.
evo_density <- function(x, y, first, cx, cy, r = EVO_FOOTPRINT_R) {
  inside <- (x - cx)^2 + (y - cy)^2 <= r^2
  area <- pi * r^2
  n <- sum(inside); nf <- sum(inside & first %in% TRUE)
  list(n = n, n_first = nf, area = area, pdens = n / area, frdens = nf / area)
}

# The share of pulses (distinct GPS times among the first returns) that hold
# more than one first return: the measure of frozen_thin_pulses(). NA without
# GPS time or first returns.
evo_merged_share <- function(gpstime, return_number) {
  if (is.null(gpstime) || !length(gpstime)) return(NA_real_)
  f <- return_number %in% 1L & is.finite(gpstime)
  if (!any(f)) return(NA_real_)
  t <- gpstime[f]
  cnt <- tabulate(match(t, unique(t)))
  sum(cnt > 1L) / length(cnt)
}

# Counts of each class as "code:count" joined by ";", in code order.
.evo_class_table <- function(cls) {
  if (!length(cls)) return("")
  tab <- table(cls)
  paste(sprintf("%s:%d", names(tab), as.integer(tab)), collapse = ";")
}

# The header's GPS time type: TRUE for adjusted standard GPS time (global
# encoding bit 0 set), FALSE for GPS week time, NA when the header lacks it.
evo_gps_adjusted <- function(header) {
  ge <- tryCatch(header@PHB[["Global Encoding"]], error = function(e) NULL)
  v <- if (is.list(ge)) ge[["GPS Time Type"]] else NULL
  if (is.null(v)) NA else isTRUE(as.logical(v))
}

# The coordinate system a LAS object carries: list(epsg, name, vertical (the
# CRS holds a vertical part), wkt).
evo_crs <- function(las) {
  crs <- tryCatch(sf::st_crs(las), error = function(e) sf::NA_crs_)
  if (is.na(crs)) return(list(epsg = NA_integer_, name = NA_character_, vertical = NA,
                              wkt = NA_character_))
  wkt <- crs$wkt
  list(epsg = as.integer(crs$epsg), name = crs$Name,
       vertical = grepl("VERTCRS|VERT_CS|VERTICALCRS", wkt), wkt = wkt)
}

# The GeoTIFF keys of a header (LAS 1.2 stores its coordinate system there):
# list(projected_cs = key 3072, projection = key 3074, geographic_cs = key
# 2048, vertical = any of the vertical keys 4096 to 4099 present, citation =
# the GeoAsciiParams text without its trailing "|"). A value of 32767 means
# user-defined; NA means the key is absent.
evo_geokeys <- function(header) {
  V <- tryCatch(header@VLR, error = function(e) list())
  g <- V[["GeoKeyDirectoryTag"]]
  keys <- if (is.null(g)) integer() else vapply(g$tags, function(t) as.integer(t$key), 1L)
  val <- function(k) {
    i <- which(keys == k)
    if (!length(i)) return(NA_integer_)
    t <- g$tags[[i[1]]]
    if (identical(as.integer(t[["tiff tag location"]]), 0L)) as.integer(t[["value offset"]]) else
      NA_integer_
  }
  cit <- V[["GeoAsciiParamsTag"]]$tags
  list(projected_cs = val(3072L), projection = val(3074L), geographic_cs = val(2048L),
       vertical = any(keys %in% 4096:4099),
       citation = if (is.null(cit)) NA_character_ else sub("\\|+$", "", cit))
}

# The checks of one cloud (after evo_drop): a one-row data.frame. las: the
# cloud; dropped: evo_drop()'s counts.
evo_cloud_checks <- function(las, dropped = c(class = 0L, withheld = 0L)) {
  D <- las@data
  H <- las@header@PHB
  crs <- evo_crs(las)
  rn <- D$ReturnNumber; nr <- D$NumberOfReturns
  sa <- if ("ScanAngleRank" %in% names(D)) D$ScanAngleRank else
    if ("ScanAngle" %in% names(D)) D$ScanAngle else NULL
  bad_ret <- if (is.null(rn) || is.null(nr)) NA_real_ else
    mean(rn == 0L | nr == 0L | rn > nr)
  merged <- evo_merged_share(D$gpstime, rn)
  gk <- evo_geokeys(las@header)
  data.frame(n_points = nrow(D), dropped_class = as.integer(dropped[["class"]]),
             dropped_withheld = as.integer(dropped[["withheld"]]),
             las_version = sprintf("%s.%s", H[["Version Major"]], H[["Version Minor"]]),
             point_format = as.integer(H[["Point Data Format ID"]]),
             epsg = crs$epsg, crs_name = crs$name, crs_vertical = crs$vertical,
             geokey_projected_cs = gk$projected_cs, geokey_projection = gk$projection,
             geokey_geographic_cs = gk$geographic_cs, geokey_vertical = gk$vertical,
             geokey_citation = gk$citation,
             gps_adjusted = evo_gps_adjusted(las@header),
             classes = .evo_class_table(D$Classification),
             n_ground = sum(D$Classification == 2L),
             rn_min = if (is.null(rn)) NA_integer_ else min(rn),
             rn_max = if (is.null(rn)) NA_integer_ else max(rn),
             nr_min = if (is.null(nr)) NA_integer_ else min(nr),
             nr_max = if (is.null(nr)) NA_integer_ else max(nr),
             bad_returns_share = bad_ret,
             first_share = if (is.null(rn)) NA_real_ else mean(rn == 1L),
             scan_min = if (is.null(sa)) NA_real_ else min(sa),
             scan_max = if (is.null(sa)) NA_real_ else max(sa),
             scan_med_abs = if (is.null(sa)) NA_real_ else stats::median(abs(sa)),
             merged_share = merged,
             pulses_separated = is.finite(merged) && merged <= EVO_MAX_MERGED,
             z_ground_median = if (any(D$Classification == 2L))
               stats::median(D$Z[D$Classification == 2L]) else NA_real_,
             stringsAsFactors = FALSE)
}

# The vertical offset of the sparse flight against the denser one on the
# footprint: the median of the sparse ground points' elevation minus the
# denser flight's ground surface there (a TIN of its class 2 points within
# r + 5 m of the centre, rasterized at EVO_DTM_RES and read bilinearly).
# list(offset, n): NA with fewer than EVO_MIN_GROUND ground points in either.
evo_ground_offset <- function(dense, sparse, cx, cy, r = EVO_FOOTPRINT_R) {
  out <- list(offset = NA_real_, n = 0L)
  G <- dense@data
  gd <- G$Classification == 2L & (G$X - cx)^2 + (G$Y - cy)^2 <= (r + 5)^2
  S <- sparse@data
  gs <- S$Classification == 2L & (S$X - cx)^2 + (S$Y - cy)^2 <= r^2
  if (sum(gd) < EVO_MIN_GROUND || sum(gs) < EVO_MIN_GROUND) return(out)
  g <- dense
  g@data <- G[gd]
  g <- lidR::las_update(g)
  dtm <- suppressWarnings(lidR::rasterize_terrain(g, res = EVO_DTM_RES, algorithm = lidR::tin()))
  z <- terra::extract(dtm, cbind(S$X[gs], S$Y[gs]), method = "bilinear")[, 1]
  d <- S$Z[gs] - z
  d <- d[is.finite(d)]
  if (length(d) < EVO_MIN_GROUND) return(out)
  list(offset = stats::median(d), n = length(d))
}

## ---- thinning ------------------------------------------------------------------------------
# The seed of a plot's thinning: seed_for(EVO_SITE, plot, EVO_SEED_RUNG).
evo_seed <- function(plot) seed_for(EVO_SITE, plot, EVO_SEED_RUNG)

# Seeded point thinning of a canonical cloud to `target` points per m2, as
# freeze_clips.R thins a rung: set.seed(seed), then decimate_points with
# homogenize(density = target, res = EVO_THIN_RES), on R's default generators
# and one lidR thread. The caller's RNG kind, state and lidR threads are
# restored.
evo_thin <- function(las, target, seed) {
  if (!is.numeric(target) || length(target) != 1L || !is.finite(target) || target <= 0)
    stop("evo: the thinning target must be one positive density", call. = FALSE)
  old_kind <- RNGkind()
  old_seed <- get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  threads <- lidR::get_lidr_threads()
  on.exit({
    lidR::set_lidr_threads(threads)
    do.call(RNGkind, as.list(old_kind))
    if (is.null(old_seed)) {
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
        rm(".Random.seed", envir = .GlobalEnv)
    } else assign(".Random.seed", old_seed, envir = .GlobalEnv)
  }, add = TRUE)
  lidR::set_lidr_threads(1L)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  lidR::decimate_points(las, lidR::homogenize(density = target, res = EVO_THIN_RES))
}

## ---- reference admission -------------------------------------------------------------------
# The reference sources (docs/evo-reference-sources.json) as a data.frame, one
# row per source: id, title, link, open_access, access_route,
# positions_published, crs_documented, survey_method_stated, position_source,
# height_source, dbh_year_min, dbh_year_max (NA when no field diameter),
# plots (plot numbers joined by ";", "" when unknown), table (a file under the
# job directory, NA when none was obtained) and table_sha256 (its pinned
# SHA-256, required with a table; added after the review). The tried attempts
# stay in the file.
evo_reference_sources <- function(path) {
  if (!file.exists(path)) stop("evo: reference sources not found: ", path, call. = FALSE)
  j <- jsonlite::read_json(path, simplifyVector = FALSE)
  if (!length(j$sources)) stop("evo: ", path, " lists no source", call. = FALSE)
  lg <- function(x) if (is.null(x)) NA else as.logical(x)
  ch <- function(x) if (is.null(x)) NA_character_ else as.character(x)
  nm <- function(x) if (is.null(x)) NA_real_ else as.numeric(x)
  rows <- lapply(j$sources, function(s) {
    if (is.null(s$id) || is.null(s$open_access))
      stop("evo: every reference source needs id and open_access", call. = FALSE)
    data.frame(id = s$id, title = ch(s$title), link = ch(s$link),
               open_access = isTRUE(s$open_access), access_route = ch(s$access_route),
               positions_published = lg(s$positions_published),
               crs_documented = lg(s$crs_documented),
               survey_method_stated = lg(s$survey_method_stated),
               position_source = ch(s$position_source), height_source = ch(s$height_source),
               dbh_year_min = nm(s$dbh_field_years[[1]]),
               dbh_year_max = nm(if (length(s$dbh_field_years) > 1L) s$dbh_field_years[[2]] else
                 s$dbh_field_years[[1]]),
               plots = paste(unlist(s$plots), collapse = ";"), table = ch(s$table),
               table_sha256 = tolower(ch(s$table_sha256)), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  if (anyDuplicated(out$id)) stop("evo: duplicate reference source ids", call. = FALSE)
  bad <- !is.na(out$table) & !grepl("^[0-9a-f]{64}$", out$table_sha256)
  if (any(bad)) stop("evo: a source with a table needs its table_sha256 in hex: ",
                     paste(out$id[bad], collapse = ", "), call. = FALSE)
  out
}

# Live trees of at least EVO_MIN_DBH_CM inside one plot of a tree table with
# columns plot, dbh_cm, live (logical) and inside (inside the reference's own
# plot boundary). NA rows never count.
evo_count_trees <- function(trees, plot) {
  if (is.null(trees) || !nrow(trees)) return(0L)
  sum(trees$plot == plot & trees$live %in% TRUE & trees$inside %in% TRUE &
        !is.na(trees$dbh_cm) & trees$dbh_cm >= EVO_MIN_DBH_CM)
}

# The admission of every plot against every source (protocol, Reference
# admission): one row per plot x source with the four rules, n_trees (NA
# without a table) and failed (the failed rules joined by ";"). A source with
# a known plot list applies only to those plots. trees: a named list of tree
# tables by source id (evo_count_trees' columns).
evo_reference_admission <- function(plots, sources, trees = list()) {
  rows <- list()
  for (i in seq_len(nrow(sources))) {
    s <- sources[i, , drop = FALSE]
    cover <- if (nzchar(s$plots)) strsplit(s$plots, ";", fixed = TRUE)[[1]] else plots
    for (p in intersect(plots, cover)) {
      tb <- trees[[s$id]]
      n <- if (is.null(tb)) NA_integer_ else evo_count_trees(tb, p)
      r <- c(rule_open = isTRUE(s$open_access),
             rule_positions = isTRUE(s$positions_published) && isTRUE(s$crs_documented) &&
               isTRUE(s$survey_method_stated),
             rule_field_dbh = is.finite(s$dbh_year_min) && is.finite(s$dbh_year_max) &&
               s$dbh_year_min >= EVO_FIELD_YEARS[1] && s$dbh_year_max <= EVO_FIELD_YEARS[2],
             rule_trees = isTRUE(n >= EVO_MIN_TREES))
      rows[[length(rows) + 1L]] <- data.frame(
        plot = p, source = s$id, position_source = s$position_source,
        height_source = s$height_source, n_trees = n, as.list(r),
        admissible = all(r), failed = paste(.EVO_REF_RULES[!r], collapse = ";"),
        stringsAsFactors = FALSE)
    }
  }
  if (!length(rows))
    return(data.frame(plot = character(), source = character(), position_source = character(),
                      height_source = character(), n_trees = integer(), rule_open = logical(),
                      rule_positions = logical(), rule_field_dbh = logical(),
                      rule_trees = logical(), admissible = logical(), failed = character()))
  out <- do.call(rbind, rows)
  out[order(out$plot, out$source, method = "radix"), , drop = FALSE]
}

## ---- the stage 1 reading -------------------------------------------------------------------
# Totals of the reading (protocol, Stage 1 reading). cross: evo_crosswalk()
# with a logical `common` column; adm: evo_reference_admission(). Returns a
# list of counts, stage2_possible (at least EVO_MIN_STAGE2_PLOTS common plots
# with an admissible reference) and outcome: "reference not accessible" when
# no source is both open and a field reference of 2013 to 2015 (rule_open and
# rule_field_dbh) for any plot, the protocol's "tree-level field reference";
# else "stage 2 possible" or "fewer than ten admissible plots". An open table
# without field diameters of those years (scan-derived or of another year) is
# not a field reference, so it does not make the reference accessible.
evo_reading <- function(cross, adm) {
  common <- cross$plot[cross$common %in% TRUE]
  ok <- unique(adm$plot[adm$admissible %in% TRUE])
  sept <- cross$plot[cross$common %in% TRUE & cross$september %in% TRUE]
  n_ca <- length(intersect(common, ok))
  field <- if (is.null(adm$rule_field_dbh)) adm$rule_open %in% TRUE else
    adm$rule_open %in% TRUE & adm$rule_field_dbh %in% TRUE
  list(n_plots = nrow(cross), n_common = length(common), n_admissible = length(ok),
       n_common_admissible = n_ca, n_september = length(sept),
       n_september_admissible = length(intersect(sept, ok)),
       n_open_field_sources = length(unique(adm$source[field])),
       stage2_possible = n_ca >= EVO_MIN_STAGE2_PLOTS,
       outcome = if (!any(field)) "reference not accessible" else
         if (n_ca >= EVO_MIN_STAGE2_PLOTS) "stage 2 possible" else
           "fewer than ten admissible plots")
}

## ---- pulses, strips and dates on the footprint (added after the review) ---------------------
# The points, first returns and pulses of one cloud inside the footprint
# (`inside`, logical, over every point of the cloud). A pulse is a distinct GPS
# time (GPS time separates pulses in both Evo flights). Each pulse is placed at
# its anchor, the point with its lowest return number, as frozen_thin_pulses()
# places a pulse at its first point, so a pulse counts inside the footprint
# when its anchor does; a pulse whose first return falls outside and a later
# return inside is not counted. pulses_touching counts instead the distinct
# GPS times among the points inside, which also holds those. A pulse without a
# first return has none anywhere in the cloud. Returns list(n, n_first,
# pulses, pulses_touching, pulses_no_first, points_per_pulse (n / pulses),
# first_share (n_first / n), no_first_share (pulses_no_first / pulses)).
evo_pulse_stats <- function(gpstime, return_number, inside) {
  n <- sum(inside)
  if (!n) return(list(n = 0L, n_first = 0L, pulses = 0L, pulses_touching = 0L,
                      pulses_no_first = 0L, points_per_pulse = NA_real_,
                      first_share = NA_real_, no_first_share = NA_real_))
  rn <- return_number
  o <- order(gpstime, rn)
  anchor <- logical(length(gpstime))
  anchor[o] <- !duplicated(gpstime[o])
  u <- unique(gpstime)
  has_first <- tabulate(match(gpstime[rn %in% 1L], u), nbins = length(u)) > 0L
  a <- anchor & inside
  nf <- sum(!has_first[match(gpstime[a], u)])
  pulses <- sum(a)
  list(n = n, n_first = sum(inside & rn %in% 1L), pulses = pulses,
       pulses_touching = length(unique(gpstime[inside])), pulses_no_first = nf,
       points_per_pulse = if (pulses) n / pulses else NA_real_,
       first_share = sum(inside & rn %in% 1L) / n,
       no_first_share = if (pulses) nf / pulses else NA_real_)
}

# The strips of one cloud inside the footprint. A strip is a point source ID
# (the flight line a point came from) holding more than `min_share` of the
# points inside; a pass is a run of GPS times without a gap of more than `gap`
# seconds, holding more than `min_share` of them. Returns list(strips, passes,
# top_id (the strip with most points), top_share).
evo_strips <- function(point_source_id, gpstime, min_share = 0.02, gap = 30) {
  n <- length(point_source_id)
  if (!n) return(list(strips = 0L, passes = 0L, top_id = NA_integer_, top_share = NA_real_))
  tab <- table(point_source_id)
  o <- order(gpstime)
  run <- cumsum(c(TRUE, diff(gpstime[o]) > gap))
  pr <- tabulate(run) / n
  list(strips = sum(as.numeric(tab) / n > min_share), passes = sum(pr > min_share),
       top_id = as.integer(names(tab)[which.max(tab)]), top_share = max(tab) / n)
}

## ---- vertical datum check (beyond the protocol) --------------------------------------------
# The lowest return of each `res` cell of a cloud, as a raster over its extent
# with edges on multiples of res: the ground surface of a cloud without a
# ground class, biased upwards where no pulse reached the ground.
evo_lowest_surface <- function(las, res = 1) {
  D <- las@data
  r <- terra::rast(xmin = floor(min(D$X) / res) * res, xmax = ceiling(max(D$X) / res) * res,
                   ymin = floor(min(D$Y) / res) * res, ymax = ceiling(max(D$Y) / res) * res,
                   resolution = res, crs = "")
  terra::rasterize(cbind(D$X, D$Y), r, values = D$Z, fun = min)
}

# Heights of reference ground points (gx, gy, gz) minus a surface read
# bilinearly there: list(median, q25, q75, n), NA where no point has a value.
evo_datum_offset <- function(gx, gy, gz, surface) {
  z <- terra::extract(surface, cbind(gx, gy), method = "bilinear")[, 1]
  d <- gz - z
  d <- d[is.finite(d)]
  if (!length(d)) return(list(median = NA_real_, q25 = NA_real_, q75 = NA_real_, n = 0L))
  q <- stats::quantile(d, c(0.25, 0.75), names = FALSE)
  list(median = stats::median(d), q25 = q[1], q75 = q[2], n = length(d))
}
