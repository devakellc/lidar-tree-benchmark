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

# Desk-stage inventory of the published assets of MA-TreeSeg, the segmentation
# model of TreeSegAgent (Dryad dataset doi:10.5061/dryad.7h44j108r), for the
# MA-TreeSeg pilot (results/ma-treeseg-pilot-results.md). It records what the
# publisher serves. It parses only the API's JSON answers and the landing
# page's HTML; it never installs, imports, executes or deserialises a release
# file (a .pth checkpoint is a pickle: it is hashed, never opened).
#
# One run writes a fresh folder <OUT>/inventory-<UTC time>/ and refuses to
# reuse one that exists:
#   api/       the public API's answers: the dataset, its versions, the
#              current version and its file list (every page);
#   landing/   the landing page, from which the per-file download links and
#              any Zenodo link for the software are read;
#   downloads/<file id>/<file name>   a file whose SHA-256 equals the digest
#              Dryad publishes for it (only then does it take its own name;
#              answers are first written to partial/, removed when empty);
#   refused/   the body of every answer that was not the file (an error page,
#              a refusal, or bytes that did not match), kept under the file
#              id and route, so its size and SHA-256 can be recorded, with
#              short text bodies quoted in the record;
#   unpacked/<archive name without .zip>/   each obtained .zip unpacked into
#              its own new, empty folder, and <archive>.listing.csv (member
#              path, bytes, SHA-256). What keeps an archive inside its folder
#              is the check of every member name before anything is written
#              (no absolute path, drive letter, backslash or ".." component,
#              no name twice) and R's internal unzip, which writes a symbolic
#              link member as an ordinary file holding the link's target
#              text; a link found afterwards is still refused. An archive
#              that fails any check, or fails to unpack, is recorded as
#              refused with its message, its partial folder is removed, and
#              the run goes on;
#   ma-treeseg-assets.json   the record (also written to RECORD=).
#
# Routes, in order, for each file of the current version: the API's download
# link (/api/v2/files/<id>/download) and the landing page's link
# (/downloads/file_stream/<id>); the first answer of HTTP 200 whose bytes match
# the published SHA-256 ends the attempts for that file. When a file is still
# missing, two whole-dataset routes are tried once and recorded: the API's
# version archive (/api/v2/versions/<id>/download, which Dryad serves to a
# client without an account only for a version under its archive size limit,
# by a redirect to a signed archive link that the fetcher follows) and the
# API's dataset download. Their bodies are kept but not unpacked (no digest
# is published for them). The landing page's file list for its download
# button (/downloads/zip_assembly_info/<id>) is not called: the landing page
# reaches it through a human check. The
# Segment Anything checkpoint that the deposit's README links to is checked
# with a HEAD request only (status, size, date); it is not downloaded.
#
# FROM=<folder> verifies files a person downloaded through the landing page in
# a browser: a file of the version's list found in that folder under its own
# name is recorded as route "local copy" (its size and SHA-256 against the
# published ones) and unpacked when it matches. Only the file name is
# recorded, not the folder. With PINNED=<record json> (a record this script
# wrote, such as docs/ma-treeseg-assets.json) the file list and digests are
# read from that record and no network request is made at all; FROM= is then
# required, and FETCH= and RECORD= are refused (the pinned record is not to
# be overwritten).
#
# Requests carry the generic user agent "research-client" and nothing about
# the user or the machine: no account, token, cookie or referrer.
#
# Usage:
#   Rscript scripts/inventory_ma_treeseg_assets.R [OUT=<dir>] [RECORD=<json>]
#     [FROM=<dir>] [FETCH=1|0] [PINNED=<json>]
# Defaults: OUT = $CLAUDE_JOB_DIR/ma_treeseg_pilot; the record stays in the
# run folder unless RECORD= names a copy, which is overwritten; FETCH=1 tries
# every download, so if a route opens it downloads the whole release
# (566,761,448 bytes); FETCH=0 makes the metadata requests and the HEAD
# request only. The committed record was written with FETCH=1
# RECORD=docs/ma-treeseg-assets.json.

MATS_DOI <- "10.5061/dryad.7h44j108r"
MATS_BASE <- "https://datadryad.org"
MATS_UA <- "research-client"
MATS_SAM_URL <- "https://dl.fbaipublicfiles.com/segment_anything/sam_vit_h_4b8939.pth"

`%||%` <- function(a, b) if (is.null(a)) b else a

.mats_sha256 <- function(path)
  if (file.exists(path)) digest::digest(file = path, algo = "sha256") else NA_character_

# The digest of a file in the algorithm Dryad names ("sha-256" or "md5"); NA
# for any other algorithm.
.mats_digest <- function(path, type) {
  algo <- c("sha-256" = "sha256", "md5" = "md5")[tolower(type)]
  if (is.na(algo) || !file.exists(path)) NA_character_ else
    digest::digest(file = path, algo = unname(algo))
}

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=": the rest of the value is kept verbatim. An argument without "=",
# or an unknown, repeated or empty key, stops instead of being ignored.
mats_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("mats: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("OUT", "RECORD", "FROM", "FETCH", "PINNED")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("mats: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("mats: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("mats: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  if (!is.null(A[["FETCH"]]) && !A[["FETCH"]] %in% c("0", "1"))
    stop("mats: FETCH= is 1 or 0", call. = FALSE)
  if (!is.null(A[["PINNED"]])) {
    if (is.null(A[["FROM"]])) stop("mats: PINNED= needs FROM=", call. = FALSE)
    if (!is.null(A[["FETCH"]]) || !is.null(A[["RECORD"]]))
      stop("mats: PINNED= makes no network request and keeps the pinned record; ",
           "FETCH= and RECORD= do not apply", call. = FALSE)
  }
  A
}

# The API path of a DOI: "doi:" prefixed and percent-encoded as one segment.
mats_doi_path <- function(doi = MATS_DOI)
  paste0("/api/v2/datasets/", utils::URLencode(paste0("doi:", doi), reserved = TRUE))

# An absolute URL for an href of the API or the landing page.
mats_abs_url <- function(href, base = MATS_BASE)
  ifelse(grepl("^https?://", href), href, paste0(base, href))

# The landing page's address for the DOI (the API's sharingLink, over HTTPS).
mats_landing_url <- function(doi = MATS_DOI) paste0(MATS_BASE, "/dataset/doi:", doi)

# TRUE for a file or archive member name that could leave its folder: empty,
# absolute (/ or a drive letter), with a backslash, or with a ".." component.
mats_unsafe_name <- function(x) {
  parts <- strsplit(x, "/", fixed = TRUE)
  !nzchar(x) | grepl("^/", x) | grepl("^[A-Za-z]:", x) | grepl("\\", x, fixed = TRUE) |
    vapply(parts, function(p) any(p == ".."), logical(1))
}

# The files of one version from the API's parsed file-list pages (a list of
# pages, each as jsonlite::fromJSON(simplifyVector = FALSE) gives it) as a
# data.frame: file id, name, published bytes, MIME type, published digest and
# its type, and the two download URLs. Stops on a name that is not a plain
# file name, a repeated name, or a file without a digest.
mats_file_table <- function(pages) {
  rows <- unlist(lapply(pages, function(p) p[["_embedded"]][["stash:files"]]),
                 recursive = FALSE)
  if (!length(rows)) stop("mats: the version lists no file", call. = FALSE)
  one <- function(f) {
    self <- f[["_links"]][["self"]][["href"]] %||% NA_character_
    id <- sub("^.*/files/([0-9]+)$", "\\1", self)
    if (!grepl("^[0-9]+$", id)) stop("mats: a file has no id in ", self, call. = FALSE)
    data.frame(file_id = id, path = f[["path"]] %||% NA_character_,
               bytes = as.numeric(f[["size"]] %||% NA_real_),
               mime = f[["mimeType"]] %||% NA_character_,
               digest = tolower(f[["digest"]] %||% NA_character_),
               digest_type = tolower(f[["digestType"]] %||% NA_character_),
               api_download = mats_abs_url(f[["_links"]][["stash:download"]][["href"]] %||%
                                             paste0("/api/v2/files/", id, "/download")),
               landing_download = paste0(MATS_BASE, "/downloads/file_stream/", id),
               stringsAsFactors = FALSE)
  }
  t <- do.call(rbind, lapply(rows, one))
  if (any(is.na(t$path) | grepl("/", t$path, fixed = TRUE) | mats_unsafe_name(t$path)))
    stop("mats: a file name is not a plain file name: ",
         paste(t$path[is.na(t$path) | mats_unsafe_name(t$path) | grepl("/", t$path)],
               collapse = ", "), call. = FALSE)
  if (anyDuplicated(t$path)) stop("mats: a file name is listed twice", call. = FALSE)
  if (any(is.na(t$digest) | !nzchar(t$digest)))
    stop("mats: a file has no published digest: ",
         paste(t$path[is.na(t$digest) | !nzchar(t$digest)], collapse = ", "), call. = FALSE)
  t[order(t$path, method = "radix"), , drop = FALSE]
}

# Links read from the landing page's HTML: the ids of its per-file download
# links (/downloads/file_stream/<id>), any Zenodo address, and the DOIs it
# links other than the dataset's own.
mats_landing_links <- function(html, doi = MATS_DOI) {
  href <- regmatches(html, gregexpr('href="[^"]*"', html))[[1]]
  href <- unique(sub('"$', "", sub('^href="', "", href)))
  ids <- unique(sub("^.*/downloads/file_stream/([0-9]+).*$", "\\1",
                    grep("/downloads/file_stream/[0-9]+", href, value = TRUE)))
  zen <- unique(c(grep("zenodo\\.org", href, value = TRUE, ignore.case = TRUE),
                  grep("10\\.5281/zenodo", href, value = TRUE, ignore.case = TRUE)))
  dois <- grep("^https?://(dx\\.)?doi\\.org/", href, value = TRUE)
  dois <- unique(dois[!grepl(doi, dois, fixed = TRUE)])
  list(file_stream_ids = sort(ids, method = "radix"), zenodo = sort(zen, method = "radix"),
       other_doi = sort(dois, method = "radix"))
}

# The status of one download attempt: "verified" when the answer was HTTP
# 200 and the body's digest (in the published algorithm) is the published
# one, "mismatch" when 200 with other bytes, "refused" for any other HTTP
# status, "error" when no answer came. A local copy has no HTTP status: pass
# 200 for it.
mats_attempt_status <- function(http_status, body_digest, published_digest) {
  if (is.na(http_status)) return("error")
  if (http_status != 200L) return("refused")
  if (!is.na(body_digest) && !is.na(published_digest) &&
      identical(tolower(body_digest), tolower(published_digest))) "verified" else "mismatch"
}

# A file's status over its attempts: "obtained" when one verified, otherwise
# "not obtained (<route> <HTTP status>, ...)", where a local copy shows its
# result instead of a status and an attempt without answer shows "no answer".
mats_file_status <- function(attempts) {
  if (!length(attempts)) return("not attempted")
  st <- vapply(attempts, `[[`, "", "result")
  if (any(st == "verified")) return("obtained")
  paste0("not obtained (", paste(vapply(attempts, function(a)
    sprintf("%s %s", a[["route"]],
            if (identical(a[["route"]], "local copy")) a[["result"]] else
              if (is.na(a[["http_status"]])) "no answer" else a[["http_status"]]), ""),
    collapse = ", "), ")")
}

# Unpacks the archive zip into dest, which must not exist or be empty, after
# checking every member name, and lists what was written: path relative to
# dest, bytes and SHA-256 (sorted by path). Stops on an unsafe or repeated
# member name, an unpacking error, a symbolic link, or a written file count
# that differs from the archive's list of files; a folder it created is then
# removed. R's internal unzip writes a link member as an ordinary file, so the
# name check is what keeps the archive inside dest. It only reads and writes
# bytes; nothing is executed or imported.
mats_unpack <- function(zip, dest) {
  if (dir.exists(dest) && length(list.files(dest, all.files = TRUE, no.. = TRUE)))
    stop("mats: ", dest, " is not empty", call. = FALSE)
  members <- utils::unzip(zip, list = TRUE)
  bad <- members$Name[mats_unsafe_name(members$Name)]
  if (length(bad)) stop("mats: unsafe member name(s) in ", basename(zip), ": ",
                        paste(bad, collapse = ", "), call. = FALSE)
  dup <- unique(members$Name[duplicated(sub("/$", "", members$Name))])
  if (length(dup)) stop("mats: member name(s) listed twice in ", basename(zip), ": ",
                        paste(dup, collapse = ", "), call. = FALSE)
  created <- !dir.exists(dest)
  done <- FALSE
  on.exit(if (!done && created) unlink(dest, recursive = TRUE), add = TRUE)
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  ok <- utils::unzip(zip, exdir = dest, setTimes = FALSE)
  if (!length(ok) && nrow(members))
    stop("mats: nothing could be unpacked from ", basename(zip), call. = FALSE)
  got <- list.files(dest, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  links <- got[nzchar(Sys.readlink(file.path(dest, got)))]
  if (length(links)) stop("mats: symbolic link(s) unpacked from ", basename(zip), ": ",
                          paste(links, collapse = ", "), call. = FALSE)
  files_listed <- members$Name[!grepl("/$", members$Name)]
  if (length(got) != length(files_listed))
    stop(sprintf("mats: %s lists %d files but %d were written", basename(zip),
                 length(files_listed), length(got)), call. = FALSE)
  got <- sort(got, method = "radix")
  out <- data.frame(path = got, bytes = as.numeric(file.size(file.path(dest, got))),
                    sha256 = vapply(file.path(dest, got), .mats_sha256, "", USE.NAMES = FALSE),
                    stringsAsFactors = FALSE)
  done <- TRUE
  out
}

# Unpacks an obtained archive for the record: list(status = "unpacked", folder,
# files, bytes, listing, listing_sha256, members) or, when mats_unpack()
# refuses or fails, list(status = "refused", message) with nothing left in the
# folder.
.mats_unpack_entry <- function(src, run, path) {
  stem <- sub("\\.zip$", "", path, ignore.case = TRUE)
  lst <- tryCatch(mats_unpack(src, file.path(run, "unpacked", stem)),
                  error = function(e) e, warning = function(w) w)
  if (inherits(lst, "condition"))
    return(list(status = "refused", folder = file.path("unpacked", stem),
                message = conditionMessage(lst)))
  lf <- file.path(run, "unpacked", paste0(stem, ".listing.csv"))
  utils::write.csv(lst, lf, row.names = FALSE)
  list(status = "unpacked", folder = file.path("unpacked", stem), files = nrow(lst),
       bytes = sum(lst$bytes), listing = basename(lf), listing_sha256 = .mats_sha256(lf),
       members = lst)
}

# The file list of a record this script wrote (PINNED=), in the form of
# mats_file_table(): file id, name, published bytes, MIME type, digest and
# its type, and the two download URLs. Stops on a record without files or
# with a file lacking a name or digest.
mats_pinned_files <- function(rec) {
  fs <- rec[["files"]]
  if (!length(fs)) stop("mats: the pinned record lists no file", call. = FALSE)
  t <- do.call(rbind, lapply(fs, function(f) data.frame(
    file_id = as.character(f[["file_id"]] %||% NA_character_),
    path = f[["path"]] %||% NA_character_,
    bytes = as.numeric(f[["bytes_published"]] %||% NA_real_),
    mime = f[["mime"]] %||% NA_character_,
    digest = tolower(f[["digest_published"]] %||% NA_character_),
    digest_type = tolower(f[["digest_type"]] %||% NA_character_),
    api_download = paste0(MATS_BASE, "/api/v2/files/", f[["file_id"]] %||% "", "/download"),
    landing_download = paste0(MATS_BASE, "/downloads/file_stream/", f[["file_id"]] %||% ""),
    stringsAsFactors = FALSE)))
  if (any(is.na(t$path) | mats_unsafe_name(t$path) | grepl("/", t$path, fixed = TRUE)))
    stop("mats: a pinned file name is not a plain file name", call. = FALSE)
  if (any(is.na(t$digest) | !nzchar(t$digest)))
    stop("mats: a pinned file has no digest", call. = FALSE)
  t[order(t$path, method = "radix"), , drop = FALSE]
}

# The default fetcher: GET url into dest (or HEAD when head = TRUE, dest
# unused) with the generic user agent, following redirects. Returns
# list(http_status, final_url, content_type, server, content_length,
# last_modified, error); http_status is NA when no answer came.
mats_curl_fetch <- function(url, dest = NULL, head = FALSE, accept = NULL) {
  h <- curl::new_handle(useragent = MATS_UA, followlocation = TRUE, connecttimeout = 60,
                        low_speed_limit = 1000, low_speed_time = 120)
  if (head) curl::handle_setopt(h, nobody = TRUE)
  if (!is.null(accept)) curl::handle_setheaders(h, Accept = accept)
  r <- tryCatch(if (head) curl::curl_fetch_memory(url, handle = h) else
    curl::curl_fetch_disk(url, dest, handle = h), error = function(e) e)
  if (inherits(r, "error"))
    return(list(http_status = NA_integer_, final_url = NA_character_,
                content_type = NA_character_, server = NA_character_,
                content_length = NA_real_, last_modified = NA_character_,
                error = conditionMessage(r)))
  hd <- curl::parse_headers_list(r$headers)
  list(http_status = as.integer(r$status_code), final_url = r$url,
       content_type = hd[["content-type"]] %||% NA_character_,
       server = hd[["server"]] %||% NA_character_,
       content_length = as.numeric(hd[["content-length"]] %||% NA_real_),
       last_modified = hd[["last-modified"]] %||% NA_character_, error = NA_character_)
}

# GET one metadata answer into run/<rel>; stops unless HTTP 200. Returns the
# saved file's record (url, status, bytes, SHA-256, file).
.mats_get_meta <- function(fetch, url, run, rel, accept = NULL) {
  dest <- file.path(run, rel)
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  r <- fetch(url, dest, accept = accept)
  if (!identical(r$http_status, 200L))
    stop(sprintf("mats: %s answered %s%s", url, r$http_status,
                 if (!is.na(r$error)) paste0(" (", r$error, ")") else ""), call. = FALSE)
  list(url = url, http_status = r$http_status, bytes = as.numeric(file.size(dest)),
       sha256 = .mats_sha256(dest), file = rel)
}

.mats_json <- function(path) jsonlite::fromJSON(path, simplifyVector = FALSE)

# A short body (at most 512 bytes) as one line of text, for the record of a
# refusal; NA for a longer or binary body.
.mats_excerpt <- function(path) {
  if (!file.exists(path) || file.size(path) > 512) return(NA_character_)
  b <- readBin(path, "raw", 512)
  if (any(b == as.raw(0))) return(NA_character_)
  txt <- rawToChar(b)
  Encoding(txt) <- "UTF-8"
  trimws(gsub("[[:space:]]+", " ", txt))
}

# One download attempt of file row f by route: the body goes to
# run/partial/ and is then moved, when verified, to run/downloads/<id>/<name>
# and otherwise to run/refused/<id>-<route>.body.
.mats_try_file <- function(fetch, run, f, route, url) {
  dir.create(file.path(run, "partial"), showWarnings = FALSE)
  part <- file.path(run, "partial", sprintf("%s-%s.part", f$file_id, gsub(" ", "_", route)))
  unlink(part)
  r <- fetch(url, part)
  got <- file.exists(part)
  bytes <- if (got) as.numeric(file.size(part)) else NA_real_
  sha <- if (got) .mats_sha256(part) else NA_character_
  res <- mats_attempt_status(r$http_status, if (got) .mats_digest(part, f$digest_type) else
    NA_character_, f$digest)
  kept <- NA_character_; excerpt <- NA_character_
  if (got) {
    if (res == "verified") {
      kept <- file.path("downloads", f$file_id, f$path)
      dir.create(file.path(run, "downloads", f$file_id), recursive = TRUE, showWarnings = FALSE)
    } else {
      excerpt <- .mats_excerpt(part)
      kept <- file.path("refused", sprintf("%s-%s.body", f$file_id, gsub(" ", "_", route)))
      dir.create(file.path(run, "refused"), showWarnings = FALSE)
    }
    if (!file.rename(part, file.path(run, kept)))
      stop("mats: cannot move the answer of ", url, " to ", kept, call. = FALSE)
  }
  list(route = route, url = url, http_status = r$http_status, result = res,
       response_bytes = bytes, response_sha256 = sha, response_excerpt = excerpt,
       content_type = r$content_type, server = r$server, error = r$error, kept_as = kept)
}

# A copy of file row f that a person downloaded, found in from_dir.
.mats_try_local <- function(from_dir, f) {
  p <- file.path(from_dir, f$path)
  if (!file.exists(p)) return(NULL)
  sha <- .mats_sha256(p)
  res <- mats_attempt_status(200L, .mats_digest(p, f$digest_type), f$digest)
  list(route = "local copy", url = NA_character_, http_status = NA_integer_, result = res,
       response_bytes = as.numeric(file.size(p)), response_sha256 = sha,
       response_excerpt = NA_character_, content_type = NA_character_,
       server = NA_character_, error = NA_character_, kept_as = paste0("FROM/", f$path),
       local_path = p)
}

# The whole inventory into the fresh folder run (see the header). fetch is the
# fetcher (mats_curl_fetch by default; tests inject their own); try_downloads
# FALSE skips the network downloads; from_dir is FROM=; now the access time;
# pinned, a record read from PINNED=, makes the run offline: the file list
# and digests come from it and fetch is never called. Returns the record (a
# list) and writes run/ma-treeseg-assets.json.
mats_inventory <- function(run, fetch = mats_curl_fetch, try_downloads = TRUE,
                           from_dir = NULL, now = Sys.time(), pinned = NULL) {
  if (file.exists(run)) stop("mats: ", run, " exists; each run needs a fresh folder",
                             call. = FALSE)
  if (!is.null(pinned) && is.null(from_dir))
    stop("mats: an offline run needs FROM=", call. = FALSE)
  dir.create(run, recursive = TRUE)
  stamp <- format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  meta <- list(); links <- NULL   # an offline run reads no landing page: null in the record
  if (is.null(pinned)) {
    ds_url <- mats_abs_url(mats_doi_path())
    meta$dataset <- .mats_get_meta(fetch, ds_url, run, "api/dataset.json", "application/json")
    ds <- .mats_json(file.path(run, "api/dataset.json"))
    ver_href <- ds[["_links"]][["stash:version"]][["href"]]
    vers_href <- ds[["_links"]][["stash:versions"]][["href"]]
    if (is.null(ver_href) || is.null(vers_href))
      stop("mats: the dataset answer links no version", call. = FALSE)
    meta$versions <- .mats_get_meta(fetch, mats_abs_url(vers_href), run, "api/versions.json",
                                    "application/json")
    meta$version <- .mats_get_meta(fetch, mats_abs_url(ver_href), run, "api/version.json",
                                   "application/json")
    ver <- .mats_json(file.path(run, "api/version.json"))
    files_href <- ver[["_links"]][["stash:files"]][["href"]]
    if (is.null(files_href)) stop("mats: the version links no file list", call. = FALSE)
    pages <- list(); k <- 0L; next_href <- files_href; seen <- character()
    while (!is.null(next_href) && !next_href %in% seen) {
      seen <- c(seen, next_href); k <- k + 1L
      rel <- sprintf("api/files-%02d.json", k)
      meta[[sprintf("files_%02d", k)]] <- .mats_get_meta(fetch, mats_abs_url(next_href), run,
                                                         rel, "application/json")
      pages[[k]] <- .mats_json(file.path(run, rel))
      next_href <- pages[[k]][["_links"]][["next"]][["href"]]
    }
    files <- mats_file_table(pages)
    meta$landing <- .mats_get_meta(fetch, mats_landing_url(), run, "landing/landing.html")
    html <- paste(readLines(file.path(run, "landing/landing.html"), warn = FALSE,
                            encoding = "UTF-8"), collapse = "\n")
    links <- mats_landing_links(html)
    version_info <- .mats_json(file.path(run, "api/versions.json"))[["_embedded"]][[
      "stash:versions"]]
    record <- list(
      doi = MATS_DOI,
      landing_page = mats_landing_url(), title = ds[["title"]] %||% NA_character_,
      dataset_id = ds[["id"]] %||% NA_integer_,
      version_id = as.integer(sub("^.*/versions/([0-9]+)$", "\\1", ver_href)),
      version_number = ver[["versionNumber"]] %||% NA_integer_,
      versions_listed = length(version_info),
      version_status = ver[["versionStatus"]] %||% NA_character_,
      curation_status = ver[["curationStatus"]] %||% NA_character_,
      publication_date = ver[["publicationDate"]] %||% NA_character_,
      last_modification_date = ver[["lastModificationDate"]] %||% NA_character_,
      licence = ds[["license"]] %||% NA_character_,
      storage_bytes = ds[["storageSize"]] %||% NA_real_,
      primary_article = I(vapply(ds[["relatedWorks"]] %||% list(), function(w)
        w[["identifier"]] %||% NA_character_, "")))
  } else {
    try_downloads <- FALSE
    files <- mats_pinned_files(pinned)
    record <- pinned[["record"]]
  }

  per_file <- lapply(seq_len(nrow(files)), function(i) {
    f <- files[i, , drop = FALSE]
    att <- list(); src <- NULL
    if (!is.null(from_dir)) {
      a <- .mats_try_local(from_dir, f)
      if (!is.null(a)) { att <- c(att, list(a[setdiff(names(a), "local_path")]))
                         if (a$result == "verified") src <- a$local_path }
    }
    if (is.null(src) && try_downloads) {
      routes <- list(c("api", f$api_download))
      if (f$file_id %in% links$file_stream_ids)
        routes <- c(routes, list(c("landing page", f$landing_download)))
      for (r in routes) {
        a <- .mats_try_file(fetch, run, f, r[1], r[2])
        att <- c(att, list(a))
        if (a$result == "verified") { src <- file.path(run, a$kept_as); break }
      }
    }
    unpacked <- if (!is.null(src) && grepl("\\.zip$", f$path, ignore.case = TRUE))
      .mats_unpack_entry(src, run, f$path) else NULL
    cat(sprintf("mats: %s: %s%s\n", f$path, mats_file_status(att),
                if (identical(unpacked$status, "refused"))
                  paste0("; unpacking refused: ", unpacked$message) else ""))
    list(path = f$path, file_id = f$file_id, bytes_published = f$bytes, mime = f$mime,
         digest_published = f$digest, digest_type = f$digest_type,
         status = mats_file_status(att), attempts = att,
         obtained_sha256 = if (is.null(src)) NA_character_ else .mats_sha256(src),
         unpacked = unpacked)
  })
  missing <- !vapply(per_file, function(x) identical(x$status, "obtained"), logical(1))
  if (dir.exists(file.path(run, "partial")) &&
      !length(list.files(file.path(run, "partial"), all.files = TRUE, no.. = TRUE)))
    unlink(file.path(run, "partial"), recursive = TRUE)

  dataset_routes <- list()
  if (try_downloads && any(missing)) {
    dl <- ds[["_links"]][["stash:download"]][["href"]] %||% paste0(mats_doi_path(), "/download")
    rid <- sub("^.*/versions/([0-9]+)$", "\\1", ver_href)
    for (r in list(c("api version archive", paste0(MATS_BASE, "/api/v2/versions/", rid,
                                                   "/download")),
                   c("api dataset download", mats_abs_url(dl)))) {
      dir.create(file.path(run, "dataset_routes"), showWarnings = FALSE)
      kept <- file.path("dataset_routes", paste0(gsub(" ", "_", r[1]), ".body"))
      a <- fetch(r[2], file.path(run, kept))
      ok <- file.exists(file.path(run, kept))
      dataset_routes <- c(dataset_routes, list(list(
        route = r[1], url = r[2], http_status = a$http_status,
        response_bytes = if (ok) as.numeric(file.size(file.path(run, kept))) else NA_real_,
        response_sha256 = if (ok) .mats_sha256(file.path(run, kept)) else NA_character_,
        response_excerpt = if (ok && !identical(a$http_status, 200L))
          .mats_excerpt(file.path(run, kept)) else NA_character_,
        content_type = a$content_type, server = a$server, error = a$error,
        kept_as = if (ok) kept else NA_character_)))
      cat(sprintf("mats: %s: HTTP %s\n", r[1], a$http_status))
    }
  }

  linked <- if (is.null(pinned)) {
    sam <- fetch(MATS_SAM_URL, NULL, head = TRUE)
    list(list(
      name = basename(MATS_SAM_URL), url = MATS_SAM_URL,
      linked_from = paste("the deposit's README (landing page), through",
                          "https://github.com/facebookresearch/segment-anything#model-checkpoints"),
      head_status = sam$http_status, content_length = sam$content_length,
      last_modified = sam$last_modified, downloaded = FALSE))
  } else pinned[["linked"]] %||% list()

  rec <- list(
    schema_version = 1L,
    study = "MA-TreeSeg pilot, desk stage: inventory of the published assets",
    accessed_utc = stamp,
    mode = if (is.null(pinned)) "online" else
      paste("offline: files checked against the pinned record of",
            pinned[["accessed_utc"]] %||% "unknown time", "with no network request"),
    client = paste("user agent", MATS_UA, "with no account, token, cookie or referrer;",
                   "no release file was installed, imported, executed or deserialised"),
    record = record,
    metadata_responses = unname(meta),
    landing_page_links = if (is.null(links)) NULL else lapply(links, I),
    summary = list(files = nrow(files), obtained = sum(!missing),
                   not_obtained = sum(missing)),
    files = per_file,
    dataset_routes = dataset_routes,
    linked = linked)
  jsonlite::write_json(rec, file.path(run, "ma-treeseg-assets.json"), auto_unbox = TRUE,
                       pretty = TRUE, digits = NA, na = "null", null = "null")
  cat(sprintf("mats: %d files listed, %d obtained, %d not obtained; record %s\n",
              nrow(files), sum(!missing), sum(missing),
              file.path(run, "ma-treeseg-assets.json")))
  invisible(rec)
}

run_main <- function() {
  A <- mats_args()
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "ma_treeseg_pilot") else A[["OUT"]]
  now <- Sys.time()
  run <- file.path(normalizePath(out, mustWork = FALSE),
                   paste0("inventory-", format(now, "%Y%m%dT%H%M%SZ", tz = "UTC")))
  from <- A[["FROM"]]
  if (!is.null(from) && !dir.exists(from)) stop("mats: FROM= ", from, " is not a folder",
                                                call. = FALSE)
  pinned <- if (is.null(A[["PINNED"]])) NULL else {
    if (!file.exists(A[["PINNED"]])) stop("mats: PINNED= ", A[["PINNED"]], " does not exist",
                                          call. = FALSE)
    .mats_json(A[["PINNED"]])
  }
  mats_inventory(run, try_downloads = !identical(A[["FETCH"]], "0"), from_dir = from,
                 now = now, pinned = pinned)
  if (!is.null(A[["RECORD"]])) {
    if (!file.copy(file.path(run, "ma-treeseg-assets.json"), A[["RECORD"]], overwrite = TRUE))
      stop("mats: cannot write ", A[["RECORD"]], call. = FALSE)
    cat("mats: record copied to", A[["RECORD"]], "\n")
  }
}

if (sys.nframe() == 0L) run_main()
