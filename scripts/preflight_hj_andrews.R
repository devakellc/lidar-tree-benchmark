#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("hja_preflight_lib.R"))
source(.find("ofo_preflight_lib.R"))   # cloud measures, bounds transform, LAZ format 1

# Preflight of the HJ Andrews Experimental Forest as a benchmark site
# (docs/hj-andrews-preflight-protocol.md). Score-blind: no detector runs, no
# stem is matched or scored, nothing is registered. Public sources only: a
# file behind a registration form, a human verification check or a request is
# recorded with its access route and its contents are not read.
#   catalogue  current and older catalogue indexes, EDI identifiers; the
#              title screen, metadata of kept records (tree tables and
#              Andrews coverage), data files and their access routes.
#   inventory  the reference inventory: the hand reading of every record
#              that passes the screens, the Andrews stands of the permanent
#              plots, the reference gate where a dataset qualifies.
#   lidar      acquisitions over the forest from the Andrews catalogue, the
#              3DEP Entwine index (ept_discovery.R), the USGS work-unit
#              layer, DOGAMI and NOAA Digital Coast; small-box pulls of the
#              public flights over the declared 1 ha box and their density.
#   decision   criteria C1 to C3 per dataset, the decision, the request
#              list and the sources record.
# Everything is written under OUT (default $CLAUDE_JOB_DIR/hja_preflight).
#   Rscript scripts/preflight_hj_andrews.R [STAGES=catalogue,inventory,lidar,decision] \
#     [OUT=<dir>] [REFRESH=FALSE] [REPULL=FALSE] [NETWORK=TRUE]
# REFRESH=TRUE fetches catalogue pages and probes access routes again;
# REPULL=TRUE pulls the point-cloud boxes again instead of measuring the
# stored copies; NETWORK=FALSE stops rather than make any request, so that a
# rerun provably uses saved inputs only. R runs single-threaded, as the
# protocol requires.
Sys.setenv(OMP_NUM_THREADS = "1")
suppressMessages({ library(data.table); library(sf) })
data.table::setDTthreads(1L)
options(lidR.progress = FALSE)
lidR::set_lidr_threads(1L)
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")),
              vapply(args, `[`, "", 1))
arg <- function(k, d) if (is.null(A[[k]]) || !nzchar(A[[k]])) d else A[[k]]
ALL_STAGES <- c("catalogue", "inventory", "lidar", "decision")
STAGES <- strsplit(arg("STAGES", paste(ALL_STAGES, collapse = ",")), ",")[[1]]
if (length(bad <- setdiff(STAGES, ALL_STAGES)))
  stop("unknown stage(s): ", paste(bad, collapse = ", "), "; stages are ",
       paste(ALL_STAGES, collapse = ", "))
OUT <- normalizePath(arg("OUT", file.path(.job_dir(), "hja_preflight")), mustWork = FALSE)
REFRESH <- isTRUE(as.logical(arg("REFRESH", "FALSE")))
REPULL <- isTRUE(as.logical(arg("REPULL", "FALSE")))
NETWORK <- !identical(toupper(arg("NETWORK", "TRUE")), "FALSE")
if (!NETWORK && (REFRESH || REPULL)) stop("NETWORK=FALSE cannot be combined with REFRESH or REPULL")
offline <- function(what) if (!NETWORK) stop("NETWORK=FALSE: a request would be needed for ", what)
if (grepl("/(neon|ofo|paper_runs[^/]*)(/|$)", OUT))
  stop("OUT must not lie under an existing job directory: ", OUT)
D_SRC <- file.path(OUT, "sources"); D_TAB <- file.path(OUT, "tables")
D_CLD <- file.path(OUT, "lidar", "clouds")
for (d in c(D_SRC, D_TAB, D_CLD)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
F_LOG <- file.path(OUT, "sources_log.json")
UA <- "lidar-benchmark-preflight/1.0 (R curl)"
sf::sf_use_s2(FALSE)

CATALOG <- "https://andrewsforest.oregonstate.edu"
LEGACY <- "https://andlter.forestry.oregonstate.edu/data"
EDI_IDS <- "https://portal.edirepository.org/nis/identifierbrowse?scope=knb-lter-and"

now_utc <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
sha256 <- function(f) digest::digest(file = f, algo = "sha256")
put <- function(x, f) { fwrite(x, file.path(D_TAB, f), na = ""); message("wrote ", f, " (",
                                                                         nrow(x), " rows)") }
get_tab <- function(f) fread(file.path(D_TAB, f), na.strings = "", encoding = "UTF-8")

# ---- Fetch log --------------------------------------------------------------
# Every file fetched is kept under OUT/sources with its URL, retrieval time,
# HTTP status, size and SHA-256; a present file is reused unless REFRESH. A
# stored fetch that failed (an error or a status other than 200) is reported
# as failed again on a rerun, not read as a page.

LOG <- if (file.exists(F_LOG)) jsonlite::fromJSON(F_LOG, simplifyVector = FALSE) else list()
log_save <- function() {
  writeLines(jsonlite::toJSON(LOG, auto_unbox = TRUE, pretty = TRUE, null = "null"), F_LOG)
}
fetch <- function(url, rel, delay = 1) {
  dest <- file.path(D_SRC, rel)
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  if (!REFRESH && !is.null(LOG[[rel]])) {
    ok <- identical(as.integer(LOG[[rel]]$status), 200L) && file.exists(dest)
    if (ok || !is.null(LOG[[rel]]$status) || !is.null(LOG[[rel]]$error))
      return(if (ok) dest else NA_character_)
  }
  offline(url)
  h <- curl::new_handle(useragent = UA, timeout = 120, connecttimeout = 30)
  r <- tryCatch(curl::curl_fetch_disk(url, paste0(dest, ".part"), handle = h),
                error = function(e) e)
  Sys.sleep(delay)
  if (inherits(r, "error")) {
    LOG[[rel]] <<- list(path = rel, url = url, retrieved_utc = now_utc(), status = NA,
                        error = conditionMessage(r))
    unlink(paste0(dest, ".part")); log_save(); return(NA_character_)
  }
  file.rename(paste0(dest, ".part"), dest)
  LOG[[rel]] <<- list(path = rel, url = url, retrieved_utc = now_utc(),
                      status = r$status_code, bytes = file.size(dest), sha256 = sha256(dest))
  log_save()
  if (r$status_code != 200L) return(NA_character_)
  dest
}
# A response that is not followed (access routes): status, Location and
# content type. Only the catalogue's own download link is probed, never the
# file address encoded in the registration form's parameter.
probe <- function(url) {
  offline(url)
  h <- curl::new_handle(useragent = UA, followlocation = FALSE, nobody = TRUE, timeout = 60)
  r <- tryCatch(curl::curl_fetch_memory(url, handle = h), error = function(e) e)
  Sys.sleep(1)
  if (inherits(r, "error")) return(list(status = NA_integer_, location = NA_character_,
                                        content_type = NA_character_,
                                        error = conditionMessage(r)))
  hd <- curl::parse_headers_list(r$headers)
  list(status = r$status_code, location = if (is.null(hd$location)) NA_character_ else
    hd$location, content_type = if (is.null(hd[["content-type"]])) NA_character_ else
      hd[["content-type"]], retrieved_utc = now_utc())
}
rl <- function(f) readLines(f, warn = FALSE, encoding = "UTF-8")

# ---- catalogue ----------------------------------------------------------------

# EDI identifiers absent from the current catalogue, titled from the DataONE
# metadata search saved before the declaration (HJA_EDI_TITLES); the EDI
# portal shows titles only after a human verification check.
EDI_TITLES <- as.data.table(HJA_EDI_TITLES)

# Probes of a previous screen, reused unless REFRESH: record -> status and
# Location (and content type and link, where recorded).
previous_probes <- function() {
  f <- file.path(D_TAB, "screen.csv")
  if (REFRESH || !file.exists(f)) return(NULL)
  old <- get_tab("screen.csv")[!is.na(download_probe)]
  if (!nrow(old)) return(NULL)
  st <- suppressWarnings(as.integer(sub("^HTTP ([0-9]+) .*$", "\\1", old$download_probe)))
  loc <- sub("^HTTP [0-9NA]+ -> ", "", old$download_probe)
  data.table(record = old$record, status = st, location = ifelse(loc == "NA", NA, loc),
             content_type = if ("probe_content_type" %in% names(old)) old$probe_content_type else
               NA_character_,
             probe_url = if ("probe_url" %in% names(old)) old$probe_url else NA_character_)
}

stage_catalogue <- function() {
  prev <- previous_probes()
  f <- fetch(paste0(CATALOG, "/data/datacatalog"), "catalogue/index.html")
  idx <- as.data.table(hja_parse_index(rl(f)))
  message(nrow(idx), " current catalogue records")
  fl <- fetch(paste0(LEGACY, "/"), "catalogue/legacy_index.html")
  legacy_codes <- hja_parse_legacy_codes(rl(fl))
  legacy_only <- sort(unique(c(setdiff(legacy_codes, idx$dbcode), "TP001")))
  leg <- rbindlist(lapply(legacy_only, function(code) {
    p <- fetch(sprintf("%s/abstract.aspx?dbcode=%s", LEGACY, code),
               sprintf("catalogue/legacy/%s.html", code))
    l <- hja_html_text(rl(p))
    i <- which(l == code)[1]
    title <- if (!is.na(i)) l[i + 1] else NA_character_
    acc <- sub("^Data access:\\s*", "", grep("^Data access:", l, value = TRUE)[1])
    data.table(dbcode = code, title = title, data_access = acc,
               in_legacy_index = code %in% legacy_codes)
  }))
  fe <- fetch(EDI_IDS, "catalogue/edi_identifiers.html")
  ids <- sort(unique(regmatches(paste(rl(fe), collapse = " "),
                                gregexpr("knb-lter-and\\.[0-9]+", paste(rl(fe), collapse = " ")))[[1]]))
  local_ids <- unique(sub("\\.[0-9]+$", "", idx$package_id))
  edi <- data.table(identifier = ids, in_catalogue = ids %in% local_ids)
  edi <- merge(edi, EDI_TITLES[, .(identifier, title, matches)], by = "identifier",
               all.x = TRUE)
  message(nrow(edi), " EDI identifiers, ", sum(!edi$in_catalogue), " absent from the catalogue")

  # Step 1: title screen.
  scr <- rbind(
    idx[, .(source = "current", record = dbcode, title, abstract, package_id, version,
            last_published, step1 = hja_keyword_hit(paste(title, abstract)))],
    leg[, .(source = "older site", record = dbcode, title, abstract = NA_character_,
            package_id = NA_character_, version = NA_integer_, last_published = NA_character_,
            step1 = hja_keyword_hit(title) | dbcode == "TP001")],
    edi[in_catalogue == FALSE, .(source = "EDI only", record = identifier, title,
                                 abstract = ifelse(is.na(matches), NA_character_,
                                                   paste("title matches", matches)),
                                 package_id = identifier,
                                 version = NA_integer_, last_published = NA_character_,
                                 step1 = ifelse(is.na(title), NA, hja_keyword_hit(title)))])
  message(sum(scr$step1 %in% TRUE), " records pass the title screen")

  # Step 2 and 3: metadata of kept records.
  ents <- list(); files <- list(); attrs <- list()
  scr[, `:=`(step2 = NA, step3 = NA, xmin = NA_real_, ymin = NA_real_, xmax = NA_real_,
             ymax = NA_real_, temporal_from = NA_character_, temporal_to = NA_character_,
             licence = NA_character_, data_route = NA_character_,
             download_probe = NA_character_, probe_content_type = NA_character_,
             probe_url = NA_character_, probe_reused = NA)]
  for (i in which(scr$step1 %in% TRUE & scr$source != "EDI only")) {
    code <- scr$record[i]
    if (scr$source[i] == "current") {
      fm <- fetch(sprintf("%s/data/datacatalog/%s/metadata-document", CATALOG, code),
                  sprintf("catalogue/metadata/%s.md", code))
      fp <- fetch(sprintf("%s/data/datacatalog/%s", CATALOG, code),
                  sprintf("catalogue/pages/%s.html", code))
      a <- if (!is.na(fm)) hja_parse_metadata_md(rl(fm)) else hja_parse_metadata_md(character())
      pg <- if (!is.na(fp)) hja_parse_page(rl(fp)) else list(bounds = NULL)
      if (!is.null(pg$bounds)) scr[i, `:=`(xmin = pg$bounds[["xmin"]], ymin = pg$bounds[["ymin"]],
                                           xmax = pg$bounds[["xmax"]], ymax = pg$bounds[["ymax"]])]
      scr[i, `:=`(temporal_from = pg$temporal[1], temporal_to = pg$temporal[2],
                  licence = pg$licence)]
      if (!is.null(pg$files) && nrow(pg$files))
        files[[code]] <- data.table(record = code, pg$files)
      if (length(pg$downloads)) {
        # The first data link of the record only.
        link <- paste0(CATALOG, pg$downloads[1])
        old <- if (!is.null(prev)) prev[record == code] else NULL
        pr <- if (!is.null(old) && nrow(old) == 1L && !is.na(old$status))
          list(status = old$status, location = old$location, content_type = old$content_type) else
            probe(link)
        scr[i, `:=`(data_route = hja_access_route(pr$status, pr$location, pr$content_type),
                    download_probe = sprintf("HTTP %s -> %s", pr$status,
                                             sub("\\?.*$", "", pr$location)),
                    probe_content_type = pr$content_type,
                    probe_url = sub("\\?.*$", "", link),
                    probe_reused = !is.null(old) && nrow(old) == 1L && !is.na(old$status))]
      } else scr[i, data_route := "no download link"]
    } else {
      le <- hja_parse_legacy_entities(rl(file.path(D_SRC, sprintf("catalogue/legacy/%s.html",
                                                                  code))))
      a <- rbindlist(lapply(seq_len(nrow(le)), function(k) {
        p <- fetch(sprintf("%s/attributes.aspx?dbcode=%s&entnum=%d", LEGACY, code, le$entity[k]),
                   sprintf("catalogue/legacy/%s_entity%02d.html", code, le$entity[k]))
        nm <- if (is.na(p)) character() else hja_parse_legacy_attributes(rl(p))
        if (!length(nm)) return(NULL)
        data.table(entity = le$entity[k], entity_title = le$entity_title[k], attribute = nm,
                   type = NA_character_, unit = NA_character_, description = NA_character_)
      }))
      if (nrow(le)) files[[code]] <- data.table(record = code, entity_title = le$entity_title,
                                                object_name = NA_character_, records = NA_integer_,
                                                bytes = NA_real_, md5 = NA_character_,
                                                online = le$online)
      # Online entities of the older site have data links that were not
      # requested, apart from one (TP001 entity 12, before the declaration),
      # which answered with the catalogue index. Their route is therefore
      # "not tested", not settled; the stop and the decision record it.
      scr[i, data_route := if (!nrow(le)) "no entity list" else
        if (all(!le$online)) "not online" else
          "not tested: older-site data links (one, TP001 entity 12, answered with the catalogue index)"]
    }
    a <- as.data.table(a)
    if (nrow(a)) attrs[[code]] <- data.table(record = code, a)
    fl <- as.data.table(hja_entity_flags(as.data.frame(a)))
    if (nrow(fl)) ents[[code]] <- data.table(record = code, fl)
    scr[i, step2 := nrow(fl) > 0 && any(fl$tree_table)]
  }
  bl <- lapply(seq_len(nrow(scr)), function(i)
    if (is.na(scr$xmin[i])) NULL else c(xmin = scr$xmin[i], ymin = scr$ymin[i],
                                        xmax = scr$xmax[i], ymax = scr$ymax[i]))
  scr[, step3 := ifelse(step2 %in% TRUE, hja_at_andrews(bl, title), NA)]
  scr[, inventory := step1 %in% TRUE & step2 %in% TRUE & step3 %in% TRUE]
  put(scr, "screen.csv")
  put(rbindlist(ents, fill = TRUE), "entities.csv")
  put(rbindlist(files, fill = TRUE), "files.csv")
  put(rbindlist(attrs, fill = TRUE), "attributes.csv")
  message(sum(scr$inventory), " records enter the reference inventory: ",
          paste(scr$record[scr$inventory], collapse = ", "))

  # EDI routes, probed once on the permanent-plot package.
  fetch("https://portal.edirepository.org/nis/mapbrowse?packageid=knb-lter-and.2742.29",
        "catalogue/edi_mapbrowse_knb-lter-and.2742.29.html")
  e1_txt <- paste(rl(file.path(D_SRC, "catalogue/edi_mapbrowse_knb-lter-and.2742.29.html")),
                  collapse = " ")
  api <- c(metadata = "https://pasta.lternet.edu/package/metadata/eml/knb-lter-and/2742/29",
           entity_names = "https://pasta.lternet.edu/package/name/eml/knb-lter-and/2742/29",
           search = paste0("https://pasta.lternet.edu/package/search/eml?defType=edismax&q=*",
                           "&fq=scope:knb-lter-and&fl=packageid,title&rows=10"))
  api_r <- rbindlist(lapply(names(api), function(k) {
    p <- fetch(api[[k]], sprintf("catalogue/edi_api_%s.txt", k))
    lg <- LOG[[sprintf("catalogue/edi_api_%s.txt", k)]]
    data.table(route = paste("EDI API", k), url = api[[k]], status = lg$status,
               note = substr(paste(rl(file.path(D_SRC, sprintf("catalogue/edi_api_%s.txt", k))),
                                   collapse = " "), 1, 200))
  }))
  routes <- rbind(
    data.table(route = "EDI portal package page", url =
                 "https://portal.edirepository.org/nis/mapbrowse?packageid=knb-lter-and.2742.29",
               status = LOG[["catalogue/edi_mapbrowse_knb-lter-and.2742.29.html"]]$status,
               note = if (grepl("Human Verification", e1_txt, fixed = TRUE))
                 "page shows a human verification check (Cloudflare Turnstile)" else
                   "package page served"),
    api_r,
    # Recorded, not probed: the DataONE LTER member node is served by the same
    # EDI system; whether it serves data objects was not tested.
    data.table(route = "DataONE LTER member node", url = "https://cn.dataone.org/cn/v2/",
               status = NA_integer_,
               note = paste("metadata search before the declaration: 449 Andrews records,",
                            "TV010 to revision 28; data objects not tested")))
  put(routes, "edi_routes.csv")
}

# ---- lidar --------------------------------------------------------------------

WESM_LAYER <- "https://index.nationalmap.gov/arcgis/rest/services/3DEPElevationIndex/MapServer/8"
DOGAMI <- "https://gis.dogami.oregon.gov/arcgis/rest/services/lidar/DOGAMI_Lidar_Project_Status/MapServer"
DOGAMI_LAYERS <- c(`0` = "In progress OLC lidar projects", `1` = "Completed OLC lidar projects",
                   `2` = "Other completed lidar projects (non-OLC)",
                   `3` = "Other in progress (non-OLC)")
DAV <- "https://coast.noaa.gov/arcgis/rest/services/DAV/DAV_footprints/MapServer/0"
NOAA_S3 <- "https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com"
EPT_INDEX <- "https://raw.githubusercontent.com/hobuinc/usgs-lidar/master/boundaries/resources.geojson"

# ArcGIS layer query over the forest's bounds; GeoJSON kept under sources.
arcgis <- function(layer, rel, where = "1=1") {
  q <- list(where = where, geometry = paste(HJA_BOUNDS[c("xmin", "ymin", "xmax", "ymax")],
                                            collapse = ","),
            geometryType = "esriGeometryEnvelope", inSR = 4326, outSR = 4326,
            spatialRel = "esriSpatialRelIntersects", outFields = "*", returnGeometry = "true",
            geometryPrecision = 7, f = "geojson")
  url <- paste0(layer, "/query?", paste(names(q), vapply(q, function(v)
    curl::curl_escape(as.character(v)), ""), sep = "=", collapse = "&"))
  p <- fetch(url, rel)
  if (is.na(p)) return(NULL)
  g <- tryCatch(sf::st_read(p, quiet = TRUE), error = function(e) NULL)
  if (is.null(g) || !nrow(g)) NULL else g
}

# Coverage of the box by footprint polygons: covers, partial or none.
cover_class <- function(fp, box_sfc) {
  if (is.null(fp) || !length(fp)) return("none")
  u <- sf::st_union(sf::st_make_valid(sf::st_transform(sf::st_geometry(fp), HJA_EPSG)))
  if (isTRUE(sf::st_covers(u, box_sfc, sparse = FALSE)[1, 1])) "covers" else
    if (isTRUE(sf::st_intersects(u, box_sfc, sparse = FALSE)[1, 1])) "partial" else "none"
}
ms_date <- function(v) ifelse(is.na(v), NA_character_,
  format(as.POSIXct(as.numeric(v) / 1000, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d"))

run_pdal <- function(pipe, json, log) {
  writeLines(jsonlite::toJSON(pipe, auto_unbox = TRUE, pretty = TRUE, digits = NA), json)
  out <- pipe[[length(pipe)]]$filename
  unlink(out)
  rc <- suppressWarnings(system2("pdal", c("pipeline", shQuote(json)), stdout = log,
                                 stderr = log, timeout = 1800))
  identical(as.integer(rc), 0L) && file.exists(out)
}
# Spatial reference of a remote cloud from its header (pdal info --metadata).
cloud_srs <- function(url, log) {
  offline(url)
  js <- suppressWarnings(system2("pdal", c("info", "--metadata", shQuote(url)), stdout = TRUE,
                                 stderr = log, timeout = 600))
  m <- tryCatch(jsonlite::fromJSON(paste(js, collapse = "\n"), simplifyVector = FALSE),
                error = function(e) NULL)
  wkt <- m$metadata$srs$compoundwkt %||% m$metadata$srs$wkt %||% m$metadata$comp_spatialreference
  list(wkt = wkt, point_format = m$metadata$dataformat_id, gps_encoding = m$metadata$global_encoding)
}
`%||%` <- function(a, b) if (is.null(a) || (is.character(a) && !nzchar(a[1]))) b else a

LAS_COLS <- c("X", "Y", "Z", "gpstime", "Intensity", "ReturnNumber", "NumberOfReturns",
              "Classification", "Withheld_flag")

# Pull one source cloud over the box (plus a 30 m margin), store it as LAZ in
# point format 1 checked on nine fields (or, past seven returns, as the pulled
# format 6 LAS) and return the table of points with the pull record.
pull_box <- function(key, reader, url, srs_wkt, box) {
  crop <- box + c(-30, -30, 30, 30)
  bounds <- ofo_bounds_in_srs(crop, HJA_EPSG, sf::st_crs(srs_wkt))
  base <- file.path(D_CLD, key)
  las <- paste0(base, ".part.las"); laz <- paste0(base, ".laz"); lg <- paste0(base, ".log")
  rec <- list(key = key, reader = reader, url = url, retrieved_utc = now_utc())
  ok <- run_pdal(hja_pdal_box_pipeline(reader, url, bounds, HJA_EPSG, crop, las),
                 paste0(base, ".pipeline.json"), lg)
  if (!ok) return(list(rec = c(rec, status = "failed",
                               msg = paste(tail(readLines(lg, warn = FALSE), 3), collapse = " | ")),
                       D = NULL))
  D <- data.table::as.data.table(rlas::read.las(las, select = "xyztircnw"))
  if (any(D$Classification %in% c(7L, 18L))) stop("classes 7/18 not dropped: ", key)
  gps_std <- nrow(D) > 0 && all(D$gpstime >= 1e6)
  # Point format 1 holds return numbers up to 7 and classes up to 31. A
  # cloud beyond that is kept as the uncompressed format 6 LAS it was pulled
  # as (protocol amendment 1); compression, not format 6, corrupted GPS times.
  fits_pf1 <- !nrow(D) || (max(D$ReturnNumber, D$NumberOfReturns) <= 7L &&
                             max(D$Classification) <= 31L)
  if (fits_pf1) {
    ok <- run_pdal(ofo_pdal_laz_pipeline(las, laz, crop, gps_std), paste0(base, ".laz.json"), lg)
    Z <- if (ok) data.table::as.data.table(rlas::read.las(laz, select = "xyztircnw")) else NULL
    same <- !is.null(Z) && nrow(Z) == nrow(D) &&
      all(vapply(LAS_COLS, function(k) isTRUE(all.equal(D[[k]], Z[[k]], tolerance = 0)), TRUE))
    if (!same) stop("LAZ differs from the pulled LAS: ", key)
    unlink(las)
    stored <- laz
  } else {
    unlink(laz)
    stored <- paste0(base, ".las")
    file.rename(las, stored)
  }
  rec <- c(rec, status = if (nrow(D)) "ok" else "empty", n_points_pulled = nrow(D),
           max_return_number = if (nrow(D)) max(D$ReturnNumber, D$NumberOfReturns) else NA,
           stored = sub(paste0("^", OUT, "/"), "", stored),
           stored_point_format = if (fits_pf1) 1L else 6L,
           stored_compressed = fits_pf1, stored_sha256 = sha256(stored),
           gps_time = if (gps_std) "adjusted standard" else "week or mixed")
  list(rec = rec, D = D)
}

# Density of the kept returns inside the box (protocol "Density measurement").
# The withheld share is withheld returns over all returns in the box after
# classes 7 and 18 were dropped (kept plus withheld). For clouds in GPS week
# time the weekdays and GPS time of day of the box's returns are reported.
measure_box <- function(D, box) {
  bs <- hja_box_sfc(box)
  m <- ofo_measure_cloud(D, bs, HJA_BOX_SIDE^2, NA_integer_)
  wh <- if (is.null(D$Withheld_flag)) rep(FALSE, nrow(D)) else D$Withheld_flag %in% TRUE
  keep <- ofo_keep_returns(D$Classification, wh)
  cv <- ofo_coverage_share(D$X[keep], D$Y[keep], bs, cell = 5, buffer = 0)
  inn_all <- ofo_points_in(D$X, D$Y, bs)
  inn <- inn_all & keep
  week <- nrow(D) > 0 && any(D$gpstime < 1e6)
  t <- D$gpstime[inn]
  # GPS time of day: week seconds as stored, adjusted standard time plus 1e9 s.
  hours <- ((t + if (week) 0 else 1e9) %% 86400) / 3600
  data.table(n_returns_box = m$n_points_polygon, n_first_box = m$n_first_polygon,
             n_withheld_box = m$n_withheld_polygon,
             withheld_share = round(m$n_withheld_polygon / max(1, sum(inn_all)), 4),
             all_returns_per_m2 = round(m$dens_all, 2),
             first_returns_per_m2 = round(m$dens_first, 2),
             ground_share = round(mean(D$Classification[inn] == 2L), 3),
             canopy_share_10m = box_canopy_share(D[keep], box),
             box_cells = cv$n_cells, box_cells_hit = cv$n_covered,
             box_coverage = round(cv$share, 4), flown_from = m$flown_from, flown_to = m$flown_to,
             flight_days = m$flight_days, flight_year = m$flight_year,
             gps_time = if (week) "week" else "adjusted standard",
             gps_weekdays = if (week) paste(unique(hja_gps_weekday(t)), collapse = ";") else
               NA_character_,
             gps_hours = if (length(t)) sprintf("%.2f-%.2f", min(hours), max(hours)) else
               NA_character_,
             density_measured = !is.na(cv$share) && cv$share >= HJA_COVER_MIN - 1e-9)
}

# Share of the box's 5 m cells whose highest kept return stands more than
# 10 m above a TIN of the ground returns (lidR, single-threaded). Describes the
# box; no rule uses it.
box_canopy_share <- function(K, box) {
  if (!nrow(K) || !any(K$Classification == 2L)) return(NA_real_)
  las <- suppressMessages(suppressWarnings(lidR::LAS(as.data.frame(K[, .(X, Y, Z,
    Classification)]), crs = sf::st_crs(HJA_EPSG))))
  las <- suppressMessages(suppressWarnings(lidR::normalize_height(las, lidR::tin())))
  H <- data.table::as.data.table(las@data)[X >= box[["xmin"]] & X < box[["xmax"]] &
                                           Y >= box[["ymin"]] & Y < box[["ymax"]]]
  H[, `:=`(i = floor((X - box[["xmin"]]) / 5), j = floor((Y - box[["ymin"]]) / 5))]
  g <- H[, .(h = max(Z)), by = .(i, j)]
  round(sum(g$h > 10) / (HJA_BOX_SIDE / 5)^2, 3)
}

# A stored copy of an earlier pull, read again instead of pulling, when its
# record says it was stored and its SHA-256 still matches.
stored_copy <- function(key, prev) {
  r <- prev[[key]]
  if (REPULL || is.null(r) || !identical(r$status, "ok") || is.null(r$stored)) return(NULL)
  f <- file.path(OUT, r$stored)
  if (!file.exists(f) || !identical(sha256(f), r$stored_sha256)) return(NULL)
  r$reused_utc <- now_utc()
  list(rec = r, D = data.table::as.data.table(rlas::read.las(f, select = "xyztircnw")))
}

stage_lidar <- function() {
  box <- hja_box_utm()
  box_sfc <- hja_box_sfc(box)
  put(data.table(what = "density box", epsg = HJA_EPSG, xmin = box[["xmin"]],
                 ymin = box[["ymin"]], xmax = box[["xmax"]], ymax = box[["ymax"]],
                 centre_lon = HJA_PRIMET[["lon"]], centre_lat = HJA_PRIMET[["lat"]],
                 side_m = HJA_BOX_SIDE), "density_box.csv")
  rows <- list()

  # 3DEP Entwine index, read with the discovery helper: the box as one site
  # point, then every resource over the forest's bounds.
  idx <- fetch(EPT_INDEX, "lidar/resources.geojson")
  ed <- new.env()                       # ept_discovery.R removes its own `bs`
  sys.source(.find("ept_discovery.R"), envir = ed)
  dj <- file.path(OUT, "ept_discovery")
  dir.create(file.path(dj, "neon", "HJA"), recursive = TRUE, showWarnings = FALSE)
  ctr <- c(mean(box[c("xmin", "xmax")]), mean(box[c("ymin", "ymax")]))
  write.csv(data.frame(plotID = "HJA_BOX", easting = ctr[1], northing = ctr[2], utmZone = "10N"),
            file.path(dj, "neon", "HJA", "plot_centroids.csv"), row.names = FALSE)
  invisible(utils::capture.output(disc <- ed$discover_ept("HJA", dj, index_local = idx,
                                                          site_epsg = HJA_EPSG)))
  ept <- sf::st_make_valid(sf::st_read(idx, quiet = TRUE))
  hja_poly <- sf::st_as_sfc(sf::st_bbox(HJA_BOUNDS, crs = 4326))
  over <- ept[lengths(sf::st_intersects(ept, hja_poly)) > 0, ]
  for (i in seq_len(nrow(over))) {
    rows[[length(rows) + 1]] <- data.table(
      source = "3DEP Entwine index", record = over$name[i], dates = NA_character_,
      sensor = NA_character_, crs = NA_character_, vertical_datum = NA_character_,
      stated_density = NA_character_, quality_level = NA_character_,
      access_route = sprintf("public point cloud (Entwine resource %s)", over$url[i]),
      public_cloud = TRUE, box_cover = cover_class(over[i, ], box_sfc),
      in_discovery_helper = over$name[i] %in% disc$HJA$name, metadata = over$url[i])
  }

  # USGS work units.
  w <- arcgis(WESM_LAYER, "lidar/wesm_workunits.geojson")
  for (i in seq_len(if (is.null(w)) 0 else nrow(w))) {
    a <- sf::st_drop_geometry(w)[i, , drop = FALSE]
    rows[[length(rows) + 1]] <- data.table(
      source = "USGS work-unit layer", record = a$workunit,
      dates = paste(ms_date(a$collect_start), ms_date(a$collect_end), sep = " to "),
      sensor = NA_character_, crs = sprintf("EPSG:%s", a$horiz_crs),
      vertical_datum = sprintf("EPSG:%s", a$vert_crs), stated_density = NA_character_,
      quality_level = a$ql, access_route = sprintf("USGS LPC (%s: %s) %s", a$lpc_category,
                                                   a$lpc_reason, a$lpc_link),
      public_cloud = TRUE, box_cover = cover_class(w[i, ], box_sfc), in_discovery_helper = NA,
      metadata = a$metadata_link)
  }

  # DOGAMI project areas.
  for (k in names(DOGAMI_LAYERS)) {
    g <- arcgis(paste0(DOGAMI, "/", k), sprintf("lidar/dogami_layer%s.geojson", k))
    for (i in seq_len(if (is.null(g)) 0 else nrow(g))) {
      a <- sf::st_drop_geometry(g)[i, , drop = FALSE]
      v <- function(n) if (n %in% names(a)) as.character(a[[n]]) else NA_character_
      rows[[length(rows) + 1]] <- data.table(
        source = paste("DOGAMI", DOGAMI_LAYERS[[k]]), record = v("Project"),
        dates = v("ACQ_DATES") %||% v("Aqc_Date"), sensor = v("Sensor"),
        crs = paste(v("Projection"), v("Horz_Datum"), sep = "; "),
        vertical_datum = paste(v("Vert_Datum"), v("Vert_Units"), sep = ", "),
        stated_density = v("Pulse_Dens"), quality_level = NA_character_,
        access_route = "DOGAMI project record; point clouds are not served by the DOGAMI viewer",
        public_cloud = FALSE, box_cover = cover_class(g[i, ], box_sfc), in_discovery_helper = NA,
        metadata = v("Report"))
    }
  }

  # NOAA Digital Coast, its tile indexes and InPort records.
  dav <- arcgis(DAV, "lidar/noaa_dav.geojson", where = "data_type='Lidar'")
  noaa_tiles <- list()
  pf <- file.path(D_TAB, "pulls.json")
  prev_pulls <- if (file.exists(pf)) {
    pl <- jsonlite::fromJSON(pf, simplifyVector = FALSE)
    stats::setNames(pl, vapply(pl, function(r) r$key, ""))
  } else list()
  for (i in seq_len(if (is.null(dav)) 0 else nrow(dav))) {
    a <- sf::st_drop_geometry(dav)[i, , drop = FALSE]
    lst <- fetch(sprintf("%s?list-type=2&prefix=laz/geoid18/%s/tileindex", NOAA_S3, a$id),
                 sprintf("lidar/noaa_%s_tileindex_listing.xml", a$id))
    keys <- if (is.na(lst)) character() else
      regmatches(paste(rl(lst), collapse = ""),
                 gregexpr("laz/geoid18/[0-9]+/tileindex[^<]*\\.gpkg", paste(rl(lst), collapse = "")))[[1]]
    # The tiles of the dataset's index that intersect the box, kept in a
    # cache (file, coordinate system, address, coverage of the box) so that a
    # rerun reads no index again.
    tiles <- NULL
    cache <- file.path(D_SRC, sprintf("lidar/noaa_%s_tiles_box.csv", a$id))
    if (length(keys) && !REFRESH && file.exists(cache)) {
      tiles <- fread(cache, colClasses = "character")
    } else if (length(keys) && NETWORK) {
      dsn <- paste0("/vsicurl/", NOAA_S3, "/", keys[1])
      g <- tryCatch({
        lay <- sf::st_layers(dsn)
        filt <- sf::st_as_text(sf::st_transform(box_sfc, lay$crs[[1]])[[1]])
        sf::st_read(dsn, layer = lay$name[1], quiet = TRUE, wkt_filter = filt)
      }, error = function(e) NULL)
      LOG[[sprintf("lidar/noaa_%s_tileindex (window read)", a$id)]] <<- list(
        path = NA, url = paste0(NOAA_S3, "/", keys[1]), retrieved_utc = now_utc(),
        method = "GDAL vsicurl window read of the box", n_tiles = if (is.null(g)) NA else nrow(g))
      log_save()
      if (!is.null(g)) {
        tiles <- data.table(filename = g$filename, srs = g$srs, url = g$url,
                            box_cover = if (nrow(g)) cover_class(g, box_sfc) else "none",
                            origin = "window read of the tile index")
        fwrite(tiles, cache)
      }
    } else if (length(keys)) {
      # NETWORK=FALSE and no cache: rebuild the cache from the records of the
      # run that read the index (its pull records and its coverage class).
      lg <- LOG[[sprintf("lidar/noaa_%s_tileindex (window read)", a$id)]]
      if (is.null(lg) || is.null(lg$n_tiles)) offline(paste("the tile index of", a$id))
      pr <- Filter(function(r) startsWith(r$key, sprintf("noaa_%s_", a$id)), prev_pulls)
      if (length(pr) != lg$n_tiles) offline(paste("the tile index of", a$id))
      old <- if (file.exists(file.path(D_TAB, "lidar_sources.csv")))
        get_tab("lidar_sources.csv")[grepl(sprintf("(DAV id %s)", a$id), record, fixed = TRUE)] else
          data.table(box_cover = character())
      tiles <- data.table(
        filename = vapply(pr, function(r) paste0(sub(sprintf("^noaa_%s_", a$id), "", r$key),
                                                  ".copc.laz"), ""),
        srs = vapply(pr, function(r) sub(" \\(tile index\\)$", "", r$source_crs %||% NA_character_),
                     ""),
        url = vapply(pr, function(r) r$url, ""),
        box_cover = if (length(pr)) old$box_cover[1] else character(),
        origin = rep("rebuilt offline from the earlier run's pull records", length(pr)))
      fwrite(tiles, cache)
    }
    ip <- if (!is.na(a$metadata) && grepl("/item/[0-9]+", a$metadata))
      fetch(sprintf("https://www.fisheries.noaa.gov/inport/item/%s/inport-xml",
                    sub("^.*/item/([0-9]+).*$", "\\1", a$metadata)),
            sprintf("lidar/noaa_inport_%s.xml", a$id)) else NA
    dens <- NA_character_; dts <- NA_character_; acc <- NA_character_
    if (!is.na(ip)) {
      x <- paste(rl(ip), collapse = " ")
      tag <- function(t) { m <- regmatches(x, regexpr(sprintf("<%s>[^<]*", t), x))
        if (length(m)) trimws(sub(sprintf("<%s>", t), "", m)) else NA_character_ }
      pat <- paste0("[^.<>]{0,80}[0-9.]+ ?(pulses|points|pts)[ /]*(per )?(square )?",
                    "(m|meter|metre)[^.<>]{0,40}")
      d <- unique(trimws(regmatches(x, gregexpr(pat, x, perl = TRUE))[[1]]))
      dens <- paste(head(d, 2), collapse = " | ")
      dts <- paste(tag("start-date-time"), tag("end-date-time"), sep = " to ")
      acc <- tag("data-access-constraints")
    }
    if (!is.null(tiles) && nrow(tiles)) noaa_tiles[[as.character(a$id)]] <- tiles
    rows[[length(rows) + 1]] <- data.table(
      source = "NOAA Digital Coast", record = sprintf("%s (DAV id %s)", a$title, a$id),
      dates = dts, sensor = NA_character_, crs = NA_character_, vertical_datum = NA_character_,
      stated_density = dens, quality_level = NA_character_,
      access_route = if (length(keys)) sprintf("public point cloud: %s/laz/geoid18/%s/ (COPC tiles); access constraints: %s",
                                               NOAA_S3, a$id, acc) else
        sprintf("no holdings under %s/laz/geoid18/%s/", NOAA_S3, a$id),
      public_cloud = length(keys) > 0,
      box_cover = if (!is.null(tiles)) (if (nrow(tiles)) tiles$box_cover[1] else "none") else
        cover_class(dav[i, ], box_sfc),
      in_discovery_helper = NA, metadata = a$metadata)
  }
  inv <- rbindlist(rows, fill = TRUE)
  put(inv, "lidar_sources.csv")

  # Pulls of every public flight over the box, or their stored copies.
  # NOT IMPLEMENTED: density on plot footprints, the protocol's branch for a
  # qualifying dataset; no dataset qualified, so only the 1 ha box is measured.
  dens <- list(); recs <- list()
  prev <- prev_pulls
  ept_box <- over[lengths(sf::st_intersects(sf::st_transform(over, HJA_EPSG), box_sfc)) > 0, ]
  for (i in seq_len(nrow(ept_box))) {
    key <- paste0("ept_", ept_box$name[i])
    ej <- fetch(ept_box$url[i], sprintf("lidar/ept_%s.json", ept_box$name[i]))
    e <- jsonlite::fromJSON(ej, simplifyVector = FALSE)
    srs <- e$srs$wkt %||% sprintf("EPSG:%s", e$srs$horizontal)
    p <- stored_copy(key, prev)
    if (is.null(p)) p <- pull_box(key, "readers.ept", ept_box$url[i], srs, box)
    wu <- if (!is.null(w)) w[w$workunit == ept_box$name[i], ] else NULL
    p$rec$source_crs <- sprintf("Entwine copy in EPSG:%s; delivered in %s", e$srs$horizontal,
                                if (!is.null(wu) && nrow(wu))
                                  sprintf("EPSG:%s with vertical EPSG:%s", wu$horiz_crs[1],
                                          wu$vert_crs[1]) else "a system not recorded")
    recs[[key]] <- p$rec
    if (!is.null(p$D) && nrow(p$D)) dens[[key]] <- data.table(flight = key, source = "3DEP Entwine",
                                                              measure_box(p$D, box))
  }
  for (id in names(noaa_tiles)) {
    tl <- noaa_tiles[[id]]
    parts <- list()
    for (j in seq_len(nrow(tl))) {
      key <- sprintf("noaa_%s_%s", id, sub("\\.copc\\.laz$", "", tl$filename[j]))
      p <- stored_copy(key, prev)
      if (is.null(p)) {
        s <- cloud_srs(tl$url[j], file.path(D_CLD, paste0(key, ".info.log")))
        if (is.null(s$wkt)) { recs[[key]] <- list(key = key, status = "no srs"); next }
        p <- pull_box(key, "readers.copc", tl$url[j], s$wkt, box)
        p$rec <- c(p$rec, source_point_format = s$point_format,
                   source_global_encoding = s$gps_encoding)
      }
      p$rec$source_crs <- sprintf("%s (tile index)", tl$srs[j])
      recs[[key]] <- p$rec
      if (!is.null(p$D)) parts[[key]] <- p$D
    }
    D <- rbindlist(parts, fill = TRUE)
    if (nrow(D)) dens[[id]] <- data.table(flight = sprintf("noaa_%s", id),
                                          source = "NOAA Digital Coast",
                                          tiles = paste(tl$filename, collapse = ";"),
                                          measure_box(D, box))
  }
  dn <- rbindlist(dens, fill = TRUE)
  # Candidate flight dates of week-time clouds: the days of the acquisition
  # window that fall on the weekdays of the box's returns.
  fd <- as.data.table(HJA_FLIGHT_DATES)
  dn[, candidate_dates := vapply(seq_len(.N), function(k) {
    r <- fd[flight == dn$flight[k]]
    if (!nrow(r) || is.na(dn$gps_weekdays[k])) return(NA_character_)
    d <- hja_week_dates(strsplit(dn$gps_weekdays[k], ";")[[1]], r$first_date, r$last_date)
    if (length(d) <= 6) paste(format(d), collapse = ";") else
      sprintf("%d dates (%s, %s to %s)", length(d), dn$gps_weekdays[k], r$first_date,
              r$last_date)
  }, "")]
  put(dn, "density.csv")
  writeLines(jsonlite::toJSON(unname(recs), auto_unbox = TRUE, pretty = TRUE, null = "null"),
             file.path(D_TAB, "pulls.json"))
}


# ---- inventory ------------------------------------------------------------------

# HJA_READINGS (hand readings of every record in the inventory), HJA_REQUEST
# (what a data request would ask for) and HJA_FACTS (catalogue facts with
# their addresses) are declared in hja_preflight_lib.R.
READINGS <- as.data.table(HJA_READINGS)
REQUEST <- as.data.table(HJA_REQUEST)
FACTS <- as.data.table(HJA_FACTS)

stage_inventory <- function() {
  scr <- get_tab("screen.csv")
  inv <- scr[inventory == TRUE]
  R <- copy(READINGS)
  miss <- setdiff(inv$record, R$dataset)
  if (length(miss)) stop("records in the inventory without a hand reading: ",
                         paste(miss, collapse = ", "))
  extra <- setdiff(R$dataset, inv$record)
  R[, screen := ifelse(dataset %in% inv$record, "passes steps 1 to 3",
                       ifelse(dataset %in% extra, "added by name", NA_character_))]
  R <- merge(R, scr[, .(dataset = record, version, package_id, last_published, temporal_from,
                        temporal_to, licence_page = licence, data_route, download_probe)],
             by = "dataset", all.x = TRUE)
  # Public or not is derived from the probed route; links never probed are
  # recorded as "not tested", not as settled.
  R[, tables_public := hja_tables_public(data_route)]
  R[, c1 := hja_c1(field_surveyed, position_class, accuracy_m)]
  put(R, "reference_inventory.csv")

  # Stands of the permanent-plot network at the Andrews Forest (TV010
  # sampling units inside the boundary's bounds).
  tv <- hja_html_text(rl(file.path(D_SRC, "catalogue/pages/TV010.html")))
  su <- as.data.table(hja_parse_sampling_units(tv))
  su[, at_andrews := west <= HJA_BOUNDS[["xmax"]] & east >= HJA_BOUNDS[["xmin"]] &
                     south <= HJA_BOUNDS[["ymax"]] & north >= HJA_BOUNDS[["ymin"]]]
  su[, stand := ifelse(grepl("^(High Elevation )?Reference (Stand|Watershed) [A-Z0-9]+,", unit),
                       sub("^(High Elevation )?Reference (Stand|Watershed) ([A-Z0-9]+),.*$",
                           "\\3", unit), NA_character_)]
  su[, extent := ifelse(west == east & north == south, "point", "box")]
  put(su, "tv010_sampling_units.csv")

  # NOT EXERCISED: the gate is counted only on public tables, and none of the
  # datasets read here has one. A public table, or a route that cannot be
  # judged, stops the study here (and again in the decision stage).
  msg <- hja_route_problems(R$dataset, R$data_route, R$c1)
  if (length(msg)) stop(paste(msg, collapse = "; "))
}

# ---- decision -----------------------------------------------------------------

# Census years per TV010 stand at the forest: within HJA_MAX_GAP years of a
# measured public flight whose footprint holds the stand's centre (the centre
# of its catalogue box, or its point). Footprints: NOAA Digital Coast (DAV)
# for the NOAA copies, the Entwine resource for 3DEP. A footprint is not a
# coverage test; the windows are a request aid, not a criterion result.
stand_windows <- function(measured) {
  su <- get_tab("tv010_sampling_units.csv")[at_andrews == TRUE & !is.na(stand)]
  pts <- sf::st_as_sf(su[, .(stand, unit, lon = (west + east) / 2, lat = (north + south) / 2)],
                      coords = c("lon", "lat"), crs = 4326, remove = FALSE)
  dav <- sf::st_read(file.path(D_SRC, "lidar/noaa_dav.geojson"), quiet = TRUE)
  ept <- sf::st_read(file.path(D_SRC, "lidar/resources.geojson"), quiet = TRUE)
  fp <- lapply(seq_len(nrow(measured)), function(k) {
    f <- measured$flight[k]
    g <- if (startsWith(f, "noaa_")) dav[as.character(dav$id) == sub("^noaa_", "", f), ] else
      ept[ept$name == sub("^ept_", "", f), ]
    sf::st_make_valid(sf::st_geometry(g))
  })
  cov <- sapply(fp, function(g) lengths(sf::st_intersects(pts, g)) > 0)
  if (is.null(dim(cov))) cov <- matrix(cov, nrow = nrow(pts))
  out <- su[, .(stand, unit, lon = (west + east) / 2, lat = (north + south) / 2, alt_min, alt_max)]
  out[, flights := vapply(seq_len(.N), function(i) paste(measured$flight[cov[i, ]], collapse = ";"), "")]
  out[, flight_years := vapply(seq_len(.N), function(i) {
    m <- measured[cov[i, ]]
    hja_year_ranges(hja_flight_years(m$flight_year, m$first_year, m$last_year))
  }, "")]
  out[, census_years := vapply(seq_len(.N), function(i) {
    m <- measured[cov[i, ]]
    hja_year_ranges(hja_census_years(hja_flight_years(m$flight_year, m$first_year, m$last_year)))
  }, "")]
  out[order(stand)]
}

stage_decision <- function() {
  R <- get_tab("reference_inventory.csv")
  # The inventory stage stops on these too; repeated here so that a decision
  # run after a stopped or edited inventory never reads "hold" silently.
  msg <- hja_route_problems(R$dataset, R$data_route, R$c1)
  if (length(msg)) stop(paste(msg, collapse = "; "))
  dens <- if (file.exists(file.path(D_TAB, "density.csv"))) get_tab("density.csv") else
    data.table(flight = character(), density_measured = logical(), flight_year = integer())
  measured <- dens[density_measured == TRUE]
  fd <- as.data.table(HJA_FLIGHT_DATES)
  measured <- merge(measured, fd[, .(flight, first_year, last_year)], by = "flight", all.x = TRUE)
  years <- hja_flight_years(measured$flight_year, measured$first_year, measured$last_year)
  # NOT EXERCISED: C2 and C3 are evaluated only on public tables (the gate,
  # the nearest census, hja_c2, hja_c3). No table was public, so both are NA:
  # not met under the protocol's rule for files that are not public, and not
  # evaluated. The decision function counts NA as not met.
  period <- ifelse(is.na(R$temporal_from), "on the older-site page",
                   sprintf("%s to %s", R$temporal_from, R$temporal_to))
  crit <- R[, .(dataset, position_class, accuracy_m, tables_public, c1, c1_reading = c1_note,
                c2 = NA,
                c2_reading = ifelse(field_reference %in% FALSE,
                                    "not met (not evaluated: not a field reference)",
                                    ifelse(startsWith(data_route, "not tested"),
                                           sprintf("not met (not evaluated: %s)", data_route),
                                           sprintf("not met (not evaluated: tree tables not public, %s)",
                                                   data_route))),
                c3 = NA,
                c3_reading = ifelse(field_reference %in% FALSE,
                                    "not met (not evaluated: not a field reference)",
                                    sprintf(paste("not met (not evaluated: census years are in",
                                                  "tables that are not public; record period %s)"),
                                            period)))]
  d <- hja_decide(as.data.frame(crit))
  put(crit, "criteria.csv")
  put(data.table(decision = d$decision, datasets_go = paste(d$datasets_go, collapse = ";"),
                 measured_public_flight_years = paste(years, collapse = ";"),
                 decided_utc = now_utc()), "decision.csv")

  sw <- stand_windows(measured)
  put(sw, "stand_census_windows.csv")
  all_cover <- measured[vapply(seq_len(nrow(measured)), function(k)
    all(grepl(measured$flight[k], sw$flights, fixed = TRUE)), TRUE)]
  common <- hja_year_ranges(hja_census_years(hja_flight_years(
    all_cover$flight_year, all_cover$first_year, all_cover$last_year)))
  by_win <- sw[, .(stands = paste(stand, collapse = ", "), n = .N), by = census_years]
  stand_text <- paste(vapply(seq_len(nrow(by_win)), function(k)
    sprintf("%s for %d stand%s%s", by_win$census_years[k], by_win$n[k],
            if (by_win$n[k] == 1) "" else "s",
            if (by_win$n[k] <= 8) sprintf(" (%s)", by_win$stands[k]) else ""), ""),
    collapse = "; ")
  rq <- as.data.table(REQUEST)
  rq[, census_years := vapply(window, function(w) switch(w,
    stands = paste0("Per stand: ", stand_text),
    watersheds = sprintf(paste("%s if covered like the stands by the flights that cover all 39",
                               "stand centres; the watershed plots were not checked against",
                               "the footprints"), common),
    dynamics = sprintf(paste("A census within %d years of a public flight covering the plot;",
                             "%s under the flights that cover all 39 stand centres"),
                       HJA_MAX_GAP, common),
    none = "-"), "")]
  rq[, window := NULL]
  put(rq, "request_list.csv")
  writeLines(hja_md_table(as.data.frame(rq[, .(Dataset = dataset, Item = item,
                                               `Ask for` = ask_for, Plots = plots,
                                               Route = route, `Census years` = census_years)])),
             file.path(D_TAB, "request_list.md"))
  message("wrote request_list.md")
  message("decision: ", d$decision)
  write_sources()
}

# ---- sources record -----------------------------------------------------------

# Files fetched before the protocol was committed (HJA_PREDECLARATION), with
# size, SHA-256 and file modification time; searches not saved have no file.
predeclaration <- function() {
  P <- as.data.frame(HJA_PREDECLARATION)
  lapply(seq_len(nrow(P)), function(i) {
    f <- if (is.na(P$path[i])) NA_character_ else file.path(OUT, P$path[i])
    if (is.na(f)) return(list(path = NULL, url = P$url[i], saved = FALSE))
    if (!file.exists(f)) return(list(path = P$path[i], url = P$url[i], saved = FALSE,
                                     note = "file missing"))
    list(path = P$path[i], url = P$url[i], saved = TRUE, bytes = file.size(f),
         sha256 = sha256(f),
         modified_utc = format(file.mtime(f), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
  })
}

write_sources <- function() {
  files <- Filter(function(e) !is.null(e$sha256) || !is.null(e$method) ||
                    !is.null(e$error), LOG)
  pulls <- if (file.exists(file.path(D_TAB, "pulls.json")))
    jsonlite::fromJSON(file.path(D_TAB, "pulls.json"), simplifyVector = FALSE) else list()
  facts <- lapply(seq_len(nrow(FACTS)), function(i) as.list(FACTS[i]))
  # Record version and licence of catalogue files, from the screen.
  scr <- if (file.exists(file.path(D_TAB, "screen.csv"))) get_tab("screen.csv") else NULL
  files <- lapply(files, function(e) {
    code <- sub("^catalogue/(metadata|pages)/([A-Z]{2}[0-9]{3})\\.(md|html)$", "\\2",
                if (is.null(e$path)) "" else e$path)
    if (!is.null(scr) && code %in% scr$record) {
      r <- scr[record == code][1]
      e$record_version <- r$version; e$package_id <- r$package_id
      e$record_licence <- r$licence
    }
    e
  })
  terms <- list(
    andrews_catalogue = paste("Public catalogue pages and metadata documents. Each record's data",
                              "carry the licence on its page (CC BY 4.0, or 'N/A'); every data",
                              "table is downloaded through a registration form, not used here."),
    andrews_older_site = "Public pages; no licence is stated on them.",
    edi = paste("Package pages behind a human verification check; the PASTA interface refused",
                "public calls (HTTP 403)."),
    usgs_3dep = paste("No access constraint was met. The repository README states that USGS",
                      "3DEP point clouds are public domain; not re-checked here."),
    noaa_digital_coast = paste("InPort records of the pulled datasets: data access constraints",
                               "'None'; use constraints warn that 'temporal changes may have",
                               "occurred' and against 'critical applications'; no licence is named."),
    map_services = paste("USGS work-unit layer, DOGAMI project layers and NOAA footprints are",
                         "public map services; their terms were not checked."))
  doc <- list(
    schema_version = 1L,
    study = "HJ Andrews Experimental Forest: preflight",
    scope = paste("Score-blind: catalogue pages, metadata, access routes, public LiDAR",
                  "footprints and small-box pulls of public point clouds. No detector was",
                  "run, no stem was matched or scored, no stem table was downloaded."),
    protocol = "docs/hj-andrews-preflight-protocol.md",
    client = UA,
    written_utc = now_utc(),
    files = unname(lapply(files, function(e) e[c(intersect(c("path", "url", "retrieved_utc",
                                                               "status", "bytes", "sha256",
                                                               "record_version", "package_id",
                                                               "record_licence", "method",
                                                               "n_tiles", "error"),
                                                             names(e)))])),
    access_terms = terms,
    point_cloud_pulls = pulls,
    catalogue_facts = facts,
    read_before_declaration = predeclaration())
  f <- file.path(OUT, "hj-andrews-preflight-sources.json")
  writeLines(jsonlite::toJSON(doc, auto_unbox = TRUE, pretty = TRUE, null = "null",
                              na = "null", digits = NA), f)
  message("wrote ", f)
}

# ---- run ----------------------------------------------------------------------

cat(sprintf("== run %s stages=%s refresh=%s repull=%s\n", now_utc(), paste(STAGES, collapse = ","),
            REFRESH, REPULL), file = file.path(OUT, "run_history.log"), append = TRUE)
for (s in ALL_STAGES) if (s %in% STAGES) {
  message("== stage ", s)
  get(paste0("stage_", s))()
}
