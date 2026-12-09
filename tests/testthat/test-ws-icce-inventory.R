# Unit tests for the WS-ICCE upstream inventory (inventory_ws_icce_upstream.R):
# argument parsing, the pin reader, the archive hash check, the commit in the
# archive header, unsafe archive entries, the file table and its comparison
# with the pin, licence file names, and the whole inventory on a small local
# archive with an injected fetcher, including its refusals (an archive that
# differs from the pin, a header naming another commit, unsafe entries) and a
# cached archive that differs. No network; nothing downloaded is run.
source(file.path("..", "..", "scripts", "inventory_ws_icce_upstream.R"), local = TRUE)

wi_commit <- strrep("ab12", 10)

wi_dir <- function(prefix = "wsicce") {
  d <- tempfile(prefix)
  dir.create(d)
  normalizePath(d)
}

# A small source tree under <stage>/<top>: two code files in two folders, a
# hidden empty file and a text file; packed with R's own tar into a gzipped
# archive. Returns the archive path, its top directory and its pinned file
# table.
wi_fixture <- function() {
  stage <- wi_dir("stage")
  top <- paste0("repo-", wi_commit)
  dir.create(file.path(stage, top, "R"), recursive = TRUE)
  writeLines(c("function y = f(x)", "y = x + 1;"), file.path(stage, top, "f.m"))
  writeLines("x <- 1", file.path(stage, top, "R", "g.R"))
  file.create(file.path(stage, top, "R", ".Rhistory"))
  writeLines("Read me.", file.path(stage, top, "README.md"))
  arch <- file.path(wi_dir("fixture"), "fixture.tar.gz")
  old <- setwd(stage)
  on.exit(setwd(old))
  utils::tar(arch, files = top, compression = "gzip", tar = "internal")
  files <- data.frame(
    path = c("R/.Rhistory", "R/g.R", "README.md", "f.m"),
    stringsAsFactors = FALSE)
  full <- file.path(stage, top, files$path)
  files$bytes <- as.numeric(file.size(full))
  files$sha256 <- vapply(full, function(f) digest::digest(file = f, algo = "sha256"),
                         character(1), USE.NAMES = FALSE)
  list(archive = arch, top = top, files = files)
}

wi_pin <- function(fx, sha = NULL, bytes = NULL) {
  list(repository = "https://example.org/owner/repo", commit = wi_commit,
       archive_url = paste0("https://example.org/owner/repo/tar.gz/", wi_commit),
       archive_sha256 = if (is.null(sha)) digest::digest(file = fx$archive, algo = "sha256") else sha,
       archive_bytes = if (is.null(bytes)) as.numeric(file.size(fx$archive)) else bytes,
       archive_top_dir = fx$top, files = fx$files)
}

# A gzipped tar written byte by byte (ustar headers), so that a test can hold
# entry names R's own tar writer would not produce. `entries` maps each name
# to its text content.
wi_ustar <- function(path, entries) {
  oct <- function(x, width) c(charToRaw(sprintf(paste0("%0", width - 1L, "o"), x)), as.raw(0L))
  field <- function(s, width) { r <- charToRaw(s); c(r, raw(width - length(r))) }
  con <- gzfile(path, "wb")
  on.exit(close(con))
  for (nm in names(entries)) {
    body <- charToRaw(entries[[nm]])
    h <- c(field(nm, 100L), oct(420L, 8L), oct(0L, 8L), oct(0L, 8L), oct(length(body), 12L),
           oct(0L, 12L), charToRaw(strrep(" ", 8L)), charToRaw("0"), raw(100L),
           charToRaw("ustar"), as.raw(0L), charToRaw("00"), raw(32L), raw(32L), raw(8L),
           raw(8L), raw(155L), raw(12L))
    stopifnot(length(h) == 512L)
    h[149:156] <- c(charToRaw(sprintf("%06o", sum(as.integer(h)))), as.raw(0L), charToRaw(" "))
    writeBin(h, con)
    writeBin(c(body, raw((512L - length(body) %% 512L) %% 512L)), con)
  }
  writeBin(raw(1024L), con)
  invisible(path)
}

# A fetcher that copies the fixture and counts its calls.
wi_fetcher <- function(fx) {
  calls <- 0L
  f <- function(url, dest) {
    calls <<- calls + 1L
    stopifnot(file.copy(fx$archive, dest, overwrite = TRUE))
    invisible(dest)
  }
  list(fetch = f, calls = function() calls)
}

test_that("arguments are KEY=VALUE with known, single, non-empty keys", {
  A <- wsicce_args(c("OUT=/x/y", "PIN=a=b.json"))
  expect_identical(A[["OUT"]], "/x/y")
  expect_identical(A[["PIN"]], "a=b.json")
  expect_length(wsicce_args(character()), 0L)
  expect_error(wsicce_args("OUT"), "KEY=VALUE")
  expect_error(wsicce_args("OUTDIR=/x"), "unknown argument OUTDIR=")
  expect_error(wsicce_args(c("OUT=/a", "OUT=/b")), "twice")
  expect_error(wsicce_args("OUT="), "needs a value")
})

test_that("the pin reader accepts a well-formed pin and rejects malformed ones", {
  fx <- wi_fixture()
  pin <- wi_pin(fx)
  f <- file.path(wi_dir(), "pin.json")
  jsonlite::write_json(pin, f, auto_unbox = TRUE, digits = NA)
  p <- wsicce_read_pin(f)
  expect_identical(p$commit, wi_commit)
  expect_identical(p$files$path, fx$files$path)
  expect_equal(p$files$bytes, fx$files$bytes)
  bad <- function(...) {
    q <- utils::modifyList(pin, list(...))
    jsonlite::write_json(q, f, auto_unbox = TRUE, digits = NA)
    wsicce_read_pin(f)
  }
  expect_error(bad(commit = "d664a2c"), "40-character")
  expect_error(bad(archive_sha256 = "abc"), "64 hexadecimal")
  expect_error(bad(archive_url = sub("^https", "http", pin$archive_url)), "HTTPS")
  expect_error(bad(archive_url = "https://example.org/owner/repo/tar.gz/main"),
               "does not name the pinned commit")
  expect_error(bad(archive_top_dir = "../up"), "one plain name")
  q <- pin; q$files <- NULL
  jsonlite::write_json(q, f, auto_unbox = TRUE, digits = NA)
  expect_error(wsicce_read_pin(f), "lacks files")
  expect_error(wsicce_read_pin(file.path(wi_dir(), "none.json")), "not found")
})

test_that("the repository's pin file is well-formed and self-consistent", {
  p <- wsicce_read_pin(file.path("..", "..", "docs", "ws-icce-upstream.json"))
  raw <- jsonlite::read_json(file.path("..", "..", "docs", "ws-icce-upstream.json"))
  expect_identical(p$commit, "d664a2ca15649aa1e628ea42da8b2c89b44253cf")
  expect_identical(p$archive_top_dir, paste0("ITS_WS_ICCE-", p$commit))
  expect_equal(nrow(p$files), raw$n_files)
  expect_equal(sum(p$files$bytes), raw$files_bytes)
  expect_identical(p$files$path, p$files$path[order(p$files$path, method = "radix")])
})

test_that("the archive check compares size and SHA-256 with the pin", {
  fx <- wi_fixture()
  ok <- wsicce_check_archive(fx$archive, wi_pin(fx))
  expect_true(ok$ok)
  expect_identical(ok$problem, "")
  expect_identical(ok$sha256, digest::digest(file = fx$archive, algo = "sha256"))
  wrong <- wsicce_check_archive(fx$archive, wi_pin(fx, sha = strrep("0", 64)))
  expect_false(wrong$ok)
  expect_match(wrong$problem, "SHA-256 [0-9a-f]{64}, pinned 0{64}")
  short <- wsicce_check_archive(fx$archive, wi_pin(fx, bytes = 1))
  expect_false(short$ok)
  expect_match(short$problem, "pinned 1$")
  absent <- wsicce_check_archive(file.path(wi_dir(), "none.tar.gz"), wi_pin(fx))
  expect_false(absent$ok)
  expect_identical(absent$problem, "absent")
})

test_that("the commit in a pax header is read, and its absence gives NA", {
  f <- file.path(wi_dir(), "pax.gz")
  con <- gzfile(f, "wb")
  writeBin(c(charToRaw("pax_global_header"), as.raw(rep(0L, 83)),
             charToRaw(paste0("52 comment=", wi_commit, "\n"))), con)
  close(con)
  expect_identical(wsicce_archive_commit(f), wi_commit)
  expect_true(is.na(wsicce_archive_commit(wi_fixture()$archive)))
})

test_that("unsafe archive entries are named", {
  e <- c("top/", "top/a.m", "/etc/passwd", "top/../x", "C:/x", "top\\y", "top/..a/b",
         "..")
  expect_identical(wsicce_unsafe_entries(e), c("/etc/passwd", "top/../x", "C:/x", "top\\y",
                                               ".."))
  expect_length(wsicce_unsafe_entries(c("top/", "top/R/g.R")), 0L)
})

test_that("the file table lists every file with size, SHA-256 and kind", {
  root <- wi_dir()
  dir.create(file.path(root, "Python"))
  writeLines("print(1)", file.path(root, "Python", "b.py"))
  writeBin(as.raw(1:10), file.path(root, "t.las"))
  file.create(file.path(root, ".hidden"))
  writeLines("% x", file.path(root, "A.m"))
  writeLines("x", file.path(root, "notes.txt"))
  tab <- wsicce_file_table(root)
  expect_identical(tab$path, c(".hidden", "A.m", "Python/b.py", "notes.txt", "t.las"))
  expect_identical(tab$kind, c("other", "MATLAB", "Python", "text", "point cloud"))
  expect_equal(tab$bytes[tab$path == "t.las"], 10)
  expect_identical(tab$sha256[tab$path == ".hidden"],
                   "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
  expect_identical(tab$sha256[tab$path == "t.las"],
                   digest::digest(file = file.path(root, "t.las"), algo = "sha256"))
  expect_identical(wsicce_file_kind(c("x.R", "y.r", "R/.Rhistory", "z.laz", "w")),
                   c("R", "R", "R history", "point cloud", "other"))
  skip_on_os("windows")
  file.symlink(file.path(root, "A.m"), file.path(root, "link.m"))
  expect_error(wsicce_file_table(root), "symbolic link was unpacked: link.m")
})

test_that("the file comparison names missing, extra and changed files", {
  pinned <- data.frame(path = c("a", "b", "c"), bytes = c(1, 2, 3),
                       sha256 = c("h1", "h2", "h3"), stringsAsFactors = FALSE)
  expect_length(wsicce_compare_files(pinned, pinned), 0L)
  got <- data.frame(path = c("a", "b", "d"), bytes = c(1, 5, 4),
                    sha256 = c("h9", "h2", "h4"), stringsAsFactors = FALSE)
  expect_identical(wsicce_compare_files(got, pinned),
                   c("missing: c", "not pinned: d", "size differs: b", "SHA-256 differs: a"))
})

test_that("licence and notice files are recognised by name at any depth", {
  p <- c("LICENSE", "sub/LICENCE.md", "COPYING.txt", "x/notice", "license_check.m",
         "README.md", "unlicense", "Copyright", "licensed.txt")
  expect_identical(wsicce_licence_files(p),
                   c("LICENSE", "sub/LICENCE.md", "COPYING.txt", "x/notice", "license_check.m",
                     "unlicense", "Copyright"))
  expect_length(wsicce_licence_files(c("README.md", "CCE.m")), 0L)
})

test_that("the inventory verifies, unpacks into its own directory and records", {
  fx <- wi_fixture()
  out <- file.path(wi_dir(), "out")
  fe <- wi_fetcher(fx)
  pin_path <- file.path(wi_dir(), "pin.json")
  jsonlite::write_json(wi_pin(fx), pin_path, auto_unbox = TRUE, digits = NA)
  expect_output(
    rec <- wsicce_inventory(wsicce_read_pin(pin_path), out, fetch = fe$fetch,
                            pin_path = pin_path,
                            now = as.POSIXct("2026-12-07 12:00:00", tz = "UTC")),
    "4 files, 45 bytes, licence files: none")
  expect_identical(fe$calls(), 1L)
  expect_identical(rec$archive_status, "downloaded")
  expect_identical(rec$checked_utc, "2026-12-07T12:00:00Z")
  expect_true(file.exists(file.path(out, "archive", paste0("repo-", wi_commit, ".tar.gz"))))
  expect_false(file.exists(file.path(out, "archive", paste0("repo-", wi_commit, ".tar.gz.part"))))
  expect_true(file.exists(file.path(out, "src", fx$top, "R", "g.R")))
  csv <- utils::read.csv(file.path(out, "upstream_files.csv"), stringsAsFactors = FALSE)
  expect_identical(csv$path, fx$files$path)
  expect_identical(csv$sha256, fx$files$sha256)
  expect_identical(csv$kind, c("R history", "R", "text", "MATLAB"))
  js <- jsonlite::read_json(file.path(out, "upstream_record.json"))
  expect_identical(js$commit, wi_commit)
  expect_identical(js$archive_sha256, digest::digest(file = fx$archive, algo = "sha256"))
  expect_null(js$archive_header_commit)
  expect_equal(js$n_files, 4)
  expect_equal(js$files_bytes, sum(fx$files$bytes))
  expect_identical(js$files_csv_sha256,
                   digest::digest(file = file.path(out, "upstream_files.csv"), algo = "sha256"))
  expect_identical(js$pin_sha256, digest::digest(file = pin_path, algo = "sha256"))
  expect_length(js$licence_files, 0L)
  expect_false(js$executed)
  expect_length(list.files(out, pattern = "\\.part$", recursive = TRUE), 0L)

  # A second run into the same output stops before any download.
  expect_error(wsicce_inventory(wsicce_read_pin(pin_path), out, fetch = fe$fetch),
               "is not empty")
  expect_identical(fe$calls(), 1L)
  # With src removed, the verified archive is reused without a download.
  unlink(file.path(out, "src"), recursive = TRUE)
  expect_output(
    rec2 <- wsicce_inventory(wsicce_read_pin(pin_path), out,
                             fetch = function(url, dest) stop("no download expected")),
    "\\(present\\)")
  expect_identical(rec2$archive_status, "present")
})

test_that("an archive that differs from the pin is rejected before unpacking", {
  fx <- wi_fixture()
  out <- file.path(wi_dir(), "out")
  fe <- wi_fetcher(fx)
  expect_error(wsicce_inventory(wi_pin(fx, sha = strrep("0", 64)), out, fetch = fe$fetch),
               "differs from the pin .*nothing was unpacked")
  arch <- file.path(out, "archive", paste0("repo-", wi_commit, ".tar.gz"))
  expect_true(file.exists(paste0(arch, ".rejected")))
  expect_false(file.exists(arch))
  expect_false(dir.exists(file.path(out, "src")))
  expect_false(file.exists(file.path(out, "upstream_files.csv")))
  expect_false(file.exists(file.path(out, "upstream_record.json")))
  # A failing download stops and leaves no partial file.
  expect_error(wsicce_inventory(wi_pin(fx), file.path(wi_dir(), "out"),
                                fetch = function(url, dest) stop("HTTP status 404")),
               "download failed: HTTP status 404")
  expect_error(wsicce_inventory(wi_pin(fx), file.path(wi_dir(), "out"),
                                fetch = function(url, dest) invisible(dest)),
               "the download wrote no file")
})

test_that("unpacked files that differ from the pinned table stop the run", {
  fx <- wi_fixture()
  pin <- wi_pin(fx)
  pin$files$sha256[pin$files$path == "f.m"] <- strrep("1", 64)
  pin$files <- pin$files[pin$files$path != "README.md", ]
  out <- file.path(wi_dir(), "out")
  expect_error(wsicce_inventory(pin, out, fetch = wi_fetcher(fx)$fetch),
               "not pinned: README.md; SHA-256 differs: f.m")
  expect_false(file.exists(file.path(out, "upstream_record.json")))
  wrong_top <- wi_pin(fx)
  wrong_top$archive_top_dir <- "other"
  expect_error(wsicce_inventory(wrong_top, file.path(wi_dir(), "out"),
                                fetch = wi_fetcher(fx)$fetch),
               "top-level entries are repo-")
})

test_that("a cached archive that differs from the pin is kept and replaced", {
  fx <- wi_fixture()
  out <- file.path(wi_dir(), "out")
  arch <- file.path(out, "archive", paste0("repo-", wi_commit, ".tar.gz"))
  dir.create(dirname(arch), recursive = TRUE)
  writeLines("not the archive", arch)
  fe <- wi_fetcher(fx)
  expect_message(
    expect_output(rec <- wsicce_inventory(wi_pin(fx), out, fetch = fe$fetch), "downloaded"),
    "cached archive differs from the pin")
  expect_identical(rec$archive_status, "downloaded")
  expect_identical(fe$calls(), 1L)
  expect_identical(readLines(paste0(arch, ".cached.rejected")), "not the archive")
  expect_identical(digest::digest(file = arch, algo = "sha256"),
                   digest::digest(file = fx$archive, algo = "sha256"))
})

test_that("an archive whose header names another commit is refused before unpacking", {
  other <- strrep("cd34", 10)
  f <- file.path(wi_dir(), "other.tar.gz")
  con <- gzfile(f, "wb")
  writeBin(c(charToRaw("pax_global_header"), as.raw(rep(0L, 83)),
             charToRaw(paste0("52 comment=", other, "\n"))), con)
  close(con)
  fx <- list(archive = f, top = paste0("repo-", wi_commit),
             files = data.frame(path = "f.m", bytes = 1, sha256 = strrep("0", 64),
                                stringsAsFactors = FALSE))
  out <- file.path(wi_dir(), "out")
  expect_error(wsicce_inventory(wi_pin(fx), out, fetch = wi_fetcher(fx)$fetch),
               paste("archive header names commit", other))
  expect_false(dir.exists(file.path(out, "src")))
})

test_that("unsafe entries in the archive listing are refused before unpacking", {
  top <- paste0("repo-", wi_commit)
  f <- file.path(wi_dir(), "unsafe.tar.gz")
  wi_ustar(f, stats::setNames(list("x = 1;\n", "y = 2;\n"),
                              c(paste0(top, "/f.m"), paste0(top, "/../evil.m"))))
  expect_identical(utils::untar(f, list = TRUE, tar = "internal"),
                   c(paste0(top, "/f.m"), paste0(top, "/../evil.m")))
  fx <- list(archive = f, top = top,
             files = data.frame(path = "f.m", bytes = 7, sha256 = strrep("0", 64),
                                stringsAsFactors = FALSE))
  out <- file.path(wi_dir(), "out")
  expect_error(wsicce_inventory(wi_pin(fx), out, fetch = wi_fetcher(fx)$fetch),
               paste0("unsafe archive entries: ", top, "/../evil.m"))
  expect_false(dir.exists(file.path(out, "src")))
  expect_false(file.exists(file.path(out, "evil.m")))
})
