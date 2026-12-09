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

# Vertical datum check of the Evo ALS clouds, beyond the stage 1 protocol
# (docs/evo-native-sparse-protocol.md asks whether heights are ellipsoidal or
# orthometric; neither the files nor the releases say). It compares the ALS
# ground of two plots with the ground of later, georeferenced terrestrial
# clouds whose release states its heights in N2000, the Finnish orthometric
# system: plots 1036 and 1021 of the spring 2024 scans
# (https://doi.org/10.23729/c79e6546-756a-46a8-81a7-9520b8852056, CC BY 4.0),
# the two smallest files of that release. In southern Finland the geoid lies
# roughly 18 m above the GRS80 ellipsoid, so a median difference near 0 m
# would mean orthometric ALS heights and one near -18 m ellipsoidal ones; a
# difference that is the same on both plots points to the frames, one that
# differs to the registration of a single cloud.
#
# Each terrestrial file is fetched (no login) when absent, and checked against
# its pinned size and SHA-256 either way. Every 20th point is read; its ground
# points are those whose height above ground (the release's own attribute) is
# within 0.05 m of zero, inside the plot's 17.5 m footprint. The ALS clouds are
# read from the sealed stage 1 root, checked against its manifest: the sparse
# flight's ground is the TIN of its class 2 points at 0.5 m; the denser flight
# has no ground class, so its surface is the lowest return in each 1 m cell,
# which lies at or above the ground. Each difference is the terrestrial ground
# height minus the ALS surface. Nothing is written to the root.
#
# Writes <OUT>/datum_check.csv (plot, surface, median, q25, q75, n) and
# <OUT>/datum_check.json (the pinned files, the root's id, the SHA-256 of this
# script and evo_lib.R, package versions).
#
# Usage:
#   Rscript scripts/check_evo_datum.R [ROOT=<sealed root>] [TLS_DIR=<dir>] [OUT=<dir>]
# Defaults: ROOT = $CLAUDE_JOB_DIR/evo/frozen_v1,
#           TLS_DIR = $CLAUDE_JOB_DIR/external/evo/datum_check,
#           OUT = $CLAUDE_JOB_DIR/evo/datum_check (must not exist or be empty).
suppressMessages({ library(lidR); library(terra); library(data.table); library(jsonlite) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))   # frozen_sha256
source(.find("newfor_lib.R"))        # newfor_root_id, .newfor_check_sealed
source(.find("evo_lib.R"))           # evo_lowest_surface, evo_datum_offset, EVO_FOOTPRINT_R
DL <- new.env(); source(.find("download_external_evo.R"), local = DL)   # evo_fairdata_fetch

EVO_DATUM_DATASET <- "9e6fdb19-e580-424f-b097-99151794e9a3"
EVO_DATUM_FILES <- data.frame(
  plot = c("1036", "1021"),
  filename = c("1036_pointcloud_georef.laz", "1021_pointcloud_georef.laz"),
  bytes = c(284753948, 397912568),
  sha256 = c("ae0a4b3ed04f6c49ecfd31748f23f96bc8f0c45ddf8dc17770219f2dc320c083",
             "d313034e9db6990be3c51eb46e73f962f6d64f6fffc24c6b25eaa47819562205"),
  stringsAsFactors = FALSE)
EVO_DATUM_FILES$pathname <- paste0("/Evo_TLS_2024_treeanal_pointclouds/", EVO_DATUM_FILES$filename)
EVO_DATUM_GROUND_TOL <- 0.05   # m, |height above ground| of a terrestrial ground point
# The release's height above ground is the extra attribute "h", described as
# "above ground [cm]" and stored with a scale of 0.01, so lidR reads it in
# metres.
EVO_DATUM_EVERY      <- 20     # every n-th terrestrial point is read

# The extra attribute whose description or name says it is the height above
# ground; character(0) when there is none.
evo_hag_attribute <- function(header) {
  eb <- tryCatch(header@VLR[["Extra_Bytes"]][["Extra Bytes Description"]],
                 error = function(e) NULL)
  if (is.null(eb)) return(character())
  nm <- unname(vapply(eb, function(x) as.character(x$name), ""))
  ds <- unname(vapply(eb, function(x)
    if (is.null(x$description)) "" else as.character(x$description), ""))
  nm[grepl("above ground", ds, ignore.case = TRUE) |
       grepl("^(hag|height_above_ground)$", nm, ignore.case = TRUE)]
}

.datum_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("evo: arguments are KEY=VALUE", call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("ROOT", "TLS_DIR", "OUT")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("evo: unknown argument ", paste0(bad, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("evo: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("evo: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

# One pinned terrestrial file (a row of EVO_DATUM_FILES) under dir, fetched
# when absent; stops unless it has the pinned size and SHA-256.
.datum_file <- function(dir, row) {
  path <- file.path(dir, row$filename)
  if (!file.exists(path)) {
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
    part <- paste0(path, ".part")
    on.exit(unlink(part), add = TRUE)
    DL$evo_fairdata_fetch(data.frame(dataset = EVO_DATUM_DATASET, pathname = row$pathname), part)
    if (!file.rename(part, path)) stop("evo: cannot rename ", part, call. = FALSE)
  }
  if (file.size(path) != row$bytes || !identical(frozen_sha256(path), row$sha256))
    stop("evo: ", path, " differs from the pinned size or SHA-256", call. = FALSE)
  path
}

# The datum check of one plot: data.frame plot, surface, median, q25, q75, n,
# with the terrestrial points read and ground points kept as attributes.
.datum_plot <- function(root, path, p) {
  cell <- jsonlite::read_json(file.path(root, p, "cell.json"), simplifyVector = TRUE)
  cx <- cell$footprint$cx; cy <- cell$footprint$cy; R <- EVO_FOOTPRINT_R
  t <- suppressWarnings(lidR::readLAS(path, filter = sprintf("-keep_every_nth %d",
                                                              EVO_DATUM_EVERY)))
  hag <- evo_hag_attribute(t@header)
  if (length(hag) != 1L)
    stop("evo: the terrestrial cloud has no single height-above-ground attribute: ",
         paste(names(t@data), collapse = ", "), call. = FALSE)
  T <- t@data
  g <- abs(T[[hag]]) <= EVO_DATUM_GROUND_TOL & (T$X - cx)^2 + (T$Y - cy)^2 <= R^2
  cat(sprintf("evo: plot %s: %d terrestrial points read, %d ground points in the footprint\n",
              p, nrow(T), sum(g)))
  sp <- suppressWarnings(lidR::readLAS(file.path(root, p, "sparse.laz")))
  sg <- lidR::filter_poi(sp, Classification == 2L)
  s_surf <- lidR::rasterize_terrain(sg, res = 0.5, algorithm = lidR::tin())
  dn <- suppressWarnings(lidR::readLAS(file.path(root, p, "dense.laz")))
  d_surf <- evo_lowest_surface(dn, 1)
  rows <- list(
    c(plot = p, surface = "sparse flight, TIN of class 2 at 0.5 m",
      evo_datum_offset(T$X[g], T$Y[g], T$Z[g], s_surf)),
    c(plot = p, surface = "denser flight, lowest return per 1 m cell",
      evo_datum_offset(T$X[g], T$Y[g], T$Z[g], d_surf)))
  out <- do.call(rbind, lapply(rows, as.data.frame))
  attr(out, "points") <- c(read = nrow(T), ground = sum(g))
  out
}

run_main <- function() {
  A <- .datum_args()
  job <- .job_dir()
  root <- if (is.null(A[["ROOT"]])) file.path(job, "evo", "frozen_v1") else A[["ROOT"]]
  dir <- if (is.null(A[["TLS_DIR"]])) file.path(job, "external", "evo", "datum_check") else
    A[["TLS_DIR"]]
  out <- if (is.null(A[["OUT"]])) file.path(job, "evo", "datum_check") else A[["OUT"]]
  if (dir.exists(out) && length(list.files(out, all.files = TRUE, no.. = TRUE)))
    stop("evo: OUT already holds something: ", out, call. = FALSE)
  for (p in EVO_DATUM_FILES$plot)
    .newfor_check_sealed(root, file.path(p, c("dense.laz", "sparse.laz", "cell.json")))
  lidR::set_lidr_threads(1L)
  res <- list(); pts <- list()
  for (i in seq_len(nrow(EVO_DATUM_FILES))) {
    row <- EVO_DATUM_FILES[i, , drop = FALSE]
    r <- .datum_plot(root, .datum_file(dir, row), row$plot)
    res[[i]] <- r
    pts[[row$plot]] <- as.list(attr(r, "points"))
  }
  res <- do.call(rbind, res)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(res, file.path(out, "datum_check.csv"), row.names = FALSE)
  rec <- list(dataset = EVO_DATUM_DATASET, files = EVO_DATUM_FILES,
              every_nth = EVO_DATUM_EVERY, ground_tol = EVO_DATUM_GROUND_TOL,
              footprint_radius = EVO_FOOTPRINT_R, terrestrial_points = pts,
              root_id = newfor_root_id(root),
              code_sha256 = list(check_evo_datum.R = frozen_sha256(.find("check_evo_datum.R")),
                                 evo_lib.R = frozen_sha256(.find("evo_lib.R"))),
              versions = list(R = paste(R.version$major, R.version$minor, sep = "."),
                              lidR = as.character(utils::packageVersion("lidR")),
                              terra = as.character(utils::packageVersion("terra"))))
  jsonlite::write_json(rec, file.path(out, "datum_check.json"), auto_unbox = TRUE,
                       pretty = TRUE, digits = NA)
  print(res, row.names = FALSE, digits = 4)
  invisible(res)
}

if (sys.nframe() == 0L) run_main()
