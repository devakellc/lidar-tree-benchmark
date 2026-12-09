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

# Stage 1 of the Evo native sparse study (docs/evo-native-sparse-protocol.md,
# sections Crosswalk, Checks on the clouds, Common plots and densities,
# Thinning design, Reference admission and Stage 1 reading). Score-blind: no
# detector runs and no tree is matched or scored.
#
# Every pinned file is verified first (size and SHA-256). The terrestrial
# clouds are read for their headers only. Every ALS cloud that verifies is
# read whole on one lidR thread, its classes 7 and 18 and withheld points are
# dropped, and it is put in the canonical point order and snapping of the NEON
# frozen clips; its checks, footprint and flight date come from that cloud. A
# file that fails verification is not read and is named in freeze.json. The
# crosswalk joins the releases by plot number and by geometry; a common plot
# is joined both ways and its 17.5 m footprint lies inside both flights'
# convex hulls. On each common plot both flights' densities are measured, the
# vertical offset between them is estimated, and the denser cloud is thinned
# with its plot's seed to the sparse cloud's all-return density (evo_lib.R
# holds every rule).
#
# The root OUT (new; must not exist or be empty):
#   <plot>/dense.laz, sparse.laz   the canonical released clouds, classes 7 and
#                                  18 and withheld points dropped
#   <plot>/thinned.laz             the denser cloud thinned to the target
#                                  (absent when the plot is "upsampled")
#   <plot>/cell.json               the plot's footprint, densities, target,
#                                  seed, dates, offset and raw SHA-256
#   crosswalk.csv                  one row per plot number in any release,
#                                  with each flight's share of points on its
#                                  date and the sparse cloud's dates
#   checks.csv                     one row per ALS cloud read
#   tls_headers.csv                one row per terrestrial cloud that verifies
#   density.csv                    one row per common plot; beyond the
#                                  protocol, recorded only, the sparse
#                                  densities of each of its two dates
#   reference_admission.csv        one row per plot and reference source
#   freeze.json                    the run record: the releases; SHA-256 of
#                                  FILES, SOURCES, PROTOCOL and of every R file
#                                  the freeze sources (.FREEZE_CODE); package
#                                  versions; every EVO_* constant; files not
#                                  read; reference tables; the reading
#   freeze_manifest.csv            written last by newfor_seal(): every other
#                                  file's size and SHA-256; it seals the root
# The root's identity is the SHA-256 of freeze_manifest.csv. freeze.json holds
# no time and no path. The start time and duration are printed only.
#
# Usage:
#   Rscript scripts/freeze_evo.R [RAW=<dir>] [OUT=<root>] [FILES=<json>]
#       [SOURCES=<json>] [PROTOCOL=<md>]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/evo/raw,
#           OUT = $CLAUDE_JOB_DIR/evo/frozen_v1,
#           FILES = docs/evo-release-files.json,
#           SOURCES = docs/evo-reference-sources.json,
#           PROTOCOL = docs/evo-native-sparse-protocol.md (of the repository).
suppressMessages({ library(lidR); library(sf); library(terra); library(data.table)
                   library(jsonlite) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))   # frozen_canonical, frozen_sha256, seed_for, FROZEN_POINT_ORDER
source(.find("newfor_lib.R"))        # newfor_seal, newfor_root_id, newfor_code_sha256
source(.find("evo_lib.R"))           # evo_* (every rule of the stage)

.FREEZE_KEYS <- c("RAW", "OUT", "FILES", "SOURCES", "PROTOCOL")
# The R files the freeze runs, by base name, in the order it first sources
# them (depth first): this script; bootstrap.R and the repo_paths.R it
# sources; model_bench_lib.R and the neon_spatial_lib.R,
# neon_reference_support_lib.R and site_extension_lib.R it sources;
# newfor_lib.R; evo_lib.R. freeze.json's code_sha256 holds the SHA-256 of each.
.FREEZE_CODE <- c("freeze_evo.R", "bootstrap.R", "repo_paths.R", "model_bench_lib.R",
                  "neon_spatial_lib.R", "neon_reference_support_lib.R", "site_extension_lib.R",
                  "newfor_lib.R", "evo_lib.R")

# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=". An argument without "=", or an unknown, repeated or empty key,
# stops instead of being ignored.
.freeze_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("evo: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), .FREEZE_KEYS)
  if (length(bad)) stop("evo: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(.FREEZE_KEYS, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("evo: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("evo: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

# A file of the repository (docs/...): under .ROOT, else relative to the
# working directory or two levels up.
.freeze_repo_file <- function(rel) {
  hit <- Find(file.exists, c(file.path(.ROOT, rel), rel, file.path("..", "..", rel)))
  if (is.null(hit)) file.path(.ROOT, rel) else hit
}

# The run's inputs from the parsed arguments, defaults filled in.
.freeze_inputs <- function(A) {
  arg <- function(k, default) if (is.null(A[[k]])) default() else A[[k]]
  list(raw = arg("RAW", function() file.path(.job_dir(), "external", "evo", "raw")),
       out = arg("OUT", function() file.path(.job_dir(), "evo", "frozen_v1")),
       files = arg("FILES", function() .freeze_repo_file("docs/evo-release-files.json")),
       sources = arg("SOURCES", function() .freeze_repo_file("docs/evo-reference-sources.json")),
       protocol = arg("PROTOCOL",
                      function() .freeze_repo_file("docs/evo-native-sparse-protocol.md")))
}

# Every EVO_* constant of the library, by name in C-locale order.
.freeze_constants <- function() {
  env <- environment(evo_thin)
  nm <- sort(ls(env, pattern = "^EVO_"), method = "radix")
  Filter(Negate(is.function), mget(nm, envir = env))
}

# One terrestrial header: plot, version, point format, points, X/Y box, EPSG.
.freeze_tls_header <- function(path, plot) {
  h <- lidR::readLASheader(path)
  P <- h@PHB
  crs <- tryCatch(sf::st_crs(h), error = function(e) sf::NA_crs_)
  n <- P[["Number of point records"]]
  if (is.null(n) || !is.finite(n) || n == 0) n <- P[["Number of point records (LAS 1.4)"]]
  gk <- evo_geokeys(h)
  data.frame(plot = plot,
             las_version = sprintf("%s.%s", P[["Version Major"]], P[["Version Minor"]]),
             point_format = as.integer(P[["Point Data Format ID"]]), n_points = as.numeric(n),
             xmin = P[["Min X"]], xmax = P[["Max X"]], ymin = P[["Min Y"]], ymax = P[["Max Y"]],
             zmin = P[["Min Z"]], zmax = P[["Max Z"]],
             epsg = if (is.na(crs)) NA_integer_ else as.integer(crs$epsg),
             crs_name = if (is.na(crs)) NA_character_ else crs$Name,
             gps_adjusted = evo_gps_adjusted(h),
             geokey_projected_cs = gk$projected_cs, geokey_projection = gk$projection,
             geokey_vertical = gk$vertical, geokey_citation = gk$citation,
             stringsAsFactors = FALSE)
}

# One ALS cloud: read, drop, canonical; its checks, footprint and date.
.freeze_read_als <- function(path, release, plot) {
  warns <- character()
  las <- withCallingHandlers(lidR::readLAS(path), warning = function(w) {
    warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning")
  })
  if (lidR::is.empty(las)) stop("evo: ", basename(path), " holds no points", call. = FALSE)
  d <- evo_drop(las)
  las <- d$las
  frozen_canonical(las)
  las <- lidR::las_update(las)
  chk <- evo_cloud_checks(las, d$dropped)
  fp <- evo_footprint(las@data$X, las@data$Y)
  dt <- evo_cloud_date(las@data$gpstime, chk$gps_adjusted, EVO_STATED_DATES[[release]])
  chk <- cbind(data.frame(plot = plot, release = release, stringsAsFactors = FALSE), chk,
               data.frame(cx = fp$cx, cy = fp$cy, radius = fp$radius, hull_area = fp$hull_area,
                          date = dt$date, date_share = dt$share, other_date_share = dt$other_share,
                          unresolved_date_share = dt$unresolved_share, dates = dt$dates,
                          read_warnings = paste(unique(warns), collapse = " | "),
                          stringsAsFactors = FALSE))
  list(las = las, checks = chk, footprint = fp)
}

# Writes a cloud and checks that it reads back unchanged (lidR's warnings
# about invalid return numbers were recorded when the raw cloud was read).
.freeze_write <- function(las, path) {
  lidR::writeLAS(las, path)
  back <- suppressWarnings(lidR::readLAS(path))
  for (k in intersect(c("X", "Y", "Z", "gpstime", "ReturnNumber", "NumberOfReturns",
                        "Classification"), names(las@data)))
    if (!identical(back@data[[k]], las@data[[k]]))
      stop("evo: ", k, " of ", path, " does not read back unchanged", call. = FALSE)
  invisible(path)
}

# Tree tables of the sources, where one was obtained in the shape the
# admission reads (plot, dbh_cm, live, inside); others are noted. A table that
# differs from its pinned SHA-256 stops the freeze (added after the review).
.freeze_tree_tables <- function(sources, job) {
  trees <- list(); notes <- list()
  for (i in which(!is.na(sources$table))) {
    p <- file.path(job, sources$table[i])
    id <- sources$id[i]
    if (!file.exists(p)) { notes[[id]] <- "table not found under the job directory"; next }
    if (!identical(frozen_sha256(p), sources$table_sha256[i]))
      stop("evo: the table of source ", id, " differs from its pinned SHA-256: ", p,
           call. = FALSE)
    tb <- tryCatch(utils::read.csv(p, sep = if (grepl(";", readLines(p, n = 1L))) ";" else ",",
                                   stringsAsFactors = FALSE, colClasses = "character"),
                   error = function(e) NULL)
    need <- c("plot", "dbh_cm", "live", "inside")
    if (is.null(tb) || !all(need %in% names(tb))) {
      notes[[id]] <- sprintf("table %s (sha256 %s) has columns %s; it holds no %s", basename(p),
                             frozen_sha256(p), paste(names(tb), collapse = ", "),
                             paste(setdiff(need, names(tb)), collapse = ", "))
      next
    }
    trees[[id]] <- data.frame(plot = tb$plot, dbh_cm = as.numeric(tb$dbh_cm),
                              live = as.logical(tb$live), inside = as.logical(tb$inside))
    notes[[id]] <- sprintf("table %s (sha256 %s) read", basename(p), frozen_sha256(p))
  }
  list(trees = trees, notes = notes)
}

# Freezes stage 1 into the new root `out` and seals it (see the header).
# Returns list(cross, checks, density, admission, reading, root_id) invisibly.
evo_freeze <- function(raw, out, files, sources, protocol, job = .job_dir()) {
  for (p in c(files, sources, protocol))
    if (!file.exists(p)) stop("evo: input not found: ", p, call. = FALSE)
  if (!dir.exists(raw)) stop("evo: no raw releases at ", raw, call. = FALSE)
  if (file.exists(out) && (!dir.exists(out) ||
                           length(list.files(out, all.files = TRUE, no.. = TRUE))))
    stop("evo: OUT already holds something; a new freeze goes to a new root: ", out,
         call. = FALSE)
  code <- newfor_code_sha256(.FREEZE_CODE, .find)   # a missing file stops before any write
  pinned <- evo_release_files(files)
  src <- evo_reference_sources(sources)
  tt <- .freeze_tree_tables(src, job)                # a changed table stops before any write
  threads <- lidR::get_lidr_threads()
  lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(threads), add = TRUE)
  t0 <- Sys.time()
  cat(sprintf("evo: stage 1 freeze started %s\n  raw  %s\n  root %s\n",
              format(t0, "%Y-%m-%d %H:%M:%S %Z"), raw, out))

  v <- evo_verify_raw(raw, pinned)
  ok <- v$present & v$bytes_ok & v$sha256_ok
  cat(sprintf("evo: %d of %d pinned files verify (size, SHA-256)\n", sum(ok), length(ok)))
  not_read <- pinned[!ok, c("release", "plot", "filename"), drop = FALSE]

  # terrestrial headers
  ti <- which(ok & pinned$release == "tls")
  tls <- do.call(rbind, lapply(ti, function(i)
    .freeze_tls_header(evo_raw_path(raw, "tls", pinned$filename[i]), pinned$plot[i])))
  if (is.null(tls)) tls <- data.frame(plot = character(), xmin = numeric(), xmax = numeric(),
                                      ymin = numeric(), ymax = numeric())

  # ALS clouds
  clouds <- list(dense = list(), sparse = list())
  checks <- list()
  for (i in which(ok & pinned$release %in% c("dense", "sparse"))) {
    r <- .freeze_read_als(evo_raw_path(raw, pinned$release[i], pinned$filename[i]),
                          pinned$release[i], pinned$plot[i])
    clouds[[pinned$release[i]]][[pinned$plot[i]]] <- r
    checks[[length(checks) + 1L]] <- r$checks
  }
  checks <- do.call(rbind, checks)
  fp_of <- function(rel) {
    cl <- clouds[[rel]]
    data.frame(plot = names(cl), cx = vapply(cl, function(x) x$footprint$cx, 0),
               cy = vapply(cl, function(x) x$footprint$cy, 0),
               radius = vapply(cl, function(x) x$footprint$radius, 0), stringsAsFactors = FALSE)
  }
  fpd <- fp_of("dense"); fps <- fp_of("sparse")
  tj <- if (nrow(tls)) evo_tls_join(tls, fpd) else NULL
  dates <- data.frame(plot = unique(c(fpd$plot, fps$plot)), stringsAsFactors = FALSE)
  pick <- function(rel)
    checks$date[match(paste(rel, dates$plot), paste(checks$release, checks$plot))]
  dates$dense_date <- pick("dense"); dates$sparse_date <- pick("sparse")
  cross <- evo_crosswalk(pinned[, c("release", "plot")], fpd, fps, tj, dates)
  cross$tls_frame_ok <- if (is.null(tj)) NA else attr(tj, "frame_ok")
  share <- function(rel, k) checks[[k]][match(paste(rel, cross$plot),
                                              paste(checks$release, checks$plot))]
  cross$dense_date_share <- share("dense", "date_share")
  cross$sparse_date_share <- share("sparse", "date_share")
  cross$sparse_dates <- share("sparse", "dates")

  # common plots: joined both ways, footprint inside both hulls
  R <- EVO_FOOTPRINT_R
  covered <- function(rel, p) {
    x <- clouds[[rel]][[p]]
    if (is.null(x)) return(FALSE)
    evo_disc_in_hull(x$footprint$hull, cross$dense_cx[cross$plot == p],
                     cross$dense_cy[cross$plot == p], R)
  }
  cross$dense_covers <- vapply(cross$plot, function(p) covered("dense", p), logical(1))
  cross$sparse_covers <- vapply(cross$plot, function(p) covered("sparse", p), logical(1))
  cross$common <- cross$in_dense & cross$in_sparse & cross$geom_joined &
    cross$sparse_geom_plot %in% cross$plot & cross$sparse_geom_plot == cross$plot &
    cross$dense_covers & cross$sparse_covers
  cross$common <- cross$common %in% TRUE

  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  dens <- list()
  for (p in cross$plot[cross$common]) {
    cx <- cross$dense_cx[cross$plot == p]; cy <- cross$dense_cy[cross$plot == p]
    dl <- clouds$dense[[p]]$las; sl <- clouds$sparse[[p]]$las
    dd <- evo_density(dl@data$X, dl@data$Y, dl@data$ReturnNumber == 1L, cx, cy, R)
    sd <- evo_density(sl@data$X, sl@data$Y, sl@data$ReturnNumber == 1L, cx, cy, R)
    # beyond the protocol, recorded only: the sparse densities of each stated date
    sdate <- evo_gps_dates(sl@data$gpstime, evo_gps_adjusted(sl@header), EVO_STATED_DATES$sparse)
    by_date <- unlist(lapply(EVO_STATED_DATES$sparse, function(dd) {
      k <- sdate %in% dd
      x <- evo_density(sl@data$X[k], sl@data$Y[k], sl@data$ReturnNumber[k] == 1L, cx, cy, R)
      tag <- gsub("-", "", substr(dd, 6, 10))
      stats::setNames(c(x$pdens, x$frdens), paste0(c("sparse_pdens_", "sparse_frdens_"), tag))
    }))
    off <- evo_ground_offset(dl, sl, cx, cy, R)
    seed <- evo_seed(p)
    target <- sd$pdens
    status <- if (target >= dd$pdens) "upsampled" else "ok"
    th <- NULL; td <- list(n = NA_integer_, n_first = NA_integer_, pdens = NA_real_,
                           frdens = NA_real_)
    if (status == "ok") {
      th <- evo_thin(dl, target, seed)
      td <- evo_density(th@data$X, th@data$Y, th@data$ReturnNumber == 1L, cx, cy, R)
    }
    dir <- file.path(out, p)
    dir.create(dir)
    .freeze_write(dl, file.path(dir, "dense.laz"))
    .freeze_write(sl, file.path(dir, "sparse.laz"))
    if (!is.null(th)) .freeze_write(th, file.path(dir, "thinned.laz"))
    row <- data.frame(plot = p, cx = cx, cy = cy, radius = R, area = dd$area,
                      dense_n = dd$n, dense_n_first = dd$n_first, dense_pdens = dd$pdens,
                      dense_frdens = dd$frdens, sparse_n = sd$n, sparse_n_first = sd$n_first,
                      sparse_pdens = sd$pdens, sparse_frdens = sd$frdens,
                      target = target, seed = seed, status = status,
                      thinned_n = td$n, thinned_n_first = td$n_first, thinned_pdens = td$pdens,
                      thinned_frdens = td$frdens,
                      thinned_points_clip = if (is.null(th)) NA_integer_ else lidR::npoints(th),
                      ground_offset = off$offset, n_offset = off$n,
                      as.list(by_date),
                      dense_date = cross$dense_date[cross$plot == p],
                      sparse_date = cross$sparse_date[cross$plot == p],
                      september = cross$september[cross$plot == p],
                      sparse_date_share = cross$sparse_date_share[cross$plot == p],
                      stringsAsFactors = FALSE)
    dens[[p]] <- row
    raw_sha <- pinned$sha256[pinned$plot == p & pinned$release %in% c("dense", "sparse")]
    names(raw_sha) <- pinned$filename[pinned$plot == p & pinned$release %in% c("dense", "sparse")]
    cell <- list(plot = p, footprint = list(cx = cx, cy = cy, radius = R, area = dd$area),
                 density = as.list(row[, setdiff(names(row), c("plot", "cx", "cy", "radius",
                                                               "area"))]),
                 n_points = list(dense = lidR::npoints(dl), sparse = lidR::npoints(sl),
                                 thinned = if (is.null(th)) NA_integer_ else lidR::npoints(th)),
                 raw_sha256 = as.list(raw_sha), lidr_threads = 1L,
                 point_order = FROZEN_POINT_ORDER, thinning = list(
                   method = paste("lidR::decimate_points(las,",
                                  "lidR::homogenize(density = target, res = 5))"),
                   seed_key = paste(EVO_SITE, p, EVO_SEED_RUNG, sep = "|")))
    jsonlite::write_json(cell, file.path(dir, "cell.json"), auto_unbox = TRUE, pretty = TRUE,
                         digits = NA, na = "null")
  }
  dens <- if (length(dens)) do.call(rbind, unname(dens)) else data.frame()

  # reference admission and the reading
  adm <- evo_reference_admission(cross$plot, src, tt$trees)
  per_plot <- tapply(adm$admissible, adm$plot, any)
  cross$reference_admissible <- cross$plot %in% names(per_plot)[per_plot %in% TRUE]
  reading <- evo_reading(cross, adm)

  rownames(cross) <- NULL; rownames(checks) <- NULL; rownames(dens) <- NULL
  rownames(adm) <- NULL; rownames(tls) <- NULL
  utils::write.csv(cross, file.path(out, "crosswalk.csv"), row.names = FALSE)
  utils::write.csv(checks, file.path(out, "checks.csv"), row.names = FALSE)
  utils::write.csv(tls, file.path(out, "tls_headers.csv"), row.names = FALSE)
  utils::write.csv(dens, file.path(out, "density.csv"), row.names = FALSE)
  utils::write.csv(adm, file.path(out, "reference_admission.csv"), row.names = FALSE)

  rel <- attr(pinned, "releases")
  ext <- sf::sf_extSoftVersion()
  record <- list(
    releases = lapply(seq_len(nrow(rel)), function(i) as.list(rel[i, c("release", "dataset", "doi",
                                                                      "version")])),
    files_sha256 = frozen_sha256(files), sources_sha256 = frozen_sha256(sources),
    protocol_sha256 = frozen_sha256(protocol), code_sha256 = as.list(code),
    versions = list(R = paste(R.version$major, R.version$minor, sep = "."),
                    lidR = as.character(utils::packageVersion("lidR")),
                    rlas = as.character(utils::packageVersion("rlas")),
                    terra = as.character(utils::packageVersion("terra")),
                    sf = as.character(utils::packageVersion("sf")),
                    GEOS = ext[["GEOS"]], GDAL = ext[["GDAL"]], PROJ = ext[["proj.4"]]),
    lidr_threads = 1L, constants = .freeze_constants(),
    files_not_read = lapply(seq_len(nrow(not_read)), function(i) as.list(not_read[i, ])),
    reference_tables = tt$notes,
    plots_common = I(cross$plot[cross$common]),
    reading = reading)
  jsonlite::write_json(record, file.path(out, "freeze.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA, na = "null")
  newfor_seal(out)
  root_id <- newfor_root_id(out)

  cat(sprintf(paste0("\nevo: %d plot numbers; dense %d, sparse %d, terrestrial %d; ",
                     "geometry joins %d; identifier and geometry agree on %d; common %d\n"),
              nrow(cross), sum(cross$in_dense), sum(cross$in_sparse), sum(cross$in_tls),
              sum(cross$geom_joined), sum(cross$id_geometry_agree), sum(cross$common)))
  cat("evo: flight dates (dense x sparse) of the common plots\n")
  cm <- cross[cross$common, , drop = FALSE]
  print(table(dense = cm$dense_date, sparse = cm$sparse_date, useNA = "ifany"))
  if (nrow(dens)) {
    q <- function(x) if (all(is.na(x))) "not computed" else
      sprintf("%.2f [%.2f, %.2f]", stats::median(x, na.rm = TRUE), min(x, na.rm = TRUE),
              max(x, na.rm = TRUE))
    cat(sprintf(paste0("evo: densities on the footprints, median [range], per m2:\n",
                       "  dense   all %s  first %s\n  sparse  all %s  first %s\n",
                       "  thinned all %s  first %s\n  ground offset (sparse minus dense, m) %s\n"),
                q(dens$dense_pdens), q(dens$dense_frdens), q(dens$sparse_pdens),
                q(dens$sparse_frdens), q(dens$thinned_pdens), q(dens$thinned_frdens),
                q(dens$ground_offset)))
  }
  cat(sprintf(paste0("evo: reading: %d common plots, %d with an admissible reference, ",
                     "%d in the September subset; stage 2 possible: %s (%s)\n"),
              reading$n_common, reading$n_common_admissible, reading$n_september,
              reading$stage2_possible, reading$outcome))
  cat(sprintf("evo: root %s sealed, id %s; %.1f min\n", out, root_id,
              as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  invisible(list(cross = cross, checks = checks, density = dens, admission = adm,
                 reading = reading, root_id = root_id))
}

run_main <- function() {
  x <- .freeze_inputs(.freeze_args())
  evo_freeze(normalizePath(x$raw, mustWork = FALSE), normalizePath(x$out, mustWork = FALSE),
             x$files, x$sources, x$protocol)
}

if (sys.nframe() == 0L) run_main()
