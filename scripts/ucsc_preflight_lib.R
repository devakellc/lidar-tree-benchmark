# Pure helpers for the UC Santa Cruz Forest Ecology Research Plot preflight
# (docs/ucsc-plot-preflight-protocol.md): census columns, the reference gate,
# individuals, the plot-to-map transform and its plausibility check, scoring
# cells, cloud measurements and the decision rule. No side effects at source
# time; heavy packages are used via pkg::fun so the library sources cheaply in
# tests. The cloud helpers reuse the Open Forest Observatory preflight's
# (ofo_preflight_lib.R), which the caller sources first.

# ---- Constants of the protocol -----------------------------------------------

UCSC_SIDE <- 400          # m, side of the plot square in the plot frame
UCSC_QUADRAT <- 20        # m, quadrat and grid step
UCSC_CELL <- 40           # m, scoring cell
UCSC_MARGIN <- 4          # m, matching radius kept between cell and boundary
UCSC_FLOOR_MM <- 100      # mm, diameter gate (10 cm)
UCSC_MIN_STEMS <- 6       # reference stems for a headline cell
UCSC_MIN_CELLS <- 30      # headline cells needed by criterion (c)
UCSC_MAX_GAP_DAYS <- 1461 # four years, criterion (d)
UCSC_MAX_ACC_M <- 2       # m, stated positional accuracy, criterion (a)
UCSC_MIN_COVER <- 0.99    # share of 5 m cells holding a kept return
UCSC_BUFFER <- 20         # m, buffer around the plot for coverage and pulls
UCSC_POS_TOL <- 0.1       # m, boles of one individual "at one position"
UCSC_EPSG <- 32610L       # WGS 84 / UTM zone 10N, the package's UTM frame
UCSC_FLIGHTS <- c(ql1 = "CA_SantaCruzCounty_2020", ql2 = "CA_FEMA_Z4_B1_2018")
UCSC_FALLBACK_FLIGHT_DATE <- as.Date("2020-04-02")
# Forests 15: 164 (2024), section 2.1 and 2.2: the south-west corner and the
# declination of the 2006 mapping.
UCSC_CORNER <- list(lat = 37.012416, lon = -122.074833, E = 582305.3, N = 4096649.8)
UCSC_DECLINATION_2006 <- 14.667
.ucsc_eps <- 1e-9

# ---- Species groups ------------------------------------------------------------

# Groups of the protocol. "Other named trees" are coast live oak, Shreve oak
# and Pacific madrone: with redwood, tanoak and Douglas-fir, the six tree
# species the Forests paper names in section 3.3 (of 13 tree species).
UCSC_GROUPS <- c(SEQUSE = "redwood", LITHDE = "tanoak", PSEUME = "Douglas-fir",
                 QUERAG = "other named trees", QUERPA = "other named trees",
                 ARBUME = "other named trees")
UCSC_GROUP_LEVELS <- c("redwood", "tanoak", "Douglas-fir", "other named trees",
                       "other species")
# Habit of every species code, from the "Habit" column of Table 1 of the
# Forests paper (read on 7 December 2026): 13 trees, 18 shrubs and 3 lianas,
# the totals the package's description gives. Counted separately; no
# growth-form rule is applied to the reference.
UCSC_GROWTH_FORM <- c(
  ACERMA = "tree", ARBUME = "tree", ERIOJA = "tree", EUCAGL = "tree", ILEXAQ = "tree",
  LITHDE = "tree", PINUAT = "tree", PINUPO = "tree", PSEUME = "tree", QUERAG = "tree",
  QUERPA = "tree", SEQUSE = "tree", UMBECA = "tree",
  ADENFA = "shrub", ARCTAN = "shrub", ARCTCR = "shrub", BACCPI = "shrub", CEANTH = "shrub",
  CORYCO = "shrub", COTOFR = "shrub", COTOPA = "shrub", CRATMO = "shrub", HETEAR = "shrub",
  MORECA = "shrub", PYRAAN = "shrub", RHAMCA = "shrub", RHODOC = "shrub", RIBEDI = "shrub",
  SALILA = "shrub", SAMBNI = "shrub", VACCOV = "shrub",
  HEDEHE = "liana", LONIHI = "liana", TOXIDI = "liana")

ucsc_species_group <- function(code6) {
  g <- unname(UCSC_GROUPS[as.character(code6)])
  g[is.na(g)] <- "other species"
  factor(g, levels = UCSC_GROUP_LEVELS)
}

# Habit of a species code; "unclassed" for a code missing from Table 1.
ucsc_growth_form <- function(code6) {
  g <- unname(UCSC_GROWTH_FORM[as.character(code6)])
  g[is.na(g)] <- "unclassed"
  g
}

ucsc_shrub_liana <- function(code6) ucsc_growth_form(code6) %in% c("shrub", "liana")

# Diameter classes that replace crown class (lower bounds included).
ucsc_dbh_class <- function(dsh_mm) {
  d <- as.numeric(dsh_mm) / 10
  as.character(cut(d, c(10, 30, 60, Inf), right = FALSE,
                   labels = c("10-30 cm", "30-60 cm", ">=60 cm")))
}

# ---- Census columns ------------------------------------------------------------

# Dates are stored as m/d/yy (two-digit years, all after 2000 here).
ucsc_parse_date <- function(x) {
  x <- trimws(as.character(x))
  d <- as.Date(x, format = "%m/%d/%y")
  iso <- is.na(d) & grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)
  d[iso] <- as.Date(x[iso])
  d
}

# Status values are compared after trimming white space: one FERP3 value is
# "living" followed by a tab.
ucsc_clean_status <- function(x) {
  s <- trimws(as.character(x))
  s[!is.na(s) & !nzchar(s)] <- NA_character_
  s
}

# South-west corner of a quadrat name such as "E080_N160".
ucsc_parse_quadrat <- function(q) {
  m <- regmatches(q, regexec("^E([0-9]+)_N([0-9]+)$", q))
  data.frame(qe = vapply(m, function(v) if (length(v) == 3) as.numeric(v[2]) else NA_real_, 0),
             qn = vapply(m, function(v) if (length(v) == 3) as.numeric(v[3]) else NA_real_, 0))
}

# One row per bole recorded in census k (a non-missing status or date in that
# census). `D` is the stem table as read. Diameter: dsh<k>_mm; in FERP1 the
# untagged multi-stem diameter dsh1m_mm where dsh1_mm is missing. Identifier:
# tag with stemtag, or with stemtag1 for FERP1 multi-stem rows.
ucsc_census_boles <- function(D, k) {
  D <- data.table::as.data.table(D)
  st <- ucsc_clean_status(D[[paste0("status", k)]])
  dt <- ucsc_parse_date(D[[paste0("date", k)]])
  rec <- !is.na(st) | !is.na(dt)
  dsh <- as.numeric(D[[paste0("dsh", k, "_mm")]])
  if (k == 1L && "dsh1m_mm" %in% names(D))
    dsh <- ifelse(is.na(dsh), as.numeric(D$dsh1m_mm), dsh)
  stem <- if (k == 1L && "stemtag1" %in% names(D))
    ifelse(is.na(D$stemtag1), D$stemtag, D$stemtag1) else D$stemtag
  raw_status <- as.character(D[[paste0("status", k)]])
  B <- data.table::data.table(
    census = as.integer(k), row = seq_len(nrow(D)), tag = D$tag, stem = as.integer(stem),
    bole_id = sprintf("%s-%s", D$tag, stem), code6 = D$code6, quadrat = D$quadrat,
    x = as.numeric(D$east_m), y = as.numeric(D$north_m),
    E = as.numeric(D$east_UTM), N = as.numeric(D$north_UTM),
    dsh_mm = dsh, date = dt, status = st,
    status_trimmed = !is.na(raw_status) & !is.na(st) & raw_status != st,
    condition = trimws(as.character(D[[paste0("condition", k)]])),
    irreg_dsh = !is.na(D$irreg_dsh),
    random = !is.na(D$locfix) & trimws(D$locfix) == "loc_rand_inQ")
  B <- B[rec]
  ucsc_gate_boles(B)
}

# Gate and reference flags of census boles (columns status, dsh_mm, x, y, E,
# N, random). `gate`: living with a diameter of at least the floor; `ref`:
# gate, both coordinate pairs present and not given a random position.
ucsc_gate_boles <- function(B, floor_mm = UCSC_FLOOR_MM) {
  B[, live := !is.na(status) & status == "living"]
  B[, gate := live & !is.na(dsh_mm) & dsh_mm >= floor_mm - .ucsc_eps]
  B[, has_xy := !is.na(x) & !is.na(y) & !is.na(E) & !is.na(N)]
  B[, ref := gate & has_xy & !random]
  B[, exclusion := ifelse(!gate, NA_character_,
                          ifelse(random, "random_position",
                                 ifelse(!has_xy, "no_coordinates", "none")))]
  B[, species_group := ucsc_species_group(code6)]
  B[, shrub_liana := ucsc_shrub_liana(code6)]
  B[, dbh_class := ucsc_dbh_class(ifelse(gate, dsh_mm, NA_real_))]
  B[]
}

# Boles that may be live but fall outside the gate of census k, counted
# beside the population and never added to it: recorded living without a
# diameter, and recorded nodata in census k after passing the gate (living,
# at least the floor) in census k - 1.
ucsc_outside_gate_live <- function(D, k, floor_mm = UCSC_FLOOR_MM) {
  st <- ucsc_clean_status(D[[paste0("status", k)]])
  dsh <- as.numeric(D[[paste0("dsh", k, "_mm")]])
  if (k == 1L && "dsh1m_mm" %in% names(D)) dsh <- ifelse(is.na(dsh), as.numeric(D$dsh1m_mm), dsh)
  out <- c(living_without_diameter = sum(st %in% "living" & is.na(dsh)),
           nodata_after_gate_in_previous_census = NA_integer_)
  if (k > 1L) {
    sp <- ucsc_clean_status(D[[paste0("status", k - 1L)]])
    dp <- as.numeric(D[[paste0("dsh", k - 1L, "_mm")]])
    if (k - 1L == 1L && "dsh1m_mm" %in% names(D))
      dp <- ifelse(is.na(dp), as.numeric(D$dsh1m_mm), dp)
    out[[2]] <- sum(st %in% "nodata" & sp %in% "living" & !is.na(dp) &
                      dp >= floor_mm - .ucsc_eps)
  }
  out
}

# ---- Census dates and the reference census -----------------------------------

# Span and median of each census's observation dates. `B`: census boles of
# one or more censuses (columns census, date).
ucsc_census_dates <- function(B) {
  B <- data.table::as.data.table(B)
  B[!is.na(date), .(n_dated = .N, first = min(date), last = max(date),
                    median = stats::median(date)), by = census][order(census)]
}

ucsc_nearest_census <- function(census_dates, flight_date) {
  cd <- data.table::as.data.table(census_dates)
  gap <- abs(as.numeric(cd$median - as.Date(flight_date)))
  cd$census[which.min(gap)]
}

ucsc_gap_years <- function(d, flight_date) as.numeric(as.Date(flight_date) - d) / 365.25

# ---- Individuals -----------------------------------------------------------------

# One row per individual (tag) of a census with at least one gate-passing
# bole. Position: the boles' shared position when they lie within `tol` of
# each other, else the primary stem (stem 1) when it passes the gate, else
# unresolved. An individual with a gate-passing bole given a random position
# or lacking coordinates is excluded. Its diameter class is that of its
# largest gate-passing bole; its species is the code most of its
# gate-passing boles carry, and a tie goes to the alphabetically first code.
ucsc_individuals <- function(B, tol = UCSC_POS_TOL) {
  B <- data.table::as.data.table(B)
  G <- B[gate %in% TRUE]
  if (!nrow(G)) return(data.table::data.table())
  I <- G[, {
    bad_rand <- any(random); bad_xy <- any(!has_xy)
    ok <- has_xy & !random
    spread <- if (sum(ok) > 1) max(stats::dist(cbind(x[ok], y[ok]))) else 0
    prim <- which(stem == 1L & ok)
    rule <- if (bad_rand) "excluded_random_position" else if (bad_xy) "excluded_no_coordinates" else
      if (spread <= tol + .ucsc_eps) "shared_position" else if (length(prim)) "primary_stem" else
        "unresolved"
    pick <- if (rule == "shared_position") which(ok)[1] else if (rule == "primary_stem") prim[1] else NA
    big <- which.max(dsh_mm)
    tb <- table(code6)                       # names in alphabetical order
    sp <- names(tb)[which.max(tb)]           # first maximum: ties alphabetical
    list(n_gate_boles = .N, max_dsh_mm = max(dsh_mm), spread_m = spread, position_rule = rule,
         x = if (is.na(pick)) NA_real_ else x[pick], y = if (is.na(pick)) NA_real_ else y[pick],
         E = if (is.na(pick)) NA_real_ else E[pick], N = if (is.na(pick)) NA_real_ else N[pick],
         code6 = sp, n_species = data.table::uniqueN(code6), date = date[big])
  }, by = .(census, tag)]
  I[, ref := position_rule %in% c("shared_position", "primary_stem")]
  I[, species_group := ucsc_species_group(code6)]
  I[, shrub_liana := ucsc_shrub_liana(code6)]
  I[, dbh_class := ucsc_dbh_class(max_dsh_mm)]
  I[]
}

# ---- Plot frame to map frame ---------------------------------------------------

# Least-squares four-parameter similarity from plot (x, y) to map (E, N):
# E = a x - b y + tx, N = b x + a y + ty. Rotation is counter-clockwise from
# the plot's east axis to the map's east axis.
ucsc_fit_similarity <- function(x, y, E, N) {
  ok <- is.finite(x) & is.finite(y) & is.finite(E) & is.finite(N)
  x <- x[ok]; y <- y[ok]; E <- E[ok]; N <- N[ok]
  if (length(x) < 2) stop("need at least two point pairs")
  mx <- mean(x); my <- mean(y); mE <- mean(E); mN <- mean(N)
  u <- x - mx; v <- y - my; p <- E - mE; q <- N - mN
  den <- sum(u^2 + v^2)
  a <- sum(u * p + v * q) / den
  b <- sum(u * q - v * p) / den
  tx <- mE - a * mx + b * my
  ty <- mN - b * mx - a * my
  fit <- list(a = a, b = b, tx = tx, ty = ty, n = length(x),
              scale = sqrt(a^2 + b^2), rotation_ccw_deg = atan2(b, a) * 180 / pi)
  pr <- ucsc_to_map(fit, x, y)
  r <- sqrt((pr$E - E)^2 + (pr$N - N)^2)
  fit$rms_m <- sqrt(mean(r^2)); fit$max_m <- max(r)
  fit$p99_m <- unname(stats::quantile(r, 0.99, type = 7))
  fit
}

ucsc_to_map <- function(fit, x, y) {
  list(E = fit$a * x - fit$b * y + fit$tx, N = fit$b * x + fit$a * y + fit$ty)
}

ucsc_to_plot <- function(fit, E, N) {
  p <- E - fit$tx; q <- N - fit$ty; s2 <- fit$a^2 + fit$b^2
  list(x = (fit$a * p + fit$b * q) / s2, y = (fit$a * q - fit$b * p) / s2)
}

# Azimuth of true north in the projected frame, degrees clockwise from grid
# north (negative east of the central meridian in the northern hemisphere).
ucsc_true_north_azimuth <- function(lat, lon, epsg = UCSC_EPSG, dlat = 0.01) {
  p <- sf::st_sfc(sf::st_point(c(lon, lat)), sf::st_point(c(lon, lat + dlat)), crs = 4326)
  xy <- sf::st_coordinates(sf::st_transform(p, epsg))
  atan2(xy[2, 1] - xy[1, 1], xy[2, 2] - xy[1, 2]) * 180 / pi
}

# The declared plausibility check. Clockwise rotations of the plot frame
# against grid north: fitted, and expected = declination + azimuth of true
# north in the grid.
ucsc_frame_check <- function(fit, corner = UCSC_CORNER, declination = UCSC_DECLINATION_2006,
                             epsg = UCSC_EPSG) {
  ll <- sf::st_coordinates(sf::st_transform(
    sf::st_sfc(sf::st_point(c(corner$lon, corner$lat)), crs = 4326), epsg))
  o <- ucsc_to_map(fit, 0, 0)
  tn <- ucsc_true_north_azimuth(corner$lat, corner$lon, epsg)
  data.frame(
    n_pairs = fit$n, scale = fit$scale, rotation_cw_fitted_deg = -fit$rotation_ccw_deg,
    true_north_azimuth_deg = tn, rotation_cw_expected_deg = declination + tn,
    rotation_difference_deg = -fit$rotation_ccw_deg - (declination + tn),
    residual_rms_m = fit$rms_m, residual_p99_m = fit$p99_m, residual_max_m = fit$max_m,
    corner_latlon_E = ll[1, 1], corner_latlon_N = ll[1, 2],
    corner_latlon_vs_utm_m = sqrt((ll[1, 1] - corner$E)^2 + (ll[1, 2] - corner$N)^2),
    origin_fitted_E = o$E, origin_fitted_N = o$N,
    origin_vs_corner_m = sqrt((o$E - corner$E)^2 + (o$N - corner$N)^2))
}

# Largest number of decimals among coordinate values stored as text.
ucsc_decimals <- function(x) {
  x <- trimws(as.character(x)); x <- x[!is.na(x) & nzchar(x)]
  if (!length(x)) return(NA_integer_)
  max(nchar(sub("^[^.]*\\.?", "", x)))
}

# Residuals that rounding both coordinates to `step` alone would give, if the
# rounded values were computed exactly from the plot frame: the root mean
# square of a uniform error in two axes and its largest value.
ucsc_rounding_residuals <- function(step) {
  c(rms_m = step * sqrt(2 / 12), max_m = step * sqrt(2) / 2)
}

# Point scale factor of the projection at the corner (projected over
# ellipsoidal distance across a short baseline) and the combined factor for
# ground distances at each height in `heights` (m above the ellipsoid; the
# elevation factor uses the mean Earth radius). Added after the declaration.
ucsc_scale_check <- function(corner = UCSC_CORNER, epsg = UCSC_EPSG, heights = c(296, 335),
                             d = 0.005) {
  old <- suppressMessages(sf::sf_use_s2(FALSE))
  on.exit(suppressMessages(sf::sf_use_s2(old)))
  p <- sf::st_sfc(sf::st_point(c(corner$lon, corner$lat)),
                  sf::st_point(c(corner$lon + d, corner$lat + d)), crs = 4326)
  g <- as.numeric(sf::st_distance(p[1], p[2]))
  xy <- sf::st_coordinates(sf::st_transform(p, epsg))
  k <- sqrt(sum((xy[2, ] - xy[1, ])^2)) / g
  out <- data.frame(grid_scale_factor = k)
  for (h in heights) out[[sprintf("combined_scale_factor_%dm", as.integer(h))]] <- k * 6371000 /
      (6371000 + h)
  out
}

# Plot square (optionally buffered by `buffer` m on the ground) as an sf
# polygon in the map frame. A buffered polygon is built with the distance
# buffer / cos(pi / (4 * nquad)) so that its straight chords circumscribe the
# rounded corners; the whole outline therefore lies outside the true buffer,
# by 6.9 mm along the straight sides for 20 m and nquad = 30. Measurements
# use the exact buffer (ucsc_dist_to_square), not this polygon.
ucsc_plot_polygon <- function(fit, side = UCSC_SIDE, buffer = 0, epsg = UCSC_EPSG,
                              nquad = 30L) {
  sq <- rbind(c(0, 0), c(side, 0), c(side, side), c(0, side), c(0, 0))
  m <- ucsc_to_map(fit, sq[, 1], sq[, 2])
  g <- sf::st_sfc(sf::st_polygon(list(cbind(m$E, m$N))), crs = epsg)
  if (buffer > 0) g <- sf::st_buffer(g, buffer / cos(pi / (4 * nquad)), nQuadSegs = nquad)
  g
}

# Ground distance (m) of plot-frame points to the plot square; 0 inside.
ucsc_dist_to_square <- function(x, y, fit, side = UCSC_SIDE) {
  dx <- pmax(0, -x, x - side); dy <- pmax(0, -y, y - side)
  sqrt(dx^2 + dy^2) * fit$scale
}

# ---- Scoring cells ---------------------------------------------------------------

# Cells of `cell` m with edges on multiples of `step`, wholly inside the
# square [0, side] with at least `margin` between cell and boundary. Of the
# grid phases (multiples of step below cell), the one keeping most cells;
# ties to the smaller east, then north offset.
ucsc_cell_grid <- function(side = UCSC_SIDE, cell = UCSC_CELL, margin = UCSC_MARGIN,
                           step = UCSC_QUADRAT) {
  ph <- seq(0, cell - step, by = step)
  starts <- function(p) {
    s <- seq(p, side, by = cell)
    s[s >= margin - .ucsc_eps & s + cell <= side - margin + .ucsc_eps]
  }
  best <- NULL
  for (px in ph) for (py in ph) {
    n <- length(starts(px)) * length(starts(py))
    if (is.null(best) || n > best$n) best <- list(px = px, py = py, n = n)
  }
  g <- expand.grid(x0 = starts(best$px), y0 = starts(best$py))
  g <- g[order(g$y0, g$x0), ]
  data.frame(cell_id = sprintf("E%03d_N%03d", as.integer(g$x0), as.integer(g$y0)),
             x0 = g$x0, y0 = g$y0, x1 = g$x0 + cell, y1 = g$y0 + cell,
             phase_e = best$px, phase_n = best$py, row.names = NULL)
}

# Cell of each plot-frame point: lower edges included, upper excluded; NA
# outside every cell.
ucsc_assign_cells <- function(x, y, cells) {
  out <- rep(NA_character_, length(x))
  for (i in seq_len(nrow(cells))) {
    hit <- !is.na(x) & !is.na(y) & x >= cells$x0[i] & x < cells$x1[i] &
      y >= cells$y0[i] & y < cells$y1[i]
    out[hit] <- cells$cell_id[i]
  }
  out
}

# Reference stems per cell, by diameter class. `ids`: cell of each reference
# stem; `cls`: its diameter class.
ucsc_cell_counts <- function(cells, ids, cls) {
  out <- data.frame(cell_id = cells$cell_id, n = 0L)
  tab <- table(factor(ids, levels = cells$cell_id))
  out$n <- as.integer(tab[cells$cell_id])
  for (c in c("10-30 cm", "30-60 cm", ">=60 cm")) {
    t2 <- table(factor(ids[cls %in% c], levels = cells$cell_id))
    out[[paste0("n_", gsub("[^0-9a-z]+", "_", sub(">=", "ge", c)))]] <- as.integer(t2[cells$cell_id])
  }
  out
}

# Quadrats of the square with no row in a census.
ucsc_empty_quadrats <- function(quadrats, side = UCSC_SIDE, step = UCSC_QUADRAT) {
  all <- expand.grid(e = seq(0, side - step, by = step), n = seq(0, side - step, by = step))
  names_all <- sprintf("E%03d_N%03d", as.integer(all$e), as.integer(all$n))
  sort(setdiff(names_all, unique(quadrats)))
}

# ---- Clouds ------------------------------------------------------------------------

# readers.ept over a polygon in the resource's SRS (every class kept) ->
# reproject to the map frame -> crop to the buffered plot polygon in the map
# frame -> uncompressed LAS 1.4 (point format 6). No class is dropped here;
# the kept-return rule applies when the cloud is measured.
ucsc_pull_pipeline <- function(ept_url, read_wkt, out_epsg, crop_wkt, out_las, grid) {
  list(
    list(type = "readers.ept", filename = ept_url, polygon = read_wkt),
    list(type = "filters.reprojection", out_srs = sprintf("EPSG:%d", as.integer(out_epsg))),
    list(type = "filters.crop", polygon = crop_wkt),
    c(list(type = "writers.las", filename = out_las, minor_version = 4, dataformat_id = 6),
      grid))
}

# Returns per classification code: over every return of the area and with
# the withheld flag.
ucsc_class_table <- function(cls, withheld, area) {
  cls <- as.integer(cls); w <- withheld %in% TRUE
  if (!length(cls)) return(data.frame(area = character(), class = integer(), n = integer(),
                                      n_withheld = integer(), share = numeric()))
  t <- table(cls); tw <- tapply(w, cls, sum)
  data.frame(area = area, class = as.integer(names(t)), n = as.integer(t),
             n_withheld = as.integer(tw[names(t)]), share = as.numeric(t) / length(cls))
}

# Measurements of one cloud. `D`: X, Y, gpstime, ReturnNumber,
# NumberOfReturns, Classification, Withheld_flag (and optionally Z) of every
# stored return in the map frame; `fit`: plot-to-map transform; `cells`:
# scoring cells (plot frame).
ucsc_measure_cloud <- function(D, fit, cells, side = UCSC_SIDE, buffer = UCSC_BUFFER,
                               cov_cell = 5) {
  D <- data.table::as.data.table(D)
  wh <- if (is.null(D$Withheld_flag)) rep(FALSE, nrow(D)) else D$Withheld_flag %in% TRUE
  keep <- ofo_keep_returns(D$Classification, wh)
  pp <- ucsc_to_plot(fit, D$X, D$Y)
  dist <- ucsc_dist_to_square(pp$x, pp$y, fit, side)
  in_plot <- dist <= 0
  in_buf <- dist <= buffer + .ucsc_eps
  area_plot <- (side * fit$scale)^2
  first <- D$ReturnNumber == 1L
  # Coverage: 5 m cells of the map frame whose centre lies in the buffered plot.
  pol <- ucsc_plot_polygon(fit, side, buffer)
  b <- sf::st_bbox(pol)
  x0 <- floor(b[["xmin"]] / cov_cell) * cov_cell; y0 <- floor(b[["ymin"]] / cov_cell) * cov_cell
  nx <- ceiling((b[["xmax"]] - x0) / cov_cell); ny <- ceiling((b[["ymax"]] - y0) / cov_cell)
  g <- expand.grid(i = seq_len(nx) - 1L, j = seq_len(ny) - 1L)
  cx <- x0 + (g$i + 0.5) * cov_cell; cy <- y0 + (g$j + 0.5) * cov_cell
  cp <- ucsc_to_plot(fit, cx, cy)
  cd <- ucsc_dist_to_square(cp$x, cp$y, fit, side)
  inb <- cd <= buffer + .ucsc_eps; inp <- cd <= 0
  k <- keep & in_buf
  ix <- floor((D$X[k] - x0) / cov_cell); iy <- floor((D$Y[k] - y0) / cov_cell)
  occ <- unique(ix + iy * nx)
  cid <- g$i + g$j * nx
  hit <- cid %in% occ
  # Flight dates from the kept returns inside the plot.
  t <- D$gpstime[keep & in_plot]
  dates <- ofo_gps_date(t)
  days <- ofo_flight_days(t)
  tab_days <- if (length(dates)) table(format(dates[!is.na(dates)])) else integer()
  cl <- rbind(ucsc_class_table(D$Classification[in_buf], wh[in_buf], "plot_and_buffer"),
              ucsc_class_table(D$Classification[in_plot], wh[in_plot], "plot"))
  noise <- function(m) if (any(m)) mean(D$Classification[m] %in% c(7L, 18L)) else NA_real_
  # Per scoring cell.
  cid_pt <- ucsc_assign_cells(pp$x[keep & in_plot], pp$y[keep & in_plot], cells)
  fr_pt <- first[keep & in_plot]
  cell_area <- (UCSC_CELL * fit$scale)^2
  per_cell <- data.frame(cell_id = cells$cell_id,
                         n_all = as.integer(table(factor(cid_pt, levels = cells$cell_id))),
                         n_first = as.integer(table(factor(cid_pt[fr_pt], levels = cells$cell_id))))
  per_cell$dens_all <- per_cell$n_all / cell_area
  per_cell$dens_first <- per_cell$n_first / cell_area
  # Heights of the kept ground returns (class 2) inside the plot, as stored.
  gz <- if (is.null(D$Z)) numeric() else D$Z[keep & in_plot & D$Classification == 2L]
  zq <- function(p) if (length(gz)) unname(stats::quantile(gz, p, type = 7)) else NA_real_
  list(
    summary = data.frame(
      n_returns = nrow(D), n_returns_buffer = sum(in_buf), n_returns_plot = sum(in_plot),
      ground_z_min = zq(0), ground_z_median = zq(0.5), ground_z_max = zq(1),
      n_kept_plot = sum(keep & in_plot), n_first_kept_plot = sum(keep & in_plot & first),
      plot_area_m2 = area_plot, dens_all = sum(keep & in_plot) / area_plot,
      dens_first = sum(keep & in_plot & first) / area_plot,
      noise_share_buffer = noise(in_buf), noise_share_plot = noise(in_plot),
      withheld_share_plot = if (any(in_plot)) mean(wh[in_plot]) else NA_real_,
      coverage_cells = sum(inb), coverage_cells_hit = sum(inb & hit),
      coverage_share = if (any(inb)) sum(inb & hit) / sum(inb) else NA_real_,
      coverage_cells_plot = sum(inp), coverage_cells_plot_hit = sum(inp & hit),
      gps_min = if (length(t)) min(t) else NA_real_, gps_max = if (length(t)) max(t) else NA_real_,
      gps_week_seconds = if (length(t)) sum(t < 1e6) else NA_integer_,
      flown_from = if (length(days)) format(min(days)) else NA_character_,
      flown_to = if (length(days)) format(max(days)) else NA_character_,
      flown_median = if (length(t) && any(!is.na(dates)))
        format(ofo_gps_date(stats::median(t[t >= 1e6]))) else NA_character_,
      flight_days = paste(format(days), collapse = ";"), n_flight_days = length(days),
      returns_per_day = paste(sprintf("%s:%d", names(tab_days), as.integer(tab_days)),
                              collapse = ";"),
      span_days = if (length(t)) (max(t) - min(t)) / 86400 else NA_real_,
      flight_spans_utc = ucsc_flight_spans(t, "UTC"),
      flight_spans_local = ucsc_flight_spans(t, "America/Los_Angeles"),
      max_return_number = max(c(D$ReturnNumber, D$NumberOfReturns)),
      stringsAsFactors = FALSE),
    classes = cl, cells = per_cell,
    empty_cells = data.frame(cx = cx[inb & !hit], cy = cy[inb & !hit],
                             in_plot = inp[inb & !hit]))
}

# Adjusted standard GPS time to UTC (POSIXct), leap seconds removed, as
# ofo_gps_date(); week seconds (below 1e6) carry no date and give NA.
ucsc_gps_utc <- function(t) {
  t <- as.numeric(t)
  ok <- !is.na(t) & t >= 1e6
  epoch <- as.POSIXct("1980-01-06", tz = "UTC")
  gps <- epoch + ifelse(ok, t, 0) + 1e9
  leaps <- as.numeric(.leap.seconds); leaps <- leaps[leaps > as.numeric(epoch)]
  utc <- gps - findInterval(as.numeric(gps), leaps + seq_along(leaps))
  utc[!ok] <- NA
  utc
}

# First and last return time of each day, in time zone `tz`:
# "2020-04-02 00:36:20-01:08:00" joined by ";".
ucsc_flight_spans <- function(t, tz = "UTC") {
  u <- ucsc_gps_utc(t); u <- u[!is.na(u)]
  if (!length(u)) return(NA_character_)
  d <- format(u, "%Y-%m-%d", tz = tz)
  paste(vapply(sort(unique(d)), function(k) {
    v <- u[d == k]
    sprintf("%s %s-%s", k, format(min(v), "%H:%M:%S", tz = tz), format(max(v), "%H:%M:%S", tz = tz))
  }, ""), collapse = ";")
}

# ---- Stage guards ------------------------------------------------------------------

# Digest of the plot-to-map transform's four parameters, as written to and
# read from frame_check.csv.
ucsc_transform_digest <- function(fit) {
  digest::digest(paste(sprintf("%.15g", c(fit$a, fit$b, fit$tx, fit$ty)), collapse = ","),
                 algo = "sha256", serialize = FALSE)
}

# The crop polygon of a stored pull pipeline (the parsed pipeline JSON, a
# list of stages) against the current one (WKT): whether a filters.crop stage
# was found, whether the WKT strings are identical, the vertex counts and the
# largest distance (m) between corresponding vertices. They match when the
# vertex counts agree and no vertex is more than `tol` apart.
ucsc_crop_comparison <- function(pipeline, current_wkt, tol = 1e-6) {
  st <- Filter(function(s) identical(s$type, "filters.crop") && !is.null(s$polygon), pipeline)
  if (!length(st))
    return(list(found = FALSE, identical = FALSE, n_stored = NA_integer_,
                n_current = NA_integer_, max_distance_m = NA_real_, matches = FALSE))
  w <- st[[1]]$polygon
  a <- sf::st_coordinates(sf::st_as_sfc(w)); b <- sf::st_coordinates(sf::st_as_sfc(current_wkt))
  same_n <- nrow(a) == nrow(b)
  d <- if (same_n) max(sqrt((a[, 1] - b[, 1])^2 + (a[, 2] - b[, 2])^2)) else NA_real_
  list(found = TRUE, identical = identical(w, current_wkt), n_stored = nrow(a),
       n_current = nrow(b), max_distance_m = d, matches = same_n && !is.na(d) && d <= tol)
}

# Whether a stored cloud may be reused under the current transform: "ok";
# "adopt" when its record predates the transform field, `adopt` is set and
# the crop polygon of its stored pipeline (`crop`, from
# ucsc_crop_comparison) matches the current one; otherwise the refusal.
ucsc_cloud_reuse <- function(record, digest, adopt = FALSE, crop = NULL) {
  rec <- record$transform_sha256
  if (is.null(rec) || (length(rec) == 1 && is.na(rec))) {
    if (!isTRUE(adopt))
      return(paste("the stored cloud records no transform: pull again (REPULL=TRUE), or",
                   "ADOPT_TRANSFORM=TRUE to check its stored crop polygon against the current one"))
    if (is.null(crop) || !isTRUE(crop$matches))
      return(paste("the stored pipeline's crop polygon is missing or differs from the current",
                   "one: pull again (REPULL=TRUE)"))
    return("adopt")
  }
  if (!identical(rec, digest))
    return("the stored cloud was cropped with another transform: pull again (REPULL=TRUE)")
  "ok"
}

# Whether two clouds hold the same returns in the same order, field by field
# and exactly (the check after compressing a pull to LAZ in point format 1).
ucsc_same_points <- function(D, Z, cols = c("X", "Y", "Z", "gpstime", "Intensity", "ReturnNumber",
                                            "NumberOfReturns", "Classification", "Withheld_flag")) {
  !is.null(Z) && nrow(Z) == nrow(D) && all(cols %in% names(D)) && all(cols %in% names(Z)) &&
    all(vapply(cols, function(k) isTRUE(all.equal(D[[k]], Z[[k]], tolerance = 0)), TRUE))
}

# The decide step's guards; returns the problems found (none when empty).
# `transform_digest`: of the current transform; the lidar record carries the
# one it measured with. `clouds`: the pull records by flight; `flights`:
# flight and stored_sha256 of the measured clouds; `crops`: by flight, the
# comparison of each stored pipeline's crop polygon with the current one
# (ucsc_crop_comparison), or NULL to skip that check.
ucsc_decide_problems <- function(stems_record, lidar_record, transform_digest, clouds, flights,
                                 ql1_date, crops = NULL) {
  msg <- character()
  if (!identical(stems_record$ql1_date_source, "gps") ||
      !identical(stems_record$ql1_flight_date, format(as.Date(ql1_date))))
    msg <- c(msg, "the stems step did not use the measured QL1 flight date: rerun STEPS=stems,decide")
  if (!identical(lidar_record$transform_sha256, transform_digest))
    msg <- c(msg, "the lidar step measured with another transform: rerun STEPS=lidar,decide")
  for (i in seq_len(nrow(flights))) {
    r <- clouds[[flights$flight[i]]]
    if (is.null(r)) { msg <- c(msg, sprintf("no pull record for %s", flights$flight[i])); next }
    if (!identical(r$transform_sha256, transform_digest))
      msg <- c(msg, sprintf("%s was cropped with another transform, or records none",
                            flights$flight[i]))
    if (!identical(r$sha256, flights$stored_sha256[i]))
      msg <- c(msg, sprintf("%s: the measured cloud is not the stored one", flights$flight[i]))
    if (!is.null(crops) && !isTRUE(crops[[flights$flight[i]]]$matches))
      msg <- c(msg, sprintf("%s: the stored crop polygon is missing or differs from the current one",
                            flights$flight[i]))
  }
  msg
}

# ---- Model declination (added after the declaration, not decisive) -----------------

# The IGRF coefficient table as published (igrf14coeffs.txt): main-field
# epochs and the secular variation of the last epoch.
ucsc_read_igrf <- function(path) {
  L <- readLines(path, warn = FALSE)
  hdr <- strsplit(trimws(grep("^g/h", L, value = TRUE)[1]), "\\s+")[[1]]
  M <- do.call(rbind, strsplit(trimws(grep("^[gh]\\s", L, value = TRUE)), "\\s+"))
  ep <- suppressWarnings(as.numeric(hdr[-(1:3)]))
  vals <- matrix(as.numeric(M[, -(1:3)]), nrow(M))
  list(gh = M[, 1], n = as.integer(M[, 2]), m = as.integer(M[, 3]), epochs = ep[!is.na(ep)],
       main = vals[, !is.na(ep), drop = FALSE], sv = vals[, is.na(ep)])
}

ucsc_decimal_year <- function(date) {
  d <- as.Date(date); y <- as.integer(format(d, "%Y"))
  y + (as.numeric(d - as.Date(sprintf("%d-01-01", y)))) /
    as.numeric(as.Date(sprintf("%d-01-01", y + 1L)) - as.Date(sprintf("%d-01-01", y)))
}

# Coefficients at a decimal year: linear between epochs, secular variation
# beyond the last one.
ucsc_igrf_coeffs <- function(model, year) {
  ep <- model$epochs; k <- length(ep)
  v <- if (year >= ep[k]) model$main[, k] + model$sv * (year - ep[k]) else {
    i <- findInterval(year, ep)
    if (i < 1) stop("year before the model's first epoch")
    w <- (year - ep[i]) / (ep[i + 1] - ep[i])
    model$main[, i] * (1 - w) + model$main[, i + 1] * w
  }
  data.frame(gh = model$gh, n = model$n, m = model$m, value = v, stringsAsFactors = FALSE)
}

# Main-field elements at a geodetic position (WGS 84; height in km) from
# Schmidt semi-normalised coefficients `cf` (gh, n, m, value): north, east and
# down components (nT), declination and inclination (degrees) and intensity.
ucsc_igrf_field <- function(cf, lat, lon, h_km = 0) {
  a <- 6378.137; b <- 6356.7523142; re <- 6371.2
  rlat <- lat * pi / 180; rlon <- lon * pi / 180
  ct <- sin(rlat); st <- cos(rlat)
  one <- a^2 * st^2; two <- b^2 * ct^2; rho <- sqrt(one + two)
  r <- sqrt(h_km * (h_km + 2 * rho) + (a^4 * st^2 + b^4 * ct^2) / (one + two))
  cd <- (h_km + rho) / r
  sd <- (a^2 - b^2) / rho * ct * st / r
  x <- ct * cd - st * sd; s <- st * cd + ct * sd          # geocentric cos, sin colatitude
  nmax <- max(cf$n)
  P <- matrix(0, nmax + 2, nmax + 2)                       # P[n + 1, m + 1], no phase factor
  for (m in 0:nmax) {
    P[m + 1, m + 1] <- (if (m > 0) prod(seq(1, 2 * m - 1, by = 2)) else 1) * s^m
    if (m < nmax) P[m + 2, m + 1] <- x * (2 * m + 1) * P[m + 1, m + 1]
    if (m + 2 <= nmax) for (n in (m + 2):nmax)
      P[n + 1, m + 1] <- ((2 * n - 1) * x * P[n, m + 1] - (n + m - 1) * P[n - 1, m + 1]) / (n - m)
  }
  Br <- 0; Bt <- 0; Bp <- 0
  for (n in 1:nmax) for (m in 0:n) {
    g <- cf$value[cf$gh == "g" & cf$n == n & cf$m == m]
    h <- cf$value[cf$gh == "h" & cf$n == n & cf$m == m]
    if (!length(g)) g <- 0
    if (!length(h)) h <- 0
    S <- sqrt((if (m == 0) 1 else 2) * factorial(n - m) / factorial(n + m))
    Pn <- S * P[n + 1, m + 1]
    dPn <- S * (n * x * P[n + 1, m + 1] - (n + m) * P[n, m + 1]) / s
    rr <- (re / r)^(n + 2); cm <- cos(m * rlon); sm <- sin(m * rlon)
    Br <- Br + (n + 1) * rr * (g * cm + h * sm) * Pn
    Bt <- Bt - rr * (g * cm + h * sm) * dPn
    Bp <- Bp + rr * m * (g * sm - h * cm) * Pn / s
  }
  X <- -Bt; Y <- Bp; Z <- -Br
  Xg <- X * cd + Z * sd; Zg <- Z * cd - X * sd             # back to geodetic axes
  H <- sqrt(Xg^2 + Y^2)
  data.frame(X = Xg, Y = Y, Z = Zg, D = atan2(Y, Xg) * 180 / pi,
             I = atan2(Zg, H) * 180 / pi, F = sqrt(H^2 + Zg^2))
}

# ---- Criteria and decision ---------------------------------------------------------

ucsc_criterion_b <- function(coverage_share, dens_first) {
  ok <- !is.na(coverage_share) & coverage_share >= UCSC_MIN_COVER - .ucsc_eps &
    !is.na(dens_first) & dens_first > 0
  length(ok) > 0 && all(ok)
}

# Headline cells per population and the reading of (c).
ucsc_criterion_c <- function(n_boles, n_individuals, min_stems = UCSC_MIN_STEMS,
                             min_cells = UCSC_MIN_CELLS) {
  hb <- sum(n_boles >= min_stems); hi <- sum(n_individuals >= min_stems)
  list(cells_boles = hb, cells_individuals = hi,
       holds = hb >= min_cells && hi >= min_cells)
}

ucsc_criterion_d <- function(first, last, flight_date, max_days = UCSC_MAX_GAP_DAYS) {
  f <- as.Date(flight_date)
  g1 <- abs(as.numeric(as.Date(first) - f)); g2 <- abs(as.numeric(as.Date(last) - f))
  list(gap_first_days = g1, gap_last_days = g2,
       holds = !is.na(g1) && !is.na(g2) && g1 <= max_days && g2 <= max_days)
}

# Criterion (a) from the stated accuracy (m, NA when none is stated) and
# whether the coordinate system is documented.
ucsc_criterion_a <- function(crs_documented, stated_accuracy_m) {
  isTRUE(crs_documented) && !is.na(stated_accuracy_m) &&
    stated_accuracy_m <= UCSC_MAX_ACC_M + .ucsc_eps
}

# The protocol's rule: no-go when (a) fails; hold when (a) holds and any of
# (b), (c), (d) fails; go when all hold. NA counts as failing.
ucsc_decision <- function(a, b, c, d) {
  v <- c(a = isTRUE(a), b = isTRUE(b), c = isTRUE(c), d = isTRUE(d))
  failed <- names(v)[!v]
  decision <- if (!v[["a"]]) "no-go" else if (all(v)) "go" else "hold"
  list(decision = decision, failed = paste(failed, collapse = ";"))
}
