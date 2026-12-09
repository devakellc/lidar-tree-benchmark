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

# Host side of the MA-TreeSeg pilot (docs/ma-treeseg-pilot-protocol.md with its
# Amendment 1; results/ma-treeseg-pilot-results.md). The routine itself runs in
# the container (gpu/ma-treeseg-sm120/run_container.sh); this script prepares
# its inputs and scores what it returns.
#
#   STAGE=prepare  For SOAP_031 and WREF_002, native and the 2 points/m2 rung,
#                  reads each cell through frozen_clip() (which checks every
#                  file against the sealed root's manifest) in two input
#                  conventions: primary, the clip of heights above ground with
#                  z as it is; secondary, the clip with ground with z minus its
#                  lowest z. Writes <OUT>/cells/<cell>/points.csv (source_index,
#                  X, Y, Z in file order), cell.json (origin, geometry, digests)
#                  and input.npz (the input adapter, ma_treeseg_adapters.py).
#   STAGE=standin  A dry run only: writes a stand-in output for every cell with
#                  the adapter's stand-in (no model), and marks OUT as a dry run.
#   STAGE=score    For every cell: the output adapter (refusals included), the
#                  labels joined back to the source points by source_index,
#                  detections (highest point of each instance; for the
#                  secondary cells det_to_agl() against the clip's terrain
#                  raster), score_plot() within 4 m, and the trunk candidates
#                  in the plot core. Writes <OUT>/score-<UTC>/ with the cell
#                  table, the comparison beside the stored SegmentAnyTree and
#                  ForestFormer3D counts (their files' SHA-256 checked), the
#                  four criteria on the primary cells and the decision
#                  sentence. A dry run's outputs are refused unless DRYRUN=1,
#                  and DRYRUN=1 refuses a real run's.
#
# Usage:
#   Rscript scripts/ma_treeseg_pilot.R STAGE=prepare [SRC=<job dir>] [OUT=<dir>]
#   Rscript scripts/ma_treeseg_pilot.R STAGE=standin [OUT=<dir>]
#   Rscript scripts/ma_treeseg_pilot.R STAGE=score [SRC=<job dir>] [OUT=<dir>] [DRYRUN=1]
#       [RELEASE=<unpacked release>] [SAM=<folder of sam_vit_h_4b8939.pth>]
# SRC is read only: a job directory whose neon/<SITE>/ holds
# ground_truth_stems.csv, plot_centroids.csv and the two arms' results files,
# and whose neon/frozen_2021 is the sealed root (default $CLAUDE_JOB_DIR).
# OUT defaults to $CLAUDE_JOB_DIR/ma_treeseg_pilot/run. RELEASE and SAM default
# to the pilot's inventory and fetch folders under $CLAUDE_JOB_DIR/ma_treeseg_pilot;
# a real scoring hashes both checkpoints and checks every code copy against the
# release's listing on the host. Peak GPU memory is in decimal gigabytes.
suppressMessages({ library(data.table); library(jsonlite) })

MTP_KEYS <- c("STAGE", "SRC", "OUT", "DRYRUN", "FROZEN_ROOT", "RELEASE", "SAM")
mtp_args <- function(argv) {
  A <- list()
  for (a in argv) {
    if (!grepl("=", a, fixed = TRUE)) stop("arguments are KEY=VALUE: ", a, call. = FALSE)
    k <- sub("=.*$", "", a); v <- sub("^[^=]*=", "", a)
    if (!k %in% MTP_KEYS) stop("unknown argument ", k, "=", call. = FALSE)
    if (!is.null(A[[k]])) stop(k, "= given twice", call. = FALSE)
    if (!nzchar(v)) stop(k, "= needs a value", call. = FALSE)
    A[[k]] <- v
  }
  if (is.null(A[["STAGE"]]) || !A[["STAGE"]] %in% c("prepare", "standin", "score"))
    stop("STAGE= is prepare, standin or score", call. = FALSE)
  if (!is.null(A[["DRYRUN"]]) && !A[["DRYRUN"]] %in% c("0", "1"))
    stop("DRYRUN= is 1 or 0", call. = FALSE)
  A
}

## ---- what the protocol fixed (read on 7 December 2026) -------------------------------------
MTP_PLOTS <- data.frame(site = c("SOAP", "WREF"), plot = c("SOAP_031", "WREF_002"),
                        n_ref = c(34L, 69L), stringsAsFactors = FALSE)
MTP_STORED <- data.frame(
  plot = rep(c("SOAP_031", "WREF_002"), each = 2), rung = rep(c("native", "2"), 2),
  segmentanytree = c(26L, 7L, 6L, 5L), forestformer3d = c(22L, 20L, 16L, 11L),
  stringsAsFactors = FALSE)
MTP_THRESHOLDS <- data.frame(plot = c("SOAP_031", "WREF_002"), trunk = c(4L, 7L),
                             native = c(13L, 8L), rung2 = c(10L, 6L),
                             stringsAsFactors = FALSE)
MTP_RESULTS_SHA <- c(
  "SOAP/segmentanytree_results.csv" = "ed088de7059833ad8bc3ee02a44f0da9b75279288069cc79119044047592b3ca",
  "SOAP/forestformer3d_results.csv" = "7b7ed375938b9db9a3de75c97000ad6268af241fa875d061a6050a914d3334a8",
  "WREF/segmentanytree_results.csv" = "d34fc2be91cb85f2e40e1884458ceb9844fe6b31eb7af359ab139b5612208b7d",
  "WREF/forestformer3d_results.csv" = "181d149799cf90f44ac92011acea33e56e23645d2d6179bf34682db5a3d47a5e")
MTP_TOL <- 4.0

mtp_cells <- function() {
  g <- expand.grid(convention = c("primary", "secondary"), rung = c("native", "2"),
                   plot = MTP_PLOTS$plot, stringsAsFactors = FALSE)
  g$site <- MTP_PLOTS$site[match(g$plot, MTP_PLOTS$plot)]
  g$cell <- paste(g$plot, g$rung, g$convention, sep = "_")
  g$clip <- ifelse(g$convention == "primary", "normalized", "rawground")
  g[, c("cell", "site", "plot", "rung", "convention", "clip")]
}

# The bars of criteria 2 to 4, from the reference count and the stored counts.
mtp_thresholds <- function(n_ref, sat_native, ff3d_native, ff3d_2)
  c(trunk = as.integer(ceiling(n_ref / 10)),
    native = as.integer(max(1, ceiling(max(sat_native, ff3d_native) / 2))),
    rung2 = as.integer(max(1, ceiling(ff3d_2 / 2))))

# Origin of a cell's local frame: the clip's lower-left corner; z 0 for the
# primary convention (heights above ground as they are), the clip's lowest z
# for the secondary one.
mtp_origin <- function(convention, cx, cy, core_half, buffer, z)
  c(x = cx - core_half - buffer, y = cy - core_half - buffer,
    z = if (identical(convention, "primary")) 0 else min(z))

mtp_points <- function(X, Y, Z)
  data.frame(source_index = seq_along(X) - 1L, X = X, Y = Y, Z = Z)

# Labels come back as source_index,instance (instance NA = background); every
# source point must be labelled exactly once, in any order.
mtp_join_labels <- function(pts, labels) {
  if (anyDuplicated(labels$source_index)) stop("a source point is labelled twice")
  if (nrow(labels) != nrow(pts) || !setequal(labels$source_index, pts$source_index))
    stop("labels do not cover the source points exactly")
  pts$instance <- labels$instance[match(pts$source_index, labels$source_index)]
  pts
}

# Base points are numbered 1..K as the routine numbers them; a trunk candidate
# is one whose id labels at least one point and that lies in the plot core.
mtp_trunk_candidates <- function(base, origin, instances, cx, cy, core_half) {
  if (is.null(base) || !nrow(base)) return(c(base_points = 0L, with_points = 0L, in_core = 0L))
  x <- base$x + origin[["x"]]; y <- base$y + origin[["y"]]
  has <- base$id %in% unique(instances[!is.na(instances)])
  core <- abs(x - cx) <= core_half & abs(y - cy) <= core_half
  c(base_points = nrow(base), with_points = sum(has), in_core = sum(has & core))
}

# The four criteria on the primary cells. `rows` holds one row per primary cell
# (plot, rung, status, path, TP, trunk_in_core); `thr` one row per plot. Each
# criterion is met, not met, or not assessable (a cell it needs did not run and
# no other cell already fails it). The go needs all four met.
mtp_criteria <- function(rows, thr) {
  rows <- rows[order(rows$plot, rows$rung != "native"), , drop = FALSE]
  need <- expand.grid(rung = c("native", "2"), plot = thr$plot, stringsAsFactors = FALSE)
  if (nrow(rows) != 4L || !setequal(paste(rows$plot, rows$rung), paste(need$plot, need$rung)))
    stop("the criteria need exactly the four primary cells")
  mtp_assert_scorable(rows)
  ok_run <- rows$status == "ok"
  cell_value <- function(p, r, k) rows[[k]][rows$plot == p & rows$rung == r]
  bar <- function(p, k) thr[[k]][thr$plot == p]
  rung_label <- function(r) ifelse(r == "native", "native", paste(r, "points/m2"))
  crit <- list(
    list(n = 1L, what = "the routine runs on all four cells",
         status = if (all(ok_run)) "met" else "not met",
         detail = if (all(ok_run)) "all four ran" else
           paste0("it ended with an error on ",
                  paste(rows$plot[!ok_run], rung_label(rows$rung[!ok_run]),
                        collapse = " and "))))
  add <- function(n, what, rung, col, barcol) {
    vals <- vapply(thr$plot, function(p) {
      v <- cell_value(p, rung, col)
      if (cell_value(p, rung, "status") != "ok" || is.na(v)) NA_integer_ else as.integer(v)
    }, integer(1))
    bars <- vapply(thr$plot, function(p) bar(p, barcol), integer(1))
    status <- if (any(!is.na(vals) & vals < bars)) "not met" else
      if (anyNA(vals)) "not assessable" else "met"
    list(n = n, what = what, status = status,
         detail = paste0(thr$plot, " ",
                         ifelse(is.na(vals), "has no value (the routine did not run)",
                                paste0(vals, " (at least ", bars, ")")),
                         collapse = ", "),
         values = vals, bars = bars)
  }
  crit[[2]] <- add(2L, "trunk candidates in the plot core at native density", "native",
                   "trunk_in_core", "trunk")
  crit[[3]] <- add(3L, "matched stems at native density", "native", "TP", "native")
  crit[[4]] <- add(4L, "matched stems at the 2 points/m2 rung", "2", "TP", "rung2")
  fell_back <- rows$status == "ok" & rows$path == "hdbscan_fallback"
  list(criteria = crit, go = all(vapply(crit, `[[`, character(1), "status") == "met"),
       fallback_cells = paste(rows$plot[fell_back], rows$rung[fell_back]))
}

# Only a completed run ("ok") or a recorded error of the routine ("error") can
# be scored; a cell that was not run, or that the runner refused before calling
# the routine, stops the scoring instead of counting against criterion 1.
mtp_assert_scorable <- function(rows) {
  bad <- !rows$status %in% c("ok", "error")
  if (any(bad)) {
    who <- if (!is.null(rows$cell)) rows$cell else paste(rows$plot, rows$rung)
    stop("scoring refused: ", paste0(who[bad], " is ", rows$status[bad], collapse = "; "),
         call. = FALSE)
  }
  invisible(TRUE)
}

mtp_decision_sentence <- function(res, dryrun = FALSE) {
  parts <- vapply(res$criteria, function(c)
    paste0("criterion ", c$n, " (", c$what, ") ", c$status, ": ", c$detail), "")
  s <- paste0(if (res$go) "Go" else "No-go",
              ", read on the four primary cells (heights above ground): ",
              paste(parts, collapse = "; "), ".")
  if (res$go && length(res$fallback_cells) && any(nzchar(res$fallback_cells)))
    s <- paste0(s, " This go rests on cells where the routine fell back to HDBSCAN: ",
                paste(res$fallback_cells, collapse = ", "), ".")
  if (dryrun) s <- paste("DRY RUN with stand-in outputs; no model was run, and this",
                         "sentence decides nothing.", s)
  s
}

# The stored counts of the two arms for the four cells, after checking each
# results file against the protocol's SHA-256 and its counts against the
# protocol's table.
mtp_stored <- function(src_neon) {
  out <- list()
  for (f in names(MTP_RESULTS_SHA)) {
    p <- file.path(src_neon, f)
    if (!file.exists(p)) stop("missing results file ", p)
    got <- digest::digest(file = p, algo = "sha256")
    if (!identical(got, MTP_RESULTS_SHA[[f]])) stop(f, " has SHA-256 ", got, ", not the protocol's")
    r <- read.csv(p, stringsAsFactors = FALSE, colClasses = c(rung = "character"))
    arm <- sub("_results\\.csv$", "", basename(f))
    r <- r[r$plot %in% MTP_PLOTS$plot & r$rung %in% c("native", "2"),
           c("plot", "rung", "n_det", "TP", "tp_core", "recall", "precision")]
    if (nrow(r)) out[[f]] <- cbind(arm = arm, r, file_sha256 = got)
  }
  s <- do.call(rbind, out); rownames(s) <- NULL
  for (arm in c("segmentanytree", "forestformer3d")) {
    a <- s[s$arm == arm, ]
    tp <- a$TP[match(paste(MTP_STORED$plot, MTP_STORED$rung), paste(a$plot, a$rung))]
    if (!identical(as.integer(tp), MTP_STORED[[arm]]))
      stop("stored ", arm, " counts differ from the protocol's table")
  }
  s
}

mtp_python <- function() {
  py <- Sys.which("python3")
  if (!nzchar(py)) stop("python3 not found")
  py
}
# The runtime folder, found as .find() finds scripts/.
mtp_gpu_dir <- function() {
  d <- Find(dir.exists, c(file.path(.ROOT, "gpu", "ma-treeseg-sm120"),
                          file.path("gpu", "ma-treeseg-sm120"),
                          file.path("..", "..", "gpu", "ma-treeseg-sm120")))
  if (!length(d)) stop("gpu/ma-treeseg-sm120 not found")
  d
}
mtp_adapter <- function(...) {
  script <- file.path(mtp_gpu_dir(), "ma_treeseg_adapters.py")
  out <- suppressWarnings(system2(mtp_python(), c("-I", shQuote(c(script, ...))),
                                  stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  if (!is.null(st) && st != 0) stop("adapter refused: ", paste(out, collapse = " "), call. = FALSE)
  jsonlite::fromJSON(out[length(out)])
}

## ---- stages ------------------------------------------------------------------------------------
mtp_reference <- function(src, site, A) {
  nd <- file.path(src, "neon", site)
  gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
  fz <- frozen_scope(src, site, A, gt)
  if (!identical(fz$population, "adopted")) stop("the pilot uses the adopted population")
  list(gt = fz$gt, pc = pc, fz = fz, neon = nd)
}

mtp_plot_geometry <- function(ref, plot) {
  if (!plot %in% ref$fz$plots) stop(plot, " is not in the adopted population")
  ci <- ref$pc[ref$pc$plotID == plot, ][1, ]
  ph <- plot_half(ci$plotType)
  stems <- ref$gt[ref$gt$plotID == plot & abs(ref$gt$E - ci$easting) <= ph &
                    abs(ref$gt$N - ci$northing) <= ph, ]
  n_ref <- MTP_PLOTS$n_ref[MTP_PLOTS$plot == plot]
  if (nrow(stems) != n_ref) stop(plot, ": ", nrow(stems), " reference stems, protocol ", n_ref)
  list(cx = ci$easting, cy = ci$northing, ph = ph, stems = stems)
}

mtp_prepare <- function(src, out, A) {
  cells_dir <- file.path(out, "cells")
  if (dir.exists(cells_dir)) stop(cells_dir, " exists; prepare writes a new run folder")
  dir.create(cells_dir, recursive = TRUE)
  cells <- mtp_cells()
  for (site in unique(cells$site)) {
    ref <- mtp_reference(src, site, A)
    manifest_sha <- digest::digest(file = file.path(ref$fz$root, "clip_manifest.csv"),
                                   algo = "sha256")
    for (i in which(cells$site == site)) {
      ce <- cells[i, ]
      g <- mtp_plot_geometry(ref, ce$plot)
      rung <- if (ce$rung == "native") NA_real_ else as.numeric(ce$rung)
      prep <- frozen_clip(NULL, site, ce$plot, rung, g$cx, g$cy, g$ph, ref$fz$root)
      if (is.null(prep)) stop(ce$cell, ": the sealed root has no usable clip")
      clip <- prep[[ce$clip]]
      las <- lidR::readLAS(clip, select = "xyz")
      pts <- mtp_points(las$X, las$Y, las$Z)
      origin <- mtp_origin(ce$convention, g$cx, g$cy, g$ph, 25, pts$Z)
      cd <- file.path(cells_dir, ce$cell); dir.create(cd)
      data.table::fwrite(pts, file.path(cd, "points.csv"))
      cell <- list(cell = ce$cell, site = site, plot = ce$plot, rung = ce$rung,
                   convention = ce$convention, clip = clip,
                   clip_sha256 = frozen_sha256(clip), dtm = prep$dtm,
                   dtm_sha256 = frozen_sha256(prep$dtm),
                   frozen_root = ref$fz$root, clip_manifest_sha256 = manifest_sha,
                   origin_x = origin[["x"]], origin_y = origin[["y"]], origin_z = origin[["z"]],
                   cx = g$cx, cy = g$cy, core_half = g$ph, buffer = 25,
                   n_points = nrow(pts), n_ref = nrow(g$stems),
                   points_sha256 = frozen_sha256(file.path(cd, "points.csv")),
                   prepared_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
      jsonlite::write_json(cell, file.path(cd, "cell.json"), auto_unbox = TRUE,
                           pretty = TRUE, digits = NA)
      res <- mtp_adapter("to-npz", file.path(cd, "points.csv"), file.path(cd, "cell.json"),
                         file.path(cd, "input.npz"))
      jsonlite::write_json(res, file.path(cd, "input.json"), auto_unbox = TRUE,
                           pretty = TRUE, digits = NA)
      cat(sprintf("%-34s %7d points, float32 error %.1e m\n", ce$cell, res$n,
                  res$max_float32_error_m))
    }
  }
  invisible(cells)
}

mtp_standin <- function(out) {
  cells_dir <- file.path(out, "cells")
  if (!dir.exists(cells_dir)) stop("run STAGE=prepare first")
  writeLines("dry run: outputs are stand-ins, no model was run", file.path(out, "DRYRUN"))
  for (ce in mtp_cells()$cell) {
    cd <- file.path(cells_dir, ce)
    mtp_adapter("stand-in", file.path(cd, "input.npz"), file.path(cd, "out"))
  }
}

# The declared checks of a real run, before anything is scored: the run used
# the committed runner, adapters and pins and the pinned network checkpoint
# (the runner hashed NIBIO.pth itself; its sam_sha256 field is a copy of the
# pin, written after its own check of the file passed, so it is not compared
# here; mtp_check_checkpoints() hashes both files on the host instead), read
# the cell's prepared input, and the cell's clip and terrain raster still
# equal the sealed manifest. Any mismatch stops the scoring.
mtp_check_run <- function(cell, run, cd) {
  gpu <- mtp_gpu_dir()
  pins <- jsonlite::read_json(file.path(gpu, "pins.json"))
  sha <- function(p) digest::digest(file = p, algo = "sha256")
  want <- list(model_sha256 = pins$model$sha256,
               runner_sha256 = sha(file.path(gpu, "ma_treeseg_runner.py")),
               adapters_sha256 = sha(file.path(gpu, "ma_treeseg_adapters.py")),
               pins_sha256 = sha(file.path(gpu, "pins.json")))
  for (k in names(want))
    if (!identical(run[[k]], want[[k]])) stop(cell$cell, ": run.json ", k, " differs from the committed one")
  if (!identical(run$code_copy$listing_sha256, pins$listing$sha256))
    stop(cell$cell, ": the code copy was checked against another listing")
  if (!identical(sha(file.path(cd, "points.csv")), cell$points_sha256))
    stop(cell$cell, ": points.csv changed since it was prepared")
  if (!identical(sha(file.path(cd, "input.npz")), run$input_sha256))
    stop(cell$cell, ": input.npz is not the file the run read")
  cm_path <- file.path(cell$frozen_root, "clip_manifest.csv")
  if (!identical(sha(cm_path), cell$clip_manifest_sha256)) stop("the sealed manifest changed")
  cm <- read.csv(cm_path, colClasses = c(rung = "character"), stringsAsFactors = FALSE)
  row <- cm[cm$site == cell$site & cm$plot == cell$plot & cm$rung == cell$rung, ]
  kind <- if (identical(cell$convention, "primary")) "normalized" else "rawground"
  if (nrow(row) != 1L || !identical(sha(cell$clip), cell$clip_sha256) ||
      !identical(cell$clip_sha256, row[[paste0(kind, "_sha256")]]))
    stop(cell$cell, ": the clip differs from the sealed manifest")
  if (!identical(sha(cell$dtm), row$dtm_sha256))
    stop(cell$cell, ": the terrain raster differs from the sealed manifest")
  invisible(TRUE)
}

# Both checkpoints, hashed on the host at scoring time against the pins.
mtp_pins <- function() jsonlite::read_json(file.path(mtp_gpu_dir(), "pins.json"))
mtp_check_checkpoints <- function(release, sam_dir, pins = mtp_pins()) {
  files <- c(model = file.path(release, "data_pth_and_demo", "data_pth_and_demo",
                               "data_pth_and_demo", pins$model$name),
             sam = file.path(sam_dir, pins$sam$name))
  got <- vapply(files, function(f) {
    if (!file.exists(f)) stop("missing checkpoint ", f)
    digest::digest(file = f, algo = "sha256")
  }, "")
  for (k in names(files))
    if (!identical(got[[k]], pins[[k]]$sha256)) stop(files[[k]], " does not match its pin")
  got
}

# The code copies, checked on the host after the fact: in every run folder
# under <run>/cells/*/out*/work and <run>/checks/*/work, every file outside
# output/ and checkpoints/ is a listed .py or .yaml file with its listed
# SHA-256, every listed .py and .yaml file is there, and no bytecode file or
# __pycache__ folder exists anywhere in the folder. Returns the folders checked.
mtp_check_code_copies <- function(run_dir, release, pins = mtp_pins()) {
  listing_csv <- file.path(release, pins$listing$name)
  if (!identical(digest::digest(file = listing_csv, algo = "sha256"), pins$listing$sha256))
    stop("the release listing does not match its pin")
  lst <- read.csv(listing_csv, stringsAsFactors = FALSE)
  lst$rel <- sub(paste0("^", pins$code_prefix), "", lst$path)
  want <- lst[grepl("\\.(py|yaml)$", lst$rel) & !grepl("(^|/)__pycache__/", lst$rel), ]
  works <- Sys.glob(file.path(run_dir, c("cells/*/out/work", "cells/*/out-nowrapper/work",
                                         "checks/*/work")))
  if (!length(works)) stop("no code copy found under ", run_dir)
  for (w in works) {
    all <- list.files(w, recursive = TRUE, all.files = TRUE, no.. = TRUE)
    dirs <- list.dirs(w, recursive = TRUE, full.names = FALSE)
    if (any(grepl("\\.pyc$", all)) || any(basename(dirs) == "__pycache__"))
      stop(w, ": bytecode in the code copy")
    code <- all[!grepl("^(output|checkpoints)/", all)]
    if (!setequal(code, want$rel)) stop(w, ": the code copy's files differ from the listing")
    sha <- vapply(file.path(w, code), function(f) digest::digest(file = f, algo = "sha256"), "")
    if (!identical(unname(sha), want$sha256[match(code, want$rel)]))
      stop(w, ": a code copy file differs from the listing")
  }
  works
}

# The stored arms' instance counts per cell, read (never written) from their
# persisted instance clouds with the arms' own readers.
mtp_stored_instances <- function(src_neon) {
  out <- list()
  for (i in seq_len(nrow(MTP_STORED))) {
    p <- MTP_STORED$plot[i]; r <- MTP_STORED$rung[i]
    site <- MTP_PLOTS$site[MTP_PLOTS$plot == p]
    for (arm in c("segmentanytree", "forestformer3d")) {
      f <- file.path(src_neon, site, paste0(arm, "_instances"), paste0(p, "_", r, ".laz"))
      if (!file.exists(f)) stop("missing stored instance cloud ", f)
      det <- if (arm == "segmentanytree") read_instances_laz(f, id_field = "PredInstance")
             else ff3d_collapse(f)
      if (is.null(det)) stop("unreadable stored instance cloud ", f)
      out[[length(out) + 1L]] <- data.frame(arm = arm, plot = p, rung = r,
        n_instances = nrow(det), file = f,
        file_sha256 = digest::digest(file = f, algo = "sha256"), stringsAsFactors = FALSE)
    }
  }
  do.call(rbind, out)
}

mtp_score_cell <- function(cd, stems, label_dir, dryrun) {
  cell <- jsonlite::read_json(file.path(cd, "cell.json"), simplifyVector = TRUE)
  row <- data.frame(cell = cell$cell, plot = cell$plot, rung = cell$rung,
                    convention = cell$convention, n_points = cell$n_points,
                    status = "not run", error = NA_character_, path = NA_character_,
                    fallback_reasons = NA_character_, n_prompts = NA_integer_,
                    n_accepted = NA_integer_, base_points = NA_integer_,
                    base_returned = NA_character_, base_with_points = NA_integer_,
                    trunk_in_core = NA_integer_, n_instances = NA_integer_,
                    n_tree_points = NA_integer_, n_background = NA_integer_,
                    n_apex = NA_integer_, n_ref = nrow(stems), n_det = NA_integer_,
                    TP = NA_integer_, tp_core = NA_integer_, recall = NA_real_,
                    precision = NA_real_, F1 = NA_real_,
                    slice_height = NA_real_, slice_half = NA_real_, slice_points = NA_integer_,
                    wall_seconds = NA_real_, peak_gpu_gb = NA_real_,
                    stringsAsFactors = FALSE)
  rj <- file.path(cd, "out", "run.json")
  if (!file.exists(rj)) return(row)
  run <- jsonlite::read_json(rj, simplifyVector = TRUE)
  if (!identical(isTRUE(run$stand_in), dryrun))
    stop(cell$cell, if (dryrun) ": a real run's output in a dry run" else
      ": a stand-in output in a real run")
  if (!identical(run$input_sha256, jsonlite::read_json(file.path(cd, "input.json"))$sha256))
    stop(cell$cell, ": the run read another input")
  if (!dryrun) mtp_check_run(cell, run, cd)
  row$status <- run$status
  row$error <- if (is.null(run$error)) NA_character_ else as.character(run$error)
  row$path <- if (is.null(run$path)) NA_character_ else run$path
  if (length(run$fallback_reasons)) row$fallback_reasons <- paste(run$fallback_reasons, collapse = "; ")
  if (!is.null(run$n_prompts)) row$n_prompts <- run$n_prompts
  if (!is.null(run$n_accepted)) row$n_accepted <- run$n_accepted
  if (!is.null(run$base_points)) {
    row$base_points <- run$base_points$n_base_points
    row$base_returned <- run$base_points$returned
  }
  if (!is.null(run$wall_seconds)) row$wall_seconds <- run$wall_seconds
  if (!is.null(run$peak_gpu_allocated_bytes)) row$peak_gpu_gb <- run$peak_gpu_allocated_bytes / 1e9
  if (!is.null(run$slice$height_input_frame)) {
    row$slice_height <- run$slice$height_input_frame
    row$slice_half <- run$slice$half_thickness
    row$slice_points <- run$slice$n_slice_points
  }
  # A cell on which the routine ended with an error has no output: no
  # detections and no matched stems, not zero of either.
  if (!identical(run$status, "ok")) return(row)
  lab_csv <- file.path(label_dir, paste0(cell$cell, "_labels.csv"))
  mtp_adapter("from-npz", file.path(cd, "out", "segmented.npz"), file.path(cd, "input.npz"),
              lab_csv)
  pts <- data.table::fread(file.path(cd, "points.csv"))
  lab <- data.table::fread(lab_csv, colClasses = c(source_index = "integer", instance = "integer"))
  pts <- mtp_join_labels(as.data.frame(pts), as.data.frame(lab))
  det <- reduce_instances(pts, id_col = "instance")
  if (identical(cell$convention, "secondary")) det <- det_to_agl(det, cell$dtm)
  sc <- score_plot(stems, det, tol_xy = MTP_TOL, core_cx = cell$cx, core_cy = cell$cy,
                   core_half = cell$core_half)
  base_csv <- file.path(cd, "out", "base_points.csv")
  base <- if (file.exists(base_csv)) read.csv(base_csv) else NULL
  tc <- mtp_trunk_candidates(base, c(x = cell$origin_x, y = cell$origin_y), pts$instance,
                             cell$cx, cell$cy, cell$core_half)
  if (!dryrun && !identical(as.integer(tc[["base_points"]]), as.integer(row$base_points)))
    stop(cell$cell, ": base_points.csv and run.json disagree")
  row$n_instances <- length(unique(pts$instance[!is.na(pts$instance)]))
  row$n_tree_points <- sum(!is.na(pts$instance))
  row$n_background <- sum(is.na(pts$instance))
  row$n_apex <- nrow(det)
  for (k in c("n_det", "TP", "recall", "precision", "F1")) row[[k]] <- sc[[k]]
  row$tp_core <- as.integer(round(sc$precision * sc$n_det))
  row$base_points <- tc[["base_points"]]; row$base_with_points <- tc[["with_points"]]
  row$trunk_in_core <- tc[["in_core"]]
  row
}

mtp_score <- function(src, out, A, dryrun, release = NULL, sam_dir = NULL) {
  marker <- file.exists(file.path(out, "DRYRUN"))
  if (marker != dryrun) stop(if (dryrun) "DRYRUN=1 on a folder that is not a dry run"
                             else "this folder is a dry run; pass DRYRUN=1")
  checks <- list()
  if (!dryrun) {
    checks$checkpoints_sha256 <- as.list(mtp_check_checkpoints(release, sam_dir))
    checks$code_copies_checked <- sub(paste0("^", out, "/"), "", mtp_check_code_copies(out, release))
  }
  stamp <- format(Sys.time(), "%Y%m%dT%H%M%SZ", tz = "UTC")
  sd <- file.path(out, paste0("score-", stamp)); dir.create(sd)
  cells <- mtp_cells(); rows <- list()
  for (site in unique(cells$site)) {
    ref <- mtp_reference(src, site, A)
    for (i in which(cells$site == site)) {
      g <- mtp_plot_geometry(ref, cells$plot[i])
      rows[[cells$cell[i]]] <- mtp_score_cell(file.path(out, "cells", cells$cell[i]),
                                              g$stems, sd, dryrun)
    }
  }
  tab <- do.call(rbind, rows); rownames(tab) <- NULL
  mtp_assert_scorable(tab)
  write.csv(tab, file.path(sd, "ma_treeseg_cells.csv"), row.names = FALSE)
  stored <- mtp_stored(file.path(src, "neon"))
  inst <- mtp_stored_instances(file.path(src, "neon"))
  stored$n_instances <- inst$n_instances[match(paste(stored$arm, stored$plot, stored$rung),
                                               paste(inst$arm, inst$plot, inst$rung))]
  thr <- do.call(rbind, lapply(MTP_PLOTS$plot, function(p) {
    s <- MTP_STORED[MTP_STORED$plot == p, ]
    t <- mtp_thresholds(MTP_PLOTS$n_ref[MTP_PLOTS$plot == p],
                        s$segmentanytree[s$rung == "native"], s$forestformer3d[s$rung == "native"],
                        s$forestformer3d[s$rung == "2"])
    data.frame(plot = p, trunk = t[["trunk"]], native = t[["native"]], rung2 = t[["rung2"]])
  }))
  if (!isTRUE(all.equal(thr, MTP_THRESHOLDS, check.attributes = FALSE)))
    stop("the computed bars differ from the protocol's")
  cmp <- rbind(
    data.frame(method = paste0("MA-TreeSeg ", tab$convention), plot = tab$plot, rung = tab$rung,
               status = tab$status, n_instances = tab$n_instances, n_det = tab$n_det,
               TP = tab$TP, tp_core = tab$tp_core, recall = tab$recall,
               precision = tab$precision, stringsAsFactors = FALSE),
    data.frame(method = stored$arm, plot = stored$plot, rung = stored$rung, status = "stored",
               n_instances = stored$n_instances, n_det = stored$n_det, TP = stored$TP,
               tp_core = stored$tp_core, recall = stored$recall, precision = stored$precision,
               stringsAsFactors = FALSE))
  cmp <- cmp[order(cmp$plot, cmp$rung != "native", cmp$method), ]
  write.csv(cmp, file.path(sd, "ma_treeseg_comparison.csv"), row.names = FALSE)
  res <- mtp_criteria(tab[tab$convention == "primary", ], thr)
  sentence <- mtp_decision_sentence(res, dryrun)
  writeLines(sentence, file.path(sd, "decision.txt"))
  jsonlite::write_json(list(dry_run = dryrun, go = res$go, sentence = sentence,
                            criteria = res$criteria, fallback_cells = res$fallback_cells,
                            thresholds = thr, stored_results = unique(stored[, c("arm", "file_sha256")]),
                            stored_instance_clouds = inst[, c("arm", "plot", "rung", "n_instances", "file_sha256")],
                            host_checks = checks,
                            peak_gpu_unit = "decimal gigabytes (10^9 bytes)",
                            secondary_note = "the secondary cells are reported beside the primary ones and decide nothing"),
                       file.path(sd, "decision.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat(sentence, "\n")
  invisible(list(table = tab, comparison = cmp, decision = res, dir = sd))
}

run_main <- function(argv = commandArgs(TRUE)) {
  source(.find("sweep_lib.R")); source(.find("model_bench_lib.R")); source(.find("io_bridge.R"))
  A <- mtp_args(argv)
  job <- Sys.getenv("CLAUDE_JOB_DIR", file.path(getwd(), "work"))
  src <- if (is.null(A[["SRC"]])) job else A[["SRC"]]
  out <- if (is.null(A[["OUT"]])) file.path(job, "ma_treeseg_pilot", "run") else A[["OUT"]]
  dryrun <- identical(A[["DRYRUN"]], "1")
  pilot <- file.path(job, "ma_treeseg_pilot")
  release <- if (is.null(A[["RELEASE"]]))
    file.path(pilot, "inventory-20261208T052024Z", "unpacked") else A[["RELEASE"]]
  sam_dir <- if (is.null(A[["SAM"]]))
    file.path(pilot, "weights", "sam", "fetch-20261208T055354Z") else A[["SAM"]]
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  out <- normalizePath(out)
  switch(A[["STAGE"]],
         prepare = mtp_prepare(src, out, A),
         standin = mtp_standin(out),
         score = mtp_score(src, out, A, dryrun, release, sam_dir))
}

if (sys.nframe() == 0L) run_main()
