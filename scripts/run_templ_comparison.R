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
# Runs one method of the TEMPL crown-mask comparison on the sealed inputs
# (Amendment 1 of docs/templ-crown-audit-protocol.md, A2, A3, A8) and maps its
# labels back to the released rows. It reads only <OUT>/inputs, never the
# reference root, and scores nothing.
#
# Per admitted plot: the sealed input the method reads (raw.las or
# normalized.las) is checked against the root's manifest and copied to a fresh
# staging folder <OUT>/runs/<method>/<plot>/; the method runs once there (a
# failure is re-run once only for a fault of the machine or environment,
# A12 item 11), CPU methods in this R
# process through their arms' own detector functions, GPU methods through the
# command of tcmp_command(); the output is read back (tcmp_read_output) and
# written as pred.csv.gz (src_index, label; 0 = unassigned) with
# receipt.json. A plot folder that exists is never rerun.
#
# Usage:
#   Rscript scripts/run_templ_comparison.R METHOD=<li2012|ptrees|ams3d|segmentanytree|
#       forestformer3d|treeisonet|forestmamba> [PLOTS=4D06,...] [OUT=<dir>]
#       [STORE=<checkout holding gpu/store and gpu/.venv>] [PARITY=<parity.json>]
#       [PLUMBING=<plumbing.json>] [SMOKE=<smoke.json>] [LOCK=<dir>]
# SegmentAnyTree is refused without a passing shared parity record and this
# study's plumbing record, ForestFormer3D without a passing smoke record
# (A12 items 5, 9 and 10). They are read from their fixed paths: the shared
# records under the main checkout's work/sat_parity, the plumbing record at
# <OUT>/sat_plumbing.json (written by templ_sat_plumbing.R); PARITY=,
# PLUMBING= and SMOKE= name others. Before every attempt the runner
# waits until the host has the memory A12 item 6 asks for (16 GiB available
# for a GPU method, 10 GiB for a CPU method) and takes the lock shared by both
# mask comparisons (the main checkout's work/locks/mask-comparison.lock),
# waiting while it is held. Each receipt records every attempt: its lock wait,
# its time, its exit status, its workspace and command for a GPU method and
# its peak memory for a CPU one. A plot that fails is recorded and the next
# one runs; a CPU method is not re-run here, and another method is re-run
# once only for a fault of the machine or environment (A12 item 11).
# Default OUT = $CLAUDE_JOB_DIR/templ_comparison, STORE = this checkout. Before
# a GPU method runs, its image and checkpoints are checked against their pins
# (tcmp_environment) and the image ID is recorded. Not to be run before the
# review that A11 requires; SegmentAnyTree only after its image passes the
# check of A8.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE, lidR.verbose = FALSE)
source(.find("templ_comparison_lib.R"))

.run_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE))) stop("tcmp: arguments are KEY=VALUE", call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), c("METHOD", "PLOTS", "OUT", "STORE", "PARITY", "PLUMBING", "SMOKE",
                             "LOCK"))
  if (length(bad)) stop("tcmp: unknown argument ", paste0(bad, "=", collapse = " "), call. = FALSE)
  A
}

# Waits (polling every 30 s, for at most 30 min) until the host has the
# memory A12 item 6 asks before an attempt; returns what it found.
.run_memory_gate <- function(m, wait_s = 1800, poll_s = 30) {
  need <- TCMP_MIN_FREE_GIB[[if (m$runner == "r") "cpu" else "container"]]
  t0 <- Sys.time()
  repeat {
    have <- tcmp_mem_available_gib()
    if (have >= need) return(have)
    if (as.numeric(difftime(Sys.time(), t0, units = "secs")) + poll_s > wait_s)
      stop(sprintf("tcmp: %.1f GiB of memory available, %g needed before %s runs",
                   have, need, m$method), call. = FALSE)
    Sys.sleep(poll_s)
  }
}

run_plot <- function(method, plot, out, cfg, lock) {
  m <- TCMP_METHODS[TCMP_METHODS$method == method, ]
  inroot <- file.path(out, "inputs")
  rel <- file.path(plot, paste0(m$input, ".las"))
  tcmp_check_root(inroot, c(rel, file.path(plot, "input.json")))
  rec <- jsonlite::read_json(file.path(inroot, plot, "input.json"))
  dir <- file.path(out, "runs", method, plot)
  if (file.exists(dir)) stop("tcmp: ", dir, " exists; a plot is run once", call. = FALSE)
  dir.create(file.path(dir, "input"), recursive = TRUE)
  dir.create(file.path(dir, "output"))
  dir <- normalizePath(dir)
  staged <- file.path(dir, "input", paste0(m$input, ".las"))
  if (!file.copy(file.path(inroot, rel), staged)) stop("tcmp: cannot stage ", rel, call. = FALSE)
  Sys.chmod(staged, "0444")
  sealed_sha <- tcmp_sha256(file.path(inroot, rel))
  output <- file.path(dir, "output", if (m$runner == "python") "output.las" else "output.laz")
  t0 <- Sys.time(); attempts <- list(); ok <- FALSE
  while (!ok && length(attempts) < 2L) {
    k <- length(attempts) + 1L
    if (file.exists(output)) unlink(output)
    a <- list(attempt = k)
    work <- NULL; cmd <- NULL
    if (m$runner != "r") {
      if (method %in% c("forestformer3d", "forestmamba")) {
        work <- file.path(dir, "output", sprintf("model_%d", k))
        repo <- if (method == "forestformer3d") cfg$ff3d_repo else cfg$fm_repo
        if (system2("rsync", shQuote(c("-a", "--exclude=.git", "--exclude=data",
              "--exclude=work_dirs", "--exclude=__pycache__", paste0(repo, "/"),
              paste0(work, "/")))) != 0L) stop("tcmp: cannot copy the model checkout", call. = FALSE)
      }
      if (method == "segmentanytree") unlink(file.path(dir, "output", "sat_native"),
                                             recursive = TRUE)
      cmd <- tcmp_command(method, staged, output, cfg, work = work, attempt = k,
                          docker = if (is.null(cfg$docker)) "docker" else cfg$docker)
    }
    # The lock first, then the memory gate, both before every attempt (A12
    # items 6 and 9); the lock is released whatever happens.
    a$lock_wait_s <- tcmp_lock_wait(lock, sprintf("templ %s %s pid %d %s", method, plot,
                                                  Sys.getpid(),
                                                  format(Sys.time(), tz = "UTC", usetz = TRUE)))
    tryCatch({
      gate <- tryCatch(.run_memory_gate(m), error = function(e) e)
      if (inherits(gate, "error")) {
        a$status <- "not run: memory"; a$log <- conditionMessage(gate); ok <- FALSE
      } else {
        a$mem_available_gib <- gate
        a$started <- format(Sys.time(), tz = "UTC", usetz = TRUE)
        tc <- Sys.time()
        if (m$runner == "r") {
          a$peak_reset <- tcmp_peak_reset()
          res <- tryCatch({ tcmp_run_cpu(method, staged, output); TRUE },
                          error = function(e) conditionMessage(e))
          ok <- isTRUE(res)
          a$peak_rss_kib <- tcmp_peak_rss_kib()
          a$status <- if (ok) "ok" else "failed"
          a$log <- if (ok) character() else res
        } else {
          # The shared runner: timeout, peak memory of the process tree, the
          # container's peak (cgroup, via the cidfile) and the GPU's peak use.
          if (m$gpu) mask_require_gpu_idle(if (is.null(cfg$gpu_idle_mib)) 1024 else cfg$gpu_idle_mib)
          log <- file.path(dir, "output", sprintf("run_%d.log", k))
          r <- mask_run_command(c(cmd$program, cmd$args), log, cmd$timeout,
                                cidfile = cmd$cidfile, gpu = m$gpu)
          ok <- identical(r$status, "ok") && file.exists(cmd$output)
          a$workspace <- work; a$program <- cmd$program; a$args <- cmd$args
          a$status <- r$status; a$exit <- r$exit; a$run_log <- log
          a$peak_rss_mib <- r$peak_rss_mib; a$container_peak_mib <- r$container_peak_mib
          a$gpu_used_before_mib <- r$gpu_used_before_mib; a$gpu_peak_used_mib <- r$gpu_peak_used_mib
          a$min_available_gb <- r$min_available_gb
          a$log <- character()
          if (!is.null(cmd$peak_file)) {
            a$peak_rss_kib <- tcmp_read_peak(cmd$peak_file)
            a$stopped_by_watchdog <- file.exists(paste0(cmd$peak_file, ".stopped"))
          }
        }
        a$method_seconds <- as.numeric(difftime(Sys.time(), tc, units = "secs"))
      }
    }, finally = tcmp_unlock(lock))
    a$seconds <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    # A12 item 11: a failed attempt is re-run once only for a fault of the
    # machine or the environment recognised before the method produces output
    # (tcmp_retry_reason); a CPU method is not re-run here (item 9), and a
    # fault that kills this process leaves no receipt and is re-run by hand.
    if (!ok) {
      intact <- file.exists(staged) && identical(tcmp_sha256(staged), sealed_sha)
      a$retry_reason <- tcmp_retry_reason(a, m$runner, intact)
      if (!is.na(a$retry_reason) && !intact) {
        Sys.chmod(staged, "0644"); unlink(staged)
        if (!file.copy(file.path(inroot, rel), staged)) stop("tcmp: cannot stage ", rel, call. = FALSE)
        Sys.chmod(staged, "0444")
      }
    }
    attempts[[k]] <- a
    if (!ok && is.na(a$retry_reason)) break
  }
  writeLines(unlist(lapply(attempts, function(a) as.character(a$log))),
             file.path(dir, "run.log"))
  lean <- lapply(attempts, function(a) { a$log <- NULL; a })
  if (!ok) {
    status <- if (identical(attempts[[length(attempts)]]$status, "not run: memory"))
      "not run: memory" else "failed"
    jsonlite::write_json(list(method = method, plot = plot, status = status, attempts = lean),
                         file.path(dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE,
                         digits = NA)
    stop("tcmp: ", method, " ", status, " on ", plot, call. = FALSE)
  }
  rb <- tcmp_read_output(method, output, staged, n_source = rec$rows)
  data.table::fwrite(data.table::data.table(src_index = seq_len(rec$rows), label = rb$pred),
                     file.path(dir, "pred.csv.gz"))
  driver_receipt <- paste0(output, ".json")
  jsonlite::write_json(list(
    method = method, plot = plot, status = "ok", attempts = lean,
    inputs_root = tcmp_root_id(inroot), input = rel, input_sha256 = tcmp_sha256(staged),
    output_sha256 = tcmp_sha256(output), rows = rb$n_rows, rows_absent = rb$n_absent,
    instances = rb$n_instances, share_assigned = rb$share_assigned,
    driver_receipt = if (file.exists(driver_receipt)) jsonlite::read_json(driver_receipt) else NULL,
    settings = if (m$runner == "r") cfg[[method]] else NULL,
    image_id = cfg$image_id),
    file.path(dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  rb
}

run_main <- function() {
  A <- .run_args()
  method <- A[["METHOD"]]
  if (is.null(method) || !method %in% TCMP_METHODS$method)
    stop("tcmp: METHOD= one of ", paste(TCMP_METHODS$method, collapse = ", "), call. = FALSE)
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "templ_comparison") else A[["OUT"]]
  plots <- if (is.null(A[["PLOTS"]])) TCMP_PLOTS else strsplit(A[["PLOTS"]], ",")[[1]]
  if (length(setdiff(plots, TCMP_PLOTS))) stop("tcmp: only admitted plots run", call. = FALSE)
  lock <- if (is.null(A[["LOCK"]])) tcmp_lock_path() else A[["LOCK"]]
  tcmp_check_root(file.path(out, "inputs"))
  cfg <- tcmp_config(.ROOT, store = if (is.null(A[["STORE"]])) .ROOT else A[["STORE"]])
  # The records sit at fixed paths (A12 item 10); PARITY=, PLUMBING= and
  # SMOKE= name others.
  rd <- function(k, default) {
    f <- if (!is.null(A[[k]])) A[[k]] else default
    if (file.exists(f)) jsonlite::read_json(f, simplifyVector = TRUE) else NULL
  }
  parity <- rd("PARITY", sat_parity_record_path(TCMP_ROOT))
  # SegmentAnyTree runs the image the parity record names, by its ID.
  if (method == "segmentanytree" && !is.null(parity$image_id)) cfg$sat_image <- parity$image_id
  env <- tcmp_environment(method, cfg, parity = parity,
                          plumbing = rd("PLUMBING", tcmp_plumbing_record_path(out)),
                          smoke = rd("SMOKE", ff3d_smoke_record_path(TCMP_ROOT)))
  if (!env$ok) stop("tcmp: ", method, ": ", paste(env$problems, collapse = "; "), call. = FALSE)
  cfg$image_id <- env$image_id
  # A plot that fails is recorded and the next one runs (A12 item 9).
  for (p in plots) {
    rb <- tryCatch(run_plot(method, p, out, cfg, lock), error = function(e) {
      message("tcmp: ", method, " ", p, ": ", conditionMessage(e)); NULL })
    if (!is.null(rb))
      cat(sprintf("tcmp: %s %s: %d instances, %.1f%% of rows assigned\n", method, p,
                  rb$n_instances, 100 * rb$share_assigned))
  }
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
