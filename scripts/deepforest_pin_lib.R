# The DeepForest model pin on the R side of the arm (detect_deepforest_sweep.R).
# docs/model-provenance.json records the model (arms.deepforest); the runner,
# gpu/run_deepforest.py, refuses any other and writes <tile>.model.json beside
# each box file. The sweep puts the pin in its box cache's manifest, so a cache
# written without it, or with another, is refused, and checks every box file's
# record before scoring it. Any failure of the runner stops the sweep: a tile
# skipped would score its plots without boxes.

# The runner's EXIT_PROVENANCE: a refusal of the model.
DF_EXIT_PROVENANCE <- 3L

# The pin as the sweep compares it: repository URL, revision and the SHA-256 of
# the revision's model.safetensors and config.json.
df_read_pin <- function(path) {
  if (!file.exists(path)) stop("No model provenance record at ", path)
  rec <- jsonlite::read_json(path, simplifyVector = TRUE)
  a <- rec$arms$deepforest
  pin <- list(repo = a$model$repo, revision = a$model$revision,
              weights_sha256 = a$weights$sha256, config_sha256 = a$config$sha256)
  ok <- vapply(pin, function(v) is.character(v) && length(v) == 1L && nzchar(v), logical(1))
  if (!all(ok))
    stop(path, " lacks the DeepForest ", paste(names(pin)[!ok], collapse = ", "))
  pin
}

# <tile>.model.json beside <tile>.csv, as the runner writes it.
df_record_path <- function(ocsv) sub("[.]csv$", ".model.json", ocsv)

# Stops unless the box file's model record names the pinned model and holds
# the box file's own SHA-256 (a box file replaced after the run fails).
df_check_record <- function(ocsv, pin) {
  f <- df_record_path(ocsv)
  if (!file.exists(f))
    stop("DeepForest boxes without a model record: ", basename(ocsv),
         "; they predate the pinned runner or its record was removed")
  r <- jsonlite::read_json(f, simplifyVector = TRUE)
  got <- lapply(setNames(names(pin), names(pin)), function(k) r[[k]])
  if (!identical(got, pin))
    stop("DeepForest boxes ", basename(ocsv), " were made with a model other than the one ",
         "docs/model-provenance.json pins (", f, ")")
  if (!identical(r$boxes_sha256, digest::digest(file = ocsv, algo = "sha256")))
    stop("DeepForest box file ", basename(ocsv), " does not match the SHA-256 in its record (",
         f, ")")
  invisible(TRUE)
}

# Runs the runner on one tile; stops on a refusal, on any other non-zero
# status, on a missing box file and on a box file whose record is not the pin.
df_run_tile <- function(python, runner, tif, ocsv, patch, pin) {
  st <- tryCatch(system2(python, c(shQuote(runner), shQuote(tif), shQuote(ocsv),
                                   as.character(patch)), stdout = FALSE, stderr = FALSE),
                 error = function(e) stop("DeepForest runner could not start on ", basename(tif),
                                          ": ", conditionMessage(e), call. = FALSE))
  st <- as.integer(st)
  if (identical(st, DF_EXIT_PROVENANCE))
    stop("DeepForest runner refused the model on ", basename(tif), " (status 3); run ", runner,
         " on the tile to see why (docs/model-provenance.json pins the model)", call. = FALSE)
  if (!identical(st, 0L))
    stop(sprintf("DeepForest runner failed on %s with status %s", basename(tif),
                 if (length(st) && !is.na(st[1])) st[1] else "unknown"), call. = FALSE)
  if (!file.exists(ocsv))
    stop("DeepForest runner exited 0 but wrote no box file for ", basename(tif), call. = FALSE)
  df_check_record(ocsv, pin)
}
