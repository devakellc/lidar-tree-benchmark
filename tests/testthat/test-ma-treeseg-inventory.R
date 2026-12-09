# Unit tests for the MA-TreeSeg asset inventory
# (scripts/inventory_ma_treeseg_assets.R): the arguments, the DOI path, the
# file table from the API's file list, the landing page's links, unsafe names,
# attempt and file statuses, unpacking into an empty folder with a hashed
# listing, and a whole inventory against a fake Dryad served by an injected
# fetcher (one file served and verified, one refused on both routes, one
# served with other bytes, a person's local copy, the record's fields, and a
# second run into the same folder refused), archives with an unsafe or
# repeated member name or no archive at all recorded as refused while the run
# goes on, and an offline run against a pinned record that makes no request.
# No network: every request goes to the fake, which logs it. The script is
# sourced into its own environment, which defines its functions without
# running it (guarded by `if (sys.nframe() == 0L) run_main()`).
MT <- new.env(); source(file.path("..", "..", "scripts", "inventory_ma_treeseg_assets.R"),
                        local = MT)
sha <- function(p) digest::digest(file = p, algo = "sha256")

## ---- arguments, DOI path, names -----------------------------------------------------------------
test_that("arguments are KEY=VALUE with known keys only", {
  A <- MT$mats_args(c("OUT=/x/y", "RECORD=docs/a=b.json", "FETCH=0"))
  expect_identical(A[["OUT"]], "/x/y")
  expect_identical(A[["RECORD"]], "docs/a=b.json")
  expect_identical(A[["FETCH"]], "0")
  expect_null(A[["FROM"]])
  expect_error(MT$mats_args("OUT"), "KEY=VALUE")
  expect_error(MT$mats_args("OUTTAG=1"), "unknown argument OUTTAG=")
  expect_error(MT$mats_args(c("OUT=a", "OUT=b")), "given twice")
  expect_error(MT$mats_args("FROM="), "needs a value")
  expect_error(MT$mats_args("FETCH=yes"), "FETCH= is 1 or 0")
  P <- MT$mats_args(c("PINNED=docs/x.json", "FROM=/dl"))
  expect_identical(P[["PINNED"]], "docs/x.json")
  expect_error(MT$mats_args("PINNED=docs/x.json"), "PINNED= needs FROM=")
  expect_error(MT$mats_args(c("PINNED=x.json", "FROM=/dl", "FETCH=0")), "do not apply")
  expect_error(MT$mats_args(c("PINNED=x.json", "FROM=/dl", "RECORD=x.json")), "do not apply")
})

test_that("the DOI becomes one percent-encoded API path segment", {
  expect_identical(MT$mats_doi_path("10.5061/dryad.7h44j108r"),
                   "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r")
  expect_identical(MT$mats_abs_url(c("/api/v2/files/1/download", "https://x.org/a")),
                   c("https://datadryad.org/api/v2/files/1/download", "https://x.org/a"))
  expect_identical(MT$mats_landing_url("10.5061/dryad.x"),
                   "https://datadryad.org/dataset/doi:10.5061/dryad.x")
})

test_that("names that could leave their folder are unsafe", {
  nm <- c("a.txt", "dir/b.py", "dir/", "../x", "a/../../x", "/etc/x", "C:x", "a\\b", "",
          "..a/b", "a/..b")
  expect_identical(MT$mats_unsafe_name(nm),
                   c(FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE))
})

## ---- API file list and landing page -------------------------------------------------------------
api_file <- function(id, path, size, digest, type = "sha-256")
  list(`_links` = list(self = list(href = sprintf("/api/v2/files/%s", id)),
                       `stash:download` = list(href = sprintf("/api/v2/files/%s/download", id))),
       path = path, size = size, mimeType = "application/x-zip-compressed", status = "copied",
       digest = digest, digestType = type)
api_page <- function(files, next_href = NULL) {
  l <- list(self = list(href = "/api/v2/versions/7/files"))
  if (!is.null(next_href)) l[["next"]] <- list(href = next_href)
  list(`_links` = l, count = length(files), `_embedded` = list(`stash:files` = files))
}

test_that("the file table reads every page and checks names and digests", {
  p1 <- api_page(list(api_file(11, "b.zip", 10, "AB12")), "/api/v2/versions/7/files?page=2")
  p2 <- api_page(list(api_file(12, "a.md", 5, "cd34")))
  t <- MT$mats_file_table(list(p1, p2))
  expect_identical(t$path, c("a.md", "b.zip"))
  expect_identical(t$file_id, c("12", "11"))
  expect_identical(t$digest, c("cd34", "ab12"))
  # byte order, whatever the locale: upper case before lower case
  up <- MT$mats_file_table(list(api_page(list(api_file(1, "data.zip", 1, "a"),
                                              api_file(2, "README.md", 1, "b")))))
  expect_identical(up$path, c("README.md", "data.zip"))
  expect_identical(t$digest_type, c("sha-256", "sha-256"))
  expect_identical(t$api_download[2], "https://datadryad.org/api/v2/files/11/download")
  expect_identical(t$landing_download[2], "https://datadryad.org/downloads/file_stream/11")
  expect_error(MT$mats_file_table(list(api_page(list(api_file(1, "../x", 1, "a"))))),
               "not a plain file name")
  expect_error(MT$mats_file_table(list(api_page(list(api_file(1, "d/x", 1, "a"))))),
               "not a plain file name")
  expect_error(MT$mats_file_table(list(api_page(list(api_file(1, "x", 1, "a"),
                                                     api_file(2, "x", 1, "b"))))),
               "listed twice")
  expect_error(MT$mats_file_table(list(api_page(list(api_file(1, "x", 1, ""))))),
               "no published digest")
  expect_error(MT$mats_file_table(list(api_page(list()))), "lists no file")
})

test_that("the landing page gives its file links, Zenodo links and other DOIs", {
  html <- paste('<a class="js-individual-dl" href="/downloads/file_stream/5000376">x</a>',
                '<a href="/downloads/file_stream/5000373">y</a>',
                '<a href="/downloads/file_stream/5000373">again</a>',
                '<a href="https://doi.org/10.5061/dryad.7h44j108r">self</a>',
                '<a href="https://doi.org/10.25625/VPMPID">data source</a>',
                '<a href="https://zenodo.org/records/123">software</a>', sep = "\n")
  l <- MT$mats_landing_links(html, "10.5061/dryad.7h44j108r")
  expect_identical(l$file_stream_ids, c("5000373", "5000376"))
  expect_identical(l$zenodo, "https://zenodo.org/records/123")
  expect_identical(l$other_doi, "https://doi.org/10.25625/VPMPID")
  none <- MT$mats_landing_links('<a href="/about">a</a>')
  expect_length(none$zenodo, 0L)
  expect_length(none$file_stream_ids, 0L)
})

## ---- statuses ----------------------------------------------------------------------------------
test_that("an attempt is verified only with HTTP 200 and the published digest", {
  expect_identical(MT$mats_attempt_status(200L, "AA", "aa"), "verified")
  expect_identical(MT$mats_attempt_status(200L, "ab", "aa"), "mismatch")
  expect_identical(MT$mats_attempt_status(200L, NA, "aa"), "mismatch")
  expect_identical(MT$mats_attempt_status(200L, "aa", NA), "mismatch")
  expect_identical(MT$mats_attempt_status(403L, "aa", "aa"), "refused")
  expect_identical(MT$mats_attempt_status(NA_integer_, NA, "aa"), "error")
  a <- function(route, st, res) list(route = route, http_status = st, result = res)
  expect_identical(MT$mats_file_status(list(a("api", 401L, "refused"),
                                            a("landing page", 403L, "refused"))),
                   "not obtained (api 401, landing page 403)")
  expect_identical(MT$mats_file_status(list(a("api", 401L, "refused"),
                                            a("landing page", 200L, "verified"))), "obtained")
  expect_identical(MT$mats_file_status(list(a("api", NA_integer_, "error"))),
                   "not obtained (api no answer)")
  expect_identical(MT$mats_file_status(list()), "not attempted")
})

## ---- unpacking ---------------------------------------------------------------------------------
# A zip of two files in a subfolder and one at the top, made with the zip tool.
make_zip <- function(dir, name = "pack.zip") {
  src <- file.path(dir, "src"); dir.create(file.path(src, "Pkg", "model"), recursive = TRUE)
  writeLines("print('never run')", file.path(src, "Pkg", "run.py"))
  writeBin(as.raw(0:255), file.path(src, "Pkg", "model", "w.pth"))
  writeLines("notes", file.path(src, "README.txt"))
  zp <- file.path(dir, name)
  old <- setwd(src); on.exit(setwd(old))
  utils::zip(zp, c("Pkg", "README.txt"), flags = "-rq")
  zp
}

test_that("an archive unpacks into an empty folder with a hashed listing", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-zip-")
  zp <- make_zip(d)
  out <- file.path(d, "unpacked", "pack")
  lst <- MT$mats_unpack(zp, out)
  expect_identical(lst$path, c("Pkg/model/w.pth", "Pkg/run.py", "README.txt"))
  expect_identical(lst$bytes, c(256, 19, 6))
  expect_identical(lst$sha256[1], sha(file.path(d, "src", "Pkg", "model", "w.pth")))
  expect_identical(lst$sha256[2], sha(file.path(d, "src", "Pkg", "run.py")))
  # a folder holding anything is refused, and nothing is written into it
  expect_error(MT$mats_unpack(zp, out), "is not empty")
  busy <- file.path(d, "busy"); dir.create(busy); writeLines("x", file.path(busy, ".keep"))
  expect_error(MT$mats_unpack(zp, busy), "is not empty")
  expect_identical(list.files(busy, all.files = TRUE, no.. = TRUE), ".keep")
  # an empty folder that exists is accepted
  empty <- file.path(d, "empty"); dir.create(empty)
  expect_identical(MT$mats_unpack(zp, empty)$path, lst$path)
})

# Replaces every occurrence of the bytes `from` by `to` (same length) in raw r.
raw_replace <- function(r, from, to) {
  f <- charToRaw(from); t <- charToRaw(to); n <- length(f)
  for (i in which(r == f[1])) if (i + n - 1L <= length(r) && all(r[i:(i + n - 1L)] == f))
    r[i:(i + n - 1L)] <- t
  r
}

test_that("an archive with an unsafe member name is refused before writing", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-zip-")
  src <- file.path(d, "src"); dir.create(file.path(src, "aa"), recursive = TRUE)
  writeLines("x", file.path(src, "ok.txt")); writeLines("y", file.path(src, "aa", "escape.txt"))
  zp <- file.path(d, "evil.zip")
  old <- setwd(src); utils::zip(zp, c("ok.txt", "aa/escape.txt"), flags = "-q"); setwd(old)
  # the member's name becomes ../escape.txt in both of the archive's headers
  writeBin(raw_replace(readBin(zp, "raw", 1e5), "aa/escape.txt", "../escape.txt"), zp)
  expect_true("../escape.txt" %in% utils::unzip(zp, list = TRUE)$Name)
  out <- file.path(d, "deep", "out")
  expect_error(MT$mats_unpack(zp, out), "unsafe member name.*\\.\\./escape")
  expect_false(dir.exists(out))
  expect_false(file.exists(file.path(d, "deep", "escape.txt")))
})

## ---- a whole inventory against a fake Dryad -----------------------------------------------------
# Three files: good.zip is served whole on the API route; refused.md answers
# 401 on the API route and 403 on the landing route; other.zip answers 200
# with bytes that are not the published ones on both routes. The dataset
# routes answer 405 (the version archive, refused for size) and 401, and the
# SAM checkpoint's HEAD answers 200. The landing page's file list for its
# download button answers too, but must never be asked.
fake_dryad <- function(dir) {
  good <- make_zip(dir, "good.zip")
  other <- file.path(dir, "other_body"); writeBin(as.raw(9:1), other)
  ds <- list(`_links` = list(self = list(href = "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r"),
                             `stash:versions` = list(href = "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r/versions"),
                             `stash:version` = list(href = "/api/v2/versions/7"),
                             `stash:download` = list(href = "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r/download")),
             identifier = "doi:10.5061/dryad.7h44j108r", id = 99L, storageSize = 1234,
             title = "Fake record", license = "https://spdx.org/licenses/CC0-1.0.html",
             authors = list(list(firstName = "A", lastName = "B", email = "a@example.org")),
             relatedWorks = list(list(relationship = "primary_article",
                                      identifier = "https://doi.org/10.1111/x")))
  ver <- list(`_links` = list(self = list(href = "/api/v2/versions/7"),
                              `stash:files` = list(href = "/api/v2/versions/7/files")),
              versionNumber = 3L, versionStatus = "submitted", curationStatus = "Published",
              publicationDate = "2026-01-02", lastModificationDate = "2026-01-03")
  vers <- list(count = 1L, `_embedded` = list(`stash:versions` = list(ver)))
  p1 <- api_page(list(api_file(21, "good.zip", file.size(good), sha(good)),
                      api_file(22, "refused.md", 10, strrep("a", 64))),
                 "/api/v2/versions/7/files?page=2")
  p2 <- api_page(list(api_file(23, "other.zip", 3, strrep("b", 64))))
  html <- paste('<a href="/downloads/file_stream/21">', '<a href="/downloads/file_stream/22">',
                '<a href="/downloads/file_stream/23">',
                '<a href="https://doi.org/10.25625/VPMPID">', sep = "\n")
  j <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
  B <- "https://datadryad.org"
  srv <- list()
  srv[[paste0(B, "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r")]] <- list(200L, j(ds))
  srv[[paste0(B, "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r/versions")]] <- list(200L, j(vers))
  srv[[paste0(B, "/api/v2/versions/7")]] <- list(200L, j(ver))
  srv[[paste0(B, "/api/v2/versions/7/files")]] <- list(200L, j(p1))
  srv[[paste0(B, "/api/v2/versions/7/files?page=2")]] <- list(200L, j(p2))
  srv[[paste0(B, "/dataset/doi:10.5061/dryad.7h44j108r")]] <- list(200L, html)
  srv[[paste0(B, "/api/v2/files/21/download")]] <- list(200L, readBin(good, "raw", 1e6))
  srv[[paste0(B, "/api/v2/files/22/download")]] <- list(401L, '{"error":"Unauthorized"}')
  srv[[paste0(B, "/downloads/file_stream/22")]] <- list(403L, "<html>403 Forbidden</html>")
  srv[[paste0(B, "/api/v2/files/23/download")]] <- list(200L, readBin(other, "raw", 100))
  srv[[paste0(B, "/downloads/file_stream/23")]] <- list(200L, readBin(other, "raw", 100))
  srv[[paste0(B, "/api/v2/datasets/doi%3A10.5061%2Fdryad.7h44j108r/download")]] <-
    list(401L, '{"error":"Unauthorized"}')
  srv[[paste0(B, "/downloads/zip_assembly_info/7")]] <- list(403L, "<html>403</html>")
  srv[[paste0(B, "/api/v2/versions/7/download")]] <-
    list(405L, "The dataset is too large for zip file generation.\nPlease download each file.")
  log <- new.env(); log$urls <- character()
  fetch <- function(url, dest = NULL, head = FALSE, accept = NULL) {
    log$urls <- c(log$urls, paste(if (head) "HEAD" else "GET", url))
    if (head) return(list(http_status = 200L, final_url = url, content_type = NA_character_,
                          server = NA_character_, content_length = 2564550879,
                          last_modified = "Tue, 04 Apr 2023 06:56:46 GMT",
                          error = NA_character_))
    s <- srv[[url]]
    if (is.null(s)) return(list(http_status = NA_integer_, final_url = NA_character_,
                                content_type = NA_character_, server = NA_character_,
                                content_length = NA_real_, last_modified = NA_character_,
                                error = "no route in the fake"))
    if (is.raw(s[[2]])) writeBin(s[[2]], dest) else writeLines(s[[2]], dest, sep = "")
    list(http_status = s[[1]], final_url = url, content_type = "x/test", server = "fake",
         content_length = NA_real_, last_modified = NA_character_, error = NA_character_)
  }
  list(fetch = fetch, log = log, good = good)
}

test_that("a whole inventory records every route, keeps only verified files and unpacks them", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-inv-")
  fk <- fake_dryad(file.path(d, "server"))
  run <- file.path(d, "job", "inventory-1")
  out <- capture.output(rec <- MT$mats_inventory(
    run, fetch = fk$fetch, now = as.POSIXct("2026-12-07 17:30:00", tz = "UTC")))
  expect_match(out, "refused.md: not obtained \\(api 401, landing page 403\\)", all = FALSE)
  expect_identical(rec$accessed_utc, "2026-12-07T17:30:00Z")
  expect_identical(rec$record$version_id, 7L)
  expect_identical(rec$record$version_number, 3L)
  expect_identical(rec$record$licence, "https://spdx.org/licenses/CC0-1.0.html")
  expect_identical(unclass(rec$record$primary_article), "https://doi.org/10.1111/x")
  expect_identical(rec$summary, list(files = 3L, obtained = 1L, not_obtained = 2L))
  st <- setNames(vapply(rec$files, `[[`, "", "status"), vapply(rec$files, `[[`, "", "path"))
  expect_identical(st[["good.zip"]], "obtained")
  expect_identical(st[["refused.md"]], "not obtained (api 401, landing page 403)")
  expect_identical(st[["other.zip"]], "not obtained (api 200, landing page 200)")
  # the verified file sits under its own name; nothing else does
  expect_true(file.exists(file.path(run, "downloads", "21", "good.zip")))
  expect_identical(list.files(file.path(run, "downloads"), recursive = TRUE),
                   "21/good.zip")
  expect_false(dir.exists(file.path(run, "partial")))
  # the refused and mismatched bodies are kept and hashed
  f22 <- rec$files[[which(names(st) == "refused.md")]]
  expect_identical(vapply(f22$attempts, `[[`, "", "result"), c("refused", "refused"))
  expect_identical(f22$attempts[[2]]$kept_as, file.path("refused", "22-landing_page.body"))
  expect_identical(f22$attempts[[2]]$response_sha256,
                   sha(file.path(run, "refused", "22-landing_page.body")))
  expect_identical(f22$attempts[[1]]$response_bytes, 24)
  expect_identical(f22$attempts[[1]]$response_excerpt, '{"error":"Unauthorized"}')
  expect_identical(rec$dataset_routes[[2]]$response_excerpt, '{"error":"Unauthorized"}')
  f23 <- rec$files[[which(names(st) == "other.zip")]]
  expect_identical(vapply(f23$attempts, `[[`, "", "result"), c("mismatch", "mismatch"))
  expect_null(f23$unpacked)
  # the obtained archive is unpacked and listed; the first route sufficed
  f21 <- rec$files[[which(names(st) == "good.zip")]]
  expect_length(f21$attempts, 1L)
  expect_identical(f21$obtained_sha256, sha(fk$good))
  expect_identical(f21$unpacked$status, "unpacked")
  expect_identical(f21$unpacked$folder, file.path("unpacked", "good"))
  expect_identical(f21$unpacked$members$path, c("Pkg/model/w.pth", "Pkg/run.py", "README.txt"))
  expect_true(file.exists(file.path(run, "unpacked", "good.listing.csv")))
  # dataset routes tried because files are missing; SAM only by HEAD
  expect_identical(vapply(rec$dataset_routes, `[[`, "", "route"),
                   c("api version archive", "api dataset download"))
  expect_identical(vapply(rec$dataset_routes, `[[`, 1L, "http_status"), c(405L, 401L))
  expect_false(any(grepl("zip_assembly_info", fk$log$urls, fixed = TRUE)))
  expect_identical(rec$mode, "online")
  expect_identical(rec$dataset_routes[[1]]$url, "https://datadryad.org/api/v2/versions/7/download")
  expect_identical(rec$dataset_routes[[1]]$response_excerpt,
                   "The dataset is too large for zip file generation. Please download each file.")
  expect_identical(rec$linked[[1]]$head_status, 200L)
  expect_false(rec$linked[[1]]$downloaded)
  expect_true(any(grepl("^HEAD https://dl.fbaipublicfiles.com/", fk$log$urls)))
  expect_false(any(grepl("^GET https://dl.fbaipublicfiles.com/", fk$log$urls)))
  # links of the landing page; the record carries no author e-mail
  expect_identical(unclass(rec$landing_page_links$file_stream_ids), c("21", "22", "23"))
  expect_length(rec$landing_page_links$zenodo, 0L)
  js <- readLines(file.path(run, "ma-treeseg-assets.json"), warn = FALSE)
  expect_false(any(grepl("@example.org", js, fixed = TRUE)))
  back <- jsonlite::fromJSON(file.path(run, "ma-treeseg-assets.json"), simplifyVector = FALSE)
  expect_identical(back$summary$obtained, 1L)
  # lists stay JSON arrays when they hold one element
  expect_identical(back$landing_page_links$other_doi, list("https://doi.org/10.25625/VPMPID"))
  expect_identical(back$record$primary_article, list("https://doi.org/10.1111/x"))
  expect_identical(back$landing_page_links$zenodo, list())
  # a second run into the same folder is refused
  expect_error(MT$mats_inventory(run, fetch = fk$fetch), "exists")
})

test_that("a person's local copy is verified, unpacked and recorded by name only", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-inv-")
  fk <- fake_dryad(file.path(d, "server"))
  from <- file.path(d, "browser_downloads"); dir.create(from)
  file.copy(fk$good, file.path(from, "good.zip"))
  writeLines("not the readme", file.path(from, "refused.md"))
  run <- file.path(d, "job", "inventory-2")
  capture.output(rec <- MT$mats_inventory(run, fetch = fk$fetch, try_downloads = FALSE,
                                          from_dir = from))
  st <- setNames(vapply(rec$files, `[[`, "", "status"), vapply(rec$files, `[[`, "", "path"))
  expect_identical(st[["good.zip"]], "obtained")
  expect_identical(st[["other.zip"]], "not attempted")
  f21 <- rec$files[[which(names(st) == "good.zip")]]
  expect_identical(f21$attempts[[1]]$route, "local copy")
  expect_identical(f21$attempts[[1]]$kept_as, "FROM/good.zip")
  expect_null(f21$attempts[[1]]$local_path)
  expect_identical(f21$unpacked$files, 3L)
  f22 <- rec$files[[which(names(st) == "refused.md")]]
  expect_identical(f22$attempts[[1]]$result, "mismatch")
  expect_identical(st[["refused.md"]], "not obtained (local copy mismatch)")
  # no download was tried, and the local folder is not written into the record
  expect_false(any(grepl("/download$|file_stream", fk$log$urls)))
  expect_length(rec$dataset_routes, 0L)
  js <- paste(readLines(file.path(run, "ma-treeseg-assets.json"), warn = FALSE), collapse = "\n")
  expect_false(grepl(d, js, fixed = TRUE))
})

## ---- refused archives and offline runs ---------------------------------------------------------
# A record as this script writes it, listing the given local files with their
# own digests, so that each verifies.
pinned_record <- function(paths) {
  list(accessed_utc = "2026-12-07T17:51:10Z",
       record = list(doi = "10.5061/dryad.7h44j108r", version_id = 7L),
       files = lapply(seq_along(paths), function(i) list(
         path = basename(paths[i]), file_id = as.character(30 + i),
         bytes_published = as.numeric(file.size(paths[i])), mime = "application/zip",
         digest_published = sha(paths[i]), digest_type = "sha-256")),
       linked = list(list(name = "sam_vit_h_4b8939.pth", head_status = 200L)))
}
# A fetcher that fails the test if it is called at all.
no_network <- function(url, dest = NULL, head = FALSE, accept = NULL)
  stop("network request in an offline run: ", url)

test_that("an archive that fails its checks is recorded as refused and the run goes on", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-refuse-")
  from <- file.path(d, "from"); dir.create(from)
  good <- make_zip(file.path(d, "g"), "good.zip"); file.copy(good, from)
  # unsafe: a member renamed to ../escape.txt in both headers
  src <- file.path(d, "e"); dir.create(file.path(src, "aa"), recursive = TRUE)
  writeLines("y", file.path(src, "aa", "escape.txt"))
  old <- setwd(src); utils::zip(file.path(from, "evil.zip"), "aa/escape.txt", flags = "-q")
  # repeated: two members whose names become the same
  writeLines("1", "a1.txt"); writeLines("2", "a2.txt")
  utils::zip(file.path(from, "dup.zip"), c("a1.txt", "a2.txt"), flags = "-q"); setwd(old)
  writeBin(raw_replace(readBin(file.path(from, "evil.zip"), "raw", 1e5), "aa/escape.txt",
                       "../escape.txt"), file.path(from, "evil.zip"))
  writeBin(raw_replace(readBin(file.path(from, "dup.zip"), "raw", 1e5), "a2.txt", "a1.txt"),
           file.path(from, "dup.zip"))
  # failing: bytes that are not an archive
  writeBin(as.raw(c(0x50, 0x4b, 1:40)), file.path(from, "broken.zip"))
  expect_error(MT$mats_unpack(file.path(from, "dup.zip"), file.path(d, "x")), "listed twice")
  expect_false(dir.exists(file.path(d, "x")))
  rec_in <- pinned_record(file.path(from, c("broken.zip", "dup.zip", "evil.zip", "good.zip")))
  run <- file.path(d, "job", "inventory-3")
  out <- capture.output(rec <- MT$mats_inventory(run, fetch = no_network, from_dir = from,
                                                 pinned = rec_in))
  st <- setNames(lapply(rec$files, `[[`, "unpacked"), vapply(rec$files, `[[`, "", "path"))
  expect_identical(vapply(rec$files, `[[`, "", "status"), rep("obtained", 4))
  expect_identical(vapply(st, `[[`, "", "status"),
                   c(broken.zip = "refused", dup.zip = "refused", evil.zip = "refused",
                     good.zip = "unpacked"))
  expect_match(st[["evil.zip"]]$message, "unsafe member name.*\\.\\./escape")
  expect_match(st[["dup.zip"]]$message, "listed twice")
  expect_true(nzchar(st[["broken.zip"]]$message))
  expect_match(out, "evil.zip: obtained; unpacking refused", all = FALSE)
  # nothing escaped, no refused archive left a folder, and the record was written
  expect_false(file.exists(file.path(run, "escape.txt")))
  expect_false(file.exists(file.path(run, "unpacked", "escape.txt")))
  expect_identical(sort(list.files(file.path(run, "unpacked"))),
                   c("good", "good.listing.csv"))
  expect_true(file.exists(file.path(run, "ma-treeseg-assets.json")))
})

test_that("an offline run checks local copies against a pinned record with no request", {
  skip_if(!nzchar(Sys.which("zip")), "no zip tool")
  d <- withr::local_tempdir("mats-offline-")
  fk <- fake_dryad(file.path(d, "server"))
  capture.output(online <- MT$mats_inventory(file.path(d, "job", "inventory-1"),
                                             fetch = fk$fetch))
  pinned_path <- file.path(d, "job", "inventory-1", "ma-treeseg-assets.json")
  pinned <- jsonlite::fromJSON(pinned_path, simplifyVector = FALSE)
  from <- file.path(d, "browser_downloads"); dir.create(from)
  file.copy(fk$good, file.path(from, "good.zip"))
  writeLines("not the readme", file.path(from, "refused.md"))
  run <- file.path(d, "job", "inventory-2")
  capture.output(rec <- MT$mats_inventory(run, fetch = no_network, from_dir = from,
                                          pinned = pinned))
  st <- setNames(vapply(rec$files, `[[`, "", "status"), vapply(rec$files, `[[`, "", "path"))
  expect_identical(st[["good.zip"]], "obtained")
  expect_identical(st[["refused.md"]], "not obtained (local copy mismatch)")
  expect_identical(st[["other.zip"]], "not attempted")
  expect_match(rec$mode, "^offline: files checked against the pinned record")
  expect_identical(rec$record$version_id, 7L)
  expect_length(rec$metadata_responses, 0L)
  expect_length(rec$dataset_routes, 0L)
  expect_null(rec$landing_page_links)
  back <- jsonlite::fromJSON(file.path(run, "ma-treeseg-assets.json"), simplifyVector = FALSE)
  expect_true("landing_page_links" %in% names(back))
  expect_null(back$landing_page_links)
  expect_true(any(grepl('"landing_page_links": null',
                        readLines(file.path(run, "ma-treeseg-assets.json")), fixed = TRUE)))
  expect_identical(rec$files[[which(names(st) == "good.zip")]]$unpacked$files, 3L)
  # the pinned record is untouched, and an offline run needs FROM
  expect_identical(jsonlite::fromJSON(pinned_path, simplifyVector = FALSE), pinned)
  expect_error(MT$mats_inventory(file.path(d, "job", "inventory-4"), fetch = no_network,
                                 pinned = pinned), "needs FROM=")
})
