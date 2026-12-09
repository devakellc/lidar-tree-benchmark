#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("model_bench_lib.R"))      # neon_spatial, reference-support and site-extension libs
source(.find("neon_acquisition_lib.R"))
source(.find("repeat_flight_lib.R"))

# Score-blind preflight of the NEON discrete-return flights after 2021 as a
# repeat of the benchmark's 2021 flights, under
# docs/repeat-flight-preflight-protocol.md. For each site it takes the
# earliest later flight in RELEASE-2026, archives the 2021 and later file lists
# (identities only, never the signed URLs), reads the processing reports for
# sensor and dates, reads the LAS header of every tile holding an adopted plot
# core in both epochs by HTTP range request, checks the header densities of
# 2021 against the sealed root's clip manifest, downloads one later tile per
# site and measures it beside the 2021 tile of the same key already on disk,
# reports the census between the flights from woody-vegetation structure with
# provisional data, compares released and corrected sampled-area fields of the
# events the population rests on, and applies the declared decision rule. No
# detector is run, no stem is matched or scored, no clip is frozen. Existing
# inputs (the sealed root, the 2021 references and tiles under NEON_DIR) are
# read only; every output and download goes to OUT. Steps cache their outputs
# and can be rerun one at a time with STEPS=.
#   Rscript scripts/preflight_repeat_flights.R [SITES=SJER,SOAP,TEAK,WREF,ABBY]
#     [OUT=$CLAUDE_JOB_DIR/repeat_flight_preflight]
#     [FROZEN_ROOT=$CLAUDE_JOB_DIR/neon/frozen_2021] [NEON_DIR=$CLAUDE_JOB_DIR/neon]
#     [STEPS=products,listings,reports,headers,fulltile,census,sampled_area,readings]
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
split_arg <- function(x, default) strsplit(if (is.null(x)) default else x, ",")[[1]]
d <- .job_dir()
SITES <- split_arg(A[["SITES"]], "SJER,SOAP,TEAK,WREF,ABBY")
if (any(!SITES %in% names(RF_FLIGHT21))) stop("SITES must be among ", paste(names(RF_FLIGHT21), collapse = ","))
ROOT <- if (is.null(A[["FROZEN_ROOT"]])) file.path(d, "neon", "frozen_2021") else A[["FROZEN_ROOT"]]
NEON_DIR <- if (is.null(A[["NEON_DIR"]])) file.path(d, "neon") else A[["NEON_DIR"]]
OUT <- if (is.null(A[["OUT"]])) file.path(d, "repeat_flight_preflight") else A[["OUT"]]
ALL_STEPS <- c("products", "listings", "reports", "headers", "fulltile", "census",
               "sampled_area", "readings")
STEPS <- split_arg(A[["STEPS"]], paste(ALL_STEPS, collapse = ","))
if (any(!STEPS %in% ALL_STEPS)) stop("STEPS must be among ", paste(ALL_STEPS, collapse = ","))
RELEASE <- "RELEASE-2026"; PRODUCT <- "DP1.30003.001"
API <- "https://data.neonscience.org/api/v0"
lidR::set_lidr_threads(1L); data.table::setDTthreads(1L)   # single-threaded run

## ---- guards: read-only inputs, a separate output root ---------------------
if (!frozen_sealed(ROOT)) stop("No sealed frozen root at ", ROOT)
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
inside <- function(path, dir) {
  p <- normalizePath(path, mustWork = TRUE); q <- normalizePath(dir, mustWork = TRUE)
  p == q || startsWith(p, paste0(q, "/"))
}
if (inside(OUT, ROOT) || (dir.exists(NEON_DIR) && inside(OUT, NEON_DIR)))
  stop("OUT must lie outside the sealed root and the NEON reference directory")
ROOT_TABLES <- file.path(ROOT, c("population.csv", "population_stems.csv", "clip_manifest.csv"))
root_sha <- vapply(ROOT_TABLES, frozen_sha256, character(1))
od <- function(...) { p <- file.path(OUT, ...); dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); p }
write_out <- function(x, name) { write.csv(x, od(name), row.names = FALSE); invisible(x) }
read_out <- function(name) read.csv(file.path(OUT, name), stringsAsFactors = FALSE)
bind <- function(rows) {             # rbind that fills columns a row lacks with NA
  rows <- Filter(function(r) !is.null(r) && nrow(r), rows)
  if (!length(rows)) return(data.frame())
  cols <- unique(unlist(lapply(rows, names)))
  do.call(rbind, lapply(rows, function(r) { for (n in setdiff(cols, names(r))) r[[n]] <- NA; r[cols] }))
}
# Downloads by signed URL; an error message never carries the URL.
fetch_file <- function(url, dest) {
  h <- curl::new_handle(useragent = "lidar-benchmark-preflight", timeout = 3600)
  r <- tryCatch(curl::curl_download(url, dest, quiet = TRUE, handle = h), error = function(e) e)
  if (inherits(r, "error")) {
    unlink(dest)
    stop("Download failed: ", gsub("https?://[^ ']+", "<signed URL>", conditionMessage(r)), call. = FALSE)
  }
  invisible(dest)
}

# Every outside source read: what, where (no signed URL), status, when.
sources_log <- list()
log_source <- function(what, url, status, path = NA_character_, note = NA_character_) {
  sources_log[[length(sources_log) + 1]] <<- data.frame(
    what = what, url = url, status = status, retrieved_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
    sha256 = if (!is.na(path) && file.exists(path)) frozen_sha256(path) else NA_character_,
    note = note, stringsAsFactors = FALSE)
}

## ---- run record; the sealed root must be unchanged -------------------------
finish <- function() {
  if (!identical(unname(vapply(ROOT_TABLES, frozen_sha256, character(1))), unname(root_sha)))
    stop("The sealed root's tables changed during the run")
  if (length(sources_log)) {
    sl <- do.call(rbind, sources_log)
    path <- file.path(OUT, "sources_log.csv")
    if (file.exists(path)) sl <- rbind(read.csv(path, stringsAsFactors = FALSE), sl)
    write.csv(sl, path, row.names = FALSE)
  }
  code <- vapply(c("preflight_repeat_flights.R", "repeat_flight_lib.R", "model_bench_lib.R",
                   "neon_acquisition_lib.R", "neon_spatial_lib.R", "site_extension_lib.R",
                   "neon_reference_support_lib.R"), .find, character(1))
  jsonlite::write_json(list(run_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), sites = SITES,
    steps = STEPS, release = RELEASE, frozen_root = normalizePath(ROOT),
    root_tables = basename(ROOT_TABLES), root_sha256 = unname(root_sha),
    later_months = if (exists("LATER")) as.list(LATER) else NULL, code = basename(code),
    code_md5 = unname(tools::md5sum(code)),
    versions = list(R = R.version.string, lidR = as.character(packageVersion("lidR")),
                    neonUtilities = as.character(packageVersion("neonUtilities")))),
    file.path(OUT, "run_record.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat("Outputs under", OUT, "\n")
}
# A step runs when it is asked for, or when its output is missing and a later
# step is asked for; the run ends after the last step asked for.
LAST_STEP <- max(match(STEPS, ALL_STEPS))
run_step <- function(step, output) {
  if (match(step, ALL_STEPS) > LAST_STEP) { finish(); quit(save = "no") }
  step %in% STEPS || !file.exists(file.path(OUT, output))
}

## ---- the adopted population (read only) -----------------------------------
pop_all <- do.call(rbind, lapply(SITES, function(s) frozen_population(ROOT, s, "adopted")))
stems_all <- read.csv(file.path(ROOT, "population_stems.csv"), stringsAsFactors = FALSE)
stems_all <- stems_all[stems_all$population == "adopted" & stems_all$site %in% SITES, , drop = FALSE]
n_core <- table(factor(stems_all$plotID, levels = pop_all$plotID))
pop_all$n_core_adopted <- as.integer(n_core[pop_all$plotID])

## ---- step products: release months and change logs -----------------------
product_record <- function(p) {
  path <- od("api", paste0("product_", p, ".json"))
  if (!file.exists(path)) {
    url <- paste0(API, "/products/", p)
    r <- rf_api_get(url)
    if (!identical(r$status, 200L)) stop("NEON product record ", p, " HTTP ", r$status)
    writeBin(r$content, path)
    log_source(paste("product record", p), url, r$status, path)
  }
  jsonlite::fromJSON(path, simplifyVector = FALSE)$data
}
release_months <- function(rec, site, release) {
  sc <- Filter(function(s) identical(s$siteCode, site), rec$siteCodes)
  if (!length(sc)) return(character())
  ar <- Filter(function(a) identical(a$release, release), sc[[1]]$availableReleases)
  if (length(ar)) unlist(ar[[1]]$availableMonths) else character()
}
if (run_step("products", "flight_months.csv")) {
  rec <- product_record(PRODUCT)
  for (p in c("DP1.10098.001", "DP1.10111.001")) product_record(p)
  fm <- do.call(rbind, lapply(SITES, function(s) {
    rel <- release_months(rec, s, RELEASE); prov <- release_months(rec, s, "PROVISIONAL")
    data.frame(site = s, month_2021 = RF_FLIGHT21[[s]],
               later_released = paste(rel[as.integer(substr(rel, 1, 4)) > 2021], collapse = ";"),
               later_provisional = paste(prov, collapse = ";"),
               candidates = paste(rf_later_months(rel), collapse = ";"), stringsAsFactors = FALSE)
  }))
  if (any(!nzchar(fm$candidates))) stop("No flight after 2021 in ", RELEASE, " for ",
                                         paste(fm$site[!nzchar(fm$candidates)], collapse = ","))
  write_out(fm, "flight_months.csv")
}
fm <- read_out("flight_months.csv")
fm <- fm[fm$site %in% SITES, , drop = FALSE]

## ---- step listings: archive file lists, choose the later flight -----------
live <- list()     # in-memory listings with signed URLs; never written
listing_path <- function(site, month) od("listings", sprintf("%s_%s.json", site, month))
get_listing <- function(site, month) {
  path <- listing_path(site, month)
  if (!file.exists(path)) {
    live[[paste(site, month)]] <<- neon_released_files(PRODUCT, site, month, RELEASE)
    neon_archive_listing(live[[paste(site, month)]], path)
    log_source(paste("file list", PRODUCT, site, month),
               sprintf("%s/data/%s/%s/%s?release=%s", API, PRODUCT, site, month, RELEASE), 200L, path)
  }
  snap <- jsonlite::read_json(path, simplifyVector = TRUE)
  if (!identical(snap$site, site) || !identical(snap$month, month) || !identical(snap$release, RELEASE))
    stop("Archived file list does not match ", site, " ", month)
  snap
}
url_of <- function(site, month, name) {
  k <- paste(site, month)
  if (is.null(live[[k]])) live[[k]] <<- neon_released_files(PRODUCT, site, month, RELEASE)
  u <- live[[k]]$files$url[live[[k]]$files$name == name]
  if (length(u) != 1L) stop("No unique download for ", name)
  u
}
tiles_of <- function(snap) neon_tile_index(rf_classified_files(snap$files), PRODUCT)
clip_cover <- function(pop, tiles) ext_tile_coverage(pop, tiles)$tiles_listed

if (run_step("listings", "flight_choice.csv")) {
  rows <- list()
  for (i in seq_len(nrow(fm))) {
    s <- fm$site[i]; p <- pop_all[pop_all$site == s, , drop = FALSE]
    cand <- strsplit(fm$candidates[i], ";")[[1]]
    months <- c(fm$month_2021[i], cand)
    cov <- list()
    for (m in months) {
      tl <- tiles_of(get_listing(s, m))
      ok <- clip_cover(p, tl)
      cov[[m]] <- ok
      rows[[length(rows) + 1]] <- data.frame(site = s, month = m,
        role = if (m == fm$month_2021[i]) "2021" else "candidate", listed_tiles = nrow(tl),
        adopted_plots = nrow(p), plots_covered = sum(ok),
        uncovered = paste(p$plotID[!ok], collapse = ";"), stringsAsFactors = FALSE)
    }
    if (length(cand) > 1)
      rows[[length(rows) + 1]] <- data.frame(site = s, month = paste(cand, collapse = "+"),
        role = "union of candidates", listed_tiles = NA, adopted_plots = nrow(p),
        plots_covered = sum(Reduce(`|`, cov[cand])), uncovered = NA, stringsAsFactors = FALSE)
  }
  ch <- do.call(rbind, rows)
  ch$chosen <- FALSE
  for (s in unique(ch$site)) {
    k <- ch$site == s & ch$role == "candidate"
    pick <- rf_choose_month(ch[k, c("month", "plots_covered")])
    ch$chosen[k & ch$month == pick] <- TRUE
  }
  write_out(ch, "flight_choice.csv")
}
ch <- read_out("flight_choice.csv")
LATER <- setNames(ch$month[ch$chosen], ch$site[ch$chosen])
EPOCHS <- do.call(rbind, lapply(SITES, function(s)
  data.frame(site = s, epoch = c("2021", "later"), month = c(RF_FLIGHT21[[s]], LATER[[s]]),
             stringsAsFactors = FALSE)))

## ---- step reports: sensor, payload, dates, datum, settings ---------------
# A report of a file list, downloaded once into reports/<SITE>_<month>/ and
# checked against its listed size and checksum; NULL (logged) when it fails.
get_report <- function(s, m, row) {
  dest <- od("reports", paste0(s, "_", m), row$name)
  if (ext_file_matches(dest, row)) return(dest)
  got <- tryCatch(fetch_file(url_of(s, m, row$name), dest), error = function(e) e)
  if (inherits(got, "error") || !ext_file_matches(dest, row)) {
    log_source(paste("report", s, m, row$name), "signed download URL from the file list (not kept)",
               NA_integer_, note = if (inherits(got, "error")) conditionMessage(got) else "checksum differs")
    return(NULL)
  }
  dest
}
pdf_text <- function(path, layout = FALSE)
  system2("pdftotext", c(if (layout) "-layout", shQuote(path), "-"), stdout = TRUE)
if (run_step("reports", "reports.csv")) {
  if (!nzchar(Sys.which("pdftotext"))) stop("pdftotext is required")
  rows <- list(); set_rows <- list(); sbet_rows <- list()
  for (j in seq_len(nrow(EPOCHS))) {
    s <- EPOCHS$site[j]; m <- EPOCHS$month[j]; e <- EPOCHS$epoch[j]
    files <- get_listing(s, m)$files
    sbet <- sort(files$name[grepl("_SBET_QAQC[.]pdf$", files$name)])
    pdfs <- files[grepl("discrete_lidar.*[.]pdf$", files$name), , drop = FALSE]
    if (!nrow(pdfs)) rows[[length(rows) + 1]] <- data.frame(site = s, epoch = e,
      month = m, file = NA, level = NA, instrument = NA, payload = NA, dates = NA, device = NA,
      datum = NA, output_crs = NA, vertical_correction_m = NA,
      sbet_missions = paste(sub("_SBET_QAQC[.]pdf$", "", sbet), collapse = ";"),
      sha256 = NA, stringsAsFactors = FALSE)
    l1 <- FALSE
    for (k in seq_len(nrow(pdfs))) {
      dest <- get_report(s, m, pdfs[k, , drop = FALSE])
      if (is.null(dest)) next
      txt <- pdf_text(dest)
      st <- rf_report_statement(txt); dt <- rf_report_datum(txt)
      level <- sub(".*_(L[0-9])_.*", "\\1", pdfs$name[k])
      rows[[length(rows) + 1]] <- data.frame(site = s, epoch = e, month = m,
        file = pdfs$name[k], level = level,
        instrument = st$instrument, payload = st$payload, dates = paste(st$dates, collapse = ";"),
        device = rf_report_device(txt), datum = dt$datum, output_crs = dt$output_crs,
        vertical_correction_m = dt$vertical_correction_m,
        sbet_missions = paste(sub("_SBET_QAQC[.]pdf$", "", sbet), collapse = ";"),
        sha256 = frozen_sha256(dest), stringsAsFactors = FALSE)
      if (level == "L1") {
        l1 <- TRUE
        set_rows[[length(set_rows) + 1]] <- data.frame(site = s, epoch = e, month = m,
          file = pdfs$name[k], rf_report_settings(pdf_text(dest, layout = TRUE)), stringsAsFactors = FALSE)
      }
    }
    if (!l1) set_rows[[length(set_rows) + 1]] <- data.frame(site = s, epoch = e, month = m,
      file = "no L1 report in the file list", lines = 0L, stringsAsFactors = FALSE)
    # SBET (trajectory) quality reports: archived, with the flight plans and
    # base stations they name (one mission can serve two sites).
    for (k in which(files$name %in% sbet)) {
      row <- files[k, , drop = FALSE]
      dest <- get_report(s, m, row)
      if (is.null(dest)) next
      sc <- rf_sbet_contents(pdf_text(dest, layout = TRUE))
      sbet_rows[[length(sbet_rows) + 1]] <- data.frame(site = s, epoch = e, month = m, file = row$name,
        size = as.numeric(row$size), crc32c = if (is.null(row$crc32c)) NA_character_ else ext_crc_norm(row$crc32c),
        sha256 = frozen_sha256(dest), flight_plans = sc$flight_plans, base_stations = sc$base_stations,
        stringsAsFactors = FALSE)
    }
  }
  sb <- bind(sbet_rows)
  # The same report (name, size and checksum) in the file lists of other flights.
  id <- paste(sb$file, sb$size, sb$crc32c)
  sb$also_listed_for <- vapply(seq_len(nrow(sb)), function(i) paste(unique(paste(sb$site, sb$month)[
    id == id[i] & paste(sb$site, sb$month) != paste(sb$site[i], sb$month[i])]), collapse = ";"), character(1))
  write_out(sb, "sbet_reports.csv")
  write_out(bind(set_rows), "acquisition_settings.csv")
  write_out(do.call(rbind, rows), "reports.csv")
}
reports <- read_out("reports.csv")
# The flight's instrument: the L3 statement, else any report's statement;
# a statement without a serial number is resolved by protocol amendment 1.
sensor_of <- function(s, e) {
  r <- reports[reports$site == s & reports$epoch == e, , drop = FALSE]
  st <- r[!is.na(r$instrument) & nzchar(r$instrument), , drop = FALSE]
  st <- st[order(st$level != "L3"), , drop = FALSE]
  first <- function(x) { x <- x[!is.na(x) & nzchar(as.character(x))]; if (length(x)) x[1] else NA }
  data.frame(site = s, epoch = e, label = paste(s, r$month[1]),
             instrument = if (nrow(st)) st$instrument[1] else NA_character_,
             payload = if (nrow(st)) st$payload[1] else NA_character_,
             report_dates = if (nrow(st)) st$dates[1] else NA_character_,
             statement_source = if (nrow(st)) st$file[1] else NA_character_,
             missions = first(r$sbet_missions), output_crs = first(r$output_crs),
             vertical_correction_m = first(r$vertical_correction_m), stringsAsFactors = FALSE)
}
sensors <- rf_resolve_instruments(do.call(rbind, lapply(seq_len(nrow(EPOCHS)), function(j)
  sensor_of(EPOCHS$site[j], EPOCHS$epoch[j]))))
sensors$model_stated <- vapply(sensors$instrument, function(i) rf_sensor_split(i)$model, character(1))
sensors$model <- vapply(sensors$instrument_used, function(i) rf_sensor_split(i)$model, character(1))
sensors$unit <- vapply(sensors$instrument_used, function(i) rf_sensor_split(i)$unit, character(1))
write_out(sensors, "flight_sensors.csv")

## ---- step headers: every tile holding an adopted core, both epochs --------
read_header <- function(s, m, row) {
  base <- od("headers", paste0(s, "_", m), row$name)
  hdr_f <- paste0(base, ".hdr"); evlr_f <- paste0(base, ".evlr")
  if (!file.exists(hdr_f)) {
    url <- url_of(s, m, row$name)
    first <- rf_fetch_range(url, 0, RF_HEADER_BYTES - 1)
    h <- rf_las_header(first)
    raw <- if (h$offset_to_points > length(first)) rf_fetch_range(url, 0, h$offset_to_points - 1) else first
    writeBin(as.raw(raw), hdr_f)
    h <- rf_las_header(raw)
    crs <- rf_crs(rf_vlrs(raw, h$header_size, h$n_vlr))
    if (crs$crs_source == "none" && h$n_evlr > 0) {
      ev <- rf_fetch_range(url, h$evlr_start, as.numeric(row$size) - 1)
      if (!is.null(ev)) writeBin(as.raw(ev), evlr_f)
    }
    rm(url)
  }
  raw <- readBin(hdr_f, "raw", file.size(hdr_f))
  h <- rf_las_header(raw)
  v <- rf_vlrs(raw, h$header_size, h$n_vlr)
  if (file.exists(evlr_f)) v <- c(v, rf_vlrs(readBin(evlr_f, "raw", file.size(evlr_f)), 0, h$n_evlr, TRUE))
  list(h = h, crs = rf_crs(v), bytes = file.size(hdr_f) + if (file.exists(evlr_f)) file.size(evlr_f) else 0)
}
local_2021 <- function(s, name) {
  f <- list.files(file.path(NEON_DIR, s, "lidar"), paste0("^", name, "$"), recursive = TRUE, full.names = TRUE)
  if (length(f)) f[1] else NA_character_
}
if (run_step("headers", "tile_headers.csv")) {
  rows <- list()
  for (s in SITES) {
    ct <- rf_core_tiles(pop_all[pop_all$site == s, , drop = FALSE])
    keys <- sort(unique(ct$key))
    for (e in c("2021", "later")) {
      m <- EPOCHS$month[EPOCHS$site == s & EPOCHS$epoch == e]
      tl <- tiles_of(get_listing(s, m))
      for (key in keys) {
        plots <- paste(sort(ct$plotID[ct$key == key]), collapse = ";")
        base <- data.frame(site = s, epoch = e, month = m, key = key, plots = plots,
                           listed = key %in% tl$key, stringsAsFactors = FALSE)
        if (!base$listed) { rows[[length(rows) + 1]] <- base; next }
        row <- tl[tl$key == key, , drop = FALSE]
        rh <- tryCatch(read_header(s, m, row), error = function(e) e)
        if (inherits(rh, "error")) {
          log_source(paste("tile header", s, m, row$name), "signed download URL from the file list (not kept)",
                     NA_integer_, note = conditionMessage(rh))
          rows[[length(rows) + 1]] <- cbind(base, name = row$name, error = conditionMessage(rh))
          next
        }
        out <- cbind(base, name = row$name, listed_size = as.numeric(row$size), bytes_read = rh$bytes,
                     rf_header_row(rh$h, rh$crs))
        out$header_matches_local <- NA
        if (e == "2021") {
          loc <- local_2021(s, row$name)
          if (!is.na(loc)) {
            hb <- readBin(file.path(OUT, "headers", paste0(s, "_", m), paste0(row$name, ".hdr")), "raw", 1e6)
            out$header_matches_local <- file.size(loc) == as.numeric(row$size) &&
              identical(readBin(loc, "raw", length(hb)), hb)
          }
        }
        rows[[length(rows) + 1]] <- out
      }
    }
  }
  write_out(bind(rows), "tile_headers.csv")
}
th <- read_out("tile_headers.csv")

# Header method on 2021 against the sealed clip manifest (native clips).
cm <- frozen_clip_manifest(ROOT)
cm <- cm[cm$rung == "native", c("site", "plot", "status", "pdens", "frdens")]
hc <- pop_all[, c("site", "plotID", "plotType", "easting", "northing")]
hc$key <- rf_centre_key(hc$easting, hc$northing)
h21 <- th[th$epoch == "2021" & th$listed, c("site", "key", "all_density", "first_density")]
hc <- merge(hc, h21, by = c("site", "key"), all.x = TRUE)
hc <- merge(hc, setNames(cm, c("site", "plotID", "clip_status", "clip_pdens", "clip_frdens")),
            by = c("site", "plotID"), all.x = TRUE)
hc$ratio_all <- hc$all_density / hc$clip_pdens
hc$ratio_first <- hc$first_density / hc$clip_frdens
write_out(hc[order(hc$site, hc$plotID), ], "header_check_2021.csv")

## ---- step fulltile: one later tile per site, beside its 2021 tile ---------
measure_tile <- function(path, plots, label) {
  raw <- readBin(path, "raw", RF_HEADER_BYTES)
  hh <- rf_las_header(raw)
  las <- lidR::readLAS(path, select = "xyzrcatsw")
  D <- las@data; rm(las)
  sa <- if ("ScanAngle" %in% names(D)) D$ScanAngle else D$ScanAngleRank
  noise <- D$Classification %in% RF_NOISE
  flag <- function(n) if (n %in% names(D)) D[[n]] %in% TRUE else rep(FALSE, nrow(D))
  synth <- flag("Synthetic_flag"); withheld <- flag("Withheld_flag")
  cls <- table(D$Classification)
  dates <- rf_gps_dates(D$gpstime, hh$adjusted_gps)
  per <- do.call(rbind, lapply(seq_len(nrow(plots)), function(i) {
    p <- plots[i, ]
    k <- abs(D$X - p$easting) <= p$core_half & abs(D$Y - p$northing) <= p$core_half
    kept <- rf_core_density(D$X[!noise], D$Y[!noise], D$ReturnNumber[!noise], p$easting, p$northing, p$core_half)
    all <- rf_core_density(D$X, D$Y, D$ReturnNumber, p$easting, p$northing, p$core_half)
    data.frame(plotID = p$plotID, plotType = p$plotType, core_half = p$core_half,
               first_density = kept[["first"]], all_density = kept[["all"]],
               first_density_with_noise = all[["first"]], all_density_with_noise = all[["all"]],
               noise_points = sum(k & noise), synthetic_points = sum(k & synth),
               withheld_points = sum(k & withheld), core_points = sum(k), merged_share = rf_merged_share(D$gpstime[k], D$ReturnNumber[k]),
               scan_min = if (any(k)) min(sa[k]) else NA, scan_max = if (any(k)) max(sa[k]) else NA,
               stringsAsFactors = FALSE)
  }))
  summ <- data.frame(file = basename(path), n_points = nrow(D), las_version = hh$version,
    point_format = hh$point_format, gps_time = if (hh$adjusted_gps) "adjusted standard" else "GPS week",
    noise_share = mean(noise), synthetic_points = sum(synth), withheld_points = sum(withheld),
    scan_min = min(sa), scan_max = max(sa),
    merged_share = rf_merged_share(D$gpstime, D$ReturnNumber),
    classes = paste(names(cls), as.numeric(cls), sep = ":", collapse = ";"),
    gps_dates = paste(dates$date, dates$points, sep = ":", collapse = ";"), stringsAsFactors = FALSE)
  rm(D); gc(verbose = FALSE)
  list(plots = cbind(epoch = label, per), summary = cbind(epoch = label, summ))
}
if (run_step("fulltile", "full_tile_summary.csv")) {
  prow <- list(); srow <- list()
  for (s in SITES) {
    p <- pop_all[pop_all$site == s, , drop = FALSE]
    inv <- data.frame(plotID = p$plotID, easting = p$easting, northing = p$northing,
                      core_half = p$core_half, admitted = TRUE, n_core = p$n_core_adopted)
    mL <- LATER[[s]]; m21 <- RF_FLIGHT21[[s]]
    tlL <- tiles_of(get_listing(s, mL)); tl21 <- tiles_of(get_listing(s, m21))
    pick <- ext_header_tile(inv, listed = intersect(tlL$key, tl21$key))
    rule <- "most adopted clips wholly in one tile listed in both epochs"
    if (is.null(pick)) {
      ct <- rf_core_tiles(p); ct <- ct[ct$key %in% intersect(tlL$key, tl21$key), ]
      tab <- sort(table(ct$key), decreasing = TRUE)
      pick <- list(key = names(tab)[1], plots = ct$plotID[ct$key == names(tab)[1]])
      rule <- "most adopted cores in one tile listed in both epochs"
    }
    inside_one <- vapply(seq_len(nrow(p)), function(i)
      identical(neon_required_tiles(p$easting[i], p$northing[i], p$core_half[i]), pick$key), logical(1))
    plots <- p[inside_one, c("plotID", "plotType", "easting", "northing", "core_half")]
    rowL <- tlL[tlL$key == pick$key, , drop = FALSE]
    destL <- od("tiles", s, rowL$name)
    if (!ext_file_matches(destL, rowL)) {
      fetch_file(url_of(s, mL, rowL$name), destL)
      log_source(paste("full tile", s, mL, rowL$name), "signed download URL from the file list (not kept)",
                 200L, destL)
    }
    verifiedL <- ext_file_matches(destL, rowL)
    if (!verifiedL) stop("Downloaded tile does not match its listing: ", rowL$name)
    row21 <- tl21[tl21$key == pick$key, , drop = FALSE]
    loc <- local_2021(s, row21$name)
    if (is.na(loc)) stop("The 2021 tile ", row21$name, " is not on disk under ", NEON_DIR)
    verified21 <- ext_file_matches(loc, row21)
    for (e in c("later", "2021")) {
      mt <- measure_tile(if (e == "later") destL else loc, plots, e)
      prow[[paste(s, e)]] <- cbind(site = s, key = pick$key, mt$plots)
      srow[[paste(s, e)]] <- cbind(site = s, key = pick$key, month = if (e == "later") mL else m21,
        choice_rule = rule, adopted_cores_in_tile = nrow(plots),
        verified_against_listing = if (e == "later") verifiedL else verified21, mt$summary)
    }
  }
  fp <- do.call(rbind, prow)
  fp <- merge(fp, setNames(cm, c("site", "plotID", "clip_status", "clip_pdens", "clip_frdens")),
              by = c("site", "plotID"), all.x = TRUE)
  fp$clip_pdens[fp$epoch != "2021"] <- NA; fp$clip_frdens[fp$epoch != "2021"] <- NA
  write_out(fp[order(fp$site, fp$plotID, fp$epoch), ], "full_tile_plots.csv")
  write_out(do.call(rbind, srow), "full_tile_summary.csv")
}

## ---- step census: woody vegetation between the flights --------------------
census_data <- function(s) {
  vf <- od("census", paste0(s, "_vst.rds")); sf_ <- od("census", paste0(s, "_sim.rds"))
  if (!file.exists(vf)) {
    options(timeout = 1200)
    v <- suppressMessages(neonUtilities::loadByProduct(dpID = "DP1.10098.001", site = s,
      package = "basic", include.provisional = TRUE, check.size = FALSE, progress = FALSE,
      token = neon_token()))
    saveRDS(v, vf)
    log_source(paste("woody vegetation", s), sprintf("%s/products/DP1.10098.001 (all months, provisional included)", API),
               200L, vf)
  }
  if (!file.exists(sf_)) {
    sm <- tryCatch(suppressMessages(neonUtilities::loadByProduct(dpID = "DP1.10111.001", site = s,
      package = "basic", include.provisional = TRUE, check.size = FALSE, progress = FALSE,
      token = neon_token())), error = function(e) e)
    if (inherits(sm, "error")) {
      log_source(paste("site management", s), sprintf("%s/products/DP1.10111.001", API), NA_integer_,
                 note = conditionMessage(sm))
      sm <- list()
    }
    saveRDS(sm, sf_)
  }
  list(vst = readRDS(vf), sim = readRDS(sf_))
}
month_end <- function(m) seq(as.Date(paste0(m, "-01")), by = "month", length.out = 2)[2] - 1
RELEASED <- function(x) x[!x$release %in% "PROVISIONAL", , drop = FALSE]

# Plot-level management events of the site management product: rows whose
# location names the plot, overlapping the window. Site-wide rows are context.
sim_events <- function(sim, s, plots, start, end) {
  ev <- sim$sim_eventData
  if (is.null(ev) || !nrow(ev)) return(list(plot = data.frame(), site = data.frame()))
  ev <- as.data.frame(ev)
  st <- as.Date(substr(as.character(ev$startDate), 1, 10))
  en <- as.Date(substr(as.character(ev$endDate), 1, 10)); en[is.na(en)] <- st[is.na(en)]
  loc <- if ("locationID" %in% names(ev)) as.character(ev$locationID) else rep(NA_character_, nrow(ev))
  w <- !is.na(st) & en >= start & st <= max(end)
  keep <- intersect(c("locationID", "startDate", "endDate", "eventType", "methodTypeChoice",
                      "release", "remarks"), names(ev))
  # A row counts for a plot when it names any sampling location carrying the
  # plot ID (protocol amendment 2: an implementation choice).
  named <- lapply(plots, function(p) vapply(loc, function(l) rf_named_locations(p, l), "", USE.NAMES = FALSE))
  hit <- lapply(seq_along(plots), function(i) which(w & nzchar(named[[i]]) & st <= end[[plots[i]]]))
  pl <- bind(lapply(seq_along(plots), function(i) if (length(hit[[i]]))
    data.frame(site = s, plotID = plots[i], named_locations = named[[i]][hit[[i]]],
               ev[hit[[i]], setdiff(keep, "locationID"), drop = FALSE], stringsAsFactors = FALSE)))
  site_rows <- which(w & !grepl("_[0-9]{3}", loc))
  list(plot = pl, site = if (length(site_rows)) data.frame(site = s, ev[site_rows, keep, drop = FALSE]) else data.frame())
}

if (run_step("census", "plot_reference.csv")) {
  ev_rows <- list(); st_rows <- list(); ref_rows <- list(); dist_rows <- list(); simp <- list(); sims <- list()
  for (s in SITES) {
    cd <- census_data(s)
    ai <- as.data.frame(cd$vst$vst_apparentindividual); pp <- as.data.frame(cd$vst$vst_perplotperyear)
    p <- pop_all[pop_all$site == s, , drop = FALSE]
    st <- stems_all[stems_all$site == s, c("plotID", "individualID")]
    st <- st[!duplicated(st$individualID), , drop = FALSE]
    gt <- read.csv(file.path(NEON_DIR, s, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
    st$meas_year <- gt$meas_year[match(st$individualID, gt$individualID)]
    st$ref_date <- rf_reference_dates(RELEASED(ai), st)   # date of each stem's scored record
    start <- as.Date(paste0(RF_FLIGHT21[[s]], "-01")); mL <- LATER[[s]]
    later_start <- as.Date(paste0(mL, "-01"))
    yearL <- as.integer(substr(mL, 1, 4))
    # The 2021 flight's last mission date (L3 report), against which a
    # reference measured afterwards is dated.
    d21 <- sensors$report_dates[sensors$site == s & sensors$epoch == "2021"]
    flight21 <- max(as.Date(substr(strsplit(d21, ";")[[1]], 1, 8), format = "%Y%m%d"))
    # Size at the 2021 flight of stems whose reference postdates it.
    st$max_dbh_at_flight21 <- rf_max_dbh_before(RELEASED(ai), st$individualID, flight21)
    # Census events of the adopted plots after the 2021 flight.
    pd <- as.Date(substr(as.character(pp$date), 1, 10))
    e <- pp[pp$plotID %in% p$plotID & !is.na(pd) & pd >= start, , drop = FALSE]
    if (nrow(e)) ev_rows[[s]] <- data.frame(site = s, e[, intersect(c("plotID", "eventID", "date",
      "eventType", "dataCollected", "samplingImpractical", "totalSampledAreaTrees", "release"),
      names(e))], stringsAsFactors = FALSE)
    for (data_set in c("released", "with provisional")) {
      a <- if (data_set == "released") RELEASED(ai) else ai
      days <- rf_tree_days(a, st$individualID)
      sc <- rf_stem_changes(days, st, start, later_start)
      st_rows[[paste(s, data_set)]] <- data.frame(site = s, data = data_set, sc, stringsAsFactors = FALSE)
      conf <- rf_confirming_census(days, st, yearL)
      end <- setNames(rf_window_end(mL, conf$confirm_last), conf$plotID)
      dist <- rf_plot_disturbance(a, conf$plotID, start, end)
      se <- sim_events(if (data_set == "released") lapply(cd$sim, function(x)
        if (is.data.frame(x) && "release" %in% names(x)) RELEASED(as.data.frame(x)) else x) else cd$sim,
        s, conf$plotID, start, end)
      if (nrow(se$plot)) simp[[paste(s, data_set)]] <- cbind(data = data_set, se$plot)
      if (nrow(se$site)) sims[[paste(s, data_set)]] <- cbind(data = data_set, se$site)
      n_sim <- if (nrow(se$plot)) table(factor(se$plot$plotID, levels = conf$plotID)) else
        setNames(rep(0L, nrow(conf)), conf$plotID)
      pe <- if (nrow(e)) e[if (data_set == "released") !e$release %in% "PROVISIONAL" else TRUE, , drop = FALSE] else e
      remeasured <- vapply(conf$plotID, function(q) any(pe$plotID == q &
        as.integer(substr(pe$date, 1, 4)) >= yearL), logical(1))
      r <- merge(conf, dist, by = "plotID")
      r$sim_plot_events <- as.integer(n_sim[r$plotID])
      r$undisturbed <- r$remark_records == 0 & r$removed_individuals == 0 &
        r$burned_individuals == 0 & r$sim_plot_events == 0
      r$confirmed <- r$undisturbed & !is.na(r$n_live_confirm) & r$n_live_confirm >= RF_MIN_LIVE
      r$remeasured_from_later_year <- remeasured[r$plotID]
      r$confirm_data_collected <- if (nrow(e)) e$dataCollected[match(paste(r$plotID, r$confirming_event),
        paste(e$plotID, e$eventID))] else NA_character_
      # What the rule rests on (amendment 2): stems whose reference comes from
      # the confirming census, and the stricter count of stems measured
      # before the later flight's year and recorded live again.
      r <- merge(r, rf_reference_sensitivity(days, st, conf, yearL), by = "plotID")
      r$strict_confirmed <- r$undisturbed & r$n_strict >= RF_MIN_LIVE
      rd <- do.call(rbind, lapply(r$plotID, function(q) {
        x <- st$ref_date[st$plotID == q]; x <- x[!is.na(x)]
        yrs <- as.numeric(x - flight21) / 365.25
        late <- st$plotID == q & !is.na(st$ref_date) & st$ref_date > flight21
        pre <- st$max_dbh_at_flight21[late]
        data.frame(plotID = q, stems_below10_at_flight21 = sum(!is.na(pre) & pre < 10),
                   stems_unrecorded_at_flight21 = sum(is.na(pre)),
                   ref_first = if (length(x)) as.character(min(x)) else NA,
                   ref_last = if (length(x)) as.character(max(x)) else NA,
                   stems_dated = length(x), stems_ref_after_flight21 = sum(x > flight21),
                   years_flight21_to_ref_min = if (length(x)) min(yrs) else NA,
                   years_flight21_to_ref_max = if (length(x)) max(yrs) else NA, stringsAsFactors = FALSE)
      }))
      r <- merge(r, rd, by = "plotID")
      r <- merge(p[, c("plotID", "plotType", "n_core_adopted")], r, by = "plotID")
      ref_rows[[paste(s, data_set)]] <- data.frame(site = s, data = data_set, later_month = mL, r,
                                                   stringsAsFactors = FALSE)
    }
  }
  write_out(bind(ev_rows), "census_events.csv")
  write_out(bind(st_rows), "stem_status.csv")
  write_out(bind(ref_rows), "plot_reference.csv")
  write_out(bind(simp), "management_plot_events.csv")
  write_out(bind(sims), "management_site_events.csv")
}

## ---- step sampled_area: released against corrected values -----------------
PP_FIELDS <- c("subplotsSampled", "totalSampledAreaTrees", "samplingImpractical", "dataCollected",
               "samplingProtocolVersion", "dataQF", "eventType", "date", "namedLocation")
vst_month_files <- function(s, m, release, role = "event month") {
  url <- sprintf("%s/data/DP1.10098.001/%s/%s%s", API, s, m,
                 if (is.na(release)) "" else paste0("?release=", release))
  r <- rf_api_get(url)
  out <- data.frame(site = s, month = m, role = role,
                    asked_release = if (is.na(release)) "(none)" else release,
                    url = url, status = r$status, served_release = NA_character_,
                    perplot_file = NA_character_, perplot_size = NA_real_, perplot_checksum = NA_character_,
                    response_detail = NA_character_, error = r$error, stringsAsFactors = FALSE)
  if (!is.na(r$status) && r$status != 200L && length(r$content)) {
    j <- tryCatch(jsonlite::fromJSON(rawToChar(r$content)), error = function(e) NULL)
    out$response_detail <- if (!is.null(j$error$detail)) paste(j$error$detail,
      "Valid releases:", paste(j$data$validReleases, collapse = ", ")) else substr(rawToChar(r$content), 1, 300)
  }
  if (identical(r$status, 200L)) {
    dd <- jsonlite::fromJSON(rawToChar(r$content))$data
    out$served_release <- if (is.null(dd$release)) NA_character_ else dd$release
    f <- dd$files
    k <- grepl("vst_perplotperyear", f$name) & grepl("basic", f$name)
    if (any(k)) {
      f <- f[k, , drop = FALSE][1, ]
      out$perplot_file <- f$name; out$perplot_size <- as.numeric(f$size)
      out$perplot_checksum <- if (!is.null(f$crc32c) && !is.na(f$crc32c)) paste0("crc32c:", f$crc32c) else
        if (!is.null(f$md5) && !is.na(f$md5)) paste0("md5:", f$md5) else NA_character_
    }
  }
  out
}
if (run_step("sampled_area", "sampled_area_events.csv")) {
  decl <- list.files(file.path(.ROOT, "docs"), "^census-support-declaration-.*[.]json$", full.names = TRUE)
  adm <- bind(lapply(decl, function(f) { j <- jsonlite::read_json(f, simplifyVector = TRUE)
    data.frame(source = basename(f), as.data.frame(j$admitted)[, c("site", "plot", "event")],
               stringsAsFactors = FALSE) }))
  ev_rows <- list(); cmp_rows <- list(); q_rows <- list()
  for (s in SITES) {
    cd <- census_data(s)
    ai <- as.data.frame(cd$vst$vst_apparentindividual); pp <- as.data.frame(cd$vst$vst_perplotperyear)
    gt <- read.csv(file.path(NEON_DIR, s, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
    st <- stems_all[stems_all$site == s, , drop = FALSE]
    gt <- gt[paste(gt$plotID, gt$individualID) %in% paste(st$plotID, st$individualID), , drop = FALSE]
    pc <- pop_all[pop_all$site == s, c("plotID", "plotType", "easting", "northing")]
    hs <- neon_historical_support(gt, pc, list(vst_apparentindividual = RELEASED(ai),
                                               vst_perplotperyear = RELEASED(pp)), s)
    a <- adm[adm$site == s, , drop = FALSE]
    events <- rbind(data.frame(plotID = hs$plot, eventID = hs$event_id,
                               basis = "scored measurement of adopted stems", stems = hs$n_historical_core),
                    if (nrow(a)) data.frame(plotID = a$plot, eventID = a$event,
                                            basis = paste("admitted in", a$source), stems = NA))
    ev_rows[[s]] <- data.frame(site = s, events, stringsAsFactors = FALSE)
    keys <- unique(events[events$eventID != "unresolved", c("plotID", "eventID")])
    fields <- c(PP_FIELDS, grep("^nestedSubplotArea|^totalSampledArea|Present$", names(pp), value = TRUE))
    fields <- unique(fields)
    rel <- merge(keys, RELEASED(pp), by = c("plotID", "eventID"))
    cor <- merge(keys, pp[pp$release %in% "PROVISIONAL", , drop = FALSE], by = c("plotID", "eventID"))
    cmp_rows[[s]] <- data.frame(site = s, rf_compare_fields(rel, cor, fields), stringsAsFactors = FALSE)
    months <- sort(unique(substr(as.character(rel$date), 1, 7)))
    for (m in months) for (r in c("PROVISIONAL", NA, RELEASE)) q_rows[[length(q_rows) + 1]] <- vst_month_files(s, m, r)
    keys_missing <- nrow(keys) - nrow(unique(rel[, c("plotID", "eventID")]))
    if (keys_missing) message(s, ": ", keys_missing, " events have no released plot record")
  }
  # Positive control: a month that is provisional, asked both ways.
  vrec <- product_record("DP1.10098.001")
  for (s in SITES) {
    pm <- release_months(vrec, s, "PROVISIONAL")
    if (length(pm)) for (r in c("PROVISIONAL", NA))
      q_rows[[length(q_rows) + 1]] <- vst_month_files(s, max(pm), r, role = "control: provisional month")
  }
  q <- bind(q_rows)
  # Does the endpoint without a release serve the released file of each month?
  q$same_file_as_release <- NA
  for (i in which(q$asked_release == "(none)" & q$role == "event month")) {
    j <- which(q$site == q$site[i] & q$month == q$month[i] & q$asked_release == RELEASE)
    if (length(j)) q$same_file_as_release[i] <- identical(q$perplot_file[i], q$perplot_file[j]) &&
      identical(q$perplot_checksum[i], q$perplot_checksum[j])
  }
  write_out(bind(ev_rows), "sampled_area_event_list.csv")
  write_out(bind(cmp_rows), "sampled_area_events.csv")
  write_out(q, "sampled_area_queries.csv")
}

## ---- step readings: the declared rule -------------------------------------
if (run_step("readings", "site_readings.csv")) {
  ref <- read_out("plot_reference.csv")
  rows <- list()
  for (s in SITES) {
    t <- th[th$site == s & th$listed %in% TRUE, , drop = FALSE]
    both <- intersect(t$key[t$epoch == "2021"], t$key[t$epoch == "later"])
    med <- function(e, col) median(t[[col]][t$epoch == e & t$key %in% both])
    sn <- sensors[sensors$site == s, , drop = FALSE]
    s21 <- sn[sn$epoch == "2021", ]; sL <- sn[sn$epoch == "later", ]
    f21 <- if (length(both)) med("2021", "first_density") else NA
    fL <- if (length(both)) med("later", "first_density") else NA
    a21 <- if (length(both)) med("2021", "all_density") else NA
    aL <- if (length(both)) med("later", "all_density") else NA
    flight <- rf_flight_reading(s21$model, sL$model, f21, fL)
    flight_declared <- rf_flight_reading(s21$model_stated, sL$model_stated, f21, fL)
    epsg <- function(e) paste(sort(unique(t$horizontal_epsg[t$epoch == e])), collapse = ";")
    vert <- function(e) { v <- unique(na.omit(c(t$vertical_epsg[t$epoch == e], t$vertical_name[t$epoch == e])))
      if (length(v)) paste(v, collapse = ";") else "not declared" }
    rr <- lapply(c("released", "with provisional"), function(ds)
      rf_reference_reading(ref[ref$site == s & ref$data == ds, , drop = FALSE]))
    dec <- rf_site_decision(flight, rr[[1]]$reading)
    # Sensitivity added after the results (amendment 2): the stricter count of
    # stems measured before the later flight's year and recorded live again.
    rel <- ref[ref$site == s & ref$data == "released", , drop = FALSE]
    strict <- rf_reference_reading(data.frame(undisturbed = rel$strict_confirmed,
                                              n_live_confirm = ifelse(rel$strict_confirmed, rel$n_strict, NA)))
    dec_strict <- rf_site_decision(flight, strict$reading)
    rows[[s]] <- data.frame(site = s, month_2021 = RF_FLIGHT21[[s]], month_later = LATER[[s]],
      instrument_2021 = s21$instrument, model_2021 = s21$model, unit_2021 = s21$unit,
      payload_2021 = s21$payload, dates_2021 = s21$report_dates,
      instrument_later = sL$instrument, instrument_later_used = sL$instrument_used,
      instrument_later_source = sL$instrument_source, model_later = sL$model, unit_later = sL$unit,
      payload_later = sL$payload, dates_later = sL$report_dates,
      vertical_correction_2021 = s21$vertical_correction_m,
      vertical_correction_later = sL$vertical_correction_m,
      output_crs_2021 = s21$output_crs, output_crs_later = sL$output_crs,
      epsg_2021 = epsg("2021"), epsg_later = epsg("later"),
      vertical_2021 = vert("2021"), vertical_later = vert("later"),
      core_tiles = length(unique(th$key[th$site == s])), tiles_both = length(both),
      first_density_2021 = f21, first_density_later = fL, first_ratio = fL / f21,
      all_density_2021 = a21, all_density_later = aL, all_ratio = aL / a21,
      flight_reading = flight, flight_reading_original_wording = flight_declared,
      rungs_both_support = if (flight == "different density")
        paste(rf_supported_rungs(a21, aL), collapse = ";") else NA_character_,
      plots_confirmed_released = rr[[1]]$plots_confirmed, reference_released = rr[[1]]$reading,
      plots_confirmed_with_provisional = rr[[2]]$plots_confirmed,
      reference_with_provisional = rr[[2]]$reading,
      plots_needing_own_census = sum(rel$confirmed & rel$needs_own),
      plots_strict = strict$plots_confirmed, reference_strict = strict$reading,
      decision = dec$decision, reason = dec$reason,
      decision_strict = dec_strict$decision, stringsAsFactors = FALSE)
  }
  sr <- do.call(rbind, rows)
  write_out(sr, "site_readings.csv")
  print(sr[, c("site", "month_later", "model_2021", "model_later", "first_density_2021",
               "first_density_later", "first_ratio", "flight_reading", "plots_confirmed_released",
               "reference_released", "decision")], row.names = FALSE)
}

finish()
