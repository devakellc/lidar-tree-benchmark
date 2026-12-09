# lidaRtRee arm: lidaRtRee::tree_detection() on the baseline's own lasR canopy
# model, in the four configurations fixed by docs/lidartree-arm-protocol.md.
# Pure helpers; sourced after sweep_lib.R and model_bench_lib.R. Driver:
# detect_lidartree_sweep.R. The package lives in its own library: run R with
# R_LIBS naming it (lt_require() checks the versions before a run).

LT_VERSION        <- "4.0.9"
LT_IMAGER_VERSION <- "1.0.8"

# One row per configuration, the primary first. `smooth_below` is the
# threshold passed to detect_lasr() for the configuration's raster (0: the
# pit-filled raster; 8: the baseline's smoothing rule); `res05` = TRUE gives a
# 0.5 m raster at every density instead of the benchmark's resolution.
LT_CONFIGS <- data.frame(
  arm          = c("lidartree", "lidartree_hmin5", "lidartree_smoothed", "lidartree_res05"),
  hmin         = c(2, 5, 2, 2),
  smooth_below = c(0, 0, 8, 0),
  res05        = c(FALSE, FALSE, FALSE, TRUE),
  stringsAsFactors = FALSE)
LT_PRIMARY <- "lidartree"
# The benchmark's resolution rule: 0.25 m at or above this many first
# returns/m2, 0.5 m below (detect_lidrplugins_sweep.R, compute_cost_cell.R).
LT_RES_GATE <- 8

## ---- the package --------------------------------------------------------------
# Stops unless `found` (named lidaRtRee, imager; NA = not installed) holds the
# versions the protocol fixes.
lt_check_versions <- function(found) {
  want <- c(lidaRtRee = LT_VERSION, imager = LT_IMAGER_VERSION)
  got <- vapply(names(want), function(p) {
    v <- found[[p]]
    if (is.null(v) || is.na(v)) NA_character_ else as.character(v)
  }, character(1))
  if (!identical(unname(got), unname(want)))
    stop(sprintf(paste("The lidaRtRee arm needs lidaRtRee %s and imager %s; found %s.",
                       "Install them in a separate library and name it in R_LIBS",
                       "(R_LIBS=<library> Rscript ...)."),
                 LT_VERSION, LT_IMAGER_VERSION,
                 paste(sprintf("%s %s", names(want), ifelse(is.na(got), "not installed", got)),
                       collapse = " and ")), call. = FALSE)
  invisible(got)
}

lt_installed_versions <- function()
  vapply(c(lidaRtRee = "lidaRtRee", imager = "imager"), function(p)
    tryCatch(as.character(utils::packageVersion(p)), error = function(e) NA_character_),
    character(1))

lt_require <- function() lt_check_versions(lt_installed_versions())

## ---- one call ---------------------------------------------------------------------
# tree_detection(chm, hmin = hmin) with every other argument at the package's
# default, after set.seed(seed) (Mersenne-Twister, the default generator): the
# package draws tie-breaking noise and segment labels from R's generator. The
# caller's generator state is restored on exit. Returns data.frame(x, y, z,
# dom_radius), z the package's h (0 rows when it finds nothing), with the
# package's warnings as attribute "warnings" (every warning raised, in order)
# and the seconds of the call as attribute "secs". Errors propagate.
lt_detect <- function(chm, hmin, seed) {
  if (!inherits(chm, "SpatRaster") || terra::nlyr(chm) != 1L)
    stop("lt_detect needs a one-layer SpatRaster", call. = FALSE)
  if (!is.numeric(hmin) || length(hmin) != 1L || !is.finite(hmin))
    stop("hmin must be one number", call. = FALSE)
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed))
    stop("seed must be one integer", call. = FALSE)
  old_kind <- RNGkind()
  old_seed <- get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    do.call(RNGkind, as.list(old_kind))
    if (is.null(old_seed)) {
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
        rm(".Random.seed", envir = .GlobalEnv)
    } else assign(".Random.seed", old_seed, envir = .GlobalEnv)
  }, add = TRUE)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  warns <- character()
  t0 <- proc.time()[["elapsed"]]
  tt <- withCallingHandlers(lidaRtRee::tree_detection(chm, hmin = hmin),
                            warning = function(w) {
                              warns <<- c(warns, conditionMessage(w))
                              invokeRestart("muffleWarning")
                            })
  secs <- proc.time()[["elapsed"]] - t0
  out <- if (is.null(tt) || !nrow(tt))
    data.frame(x = numeric(), y = numeric(), z = numeric(), dom_radius = numeric()) else
    data.frame(x = as.numeric(tt$x), y = as.numeric(tt$y), z = as.numeric(tt$h),
               dom_radius = as.numeric(tt$dom_radius))
  if (!all(is.finite(out$x) & is.finite(out$y) & is.finite(out$z)))
    stop("tree_detection returned a coordinate or height that is not finite", call. = FALSE)
  attr(out, "warnings") <- warns
  attr(out, "secs") <- secs
  out
}

## ---- the rasters of one cell -----------------------------------------------------------
# The benchmark's resolution for a cell of `frdens` first returns/m2 and, per
# configuration, the key of the raster it receives: "U" pit-filled at that
# resolution, "S" with the baseline's smoothing rule (U itself where the rule
# does not smooth, at or above its threshold), "R" pit-filled at 0.5 m (U
# itself where the resolution is already 0.5 m). `copied` is TRUE for a
# configuration other than the primary whose raster and hmin are the
# primary's: its tops are the primary's (lidartree_hmin5 shares the raster
# but not hmin, so it is never copied).
lt_cell_rasters <- function(frdens) {
  if (!is.numeric(frdens) || length(frdens) != 1L || !is.finite(frdens) || frdens < 0)
    stop("frdens must be one first-return density", call. = FALSE)
  res <- if (frdens >= LT_RES_GATE) 0.25 else 0.5
  key <- vapply(seq_len(nrow(LT_CONFIGS)), function(i) {
    cfg <- LT_CONFIGS[i, ]
    if (cfg$res05) { if (res == 0.5) "U" else "R" }
    else if (frdens < cfg$smooth_below) "S" else "U"
  }, character(1))
  names(key) <- LT_CONFIGS$arm
  p <- LT_CONFIGS$arm == LT_PRIMARY
  copied <- key == key[p] & LT_CONFIGS$hmin == LT_CONFIGS$hmin[p] & !p
  names(copied) <- LT_CONFIGS$arm
  list(res = res, raster = key, copied = copied)
}

# The share of a raster's cells without a value (before the package sets
# them to 0) and the smallest distance from the plot core box (centre cx, cy,
# half-width `half`) to the raster's extent, positive when the core lies inside.
lt_raster_stats <- function(chm, cx, cy, half) {
  e <- as.vector(terra::ext(chm))
  list(chm_na_share = mean(is.na(terra::values(chm, mat = FALSE))),
       edge_m = min(cx - half - e[["xmin"]], e[["xmax"]] - (cx + half),
                    cy - half - e[["ymin"]], e[["ymax"]] - (cy + half)))
}

## ---- one job directory, one seed salt and one package version --------------------------
# Stops before anything is overwritten when `result_file` holds rows made with
# another seed salt or another lidaRtRee or imager version, or rows that
# record none of them, and when it exists, is not empty and cannot be read or
# is not a results table (its header lacks seed_salt, lt_version or
# imager_version). An absent or 0-byte file, or a results table's header with
# no row, holds nothing.
LT_GUARD_COLS <- c("seed_salt", "lt_version", "imager_version")
lt_result_guard <- function(result_file, seed_salt) {
  if (!file.exists(result_file)) return(invisible(TRUE))
  info <- file.info(result_file)
  if (!isTRUE(info$isdir) && identical(as.numeric(info$size), 0)) return(invisible(TRUE))
  warns <- character()
  old <- tryCatch(withCallingHandlers(read.csv(result_file, colClasses = "character"),
                                      warning = function(w) {
                                        warns <<- c(warns, conditionMessage(w))
                                        invokeRestart("muffleWarning")
                                      }),
                  error = function(e) e)
  if (inherits(old, "error"))
    stop(sprintf("%s cannot be read (%s); move it aside or use another job directory",
                 result_file, paste(c(warns, conditionMessage(old)), collapse = "; ")),
         call. = FALSE)
  missing_cols <- setdiff(LT_GUARD_COLS, names(old))
  if (length(missing_cols))
    stop(sprintf(paste("%s is not a lidaRtRee results table (no column %s);",
                       "move it aside or use another job directory"),
                 result_file, paste(missing_cols, collapse = ", ")), call. = FALSE)
  if (!nrow(old)) return(invisible(TRUE))
  held <- function(col) unique(old[[col]])
  check <- list(seed_salt = list(held = held("seed_salt"), want = as.character(as.integer(seed_salt)),
                                 label = "SEED_SALT"),
                lt_version = list(held = held("lt_version"), want = LT_VERSION, label = "lidaRtRee"),
                imager_version = list(held = held("imager_version"), want = LT_IMAGER_VERSION,
                                      label = "imager"))
  for (k in names(check)) {
    h <- check[[k]]$held
    if (anyNA(h) || any(!nzchar(h)))
      stop(sprintf("%s holds rows that record no %s; use another job directory", result_file, k),
           call. = FALSE)
    if (!identical(h, check[[k]]$want))
      stop(sprintf("%s holds results made with %s %s, not %s; use another job directory",
                   result_file, check[[k]]$label, paste(h, collapse = " and "), check[[k]]$want),
           call. = FALSE)
  }
  invisible(TRUE)
}

# The runner's preflight of one job directory, before its detect stage deletes
# or links anything: the package versions (lt_require) and, for every site,
# the guard of the results file the driver would overwrite. Stops on the
# first problem, with the driver's own message.
lt_preflight <- function(job, sites, seed_salt) {
  lt_require()
  for (s in sites) lt_result_guard(file.path(job, "neon", s, "lidartree_results.csv"), seed_salt)
  invisible(TRUE)
}
