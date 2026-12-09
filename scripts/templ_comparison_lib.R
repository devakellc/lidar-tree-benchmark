# TEMPL crown-mask comparison: inputs, reference bundles and method adapters,
# as Amendment 1 of docs/templ-crown-audit-protocol.md declares them (A3, A4,
# A7 to A9, decisions in A11). Nothing here scores: the scorer is shared with
# the Hainan Bawangling comparison and lives elsewhere; tcmp_scorer_inputs()
# hands it exactly the inputs that A9 lists.
#
# Three kinds of object, kept apart:
#   inputs     what a method reads: every row of a released cloud, ground
#              classified, on a 1 mm grid, with src_index (the 1-based row of
#              the released file). Label-free. Sealed root <out>/inputs.
#   reference  what the scorer reads from the labels: per row the tree whose
#              label alone claims it, the rows to exclude, the scored and
#              ignored trees and their classes. Sealed root <out>/reference,
#              never staged for a method or mounted in a container.
#   outputs    a method's labels, mapped back to the released rows by
#              src_index or the driver's own row identity, never by
#              coordinates or nearest neighbour.
suppressMessages({ library(lidR); library(data.table) })
# The repository this library sits in, fixed when it is sourced: the drivers
# it sources later reset the global .ROOT from their own context.
TCMP_ROOT <- normalizePath(file.path(dirname(Find(file.exists, c(
  if (exists(".ROOT", inherits = TRUE)) file.path(get(".ROOT", inherits = TRUE), "scripts",
                                                  "templ_comparison_lib.R"),
  file.path("scripts", "templ_comparison_lib.R"),
  file.path("..", "..", "scripts", "templ_comparison_lib.R"),
  file.path(getwd(), "scripts", "templ_comparison_lib.R")))), ".."), mustWork = TRUE)
.tcmp_find <- function(rel) file.path(TCMP_ROOT, "scripts", rel)
source(.tcmp_find("templ_lib.R"))
# The two comparisons' shared run helpers (the lock) and the shared
# SegmentAnyTree parity library (its record paths, rules and comparisons).
source(.tcmp_find("mask_run_lib.R"))
source(.tcmp_find("sat_parity_lib.R"))

TCMP_PLOTS          <- c("4D06", "4D07", "4D09", "4D11", "4D12", "4D13", "4D14", "4D15")
TCMP_GROUND_VARIANT <- "slope"          # O2: cloth filter with slope smoothing
TCMP_GRID           <- 0.001            # m, the inputs' coordinate grid
TCMP_HAG_RANGE      <- c(-1, 80)        # m, the frozen-clip provider's normalised range
TCMP_CANOPY_Z       <- 2                # m, O4: rows below are left out of the substrate
TCMP_INNER_R        <- 12               # m, O8 sensitivity: scored trees rooted within
TCMP_DBH_BREAKS     <- c(25, 40)        # cm, descriptive diameter classes
TCMP_GATE           <- 0.5              # IoU gate of the shared scorer
TCMP_EPSG           <- 6345L            # NAD83(2011) / UTM 16N, from the documentation
TCMP_INDEX          <- "src_index"
TCMP_INDEX_DESC     <- "1-based row in released file"   # under lidR's 32 characters
TCMP_MANIFEST       <- "seal_manifest.csv"
TCMP_GROUND_CHECK   <- c(median = 0.25, over = 0.5)    # m, A7 check 3
TCMP_SHARE_TOL      <- 0.001            # A7 check 3: unlabelled canopy share, 0.1 point
TCMP_VARIANTS       <- c("primary", "rows_all", "keep_unlabelled", "inner12", "no_filter")
TCMP_SHARE          <- 0.5              # commission: rows on scored trees above this share
TCMP_MIN_POINTS     <- 40L              # A12 item 4: instance filter, rows
TCMP_MIN_EXTENT     <- 1.5              # A12 item 4: instance filter, m of elevation
TCMP_B              <- 1000L            # A12 item 3: resamples of the shared scorer's intervals
TCMP_SEED           <- 20261208L        # A12 item 3: their seed
TCMP_CONTRAST       <- c(a = "forestformer3d", b = "segmentanytree")   # A12 item 1
TCMP_CONTRAST_MEASURE <- "coverage"
TCMP_CONTRAST_MIN_PLOTS <- 6L
TCMP_CONTAINER_MEMORY <- "16g"          # A12 item 6: every container's cap
TCMP_MIN_FREE_GIB   <- c(container = 16, cpu = 10)   # A12 item 6: host memory before a run
# A12 item 8: TreeisoNet runs on the host under a memory watchdog. Its peak is
# estimated at 3 GiB (1.25 GiB on the largest NEON clip, scaled by up to 2.3
# times the rows); the watchdog stops it when the host's available memory
# falls below 4 GiB, the estimate plus 1 GiB. A stop with a recorded peak at
# or under the estimate is the machine's fault and is re-run once; above it,
# the run has failed.
TCMP_TIN_PEAK_EST_GIB <- 3
TCMP_TIN_FLOOR_GIB  <- 4

# The seven methods of decision O1 and how each one's output is read back:
# input (the clip it reads), runner, the label field of its output, the
# driver's own row field (0-based, in input order) when it has one, and the
# time limit of A8.
TCMP_METHODS <- data.frame(
  method = c("li2012", "ptrees", "ams3d", "segmentanytree", "forestformer3d", "treeisonet",
             "forestmamba"),
  input = c("normalized", "normalized", "normalized", "raw", "raw", "normalized", "raw"),
  runner = c("r", "r", "r", "docker", "docker", "python", "docker"),
  gpu = c(FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE),
  label_field = c("treeID", "treeID", "crown_id", "pred_instance", "PointSourceID", "tree_pred",
                  "PointSourceID"),
  row_field = c(NA, NA, NA, "sat_row", "ff3d_row", NA, "ff3d_row"),
  timeout = c(7200, 7200, 7200, 1800, 3600, 900, 3600),
  stringsAsFactors = FALSE)

.tcmp_stop <- function(...) stop("tcmp: ", ..., call. = FALSE)
.tcmp_method <- function(method) {
  m <- TCMP_METHODS[TCMP_METHODS$method == method, , drop = FALSE]
  if (nrow(m) != 1L) .tcmp_stop("unknown method ", method)
  m
}
tcmp_sha256 <- function(path) digest::digest(file = path, algo = "sha256")

## ---- inputs ----------------------------------------------------------------------------------
# Names of a LAS object's registered extra attributes.
tcmp_extra_names <- function(las) {
  eb <- las@header@VLR$Extra_Bytes[["Extra Bytes Description"]]
  if (is.null(eb)) character() else names(eb)
}

# Ground, heights and the two method inputs of one released cloud (A3).
# las: the released cloud as read (stored coordinates, source order, no class
# 2). Every registered extra attribute of the release is dropped (no driver
# reads them); src_index = 1..n is attached before anything else. Ground is
# classified by the cloth filter of templ_ground_args(variant) on a copy
# rounded to `grid`, lidR on one thread, as the audit ran it. Heights come from
# normalize_height(tin(), na.rm = TRUE), and the normalised input keeps rows
# with heights in [hag_range[1], hag_range[2]), as freeze_clips.R's provider
# does. Returns list(raw, normalized (LAS objects, not yet registered),
# hag (per released row; NA where the triangulation gave none), ground (logical
# per released row), n_ground, max_move_m, n_tin_dropped, n_range_dropped,
# dropped_extras, warnings).
tcmp_ground <- function(las, variant = TCMP_GROUND_VARIANT, grid = TCMP_GRID,
                        hag_range = TCMP_HAG_RANGE) {
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  if (any(las@data$Classification == 2L))
    .tcmp_stop("the cloud already holds class 2 rows; the declared input has no ground class")
  if (TCMP_INDEX %in% names(las@data)) .tcmp_stop("the cloud already carries ", TCMP_INDEX)
  extras <- tcmp_extra_names(las)
  for (nm in extras) las <- lidR::remove_lasattribute(las, nm)
  n <- nrow(las@data)
  las@data[[TCMP_INDEX]] <- seq_len(n) + 0L
  warn <- character()
  keep <- function(expr) withCallingHandlers(expr, warning = function(w) {
    warn <<- c(warn, conditionMessage(w)); invokeRestart("muffleWarning")
  })
  x0 <- las@data$X; y0 <- las@data$Y; z0 <- las@data$Z
  las <- suppressMessages(lidR::las_rescale(las, xscale = grid, yscale = grid, zscale = grid))
  move <- sqrt(max((las@data$X - x0)^2 + (las@data$Y - y0)^2 + (las@data$Z - z0)^2))
  a <- templ_ground_args(variant)
  las <- keep(do.call(lidR::classify_ground, c(list(las, do.call(lidR::csf, a$csf)), a$classify)))
  ground <- las@data$Classification == 2L
  nl <- keep(lidR::normalize_height(las, lidR::tin(), na.rm = TRUE))
  hag <- rep(NA_real_, n)
  hag[nl@data[[TCMP_INDEX]]] <- nl@data$Z
  lo <- hag_range[1]; hi <- hag_range[2]
  norm <- lidR::filter_poi(nl, Z >= lo, Z < hi)
  if ("Zref" %in% names(norm@data)) norm@data[["Zref"]] <- NULL
  list(raw = las, normalized = norm, hag = hag, ground = ground, n_ground = sum(ground),
       max_move_m = move, n_tin_dropped = n - nrow(nl@data),
       n_range_dropped = nrow(nl@data) - nrow(norm@data), dropped_extras = extras,
       warnings = unique(warn))
}

# Registers src_index (materialised, so rlas writes it correctly) and the
# documented coordinate system on an input LAS.
tcmp_register <- function(las, epsg = TCMP_EPSG) {
  idx <- as.integer(las@data[[TCMP_INDEX]]) + 0L
  las <- lidR::add_lasattribute(las, idx, TCMP_INDEX, TCMP_INDEX_DESC)
  sf::st_crs(las) <- sf::st_crs(epsg)
  las
}

# writeLAS that refuses to overwrite and stops (deleting the file) on rlas's
# "subscript out of bounds" warning, the sign of a compact sequence written
# wrongly as an extra attribute (rlas 1.9.2).
tcmp_write_las <- function(las, path) {
  if (file.exists(path)) .tcmp_stop("refusing to overwrite ", path)
  bad <- character()
  withCallingHandlers(lidR::writeLAS(las, path), warning = function(w) {
    if (grepl("subscript out of bounds", conditionMessage(w), fixed = TRUE)) {
      bad <<- c(bad, conditionMessage(w)); invokeRestart("muffleWarning")
    }
  })
  if (length(bad)) {
    unlink(path)
    .tcmp_stop("rlas wrote an extra attribute wrongly (", length(bad), " warnings)")
  }
  invisible(path)
}

# Reads a written input back and checks it (A7 check 4): rows, src_index equal
# to `index` in order, coordinates within half the grid of `xyz` (data.frame X,
# Y, Z of the expected values, in the same order; Z is the height for a
# normalised input), classes 0, 1 or 2, no extra attribute but src_index, and
# the coordinate system. Returns list(ok, problems, max_coord_error, n).
tcmp_check_input <- function(path, index, xyz, grid = TCMP_GRID, epsg = TCMP_EPSG,
                             classes = c(0L, 1L, 2L)) {
  b <- lidR::readLAS(path)
  p <- character()
  if (!identical(tcmp_extra_names(b), TCMP_INDEX))
    p <- c(p, sprintf("extra attributes are %s, not %s only",
                      paste(tcmp_extra_names(b), collapse = ", "), TCMP_INDEX))
  n <- nrow(b@data)
  err <- NA_real_
  if (n != length(index)) p <- c(p, "the row count differs") else {
    if (!TCMP_INDEX %in% names(b@data) ||
        !identical(as.integer(b@data[[TCMP_INDEX]]), as.integer(index)))
      p <- c(p, "src_index differs from the expected rows")
    err <- if (n) max(abs(b$X - xyz$X), abs(b$Y - xyz$Y), abs(b$Z - xyz$Z)) else 0
    if (err > grid / 2 + 1e-9) p <- c(p, sprintf("a coordinate is %.6f m off", err))
  }
  if (any(!b$Classification %in% classes))
    p <- c(p, sprintf("a class other than %s", paste(classes, collapse = ", ")))
  if (!isTRUE(sf::st_crs(b) == sf::st_crs(epsg))) p <- c(p, "the coordinate system differs")
  list(ok = !length(p), problems = p, max_coord_error = err, n = n)
}

## ---- sealed roots ----------------------------------------------------------------------------
tcmp_sealed <- function(root) file.exists(file.path(root, TCMP_MANIFEST))

# Seals a root: TCMP_MANIFEST lists every other file under it (path relative
# to the root, bytes, sha256), sorted by path. A sealed root is never resealed.
tcmp_seal <- function(root) {
  if (!dir.exists(root)) .tcmp_stop("no root at ", root)
  if (tcmp_sealed(root)) .tcmp_stop("the root is already sealed: ", root)
  f <- list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  f <- sort(setdiff(f, TCMP_MANIFEST), method = "radix")
  p <- file.path(root, f)
  m <- data.frame(file = f, bytes = file.size(p),
                  sha256 = vapply(p, tcmp_sha256, character(1), USE.NAMES = FALSE),
                  stringsAsFactors = FALSE)
  utils::write.csv(m, file.path(root, TCMP_MANIFEST), row.names = FALSE)
  invisible(m)
}

# Checks a sealed root: every listed file present with its size and SHA-256,
# and no unlisted file. `rel` limits the check to some files. Returns the
# manifest invisibly; stops on any breach.
tcmp_check_root <- function(root, rel = NULL) {
  if (!tcmp_sealed(root)) .tcmp_stop("the root is not sealed: ", root)
  m <- utils::read.csv(file.path(root, TCMP_MANIFEST), stringsAsFactors = FALSE,
                       colClasses = c(file = "character", bytes = "numeric", sha256 = "character"))
  if (is.null(rel)) {
    f <- setdiff(list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE), TCMP_MANIFEST)
    extra <- setdiff(f, m$file)
    if (length(extra)) .tcmp_stop("a file not in the manifest: ", extra[1])
    rel <- m$file
  }
  for (r in rel) {
    row <- m[m$file == r, , drop = FALSE]
    if (nrow(row) != 1L) .tcmp_stop(r, " is not in the manifest of ", root)
    p <- file.path(root, r)
    if (!file.exists(p) || file.size(p) != row$bytes || !identical(tcmp_sha256(p), row$sha256))
      .tcmp_stop(r, " differs from the manifest of ", root)
  }
  invisible(m)
}
tcmp_root_id <- function(root) tcmp_sha256(file.path(root, TCMP_MANIFEST))

## ---- reference bundle ------------------------------------------------------------------------
# The labelled trees of a plot and their roles (A4). field: templ_read_field
# rows of the plot; als: tree numbers with an airborne label; centre:
# list(x, y). status: "scored" when the field position lies in the core,
# "ignored" otherwise; class: live or snag; dbh_class: descriptive bands;
# inner: rooted within `inner_r` (O8 sensitivity).
tcmp_tree_table <- function(field, als, centre, core_r = TEMPL_CORE_R, inner_r = TCMP_INNER_R,
                            breaks = TCMP_DBH_BREAKS) {
  f <- field[field$tree %in% als, , drop = FALSE]
  if (length(setdiff(als, field$tree)))
    .tcmp_stop("airborne labels without a field row: ", paste(setdiff(als, field$tree), collapse = " "))
  d <- sqrt((f$E - centre$x)^2 + (f$N - centre$y)^2)
  cls <- cut(f$dbh_cm, c(-Inf, breaks, Inf), right = FALSE,
             labels = c(sprintf("dbh_lt%g", breaks[1]),
                        sprintf("dbh_%g_%g", breaks[-length(breaks)], breaks[-1]),
                        sprintf("dbh_ge%g", breaks[length(breaks)])))
  out <- data.frame(tree = as.integer(f$tree),
                    status = ifelse(templ_in_core(d, core_r), "scored", "ignored"),
                    class = ifelse(f$species == TEMPL_SNAG_CODE, "snag", "live"),
                    dbh_cm = f$dbh_cm, dbh_class = as.character(cls), dist_centre = d,
                    inner = templ_in_core(d, inner_r), stringsAsFactors = FALSE)
  out[order(out$tree), , drop = FALSE]
}

# Per released row (map: templ_map_points on the stored coordinates; hag:
# heights above the A3 ground, per released row): src_index, n_claims, tree
# (the labelled tree when exactly one label claims the row, else NA), hag,
# ambiguous (two or more labels claim it) and below (no height, or under
# canopy_z). A claiming tree must be in `trees`.
tcmp_reference_rows <- function(map, hag, trees, canopy_z = TCMP_CANOPY_Z) {
  r <- map$rows
  if (!identical(r$row, seq_len(nrow(r)))) .tcmp_stop("map rows are not 1..n in order")
  if (length(hag) != nrow(r)) .tcmp_stop("heights do not cover every row")
  claimed <- unique(map$points$tree[!is.na(map$points$gid)])
  if (length(setdiff(claimed, trees$tree)))
    .tcmp_stop("a claiming tree is not in the tree table: ",
               paste(setdiff(claimed, trees$tree), collapse = " "))
  data.table::data.table(src_index = r$row, n_claims = as.integer(r$n_claims),
                         tree = ifelse(r$n_claims == 1L, as.integer(r$tree), NA_integer_),
                         hag = hag, ambiguous = r$n_claims >= 2L,
                         below = is.na(hag) | hag < canopy_z)
}

## ---- scorer inputs (A9, A12) ----------------------------------------------------------------
# Exactly the arguments of the shared scorer's mask_score_plot()
# (scripts/mask_score_lib.R; A9 as A12 item 2 corrects it): pred, ref,
# scored, ignored and excluded (both explicit), unlabelled, classes
# (data.frame tree_id, class: one class dimension per call), gate, share, and
# the instance filter of A12 item 4, which the scorer applies: z (the raw
# input's elevation per released row), min_points (40) and min_extent (1.5 m),
# judged on all of an instance's rows before exclusion. Nothing else is in
# the list; the variant and class dimension are attributes, which do.call()
# ignores. Variants:
#   primary          filter on; rows claimed twice and rows below 2 m excluded;
#                    the 195 reference trees scored; unlabelled rows dropped from
#                    a prediction's overlap (O4 a, O5 a, O8 a)
#   rows_all         only the rows claimed twice excluded (O4 b)
#   keep_unlabelled  unlabelled rows kept in a prediction's overlap (O5 b)
#   inner12          scored trees rooted within 12 m, the other labelled trees
#                    ignored (O8 b)
#   no_filter        the instance filter off (min_points and min_extent 0)
# The other sensitivities (every unmatched prediction a false positive; the
# seven plots without 4D06) are the scorer's and the pooling's.
# ref_rows: tcmp_reference_rows; trees: tcmp_tree_table; pred: integer per
# released row, 0 or NA for unassigned; z: needed unless variant =
# "no_filter"; class_by: "class" (live or snag) or "dbh_class".
tcmp_scorer_inputs <- function(ref_rows, trees, pred, z = NULL, variant = "primary",
                               class_by = c("class", "dbh_class"), gate = TCMP_GATE,
                               share = TCMP_SHARE) {
  variant <- match.arg(variant, TCMP_VARIANTS)
  class_by <- match.arg(class_by)
  n <- nrow(ref_rows)
  if (length(pred) != n) .tcmp_stop("pred has ", length(pred), " labels for ", n, " rows")
  p <- suppressWarnings(as.numeric(pred))
  if (any(!is.na(p) & (p < 0 | p != round(p))))
    .tcmp_stop("pred labels must be whole numbers of 0 or more")
  filter <- variant != "no_filter"
  if (filter) {
    if (is.null(z)) .tcmp_stop("the instance filter needs the rows' elevations")
    if (length(z) != n || any(!is.finite(z))) .tcmp_stop("z needs one finite value per row")
  }
  p <- as.integer(p); p[!is.na(p) & p == 0L] <- NA_integer_
  excluded <- ref_rows$ambiguous | (if (variant == "rows_all") FALSE else ref_rows$below)
  scored_flag <- trees$status == "scored" & (if (variant == "inner12") trees$inner else TRUE)
  scored <- trees$tree[scored_flag]
  ignored <- trees$tree[!scored_flag]
  labelled <- unique(ref_rows$tree[!is.na(ref_rows$tree)])
  if (length(setdiff(labelled, c(scored, ignored))))
    .tcmp_stop("a labelled tree is neither scored nor ignored")
  out <- list(pred = p, ref = as.integer(ref_rows$tree), scored = as.integer(scored),
              ignored = as.integer(ignored), excluded = as.logical(excluded),
              unlabelled = if (variant == "keep_unlabelled") "keep" else "drop",
              classes = data.frame(tree_id = as.integer(trees$tree[scored_flag]),
                                   class = as.character(trees[[class_by]][scored_flag]),
                                   stringsAsFactors = FALSE),
              gate = gate, share = share,
              z = if (filter) as.numeric(z) else NULL,
              min_points = if (filter) TCMP_MIN_POINTS else 0L,
              min_extent = if (filter) TCMP_MIN_EXTENT else 0)
  attr(out, "variant") <- variant
  attr(out, "class_by") <- class_by
  out
}

# The one declared contrast of A12 item 1, read from the shared scorer's
# paired comparison (mask_paired(rows, a = "forestformer3d", b =
# "segmentanytree", measure = "coverage", B = 1000, seed = 20261208) on the
# primary variant, over the two methods' common plots). summary: its summary
# row (lo, hi, n_plots); diffs: the per-plot differences a - b; parity: whether
# SegmentAnyTree passed its parity check. Returns list(reading, reason):
# "differ" when the interval excludes zero and at least seven of eight plots
# (all plots, when six or seven are common) share the pooled difference's
# sign; "not separated" otherwise; "not read" with fewer than six common plots
# or without the parity check.
tcmp_contrast_reading <- function(summary, diffs, parity, n_declared = length(TCMP_PLOTS)) {
  if (!isTRUE(parity))
    return(list(reading = "not read", reason = "SegmentAnyTree did not pass its parity check"))
  k <- length(diffs)
  if (k != summary$n_plots) .tcmp_stop("the per-plot differences do not match the summary")
  if (k < TCMP_CONTRAST_MIN_PLOTS)
    return(list(reading = "not read", reason = sprintf("%d common plots, fewer than %d", k,
                                                       TCMP_CONTRAST_MIN_PLOTS)))
  need <- if (k >= n_declared) n_declared - 1L else k
  pooled <- summary$pooled_diff
  agree <- sum(sign(diffs) == sign(pooled) & sign(pooled) != 0)
  excl <- (summary$lo > 0 || summary$hi < 0)
  if (excl && agree >= need)
    list(reading = "differ", reason = sprintf("interval excludes zero; %d of %d plots agree", agree, k))
  else list(reading = "not separated",
            reason = sprintf("interval %s zero; %d of %d plots agree, %d needed",
                             if (excl) "excludes" else "includes", agree, k, need))
}

# The declared contrast itself (A12 item 1): rows are the shared scorer's plot
# rows (mask_score_plot()$row) with columns method and plot and, where
# present, variant; only the two contrast methods' primary rows are used, on
# their common plots, in plot order. `paired` is the shared scorer's
# mask_paired (scripts/mask_score_lib.R, sourced by the caller). Returns
# list(paired = mask_paired()'s result or NULL, reading).
tcmp_contrast <- function(rows, parity, B = TCMP_B, seed = TCMP_SEED,
                          paired = get0("mask_paired", mode = "function")) {
  if (!is.function(paired)) .tcmp_stop("source scripts/mask_score_lib.R for the contrast")
  if (!isTRUE(parity)) return(list(paired = NULL, reading = tcmp_contrast_reading(NULL, NULL, FALSE)))
  r <- rows[rows$method %in% TCMP_CONTRAST, , drop = FALSE]
  if ("variant" %in% names(r)) r <- r[r$variant == "primary", , drop = FALSE]
  common <- TCMP_PLOTS[TCMP_PLOTS %in% r$plot[r$method == TCMP_CONTRAST[["a"]]] &
                         TCMP_PLOTS %in% r$plot[r$method == TCMP_CONTRAST[["b"]]]]
  if (length(common) < TCMP_CONTRAST_MIN_PLOTS)
    return(list(paired = NULL, reading = list(reading = "not read", reason = sprintf(
      "%d common plots, fewer than %d", length(common), TCMP_CONTRAST_MIN_PLOTS))))
  r <- r[r$plot %in% common, , drop = FALSE]
  r <- r[order(match(r$plot, TCMP_PLOTS), r$method), , drop = FALSE]
  pr <- paired(r, TCMP_CONTRAST[["a"]], TCMP_CONTRAST[["b"]], TCMP_CONTRAST_MEASURE,
               B = B, seed = seed, plots = common)
  list(paired = pr, reading = tcmp_contrast_reading(pr$summary, pr$per_plot$diff, TRUE))
}

## ---- outputs ---------------------------------------------------------------------------------
# Labels per released row from output rows identified by their src_index.
# index: src_index of each output row; labels: whole numbers >= 0 (0 =
# unassigned); n: rows of the released cloud; absent: released rows the input
# did not hold (the normalisation's drops), which must not appear. Every other
# row must appear exactly once. Returns an integer vector of length n, 0 for
# unassigned and absent rows.
tcmp_restore <- function(index, labels, n, absent = integer()) {
  if (length(index) != length(labels)) .tcmp_stop("index and labels differ in length")
  ix <- suppressWarnings(as.numeric(index))
  if (anyNA(ix) || any(ix != round(ix)) || any(ix < 1 | ix > n))
    .tcmp_stop("an output row has no valid src_index")
  if (anyDuplicated(ix)) .tcmp_stop("an output row repeats a src_index")
  if (any(ix %in% absent)) .tcmp_stop("an output row is a row the input did not hold")
  missing <- setdiff(setdiff(seq_len(n), absent), ix)
  if (length(missing)) .tcmp_stop(length(missing), " input rows are missing from the output")
  lb <- suppressWarnings(as.numeric(labels))
  if (anyNA(lb) || any(lb < 0 | lb != round(lb))) .tcmp_stop("labels must be whole numbers >= 0")
  out <- integer(n)
  out[ix] <- as.integer(lb)
  out
}

# Reads a method's output back against the input it was given (A3, A7 after
# the runs). The output must hold one row per input row: matched by src_index
# (one to one), with coordinates equal to its input row's within half the
# grid; when the driver has its own row field, that field must run 0..n-1 and
# src_index must equal the input's in order; ForestFormer3D and ForestMamba
# must write a single block (UserData 0). n_source: rows of the released
# cloud. Returns list(pred (per released row), n_absent, n_instances,
# share_assigned, n_rows).
tcmp_read_output <- function(method, out_path, in_path, n_source, grid = TCMP_GRID) {
  m <- .tcmp_method(method)
  if (!file.exists(out_path)) .tcmp_stop(method, ": no output at ", out_path)
  inp <- lidR::readLAS(in_path)@data
  out <- lidR::readLAS(out_path)@data
  if (nrow(out) != nrow(inp)) .tcmp_stop(method, ": the output has ", nrow(out),
                                         " rows for ", nrow(inp), " input rows")
  if (!TCMP_INDEX %in% names(out)) .tcmp_stop(method, ": the output lost ", TCMP_INDEX)
  if (!m$label_field %in% names(out)) .tcmp_stop(method, ": no ", m$label_field, " in the output")
  if (!is.na(m$row_field)) {
    if (!m$row_field %in% names(out)) .tcmp_stop(method, ": no ", m$row_field, " in the output")
    if (!identical(as.numeric(out[[m$row_field]]), as.numeric(seq_len(nrow(inp)) - 1)))
      .tcmp_stop(method, ": the output rows are not the input rows in order")
    if (!identical(as.integer(out[[TCMP_INDEX]]), as.integer(inp[[TCMP_INDEX]])))
      .tcmp_stop(method, ": src_index differs from the input's, row by row")
  }
  if (method %in% c("forestformer3d", "forestmamba") && any(out$UserData != 0L))
    .tcmp_stop(method, ": the output is not a single block")
  k <- match(out[[TCMP_INDEX]], inp[[TCMP_INDEX]])
  if (anyNA(k) || anyDuplicated(k)) .tcmp_stop(method, ": output rows do not match input rows one to one")
  err <- if (nrow(out)) max(abs(out$X - inp$X[k]), abs(out$Y - inp$Y[k]), abs(out$Z - inp$Z[k])) else 0
  if (err > grid / 2 + 1e-9) .tcmp_stop(sprintf("%s: a coordinate moved by %.6f m", method, err))
  absent <- setdiff(seq_len(n_source), inp[[TCMP_INDEX]])
  lab <- out[[m$label_field]]
  pred <- tcmp_restore(out[[TCMP_INDEX]], lab, n_source, absent)
  pos <- lab[lab > 0]
  list(pred = pred, n_absent = length(absent), n_instances = length(unique(pos)),
       share_assigned = if (nrow(out)) length(pos) / nrow(out) else NA_real_, n_rows = nrow(out))
}

## ---- running the methods ---------------------------------------------------------------------
# The fixed paths and settings of each method's benchmark arm. root: the
# repository whose code runs; store: the checkout that holds the model files
# and the Python environment (gpu/store and gpu/.venv are not in git, so a
# worktree points at the main checkout's).
tcmp_config <- function(root = .tcmp_root(), store = root) {
  gpu <- file.path(root, "gpu")
  sgpu <- file.path(store, "gpu")
  list(
    root = root, gpu = gpu, store = store,
    sat_image = "sat-sm120-test",
    sat_driver = "run_fgiemit_segmentanytree.py",
    ff3d_image = "ff3d-sm120",
    ff3d_repo = file.path(sgpu, "store", "forestformer3d", "ForestFormer3D"),
    ff3d_ckpt = file.path(sgpu, "store", "forestformer3d", "ForestFormer3D", "work_dirs",
                          "clean_forestformer", "epoch_3000_fix.pth"),
    ff3d_entry = file.path(gpu, "forestformer3d-sm120", "ff3d_entry.sh"),
    ff3d_patch = file.path(gpu, "forestformer3d-sm120", "ff3d_repo.patch"),
    ff3d_driver = file.path(gpu, "forestformer3d-sm120", "ff3d_arm.py"),
    fm_image = "forestmamba-sm120",
    fm_repo = file.path(sgpu, "store", "forestmamba", "ForestMamba"),
    fm_ckpt = file.path(sgpu, "store", "forestmamba", "v6_epoch_1500_fix.pth"),
    fm_entry = file.path(gpu, "forestmamba-sm120", "fm_entry.sh"),
    fm_driver = file.path(gpu, "forestmamba-sm120", "fm_arm.py"),
    fm_seed = 0L,
    tin_venv = file.path(sgpu, ".venv", "bin", "python"),
    # TreeisoNet's driver runs from the store checkout, beside the TreeAIBox
    # checkout it imports (gpu/TreeAIBox is not in git); tcmp_environment
    # checks that it equals this repository's copy and that TreeAIBox is at
    # the pinned commit.
    tin_driver = file.path(sgpu, "run_treeisonet_crowns.py"),
    tin_loc = file.path(sgpu, "store", "treeaibox", "als_treeloc.pth"),
    tin_loc_cfg = Sys.glob(file.path(sgpu, "store", "treeaibox", "*reclamation*treeloc*.json"))[1],
    tin_off = file.path(sgpu, "store", "treeaibox", "als_treeoff.pth"),
    tin_off_cfg = Sys.glob(file.path(sgpu, "store", "treeaibox", "*reclamation*treeoff*.json"))[1],
    tin_voxel = "0", tin_conf = "0.22", tin_hmin = "2",
    watchdog = file.path(root, "scripts", "templ_memory_watchdog.sh"),
    li2012 = list(hmin = 2, dt1 = 1.5, dt2 = 2, R = 2),
    ptrees = list(hmin = 2, k = c(30, 15)),
    ams3d = list(cd_ratio = 0.4, cl_ratio = 0.8, min_above = 2))
}
.tcmp_root <- function() TCMP_ROOT

# The pins of A7 check 6: the images the benchmark ran (IDs from the
# ForestFormer3D and ForestMamba run manifests of their NEON runs) and the
# checkpoints' SHA-256 (ForestFormer3D: docs/model-provenance.json and its run
# manifest; ForestMamba and TreeisoNet: gpu/CHECKSUMS.sha256). SegmentAnyTree's
# image is rebuilt: its ID comes from the parity record of A12 item 5, which
# must also show its checkpoint's SHA-256, measured inside the image, equal to
# the repository's record (docs/model-provenance.json).
TCMP_PINS <- list(
  forestformer3d = list(
    image_id = "sha256:fd60f5cdc5ae880af13b339f4aa1f1e891a3809c7f39fb15d2b5ff04978799f3",
    files = c(ff3d_ckpt = "01037a648596832238ac72ea2f5eef87ceaf5aeb399e56ff4b760ba1ed1c777e")),
  forestmamba = list(
    image_id = "sha256:5de76a1c7a4433c2cf735a61bbbc6766c2de18fb2b312f5a372f63725c8b31f2",
    files = c(fm_ckpt = "a398d6e5e79af8ce9cf697fdd10b1887927dc838cdafcb5ae5c3352a2d56d96a")),
  treeisonet = list(image_id = NA_character_,
    files = c(tin_loc = "c6e15a211c1002e160fab1a44a79237d78ad0d3ee46c04d5eb206d2b43361ba7",
              tin_off = "6cf5d890e84b0cf2587fe7c4c4c320a2e692bc148dfe84aec86dec43320a1759")),
  segmentanytree = list(image_id = NA_character_, files = character(),
    checkpoint = "0b4d74b4644e37a16f59008ad0f5c62894fc4d2d906f3abd803bbfc5b5dd803a"))
# The records the runner checks (A12 items 5, 9 and 10): the shared parity
# record and ForestFormer3D smoke record at their fixed paths
# (sat_parity_record_path, ff3d_smoke_record_path of sat_parity_lib.R), and
# this study's plumbing record in its own job directory.
tcmp_plumbing_record_path <- function(out) file.path(out, "sat_plumbing.json")
.tcmp_true <- function(x, field = NULL) {
  v <- if (is.null(field)) x else if (is.data.frame(x)) x[[field]] else x[[field]]
  isTRUE(as.logical(unlist(v))[1])
}
# Problems with the shared parity record for the image now on the machine:
# it must pass, name that image, carry the repository's checkpoint SHA-256,
# and show (a), both runs of (b) and (c) identical, (c) with one label per row.
tcmp_parity_problems <- function(rec, image_id) {
  if (is.null(rec)) return("no parity record")
  p <- character()
  if (!.tcmp_true(rec$pass)) p <- c(p, "the parity record does not pass")
  if (!identical(rec$image_id, image_id)) p <- c(p, "the parity record names another image")
  if (!identical(rec$checkpoint_sha256, TCMP_PINS$segmentanytree$checkpoint))
    p <- c(p, "the parity record's checkpoint is not the repository's")
  parts <- c(.tcmp_true(rec$a), .tcmp_true(rec$b_run1, "identical"),
             .tcmp_true(rec$b_run2, "identical"), .tcmp_true(rec$c, "identical"),
             .tcmp_true(rec$c, "one_label_per_row"))
  if (!all(parts)) p <- c(p, "the parity record does not pass every check")
  p
}
# Problems with this study's plumbing record for that image.
tcmp_plumbing_problems <- function(rec, image_id) {
  if (is.null(rec)) return("no plumbing record")
  p <- character()
  if (!identical(rec$study, "templ")) p <- c(p, "the plumbing record is another study's")
  if (!.tcmp_true(rec$pass) || !.tcmp_true(rec$one_label_per_row) || !.tcmp_true(rec$identical))
    p <- c(p, "the plumbing run did not pass")
  if (!identical(rec$image_id, image_id)) p <- c(p, "the plumbing record names another image")
  p
}
# Problems with the ForestFormer3D smoke record (A12 item 10): passed with
# the pinned image, one label per input row, at least 0.80 of the instances
# matched one to one at IoU 0.5, and the instance count within 10% of the
# stored run's.
tcmp_smoke_problems <- function(rec) {
  if (is.null(rec)) return("no smoke-run record")
  ok <- .tcmp_true(rec$pass) && identical(rec$image_id, TCMP_PINS$forestformer3d$image_id) &&
    .tcmp_true(rec$one_label_per_row) && is.numeric(rec$matched_share) &&
    isTRUE(rec$matched_share >= SAT_PARITY$ff3d_min_matched_share) &&
    isTRUE(abs(rec$n_a - rec$n_b) <= SAT_PARITY$ff3d_max_count_change * rec$n_b)
  if (ok) character() else "the smoke run did not pass with the pinned image"
}

.tcmp_image_id <- function(image) {
  id <- tryCatch(suppressWarnings(system2("docker", c("image", "inspect", "--format", "{{.Id}}",
                                                      image), stdout = TRUE, stderr = FALSE)),
                 error = function(e) character())
  if (length(id) == 1L && grepl("^sha256:", id)) id else NA_character_
}

# A7 check 6 for one GPU method: the image's ID against its pin, every
# pinned file's SHA-256, and the presence of the files the command names.
# SegmentAnyTree needs the shared parity record (tcmp_parity_problems) and
# this study's plumbing record (tcmp_plumbing_problems) for the image now on
# the machine; ForestFormer3D needs the smoke record (tcmp_smoke_problems).
# The records are lists read from their JSON. Without them the method is
# refused. Returns list(ok, problems, image_id).
tcmp_environment <- function(method, cfg, image_id = .tcmp_image_id, parity = NULL,
                             plumbing = NULL, smoke = NULL) {
  m <- .tcmp_method(method)
  if (m$runner == "r") return(list(ok = TRUE, problems = character(), image_id = NA_character_))
  pin <- TCMP_PINS[[method]]
  p <- character()
  image <- switch(method, segmentanytree = cfg$sat_image, forestformer3d = cfg$ff3d_image,
                  forestmamba = cfg$fm_image, treeisonet = NA_character_)
  id <- if (is.na(image)) NA_character_ else image_id(image)
  if (!is.na(image) && is.na(id)) p <- c(p, sprintf("image %s is not on the machine", image))
  if (!is.na(pin$image_id) && !identical(id, pin$image_id))
    p <- c(p, sprintf("image %s is not the one the benchmark ran", image))
  if (method == "segmentanytree")
    p <- c(p, tcmp_parity_problems(parity, id), tcmp_plumbing_problems(plumbing, id))
  if (method == "forestformer3d") p <- c(p, tcmp_smoke_problems(smoke))
  for (k in names(pin$files)) {
    f <- cfg[[k]]
    if (is.null(f) || is.na(f) || !file.exists(f)) p <- c(p, sprintf("%s is missing", k)) else
      if (!identical(tcmp_sha256(f), pin$files[[k]])) p <- c(p, sprintf("%s differs from its pin", k))
  }
  if (method == "treeisonet") {
    for (f in c("run_treeisonet_crowns.py", "treeisonet_export.py")) {
      a <- file.path(cfg$gpu, f); b <- file.path(dirname(cfg$tin_driver), f)
      if (!file.exists(a) || !file.exists(b) || !identical(tcmp_sha256(a), tcmp_sha256(b)))
        p <- c(p, sprintf("%s beside the TreeAIBox checkout differs from the repository's", f))
    }
    pin <- file.path(cfg$gpu, "TreeAIBox.commit")
    head <- tryCatch(suppressWarnings(system2("git", c("-C", shQuote(file.path(
      dirname(cfg$tin_driver), "TreeAIBox")), "rev-parse", "HEAD"), stdout = TRUE,
      stderr = FALSE)), error = function(e) character())
    if (!file.exists(pin) || length(head) != 1L || !identical(trimws(readLines(pin, warn = FALSE)[1]), head))
      p <- c(p, "the TreeAIBox checkout is not at the pinned commit")
  }
  need <- switch(method,
    forestformer3d = c("ff3d_repo", "ff3d_entry", "ff3d_patch", "ff3d_driver"),
    forestmamba = c("fm_repo", "fm_entry", "fm_driver", "ff3d_driver"),
    treeisonet = c("tin_venv", "tin_driver", "tin_loc_cfg", "tin_off_cfg"),
    segmentanytree = character())
  for (k in need) if (is.null(cfg[[k]]) || is.na(cfg[[k]]) || !file.exists(cfg[[k]]))
    p <- c(p, sprintf("%s is missing", k))
  list(ok = !length(p), problems = p, image_id = id)
}

.tcmp_user <- function() mask_user()

# The command that runs a GPU method on one staged input (A2, A8, A12 items 6
# and 9), without running it: list(program, args, output, cidfile, timeout,
# peak_file). input lies in its own staging folder; output in the run's
# output folder, the only writable mount; work (ForestFormer3D, ForestMamba)
# is a per-attempt copy of the model checkout inside that folder, as in the
# shared smoke run. The containers are built by the shared mask_docker
# (scripts/mask_run_lib.R), the same flags and mounts as the parity runs: the
# calling user (`user`, "uid:gid"), no network, HOME=/tmp,
# PYTHONDONTWRITEBYTECODE=1, a 16 GB memory cap, an 8 GB /dev/shm without
# --ipc=host, every other mount read-only, and a cidfile from which the
# container's peak memory is read. SegmentAnyTree goes through the
# row-exact driver of the FGI-EMIT development study (decision O3).
# TreeisoNet runs on the host, in the benchmark's Python environment with
# PYTHONDONTWRITEBYTECODE=1, under the memory watchdog of A12 item 8
# (scripts/templ_memory_watchdog.sh), and writes the aligned export next to
# its crown table; peak_file then holds its peak resident memory.
tcmp_command <- function(method, input, output, cfg = tcmp_config(), work = NULL,
                         user = .tcmp_user(), attempt = 1L, docker = "docker") {
  m <- .tcmp_method(method)
  if (m$runner == "r") .tcmp_stop(method, " runs in R, not as a command")
  od <- dirname(output)
  if (identical(normalizePath(dirname(input), mustWork = FALSE),
                normalizePath(od, mustWork = FALSE)))
    .tcmp_stop("the input and the output need separate folders")
  if (m$runner == "python") {
    peak <- paste0(output, ".peak_kib")
    return(list(program = "env",
                args = c("PYTHONDONTWRITEBYTECODE=1", "bash", cfg$watchdog,
                         format(TCMP_TIN_FLOOR_GIB * 1024^2, scientific = FALSE), peak, "--",
                         cfg$tin_venv, cfg$tin_driver, input, sub("[.]las$", ".csv", output),
                         cfg$tin_loc, cfg$tin_loc_cfg, cfg$tin_off, cfg$tin_off_cfg,
                         cfg$tin_voxel, cfg$tin_conf, cfg$tin_hmin, output),
                output = output, cidfile = NA_character_, timeout = m$timeout,
                peak_file = peak))
  }
  if (method %in% c("forestformer3d", "forestmamba")) {
    if (is.null(work)) .tcmp_stop(method, " needs a workspace copy of its checkout")
    if (!startsWith(normalizePath(work, mustWork = FALSE), normalizePath(od, mustWork = FALSE)))
      .tcmp_stop("the workspace must lie in the output folder, the only writable mount")
  }
  cid <- file.path(od, sprintf("container_%d.cid", attempt))
  argv <- switch(method,
    segmentanytree = mask_docker(cfg$sat_image,
      c("python3", file.path(cfg$gpu, cfg$sat_driver), input, output),
      ro = c(dirname(input), cfg$gpu), rw = od, user = user, docker = docker, cidfile = cid),
    forestformer3d = mask_docker(cfg$ff3d_image,
      c("bash", cfg$ff3d_entry, input, output, cfg$ff3d_ckpt, work, cfg$ff3d_patch,
        cfg$ff3d_driver),
      ro = c(dirname(input), dirname(cfg$ff3d_ckpt), dirname(cfg$ff3d_entry)), rw = od,
      user = user, docker = docker, cidfile = cid),
    forestmamba = mask_docker(cfg$fm_image,
      c("bash", cfg$fm_entry, input, output, cfg$fm_ckpt, work, cfg$fm_driver,
        as.character(cfg$fm_seed)),
      ro = c(dirname(input), dirname(cfg$fm_ckpt), dirname(cfg$fm_entry),
             dirname(cfg$ff3d_driver)), rw = od, user = user, docker = docker, cidfile = cid))
  list(program = argv[1], args = argv[-1], output = output, cidfile = cid,
       timeout = m$timeout, peak_file = NULL)
}

## ---- host resources ------------------------------------------------------------------------
# Memory the kernel reports available, in GiB.
tcmp_mem_available_gib <- function(meminfo = "/proc/meminfo") {
  x <- grep("^MemAvailable:", readLines(meminfo), value = TRUE)
  if (length(x) != 1L) .tcmp_stop("cannot read MemAvailable")
  as.numeric(sub("^MemAvailable:\\s+([0-9]+) kB$", "\\1", x)) / 1024^2
}

# The lock both comparisons share, through the shared helpers of
# scripts/mask_run_lib.R (A12 item 9): a directory made atomically at
# work/locks/mask-comparison.lock under the main checkout.
tcmp_lock_path <- function(root = TCMP_ROOT) mask_lock_path(root)
tcmp_lock <- function(path, owner) mask_lock(path, owner, wait_s = 0)
tcmp_unlock <- function(path) mask_unlock(path)
# Takes the lock, waiting while another run holds it (polling every `poll_s`
# seconds, for at most `wait_s`). Returns the seconds waited.
tcmp_lock_wait <- function(path, owner, wait_s = 7200, poll_s = 30) {
  t0 <- Sys.time()
  mask_lock(path, owner, wait_s = wait_s, poll = poll_s)
  as.numeric(difftime(Sys.time(), t0, units = "secs"))
}

# The peak resident memory (KiB) the watchdog's GNU time wrote, the last
# number in its file (a stopped command adds a line before it); NA without one.
tcmp_read_peak <- function(path) {
  if (!file.exists(path)) return(NA_real_)
  x <- suppressWarnings(as.numeric(trimws(readLines(path, warn = FALSE))))
  x <- x[!is.na(x)]
  if (length(x)) x[length(x)] else NA_real_
}

# Whether a failed attempt is re-run (A12 item 11): only for a fault of the
# machine or the environment recognised before the method produces output.
# attempt: the runner's record of the attempt (status, exit, and for
# TreeisoNet stopped_by_watchdog and peak_rss_kib); runner: "r", "docker" or
# "python"; input_intact: whether the staged input still exists with its
# sealed SHA-256 after the attempt. Returns the reason for a re-run, or NA
# when the failure is recorded and not re-run: a CPU method is never re-run
# here (item 9), nor a run the runner stopped at its time limit, nor a method
# that exits with an error of its own.
tcmp_retry_reason <- function(attempt, runner, input_intact = TRUE) {
  st <- attempt$status; ex <- suppressWarnings(as.integer(attempt$exit))
  if (identical(st, "ok") || identical(runner, "r") || identical(st, "not run: memory"))
    return(NA_character_)
  if (!isTRUE(input_intact)) return("the staged input was missing or changed")
  if (identical(st, "stopped: time")) return(NA_character_)
  if (length(ex) == 1L && !is.na(ex) && ex %in% 125:127)
    return(sprintf("the %s did not start or its command could not be run (exit %d)",
                   if (runner == "docker") "container" else "process", ex))
  if (runner == "docker" && length(ex) == 1L && !is.na(ex) && ex == 137L)
    return("the container was killed under its memory cap (exit 137)")
  if (runner == "python" && isTRUE(attempt$stopped_by_watchdog)) {
    pk <- suppressWarnings(as.numeric(attempt$peak_rss_kib))
    if (length(pk) == 1L && is.finite(pk) && pk <= TCMP_TIN_PEAK_EST_GIB * 1024^2)
      return("the memory watchdog stopped it at or under the estimated peak")
  }
  NA_character_
}

# Peak resident memory of this R process (VmHWM), reset before a CPU method
# runs so that its receipt records the method's own peak.
tcmp_peak_reset <- function() tryCatch({ cat("5", file = "/proc/self/clear_refs"); TRUE },
                                       error = function(e) FALSE)
tcmp_peak_rss_kib <- function() {
  x <- grep("^VmHWM:", readLines("/proc/self/status"), value = TRUE)
  if (length(x) != 1L) return(NA_real_)
  as.numeric(sub("^VmHWM:\\s+([0-9]+) kB$", "\\1", x))
}

## ---- SegmentAnyTree parity helpers (A12 item 5) ------------------------------------------------
# A cloud staged exactly as the TEMPL plots are: rows in source order, LAS 1.4
# point format 6 on the 1 mm grid, the registered extra attributes dropped,
# src_index 1..n and the coordinate system written. Classes are kept as they
# are (a NEON clip keeps its ground class). For the plumbing run of the parity
# cell.
tcmp_stage_like_plots <- function(las, epsg, grid = TCMP_GRID) {
  for (nm in tcmp_extra_names(las)) las <- lidR::remove_lasattribute(las, nm)
  d <- data.table::copy(las@data)
  if ("ScanAngleRank" %in% names(d)) {
    d[, ScanAngle := as.numeric(ScanAngleRank)]; d[, ScanAngleRank := NULL]
  }
  for (k in intersect(c("R", "G", "B", "NIR"), names(d))) d[, (k) := NULL]
  if (!"Overlap_flag" %in% names(d)) d[, Overlap_flag := FALSE]
  if (!"ScannerChannel" %in% names(d)) d[, ScannerChannel := 0L]
  d[, src_index := seq_len(.N) + 0L]
  h <- lidR::LASheader(d)
  for (k in c("X scale factor", "Y scale factor", "Z scale factor")) h@PHB[[k]] <- grid
  out <- suppressWarnings(suppressMessages(lidR::LAS(d, h)))
  if (out@header@PHB[["Point Data Format ID"]] != 6L || out@header@PHB[["Version Minor"]] != 4L)
    .tcmp_stop("the staged cloud is not LAS 1.4 point format 6")
  tcmp_register(out, epsg)
}

# Whether two labellings of the same rows agree, as the parity check compares
# them. a, b: data.frames with the key columns and `label` (0 = unassigned).
# Rows whose key repeats within either table are left out of the comparison
# (and counted), since no key can tell them apart. Identity up to renumbering
# means a one-to-one renaming of instances, 0 kept as 0, maps every compared
# row's label in a to its label in b; identity as numbers means the labels
# are equal. Returns a one-row data.frame of counts and the two verdicts.
tcmp_partition_identity <- function(a, b, key = c("X", "Y", "Z")) {
  a <- data.table::as.data.table(a); b <- data.table::as.data.table(b)
  if (!all(c(key, "label") %in% names(a)) || !all(c(key, "label") %in% names(b)))
    .tcmp_stop("both tables need the key columns and label")
  ka <- a[, list(na = .N), by = key]; kb <- b[, list(nb = .N), by = key]
  ua <- a[ka[na == 1L], on = key, nomatch = NULL]
  ub <- b[kb[nb == 1L], on = key, nomatch = NULL]
  j <- merge(ua[, c(key, "label"), with = FALSE], ub[, c(key, "label"), with = FALSE],
             by = key, suffixes = c("_a", "_b"))
  pairs <- unique(j[, list(label_a, label_b)])
  one_to_one <- !anyDuplicated(pairs$label_a) && !anyDuplicated(pairs$label_b) &&
    all((pairs$label_a == 0) == (pairs$label_b == 0))
  dom <- j[, .N, by = list(label_a, label_b)][order(-N)][!duplicated(label_a)]
  dom <- dom[!duplicated(label_b)]
  agree <- sum(dom$N)
  data.frame(n_a = nrow(a), n_b = nrow(b), repeated_a = sum(ka$na[ka$na > 1L]),
             repeated_b = sum(kb$nb[kb$nb > 1L]), compared = nrow(j),
             only_a = nrow(ua) - nrow(j), only_b = nrow(ub) - nrow(j),
             disagree = nrow(j) - agree,
             identical_numbers = nrow(j) > 0 && all(j$label_a == j$label_b),
             identical_up_to_renumbering = nrow(j) > 0 && one_to_one,
             stringsAsFactors = FALSE)
}

# The benchmark arm's own detector function for a CPU method, from its driver
# script (sourced into a private environment; the drivers run nothing when
# sourced). Returns function(las, inst_path).
tcmp_cpu_detector <- function(method, cfg = tcmp_config()) {
  m <- .tcmp_method(method)
  if (m$runner != "r") .tcmp_stop(method, " is not a CPU method")
  env <- new.env()
  file <- switch(method, li2012 = "detect_li2012_native.R",
                 ptrees = "detect_lidrplugins_sweep.R", ams3d = "detect_ams3d_sweep.R")
  local({ commandArgs <- function(...) character() }, envir = env)
  path <- normalizePath(.tcmp_find(file))
  old <- setwd(cfg$root); on.exit(setwd(old), add = TRUE)   # the drivers find their libs from here
  sys.source(path, envir = env, toplevel.env = env)
  s <- cfg[[method]]
  switch(method,
    li2012 = function(las, inst_path) env$det_li2012(las, hmin = s$hmin, dt1 = s$dt1, dt2 = s$dt2,
                                                    R = s$R, inst_path = inst_path),
    ptrees = function(las, inst_path) env$det_ptrees(las, hmin = s$hmin, k = s$k,
                                                    inst_path = inst_path),
    ams3d = function(las, inst_path) env$det_ams3d(las, cd_ratio = s$cd_ratio,
                                                  cl_ratio = s$cl_ratio,
                                                  min_above = s$min_above, inst_path = inst_path))
}

# Runs a CPU method on one staged normalised input and returns the path of
# the labelled cloud its arm persists (write_instances_laz), which
# tcmp_read_output then reads back. Stops when the arm returns NULL (its own
# sign of a crash) or persists nothing.
tcmp_run_cpu <- function(method, input, inst_path, detector = tcmp_cpu_detector(method)) {
  if (file.exists(inst_path)) .tcmp_stop("refusing to overwrite ", inst_path)
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  las <- lidR::readLAS(input)
  det <- detector(las, inst_path)
  if (is.null(det)) .tcmp_stop(method, ": the arm returned no result (its crash signal)")
  if (!file.exists(inst_path)) .tcmp_stop(method, ": the arm persisted no labelled cloud")
  invisible(inst_path)
}

## ---- this study's SegmentAnyTree plumbing run (A12 items 5, 9 and 10) -------------------------
# The parity cell (SJER_046 at native density) staged exactly as the TEMPL
# plots are (tcmp_stage_like_plots), written to `input` (a LAS file). Returns
# the number of rows.
tcmp_plumbing_stage <- function(clip, input, epsg = 32611L) {
  las <- suppressWarnings(lidR::readLAS(clip))
  st <- tcmp_stage_like_plots(las, epsg)
  dir.create(dirname(input), recursive = TRUE, showWarnings = FALSE)
  tcmp_write_las(st, input)
  # The cell keeps its own classes (a NEON clip holds more than 0, 1 and 2).
  ck <- tcmp_check_input(input, seq_len(nrow(las@data)),
                         data.frame(X = las@data$X, Y = las@data$Y, Z = las@data$Z), epsg = epsg,
                         classes = sort(unique(las@data$Classification)))
  if (!ck$ok) {
    unlink(input)
    .tcmp_stop("the staged parity cell fails its read-back: ", paste(ck$problems, collapse = "; "))
  }
  nrow(las@data)
}

# The plumbing run's command, under the studies' container rules
# (mask_docker): the row-exact driver on the staged cell, its folder and the
# adapter code read-only, only `out_dir` writable. `docker` may name a
# stand-in for tests.
tcmp_plumbing_command <- function(image, input, out_dir, gpu, user, docker = "docker") {
  out <- file.path(out_dir, "predictions.laz")
  list(plumbing = list(
    argv = mask_docker(image, c("python3", file.path(gpu, "run_fgiemit_segmentanytree.py"),
                                input, out), ro = c(dirname(input), gpu), rw = out_dir,
                       user = user, docker = docker, cidfile = file.path(out_dir, "container.cid")),
    output = out, out_dir = out_dir, prepare = NULL))
}

# The plumbing record of this study: the shared comparison
# (parity_compare_plumbing: one label per input row, src_index intact, and
# identity up to renumbering with part (b)'s first merged output on every row
# whose coordinates are unique in both, the rows with repeated coordinates
# counted and left out) with the image and the study named. Written to
# `record`, which must not exist.
tcmp_plumbing_evaluate <- function(output, merged_b, n_input, image_id, record) {
  if (file.exists(record)) .tcmp_stop("a plumbing record exists at ", record)
  cmp <- parity_compare_plumbing(output, merged_b, n_input)
  r <- c(list(image_id = image_id, study = "templ", cell = SAT_PARITY$plot), as.list(cmp),
         list(finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)))
  dir.create(dirname(record), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(r, record, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  r
}

## ---- the scorer's bundle ---------------------------------------------------------------------
# What the shared scorer is handed for one plot, method, variant and class
# dimension: the reference read from its sealed root (checked first), the
# elevations of the sealed raw input (for the scorer's instance filter) and the
# method's labels from its run folder (pred.csv.gz, written by
# run_templ_comparison.R), laid out by tcmp_scorer_inputs(): exactly
# mask_score_plot()'s arguments, so do.call(mask_score_plot, bundle) scores it.
tcmp_bundle <- function(out, plot, method, variant = "primary", class_by = "class") {
  ref_root <- file.path(out, "reference"); in_root <- file.path(out, "inputs")
  tcmp_check_root(ref_root, file.path(plot, c("rows.csv.gz", "trees.csv")))
  rr <- data.table::fread(file.path(ref_root, plot, "rows.csv.gz"))
  tt <- utils::read.csv(file.path(ref_root, plot, "trees.csv"), stringsAsFactors = FALSE)
  pr <- data.table::fread(file.path(out, "runs", method, plot, "pred.csv.gz"))
  if (!identical(as.integer(pr$src_index), as.integer(rr$src_index)))
    .tcmp_stop(method, " ", plot, ": predictions do not cover the released rows in order")
  z <- NULL
  if (variant != "no_filter") {
    tcmp_check_root(in_root, file.path(plot, "raw.las"))
    raw <- lidR::readLAS(file.path(in_root, plot, "raw.las"), select = "xyz0")@data
    if (!identical(as.integer(raw[[TCMP_INDEX]]), as.integer(rr$src_index)))
      .tcmp_stop(plot, ": the raw input's rows differ from the reference's")
    z <- raw$Z
  }
  tcmp_scorer_inputs(rr, tt, pr$label, z = z, variant = variant, class_by = class_by)
}

## ---- scoring (A4, A7, A12) -------------------------------------------------------------------
# The declared counts the scorer's totals must reconcile with (A4; A7 checks 2,
# 5 and, after the runs, 3): scored trees per plot, snags, ignored trees, rows
# claimed by two labels, trees rooted within 12 m, and the diameter bands.
TCMP_EXPECT <- list(
  scored = c("4D06" = 24L, "4D07" = 28L, "4D09" = 23L, "4D11" = 39L, "4D12" = 26L,
             "4D13" = 27L, "4D14" = 15L, "4D15" = 13L),
  snags = 4L, ignored = 3L, ambiguous = 386L, inner = 111L,
  dbh = c(dbh_lt25 = 80L, dbh_25_40 = 48L, dbh_ge40 = 67L))
TCMP_MEASURES <- c("coverage", "recall", "F1", "PQ")   # O6: coverage primary, the rest beside it
TCMP_ALL_FP_MEASURES <- c("F1_all", "PQ_all")         # every unmatched prediction a false positive
TCMP_WITHOUT_4D06 <- "primary_without_4D06"          # O2's seven-plot sensitivity

# A7 check 5 on the real reference, for one plot and variant: the reference
# partition as the prediction must give coverage 1, recall 1, no false positive
# and nothing left out; no prediction must give coverage 0, no true positive
# and every scored tree a false negative. rr, tt: the plot's reference rows
# and trees; z: the raw input's elevations; score: the shared
# mask_score_plot. Returns one row per call (oracle, none) with pass.
tcmp_reference_check <- function(rr, tt, z, variant, score) {
  oracle <- ifelse(is.na(rr$tree), 0L, as.integer(rr$tree))
  one <- function(pred, what) {
    r <- do.call(score, tcmp_scorer_inputs(rr, tt, pred, z = z, variant = variant))$row
    pass <- if (what == "oracle")
      isTRUE(all.equal(r$coverage, 1)) && r$recall == 1 && r$FP == 0 && r$left_out == 0
    else r$coverage == 0 && r$TP == 0 && r$FN == r$n_scored
    data.frame(variant = variant, call = what, n_scored = r$n_scored, n_ignored = r$n_ignored,
               n_scored_absent = r$n_scored_absent, TP = r$TP, FP = r$FP, FN = r$FN,
               left_out = r$left_out, matched_ignored = r$matched_ignored,
               coverage = r$coverage, recall = r$recall, pass = pass, stringsAsFactors = FALSE)
  }
  rbind(one(oracle, "oracle"), one(integer(nrow(rr)), "none"))
}

# A7 check 3 after the runs, on the scorer's plot rows (columns method,
# variant, plot and mask_score_plot()$row's counts): per row, scored trees and
# substrate rows equal `expect` (data.frame variant, plot, n_scored,
# n_points), TP + FN equals the scored trees, and TP + FP + left out + matches
# to ignored trees equals the predictions with a substrate row; per method and
# variant, the scored trees sum to `totals[variant]`. Returns every check with
# its expected and observed value and pass.
tcmp_check_totals <- function(rows, expect, totals) {
  k <- match(paste(rows$variant, rows$plot), paste(expect$variant, expect$plot))
  if (anyNA(k)) .tcmp_stop("no expected counts for ", sum(is.na(k)), " scored rows")
  mk <- function(check, expected, observed)
    data.frame(check = check, method = rows$method, variant = rows$variant, plot = rows$plot,
               expected = as.numeric(expected), observed = as.numeric(observed),
               stringsAsFactors = FALSE)
  per_row <- rbind(
    mk("scored trees per plot", expect$n_scored[k], rows$n_scored),
    mk("substrate rows per plot", expect$n_points[k], rows$n_points),
    mk("TP + FN = scored trees", rows$n_scored, rows$TP + rows$FN),
    mk("TP + FP + left out + matched ignored = predictions", rows$n_pred_all,
       rows$TP + rows$FP + rows$left_out + rows$matched_ignored))
  g <- unique(rows[c("method", "variant")])
  tot <- do.call(rbind, lapply(seq_len(nrow(g)), function(i) {
    x <- rows[rows$method == g$method[i] & rows$variant == g$variant[i], , drop = FALSE]
    want <- totals[[g$variant[i]]]
    if (is.null(want)) .tcmp_stop("no declared total for variant ", g$variant[i])
    data.frame(check = c("scored trees in all", "TP + FN in all"), method = g$method[i],
               variant = g$variant[i], plot = "all", expected = c(want, want),
               observed = c(sum(x$n_scored), sum(x$TP + x$FN)), stringsAsFactors = FALSE)
  }))
  out <- rbind(per_row, tot)
  out$pass <- out$expected == out$observed
  out
}

# Pools one method's plot rows of one variant over `plots` (in plot order) by
# summing counts (the shared mask_pool) and adds each measure's percentile
# interval from the shared mask_pooled_interval, with the declared draws and
# seed; columns <measure>_lo and <measure>_hi.
tcmp_pool_row <- function(rows, plots, measures, B = TCMP_B, seed = TCMP_SEED,
                          pool = get0("mask_pool", mode = "function"),
                          interval = get0("mask_pooled_interval", mode = "function")) {
  if (!is.function(pool) || !is.function(interval))
    .tcmp_stop("source scripts/mask_score_lib.R for pooling")
  r <- rows[match(plots, rows$plot), , drop = FALSE]
  if (anyNA(r$plot)) .tcmp_stop("a declared plot has no scored row")
  out <- pool(r, plots)
  for (m in measures) {
    iv <- interval(r, m, B = B, seed = seed, plots = plots)
    out[[paste0(m, "_lo")]] <- iv$lo; out[[paste0(m, "_hi")]] <- iv$hi
  }
  out
}
