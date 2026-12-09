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

# Inventory of the TreeLite3D assets for the desk stage of a possible detector
# arm (results/treelite3d-arm-results.md). It checks the pins of
# docs/treelite3d-assets.json and stops, naming every difference, when one does
# not hold:
#   1. each pinned GitHub commit (the upstream repository and the third-party
#      evaluation) exists with its recorded commit date, read from the GitHub
#      REST API, and each pinned file at that commit has its recorded size and
#      SHA-256 (read from raw.githubusercontent.com);
#   2. the public Google Drive folder that the upstream README links still
#      lists every pinned checkpoint file under its recorded file id;
#   3. every pinned checkpoint file is in <OUT>/checkpoint with its recorded
#      size and SHA-256. A missing file is fetched over plain HTTPS through
#      Google Drive's public download route (the virus-scan warning form's
#      uuid confirms a large file, and the form must name the pinned file id)
#      into <file>.part, checked, and only then renamed; a download that fails
#      the check is removed. A file already in place that differs is kept and
#      refused.
# CHECK=local runs step 3 alone on the files already in place, offline.
#
# The checkpoints are pickles. This script hashes them and never opens them
# with a deserialiser; it installs, builds and runs nothing.
#
# The receipt <OUT>/inventory_receipt.json (check time, SHA-256 of the record,
# what each check saw) is written only when every check passes; one left by
# an earlier run is removed first. The current head of each repository's
# branch is reported for information: a head that has moved past the pin is
# not a failure. Requests carry the generic user agent "research-client" and
# no token, account or other detail of the user or the machine.
#
# Usage:
#   Rscript scripts/inventory_treelite3d_assets.R [OUT=<dir>] [ASSETS=<json>]
#     [CHECK=all|local]
# Defaults: OUT = $CLAUDE_JOB_DIR/treelite3d_arm,
#           ASSETS = docs/treelite3d-assets.json of the repository,
#           CHECK = all.

TL3D_UA <- "research-client"
TL3D_REPO_KEYS <- c("upstream", "third_party_evaluation")
TL3D_CHECKS <- c("all", "local")

`%||%` <- function(a, b) if (is.null(a)) b else a

.tl3d_is_hex <- function(x, n)
  is.character(x) && length(x) == 1L && !is.na(x) && grepl(sprintf("^[0-9a-f]{%d}$", n), x)
.tl3d_is_token <- function(x)
  is.character(x) && length(x) == 1L && !is.na(x) && grepl("^[A-Za-z0-9_-]+$", x)
.tl3d_is_count <- function(x)
  is.numeric(x) && length(x) == 1L && !is.na(x) && x >= 1 && x == floor(x)
.tl3d_num <- function(x) format(as.numeric(x), scientific = FALSE, trim = TRUE)

# An ISO 8601 time with seconds and a zone (Z or +hh:mm), as POSIXct in UTC;
# NA for anything else.
tl3d_parse_time <- function(x) {
  na <- as.POSIXct(NA, tz = "UTC")
  if (!is.character(x) || length(x) != 1L || is.na(x)) return(na)
  m <- regmatches(x, regexec(
    "^([0-9]{4}-[0-9]{2}-[0-9]{2})T([0-9]{2}:[0-9]{2}:[0-9]{2})(Z|([+-])([0-9]{2}):([0-9]{2}))$",
    x))[[1]]
  if (!length(m)) return(na)
  t <- as.POSIXct(paste(m[2], m[3]), format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
  if (m[4] != "Z") {
    off <- (as.integer(m[6]) * 60 + as.integer(m[7])) * 60
    t <- if (m[5] == "+") t - off else t + off
  }
  t
}

# Stops naming every malformed field of a parsed asset record.
tl3d_validate_assets <- function(a) {
  bad <- character()
  add <- function(...) bad <<- c(bad, paste0(...))
  if (!is.list(a)) stop("tl3d: the asset record is not a JSON object", call. = FALSE)
  for (k in TL3D_REPO_KEYS) {
    r <- a[[k]]
    if (!is.list(r)) { add(k, ": missing"); next }
    if (!is.character(r$repo) || length(r$repo) != 1L ||
        !grepl("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", r$repo)) add(k, ".repo: not owner/name")
    if (!.tl3d_is_hex(r$commit, 40L)) add(k, ".commit: not a 40-character SHA-1")
    if (is.na(tl3d_parse_time(r$commit_date))) add(k, ".commit_date: not an ISO time with zone")
    if (!length(r$files)) { add(k, ".files: empty"); next }
    paths <- vapply(r$files, function(f) {
      p <- f$path
      if (is.character(p) && length(p) == 1L && nzchar(p)) p else NA_character_
    }, character(1))
    if (anyNA(paths)) add(k, ".files: a file has no path")
    if (anyDuplicated(paths[!is.na(paths)])) add(k, ".files: a path is listed twice")
    if (any(grepl("(^/|\\.\\.)", paths[!is.na(paths)]))) add(k, ".files: a path leaves the repository")
    for (i in seq_along(r$files)) {
      f <- r$files[[i]]
      if (!.tl3d_is_count(f$bytes)) add(k, ".files[", i, "].bytes: not a positive whole number")
      if (!.tl3d_is_hex(f$sha256, 64L)) add(k, ".files[", i, "].sha256: not a SHA-256")
    }
  }
  cp <- a$checkpoint
  if (!is.list(cp)) {
    add("checkpoint: missing")
  } else {
    if (!.tl3d_is_token(cp$folder_id)) add("checkpoint.folder_id: not a Drive id")
    if (!length(cp$files)) {
      add("checkpoint.files: empty")
    } else {
      nm <- vapply(cp$files, function(f) {
        n <- f$name
        if (is.character(n) && length(n) == 1L && grepl("^[A-Za-z0-9_.-]+$", n)) n else NA_character_
      }, character(1))
      ids <- vapply(cp$files, function(f) if (.tl3d_is_token(f$drive_id)) f$drive_id else NA_character_,
                    character(1))
      if (anyNA(nm)) add("checkpoint.files: a file has no plain name")
      if (anyNA(ids)) add("checkpoint.files: a file has no Drive id")
      if (anyDuplicated(nm[!is.na(nm)]) || anyDuplicated(ids[!is.na(ids)]))
        add("checkpoint.files: a name or Drive id is listed twice")
      for (i in seq_along(cp$files)) {
        f <- cp$files[[i]]
        if (!.tl3d_is_count(f$bytes)) add("checkpoint.files[", i, "].bytes: not a positive whole number")
        if (!.tl3d_is_hex(f$sha256, 64L)) add("checkpoint.files[", i, "].sha256: not a SHA-256")
        if (!is.null(f$md5) && !.tl3d_is_hex(f$md5, 32L)) add("checkpoint.files[", i, "].md5: not an MD5")
      }
      w <- cp$inference_weight
      if (!is.character(w) || length(w) != 1L || !(w %in% nm))
        add("checkpoint.inference_weight: not one of the pinned files")
    }
  }
  if (length(bad))
    stop("tl3d: the asset record is malformed: ", paste(bad, collapse = "; "), call. = FALSE)
  invisible(TRUE)
}

# The parsed and checked asset record at path.
tl3d_read_assets <- function(path) {
  if (!file.exists(path)) stop("tl3d: no asset record at ", path, call. = FALSE)
  a <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  tl3d_validate_assets(a)
  a
}

## ---- URLs -------------------------------------------------------------------------------------
tl3d_api_commit_url <- function(repo, commit)
  sprintf("https://api.github.com/repos/%s/commits/%s", repo, commit)
tl3d_api_head_url <- function(repo, branch)
  sprintf("https://api.github.com/repos/%s/commits?sha=%s&per_page=1", repo,
          utils::URLencode(branch, reserved = TRUE))
tl3d_raw_url <- function(repo, commit, path)
  sprintf("https://raw.githubusercontent.com/%s/%s/%s", repo, commit,
          paste(vapply(strsplit(path, "/", fixed = TRUE)[[1]], utils::URLencode, character(1),
                       reserved = TRUE), collapse = "/"))
tl3d_folder_url <- function(folder_id)
  sprintf("https://drive.google.com/embeddedfolderview?id=%s", folder_id)
tl3d_download_url <- function(id, uuid = NULL) {
  u <- sprintf("https://drive.usercontent.google.com/download?id=%s&export=download", id)
  if (is.null(uuid)) u else paste0(u, "&confirm=t&uuid=", uuid)
}

## ---- Google Drive pages -----------------------------------------------------------------------
.tl3d_unescape <- function(x) {
  for (p in list(c("&lt;", "<"), c("&gt;", ">"), c("&quot;", "\""), c("&#39;", "'"),
                 c("&amp;", "&")))
    x <- gsub(p[1], p[2], x, fixed = TRUE)
  x
}

# The entries of a Google Drive embedded folder view page: data.frame(id,
# name, modified), one row per listed file, in page order.
tl3d_parse_folder <- function(html) {
  html <- paste(html, collapse = "\n")
  parts <- strsplit(html, "class=\"flip-entry\" id=\"entry-", fixed = TRUE)[[1]][-1]
  one <- function(p, re) {
    m <- regmatches(p, regexec(re, p, perl = TRUE))[[1]]
    if (length(m) >= 2L) .tl3d_unescape(m[2]) else NA_character_
  }
  data.frame(
    id = vapply(parts, one, character(1), re = "^([A-Za-z0-9_-]+)\"", USE.NAMES = FALSE),
    name = vapply(parts, one, character(1), re = "(?s)class=\"flip-entry-title\">([^<]*)<",
                  USE.NAMES = FALSE),
    modified = vapply(parts, one, character(1),
                      re = "(?s)class=\"flip-entry-last-modified\"><div>([^<]*)<",
                      USE.NAMES = FALSE),
    stringsAsFactors = FALSE)
}

# The download form of Google Drive's virus-scan warning page: list(id, uuid),
# or NULL when the page holds no such form.
tl3d_parse_confirm <- function(html) {
  html <- paste(html, collapse = "\n")
  field <- function(nm) {
    m <- regmatches(html, regexec(sprintf("name=\"%s\" value=\"([^\"]*)\"", nm), html))[[1]]
    if (length(m) == 2L) m[2] else NA_character_
  }
  uuid <- field("uuid")
  if (is.na(uuid) || !grepl("^[A-Za-z0-9-]+$", uuid)) return(NULL)
  list(id = field("id"), uuid = uuid)
}

# TRUE when the first bytes of a file are an HTML page rather than a payload.
.tl3d_looks_html <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  b <- readBin(con, "raw", 512L)
  b <- b[b != as.raw(0)]
  length(b) > 0L && grepl("^[[:space:]]*<(!doctype html|html)", rawToChar(b),
                          ignore.case = TRUE, useBytes = TRUE)
}

## ---- Fetching and checking --------------------------------------------------------------------
# The default fetcher: url to the file dest over HTTPS, following redirects,
# with the generic user agent; stops unless the final status is 200. It stops
# a transfer that stalls (under 1 kB/s for two minutes), not a slow one.
tl3d_curl_fetch <- function(url, dest) {
  h <- curl::new_handle(useragent = TL3D_UA, followlocation = TRUE, connecttimeout = 60,
                        low_speed_limit = 1000, low_speed_time = 120)
  r <- curl::curl_fetch_disk(url, dest, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("HTTP status %s", r$status_code), call. = FALSE)
  invisible(dest)
}

.tl3d_fetch_text <- function(fetch, url, tmpdir) {
  tmp <- tempfile("tl3d-", tmpdir = tmpdir)
  on.exit(unlink(tmp))
  fetch(url, tmp)
  paste(readLines(tmp, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

# Size and SHA-256 of a local file against its pin: "" when both hold, else
# what differs.
tl3d_file_problem <- function(path, bytes, sha256) {
  if (!file.exists(path)) return("absent")
  size <- file.size(path)
  if (!isTRUE(size == as.numeric(bytes)))
    return(sprintf("size %s bytes, pinned %s", .tl3d_num(size), .tl3d_num(bytes)))
  got <- digest::digest(file = path, algo = "sha256")
  if (!identical(got, sha256)) return(sprintf("SHA-256 %s, pinned %s", got, sha256))
  ""
}

# What differs between a repository's pin and the GitHub API's answer for the
# pinned commit (parsed JSON).
tl3d_commit_problems <- function(rec, api) {
  p <- character()
  sha <- if (is.list(api)) api$sha else NULL
  if (!identical(sha, rec$commit))
    p <- c(p, sprintf("the API answers commit %s for the pin %s",
                      if (is.character(sha)) sha else "none", rec$commit))
  date <- if (is.list(api) && is.list(api$commit) && is.list(api$commit$committer))
    api$commit$committer$date else NA_character_
  got <- tl3d_parse_time(date)
  if (is.na(got) || !isTRUE(abs(as.numeric(got) - as.numeric(tl3d_parse_time(rec$commit_date))) < 1))
    p <- c(p, sprintf("commit date %s, pinned %s",
                      if (is.character(date)) date else "none", rec$commit_date))
  p
}

.tl3d_check_repo <- function(key, rec, fetch, tmpdir) {
  problems <- character()
  api <- tryCatch(jsonlite::fromJSON(.tl3d_fetch_text(fetch, tl3d_api_commit_url(rec$repo, rec$commit),
                                                      tmpdir), simplifyVector = FALSE),
                  error = function(e) e)
  problems <- if (inherits(api, "error")) paste("commit lookup failed:", conditionMessage(api)) else
    tl3d_commit_problems(rec, api)
  for (f in rec$files) {
    tmp <- tempfile("tl3d-", tmpdir = tmpdir)
    got <- tryCatch({
      fetch(tl3d_raw_url(rec$repo, rec$commit, f$path), tmp)
      tl3d_file_problem(tmp, f$bytes, f$sha256)
    }, error = function(e) paste("fetch failed:", conditionMessage(e)))
    unlink(tmp)
    if (nzchar(got)) problems <- c(problems, sprintf("%s: %s", f$path, got))
  }
  branch <- rec$branch %||% "main"
  head <- tryCatch({
    h <- jsonlite::fromJSON(.tl3d_fetch_text(fetch, tl3d_api_head_url(rec$repo, branch), tmpdir),
                            simplifyVector = FALSE)
    list(branch = branch, commit = h[[1]]$sha, commit_date = h[[1]]$commit$committer$date)
  }, error = function(e) list(branch = branch, error = conditionMessage(e)))
  list(problems = if (length(problems)) paste0(key, ": ", problems) else character(),
       observed = list(repo = rec$repo, commit = rec$commit, commit_date = rec$commit_date,
                       files_verified = length(rec$files), branch_head = head))
}

.tl3d_check_folder <- function(cp, fetch, tmpdir) {
  html <- tryCatch(.tl3d_fetch_text(fetch, tl3d_folder_url(cp$folder_id), tmpdir),
                   error = function(e) e)
  if (inherits(html, "error"))
    return(list(problems = paste("checkpoint folder: listing failed:", conditionMessage(html)),
                observed = NULL))
  ent <- tl3d_parse_folder(html)
  problems <- character()
  for (f in cp$files) {
    hit <- ent[ent$id == f$drive_id, , drop = FALSE]
    if (!nrow(hit))
      problems <- c(problems, sprintf("checkpoint folder: %s is not listed under id %s",
                                      f$name, f$drive_id))
    else if (!identical(hit$name[1], f$name))
      problems <- c(problems, sprintf("checkpoint folder: id %s is listed as %s, pinned as %s",
                                      f$drive_id, hit$name[1], f$name))
  }
  pinned <- vapply(cp$files, function(f) f$drive_id, character(1))
  list(problems = problems,
       observed = list(folder_id = cp$folder_id, listed = ent,
                       unpinned_entries = ent$name[!ent$id %in% pinned]))
}

# One pinned Drive file to dest through <dest>.part: "" when it arrives and
# verifies, else what failed. The .part file never outlives the call.
.tl3d_get_drive_file <- function(f, dest, fetch) {
  part <- paste0(dest, ".part")
  unlink(part)
  on.exit(unlink(part), add = TRUE)
  fetch(tl3d_download_url(f$drive_id), part)
  if (.tl3d_looks_html(part)) {
    form <- tl3d_parse_confirm(readLines(part, warn = FALSE))
    if (is.null(form)) return("Google Drive answered with a page that holds no download form")
    if (!identical(form$id, f$drive_id))
      return(sprintf("the download form names file %s, not the pinned %s",
                     if (is.na(form$id)) "none" else form$id, f$drive_id))
    unlink(part)
    fetch(tl3d_download_url(f$drive_id, form$uuid), part)
    if (.tl3d_looks_html(part))
      return("Google Drive answered the confirmed request with a page again")
  }
  p <- tl3d_file_problem(part, f$bytes, f$sha256)
  if (nzchar(p)) return(p)
  if (!file.rename(part, dest)) return("could not rename the verified download")
  ""
}

.tl3d_check_checkpoints <- function(cp, dir, fetch, download) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  status <- list()
  problems <- character()
  for (f in cp$files) {
    dest <- file.path(dir, f$name)
    if (file.exists(dest)) {
      p <- tl3d_file_problem(dest, f$bytes, f$sha256)
      if (nzchar(p)) problems <- c(problems, sprintf("checkpoint %s: %s (kept in place)", f$name, p))
      else status[[f$name]] <- "present"
    } else if (!download) {
      problems <- c(problems, sprintf("checkpoint %s: absent from %s", f$name, dir))
    } else {
      p <- tryCatch(.tl3d_get_drive_file(f, dest, fetch),
                    error = function(e) paste("fetch failed:", conditionMessage(e)))
      if (nzchar(p)) problems <- c(problems, sprintf("checkpoint %s: %s (download removed)", f$name, p))
      else status[[f$name]] <- "downloaded"
    }
  }
  list(problems = problems, status = status)
}

# Runs the checks of the header on the record at assets_path, with out as the
# output folder, and writes the receipt when every check passes. fetch(url,
# dest) is the fetcher (tl3d_curl_fetch by default; tests inject their own).
# Returns the receipt invisibly; stops naming every failed check.
tl3d_inventory <- function(assets_path, out, check = "all", fetch = tl3d_curl_fetch,
                           now = Sys.time()) {
  if (!is.character(check) || length(check) != 1L || !(check %in% TL3D_CHECKS))
    stop("tl3d: CHECK must be one of ", paste(TL3D_CHECKS, collapse = ", "), call. = FALSE)
  if (!is.function(fetch)) stop("tl3d: fetch must be a function(url, dest)", call. = FALSE)
  a <- tl3d_read_assets(assets_path)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(out)) stop("tl3d: cannot create ", out, call. = FALSE)
  receipt <- file.path(out, "inventory_receipt.json")
  unlink(receipt)
  problems <- character()
  observed <- list()
  if (check == "all") {
    for (k in TL3D_REPO_KEYS) {
      r <- .tl3d_check_repo(k, a[[k]], fetch, out)
      problems <- c(problems, r$problems)
      observed[[k]] <- r$observed
    }
    fr <- .tl3d_check_folder(a$checkpoint, fetch, out)
    problems <- c(problems, fr$problems)
    observed$checkpoint_folder <- fr$observed
  }
  cr <- .tl3d_check_checkpoints(a$checkpoint, file.path(out, "checkpoint"), fetch,
                                download = check == "all")
  problems <- c(problems, cr$problems)
  if (length(problems))
    stop(sprintf("tl3d: %d check(s) failed, no receipt written: %s", length(problems),
                 paste(problems, collapse = "; ")), call. = FALSE)
  rec <- list(checked_at = format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), check = check,
              assets_sha256 = digest::digest(file = assets_path, algo = "sha256"),
              observed = observed, checkpoint = cr$status,
              inference_weight = a$checkpoint$inference_weight)
  tmp <- paste0(receipt, ".part")
  jsonlite::write_json(rec, tmp, auto_unbox = TRUE, pretty = TRUE, dataframe = "rows")
  if (!file.rename(tmp, receipt)) stop("tl3d: cannot write ", receipt, call. = FALSE)
  for (k in intersect(TL3D_REPO_KEYS, names(observed))) {
    h <- observed[[k]]$branch_head
    msg <- if (!is.null(h$error)) sprintf("head of %s not read (%s)", h$branch, h$error) else
      if (identical(h$commit, a[[k]]$commit)) sprintf("%s is still the head of %s", a[[k]]$commit, h$branch) else
        sprintf("head of %s is now %s (%s); the pin stays %s", h$branch, h$commit, h$commit_date,
                a[[k]]$commit)
    cat(sprintf("tl3d: %s %s verified at %s; %s\n", k, a[[k]]$repo, a[[k]]$commit, msg))
  }
  extra <- observed$checkpoint_folder$unpinned_entries
  if (length(extra))
    cat(sprintf("tl3d: the checkpoint folder also lists %s (not pinned)\n",
                paste(extra, collapse = ", ")))
  for (n in names(cr$status))
    cat(sprintf("tl3d: checkpoint %s %s and verified\n", n, cr$status[[n]]))
  cat(sprintf("tl3d: every check passed (CHECK=%s); receipt %s\n", check, receipt))
  invisible(rec)
}

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=". An argument without "=", or an unknown, repeated or empty key,
# stops instead of being ignored.
.tl3d_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("tl3d: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("OUT", "ASSETS", "CHECK")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("tl3d: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("tl3d: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("tl3d: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

run_main <- function() {
  A <- .tl3d_args()
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "treelite3d_arm") else A[["OUT"]]
  assets <- if (is.null(A[["ASSETS"]])) file.path(.ROOT, "docs", "treelite3d-assets.json") else
    A[["ASSETS"]]
  tl3d_inventory(normalizePath(assets, mustWork = FALSE), normalizePath(out, mustWork = FALSE),
                 check = if (is.null(A[["CHECK"]])) "all" else A[["CHECK"]])
}

if (sys.nframe() == 0L) run_main()
