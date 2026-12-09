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

# Inventory of the published WS-ICCE implementation (watershed crowns split by
# connection-centre-evolution clustering) at one pinned commit, for the
# feasibility record results/ws-icce-pilot-results.md.
#
# The pin is docs/ws-icce-upstream.json: the commit, the HTTPS URL of GitHub's
# source archive of that commit, the archive's size and SHA-256, the name of
# its top-level directory and the size and SHA-256 of every file in it.
#
# Steps, in this order:
#   1. An archive already in <OUT>/archive with the pinned size and SHA-256 is
#      used as it is (status "present"). A cached archive that differs is
#      renamed to <file>.cached.rejected, and the archive is fetched into
#      <file>.part and checked against both. A download that differs is
#      renamed to <file>.rejected and the run stops before anything is
#      unpacked. GitHub builds these archives on request: a mismatch can mean
#      changed contents or a changed compression, and rejected files are kept
#      so the two can be told apart by hand.
#   2. The commit that git wrote into the archive's pax header must equal the
#      pinned commit when the header is present.
#   3. The archive's entries are listed; an absolute path, a drive letter, a
#      backslash, a ".." component or a second top-level directory stops the
#      run. The archive is then unpacked with R's own tar reader into
#      <OUT>/src, which must not exist or must be empty, and every unpacked
#      file must be a regular file (no symbolic links) whose size and SHA-256
#      equal the pinned file table, with no file missing or extra.
#   4. upstream_files.csv (path relative to the top-level directory, bytes,
#      SHA-256, kind by extension) and upstream_record.json (commit, archive,
#      status, counts, files named like a licence, the pin's own SHA-256 and
#      the time of the check) are written to <OUT>, each through a .part file.
#
# The script downloads, unpacks and hashes only. It never sources or runs
# anything it downloads: it reads the archive only to hash it, to list its
# entries and to read the commit in its header, and it writes nothing outside
# <OUT>.
# Requests carry a generic user agent ("research-client") and no other
# information about the user or the machine. The downloaded files are not
# redistributed: the upstream repository states no licence.
#
# Usage:
#   Rscript scripts/inventory_ws_icce_upstream.R [PIN=<json>] [OUT=<dir>]
# Defaults: PIN = docs/ws-icce-upstream.json of the repository,
#           OUT = $CLAUDE_JOB_DIR/ws_icce_upstream.

WSICCE_ARGS <- c("PIN", "OUT")

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=". An argument without "=", or an unknown, repeated or empty key,
# stops instead of being ignored.
wsicce_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("ws-icce: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), WSICCE_ARGS)
  if (length(bad)) stop("ws-icce: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(WSICCE_ARGS, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("ws-icce: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("ws-icce: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

wsicce_sha256 <- function(path) digest::digest(file = path, algo = "sha256")

# The pin file as a list, with $files a data.frame (path, bytes, sha256).
# Stops when a field is missing or malformed.
wsicce_read_pin <- function(path) {
  if (!file.exists(path)) stop("ws-icce: pin file not found: ", path, call. = FALSE)
  p <- jsonlite::read_json(path, simplifyVector = TRUE)
  need <- c("repository", "commit", "archive_url", "archive_sha256", "archive_bytes",
            "archive_top_dir", "files")
  miss <- setdiff(need, names(p))
  if (length(miss)) stop("ws-icce: the pin lacks ", paste(miss, collapse = ", "), call. = FALSE)
  if (!is.character(p$commit) || !grepl("^[0-9a-f]{40}$", p$commit))
    stop("ws-icce: the pinned commit is not a 40-character hexadecimal id", call. = FALSE)
  if (!is.character(p$archive_sha256) || !grepl("^[0-9a-f]{64}$", p$archive_sha256))
    stop("ws-icce: the pinned archive SHA-256 is not 64 hexadecimal characters", call. = FALSE)
  if (!is.character(p$archive_url) || !startsWith(p$archive_url, "https://"))
    stop("ws-icce: the archive URL must use HTTPS", call. = FALSE)
  if (!grepl(p$commit, p$archive_url, fixed = TRUE))
    stop("ws-icce: the archive URL does not name the pinned commit", call. = FALSE)
  if (!is.numeric(p$archive_bytes) || length(p$archive_bytes) != 1L || p$archive_bytes <= 0)
    stop("ws-icce: the pinned archive size is not a positive number", call. = FALSE)
  if (!is.character(p$archive_top_dir) || length(p$archive_top_dir) != 1L ||
      !nzchar(p$archive_top_dir) || grepl("[/\\\\]|^\\.\\.?$", p$archive_top_dir))
    stop("ws-icce: the archive's top-level directory must be one plain name", call. = FALSE)
  f <- as.data.frame(p$files, stringsAsFactors = FALSE)
  if (!nrow(f) || !all(c("path", "bytes", "sha256") %in% names(f)))
    stop("ws-icce: the pinned file table needs rows with path, bytes and sha256", call. = FALSE)
  if (anyDuplicated(f$path)) stop("ws-icce: a path is pinned twice", call. = FALSE)
  if (!all(grepl("^[0-9a-f]{64}$", f$sha256)))
    stop("ws-icce: a pinned file SHA-256 is malformed", call. = FALSE)
  p$files <- f[, c("path", "bytes", "sha256")]
  p
}

# Checks the file at `path` against the pinned archive size and SHA-256.
# Returns list(ok, sha256, bytes, problem); problem is "" when ok.
wsicce_check_archive <- function(path, pin) {
  if (!file.exists(path))
    return(list(ok = FALSE, sha256 = NA_character_, bytes = NA_real_, problem = "absent"))
  sha <- wsicce_sha256(path)
  bytes <- as.numeric(file.size(path))
  problems <- c(
    if (!identical(sha, pin$archive_sha256))
      sprintf("SHA-256 %s, pinned %s", sha, pin$archive_sha256),
    if (!isTRUE(bytes == as.numeric(pin$archive_bytes)))
      sprintf("%.0f bytes, pinned %.0f", bytes, as.numeric(pin$archive_bytes)))
  list(ok = !length(problems), sha256 = sha, bytes = bytes,
       problem = paste(problems, collapse = "; "))
}

# The commit id that `git archive` writes into the pax global header at the
# start of a gzipped tar ("comment=<40 hex>"), or NA when there is none.
wsicce_archive_commit <- function(path) {
  con <- gzfile(path, "rb")
  on.exit(close(con))
  b <- readBin(con, "raw", 2048L)
  if (!length(b)) return(NA_character_)
  b[b == as.raw(0L)] <- as.raw(32L)
  s <- rawToChar(b)
  m <- regmatches(s, regexpr("comment=[0-9a-f]{40}", s))
  if (length(m)) sub("^comment=", "", m) else NA_character_
}

# Archive entries that could land outside the directory they are unpacked
# into, or whose meaning differs between systems: absolute paths, drive
# letters, backslashes and ".." components.
wsicce_unsafe_entries <- function(entries) {
  parts <- strsplit(entries, "/", fixed = TRUE)
  bad <- startsWith(entries, "/") | grepl("^[A-Za-z]:", entries) |
    grepl("\\", entries, fixed = TRUE) |
    vapply(parts, function(p) any(p == ".."), logical(1))
  entries[bad]
}

# A coarse kind for each path, from its extension.
wsicce_file_kind <- function(path) {
  ext <- tolower(tools::file_ext(path))
  kind <- rep("other", length(ext))
  kind[ext == "m"] <- "MATLAB"
  kind[ext == "r"] <- "R"
  kind[ext == "py"] <- "Python"
  kind[ext %in% c("md", "txt")] <- "text"
  kind[ext %in% c("las", "laz")] <- "point cloud"
  kind[ext == "rhistory"] <- "R history"
  kind
}

# Every file under `root` (hidden files included), sorted by path in byte
# order: path relative to root, bytes, SHA-256 and kind. Stops on a symbolic
# link.
wsicce_file_table <- function(root) {
  rel <- list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  rel <- rel[order(rel, method = "radix")]
  full <- file.path(root, rel)
  if (any(nzchar(Sys.readlink(full))))
    stop("ws-icce: a symbolic link was unpacked: ",
         paste(rel[nzchar(Sys.readlink(full))], collapse = ", "), call. = FALSE)
  data.frame(path = rel, bytes = as.numeric(file.size(full)),
             sha256 = vapply(full, wsicce_sha256, character(1), USE.NAMES = FALSE),
             kind = wsicce_file_kind(rel), stringsAsFactors = FALSE)
}

# Differences between an unpacked file table and the pinned one, one line
# each; character(0) when they agree.
wsicce_compare_files <- function(got, pinned) {
  d <- character()
  miss <- setdiff(pinned$path, got$path)
  extra <- setdiff(got$path, pinned$path)
  if (length(miss)) d <- c(d, paste("missing:", miss))
  if (length(extra)) d <- c(d, paste("not pinned:", extra))
  both <- intersect(pinned$path, got$path)
  g <- got[match(both, got$path), , drop = FALSE]
  p <- pinned[match(both, pinned$path), , drop = FALSE]
  nb <- both[as.numeric(g$bytes) != as.numeric(p$bytes)]
  ns <- both[g$sha256 != p$sha256]
  if (length(nb)) d <- c(d, paste("size differs:", nb))
  if (length(ns)) d <- c(d, paste("SHA-256 differs:", ns))
  d
}

# Paths whose file name marks a licence or notice file.
wsicce_licence_files <- function(paths)
  paths[grepl("^(licen[cs]e|copying|copyright|notice|unlicense)([._-].*)?$",
              tolower(basename(paths)))]

# The default fetcher: url to dest over HTTPS, following redirects, with the
# generic user agent; stops unless the final status is 200.
wsicce_curl_fetch <- function(url, dest) {
  h <- curl::new_handle(useragent = "research-client", followlocation = TRUE,
                        connecttimeout = 60, low_speed_limit = 1000, low_speed_time = 120)
  r <- curl::curl_fetch_disk(url, dest, handle = h)
  if (!identical(as.integer(r$status_code), 200L))
    stop(sprintf("HTTP status %s", r$status_code), call. = FALSE)
  invisible(dest)
}

.wsicce_write_atomic <- function(path, writer) {
  tmp <- paste0(path, ".part")
  unlink(tmp)
  writer(tmp)
  if (!file.rename(tmp, path)) stop("ws-icce: cannot write ", path, call. = FALSE)
  invisible(path)
}

# Runs the inventory (see the header) for the pin list `pin` into `out`.
# fetch(url, dest) is the fetcher (tests inject their own); pin_path is the
# pin file, recorded with its SHA-256. Returns the record as a list,
# invisibly.
wsicce_inventory <- function(pin, out, fetch = wsicce_curl_fetch, pin_path = NA_character_,
                             now = Sys.time()) {
  if (!is.function(fetch)) stop("ws-icce: fetch must be a function(url, dest)", call. = FALSE)
  src <- file.path(out, "src")
  if (dir.exists(src) && length(list.files(src, all.files = TRUE, no.. = TRUE)))
    stop("ws-icce: ", src, " is not empty; use a fresh OUT= or remove it", call. = FALSE)
  adir <- file.path(out, "archive")
  dir.create(adir, recursive = TRUE, showWarnings = FALSE)
  arch <- file.path(adir, paste0(basename(pin$repository), "-", pin$commit, ".tar.gz"))

  chk <- wsicce_check_archive(arch, pin)
  status <- "present"
  if (!chk$ok) {
    if (file.exists(arch)) {
      kept <- paste0(arch, ".cached.rejected")
      if (!file.rename(arch, kept)) stop("ws-icce: cannot rename ", arch, call. = FALSE)
      message("ws-icce: the cached archive differs from the pin (", chk$problem,
              "); kept as ", kept)
    }
    part <- paste0(arch, ".part")
    unlink(part)
    status <- "downloaded"
    got <- tryCatch({ fetch(pin$archive_url, part); "" },
                    error = function(e) conditionMessage(e))
    if (nzchar(got)) {
      unlink(part)
      stop("ws-icce: download failed: ", got, call. = FALSE)
    }
    if (!file.exists(part)) stop("ws-icce: the download wrote no file", call. = FALSE)
    chk <- wsicce_check_archive(part, pin)
    if (!chk$ok) {
      rejected <- paste0(arch, ".rejected")
      file.rename(part, rejected)
      stop("ws-icce: the archive of commit ", pin$commit, " differs from the pin (",
           chk$problem, "); nothing was unpacked; the download is kept as ", rejected,
           call. = FALSE)
    }
    if (!file.rename(part, arch)) stop("ws-icce: cannot rename ", part, call. = FALSE)
  }

  header_commit <- wsicce_archive_commit(arch)
  if (!is.na(header_commit) && !identical(header_commit, pin$commit))
    stop("ws-icce: the archive header names commit ", header_commit, ", pinned ",
         pin$commit, call. = FALSE)

  entries <- withCallingHandlers(
    utils::untar(arch, list = TRUE, tar = "internal"),
    warning = function(w)
      if (grepl("pax global", conditionMessage(w), fixed = TRUE)) invokeRestart("muffleWarning"))
  bad <- wsicce_unsafe_entries(entries)
  if (length(bad)) stop("ws-icce: unsafe archive entries: ", paste(bad, collapse = ", "),
                        call. = FALSE)
  top <- unique(sub("/.*$", "", entries))
  if (!identical(top, pin$archive_top_dir))
    stop("ws-icce: the archive's top-level entries are ", paste(top, collapse = ", "),
         "; pinned ", pin$archive_top_dir, call. = FALSE)

  dir.create(src, recursive = TRUE, showWarnings = FALSE)
  withCallingHandlers(
    utils::untar(arch, exdir = src, tar = "internal"),
    warning = function(w)
      if (grepl("pax global", conditionMessage(w), fixed = TRUE)) invokeRestart("muffleWarning"))
  outside <- setdiff(list.files(src, all.files = TRUE, no.. = TRUE), pin$archive_top_dir)
  if (length(outside)) stop("ws-icce: unpacked outside the top-level directory: ",
                            paste(outside, collapse = ", "), call. = FALSE)
  tab <- wsicce_file_table(file.path(src, pin$archive_top_dir))
  diffs <- wsicce_compare_files(tab, pin$files)
  if (length(diffs)) stop("ws-icce: the unpacked files differ from the pin: ",
                          paste(diffs, collapse = "; "), call. = FALSE)

  csv <- file.path(out, "upstream_files.csv")
  .wsicce_write_atomic(csv, function(p) utils::write.csv(tab, p, row.names = FALSE))
  kinds <- table(tab$kind)
  rec <- list(
    repository = pin$repository, commit = pin$commit,
    archive_url = pin$archive_url, archive_sha256 = chk$sha256, archive_bytes = chk$bytes,
    archive_header_commit = header_commit, archive_top_dir = pin$archive_top_dir,
    archive_status = status,
    checked_utc = format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    pin_file = pin_path,
    pin_sha256 = if (!is.na(pin_path) && file.exists(pin_path)) wsicce_sha256(pin_path) else
      NA_character_,
    n_files = nrow(tab), files_bytes = sum(tab$bytes),
    files_by_kind = as.list(stats::setNames(as.integer(kinds), names(kinds))),
    files_csv = basename(csv), files_csv_sha256 = wsicce_sha256(csv),
    licence_files = I(wsicce_licence_files(tab$path)),
    executed = FALSE,
    note = "Downloaded, unpacked and hashed only; no upstream file was sourced or run.",
    r_version = R.version.string)
  .wsicce_write_atomic(file.path(out, "upstream_record.json"), function(p)
    jsonlite::write_json(rec, p, auto_unbox = TRUE, pretty = TRUE, digits = NA, na = "null"))
  cat(sprintf(paste("ws-icce: commit %s, archive %s (%s), %d files, %.0f bytes,",
                    "licence files: %s; wrote %s\n"),
              pin$commit, chk$sha256, status, nrow(tab), sum(tab$bytes),
              if (length(rec$licence_files)) paste(rec$licence_files, collapse = ", ") else "none",
              out))
  invisible(rec)
}

run_main <- function() {
  A <- wsicce_args()
  pin_path <- if (is.null(A[["PIN"]])) file.path(.ROOT, "docs", "ws-icce-upstream.json") else
    A[["PIN"]]
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "ws_icce_upstream") else A[["OUT"]]
  pin_path <- normalizePath(pin_path, mustWork = TRUE)
  out <- normalizePath(out, mustWork = FALSE)
  wsicce_inventory(wsicce_read_pin(pin_path), out, pin_path = pin_path)
}

if (sys.nframe() == 0L) run_main()
