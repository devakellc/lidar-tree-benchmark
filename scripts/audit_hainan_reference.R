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

# Score-blind admission audit of the Hainan Bawangling release as a crown-mask
# reference (docs/hainan-mask-audit-protocol.md is the contract). No detector
# or segmenter runs and nothing is scored; pred_tree_id is only checked to read
# as documented.
#
# STAGE=audit reads the verified raw release (download_external_hainan.R) and
# writes, under OUT:
#   inventory.csv    every pinned file: version, record, size, checksums and
#                    their check, access date, and the header as read
#   schema.csv       one row per file and vertex property: type, size, offset
#   plots.csv        one row per v2 plot: identifiers, reference trees, points
#                    per tree, edge and 100-point rules, the -1 points and their
#                    heights, coordinates, height-datum reading, density,
#                    fields present, the documented counts, admission
#   trees.csv        one row per reference tree: points, touches_edge, scored
#   cells.csv        the lowest point of every 5 m cell of every plot
#   v1.csv           the v1 files: schema, points, rectangle, return fields
#                    and their check, the v2 plot each corresponds to
#   exposure.csv     the training exposure of each learned checkpoint
#   eligibility.csv  each method under the protocol's six rules, as amended
#   audit.json       the run record (time, versions, hashes, settings)
# and, added after the declaration (protocol, Amendment 1):
#   ground.csv            per plot: the label of each 5 m cell's lowest point,
#                         the rise between neighbouring cell minima, and the
#                         -1 and reference points above two height proxies
#   edge_sensitivity.csv  per plot and in all: edge and scored trees at 0.01,
#                         0.1, 0.5, 1, 2 and 3 m, and trees at the crop line
#   edge_strip.csv        per plot: the share of -1 points within 1 m of a side
#                         and inside
#   tree_edge.csv         per reference tree: its smallest distance to a side
# STAGE=inputs writes the detector inputs: for each verified v2 plot,
# INPUTS/<plot>/cloud.laz (x, y, z and colour decoded from the PLY; the
# identifier fields are loaded as bytes with the rest of each row but never
# decoded; src_index = 1-based source row; return number, number of returns,
# class and intensity 0) and INPUTS/<plot>/input.json, each read back and
# checked, then seals INPUTS with freeze_manifest.csv (newfor_seal). An
# existing INPUTS is never rewritten. STAGE=all runs both, audit first.
#
# Usage:
#   Rscript scripts/audit_hainan_reference.R [STAGE=all|audit|inputs]
#     [RAW=<dir>] [FILES=<json>] [OUT=<dir>] [INPUTS=<dir>]
# Defaults: RAW = $CLAUDE_JOB_DIR/external/hainan/raw,
#           FILES = docs/hainan-release-files.json,
#           OUT = $CLAUDE_JOB_DIR/hainan/audit,
#           INPUTS = $CLAUDE_JOB_DIR/hainan/detector_inputs.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("model_bench_lib.R"))   # frozen_sha256
source(.find("newfor_lib.R"))        # newfor_verify_raw, newfor_covered_area, newfor_seal
source(.find("hainan_lib.R"))

## ---- training exposure (protocol, section Training exposure) -------------------------------
# Read on 7 December 2026 unless a row says otherwise. answer_hainan and
# answer_pantree take only the protocol's three answers: "listed", "not
# listed" or "could not be established"; note qualifies an answer (PanTree's
# public part is FOR-instanceV2, as the v1 record states).
HAINAN_EXPOSURE <- data.frame(
  key = c("forestformer3d", "segmentanytree", "treeisonet", "forestmamba", "sam2point",
          "deepforest", "detectree2"),
  arm = c("ForestFormer3D", "SegmentAnyTree", "TreeisoNet", "ForestMamba", "SAM2Point",
          "DeepForest", "Detectree2"),
  checkpoint = c("epoch_3000_fix.pth (SHA-256 01037a64...)", "PointGroup-PAPER.pt (SHA-256 0b4d74b4...)",
                 "als_treeloc.pth (c6e15a21...), als_treeoff.pth (6cf5d890...)",
                 "v6_epoch_1500_fix.pth (SHA-256 a398d6e5...)", "sam2_hiera_large.pt (SHA-256 7442e4e9...)",
                 "weecology/deepforest-tree revision cc21436", "250312_flexi.pth (SHA-256 43b58544...)"),
  published = c("2025-08-05 (Zenodo 16742708)", "repository commit a3561ed; paper January 2024",
                "TreeAIBox release v1.0", "not established (Google Drive folder); paper June 2026",
                "SAM 2 release, July 2024", "Hugging Face revision cc21436",
                "Zenodo 15863800 (2025)"),
  training_source = c(
    paste("FOR-instanceV2 (paper and supplement Table 1: Czech Republic, Norway, Australia,",
          "New Zealand, Austria, French Guiana); committed split lists at 6a75c37: 47 train,",
          "16 val, 28 test, from CULS, NIBIO, NIBIO2, NIBIO MLS, RMIT, SCION, TUWIEN, Yuchen"),
    paste("FOR-instance drone scanning (Norway, Czech Republic, Austria, Australia,",
          "New Zealand) and Norwegian mobile scanning, with sparsified copies (paper,",
          "Materials); which training scenario the released file is, is not stated"),
    paste("drone scanning of reclaimed wellsites near Grande Prairie, Alberta (Movchan et al.",
          "2025), linked to these files by their names only; TreeAIBox README lists models by",
          "scene type, not by plot"),
    paste("FOR-instanceV2 from Zenodo 16742708 (README at f0c5239); committed split lists at",
          "f0c5239: 97 train, 23 val, 33 test, from BlueCat, CULS, NIBIO, NIBIO2, NIBIO MLS,",
          "RMIT, SCION, TUWIEN, Yuchen"),
    "SA-1B and SA-V images and video; no point clouds",
    paste("LiDAR-derived crowns at NEON sites, then hand annotations of NEON imagery",
          "(model card and its papers)"),
    "RGB imagery of Harapan, Danum, Paracou, Cambridge and Sepilok (record description)"),
  answer_hainan = c("not listed", "not listed", "not listed", "not listed", "not listed",
                    "not listed", "not listed"),
  answer_pantree = c("listed", "listed", "not listed", "listed", "not listed", "not listed",
                     "not listed"),
  note = c("FOR-instanceV2 is its training set",
           paste("listed in part only: FOR-instance and the Norwegian mobile scans are part of",
                 "FOR-instanceV2, which also holds data the paper does not list"),
           paste("the training description is tied to these files by their names only, so",
                 "\"not listed\" rests on an inferred link"),
           "FOR-instanceV2 is its training set", "", "", ""),
  sources = c(
    paste("https://openaccess.thecvf.com/content/ICCV2025/supplemental/Xiang_ForestFormer3D_A_Unified_ICCV_2025_supplemental.pdf",
          "(archived 2026-09-25, docs/fgiemit-overlap-sources.json);",
          "https://raw.githubusercontent.com/SmartForest-no/ForestFormer3D/6a75c3735e4a4108d02ee944a8b93177f2360a4f/data/ForAINetV2/meta_data/{train,val,test}_list.txt",
          "(2026-12-07, unchanged since 2026-09-25); https://zenodo.org/api/records/16742708 (2026-12-07)"),
    "https://arxiv.org/abs/2401.15739 (archived 2026-09-25, docs/fgiemit-overlap-sources.json)",
    paste("https://doi.org/10.3390/rs17203440 (as read for the detector table, 2026-10-05);",
          "https://raw.githubusercontent.com/NRCan/TreeAIBox/5380ddec2799f55adb43b63407dd12ccf7abefae/README.md (2026-12-07)"),
    paste("https://raw.githubusercontent.com/thanhhff/ForestMamba/f0c5239d0d83e95f56508cdc20287f025a0b98db/readme.md",
          "and data/ForAINetV2/meta_data/{train,val,test}_list.txt at the same commit (2026-12-07)"),
    "results/detector-table.md (sources checked 2026-10-05)",
    paste("https://huggingface.co/weecology/deepforest-tree/raw/cc21436bc5d572dde8ff5f93c1e71a32f563cace/README.md",
          "(2026-12-07); results/detector-table.md (2026-10-05)"),
    "https://zenodo.org/api/records/15863800 (2026-12-07)"),
  stringsAsFactors = FALSE)

## ---- the audit of one v2 plot --------------------------------------------------------------
# Every measurement of the protocol's Coordinates and heights and Reference
# audit sections for one verified v2 file, and the tables added by
# Amendment 1. Returns list(row (one-row data.frame for plots.csv), trees,
# cells, bbox, ground, edge, strip, tree_edge).
audit_plot <- function(path, plot, header) {
  d <- hainan_read_ply(path, c("x", "y", "z", HAINAN_REF_FIELD, HAINAN_PRED_FIELD),
                       header = header)
  types <- attr(d, "ply_types")
  n <- nrow(d)
  gt <- d[[HAINAN_REF_FIELD]]
  gt_chk <- hainan_id_check(gt)
  pred_chk <- hainan_id_check(d[[HAINAN_PRED_FIELD]])
  bb <- hainan_bbox(d$x, d$y)
  tr <- hainan_tree_table(d$x, d$y, gt, bb)
  cm <- hainan_cell_minima(d$x, d$y, d$z, bb)
  zr <- hainan_z_reading(min(d$z), cm$zmin)
  hag <- hainan_height_above_cell_min(d$x, d$y, d$z, bb)
  neg <- !is.na(gt) & gt == -1
  qz <- hainan_quantiles(d$z[neg]); qh <- hainan_quantiles(hag[neg])
  qc <- hainan_quantiles(cm$zmin, c(0, 0.25, 0.5, 0.75, 1))
  hull <- newfor_covered_area(d$x, d$y)
  den <- hainan_density(n, bb, hull)
  doc <- HAINAN_DOCUMENTED[HAINAN_DOCUMENTED$plot == plot, , drop = FALSE]
  names_v <- header$vertex$name
  rf <- hainan_return_fields(names_v)
  row <- data.frame(
    plot = plot, file = basename(path), n_points = n,
    doc_points = if (nrow(doc)) doc$points else NA_real_,
    gt_type = types[[HAINAN_REF_FIELD]], pred_type = types[[HAINAN_PRED_FIELD]],
    gt_ok = gt_chk$ok, gt_n_other = gt_chk$n_other, pred_ok = pred_chk$ok,
    pred_n_other = pred_chk$n_other, n_pred_ids = pred_chk$n_ids,
    n_trees = nrow(tr), doc_trees = if (nrow(doc)) doc$trees else NA_integer_,
    pts_tree_min = if (nrow(tr)) min(tr$n_points) else NA_integer_,
    pts_tree_median = if (nrow(tr)) stats::median(tr$n_points) else NA_real_,
    pts_tree_max = if (nrow(tr)) max(tr$n_points) else NA_integer_,
    n_trees_lt100 = sum(tr$n_points < HAINAN_MIN_POINTS),
    n_edge = sum(tr$touches_edge),
    n_edge_or_lt100 = sum(tr$touches_edge | tr$n_points < HAINAN_MIN_POINTS),
    n_scored = sum(tr$scored),
    n_neg1 = gt_chk$n_neg1, share_neg1 = gt_chk$n_neg1 / n,
    stringsAsFactors = FALSE)
  row <- cbind(row,
               as.data.frame(as.list(stats::setNames(qz, paste0("z_neg1_", names(qz))))),
               as.data.frame(as.list(stats::setNames(qh, paste0("hag_neg1_", names(qh))))))
  row <- cbind(row, data.frame(
    xmin = bb[["xmin"]], xmax = bb[["xmax"]], ymin = bb[["ymin"]], ymax = bb[["ymax"]],
    zmin = min(d$z), zmax = max(d$z), side_x = bb[["xmax"]] - bb[["xmin"]],
    side_y = bb[["ymax"]] - bb[["ymin"]], units = hainan_units_reading(bb),
    n_cells = nrow(cm), share_cells_at_ground = zr$share_at_ground, z_reading = zr$reading,
    stringsAsFactors = FALSE))
  row <- cbind(row, as.data.frame(as.list(stats::setNames(qc, paste0("cellmin_", names(qc))))))
  row <- cbind(row, data.frame(
    has_return_fields = !is.na(rf$return_number) || !is.na(rf$number_of_returns),
    has_intensity = any(.hainan_norm_name(names_v) == "intensity"),
    has_class = any(.hainan_norm_name(names_v) %in% c("classification", "class")),
    rect_m2 = den[["rect_m2"]], hull_m2 = den[["hull_m2"]],
    points_m2_rect = den[["per_m2_rect"]], points_m2_hull = den[["per_m2_hull"]],
    points_m2_nominal = den[["per_m2_nominal"]],
    doc_points_m2 = if (nrow(doc)) doc$points_m2 else NA_real_,
    header_comments = paste(header$comments, collapse = " | "),
    stringsAsFactors = FALSE))
  # Added after the declaration (protocol, Amendment 1): which label each 5 m
  # cell's lowest point carries, how far cell minima rise between neighbours,
  # the -1 and reference points above two height proxies, and the edge rule's
  # sensitivity with the -1 share of the 1 m edge strip.
  low <- hainan_cell_lowest(d$x, d$y, d$z, gt, bb)
  hnb <- hainan_height_above_neighbour_max(d$x, d$y, d$z, bb)
  rise <- hainan_quantiles(hainan_adjacent_rise(cm), c(0.5, 0.9, 1))
  ref <- !is.na(gt) & gt > 0
  ground <- data.frame(
    plot = plot, n_cells = nrow(low), share_cells_low_ref = mean(low$low_label > 0),
    share_cells_low_neg1 = mean(low$low_label == -1),
    rise_median = rise[["q50"]], rise_q90 = rise[["q90"]], rise_max = rise[["q100"]],
    neg1_above2_cell = mean(hag[neg] > HAINAN_OFF_GROUND),
    neg1_above2_nbmax = mean(hnb[neg] > HAINAN_OFF_GROUND),
    neg1_median_nbmax = stats::median(hnb[neg]), neg1_below05_cell = mean(hag[neg] < 0.5),
    ref_above2_cell = mean(hag[ref] > HAINAN_OFF_GROUND),
    ref_above2_nbmax = mean(hnb[ref] > HAINAN_OFF_GROUND),
    ref_median_nbmax = stats::median(hnb[ref]), ref_below05_cell = mean(hag[ref] < 0.5),
    stringsAsFactors = FALSE)
  ed <- hainan_tree_edge_distance(d$x, d$y, gt, bb)
  es <- cbind(plot = plot, hainan_edge_sensitivity(ed), stringsAsFactors = FALSE)
  strip <- hainan_near_edge(d$x, d$y, bb, HAINAN_EDGE)
  st <- data.frame(plot = plot, n_edge = sum(ed$min_edge_distance <= HAINAN_EDGE),
                   n_crop_line = sum(ed$min_edge_distance <= HAINAN_CROP_LINE),
                   share_points_strip = mean(strip), share_neg1_strip = mean(neg[strip]),
                   share_neg1_inside = mean(neg[!strip]),
                   ratio = mean(neg[strip]) / mean(neg[!strip]), stringsAsFactors = FALSE)
  list(row = row, trees = cbind(plot = plot, tr, stringsAsFactors = FALSE),
       cells = cbind(plot = plot, cm, stringsAsFactors = FALSE), bbox = bb,
       ground = ground, edge = es, strip = st,
       tree_edge = cbind(plot = plot, ed, stringsAsFactors = FALSE))
}

# The v1 checks of one verified file: schema, points, rectangle of x and y,
# and its return fields (read only when present). Tree_ID and any other label
# field are never read.
audit_v1 <- function(path, header) {
  rf <- hainan_return_fields(header$vertex$name)
  d <- hainan_read_ply(path, c("x", "y"), header = header)
  bb <- hainan_bbox(d$x, d$y)
  ver <- FALSE
  if (!is.na(rf$return_number) && !is.na(rf$number_of_returns)) {
    r <- hainan_read_ply(path, c(rf$return_number, rf$number_of_returns), header = header)
    ver <- hainan_returns_verified(r[[1]], r[[2]])
  }
  list(row = data.frame(
    file = basename(path), split = hainan_v1_split(basename(path)), n_points = nrow(d),
    properties = paste(sprintf("%s:%s", header$vertex$name, header$vertex$written),
                       collapse = "; "),
    return_number_field = rf$return_number, number_of_returns_field = rf$number_of_returns,
    returns_verified = ver,
    has_intensity = any(.hainan_norm_name(header$vertex$name) == "intensity"),
    xmin = bb[["xmin"]], xmax = bb[["xmax"]], ymin = bb[["ymin"]], ymax = bb[["ymax"]],
    stringsAsFactors = FALSE), bbox = bb)
}

## ---- run identity ---------------------------------------------------------------------------
# The code and package versions behind a run: git head (NA outside a
# checkout), the SHA-256 of the scripts it sources, and the R, lidR, rlas and
# data.table versions (rlas writes the LAZ files; see hainan_write_las).
code_identity <- function() {
  head <- tryCatch({
    h <- suppressWarnings(system2("git", c("-C", .ROOT, "rev-parse", "HEAD"), stdout = TRUE,
                                  stderr = FALSE))
    if (!is.null(attr(h, "status")) || !length(h)) NA_character_ else h[1]
  }, error = function(e) NA_character_)
  list(git_head = head, r = R.version.string,
       lidR = as.character(utils::packageVersion("lidR")),
       rlas = as.character(utils::packageVersion("rlas")),
       data.table = as.character(utils::packageVersion("data.table")),
       code_sha256 = as.list(vapply(c("audit_hainan_reference.R", "hainan_lib.R", "newfor_lib.R",
                                      "model_bench_lib.R"),
                                    function(f) frozen_sha256(.find(f)), character(1))))
}

## ---- the audit stage -----------------------------------------------------------------------
run_audit <- function(raw, files, out) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  started <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  ver <- hainan_verify(raw, files)
  inv <- cbind(files[, c("filename", "version", "record", "bytes", "md5", "sha256",
                         "downloaded_utc", "url")],
               ver[, c("present", "bytes_ok", "md5_ok", "sha256_ok", "ok")])
  headers <- list(); schema <- list()
  inv$format <- NA_character_; inv$n_vertex <- NA_real_; inv$elements <- NA_character_
  inv$properties <- NA_character_; inv$comments <- NA_character_
  for (i in which(inv$ok)) {
    p <- file.path(raw, inv$version[i], inv$filename[i])
    h <- hainan_ply_header(p); headers[[inv$filename[i]]] <- h
    inv$format[i] <- paste(h$format, h$format_version)
    inv$n_vertex[i] <- h$n
    inv$elements[i] <- paste(sprintf("%s:%.0f", h$elements$name, h$elements$count),
                             collapse = "; ")
    inv$properties[i] <- paste(sprintf("%s:%s", h$vertex$name, h$vertex$written),
                               collapse = "; ")
    inv$comments[i] <- paste(h$comments, collapse = " | ")
    schema[[length(schema) + 1L]] <- data.frame(filename = inv$filename[i],
                                                version = inv$version[i], h$vertex,
                                                stringsAsFactors = FALSE)
  }
  bad <- inv$filename[!inv$ok]
  if (length(bad)) message("hainan: not verified, not read: ", paste(bad, collapse = ", "))
  utils::write.csv(inv, file.path(out, "inventory.csv"), row.names = FALSE)
  if (length(schema))
    utils::write.csv(do.call(rbind, schema), file.path(out, "schema.csv"), row.names = FALSE)

  # v2 plots
  v2 <- inv[inv$version == "v2", , drop = FALSE]
  rows <- list(); trees <- list(); cells <- list(); boxes <- list()
  grounds <- list(); edges <- list(); strips <- list(); tedges <- list()
  for (i in seq_len(nrow(v2))) {
    plot <- hainan_plot_id(v2$filename[i])
    if (!v2$ok[i]) {
      rows[[plot]] <- data.frame(plot = plot, file = v2$filename[i], stringsAsFactors = FALSE)
      next
    }
    a <- audit_plot(file.path(raw, "v2", v2$filename[i]), plot, headers[[v2$filename[i]]])
    rows[[plot]] <- a$row; trees[[plot]] <- a$trees; cells[[plot]] <- a$cells
    boxes[[plot]] <- a$bbox
    grounds[[plot]] <- a$ground; edges[[plot]] <- a$edge; strips[[plot]] <- a$strip
    tedges[[plot]] <- a$tree_edge
    cat(sprintf("hainan: %s: %d points, %d reference trees, %d scored, z reads as %s\n",
                plot, a$row$n_points, a$row$n_trees, a$row$n_scored, a$row$z_reading))
    gc(verbose = FALSE)
  }
  pl <- data.table::rbindlist(rows, fill = TRUE)
  pl <- as.data.frame(pl)
  adm <- do.call(rbind, lapply(seq_len(nrow(pl)), function(k) {
    f <- v2[v2$filename == pl$file[k], , drop = FALSE]
    hainan_admission(file_ok = isTRUE(f$ok), ids_ok = isTRUE(pl$gt_ok[k]) && isTRUE(pl$pred_ok[k]),
                     n_scored = if (is.null(pl$n_scored)) NA else pl$n_scored[k])
  }))
  pl <- cbind(pl, adm)
  utils::write.csv(pl, file.path(out, "plots.csv"), row.names = FALSE)
  if (length(trees)) utils::write.csv(do.call(rbind, trees), file.path(out, "trees.csv"),
                                      row.names = FALSE)
  if (length(cells)) utils::write.csv(do.call(rbind, cells), file.path(out, "cells.csv"),
                                      row.names = FALSE)
  gr <- do.call(rbind, grounds)
  if (length(grounds)) {
    utils::write.csv(gr, file.path(out, "ground.csv"), row.names = FALSE)
    e <- do.call(rbind, edges)
    tot <- do.call(rbind, lapply(split(e, e$edge_m), function(g)
      data.frame(plot = "all", edge_m = g$edge_m[1], n_edge = sum(g$n_edge),
                 n_scored = sum(g$n_scored), stringsAsFactors = FALSE)))
    e$min_scored_plot <- NA_integer_
    tot$min_scored_plot <- vapply(tot$edge_m, function(m) min(e$n_scored[e$edge_m == m]),
                                  integer(1))
    utils::write.csv(rbind(e, tot), file.path(out, "edge_sensitivity.csv"), row.names = FALSE)
    utils::write.csv(do.call(rbind, strips), file.path(out, "edge_strip.csv"), row.names = FALSE)
    utils::write.csv(do.call(rbind, tedges), file.path(out, "tree_edge.csv"), row.names = FALSE)
  }

  # v1 files
  v1 <- inv[inv$version == "v1" & inv$ok, , drop = FALSE]
  v1rows <- list(); v1boxes <- list()
  for (i in seq_len(nrow(v1))) {
    a <- audit_v1(file.path(raw, "v1", v1$filename[i]), headers[[v1$filename[i]]])
    v1rows[[v1$filename[i]]] <- a$row; v1boxes[[v1$filename[i]]] <- a$bbox
  }
  v1t <- if (length(v1rows)) do.call(rbind, v1rows) else data.frame()
  if (nrow(v1t)) {
    cor <- hainan_correspond(v1boxes, boxes)
    v1t$corresponds_to <- cor$to[match(v1t$file, cor$from)]
    v1t$overlap_share <- cor$share[match(v1t$file, cor$from)]
    rownames(v1t) <- NULL
  }
  utils::write.csv(v1t, file.path(out, "v1.csv"), row.names = FALSE)

  # exposure and eligibility
  utils::write.csv(HAINAN_EXPOSURE, file.path(out, "exposure.csv"), row.names = FALSE)
  base <- if (any(pl$admitted)) pl[pl$admitted, , drop = FALSE] else pl
  src_ok <- nrow(v1t) > 0 && all(vapply(base$plot, function(p)
    any(v1t$returns_verified & v1t$corresponds_to %in% p), logical(1)))
  agl_all <- all(base$z_reading %in% "height above ground")
  dens <- range(base$points_m2_rect, na.rm = TRUE)
  gb <- gr[gr$plot %in% base$plot, , drop = FALSE]
  note <- if (nrow(gb)) sprintf(paste("the lowest point of %.0f to %.0f%% of the 5 m cells is a",
                                      "reference-tree point, so the files appear to hold few",
                                      "ground points"),
                                100 * min(gb$share_cells_low_ref), 100 * max(gb$share_cells_low_ref))
  el <- hainan_eligibility(HAINAN_METHODS, returns_source = src_ok, agl_all = agl_all,
                           density = dens, source_note = note,
                           exposure = stats::setNames(HAINAN_EXPOSURE$answer_hainan,
                                                      HAINAN_EXPOSURE$key))
  el$facts_from <- if (any(pl$admitted)) "admitted plots" else "all plots (none admitted)"
  utils::write.csv(el, file.path(out, "eligibility.csv"), row.names = FALSE)

  rec <- c(list(
    stage = "audit", started_utc = started,
    finished_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")),
    code_identity(), list(
    protocol_sha256 = frozen_sha256(Find(file.exists, c(
      file.path(.ROOT, "docs", "hainan-mask-audit-protocol.md"),
      file.path("..", "..", "docs", "hainan-mask-audit-protocol.md")))),
    raw = raw, files_verified = sum(inv$ok), files_pinned = nrow(inv),
    settings = list(min_points = HAINAN_MIN_POINTS, edge_m = HAINAN_EDGE,
                    min_trees = HAINAN_MIN_TREES, min_plots = HAINAN_MIN_PLOTS,
                    cell_m = HAINAN_CELL, ground_band_m = HAINAN_GROUND_BAND,
                    ground_share = HAINAN_GROUND_SHARE, datum_offset_m = HAINAN_DATUM_OFFSET,
                    side_range_m = HAINAN_SIDE_RANGE, v1_overlap = HAINAN_V1_OVERLAP),
    admitted = pl$plot[pl$admitted], returns_source = src_ok, agl_all = agl_all))
  jsonlite::write_json(rec, file.path(out, "audit.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA)
  cat(sprintf("hainan: %d of %d plots admitted (%s); outputs in %s\n", sum(pl$admitted),
              nrow(pl), paste(pl$plot[pl$admitted], collapse = ", "), out))
  invisible(list(plots = pl, v1 = v1t, eligibility = el))
}

## ---- the detector-input stage --------------------------------------------------------------
run_inputs <- function(raw, files, root) {
  if (dir.exists(root) && length(list.files(root, all.files = TRUE, no.. = TRUE)))
    stop("hainan: the detector-input root exists and is not empty: ", root,
         "; it is never rewritten", call. = FALSE)
  v2 <- files[files$version == "v2", , drop = FALSE]
  ver <- hainan_verify(raw, v2)
  if (!any(ver$ok)) stop("hainan: no verified v2 file under ", raw, call. = FALSE)
  dir.create(root, recursive = TRUE, showWarnings = FALSE)
  for (i in which(ver$ok)) {
    plot <- hainan_plot_id(v2$filename[i])
    src <- file.path(raw, "v2", v2$filename[i])
    h <- hainan_ply_header(src)
    keep <- intersect(c("x", "y", "z", "red", "green", "blue"), h$vertex$name)
    d <- hainan_read_ply(src, keep, header = h)   # identifier bytes are loaded, never decoded
    li <- hainan_input_las(d)
    dir.create(file.path(root, plot), showWarnings = FALSE)
    dest <- file.path(root, plot, "cloud.laz")
    hainan_write_las(li$las, dest)
    chk <- hainan_check_input(dest, d, li$colour_factor)
    if (!chk$ok) stop("hainan: ", plot, ": the written detector input fails its check: ",
                      paste(chk$problems, collapse = "; "), call. = FALSE)
    rec <- list(plot = plot, source_file = v2$filename[i], source_record = v2$record[i],
                source_sha256 = frozen_sha256(src), pinned_sha256 = v2$sha256[i],
                n_points = nrow(d), source_fields = h$vertex$name, fields_written = keep,
                fields_dropped = setdiff(h$vertex$name, keep),
                index_field = HAINAN_INDEX_FIELD,
                index_meaning = "1-based row of the point in the source PLY, in source order",
                coordinate_scale_m = HAINAN_XYZ_SCALE, coordinate_offset = li$offset,
                max_coordinate_error_m = chk$max_coord_error,
                colour_factor = li$colour_factor,
                return_and_class = paste("ReturnNumber, NumberOfReturns, Classification and",
                                         "Intensity are 0 (unknown)"),
                code = code_identity())
    if (!identical(rec$source_sha256, rec$pinned_sha256))
      stop("hainan: ", plot, ": the source changed while it was read", call. = FALSE)
    jsonlite::write_json(rec, file.path(root, plot, "input.json"), auto_unbox = TRUE,
                         pretty = TRUE, digits = NA)
    cat(sprintf("hainan: %s: detector input of %d points written, largest coordinate change %.2e m\n",
                plot, nrow(d), chk$max_coord_error))
    rm(d, li); gc(verbose = FALSE)
  }
  m <- newfor_seal(root)
  cat(sprintf("hainan: detector-input root sealed: %s (%d files; manifest SHA-256 %s)\n", root,
              nrow(m), newfor_root_id(root)))
  invisible(m)
}

run_main <- function() {
  A <- hainan_args(commandArgs(TRUE), c("STAGE", "RAW", "FILES", "OUT", "INPUTS"))
  stage <- if (is.null(A[["STAGE"]])) "all" else A[["STAGE"]]
  if (!stage %in% c("all", "audit", "inputs"))
    stop("hainan: STAGE must be all, audit or inputs", call. = FALSE)
  job <- .job_dir()
  raw <- normalizePath(if (is.null(A[["RAW"]])) file.path(job, "external", "hainan", "raw") else
    A[["RAW"]], mustWork = TRUE)
  files <- hainan_release_files(if (is.null(A[["FILES"]]))
    file.path(.ROOT, "docs", "hainan-release-files.json") else A[["FILES"]])
  out <- if (is.null(A[["OUT"]])) file.path(job, "hainan", "audit") else A[["OUT"]]
  root <- if (is.null(A[["INPUTS"]])) file.path(job, "hainan", "detector_inputs") else
    A[["INPUTS"]]
  data.table::setDTthreads(1L); lidR::set_lidr_threads(1L)
  if (stage %in% c("all", "audit")) run_audit(raw, files, out)
  if (stage %in% c("all", "inputs")) run_inputs(raw, files, root)
}

if (sys.nframe() == 0L) run_main()
