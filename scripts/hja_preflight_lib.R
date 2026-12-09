# Pure helpers for the HJ Andrews Experimental Forest preflight
# (docs/hj-andrews-preflight-protocol.md): catalogue parsing and the
# inventory screens, access routes, the 1 ha density box, the PDAL box pull,
# the reference gate and the decision rule. No side effects at source time;
# heavy packages are used via pkg::fun so the library sources cheaply in
# tests.

# ---- Declared constants (protocol) ----------------------------------------

# Bounds of the forest's administrative boundary, GI006 catalogue page.
HJA_BOUNDS <- c(xmin = -122.260544, ymin = 44.197854, xmax = -122.099675, ymax = 44.282118)
# Primary Meteorological Station, MS001 catalogue page (headquarters clearing).
HJA_PRIMET <- c(lon = -122.255941, lat = 44.211893)
HJA_EPSG <- 32610L          # UTM zone 10N, WGS 84
HJA_BOX_SIDE <- 100         # m; the 1 ha density box
HJA_COVER_MIN <- 0.99       # share of the box's 5 m cells that must hold a return
HJA_MAX_GAP <- 4            # years between census and public flight
HJA_MIN_PLOTS <- 5          # plots passing the six-stem gate
HJA_MIN_STEMS <- 6          # reference stems per plot
HJA_MIN_DBH <- 10           # cm
HJA_MAX_ACCURACY <- 2       # m, stated horizontal accuracy

# Step 1 of the reference inventory: words of the title screen.
HJA_KEYWORD_RE <- paste0("\\b(trees?|stems?|dbh|diameters?|stands?|plots?|mapped|stem[- ]?maps?",
                         "|canopy|biomass|forest structure|old[- ]growth|lidar)\\b")
# Step 2 (protocol amendment 2): attribute names of a tree identifier and of a
# diameter. An identifier contains TREEID, TREE_ID, TREENO, TREE_NO, TREENR,
# TREE_NR or TREENUM, is TREE, or ends in TAG, TAGNO, TAG_NO, TAGNUM or TAG_NUM
# (STEMTAG and OLDTAG count; DECAY_STAGE does not).
HJA_TREE_ID_RE <- "TREE_?(ID|NO|NR|NUM)|^TREE$|TAG(_?NO|_?NUM)?$"
HJA_DIAM_RE <- "DBH|DIAM"
# Attributes reported, not screened on: positions, heights and status.
HJA_POS_RE <- paste0("^(X|Y)$|COORD|UTM|EASTING|NORTHING|^LAT|^LON|AZIMUTH|^AZ(_|$)|BEARING",
                     "|DIRECTION|^DIST(ANCE)?(_|$)")
HJA_HEIGHT_RE <- "HEIGHT|^HT$|^HT_|_HT$|^TREE_?HT"
HJA_STATUS_RE <- "STATUS|LIVE|DEAD|MORT|VIGOR"

hja_keyword_hit <- function(text) {
  grepl(HJA_KEYWORD_RE, ifelse(is.na(text), "", text), ignore.case = TRUE, perl = TRUE)
}

# ---- HTML to text -----------------------------------------------------------

.hja_unescape <- function(s) {
  ent <- c("&amp;" = "&", "&lt;" = "<", "&gt;" = ">", "&quot;" = "\"", "&#39;" = "'",
           "&#039;" = "'", "&nbsp;" = " ", "&ndash;" = "-", "&mdash;" = "-")
  for (k in names(ent)) s <- gsub(k, ent[[k]], s, fixed = TRUE)
  m <- gregexpr("&#[0-9]+;", s)
  regmatches(s, m) <- lapply(regmatches(s, m), function(v)
    vapply(v, function(e) intToUtf8(as.integer(gsub("[&#;]", "", e))), ""))
  s
}

# Text of an HTML page: scripts and styles removed, block elements as line
# breaks, tags stripped, entities decoded, blank lines dropped.
hja_html_text <- function(html) {
  t <- paste(html, collapse = "\n")
  t <- gsub("(?s)<script.*?</script>", "", t, perl = TRUE)
  t <- gsub("(?s)<style.*?</style>", "", t, perl = TRUE)
  t <- gsub("<(br|p|div|li|tr|h[1-6]|dt|dd)[^>]*>", "\n", t, perl = TRUE)
  t <- gsub("<[^>]+>", " ", t, perl = TRUE)
  t <- .hja_unescape(t)
  t <- gsub("[ \t]+", " ", t)
  l <- trimws(strsplit(t, "\n", fixed = TRUE)[[1]])
  l[nzchar(l)]
}

# ---- Catalogue index ----------------------------------------------------------

# Cards of the current catalogue index: code, version, title, index abstract,
# EDI package, table and link counts, publication date.
hja_parse_index <- function(html) {
  t <- paste(html, collapse = "\n")
  m <- gregexpr('(?s)<article class="fsdb-eml-catalog__card" data-dbcode="([A-Z0-9]+)">(.*?)</article>',
                t, perl = TRUE)
  cards <- regmatches(t, m)[[1]]
  if (!length(cards)) return(data.frame(dbcode = character(), version = integer(),
                                        title = character(), abstract = character(),
                                        package_id = character(), n_tables = integer(),
                                        n_links = integer(), last_published = character()))
  one <- function(card) {
    code <- sub('(?s).*data-dbcode="([A-Z0-9]+)".*', "\\1", card, perl = TRUE)
    ver <- suppressWarnings(as.integer(sub("(?s).*\\(v([0-9]+)\\).*", "\\1", card, perl = TRUE)))
    ps <- regmatches(card, gregexpr("(?s)<p>(.*?)</p>", card, perl = TRUE))[[1]]
    clean <- function(x) trimws(.hja_unescape(gsub("<[^>]+>", "", x)))
    title <- if (length(ps)) clean(ps[1]) else NA_character_
    abs <- if (length(ps) > 1) clean(ps[2]) else NA_character_
    meta <- gsub("\\s+", " ", gsub("<[^>]+>", " ", card))
    g <- function(re) {
      x <- regmatches(meta, regexec(re, meta, perl = TRUE))[[1]]
      if (length(x) > 1) trimws(x[2]) else NA_character_
    }
    data.frame(dbcode = code, version = ver, title = title, abstract = abs,
               package_id = g("Package ID:\\s*([^ |]+)"),
               n_tables = suppressWarnings(as.integer(g("Data tables:\\s*([0-9]+)"))),
               n_links = suppressWarnings(as.integer(g("Download links:\\s*([0-9]+)"))),
               last_published = g("Last published:\\s*([0-9-]+)"), stringsAsFactors = FALSE)
  }
  do.call(rbind, lapply(cards, one))
}

# Codes listed on the older catalogue site.
hja_parse_legacy_codes <- function(html) {
  t <- paste(html, collapse = "\n")
  sort(unique(sub("dbcode=", "", regmatches(t, gregexpr("dbcode=[A-Z]{2}[0-9]{3}", t))[[1]])))
}

# ---- Metadata documents -------------------------------------------------------

# Attribute list of a catalogue metadata document (Markdown): one row per
# entity attribute, with its type, unit and one-line description.
hja_parse_metadata_md <- function(lines) {
  out <- list(); ent <- NA_integer_; etitle <- NA_character_; cur <- NULL
  push <- function() if (!is.null(cur)) out[[length(out) + 1]] <<- cur
  for (i in seq_along(lines)) {
    l <- lines[i]
    if (grepl("^## Attribute Definitions", l)) break
    if (grepl("^## Entity [0-9]+:", l)) {
      push(); cur <- NULL
      ent <- as.integer(sub("^## Entity ([0-9]+):.*", "\\1", l))
      etitle <- trimws(sub("^## Entity [0-9]+:", "", l))
      next
    }
    if (is.na(ent)) next
    if (grepl("^- \\*\\*[^*]+\\*\\*", l)) {
      push()
      name <- sub("^- \\*\\*([^*]+)\\*\\*.*", "\\1", l)
      rest <- trimws(sub("^- \\*\\*[^*]+\\*\\*\\s*—?\\s*", "", l))
      parts <- trimws(strsplit(rest, ",", fixed = TRUE)[[1]])
      unit <- if (length(parts) > 2 && grepl("^range", parts[2])) parts[length(parts)] else
        NA_character_
      cur <- data.frame(entity = ent, entity_title = etitle, attribute = name,
                        type = if (length(parts)) parts[1] else NA_character_, unit = unit,
                        description = NA_character_, stringsAsFactors = FALSE)
      next
    }
    if (!is.null(cur) && is.na(cur$description) && nzchar(trimws(l)) &&
        !grepl("^\\s*-|^#", l)) cur$description <- trimws(l)
  }
  push()
  if (!length(out)) return(data.frame(entity = integer(), entity_title = character(),
                                      attribute = character(), type = character(),
                                      unit = character(), description = character()))
  do.call(rbind, out)
}

# Attribute names of an older-site attribute page ("1. DBCODE" ...).
hja_parse_legacy_attributes <- function(html) {
  l <- hja_html_text(html)
  hit <- grep("^[0-9]+\\. [A-Za-z0-9_]+$", l, value = TRUE)
  sub("^[0-9]+\\. ", "", hit)
}

# Entity titles of an older-site abstract page with their online status.
hja_parse_legacy_entities <- function(html) {
  l <- hja_html_text(html)
  hit <- grep("^[0-9]+ .*METADATA", l, value = TRUE)
  if (!length(hit)) return(data.frame(entity = integer(), entity_title = character(),
                                      online = logical()))
  data.frame(entity = as.integer(sub("^([0-9]+) .*", "\\1", hit)),
             entity_title = trimws(sub("^[0-9]+ (.*?)\\s*(\\(.*\\))?\\s*METADATA.*$", "\\1", hit,
                                       perl = TRUE)),
             online = !grepl("Data not online", hit, fixed = TRUE), stringsAsFactors = FALSE)
}

# Facts of a current catalogue page: bounds, temporal coverage, version,
# package, licence, and per data file its object name, records, bytes, MD5.
hja_parse_page <- function(html) {
  l <- hja_html_text(html)
  t <- paste(l, collapse = "\n")
  g <- function(re) {
    x <- regmatches(t, regexec(re, t, perl = TRUE))[[1]]
    if (length(x) > 1) trimws(x[2]) else NA_character_
  }
  b <- regmatches(t, regexec(paste0("Bounds:\\s*W\\s+(-?[0-9.]+),\\s*E\\s+(-?[0-9.]+),\\s*",
                                    "N\\s+(-?[0-9.]+),\\s*S\\s+(-?[0-9.]+)"), t, perl = TRUE))[[1]]
  bounds <- if (length(b) == 5) c(xmin = as.numeric(b[2]), ymin = as.numeric(b[5]),
                                  xmax = as.numeric(b[3]), ymax = as.numeric(b[4])) else NULL
  on <- grep("^Object name:", l)
  files <- do.call(rbind, lapply(on, function(i) {
    w <- l[i:min(length(l), i + 8)]
    f <- function(re) {
      x <- grep(re, w, value = TRUE)[1]
      if (is.na(x)) NA_character_ else trimws(sub(re, "", x))
    }
    ttl <- rev(grep("^- ", l[max(1, i - 4):(i - 1)], value = TRUE))[1]
    data.frame(entity_title = if (is.na(ttl)) NA_character_ else trimws(sub("^- ", "", ttl)),
               object_name = f("^Object name:"),
               records = suppressWarnings(as.integer(f("^Records:"))),
               bytes = suppressWarnings(as.numeric(sub(" byte.*", "", f("^File size:")))),
               md5 = f("^Checksum \\(MD5\\):"), stringsAsFactors = FALSE)
  }))
  list(bounds = bounds,
       temporal = c(g("Temporal coverage:\\s*([0-9-]+) to"), g("Temporal coverage:\\s*[0-9-]+ to ([0-9-]+)")),
       version = suppressWarnings(as.integer(g("Version:\\s*([0-9]+)"))),
       package_id = g("EDI Package ID:\\s*(knb-lter-and\\.[0-9.]+)"),
       licence = g("License:\\s*([^\n]+)"), files = files,
       downloads = unique(regmatches(paste(html, collapse = "\n"),
                                     gregexpr("/data/datacatalog/download/[^\"' ]+", paste(html, collapse = "\n")))[[1]]))
}

# ---- Screens ------------------------------------------------------------------

hja_bounds_intersect <- function(a, b) {
  if (is.null(a) || is.null(b) || anyNA(a) || anyNA(b)) return(NA)
  a[["xmin"]] <= b[["xmax"]] && b[["xmin"]] <= a[["xmax"]] &&
    a[["ymin"]] <= b[["ymax"]] && b[["ymin"]] <= a[["ymax"]]
}

# Per entity: tree identifier, diameter, height, status and position
# attributes. `attrs`: entity, entity_title, attribute.
hja_entity_flags <- function(attrs) {
  if (!nrow(attrs)) return(data.frame(entity = integer(), entity_title = character(),
                                      tree_id = logical(), diameter = logical(),
                                      tree_table = logical(), height = character(),
                                      status = character(), position = character()))
  sp <- split(attrs, attrs$entity)
  do.call(rbind, lapply(sp, function(a) {
    nm <- toupper(a$attribute)
    pick <- function(re) paste(nm[grepl(re, nm, perl = TRUE)], collapse = ";")
    tid <- any(grepl(HJA_TREE_ID_RE, nm, perl = TRUE))
    dia <- any(grepl(HJA_DIAM_RE, nm, perl = TRUE))
    data.frame(entity = a$entity[1], entity_title = a$entity_title[1], tree_id = tid,
               diameter = dia, tree_table = tid & dia, height = pick(HJA_HEIGHT_RE),
               status = pick(HJA_STATUS_RE), position = pick(HJA_POS_RE),
               stringsAsFactors = FALSE)
  }))
}

# A record is at the Andrews Forest when its bounds intersect the boundary's
# bounds, or, without bounds, when its title names the forest or a watershed.
hja_at_andrews <- function(bounds_list, title) {
  vapply(seq_along(title), function(i) {
    b <- bounds_list[[i]]
    hit <- hja_bounds_intersect(b, HJA_BOUNDS)
    if (!is.na(hit)) return(hit)
    grepl("Andrews|Lookout Creek|Watershed [0-9]+|\\bWS ?[0-9]+", title[i], perl = TRUE)
  }, logical(1))
}

# ---- Access routes ------------------------------------------------------------

# Route of a catalogue download from its unfollowed response. A 200 answer is
# a public table only when it is not an HTML page (a catalogue index answering
# 200 is not a data table).
hja_access_route <- function(status, location = NA_character_, content_type = NA_character_) {
  loc <- ifelse(is.na(location), "", location)
  ctype <- ifelse(is.na(content_type), "", content_type)
  ifelse(status %in% c(301L, 302L, 303L, 307L, 308L) & grepl("registration-form", loc),
         "registration form",
         ifelse(status %in% 200L & grepl("html", ctype, ignore.case = TRUE), "html page",
                ifelse(status %in% 200L & nzchar(ctype), "public",
                       ifelse(status %in% c(401L, 403L), "refused", "unknown"))))
}

# Routes under which tree tables count as public: none but "public".
hja_tables_public <- function(route) route %in% "public"

# Routes the decision cannot proceed past: a public table needs the gate
# count (not implemented), an unknown route cannot be judged, and a route
# that was not tested ("not tested: ...") cannot be passed by a dataset that
# meets C1, because a public table there could change the decision. A
# dataset that fails C1 keeps its untested route on record and does not
# stop the run. Returns the messages, or character() when nothing stops.
hja_route_problems <- function(dataset, route, c1 = rep(NA, length(dataset))) {
  pub <- dataset[hja_tables_public(route)]
  unk <- dataset[is.na(route) | route %in% "unknown"]
  nt <- dataset[!is.na(route) & startsWith(route, "not tested") & (c1 %in% TRUE)]
  c(character(),
    if (length(pub)) sprintf("public tree tables for %s: add the gate count before deciding",
                             paste(pub, collapse = ", ")),
    if (length(unk)) sprintf("access route unknown for %s", paste(unk, collapse = ", ")),
    if (length(nt)) sprintf("untested access route for %s, which meets C1",
                            paste(nt, collapse = ", ")))
}

# ---- The density box and the PDAL pull ---------------------------------------

# The 1 ha box: a `side` m square in `epsg`, along the grid axes, centred on
# a WGS 84 longitude and latitude. Returns c(xmin, ymin, xmax, ymax).
hja_box_utm <- function(lon = HJA_PRIMET[["lon"]], lat = HJA_PRIMET[["lat"]],
                        side = HJA_BOX_SIDE, epsg = HJA_EPSG) {
  p <- sf::st_transform(sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), epsg)
  xy <- sf::st_coordinates(p)[1, ]
  h <- side / 2
  c(xmin = xy[["X"]] - h, ymin = xy[["Y"]] - h, xmax = xy[["X"]] + h, ymax = xy[["Y"]] + h)
}

hja_box_sfc <- function(box, epsg = HJA_EPSG) {
  sf::st_as_sfc(sf::st_bbox(box, crs = sf::st_crs(epsg)))
}

# A reader (EPT or COPC) with source-SRS bounds -> drop classes 7 and 18 with
# an expression filter -> reproject to `out_epsg` -> crop to the frame box ->
# uncompressed LAS 1.4 (point format 6), measured before conversion to LAZ in
# point format 1 (ofo_pdal_laz_pipeline). filters.range would OR ranges of
# one dimension and keep every point.
hja_pdal_box_pipeline <- function(reader_type, filename, bounds, out_epsg, crop, out_las) {
  stopifnot(reader_type %in% c("readers.ept", "readers.copc"))
  b <- sprintf("([%.3f, %.3f], [%.3f, %.3f])", bounds[["xmin"]], bounds[["xmax"]],
               bounds[["ymin"]], bounds[["ymax"]])
  cb <- sprintf("([%.3f, %.3f], [%.3f, %.3f])", crop[[1]], crop[[3]], crop[[2]], crop[[4]])
  list(
    list(type = reader_type, filename = filename, bounds = b),
    list(type = "filters.expression", expression = "Classification != 7 && Classification != 18"),
    list(type = "filters.reprojection", out_srs = sprintf("EPSG:%d", as.integer(out_epsg))),
    list(type = "filters.crop", bounds = cb),
    list(type = "writers.las", filename = out_las, minor_version = 4, dataformat_id = 6,
         scale_x = 0.01, scale_y = 0.01, scale_z = 0.01,
         offset_x = floor(crop[[1]] / 100) * 100, offset_y = floor(crop[[2]] / 100) * 100,
         offset_z = 0))
}

# ---- Reference gate -----------------------------------------------------------

# NOT EXERCISED in the run of 7 December 2026: no tree table was public, so
# hja_nearest_census(), hja_gate(), hja_c2() and hja_c3() were applied to no
# data. They are covered by unit tests only.

# For each plot, the census year nearest any of `flight_years`: smallest gap,
# a tie to the later census. `census`: data.frame(plot, year).
hja_nearest_census <- function(census, flight_years) {
  if (!nrow(census) || !length(flight_years))
    return(data.frame(plot = character(), census_year = integer(), flight_year = integer(),
                      gap_years = integer()))
  rows <- lapply(split(census, census$plot), function(d) {
    yrs <- sort(unique(d$year))
    g <- outer(yrs, flight_years, function(a, b) abs(a - b))
    best <- min(g)
    cand <- which(apply(g, 1, min) == best)
    k <- cand[length(cand)]   # tie: the later census
    data.frame(plot = d$plot[1], census_year = as.integer(yrs[k]),
               flight_year = as.integer(flight_years[which(g[k, ] == best)[1]]),
               gap_years = as.integer(best), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  out[order(out$plot), , drop = FALSE]
}

# Reference stems per plot at its nearest census: live, diameter at least
# `min_dbh`; a plot passes with at least `min_stems`. `trees`: plot, year,
# live (logical), dbh (cm). `nearest`: hja_nearest_census().
hja_gate <- function(trees, nearest, min_dbh = HJA_MIN_DBH, min_stems = HJA_MIN_STEMS) {
  m <- merge(trees, nearest[, c("plot", "census_year", "gap_years")], by = "plot")
  m <- m[m$year == m$census_year, , drop = FALSE]
  ref <- m$live %in% TRUE & !is.na(m$dbh) & m$dbh >= min_dbh
  n <- tapply(ref, factor(m$plot, levels = nearest$plot), sum)
  n[is.na(n)] <- 0L
  out <- data.frame(plot = nearest$plot, census_year = nearest$census_year,
                    gap_years = nearest$gap_years, n_ref = as.integer(n[nearest$plot]),
                    stringsAsFactors = FALSE)
  out$passes <- out$n_ref >= min_stems
  out
}

# ---- Decision -----------------------------------------------------------------

# `criteria`: one row per dataset with logical c1, c2, c3; NA (not
# checkable) counts as not met. Go when one dataset meets all three.
hja_decide <- function(criteria) {
  ok <- (criteria$c1 %in% TRUE) & (criteria$c2 %in% TRUE) & (criteria$c3 %in% TRUE)
  list(decision = if (any(ok)) "go" else "hold: needs the investigators' data",
       datasets_go = criteria$dataset[ok])
}

# Criterion C3 from a nearest-census gap: met when the gap is known and at
# most HJA_MAX_GAP years.
hja_c3 <- function(gap_years) !is.na(gap_years) & gap_years <= HJA_MAX_GAP

# Criterion C2 from hja_gate(): at least HJA_MIN_PLOTS plots pass.
hja_c2 <- function(gate) sum(gate$passes %in% TRUE) >= HJA_MIN_PLOTS

# Criterion C1 from a reading: field-surveyed positions in a projected or
# geographic system, or local with surveyed corners, and a stated accuracy
# of at most HJA_MAX_ACCURACY metres.
hja_c1 <- function(field_surveyed, position_class, accuracy_m) {
  placed <- position_class %in% c("projected", "geographic", "local with surveyed corners")
  (field_surveyed %in% TRUE) & placed & !is.na(accuracy_m) & accuracy_m <= HJA_MAX_ACCURACY
}

# ---- Spatial sampling units -------------------------------------------------------

# Named sampling units of a catalogue page ("Spatial Sampling Units"): name,
# bounds and altitude range. `lines`: hja_html_text() of the page.
hja_parse_sampling_units <- function(lines) {
  i0 <- which(lines == "Spatial Sampling Units")
  if (length(i0) < 2) i0 <- c(i0, i0)
  start <- i0[length(i0)]
  end <- which(lines == "Software" & seq_along(lines) > start)[1]
  if (is.na(end)) end <- length(lines) + 1
  l <- lines[seq.int(start + 1, length.out = max(0, end - start - 1))]
  re <- "^W (-?[0-9.]+), E (-?[0-9.]+), N (-?[0-9.]+), S (-?[0-9.]+)$"
  k <- grep(re, l)
  if (!length(k)) return(data.frame(unit = character(), west = numeric(), east = numeric(),
                                    north = numeric(), south = numeric(), alt_min = numeric(),
                                    alt_max = numeric()))
  do.call(rbind, lapply(k, function(j) {
    v <- as.numeric(regmatches(l[j], regexec(re, l[j]))[[1]][-1])
    alt <- if (j < length(l) && grepl("^Altitude:", l[j + 1]))
      as.numeric(regmatches(l[j + 1], gregexpr("-?[0-9.]+", l[j + 1]))[[1]][1:2]) else c(NA, NA)
    data.frame(unit = l[j - 1], west = v[1], east = v[2], north = v[3], south = v[4],
               alt_min = alt[1], alt_max = alt[2], stringsAsFactors = FALSE)
  }))
}

# ---- Hand readings (catalogue reading of 7 December 2026) --------------------

# One row per record of the reference inventory: the hand reading of its
# methods, table descriptions and attributes (protocol step 4). Facts are from
# the record's catalogue page and metadata document, accessed 7 December
# 2026: https://andrewsforest.oregonstate.edu/data/datacatalog/<code> (and
# /metadata-document), or for older-site records
# https://andlter.forestry.oregonstate.edu/data/abstract.aspx?dbcode=<code>
# and its attribute pages. Whether the tables are public is not read by hand:
# the inventory stage derives it from the probed access route.
.hja_r <- function(dataset, rows, positions, position_class, survey, corners, heights,
                   census, status, access, field_surveyed, field_reference, c1_note,
                   accuracy_m = NA_real_, accuracy = "none stated", source = "current") {
  data.frame(dataset = dataset, rows = rows, positions = positions,
             position_class = position_class, survey = survey, accuracy_m = accuracy_m,
             accuracy = accuracy, corners = corners, heights = heights, census = census,
             status_codes = status, access_route = access, field_surveyed = field_surveyed,
             field_reference = field_reference, c1_note = c1_note, catalogue = source,
             stringsAsFactors = FALSE)
}
HJA_FORM <- "Andrews catalogue: registration form for every table (name, e-mail, affiliation, proposed use, data use agreement)"
HJA_READINGS <- rbind(
  .hja_r("TV010",
         rows = "Entity 2: one tagged tree at one census (611,570 records); Entity 1: one tree at establishment with local x-y (51,491 records); Entity 4: one height measurement of a selected tree (20,821); Entity 7: one GPS reference point of a stand (129)",
         positions = "Local coordinates XCOORD, YCOORD in metres (0.01 m resolution; ranges -1.70 to 426.13 and -49.17 to 995.70) in Entity 1, whose note reads 'Data into this table was discontinued in 2010. Master treeid data and spatial coordinates are stored in TP001.' The abstract calls the locations plot-specific; TP001 calls XCOORD 'within stand'",
         position_class = "local, corners not established",
         survey = "Stands surveyed into 25 x 25 m slope-corrected subplots marked with permanent stakes; trees mapped using a 5 x 5 m grid formed with string as a guide; the field methods refer to an attached sheet that the catalogue page does not include",
         corners = "Entity 7 'Stand GPS spatial data' (129 records): TRANSECT, PLOT_NR, REF_POINT, DATUM, START_DATE, HITS, PDOP, ELEV_M and ELEVSTDDEV in metres (0.20-77.42), LATSTDDEV and LONSTDDEV documented in 'decimal degrees' (ranges 0.08-76.51 and 0.08-37.57), LAT_UTM and LON_UTM in metres with UTM_DATUM, DATASOURCE corrected, uncorrected or 'interpretation from map'; how the points relate to the local frame is not documented on the page",
         heights = "Measured: Entity 4 HEIGHT from slope distance and angles to base and top; 'Height data of selected trees. Last collected in 2004.'",
         census = "Plots censused every 5 or 6 years (abstract); per-plot years are in Entity 9",
         status = "TREE_STATUS 1 living, 2 ingrowth, 3 fused stem, 6 dead, 9 missing; Entity 3 mortality",
         access = paste0(HJA_FORM, "; EDI portal: human verification check; EDI API: refused"),
         field_surveyed = TRUE, field_reference = TRUE,
         c1_note = "Local coordinates only; no documented tie to surveyed corners and no stated accuracy"),
  .hja_r("TP001",
         rows = "Entity 1: one tree ever tagged; Entity 2: one tree at one census; Entity 14: one tree position",
         positions = "Entity 14 'Spatial data for Individual tree position': REFERENCE (reference point or tree tag), DISTANCE, DIRECTION, XCOORD and YCOORD 'within stand', XUTM and YUTM 'X UTM within stand', SAMPLEDATE",
         position_class = "UTM fields listed, data not online",
         survey = "Distance and direction from a reference point or tree; how XUTM and YUTM were obtained is not documented",
         corners = "Not documented; stand and plot attribute entities 4 and 5 are not online",
         heights = "None in the listed entities",
         census = "Dates of data collection 1910 to present; Entity 2 (tree remeasurement) to 1 August 2023, listed with a data link on the older site; the one older-site data link tested (entity 12) returned the catalogue index",
         status = "TREE_STATUS (Entity 2); Entity 3 mortality",
         access = "Older catalogue site only: entities 4, 5, 13 and 14 'Data not online'; of the data links of the others, one (entity 12) was tested before the declaration and returned the catalogue index",
         field_surveyed = NA, field_reference = TRUE, source = "older site",
         c1_note = "UTM fields exist but are not online; zone, datum, survey method and accuracy not documented"),
  .hja_r("TP091",
         rows = "Entity 13 'Tree data 1982': one tree in 1982",
         positions = "None for trees; Entity 1 holds bearings and distances for relocating microplot stakes",
         position_class = "none",
         survey = "Not applicable", corners = "Not documented",
         heights = "None (CORE_HT is the height of a core)",
         census = "1982 for trees (data collection 1981 to 1993)", status = "Not listed",
         access = "Older catalogue site only: every entity 'Data not online'",
         field_surveyed = FALSE, field_reference = TRUE, source = "older site",
         c1_note = "No tree positions; data not online"),
  .hja_r("TP073",
         rows = "Entity 3: one tagged tree (at least 1.4 m tall) at one census in a 250 m2 circular plot (8.92 m radius, not slope-corrected) in Watersheds 1 and 3",
         positions = "Trees located only by QUARTER of the plot; plot centres in Entity 1 as UTM zone 10 easting and northing and NAD83 latitude and longitude; Entity 6 holds distance and azimuth from two reference trees to each plot centre",
         position_class = "plot centre only",
         survey = "Plot centres: 'In 2004, plot locations (UTMs) were determined using a differentially corrected Trimble GPS. Direct readings were made on 91 plots; the remaining locations were interpolated.'",
         corners = "Plot centres by GPS (GPS_TYPE M measured or I interpolated)",
         heights = "Measured at plot establishment only (Entity 4, 1979)",
         census = "Tree plots remeasured at 2- to 6-year intervals since 1979/1980; the 2019 visit recorded survival only; four Watershed 1 plots were compromised by fire lines in 2020",
         status = "STATUS live or dead, VIGOR",
         access = HJA_FORM, field_surveyed = FALSE, field_reference = TRUE,
         c1_note = "No stem positions (quarter of a plot only); no stated accuracy for the plot centres"),
  .hja_r("TP114",
         rows = "Entity 1: one tree at one census in a circular plot of 8.92 m radius in Watersheds 6 and 7",
         positions = "None; plot centres are marked with stakes on transects, and no coordinates are in the tables",
         position_class = "none", survey = "Not applicable", corners = "Not in the tables",
         heights = "Measured in 2016 on 3 to 5 trees per species and diameter class (Entity 10)",
         census = "1979 to 2021 (record coverage)", status = "TREE_STATUS, TREE_VIGOR, MAIN_STEM",
         access = HJA_FORM, field_surveyed = FALSE, field_reference = TRUE,
         c1_note = "No stem positions"),
  .hja_r("TP041",
         rows = "Entity 3: one tagged stem at one census in 36 permanently marked 10 x 15 m plots in Watershed 10",
         positions = "None for stems; the watershed was surveyed into a 25 m staked grid and 'Plots have been GPS'd', but no coordinates are in the tables",
         position_class = "none", survey = "Not applicable",
         corners = "Plot corners are steel pipes; no coordinates in the tables",
         heights = "None for tagged trees", census = "1974 to present (record title)",
         status = "STATUS, VIGOR", access = HJA_FORM, field_surveyed = FALSE,
         field_reference = TRUE, c1_note = "No stem positions"),
  .hja_r("FS123",
         rows = "Entity 1: one live tree (over 5 cm DBH) or snag (over 10 cm) at one survey in a 0.1 ha circular plot",
         positions = "AZ: true azimuth from plot centre to the tree; no distance is recorded",
         position_class = "none",
         survey = "Plot centres chosen at random from a 50 m grid; no coordinates in the tables",
         corners = "Not in the tables",
         heights = "Measured on a subsample of trees; snag heights",
         census = "1997 or 1998 before treatment, 2001, 2003 and 2005",
         status = "SURVIVAL, TREECOND", access = HJA_FORM, field_surveyed = FALSE,
         field_reference = TRUE, c1_note = "Azimuth without distance; no stem positions"),
  .hja_r("DF028",
         rows = "Entity 1: one live or standing dead tree over 15 cm DBH in a 0.02 ha plot on a transect, with its age data",
         positions = "None", position_class = "none", survey = "Not applicable",
         corners = "Not in the tables", heights = "None (core height only)",
         census = "Age-structure study; survey years not stated in the reading", status = "STATUS",
         access = HJA_FORM, field_surveyed = FALSE, field_reference = TRUE,
         c1_note = "No stem positions"),
  .hja_r("DF014",
         rows = "Entity 3: one sampled stump with ring and scar counts (fire history)",
         positions = "Site locations only: X_COORD and Y_COORD, 'UTM x-coordinate UTM zone 10', in Entity 1",
         position_class = "site only", survey = "Not documented for the site coordinates",
         corners = "Not applicable", heights = "Stump height",
         census = "Stumps sampled for a fire chronology of 1475 to 1996", status = "Not applicable",
         access = HJA_FORM, field_surveyed = FALSE, field_reference = FALSE,
         c1_note = "Stumps, not live trees; site positions only"),
  .hja_r("TV009",
         rows = "Entity 1: one dendrometer-measured tree (TREENUM in a stand and subplot) across stands of the western US",
         positions = "None", position_class = "none", survey = "Not applicable",
         corners = "Not in the tables",
         heights = "Measured with a dendrometer (Entity 6)",
         census = "1976 to 1993 (record title)", status = "Not listed", access = HJA_FORM,
         field_surveyed = FALSE, field_reference = TRUE, c1_note = "No stem positions"),
  .hja_r("TP120",
         rows = "Entity 1: one cored tree (TAG, DBH) in a permanent plot of a reference stand or small watershed",
         positions = "None", position_class = "none", survey = "Not applicable",
         corners = "Not in the tables", heights = "None", census = "2000 to 2004",
         status = "Not listed", access = HJA_FORM, field_surveyed = FALSE,
         field_reference = TRUE, c1_note = "No stem positions"),
  .hja_r("TP088",
         rows = "Entity 2: one tree (TREENO) of a density and fertilisation experiment in young stands, per growth year",
         positions = "None", position_class = "none", survey = "Not applicable",
         corners = "Not in the tables", heights = "Measured (HEIGHT, Entity 2)",
         census = "1981 to 1996", status = "STATE, COND", access = HJA_FORM,
         field_surveyed = FALSE, field_reference = TRUE, c1_note = "No stem positions"),
  .hja_r("TV052",
         rows = "Entity 2: one tagged tree at one census in a circular plot of an early-successional harvest unit",
         positions = "Trees located only by QUARTER of the plot", position_class = "none",
         survey = "Not applicable", corners = "Not in the tables",
         heights = "Measured (Entity 3, angles or laser)", census = "1999 to present (record title)",
         status = "STATUS, VIGOR, CANCLASS", access = HJA_FORM, field_surveyed = FALSE,
         field_reference = TRUE, c1_note = "No stem positions"),
  .hja_r("TW003",
         rows = "Entity 4: one woody plant in riparian transect plots of Watersheds 1 and 2; Entity 6: one sap-flow tree of a replacement-series site",
         positions = "Entity 6: XCOORD and YCOORD of sap-flow trees, ranges -3 to 5 and 0 to 6 with unit 'number'; none in Entity 4",
         position_class = "local, corners not established", survey = "Not documented",
         corners = "Not documented", heights = "Measured on 5 trees per species and plot",
         census = "1999 to 2002", status = "Not listed", access = HJA_FORM,
         field_surveyed = NA, field_reference = TRUE,
         c1_note = "Local coordinates of a few sap-flow trees without a documented frame or accuracy"),
  .hja_r("TV019",
         rows = "Entity 3: one tree diameter (TREENR, DBH) in a year; Entity 2: cone counts of a tagged tree in a year, at upper-slope sites of the Oregon and Washington Cascades",
         positions = "None; plots are identified by location code only", position_class = "none",
         survey = "Not applicable", corners = "Not in the tables", heights = "None",
         census = "1959 to 2022 (record period)", status = "STATUS, TREE_VIGOR (Entity 2)",
         access = HJA_FORM, field_surveyed = FALSE, field_reference = TRUE,
         c1_note = "No stem positions"),
  .hja_r("TV081",
         rows = "A stem map of trees over 10 m tall and LiDAR metric grids, delivered as GIS layers without an attribute list",
         positions = "Points generated by the TreeVaW software from a 0.5 m canopy model of the 2008 LiDAR, with window sizes from a height to crown-radius relationship",
         position_class = "model-derived", survey = "Derived from LiDAR, not surveyed",
         corners = "Not applicable", heights = "Modelled from the canopy model",
         census = "2008 LiDAR", status = "Not applicable", access = HJA_FORM,
         field_surveyed = FALSE, field_reference = FALSE,
         c1_note = "Derived from LiDAR; not a field reference"))

# What a data request would have to ask for (results, "Request list"). The
# census years are filled in from the footprints of the measured public
# flights: `window` names the rule ("stands", "watersheds", "dynamics" or
# "none"). Rows marked "registration" need the catalogue's registration form,
# not a request.
.hja_q <- function(dataset, item, ask_for, plots, window, route = "request")
  data.frame(dataset = dataset, item = item, ask_for = ask_for, plots = plots, window = window,
             route = route, stringsAsFactors = FALSE)
.HJA_PSP <- "TV010 and TP001, permanent-plot stands"
.HJA_STANDS <- "The 39 TV010 stands at the forest (tables/stand_census_windows.csv)"
HJA_REQUEST <- rbind(
  .hja_q(.HJA_PSP, "Tree positions",
         "TP001 entity 14 for every tree alive at any census of the stand's window, whatever the year it was mapped: TREEID, YEAR, REFERENCE, DISTANCE, DIRECTION, XCOORD, YCOORD, XUTM, YUTM, SAMPLEDATE",
         .HJA_STANDS, "stands"),
  .hja_q(.HJA_PSP, "Conventions of the position fields",
         "The units of DISTANCE and DIRECTION; whether directions are true or magnetic, and the declination applied; whether distances are slope or horizontal; whether XCOORD and YCOORD are per stand or per plot",
         .HJA_STANDS, "none"),
  .hja_q(.HJA_PSP, "Frame and accuracy",
         "Per stand or per plot, the coordinates of the local frame's origin and of a second point (or the azimuth of its axes); the UTM zone, datum, realisation and epoch of XUTM and YUTM, how they were computed or surveyed (instrument, differential correction) and a stated horizontal accuracy; the meaning of REF_POINT and the unit of LATSTDDEV and LONSTDDEV in TV010 entity 7",
         .HJA_STANDS, "none"),
  .hja_q(.HJA_PSP, "Licence",
         "The licence and terms of use of TP001 entity 14, which is not online and states none",
         .HJA_STANDS, "none"),
  .hja_q(.HJA_PSP, "Census tables",
         "TV010 entities 2, 3, 5, 6, 7 and 9 for the Andrews stands: status, DBH, plot areas, census dates, stand reference points and activity history",
         .HJA_STANDS, "stands", "registration"),
  .hja_q(.HJA_PSP, "Local positions and stem-map flags",
         "TV010 entity 1 (local XCOORD and YCOORD of trees entered before 2010) and entity 6's STEM_MAP and MAP_TREES flags, which say which stands have stem maps",
         .HJA_STANDS, "none", "registration"),
  .hja_q(.HJA_PSP, "Heights",
         "Any tree heights measured after 2004 (TV010 entity 4 ends then), with the method",
         .HJA_STANDS, "stands"),
  .hja_q("TP001, watershed plots", "Watershed plots",
         "Whether TP001 entity 14 holds positions for the watershed plots it serves at the forest, and if so the same fields, conventions, frame, accuracy and census tables as for the stands. Hagan Block (TP091) lies outside the forest's bounds and is left out",
         "Watershed 2 (old growth, TP091; also a TV010 stand), Watersheds 6 and 7 (TP114) and Watersheds 8 and 9 (old growth, TP115)",
         "watersheds"),
  .hja_q("Andrews forest dynamics plots", "Plots and censuses",
         "Which plots exist, their sizes and locations, and the dates of every census",
         "All dynamics plots", "dynamics"),
  .hja_q("Andrews forest dynamics plots", "Stem tables",
         "Per census: tag, stem identifier, species, DBH, status, measurement date and the local plot coordinates of every stem",
         "All dynamics plots", "dynamics"),
  .hja_q("Andrews forest dynamics plots", "Plot frame and accuracy",
         "Coordinates of the grid posts or plot corners in a documented system (zone, datum, epoch), the survey instrument and a stated horizontal accuracy; heights if measured; licence and terms of use",
         "All dynamics plots", "none"))

# Catalogue facts the results rely on, with address and access date.
.hja_f <- function(fact, value, url) data.frame(fact = fact, value = value, url = url,
                                                accessed = "2026-12-07",
                                                stringsAsFactors = FALSE)
HJA_FACTS <- rbind(
  .hja_f("Catalogue download route",
         "The first data-table link of every kept record of the current catalogue that offers one redirected (HTTP 302) to a data user registration form asking for first and last name, e-mail address, affiliation (required), proposed use (required) and agreement to the data use agreement (required). The file address encoded in the form's download parameter was not requested",
         "https://andrewsforest.oregonstate.edu/data/data-user-registration-form"),
  .hja_f("EDI portal package page",
         "Served behind a human verification check (Cloudflare Turnstile); seven package pages were opened before the declaration and one after, all showing the check",
         "https://portal.edirepository.org/nis/mapbrowse?packageid=knb-lter-and.2742.29"),
  .hja_f("EDI application programming interface",
         "Public calls refused with HTTP 403 for listDataPackageIdentifiers, searchDataPackages, listDataPackageRevisions, readMetadata and readDataEntityNames",
         "https://pasta.lternet.edu/package/metadata/eml/knb-lter-and/2742/29"),
  .hja_f("DataONE search index",
         "A metadata search of 7 December 2026 returned 450 Andrews metadata records, 449 from the LTER member node, the latest uploaded on 5 December 2026, with TV010 up to revision 28 (identifiers of the form https://pasta.lternet.edu/package/metadata/eml/knb-lter-and/2742/28). The LTER member node is served by the same EDI system that refused the API calls. A search for TV010 data objects used the dotted identifier form of the 2005 revision only and so says nothing about the current revisions; whether the member node serves the data objects was not tested",
         "https://cn.dataone.org/cn/v2/query/solr/?q=id:*knb-lter-and*%20AND%20formatType:METADATA"),
  .hja_f("TV010 entity 1 note",
         "'Data into this table was discontinued in 2010. Master treeid data and spatial coordinates are stored in TP001.'",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/TV010"),
  .hja_f("TV010 field methods",
         "'The stands are surveyed into 25 X 25 slope corrected subplots marked with permanent stakes. All trees greater than the minimum size (usually 5 cm dbh) are tagged, diametered, vigor coded, and mapped. The mapping is done using a 5 X 5 m grid formed with string as a guide. See attached sheet for details.' The attached sheet is not on the page",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/TV010"),
  .hja_f("TP001 entity 14",
         "'Spatial data for Individual tree position', marked 'Data not online'; attributes TREEID, YEAR, REFERENCE, DISTANCE, DIRECTION, XCOORD and YCOORD 'within stand', XUTM and YUTM 'within stand', SAMPLEDATE",
         "https://andlter.forestry.oregonstate.edu/data/attributes.aspx?dbcode=TP001&entnum=14"),
  .hja_f("TP001 coverage",
         "'common data for Permanent vegetation plots in the Pacific Northwest (TV010), Watershed 2 and Hagan (TP091), Watersheds 6 and 7 (TP114) and Watersheds 8 and 9 (TP115)'",
         "https://andlter.forestry.oregonstate.edu/data/abstract.aspx?dbcode=TP001"),
  .hja_f("Older-site data link",
         "One older-site data link was requested before the declaration (TP001 entity 12); it answered with the catalogue index, not a table. No other older-site data link was tested",
         "https://andlter.forestry.oregonstate.edu/data/default.aspx?datapage=ascii_data&entnum=12&dbcode=TP001"),
  .hja_f("LiDAR acquisitions over Lookout Creek",
         "'Lidar acquisitions covering all or part of the Lookout Creek watershed were conducted in 2008, 2011, 2014, 2016, 2020, 2021, 2023, and 2024. Data for 2008-2021 are currently available. Access to the raw data (very large files) can be arranged by contacting the Information Managers.' Derived rasters are at the USDA Forest Service Research Data Archive (RDS-2026-0065, -0066, -0067)",
         "https://andrewsforest.oregonstate.edu/data/maps-and-aerial-imagery"),
  .hja_f("GI010 point clouds",
         "'Raster data files are available on-line. Raw data clouds are available by contacting' the information manager; 'you will have to provide a portable disk drive' and 'a short proposal of your intended use'",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/GI010"),
  .hja_f("GI010 sensor and design density",
         "Leica ALS50 Phase II, scan angle up to 14 degrees either side of nadir, pulse rate designed for an average native density of 8 points per m2, side-lap at least 50%, flown 10 and 11 August 2008, NAVD88 heights from Geoid03",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/GI010"),
  .hja_f("GI011 sensor, design density and coverage",
         "Leica ALS60 Phase II at 105 kHz, 900 m above ground, up to 14 degrees either side of nadir, designed for an average native pulse density of 8 pulses per m2, flown 27 and 28 October and 1 November 2011; the raw point cloud is on request; 'The coverage of this area is only for the Upper Blue River watershed'",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/GI011"),
  .hja_f("GI013 time series",
         "Flights of 2008, 2011, 2014, 2016, 2020 and 2021 reprojected to UTM 10 with rasters derived by one workflow; access constraint cites a Research Data Archive DOI",
         "https://andlter.forestry.oregonstate.edu/data/abstract.aspx?dbcode=GI013"),
  .hja_f("Andrews Forest extent and elevation",
         "'covers the entire 15,800-acre (6400-ha) drainage basin of Lookout Creek. Elevation ranges from 1350 to 5340 feet (410 to 1630 m)'",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/TP073"),
  .hja_f("Primary Meteorological Station",
         "Primary Meteorological Station at 122.255941 W, 44.211893 N, 436 m",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/MS001"),
  .hja_f("Administrative boundary bounds",
         "W -122.260544, E -122.099675, N 44.282118, S 44.197854",
         "https://andrewsforest.oregonstate.edu/data/datacatalog/GI006"),
  .hja_f("Forest dynamics plots page",
         "The request reported HTTP 403 at the time (the status was printed, not logged; no headers were kept); the saved body is an error template reading 'Temporary service interruption'. No record of the forest dynamics plots was found in the Andrews catalogue",
         "https://forestgeo.si.edu/sites/usa/andrews"),
  .hja_f("EDI identifiers absent from the current catalogue",
         "Six identifiers, all titled in the DataONE search: experimental watershed boundaries and gaging station locations (3239), a visitor survey (5371, older-site SS003), an arts and humanities record (5373, older-site SS005), the Discovery Trail record (5420, older-site SS006), a vegetation-history classification (94048, the title of current TP119, whose package is 4048) and an air-quality sensor (12197). None holds trees; none is the dynamics plots",
         "https://cn.dataone.org/cn/v2/query/solr/?q=id:*knb-lter-and*%20AND%20formatType:METADATA"),
  .hja_f("2016 McKenzie River start date",
         "NOAA's InPort record gives a start date of 2015-05-28 and text 'between May 28 and June 21 of 2016'; the DOGAMI record gives 28 May to 21 June 2016",
         "https://www.fisheries.noaa.gov/inport/item/49949"))

# Acquisition windows of measured public flights whose clouds carry GPS week
# time, so that their flight days cannot be read from the returns as dates.
# From the DOGAMI project records (lidar/dogami_layer*.geojson), accessed 7
# December 2026; the Lane County window spans the whole project.
HJA_FLIGHT_DATES <- data.frame(
  flight = c("noaa_8788", "noaa_8866", "noaa_6317"),
  acquisition = c("2011 Blue River (USFS/EPA)", "2013-2015 OLC Lane County",
                  "2016 OLC McKenzie River"),
  dates = c("27 and 28 October and 1 November 2011", "7 September 2013 to 8 June 2015",
            "28 May to 21 June 2016"),
  first_date = c("2011-10-27", "2013-09-07", "2016-05-28"),
  last_date = c("2011-11-01", "2015-06-08", "2016-06-21"),
  first_year = c(2011L, 2013L, 2016L), last_year = c(2011L, 2015L, 2016L),
  stringsAsFactors = FALSE)

# GPS week time counts seconds from Sunday 00:00 GPS time. The weekday of a
# return, and the dates of an acquisition window that fall on those weekdays.
HJA_WEEKDAYS <- c("Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday")
hja_gps_weekday <- function(week_seconds) HJA_WEEKDAYS[floor(week_seconds / 86400) %% 7 + 1]
hja_week_dates <- function(weekdays, first_date, last_date) {
  d <- seq(as.Date(first_date), as.Date(last_date), by = "day")
  d[HJA_WEEKDAYS[as.integer(format(d, "%w")) + 1] %in% weekdays]
}

# Years a flight may have been flown: its GPS year where read, otherwise every
# year of its acquisition window.
hja_flight_years <- function(flight_year, first_year, last_year) {
  sort(unique(unlist(lapply(seq_along(flight_year), function(i) {
    if (!is.na(flight_year[i])) return(as.integer(flight_year[i]))
    if (is.na(first_year[i]) || is.na(last_year[i])) return(integer())
    seq.int(first_year[i], last_year[i])
  }))))
}

# Census years that meet C3 against these flight years: within HJA_MAX_GAP.
hja_census_window <- function(years) {
  if (!length(years)) return(c(NA_integer_, NA_integer_))
  as.integer(c(min(years) - HJA_MAX_GAP, max(years) + HJA_MAX_GAP))
}

# ---- Read before the declaration ------------------------------------------------

# Files fetched on 7 December 2026 before the protocol was committed (21:16
# +04:00), kept under the job directory; the sources record adds their size,
# SHA-256 and modification time. Searches whose results were not saved are
# listed with path NA.
.HJA_D <- "https://andrewsforest.oregonstate.edu/data/datacatalog"
.HJA_L <- "https://andlter.forestry.oregonstate.edu/data"
.HJA_EDI <- "https://portal.edirepository.org/nis"
.HJA_DC <- "https://api.datacite.org/dois?"
.HJA_EDI_IDS <- c("3239", "5371", "5373", "5420", "12197", "94048")
.HJA_LEGACY <- c("AD021", "CF023", "GI013", "HF007", "HF030", "MV001", "MV010", "SA037", "SS003",
                 "SS005", "SS006", "TP091", "TP110", "TV025", "TV033", "UI001", "UL001")
HJA_PREDECLARATION <- rbind(
  data.frame(
    path = c("catalogue/pasta_ids.txt", "catalogue/pasta_search_and.xml", "scratch/p1.txt",
             "scratch/p2.txt", "scratch/p3.txt", "scratch/pasta_name.txt",
             "scratch/edi_search.html", "scratch/edi_scope_and.html", "scratch/edi_ids_and.html",
             sprintf("scratch/edi_map_%s.html", .HJA_EDI_IDS), "scratch/edi_map_2742.html",
             "scratch/hja_catalog.html", "scratch/TV010.html", "catalogue/meta/TV010_metadata.txt",
             "scratch/hja_edi_catalog.html", sprintf("scratch/hja_EDI%s.html", .HJA_EDI_IDS),
             "scratch/old_TP001.html", "scratch/legacy_index.html", "scratch/legacy_try.html",
             sprintf("scratch/legacy/%s.html", .HJA_LEGACY), "scratch/legacy_TV010.html",
             "scratch/legacy_TP001_ent14.html", "scratch/legacy_dl_test.html",
             "scratch/GI010.html", "scratch/GI011.html", "scratch/GI006.html", "scratch/MS001.html",
             "scratch/maps_aerial.html", "scratch/location.html", "scratch/reg_form.html",
             "scratch/forestgeo_andrews.html", "scratch/rds_0065.html",
             "scratch/d1_and.json", "scratch/d1_and2.json", "scratch/d1_tv010.json",
             "scratch/d1_tv010b.json", "catalogue/meta/dataone_knb-lter-and.2742.7.xml",
             sprintf("scratch/dc_%s.json", .HJA_EDI_IDS), "scratch/dc_tv010.json", "scratch/dc_and.json",
             sprintf("scratch/dcu_%s.json", c("2742", .HJA_EDI_IDS)),
             "scratch/wesm_hja.json", sprintf("scratch/dogami_%d.json", 0:3), "scratch/noaa_dav.json",
             sprintf("scratch/s3_%s.xml", c("1078", "8788", "8866", "6317", "8941", "9716", "9535"))),
    url = c("https://pasta.lternet.edu/package/eml/knb-lter-and",
            "https://pasta.lternet.edu/package/search/eml?defType=edismax&q=*&fq=scope:knb-lter-and&fl=packageid,title,pubdate,doi,begindate,enddate&rows=1000",
            "https://pasta.lternet.edu/package/eml/knb-lter-and/2742 (default client name)",
            "https://pasta.lternet.edu/package/eml/knb-lter-and/2742 (browser client name)",
            "https://pasta.lternet.edu/package/eml/edi/1",
            "https://pasta.lternet.edu/package/name/eml/knb-lter-and/2742/29",
            paste0(.HJA_EDI, "/simpleSearch?defType=edismax&q=andrews+tree&fq=scope:knb-lter-and&rows=10"),
            paste0(.HJA_EDI, "/scopebrowse?scope=knb-lter-and"),
            paste0(.HJA_EDI, "/identifierbrowse?scope=knb-lter-and"),
            sprintf("%s/mapbrowse?scope=knb-lter-and&identifier=%s", .HJA_EDI, .HJA_EDI_IDS),
            paste0(.HJA_EDI, "/mapbrowse?packageid=knb-lter-and.2742.29"),
            .HJA_D, paste0(.HJA_D, "/TV010"), paste0(.HJA_D, "/TV010/metadata-document"),
            "https://andrewsforest.oregonstate.edu/data/andrews-edi-data-catalog",
            sprintf("%s/EDI%s", .HJA_D, .HJA_EDI_IDS),
            paste0(.HJA_L, "/abstract.aspx?dbcode=TP001"), paste0(.HJA_L, "/"),
            paste0(.HJA_L, "/catalog.aspx (last of four trial addresses; the others were overwritten)"),
            sprintf("%s/abstract.aspx?dbcode=%s", .HJA_L, .HJA_LEGACY),
            paste0(.HJA_L, "/abstract.aspx?dbcode=TV010"),
            paste0(.HJA_L, "/attributes.aspx?dbcode=TP001&entnum=14"),
            paste0(.HJA_L, "/default.aspx?datapage=ascii_data&entnum=12&dbcode=TP001"),
            paste0(.HJA_D, "/GI010"), paste0(.HJA_D, "/GI011"), paste0(.HJA_D, "/GI006"),
            paste0(.HJA_D, "/MS001"), "https://andrewsforest.oregonstate.edu/data/maps-and-aerial-imagery",
            "https://andrewsforest.oregonstate.edu/about-forest/location-directions",
            "https://andrewsforest.oregonstate.edu/data/data-user-registration-form (page only; its download parameter is omitted here and was never requested on its own)",
            "https://forestgeo.si.edu/sites/usa/andrews", "https://doi.org/10.2737/RDS-2026-0065",
            "https://cn.dataone.org/cn/v2/query/solr/?q=id:knb-lter-and.*&fl=id,title,dateUploaded,obsoletedBy&rows=2000&wt=json",
            "https://cn.dataone.org/cn/v2/query/solr/?q=id:*knb-lter-and* AND formatType:METADATA&fl=id,title,dateUploaded,obsoletedBy,datasource&rows=3000&wt=json",
            "https://cn.dataone.org/cn/v2/query/solr/?q=resourceMap:*knb-lter-and.2742*",
            "https://cn.dataone.org/cn/v2/query/solr/?q=isDocumentedBy:\"knb-lter-and.2742.7\" OR documents:\"knb-lter-and.2742.7\" OR id:\"knb-lter-and.2742.7\"",
            "https://cn.dataone.org/cn/v2/object/knb-lter-and.2742.7",
            sprintf("%squery=\"knb-lter-and.%s\"&page[size]=5", .HJA_DC, .HJA_EDI_IDS),
            paste0(.HJA_DC, "query=knb-lter-and.2742&page[size]=3"),
            paste0(.HJA_DC, "query=publisher:\"Environmental Data Initiative\" AND titles.title:Andrews&page[size]=1000"),
            sprintf("%squery=url:*knb-lter-and.%s.*&page[size]=50", .HJA_DC, c("2742", .HJA_EDI_IDS)),
            "https://index.nationalmap.gov/arcgis/rest/services/3DEPElevationIndex/MapServer/8/query (envelope -122.28,44.19,-122.09,44.29)",
            sprintf("https://gis.dogami.oregon.gov/arcgis/rest/services/lidar/DOGAMI_Lidar_Project_Status/MapServer/%d/query (same envelope)", 0:3),
            "https://coast.noaa.gov/arcgis/rest/services/DAV/DAV_footprints/MapServer/0/query (same envelope)",
            sprintf("https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com?list-type=2&prefix=laz/geoid18/%s/&max-keys=1000",
                    c("1078", "8788", "8866", "6317", "8941", "9716", "9535"))),
    stringsAsFactors = FALSE),
  data.frame(
    path = NA_character_,
    url = c("Web searches (search engine) for knb-lter-and.12197, .3239, .5371, .5373, .5420, .94048 and for the Andrews forest dynamics plots",
            "Search-engine extraction of https://forestgeo.si.edu/sites/usa/andrews (failed) and of https://www.fs.usda.gov/rds/archive/catalog/RDS-2026-0065",
            "A web fetch of https://forestgeo.si.edu/sites/usa/andrews (HTTP 403)",
            "The header (HEAD) of the TV010 entity 7 download link, which redirected to the registration form",
            "ogrinfo reads of the NOAA 6317 tile index: its schema and the tiles intersecting the box",
            "Listings of the NOAA tile indexes of 1078, 8866, 8941, 9716 and 9535"),
    stringsAsFactors = FALSE))

# Census years within HJA_MAX_GAP years of any of `flight_years`.
hja_census_years <- function(flight_years) {
  y <- unique(stats::na.omit(as.integer(flight_years)))
  sort(unique(unlist(lapply(y, function(v) seq.int(v - HJA_MAX_GAP, v + HJA_MAX_GAP)))))
}

# Runs of consecutive years as text: "2007-2025", "2009-2019, 2021".
hja_year_ranges <- function(years) {
  y <- sort(unique(as.integer(years)))
  if (!length(y)) return(NA_character_)
  br <- c(0, which(diff(y) != 1), length(y))
  paste(vapply(seq_len(length(br) - 1), function(k) {
    a <- y[br[k] + 1]; b <- y[br[k + 1]]
    if (a == b) as.character(a) else sprintf("%d-%d", a, b)
  }, ""), collapse = ", ")
}

# A data frame as a Markdown table (pipes in cells escaped).
hja_md_table <- function(df) {
  esc <- function(x) gsub("|", "\\|", ifelse(is.na(x), "", as.character(x)), fixed = TRUE)
  head <- paste0("| ", paste(names(df), collapse = " | "), " |")
  sep <- paste0("| ", paste(rep("---", ncol(df)), collapse = " | "), " |")
  rows <- vapply(seq_len(nrow(df)), function(i)
    paste0("| ", paste(esc(unlist(df[i, , drop = TRUE])), collapse = " | "), " |"), "")
  c(head, sep, rows)
}

# EDI identifiers absent from the current catalogue, titled from the DataONE
# metadata search saved before the declaration (scratch/d1_and2.json), with
# the catalogue record each one matches by title. Accessed 7 December 2026.
HJA_EDI_TITLES <- data.frame(
  identifier = paste0("knb-lter-and.", c("3239", "5371", "5373", "5420", "12197", "94048")),
  title = c("Experimental watershed boundaries and gaging station locations, Andrews Experimental Forest, 2011",
            "Examining Visitor Perspectives about HJA Day: Frequency Report November 2014",
            "Arts and humanities in the LTER Network: understanding extent, values, and challenges by assessing the relevance of empathy in the LTER Network, 2013-2014",
            "H.J. Andrews Forest Discovery Trail: An interpretation of place based on curriculum of interpretive learning trail and field trip support, 2016",
            "Air Quality Index (AQI) data from PurpleAir sensor at H.J. Andrews Experimental Forest LTER",
            "Vegetation history classification  for Watersheds 1, 2, and 3, Andrews Experimental Forest, 1959-1990"),
  matches = c(NA, "older-site SS003", "older-site SS005", "older-site SS006", NA,
              "current TP119 (package 4048)"),
  title_source = "https://cn.dataone.org/cn/v2/query/solr/?q=id:*knb-lter-and*%20AND%20formatType:METADATA",
  stringsAsFactors = FALSE)
