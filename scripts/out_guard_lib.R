# Keeps a script's output folder out of the folders it reads. Sourced by
# lead_sensitivity.R, density_windows.R and sat_semantics.R, whose inputs are
# the job directories of the paper's archive.

# The absolute path of p without symbolic links. p need not exist yet:
# normalizePath() returns such a path unchanged, also when it is relative, so
# the part that exists is resolved first and the rest one folder at a time.
real_path <- function(p) {
  if (!nzchar(p)) stop("OUT is empty", call. = FALSE)
  p <- path.expand(p); rest <- character()
  while (!file.exists(p)) { rest <- c(basename(p), rest); p <- dirname(p) }
  p <- normalizePath(p)
  for (r in rest) p <- if (r == "..") dirname(p) else if (r == ".") p else
    normalizePath(file.path(p, r), mustWork = FALSE)
  p
}

stop_if_inside <- function(out, inputs) {
  bad <- inputs[startsWith(paste0(real_path(out), "/"), paste0(normalizePath(inputs), "/"))]
  if (length(bad))
    stop("OUT must lie outside the inputs: ", paste(bad, collapse = ", "), call. = FALSE)
}
