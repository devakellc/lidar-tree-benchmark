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

# Download of the Hainan Bawangling release for the crown-mask admission audit
# (docs/hainan-mask-audit-protocol.md, section Release).
#
# The release is pinned file by file in docs/hainan-release-files.json: for
# each file its version, Zenodo record, size and MD5 as the record lists them,
# and the SHA-256 computed once the MD5 matched. Both versions of the record
# are pinned: v2 (record 22315895, the six region_<k>_GT_Pred_RGB.ply plots)
# and v1 (record 20730220, read for its schema only). Each file lives under
# <RAW>/<version>/<filename>. For each pinned file in that order: a file
# already there with the pinned size, MD5 and SHA-256 is kept (status
# "present"); otherwise it is fetched from
# https://zenodo.org/api/records/<record>/files/<filename>/content into
# <filename>.part in the same folder, checked against all three, and only then
# renamed to its own name (status "downloaded"), which replaces a file that
# failed the check. A file gets three attempts, and the .part file is removed
# after every failed attempt. Requests carry a generic user agent
# ("research-client") and nothing else about the user or the machine.
#
# The manifest <RAW>/../download_manifest.csv (filename, version, record,
# bytes, md5, sha256, status) is written only when every pinned file
# verifies; one left by an earlier run is removed before any file is checked.
# When a file still fails after its attempts, the run carries on with the
# other files and then stops naming every file that failed and why.
#
# The data are licensed CC BY 4.0 and are not redistributed by the repository.
#
# Usage:
#   Rscript scripts/download_external_hainan.R [RAW=<dir>] [FILES=<json>]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/hainan/raw,
#           FILES = docs/hainan-release-files.json of the repository.
source(.find("model_bench_lib.R"))   # frozen_sha256
source(.find("newfor_lib.R"))        # newfor_verify_raw
source(.find("hainan_lib.R"))        # hainan_release_files, hainan_verify, hainan_args

# The default fetcher: url to the file dest over HTTPS, following redirects,
# with the generic user agent; stops unless the final status is 200. It stops
# a transfer that stalls (under 1 kB/s for two minutes), not a slow one.
hainan_curl_fetch <- function(url, dest) {
  h <- curl::new_handle(useragent = "research-client", followlocation = TRUE,
                        connecttimeout = 60, low_speed_limit = 1000, low_speed_time = 120)
  r <- curl::curl_fetch_disk(url, dest, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("HTTP status %s", r$status_code), call. = FALSE)
  invisible(dest)
}

# What failed in one hainan_verify() row: "" when the file verifies.
.hainan_dl_problem <- function(v) {
  if (!isTRUE(v$present)) return("absent")
  bad <- c(size = !isTRUE(v$bytes_ok), md5 = !isTRUE(v$md5_ok), sha256 = !isTRUE(v$sha256_ok))
  if (any(bad)) paste(paste(names(bad)[bad], "differ"), collapse = ", ") else ""
}

# One pinned file (a row of hainan_release_files) into raw/<version>:
# fetch(url, dest) to <file>.part, verified, then renamed. Returns "" on
# success, else the last attempt's problem.
.hainan_dl_one <- function(raw, row, fetch, attempts, pause) {
  dir <- file.path(raw, row$version)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  part <- paste0(row$filename, ".part")
  part_path <- file.path(dir, part)
  on.exit(unlink(part_path), add = TRUE)
  problem <- "no attempt"
  for (k in seq_len(attempts)) {
    if (k > 1L && pause > 0) Sys.sleep(pause)
    unlink(part_path)
    got <- tryCatch({ fetch(row$url, part_path); "" },
                    error = function(e) paste("fetch failed:", conditionMessage(e)))
    if (!nzchar(got)) {
      check <- row; check$filename <- part
      got <- .hainan_dl_problem(hainan_verify(raw, check))
      if (!nzchar(got)) {
        if (!file.rename(part_path, file.path(dir, row$filename)))
          got <- "could not rename the verified download"
        else return("")
      }
    }
    problem <- got
    message(sprintf("hainan: %s, attempt %d of %d: %s", row$filename, k, attempts, problem))
  }
  problem
}

# Brings raw up to the pinned file list `files` (hainan_release_files) and
# writes the manifest when every file verifies (see the header). fetch(url,
# dest) is the fetcher (hainan_curl_fetch by default; tests inject their own);
# pause: seconds between attempts. Returns the manifest data.frame invisibly;
# stops naming the files that failed.
hainan_download <- function(raw, files, fetch = hainan_curl_fetch, attempts = 3L, pause = 5,
                            manifest = file.path(dirname(raw), "download_manifest.csv")) {
  if (!is.function(fetch)) stop("hainan: fetch must be a function(url, dest)", call. = FALSE)
  if (!nrow(files)) stop("hainan: the pinned file list is empty", call. = FALSE)
  dir.create(raw, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(raw)) stop("hainan: cannot create ", raw, call. = FALSE)
  unlink(manifest)
  v <- hainan_verify(raw, files)
  status <- ifelse(v$ok, "present", NA_character_)
  problems <- character()
  for (i in which(is.na(status))) {
    row <- files[i, , drop = FALSE]
    p <- .hainan_dl_one(raw, row, fetch, attempts, pause)
    if (nzchar(p)) problems[[row$filename]] <- p else {
      status[i] <- "downloaded"
      cat(sprintf("hainan: %s/%s downloaded and verified\n", row$version, row$filename))
    }
  }
  if (length(problems))
    stop(sprintf(paste("hainan: %d of %d pinned files failed after %d attempts each",
                       "(no manifest written): %s"), length(problems), nrow(files), attempts,
                 paste(sprintf("%s (%s)", names(problems), problems), collapse = "; ")),
         call. = FALSE)
  m <- data.frame(filename = files$filename, version = files$version, record = files$record,
                  bytes = files$bytes, md5 = files$md5, sha256 = files$sha256, status = status,
                  stringsAsFactors = FALSE)
  tmp <- paste0(manifest, ".part")
  utils::write.csv(m, tmp, row.names = FALSE)
  if (!file.rename(tmp, manifest)) stop("hainan: cannot write ", manifest, call. = FALSE)
  cat(sprintf("hainan: %d pinned files verified in %s (%d present, %d downloaded); manifest %s\n",
              nrow(m), raw, sum(status == "present"), sum(status == "downloaded"), manifest))
  invisible(m)
}

run_main <- function() {
  A <- hainan_args(commandArgs(TRUE), c("RAW", "FILES"))
  raw <- if (is.null(A[["RAW"]])) file.path(.job_dir(), "external", "hainan", "raw") else
    A[["RAW"]]
  lst <- if (is.null(A[["FILES"]])) file.path(.ROOT, "docs", "hainan-release-files.json") else
    A[["FILES"]]
  raw <- normalizePath(raw, mustWork = FALSE)
  hainan_download(raw, hainan_release_files(lst))
}

if (sys.nframe() == 0L) run_main()
