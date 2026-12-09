#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: the run manifest (docs/canopyrs-arm-protocol.md,
# "Container plan", item 6). Collects, from the arm's job directory, what the
# run must record: the repository commit, the base image digest and local image
# ID, the build facts and version lock, the GPU and driver, the four upstream
# commits and geodataset's, the weights' SHA-256 with the scan and load-check
# reports, the crop records, the configuration diffs, every detector attempt
# and the checks. Each file is listed with its SHA-256; small text files are
# embedded. Missing items are listed as missing, so the manifest can be written
# at the end of each phase.
# Usage: Rscript scripts/canopyrs_manifest.R OUT=<arm job dir> [PHASE=A|B]
suppressMessages(library(jsonlite))
source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
if (is.null(A[["OUT"]])) stop("Missing OUT=")
OUT <- normalizePath(A[["OUT"]], mustWork = TRUE)
PHASE <- if (is.null(A[["PHASE"]])) "A" else A[["PHASE"]]
sha256 <- function(f) strsplit(system2("sha256sum", shQuote(f), stdout = TRUE), " ")[[1]][1]
item <- function(rel, embed = FALSE) {
  f <- file.path(OUT, rel)
  if (!file.exists(f)) return(list(path = rel, missing = TRUE))
  x <- list(path = rel, bytes = file.info(f)$size, sha256 = sha256(f))
  if (embed && file.info(f)$size < 200000) x$content <- readLines(f, warn = FALSE)
  x
}
git <- function(...) system2("git", c("-C", .ROOT, ...), stdout = TRUE)
items <- list(
  build_facts = item("build/canopyrs_build.txt", TRUE),
  image = item("build/image_inspect.json", TRUE),
  pip_freeze = item("build/canopyrs_freeze.txt"),
  conda_list = item("build/canopyrs_conda.txt"),
  pip_check = item("build/canopyrs_pip_check.txt", TRUE),
  osgeo_imports = item("build/canopyrs_osgeo_imports.txt", TRUE),
  import_test = item("build/import_test.json", TRUE),
  gdal_pixel_check = item("build/gdal_pixel_check.json", TRUE),
  image_arm_scripts = item("build/image_arm_scripts.sha256", TRUE),
  check2_code = item("run/checks/check2_code.json", TRUE),
  check5_tiles = item("run/checks/check5_tiles.csv"),
  null_reproduction_sums = item("run/checks/null_reproduction_sums.csv", TRUE),
  paper_runs_listing_before = item("run/checks/paper_runs_listing_before.tsv"),
  paper_runs_listing_after = item(paste0("run/checks/paper_runs_listing_after_", PHASE, ".tsv")),
  crop_manifest = item("run/crops/crop_manifest.csv"),
  smoke_crop = item("run/crops/smoke_manifest.csv", TRUE),
  scan_multi = item("weights/dino-swin-l-384-multi-NQOS/scan_report.json"),
  scan_selvabox = item("weights/dino-resnet50-single-6p0cm-S/scan_report.json"),
  extract_multi = item("weights_resaved/dino-swin-l-384-multi-NQOS/extract_report.json"),
  extract_selvabox = item("weights_resaved/dino-resnet50-single-6p0cm-S/extract_report.json"),
  load_check_multi = item("weights_resaved/dino-swin-l-384-multi-NQOS/load_check.json", TRUE),
  load_check_selvabox = item("weights_resaved/dino-resnet50-single-6p0cm-S/load_check.json", TRUE),
  scan_resaved_multi = item("weights_resaved/dino-swin-l-384-multi-NQOS/scan_report.json"),
  scan_resaved_selvabox = item("weights_resaved/dino-resnet50-single-6p0cm-S/scan_report.json"),
  gpu = item("run/gpu.txt", TRUE),
  attempts_multi = item("run/detect/multi/attempts.csv"),
  attempts_selvabox = item("run/detect/selvabox/attempts.csv"))
diffs <- list.files(file.path(OUT, "run", "configs"), "[.]diff$")
items$config_diffs <- lapply(file.path("run", "configs", diffs), item, embed = TRUE)
weights <- list.files(file.path(OUT, "weights"), "model_best[.]pth$", recursive = TRUE)
items$weights <- lapply(file.path("weights", weights), item)
resaved <- list.files(file.path(OUT, "weights_resaved"), "model_only[.]pth$", recursive = TRUE)
items$weights_resaved <- lapply(file.path("weights_resaved", resaved), item)
cfg <- list.files(file.path(OUT, "run", "configs"), "[.]yaml$")
items$config_copies <- lapply(file.path("run", "configs", cfg), item, embed = TRUE)
# Phase B: the checks run before scoring, the GPU record, the scored results
# with their stamps, the analysis outputs and the run logs.
listed <- function(dir, pattern, embed = FALSE, recursive = FALSE) {
  f <- list.files(file.path(OUT, dir), pattern, recursive = recursive)
  lapply(file.path(dir, f), item, embed = embed)
}
if (PHASE == "B") {
  items$import_test_gpu <- item("build/import_gpu/import_test_gpu.json", TRUE)
  items$checks_phase_b <- c(listed("run/checks", "^check1_upstream[.]txt$|^check3_8_inventory[.]log$", TRUE),
                            listed("run/checks", "^check7_10_stored[.]json$|^tile_layout[.]csv$"),
                            listed("run/checks", "^test_canopyrs_extract_image[.]log$", TRUE),
                            listed("run/checks", "^paper_runs_listing_by_step[.]tsv$"))
  items$keycheck <- listed("run/b1_logs/keycheck", "[.](json|log)$")
  items$report_tables <- item("run/report_tables.md")
  items$superseded <- c(listed("run/superseded", "", recursive = TRUE), listed("run/b2_logs/superseded", ""))
  items$results <- listed("run/neon", "^canopyrs_.*_results[.]csv(|[.]frozen)$", recursive = TRUE)
  items$left_out <- listed("run", "^canopyrs_.*_left_out[.]csv$")
  items$analysis <- listed("run/analysis", "[.](csv|json)$")
  items$logs <- c(listed("run/b1_logs", "[.]log$"), listed("run/b2_logs", "[.]log$"))
}
man <- list(
  study = "CanopyRS imagery arm", phase = PHASE,
  written_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
  repository_commit = git("rev-parse", "HEAD"),
  repository_status = git("status", "--porcelain"),
  scoring_code_commit = CR_SCORING_COMMIT,
  base_image = "pytorch/pytorch@sha256:3d614dfd422b7e43647491cbf07d6acc516c032fc49c594a94afdebd52552fb9",
  upstream = list(CanopyRS = "86cf19ef3b5d8103e0d9d1c7cb03e9419b0abdea",
                  detrex = "32774bb398f9ff3d65a36795ab41133c7d50166c",
                  detectron2 = "70f454304e1a38378200459dd2dbca0f0f4a5ab4",
                  geodataset = "423b649d65a64c898bfeeb937996e01050e739c8"),
  items = items)
o <- file.path(OUT, paste0("run_manifest_phase_", PHASE, ".json"))
write_json(man, o, auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("run manifest -> %s (%d items, %d missing)\n", o, length(items),
            sum(vapply(items, function(x) isTRUE(x$missing), logical(1)))))
