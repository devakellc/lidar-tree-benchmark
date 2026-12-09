#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: the checks of docs/canopyrs-arm-protocol.md that need no
# model, run against the paper runs' job directory, which is only read.
#   STEP=code   check 2: every file under scripts/ at the pinned commit is on
#               disk unchanged (git hash-object against the commit's blob)
#   STEP=tiles  check 5: each mosaic tile's path, size and modification time
#               against the two imagery arms' coordinate manifests; SHA-256
#   STEP=null   secondary analysis 6, first step: the shifted-copy null of
#               DeepForest and Detectree2 on all 106 plots, by
#               scripts/paper_sensitivity.R MODE=null into OUT, compared with
#               the paper runs' sensitivity/null_cells.csv and the stated sums
#   STEP=listing  check 11: listing of the paper runs' job directory (type,
#               size, modification time), written to OUT/<NAME>.tsv as
#               `find PAPER_JOB -printf '%P\t%y\t%s\t%T@\n' | LC_ALL=C sort`
#   STEP=stored checks 7 and 10: the two imagery arms' stored results under
#               PAPER_JOB (read, never re-run): SHA-256 of each file, `.frozen`
#               stamps naming the sealed root's clip manifest and population
#               `adopted`, the protocol's sums over 106 plots; the sealed
#               root's clip manifest hash; and the stamps of any CanopyRS
#               results already under ARM=<arm job dir>. Writes
#               OUT/check7_10_stored.json
#   STEP=layout amendment 8: the tile layout of every crop recomputed with the
#               tilerizer's row rule; each scoring window must lie in the
#               kept area of at least two tiles of imagery along each axis
#               and clear every padded tile. Reads CROPS=<crops dir>
#               (default: OUT/../crops); writes OUT/tile_layout.csv
# Usage:
#   Rscript scripts/canopyrs_checks.R STEP=code|tiles|null|listing|stored|layout \
#     PAPER_JOB=<paper runs job dir> OUT=<dir> [CORES=8] [NAME=listing]
# Writes only under OUT.
suppressMessages(library(jsonlite))
source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
for (k in c("STEP", "PAPER_JOB", "OUT"))
  if (is.null(A[[k]])) stop("Missing ", k, "=")
STEP <- match.arg(A[["STEP"]], c("code", "tiles", "null", "listing", "stored", "layout"))
PJ <- normalizePath(A[["PAPER_JOB"]], mustWork = TRUE)
OUT <- A[["OUT"]]
if (startsWith(normalizePath(OUT, mustWork = FALSE), PJ)) stop("OUT must not be inside PAPER_JOB")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
SITES <- c("SJER", "SOAP", "TEAK", "WREF", "ABBY")
git <- function(...) system2("git", c("-C", .ROOT, ...), stdout = TRUE)

if (STEP == "code") {
  files <- git("ls-tree", "-r", "--name-only", CR_SCORING_COMMIT, "--", "scripts")
  pinned <- setNames(vapply(files, function(f) git("rev-parse", paste0(CR_SCORING_COMMIT, ":", f)),
                            character(1)), files)
  on_disk <- list.files(file.path(.ROOT, "scripts"), recursive = TRUE, all.files = TRUE)
  on_disk <- on_disk[!grepl("(^|/)__pycache__/", on_disk)]
  disk <- setNames(vapply(file.path(.ROOT, "scripts", on_disk), function(f)
    git("hash-object", "--", f), character(1)), file.path("scripts", on_disk))
  own <- file.path("scripts", CR_OWN_SCRIPTS)
  r <- cr_code_check(pinned, disk, own)
  res <- list(commit = CR_SCORING_COMMIT, files_pinned = length(pinned), ok = r$ok,
              missing = r$missing, changed = r$changed, own_files = intersect(r$extra, own),
              unexpected = r$unexpected)
  write_json(res, file.path(OUT, "check2_code.json"), auto_unbox = TRUE, pretty = TRUE)
  cat(sprintf("check 2: %d pinned files; missing %d, changed %d, unexpected %d -> %s\n",
              length(pinned), length(r$missing), length(r$changed), length(r$unexpected),
              if (r$ok) "PASS" else "FAIL"))
  if (!r$ok) quit(status = 1)
}

if (STEP == "tiles") {
  source(.find("neon_spatial_lib.R"))
  rows <- list(); ok <- TRUE
  for (site in SITES) {
    nd <- file.path(PJ, "neon", site)
    tifs <- list.files(file.path(nd, "rgb"), "image[.]tif$", recursive = TRUE, full.names = TRUE)
    now <- neon_file_signature(tifs)
    for (arm in c("deepforest_boxes", "detectree2_boxes")) {
      man <- read_json(file.path(nd, arm, "coordinate_manifest.json"), simplifyVector = TRUE)
      r <- cr_signature_check(now, man$sources)
      cat(sprintf("check 5: %s %s: %d tiles, %d new, %d gone -> %s\n", site, arm, length(now),
                  length(r$new), length(r$gone), if (r$ok) "PASS" else "FAIL"))
      ok <- ok && r$ok
    }
    sha <- vapply(tifs, function(f) strsplit(system2("sha256sum", shQuote(f), stdout = TRUE), " ")[[1]][1],
                  character(1))
    info <- file.info(tifs)
    rows[[site]] <- data.frame(site = site, file = sub(paste0("^", PJ, "/"), "", normalizePath(tifs)),
                               bytes = info$size, mtime = as.numeric(info$mtime), sha256 = unname(sha),
                               stringsAsFactors = FALSE)
  }
  tiles <- do.call(rbind, rows)
  write.csv(tiles, file.path(OUT, "check5_tiles.csv"), row.names = FALSE)
  cat(sprintf("check 5: %d tiles hashed -> %s\n", nrow(tiles), if (ok) "PASS" else "FAIL"))
  if (!ok) quit(status = 1)
}

if (STEP == "null") {
  cores <- if (is.null(A[["CORES"]])) "8" else A[["CORES"]]
  nout <- file.path(OUT, "null_reproduction")
  env <- c(paste0("CLAUDE_JOB_DIR=", PJ))
  st <- system2("Rscript", c(shQuote(.find("paper_sensitivity.R")), "MODE=null",
                             "ARMS=deepforest,detectree2", "RUNGS=native", "K=200",
                             paste0("CORES=", cores), paste0("OUT=", shQuote(nout))), env = env)
  if (!identical(as.integer(st), 0L)) stop("paper_sensitivity.R MODE=null failed")
  new <- read.csv(file.path(nout, "null_cells.csv"), stringsAsFactors = FALSE)
  paper <- read.csv(file.path(PJ, "sensitivity", "null_cells.csv"), stringsAsFactors = FALSE)
  pick <- function(x) x[x$variant == "null" & x$detector %in% c("deepforest", "detectree2") &
                          x$rung == "native", , drop = FALSE]
  r <- cr_null_compare(pick(new), pick(paper), tol = 1e-6)
  want <- CR_NULL_SUMS[match(r$sums$detector, CR_NULL_SUMS$detector), ]
  sums_ok <- all(abs(as.matrix(r$sums[, CR_NULL_COUNTS]) - as.matrix(want[, CR_NULL_COUNTS])) <= 1e-6) &&
    all(r$sums$plots == 106)
  write.csv(r$sums, file.path(OUT, "null_reproduction_sums.csv"), row.names = FALSE)
  write.csv(r$bad, file.path(OUT, "null_reproduction_differences.csv"), row.names = FALSE)
  print(r$sums, row.names = FALSE)
  cat(sprintf("null reproduction: %d cell(s) differ by more than 1e-6; sums %s -> %s\n",
              nrow(r$bad), if (sums_ok) "equal the stated values" else "DIFFER from the stated values",
              if (r$ok && sums_ok) "PASS" else "FAIL"))
  if (!(r$ok && sums_ok)) quit(status = 1)
}

if (STEP == "listing") {
  # The format of the stored listings: GNU find's relative path, type, size in
  # bytes and modification time, byte-sorted; the first line is the root itself.
  name <- if (is.null(A[["NAME"]])) "listing" else A[["NAME"]]
  o <- file.path(OUT, paste0(name, ".tsv"))
  st <- system(sprintf("find %s -printf '%%P\\t%%y\\t%%s\\t%%T@\\n' | LC_ALL=C sort > %s",
                       shQuote(PJ), shQuote(o)))
  if (st != 0) stop("find failed")
  n <- length(readLines(o))
  cat(sprintf("listing: %d lines (the root and %d entries under it) -> %s\n", n, n - 1, o))
}

if (STEP == "layout") {
  crops <- if (is.null(A[["CROPS"]])) file.path(dirname(normalizePath(OUT)), "crops") else A[["CROPS"]]
  man <- read.csv(file.path(crops, "crop_manifest.csv"), stringsAsFactors = FALSE)
  rows <- do.call(rbind, lapply(seq_len(nrow(man)), function(i) {
    m <- man[i, ]
    e <- c(xmin = m$crop_xmin, xmax = m$crop_xmax, ymin = m$crop_ymin, ymax = m$crop_ymax)
    sw <- cr_scoring_window(m$cx, m$cy, m$core_half)
    do.call(rbind, lapply(names(CR_PRESETS), function(p) {
      cl <- cr_clearance(e, sw, p)
      data.frame(site = m$site, plot = m$plot, preset = p, crop_ok = m$crop_ok,
                 tiles_declared = m[[paste0("tiles_", p)]], tiles = cl$tiles,
                 clearance_declared = m[[paste0("clearance_", p)]], clearance = cl$clearance,
                 min_cover_declared = m[[paste0("min_cover_", p)]], min_cover = cl$min_cover,
                 stringsAsFactors = FALSE)
    }))
  }))
  rows$ok <- rows$min_cover >= 2 & rows$clearance > 0
  write.csv(rows, file.path(OUT, "tile_layout.csv"), row.names = FALSE)
  for (p in names(CR_PRESETS)) {
    r <- rows[rows$preset == p, ]
    cat(sprintf(paste("%s: %d crops; tiles %s (declared %s); min cover %d (declared %d);",
                      "min clearance %.3f m (declared %.3f); clearance changed in %d, cover in %d\n"),
                p, nrow(r), paste(sort(unique(r$tiles), decreasing = TRUE), collapse = "/"),
                paste(sort(unique(r$tiles_declared), decreasing = TRUE), collapse = "/"),
                min(r$min_cover), min(r$min_cover_declared), min(r$clearance), min(r$clearance_declared),
                sum(abs(r$clearance - r$clearance_declared) > 1e-9),
                sum(r$min_cover != r$min_cover_declared)))
  }
  bad <- rows[!rows$ok, ]
  if (nrow(bad)) { print(bad); cat("LAYOUT CHECK FAIL\n"); quit(status = 1) }
  cat("LAYOUT CHECK PASS\n")
}

if (STEP == "stored") {
  sha <- function(f) strsplit(system2("sha256sum", shQuote(f), stdout = TRUE), " ")[[1]][1]
  root_id <- "4567a247a6dd6d9630d6cea5427da3e262b1dcaac4a07a1173b3764e8a63c8d4"
  expect <- list(deepforest = c(plots = 106, n_ref = 2525, TP = 1376, n_det = 3241, tp_core = 1263),
                 detectree2 = c(plots = 106, n_ref = 2525, TP = 781, n_det = 1578, tp_core = 687))
  stamp_ok <- function(f) {
    s <- file.path(paste0(f, ".frozen"))
    if (!file.exists(s)) return(FALSE)
    j <- jsonlite::read_json(s)
    identical(j$clip_manifest_sha256, root_id) && identical(j$population, "adopted")
  }
  res <- list(root_clip_manifest_sha256 = sha(file.path(PJ, "neon", "frozen_2021", "clip_manifest.csv")))
  res$root_ok <- identical(res$root_clip_manifest_sha256, root_id)
  files <- list(); sums <- list()
  for (d in names(expect)) {
    x <- do.call(rbind, lapply(SITES, function(s) {
      f <- file.path(PJ, "neon", s, paste0(d, "_results.csv"))
      files[[length(files) + 1]] <<- list(file = f, sha256 = sha(f), stamp_ok = stamp_ok(f))
      r <- read.csv(f, stringsAsFactors = FALSE)
      r[r$detector == d & r$rung == "rgb", c("site", "plot", "n_ref", "TP", "n_det", "precision")]
    }))
    got <- c(plots = nrow(x), n_ref = sum(x$n_ref), TP = sum(x$TP), n_det = sum(x$n_det),
             tp_core = sum(ifelse(x$n_det > 0, round(x$precision * x$n_det), 0)))
    sums[[d]] <- list(got = as.list(got), expected = as.list(expect[[d]]),
                      ok = isTRUE(all(got == expect[[d]])))
  }
  res$stored_files <- files
  res$stored_sums <- sums
  arm <- A[["ARM"]]
  if (!is.null(arm)) {
    cf <- Sys.glob(file.path(arm, "neon", "*", "canopyrs_*_results.csv"))
    res$canopyrs_stamps <- lapply(cf, function(f) list(file = f, sha256 = sha(f), stamp_ok = stamp_ok(f)))
  }
  res$ok <- res$root_ok && all(vapply(files, `[[`, logical(1), "stamp_ok")) &&
    all(vapply(sums, `[[`, logical(1), "ok")) &&
    (is.null(res$canopyrs_stamps) || all(vapply(res$canopyrs_stamps, `[[`, logical(1), "stamp_ok")))
  jsonlite::write_json(res, file.path(OUT, "check7_10_stored.json"), auto_unbox = TRUE, pretty = TRUE)
  for (d in names(sums)) cat(d, paste(names(sums[[d]]$got), unlist(sums[[d]]$got), collapse = " "),
                             if (sums[[d]]$ok) "as declared" else "DIFFERS", "\n")
  cat(sprintf("root %s; stamps of %d stored files %s; CanopyRS stamps checked: %d\n",
              if (res$root_ok) "as declared" else "DIFFERS", length(files),
              if (all(vapply(files, `[[`, logical(1), "stamp_ok"))) "ok" else "NOT ok",
              length(res$canopyrs_stamps)))
  if (!res$ok) { cat("CHECKS 7 AND 10 FAIL\n"); quit(status = 1) }
  cat("CHECKS 7 AND 10 PASS\n")
}
