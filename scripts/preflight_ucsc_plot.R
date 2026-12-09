#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("ofo_preflight_lib.R"))
source(.find("ucsc_preflight_lib.R"))

# Score-blind preflight of the UC Santa Cruz Forest Ecology Research Plot
# (docs/ucsc-plot-preflight-protocol.md). No detector runs here and no stem is
# matched. Steps, run in the order given:
#   fetch   the Dryad record (API metadata, then each file: the per-file route
#           and, where it is refused, the version archive; SHA-256 checked
#           against the API's digest), the 3DEP Entwine index, WESM.csv and
#           the ept.json of both flights. Every request is logged with its
#           status in sources.json.
#   stems   census boles and individuals under the gate, census dates, the
#           reference census, the plot-to-map transform and its plausibility
#           check, scoring cells and their counts. The reference census is
#           chosen against the QL1 flight date read from lidar/flights.csv,
#           or the protocol's fallback date when the lidar step has not run.
#   lidar   pulls both flights over the plot plus 20 m (needs the stems
#           step's transform), measures classes, coverage, density and dates,
#           stores LAZ in point format 1 after a field-by-field check. Each
#           pull record carries the digest of the transform it was cropped
#           with; a stored cloud is reused only under the same transform.
#   declination (added after the declaration, not decisive) fetches the
#           published IGRF coefficients and computes the model declination at
#           the plot's corner for 2006 (stems/declination_check.csv).
#   decide  reads the criteria and writes decision.csv and cells/cells.csv;
#           stops unless the stems step used the measured QL1 flight date and
#           the clouds and their measurements used the current transform; it
#           compares each stored pipeline's crop polygon with the current one
#           (lidar/crop_check.csv).
#   report  report_tables.md with the tables of the result document.
# The default runs stems twice: first to place the plot for the pull, then
# with the measured flight date.
#   Rscript scripts/preflight_ucsc_plot.R [OUT=<dir>] \
#     [STEPS=fetch,stems,lidar,stems,declination,decide,report] [REFRESH=FALSE] \
#     [REPULL=FALSE] [ADOPT_TRANSFORM=FALSE] [ACCURACY_M=NA] [ACCURACY_SOURCE=<text>]
# OUT defaults to $CLAUDE_JOB_DIR/ucsc_plot_preflight. ACCURACY_M is the
# stated positional accuracy of the published stem positions, in metres, as
# read from the data description and its cited papers (NA: none stated). A
# stated accuracy would turn the protocol's reading to go while the frame
# check's orientation question (0.557 degrees of grid convergence, up to
# 5.5 m within the plot) is still open: settle that question first.
# ADOPT_TRANSFORM=TRUE records the current transform's digest in pull records
# written before the field existed, without pulling again, and only when the
# crop polygon of the stored pull pipeline matches the current one.
suppressMessages({ library(data.table); library(sf) })
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
arg <- function(k, d) if (is.null(A[[k]]) || !nzchar(A[[k]])) d else A[[k]]
steps <- strsplit(arg("STEPS", "fetch,stems,lidar,stems,declination,decide,report"), ",")[[1]]
refresh <- isTRUE(as.logical(arg("REFRESH", "FALSE")))
repull <- isTRUE(as.logical(arg("REPULL", "FALSE")))
adopt_transform <- isTRUE(as.logical(arg("ADOPT_TRANSFORM", "FALSE")))
accuracy_m <- suppressWarnings(as.numeric(arg("ACCURACY_M", "NA")))
accuracy_source <- arg("ACCURACY_SOURCE", paste(
  "data description (README.md of the package): none stated;",
  "Forests 15: 164 (2024), read online on 7 December 2026: none stated;",
  "Journal of Vegetation Science 21: 388-405 (2010), which describes how the plot was",
  "set up: not read, the publisher refused the automated request (HTTP 403) on",
  "7 December 2026"))
IGRF_URL <- "https://www.ngdc.noaa.gov/IAGA/vmod/coeffs/igrf14coeffs.txt"
OUT <- normalizePath(arg("OUT", file.path(.job_dir(), "ucsc_plot_preflight")), mustWork = FALSE)

# Never write into another study's job directory.
.protected <- c("neon", "ofo", "ofo-preflight")
.parts <- strsplit(OUT, "/", fixed = TRUE)[[1]]
if (any(.parts %in% .protected) || any(grepl("^paper_runs", .parts)))
  stop("OUT lies inside a protected job directory: ", OUT)

D_SRC <- file.path(OUT, "sources"); D_DRY <- file.path(D_SRC, "dryad")
D_IDX <- file.path(D_SRC, "lidar-index"); D_EPT <- file.path(D_IDX, "ept")
D_STEM <- file.path(OUT, "stems"); D_CELL <- file.path(OUT, "cells")
D_LID <- file.path(OUT, "lidar"); D_CLD <- file.path(OUT, "clouds")
for (d in c(D_DRY, D_EPT, D_STEM, D_CELL, D_LID, D_CLD))
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
F_SOURCES <- file.path(OUT, "sources.json")

DOI <- "10.5061/dryad.6q573n64s"
DRYAD <- "https://datadryad.org"
DATASET_URL <- sprintf("%s/api/v2/datasets/%s", DRYAD, utils::URLencode(paste0("doi:", DOI),
                                                                          reserved = TRUE))
INDEX_URLS <- c(
  resources.geojson = paste0("https://raw.githubusercontent.com/hobuinc/usgs-lidar/",
                             "master/boundaries/resources.geojson"),
  WESM.csv = paste0("https://rockyweb.usgs.gov/vdelivery/Datasets/Staged/Elevation/",
                    "metadata/WESM.csv"))
UA <- "lidar-tree-benchmark-preflight/1.0"
STEM_FILE <- "FERP123merged_20231029.csv"

now_utc <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
sha256 <- function(f) digest::digest(file = f, algo = "sha256")
put <- function(x, f) { fwrite(x, f, na = ""); message("wrote ", f, " (", nrow(x), " rows)") }
to_json <- function(x, f) {
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE, digits = NA, na = "null",
                              null = "null"), f)
}
read_json1 <- function(f) jsonlite::fromJSON(f, simplifyVector = FALSE)
rel <- function(p) sub(paste0("^", normalizePath(OUT), "/"), "", normalizePath(p))

# ---- sources.json -------------------------------------------------------------
sources_read <- function() if (file.exists(F_SOURCES)) read_json1(F_SOURCES) else
  list(study = "UC Santa Cruz Forest Ecology Research Plot: preflight", files = list(),
       requests = list())
sources_write <- function(s) { s$written_utc <- now_utc(); to_json(s, F_SOURCES) }
log_request <- function(s, r) { s$requests[[length(s$requests) + 1]] <- r; s }
file_entry <- function(path, url, how, extra = list()) {
  c(list(path = rel(path), url = url, retrieved_utc = now_utc(), obtained = how,
         bytes = file.size(path), sha256 = sha256(path)), extra)
}
set_file <- function(s, e) {
  keep <- Filter(function(f) !identical(f$path, e$path), s$files)
  s$files <- c(keep, list(e))
  s
}

# GET to a file. A failed request leaves no file; the status and the final
# host (not the full URL: Dryad's archive redirects to a signed, expiring
# address) are returned for the log.
http_get <- function(url, dest) {
  h <- curl::new_handle(useragent = UA, followlocation = TRUE)
  tmp <- paste0(dest, ".part")
  r <- tryCatch(curl::curl_fetch_disk(url, tmp, handle = h), error = function(e) e)
  t <- now_utc()
  if (inherits(r, "error")) {
    unlink(tmp)
    return(list(url = url, requested_utc = t, status = NA, error = conditionMessage(r)))
  }
  ok <- r$status_code == 200
  if (ok) file.rename(tmp, dest) else unlink(tmp)
  list(url = url, requested_utc = t, status = r$status_code,
       final_host = sub("^(https?://[^/?]+).*$", "\\1", r$url),
       bytes = if (ok) file.size(dest) else NA, sha256 = if (ok) sha256(dest) else NA)
}

# ---- fetch ----------------------------------------------------------------------
step_fetch <- function() {
  s <- sources_read()
  meta <- function(name, url) {
    f <- file.path(D_DRY, name)
    if (refresh || !file.exists(f)) {
      r <- http_get(url, f); s <<- log_request(s, r)
      if (!identical(r$status, 200L)) stop("Dryad metadata request failed: ", url, " (",
                                           r$status, ")")
      s <<- set_file(s, file_entry(f, url, "download"))
    }
    read_json1(f)
  }
  ds <- meta("dataset.json", DATASET_URL)
  vers <- meta("versions.json", paste0(DRYAD, ds$`_links`$`stash:versions`$href))
  vl <- vers$`_embedded`$`stash:versions`
  vnum <- vapply(vl, function(v) as.integer(v$versionNumber), 1L)
  latest <- vl[[which.max(vnum)]]
  vid <- basename(latest$`_links`$self$href)
  ver <- meta(sprintf("version-%s.json", vid), paste0(DRYAD, latest$`_links`$self$href))
  fl <- meta(sprintf("files-%s.json", vid), paste0(DRYAD, ver$`_links`$`stash:files`$href))
  files <- fl$`_embedded`$`stash:files`
  vdir <- file.path(D_DRY, sprintf("v%d", max(vnum)))
  dir.create(vdir, showWarnings = FALSE)
  want <- setNames(vapply(files, `[[`, "", "digest"), vapply(files, `[[`, "", "path"))
  have <- function(p) file.exists(file.path(vdir, p)) && sha256(file.path(vdir, p)) == want[[p]]
  for (f in files) {
    if (!refresh && have(f$path)) next
    url <- paste0(DRYAD, f$`_links`$`stash:download`$href)
    r <- http_get(url, file.path(vdir, f$path)); s <- log_request(s, r)
    message(sprintf("  %s: per-file route %s", f$path, r$status))
  }
  if (!all(vapply(names(want), have, TRUE))) {
    url <- paste0(DRYAD, ver$`_links`$`stash:download`$href)
    zip <- file.path(D_DRY, sprintf("version-%s.zip", vid))
    r <- http_get(url, zip); s <- log_request(s, r)
    message("  version archive: ", r$status)
    if (!identical(r$status, 200L)) {
      sources_write(s)
      stop("every Dryad route was refused; the stem half cannot run (see sources.json)")
    }
    s <- set_file(s, file_entry(zip, url, "download",
                                list(note = "redirected to a signed, expiring archive address")))
    utils::unzip(zip, exdir = vdir)
  }
  for (p in names(want)) {
    got <- sha256(file.path(vdir, p))
    if (got != want[[p]]) stop(sprintf("SHA-256 of %s differs from the API digest", p))
    s <- set_file(s, file_entry(file.path(vdir, p), sprintf("%s (version %d)", DOI, max(vnum)),
                                "archive", list(api_sha256 = want[[p]], matches_api = TRUE)))
  }
  s$dataset <- list(doi = DOI, title = ds$title, version = max(vnum),
                    version_id = vid, published = latest$publicationDate,
                    license = ds$license, api = DATASET_URL)
  for (k in names(INDEX_URLS)) {
    dest <- file.path(D_IDX, k)
    if (refresh || !file.exists(dest)) {
      r <- http_get(INDEX_URLS[[k]], dest); s <- log_request(s, r)
      if (!identical(r$status, 200L)) stop("could not fetch ", INDEX_URLS[[k]])
      s <- set_file(s, file_entry(dest, INDEX_URLS[[k]], "download"))
    }
  }
  ept <- st_read(file.path(D_IDX, "resources.geojson"), quiet = TRUE)
  for (nm in UCSC_FLIGHTS) {
    hit <- ept[ept$name == nm, ]
    if (nrow(hit) != 1) stop("Entwine index lists ", nrow(hit), " resources named ", nm)
    dest <- file.path(D_EPT, paste0(nm, ".json"))
    if (refresh || !file.exists(dest)) {
      r <- http_get(hit$url, dest); s <- log_request(s, r)
      if (!identical(r$status, 200L)) stop("could not fetch ", hit$url)
      s <- set_file(s, file_entry(dest, hit$url, "download"))
    }
  }
  sources_write(s)
  message("wrote ", F_SOURCES)
}

# ---- stems ------------------------------------------------------------------------
stem_path <- function() {
  s <- sources_read()
  e <- Filter(function(f) grepl(paste0(STEM_FILE, "$"), f$path), s$files)
  if (!length(e)) stop("stem table not fetched: run STEPS=fetch")
  p <- file.path(OUT, e[[1]]$path)
  if (sha256(p) != e[[1]]$sha256) stop("stem table differs from the fetched one: ", p)
  p
}

flight_dates <- function() {
  f <- file.path(D_LID, "flights.csv")
  if (!file.exists(f)) return(NULL)
  F <- fread(f, na.strings = "")
  setNames(as.Date(F$flown_median), F$flight)
}

step_stems <- function() {
  D <- fread(stem_path(), na.strings = c("", "NA"), colClasses = list(character = "quadrat"))
  B <- rbindlist(lapply(1:3, function(k) ucsc_census_boles(D, k)))
  CD <- ucsc_census_dates(B)
  fd <- flight_dates()
  ql1 <- if (!is.null(fd) && !is.na(fd[[UCSC_FLIGHTS[["ql1"]]]])) fd[[UCSC_FLIGHTS[["ql1"]]]] else
    UCSC_FALLBACK_FLIGHT_DATE
  src <- if (!is.null(fd) && !is.na(fd[[UCSC_FLIGHTS[["ql1"]]]])) "gps" else "fallback"
  kref <- ucsc_nearest_census(CD, ql1)
  message(sprintf("reference census: FERP%d (QL1 flight date %s, %s)", kref, ql1, src))
  CD[, `:=`(reference = census == kref, ql1_flight_date = ql1, ql1_date_source = src)]
  I <- rbindlist(lapply(1:3, function(k) ucsc_individuals(B[census == k])))

  # Plot-to-map transform on the reference boles of the reference census.
  R <- B[census == kref & ref == TRUE]
  fit <- ucsc_fit_similarity(R$x, R$y, R$E, R$N)
  chk <- ucsc_frame_check(fit)
  # Added after the declaration: the residuals that rounding of the stored
  # UTM values alone would give, and the projection's scale at the corner
  # (combined with the elevation factor for the paper's 296 to 335 m).
  Tx <- fread(stem_path(), select = c("east_UTM", "north_UTM"), colClasses = "character")
  dec <- max(ucsc_decimals(Tx$east_UTM), ucsc_decimals(Tx$north_UTM))
  rr <- ucsc_rounding_residuals(10^-dec)
  chk <- cbind(data.frame(a = fit$a, b = fit$b, tx = fit$tx, ty = fit$ty), chk,
               data.frame(utm_decimals = dec, rounding_rms_m = rr[["rms_m"]],
                          rounding_max_m = rr[["max_m"]]),
               ucsc_scale_check())
  put(as.data.table(chk), file.path(D_STEM, "frame_check.csv"))

  # Scoring cells and their counts.
  cells <- ucsc_cell_grid()
  B[, cell_id := NA_character_]
  B[census == kref & ref == TRUE, cell_id := ucsc_assign_cells(x, y, cells)]
  I[, cell_id := NA_character_]
  I[census == kref & ref == TRUE, cell_id := ucsc_assign_cells(x, y, cells)]
  cb <- ucsc_cell_counts(cells, B[census == kref & ref == TRUE, cell_id],
                         B[census == kref & ref == TRUE, dbh_class])
  ci <- ucsc_cell_counts(cells, I[census == kref & ref == TRUE, cell_id],
                         I[census == kref & ref == TRUE, dbh_class])
  names(cb)[-1] <- paste0("boles_", names(cb)[-1])
  names(ci)[-1] <- paste0("individuals_", names(ci)[-1])
  CC <- merge(merge(cells, cb, by = "cell_id"), ci, by = "cell_id")
  corners <- ucsc_to_map(fit, CC$x0, CC$y0)
  CC$E0 <- corners$E; CC$N0 <- corners$N
  CC <- as.data.table(CC)[order(y0, x0)]
  put(CC, file.path(D_STEM, "cell_counts.csv"))

  # Counts by census and species group.
  bc <- function(X, grp) X[gate == TRUE, .(
    population = "boles", n_gate = .N, n_excluded_random = sum(exclusion == "random_position"),
    n_excluded_no_coordinates = sum(exclusion == "no_coordinates"), n_unresolved = 0L,
    n_reference = sum(ref), n_reference_shrub_liana = sum(ref & shrub_liana)), by = grp]
  ic <- function(X, grp) X[, .(
    population = "individuals", n_gate = .N,
    n_excluded_random = sum(position_rule == "excluded_random_position"),
    n_excluded_no_coordinates = sum(position_rule == "excluded_no_coordinates"),
    n_unresolved = sum(position_rule == "unresolved"), n_reference = sum(ref),
    n_reference_shrub_liana = sum(ref & shrub_liana)), by = grp]
  Bg <- copy(B); Bg[, species_group := as.character(species_group)]
  Ig <- copy(I); Ig[, species_group := as.character(species_group)]
  CN <- rbind(bc(Bg, c("census", "species_group")), ic(Ig, c("census", "species_group")),
              bc(Bg, "census")[, species_group := "all species"],
              ic(Ig, "census")[, species_group := "all species"], use.names = TRUE)
  CN[, species_group := factor(species_group, levels = c(UCSC_GROUP_LEVELS, "all species"))]
  CN <- CN[order(census, population, species_group)]
  CN[, reference_census := census == kref]
  put(CN, file.path(D_STEM, "census_counts.csv"))

  # Reference census in detail: species, conditions, positions, quadrats.
  RS <- rbind(
    B[census == kref & ref == TRUE, .(population = "boles", n = .N), by = .(code6, shrub_liana)],
    I[census == kref & ref == TRUE, .(population = "individuals", n = .N),
      by = .(code6, shrub_liana)])[order(population, -n)]
  RS[, growth_form := ucsc_growth_form(code6)]
  put(RS, file.path(D_STEM, "species_reference.csv"))
  G <- B[census == kref & gate == TRUE]
  rq <- G[census == kref, unique(quadrat)]
  # Every row of the table, whatever its census or status: tags whose rows
  # carry positions more than 0.1 m apart.
  DA <- D[!is.na(east_m) & !is.na(north_m),
          .(spread = if (.N > 1) max(stats::dist(cbind(east_m, north_m))) else 0, rows = .N),
          by = tag]
  og <- ucsc_outside_gate_live(D, kref)
  detail <- data.table(
    item = c("rows_in_table", "rows_in_reference_census", "status_values_trimmed",
             "gate_boles", "reference_boles", "reference_boles_leaning",
             "reference_boles_prostrate", "reference_boles_broken_below_1.3m",
             "reference_boles_irregular_measurement_height", "reference_boles_outside_square",
             "reference_boles_outside_cells", "gate_individuals", "reference_individuals",
             "individuals_with_several_gate_boles", "individuals_boles_apart_over_0.1m",
             "reference_individuals_outside_cells", "quadrats_without_rows",
             "quadrats_without_gate_boles", "reference_individuals_with_two_species_codes",
             "tags_all_rows_apart_over_0.1m", "rows_of_those_tags",
             "boles_living_without_diameter", "boles_nodata_after_gate_in_previous_census"),
    value = c(nrow(D), nrow(B[census == kref]), sum(B$status_trimmed),
              nrow(G), nrow(B[census == kref & ref == TRUE]),
              G[ref == TRUE, sum(condition %in% "leaning")],
              G[ref == TRUE, sum(condition %in% "prostrate")],
              G[ref == TRUE, sum(condition %in% "broken1.3")],
              G[ref == TRUE, sum(irreg_dsh)],
              G[ref == TRUE, sum(x < 0 | x > UCSC_SIDE | y < 0 | y > UCSC_SIDE)],
              G[ref == TRUE, sum(is.na(cell_id))],
              nrow(I[census == kref]), nrow(I[census == kref & ref == TRUE]),
              nrow(I[census == kref & n_gate_boles > 1]),
              nrow(I[census == kref & spread_m > UCSC_POS_TOL]),
              nrow(I[census == kref & ref == TRUE & is.na(cell_id)]),
              length(ucsc_empty_quadrats(B[census == kref, quadrat])),
              length(ucsc_empty_quadrats(rq)),
              nrow(I[census == kref & ref == TRUE & n_species > 1]),
              DA[spread > UCSC_POS_TOL, .N], DA[spread > UCSC_POS_TOL, sum(rows)],
              og[["living_without_diameter"]], og[["nodata_after_gate_in_previous_census"]]))
  detail[, census := kref]
  put(detail, file.path(D_STEM, "reference_detail.csv"))

  put(CD, file.path(D_STEM, "census_dates.csv"))
  B[, growth_form := ucsc_growth_form(code6)]
  I[, growth_form := ucsc_growth_form(code6)]
  bcols <- c("census", "row", "bole_id", "tag", "stem", "code6", "species_group", "growth_form",
             "shrub_liana",
             "quadrat", "x", "y", "E", "N", "dsh_mm", "dbh_class", "date", "status",
             "status_trimmed", "condition", "irreg_dsh", "random", "live", "gate", "has_xy",
             "exclusion", "ref", "cell_id")
  put(B[, ..bcols], file.path(D_STEM, "boles.csv"))
  put(I, file.path(D_STEM, "individuals.csv"))
  outs <- c("boles.csv", "individuals.csv", "census_counts.csv", "census_dates.csv",
            "frame_check.csv", "cell_counts.csv", "species_reference.csv", "reference_detail.csv")
  rec <- ofo_stage_record("stems", D_STEM, c(stem_table = sha256(stem_path())), outs,
                          list(reference_census = kref, ql1_flight_date = format(ql1),
                               ql1_date_source = src))
  ofo_write_record(rec, file.path(D_STEM, "stems_record.json"))
}

# ---- lidar ------------------------------------------------------------------------
read_fit <- function() {
  f <- file.path(D_STEM, "frame_check.csv")
  if (!file.exists(f)) stop("run STEPS=stems first")
  X <- fread(f)
  list(a = X$a, b = X$b, tx = X$tx, ty = X$ty, scale = sqrt(X$a^2 + X$b^2))
}

run_pdal <- function(pipe, json, log, tries = 3) {
  writeLines(jsonlite::toJSON(pipe, auto_unbox = TRUE, pretty = TRUE, digits = NA), json)
  out <- pipe[[length(pipe)]]$filename
  for (i in seq_len(tries)) {
    unlink(out)
    rc <- suppressWarnings(system2("pdal", c("pipeline", shQuote(json)), stdout = log,
                                   stderr = log, timeout = 3600))
    if (identical(as.integer(rc), 0L) && file.exists(out)) return(TRUE)
    if (i < tries) Sys.sleep(15 * i)
  }
  FALSE
}

LAS_COLS <- c("X", "Y", "Z", "gpstime", "Intensity", "ReturnNumber", "NumberOfReturns",
              "Classification", "Withheld_flag")

pull_flight <- function(nm, fit, srs, tdig) {
  base <- file.path(D_CLD, nm)
  laz <- paste0(base, ".laz"); js <- paste0(base, ".json"); log <- paste0(base, ".log")
  if (!repull && file.exists(js) && file.exists(laz)) {
    r <- read_json1(js)
    if (identical(r$status, "ok") && identical(sha256(laz), r$sha256)) {
      crop <- crop_check(nm, fit)
      use <- ucsc_cloud_reuse(r, tdig, adopt_transform, crop)
      if (!use %in% c("ok", "adopt")) stop(nm, ": ", use)
      if (use == "adopt") {
        r$transform_sha256 <- tdig
        r$transform_recorded_utc <- now_utc()
        r$transform_recorded_after_pull <- TRUE
        r$transform_adoption_crop_check <- crop
        message("  ", nm, ": transform digest recorded for the stored cloud (ADOPT_TRANSFORM)")
      }
      message("  ", nm, ": stored cloud reused")
      r$stored_crs <- stored_crs(laz)
      to_json(r, js)
      return(list(r = r, D = as.data.table(rlas::read.las(laz, select = "xyztircnw")), file = laz))
    }
  }
  ept_url <- sprintf("https://s3-us-west-2.amazonaws.com/usgs-lidar-public/%s/ept.json", nm)
  crop <- ucsc_plot_polygon(fit, buffer = UCSC_BUFFER)
  read <- st_transform(st_segmentize(st_buffer(crop, 5), 2), srs)
  bb <- as.numeric(st_bbox(crop))
  grid <- list(scale_x = 0.01, scale_y = 0.01, scale_z = 0.01,
               offset_x = floor(bb[1] / 100) * 100, offset_y = floor(bb[2] / 100) * 100,
               offset_z = 0)
  tmp <- paste0(base, ".part.las"); tmpz <- paste0(base, ".part.laz")
  r <- list(flight = nm, ept_url = ept_url, retrieved_utc = now_utc(), ept_srs = srs,
            out_epsg = UCSC_EPSG, buffer_m = UCSC_BUFFER, transform_sha256 = tdig)
  t0 <- Sys.time()
  ok <- run_pdal(ucsc_pull_pipeline(ept_url, st_as_text(st_geometry(read)[[1]], digits = 15),
                                    UCSC_EPSG, st_as_text(crop[[1]], digits = 15), tmp, grid),
                 paste0(base, ".pipeline.json"), log)
  r$pdal_seconds <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  if (!ok) stop("PDAL pull failed for ", nm, ": ",
                paste(tail(readLines(log, warn = FALSE), 3), collapse = " | "))
  D <- as.data.table(rlas::read.las(tmp, select = "xyztircnw"))
  r$n_points <- nrow(D)
  gps_std <- nrow(D) > 0 && all(D$gpstime >= 1e6)
  ok <- run_pdal(ofo_pdal_laz_pipeline(tmp, tmpz, bb, gps_std), paste0(base, ".laz.pipeline.json"),
                 log, tries = 1)
  Z <- if (ok) tryCatch(as.data.table(rlas::read.las(tmpz, select = "xyztircnw")),
                        error = function(e) NULL) else NULL
  same <- ucsc_same_points(D, Z, LAS_COLS)
  if (same) {
    file.rename(tmpz, laz); unlink(tmp)
    r$stored <- basename(laz); r$laz_point_format <- 1L; r$laz_verified <- TRUE
    r$sha256 <- sha256(laz); file_out <- laz
  } else {
    # Point format 1 cannot hold the cloud (or the check failed): keep the
    # uncompressed LAS, which is exact.
    unlink(tmpz)
    las <- paste0(base, ".las"); file.rename(tmp, las)
    r$stored <- basename(las); r$laz_point_format <- NA; r$laz_verified <- FALSE
    r$sha256 <- sha256(las); file_out <- las
  }
  r$stored_crs <- stored_crs(file_out)
  r$status <- "ok"
  to_json(r, js)
  list(r = r, D = D, file = file_out)
}

# The stored pull pipeline's crop polygon against the current one.
crop_check <- function(nm, fit) {
  f <- file.path(D_CLD, paste0(nm, ".pipeline.json"))
  cur <- st_as_text(ucsc_plot_polygon(fit, buffer = UCSC_BUFFER)[[1]], digits = 15)
  if (!file.exists(f)) return(ucsc_crop_comparison(list(), cur))
  ucsc_crop_comparison(read_json1(f), cur)
}

# Horizontal CRS written in a stored cloud's header (WKT or GeoTIFF keys).
stored_crs <- function(f) tryCatch({
  crs <- lidR::st_crs(lidR::readLASheader(f))
  sprintf("%s (EPSG:%s)", crs$Name, crs$epsg)
}, error = function(e) NA_character_)

step_lidar <- function() {
  fit <- read_fit()
  tdig <- ucsc_transform_digest(fit)
  cells <- ucsc_cell_grid()
  wesm <- fread(file.path(D_IDX, "WESM.csv"), colClasses = "character")
  s <- sources_read()
  rows <- list(); cls <- list(); cel <- list(); emp <- list()
  for (q in names(UCSC_FLIGHTS)) {
    nm <- UCSC_FLIGHTS[[q]]
    ej <- read_json1(file.path(D_EPT, paste0(nm, ".json")))
    srs <- if (!is.null(ej$srs$authority) && !is.null(ej$srs$horizontal))
      paste0(ej$srs$authority, ":", ej$srs$horizontal) else ej$srs$wkt
    vert <- if (!is.null(ej$srs$vertical)) paste0(ej$srs$authority, ":", ej$srs$vertical) else
      NA_character_
    message("flight ", nm, " (", srs, ")")
    p <- pull_flight(nm, fit, srs, tdig)
    m <- ucsc_measure_cloud(p$D, fit, cells)
    w <- ofo_match_wesm(nm, wesm)
    W <- wesm[workunit %in% strsplit(w$workunit, ";", fixed = TRUE)[[1]]]
    j <- function(k) paste(sort(unique(W[[k]])), collapse = ";")
    rows[[q]] <- data.table(
      label = q, flight = nm, workunit = w$workunit, wesm_ql = w$ql,
      collect_start = w$collect_start, collect_end = w$collect_end, wesm_rule = w$wesm_rule,
      wesm_horiz_crs = j("horiz_crs"), wesm_vert_crs = j("vert_crs"), wesm_geoid = j("geoid"),
      wesm_lpc_pub_date = j("lpc_pub_date"), wesm_metadata_link = j("metadata_link"),
      ept_url = p$r$ept_url, ept_srs_horizontal = srs, ept_srs_vertical = vert,
      stored_crs = p$r$stored_crs, stored_file = rel(p$file), stored_sha256 = p$r$sha256,
      laz_point_format = p$r$laz_point_format, m$summary)
    cls[[q]] <- data.table(flight = nm, m$classes)
    cel[[q]] <- data.table(flight = nm, m$cells)
    emp[[q]] <- if (nrow(m$empty_cells)) data.table(flight = nm, m$empty_cells) else NULL
    s <- set_file(s, list(path = rel(p$file), url = p$r$ept_url, retrieved_utc = p$r$retrieved_utc,
                          obtained = "pdal readers.ept (plot and 20 m buffer)",
                          bytes = file.size(p$file), sha256 = p$r$sha256))
    rm(p); invisible(gc())
  }
  F <- rbindlist(rows, fill = TRUE)
  put(F, file.path(D_LID, "flights.csv"))
  put(rbindlist(cls), file.path(D_LID, "classes.csv"))
  put(rbindlist(cel), file.path(D_LID, "cell_density.csv"))
  E <- rbindlist(emp)
  if (!nrow(E)) E <- data.table(flight = character(), cx = numeric(), cy = numeric(),
                                in_plot = logical())
  put(E, file.path(D_LID, "empty_cells.csv"))
  sources_write(s)
  rec <- ofo_stage_record("lidar", D_LID, c(frame_check = sha256(file.path(D_STEM, "frame_check.csv"))),
                          c("flights.csv", "classes.csv", "cell_density.csv", "empty_cells.csv"),
                          list(transform_sha256 = tdig))
  ofo_write_record(rec, file.path(D_LID, "lidar_record.json"))
}

# ---- declination (added after the declaration, not decisive) ----------------------
step_declination <- function() {
  D_DEC <- file.path(D_SRC, "declination")
  dir.create(D_DEC, recursive = TRUE, showWarnings = FALSE)
  f <- file.path(D_DEC, basename(IGRF_URL))
  s <- sources_read()
  if (refresh || !file.exists(f)) {
    r <- http_get(IGRF_URL, f); s <- log_request(s, r)
    if (!identical(r$status, 200L)) { sources_write(s); stop("could not fetch ", IGRF_URL) }
    s <- set_file(s, file_entry(f, IGRF_URL, "download"))
    sources_write(s)
  }
  M <- ucsc_read_igrf(f)
  dates <- as.Date(c("2006-01-01", "2006-07-01", "2006-12-08", "2023-07-01", "2023-12-31"))
  X <- rbindlist(lapply(dates, function(d) {
    y <- ucsc_decimal_year(d)
    r <- ucsc_igrf_field(ucsc_igrf_coeffs(M, y), UCSC_CORNER$lat, UCSC_CORNER$lon, 0.3)
    data.table(date = d, decimal_year = y, model = "IGRF-14", declination_deg = r$D,
               inclination_deg = r$I, intensity_nT = r$F)
  }))
  tn <- ucsc_true_north_azimuth(UCSC_CORNER$lat, UCSC_CORNER$lon)
  # The stated angle read as a true declination, and read as an angle from
  # UTM grid north (then the true declination is the stated angle minus the
  # azimuth of true north in the grid).
  X[, `:=`(stated_deg = UCSC_DECLINATION_2006,
           stated_if_from_grid_north_deg = UCSC_DECLINATION_2006 - tn,
           coefficients_sha256 = sha256(f))]
  put(X, file.path(D_STEM, "declination_check.csv"))
}

# ---- decide -----------------------------------------------------------------------
step_decide <- function() {
  srec <- read_json1(file.path(D_STEM, "stems_record.json"))
  F <- fread(file.path(D_LID, "flights.csv"), na.strings = "")
  fd <- setNames(as.Date(F$flown_median), F$flight)
  ql1 <- fd[[UCSC_FLIGHTS[["ql1"]]]]
  bad <- ofo_record_mismatch(srec, D_STEM, "outputs")
  if (length(bad)) stop("stems outputs changed since their record: ", paste(bad, collapse = "; "))
  lrec <- read_json1(file.path(D_LID, "lidar_record.json"))
  clouds <- setNames(lapply(F$flight, function(nm) {
    js <- file.path(D_CLD, paste0(nm, ".json"))
    if (file.exists(js)) read_json1(js) else NULL
  }), F$flight)
  fit <- read_fit()
  crops <- setNames(lapply(F$flight, crop_check, fit = fit), F$flight)
  put(rbindlist(lapply(names(crops), function(nm) data.table(flight = nm, as.data.table(crops[[nm]])))),
      file.path(D_LID, "crop_check.csv"))
  probs <- ucsc_decide_problems(srec, lrec, ucsc_transform_digest(fit), clouds,
                                F[, .(flight, stored_sha256)], ql1, crops)
  if (length(probs)) stop(paste(probs, collapse = "; "))
  bad <- ofo_record_mismatch(lrec, D_LID, "outputs")
  if (length(bad)) stop("lidar outputs changed since their record: ", paste(bad, collapse = "; "))
  CD <- fread(file.path(D_STEM, "census_dates.csv"))
  kref <- srec$reference_census
  B <- fread(file.path(D_STEM, "boles.csv"), na.strings = "")
  CC <- fread(file.path(D_STEM, "cell_counts.csv"))
  CDn <- fread(file.path(D_LID, "cell_density.csv"))

  # Gaps to each flight (years): census medians and spans, reference boles.
  gaps <- rbindlist(lapply(seq_len(nrow(F)), function(i) {
    f <- fd[[F$flight[i]]]
    rb <- B[census == kref & ref == TRUE & !is.na(date)]
    g <- ucsc_gap_years(as.Date(rb$date), f)
    CD[, .(flight = F$flight[i], flight_date = f, census,
           gap_median_years = ucsc_gap_years(as.Date(median), f),
           gap_first_years = ucsc_gap_years(as.Date(first), f),
           gap_last_years = ucsc_gap_years(as.Date(last), f),
           ref_boles_dated = ifelse(census == kref, length(g), NA_integer_),
           ref_boles_undated = ifelse(census == kref, B[census == kref & ref == TRUE & is.na(date), .N],
                                      NA_integer_),
           ref_gap_min_years = ifelse(census == kref, min(g), NA_real_),
           ref_gap_median_years = ifelse(census == kref, stats::median(g), NA_real_),
           ref_gap_max_years = ifelse(census == kref, max(g), NA_real_),
           ref_share_flown_after_observation = ifelse(census == kref, mean(g > 0), NA_real_),
           ref_share_over_4_years = ifelse(census == kref, mean(abs(g) * 365.25 > UCSC_MAX_GAP_DAYS),
                                           NA_real_))]
  }))
  put(gaps, file.path(D_STEM, "census_gaps.csv"))

  # Cells with the LiDAR densities of both flights.
  wide <- dcast(CDn, cell_id ~ flight, value.var = c("dens_all", "dens_first"))
  setnames(wide, names(wide), gsub("CA_SantaCruzCounty_2020", "ql1",
                                   gsub("CA_FEMA_Z4_B1_2018", "ql2", names(wide))))
  CELLS <- merge(CC, wide, by = "cell_id")[order(y0, x0)]
  put(CELLS, file.path(D_CELL, "cells.csv"))

  ra <- ucsc_criterion_a(TRUE, accuracy_m)
  rb <- ucsc_criterion_b(F$coverage_share, F$dens_first)
  rc <- ucsc_criterion_c(CC$boles_n, CC$individuals_n)
  span <- CD[census == kref]
  rd <- ucsc_criterion_d(span$first, span$last, ql1)
  dec <- ucsc_decision(ra, rb, rc$holds, rd$holds)
  fmt <- function(x, d = 1) formatC(x, format = "f", digits = d, big.mark = ",")
  DEC <- data.table(
    criterion = c("a", "b", "c", "d", "decision"),
    holds = c(ra, rb, rc$holds, rd$holds, NA),
    reading = c(
      sprintf("Coordinate system documented (plot frame and UTM zone 10, WGS 84); stated positional accuracy: %s. Sources: %s",
              if (is.na(accuracy_m)) "none" else paste(accuracy_m, "m"), accuracy_source),
      paste(sprintf("%s: coverage %s%% of %s cells, first returns %s/m2", F$flight,
                    fmt(100 * F$coverage_share, 2), F$coverage_cells, fmt(F$dens_first, 2)),
            collapse = "; "),
      sprintf("%d of %d cells hold at least %d reference boles; %d hold at least %d reference individuals; %d needed in both",
              rc$cells_boles, nrow(CC), UCSC_MIN_STEMS, rc$cells_individuals, UCSC_MIN_STEMS,
              UCSC_MIN_CELLS),
      sprintf("Reference census FERP%d from %s to %s; QL1 flight %s; gaps %d and %d days (limit %d)",
              kref, span$first, span$last, ql1, as.integer(rd$gap_first_days),
              as.integer(rd$gap_last_days), UCSC_MAX_GAP_DAYS),
      sprintf("%s%s", dec$decision, if (nzchar(dec$failed)) paste0(" (failing: ", dec$failed, ")")
              else "")))
  put(DEC, file.path(OUT, "decision.csv"))
  message("decision: ", dec$decision, if (nzchar(dec$failed)) paste0(" (failing: ", dec$failed, ")"))
}

# ---- report -----------------------------------------------------------------------
md_table <- function(X, digits = 2) {
  X <- as.data.frame(X)
  for (k in names(X)) {
    v <- X[[k]]
    X[[k]] <- if (inherits(v, "Date")) format(v) else
      if (is.integer(v)) ifelse(is.na(v), NA, formatC(v, format = "d", big.mark = ",")) else
        if (is.numeric(v)) ifelse(is.na(v), NA, formatC(v, format = "f", digits = digits,
                                                        big.mark = ",")) else as.character(v)
  }
  X[is.na(X) | X == ""] <- "—"
  c(paste0("| ", paste(names(X), collapse = " | "), " |"),
    paste0("| ", paste(rep("---", ncol(X)), collapse = " | "), " |"),
    apply(X, 1, function(r) paste0("| ", paste(r, collapse = " | "), " |")))
}

step_report <- function() {
  L <- character()
  add <- function(title, X, digits = 2) L <<- c(L, "", paste("##", title), "", md_table(X, digits))
  add("Decision", fread(file.path(OUT, "decision.csv")))
  add("Census dates", fread(file.path(D_STEM, "census_dates.csv")))
  add("Census gaps", fread(file.path(D_STEM, "census_gaps.csv")))
  add("Counts", fread(file.path(D_STEM, "census_counts.csv")))
  add("Reference detail", fread(file.path(D_STEM, "reference_detail.csv")))
  add("Species of the reference", fread(file.path(D_STEM, "species_reference.csv")))
  FC <- fread(file.path(D_STEM, "frame_check.csv"))
  add("Frame check", data.table(field = names(FC), value = vapply(FC, function(v)
    if (is.numeric(v)) formatC(v, format = "g", digits = 10) else as.character(v), "")))
  f_dec <- file.path(D_STEM, "declination_check.csv")
  if (file.exists(f_dec)) add("Declination check (added after the declaration)", fread(f_dec), 3)
  C <- fread(file.path(D_CELL, "cells.csv"))
  sm <- function(v) sprintf("%s / %s / %s", formatC(min(v), format = "f", digits = 1),
                            formatC(stats::median(v), format = "f", digits = 1),
                            formatC(max(v), format = "f", digits = 1))
  CS <- data.table(
    quantity = c("cells", "reference boles in cells", "reference individuals in cells",
                 "boles per cell (min / median / max)", "individuals per cell (min / median / max)",
                 "cells with fewer than 6 boles", "cells with fewer than 6 individuals"),
    value = c(nrow(C), sum(C$boles_n), sum(C$individuals_n), sm(C$boles_n), sm(C$individuals_n),
              sum(C$boles_n < UCSC_MIN_STEMS), sum(C$individuals_n < UCSC_MIN_STEMS)))
  add("Cells summary", CS)
  dcols <- grep("^dens_", names(C), value = TRUE)
  add("Cell densities (min / median / max)", data.table(
    quantity = dcols, value = vapply(dcols, function(k) sm(C[[k]]), "")))
  F <- fread(file.path(D_LID, "flights.csv"), na.strings = "")
  add("Flights", data.table(t(F), keep.rownames = "field"))
  add("Classes", fread(file.path(D_LID, "classes.csv")), 4)
  add("Cells", C, 1)
  writeLines(c("# UC Santa Cruz plot preflight: report tables", L), file.path(OUT, "report_tables.md"))
  message("wrote ", file.path(OUT, "report_tables.md"))
}

for (st in steps) {
  message("== ", st)
  switch(st, fetch = step_fetch(), stems = step_stems(), lidar = step_lidar(),
         declination = step_declination(),
         decide = step_decide(), report = step_report(), stop("unknown step ", st))
}
