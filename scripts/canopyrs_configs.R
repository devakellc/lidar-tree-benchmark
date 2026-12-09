#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)

# CanopyRS imagery arm: the configuration copies the run reads
# (docs/canopyrs-arm-protocol.md, "Changes to the upstream files"). From a
# CanopyRS checkout at the pinned commit, each detector's preset and model
# configuration are copied with two lines changed: line 3 of the model
# configuration names the weights file in the container, line 7 of the preset
# names that copied model configuration. The upstream files must have the git
# blob ids docs/canopyrs-arm-sources.json records; each copy's diff against its
# upstream file is written beside it and must change exactly the one line.
# Usage:
#   Rscript scripts/canopyrs_configs.R UPSTREAM=<CanopyRS checkout> OUT=<dir> \
#     [CONFIGS_IN_CONTAINER=/configs] [WEIGHTS_IN_CONTAINER=/weights] \
#     [WEIGHTS_FILE=model_best.pth]
suppressMessages(library(jsonlite))
source(.find("canopyrs_lib.R"))
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
for (k in c("UPSTREAM", "OUT")) if (is.null(A[[k]])) stop("Missing ", k, "=")
UP <- normalizePath(A[["UPSTREAM"]], mustWork = TRUE)
OUT <- A[["OUT"]]; dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
CIN <- if (is.null(A[["CONFIGS_IN_CONTAINER"]])) "/configs" else A[["CONFIGS_IN_CONTAINER"]]
WIN <- if (is.null(A[["WEIGHTS_IN_CONTAINER"]])) "/weights" else A[["WEIGHTS_IN_CONTAINER"]]
WFILE <- if (is.null(A[["WEIGHTS_FILE"]])) "model_best.pth" else A[["WEIGHTS_FILE"]]
src <- read_json(file.path(.ROOT, "docs", "canopyrs-arm-sources.json"))
gh <- Filter(function(e) e$repository == "hugobaudchon/CanopyRS", src$github)[[1]]
blob <- setNames(vapply(gh$files, `[[`, "", "sha1"), vapply(gh$files, `[[`, "", "path"))
hf <- Filter(function(e) !is.null(e$upstream_detector_config), src$huggingface)
hub <- setNames(vapply(hf, `[[`, "", "repository"),
                vapply(hf, function(e) basename(e$upstream_detector_config), ""))

# One line replaced, checked against the expected key.
replace_line <- function(lines, n, key, value) {
  if (!startsWith(trimws(lines[n]), key)) stop("Line ", n, " is not '", key, "': ", lines[n])
  lines[n] <- value
  lines
}
diff_lines <- function(a, b) which(a != b)

for (model in names(CR_PRESETS)) {
  p <- CR_PRESETS[[model]]
  files <- c(preset = file.path("canopyrs/config/pipelines", p$preset),
             config = file.path("canopyrs/config/detectors", p$config))
  for (f in files) {
    h <- system2("git", c("hash-object", shQuote(file.path(UP, f))), stdout = TRUE)
    if (!identical(h, unname(blob[f]))) stop("Upstream file differs from the pinned blob: ", f)
  }
  repo <- hub[[p$config]]
  cfg <- readLines(file.path(UP, files[["config"]]), warn = FALSE)
  cfg2 <- replace_line(cfg, 3, "checkpoint_path:",
                       sprintf("checkpoint_path: '%s/%s/%s'", WIN, basename(repo), WFILE))
  pre <- readLines(file.path(UP, files[["preset"]]), warn = FALSE)
  pre2 <- replace_line(pre, 7, "- detector:", sprintf("  - detector: %s/%s", CIN, p$config))
  writeLines(cfg2, file.path(OUT, p$config))
  writeLines(pre2, file.path(OUT, p$preset))
  for (pair in list(list(cfg, cfg2, p$config), list(pre, pre2, p$preset))) {
    d <- diff_lines(pair[[1]], pair[[2]])
    if (length(pair[[1]]) != length(pair[[2]]) || length(d) != 1) stop("More than one line changed: ", pair[[3]])
    writeLines(c(sprintf("--- upstream %s", pair[[3]]), sprintf("+++ copy %s", pair[[3]]),
                 sprintf("@@ line %d @@", d), paste0("-", pair[[1]][d]), paste0("+", pair[[2]][d])),
               file.path(OUT, paste0(pair[[3]], ".diff")))
  }
  cat(sprintf("%s: %s and %s copied, one line changed in each\n", model, p$preset, p$config))
}
