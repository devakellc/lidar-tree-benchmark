# Shared run helpers of the two crown-mask comparisons (the Hainan Bawangling
# comparison, docs/hainan-mask-audit-protocol.md, and the TEMPL comparison)
# and of their shared SegmentAnyTree parity check: one lock for every run of
# both, a gate on available host memory, a command runner with a timeout and
# a record of peak memory, and the container command under the studies'
# rules. Sourced, not run. Needs processx and ps for the runner.

## ---- the shared lock -----------------------------------------------------------------------------
# The repository's own work/ directory, the same from every worktree: the
# parent of the git common directory (the main checkout's .git), else `root`.
mask_work_dir <- function(root = getwd()) {
  g <- tryCatch(suppressWarnings(system2("git", c("-C", shQuote(root), "rev-parse",
                                                  "--git-common-dir"), stdout = TRUE,
                                         stderr = FALSE)), error = function(e) character())
  if (length(g) == 1L && nzchar(g) && is.null(attr(g, "status"))) {
    if (!grepl("^/", g)) g <- file.path(root, g)
    return(file.path(dirname(normalizePath(g, mustWork = TRUE)), "work"))
  }
  file.path(normalizePath(root, mustWork = FALSE), "work")
}

# The one lock of both comparisons: <repository>/work/locks/mask-comparison.lock.
mask_lock_path <- function(root = getwd())
  file.path(mask_work_dir(root), "locks", "mask-comparison.lock")

# Takes the lock (a directory made atomically, with the owner written in it).
# A lock already held is waited for, polling every `poll` s, for up to wait_s
# s; then the caller stops, naming the owner.
mask_lock <- function(path, owner, wait_s = 0, poll = 30) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  t0 <- Sys.time()
  while (!dir.create(path, showWarnings = FALSE)) {
    if (as.numeric(difftime(Sys.time(), t0, units = "secs")) >= wait_s) {
      who <- tryCatch(readLines(file.path(path, "owner")), error = function(e) "unknown")
      stop("mask: the lock ", path, " is held by ", paste(who, collapse = " "), call. = FALSE)
    }
    Sys.sleep(poll)
  }
  writeLines(owner, file.path(path, "owner"))
  invisible(path)
}
mask_unlock <- function(path) invisible(unlink(path, recursive = TRUE))

## ---- memory --------------------------------------------------------------------------------------
# Available host memory (GB, MemAvailable of /proc/meminfo); a stop below min_gb.
mask_mem_available_gb <- function(meminfo = "/proc/meminfo") {
  v <- grep("^MemAvailable:", tryCatch(readLines(meminfo), error = function(e) character()),
            value = TRUE)
  if (!length(v)) return(NA_real_)
  as.numeric(gsub("[^0-9]", "", v)) / 1024^2
}
mask_require_memory <- function(min_gb) {
  a <- mask_mem_available_gb()
  if (!is.na(a) && a < min_gb)
    stop(sprintf("mask: %.1f GB available, %g GB needed", a, min_gb), call. = FALSE)
  invisible(a)
}

## ---- running a command ----------------------------------------------------------------------------
# Runs `command` (a program and its arguments) as a child process with its
# output in `log`, polling every `poll` s: it is stopped after timeout_s, or,
# with floor_gb, when available host memory falls below it. No address-space
# limit is set. Returns list(status ("ok", "failed", "stopped: memory",
# "stopped: time"), exit, seconds, peak_rss_mib (the child and its
# descendants; a container's own memory is outside this tree)).
mask_run_command <- function(command, log, timeout_s, floor_gb = NA, env = character(),
                             poll = 0.5, cidfile = NA, gpu = FALSE, gpu_poll = 2) {
  dir.create(dirname(log), recursive = TRUE, showWarnings = FALSE)
  gpu0 <- if (isTRUE(gpu)) mask_gpu_used_mib() else NA_real_
  p <- processx::process$new(command[1], command[-1], stdout = log, stderr = "2>&1",
                             env = c("current", env), cleanup_tree = TRUE)
  t0 <- Sys.time(); peak <- 0; status <- NULL
  cpeak <- NA_real_; upeak <- NA_real_; gpeak <- NA_real_; tg <- t0 - gpu_poll; amin <- NA_real_
  while (p$is_alive()) {
    rss <- tryCatch({
      h <- ps::ps_handle(p$get_pid())
      kids <- tryCatch(ps::ps_children(h, recursive = TRUE), error = function(e) list())
      sum(vapply(c(list(h), kids), function(k)
        tryCatch(ps::ps_memory_info(k)[["rss"]], error = function(e) 0), numeric(1))) / 2^20
    }, error = function(e) 0)
    peak <- max(peak, rss)
    cm <- mask_container_peak_mib(cidfile)
    if (!is.na(cm)) cpeak <- max(cpeak, cm, na.rm = TRUE)
    us <- mask_container_unreclaimable_mib(cidfile)
    if (!is.na(us)) upeak <- max(upeak, us, na.rm = TRUE)
    if (isTRUE(gpu) && as.numeric(difftime(Sys.time(), tg, units = "secs")) >= gpu_poll) {
      g <- mask_gpu_used_mib(); tg <- Sys.time()
      if (!is.na(g)) gpeak <- max(gpeak, g, na.rm = TRUE)
    }
    a <- mask_mem_available_gb()
    if (!is.na(a)) amin <- min(amin, a, na.rm = TRUE)
    if (!is.na(floor_gb) && !is.na(a) && a < floor_gb) {
      p$kill_tree(); status <- "stopped: memory"; break
    }
    if (as.numeric(difftime(Sys.time(), t0, units = "secs")) > timeout_s) {
      p$kill_tree(); status <- "stopped: time"; break
    }
    Sys.sleep(poll)
  }
  p$wait()
  ex <- p$get_exit_status()
  if (is.null(status)) status <- if (identical(ex, 0L)) "ok" else "failed"
  list(status = status, exit = ex, seconds = as.numeric(difftime(Sys.time(), t0, units = "secs")),
       peak_rss_mib = peak, container_peak_mib = cpeak, container_anon_shmem_peak_mib = upeak,
       gpu_used_before_mib = gpu0,
       gpu_peak_used_mib = gpeak, min_available_gb = amin)
}

# The memory a running container has used at most (its cgroup's memory.peak,
# under cgroup v2 with the systemd driver), in MiB; NA when the container is
# not (or no longer) running or cidfile is NA.
mask_container_peak_mib <- function(cidfile) {
  cid <- .mask_container_id(cidfile)
  if (is.na(cid)) return(NA_real_)
  f <- file.path("/sys/fs/cgroup/system.slice", paste0("docker-", cid, ".scope"),
                 c("memory.peak", "memory.current"))
  for (x in f) {
    v <- suppressWarnings(tryCatch(as.numeric(readLines(x, warn = FALSE)[1]),
                                   error = function(e) NA_real_))
    if (!is.na(v)) return(v / 2^20)
  }
  NA_real_
}

# Stops unless the GPU is idle: at most max_mib in use (the desktop holds
# about 310 MiB), checked with nvidia-smi before each container; max_mib = Inf
# skips the check (tests with a stand-in for docker).
mask_require_gpu_idle <- function(max_mib = 1024, used = mask_gpu_used_mib()) {
  if (is.infinite(max_mib)) return(invisible(NA_real_))
  if (is.na(used) || used > max_mib)
    stop("mask: the GPU has ", used, " MiB in use; at most ", max_mib, " expected",
         call. = FALSE)
  invisible(used)
}

# The --cidfile a docker command names (NA when it names none).
mask_cidfile <- function(argv) {
  i <- match("--cidfile", argv)
  if (is.na(i)) NA_character_ else argv[i + 1L]
}

# The part of a running container's memory that cannot be reclaimed without
# swap (the containers run with none): anonymous plus shared memory (/dev/shm
# among it) from its cgroup's memory.stat, in MiB; memory.peak also counts
# page cache, which the kernel drops under the cap. NA as above.
mask_container_unreclaimable_mib <- function(cidfile) {
  cid <- .mask_container_id(cidfile)
  if (is.na(cid)) return(NA_real_)
  f <- file.path("/sys/fs/cgroup/system.slice", paste0("docker-", cid, ".scope"), "memory.stat")
  if (!file.exists(f)) return(NA_real_)          # not started yet, or already removed
  x <- suppressWarnings(tryCatch(readLines(f, warn = FALSE), error = function(e) character()))
  mask_memory_stat_mib(x)
}

# The container ID a --cidfile holds; NA before docker has written it.
.mask_container_id <- function(cidfile) {
  if (is.na(cidfile) || !file.exists(cidfile)) return(NA_character_)
  cid <- suppressWarnings(tryCatch(readLines(cidfile, warn = FALSE), error = function(e) ""))
  cid <- trimws(cid[1])
  if (length(cid) != 1L || is.na(cid) || !grepl("^[0-9a-f]{12,64}$", cid)) NA_character_ else cid
}

# anon + shmem of memory.stat lines, in MiB (NA when either is absent).
mask_memory_stat_mib <- function(lines) {
  kv <- strsplit(lines, " ", fixed = TRUE)
  v <- stats::setNames(suppressWarnings(as.numeric(vapply(kv, `[`, "", 2))),
                       vapply(kv, `[`, "", 1))
  if (!all(c("anon", "shmem") %in% names(v))) return(NA_real_)
  (v[["anon"]] + v[["shmem"]]) / 2^20
}

# The memory in use on the first GPU, in MiB (NA without nvidia-smi).
mask_gpu_used_mib <- function() {
  out <- suppressWarnings(tryCatch(system2("nvidia-smi", c("--query-gpu=memory.used",
    "--format=csv,noheader,nounits"), stdout = TRUE, stderr = FALSE), error = function(e) NA))
  v <- suppressWarnings(as.numeric(out[1]))
  if (length(v) != 1L) NA_real_ else v
}

## ---- containers -----------------------------------------------------------------------------------
MASK_CONTAINER <- list(memory = "16g", shm = "8g")

# A docker command under the studies' rules: the calling user, no network,
# PYTHONDONTWRITEBYTECODE=1, a memory cap, an 8 GB /dev/shm without
# --ipc=host, every mount read-only except the run's own output directory
# (identity mounts, so paths inside equal paths outside). `docker` may name a
# stand-in program for tests.
mask_docker <- function(image, cmd, ro, rw, user, limits = MASK_CONTAINER, docker = "docker",
                        cidfile = NULL) {
  if (length(rw) != 1L) stop("mask: a container writes to one directory", call. = FALSE)
  ro <- unique(setdiff(ro, rw))
  mounts <- if (length(ro)) as.vector(rbind("-v", paste0(ro, ":", ro, ":ro"))) else character()
  cid <- if (is.null(cidfile)) character() else c("--cidfile", cidfile)
  c(docker, "run", "--rm", cid, "--network", "none", "--gpus", "all", "--user", user,
    "-e", "HOME=/tmp", "-e", "PYTHONDONTWRITEBYTECODE=1",
    "--memory", limits$memory, "--memory-swap", limits$memory, "--shm-size", limits$shm,
    mounts, "-v", paste0(rw, ":", rw), image, cmd)
}

# The calling user as uid:gid.
mask_user <- function() paste0(system2("id", "-u", stdout = TRUE), ":",
                               system2("id", "-g", stdout = TRUE))

# Copies a model checkout into a run's workspace inside its output directory
# (as the arms do: rsync without .git, data, work_dirs and __pycache__).
# prepare: NULL or list(copy_from, copy_to (absolute, or relative to out_dir)).
mask_prepare_workspace <- function(prepare, out_dir) {
  if (is.null(prepare)) return(invisible(TRUE))
  to <- if (grepl("^/", prepare$copy_to)) prepare$copy_to else file.path(out_dir, prepare$copy_to)
  st <- system2("rsync", c("-a", "--exclude=.git", "--exclude=data", "--exclude=work_dirs",
                           "--exclude=__pycache__", paste0(prepare$copy_from, "/"), paste0(to, "/")))
  if (st != 0L) stop("mask: cannot prepare ", to, call. = FALSE)
  invisible(TRUE)
}
