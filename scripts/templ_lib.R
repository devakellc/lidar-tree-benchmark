# Library of the TEMPL airborne crown-label audit
# (docs/templ-crown-audit-protocol.md is the contract): the catalogue's file
# list, the release archive's central directory read by range requests, the
# pinned file list and its checks, the field tables and the per-tree files, the
# identifier join across platforms, the plot centre and its checks, the map of
# every per-tree point to rows of the airborne cloud, the per-plot counts, the
# stem-slice offsets, the admission rules and the inputs each method needs.
#
# Geometry. The release has no table of plot centres; every cloud was clipped
# to a 25 m radius around the centre, so the centre is the midpoint of the
# airborne cloud's X and Y ranges. The core is the 16 m inventory radius, the
# context the 25 m clip; distances are horizontal and a boundary distance is
# inside (templ_in_core). A reference tree has an airborne label and a field
# position in the core.
#
# The map. Cloud rows with the same stored X, Y and Z integers form one group;
# a tree point maps to a group, and every row of the group takes the group's
# claims. Exact: the group's coordinates rounded to the file's precision d (its
# largest number of decimals) equal the point's, and exactly one group has
# those rounded coordinates. Otherwise the nearest group in 3-D within
# TEMPL_NN_TOL, unless two groups tie at the least distance (within
# TEMPL_TIE_TOL; distances are computed in grid units relative to the header
# offset, so their rounding error is at most about 5e-10 m, half the spacing
# of doubles at northings near 4.48e6 m). A group is claimed
# by every tree with a point mapped to it. Ambiguous: rows claimed by two or
# more trees, and tree points that match no row; the ambiguous share divides
# them by (rows claimed by at least one tree + unmatched tree points).
#
# Sourced, not run. No side effects. The caller attaches nothing; lidR,
# data.table, digest, jsonlite and curl are called with their namespaces.

## ---- constants -----------------------------------------------------------------------------
TEMPL_DOI           <- "10.4231/5DGX-DP81"
TEMPL_PLOTS         <- c("4D06", "4D07", "4D08", "4D09", "4D11", "4D12", "4D13", "4D14", "4D15")
TEMPL_STAC_COLLECTION <- "https://stac.d2s.org/api/v1/collections/templ"
TEMPL_STAC_ITEMS    <- "https://stac.d2s.org/api/v1/collections/templ/items?limit=100"
TEMPL_FILE_BASE     <- "https://stac.d2s.org/templ/"
TEMPL_ARCHIVE_URL   <- "https://stac.d2s.org/templ/CFI_Plots.zip"
TEMPL_ARCHIVE_ROOT  <- "CFI_Plots/"   # prefix of every member in the archive
TEMPL_CORE_R        <- 16       # m, inventory radius
TEMPL_CONTEXT_R     <- 25       # m, radius of the clip
TEMPL_DISC_TOL      <- 0.05     # m a point may lie beyond the context radius
TEMPL_CENTRE_TOL    <- 0.10     # m between the airborne centre and the drone box centre
TEMPL_NN_TOL        <- 0.001    # m, nearest-neighbour step of the map
TEMPL_TIE_TOL       <- 1e-8     # m: distances closer than this are a tie. They are computed in
                                # grid units relative to the header offset (templ_map_points),
                                # so each carries at most about 5e-10 m of rounding error and two
                                # equal distances differ by at most about 1e-9 m; 1e-8 m leaves
                                # headroom, far below the 1.003 mm closest second row of the data
TEMPL_CANOPY_Z      <- 2        # m above ground: canopy at or above
TEMPL_MAX_AMBIGUOUS <- 0.01     # admission: ambiguous share, at most
TEMPL_MIN_TREES     <- 6        # admission: reference trees, at least
TEMPL_MIN_PLOTS     <- 6        # a later comparison needs at least this many admitted plots
TEMPL_STEM_SLICE    <- c(1, 2)  # m above ground, the paper's stem slice
TEMPL_STEM_MIN_ROWS <- 3L
TEMPL_NOISE_CLASSES <- c(7L, 18L)
TEMPL_MAX_DECIMALS  <- 9L       # rounding keys stay exact in doubles up to here
TEMPL_SNAG_CODE     <- "SNS"
TEMPL_RING_BREAKS   <- c(0, 8, 12, 14, 16, 20, 25.05)   # m, rings of the unlabelled canopy share
TEMPL_CORE_TOLS     <- c(0.1, 1)  # m, core-membership sensitivity (not declared)
TEMPL_SHIFT_MAX     <- 2          # m: stem-slice offsets above this are left out of a plot's shift
# The cloth filter's settings: the declared run uses lidR's defaults
# (csf() and classify_ground(last_returns = TRUE)); the other three are
# sensitivity runs, not the declared method.
TEMPL_GROUND_VARIANTS <- data.frame(
  variant = c("declared", "last_false", "slope", "slope_last_false"),
  sloop_smooth = c(FALSE, FALSE, TRUE, TRUE), last_returns = c(TRUE, FALSE, TRUE, FALSE),
  stringsAsFactors = FALSE)

## ---- catalogue -------------------------------------------------------------------------------
# Every asset of the catalogue's items (jsonlite::fromJSON(..., simplifyVector =
# FALSE) of the items response): data.frame item, plot, method, key, href, path
# (href relative to TEMPL_FILE_BASE), bytes (NA when not given). Stops when an
# href lies outside TEMPL_FILE_BASE.
templ_stac_assets <- function(items) {
  rows <- list()
  for (f in items$features) {
    for (k in names(f$assets)) {
      a <- f$assets[[k]]
      href <- a$href
      if (!startsWith(href, TEMPL_FILE_BASE))
        stop("templ: asset outside ", TEMPL_FILE_BASE, ": ", href, call. = FALSE)
      rows[[length(rows) + 1L]] <- data.frame(
        item = f$id, plot = if (is.null(f$properties$plot_id)) NA_character_ else
          f$properties$plot_id,
        method = if (is.null(f$properties$acquisition_method)) NA_character_ else
          f$properties$acquisition_method,
        key = k, href = href, path = substring(href, nchar(TEMPL_FILE_BASE) + 1L),
        bytes = if (is.null(a[["file:size"]])) NA_real_ else as.numeric(a[["file:size"]]),
        stringsAsFactors = FALSE)
    }
  }
  if (!length(rows)) stop("templ: the catalogue lists no assets", call. = FALSE)
  do.call(rbind, rows)
}

# The files the audit needs (protocol, Download): per plot the airborne cloud,
# its per-tree files and the field table, sorted by path.
templ_audit_assets <- function(assets) {
  keep <- grepl("-als$", assets$item) | grepl("-field-inventory$", assets$item)
  a <- assets[keep, , drop = FALSE]
  a[order(a$path), , drop = FALSE]
}

# The midpoint of an item's catalogue bounding box (proj:bbox, 2-D or 3-D):
# c(x, y), or NULL when the item or its box is absent.
templ_item_bbox_centre <- function(items, item_id) {
  for (f in items$features) if (identical(f$id, item_id)) {
    b <- unlist(f$properties[["proj:bbox"]])
    if (length(b) == 4L) return(c(x = (b[1] + b[3]) / 2, y = (b[2] + b[4]) / 2))
    if (length(b) == 6L) return(c(x = (b[1] + b[4]) / 2, y = (b[2] + b[5]) / 2))
    return(NULL)
  }
  NULL
}

## ---- zip central directory -------------------------------------------------------------------
# Little-endian unsigned integers of a raw vector at 1-based position p, as
# doubles (a 64-bit value is exact below 2^53).
.templ_u16 <- function(r, p) as.numeric(r[p]) + 256 * as.numeric(r[p + 1L])
.templ_u32 <- function(r, p) .templ_u16(r, p) + 65536 * .templ_u16(r, p + 2L)
.templ_u64 <- function(r, p) .templ_u32(r, p) + 2^32 * .templ_u32(r, p + 4L)

# Last occurrence of a 4-byte signature in r (1-based), or 0.
.templ_rfind <- function(r, sig) {
  n <- length(r)
  if (n < 4L) return(0L)
  cand <- which(r[seq_len(n - 3L)] == sig[1])
  for (i in rev(cand)) if (all(r[i + 1:3] == sig[2:4])) return(i)
  0L
}

.TEMPL_SIG_EOCD    <- as.raw(c(0x50, 0x4b, 0x05, 0x06))
.TEMPL_SIG_Z64LOC  <- as.raw(c(0x50, 0x4b, 0x06, 0x07))
.TEMPL_SIG_Z64EOCD <- as.raw(c(0x50, 0x4b, 0x06, 0x06))
.TEMPL_SIG_CD      <- as.raw(c(0x50, 0x4b, 0x01, 0x02))

# Where the central directory of an archive lies. tail: the archive's last
# bytes; tail_start: the 0-based offset of tail[1] in the archive. Returns
# list(n, cd_size, cd_offset) from the end record, and zip64_offset (the 0-based
# offset of the zip64 end record, NA when there is none). With a zip64 end
# record, the caller reads it (templ_zip_end64) for the true values.
templ_zip_end <- function(tail, tail_start) {
  i <- .templ_rfind(tail, .TEMPL_SIG_EOCD)
  if (!i) stop("templ: no end-of-central-directory record in the archive's tail", call. = FALSE)
  out <- list(n = .templ_u16(tail, i + 10L), cd_size = .templ_u32(tail, i + 12L),
              cd_offset = .templ_u32(tail, i + 16L), zip64_offset = NA_real_)
  j <- i - 20L
  if (j >= 1L && all(tail[j + 0:3] == .TEMPL_SIG_Z64LOC))
    out$zip64_offset <- .templ_u64(tail, j + 8L)
  out
}

# The zip64 end record (its first 56 bytes): list(n, cd_size, cd_offset).
templ_zip_end64 <- function(r) {
  if (length(r) < 56L || !all(r[1:4] == .TEMPL_SIG_Z64EOCD))
    stop("templ: not a zip64 end-of-central-directory record", call. = FALSE)
  list(n = .templ_u64(r, 33L), cd_size = .templ_u64(r, 41L), cd_offset = .templ_u64(r, 49L))
}

# The entries of a central directory (raw): data.frame name, bytes,
# compressed, crc32 (8 lower-case hex digits), method, date (YYYY-MM-DD),
# offset (0-based offset of the local header). Zip64 sizes and offsets are read
# from the extra field (id 1) where the 32-bit fields hold 0xFFFFFFFF.
templ_zip_parse_cd <- function(cd) {
  out <- list(); p <- 1L; n <- length(cd); full <- 2^32 - 1
  while (p + 45L <= n && all(cd[p + 0:3] == .TEMPL_SIG_CD)) {
    nlen <- .templ_u16(cd, p + 28L); xlen <- .templ_u16(cd, p + 30L)
    clen <- .templ_u16(cd, p + 32L)
    usize <- .templ_u32(cd, p + 24L); csize <- .templ_u32(cd, p + 20L)
    off <- .templ_u32(cd, p + 42L)
    name <- rawToChar(cd[p + 46L + seq_len(nlen) - 1L])
    Encoding(name) <- "UTF-8"
    if (xlen > 0) {
      ex <- cd[p + 46L + nlen + seq_len(xlen) - 1L]; q <- 1L
      while (q + 3L <= length(ex)) {
        hid <- .templ_u16(ex, q); hlen <- .templ_u16(ex, q + 2L); k <- q + 4L
        if (hid == 1) {
          if (usize == full) { usize <- .templ_u64(ex, k); k <- k + 8L }
          if (csize == full) { csize <- .templ_u64(ex, k); k <- k + 8L }
          if (off == full) { off <- .templ_u64(ex, k); k <- k + 8L }
        }
        q <- q + 4L + as.integer(hlen)
      }
    }
    dd <- .templ_u16(cd, p + 14L)
    out[[length(out) + 1L]] <- data.frame(
      name = name, bytes = usize, compressed = csize,
      crc32 = paste(rev(as.character(cd[p + 16:19])), collapse = ""),
      method = .templ_u16(cd, p + 10L),
      date = sprintf("%04d-%02d-%02d", 1980 + dd %/% 512, (dd %/% 32) %% 16, dd %% 32),
      offset = off, stringsAsFactors = FALSE)
    p <- p + 46L + as.integer(nlen + xlen + clen)
  }
  if (!length(out)) stop("templ: the central directory holds no entries", call. = FALSE)
  do.call(rbind, out)
}

# The archive's member list read by range requests: fetch(from, to) returns
# the bytes from..to (0-based, inclusive) of an archive of `total` bytes.
# Reads the last min(total, 1 MiB) bytes, the zip64 end record if any, then the
# central directory; stops when its entry count differs from the end record's.
templ_zip_listing <- function(fetch, total) {
  tl <- min(total, 2^20)
  tail <- fetch(total - tl, total - 1)
  e <- templ_zip_end(tail, total - tl)
  if (!is.na(e$zip64_offset)) e <- templ_zip_end64(fetch(e$zip64_offset, e$zip64_offset + 55))
  cd <- fetch(e$cd_offset, e$cd_offset + e$cd_size - 1)
  lst <- templ_zip_parse_cd(cd)
  if (nrow(lst) != e$n)
    stop(sprintf("templ: the central directory lists %d entries, its end record %s",
                 nrow(lst), format(e$n)), call. = FALSE)
  lst
}

## ---- pinned files ----------------------------------------------------------------------------
# CRC-32 of a file as 8 lower-case hex digits (NA when absent).
templ_crc32 <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  h <- digest::digest(file = path, algo = "crc32")
  formatC(h, width = 8, flag = "0")
}

# The pinned file list (docs/templ-release-files.json): data.frame path, bytes,
# crc32, sha256 (lower case). Stops on missing fields, duplicate paths, a path
# that leaves its folder, or checksums that are not hex of the right length.
templ_release_files <- function(path) {
  if (!file.exists(path)) stop("templ: file list not found: ", path, call. = FALSE)
  j <- jsonlite::read_json(path, simplifyVector = TRUE)
  f <- j$files
  need <- c("path", "bytes", "crc32", "sha256")
  if (!is.data.frame(f) || !all(need %in% names(f)))
    stop("templ: ", path, ": files need ", paste(need, collapse = ", "), call. = FALSE)
  f <- data.frame(path = as.character(f$path), bytes = as.numeric(f$bytes),
                  crc32 = tolower(f$crc32), sha256 = tolower(f$sha256), stringsAsFactors = FALSE)
  if (anyNA(f$path) || anyDuplicated(f$path))
    stop("templ: ", path, ": missing or duplicate paths", call. = FALSE)
  if (any(grepl("(^|/)\\.\\.(/|$)", f$path) | startsWith(f$path, "/")))
    stop("templ: ", path, ": a path leaves the release folder", call. = FALSE)
  if (!all(grepl("^[0-9a-f]{8}$", f$crc32)) || !all(grepl("^[0-9a-f]{64}$", f$sha256)))
    stop("templ: ", path, ": every file needs a crc32 and a sha256 in hex", call. = FALSE)
  if (!is.null(j$n_files) && j$n_files != nrow(f))
    stop(sprintf("templ: %s lists %d files but says n_files = %s", path, nrow(f),
                 format(j$n_files)), call. = FALSE)
  f
}

# Checks files (rows of templ_release_files) under raw_dir: data.frame path,
# present, bytes_ok, crc32_ok, sha256_ok (all FALSE for an absent file).
templ_verify_raw <- function(raw_dir, files) {
  p <- file.path(raw_dir, files$path)
  present <- file.exists(p) & !dir.exists(p)
  bytes <- ifelse(present, file.size(p), NA_real_)
  crc <- vapply(seq_along(p), function(i) if (present[i]) templ_crc32(p[i]) else
    NA_character_, character(1))
  sha <- vapply(seq_along(p), function(i) if (present[i])
    digest::digest(file = p[i], algo = "sha256") else NA_character_, character(1))
  eq <- function(a, b) present & !is.na(a) & !is.na(b) & a == b
  data.frame(path = files$path, present = present, bytes_ok = eq(bytes, files$bytes),
             crc32_ok = eq(crc, files$crc32), sha256_ok = eq(sha, files$sha256),
             stringsAsFactors = FALSE)
}

## ---- identifiers -----------------------------------------------------------------------------
# Plot and tree of per-tree file names ("4D06_01.xyz", "4D11_14.mat", with or
# without folders): data.frame plot, tree (integer); NA for a name that does not
# fit <plot>_<digits>.<ext>.
templ_tree_name <- function(x) {
  b <- basename(x)
  ok <- grepl("^[0-9A-Za-z]+_[0-9]+\\.[A-Za-z]+$", b)
  tree <- rep(NA_integer_, length(b))
  tree[ok] <- as.integer(sub("^[^_]+_([0-9]+)\\..*$", "\\1", b[ok]))
  data.frame(plot = ifelse(ok, sub("_.*$", "", b), NA_character_), tree = tree,
             stringsAsFactors = FALSE)
}

# Platform of an archive member's path (relative to the release root, e.g.
# "4D06/Point_cloud/ALS/Individual_Trees/4D06_01.xyz"): "als", "uls", "bls_e2",
# "bls_hovermap", "qsm", or NA for anything that is not a per-tree file.
templ_member_platform <- function(path) {
  out <- rep(NA_character_, length(path))
  out[grepl("/Point_cloud/ALS/Individual_Trees/[^/]+\\.xyz$", path)] <- "als"
  out[grepl("/Point_cloud/ULS/Individual_Trees/[^/]+\\.xyz$", path)] <- "uls"
  out[grepl("/Point_cloud/BLS/E2_HDL32/Individual_Trees/[^/]+\\.xyz$", path)] <- "bls_e2"
  out[grepl("/Point_cloud/BLS/Hovermap_STX/Individual_Trees/[^/]+\\.xyz$", path)] <- "bls_hovermap"
  out[grepl("/QSM/BLS/E2_HDL32/SmartQSM/[^/]+\\.mat$", path)] <- "qsm"
  out
}

TEMPL_PLATFORMS <- c("als", "uls", "bls_e2", "bls_hovermap", "qsm")

# One field table: data.frame plot, tree, dbh_cm, species, E, N. Stops when a
# column is missing, a tree tag is not a whole number or repeats, or a plot id
# differs from `plot`.
templ_read_field <- function(path, plot) {
  d <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                       strip.white = TRUE)
  need <- c("plot_id", "tree_tag", "field_dbh_cm", "species_common_name_code", "X", "Y")
  miss <- setdiff(need, names(d))
  if (length(miss)) stop("templ: ", basename(path), " lacks ", paste(miss, collapse = ", "),
                         call. = FALSE)
  tag <- suppressWarnings(as.numeric(d$tree_tag))
  if (anyNA(tag) || any(tag != round(tag)))
    stop("templ: ", basename(path), ": tree_tag must be whole numbers", call. = FALSE)
  if (anyDuplicated(tag)) stop("templ: ", basename(path), ": repeated tree_tag", call. = FALSE)
  if (any(as.character(d$plot_id) != plot))
    stop("templ: ", basename(path), ": plot_id is not ", plot, call. = FALSE)
  data.frame(plot = plot, tree = as.integer(tag), dbh_cm = as.numeric(d$field_dbh_cm),
             species = as.character(d$species_common_name_code), E = as.numeric(d$X),
             N = as.numeric(d$Y), stringsAsFactors = FALSE)
}

# The join of field rows and per-tree files across platforms. field: rows of
# templ_read_field; members: archive member paths relative to the release root.
# One row per (plot, tree) found anywhere: in_field, one logical column per
# platform, felled (in the field table, no airborne file) and no_field (files
# without a field row).
templ_join <- function(field, members) {
  plat <- templ_member_platform(members)
  m <- members[!is.na(plat)]; plat <- plat[!is.na(plat)]
  id <- templ_tree_name(m)
  files <- data.frame(plot = id$plot, tree = id$tree, platform = plat, stringsAsFactors = FALSE)
  if (anyNA(files$tree)) stop("templ: per-tree file names that do not parse: ",
                              paste(m[is.na(id$tree)], collapse = ", "), call. = FALSE)
  keys <- unique(rbind(field[, c("plot", "tree")], files[, c("plot", "tree")]))
  keys <- keys[order(keys$plot, keys$tree), , drop = FALSE]
  k <- paste(keys$plot, keys$tree)
  out <- data.frame(plot = keys$plot, tree = keys$tree,
                    in_field = k %in% paste(field$plot, field$tree), stringsAsFactors = FALSE)
  for (p in TEMPL_PLATFORMS)
    out[[p]] <- k %in% paste(files$plot, files$tree)[files$platform == p]
  out$felled <- out$in_field & !out$als
  out$no_field <- !out$in_field
  rownames(out) <- NULL
  out
}

## ---- per-tree files --------------------------------------------------------------------------
# Number of decimals of numeric strings (0 without a point); NA for a string in
# exponent notation.
templ_decimals <- function(s) {
  d <- ifelse(grepl("\\.", s), nchar(sub("^[^.]*\\.", "", s)), 0L)
  d[grepl("[eE]", s)] <- NA_integer_
  as.integer(d)
}

# One per-tree file: list(xyz = data.table X, Y, Z; d = its precision, the
# largest number of decimals among the coordinate fields, NA when exponent
# notation occurs; n_skipped = lines whose first three fields are not numbers;
# n_cols = fields per line; n_duplicate = points whose X, Y and Z repeat an
# earlier point of the same file, which the map sends to the same row). Fields
# are separated by spaces, tabs, commas or semicolons.
templ_read_xyz <- function(path) {
  ln <- trimws(readLines(path, warn = FALSE))
  ln <- ln[nzchar(ln)]
  if (!length(ln))
    return(list(xyz = data.table::data.table(X = numeric(), Y = numeric(), Z = numeric()),
                d = NA_integer_, n_skipped = 0L, n_cols = 0L, n_duplicate = 0L))
  cols <- data.table::tstrsplit(ln, "[[:space:],;]+", perl = TRUE, fill = NA_character_)
  while (length(cols) < 3L) cols[[length(cols) + 1L]] <- rep(NA_character_, length(ln))
  num <- lapply(cols[1:3], function(s) suppressWarnings(as.numeric(s)))
  ok <- !is.na(num[[1]]) & !is.na(num[[2]]) & !is.na(num[[3]])
  nf <- Reduce(`+`, lapply(cols, function(s) !is.na(s)))
  dec <- unlist(lapply(cols[1:3], function(s) templ_decimals(s[ok])))
  xyz <- data.table::data.table(X = num[[1]][ok], Y = num[[2]][ok], Z = num[[3]][ok])
  list(xyz = xyz, d = if (!any(ok) || anyNA(dec)) NA_integer_ else max(dec),
       n_skipped = sum(!ok), n_cols = if (any(ok)) max(nf[ok]) else 0L,
       n_duplicate = sum(duplicated(xyz)))
}

# Whether horizontal distances lie in a circle of radius r widened by tol;
# a distance on the boundary is inside. tol = 0 is the declared core.
templ_in_core <- function(dist, r = TEMPL_CORE_R, tol = 0) !is.na(dist) & dist <= r + tol

## ---- plot centre -----------------------------------------------------------------------------
# The plot centre from the airborne cloud: the midpoint of its X and Y ranges,
# and the horizontal distance of its farthest point from that centre.
templ_centre <- function(x, y) {
  cx <- (min(x) + max(x)) / 2; cy <- (min(y) + max(y)) / 2
  list(x = cx, y = cy, max_dist = sqrt(max((x - cx)^2 + (y - cy)^2)))
}

## ---- source-point map ------------------------------------------------------------------------
# Rounding keys of coordinates at d decimals (exact integers in doubles).
.templ_key <- function(v, d) round(v * 10^d)

# The map of per-tree points to cloud rows (see the header).
#   cloud: data.frame or data.table X, Y, Z (decoded coordinates, one row per
#          point record, in file order);
#   scale, offset: the cloud header's c(x, y, z) scale factors and offsets;
#   trees: list of list(tree = <integer id>, xyz = data.table X, Y, Z, d = <int>).
# Returns list(
#   points = data.table tree, i (point index in its file), status ("exact",
#            "nearest", "unmatched"), gid (NA when unmatched), dist (m; NA when
#            unmatched), second (m: for points sent to the nearest-neighbour
#            step, the distance to the second-nearest group in the searched
#            cells, which always include every group within tol; NA otherwise),
#   rows   = data.table row, gid, n_claims (trees claiming the row's group), tree
#            (the claiming tree when n_claims == 1, else NA),
#   n_dup_rows = rows in groups of two or more).
templ_map_points <- function(cloud, scale, offset, trees, tol = TEMPL_NN_TOL) {
  stopifnot(length(scale) == 3L, length(offset) == 3L)
  ix <- round((cloud$X - offset[1]) / scale[1]); iy <- round((cloud$Y - offset[2]) / scale[2])
  iz <- round((cloud$Z - offset[3]) / scale[3])
  R <- data.table::data.table(row = seq_along(ix), ix = ix, iy = iy, iz = iz)
  G <- unique(R[, list(ix, iy, iz)])
  G[, gid := seq_len(.N)]
  R <- G[R, on = c("ix", "iy", "iz")]
  data.table::setorderv(R, "row")
  G[, `:=`(gx = offset[1] + ix * scale[1], gy = offset[2] + iy * scale[2],
           gz = offset[3] + iz * scale[3])]
  gsize <- R[, .N, by = gid]
  n_dup_rows <- sum(gsize$N[gsize$N > 1L])
  # nearest-neighbour cells of the groups, in coordinates relative to the
  # header offset (ix * scale is exact to about 1e-12 m)
  G[, `:=`(cx = floor(ix * scale[1] / tol), cy = floor(iy * scale[2] / tol),
           cz = floor(iz * scale[3] / tol))]
  # a tree point in grid units relative to the offset; subtracting the offset
  # from a coordinate of the same magnitude is exact, so the only error is the
  # coordinate's own representation, at most about 5e-10 m (half the spacing of
  # doubles at northings near 4.48e6 m)
  rel <- function(v, k) (v - offset[k]) / scale[k]
  data.table::setkeyv(G, c("cx", "cy", "cz"))
  keycache <- list()
  P <- list()
  for (t in trees) {
    xyz <- data.table::as.data.table(t$xyz)
    n <- nrow(xyz)
    st <- rep("unmatched", n); gid <- rep(NA_integer_, n); dist <- rep(NA_real_, n)
    second <- rep(NA_real_, n)
    if (n == 0L) { P[[length(P) + 1L]] <- data.table::data.table(
      tree = integer(), i = integer(), status = character(), gid = integer(), dist = numeric(),
      second = numeric())
      next }
    ux <- rel(xyz$X, 1L); uy <- rel(xyz$Y, 2L); uz <- rel(xyz$Z, 3L)
    d <- t$d
    if (!is.na(d)) {
      d <- min(as.integer(d), TEMPL_MAX_DECIMALS)
      kc <- as.character(d)
      if (is.null(keycache[[kc]])) {
        K <- G[, list(kx = .templ_key(gx, d), ky = .templ_key(gy, d), kz = .templ_key(gz, d), gid)]
        K <- K[, list(gid = gid[1L], n = .N), by = c("kx", "ky", "kz")]
        keycache[[kc]] <- K
      }
      K <- keycache[[kc]]
      Q <- data.table::data.table(i = seq_len(n), kx = .templ_key(xyz$X, d),
                                  ky = .templ_key(xyz$Y, d), kz = .templ_key(xyz$Z, d))
      hit <- K[Q, on = c("kx", "ky", "kz")]
      hit <- hit[!is.na(gid) & n == 1L]
      if (nrow(hit)) {
        st[hit$i] <- "exact"; gid[hit$i] <- hit$gid
        g <- G[match(hit$gid, G$gid)]
        dist[hit$i] <- sqrt(((ux[hit$i] - g$ix) * scale[1])^2 + ((uy[hit$i] - g$iy) * scale[2])^2 +
                              ((uz[hit$i] - g$iz) * scale[3])^2)
      }
    }
    rest <- which(st == "unmatched")
    if (length(rest)) {
      q <- data.table::data.table(i = rest, ux = ux[rest], uy = uy[rest], uz = uz[rest])
      q[, `:=`(cx0 = floor(ux * scale[1] / tol), cy0 = floor(uy * scale[2] / tol),
               cz0 = floor(uz * scale[3] / tol))]
      cand <- list()
      for (a in -1:1) for (b in -1:1) for (cc in -1:1) {
        qq <- q[, list(i, ux, uy, uz, cx = cx0 + a, cy = cy0 + b, cz = cz0 + cc)]
        h <- G[qq, on = c("cx", "cy", "cz"), nomatch = NULL,
               list(i, gid, d = sqrt(((ux - ix) * scale[1])^2 + ((uy - iy) * scale[2])^2 +
                                       ((uz - iz) * scale[3])^2))]
        if (nrow(h)) cand[[length(cand) + 1L]] <- h
      }
      if (length(cand)) {
        C <- data.table::rbindlist(cand)
        S2 <- C[, list(second = if (.N >= 2L) sort(d, partial = 2L)[2L] else NA_real_), by = i]
        second[S2$i] <- S2$second
        C <- C[d <= tol + TEMPL_TIE_TOL]
        if (nrow(C)) {
          C <- C[, list(dmin = min(d), gid = gid[which.min(d)],
                        ties = sum(d - min(d) <= TEMPL_TIE_TOL)), by = i]
          C <- C[ties == 1L]
          st[C$i] <- "nearest"; gid[C$i] <- C$gid; dist[C$i] <- C$dmin
        }
      }
    }
    P[[length(P) + 1L]] <- data.table::data.table(tree = as.integer(t$tree), i = seq_len(n),
                                                  status = st, gid = gid, dist = dist,
                                                  second = second)
  }
  P <- data.table::rbindlist(P)
  claims <- unique(P[!is.na(gid), list(gid, tree)])
  cl <- claims[, list(n_claims = .N, tree = if (.N == 1L) tree[1L] else NA_integer_), by = gid]
  rows <- cl[R[, list(row, gid)], on = "gid"]
  rows[is.na(n_claims), n_claims := 0L]
  data.table::setorderv(rows, "row")
  list(points = P, rows = rows[, list(row, gid, n_claims, tree)], n_dup_rows = n_dup_rows)
}

## ---- per-plot counts -------------------------------------------------------------------------
# The plot's counts (protocol, Source-point map and Scoring geometry). map:
# templ_map_points(); cloud: data.frame X, Y, hag (height above ground), first
# (logical: return number 1), excluded (logical: noise class or withheld), one
# row per point record in map order; centre: list(x, y); reference: tree ids of
# the plot's reference. Returns a one-row data.frame.
templ_plot_counts <- function(map, cloud, centre, reference, core_r = TEMPL_CORE_R,
                              context_r = TEMPL_CONTEXT_R, canopy_z = TEMPL_CANOPY_Z) {
  rows <- map$rows; P <- map$points
  stopifnot(nrow(rows) == nrow(cloud))
  r <- sqrt((cloud$X - centre$x)^2 + (cloud$Y - centre$y)^2)
  core <- templ_in_core(r, core_r); ctx <- templ_in_core(r, context_r)
  ok <- !cloud$excluded
  canopy <- !is.na(cloud$hag) & cloud$hag >= canopy_z
  low <- !is.na(cloud$hag) & cloud$hag < canopy_z
  one <- rows$n_claims == 1L; several <- rows$n_claims >= 2L; none <- rows$n_claims == 0L
  ref_row <- one & rows$tree %in% reference
  n_unm <- sum(P$status == "unmatched")
  amb <- sum(several) + n_unm; den <- sum(one | several) + n_unm
  area <- pi * core_r^2
  n_core_canopy <- sum(core & ok & canopy)
  data.frame(
    n_rows = nrow(cloud), n_context = sum(ctx), n_beyond_context = sum(!ctx),
    n_dup_rows = map$n_dup_rows, n_excluded = sum(!ok), n_no_height = sum(ok & is.na(cloud$hag)),
    n_tree_files = length(unique(P$tree)), n_tree_points = nrow(P),
    n_exact = sum(P$status == "exact"), n_nearest = sum(P$status == "nearest"),
    max_match_dist_m = if (any(!is.na(P$dist))) max(P$dist, na.rm = TRUE) else NA_real_,
    min_second_dist_m = if (any(!is.na(P$second))) min(P$second, na.rm = TRUE) else NA_real_,
    n_unmatched = n_unm, rows_one_tree = sum(one), rows_several = sum(several),
    unlabelled_below2 = sum(none & ok & low), unlabelled_2plus = sum(none & ok & canopy),
    n_ambiguous = amb, ambiguous_share = if (den > 0) amb / den else NA_real_,
    core_area_m2 = area, n_core = sum(core & ok), n_core_first = sum(core & ok & cloud$first),
    pdens_core = sum(core & ok) / area, frdens_core = sum(core & ok & cloud$first) / area,
    n_core_canopy = n_core_canopy,
    core_canopy_reference = sum(core & ok & canopy & ref_row),
    core_canopy_other_tree = sum(core & ok & canopy & one & !ref_row),
    core_canopy_several = sum(core & ok & canopy & several),
    core_canopy_unlabelled = sum(core & ok & canopy & none),
    unlabelled_canopy_share = if (n_core_canopy > 0)
      sum(core & ok & canopy & none) / n_core_canopy else NA_real_,
    reference_rows = sum(ref_row),
    reference_rows_outside_core = sum(ref_row & !core),
    reference_outside_share = if (sum(ref_row) > 0) sum(ref_row & !core) / sum(ref_row) else
      NA_real_,
    stringsAsFactors = FALSE)
}

# Per tree of the map: points in its file by status, rows claimed alone and
# shared (and in all), labelled rows in the core, its labels' lowest, median
# and highest point above ground over the rows it claims alone, and the X and Y
# extent of every row it claims (LiDAR-derived, descriptive). cloud as for
# templ_plot_counts.
templ_tree_counts <- function(map, cloud, centre, core_r = TEMPL_CORE_R) {
  P <- map$points; rows <- map$rows
  r <- sqrt((cloud$X - centre$x)^2 + (cloud$Y - centre$y)^2)
  pt <- P[, list(n_points = .N, n_exact = sum(status == "exact"),
                 n_nearest = sum(status == "nearest"), n_unmatched = sum(status == "unmatched")),
          by = tree]
  claims <- unique(P[!is.na(gid), list(gid, tree)])
  R <- data.table::data.table(row = rows$row, gid = rows$gid, n_claims = rows$n_claims,
                              core = templ_in_core(r, core_r), hag = cloud$hag, X = cloud$X,
                              Y = cloud$Y)
  RC <- claims[R, on = "gid", allow.cartesian = TRUE, nomatch = NULL]
  rc <- RC[, list(rows_alone = sum(n_claims == 1L), rows_shared = sum(n_claims >= 2L),
                  rows_total = .N, rows_alone_core = sum(n_claims == 1L & core),
                  label_base_m = suppressWarnings(min(hag[n_claims == 1L], na.rm = TRUE)),
                  label_median_m = if (any(n_claims == 1L))
                    stats::median(hag[n_claims == 1L], na.rm = TRUE) else NA_real_,
                  label_top_m = suppressWarnings(max(hag[n_claims == 1L], na.rm = TRUE)),
                  label_extent_x_m = diff(range(X)), label_extent_y_m = diff(range(Y))),
           by = tree]
  rc[!is.finite(label_base_m), label_base_m := NA_real_]
  rc[!is.finite(label_top_m), label_top_m := NA_real_]
  out <- rc[pt, on = "tree"]
  for (k in c("rows_alone", "rows_shared", "rows_total", "rows_alone_core"))
    out[is.na(get(k)), (k) := 0L]
  as.data.frame(out[order(tree)])
}

# Horizontal offset from each tree's field position to the median position of
# its own labelled rows (claimed by it alone) between TEMPL_STEM_SLICE above
# ground; NA below TEMPL_STEM_MIN_ROWS such rows. field: data.frame tree, E, N.
# Returns tree, n_slice, slice_x, slice_y (the median position), dx, dy (slice
# minus field) and stem_offset_m.
templ_stem_offsets <- function(map, cloud, field, slice = TEMPL_STEM_SLICE,
                               min_rows = TEMPL_STEM_MIN_ROWS) {
  rows <- map$rows
  inslice <- rows$n_claims == 1L & !is.na(cloud$hag) & cloud$hag >= slice[1] &
    cloud$hag <= slice[2] & !cloud$excluded
  S <- data.table::data.table(tree = rows$tree[inslice], X = cloud$X[inslice], Y = cloud$Y[inslice])
  m <- S[, list(n_slice = .N, sx = stats::median(X), sy = stats::median(Y)), by = tree]
  out <- data.frame(tree = field$tree, n_slice = 0L, slice_x = NA_real_, slice_y = NA_real_,
                    dx = NA_real_, dy = NA_real_, stem_offset_m = NA_real_)
  k <- match(field$tree, m$tree)
  has <- !is.na(k)
  out$n_slice[has] <- m$n_slice[k[has]]
  use <- has & out$n_slice >= min_rows
  out$slice_x[use] <- m$sx[k[use]]; out$slice_y[use] <- m$sy[k[use]]
  out$dx[use] <- m$sx[k[use]] - field$E[use]; out$dy[use] <- m$sy[k[use]] - field$N[use]
  out$stem_offset_m[use] <- sqrt(out$dx[use]^2 + out$dy[use]^2)
  out
}

# A plot's shift from field positions to stem slices (descriptive; no position
# is moved): over the trees with a stem-slice offset of at most max_offset m,
# the mean and median of dx and dy, their standard deviations, and the median
# distance of each tree's offset from the plot's mean offset (the residual).
# so: rows of templ_stem_offsets.
templ_stem_shift <- function(so, max_offset = TEMPL_SHIFT_MAX) {
  u <- so[!is.na(so$stem_offset_m) & so$stem_offset_m <= max_offset, , drop = FALSE]
  n <- nrow(u)
  mx <- if (n) mean(u$dx) else NA_real_; my <- if (n) mean(u$dy) else NA_real_
  data.frame(n = n, n_left_out = sum(!is.na(so$stem_offset_m) & so$stem_offset_m > max_offset),
             mean_dx = mx, mean_dy = my,
             median_dx = if (n) stats::median(u$dx) else NA_real_,
             median_dy = if (n) stats::median(u$dy) else NA_real_,
             sd_dx = if (n > 1) stats::sd(u$dx) else NA_real_,
             sd_dy = if (n > 1) stats::sd(u$dy) else NA_real_,
             median_offset = if (n) stats::median(u$stem_offset_m) else NA_real_,
             median_residual = if (n) stats::median(sqrt((u$dx - mx)^2 + (u$dy - my)^2)) else
               NA_real_)
}

# The pooled shift over several plots: as templ_stem_shift, except that the
# residual of each tree is its distance from its own plot's mean offset. so:
# rows with plot, dx, dy, stem_offset_m.
templ_stem_shift_pooled <- function(so, max_offset = TEMPL_SHIFT_MAX) {
  u <- so[!is.na(so$stem_offset_m) & so$stem_offset_m <= max_offset, , drop = FALSE]
  out <- templ_stem_shift(so, max_offset)
  if (nrow(u)) {
    mx <- stats::ave(u$dx, u$plot); my <- stats::ave(u$dy, u$plot)
    out$median_residual <- stats::median(sqrt((u$dx - mx)^2 + (u$dy - my)^2))
  }
  out
}

# The unlabelled share of canopy rows (height at or above canopy_z, not
# excluded) by ring of horizontal distance from the centre; rings are closed
# on the right and the first includes the centre. Returns ring, r_from, r_to,
# n_canopy, n_unlabelled, share.
templ_ring_shares <- function(map, cloud, centre, breaks = TEMPL_RING_BREAKS,
                              canopy_z = TEMPL_CANOPY_Z) {
  r <- sqrt((cloud$X - centre$x)^2 + (cloud$Y - centre$y)^2)
  can <- !cloud$excluded & !is.na(cloud$hag) & cloud$hag >= canopy_z
  k <- cut(r, breaks, right = TRUE, include.lowest = TRUE)
  none <- map$rows$n_claims == 0L
  out <- do.call(rbind, lapply(seq_len(length(breaks) - 1L), function(j) {
    sel <- can & as.integer(k) == j & !is.na(k)
    data.frame(ring = sprintf("%g-%g", breaks[j], breaks[j + 1L]), r_from = breaks[j],
               r_to = breaks[j + 1L], n_canopy = sum(sel), n_unlabelled = sum(sel & none),
               share = if (sum(sel)) sum(sel & none) / sum(sel) else NA_real_)
  }))
  out
}

# Pairs of trees that claim the same rows: tree_a < tree_b and the number of
# rows they both claim.
templ_shared_pairs <- function(map) {
  P <- map$points
  claims <- unique(P[!is.na(gid), list(gid, tree)])
  sh <- claims[gid %in% claims[, .N, by = gid][N >= 2L, gid]]
  if (!nrow(sh)) return(data.frame(tree_a = integer(), tree_b = integer(), rows = integer()))
  pr <- sh[, {
    tt <- sort(unique(tree))
    cb <- utils::combn(tt, 2L)
    list(tree_a = cb[1, ], tree_b = cb[2, ])
  }, by = gid]
  rows_per_gid <- map$rows[, .N, by = gid]
  pr <- rows_per_gid[pr, on = "gid"]
  out <- pr[, list(rows = sum(N)), by = c("tree_a", "tree_b")][order(-rows)]
  as.data.frame(out)
}

# The ambiguity of a plot under other definitions than the protocol's
# (descriptive; admission uses the protocol's share): share_rows, the
# protocol's share of claimed rows; share_label_points, the label points that
# land on a shared row or match no row, over all label points; share_all_rows,
# rows claimed by two or more trees plus unmatched points, over all cloud rows;
# trees_over_1pct, reference trees with more than 1% of their claimed rows
# shared; share_without_pair, the protocol's share with the rows of the pair
# that shares most left out of the numerator. tc: templ_tree_counts rows.
templ_ambiguity_alternatives <- function(map, tc, reference) {
  P <- map$points; rows <- map$rows
  shared_gid <- rows[n_claims >= 2L, unique(gid)]
  n_unm <- sum(P$status == "unmatched")
  one <- sum(rows$n_claims == 1L); several <- sum(rows$n_claims >= 2L)
  den <- one + several + n_unm
  pairs <- templ_shared_pairs(map)
  top <- if (nrow(pairs)) pairs[1, ] else NULL
  tr <- tc[tc$tree %in% reference & tc$rows_total > 0, , drop = FALSE]
  data.frame(
    share_rows = if (den) (several + n_unm) / den else NA_real_,
    share_label_points = if (nrow(P)) (sum(P$gid %in% shared_gid) + n_unm) / nrow(P) else NA_real_,
    share_all_rows = (several + n_unm) / nrow(rows),
    trees_over_1pct = sum(tr$rows_shared / tr$rows_total > 0.01),
    top_pair = if (is.null(top)) NA_character_ else paste(top$tree_a, top$tree_b, sep = "-"),
    top_pair_rows = if (is.null(top)) 0L else top$rows,
    share_without_pair = if (den) (several - (if (is.null(top)) 0L else top$rows) + n_unm) / den
      else NA_real_)
}

# A check of the ground surface under the field stems (descriptive, without a
# rule): for each stem with a cloud row within `radius` m horizontally, the
# lowest height above ground among those rows. A surface that follows the
# terrain gives about 0 m at a stem whose base the scanner reached. Returns
# c(n, median, max, n_over) over the stems, n_over counting stems whose lowest
# height exceeds over m.
templ_ground_check <- function(cloud, field, radius = 0.5, over = 0.5) {
  low <- vapply(seq_len(nrow(field)), function(i) {
    k <- which((cloud$X - field$E[i])^2 + (cloud$Y - field$N[i])^2 <= radius^2 &
                 !cloud$excluded & !is.na(cloud$hag))
    if (length(k)) min(cloud$hag[k]) else NA_real_
  }, numeric(1))
  low <- low[!is.na(low)]
  c(n = length(low), median = if (length(low)) stats::median(low) else NA_real_,
    max = if (length(low)) max(low) else NA_real_, n_over = sum(low > over))
}

## ---- admission -------------------------------------------------------------------------------
# The admission rules of a plot (protocol, Admission): ambiguous share at most
# TEMPL_MAX_AMBIGUOUS, at least TEMPL_MIN_TREES reference trees, and both centre
# checks (no point beyond the context radius plus TEMPL_DISC_TOL; the drone box
# centre within TEMPL_CENTRE_TOL; NA distance fails).
templ_admission <- function(ambiguous_share, n_reference, max_dist, centre_diff) {
  rule_map <- !is.na(ambiguous_share) & ambiguous_share <= TEMPL_MAX_AMBIGUOUS
  rule_trees <- !is.na(n_reference) & n_reference >= TEMPL_MIN_TREES
  rule_centre <- !is.na(max_dist) & max_dist <= TEMPL_CONTEXT_R + TEMPL_DISC_TOL &
    !is.na(centre_diff) & centre_diff <= TEMPL_CENTRE_TOL
  data.frame(rule_map = rule_map, rule_trees = rule_trees, rule_centre = rule_centre,
             admitted = rule_map & rule_trees & rule_centre)
}

## ---- heights and attributes ------------------------------------------------------------------
# The arguments the cloth filter is run with for a variant of
# TEMPL_GROUND_VARIANTS: list(csf = arguments of lidR::csf(), classify =
# arguments of lidR::classify_ground() other than the cloud and algorithm). The
# declared variant passes nothing, so lidR's own defaults apply.
templ_ground_args <- function(variant = "declared") {
  v <- TEMPL_GROUND_VARIANTS[TEMPL_GROUND_VARIANTS$variant == variant, , drop = FALSE]
  if (nrow(v) != 1L) stop("templ: unknown ground variant ", variant, call. = FALSE)
  if (variant == "declared") return(list(csf = list(), classify = list()))
  list(csf = list(sloop_smooth = v$sloop_smooth), classify = list(last_returns = v$last_returns))
}

# Heights above ground of a lidR LAS, in its row order: a TIN of its class 2
# points (lidR::normalize_height with tin()) on one lidR thread; a cloud
# without class 2 points is first classified with lidR's cloth simulation
# filter, with the arguments of templ_ground_args(variant) (the declared
# variant: lidR's defaults). The heights are computed on a copy whose
# coordinates are rounded to `grid` m (las_rescale): lidR's triangulation stops
# on the release's 0.00001 m scale at northings near 4.48e6 m ("xy coordinates
# were not converted to integer"); rounding to 1 mm moves each coordinate by at
# most 0.5 mm, a point by at most 0.87 mm, and the largest move is returned.
# The caller keeps the stored coordinates for everything else. Warnings of the
# filter and of normalize_height are recorded, not suppressed. Returns
# list(hag, ground ("class 2" or "csf"), n_ground, ground_span (m, 2nd to 98th
# percentile of the ground points' elevations), warnings, max_move_m).
templ_heights <- function(las, grid = 0.001, variant = "declared") {
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  warn <- character()
  keep <- function(expr) withCallingHandlers(expr, warning = function(w) {
    warn <<- c(warn, conditionMessage(w)); invokeRestart("muffleWarning")
  })
  x0 <- las@data$X; y0 <- las@data$Y; z0 <- las@data$Z
  las <- suppressMessages(lidR::las_rescale(las, xscale = grid, yscale = grid, zscale = grid))
  move <- sqrt(max((las@data$X - x0)^2 + (las@data$Y - y0)^2 + (las@data$Z - z0)^2))
  ground <- "class 2"
  if (!any(las@data$Classification == 2L)) {
    a <- templ_ground_args(variant)
    las <- keep(do.call(lidR::classify_ground,
                        c(list(las, do.call(lidR::csf, a$csf)), a$classify)))
    ground <- "csf"
  }
  g <- las@data$Z[las@data$Classification == 2L]
  nl <- keep(lidR::normalize_height(las, lidR::tin()))
  list(hag = nl@data$Z, ground = ground, n_ground = length(g),
       ground_span = if (length(g)) unname(diff(stats::quantile(g, c(0.02, 0.98)))) else NA_real_,
       warnings = unique(warn), max_move_m = move)
}

# The inputs each method needs and whether the cloud offers them (protocol,
# Inputs by method). has: named logicals full_cloud, coords, ground (a ground
# class to normalise heights), first (return numbers).
templ_method_inputs <- function(has) {
  m <- data.frame(
    method = c("CHM-VWF (lasR)", "multichm (lidRplugins)", "Li 2012 (lidR)", "SegmentAnyTree",
               "ForestFormer3D", "TreeisoNet (TreeAIBox ALS)", "ForestMamba"),
    needs_ground = c(TRUE, TRUE, TRUE, FALSE, FALSE, TRUE, FALSE),
    needs_first = c(TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
    stringsAsFactors = FALSE)
  m$needs <- ifelse(m$needs_ground & m$needs_first,
                    "full cloud, heights above ground, first returns",
                    ifelse(m$needs_ground, "full cloud, heights above ground",
                           "full cloud, coordinates"))
  m$present <- isTRUE(has[["full_cloud"]]) & isTRUE(has[["coords"]]) &
    (!m$needs_ground | isTRUE(has[["ground"]])) & (!m$needs_first | isTRUE(has[["first"]]))
  m[, c("method", "needs", "present")]
}
