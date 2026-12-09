#!/usr/bin/env Rscript
.bs_ofile <- tryCatch(sys.frame(1)$ofile, error = function(e) NULL)
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (!is.null(.bs_ofile) && length(.bs_ofile) && nzchar(.bs_ofile))
    file.path(dirname(.bs_ofile), "bootstrap.R"),
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])),
                                  "bootstrap.R"),
  file.path("scripts", "bootstrap.R"),
  file.path("..", "..", "scripts", "bootstrap.R"),
  file.path(getwd(), "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found", call. = FALSE)
source(bs[1]); rm(bs, .bs_ofile, .bs_file)

# Download of the TEMPL files the airborne crown-label audit needs
# (docs/templ-crown-audit-protocol.md, section Download): per plot the airborne
# cloud, its per-tree files and the field table, fetched one by one from the
# Data-to-Science catalogue's paths (https://stac.d2s.org/templ/<path>), never
# the 15.6 GB archive. The drone and backpack clouds and the tree models are
# not fetched.
#
# Every run first reads the archive's central directory by HTTP range requests
# (no member data) and writes it to <RAW>/../archive_listing.csv (name, bytes,
# compressed, crc32, method, date, offset), with the catalogue's items response
# as <RAW>/../stac_items.json; the audit joins platforms on that listing.
#
# Two modes.
#   PIN=<json>  builds the pinned list: for each file the catalogue lists for
#               the audit, the size must equal both the catalogue's and the
#               archive member's, and the CRC-32 the archive member's; the
#               SHA-256 is then computed, and the list is written to <json>
#               with the access date. This is how docs/templ-release-files.json
#               was made.
#   (default)   brings RAW up to the pinned list FILES: a file present with the
#               pinned size, CRC-32 and SHA-256 is kept; otherwise it is fetched
#               and checked against all three. The pinned values must also
#               agree with the archive's listing.
# A download goes to <file>.part in its folder and is renamed only once it
# verifies; a file gets three attempts and the .part file is removed after a
# failed one. The manifest <RAW>/../download_manifest.csv is written only when
# every file verifies; one left by an earlier run is removed first. Requests
# carry a generic client name ("research-client") and nothing else about the
# user or the machine. Nothing is redistributed by the repository.
#
# Usage:
#   Rscript scripts/download_external_templ.R [RAW=<dir>] [FILES=<json>]
#   Rscript scripts/download_external_templ.R PIN=<json> [RAW=<dir>]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/templ/raw,
#           FILES = docs/templ-release-files.json of the repository.
source(.find("templ_lib.R"))

TEMPL_UA <- "research-client"

# The default fetcher: url to dest over HTTPS, following redirects; stops
# unless the final status is 200. It stops a stalled transfer, not a slow one.
templ_curl_fetch <- function(url, dest) {
  h <- curl::new_handle(useragent = TEMPL_UA, followlocation = TRUE, connecttimeout = 60,
                        low_speed_limit = 1000, low_speed_time = 120)
  r <- curl::curl_fetch_disk(url, dest, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("HTTP status %s", r$status_code), call. = FALSE)
  invisible(dest)
}

# A range fetcher over url: function(from, to) -> raw (0-based, inclusive).
templ_range_fetcher <- function(url) {
  function(from, to) {
    h <- curl::new_handle(useragent = TEMPL_UA, followlocation = TRUE, connecttimeout = 60)
    curl::handle_setheaders(h, Range = sprintf("bytes=%.0f-%.0f", from, to))
    r <- curl::curl_fetch_memory(url, handle = h)
    if (!identical(as.integer(r$status_code), 206L))
      stop(sprintf("templ: range request answered HTTP %s", r$status_code), call. = FALSE)
    if (length(r$content) != to - from + 1)
      stop("templ: range request returned the wrong number of bytes", call. = FALSE)
    r$content
  }
}

# Size the server gives for url (a HEAD request).
templ_remote_size <- function(url) {
  h <- curl::new_handle(useragent = TEMPL_UA, followlocation = TRUE, nobody = TRUE)
  r <- curl::curl_fetch_memory(url, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("templ: HEAD %s answered HTTP %s", url, r$status_code), call. = FALSE)
  hd <- curl::parse_headers_list(r$headers)
  as.numeric(hd[["content-length"]])
}

# The catalogue's items response as a parsed list, saved to dest first.
templ_fetch_items <- function(dest, fetch = templ_curl_fetch) {
  fetch(TEMPL_STAC_ITEMS, dest)
  jsonlite::fromJSON(dest, simplifyVector = FALSE)
}

# The archive's listing, relative to its root folder: data.frame path, bytes,
# crc32, date (directories dropped), saved as CSV to dest.
templ_fetch_listing <- function(dest, range_fetch = templ_range_fetcher(TEMPL_ARCHIVE_URL),
                                total = templ_remote_size(TEMPL_ARCHIVE_URL)) {
  z <- templ_zip_listing(range_fetch, total)
  utils::write.csv(z, dest, row.names = FALSE)
  z <- z[!endsWith(z$name, "/") & startsWith(z$name, TEMPL_ARCHIVE_ROOT), , drop = FALSE]
  data.frame(path = substring(z$name, nchar(TEMPL_ARCHIVE_ROOT) + 1L), bytes = z$bytes,
             crc32 = z$crc32, date = z$date, stringsAsFactors = FALSE)
}

# What failed in a check of one file against expected bytes, crc32 and
# (optionally) sha256: "" when it verifies.
.templ_problem <- function(path, bytes, crc32, sha256 = NA_character_) {
  if (!file.exists(path)) return("absent")
  bad <- c(size = !isTRUE(file.size(path) == bytes), crc32 = !isTRUE(templ_crc32(path) == crc32),
           sha256 = !is.na(sha256) &&
             !isTRUE(digest::digest(file = path, algo = "sha256") == sha256))
  if (any(bad)) paste(paste(names(bad)[bad], "differ"), collapse = ", ") else ""
}

# One file into raw/<path>: fetched to <path>.part, checked, renamed. Returns
# "" on success, else the last attempt's problem.
.templ_dl_one <- function(raw, path, bytes, crc32, sha256, fetch, attempts, pause) {
  dest <- file.path(raw, path); part <- paste0(dest, ".part")
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(part), add = TRUE)
  problem <- "no attempt"
  for (k in seq_len(attempts)) {
    if (k > 1L && pause > 0) Sys.sleep(pause)
    unlink(part)
    got <- tryCatch({ fetch(paste0(TEMPL_FILE_BASE, path), part); "" },
                    error = function(e) paste("fetch failed:", conditionMessage(e)))
    if (!nzchar(got)) {
      got <- .templ_problem(part, bytes, crc32, sha256)
      if (!nzchar(got)) {
        if (file.rename(part, dest)) return("") else got <- "could not rename the download"
      }
    }
    problem <- got
    message(sprintf("templ: %s, attempt %d of %d: %s", path, k, attempts, problem))
  }
  problem
}

# Brings raw up to `files` (path, bytes, crc32, sha256; sha256 NA while
# pinning) and returns them with a status column; stops naming every file that
# failed after its attempts.
templ_download <- function(raw, files, fetch = templ_curl_fetch, attempts = 3L, pause = 5) {
  dir.create(raw, recursive = TRUE, showWarnings = FALSE)
  status <- character(nrow(files)); problems <- character()
  for (i in seq_len(nrow(files))) {
    f <- files[i, , drop = FALSE]
    if (!nzchar(.templ_problem(file.path(raw, f$path), f$bytes, f$crc32, f$sha256))) {
      status[i] <- "present"; next
    }
    p <- .templ_dl_one(raw, f$path, f$bytes, f$crc32, f$sha256, fetch, attempts, pause)
    if (nzchar(p)) problems[[f$path]] <- p else status[i] <- "downloaded"
  }
  if (length(problems))
    stop(sprintf("templ: %d of %d files failed after %d attempts each (no manifest written): %s",
                 length(problems), nrow(files), attempts,
                 paste(sprintf("%s (%s)", names(problems), problems), collapse = "; ")),
         call. = FALSE)
  files$status <- status
  files
}

# The files to pin: the catalogue's audit assets joined to the archive's
# listing; stops when a file is missing from the archive or its sizes differ.
templ_pin_candidates <- function(items, listing) {
  a <- templ_audit_assets(templ_stac_assets(items))
  k <- match(a$path, listing$path)
  if (anyNA(k)) stop("templ: not in the archive: ", paste(a$path[is.na(k)], collapse = ", "),
                     call. = FALSE)
  bad <- is.na(a$bytes) | a$bytes != listing$bytes[k]
  if (any(bad)) stop("templ: catalogue and archive sizes differ for ",
                     paste(a$path[bad], collapse = ", "), call. = FALSE)
  data.frame(path = a$path, bytes = a$bytes, crc32 = listing$crc32[k], sha256 = NA_character_,
             stringsAsFactors = FALSE)
}

# Writes the pinned list (one line per file, as docs/newfor-release-files.json).
templ_write_pin <- function(files, dest, listed, archive_bytes, catalogue_archive_bytes) {
  esc <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
  head <- c(
    "{",
    sprintf('  "doi": %s,', esc(TEMPL_DOI)),
    sprintf('  "title": %s,', esc("TEMPL: Temperate Forest Multiplatform LiDAR")),
    sprintf('  "published": %s,', esc("2026-07-24")),
    sprintf('  "version": %s,', esc("none stated")),
    sprintf('  "licence": %s,', esc(paste("CC-BY-4.0 as stated by the catalogue's collection",
                                         "record; the DataCite rights field holds a placeholder"))),
    sprintf('  "catalogue": %s,', esc(TEMPL_STAC_ITEMS)),
    sprintf('  "listed": %s,', esc(listed)),
    sprintf('  "download": %s,', esc(paste0(TEMPL_FILE_BASE, "<path>"))),
    sprintf('  "archive": {"url": %s, "bytes_served": %.0f, "bytes_catalogue": %.0f},',
            esc(TEMPL_ARCHIVE_URL), archive_bytes, catalogue_archive_bytes),
    sprintf('  "note": %s,', esc(paste(
      "The files the audit needs: per plot the airborne cloud, its per-tree files and the",
      "field table. bytes equal the catalogue's and the archive member's; crc32 is the",
      "archive's central directory entry for the same member and matched the download;",
      "sha256 was computed on the download."))),
    sprintf('  "n_files": %d,', nrow(files)),
    sprintf('  "total_bytes": %.0f,', sum(files$bytes)),
    '  "files": [')
  rows <- sprintf('    {"path": %s, "bytes": %.0f, "crc32": "%s", "sha256": "%s"}%s',
                  vapply(files$path, esc, character(1)), files$bytes, files$crc32, files$sha256,
                  c(rep(",", nrow(files) - 1L), ""))
  tmp <- paste0(dest, ".part")
  writeLines(c(head, rows, "  ]", "}"), tmp)
  if (!file.rename(tmp, dest)) stop("templ: cannot write ", dest, call. = FALSE)
  invisible(dest)
}

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "="; an argument without "=", or an unknown, repeated or empty key,
# stops.
.templ_dl_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("templ: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("RAW", "FILES", "PIN")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("templ: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("templ: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("templ: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  if (!is.null(A[["PIN"]]) && !is.null(A[["FILES"]]))
    stop("templ: PIN= builds the list that FILES= reads; give one of them", call. = FALSE)
  A
}

run_main <- function() {
  A <- .templ_dl_args()
  raw <- normalizePath(if (is.null(A[["RAW"]])) file.path(.job_dir(), "external", "templ", "raw")
                       else A[["RAW"]], mustWork = FALSE)
  top <- dirname(raw)
  dir.create(raw, recursive = TRUE, showWarnings = FALSE)
  manifest <- file.path(top, "download_manifest.csv")
  unlink(manifest)
  listed <- format(Sys.time(), "%Y-%m-%d", tz = "UTC")
  items <- templ_fetch_items(file.path(top, "stac_items.json"))
  total <- templ_remote_size(TEMPL_ARCHIVE_URL)
  listing <- templ_fetch_listing(file.path(top, "archive_listing.csv"), total = total)
  cat(sprintf("templ: archive %.0f bytes, %d files listed\n", total, nrow(listing)))
  if (!is.null(A[["PIN"]])) {
    files <- templ_pin_candidates(items, listing)
    got <- templ_download(raw, files)
    got$sha256 <- vapply(file.path(raw, got$path), function(p)
      digest::digest(file = p, algo = "sha256"), character(1), USE.NAMES = FALSE)
    templ_curl_fetch(TEMPL_STAC_COLLECTION, file.path(top, "stac_collection.json"))
    coll <- jsonlite::fromJSON(file.path(top, "stac_collection.json"), simplifyVector = FALSE)
    cat_bytes <- as.numeric(coll$assets[["full-dataset"]][["file:size"]])
    templ_write_pin(got[, c("path", "bytes", "crc32", "sha256")], A[["PIN"]], listed, total,
                    cat_bytes)
    cat(sprintf("templ: pinned %d files (%.0f bytes) in %s\n", nrow(got), sum(got$bytes), A[["PIN"]]))
  } else {
    lst <- if (is.null(A[["FILES"]])) file.path(.ROOT, "docs", "templ-release-files.json") else
      A[["FILES"]]
    files <- templ_release_files(lst)
    k <- match(files$path, listing$path)
    bad <- is.na(k)
    bad[!bad] <- listing$bytes[k[!bad]] != files$bytes[!bad] |
      listing$crc32[k[!bad]] != files$crc32[!bad]
    if (any(bad)) stop("templ: the archive no longer matches the pinned list for ",
                       paste(files$path[bad], collapse = ", "), call. = FALSE)
    got <- templ_download(raw, files)
  }
  m <- got[, c("path", "bytes", "crc32", "sha256", "status")]
  tmp <- paste0(manifest, ".part")
  utils::write.csv(m, tmp, row.names = FALSE)
  if (!file.rename(tmp, manifest)) stop("templ: cannot write ", manifest, call. = FALSE)
  cat(sprintf("templ: %d files verified in %s (%d present, %d downloaded); manifest %s\n",
              nrow(m), raw, sum(m$status == "present"), sum(m$status == "downloaded"), manifest))
}

if (sys.nframe() == 0L) run_main()
