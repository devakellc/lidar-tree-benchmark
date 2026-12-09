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
# The TEMPL comparison's SegmentAnyTree plumbing run (Amendment 1 of
# docs/templ-crown-audit-protocol.md, A12 items 5, 9 and 10): after the
# rebuilt image has passed the shared parity check, the parity cell (SJER_046
# at native density) is staged exactly as the TEMPL plots are (LAS 1.4 point
# format 6 on the 1 mm grid, src_index, its coordinate system), run once
# through the row-exact route under the shared lock and memory gate, and
# compared with part (b)'s first merged output by the shared rule. The record
# it writes decides whether SegmentAnyTree runs in this study. It uses the
# shared functions (scripts/mask_run_lib.R, scripts/sat_parity_lib.R) and
# changes neither.
#
# Usage:
#   Rscript scripts/templ_sat_plumbing.R MODE=plan|run IMAGE=<passing image ID>
#       [OUT=<dir>] [DIR=<parity run dir>]
# MODE=plan stages the cell and prints the command; MODE=run also runs it.
# Defaults: OUT = $CLAUDE_JOB_DIR/templ_comparison (the record goes to
# OUT/sat_plumbing.json), DIR = the main checkout's work/sat_parity/run (part
# (b)'s output is read from DIR/b_run1).
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))
source(.find("templ_comparison_lib.R"))

run_main <- function() {
  args <- commandArgs(TRUE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), c("MODE", "IMAGE", "OUT", "DIR"))
  if (length(bad)) stop("templ plumbing: unknown argument ", bad[1], call. = FALSE)
  mode <- if (is.null(A[["MODE"]])) "plan" else A[["MODE"]]
  if (!mode %in% c("plan", "run")) stop("templ plumbing: MODE=plan or MODE=run", call. = FALSE)
  image <- A[["IMAGE"]]
  if (is.null(image)) stop("templ plumbing: IMAGE= the passing image's ID", call. = FALSE)
  work <- mask_work_dir(TCMP_ROOT)
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "templ_comparison") else A[["OUT"]]
  dir <- if (is.null(A[["DIR"]])) file.path(work, "sat_parity", "run") else A[["DIR"]]
  record <- tcmp_plumbing_record_path(out)
  if (file.exists(record)) stop("templ plumbing: a record exists at ", record, call. = FALSE)
  p <- tcmp_parity_problems(sat_parity_record(sat_parity_record_path(TCMP_ROOT)), image)
  if (mode == "run" && length(p))
    stop("templ plumbing: ", paste(p, collapse = "; "), call. = FALSE)
  clip <- file.path(work, "neon", "frozen_2021", SAT_PARITY$site, SAT_PARITY$plot, "native",
                    "clip_rawground.laz")
  input <- file.path(dir, "plumbing_templ", "input", "raw.las")
  n <- if (file.exists(input)) lidR::readLASheader(input)@PHB[["Number of point records"]] else
    tcmp_plumbing_stage(clip, input)
  od <- file.path(dir, "plumbing_templ", "run")
  cmds <- tcmp_plumbing_command(image, input, od, file.path(TCMP_ROOT, "gpu"), mask_user())
  cat("plumbing (templ):", paste(shQuote(cmds$plumbing$argv), collapse = " "), "\n")
  if (mode == "plan") return(invisible(cmds))
  rc <- parity_run(cmds, mask_lock_path(TCMP_ROOT), owner = "templ plumbing", wait_s = 6 * 3600)
  if (rc[[1]]$status != "ok") stop("templ plumbing: the run ", rc[[1]]$status, call. = FALSE)
  r <- tcmp_plumbing_evaluate(cmds$plumbing$output, file.path(dir, "b_run1", "merged.las"), n,
                              image, record)
  cat(sprintf("plumbing (templ): pass = %s -> %s\n", r$pass, record))
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
