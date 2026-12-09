# Library of the SegmentAnyTree parity check and the ForestFormer3D smoke run,
# one procedure for the Hainan Bawangling and TEMPL comparisons (each
# protocol declares it identically; it is done once, before any plot of
# either). The rebuilt SegmentAnyTree image passes only if
#   (a) the checkpoint's SHA-256 inside it equals the repository's record;
#   (b) SJER_046 at native density, through the arm's own Python entry point
#       (run_segmentanytree.py) with the studies' container flags, run twice,
#       gives each time a partition identical to the paper's stored labels up
#       to renumbering of the instances;
#   (c) FGI-EMIT plot 1001's stored input, unchanged, through the row-exact
#       route (run_fgiemit_segmentanytree.py) with the same flags, gives one
#       label per row and a partition identical to the stored prediction's up
#       to renumbering.
# The ForestFormer3D smoke run takes SJER_046 at native density through that
# arm's own entry point (ff3d_entry.sh, whole scene) with the same flags: it
# must give one label per input row, and its partition must agree with the
# stored labels by the declared measure and threshold (ForestFormer3D does not
# repeat bit for bit, so identity is not required).
#
# Sourced, not run. The caller sources model_bench_lib.R (point_set_iou,
# iou_match) and mask_run_lib.R first; reading LAS files needs lidR.

SAT_PARITY <- list(
  checkpoint_sha256 = "0b4d74b4644e37a16f59008ad0f5c62894fc4d2d906f3abd803bbfc5b5dd803a",
  checkpoint_in_image = "/opt/segment-any-tree/model_file/PointGroup-PAPER.pt",
  paper_image = "sha256:27ce258d8a5ab70bdc457523d373848d5065e7b8044d3ef7891ff9e53dee2bd2",
  site = "SJER", plot = "SJER_046",
  stored_sat = file.path("paper_runs", "neon", "SJER", "segmentanytree_instances",
                         "SJER_046_native.laz"),
  stored_ff3d = file.path("paper_runs", "neon", "SJER", "forestformer3d_instances",
                          "SJER_046_native.laz"),
  fgi_input = file.path("external", "fgiemit", "development_inputs", "1001", "geometry.las"),
  fgi_stored = file.path("external", "fgiemit", "development_pilot", "1001", "segmentanytree",
                         "predictions.laz"),
  fgi_stored_sha256 = "4aaee854a8930a21c43e7a38316d138517cb1eb6240821cee677c9340a77220e",
  # The ForestFormer3D smoke threshold, declared before any run from the
  # agreement between the paper's run and its stored repeat (ff3d_baseline):
  # over the 106 native cells, at least 0.842 of the instances matched one to
  # one and the count changed by at most 7.0%; on SJER_046, 0.949 and 1.5%.
  ff3d_min_matched_share = 0.80, ff3d_max_count_change = 0.10)

# The parity record that both studies' runners check, at one fixed path:
# <repository>/work/sat_parity/segmentanytree_parity.json.
sat_parity_record_path <- function(root = getwd())
  file.path(mask_work_dir(root), "sat_parity", "segmentanytree_parity.json")

# Reads the parity record; NULL when there is none.
sat_parity_record <- function(path = sat_parity_record_path()) {
  if (!file.exists(path)) return(NULL)
  jsonlite::read_json(path, simplifyVector = TRUE)
}

## ---- comparing two labellings of the same rows ----------------------------------------------------
# Two labellings of the same rows (0 or NA background) are identical up to
# renumbering when they mark the same rows as background and their instances
# correspond one to one.
parity_same_partition <- function(a, b) {
  if (length(a) != length(b)) return(FALSE)
  fa <- !is.na(a) & a != 0; fb <- !is.na(b) & b != 0
  if (!identical(fa, fb)) return(FALSE)
  if (!any(fa)) return(TRUE)
  pairs <- unique(data.frame(a = a[fa], b = b[fa]))
  nrow(pairs) == length(unique(a[fa])) && nrow(pairs) == length(unique(b[fa]))
}

# The agreement of two labellings of the same rows: their instance counts,
# the instances matched one to one at IoU of at least 0.5 (point_set_iou,
# iou_match), the matched share (matched instances over the larger count) and
# the share of foreground rows in matched instances (rows labelled by a
# matched pair in both, over rows labelled in either).
parity_agreement <- function(a, b) {
  a <- as.integer(a); b <- as.integer(b)
  a[!is.na(a) & a == 0L] <- NA; b[!is.na(b) & b == 0L] <- NA
  na <- length(unique(a[!is.na(a)])); nb <- length(unique(b[!is.na(b)]))
  mt <- iou_match(point_set_iou(a, b), gate = 0.5)
  io <- point_set_iou(a, b)
  inter <- if (nrow(mt)) sum(io$inter[match(paste(mt$pred_id, mt$ref_id),
                                            paste(io$pred_id, io$ref_id))]) else 0
  fg <- sum(!is.na(a) | !is.na(b))
  data.frame(n_a = na, n_b = nb, matched = nrow(mt),
             matched_share = if (max(na, nb) > 0) nrow(mt) / max(na, nb) else 1,
             point_share = if (fg > 0) inter / fg else 1,
             identical = parity_same_partition(a, b))
}

## ---- reading the outputs --------------------------------------------------------------------------
.parity_read <- function(path, fields) {
  las <- suppressWarnings(lidR::readLAS(path))
  if (is.null(las)) stop("parity: cannot read ", path, call. = FALSE)
  miss <- setdiff(fields, names(las@data))
  if (length(miss)) stop("parity: ", basename(path), " has no ", paste(miss, collapse = ", "),
                         call. = FALSE)
  las@data
}

# Part (b): a merged file of the arm's route against the stored one. The
# arm's route writes its rows sorted by coordinate, so two runs of one image
# give the same rows in the same order: the rows' coordinates must be
# identical, then the partitions. Returns one row: rows, coordinates_identical,
# and parity_agreement's columns (NA when the rows differ).
parity_compare_merged <- function(new, stored, field = "PredInstance") {
  a <- .parity_read(new, field); b <- .parity_read(stored, field)
  same_rows <- nrow(a) == nrow(b) && identical(a$X, b$X) && identical(a$Y, b$Y) &&
    identical(a$Z, b$Z)
  ag <- if (same_rows) parity_agreement(a[[field]], b[[field]]) else
    data.frame(n_a = length(unique(a[[field]][a[[field]] != 0])),
               n_b = length(unique(b[[field]][b[[field]] != 0])), matched = NA_integer_,
               matched_share = NA_real_, point_share = NA_real_, identical = FALSE)
  cbind(data.frame(rows_new = nrow(a), rows_stored = nrow(b), coordinates_identical = same_rows),
        ag)
}

# Part (c) and the row-exact route: the export onto the input's rows against
# the stored one. Both must hold one label per input row (n_input rows, their
# row counter 0..n-1); then the partitions are compared row by row.
parity_compare_rowexact <- function(new, stored, n_input, field = "pred_instance",
                                    row_field = "sat_row") {
  a <- .parity_read(new, c(field, row_field)); b <- .parity_read(stored, c(field, row_field))
  per_row <- nrow(a) == n_input && identical(as.numeric(a[[row_field]]), as.numeric(seq_len(n_input) - 1))
  stored_ok <- nrow(b) == n_input && identical(as.numeric(b[[row_field]]), as.numeric(seq_len(n_input) - 1))
  ag <- if (per_row && stored_ok) parity_agreement(a[[field]], b[[field]]) else
    data.frame(n_a = NA_integer_, n_b = NA_integer_, matched = NA_integer_,
               matched_share = NA_real_, point_share = NA_real_, identical = FALSE)
  cbind(data.frame(rows_new = nrow(a), one_label_per_row = per_row), ag)
}

# The ForestFormer3D smoke run against the stored labels of the cell: one
# label per input row (ff3d_row 0..n-1 over n_input rows), then
# parity_agreement and the declared threshold (at least min_matched_share of
# the instances matched one to one, and the instance count within
# max_count_change of the stored one, as a share).
parity_compare_ff3d <- function(new, stored, n_input,
                                min_matched_share = SAT_PARITY$ff3d_min_matched_share,
                                max_count_change = SAT_PARITY$ff3d_max_count_change) {
  if (is.na(min_matched_share) || is.na(max_count_change))
    stop("parity: the ForestFormer3D threshold is not declared", call. = FALSE)
  a <- .parity_read(new, c("PointSourceID", "ff3d_row"))
  b <- .parity_read(stored, c("PointSourceID", "ff3d_row"))
  per_row <- nrow(a) == n_input && identical(as.numeric(a$ff3d_row), as.numeric(seq_len(n_input) - 1))
  if (!per_row || nrow(b) != n_input)
    return(cbind(data.frame(one_label_per_row = per_row, pass = FALSE),
                 data.frame(n_a = NA, n_b = NA, matched = NA, matched_share = NA,
                            point_share = NA, identical = FALSE)))
  ag <- parity_agreement(a$PointSourceID, b$PointSourceID)
  ok <- ag$matched_share >= min_matched_share &&
    abs(ag$n_a - ag$n_b) <= max_count_change * ag$n_b
  cbind(data.frame(one_label_per_row = per_row, pass = ok), ag)
}

## ---- the ForestFormer3D baseline (stored outputs only) -------------------------------------------
# The agreement between the paper's ForestFormer3D run and its stored repeat
# on every native cell held by both (instance clouds named <plot>_native.laz
# under <site>/forestformer3d_instances of each root). Runs nothing. Returns
# one row per cell.
ff3d_baseline <- function(paper_root, repeat_root, sites = c("SJER", "SOAP", "TEAK", "WREF", "ABBY")) {
  rows <- list()
  for (s in sites) {
    d1 <- file.path(paper_root, "neon", s, "forestformer3d_instances")
    d2 <- file.path(repeat_root, "neon", s, "forestformer3d_instances")
    for (f in list.files(d1, pattern = "_native[.]laz$")) {
      if (!file.exists(file.path(d2, f))) next
      a <- .parity_read(file.path(d2, f), c("PointSourceID", "ff3d_row"))
      b <- .parity_read(file.path(d1, f), c("PointSourceID", "ff3d_row"))
      if (nrow(a) != nrow(b) || !identical(a$X, b$X)) next
      rows[[length(rows) + 1L]] <- cbind(data.frame(site = s, cell = sub("[.]laz$", "", f),
                                                    rows = nrow(a)),
                                         parity_agreement(a$PointSourceID, b$PointSourceID))
    }
  }
  do.call(rbind, rows)
}

## ---- the commands -------------------------------------------------------------------------------
# The commands of the parity check and the smoke run, under the studies'
# container flags (mask_docker). cfg: list(image (the rebuilt SegmentAnyTree
# image ID), ff3d_image, gpu (the repository's gpu directory), ff3d_store (the
# ForestFormer3D checkout with its weights), dir (the parity run directory),
# inputs (list of the staged inputs: sat_ply, ff3d_laz, fgi_las), user,
# docker). Returns a named list of list(argv, output, out_dir, prepare).
parity_commands <- function(cfg) {
  g <- cfg$gpu; dk <- if (is.null(cfg$docker)) "docker" else cfg$docker
  run <- function(name, image, cmd, ro, out, prepare = NULL) {
    od <- file.path(cfg$dir, name)
    list(argv = mask_docker(image, cmd(od), ro = ro, rw = od, user = cfg$user, docker = dk,
                            cidfile = file.path(od, "container.cid")),
         output = file.path(od, out), out_dir = od, prepare = prepare)
  }
  ckpt <- file.path(cfg$ff3d_store, "work_dirs", "clean_forestformer", "epoch_3000_fix.pth")
  d3 <- file.path(g, "forestformer3d-sm120")
  list(
    a_checkpoint = run("a_checkpoint", cfg$image,
      function(od) c("sha256sum", SAT_PARITY$checkpoint_in_image), ro = character(), "log"),
    b_run1 = run("b_run1", cfg$image, function(od) c("python3",
      file.path(g, "run_segmentanytree.py"), cfg$inputs$sat_ply, file.path(od, "merged.las")),
      ro = c(dirname(cfg$inputs$sat_ply), g), "merged.las"),
    b_run2 = run("b_run2", cfg$image, function(od) c("python3",
      file.path(g, "run_segmentanytree.py"), cfg$inputs$sat_ply, file.path(od, "merged.las")),
      ro = c(dirname(cfg$inputs$sat_ply), g), "merged.las"),
    c_rowexact = run("c_rowexact", cfg$image, function(od) c("python3",
      file.path(g, "run_fgiemit_segmentanytree.py"), cfg$inputs$fgi_las,
      file.path(od, "predictions.laz")), ro = c(dirname(cfg$inputs$fgi_las), g), "predictions.laz"),
    ff3d_smoke = run("ff3d_smoke", cfg$ff3d_image, function(od) c("bash",
      file.path(d3, "ff3d_entry.sh"), cfg$inputs$ff3d_laz, file.path(od, "scene.laz"), ckpt,
      file.path(od, "workspace"), file.path(d3, "ff3d_repo.patch"), file.path(d3, "ff3d_arm.py")),
      ro = c(dirname(cfg$inputs$ff3d_laz), dirname(ckpt), d3), "scene.laz",
      prepare = list(copy_from = cfg$ff3d_store, copy_to = "workspace")))
}

# Runs the commands one at a time under the shared lock and a memory gate,
# each with its timeout, and writes a receipt per command. Stops at the first
# failure (a failure is not retried with other flags). Returns the receipts.
parity_run <- function(cmds, lock, min_gb = 14, timeout_s = 3600, owner = "parity",
                       wait_s = 0, gpu_idle_mib = 1024) {
  receipts <- list()
  for (nm in names(cmds)) {
    cm <- cmds[[nm]]
    mask_lock(lock, paste(owner, nm, Sys.getpid()), wait_s = wait_s)
    tryCatch({ mask_require_memory(min_gb); mask_require_gpu_idle(gpu_idle_mib) },
             error = function(e) { mask_unlock(lock); stop(e) })
    r <- tryCatch({
      dir.create(cm$out_dir, recursive = TRUE, showWarnings = FALSE)
      mask_prepare_workspace(cm$prepare, cm$out_dir)
      mask_run_command(cm$argv, file.path(cm$out_dir, "run.log"), timeout_s,
                       cidfile = mask_cidfile(cm$argv), gpu = TRUE)
    }, finally = mask_unlock(lock))
    r$output_exists <- file.exists(cm$output) || nm == "a_checkpoint"
    r$argv <- cm$argv; r$workspace <- cm$out_dir
    jsonlite::write_json(r, file.path(cm$out_dir, "receipt.json"), auto_unbox = TRUE,
                         pretty = TRUE, digits = NA)
    receipts[[nm]] <- r
    if (r$status != "ok" || !r$output_exists) break
  }
  receipts
}

# The checksum sha256sum printed for the checkpoint in part (a)'s log: the
# line naming the checkpoint (the image prints a banner before it); NA
# without exactly one such line.
parity_read_checksum <- function(log) {
  if (!file.exists(log)) return(NA_character_)
  x <- trimws(readLines(log, warn = FALSE))
  hit <- regmatches(x, regexec("^([0-9a-f]{64})\\s+\\*?(.+)$", x))
  hit <- Filter(function(h) length(h) == 3L && h[3] == SAT_PARITY$checkpoint_in_image, hit)
  if (length(hit) != 1L) NA_character_ else hit[[1]][2]
}

# Evaluates the image's parts in a finished parity run in `dir` and writes
# the record: the image ID, each part's outcome and agreement, and pass (a, b
# twice and c).
parity_evaluate <- function(dir, work, image_id, n_fgi, record_path) {
  a_sum <- parity_read_checksum(file.path(dir, "a_checkpoint", "run.log"))
  a_ok <- identical(a_sum, SAT_PARITY$checkpoint_sha256)
  b1 <- parity_compare_merged(file.path(dir, "b_run1", "merged.las"), file.path(work, SAT_PARITY$stored_sat))
  b2 <- parity_compare_merged(file.path(dir, "b_run2", "merged.las"), file.path(work, SAT_PARITY$stored_sat))
  c1 <- parity_compare_rowexact(file.path(dir, "c_rowexact", "predictions.laz"),
                                file.path(work, SAT_PARITY$fgi_stored), n_fgi)
  pass <- a_ok && isTRUE(b1$identical) && isTRUE(b2$identical) && isTRUE(c1$identical) &&
    isTRUE(c1$one_label_per_row)
  rec <- list(image_id = image_id, pass = pass, checkpoint_sha256 = a_sum, a = a_ok,
              b_run1 = b1, b_run2 = b2, c = c1,
              finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE))
  dir.create(dirname(record_path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(rec, record_path, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  rec
}

# Evaluates the ForestFormer3D smoke run in `dir` against the stored labels
# and writes its record (next to the parity record).
parity_evaluate_ff3d <- function(dir, work, image_id, n_sjer, record_path) {
  ff <- parity_compare_ff3d(file.path(dir, "ff3d_smoke", "scene.laz"),
                            file.path(work, SAT_PARITY$stored_ff3d), n_sjer)
  rec <- c(list(image_id = image_id, cell = SAT_PARITY$plot), as.list(ff),
           list(threshold_matched_share = SAT_PARITY$ff3d_min_matched_share,
                threshold_count_change = SAT_PARITY$ff3d_max_count_change,
                finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)))
  dir.create(dirname(record_path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(rec, record_path, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  rec
}

# The smoke run's record: <repository>/work/sat_parity/forestformer3d_smoke.json.
ff3d_smoke_record_path <- function(root = getwd())
  file.path(mask_work_dir(root), "sat_parity", "forestformer3d_smoke.json")

## ---- each study's plumbing run (after the image has passed) ---------------------------------------
# The plumbing run of one study: the parity cell staged as that study stages
# its plots, through the row-exact route. It passes when the output holds one
# label per input row with src_index intact (1..n in order), and its
# partition is identical, up to renumbering, to part (b)'s merged output on
# every row whose coordinates are unique in both outputs. Rows are joined on
# the clip's own coordinate grid (`grid`, 0.01 m for the NEON clips), which
# the arm's 1 mm rewriting cannot move; rows whose coordinates repeat in
# either output are left out, counted and reported.
parity_compare_plumbing <- function(rowexact, merged_b, n_input, grid = 0.01,
                                    field = "pred_instance") {
  a <- .parity_read(rowexact, c(field, "sat_row", "src_index"))
  b <- .parity_read(merged_b, "PredInstance")
  per_row <- nrow(a) == n_input &&
    identical(as.numeric(a$sat_row), as.numeric(seq_len(n_input) - 1)) &&
    identical(as.numeric(a$src_index), as.numeric(seq_len(n_input)))
  key <- function(d) paste(round(d$X / grid), round(d$Y / grid), round(d$Z / grid))
  ka <- key(a); kb <- key(b)
  ua <- !(duplicated(ka) | duplicated(ka, fromLast = TRUE))
  ub <- !(duplicated(kb) | duplicated(kb, fromLast = TRUE))
  common <- intersect(ka[ua], kb[ub])
  ia <- match(common, ka); ib <- match(common, kb)
  same <- per_row && length(common) > 0 &&
    parity_same_partition(a[[field]][ia], b$PredInstance[ib])
  data.frame(rows = nrow(a), one_label_per_row = per_row, compared_rows = length(common),
             repeated_rows_rowexact = sum(!ua), repeated_rows_merged = sum(!ub),
             unmatched_rows = sum(ua) - length(common), identical = same, pass = same)
}
