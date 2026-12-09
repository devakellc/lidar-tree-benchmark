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
# Sealed inputs and reference bundles of the TEMPL crown-mask comparison, as
# Amendment 1 of docs/templ-crown-audit-protocol.md declares them (A3, A4, A7
# checks before the runs, decisions in A11). Runs no detector or segmenter and
# scores nothing.
#
#   STAGE=inputs     per admitted plot: the release files checked against the
#                    pinned list, ground classified (cloth filter, slope
#                    smoothing, 1 mm copy, one lidR thread), heights, the raw and
#                    normalised inputs written as LAS with src_index and read
#                    back, and the label-free ground check. Writes
#                    <OUT>/inputs/<plot>/{raw.las, normalized.las, heights.csv.gz,
#                    input.json} and <OUT>/inputs/inputs.csv, then seals the root.
#   STAGE=reference  needs the sealed inputs. Per admitted plot: the audit's
#                    source-point map recomputed with its code and compared tree
#                    by tree with the audit's trees.csv; the labelled trees'
#                    roles; per row the labelled tree, the rows claimed twice and
#                    the rows below 2 m; the unlabelled canopy share against the
#                    audit's value for the same ground setting. Writes
#                    <OUT>/reference/<plot>/{rows.csv.gz, trees.csv,
#                    reference.json} and <OUT>/reference/reference.csv, then seals
#                    the root. Nothing under it is ever given to a method.
#
# Usage:
#   Rscript scripts/prepare_templ_comparison.R STAGE=inputs|reference [OUT=<dir>]
#       [RAW=<dir>] [FILES=<json>] [AUDIT=<dir>] [PLOTS=4D06,...]
# Defaults: OUT = $CLAUDE_JOB_DIR/templ_comparison, RAW =
# $CLAUDE_JOB_DIR/external/templ/raw, FILES = docs/templ-release-files.json,
# AUDIT = $CLAUDE_JOB_DIR/templ_audit (the audit's outputs, checked against
# the SHA-256 pinned on results/templ-mask-comparison-results.md). A root that
# exists is never rewritten. One plot is held in memory at a time.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE, lidR.verbose = FALSE)
source(.find("templ_comparison_lib.R"))

# The audit outputs this stage reads, pinned on the comparison's status page.
TCMP_AUDIT_SHA256 <- c(
  trees.csv = "6d35fe3531344db96e37ed5d0c402e766aed4ba1913f730494c37d40c9e2170e",
  plots.csv = "a5102cd1ec4dca1ca4f2b0775080a27f52afc492b9af6c78b5f7907504d7331e",
  ground_settings.csv = "7a7dfabb5fc29f1800b8ba514e113defed2710e6d683956439b2836ce86335e1")

.tcmp_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE))) stop("tcmp: arguments are KEY=VALUE", call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), c("STAGE", "OUT", "RAW", "FILES", "AUDIT", "PLOTS"))
  if (length(bad)) stop("tcmp: unknown argument ", paste0(bad, "=", collapse = " "), call. = FALSE)
  if (anyDuplicated(names(A))) stop("tcmp: an argument is given twice", call. = FALSE)
  A
}

.tcmp_identity <- function() {
  scripts <- c("scripts/templ_comparison_lib.R", "scripts/prepare_templ_comparison.R",
               "scripts/templ_lib.R", "docs/templ-crown-audit-protocol.md")
  head <- tryCatch(system2("git", c("-C", shQuote(.ROOT), "rev-parse", "HEAD"), stdout = TRUE),
                   error = function(e) NA_character_)
  dirty <- tryCatch(length(system2("git", c("-C", shQuote(.ROOT), "status", "--porcelain", "--",
                                            scripts), stdout = TRUE)) > 0,
                    error = function(e) NA)
  list(git_head = head, uncommitted_changes = dirty,
       sha256 = as.list(stats::setNames(vapply(file.path(.ROOT, scripts), tcmp_sha256,
                                               character(1)), scripts)),
       r = R.version.string, lidR = as.character(utils::packageVersion("lidR")),
       rlas = as.character(utils::packageVersion("rlas")),
       RCSF = as.character(utils::packageVersion("RCSF")),
       data.table = as.character(utils::packageVersion("data.table")))
}

.tcmp_release <- function(raw, files, plot) {
  las_rel <- files$path[startsWith(files$path, paste0(plot, "/Point_cloud/ALS/")) &
                          endsWith(files$path, ".las")]
  field_rel <- file.path(plot, "Field_Inventory", paste0(plot, ".csv"))
  tree_rel <- sort(files$path[startsWith(files$path,
                                         paste0(plot, "/Point_cloud/ALS/Individual_Trees/"))])
  if (length(las_rel) != 1L || !field_rel %in% files$path)
    stop("tcmp: ", plot, " needs one airborne cloud and its field table", call. = FALSE)
  list(las = las_rel, field = field_rel, trees = tree_rel)
}

.tcmp_verify <- function(raw, files, rel) {
  v <- templ_verify_raw(raw, files[files$path %in% rel, , drop = FALSE])
  ok <- v$present & v$bytes_ok & v$crc32_ok & v$sha256_ok
  if (!all(ok)) stop("tcmp: ", sum(!ok), " release files fail their check, first: ",
                     v$path[!ok][1], call. = FALSE)
  nrow(v)
}

stage_inputs <- function(out, raw, files, plots) {
  root <- file.path(out, "inputs"); part <- paste0(root, ".partial")
  if (file.exists(root) || file.exists(part))
    stop("tcmp: ", root, " (or its partial copy) exists; inputs are written once", call. = FALSE)
  dir.create(part, recursive = TRUE)
  rows <- list()
  for (p in plots) {
    cat(sprintf("tcmp: inputs %s\n", p))
    rl <- .tcmp_release(raw, files, p)
    .tcmp_verify(raw, files, c(rl$las, rl$field))
    las <- lidR::readLAS(file.path(raw, rl$las))
    n <- nrow(las@data)
    xyz <- data.frame(X = las@data$X, Y = las@data$Y, Z = las@data$Z)
    first <- las@data$ReturnNumber == 1L
    g <- tcmp_ground(las)
    rm(las); invisible(gc(verbose = FALSE))
    d <- file.path(part, p); dir.create(d)
    raw_las <- tcmp_register(g$raw)
    nrm_las <- tcmp_register(g$normalized)
    tcmp_write_las(raw_las, file.path(d, "raw.las"))
    tcmp_write_las(nrm_las, file.path(d, "normalized.las"))
    kept <- as.integer(g$normalized@data[[TCMP_INDEX]])
    ck_raw <- tcmp_check_input(file.path(d, "raw.las"), seq_len(n), xyz)
    ck_nrm <- tcmp_check_input(file.path(d, "normalized.las"), kept,
                               data.frame(X = xyz$X[kept], Y = xyz$Y[kept], Z = g$hag[kept]))
    if (!ck_raw$ok || !ck_nrm$ok)
      stop("tcmp: ", p, ": an input fails its read-back: ",
           paste(c(ck_raw$problems, ck_nrm$problems), collapse = "; "), call. = FALSE)
    field <- templ_read_field(file.path(raw, rl$field), p)
    gc_ <- templ_ground_check(data.frame(X = xyz$X, Y = xyz$Y, hag = g$hag, excluded = FALSE),
                              field)
    ground_ok <- !is.na(gc_[["median"]]) && abs(gc_[["median"]]) <= TCMP_GROUND_CHECK[["median"]] &&
      gc_[["n_over"]] == 0
    data.table::fwrite(data.table::data.table(src_index = seq_len(n), hag = g$hag,
                                              ground = g$ground, first = first),
                       file.path(d, "heights.csv.gz"))
    rec <- list(plot = p, release_file = rl$las,
                release_sha256 = files$sha256[files$path == rl$las],
                field_table = rl$field, ground_variant = TCMP_GROUND_VARIANT,
                ground_args = templ_ground_args(TCMP_GROUND_VARIANT), grid_m = TCMP_GRID,
                hag_range_m = TCMP_HAG_RANGE, epsg = TCMP_EPSG, rows = n,
                rows_first = sum(first), rows_ground = g$n_ground,
                ground_share = g$n_ground / n, max_move_m = g$max_move_m,
                rows_tin_dropped = g$n_tin_dropped, rows_range_dropped = g$n_range_dropped,
                rows_normalized = length(kept), dropped_extras = g$dropped_extras,
                warnings = g$warnings,
                ground_check = as.list(gc_), ground_check_passes = ground_ok,
                readback_max_coord_error_m = c(raw = ck_raw$max_coord_error,
                                               normalized = ck_nrm$max_coord_error),
                sha256 = list(raw.las = tcmp_sha256(file.path(d, "raw.las")),
                              normalized.las = tcmp_sha256(file.path(d, "normalized.las"))),
                identity = .tcmp_identity())
    jsonlite::write_json(rec, file.path(d, "input.json"), auto_unbox = TRUE, pretty = TRUE,
                         digits = NA)
    rows[[p]] <- data.frame(plot = p, rows = n, rows_first = sum(first), rows_ground = g$n_ground,
                            ground_share = g$n_ground / n, rows_tin_dropped = g$n_tin_dropped,
                            rows_range_dropped = g$n_range_dropped, rows_normalized = length(kept),
                            max_move_m = g$max_move_m, ground_check_n = gc_[["n"]],
                            ground_check_median = gc_[["median"]],
                            ground_check_max = gc_[["max"]],
                            ground_check_over_0.5 = gc_[["n_over"]],
                            ground_check_passes = ground_ok, n_warnings = length(g$warnings),
                            raw_sha256 = rec$sha256$raw.las,
                            normalized_sha256 = rec$sha256$normalized.las,
                            stringsAsFactors = FALSE)
    rm(g, raw_las, nrm_las, xyz); invisible(gc(verbose = FALSE))
    if (!ground_ok) stop("tcmp: ", p, ": the ground check fails (A7 check 3)", call. = FALSE)
  }
  summary <- do.call(rbind, rows)
  utils::write.csv(summary, file.path(part, "inputs.csv"), row.names = FALSE)
  if (!file.rename(part, root)) stop("tcmp: cannot move ", part, " to ", root, call. = FALSE)
  tcmp_seal(root)
  cat(sprintf("tcmp: inputs sealed, root %s\n", tcmp_root_id(root)))
  summary
}

stage_reference <- function(out, raw, files, audit, plots) {
  inroot <- file.path(out, "inputs")
  tcmp_check_root(inroot)
  for (f in names(TCMP_AUDIT_SHA256))
    if (!identical(tcmp_sha256(file.path(audit, f)), TCMP_AUDIT_SHA256[[f]]))
      stop("tcmp: the audit's ", f, " differs from its pinned SHA-256", call. = FALSE)
  at <- utils::read.csv(file.path(audit, "trees.csv"), stringsAsFactors = FALSE)
  ap <- utils::read.csv(file.path(audit, "plots.csv"), stringsAsFactors = FALSE)
  ag <- utils::read.csv(file.path(audit, "ground_settings.csv"), stringsAsFactors = FALSE)
  root <- file.path(out, "reference"); part <- paste0(root, ".partial")
  if (file.exists(root) || file.exists(part))
    stop("tcmp: ", root, " (or its partial copy) exists; the reference is written once",
         call. = FALSE)
  dir.create(part, recursive = TRUE)
  rows <- list()
  for (p in plots) {
    cat(sprintf("tcmp: reference %s\n", p))
    rl <- .tcmp_release(raw, files, p)
    .tcmp_verify(raw, files, c(rl$las, rl$field, rl$trees))
    las <- lidR::readLAS(file.path(raw, rl$las), select = "xyzr")
    ph <- las@header@PHB
    scale <- c(ph[["X scale factor"]], ph[["Y scale factor"]], ph[["Z scale factor"]])
    offset <- c(ph[["X offset"]], ph[["Y offset"]], ph[["Z offset"]])
    cl <- data.frame(X = las@data$X, Y = las@data$Y, Z = las@data$Z,
                     first = las@data$ReturnNumber == 1L, excluded = FALSE)
    rm(las); invisible(gc(verbose = FALSE))
    h <- data.table::fread(file.path(inroot, p, "heights.csv.gz"))
    if (!identical(h$src_index, seq_len(nrow(cl)))) stop("tcmp: ", p, ": heights do not match rows",
                                                         call. = FALSE)
    cl$hag <- h$hag
    ids <- templ_tree_name(rl$trees)
    trees <- lapply(seq_along(rl$trees), function(i) {
      x <- templ_read_xyz(file.path(raw, rl$trees[i]))
      list(tree = ids$tree[i], xyz = x$xyz, d = x$d)
    })
    map <- templ_map_points(cl[, c("X", "Y", "Z")], scale, offset, trees)
    centre <- templ_centre(cl$X, cl$Y)
    field <- templ_read_field(file.path(raw, rl$field), p)
    tt <- tcmp_tree_table(field, ids$tree, centre)
    rr <- tcmp_reference_rows(map, cl$hag, tt)
    # A7 check 2: the audit's map, tree by tree and plot by plot
    tc <- templ_tree_counts(map, cl, centre)
    a <- at[at$plot == p & at$als %in% TRUE, , drop = FALSE]
    cmp <- merge(tc[, c("tree", "rows_alone", "rows_shared", "rows_total", "n_points", "n_exact",
                        "n_nearest")],
                 a[, c("tree", "rows_alone", "rows_shared", "rows_total", "n_points", "n_exact",
                       "n_nearest", "reference")], by = "tree", all = TRUE, suffixes = c("", "_audit"))
    eqv <- function(x, y) length(x) == length(y) && !anyNA(x) && !anyNA(y) &&
      all(as.numeric(x) == as.numeric(y))
    same <- with(cmp, eqv(rows_alone, rows_alone_audit) && eqv(rows_shared, rows_shared_audit) &&
                   eqv(rows_total, rows_total_audit) && eqv(n_points, n_points_audit) &&
                   eqv(n_exact, n_exact_audit) && eqv(n_nearest, n_nearest_audit))
    ref_same <- identical(sort(tt$tree[tt$status == "scored"]),
                          sort(as.integer(cmp$tree[cmp$reference %in% TRUE])))
    apl <- ap[ap$plot == p, , drop = FALSE]
    scored <- tt$tree[tt$status == "scored"]
    kc <- templ_plot_counts(map, cl, centre, scored)
    share_audit <- ag$unlabelled_canopy_share[ag$plot == p & ag$variant == TCMP_GROUND_VARIANT]
    share_ok <- abs(kc$unlabelled_canopy_share - share_audit) <= TCMP_SHARE_TOL
    counts_ok <- nrow(cl) == apl$n_rows && length(scored) == apl$n_reference &&
      kc$rows_several == apl$rows_several && kc$rows_one_tree == apl$rows_one_tree
    d <- file.path(part, p); dir.create(d)
    data.table::fwrite(rr, file.path(d, "rows.csv.gz"))
    utils::write.csv(tt, file.path(d, "trees.csv"), row.names = FALSE)
    rec <- list(plot = p, inputs_root = tcmp_root_id(inroot), rows = nrow(rr),
                scored = length(scored), snags = sum(tt$status == "scored" & tt$class == "snag"),
                ignored = tt$tree[tt$status == "ignored"], ambiguous_rows = sum(rr$ambiguous),
                below_rows = sum(rr$below), rows_no_height = sum(is.na(rr$hag)),
                substrate_rows_primary = sum(!rr$ambiguous & !rr$below),
                labelled_substrate_rows = sum(!rr$ambiguous & !rr$below & !is.na(rr$tree)),
                unlabelled_canopy_share = kc$unlabelled_canopy_share,
                unlabelled_canopy_share_audit = share_audit,
                checks = list(map_matches_audit = same, reference_matches_audit = ref_same,
                              counts_match_audit = counts_ok, share_matches_audit = share_ok),
                identity = .tcmp_identity())
    jsonlite::write_json(rec, file.path(d, "reference.json"), auto_unbox = TRUE, pretty = TRUE,
                         digits = NA)
    rows[[p]] <- data.frame(plot = p, rows = nrow(rr), scored = rec$scored, snags = rec$snags,
                            ignored = length(rec$ignored), ambiguous_rows = rec$ambiguous_rows,
                            below_rows = rec$below_rows, rows_no_height = rec$rows_no_height,
                            substrate_rows_primary = rec$substrate_rows_primary,
                            labelled_substrate_rows = rec$labelled_substrate_rows,
                            unlabelled_canopy_share = kc$unlabelled_canopy_share,
                            unlabelled_canopy_share_audit = share_audit,
                            map_matches_audit = same, reference_matches_audit = ref_same,
                            counts_match_audit = counts_ok, share_matches_audit = share_ok,
                            stringsAsFactors = FALSE)
    rm(map, cl, rr, trees, h); invisible(gc(verbose = FALSE))
    if (!(same && ref_same && counts_ok && share_ok))
      stop("tcmp: ", p, ": a reference check fails (A7 checks 2 and 3)", call. = FALSE)
  }
  summary <- do.call(rbind, rows)
  utils::write.csv(summary, file.path(part, "reference.csv"), row.names = FALSE)
  if (!file.rename(part, root)) stop("tcmp: cannot move ", part, " to ", root, call. = FALSE)
  tcmp_seal(root)
  cat(sprintf("tcmp: reference sealed, root %s\n", tcmp_root_id(root)))
  summary
}

run_main <- function() {
  A <- .tcmp_args()
  stage <- A[["STAGE"]]
  if (is.null(stage) || !stage %in% c("inputs", "reference"))
    stop("tcmp: STAGE=inputs or STAGE=reference", call. = FALSE)
  job <- .job_dir()
  out <- if (is.null(A[["OUT"]])) file.path(job, "templ_comparison") else A[["OUT"]]
  raw <- normalizePath(if (is.null(A[["RAW"]])) file.path(job, "external", "templ", "raw") else
    A[["RAW"]], mustWork = TRUE)
  files <- templ_release_files(if (is.null(A[["FILES"]]))
    file.path(.ROOT, "docs", "templ-release-files.json") else A[["FILES"]])
  plots <- if (is.null(A[["PLOTS"]])) TCMP_PLOTS else strsplit(A[["PLOTS"]], ",")[[1]]
  if (length(setdiff(plots, TCMP_PLOTS)))
    stop("tcmp: only the admitted plots can be prepared", call. = FALSE)
  th <- lidR::get_lidr_threads(); lidR::set_lidr_threads(1L)
  on.exit(lidR::set_lidr_threads(th), add = TRUE)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  if (stage == "inputs") print(stage_inputs(out, raw, files, plots)) else {
    audit <- if (is.null(A[["AUDIT"]])) file.path(job, "templ_audit") else A[["AUDIT"]]
    print(stage_reference(out, raw, files, audit, plots))
  }
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
