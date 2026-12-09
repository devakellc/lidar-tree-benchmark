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

# The SegmentAnyTree parity check of the rebuilt image and the ForestFormer3D
# smoke run, one procedure for the Hainan Bawangling and TEMPL comparisons
# (scripts/sat_parity_lib.R states the rules; both protocols declare them).
#
# MODE=ff3d_baseline compares the paper's stored ForestFormer3D labels with
#   the stored repeat run on every native cell (runs nothing) and writes
#   OUT/ff3d_baseline.csv: the evidence for the smoke run's threshold.
# MODE=plan stages the three inputs into DIR (SJER_046's native raw clip as
#   the PLY the arm stages and as a copy for ForestFormer3D; FGI-EMIT plot
#   1001's stored input is used unchanged) and prints every command; it runs
#   nothing.
# MODE=parity stages the inputs, runs parts (a), (b) twice and (c) one at a
#   time under the shared lock (waiting for it) and a memory gate, evaluates
#   them and writes the parity record that both studies' runners check. It
#   refuses to run when a record exists.
# MODE=smoke runs the ForestFormer3D smoke run the same way, only after a
#   passing parity record, and writes its record.
# MODE=evaluate evaluates a finished parity run in DIR and writes the record.
# MODE=plumbing STUDY=hainan JOB=<job> runs that study's plumbing run on the
#   passing image (the parity cell staged as the study stages its plots) and
#   writes the study's plumbing record; it decides whether SegmentAnyTree runs
#   in that study, not whether the image passes.
#
# Usage:
#   Rscript scripts/sat_parity_check.R MODE=ff3d_baseline [OUT=<dir>]
#   Rscript scripts/sat_parity_check.R MODE=plan|parity|smoke IMAGE=<rebuilt SAT image ID>
#     [FF3D_IMAGE=<ID>] [DIR=<dir>] [STORE=<main checkout gpu/store>]
# Defaults: OUT and DIR under <repository>/work/sat_parity.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))
source(.find("io_bridge.R"))
source(.find("hainan_lib.R"))
source(.find("mask_run_lib.R"))
source(.find("sat_parity_lib.R"))
source(.find("mask_score_lib.R"))
source(.find("hainan_compare_lib.R"))

FF3D_IMAGE <- "sha256:fd60f5cdc5ae880af13b339f4aa1f1e891a3809c7f39fb15d2b5ff04978799f3"

parity_stage_inputs <- function(work, dir) {
  clip <- file.path(work, "neon", "frozen_2021", SAT_PARITY$site, SAT_PARITY$plot, "native",
                    "clip_rawground.laz")
  if (!file.exists(clip)) stop("parity: no clip ", clip, call. = FALSE)
  sd <- file.path(dir, "inputs"); dir.create(sd, recursive = TRUE, showWarnings = FALSE)
  ply <- file.path(sd, "sat", "clip.ply"); ff <- file.path(sd, "ff3d", "rawground.laz")
  dir.create(dirname(ply), showWarnings = FALSE); dir.create(dirname(ff), showWarnings = FALSE)
  if (!file.exists(ply)) laz_to_ply(clip, ply)                 # as the arm stages a clip
  if (!file.exists(ff) && !file.copy(clip, ff)) stop("parity: cannot copy the clip", call. = FALSE)
  fgi <- file.path(work, SAT_PARITY$fgi_input)
  if (!file.exists(fgi)) stop("parity: no FGI-EMIT input ", fgi, call. = FALSE)
  list(sat_ply = ply, ff3d_laz = ff, fgi_las = fgi,
       n_sjer = lidR::npoints(suppressWarnings(lidR::readLAS(clip, select = "xyz"))),
       n_fgi = lidR::readLASheader(fgi)@PHB[["Number of point records"]])
}

# The Hainan comparison's plumbing run: the parity cell staged as Hainan
# stages a plot (the raw clip written uncompressed with src_index 1..n),
# through the row-exact route on the passing image, compared with part (b)'s
# first merged output. Writes <job>/hainan/comparison/sat_plumbing.json.
plumbing_hainan <- function(work, dir, job, image, gpu, user, docker = "docker") {
  rec <- sat_parity_record(sat_parity_record_path(.ROOT))
  if (is.null(rec) || !isTRUE(rec$pass) || !identical(rec$image_id, image))
    stop("parity: the plumbing run needs the passing parity record of this image", call. = FALSE)
  out <- hainan_plumbing_path(job)
  if (file.exists(out)) stop("parity: a plumbing record exists at ", out, call. = FALSE)
  clip <- file.path(work, "neon", "frozen_2021", SAT_PARITY$site, SAT_PARITY$plot, "native",
                    "clip_rawground.laz")
  sd <- file.path(dir, "plumbing_hainan", "input"); dir.create(sd, recursive = TRUE)
  las <- suppressWarnings(lidR::readLAS(clip))
  n <- lidR::npoints(las)
  las <- lidR::add_lasattribute(las, seq_len(n) + 0L, HAINAN_INDEX_FIELD, HAINAN_INDEX_DESC)
  hainan_write_las(las, file.path(sd, "geometry.las"))
  od <- file.path(dir, "plumbing_hainan", "run")
  cm <- list(plumbing = list(argv = mask_docker(image, c("python3",
      file.path(gpu, "run_fgiemit_segmentanytree.py"), file.path(sd, "geometry.las"),
      file.path(od, "predictions.laz")), ro = c(sd, gpu), rw = od, user = user, docker = docker,
      cidfile = file.path(od, "container.cid")),
    output = file.path(od, "predictions.laz"), out_dir = od, prepare = NULL))
  rc <- parity_run(cm, mask_lock_path(.ROOT), owner = "hainan plumbing", wait_s = 6 * 3600)
  if (rc[[1]]$status != "ok" || !rc[[1]]$output_exists)
    stop("parity: the plumbing run ", rc[[1]]$status, call. = FALSE)
  cmp <- parity_compare_plumbing(file.path(od, "predictions.laz"),
                                 file.path(dir, "b_run1", "merged.las"), n)
  r <- c(list(image_id = image, study = "hainan", cell = SAT_PARITY$plot), as.list(cmp),
         list(finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)))
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(r, out, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  r
}

run_main <- function() {
  A <- hainan_args(commandArgs(TRUE), c("MODE", "OUT", "DIR", "IMAGE", "FF3D_IMAGE", "STORE",
                                        "STUDY", "JOB"), "sat_parity_check")
  work <- mask_work_dir(.ROOT)
  mode <- if (is.null(A[["MODE"]])) "plan" else A[["MODE"]]
  if (mode == "ff3d_baseline") {
    out <- if (is.null(A[["OUT"]])) file.path(work, "sat_parity") else A[["OUT"]]
    dir.create(out, recursive = TRUE, showWarnings = FALSE)
    b <- ff3d_baseline(file.path(work, "paper_runs"), file.path(work, "paper_runs_repeat1"))
    utils::write.csv(b, file.path(out, "ff3d_baseline.csv"), row.names = FALSE)
    b$count_change <- abs(b$n_a - b$n_b) / b$n_b
    cat(sprintf("ff3d_baseline: %d cells; identical %d; matched share min %.3f, 5%% %.3f, median %.3f; count change max %.3f, 95%% %.3f\n",
                nrow(b), sum(b$identical), min(b$matched_share),
                stats::quantile(b$matched_share, 0.05), stats::median(b$matched_share),
                max(b$count_change), stats::quantile(b$count_change, 0.95)))
    sj <- b[b$cell == paste0(SAT_PARITY$plot, "_native"), ]
    if (nrow(sj)) print(sj)
    return(invisible(b))
  }
  if (!mode %in% c("plan", "parity", "smoke", "evaluate", "plumbing"))
    stop("sat_parity_check: MODE is ff3d_baseline, plan, parity, smoke, evaluate or plumbing",
         call. = FALSE)
  if (is.null(A[["IMAGE"]])) stop("sat_parity_check: IMAGE= the rebuilt image ID", call. = FALSE)
  dir <- if (is.null(A[["DIR"]])) file.path(work, "sat_parity", "run") else A[["DIR"]]
  if (mode == "plumbing") {
    if (!identical(A[["STUDY"]], "hainan") || is.null(A[["JOB"]]))
      stop("sat_parity_check: MODE=plumbing needs STUDY=hainan and JOB=<its job directory>",
           call. = FALSE)
    r <- plumbing_hainan(work, dir, A[["JOB"]], A[["IMAGE"]], file.path(.ROOT, "gpu"), mask_user())
    cat(sprintf("plumbing (hainan): pass = %s\n", r$pass))
    return(invisible(r))
  }
  record <- sat_parity_record_path(.ROOT)
  if (mode == "parity" && file.exists(record))
    stop("sat_parity_check: a parity record exists at ", record, "; the check is done once",
         call. = FALSE)
  inp <- parity_stage_inputs(work, dir)
  store <- if (is.null(A[["STORE"]])) file.path(dirname(work), "gpu", "store") else A[["STORE"]]
  cfg <- list(image = A[["IMAGE"]],
              ff3d_image = if (is.null(A[["FF3D_IMAGE"]])) FF3D_IMAGE else A[["FF3D_IMAGE"]],
              gpu = file.path(.ROOT, "gpu"),
              ff3d_store = file.path(store, "forestformer3d", "ForestFormer3D"),
              dir = dir, inputs = inp, user = mask_user())
  cmds <- parity_commands(cfg)
  if (mode == "plan") {
    for (nm in names(cmds)) cat(nm, ":", paste(shQuote(cmds[[nm]]$argv), collapse = " "), "\n")
    return(invisible(cmds))
  }
  lock <- mask_lock_path(.ROOT)
  if (mode == "smoke") {
    rec <- sat_parity_record(record)
    if (is.null(rec) || !isTRUE(rec$pass) || !identical(rec$image_id, cfg$image))
      stop("sat_parity_check: the smoke run follows a passing parity record", call. = FALSE)
    sp <- ff3d_smoke_record_path(.ROOT)
    if (file.exists(sp)) stop("sat_parity_check: a smoke record exists at ", sp, call. = FALSE)
    rc <- parity_run(cmds["ff3d_smoke"], lock, wait_s = 6 * 3600)
    if (rc[[1]]$status != "ok") stop("sat_parity_check: the smoke run ", rc[[1]]$status,
                                     call. = FALSE)
    ff <- parity_evaluate_ff3d(dir, work, cfg$ff3d_image, inp$n_sjer, sp)
    cat(sprintf("smoke: pass = %s; matched share %.3f; instances %s against %s -> %s\n", ff$pass,
                ff$matched_share, ff$n_a, ff$n_b, sp))
    return(invisible(ff))
  }
  if (mode == "parity") {
    rc <- parity_run(cmds[c("a_checkpoint", "b_run1", "b_run2", "c_rowexact")], lock,
                     wait_s = 6 * 3600)
    bad <- Filter(function(r) r$status != "ok" || !r$output_exists, rc)
    if (length(bad)) message("sat_parity_check: a parity run failed: ", names(bad)[1])
  }
  rec <- parity_evaluate(dir, work, cfg$image, inp$n_fgi, record)
  cat(sprintf("parity: pass = %s -> %s\n", rec$pass, record))
}

# R reads a script one top-level expression at a time, so a script edited
# while it runs is read on from the old byte offset when run_main() returns
# (on 8 December 2026 that raised a parse error after the SegmentAnyTree
# runs). Ending the process in the same expression reads nothing further.
if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
