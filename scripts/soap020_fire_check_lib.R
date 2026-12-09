# Pure helpers of the SOAP_020 fire check (soap020_fire_check.R): colour rules
# for ash- and char-coloured pixels of NEON's camera mosaic, band, square and
# ring shares around a plot centre, the distance to the nearest band whose ash
# share passes a threshold, the shape of ash-coloured patches, and pooled
# scores with one plot left out. No file or network access here.

## ---- colour rules, fixed before any number was computed at the plot -------
# Written down after a look by eye at the plot's window and at renders of two
# reference squares of the mosaic far from the plot (FC_REFERENCES), from the
# physics of the colours and the reference squares' statistics, and committed
# before any number was computed in the plot's window. The commits of one
# working session record that order; it is not a preregistration.
# Brightness is the mean of the three 8-bit bands; chroma is max - min of the
# bands; saturation is chroma / max (HSV saturation).
#
# Ash from complete combustion is grey to white and spectrally flat: bright
# and achromatic. The ash rules gate on a low saturation and on a brightness
# above the median of unburned ground. Saturation, a ratio, is unchanged only
# when one gain scales all three bands of a source image. Haze adds light to
# all three bands and lowers it, and the brightness floor depends on each
# source image's exposure; the report measures both effects in the reference
# squares (image_reference_columns.csv, image_reference_subregions.csv). In
# the burned reference square the median saturation of all pixels is 0.03.
FC_ASH_RULES <- data.frame(
  rule = c("ash", "ash_looser", "ash_stricter"),
  role = c("primary", "alternative", "alternative"),
  min_brightness = c(150, 130, 170),
  max_saturation = c(0.06, 0.06, 0.04),
  stringsAsFactors = FALSE)
# Char is black and flat, lit by the sun. Shadows are dark too, but lit by the
# blue sky, so their blue band tends to exceed their red one; the char rule
# keeps dark, achromatic pixels whose blue band does not exceed red. Charred
# ground in shadow fails that test, and dark sunlit bark or soil passes it, so
# the rule is reported, never used to place a burn edge (see the reference
# shares in the report).
FC_CHAR_RULE <- list(max_brightness = 100, max_chroma = 12)
# A 2 m band of northing passes when this share of its pixels is ash-coloured.
# Under the primary rule the unburned reference's largest band share is 0.45
# and the burned reference's smallest 0.57 (2 m by 40 m bands).
FC_BAND_THRESHOLDS <- c(primary = 0.50, lower = 0.30, higher = 0.70)
FC_BAND_M <- 2           # band height, m of northing
FC_STRIP_HALF_M <- 20    # bands span the centre's easting +- this (40 m wide)
FC_WINDOW_HALF_M <- 100  # the measured window: +- 100 m around the centre
FC_SQUARES_M <- c(scored = 10, base = 20)   # half-sides of the two squares
FC_RINGS_M <- c(0, 10, 20, 30, 40, 60, 80, 100)
# Added after review, descriptive only (no rule or threshold uses them): the
# 40 m strip from 20 to 100 m north of the centre, a comparison in the plot's
# own tile and outside the mapped perimeter (dx and dy ranges
# from the centre, m); and the triangle at the burned reference square's
# north-west corner, 30 m along its northern edge and 36 m along its western
# edge, inside a darker source image whose seam was placed by eye on a render
# of the square.
FC_STRIPS <- list("strip 20-100 m north" = c(-20, 20, 20, 100))
FC_BURNED_DARK_TRIANGLE <- c(x0 = 299250, y0 = 4100750, ax = 30, ay = 36)
# Shape of an ash-coloured patch (8-connected pixels): a down log is long and
# narrow. A patch is log-like when it holds at least FC_LOG_MIN_PX pixels and
# the ratio of the standard deviations of its pixel coordinates along its
# major and minor axes is at least FC_LOG_MIN_ELONGATION.
FC_LOG_MIN_PX <- 20L
FC_LOG_MIN_ELONGATION <- 3

# Reference squares (UTM 11N, m), both more than 500 m from the plot centre,
# placed before any image of them was viewed, from a table of candidate 100 m
# squares built from CAL FIRE's cached perimeters of the Blue (2021) and Creek
# (2020) fires and the distance to the plot. The burned square is the
# candidate deepest inside the Blue perimeter (249 m; the first of two tied).
# The unburned square follows no rule of that table: it was picked by hand as
# a 200 m square in the plot's own tile, outside both perimeters, near the
# candidates farthest from them.
FC_REFERENCES <- data.frame(
  name = c("unburned", "burned"),
  tile = c("2021_SOAP_5_299000_4101000_image.tif", "2021_SOAP_5_299000_4100000_image.tif"),
  xmin = c(299700, 299250), xmax = c(299900, 299350),
  ymin = c(4101700, 4100650), ymax = c(4101900, 4100750),
  stringsAsFactors = FALSE)

## ---- pixel colour ------------------------------------------------------------
fc_features <- function(R, G, B) {
  R <- as.numeric(R); G <- as.numeric(G); B <- as.numeric(B)
  mx <- pmax(R, G, B); chroma <- mx - pmin(R, G, B)
  list(brightness = (R + G + B) / 3, chroma = chroma,
       saturation = ifelse(mx > 0, chroma / mx, 0))
}

fc_ash <- function(R, G, B, min_brightness, max_saturation) {
  f <- fc_features(R, G, B)
  f$brightness >= min_brightness & f$saturation <= max_saturation
}

# Dark and achromatic; with not_blue, also blue band <= red band.
fc_char <- function(R, G, B, max_brightness = FC_CHAR_RULE$max_brightness,
                    max_chroma = FC_CHAR_RULE$max_chroma, not_blue = TRUE) {
  f <- fc_features(R, G, B)
  out <- f$brightness <= max_brightness & f$chroma <= max_chroma
  if (not_blue) out <- out & as.numeric(B) <= as.numeric(R)
  out
}

# Every flag of the check for pixel values R, G, B: one logical column per ash
# rule, char and dark_neutral (char without the blue test).
fc_flags <- function(R, G, B, ash_rules = FC_ASH_RULES) {
  out <- lapply(seq_len(nrow(ash_rules)), function(i)
    fc_ash(R, G, B, ash_rules$min_brightness[i], ash_rules$max_saturation[i]))
  names(out) <- ash_rules$rule
  out$char <- fc_char(R, G, B)
  out$dark_neutral <- fc_char(R, G, B, not_blue = FALSE)
  as.data.frame(out)
}

## ---- shares around the centre ----------------------------------------------
# Bands of northing `band` m high, from centre - window_half to centre +
# window_half, over pixels whose easting lies within strip_half of the
# centre's. x, y: pixel centres; flags: data frame of logical columns. Offsets
# dn_lo / dn_hi are relative to the centre's northing (a band holds pixels
# with dn_lo <= dy < dn_hi).
fc_band_profile <- function(x, y, flags, centre, strip_half = FC_STRIP_HALF_M,
                            window_half = FC_WINDOW_HALF_M, band = FC_BAND_M) {
  dx <- x - centre[1]; dy <- y - centre[2]
  keep <- abs(dx) <= strip_half & dy >= -window_half & dy < window_half
  lo <- seq(-window_half, window_half - band, by = band)
  k <- findInterval(dy[keep], lo)
  n <- tabulate(k, length(lo))
  out <- data.frame(dn_lo = lo, dn_hi = lo + band, n_px = n)
  for (v in names(flags))
    out[[paste0("share_", v)]] <- ifelse(n > 0, tabulate(k[flags[[v]][keep]], length(lo)) / n,
                                         NA_real_)
  out
}

# Shares in the squares (half-sides `squares`), in the rings between
# consecutive radii `rings`, both centred on the centre, and in the named
# rectangles `rects` (c(dx_lo, dx_hi, dy_lo, dy_hi) from the centre; as in
# the band profile, dx_lo <= dx <= dx_hi and dy_lo <= dy < dy_hi). A ring
# holds pixels with inner <= r < outer.
fc_region_shares <- function(x, y, flags, centre, squares = FC_SQUARES_M,
                             rings = FC_RINGS_M, rects = list()) {
  dx <- x - centre[1]; dy <- y - centre[2]; r <- sqrt(dx^2 + dy^2)
  one <- function(region, kind, inner, outer, sel) {
    row <- data.frame(region = region, kind = kind, inner_m = inner, outer_m = outer,
                      n_px = sum(sel), stringsAsFactors = FALSE)
    for (v in names(flags)) row[[paste0("share_", v)]] <- if (any(sel)) mean(flags[[v]][sel]) else NA_real_
    row
  }
  sq <- lapply(names(squares), function(s) {
    h <- squares[[s]]
    one(s, "square", 0, h, abs(dx) <= h & abs(dy) <= h)
  })
  rg <- lapply(seq_len(length(rings) - 1L), function(i)
    one(sprintf("ring %g-%g m", rings[i], rings[i + 1L]), "ring", rings[i], rings[i + 1L],
        r >= rings[i] & r < rings[i + 1L]))
  rc <- lapply(names(rects), function(nm) {
    b <- rects[[nm]]
    one(nm, "strip", b[3], b[4], dx >= b[1] & dx <= b[2] & dy >= b[3] & dy < b[4])
  })
  do.call(rbind, c(sq, rg, rc))
}

# Pixels inside the right triangle with its right angle at (x0, y0) and legs
# running ax east and ay south of it (the corner of a square at its
# north-west corner).
fc_corner_triangle <- function(x, y, x0, y0, ax, ay)
  x >= x0 & y <= y0 & (x - x0) / ax + (y0 - y) / ay < 1

# Nearest band south and north of the centre whose share in column `col`
# reaches `threshold`. Distances are to the band's near edge: from the centre,
# and from the edge of each square (negative when the band reaches inside the
# square). A band that holds the centre is at distance 0 in both directions.
fc_passing_distance <- function(profile, col, threshold, squares = FC_SQUARES_M) {
  pass <- !is.na(profile[[col]]) & profile[[col]] >= threshold
  one <- function(direction) {
    d <- if (direction == "south") pmax(0, -profile$dn_hi) else pmax(0, profile$dn_lo)
    side <- if (direction == "south") profile$dn_lo < 0 else profile$dn_hi > 0
    i <- which(pass & side)
    row <- data.frame(direction = direction, threshold = threshold,
                      band_dn_lo = NA_real_, band_dn_hi = NA_real_, from_centre_m = NA_real_,
                      stringsAsFactors = FALSE)
    if (length(i)) {
      j <- i[which.min(d[i])]
      row$band_dn_lo <- profile$dn_lo[j]; row$band_dn_hi <- profile$dn_hi[j]
      row$from_centre_m <- d[j]
    }
    for (s in names(squares)) row[[paste0("from_", s, "_edge_m")]] <- row$from_centre_m - squares[[s]]
    row
  }
  rbind(one("south"), one("north"))
}

## ---- patch shapes ---------------------------------------------------------------
# One row per patch label (NA = not in a patch): pixel count, and the ratio of
# the standard deviations of the pixel coordinates along the patch's major and
# minor axes. The minor variance is floored at a pixel's own variance
# (res^2 / 12), so a one-pixel-wide line has a finite ratio.
fc_patch_shapes <- function(label, x, y, res) {
  keep <- !is.na(label)
  if (!any(keep)) return(data.frame(patch = integer(), n_px = integer(), elongation = numeric()))
  label <- label[keep]; x <- x[keep]; y <- y[keep]
  ids <- sort(unique(label)); g <- match(label, ids)
  n <- tabulate(g, length(ids))
  mx <- rowsum(x, g)[, 1] / n; my <- rowsum(y, g)[, 1] / n
  cx <- x - mx[g]; cy <- y - my[g]
  sxx <- rowsum(cx * cx, g)[, 1] / n; syy <- rowsum(cy * cy, g)[, 1] / n
  sxy <- rowsum(cx * cy, g)[, 1] / n
  tr <- sxx + syy; det <- sxx * syy - sxy^2
  disc <- sqrt(pmax(0, tr^2 / 4 - det))
  floor_v <- res^2 / 12
  l1 <- tr / 2 + disc + floor_v; l2 <- pmax(tr / 2 - disc, 0) + floor_v
  data.frame(patch = ids, n_px = n, elongation = sqrt(l1 / l2))
}

fc_log_like <- function(shapes, min_px = FC_LOG_MIN_PX, min_elongation = FC_LOG_MIN_ELONGATION)
  shapes$n_px >= min_px & shapes$elongation >= min_elongation

## ---- scores with one plot left out ---------------------------------------
# Pooled recall, precision and F1 per group with and without one plot, by
# summed counts through master_tables_lib.R's mt_boot_scores() (one draw of
# unit weights: the estimate only). rows: one per site x plot x group cell
# with TP, n_ref, n_det and tp_core. Returns one row per group with both
# estimates and the change (without - with).
fc_drop_one <- function(rows, site, plot, group_cols = c("detector", "rung")) {
  est <- function(x) {
    ids <- sort(unique(paste(x$site, x$plot, sep = "::")))
    W <- matrix(1L, length(ids), 1L, dimnames = list(ids, NULL))
    by_grp <- split(x, do.call(paste, c(x[group_cols], sep = "|")))
    do.call(rbind, lapply(by_grp, function(g) {
      gid <- sort(unique(paste(g$site, g$plot, sep = "::")))
      Wg <- W[gid, , drop = FALSE]
      mt_boot_scores(g, Wg, group_cols)$estimate
    }))
  }
  drop <- rows$site == site & rows$plot == plot
  if (!any(drop)) stop("The plot to leave out is not in the rows: ", site, " ", plot)
  a <- est(rows); b <- est(rows[!drop, , drop = FALSE])
  key <- function(x) do.call(paste, c(x[group_cols], sep = "|"))
  b <- b[match(key(a), key(b)), , drop = FALSE]
  out <- a[group_cols]
  out$n_plots <- a$n_plots; out$n_ref <- a$n_ref; out$n_det <- a$n_det
  out$n_ref_without <- b$n_ref; out$n_det_without <- b$n_det
  for (m in c("recall", "precision", "F1")) {
    out[[m]] <- a[[m]]; out[[paste0(m, "_without")]] <- b[[m]]
    out[[paste0("d_", m)]] <- b[[m]] - a[[m]]
  }
  rownames(out) <- NULL
  out
}

# Largest change in pooled recall that leaving out n_plot of n_total
# reference stems can make: |dR| = n_plot |R - r_plot| / (n_total - n_plot)
# <= n_plot / (n_total - n_plot), with R and the plot's recall r_plot in [0, 1].
fc_recall_bound <- function(n_plot, n_total) n_plot / (n_total - n_plot)
