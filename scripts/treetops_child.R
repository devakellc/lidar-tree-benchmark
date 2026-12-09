#!/usr/bin/env Rscript
# One TREETOPS::get_TREETOPS() call of the TREETOPS trial, run as a child
# process by tt_run_child() (treetops_lib.R) under the limits of Amendment 1 of
# docs/treetops-trial-protocol.md; never run on its own. Reads the raster from
# CHM= (layer named Z), checks that the installed package is the pinned one and
# saves the markers to OUT= (tt_child_main).
#   R_LIBS=<library> Rscript scripts/treetops_child.R CHM=<GeoTIFF> OUT=<rds> MIN_H=2 INC=0.2
suppressMessages({ library(terra); library(sf) })
.tt_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
.tt_lib <- Find(file.exists, c(
  if (length(.tt_file)) file.path(dirname(sub("^--file=", "", .tt_file[1])), "treetops_lib.R"),
  file.path("scripts", "treetops_lib.R")))
if (!length(.tt_lib)) stop("treetops_lib.R not found")
source(.tt_lib[1])
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), vapply(args, `[`, "", 1))
tt_child_main(A)
