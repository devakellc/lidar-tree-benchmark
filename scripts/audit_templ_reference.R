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

# The TEMPL airborne crown-label audit (docs/templ-crown-audit-protocol.md):
# the release check, the identifier join across platforms, the source-point map
# of every airborne per-tree file to rows of the airborne cloud, the per-plot
# reference and coverage counts, the stem-slice offsets, the cloud's attributes,
# the inputs each method needs, and the admission of each plot. No detector or
# segmenter is run and nothing is scored. Beyond the protocol, and labelled as
# such: a ground check under the field stems, the height-dependent counts under
# three other settings of the cloth filter (ground_settings.csv, rings.csv), the
# unlabelled canopy share by ring, the shift from field positions to stem
# slices, core membership with tolerances and by stem slice, and the ambiguity
# under other definitions. None moves a position or changes a declared value.
#
# Reads (read-only): the raw files under RAW, checked against the pinned list
# FILES before anything else; <RAW>/../archive_listing.csv and
# <RAW>/../stac_items.json, written by download_external_templ.R.
# Writes under OUT:
#   release_check.csv       one row per pinned file: present, size, CRC-32, SHA-256
#   inventory_join.csv      one row per (plot, tree): field row, platforms, felled
#   attribute_provenance.csv  each attribute of the release and where it comes from
#   trees.csv               one row per field tree and per airborne label
#   plots.csv               one row per plot: every count, densities, centre
#                           checks, admission
#   cloud_attributes.csv    per plot: LAS version, point format, scale, returns,
#                           intensity, class codes, CRS, header WKT flag, records
#   inputs_by_method.csv    each method's required inputs and whether present
#   ground_settings.csv     per plot and filter setting: ground points, their
#                           elevation span, ground check, unlabelled canopy
#                           share, stem slices, warnings, largest rescale move
#   rings.csv               per plot, setting and ring: unlabelled canopy share
#   stem_shift.csv          per plot and setting, and pooled: field-to-slice shift
#   stem_offsets.csv        per labelled tree and setting: stem slice, offset,
#                           core membership by field position and by slice
#   stem_shift_dbh.csv      the shift's dependence on diameter, with plot effects
#   core_sensitivity.csv    per plot: reference trees with tolerances, by slice
#   ambiguity_definitions.csv  per plot: the share under other definitions
#   shared_pairs.csv        pairs of trees that claim the same rows
#   report_tables.md        the report's tables, rendered from these files
#   audit.json              the run: protocol commit, code blobs, inputs, versions
# lidR runs on one thread.
#
# Usage:
#   Rscript scripts/audit_templ_reference.R [RAW=<dir>] [FILES=<json>] [OUT=<dir>]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/templ/raw,
#           FILES = docs/templ-release-files.json of the repository,
#           OUT = $CLAUDE_JOB_DIR/templ_audit.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE, lidR.verbose = FALSE)
source(.find("templ_lib.R"))

# KEY=VALUE arguments as a named list (read with A[["KEY"]]); an argument
# without "=", or an unknown, repeated or empty key, stops.
.templ_audit_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE)))
    stop("templ: arguments are KEY=VALUE, not ",
         paste(args[!grepl("=", args, fixed = TRUE)], collapse = " "), call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  known <- c("RAW", "FILES", "OUT")
  bad <- setdiff(names(A), known)
  if (length(bad)) stop("templ: unknown argument ", paste0(bad, "=", collapse = " "),
                        "; known: ", paste0(known, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("templ: an argument is given twice", call. = FALSE)
  empty <- names(A)[!nzchar(unlist(A))]
  if (length(empty)) stop("templ: ", paste0(empty, "=", collapse = " "), " needs a value",
                          call. = FALSE)
  A
}

# Where each attribute of the release comes from (protocol, Inventory).
TEMPL_ATTRIBUTE_PROVENANCE <- data.frame(
  attribute = c("plot_id, tree_tag", "field_dbh_cm", "species_common_name_code", "X, Y",
                "snag (species code SNS)", "plot centre", "airborne per-tree points",
                "drone and backpack per-tree points", "tree-model DBH",
                "tree-model height", "tree-model volume, stem length, surface area",
                "tree height in the field table"),
  source = c("field inventory identifiers", "field: tape at 1.37 m, outside bark",
             "field", "field: distance and azimuth from the plot centre, in EPSG:6345",
             "field: dead standing tree recorded as a class",
             "drone orthophotos (targets), not released as a table",
             "LiDAR: transferred from backpack segments, corrected by hand",
             "LiDAR: segmented automatically, corrected by hand (backpack) or transferred",
             "LiDAR: SmartQSM on the backpack (BP-HDL32) tree clouds",
             "LiDAR: SmartQSM on the backpack (BP-HDL32) tree clouds",
             "LiDAR: SmartQSM on the backpack (BP-HDL32) tree clouds", "absent"),
  measured_in_field = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE,
                        FALSE, FALSE),
  reference = c("paper 3.3, 3.5; field tables", "paper 3.3", "paper 3.3, Table 3",
                "paper 3.3; catalogue (EPSG:6345)", "paper 3.3, Table 3", "paper 2.1",
                "paper 3.2.2", "paper 3.2.1, 3.2.2", "paper 3.4", "paper 3.4", "paper 3.4",
                "catalogue field-table columns; paper 3.3"),
  stringsAsFactors = FALSE)

# The cloud's attributes for the inputs-by-method table.
.templ_cloud_attributes <- function(plot, las, path) {
  d <- las@data; ph <- las@header@PHB
  crs <- sf::st_crs(las)
  wkt <- if (is.na(crs)) "" else crs$wkt
  cls <- table(d$Classification)
  rn <- if ("ReturnNumber" %in% names(d)) range(d$ReturnNumber) else c(NA, NA)
  nr <- if ("NumberOfReturns" %in% names(d)) range(d$NumberOfReturns) else c(NA, NA)
  it <- if ("Intensity" %in% names(d)) d$Intensity else NULL
  data.frame(
    plot = plot, file = basename(path),
    las_version = sprintf("%d.%d", ph[["Version Major"]], ph[["Version Minor"]]),
    point_format = ph[["Point Data Format ID"]], n_points = nrow(d),
    scale = paste(c(ph[["X scale factor"]], ph[["Y scale factor"]], ph[["Z scale factor"]]),
                  collapse = " "),
    offset = paste(c(ph[["X offset"]], ph[["Y offset"]], ph[["Z offset"]]), collapse = " "),
    return_number = paste(rn, collapse = "-"), number_of_returns = paste(nr, collapse = "-"),
    n_first = if ("ReturnNumber" %in% names(d)) sum(d$ReturnNumber == 1L) else NA,
    intensity = if (is.null(it)) "absent" else sprintf("%d-%d, %d distinct", min(it), max(it),
                                                       length(unique(it))),
    classes = paste(sprintf("%s:%d", names(cls), as.integer(cls)), collapse = " "),
    withheld = if ("Withheld_flag" %in% names(d)) sum(d$Withheld_flag) else NA,
    gpstime = if ("gpstime" %in% names(d)) sprintf("%.3f-%.3f", min(d$gpstime), max(d$gpstime))
      else "absent",
    crs_epsg = if (is.na(crs)) NA_integer_ else as.integer(crs$epsg),
    crs_name = if (is.na(crs)) "none" else sub("^\\s*\\w+\\[\"([^\"]*)\".*$", "\\1",
                                              strsplit(wkt, "\n")[[1]][1]),
    crs_vertical = grepl("VERTCRS|VERT_CS|VERTICAL", wkt),
    z_range = sprintf("%.2f-%.2f", min(d$Z), max(d$Z)),
    extra_bytes = paste(setdiff(names(d), c(
      "X", "Y", "Z", "gpstime", "Intensity", "ReturnNumber", "NumberOfReturns",
      "ScanDirectionFlag", "EdgeOfFlightline", "Classification", "ScannerChannel",
      "Synthetic_flag", "Keypoint_flag", "Withheld_flag", "Overlap_flag", "ScanAngle",
      "ScanAngleRank", "UserData", "PointSourceID", "R", "G", "B", "NIR")), collapse = " "),
    point_class_is_classification = "PointClass" %in% names(d) &&
      isTRUE(all(d$PointClass == d$Classification)),
    header_wkt_flag = isTRUE(ph[["Global Encoding"]][["WKT"]]),
    vlr_records = paste(vapply(las@header@VLR, function(v) paste(v[["user ID"]],
                                                                 v[["record ID"]]), ""),
                        collapse = "; "),
    n_evlr = length(las@header@EVLR),
    stringsAsFactors = FALSE)
}

# git blob of a repository file (NA outside a git checkout).
.templ_blob <- function(rel) {
  out <- tryCatch(system2("git", shQuote(c("-C", .ROOT, "hash-object", rel)), stdout = TRUE,
                          stderr = FALSE), error = function(e) NA_character_, warning = function(w)
                            NA_character_)
  if (length(out) != 1L) NA_character_ else out
}

.templ_git <- function(...) {
  out <- tryCatch(system2("git", shQuote(c("-C", .ROOT, ...)), stdout = TRUE, stderr = FALSE),
                  error = function(e) NA_character_, warning = function(w) NA_character_)
  if (!length(out)) NA_character_ else out[1]
}

# One plot: the map, the counts, the per-tree rows and the descriptive tables.
templ_audit_plot <- function(plot, raw, files, field, join, items) {
  las_rel <- files$path[startsWith(files$path, paste0(plot, "/Point_cloud/ALS/")) &
                          endsWith(files$path, ".las")]
  if (length(las_rel) != 1L) stop("templ: ", plot, " needs one airborne cloud, found ",
                                  length(las_rel), call. = FALSE)
  las_path <- file.path(raw, las_rel)
  las <- lidR::readLAS(las_path)
  ph <- las@header@PHB
  scale <- c(ph[["X scale factor"]], ph[["Y scale factor"]], ph[["Z scale factor"]])
  offset <- c(ph[["X offset"]], ph[["Y offset"]], ph[["Z offset"]])
  attrs <- .templ_cloud_attributes(plot, las, las_path)
  d <- las@data
  centre <- templ_centre(d$X, d$Y)
  uc <- templ_item_bbox_centre(items, paste0(plot, "-uls"))
  centre_diff <- if (is.null(uc)) NA_real_ else sqrt((uc[["x"]] - centre$x)^2 +
                                                       (uc[["y"]] - centre$y)^2)
  H <- lapply(stats::setNames(TEMPL_GROUND_VARIANTS$variant, TEMPL_GROUND_VARIANTS$variant),
              function(v) templ_heights(las, variant = v))
  h <- H[["declared"]]
  excluded <- d$Classification %in% TEMPL_NOISE_CLASSES |
    (if ("Withheld_flag" %in% names(d)) d$Withheld_flag %in% TRUE else FALSE)
  cloud <- data.frame(X = d$X, Y = d$Y, Z = d$Z, hag = h$hag,
                      first = if ("ReturnNumber" %in% names(d)) d$ReturnNumber == 1L else NA,
                      excluded = excluded)
  tree_rel <- sort(files$path[startsWith(files$path,
                                         paste0(plot, "/Point_cloud/ALS/Individual_Trees/"))])
  ids <- templ_tree_name(tree_rel)
  trees <- lapply(seq_along(tree_rel), function(i) {
    x <- templ_read_xyz(file.path(raw, tree_rel[i]))
    list(tree = ids$tree[i], xyz = x$xyz, d = x$d, n_skipped = x$n_skipped, n_cols = x$n_cols,
         n_duplicate = x$n_duplicate)
  })
  map <- templ_map_points(cloud[, c("X", "Y", "Z")], scale, offset, trees)
  f <- field[field$plot == plot, , drop = FALSE]
  f$dist_centre <- sqrt((f$E - centre$x)^2 + (f$N - centre$y)^2)
  f$in_core <- templ_in_core(f$dist_centre)
  jp <- join[join$plot == plot, , drop = FALSE]
  f$als <- f$tree %in% jp$tree[jp$als]
  f$reference <- f$als & f$in_core
  f$snag <- f$species == TEMPL_SNAG_CODE
  reference <- f$tree[f$reference]
  counts <- templ_plot_counts(map, cloud, centre, reference)
  tc <- templ_tree_counts(map, cloud, centre)
  so <- templ_stem_offsets(map, cloud, f[f$als, c("tree", "E", "N")])
  # core membership with tolerances (no position is moved)
  for (tol in TEMPL_CORE_TOLS)
    f[[sprintf("in_core_tol%g", tol)]] <- templ_in_core(f$dist_centre, tol = tol)
  core_sens <- data.frame(plot = plot, declared = sum(f$reference),
                          tol_0.1 = sum(f$als & f$in_core_tol0.1),
                          tol_1 = sum(f$als & f$in_core_tol1))
  # every filter setting: ground, check, share, rings, shift, membership by slice
  gs <- list(); rg <- list(); sh <- list(); of <- list()
  for (v in names(H)) {
    cv <- cloud; cv$hag <- H[[v]]$hag
    kv <- templ_plot_counts(map, cv, centre, reference)
    gc <- templ_ground_check(cv, f)
    sv <- templ_stem_offsets(map, cv, f[f$als, c("tree", "E", "N")])
    sv_ref <- sv[sv$tree %in% reference, , drop = FALSE]
    gs[[v]] <- data.frame(plot = plot, variant = v, n_ground = H[[v]]$n_ground,
                          ground_span_m = H[[v]]$ground_span,
                          ground_check_n = gc[["n"]], ground_check_median = gc[["median"]],
                          ground_check_max = gc[["max"]], ground_check_over_0.5 = gc[["n_over"]],
                          unlabelled_canopy_share = kv$unlabelled_canopy_share,
                          unlabelled_below2 = kv$unlabelled_below2,
                          unlabelled_2plus = kv$unlabelled_2plus,
                          n_stem_offsets = sum(!is.na(sv_ref$stem_offset_m)),
                          max_rescale_move_m = H[[v]]$max_move_m,
                          n_warnings = length(H[[v]]$warnings),
                          warnings = paste(H[[v]]$warnings, collapse = " | "))
    rg[[v]] <- cbind(data.frame(plot = plot, variant = v),
                     templ_ring_shares(map, cv, centre))
    sh[[v]] <- cbind(data.frame(plot = plot, variant = v), templ_stem_shift(sv_ref))
    sv$slice_dist_centre <- sqrt((sv$slice_x - centre$x)^2 + (sv$slice_y - centre$y)^2)
    k <- match(sv$tree, f$tree)
    sv$in_core_field <- f$in_core[k]
    sv$in_core_slice <- ifelse(is.na(sv$slice_dist_centre), sv$in_core_field,
                               templ_in_core(sv$slice_dist_centre))
    sv$reference <- f$reference[k]; sv$dbh_cm <- f$dbh_cm[k]
    of[[v]] <- cbind(data.frame(plot = plot, variant = v), sv)
    core_sens[[paste0("by_slice_", v)]] <- sum(sv$in_core_slice)
    core_sens[[paste0("slices_", v)]] <- sum(!is.na(sv$slice_dist_centre))
    core_sens[[paste0("enter_", v)]] <- paste(sv$tree[!sv$in_core_field & sv$in_core_slice],
                                              collapse = " ")
    core_sens[[paste0("leave_", v)]] <- paste(sv$tree[sv$in_core_field & !sv$in_core_slice],
                                              collapse = " ")
  }
  amb <- cbind(data.frame(plot = plot), templ_ambiguity_alternatives(map, tc, reference))
  pairs <- templ_shared_pairs(map)
  if (nrow(pairs)) pairs <- cbind(data.frame(plot = plot), pairs)
  pos <- paste(f$E, f$N)
  fi <- data.frame(tree = ids$tree, file = basename(tree_rel),
                   decimals = vapply(trees, function(t) as.integer(t$d), integer(1)),
                   n_skipped_lines = vapply(trees, function(t) as.integer(t$n_skipped), integer(1)),
                   n_cols = vapply(trees, function(t) as.integer(t$n_cols), integer(1)),
                   n_duplicate_points = vapply(trees, function(t) as.integer(t$n_duplicate),
                                               integer(1)))
  tr <- merge(f, fi, by = "tree", all = TRUE)
  tr <- merge(tr, tc, by = "tree", all = TRUE)
  tr <- merge(tr, so, by = "tree", all.x = TRUE)
  tr$plot <- plot
  ref_off <- tr$stem_offset_m[tr$reference %in% TRUE]
  ref_off <- ref_off[!is.na(ref_off)]
  gc <- templ_ground_check(cloud, f)
  pr <- data.frame(
    plot = plot, centre_x = centre$x, centre_y = centre$y, max_dist = centre$max_dist,
    drone_centre_diff = centre_diff, ground = h$ground, n_ground = h$n_ground,
    n_field = nrow(f), n_field_snags = sum(f$snag), n_felled = sum(!f$als),
    n_field_outside_core = sum(!f$in_core), n_als_files = length(tree_rel),
    n_reference = length(reference), n_reference_snags = sum(f$reference & f$snag),
    decimals = paste(sort(unique(fi$decimals)), collapse = " "),
    n_skipped_lines = sum(fi$n_skipped_lines),
    n_duplicate_points = sum(fi$n_duplicate_points),
    counts,
    n_stem_offsets = length(ref_off),
    stem_offset_median = if (length(ref_off)) stats::median(ref_off) else NA_real_,
    stem_offset_max = if (length(ref_off)) max(ref_off) else NA_real_,
    n_stem_offset_over_1m = sum(ref_off > 1),
    unlabelled_rows = sum(map$rows$n_claims == 0L),
    n_field_shared_position = sum(pos %in% pos[duplicated(pos)]),
    ground_check_n = gc[["n"]], ground_check_median = gc[["median"]],
    ground_check_max = gc[["max"]], ground_check_over_0.5 = gc[["n_over"]],
    stringsAsFactors = FALSE)
  list(plot = pr, trees = tr, attrs = attrs, ground = do.call(rbind, gs),
       rings = do.call(rbind, rg), shift = do.call(rbind, sh), core = core_sens,
       ambiguity = amb, pairs = pairs, offsets = do.call(rbind, of))
}

# Markdown table of a data.frame (numbers formatted by the caller).
.templ_md <- function(x) {
  x <- as.data.frame(x)
  x[] <- lapply(x, function(v) trimws(as.character(v)))
  c(paste("|", paste(names(x), collapse = " | "), "|"),
    paste("|", paste(rep("---", ncol(x)), collapse = " | "), "|"),
    apply(x, 1, function(r) paste("|", paste(r, collapse = " | "), "|")))
}
.templ_pct <- function(v, k = 1) ifelse(is.na(v), "NA", sprintf(paste0("%.", k, "f%%"), 100 * v))
.templ_int <- function(v) formatC(v, format = "d", big.mark = ",")

# The report's tables, rendered from the output tables of a run.
templ_report_tables <- function(plots, trees, ground, rings, shift, core, amb) {
  out <- c("# Tables of the TEMPL audit, rendered from its outputs", "")
  sec <- function(title, tab) out <<- c(out, paste("##", title), "", .templ_md(tab), "")
  sec("Source-point map (plots.csv)", data.frame(
    Plot = plots$plot, `Cloud points` = .templ_int(plots$n_rows),
    `Within 25 m` = .templ_int(plots$n_context), `Label points` = .templ_int(plots$n_tree_points),
    Duplicates = .templ_int(plots$n_duplicate_points), Exact = .templ_int(plots$n_exact),
    Nearest = .templ_int(plots$n_nearest), `Rows, one label` = .templ_int(plots$rows_one_tree),
    `Rows, two labels` = .templ_int(plots$rows_several),
    `Ambiguous share of claimed rows` = .templ_pct(plots$ambiguous_share, 3),
    `Unlabelled, below 2 m` = .templ_int(plots$unlabelled_below2),
    `Unlabelled, 2 m and above` = .templ_int(plots$unlabelled_2plus), check.names = FALSE))
  sec("Reference and coverage, declared ground (plots.csv)", data.frame(
    Plot = plots$plot, `Reference trees (snags)` = sprintf("%d (%d)", plots$n_reference,
                                                           plots$n_reference_snags),
    `Their labelled rows` = .templ_int(plots$reference_rows),
    `Share outside the core` = .templ_pct(plots$reference_outside_share),
    `Density, all returns (per m²)` = sprintf("%.1f", plots$pdens_core),
    `Density, first returns (per m²)` = sprintf("%.1f", plots$frdens_core),
    `Canopy points in core` = .templ_int(plots$n_core_canopy),
    `Labelled by a reference tree` = .templ_int(plots$core_canopy_reference),
    `Unlabelled canopy share` = .templ_pct(plots$unlabelled_canopy_share), check.names = FALSE))
  gw <- reshape(ground[, c("plot", "variant", "unlabelled_canopy_share")], idvar = "plot",
                timevar = "variant", direction = "wide")
  sec("Unlabelled canopy share by cloth-filter setting (ground_settings.csv)", data.frame(
    Plot = gw$plot, Declared = .templ_pct(gw$unlabelled_canopy_share.declared),
    `last_returns = FALSE` = .templ_pct(gw$unlabelled_canopy_share.last_false),
    `Slope smoothing` = .templ_pct(gw$unlabelled_canopy_share.slope),
    `Slope smoothing, last_returns = FALSE` = .templ_pct(gw$unlabelled_canopy_share.slope_last_false),
    check.names = FALSE))
  sec("Ground check by setting (ground_settings.csv)", data.frame(
    Plot = ground$plot, Setting = ground$variant, `Ground points` = .templ_int(ground$n_ground),
    `Span, 2nd-98th percentile (m)` = sprintf("%.1f", ground$ground_span_m),
    `Lowest height near stems, median (m)` = sprintf("%.2f", ground$ground_check_median),
    `Maximum (m)` = sprintf("%.2f", ground$ground_check_max),
    `Stems over 0.5 m` = sprintf("%d of %d", ground$ground_check_over_0.5, ground$ground_check_n),
    `Reference trees with a stem slice` = ground$n_stem_offsets,
    Warnings = ground$n_warnings, check.names = FALSE))
  # plots whose declared ground check fails (median lowest height near the
  # stems above 0.5 m) also get a row with slope smoothing
  failed <- ground$plot[ground$variant == "declared" & ground$ground_check_median > 0.5]
  rd <- rings[rings$variant == "declared" | (rings$variant == "slope" & rings$plot %in% failed), ]
  rd$plot <- ifelse(rd$variant == "declared", rd$plot, paste0(rd$plot, ", slope smoothing"))
  rw <- reshape(rd[, c("plot", "ring", "share")], idvar = "plot", timevar = "ring",
                direction = "wide")
  rt <- data.frame(Plot = rw$plot, check.names = FALSE)
  for (k in grep("^share", names(rw), value = TRUE))
    rt[[paste(sub("^share\\.", "", k), "m")]] <- .templ_pct(rw[[k]])
  sec("Unlabelled canopy share by ring, declared ground (rings.csv)", rt)
  sd <- shift[shift$variant == "declared" |
                (shift$variant == "slope" & shift$plot %in% c(failed, "all")), ]
  sd <- sd[order(sd$variant != "declared", sd$plot == "all", sd$plot), ]
  sec("Shift from field position to stem slice (stem_shift.csv)", data.frame(
    Plot = sd$plot, Setting = sd$variant, Trees = sd$n, `Left out (> 2 m)` = sd$n_left_out,
    `Mean dx (m)` = sprintf("%+.2f", sd$mean_dx), `Mean dy (m)` = sprintf("%+.2f", sd$mean_dy),
    `SD dx (m)` = sprintf("%.2f", sd$sd_dx), `SD dy (m)` = sprintf("%.2f", sd$sd_dy),
    `Median offset (m)` = sprintf("%.2f", sd$median_offset),
    `Median residual (m)` = sprintf("%.2f", sd$median_residual), check.names = FALSE))
  dash <- function(x) ifelse(nzchar(x), x, "-")
  sec("Core membership (core_sensitivity.csv)", data.frame(
    Plot = core$plot, Declared = core$declared, `Tolerance 0.1 m` = core$tol_0.1,
    `Tolerance 1 m` = core$tol_1, `By stem slice, declared ground` = core$by_slice_declared,
    `Enter` = dash(core$enter_declared), `Leave` = dash(core$leave_declared),
    `By stem slice, slope smoothing` = core$by_slice_slope,
    `Enter ` = dash(core$enter_slope), `Leave ` = dash(core$leave_slope),
    check.names = FALSE))
  sec("Ambiguity under other definitions (ambiguity_definitions.csv)", data.frame(
    Plot = amb$plot, `Claimed rows (declared)` = .templ_pct(amb$share_rows, 3),
    `Label points` = .templ_pct(amb$share_label_points, 2),
    `All cloud rows` = .templ_pct(amb$share_all_rows, 3),
    `Reference trees over 1% shared` = amb$trees_over_1pct,
    `Pair sharing most (rows)` = ifelse(is.na(amb$top_pair), "-",
                                        sprintf("%s (%d)", amb$top_pair, amb$top_pair_rows)),
    `Claimed rows without that pair` = .templ_pct(amb$share_without_pair, 3), check.names = FALSE))
  out
}

run_main <- function() {
  A <- .templ_audit_args()
  raw <- normalizePath(if (is.null(A[["RAW"]])) file.path(.job_dir(), "external", "templ", "raw")
                       else A[["RAW"]], mustWork = TRUE)
  lst <- if (is.null(A[["FILES"]])) file.path(.ROOT, "docs", "templ-release-files.json") else
    A[["FILES"]]
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "templ_audit") else A[["OUT"]]
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  started <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

  files <- templ_release_files(lst)
  v <- templ_verify_raw(raw, files)
  utils::write.csv(v, file.path(out, "release_check.csv"), row.names = FALSE)
  okv <- v$present & v$bytes_ok & v$crc32_ok & v$sha256_ok
  if (!all(okv)) stop("templ: ", sum(!okv), " pinned files fail their check, first: ",
                      v$path[!okv][1], call. = FALSE)
  cat(sprintf("templ: %d pinned files verified (size, CRC-32, SHA-256)\n", nrow(v)))

  top <- dirname(raw)
  listing <- utils::read.csv(file.path(top, "archive_listing.csv"), stringsAsFactors = FALSE,
                             colClasses = c(crc32 = "character"))
  members <- substring(listing$name, nchar(TEMPL_ARCHIVE_ROOT) + 1L)
  members <- members[startsWith(listing$name, TEMPL_ARCHIVE_ROOT) & !endsWith(listing$name, "/")]
  items <- jsonlite::fromJSON(file.path(top, "stac_items.json"), simplifyVector = FALSE)

  field <- do.call(rbind, lapply(TEMPL_PLOTS, function(p)
    templ_read_field(file.path(raw, p, "Field_Inventory", paste0(p, ".csv")), p)))
  join <- templ_join(field, members)
  utils::write.csv(join, file.path(out, "inventory_join.csv"), row.names = FALSE)
  utils::write.csv(TEMPL_ATTRIBUTE_PROVENANCE, file.path(out, "attribute_provenance.csv"),
                   row.names = FALSE)

  res <- lapply(TEMPL_PLOTS, function(p) {
    cat("templ: auditing", p, "\n")
    templ_audit_plot(p, raw, files, field, join, items)
  })
  pick <- function(k) do.call(rbind, lapply(res, `[[`, k))
  plots <- pick("plot")
  adm <- templ_admission(plots$ambiguous_share, plots$n_reference, plots$max_dist,
                         plots$drone_centre_diff)
  plots <- cbind(plots, adm)
  trees <- pick("trees")
  trees <- trees[, c("plot", setdiff(names(trees), "plot"))]
  attrs <- pick("attrs"); ground <- pick("ground"); rings <- pick("rings")
  shift <- pick("shift"); core <- pick("core"); amb <- pick("ambiguity")
  pairs <- do.call(rbind, Filter(nrow, lapply(res, `[[`, "pairs")))
  if (is.null(pairs)) pairs <- data.frame(plot = character(), tree_a = integer(),
                                          tree_b = integer(), rows = integer())
  # the pooled shift and its dependence on diameter, per filter setting
  offsets <- pick("offsets")
  dbh <- list()
  for (v in TEMPL_GROUND_VARIANTS$variant) {
    o <- offsets[offsets$variant == v & offsets$reference %in% TRUE, ]
    shift <- rbind(shift, cbind(data.frame(plot = "all", variant = v),
                                templ_stem_shift_pooled(o)))
    u <- o[!is.na(o$stem_offset_m) & o$stem_offset_m <= TEMPL_SHIFT_MAX, ]
    for (y in c("dx", "dy")) {
      cf <- summary(stats::lm(stats::as.formula(paste(y, "~ dbh_cm + plot")), u))$coefficients
      dbh[[paste(v, y)]] <- data.frame(variant = v, response = y, per_cm = cf["dbh_cm", 1],
                                       se = cf["dbh_cm", 2], p = cf["dbh_cm", 4], n = nrow(u))
    }
  }
  dbh <- do.call(rbind, dbh)
  has <- c(full_cloud = all(plots$unlabelled_rows > 0), coords = TRUE,
           ground = all(plots$ground == "class 2"),
           first = all(!is.na(attrs$n_first) & attrs$n_first > 0))
  inputs <- templ_method_inputs(has)
  w <- function(x, f) utils::write.csv(x, file.path(out, f), row.names = FALSE)
  w(plots, "plots.csv"); w(trees, "trees.csv"); w(attrs, "cloud_attributes.csv")
  w(inputs, "inputs_by_method.csv"); w(ground, "ground_settings.csv"); w(rings, "rings.csv")
  w(shift, "stem_shift.csv"); w(dbh, "stem_shift_dbh.csv"); w(core, "core_sensitivity.csv")
  w(amb, "ambiguity_definitions.csv"); w(pairs, "shared_pairs.csv")
  w(offsets, "stem_offsets.csv")
  writeLines(templ_report_tables(plots, trees, ground, rings, shift, core, amb),
             file.path(out, "report_tables.md"))

  code <- c("scripts/templ_lib.R", "scripts/audit_templ_reference.R",
            "scripts/download_external_templ.R", "docs/templ-crown-audit-protocol.md",
            "docs/templ-release-files.json")
  rec <- list(
    study = "TEMPL airborne crown-label audit", started = started,
    finished = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    head = .templ_git("rev-parse", "HEAD"),
    protocol_commit = .templ_git("log", "-1", "--format=%H %cI", "--",
                                 "docs/templ-crown-audit-protocol.md"),
    code_blobs = as.list(stats::setNames(vapply(code, .templ_blob, character(1)), code)),
    pinned_list_sha256 = digest::digest(file = lst, algo = "sha256"),
    raw = raw, n_files_verified = nrow(v), lidr_threads = 1L,
    ground_variants = TEMPL_GROUND_VARIANTS,
    r = R.version.string, lidR = as.character(utils::packageVersion("lidR")),
    RCSF = as.character(utils::packageVersion("RCSF")),
    data.table = as.character(utils::packageVersion("data.table")),
    admitted = plots$plot[plots$admitted], n_admitted = sum(plots$admitted),
    comparison_possible = sum(plots$admitted) >= TEMPL_MIN_PLOTS,
    ground_sources = stats::setNames(as.list(plots$ground), plots$plot))
  jsonlite::write_json(rec, file.path(out, "audit.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA)

  op <- options(width = 220); on.exit(options(op), add = TRUE)
  cat("\n== identifier join\n")
  print(aggregate(cbind(in_field, als, uls, bls_e2, bls_hovermap, qsm, felled, no_field) ~ plot,
                  join, sum))
  cat("\n== felled (field row, no airborne label)\n")
  print(merge(join[join$felled, c("plot", "tree")], field, by = c("plot", "tree")))
  cat("\n")
  writeLines(templ_report_tables(plots, trees, ground, rings, shift, core, amb))
  cat("\n== shift against diameter (stem_shift_dbh.csv)\n"); print(dbh, row.names = FALSE)
  cat("\n== map checks\n")
  print(plots[, c("plot", "max_dist", "drone_centre_diff", "decimals", "n_dup_rows",
                  "max_match_dist_m", "min_second_dist_m", "n_beyond_context", "n_excluded",
                  "n_field_shared_position")], digits = 4, row.names = FALSE)
  cat("\n== inputs by method\n"); print(inputs, row.names = FALSE)
  cat(sprintf("\ntempl: %d of %d plots admitted (%s); outputs in %s\n", sum(plots$admitted),
              nrow(plots), paste(plots$plot[plots$admitted], collapse = ", "), out))
}

if (sys.nframe() == 0L) run_main()
