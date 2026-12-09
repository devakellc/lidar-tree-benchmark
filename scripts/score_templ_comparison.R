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
# Scores the TEMPL crown-mask comparison once, as Amendment 1 of
# docs/templ-crown-audit-protocol.md declares it (A4, A7, A9 and the
# corrections of A12), with the shared scorer (scripts/mask_score_lib.R).
# It reads the sealed inputs and reference under <OUT> and every method's run
# folder under <OUT>/runs, runs no method and changes nothing it reads.
#
# Checks, each recorded in checks.csv; the first that fails stops the stage:
#   the two sealed roots against their manifests; the reference's declared
#   counts (195 scored trees, 24 to 13 per plot, 4 snags, 3 ignored trees,
#   386 rows claimed twice, 111 trees within 12 m, the diameter bands); the
#   SegmentAnyTree parity and plumbing records; per method and plot the
#   receipt, the staged input's and the output's SHA-256 against the receipt
#   and the input manifest, the output read back to the released rows again
#   and equal to pred.csv.gz, and the rows the normalisation dropped (A7 after
#   the runs, 1 and 2); the scorer on the real reference, with the reference
#   partition and with no prediction, in every variant (A7 check 5); and the
#   scorer's totals (A7 after the runs, 3).
#
# Scoring: every method on every plot in the five variants of
# tcmp_scorer_inputs (primary; rows below 2 m kept; unlabelled rows kept in
# the overlap; the 111 trees within 12 m scored; no instance filter), classes
# one call per dimension on the primary variant; pooled by summing counts over
# the eight plots, and on the primary variant also over the seven plots
# without 4D06; intervals from the shared mask_pooled_interval and paired
# differences from mask_paired, 1,000 draws, seed 20261208; the one declared
# contrast (ForestFormer3D minus SegmentAnyTree, pooled coverage, primary)
# read by tcmp_contrast; every other pair described.
#
# Writes under <OUT>/<SCORES> (default <OUT>/scores, refused if it exists):
# checks.csv, reference_checks.csv, totals_checks.csv, receipts.csv,
# plot_rows.csv, pooled.csv, per_class.csv, trees.csv, predictions.csv.gz,
# overlap_primary.csv.gz, pairs.csv, pairs_per_plot.csv,
# contrast_sensitivities.csv, contrast.json and score.json.
#
# Usage:
#   Rscript scripts/score_templ_comparison.R [OUT=<dir>] [SCORES=<folder name>]
#       [PARITY=<parity.json>] [PLUMBING=<plumbing.json>]
# Default OUT = $CLAUDE_JOB_DIR/templ_comparison.
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE, lidR.verbose = FALSE)
source(.find("templ_comparison_lib.R"))
source(.find("model_bench_lib.R"))
source(.find("mask_score_lib.R"))

.score_args <- function(args = commandArgs(TRUE)) {
  if (any(!grepl("=", args, fixed = TRUE))) stop("tcmp: arguments are KEY=VALUE", call. = FALSE)
  A <- stats::setNames(as.list(sub("^[^=]*=", "", args)), sub("=.*$", "", args))
  bad <- setdiff(names(A), c("OUT", "SCORES", "PARITY", "PLUMBING"))
  if (length(bad)) stop("tcmp: unknown argument ", paste0(bad, "=", collapse = " "), call. = FALSE)
  A
}

# The stage itself. out: the comparison's root (inputs, reference, runs);
# sdir: the folder it writes, which must not exist; parity, plumbing: the
# records' paths; methods, plots, expect (TCMP_EXPECT's layout), B and seed
# default to the declared ones (tests pass synthetic ones).
score_stage <- function(out, sdir, parity_path, plumbing_path, methods = TCMP_METHODS$method,
                        plots = TCMP_PLOTS, expect = TCMP_EXPECT, B = TCMP_B, seed = TCMP_SEED) {
  out <- normalizePath(out, mustWork = TRUE)
  if (file.exists(sdir))
    stop("tcmp: ", sdir, " exists; the comparison is scored once, into a new folder", call. = FALSE)
  dir.create(sdir)
  started <- format(Sys.time(), tz = "UTC", usetz = TRUE)
  n_total <- sum(expect$scored)
  in_root <- file.path(out, "inputs"); ref_root <- file.path(out, "reference")
  wr <- function(x, f) data.table::fwrite(x, file.path(sdir, f))

  checks <- data.frame(check = character(), pass = logical(), detail = character(),
                       stringsAsFactors = FALSE)
  need <- function(pass, check, detail = "") {
    pass <- isTRUE(pass)
    checks[nrow(checks) + 1L, ] <<- list(check, pass, detail)
    if (!pass) {
      wr(checks, "checks.csv")
      stop("tcmp: check failed: ", check, if (nzchar(detail)) paste0(" (", detail, ")"),
           call. = FALSE)
    }
    invisible(TRUE)
  }
  attempt <- function(expr) tryCatch({ force(expr); "" }, error = function(e) conditionMessage(e))

  ## Sealed roots and the reference's declared counts (A7 checks 1, 2).
  e <- attempt(tcmp_check_root(in_root)); need(!nzchar(e), "inputs root matches its manifest", e)
  e <- attempt(tcmp_check_root(ref_root)); need(!nzchar(e), "reference root matches its manifest", e)
  ref <- utils::read.csv(file.path(ref_root, "reference.csv"), stringsAsFactors = FALSE)
  need(identical(ref$plot, plots), "reference lists the eight admitted plots in order")
  need(identical(as.integer(ref$scored), unname(as.integer(expect$scored[plots]))),
       sprintf("scored trees per plot and in all (%d)", n_total), paste(ref$scored, collapse = " "))
  need(sum(ref$snags) == expect$snags, sprintf("snags (%d)", expect$snags), sum(ref$snags))
  need(sum(ref$ignored) == expect$ignored, sprintf("ignored trees (%d)", expect$ignored),
       sum(ref$ignored))
  need(sum(ref$ambiguous_rows) == expect$ambiguous,
       sprintf("rows claimed twice (%d)", expect$ambiguous), sum(ref$ambiguous_rows))
  need(all(ref$map_matches_audit & ref$reference_matches_audit & ref$counts_match_audit &
           ref$share_matches_audit), "reference agrees with the audit, plot by plot")
  trees_all <- do.call(rbind, lapply(plots, function(p) cbind(plot = p, utils::read.csv(
    file.path(ref_root, p, "trees.csv"), stringsAsFactors = FALSE))))
  sc <- trees_all[trees_all$status == "scored", ]
  need(nrow(sc) == n_total && sum(sc$class == "snag") == expect$snags,
       sprintf("tree tables: %d scored, %d snags", n_total, expect$snags))
  need(sum(sc$inner) == expect$inner, sprintf("scored trees rooted within 12 m (%d)", expect$inner),
       sum(sc$inner))
  dbh <- table(factor(sc$dbh_class, levels = names(expect$dbh)))
  need(identical(as.integer(dbh), unname(as.integer(expect$dbh))),
       sprintf("diameter bands (%s)", paste(expect$dbh, collapse = ", ")),
       paste(dbh, collapse = " "))

  ## SegmentAnyTree's records (A12 items 5 and 10).
  rd <- function(f) if (file.exists(f)) jsonlite::read_json(f, simplifyVector = TRUE) else NULL
  parity <- rd(parity_path)
  pp <- tcmp_parity_problems(parity, parity$image_id)
  need(!length(pp), "SegmentAnyTree parity record passes", paste(pp, collapse = "; "))
  pl <- tcmp_plumbing_problems(rd(plumbing_path), parity$image_id)
  need(!length(pl), "TEMPL plumbing record passes for that image", paste(pl, collapse = "; "))
  parity_ok <- TRUE

  ## Runs: receipts, hashes and the rows read back again (A7 after the runs, 1, 2).
  man <- utils::read.csv(file.path(in_root, TCMP_MANIFEST), stringsAsFactors = FALSE)
  inputs <- utils::read.csv(file.path(in_root, "inputs.csv"), stringsAsFactors = FALSE)
  receipts <- list()
  for (m in methods) {
    mi <- TCMP_METHODS[TCMP_METHODS$method == m, ]
    for (p in plots) {
      dir <- file.path(out, "runs", m, p)
      what <- paste(m, p)
      need(file.exists(file.path(dir, "receipt.json")), "receipt present", what)
      rc <- jsonlite::read_json(file.path(dir, "receipt.json"))
      need(identical(rc$status, "ok"), "run completed", what)
      rel <- file.path(p, paste0(mi$input, ".las"))
      staged <- file.path(dir, "input", paste0(mi$input, ".las"))
      need(identical(rc$input_sha256, man$sha256[man$file == rel]) &&
             identical(tcmp_sha256(staged), rc$input_sha256),
           "staged input equals the sealed input", what)
      output <- file.path(dir, "output", if (mi$runner == "python") "output.las" else "output.laz")
      need(identical(tcmp_sha256(output), rc$output_sha256), "output unchanged since its run", what)
      n <- inputs$rows[inputs$plot == p]
      rb <- tcmp_read_output(m, output, staged, n_source = n)
      pr <- data.table::fread(file.path(dir, "pred.csv.gz"))
      need(identical(as.integer(pr$src_index), seq_len(n)) &&
             identical(as.integer(pr$label), as.integer(rb$pred)),
           "output read back to the released rows equals pred.csv.gz", what)
      drop <- if (mi$input == "normalized")
        inputs$rows_tin_dropped[inputs$plot == p] + inputs$rows_range_dropped[inputs$plot == p] else 0L
      need(rb$n_absent == drop && rb$n_rows == n - drop, "rows dropped by the normalisation only",
           sprintf("%s: %d absent, %d expected", what, rb$n_absent, drop))
      if (m == "segmentanytree")
        need(identical(rc$image_id, parity$image_id), "SegmentAnyTree ran the parity image", what)
      last <- rc$attempts[[length(rc$attempts)]]
      num <- function(x) if (is.null(x) || identical(x, "NA")) NA_real_ else as.numeric(x)
      receipts[[length(receipts) + 1L]] <- data.frame(
        method = m, plot = p, attempts = length(rc$attempts), rows = rb$n_rows,
        rows_absent = rb$n_absent, instances = rb$n_instances, share_assigned = rb$share_assigned,
        seconds = num(last$method_seconds), container_peak_mib = num(last$container_peak_mib),
        host_peak_kib = num(last$peak_rss_kib), gpu_peak_used_mib = num(last$gpu_peak_used_mib),
        stringsAsFactors = FALSE)
    }
  }
  receipts <- do.call(rbind, receipts)
  wr(receipts, "receipts.csv")

  ## Scoring, plot by plot (A4, A12 items 2 and 4).
  rows <- list(); trees <- list(); preds <- list(); overlap <- list(); per_class <- list()
  refchk <- list()
  for (p in plots) {
    rr <- data.table::fread(file.path(ref_root, p, "rows.csv.gz"))
    tt <- utils::read.csv(file.path(ref_root, p, "trees.csv"), stringsAsFactors = FALSE)
    raw <- lidR::readLAS(file.path(in_root, p, "raw.las"), select = "xyz0")@data
    need(identical(as.integer(raw[[TCMP_INDEX]]), as.integer(rr$src_index)),
         "raw input rows equal the reference rows", p)
    z <- raw$Z; rm(raw)
    for (v in TCMP_VARIANTS)
      refchk[[length(refchk) + 1L]] <- cbind(plot = p, tcmp_reference_check(rr, tt, z, v,
                                                                              mask_score_plot))
    for (m in methods) {
      pred <- data.table::fread(file.path(out, "runs", m, p, "pred.csv.gz"))$label
      for (v in TCMP_VARIANTS) {
        s <- do.call(mask_score_plot, tcmp_scorer_inputs(rr, tt, pred, z = z, variant = v,
                                                         class_by = "class"))
        sp <- s$splits
        rows[[length(rows) + 1L]] <- cbind(
          data.frame(method = m, variant = v, plot = p, stringsAsFactors = FALSE), s$row,
          data.frame(n_merged = sp$n_merged, n_split = sp$n_split, n_missed = sp$n_missed,
                     n_single = sp$n_single))
        if (v != "primary") next
        tr <- merge(s$trees, sp$trees[c("tree_id", "held_max", "held_total", "category")],
                    by = "tree_id", all.x = TRUE, sort = TRUE)
        tr$dbh_class <- tt$dbh_class[match(tr$tree_id, tt$tree)]
        trees[[length(trees) + 1L]] <- cbind(method = m, plot = p, tr)
        if (nrow(s$predictions))
          preds[[length(preds) + 1L]] <- cbind(method = m, plot = p, s$predictions)
        if (nrow(s$overlap))
          overlap[[length(overlap) + 1L]] <- cbind(method = m, plot = p, s$overlap)
        per_class[[length(per_class) + 1L]] <- cbind(method = m, plot = p, class_by = "class",
                                                     s$per_class)
        s2 <- do.call(mask_score_plot, tcmp_scorer_inputs(rr, tt, pred, z = z, variant = v,
                                                          class_by = "dbh_class"))
        need(isTRUE(all.equal(s2$row, s$row)),
             "the class dimension changes no count", paste(m, p))
        per_class[[length(per_class) + 1L]] <- cbind(method = m, plot = p, class_by = "dbh_class",
                                                     s2$per_class)
      }
      message(sprintf("tcmp: scored %s on %s", m, p))
    }
    rm(rr, tt, z); gc(verbose = FALSE)
  }
  refchk <- do.call(rbind, refchk)
  wr(refchk, "reference_checks.csv")
  need(all(refchk$pass), "scorer on the real reference: the reference scores 1, no prediction 0",
       paste(unique(paste(refchk$plot[!refchk$pass], refchk$variant[!refchk$pass])), collapse = "; "))
  rows <- do.call(rbind, rows)
  rows <- rows[order(match(rows$method, methods), match(rows$variant, TCMP_VARIANTS),
                     match(rows$plot, plots)), ]
  rownames(rows) <- NULL
  trees <- do.call(rbind, trees); preds <- do.call(rbind, preds)
  overlap <- do.call(rbind, overlap); per_class <- do.call(rbind, per_class)
  wr(rows, "plot_rows.csv"); wr(trees, "trees.csv")
  wr(preds, "predictions.csv.gz"); wr(overlap, "overlap_primary.csv.gz")

  ## Totals (A7 after the runs, 3).
  want <- do.call(rbind, lapply(TCMP_VARIANTS, function(v) do.call(rbind, lapply(plots, function(p) {
    x <- trees_all[trees_all$plot == p, ]; r <- ref[ref$plot == p, ]
    data.frame(variant = v, plot = p,
               n_scored = if (v == "inner12") sum(x$status == "scored" & x$inner) else r$scored,
               n_points = if (v == "rows_all") r$rows - r$ambiguous_rows else r$substrate_rows_primary,
               stringsAsFactors = FALSE)
  }))))
  totals <- list(primary = n_total, rows_all = n_total, keep_unlabelled = n_total,
                 inner12 = expect$inner, no_filter = n_total)
  tc <- tcmp_check_totals(rows, want, totals)
  wr(tc, "totals_checks.csv")
  need(all(tc$pass), "the scorer's totals reconcile with the reference",
       paste(unique(tc$check[!tc$pass]), collapse = "; "))
  prim <- rows[rows$variant == "primary", ]
  ign <- tapply(prim$n_ignored, prim$method, sum)
  need(all(ign == expect$ignored),
       sprintf("ignored trees with rows, primary variant (%d)", expect$ignored),
       paste(ign, collapse = " "))

  ## Pooling, classes and splits (A4, A12 item 3).
  pooled <- list()
  for (m in methods) for (v in TCMP_VARIANTS) {
    r <- rows[rows$method == m & rows$variant == v, ]
    meas <- if (v == "primary") c(TCMP_MEASURES, TCMP_ALL_FP_MEASURES) else TCMP_MEASURES
    pooled[[length(pooled) + 1L]] <- cbind(method = m, variant = v,
      tcmp_pool_row(r, plots, meas, B = B, seed = seed),
      n_merged = sum(r$n_merged), n_split = sum(r$n_split), n_missed = sum(r$n_missed),
      n_single = sum(r$n_single))
    if (v == "primary") {
      r7 <- r[r$plot != "4D06", ]
      pooled[[length(pooled) + 1L]] <- cbind(method = m, variant = TCMP_WITHOUT_4D06,
        tcmp_pool_row(r7, plots[plots != "4D06"], meas, B = B, seed = seed),
        n_merged = sum(r7$n_merged),
        n_split = sum(r7$n_split), n_missed = sum(r7$n_missed), n_single = sum(r7$n_single))
    }
    message(sprintf("tcmp: pooled %s, %s", m, v))
  }
  pooled <- data.table::rbindlist(pooled, fill = TRUE)
  wr(pooled, "pooled.csv")
  pc <- do.call(rbind, lapply(methods, function(m) do.call(rbind, lapply(c("class", "dbh_class"),
    function(cb) {
      x <- per_class[per_class$method == m & per_class$class_by == cb, ]
      cbind(method = m, class_by = cb, mask_pool_classes(x[setdiff(names(x), c("method",
                                                                               "class_by"))]))
    }))))
  wr(pc, "per_class.csv")
  for (m in methods) {
    x <- pc[pc$method == m, ]
    cl <- x[x$class_by == "class", ]; db <- x[x$class_by == "dbh_class", ]
    nn <- function(t, k) { v <- t$n[match(k, t$class)]; ifelse(is.na(v), 0L, as.integer(v)) }
    need(identical(nn(cl, c("live", "snag")), c(n_total - expect$snags, expect$snags)) &&
           identical(nn(db, names(expect$dbh)), unname(as.integer(expect$dbh))),
         "classes hold every scored tree once in each dimension", m)
  }

  ## The declared contrast and every other pair (A12 items 1 and 3).
  ct <- tcmp_contrast(prim, parity_ok, B = B, seed = seed)
  pairs <- list(); per_plot <- list()
  cmb <- utils::combn(methods, 2)
  for (j in seq_len(ncol(cmb))) {
    ab <- cmb[, j]
    if (setequal(ab, TCMP_CONTRAST)) ab <- unname(TCMP_CONTRAST[c("a", "b")])
    for (ms in TCMP_MEASURES) {
      pr <- mask_paired(prim, ab[1], ab[2], ms, B = B, seed = seed, plots = plots)
      declared <- setequal(ab, TCMP_CONTRAST) && ms == TCMP_CONTRAST_MEASURE
      pairs[[length(pairs) + 1L]] <- cbind(pr$summary, declared = declared)
      per_plot[[length(per_plot) + 1L]] <- cbind(a_method = ab[1], b_method = ab[2], measure = ms,
                                                 pr$per_plot)
    }
  }
  pairs <- do.call(rbind, pairs); per_plot <- do.call(rbind, per_plot)
  d <- pairs[pairs$declared, ]
  need(nrow(d) == 1L && isTRUE(all.equal(d[c("pooled_diff", "lo", "hi")],
                                         ct$paired$summary[c("pooled_diff", "lo", "hi")],
                                         check.attributes = FALSE)),
       "the declared contrast equals its row among the pairs")
  wr(pairs, "pairs.csv"); wr(per_plot, "pairs_per_plot.csv")
  # The same contrast under each sensitivity: description only.
  cs <- list()
  for (v in c(setdiff(TCMP_VARIANTS, "primary"), TCMP_WITHOUT_4D06)) {
    vr <- if (v == TCMP_WITHOUT_4D06) prim[prim$plot != "4D06", ] else rows[rows$variant == v, ]
    pl <- if (v == TCMP_WITHOUT_4D06) plots[plots != "4D06"] else plots
    pr <- mask_paired(vr, TCMP_CONTRAST[["a"]], TCMP_CONTRAST[["b"]], TCMP_CONTRAST_MEASURE,
                      B = B, seed = seed, plots = pl)
    cs[[length(cs) + 1L]] <- cbind(variant = v, pr$summary)
  }
  wr(do.call(rbind, cs), "contrast_sensitivities.csv")
  jsonlite::write_json(list(
    contrast = "forestformer3d minus segmentanytree", measure = TCMP_CONTRAST_MEASURE,
    variant = "primary", parity = parity_ok, summary = ct$paired$summary,
    per_plot = ct$paired$per_plot, reading = ct$reading$reading, reason = ct$reading$reason),
    file.path(sdir, "contrast.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)

  wr(checks, "checks.csv")
  git <- tryCatch(system2("git", c("-C", shQuote(TCMP_ROOT), "rev-parse", "HEAD"), stdout = TRUE),
                  error = function(e) NA_character_)
  jsonlite::write_json(list(
    stage = "score", started_utc = started,
    finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), commit = git,
    inputs_root = tcmp_root_id(in_root), reference_root = tcmp_root_id(ref_root),
    methods = methods, plots = plots, variants = TCMP_VARIANTS, B = B, seed = seed,
    gate = TCMP_GATE, share = TCMP_SHARE, min_points = TCMP_MIN_POINTS,
    min_extent = TCMP_MIN_EXTENT, parity_image = parity$image_id, checks = nrow(checks),
    checks_passed = sum(checks$pass), peak_rss_kib = tcmp_peak_rss_kib(),
    r = R.version.string, packages = list(lidR = as.character(utils::packageVersion("lidR")),
                                          data.table = as.character(utils::packageVersion("data.table")))),
    file.path(sdir, "score.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  cat(sprintf("tcmp: scored; %d checks passed; contrast %s (%s)\n", nrow(checks),
              ct$reading$reading, ct$reading$reason))
  invisible(list(checks = checks, pooled = pooled, pairs = pairs, contrast = ct))
}

run_main <- function() {
  A <- .score_args()
  out <- if (is.null(A[["OUT"]])) file.path(.job_dir(), "templ_comparison") else A[["OUT"]]
  sdir <- file.path(out, if (is.null(A[["SCORES"]])) "scores" else A[["SCORES"]])
  score_stage(out, sdir,
              parity_path = if (is.null(A[["PARITY"]])) sat_parity_record_path(TCMP_ROOT) else A[["PARITY"]],
              plumbing_path = if (is.null(A[["PLUMBING"]])) tcmp_plumbing_record_path(out) else
                A[["PLUMBING"]])
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
