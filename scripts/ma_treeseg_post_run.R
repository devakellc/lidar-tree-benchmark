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

# Analyses of the MA-TreeSeg pilot made after its run, outside its protocol
# (results/ma-treeseg-pilot-results.md): they decide nothing and change no
# score. From a run folder of scripts/ma_treeseg_pilot.R and its GPU runs,
# writes <OUT>/post-run-<UTC>/ with
#   slices.csv    the nine slices Segment Anything was shown (the release's
#                 example and the eight cells): points in the slice, points per
#                 square metre of the clip (of the example's horizontal extent),
#                 pixels per metre of the image, prompts and accepted masks;
#   labels.csv    for each cell, the network's tree calls against the only
#                 reference used, the provider's ground class (LAS class 2) of
#                 the cell's sealed clip: points, ground-class points, points
#                 called tree, and ground-class points called tree;
#   example.json  the example's slice and, for each labelled tree the routine
#                 did not recover, its largest share in one instance and that
#                 instance's largest owner.
# Reads the clips read-only; the network's calls and the slices come from
# gpu/ma-treeseg-sm120/post_run_analyses.py.
#
# Usage: Rscript scripts/ma_treeseg_post_run.R [OUT=<run folder>] [RELEASE=<unpacked release>]
suppressMessages({ library(data.table); library(jsonlite) })

mpr_args <- function(argv) {
  A <- list()
  for (a in argv) {
    if (!grepl("=", a, fixed = TRUE)) stop("arguments are KEY=VALUE: ", a, call. = FALSE)
    k <- sub("=.*$", "", a)
    if (!k %in% c("OUT", "RELEASE")) stop("unknown argument ", k, "=", call. = FALSE)
    A[[k]] <- sub("^[^=]*=", "", a)
  }
  A
}

mpr_python <- function(...) {
  script <- Find(file.exists, c(file.path(.ROOT, "gpu", "ma-treeseg-sm120", "post_run_analyses.py"),
                                file.path("gpu", "ma-treeseg-sm120", "post_run_analyses.py")))
  out <- suppressWarnings(system2(Sys.which("python3"), c("-I", shQuote(c(script, ...))),
                                  stdout = TRUE, stderr = TRUE))
  if (!is.null(attr(out, "status"))) stop("post_run_analyses.py: ", paste(out, collapse = " "))
  jsonlite::fromJSON(out[length(out)])
}

# Ground-class counts against the network's calls, joined by source point.
mpr_label_counts <- function(cls, flags) {
  if (length(cls) != nrow(flags) || !identical(sort(flags$source_index), seq_along(cls) - 1L))
    stop("the calls do not cover the clip's points")
  tree <- flags$called_tree[order(flags$source_index)] == 1L
  ground <- cls == 2L
  c(points = length(cls), ground = sum(ground), not_ground = sum(!ground),
    called_tree = sum(tree), ground_called_tree = sum(ground & tree))
}

run_main <- function(argv = commandArgs(TRUE)) {
  A <- mpr_args(argv)
  job <- Sys.getenv("CLAUDE_JOB_DIR", file.path(getwd(), "work"))
  pilot <- file.path(job, "ma_treeseg_pilot")
  run <- if (is.null(A[["OUT"]])) file.path(pilot, "run") else A[["OUT"]]
  release <- if (is.null(A[["RELEASE"]]))
    file.path(pilot, "inventory-20261208T052024Z", "unpacked") else A[["RELEASE"]]
  od <- file.path(run, paste0("post-run-", format(Sys.time(), "%Y%m%dT%H%M%SZ", tz = "UTC")))
  dir.create(od)
  demo <- file.path(release, "data_pth_and_demo", "data_pth_and_demo", "data_pth_and_demo",
                    "plot_23_annotated.npz")
  ex <- mpr_python("example", file.path(run, "checks", "install-check"), demo,
                   file.path(od, "example.json"))
  ic <- jsonlite::read_json(file.path(run, "checks", "install-check", "run.json"))
  slices <- list(data.frame(cloud = "release's example", input = "example",
    slice_points = ex$slice_points, area_m2 = ex$extent_x_m * ex$extent_y_m,
    whole_projection = ex$whole_projection_used, points_drawn = ex$points_drawn,
    pixels_per_metre = ex$pixels_per_metre, prompts = ic$n_prompts, accepted = ic$n_accepted))
  labels <- list()
  for (cd in sort(Sys.glob(file.path(run, "cells", "*")))) {
    cell <- jsonlite::read_json(file.path(cd, "cell.json"), simplifyVector = TRUE)
    rj <- jsonlite::read_json(file.path(cd, "out", "run.json"))
    fl <- file.path(od, paste0(cell$cell, "_calls.csv"))
    sl <- mpr_python("cell", cd, fl, file.path(od, paste0(cell$cell, "_slice.json")))
    side <- 2 * (cell$core_half + cell$buffer)
    slices[[cell$cell]] <- data.frame(cloud = cell$cell, input = cell$convention,
      slice_points = sl$slice_points, area_m2 = side^2, whole_projection = sl$whole_projection_used,
      points_drawn = sl$points_drawn, pixels_per_metre = sl$pixels_per_metre,
      prompts = rj$n_prompts, accepted = rj$n_accepted)
    cls <- lidR::readLAS(cell$clip, select = "c")$Classification
    k <- mpr_label_counts(cls, data.table::fread(fl))
    labels[[cell$cell]] <- data.frame(cell = cell$cell, plot = cell$plot, rung = cell$rung,
      input = cell$convention, status = rj$status, t(k), tree_calls_from = sl$tree_calls_from)
  }
  s <- do.call(rbind, slices); rownames(s) <- NULL
  s$slice_points_per_m2 <- s$slice_points / s$area_m2
  s$accepted_share <- s$accepted / s$prompts
  write.csv(s, file.path(od, "slices.csv"), row.names = FALSE)
  l <- do.call(rbind, labels); rownames(l) <- NULL
  l$not_ground_share <- l$not_ground / l$points
  l$called_tree_share <- l$called_tree / l$points
  l$ground_called_tree_share <- l$ground_called_tree / l$ground
  write.csv(l, file.path(od, "labels.csv"), row.names = FALSE)
  cat("written:", od, "\n")
  invisible(list(slices = s, labels = l, example = ex, dir = od))
}

if (sys.nframe() == 0L) run_main()
