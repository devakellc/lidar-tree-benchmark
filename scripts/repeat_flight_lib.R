# Repeat-flight preflight helpers (docs/repeat-flight-preflight-protocol.md):
# parse LAS headers read by HTTP range request, pick the later flight, read the
# sensor statement of NEON processing reports, summarise GPS times and census
# records, and apply the declared decision rule. Pure functions except
# rf_api_get and rf_fetch_range; the driver is preflight_repeat_flights.R.
# Sourced after neon_acquisition_lib.R and site_extension_lib.R.

RF_FLIGHT21 <- c(SJER = "2021-03", SOAP = "2021-07", TEAK = "2021-07",
                 WREF = "2021-07", ABBY = "2021-07")
RF_DENSITY_FACTOR <- 1.5     # flight reading: density ratio within 1/1.5..1.5
RF_MIN_PLOTS <- 5L           # reference reading: confirmed plots needed
RF_MIN_LIVE <- 6L            # reference reading: live 2021 stems per plot
RF_RUNGS <- c(8, 4, 3.2, 2, 1)   # canonical rungs and the QL2 rung, points/m2
RF_TILE_AREA <- 1e6          # nominal NEON tile, m2
RF_NOISE <- c(7L, 18L)       # low and high noise classes
RF_MAX_MERGED <- 0.01        # frozen_thin_pulses(max_merged) in model_bench_lib.R
RF_LEAP_SECONDS <- 18        # GPS minus UTC since 2017
RF_HEADER_BYTES <- 375       # public header block of LAS 1.4, the longest

## ---- LAS header and variable-length records ------------------------------
# Little-endian unsigned integers and doubles at a 0-based byte offset.
rf_uint <- function(raw, offset, size) {
  if (length(raw) < offset + size) stop("Header bytes truncated")
  sum(as.numeric(raw[offset + seq_len(size)]) * 256^(seq_len(size) - 1))
}
rf_uints <- function(raw, offset, size, n)
  vapply(seq_len(n) - 1L, function(i) rf_uint(raw, offset + i * size, size), numeric(1))
rf_double <- function(raw, offset) {
  if (length(raw) < offset + 8) stop("Header bytes truncated")
  readBin(raw[offset + 1:8], "double", size = 8, endian = "little")
}
rf_chars <- function(raw, offset, n) {
  b <- raw[offset + seq_len(n)]
  trimws(rawToChar(b[b != as.raw(0)]))
}

# The public header block of LAS 1.0 to 1.4. For LAS 1.4 the 64-bit counts
# are used: the legacy fields are zero for point formats 6 to 10.
rf_las_header <- function(raw) {
  if (length(raw) < 227 || !identical(rawToChar(raw[1:4]), "LASF")) stop("Not a LAS header")
  minor <- as.integer(raw[26])
  size <- rf_uint(raw, 94, 2)
  if (length(raw) < size) stop("Header bytes truncated")
  fmt <- as.integer(raw[105])
  h <- list(version = sprintf("%d.%d", as.integer(raw[25]), minor), minor = minor,
            global_encoding = rf_uint(raw, 6, 2),
            system_identifier = rf_chars(raw, 26, 32),
            generating_software = rf_chars(raw, 58, 32),
            creation_day = rf_uint(raw, 90, 2), creation_year = rf_uint(raw, 92, 2),
            header_size = size, offset_to_points = rf_uint(raw, 96, 4),
            n_vlr = rf_uint(raw, 100, 4),
            point_format = bitwAnd(fmt, 63L), compressed = fmt >= 128L,
            n_points = rf_uint(raw, 107, 4), by_return = rf_uints(raw, 111, 4, 5),
            min_x = rf_double(raw, 187), max_x = rf_double(raw, 179),
            min_y = rf_double(raw, 203), max_y = rf_double(raw, 195),
            evlr_start = NA_real_, n_evlr = 0)
  if (minor >= 4L) {
    if (size < 375) stop("LAS 1.4 header shorter than 375 bytes")
    h$evlr_start <- rf_uint(raw, 235, 8)
    h$n_evlr <- rf_uint(raw, 243, 4)
    h$n_points <- rf_uint(raw, 247, 8)
    h$by_return <- rf_uints(raw, 255, 8, 15)
  }
  h$adjusted_gps <- bitwAnd(as.integer(h$global_encoding), 1L) == 1L
  h
}

# Variable-length records after the header (54-byte record headers), or
# extended records (60-byte headers, 64-bit lengths) when extended = TRUE, in
# which case `raw` starts at the first extended record.
rf_vlrs <- function(raw, start, n, extended = FALSE) {
  hl <- if (extended) 60 else 54
  out <- vector("list", n); pos <- start
  for (i in seq_len(n)) {
    len <- if (extended) rf_uint(raw, pos + 20, 8) else rf_uint(raw, pos + 20, 2)
    if (length(raw) < pos + hl + len) stop("Variable-length record truncated")
    out[[i]] <- list(user_id = rf_chars(raw, pos + 2, 16), record_id = rf_uint(raw, pos + 18, 2),
                     data = raw[pos + hl + seq_len(len)])
    pos <- pos + hl + len
  }
  out
}

# GeoTIFF key directory (record 34735): one row per key.
rf_geokeys <- function(data) {
  v <- rf_uints(data, 0, 2, length(data) %/% 2)
  if (length(v) < 4 || length(v) < 4 + 4 * v[4]) stop("Malformed GeoKey directory")
  k <- matrix(v[4 + seq_len(4 * v[4])], ncol = 4, byrow = TRUE)
  data.frame(key = k[, 1], location = k[, 2], count = k[, 3], value = k[, 4])
}

# The bracket-balanced WKT block opened by the first of `keywords`, or NA.
rf_wkt_block <- function(wkt, keywords) {
  for (k in keywords) {
    m <- regexpr(paste0("(^|[^A-Z_])", k, "\\["), wkt)
    if (m < 0) next
    s <- substring(wkt, m + attr(m, "match.length") - nchar(k) - 1L)
    ch <- strsplit(s, "", fixed = TRUE)[[1]]
    depth <- cumsum((ch == "[") - (ch == "]"))
    end <- which(depth == 0 & ch == "]")[1]
    if (!is.na(end)) return(substr(s, 1, end))
  }
  NA_character_
}
# Name and EPSG code of a WKT block; the code only when the block ends with
# its own authority (WKT1 AUTHORITY or WKT2 ID).
rf_wkt_id <- function(block) {
  if (is.na(block)) return(list(name = NA_character_, epsg = NA_integer_))
  name <- sub('^[A-Z_]+\\["([^"]*)".*$', "\\1", block)
  code <- regmatches(block, regexec(
    '(AUTHORITY\\["EPSG", *"?|ID\\["EPSG", *"?)([0-9]+)"?\\]\\]$', block))[[1]]
  list(name = name, epsg = if (length(code)) as.integer(code[3]) else NA_integer_)
}

# Horizontal and vertical coordinate systems from the projection records.
# GeoTIFF keys: 3072 projected CRS, 4096 vertical CRS, 4098 vertical datum
# (32767 = user-defined); otherwise the OGC WKT record (2112).
rf_crs <- function(vlrs) {
  proj <- Filter(function(v) identical(v$user_id, "LASF_Projection"), vlrs)
  rec <- function(id) { r <- Filter(function(v) v$record_id == id, proj); if (length(r)) r[[1]]$data }
  out <- list(horizontal_epsg = NA_integer_, horizontal_name = NA_character_,
              vertical_epsg = NA_integer_, vertical_name = NA_character_,
              vertical_datum_code = NA_integer_, crs_source = "none", geo_ascii = NA_character_)
  gk <- rec(34735)
  if (!is.null(gk)) {
    keys <- rf_geokeys(gk)
    val <- function(k) { v <- keys$value[keys$key == k & keys$location == 0]
      if (length(v) && v[1] != 32767) as.integer(v[1]) else NA_integer_ }
    out$horizontal_epsg <- val(3072); out$vertical_epsg <- val(4096)
    out$vertical_datum_code <- val(4098)
    if (!is.na(out$horizontal_epsg)) out$crs_source <- "geokeys"
    asc <- rec(34737)
    if (!is.null(asc)) out$geo_ascii <- rf_chars(asc, 0, length(asc))
  }
  wkt <- rec(2112)
  if (!is.null(wkt)) {
    w <- rf_chars(wkt, 0, length(wkt))
    hz <- rf_wkt_id(rf_wkt_block(w, c("PROJCS", "PROJCRS", "PROJECTEDCRS")))
    vt <- rf_wkt_id(rf_wkt_block(w, c("VERT_CS", "VERTCRS", "VERTICALCRS")))
    if (is.na(out$horizontal_epsg)) out$horizontal_epsg <- hz$epsg
    if (is.na(out$vertical_epsg)) out$vertical_epsg <- vt$epsg
    out$horizontal_name <- hz$name; out$vertical_name <- vt$name
    out$crs_source <- if (out$crs_source == "geokeys") "geokeys+wkt" else "wkt"
  }
  out
}

# One row of tile-header measurements; densities over the nominal 1 km tile
# and over the header's bounding box. Counts include every class.
rf_header_row <- function(h, crs, area = RF_TILE_AREA) {
  bbox <- (h$max_x - h$min_x) * (h$max_y - h$min_y)
  data.frame(las_version = h$version, point_format = h$point_format,
             system_identifier = h$system_identifier, generating_software = h$generating_software,
             creation = sprintf("%d-%03d", as.integer(h$creation_year), as.integer(h$creation_day)),
             adjusted_gps = h$adjusted_gps, n_points = h$n_points, n_first = h$by_return[1],
             n_second = h$by_return[2], by_return_sum = sum(h$by_return),
             bbox_m2 = bbox, all_density = h$n_points / area, first_density = h$by_return[1] / area,
             all_density_bbox = if (bbox > 0) h$n_points / bbox else NA_real_,
             first_density_bbox = if (bbox > 0) h$by_return[1] / bbox else NA_real_,
             horizontal_epsg = crs$horizontal_epsg, horizontal_name = crs$horizontal_name,
             vertical_epsg = crs$vertical_epsg, vertical_name = crs$vertical_name,
             vertical_datum_code = crs$vertical_datum_code, crs_source = crs$crs_source,
             geo_ascii = crs$geo_ascii, stringsAsFactors = FALSE)
}

## ---- NEON API (network) ---------------------------------------------------
# A generic client name only; the token comes from NEON_TOKEN and is never
# written anywhere.
rf_api_get <- function(url, timeout = 120) {
  h <- curl::new_handle(timeout = timeout, useragent = "lidar-benchmark-preflight")
  curl::handle_setheaders(h, "X-API-Token" = neon_token())
  r <- tryCatch(curl::curl_fetch_memory(url, h), error = function(e) e)
  if (inherits(r, "error")) return(list(status = NA_integer_, content = raw(0),
                                        error = conditionMessage(r)))
  list(status = r$status_code, content = r$content, error = NA_character_)
}

# Bytes from..to of a file. A server that ignores the range sends the file
# from its start; the transfer then stops once enough bytes have arrived, and
# NULL is returned for a range that does not start at 0.
rf_fetch_range <- function(url, from, to, timeout = 120) {
  n <- to - from + 1
  buf <- raw(0)
  h <- curl::new_handle(timeout = timeout, range = sprintf("%.0f-%.0f", from, to),
                        useragent = "lidar-benchmark-preflight")
  res <- tryCatch(curl::curl_fetch_stream(url, function(x) {
    buf <<- c(buf, x)
    if (length(buf) >= n) stop("rf_range_complete")
  }, handle = h), error = function(e) e)
  if (inherits(res, "error") && !grepl("rf_range_complete", conditionMessage(res)))
    stop("Range request failed: ", conditionMessage(res))
  status <- curl::handle_data(h)$status_code
  if (identical(status, 200L) && from > 0) return(NULL)
  if (!status %in% c(200L, 206L)) stop("Range request HTTP ", status)
  structure(buf[seq_len(min(n, length(buf)))], status = status)
}

## ---- file lists and flights -----------------------------------------------
# Classified point-cloud tiles of a file list; where a tile key has both a
# colorized and a plain cloud the colorized one is kept (the protocol's rule).
RF_TILE_RX <- "^NEON_[A-Z0-9]+_[A-Z]{4}_DP1_([0-9]+)_([0-9]+)_classified_point_cloud(_colorized)?[.]laz$"
rf_classified_files <- function(files) {
  f <- files[grepl(RF_TILE_RX, files$name), , drop = FALSE]
  key <- sub(RF_TILE_RX, "\\1_\\2", f$name)
  col <- grepl("_colorized[.]laz$", f$name)
  f[!(!col & key %in% key[col]), , drop = FALSE]
}

# The tiles that hold any part of each plot's nominal core: one row per
# plot and tile. `pop` holds plotID, easting, northing, core_half.
rf_core_tiles <- function(pop) {
  rows <- lapply(seq_len(nrow(pop)), function(i)
    data.frame(plotID = pop$plotID[i],
               key = neon_required_tiles(pop$easting[i], pop$northing[i], pop$core_half[i]),
               stringsAsFactors = FALSE))
  out <- do.call(rbind, rows)
  if (is.null(out)) data.frame(plotID = character(), key = character()) else out
}
rf_centre_key <- function(x, y) sprintf("%.0f_%.0f", floor(x / 1000) * 1000, floor(y / 1000) * 1000)

# Months after `after_year` in a release, earliest year first; the later
# flight is the earliest year's month covering most adopted clips, ties to
# the earlier month. `cov` holds month and plots_covered.
rf_later_months <- function(months, after_year = 2021L) {
  m <- sort(unique(months[as.integer(substr(months, 1, 4)) > after_year]))
  if (!length(m)) return(character())
  m[substr(m, 1, 4) == substr(m[1], 1, 4)]
}
rf_choose_month <- function(cov) {
  if (!nrow(cov)) stop("No candidate month")
  cov <- cov[order(-cov$plots_covered, cov$month), , drop = FALSE]
  cov$month[1]
}

## ---- processing reports ---------------------------------------------------
# The L3 report's sentence "flown with <instrument> as part of payload
# <payload> on dates <YYYYMMDDHH, ...>". pdftotext may drop the "fl"
# ligature ("own with"), so the verb is optional.
rf_report_statement <- function(text) {
  t <- gsub("\\s+", " ", paste(text, collapse = " "))
  t <- gsub("ﬂ", "fl", t, fixed = TRUE)
  rx <- paste0("(?:fl)?own with (.+?) as part of payload ([A-Za-z0-9]+)",
               "(?: on dates?(?:\\(s\\))?:? ?([0-9]{10}(?:, ?[0-9]{10})*))?")
  m <- regmatches(t, regexec(rx, t, perl = TRUE))[[1]]
  if (!length(m)) return(list(instrument = NA_character_, payload = NA_character_,
                              dates = character()))
  dates <- if (nzchar(m[4])) strsplit(gsub(" ", "", m[4]), ",", fixed = TRUE)[[1]] else character()
  list(instrument = trimws(m[2]), payload = m[3], dates = dates)
}
# The L1 report's instrument folder or laser-device line, as corroboration.
rf_report_device <- function(text) {
  t <- paste(text, collapse = "\n")
  folder <- regmatches(t, regexec("instrument folder: *([^\n]+)", t))[[1]]
  device <- regmatches(t, regexec("Laser Device: *([^\n ]+)", t))[[1]]
  out <- character()
  if (length(folder)) out <- c(out, paste0("folder ", basename(gsub("\\\\", "/", trimws(folder[2])))))
  if (length(device)) out <- c(out, paste0("laser device ", device[2]))
  if (length(out)) paste(out, collapse = "; ") else NA_character_
}
# Datum statements: the horizontal datum the products are "referenced to" or
# "geolocated in", the L1 report's LMS output coordinate system (which names
# the geoid model of the heights) and the L3 report's vertical datum
# correction in metres.
rf_report_datum <- function(text) {
  t <- gsub("\\s+", " ", paste(text, collapse = " "))
  pick <- function(rx) { m <- regmatches(t, regexec(rx, t))[[1]]; if (length(m)) m[2] else NA_character_ }
  list(datum = pick("(?:referenced to|geolocated in) the ([A-Za-z0-9]+) datum"),
       output_crs = pick("LMS output coordinate system: *([^ ]+)"),
       vertical_correction_m = suppressWarnings(as.numeric(chartr("\u2010\u2212", "--",
         pick("Vertical datum correction \\(m\\) *([-\u2010\u2212]?[0-9]+[.]?[0-9]*)")))))
}

# The L1 report's per-line acquisition settings (pdftotext -layout text):
# pulse rate, scan angle, scan frequency and beam divergence for the Optech
# reports ("LiDAR acquisition settings"), planned pulse rate for the RIEGL
# reports ("PRR"), with the LMS calibration files and the flight plan.
# Values are summarised as "value (lines)" over the flight's lines.
rf_report_settings <- function(text) {
  t <- chartr("\u2010", "-", text)
  pick <- function(rx) {
    m <- regmatches(t, regexec(rx, t))
    v <- unique(trimws(vapply(m[lengths(m) > 1], `[`, "", 2)))
    if (length(v)) paste(v, collapse = "; ") else NA_character_
  }
  count <- function(v) { tb <- table(v); paste(sprintf("%s (%d)", names(tb), as.integer(tb)), collapse = "; ") }
  out <- data.frame(lines = 0L, prf_khz = NA_character_, scan_angle_deg = NA_character_,
                    scan_freq_hz = NA_character_, beam_div_mrad = pick("Beam divergence is ([0-9.]+) mRad"),
                    calibration_files = NA_character_, flight_plan = pick("Flight plan: *([^ ].*)$"),
                    stringsAsFactors = FALSE)
  cal <- vapply(c("res", "tbl", "lcp"), function(k) pick(paste0("LMS ", k, " file used: *(\\S+)")), "")
  if (any(!is.na(cal))) out$calibration_files <- paste(cal[!is.na(cal)], collapse = "; ")
  start <- grep("PRF \\(kHz\\)|\\bPRR\\b", t)[1]
  if (is.na(start)) return(out)
  stop_at <- grep("Table [0-9]+:|Shot Statistics|Line Statistics", t)
  end <- c(stop_at[stop_at > start], length(t) + 1L)[1] - 1L
  seg <- t[start:end]
  opt <- regmatches(seg, regexec(paste0("^\\s*L[0-9]+-[0-9]+\\s+[0-9.]+\\s+[0-9.]+\\s+([0-9.]+)\\s+",
                                        "([0-9.]+)\\s+([0-9.]+)\\s+([0-9.]+)\\s*$"), seg))
  opt <- opt[lengths(opt) == 5L]
  if (length(opt)) {
    v <- do.call(rbind, lapply(opt, `[`, 2:5))
    f <- as.numeric(v[, 3])
    out$lines <- nrow(v); out$prf_khz <- count(v[, 1]); out$scan_angle_deg <- count(v[, 2])
    out$scan_freq_hz <- sprintf("%g to %g", min(f), max(f)); out$beam_div_mrad <- count(v[, 4])
    return(out)
  }
  rie <- regmatches(seg, regexec("^\\s*[0-9]{6}_[0-9]{6}_[0-9]+\\s+\\S+\\s+([0-9.]+)\\s+([0-9.]+)\\s*$", seg))
  rie <- rie[lengths(rie) == 3L]
  if (length(rie)) {
    out$lines <- length(rie)
    out$prf_khz <- count(vapply(rie, `[`, "", 2))
  }
  out
}

# Flight plans and base stations named in an SBET (smoothed best estimate of
# trajectory) quality report: one report can serve flights of two sites.
rf_sbet_contents <- function(text) {
  t <- paste(text, collapse = "\n")
  plans <- regmatches(t, gregexpr("Trajectory error for flight plan [^\n]*?fltlines", t))[[1]]
  plans <- unique(trimws(sub("fltlines$", "", sub("^Trajectory error for flight plan ", "", plans))))
  rows <- regmatches(text, regexec("^\\s*([A-Z0-9]{4})\\s+(Original|Adjusted)\\b", text))
  stations <- unique(vapply(rows[lengths(rows) == 3L], `[`, "", 2))
  list(flight_plans = if (length(plans)) paste(plans, collapse = "; ") else NA_character_,
       base_stations = if (length(stations)) paste(stations, collapse = ";") else NA_character_)
}

# Amendment 1 of the protocol: a statement without a serial number takes the
# instrument of another flight's statement that shares a flight mission
# (SBET report names, ";"-joined in `missions`) and has a serial number.
# `flights` holds label, instrument and missions; adds instrument_used and
# instrument_source.
rf_resolve_instruments <- function(flights) {
  unit <- vapply(flights$instrument, function(i) rf_sensor_split(i)$unit, character(1))
  ms <- strsplit(ifelse(is.na(flights$missions), "", flights$missions), ";", fixed = TRUE)
  flights$instrument_used <- flights$instrument
  flights$instrument_source <- ifelse(is.na(flights$instrument), NA_character_, "own statement")
  for (i in which(!is.na(flights$instrument) & is.na(unit))) {
    j <- which(seq_len(nrow(flights)) != i & !is.na(unit) &
                 vapply(ms, function(m) any(m %in% ms[[i]]), logical(1)))
    if (!length(j)) next
    inst <- unique(flights$instrument[j])
    if (length(inst) != 1L) next                 # conflicting statements: leave as stated
    flights$instrument_used[i] <- inst
    flights$instrument_source[i] <- paste("shared mission", paste(intersect(ms[[i]], unlist(ms[j])),
                                                                 collapse = ";"), "with", paste(flights$label[j], collapse = ";"))
  }
  flights
}

# Sensor model: the instrument name without maker and serial number. A serial
# is a last token of at least five characters with at least three digits.
RF_MAKERS <- "\\b(Teledyne|Optech|Inc|RIEGL|LASER|MEASUREMENT|SYSTEMS|GmbH|ALTM)\\b\\.?"
rf_sensor_split <- function(instrument) {
  if (is.na(instrument) || !nzchar(instrument)) return(list(model = NA_character_, unit = NA_character_))
  x <- gsub(RF_MAKERS, " ", gsub(",", " ", instrument), ignore.case = TRUE)
  tok <- strsplit(trimws(x), "\\s+")[[1]]
  last <- tok[length(tok)]
  serial <- length(tok) > 1 && nchar(last) >= 5 && nchar(gsub("[^0-9]", "", last)) >= 3
  list(model = paste(if (serial) tok[-length(tok)] else tok, collapse = " "),
       unit = if (serial) last else NA_character_)
}
rf_same_model <- function(a, b) !is.na(a) && !is.na(b) && identical(tolower(a), tolower(b))

## ---- the full tile ------------------------------------------------------------
# GPS time to UTC: adjusted standard GPS time is seconds since the GPS epoch
# minus 1e9; GPS week time cannot be dated from the points alone.
rf_gps_utc <- function(t, adjusted, leap = RF_LEAP_SECONDS) {
  if (!isTRUE(adjusted)) return(as.POSIXct(rep(NA_real_, length(t)), origin = "1970-01-01", tz = "UTC"))
  as.POSIXct("1980-01-06", tz = "UTC") + t + 1e9 - leap
}
rf_gps_dates <- function(t, adjusted) {
  if (!isTRUE(adjusted)) return(data.frame(date = NA_character_, points = length(t)))
  d <- format(rf_gps_utc(t, TRUE), "%Y-%m-%d", tz = "UTC")
  tab <- table(d)
  data.frame(date = names(tab), points = as.numeric(tab), stringsAsFactors = FALSE)
}
# Share of distinct GPS times (to the microsecond) carrying more than one
# first return: the criterion frozen_thin_pulses() applies to pulses.
rf_merged_share <- function(gpstime, return_number) {
  t <- round(gpstime[return_number == 1L], 6)
  if (!length(t)) return(NA_real_)
  mean(tabulate(match(t, unique(t))) > 1L)
}
# First- and all-return density inside a square core of half-side `half`.
rf_core_density <- function(x, y, return_number, cx, cy, half) {
  k <- abs(x - cx) <= half & abs(y - cy) <= half
  a <- (2 * half)^2
  c(all = sum(k) / a, first = sum(k & return_number == 1L) / a, n = sum(k))
}

## ---- census -------------------------------------------------------------------
rf_status_group <- function(s) {
  s <- trimws(as.character(s))
  out <- rep("other", length(s))
  out[is.na(s) | !nzchar(s)] <- "missing"
  out[grepl("^Live", s)] <- "live"
  out[grepl("^(Dead|Standing dead|Downed)", s)] <- "dead"
  out[grepl("^Removed", s)] <- "removed"
  out[grepl("^Lost", s)] <- "lost"
  out[grepl("^No longer qualifies", s)] <- "no_longer_qualifies"
  out
}
RF_STATUS_PRIORITY <- c("removed", "dead", "lost", "no_longer_qualifies", "other", "missing")

# One row per tree and day: live when any bole record that day is live,
# otherwise the most severe status of the day's records. `ai` needs
# individualID, date, eventID, plantStatus and release.
rf_tree_days <- function(ai, ids) {
  a <- as.data.frame(ai[ai$individualID %in% ids, c("individualID", "date", "eventID",
                                                    "plantStatus", "release")])
  a$d <- as.Date(substr(as.character(a$date), 1, 10))
  a <- a[!is.na(a$d), , drop = FALSE]
  if (!nrow(a)) return(data.frame(individualID = character(), d = as.Date(character()),
    eventID = character(), group = character(), release = character()))
  a$group <- rf_status_group(a$plantStatus)
  a$rank <- ifelse(a$group == "live", 0L, match(a$group, RF_STATUS_PRIORITY))
  a <- a[order(a$individualID, a$d, a$rank), , drop = FALSE]
  key <- paste(a$individualID, a$d)
  rel <- tapply(a$release, key, function(r) paste(sort(unique(r)), collapse = "+"))
  out <- a[!duplicated(key), c("individualID", "d", "eventID", "group"), drop = FALSE]
  out$release <- as.character(rel[paste(out$individualID, out$d)])
  rownames(out) <- NULL
  out
}

# Per stem, records on or after `start`: whether its first record that is not
# live falls before `later_start` (a change between the flights) or after.
rf_stem_changes <- function(days, stems, start, later_start) {
  do.call(rbind, lapply(seq_len(nrow(stems)), function(i) {
    x <- days[days$individualID == stems$individualID[i] & days$d >= start, , drop = FALSE]
    x <- x[x$group != "missing", , drop = FALSE]
    nl <- x[x$group != "live", , drop = FALSE]
    first_nl <- if (nrow(nl)) min(nl$d) else as.Date(NA)
    live_d <- x$d[x$group == "live"]
    timing <- if (!nrow(x)) "no_record_after_flight" else
      if (is.na(first_nl)) "live_at_every_record" else
      if (first_nl < later_start) "changed_between_flights" else "changed_after_later_flight_start"
    # The three-way reading of a change: first record not live before the
    # later flight's month; a live record on or after that month (the latest
    # live record, so live at both flights); or neither (straddles it).
    last_live <- if (length(live_d)) max(live_d) else as.Date(NA)
    change <- if (is.na(first_nl)) NA_character_ else if (first_nl < later_start) "before_later_flight" else
      if (!is.na(last_live) && last_live >= later_start) "live_at_both_flights" else "straddles_later_flight"
    data.frame(individualID = stems$individualID[i], plotID = stems$plotID[i],
               records_after = nrow(x), last_record = if (nrow(x)) as.character(max(x$d)) else NA,
               last_live = as.character(last_live),
               first_not_live = as.character(first_nl),
               first_not_live_status = if (nrow(nl)) nl$group[which.min(nl$d)] else NA,
               live_after_not_live = !is.na(first_nl) && any(live_d > first_nl),
               timing = timing, change = change, stringsAsFactors = FALSE)
  }))
}

# Per plot, the census events dated in or after `year_from` and the earliest
# that records at least `min_live` of the plot's 2021 stems as live.
rf_confirming_census <- function(days, stems, year_from, min_live = RF_MIN_LIVE) {
  x <- days[as.integer(format(days$d, "%Y")) >= year_from &
              days$individualID %in% stems$individualID, , drop = FALSE]
  x$plotID <- stems$plotID[match(x$individualID, stems$individualID)]
  do.call(rbind, lapply(sort(unique(stems$plotID)), function(p) {
    y <- x[x$plotID == p, , drop = FALSE]
    ev <- if (nrow(y)) do.call(rbind, lapply(split(y, y$eventID), function(e)
      data.frame(eventID = e$eventID[1], first = min(e$d), last = max(e$d),
                 n_live = length(unique(e$individualID[e$group == "live"])),
                 n_recorded = length(unique(e$individualID)), stringsAsFactors = FALSE)))
    ok <- if (is.null(ev)) NULL else ev[ev$n_live >= min_live, , drop = FALSE]
    ok <- if (!is.null(ok) && nrow(ok)) ok[order(ok$first), , drop = FALSE][1, ] else NULL
    data.frame(plotID = p, events_from_year = if (is.null(ev)) 0L else nrow(ev),
               max_live = if (is.null(ev)) 0L else max(ev$n_live),
               confirming_event = if (is.null(ok)) NA_character_ else ok$eventID,
               confirm_first = if (is.null(ok)) NA_character_ else as.character(ok$first),
               confirm_last = if (is.null(ok)) NA_character_ else as.character(ok$last),
               n_live_confirm = if (is.null(ok)) NA_integer_ else ok$n_live,
               stringsAsFactors = FALSE)
  }))
}

# Per plot, disturbance and management records dated from `start` to the
# plot's own end date (a named Date vector): remarks matching the
# repository's management pattern, and individuals of any size recorded as
# removed or lost to fire.
rf_plot_disturbance <- function(ai, plots, start, end) {
  d <- as.Date(substr(as.character(ai$date), 1, 10))
  managed <- ext_is_disturbance(ai$remarks)
  do.call(rbind, lapply(plots, function(p) {
    w <- !is.na(d) & ai$plotID == p & d >= start & d <= end[[p]]
    hit <- w & managed
    rem <- w & grepl("^Removed", ai$plantStatus)
    burn <- w & grepl("^Lost, burned", ai$plantStatus)
    data.frame(plotID = p, window_end = as.character(end[[p]]), remark_records = sum(hit),
               first_remark = if (any(hit)) as.character(min(d[hit])) else NA_character_,
               remark_text = if (any(hit)) paste(unique(ai$remarks[hit]), collapse = " | ") else NA_character_,
               removed_individuals = length(unique(ai$individualID[rem])),
               burned_individuals = length(unique(ai$individualID[burn])),
               stringsAsFactors = FALSE)
  }))
}

# The date of each stem's scored record: the latest record of the stem in its
# reference measurement year (`stems` holds individualID and meas_year).
rf_reference_dates <- function(ai, stems) {
  a <- as.data.frame(ai[ai$individualID %in% stems$individualID, c("individualID", "date")])
  a$d <- as.Date(substr(as.character(a$date), 1, 10))
  a <- a[!is.na(a$d) & as.integer(format(a$d, "%Y")) ==
           stems$meas_year[match(a$individualID, stems$individualID)], , drop = FALSE]
  d <- tapply(as.numeric(a$d), a$individualID, max)
  as.Date(as.numeric(d[stems$individualID]), origin = "1970-01-01")
}

# Each stem's largest diameter (cm) on any record dated on or before `date`;
# NA when the stem has no such record with a diameter.
rf_max_dbh_before <- function(ai, ids, date) {
  a <- as.data.frame(ai[ai$individualID %in% ids, c("individualID", "date", "stemDiameter")])
  a$d <- as.Date(substr(as.character(a$date), 1, 10))
  a <- a[!is.na(a$d) & a$d <= as.Date(date) & is.finite(a$stemDiameter), , drop = FALSE]
  m <- tapply(a$stemDiameter, a$individualID, max)
  as.numeric(m[ids])
}

# What the declared reference rule rests on, per plot of `conf`
# (rf_confirming_census): n_own, the stems recorded live in the confirming
# census whose reference was measured in that census's year; needs_own, the
# plot confirms only with them (fewer than `min_live` otherwise); n_strict,
# the most stems measured before `year_from` that one census from `year_from`
# on records as live (the sensitivity added after the results); and
# n_rerecorded, the stems measured before `year_from` recorded live in any
# census from then on. `stems` holds plotID, individualID and meas_year.
rf_reference_sensitivity <- function(days, stems, conf, year_from, min_live = RF_MIN_LIVE) {
  x <- days[as.integer(format(days$d, "%Y")) >= year_from &
              days$individualID %in% stems$individualID & days$group == "live", , drop = FALSE]
  m <- match(x$individualID, stems$individualID)
  x$plotID <- stems$plotID[m]; x$meas_year <- stems$meas_year[m]
  do.call(rbind, lapply(seq_len(nrow(conf)), function(i) {
    p <- conf$plotID[i]; y <- x[x$plotID == p, , drop = FALSE]
    early <- y[!is.na(y$meas_year) & y$meas_year < year_from, , drop = FALSE]
    n_strict <- if (nrow(early)) max(tapply(early$individualID, early$eventID,
                                            function(v) length(unique(v)))) else 0L
    n_own <- NA_integer_
    if (!is.na(conf$confirming_event[i])) {
      cy <- as.integer(substr(conf$confirm_first[i], 1, 4))
      e <- y[y$eventID == conf$confirming_event[i], , drop = FALSE]
      n_own <- length(unique(e$individualID[!is.na(e$meas_year) & e$meas_year == cy]))
    }
    n <- sum(stems$plotID == p)
    data.frame(plotID = p, n_own = n_own,
               needs_own = !is.na(n_own) && (conf$n_live_confirm[i] - n_own) < min_live,
               n_strict = as.integer(n_strict), n_rerecorded = length(unique(early$individualID)),
               share_rerecorded = if (n) length(unique(early$individualID)) / n else NA_real_,
               stringsAsFactors = FALSE)
  }))
}

# The sampling locations of `plot` that a site-management row names: its
# base plot, tick plot, mammal or bird grid share the plot ID
# ("SOAP_020.basePlot.all"). Empty when the row names none of them.
rf_named_locations <- function(plot, location_id) {
  if (is.na(location_id)) return("")
  parts <- trimws(strsplit(location_id, ",", fixed = TRUE)[[1]])
  paste(grep(paste0("^", plot, "([.]|$)"), parts, value = TRUE), collapse = ";")
}

# The end of a plot's disturbance window: the last day of the later flight's
# month, or the last record of the plot's confirming census when later.
rf_window_end <- function(later_month, confirm_last) {
  end <- seq(as.Date(paste0(later_month, "-01")), by = "month", length.out = 2)[2] - 1
  c <- as.Date(confirm_last)
  as.Date(ifelse(!is.na(c) & c > end, c, end), origin = "1970-01-01")
}

## ---- readings -----------------------------------------------------------------
rf_flight_reading <- function(model21, model_later, dens21, dens_later,
                              factor = RF_DENSITY_FACTOR) {
  if (is.na(model21) || is.na(model_later) || !is.finite(dens21) || !is.finite(dens_later) ||
      dens21 <= 0) return("not determined")
  r <- dens_later / dens21
  if (r < 1 / factor || r > factor) return("different density")
  if (rf_same_model(model21, model_later)) "like-for-like" else "repeat with a sensor change"
}
rf_supported_rungs <- function(pdens21, pdens_later, rungs = RF_RUNGS)
  rungs[rungs < min(pdens21, pdens_later)]

# `plots` holds undisturbed (logical) and n_live_confirm (NA when no census).
rf_reference_reading <- function(plots, min_plots = RF_MIN_PLOTS, min_live = RF_MIN_LIVE) {
  ok <- plots$undisturbed %in% TRUE & !is.na(plots$n_live_confirm) &
    plots$n_live_confirm >= min_live
  list(plots_confirmed = sum(ok),
       reading = if (sum(ok) >= min_plots) "confirmed" else "not confirmed for the later epoch")
}
rf_site_decision <- function(flight, reference) {
  fl_ok <- flight %in% c("like-for-like", "repeat with a sensor change")
  ref_ok <- identical(reference, "confirmed")
  reason <- c(if (!fl_ok) paste0("flight reading: ", flight),
              if (!ref_ok) paste0("reference reading: ", reference))
  list(decision = if (fl_ok && ref_ok) "go" else "hold",
       reason = if (length(reason)) paste(reason, collapse = "; ") else NA_character_)
}

## ---- sampled-area comparison --------------------------------------------------
# Released against corrected values, one row per key and field. A key with no
# corrected row is "no corrected row"; numbers compare numerically.
rf_compare_fields <- function(released, corrected, fields, keys = c("plotID", "eventID")) {
  k_r <- do.call(paste, c(released[keys], sep = "::"))
  k_c <- if (nrow(corrected)) do.call(paste, c(corrected[keys], sep = "::")) else character()
  rows <- lapply(seq_len(nrow(released)), function(i) {
    j <- match(k_r[i], k_c)
    do.call(rbind, lapply(fields, function(f) {
      r <- if (f %in% names(released)) as.character(released[[f]][i]) else NA_character_
      c <- if (!is.na(j) && f %in% names(corrected)) as.character(corrected[[f]][j]) else NA_character_
      same <- (is.na(r) && is.na(c)) || (!is.na(r) && !is.na(c) && (trimws(r) == trimws(c) ||
        isTRUE(abs(suppressWarnings(as.numeric(r)) - suppressWarnings(as.numeric(c))) < 1e-9)))
      data.frame(released[i, keys, drop = FALSE], field = f, released = r, corrected = c,
                 status = if (is.na(j)) "no corrected row" else if (same) "same" else "differs",
                 stringsAsFactors = FALSE)
    }))
  })
  do.call(rbind, rows)
}
