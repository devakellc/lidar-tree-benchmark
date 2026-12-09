#!/usr/bin/env Rscript
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
suppressMessages({ library(lidR); library(lidRplugins) })
options(lidR.progress = FALSE)
source(.find("sweep_lib.R"))
source(.find("model_bench_lib.R"))

# Do the two lidRplugins detectors the benchmark has never run execute with
# the pinned packages? Calls LayerStacking() (package defaults) and lmfx()
# (with a constant 3 m window and with the CHM-VWF window function) through
# lidR::locate_trees() on frozen clips: the first tower and the first
# distributed plot of the adopted population at each site, at native density
# and at the sparsest rung. Nothing is scored and no field stem is read; the
# outcome of each call (tree tops returned, or the error message) is written
# with the package versions. See docs/fixed-window-control-protocol.md.
#   Rscript scripts/probe_lidrplugins_detectors.R [OUT=<csv>] [FROZEN_ROOT=...]
#     [RUNGS=native,1]
# OUT defaults to $CLAUDE_JOB_DIR/lidrplugins_probe.csv.
args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
d <- .job_dir()
root <- frozen_root(d, A[["FROZEN_ROOT"]])
if (!frozen_sealed(root)) stop("No sealed frozen root at ", root)
OUT <- if (is.null(A[["OUT"]])) file.path(d, "lidrplugins_probe.csv") else A[["OUT"]]
RUNGS <- strsplit(if (is.null(A[["RUNGS"]])) "native,1" else A[["RUNGS"]], ",")[[1]]
lidR::set_lidr_threads(1L)

# The detectors as lidRplugins exports them. LayerStacking() is called with its
# defaults; lmfx() has no default window.
PROBES <- list(
  list(detector = "LayerStacking", call = "LayerStacking()",
       make = function() lidRplugins::LayerStacking()),
  list(detector = "lmfx", call = "lmfx(ws = 3)",
       make = function() lidRplugins::lmfx(ws = 3)),
  list(detector = "lmfx", call = "lmfx(ws = ws_factory(0.10))",
       make = function() lidRplugins::lmfx(ws = ws_factory(0.10))))

# One call: the number of tree tops, or the error that stopped it.
probe_call <- function(las, make) {
  t0 <- proc.time()[["elapsed"]]
  r <- tryCatch({
    tt <- suppressWarnings(lidR::locate_trees(las, make()))
    list(outcome = "ran", n_tops = nrow(tt), message = "")
  }, error = function(e) list(outcome = "error", n_tops = NA_integer_,
                              message = gsub("\\s+", " ", conditionMessage(e))))
  c(r, seconds = round(proc.time()[["elapsed"]] - t0, 2))
}

pop <- read.csv(file.path(root, "population.csv"), stringsAsFactors = FALSE)
pop <- pop[pop$in_adopted, ]; pop <- pop[order(pop$site, pop$plotID), ]
cells <- do.call(rbind, lapply(split(pop, pop$site), function(x)
  do.call(rbind, lapply(c("tower", "distributed"), function(t) x[x$plotType == t, ][1, ]))))
cells <- cells[!is.na(cells$plotID), ]

rows <- list()
for (i in seq_len(nrow(cells))) for (rung in RUNGS) {
  ci <- cells[i, ]
  r <- if (rung == "native") NA else as.numeric(rung)
  cell <- frozen_clip(NULL, ci$site, ci$plotID, r, ci$easting, ci$northing, ci$core_half, root)
  if (is.null(cell)) next
  las <- readLAS(cell$normalized)
  for (p in PROBES) {
    res <- probe_call(las, p$make)
    rows[[length(rows) + 1]] <- data.frame(
      site = ci$site, plot = ci$plotID, rung = rung, points = npoints(las),
      detector = p$detector, call = p$call, outcome = res$outcome, n_tops = res$n_tops,
      seconds = res$seconds, message = res$message, stringsAsFactors = FALSE)
  }
}
out <- do.call(rbind, rows)
out$lidRplugins <- as.character(utils::packageVersion("lidRplugins"))
out$lidR <- as.character(utils::packageVersion("lidR"))
dir.create(dirname(OUT), recursive = TRUE, showWarnings = FALSE)
write.csv(out, OUT, row.names = FALSE)

cat(sprintf("lidRplugins %s, lidR %s; %d calls on %d cells\n", out$lidRplugins[1], out$lidR[1],
            nrow(out), nrow(unique(out[c("site", "plot", "rung")]))))
tab <- aggregate(points ~ call + outcome + message, out, length)
names(tab)[names(tab) == "points"] <- "calls"
print(tab, row.names = FALSE)
cat(sprintf("wrote %s\n", OUT))
