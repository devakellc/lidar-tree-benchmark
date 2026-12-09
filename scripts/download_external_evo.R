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

# Download of the three Fairdata releases of the Evo native sparse study
# (docs/evo-native-sparse-protocol.md, sections Sources and Download).
#
# The releases are pinned file by file in docs/evo-release-files.json: the
# catalogue's dataset id, path, size and SHA-256 of every plot file. For each
# pinned file of the releases asked for, in that order: a file already at
# <RAW>/<release>/<filename> with the pinned size and SHA-256 is kept (status
# "present"); otherwise a one-file URL is requested from the Fairdata download
# service (POST {"cr_id": <dataset>, "file": <pathname>} to
# https://etsin.fairdata.fi/api/download/authorize, no login), the file is
# fetched into <filename>.part beside it, checked, and only then renamed to its
# own name (status "downloaded"). A file gets three attempts; a partial or
# unverified download never sits under the file's own name. Requests carry a
# generic user agent ("research-client") and nothing else about the user or
# the machine.
#
# The manifest <RAW>/../download_manifest.csv (release, plot, filename,
# dataset, pathname, landing, bytes, sha256, status, accessed) is written only
# when every file asked for verifies. `landing` is the release's catalogue
# page; the download URLs carry one-time tokens and are not recorded.
# `accessed` is the UTC date the file was fetched, or, for a file kept as
# present, the date an earlier manifest gives it (today when none does). A
# manifest left by an earlier run is read for those dates, then removed before
# any file is checked. When a file still fails after its attempts, the run
# carries on with the others and then stops naming every failed file and why.
#
# The data are CC BY 4.0 and are not redistributed by the repository.
#
# Usage:
#   Rscript scripts/download_external_evo.R [RAW=<dir>] [FILES=<json>]
#       [RELEASES=dense,sparse,tls]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/evo/raw,
#           FILES = docs/evo-release-files.json of the repository,
#           RELEASES = all three.
source(.find("model_bench_lib.R"))   # frozen_sha256
source(.find("evo_lib.R"))           # evo_release_files, evo_verify_raw, evo_raw_path

EVO_AUTHORIZE <- "https://etsin.fairdata.fi/api/download/authorize"
EVO_LANDING   <- "https://etsin.fairdata.fi/dataset/%s"

# A one-file download URL from the Fairdata download service.
evo_authorize <- function(dataset, pathname) {
  h <- curl::new_handle(useragent = "research-client", connecttimeout = 60, timeout = 120,
                        post = TRUE, postfields = as.character(jsonlite::toJSON(
                          list(cr_id = dataset, file = pathname), auto_unbox = TRUE)))
  curl::handle_setheaders(h, "Content-Type" = "application/json")
  r <- curl::curl_fetch_memory(EVO_AUTHORIZE, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("authorization: HTTP status %s", r$status_code), call. = FALSE)
  url <- jsonlite::fromJSON(rawToChar(r$content))$url
  if (!is.character(url) || length(url) != 1L || !grepl("^https://download\\.fairdata\\.fi", url))
    stop("authorization: no download URL in the reply", call. = FALSE)
  url
}

# The default fetcher: one pinned file (a row of evo_release_files) to dest,
# through a fresh authorization; stops unless the final status is 200. It
# stops a transfer that stalls (under 1 kB/s for two minutes), not a slow one.
evo_fairdata_fetch <- function(row, dest) {
  url <- evo_authorize(row$dataset, row$pathname)
  h <- curl::new_handle(useragent = "research-client", followlocation = TRUE,
                        connecttimeout = 60, low_speed_limit = 1000, low_speed_time = 120)
  r <- curl::curl_fetch_disk(url, dest, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("HTTP status %s", r$status_code), call. = FALSE)
  invisible(dest)
}

# What failed in one evo_verify_raw() row: "" when the file verifies.
.evo_dl_problem <- function(v) {
  if (!isTRUE(v$present)) return("absent")
  if (!isTRUE(v$bytes_ok)) return("size differs")
  if (!isTRUE(v$sha256_ok)) return("sha256 differs")
  ""
}

# One pinned file into raw: fetch(row, dest) to <file>.part, verified, then
# renamed. Returns "" on success, else the last attempt's problem.
.evo_dl_one <- function(raw, row, fetch, attempts, pause) {
  dir <- file.path(raw, row$release)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  part <- paste0(row$filename, ".part")
  part_path <- file.path(dir, part)
  on.exit(unlink(part_path), add = TRUE)
  problem <- "no attempt"
  for (k in seq_len(attempts)) {
    if (k > 1L && pause > 0) Sys.sleep(pause)
    unlink(part_path)
    got <- tryCatch({ fetch(row, part_path); "" },
                    error = function(e) paste("fetch failed:", conditionMessage(e)))
    if (!nzchar(got)) {
      check <- row; check$filename <- part
      got <- .evo_dl_problem(evo_verify_raw(raw, check))
      if (!nzchar(got)) {
        if (!file.rename(part_path, evo_raw_path(raw, row$release, row$filename)))
          got <- "could not rename the verified download"
        else return("")
      }
    }
    problem <- got
    message(sprintf("evo: %s/%s, attempt %d of %d: %s", row$release, row$filename, k, attempts,
                    problem))
  }
  problem
}

# Brings raw up to the pinned files `files` (evo_release_files rows) and writes
# the manifest when every file verifies (see the header). fetch(row, dest) is
# the fetcher (evo_fairdata_fetch by default; tests inject their own); today:
# the access date of this run. Returns the manifest data.frame invisibly;
# stops naming the files that failed.
evo_download <- function(raw, files, fetch = evo_fairdata_fetch, attempts = 3L, pause = 5,
                         manifest = file.path(dirname(raw), "download_manifest.csv"),
                         today = format(Sys.time(), "%Y-%m-%d", tz = "UTC")) {
  if (!is.function(fetch)) stop("evo: fetch must be a function(row, dest)", call. = FALSE)
  if (!nrow(files)) stop("evo: the pinned file list is empty", call. = FALSE)
  dir.create(raw, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(raw)) stop("evo: cannot create ", raw, call. = FALSE)
  old <- if (file.exists(manifest))
    tryCatch(utils::read.csv(manifest, stringsAsFactors = FALSE,
                             colClasses = c(plot = "character")), error = function(e) NULL)
  unlink(manifest)
  v <- evo_verify_raw(raw, files)
  status <- ifelse(v$present & v$bytes_ok & v$sha256_ok, "present", NA_character_)
  accessed <- rep(today, nrow(files))
  if (!is.null(old) && all(c("release", "filename", "sha256", "accessed") %in% names(old))) {
    k <- match(paste(files$release, files$filename, files$sha256),
               paste(old$release, old$filename, old$sha256))
    carry <- !is.na(status) & !is.na(k)
    accessed[carry] <- old$accessed[k[carry]]
  }
  problems <- character()
  todo <- which(is.na(status))
  cat(sprintf("evo: %d of %d pinned files present and verified; %d to fetch\n",
              sum(!is.na(status)), nrow(files), length(todo)))
  for (i in todo) {
    row <- files[i, , drop = FALSE]
    p <- .evo_dl_one(raw, row, fetch, attempts, pause)
    key <- paste(row$release, row$filename, sep = "/")
    if (nzchar(p)) problems[[key]] <- p else {
      status[i] <- "downloaded"
      accessed[i] <- today
      cat(sprintf("evo: %s downloaded and verified\n", key))
    }
  }
  if (length(problems))
    stop(sprintf(paste("evo: %d of %d pinned files failed after %d attempts each",
                       "(no manifest written): %s"), length(problems), nrow(files), attempts,
                 paste(sprintf("%s (%s)", names(problems), problems), collapse = "; ")),
         call. = FALSE)
  m <- data.frame(release = files$release, plot = files$plot, filename = files$filename,
                  dataset = files$dataset, pathname = files$pathname,
                  landing = sprintf(EVO_LANDING, files$dataset), bytes = files$bytes,
                  sha256 = files$sha256, status = status, accessed = accessed,
                  stringsAsFactors = FALSE)
  tmp <- paste0(manifest, ".part")
  utils::write.csv(m, tmp, row.names = FALSE)
  if (!file.rename(tmp, manifest)) stop("evo: cannot write ", manifest, call. = FALSE)
  cat(sprintf("evo: %d pinned files verified in %s (%d present, %d downloaded); manifest %s\n",
              nrow(m), raw, sum(status == "present"), sum(status == "downloaded"), manifest))
  invisible(m)
}

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=": the rest of the value is kept verbatim, "=" included. An argument
# without "=", or an unknown, repeated or empty key, stops instead of being
# ignored.
.evo_dl_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("evo: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("RAW", "FILES", "RELEASES")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("evo: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("evo: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("evo: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

# The pinned files of the releases asked for (all three when NULL).
evo_select_releases <- function(files, releases = NULL) {
  if (is.null(releases)) return(files)
  r <- trimws(strsplit(releases, ",", fixed = TRUE)[[1]])
  if (!length(r) || anyDuplicated(r) || !all(r %in% EVO_RELEASES))
    stop("evo: RELEASES= must name distinct releases of ", paste(EVO_RELEASES, collapse = ","),
         call. = FALSE)
  out <- files[files$release %in% r, , drop = FALSE]
  attr(out, "releases") <- attr(files, "releases")
  out
}

run_main <- function() {
  A <- .evo_dl_args()
  raw <- if (is.null(A[["RAW"]])) file.path(.job_dir(), "external", "evo", "raw") else A[["RAW"]]
  lst <- if (is.null(A[["FILES"]])) file.path(.ROOT, "docs", "evo-release-files.json") else
    A[["FILES"]]
  raw <- normalizePath(raw, mustWork = FALSE)
  evo_download(raw, evo_select_releases(evo_release_files(lst), A[["RELEASES"]]))
}

if (sys.nframe() == 0L) run_main()
