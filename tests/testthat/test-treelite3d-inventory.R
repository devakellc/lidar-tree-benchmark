# Unit tests for the TreeLite3D asset inventory: the committed asset record,
# its validation, the URLs, the Google Drive page parsers, the time and commit
# checks, the file check, the whole inventory against a fake fetcher (a clean
# run, a second run, a changed checkpoint, a changed pinned file, a missing or
# renamed folder entry, a failed download, a confirmation answered by a page
# again or naming another file, the offline check) and the argument parser. No
# network: the fetcher serves synthetic bytes from memory.
TL <- new.env()
source(file.path("..", "..", "scripts", "inventory_treelite3d_assets.R"), local = TL)

ASSETS <- file.path("..", "..", "docs", "treelite3d-assets.json")
sha <- function(x) digest::digest(x, algo = "sha256", serialize = FALSE)
md5 <- function(x) digest::digest(x, algo = "md5", serialize = FALSE)

test_that("the committed asset record is well formed and pins the README's weight", {
  a <- TL$tl3d_read_assets(ASSETS)
  expect_identical(a$upstream$repo, "aldinorizaldy/TreeLite3D")
  expect_identical(a$upstream$commit, "5f5f85cea6e29096bec1e752c8c612b16120d1e7")
  expect_identical(a$checkpoint$inference_weight, "model_best.pth")
  w <- Filter(function(f) f$name == "model_best.pth", a$checkpoint$files)[[1]]
  expect_identical(w$sha256, "b1a5a190a803a5b80017b1bbe4fb15dc3e8256a0e3d4a270c2fe1b1c563926cc")
  expect_equal(w$bytes, 313587253)
  expect_true("LICENSE" %in% vapply(a$upstream$files, function(f) f$path, character(1)))
  expect_match(a$licence$weights, "No statement of terms found")
})

## ---- a synthetic record and the bytes it pins --------------------------------------------------
REPO <- "owner/model"
COMMIT <- strrep("a", 40)
TP_REPO <- "other/eval"
TP_COMMIT <- strrep("b", 40)
FILE_A <- charToRaw("MIT License\n")
FILE_B <- charToRaw("config = 1\n")
FILE_C <- charToRaw("{\"f1\": 0.5}\n")
CKPT <- as.raw(c(0x50, 0x4b, 0x03, 0x04, 1:200))     # zip-like bytes, never parsed
CKPT2 <- as.raw(c(0x50, 0x4b, 0x03, 0x04, 201:255))
FOLDER <- "folderID_1"

syn_assets <- function() list(
  upstream = list(repo = REPO, branch = "main", commit = COMMIT,
                  commit_date = "2026-11-21T03:21:48Z",
                  files = list(list(path = "LICENSE", bytes = length(FILE_A), sha256 = sha(FILE_A)),
                               list(path = "configs/a copy.py", bytes = length(FILE_B),
                                    sha256 = sha(FILE_B)))),
  third_party_evaluation = list(repo = TP_REPO, branch = "main", commit = TP_COMMIT,
                                commit_date = "2026-11-30T15:24:54-05:00",
                                files = list(list(path = "results/x.json", bytes = length(FILE_C),
                                                  sha256 = sha(FILE_C)))),
  checkpoint = list(folder_id = FOLDER, inference_weight = "model_best.pth",
                    files = list(list(name = "model_best.pth", drive_id = "id-best",
                                      bytes = length(CKPT), sha256 = sha(CKPT), md5 = md5(CKPT)),
                                 list(name = "model_last.pth", drive_id = "id-last",
                                      bytes = length(CKPT2), sha256 = sha(CKPT2)))))

write_assets <- function(a, dir) {
  p <- file.path(dir, "assets.json")
  jsonlite::write_json(a, p, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  p
}

folder_page <- function(entries) paste0(
  "<html><head><title>model</title></head><body><div class=\"flip-entries\">",
  paste0(sprintf(paste0("<div class=\"flip-entry\" id=\"entry-%s\" tabindex=\"0\" role=\"link\">",
                        "<a href=\"https://drive.google.com/file/d/%s/view\"><div class=\"flip-entry-info\">",
                        "<div class=\"flip-entry-title\">%s</div></div>",
                        "<div class=\"flip-entry-last-modified\"><div>Aug 13</div></div></a></div>"),
                 entries$id, entries$id, entries$name), collapse = "\n"),
  "</div></body></html>")

confirm_page <- function(id, uuid) paste0(
  "<!DOCTYPE html><html><head><title>Google Drive - Virus scan warning</title></head><body>",
  "<form id=\"download-form\" action=\"https://drive.usercontent.google.com/download\" method=\"get\">",
  sprintf("<input type=\"hidden\" name=\"id\" value=\"%s\">", id),
  "<input type=\"hidden\" name=\"export\" value=\"download\">",
  "<input type=\"hidden\" name=\"confirm\" value=\"t\">",
  sprintf("<input type=\"hidden\" name=\"uuid\" value=\"%s\"></form></body></html>", uuid))

commit_json <- function(sha, date)
  jsonlite::toJSON(list(sha = sha, commit = list(committer = list(date = date))), auto_unbox = TRUE)

# The URL -> bytes table a fake server answers from. Large files need the
# confirmation step: the plain download URL answers with the warning page.
syn_site <- function(ckpt = CKPT, file_b = FILE_B,
                     entries = data.frame(id = c("id-best", "id-last"),
                                          name = c("model_best.pth", "model_last.pth"))) {
  s <- list()
  put <- function(url, x) s[[url]] <<- if (is.raw(x)) x else charToRaw(as.character(x))
  put(TL$tl3d_api_commit_url(REPO, COMMIT), commit_json(COMMIT, "2026-11-21T03:21:48Z"))
  put(TL$tl3d_api_commit_url(TP_REPO, TP_COMMIT), commit_json(TP_COMMIT, "2026-11-30T20:24:54Z"))
  put(TL$tl3d_api_head_url(REPO, "main"),
      paste0("[", commit_json(strrep("c", 40), "2026-12-01T00:00:00Z"), "]"))
  put(TL$tl3d_api_head_url(TP_REPO, "main"),
      paste0("[", commit_json(TP_COMMIT, "2026-11-30T20:24:54Z"), "]"))
  put(TL$tl3d_raw_url(REPO, COMMIT, "LICENSE"), FILE_A)
  put(TL$tl3d_raw_url(REPO, COMMIT, "configs/a copy.py"), file_b)
  put(TL$tl3d_raw_url(TP_REPO, TP_COMMIT, "results/x.json"), FILE_C)
  put(TL$tl3d_folder_url(FOLDER), folder_page(entries))
  put(TL$tl3d_download_url("id-best"), confirm_page("id-best", "u-1"))
  put(TL$tl3d_download_url("id-best", "u-1"), ckpt)
  put(TL$tl3d_download_url("id-last"), CKPT2)                 # small file: no warning page
  s
}

# A fetcher over a site table that logs every URL it is asked for.
fake_fetch <- function(site) {
  log <- character()
  f <- function(url, dest) {
    log <<- c(log, url)
    if (is.null(site[[url]])) stop("HTTP status 404", call. = FALSE)
    writeBin(site[[url]], dest)
    invisible(dest)
  }
  list(fetch = f, log = function() log)
}

run_quiet <- function(...) {
  out <- utils::capture.output(v <- TL$tl3d_inventory(...))
  list(value = v, out = out)
}

## ---- pure helpers -------------------------------------------------------------------------------
test_that("validation names every malformed field", {
  expect_silent(TL$tl3d_validate_assets(syn_assets()))
  a <- syn_assets()
  a$upstream$commit <- "abc"
  a$upstream$files[[2]]$sha256 <- "XYZ"
  a$third_party_evaluation$commit_date <- "2026-11-30"
  a$checkpoint$files[[2]]$name <- "model_best.pth"
  a$checkpoint$inference_weight <- "other.pth"
  e <- tryCatch(TL$tl3d_validate_assets(a), error = conditionMessage)
  for (s in c("upstream.commit", "upstream.files\\[2\\].sha256", "commit_date",
              "listed twice", "inference_weight"))
    expect_match(e, s)
  b <- syn_assets()
  b$upstream$files[[1]]$path <- "../LICENSE"
  b$checkpoint$files[[1]]$bytes <- 0
  e <- tryCatch(TL$tl3d_validate_assets(b), error = conditionMessage)
  expect_match(e, "leaves the repository")
  expect_match(e, "bytes: not a positive whole number")
  expect_error(TL$tl3d_validate_assets(list(upstream = list())), "malformed")
  expect_error(TL$tl3d_read_assets(tempfile()), "no asset record")
})

test_that("URLs encode the path and carry the confirmation only when given", {
  expect_identical(TL$tl3d_raw_url(REPO, COMMIT, "configs/trees/A copy.py"),
                   paste0("https://raw.githubusercontent.com/owner/model/", COMMIT,
                          "/configs/trees/A%20copy.py"))
  expect_identical(TL$tl3d_api_commit_url(REPO, COMMIT),
                   paste0("https://api.github.com/repos/owner/model/commits/", COMMIT))
  expect_identical(TL$tl3d_api_head_url(REPO, "main"),
                   "https://api.github.com/repos/owner/model/commits?sha=main&per_page=1")
  expect_identical(TL$tl3d_download_url("abc"),
                   "https://drive.usercontent.google.com/download?id=abc&export=download")
  expect_identical(TL$tl3d_download_url("abc", "u-9"),
                   "https://drive.usercontent.google.com/download?id=abc&export=download&confirm=t&uuid=u-9")
  expect_identical(TL$tl3d_folder_url("F1"), "https://drive.google.com/embeddedfolderview?id=F1")
})

test_that("the folder page parser returns every entry, and none from an empty page", {
  e <- TL$tl3d_parse_folder(folder_page(data.frame(id = c("A_1", "b-2"),
                                                   name = c("x &amp; y.pth", "z.pth"))))
  expect_identical(e$id, c("A_1", "b-2"))
  expect_identical(e$name, c("x & y.pth", "z.pth"))
  expect_identical(e$modified, c("Aug 13", "Aug 13"))
  expect_identical(nrow(TL$tl3d_parse_folder("<html><body>nothing</body></html>")), 0L)
  # entries split over lines
  split <- gsub("><", ">\n<", folder_page(data.frame(id = "Q", name = "q.pth")), fixed = TRUE)
  expect_identical(TL$tl3d_parse_folder(strsplit(split, "\n")[[1]])$name, "q.pth")
})

test_that("the confirmation parser reads the form's uuid and refuses other pages", {
  f <- TL$tl3d_parse_confirm(confirm_page("id-1", "af17279c-f3db-446e-939d-764485e219a1"))
  expect_identical(f$uuid, "af17279c-f3db-446e-939d-764485e219a1")
  expect_identical(f$id, "id-1")
  expect_null(TL$tl3d_parse_confirm("<html><body>Quota exceeded</body></html>"))
  expect_null(TL$tl3d_parse_confirm(confirm_page("id-1", "bad uuid\"")))
})

test_that("times compare as instants across zones", {
  t1 <- TL$tl3d_parse_time("2026-11-30T15:24:54-05:00")
  t2 <- TL$tl3d_parse_time("2026-11-30T20:24:54Z")
  expect_equal(as.numeric(t1), as.numeric(t2))
  expect_equal(as.numeric(TL$tl3d_parse_time("2026-10-28T10:51:42+01:00")),
               as.numeric(TL$tl3d_parse_time("2026-10-28T09:51:42Z")))
  for (x in list("2026-11-30", "2026-11-30T20:24:54", NA_character_, 5, c("a", "b")))
    expect_true(is.na(TL$tl3d_parse_time(x)))
})

test_that("the commit check reports a different commit or date", {
  rec <- list(commit = COMMIT, commit_date = "2026-11-21T04:21:48+01:00")
  ok <- jsonlite::fromJSON(commit_json(COMMIT, "2026-11-21T03:21:48Z"), simplifyVector = FALSE)
  expect_identical(TL$tl3d_commit_problems(rec, ok), character())
  moved <- jsonlite::fromJSON(commit_json(COMMIT, "2026-11-21T03:21:49Z"), simplifyVector = FALSE)
  expect_match(TL$tl3d_commit_problems(rec, moved), "commit date")
  other <- jsonlite::fromJSON(commit_json(strrep("f", 40), "2026-11-21T03:21:48Z"),
                              simplifyVector = FALSE)
  expect_match(TL$tl3d_commit_problems(rec, other), "answers commit f+")
  expect_length(TL$tl3d_commit_problems(rec, list(message = "Not Found")), 2L)
})

test_that("the file check reports absence, size and hash in that order", {
  d <- tempfile("tl3d-"); dir.create(d)
  p <- file.path(d, "f.bin"); writeBin(CKPT, p)
  expect_identical(TL$tl3d_file_problem(p, length(CKPT), sha(CKPT)), "")
  expect_identical(TL$tl3d_file_problem(file.path(d, "none"), 1, sha(CKPT)), "absent")
  expect_match(TL$tl3d_file_problem(p, length(CKPT) + 1, sha(CKPT)), "^size 204 bytes, pinned 205")
  expect_match(TL$tl3d_file_problem(p, length(CKPT), strrep("0", 64)), "^SHA-256 ")
  expect_match(TL$tl3d_file_problem(p, 313587253, sha(CKPT)), "pinned 313587253$")
})

## ---- the whole inventory -----------------------------------------------------------------------
test_that("a clean run downloads through the warning page, verifies and writes the receipt", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  out <- file.path(d, "out")
  ff <- fake_fetch(syn_site())
  r <- run_quiet(ap, out, fetch = ff$fetch, now = as.POSIXct("2026-12-07 12:00:00", tz = "UTC"))
  expect_identical(r$value$checkpoint, list(model_best.pth = "downloaded",
                                            model_last.pth = "downloaded"))
  expect_identical(readBin(file.path(out, "checkpoint", "model_best.pth"), "raw", 1000), CKPT)
  expect_identical(readBin(file.path(out, "checkpoint", "model_last.pth"), "raw", 1000), CKPT2)
  expect_length(list.files(out, pattern = "\\.part$", recursive = TRUE), 0L)
  rc <- jsonlite::fromJSON(file.path(out, "inventory_receipt.json"))
  expect_identical(rc$checked_at, "2026-12-07T12:00:00Z")
  expect_identical(rc$assets_sha256, digest::digest(file = ap, algo = "sha256"))
  expect_identical(rc$observed$upstream$branch_head$commit, strrep("c", 40))
  expect_true(any(grepl("head of main is now c+", r$out)))
  expect_true(any(grepl("still the head", r$out)))
  # the warning page was answered by its uuid, and the small file needed no form
  expect_true(TL$tl3d_download_url("id-best", "u-1") %in% ff$log())
  expect_false(any(grepl("id-last.*uuid", ff$log())))
  # nothing is left in the output folder but the receipt and the checkpoints
  expect_setequal(list.files(out, recursive = TRUE),
                  c("inventory_receipt.json", "checkpoint/model_best.pth",
                    "checkpoint/model_last.pth"))

  # a second run finds both files in place and downloads nothing
  ff2 <- fake_fetch(syn_site())
  r2 <- run_quiet(ap, out, fetch = ff2$fetch)
  expect_identical(r2$value$checkpoint, list(model_best.pth = "present",
                                             model_last.pth = "present"))
  expect_false(any(grepl("drive.usercontent", ff2$log())))

  # offline, the files in place are enough
  r3 <- run_quiet(ap, out, check = "local", fetch = function(url, dest) stop("network used"))
  expect_identical(r3$value$check, "local")
})

test_that("a changed checkpoint is refused, its download removed and no receipt written", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  out <- file.path(d, "out")
  bad <- CKPT; bad[10] <- as.raw(0)
  ff <- fake_fetch(syn_site(ckpt = bad))
  e <- tryCatch(run_quiet(ap, out, fetch = ff$fetch), error = conditionMessage)
  expect_match(e, "1 check\\(s\\) failed, no receipt written")
  expect_match(e, "checkpoint model_best.pth: SHA-256 .* \\(download removed\\)")
  expect_false(file.exists(file.path(out, "checkpoint", "model_best.pth")))
  expect_false(file.exists(file.path(out, "checkpoint", "model_best.pth.part")))
  expect_true(file.exists(file.path(out, "checkpoint", "model_last.pth")))
  expect_false(file.exists(file.path(out, "inventory_receipt.json")))
})

test_that("a file in place that differs is kept and refused, and an old receipt removed", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  out <- file.path(d, "out")
  run_quiet(ap, out, fetch = fake_fetch(syn_site())$fetch)
  expect_true(file.exists(file.path(out, "inventory_receipt.json")))
  writeBin(CKPT2, file.path(out, "checkpoint", "model_best.pth"))
  e <- tryCatch(run_quiet(ap, out, check = "local", fetch = function(u, d) stop("no")),
                error = conditionMessage)
  expect_match(e, "model_best.pth: size .* \\(kept in place\\)")
  expect_identical(readBin(file.path(out, "checkpoint", "model_best.pth"), "raw", 1000), CKPT2)
  expect_false(file.exists(file.path(out, "inventory_receipt.json")))
})

test_that("a changed pinned file, a missing folder entry and a failed lookup are each named", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  site <- syn_site(file_b = charToRaw("config = 2\n"),
                   entries = data.frame(id = c("id-best", "id-other"),
                                        name = c("model_best.pth", "model_last.pth")))
  site[[TL$tl3d_api_commit_url(TP_REPO, TP_COMMIT)]] <- NULL
  e <- tryCatch(run_quiet(ap, file.path(d, "out"), fetch = fake_fetch(site)$fetch),
                error = conditionMessage)
  expect_match(e, "3 check\\(s\\) failed")
  expect_match(e, "upstream: configs/a copy.py: SHA-256")
  expect_match(e, "third_party_evaluation: commit lookup failed: HTTP status 404")
  expect_match(e, "model_last.pth is not listed under id id-last")
})

test_that("a pinned id listed under another name is refused", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  site <- syn_site(entries = data.frame(id = c("id-best", "id-last"),
                                        name = c("model_best.pth", "other.pth")))
  e <- tryCatch(run_quiet(ap, file.path(d, "out"), fetch = fake_fetch(site)$fetch),
                error = conditionMessage)
  expect_match(e, "1 check\\(s\\) failed")
  expect_match(e, "id id-last is listed as other.pth, pinned as model_last.pth")
})

test_that("a failed download is named and leaves no partial file", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  out <- file.path(d, "out")
  site <- syn_site()
  site[[TL$tl3d_download_url("id-best", "u-1")]] <- NULL
  e <- tryCatch(run_quiet(ap, out, fetch = fake_fetch(site)$fetch), error = conditionMessage)
  expect_match(e, "checkpoint model_best.pth: fetch failed: HTTP status 404 \\(download removed\\)")
  expect_length(list.files(out, pattern = "\\.part$", recursive = TRUE), 0L)
  expect_false(file.exists(file.path(out, "checkpoint", "model_best.pth")))
  expect_false(file.exists(file.path(out, "inventory_receipt.json")))
})

test_that("a confirmation answered by a page again, or a form for another file, is refused", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  again <- syn_site()
  again[[TL$tl3d_download_url("id-best", "u-1")]] <- charToRaw(confirm_page("id-best", "u-2"))
  ff <- fake_fetch(again)
  e <- tryCatch(run_quiet(ap, file.path(d, "o1"), fetch = ff$fetch), error = conditionMessage)
  expect_match(e, "checkpoint model_best.pth: Google Drive answered the confirmed request with a page again")
  expect_false(any(grepl("uuid=u-2", ff$log())))               # no second confirmation
  expect_length(list.files(file.path(d, "o1"), pattern = "\\.part$", recursive = TRUE), 0L)

  other <- syn_site()
  other[[TL$tl3d_download_url("id-best")]] <- charToRaw(confirm_page("id-zzz", "u-1"))
  ff2 <- fake_fetch(other)
  e2 <- tryCatch(run_quiet(ap, file.path(d, "o2"), fetch = ff2$fetch), error = conditionMessage)
  expect_match(e2, "the download form names file id-zzz, not the pinned id-best")
  expect_false(TL$tl3d_download_url("id-best", "u-1") %in% ff2$log())  # nothing confirmed
  noid <- syn_site()
  noid[[TL$tl3d_download_url("id-best")]] <- charToRaw(sub(
    "<input type=\"hidden\" name=\"id\" value=\"id-best\">", "", confirm_page("id-best", "u-1"),
    fixed = TRUE))
  e3 <- tryCatch(run_quiet(ap, file.path(d, "o3"), fetch = fake_fetch(noid)$fetch),
                 error = conditionMessage)
  expect_match(e3, "the download form names file none, not the pinned id-best")
})

test_that("offline, an absent checkpoint is a failure, not a download", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  e <- tryCatch(run_quiet(ap, file.path(d, "out"), check = "local",
                          fetch = function(url, dest) stop("network used")),
                error = conditionMessage)
  expect_match(e, "2 check\\(s\\) failed")
  expect_match(e, "checkpoint model_best.pth: absent")
  expect_false(grepl("network used", e))
})

test_that("a warning page without a form and bad arguments are refused", {
  d <- tempfile("tl3d-"); dir.create(d)
  ap <- write_assets(syn_assets(), d)
  site <- syn_site()
  site[[TL$tl3d_download_url("id-best")]] <- charToRaw("<html><body>Too many users</body></html>")
  e <- tryCatch(run_quiet(ap, file.path(d, "out"), fetch = fake_fetch(site)$fetch),
                error = conditionMessage)
  expect_match(e, "page that holds no download form")
  expect_error(TL$tl3d_inventory(ap, file.path(d, "o2"), check = "some"), "CHECK must be one of")
  expect_error(TL$tl3d_inventory(ap, file.path(d, "o2"), fetch = NULL), "fetch must be a function")
  expect_identical(TL$.tl3d_args(c("OUT=/x", "CHECK=local")), list(OUT = "/x", CHECK = "local"))
  expect_identical(TL$.tl3d_args(c("ASSETS=a=b.json"))[["ASSETS"]], "a=b.json")
  expect_error(TL$.tl3d_args("OUT"), "KEY=VALUE")
  expect_error(TL$.tl3d_args("OUTDIR=/x"), "unknown argument OUTDIR=")
  expect_error(TL$.tl3d_args(c("OUT=/a", "OUT=/b")), "given twice")
  expect_error(TL$.tl3d_args("CHECK="), "needs a value")
})
