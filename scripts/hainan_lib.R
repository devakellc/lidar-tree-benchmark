# Library of the Hainan Bawangling crown-mask admission audit
# (docs/hainan-mask-audit-protocol.md is the contract): the pinned release
# files and their check, a reader for binary little-endian PLY, the reference
# audit of one plot (identifier domains, points per tree, the 1 m edge rule,
# the points labelled -1), the height-datum reading from the lowest point of
# each 5 m cell, densities, the checks of the first release version (return
# fields and which plot a file corresponds to), plot admission, method
# eligibility, and the detector-input copy of a plot (both identifier fields
# removed, a 1-based source index added) with its guarded write and read-back
# check. Added after the declaration (the protocol's Amendment 1): the label of
# each 5 m cell's lowest point, a stricter height proxy against the highest
# neighbouring cell minimum, and the edge rule's sensitivity.
#
# Fields. gt_tree_id is the reference; pred_tree_id is a model's output and is
# never scored here. The audit reads pred_tree_id only to check that it reads
# as documented (-1 or a positive whole number) and to count its distinct
# positive values. Neither field reaches a detector input.
#
# Sourced, not run. No side effects. The caller sources model_bench_lib.R
# (frozen_sha256) and newfor_lib.R (newfor_verify_raw, newfor_covered_area,
# newfor_seal, newfor_sealed) first; the detector-input functions need lidR.

## ---- constants -----------------------------------------------------------------------------
HAINAN_REF_FIELD     <- "gt_tree_id"
HAINAN_PRED_FIELD    <- "pred_tree_id"
HAINAN_ID_FIELDS     <- c(HAINAN_REF_FIELD, HAINAN_PRED_FIELD)
HAINAN_INDEX_FIELD   <- "src_index"
HAINAN_MIN_POINTS    <- 100L     # a scored reference tree has at least this many points
HAINAN_EDGE          <- 1        # m: a tree with a point this close to a side touches the edge
HAINAN_MIN_TREES     <- 30L      # admission: scored reference trees per plot, at least
HAINAN_MIN_PLOTS     <- 4L       # a comparison needs at least this many admitted plots
HAINAN_CELL          <- 5        # m: cells of the height-datum reading and the height proxy
HAINAN_GROUND_BAND   <- 0.5      # m: a cell minimum within +-this lies at ground level
HAINAN_GROUND_SHARE  <- 0.9      # share of cell minima at ground level for "height above ground"
HAINAN_DATUM_OFFSET  <- 2        # m: a plot minimum beyond +-this reads as another datum
HAINAN_SIDE_RANGE    <- c(90, 130)  # m: both sides in this range read as metres
HAINAN_NOMINAL_AREA  <- 1e4      # m2: the documented 100 m x 100 m plot
HAINAN_XYZ_SCALE     <- 1e-4     # m: coordinate scale of the detector inputs
HAINAN_V1_OVERLAP    <- 0.5      # share of the smaller rectangle for a correspondence
HAINAN_QUANTILES     <- c(0, 0.05, 0.25, 0.5, 0.75, 0.95, 1)

# The per-plot table of the data README (SylvaSeg3D, data/README.md at commit
# 9497a65, read 2026-12-07): points, reference trees, points per m2.
HAINAN_DOCUMENTED <- data.frame(
  plot = paste0("region_", 1:6),
  points = c(799994, 1061810, 1055505, 473216, 1703187, 187693),
  trees = c(179L, 221L, 156L, 126L, 226L, 117L),
  points_m2 = c(80.0, 106.2, 105.6, 47.3, 170.3, 18.8),
  stringsAsFactors = FALSE)

## ---- arguments -----------------------------------------------------------------------------
# KEY=VALUE arguments as a named list (read with A[["KEY"]]), split at the
# first "=". An argument without "=", or an unknown, repeated or empty key,
# stops instead of being ignored.
hainan_args <- function(args, known, who = "hainan") {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop(who, ": arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), known)
  if (length(bad)) stop(who, ": unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop(who, ": an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop(who, ": ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

## ---- release files -------------------------------------------------------------------------
# The download URL of one file of a Zenodo record.
hainan_download_url <- function(record, filename)
  sprintf("https://zenodo.org/api/records/%s/files/%s/content",
          format(record, scientific = FALSE, trim = TRUE), filename)

# The pinned file list: data.frame filename, version, record, bytes, md5,
# sha256 (lower case), downloaded_utc, url. Stops on a missing field, a
# duplicate file name, a checksum that is not hex, or an n_files that
# disagrees with the list.
hainan_release_files <- function(path) {
  if (!file.exists(path)) stop("hainan: file list not found: ", path, call. = FALSE)
  j <- jsonlite::read_json(path, simplifyVector = TRUE)
  f <- j$files
  need <- c("filename", "version", "record", "bytes", "md5", "sha256")
  if (!is.data.frame(f) || !all(need %in% names(f)))
    stop("hainan: ", path, ": files need ", paste(need, collapse = ", "), call. = FALSE)
  f <- data.frame(filename = as.character(f$filename), version = as.character(f$version),
                  record = as.numeric(f$record), bytes = as.numeric(f$bytes),
                  md5 = tolower(f$md5), sha256 = tolower(f$sha256),
                  downloaded_utc = if (is.null(f$downloaded_utc)) NA_character_ else
                    as.character(f$downloaded_utc),
                  stringsAsFactors = FALSE)
  if (anyNA(f$filename) || anyDuplicated(f$filename))
    stop("hainan: ", path, ": missing or duplicate file names", call. = FALSE)
  if (anyNA(f$version) || any(!grepl("^v[0-9]+$", f$version)))
    stop("hainan: ", path, ": every file needs a version such as v2", call. = FALSE)
  if (!all(grepl("^[0-9a-f]{32}$", f$md5)) || !all(grepl("^[0-9a-f]{64}$", f$sha256)))
    stop("hainan: ", path, ": every file needs an md5 and a sha256 in hex", call. = FALSE)
  if (anyNA(f$record) || anyNA(f$bytes) || any(f$bytes <= 0))
    stop("hainan: ", path, ": every file needs a record and a positive size", call. = FALSE)
  if (!is.null(j$n_files) && j$n_files != nrow(f))
    stop(sprintf("hainan: %s lists %d files but says n_files = %s", path, nrow(f),
                 format(j$n_files)), call. = FALSE)
  f$url <- hainan_download_url(f$record, f$filename)
  f
}

# Files of `files` checked under raw/<version>/: newfor_verify_raw's columns
# (present, bytes_ok, md5_ok, sha256_ok) with version, and ok when all hold.
hainan_verify <- function(raw, files) {
  out <- do.call(rbind, lapply(split(seq_len(nrow(files)), files$version), function(i) {
    v <- newfor_verify_raw(file.path(raw, files$version[i[1]]), files[i, , drop = FALSE])
    v$version <- files$version[i]
    v
  }))
  out <- out[match(files$filename, out$filename), , drop = FALSE]
  out$ok <- out$present & out$bytes_ok & out$md5_ok & out$sha256_ok
  rownames(out) <- NULL
  out
}

# "region_3_GT_Pred_RGB.ply" -> "region_3"; NA for any other name.
hainan_plot_id <- function(filename) {
  m <- regmatches(filename, regexpr("^region_[0-9]+", filename))
  out <- rep(NA_character_, length(filename))
  out[grepl("^region_[0-9]+_", filename)] <- m
  out
}

# The split a version 1 file name ends with ("train", "val" or "test"); NA
# for any other name.
hainan_v1_split <- function(filename) {
  s <- sub("^.*_(train|val|test)\\.ply$", "\\1", filename)
  ifelse(grepl("_(train|val|test)\\.ply$", filename), s, NA_character_)
}

## ---- PLY -----------------------------------------------------------------------------------
# PLY scalar types (with the numbered aliases) -> canonical name, and sizes.
.HAINAN_PLY_TYPE <- c(char = "char", int8 = "char", uchar = "uchar", uint8 = "uchar",
                      short = "short", int16 = "short", ushort = "ushort", uint16 = "ushort",
                      int = "int", int32 = "int", uint = "uint", uint32 = "uint",
                      float = "float", float32 = "float", double = "double",
                      float64 = "double")
.HAINAN_PLY_SIZE <- c(char = 1L, uchar = 1L, short = 2L, ushort = 2L, int = 4L, uint = 4L,
                      float = 4L, double = 8L)

# The header of a PLY file: list(format, format_version, comments (comment and
# obj_info lines), elements (data.frame name, count), vertex (data.frame name,
# type as written, type (canonical), size, offset in the row), row_bytes,
# body_start (0-based byte offset of the body), n (vertex count)). Stops when
# the file is not PLY, has no vertex element, or its vertex element is not the
# first element or holds a list property (the body offset of the vertices
# would then be unknown).
hainan_ply_header <- function(path) {
  if (!file.exists(path)) stop("hainan: no file ", path, call. = FALSE)
  con <- file(path, "rb"); on.exit(close(con))
  head <- readBin(con, "raw", n = min(65536L, file.size(path)))
  if (length(head) < 4L || !identical(rawToChar(head[1:3]), "ply"))
    stop("hainan: ", basename(path), " is not a PLY file", call. = FALSE)
  # The first "end_header" at the start of a line, followed by \n or \r\n; the
  # search never decodes bytes of the binary body.
  pat <- charToRaw("end_header"); body_start <- NA_integer_
  for (i in which(head == pat[1])) {
    j <- i + length(pat) - 1L
    if (j + 1L > length(head) || !all(head[i:j] == pat)) next
    if (i > 1L && head[i - 1L] != as.raw(10L)) next
    k <- j + 1L
    if (head[k] == as.raw(13L) && k + 1L <= length(head)) k <- k + 1L
    if (head[k] == as.raw(10L)) { body_start <- k; break }
  }
  if (is.na(body_start))
    stop("hainan: ", basename(path), ": no end_header within 64 kB", call. = FALSE)
  lines <- sub("\r$", "", strsplit(rawToChar(head[seq_len(body_start)]), "\n", fixed = TRUE)[[1]])
  fmt <- strsplit(grep("^format ", lines, value = TRUE)[1], " +")[[1]]
  if (length(fmt) < 3L || is.na(fmt[1])) stop("hainan: ", basename(path), ": no format line",
                                             call. = FALSE)
  comments <- sub("^(comment|obj_info) ?", "", grep("^(comment|obj_info)", lines, value = TRUE))
  el <- data.frame(name = character(), count = numeric(), stringsAsFactors = FALSE)
  props <- list(); cur <- NA_character_
  for (ln in lines) {
    w <- strsplit(trimws(ln), " +")[[1]]
    if (w[1] == "element") {
      el[nrow(el) + 1L, ] <- list(w[2], as.numeric(w[3])); cur <- w[2]
    } else if (w[1] == "property") {
      props[[length(props) + 1L]] <- data.frame(element = cur, list = w[2] == "list",
                                                written = if (w[2] == "list") "list" else w[2],
                                                name = w[length(w)], stringsAsFactors = FALSE)
    }
  }
  if (!nrow(el) || el$name[1] != "vertex")
    stop("hainan: ", basename(path), ": the first element must be vertex", call. = FALSE)
  p <- do.call(rbind, props)
  v <- p[p$element == "vertex", , drop = FALSE]
  if (!nrow(v) || any(v$list))
    stop("hainan: ", basename(path), ": the vertex element needs scalar properties only",
         call. = FALSE)
  v$type <- unname(.HAINAN_PLY_TYPE[v$written])
  if (anyNA(v$type)) stop("hainan: ", basename(path), ": unknown property type ",
                          paste(v$written[is.na(v$type)], collapse = ", "), call. = FALSE)
  v$size <- unname(.HAINAN_PLY_SIZE[v$type])
  v$offset <- cumsum(c(0L, v$size))[seq_len(nrow(v))]
  v <- v[, c("name", "written", "type", "size", "offset")]
  rownames(v) <- NULL
  list(format = fmt[2], format_version = fmt[3], comments = comments, elements = el,
       vertex = v, row_bytes = sum(v$size), body_start = body_start, n = el$count[1])
}

# One column of bytes (n values of `size` bytes, point after point) -> numbers.
.hainan_decode <- function(bytes, type, n) switch(type,
  char   = readBin(bytes, "integer", n, size = 1L, signed = TRUE),
  uchar  = as.integer(bytes),
  short  = readBin(bytes, "integer", n, size = 2L, endian = "little", signed = TRUE),
  ushort = readBin(bytes, "integer", n, size = 2L, endian = "little", signed = FALSE),
  int    = readBin(bytes, "integer", n, size = 4L, endian = "little"),
  uint   = { v <- as.numeric(readBin(bytes, "integer", n, size = 4L, endian = "little"))
             ifelse(v < 0, v + 4294967296, v) },
  float  = readBin(bytes, "double", n, size = 4L, endian = "little"),
  double = readBin(bytes, "double", n, size = 8L, endian = "little"),
  stop("hainan: unsupported PLY type ", type, call. = FALSE))

# The vertex properties `fields` (all when NULL) of a binary little-endian PLY
# as a data.frame, in file order; attr(, "ply_types") holds each column's type
# as written. Stops on another format, an unknown field, or a body shorter
# than the header declares.
hainan_read_ply <- function(path, fields = NULL, header = hainan_ply_header(path)) {
  h <- header
  if (h$format != "binary_little_endian")
    stop("hainan: ", basename(path), ": only binary_little_endian is read, not ", h$format,
         call. = FALSE)
  v <- h$vertex
  if (is.null(fields)) fields <- v$name
  miss <- setdiff(fields, v$name)
  if (length(miss)) stop("hainan: ", basename(path), " has no field ",
                         paste(miss, collapse = ", "), call. = FALSE)
  n <- h$n; need <- n * h$row_bytes
  if (file.size(path) - h$body_start < need)
    stop(sprintf("hainan: %s: the body holds %.0f bytes, the header declares %.0f",
                 basename(path), file.size(path) - h$body_start, need), call. = FALSE)
  con <- file(path, "rb"); on.exit(close(con))
  seek(con, h$body_start)
  body <- matrix(readBin(con, "raw", n = need), nrow = h$row_bytes)   # one column per point
  out <- lapply(fields, function(f) {
    k <- which(v$name == f)[1]
    rows <- v$offset[k] + seq_len(v$size[k])
    .hainan_decode(as.vector(body[rows, , drop = FALSE]), v$type[k], n)
  })
  df <- as.data.frame(stats::setNames(out, fields), check.names = FALSE,
                      stringsAsFactors = FALSE)
  attr(df, "ply_types") <- stats::setNames(v$written[match(fields, v$name)], fields)
  df
}

## ---- identifiers and reference trees --------------------------------------------------------
# The domain of one identifier field: n points, n_neg1 (value -1), n_positive
# (points with a positive whole value), n_ids (distinct positive values),
# n_other (any other value: zero, below -1, fractional or missing) and ok
# (n_other == 0).
hainan_id_check <- function(v) {
  v <- as.numeric(v)
  neg1 <- !is.na(v) & v == -1
  pos <- !is.na(v) & v > 0 & v == floor(v)
  data.frame(n = length(v), n_neg1 = sum(neg1), n_positive = sum(pos),
             n_ids = length(unique(v[pos])), n_other = sum(!(neg1 | pos)),
             ok = all(neg1 | pos))
}

# The bounding rectangle of the points: c(xmin, xmax, ymin, ymax).
hainan_bbox <- function(x, y) c(xmin = min(x), xmax = max(x), ymin = min(y), ymax = max(y))

# TRUE for points `edge` metres or less from a side of the rectangle bbox.
hainan_near_edge <- function(x, y, bbox, edge = HAINAN_EDGE)
  (x - bbox[["xmin"]] <= edge) | (bbox[["xmax"]] - x <= edge) |
  (y - bbox[["ymin"]] <= edge) | (bbox[["ymax"]] - y <= edge)

# One row per reference tree (positive id): tree_id, n_points, touches_edge
# (a point `edge` m or less from a side of bbox, the plot's rectangle by
# default) and scored (at least min_points points and not touching the edge).
hainan_tree_table <- function(x, y, id, bbox = hainan_bbox(x, y), edge = HAINAN_EDGE,
                              min_points = HAINAN_MIN_POINTS) {
  pos <- !is.na(id) & id > 0
  if (!any(pos)) return(data.frame(tree_id = numeric(), n_points = integer(),
                                   touches_edge = logical(), scored = logical()))
  near <- hainan_near_edge(x[pos], y[pos], bbox, edge)
  dt <- data.table::data.table(id = id[pos], near = near)
  t <- dt[, list(n_points = .N, touches_edge = any(near)), by = "id"]
  data.table::setorderv(t, "id")
  data.frame(tree_id = t$id, n_points = as.integer(t$n_points), touches_edge = t$touches_edge,
             scored = t$n_points >= min_points & !t$touches_edge)
}

## ---- cells, heights and density -------------------------------------------------------------
# The cell of each point on a grid of `cell` m from the rectangle's corner,
# as list(ix, iy) (0-based). Points on the far sides fall in the last cell.
hainan_cells <- function(x, y, bbox, cell = HAINAN_CELL) {
  nx <- max(1L, as.integer(ceiling((bbox[["xmax"]] - bbox[["xmin"]]) / cell)))
  ny <- max(1L, as.integer(ceiling((bbox[["ymax"]] - bbox[["ymin"]]) / cell)))
  list(ix = pmin(as.integer(floor((x - bbox[["xmin"]]) / cell)), nx - 1L),
       iy = pmin(as.integer(floor((y - bbox[["ymin"]]) / cell)), ny - 1L))
}

# The lowest point of every cell that holds points: data.frame ix, iy, n, zmin.
hainan_cell_minima <- function(x, y, z, bbox = hainan_bbox(x, y), cell = HAINAN_CELL) {
  k <- hainan_cells(x, y, bbox, cell)
  dt <- data.table::data.table(ix = k$ix, iy = k$iy, z = z)
  m <- dt[, list(n = .N, zmin = min(z)), by = c("ix", "iy")]
  data.table::setorderv(m, c("iy", "ix"))
  data.frame(ix = m$ix, iy = m$iy, n = as.integer(m$n), zmin = m$zmin)
}

# Each point's height above the lowest point of its cell: a proxy for height
# above ground, not a terrain model.
hainan_height_above_cell_min <- function(x, y, z, bbox = hainan_bbox(x, y),
                                         cell = HAINAN_CELL) {
  k <- hainan_cells(x, y, bbox, cell)
  key <- k$iy * 1e6 + k$ix
  z - stats::ave(z, key, FUN = min)
}

# The height-datum reading of a plot from its lowest point zmin and its cell
# minima, the protocol's rules applied in the order written:
# "height above ground" when at least `share` of the cell minima lie within
# +-band of 0; else "elevation or another datum" when zmin lies beyond
# +-offset; else "not established". Returns list(reading, share_at_ground).
hainan_z_reading <- function(zmin, cell_zmin, band = HAINAN_GROUND_BAND,
                             share = HAINAN_GROUND_SHARE, offset = HAINAN_DATUM_OFFSET) {
  at0 <- if (length(cell_zmin)) mean(abs(cell_zmin) <= band) else NA_real_
  reading <- if (!is.na(at0) && at0 >= share) "height above ground" else
    if (zmin < -offset || zmin > offset) "elevation or another datum" else "not established"
  list(reading = reading, share_at_ground = at0)
}

# "metres" when both sides of the rectangle lie in `range` (inclusive), else
# "not established".
hainan_units_reading <- function(bbox, range = HAINAN_SIDE_RANGE) {
  sides <- c(bbox[["xmax"]] - bbox[["xmin"]], bbox[["ymax"]] - bbox[["ymin"]])
  if (all(sides >= range[1] & sides <= range[2])) "metres" else "not established"
}

# Named quantiles (q0, q5, ..., q100) of v; NA when v is empty.
hainan_quantiles <- function(v, probs = HAINAN_QUANTILES) {
  nm <- paste0("q", round(100 * probs))
  if (!length(v)) return(stats::setNames(rep(NA_real_, length(probs)), nm))
  stats::setNames(as.numeric(stats::quantile(v, probs, names = FALSE, type = 7)), nm)
}

# Points per m2 over the rectangle, the convex hull and the nominal area.
hainan_density <- function(n, bbox, hull_area, nominal = HAINAN_NOMINAL_AREA) {
  rect <- (bbox[["xmax"]] - bbox[["xmin"]]) * (bbox[["ymax"]] - bbox[["ymin"]])
  c(rect_m2 = rect, hull_m2 = hull_area, per_m2_rect = n / rect, per_m2_hull = n / hull_area,
    per_m2_nominal = n / nominal)
}

## ---- ground points and the edge (added after the declaration, Amendment 1) ----------------
# Thresholds of the edge sensitivity (m) and the height above which a point is
# taken to lie off the ground (m).
HAINAN_EDGE_STEPS  <- c(0.01, 0.1, 0.5, 1, 2, 3)
HAINAN_OFF_GROUND  <- 2
HAINAN_CROP_LINE   <- 0.01    # m: a tree this close to a side reaches the crop line

# The lowest point of every occupied cell with that point's label: data.frame
# ix, iy, n, zmin, low_label (the label of the cell's lowest point; on a tie in
# z, the first such point in file order).
hainan_cell_lowest <- function(x, y, z, label, bbox = hainan_bbox(x, y), cell = HAINAN_CELL) {
  k <- hainan_cells(x, y, bbox, cell)
  dt <- data.table::data.table(ix = k$ix, iy = k$iy, z = z, label = label, row = seq_along(z))
  data.table::setorderv(dt, c("iy", "ix", "z", "row"))
  m <- dt[, list(n = .N, zmin = z[1L], low_label = label[1L]), by = c("ix", "iy")]
  data.table::setorderv(m, c("iy", "ix"))
  data.frame(ix = m$ix, iy = m$iy, n = as.integer(m$n), zmin = m$zmin, low_label = m$low_label)
}

# For each cell of `cells` (ix, iy, zmin), the highest cell minimum among the
# occupied cells of its 3 x 3 neighbourhood, itself included.
hainan_neighbour_max <- function(cells) {
  key <- function(ix, iy) paste(ix, iy)
  zmin <- stats::setNames(cells$zmin, key(cells$ix, cells$iy))
  off <- expand.grid(dx = -1:1, dy = -1:1)
  nb <- vapply(seq_len(nrow(off)), function(j)
    unname(zmin[key(cells$ix + off$dx[j], cells$iy + off$dy[j])]), numeric(nrow(cells)))
  if (!is.matrix(nb)) nb <- matrix(nb, nrow = nrow(cells))
  apply(nb, 1L, max, na.rm = TRUE)
}

# Each point's height above the highest cell minimum of its cell's 3 x 3
# neighbourhood: a stricter proxy for height above ground than the cell's own
# minimum on sloping ground.
hainan_height_above_neighbour_max <- function(x, y, z, bbox = hainan_bbox(x, y),
                                              cell = HAINAN_CELL) {
  cm <- hainan_cell_minima(x, y, z, bbox, cell)
  mx <- hainan_neighbour_max(cm)
  k <- hainan_cells(x, y, bbox, cell)
  z - mx[match(paste(k$ix, k$iy), paste(cm$ix, cm$iy))]
}

# The absolute differences between the minima of side-by-side cells (east and
# north neighbours): how far the lowest point rises over one cell on this ground.
hainan_adjacent_rise <- function(cells) {
  key <- paste(cells$ix, cells$iy)
  e <- match(paste(cells$ix + 1L, cells$iy), key)
  n <- match(paste(cells$ix, cells$iy + 1L), key)
  d <- c(abs(cells$zmin - cells$zmin[e]), abs(cells$zmin - cells$zmin[n]))
  d[!is.na(d)]
}

# Each reference tree's smallest distance (m) from a side of the rectangle:
# data.frame tree_id, n_points, min_edge_distance.
hainan_tree_edge_distance <- function(x, y, id, bbox = hainan_bbox(x, y)) {
  pos <- !is.na(id) & id > 0
  d <- pmin(x - bbox[["xmin"]], bbox[["xmax"]] - x, y - bbox[["ymin"]], bbox[["ymax"]] - y)
  dt <- data.table::data.table(id = id[pos], d = d[pos])
  t <- dt[, list(n_points = .N, min_edge_distance = min(d)), by = "id"]
  data.table::setorderv(t, "id")
  data.frame(tree_id = t$id, n_points = as.integer(t$n_points),
             min_edge_distance = t$min_edge_distance)
}

# The edge rule at each distance of `steps`: data.frame edge_m, n_edge,
# n_scored (at least min_points points and farther than edge_m from every side).
hainan_edge_sensitivity <- function(dist, steps = HAINAN_EDGE_STEPS,
                                    min_points = HAINAN_MIN_POINTS) {
  data.frame(edge_m = steps,
             n_edge = vapply(steps, function(e) sum(dist$min_edge_distance <= e), integer(1)),
             n_scored = vapply(steps, function(e)
               sum(dist$min_edge_distance > e & dist$n_points >= min_points), integer(1)))
}

## ---- version 1 files -------------------------------------------------------------------------
# A field name reduced for matching: lower case, no "scalar" prefix, letters
# and digits only ("scalar_Return_Number" -> "returnnumber").
.hainan_norm_name <- function(x) gsub("[^a-z0-9]", "", sub("^scalar_?", "", tolower(x)))

# The return fields of a header's vertex properties: list(return_number,
# number_of_returns), each the field's name or NA. Matched on the reduced
# names "returnnumber" and "numberofreturns" only.
hainan_return_fields <- function(names) {
  k <- .hainan_norm_name(names)
  pick <- function(want) { i <- which(k == want); if (length(i)) names[i[1]] else NA_character_ }
  list(return_number = pick("returnnumber"), number_of_returns = pick("numberofreturns"))
}

# Verified returns: both fields present and 1 <= return number <= number of
# returns on every point.
hainan_returns_verified <- function(rn, nr) {
  if (is.null(rn) || is.null(nr) || !length(rn)) return(FALSE)
  ok <- !is.na(rn) & !is.na(nr) & rn >= 1 & rn <= nr
  all(ok)
}

# The share of the smaller rectangle that two rectangles (c(xmin, xmax, ymin,
# ymax)) share.
hainan_rect_overlap <- function(a, b) {
  w <- min(a[["xmax"]], b[["xmax"]]) - max(a[["xmin"]], b[["xmin"]])
  h <- min(a[["ymax"]], b[["ymax"]]) - max(a[["ymin"]], b[["ymin"]])
  if (w <= 0 || h <= 0) return(0)
  area <- function(r) (r[["xmax"]] - r[["xmin"]]) * (r[["ymax"]] - r[["ymin"]])
  w * h / min(area(a), area(b))
}

# For each rectangle of `from` (a list of bboxes), the name of the rectangle of
# `to` (a named list) it overlaps most, when that overlap is at least
# min_share of the smaller rectangle: data.frame from, to (NA when none),
# share (the best overlap).
hainan_correspond <- function(from, to, min_share = HAINAN_V1_OVERLAP) {
  rows <- lapply(names(from), function(f) {
    s <- vapply(to, function(t) hainan_rect_overlap(from[[f]], t), numeric(1))
    best <- if (length(s)) which.max(s) else integer()
    sh <- if (length(best)) s[[best]] else 0
    data.frame(from = f, to = if (length(best) && sh >= min_share) names(to)[best] else
      NA_character_, share = sh, stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

## ---- admission -----------------------------------------------------------------------------
# The three admission rules of one plot and the decision.
hainan_admission <- function(file_ok, ids_ok, n_scored, min_trees = HAINAN_MIN_TREES)
  data.frame(rule_file = isTRUE(file_ok), rule_identifiers = isTRUE(ids_ok),
             rule_trees = isTRUE(n_scored >= min_trees),
             admitted = isTRUE(file_ok) && isTRUE(ids_ok) && isTRUE(n_scored >= min_trees))

## ---- methods and eligibility ----------------------------------------------------------------
# What each method's driver requires (docs/hainan-mask-audit-protocol.md,
# section Eligibility by method, as amended by its Amendment 1). first_returns:
# settings, seeds or input filter depend on first returns; agl: needs heights
# above ground (agl_reason says why); ground_class: needs ground points
# classified (class 2); masks: the driver gives point masks; checkpoint: the
# key of its learned checkpoint in the exposure table (NA for training-free
# methods); no_note: a method-specific remark on a "no"; caveat: a known risk
# that does not change the reading.
HAINAN_METHODS <- data.frame(
  method = c("CHM-VWF", "multichm", "lmfauto", "Li 2012", "AMS3D", "ptrees", "Treeiso",
             "SAM2Point", "SegmentAnyTree", "ForestFormer3D", "TreeisoNet", "ForestMamba"),
  driver = c("sweep_lib.R detect_lasr", "detect_lidrplugins_sweep.R det_multichm",
             "detect_lidrplugins_sweep.R det_lmfauto", "detect_li2012_native.R det_li2012",
             "detect_ams3d_sweep.R det_ams3d", "detect_lidrplugins_sweep.R det_ptrees",
             "detect_treeiso_sweep.R with external/treeiso/run_treeiso.py",
             "detect_sam2point_sweep.R", "detect_segmentanytree_sweep.R",
             "detect_forestformer3d_sweep.R", "detect_treeisonet_sweep.R",
             "detect_forestmamba_sweep.R"),
  first_returns = c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE,
                    FALSE),
  agl = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, TRUE, TRUE),
  ground_class = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE,
                   FALSE),
  intensity = FALSE,
  masks = c(FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE),
  checkpoint = c(NA, NA, NA, NA, NA, NA, NA, "sam2point", "segmentanytree", "forestformer3d",
                 "treeisonet", "forestmamba"),
  agl_reason = c("its 2 m minimum height is read on the normalised clip",
                 "it runs on the normalised clip", "it runs on the normalised clip",
                 "its 2 m minimum height is read on the normalised clip",
                 "it takes its input as normalised and segments above 2 m",
                 "its 2 m minimum height is read on the normalised clip", NA,
                 "it segments the normalised clip", NA, NA,
                 "it reads the normalised clip and cuts masks at 2 m",
                 paste("it reads staged z as height: its canopy-peak queries keep peaks of at",
                       "least 1.5 m and search a window that grows with height (0.25 h^0.5 m),",
                       "and its decoder orders queries vertically; without a ground class its",
                       "heights count from the plot's lowest point")),
  no_note = c(NA, NA, NA, NA, NA, NA, NA,
              "it is prompted with the baseline's tree tops, and the baseline is not eligible",
              NA, NA, NA, NA),
  caveat = c(NA, NA, NA, NA, NA, NA,
             paste("designed for dense terrestrial and drone scanning (driver comment); its",
                   "final merge compares each segment's lowest elevation with its neighbours'",
                   "in absolute z, so on slopes the terrain's rise enters that comparison;",
                   "how that behaves on plots with tens of metres of relief was not tested"),
             NA, NA,
             paste("its driver runs each plot as one scene shifted by its lowest z; how that",
                   "behaves on plots with tens of metres of relief was not tested"),
             NA, NA),
  developed_on = c("NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne at native density (median 9.8 first returns per m2)",
                   "NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne, 0.6 to 9.8 first returns per m2 (core medians)",
                   "NEON airborne at native density, seeded by CHM-VWF",
                   "drone and mobile scanning, with copies thinned to 10 to 1,000 points per m2",
                   "FOR-instanceV2: drone, mobile and terrestrial scanning; its FOR-instance plots hold 498 to 9,529 points per m2, and the density of its other parts is not stated",
                   "drone scanning of about 1,160 points per m2",
                   "FOR-instanceV2: drone, mobile and terrestrial scanning; its FOR-instance plots hold 498 to 9,529 points per m2, and the density of its other parts is not stated"),
  stringsAsFactors = FALSE)

.HAINAN_RANK <- c(yes = 0L, deviation = 1L, no = 2L)

# Eligibility of each method (rows of `methods`) under the protocol's six
# rules as amended. returns_source: a source with verified returns exists for
# every admitted plot; agl_all: z reads as height above ground on every
# admitted plot; ground_class_all: every admitted plot has a ground class;
# source_note: what the audit found about ground points, stated in the
# condition of a heights or ground deviation (NULL for none); density: the
# admitted plots' range of points per m2 (c(lo, hi)), only recorded; exposure:
# named character, checkpoint key -> "listed", "not listed" or "could not be
# established". Returns one row per method with the outcome of each rule
# ("yes", "deviation", "no"), the reading (the most restrictive outcome), the
# reasons, the condition attached to a deviation reading (empty otherwise) and
# any caveat.
hainan_eligibility <- function(methods, returns_source, agl_all, density, exposure,
                               ground_class_all = FALSE, source_note = NULL) {
  rows <- lapply(seq_len(nrow(methods)), function(i) {
    m <- methods[i, ]
    why <- character()
    r1 <- if (!m$first_returns) "yes" else if (isTRUE(returns_source)) "deviation" else "no"
    if (r1 == "no") why <- c(why, paste("its settings, seeds or input filter depend on first",
                                        "returns, and no source with verified returns exists"))
    if (r1 == "deviation") why <- c(why, "first returns must come from the source with returns")
    need_h <- isTRUE(m$agl) && !isTRUE(agl_all)
    need_g <- isTRUE(m$ground_class) && !isTRUE(ground_class_all)
    r2 <- if (need_h || need_g) "deviation" else "yes"
    if (need_h) why <- c(why, paste0("it needs heights above ground",
                                     if (is.na(m$agl_reason)) "" else paste0(" (", m$agl_reason, ")"),
                                     ", so a terrain model would have to be derived from the points"))
    if (need_g) why <- c(why, paste("its runner removes ground points by class 2 before",
                                    "segmenting and these files carry no class, so ground would",
                                    "have to be classified from the points"))
    r3 <- "yes"     # no driver reads intensity
    r4 <- if (isTRUE(m$masks)) "yes" else "no"
    if (r4 == "no") why <- c(why, "its driver gives tree tops, not point masks")
    if (!is.na(m$no_note)) why <- c(why, m$no_note)
    r5 <- "yes"     # density outside the development range is recorded only
    ex <- if (is.na(m$checkpoint)) NA_character_ else unname(exposure[m$checkpoint])
    r6 <- if (!is.na(ex) && ex == "listed") "no" else "yes"
    if (r6 == "no") why <- c(why, "its checkpoint's training list names Hainan")
    out <- c(r1, r2, r3, r4, r5, r6)
    reading <- names(.HAINAN_RANK)[max(.HAINAN_RANK[out]) + 1L]
    # A deviation reading under rule 2 holds only if the terrain or ground
    # source it needs can be obtained.
    cond <- if (reading == "deviation" && r2 == "deviation")
      paste0("conditional on a ", if (need_h) "terrain" else "ground", " source",
             if (is.null(source_note)) "" else paste0(": ", source_note)) else ""
    data.frame(method = m$method, rule_returns = r1, rule_heights = r2, rule_intensity = r3,
               rule_masks = r4, rule_density = r5, rule_exposure = r6,
               eligibility = c(yes = "yes", deviation = "only with a stated deviation",
                               no = "no")[[reading]],
               reason = if (length(why)) paste(why, collapse = "; ") else
                 "the release supplies what its driver reads",
               condition = cond,
               caveat = if (is.na(m$caveat)) "" else m$caveat,
               density_note = sprintf("plots hold %.1f to %.1f points per m2 (all points); set up or trained on %s",
                                      density[1], density[2], m$developed_on),
               exposure = if (is.na(ex)) "no checkpoint" else ex,
               stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

## ---- detector inputs ------------------------------------------------------------------------
# Coordinates snapped to the grid of `scale` from `offset`.
.hainan_snap <- function(v, offset, scale) offset + round((v - offset) / scale) * scale

# The extra-attribute description of src_index; LAS allows 32 characters.
HAINAN_INDEX_DESC <- "1-based source PLY row"

# The detector-input LAS of one plot from its source points `d` (columns x,
# y, z and, when present, red, green, blue; `types` the PLY types of the
# colour columns): coordinates at `scale` from offsets at the source minima
# (offset = "min", the default since Amendment 1; the sealed root of
# 7 December 2026 was written with offset = "floor", the whole metre below,
# which moves coordinates by up to half the scale because the source lies on a
# grid that is not aligned with whole metres), colour stored with 8 bits
# multiplied by 257, ReturnNumber, NumberOfReturns, Classification and
# Intensity 0 (unknown), and src_index = 1..n as an extra attribute.
# Identifier fields of `d` are never copied. Returns list(las, offset,
# colour_factor).
hainan_input_las <- function(d, types = attr(d, "ply_types"), scale = HAINAN_XYZ_SCALE,
                             offset = c("min", "floor")) {
  offset <- match.arg(offset)
  n <- nrow(d)
  off <- c(min(d$x), min(d$y), min(d$z))
  if (offset == "floor") off <- floor(off)
  out <- data.frame(X = .hainan_snap(d$x, off[1], scale), Y = .hainan_snap(d$y, off[2], scale),
                    Z = .hainan_snap(d$z, off[3], scale))
  out$ReturnNumber <- rep(0L, n); out$NumberOfReturns <- rep(0L, n)
  out$Classification <- rep(0L, n); out$Intensity <- rep(0L, n)
  factor <- NA_integer_
  if (all(c("red", "green", "blue") %in% names(d))) {
    eight <- all(types[c("red", "green", "blue")] %in% c("uchar", "uint8"))
    factor <- if (eight) 257L else 1L
    out$R <- as.integer(d$red) * factor; out$G <- as.integer(d$green) * factor
    out$B <- as.integer(d$blue) * factor
  }
  # LASheader guesses a scale from the data and may warn about it; the scale
  # and offsets are set explicitly on the next lines.
  h <- withCallingHandlers(lidR::LASheader(out), warning = function(w)
    if (grepl("scale factor of .* was infered", conditionMessage(w))) invokeRestart("muffleWarning"))
  for (a in c("X", "Y", "Z")) h@PHB[[paste(a, "scale factor")]] <- scale
  h@PHB[["X offset"]] <- off[1]; h@PHB[["Y offset"]] <- off[2]; h@PHB[["Z offset"]] <- off[3]
  las <- suppressWarnings(lidR::LAS(out, h, check = FALSE))
  # rlas 1.9.2 writes R's compact sequences (seq_len, 1:n, seq_along) wrongly
  # as extra attributes; the arithmetic below makes an ordinary vector, and
  # hainan_write_las and hainan_check_input stop on the defect if it returns.
  idx <- seq_len(n) + 0L
  las <- lidR::add_lasattribute(las, idx, HAINAN_INDEX_FIELD, HAINAN_INDEX_DESC)
  list(las = las, offset = off, colour_factor = factor)
}

# writeLAS with its warnings left visible, except rlas's "subscript out of
# bounds" warning, which it gives once for every point after the first when it
# writes a compact sequence as an extra attribute. That warning is recorded and
# muffled inside the writer, so the writer finishes and closes the file; the
# file is then deleted and the write stops.
hainan_write_las <- function(las, path) {
  bad <- character()
  withCallingHandlers(lidR::writeLAS(las, path), warning = function(w) {
    if (grepl("subscript out of bounds", conditionMessage(w), fixed = TRUE)) {
      bad <<- c(bad, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  })
  if (length(bad)) {
    unlink(path)
    stop(sprintf(paste("hainan: rlas wrote an extra attribute wrongly (%d warnings, the first:",
                       "%s); materialise compact sequences before add_lasattribute"),
                 length(bad), bad[1]), call. = FALSE)
  }
  invisible(path)
}

# readLAS of a detector input with only the two expected warnings muffled:
# return number and number of returns are 0 by design.
.hainan_read_input <- function(path)
  withCallingHandlers(lidR::readLAS(path), warning = function(w) {
    if (grepl("(a return number|a number of returns) equal to 0", conditionMessage(w)))
      invokeRestart("muffleWarning")
  })

# Reads a written detector input back and checks it against its source
# points d: no identifier field, the point count, src_index 1..n in order,
# coordinates within scale / 2 (with 1e-9 m of rounding slack), colour
# reproduced, and return, class and intensity fields 0. Returns list(ok,
# problems, max_coord_error).
hainan_check_input <- function(path, d, colour_factor = NA_integer_, scale = HAINAN_XYZ_SCALE) {
  b <- .hainan_read_input(path)
  p <- character()
  if (any(HAINAN_ID_FIELDS %in% names(b@data)))
    p <- c(p, "an identifier field is present")
  if (lidR::npoints(b) != nrow(d)) p <- c(p, "the point count differs")
  if (!HAINAN_INDEX_FIELD %in% names(b@data)) p <- c(p, "src_index is missing") else
    if (lidR::npoints(b) == nrow(d) && !all(b@data[[HAINAN_INDEX_FIELD]] == seq_len(nrow(d))))
      p <- c(p, "src_index is not 1..n in order")
  err <- NA_real_
  if (lidR::npoints(b) == nrow(d)) {
    err <- max(abs(b$X - d$x), abs(b$Y - d$y), abs(b$Z - d$z))
    if (err > scale / 2 + 1e-9) p <- c(p, sprintf("a coordinate moved by %.6f m", err))
    if (!is.na(colour_factor) && !all(b$R == d$red * colour_factor & b$G == d$green * colour_factor &
                                      b$B == d$blue * colour_factor))
      p <- c(p, "colour differs")
    if (any(b$ReturnNumber != 0L) || any(b$NumberOfReturns != 0L) || any(b$Classification != 0L) ||
        any(b$Intensity != 0L))
      p <- c(p, "return, class or intensity fields are not 0")
  }
  list(ok = !length(p), problems = p, max_coord_error = err)
}
