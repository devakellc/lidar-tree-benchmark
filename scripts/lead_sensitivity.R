#!/usr/bin/env Rscript
# How the leads over CHM-VWF depend on the form of the chance correction, the
# scored area and the reference (post hoc; no detector is re-run). Every lead
# is a detector's value minus CHM-VWF's on the same plots, paired over the
# master tables' plot resamples, in five forms: observed F1, null F1, F1 above
# the null (excess), corrected F1 ((F1 - null F1) / (1 - null F1), the
# paper's measure) and the excess lead over the baseline's headroom (shared).
#  a  From the paper's persisted cells: nominal cores (106 plots, 4 m at
#     every density with the smoothed and the unsmoothed baseline, 2 m at
#     native density) and censused subplots at native density (57 plots,
#     4 m and 2 m; the stricter exclusion rule; without the plots holding a
#     reference outside the nominal core), with the paired change of each
#     lead from the nominal cores to the censused subplots on the same plots.
#  b  From the stored native detections, re-matched with the paper's 200
#     shifts: one scored area for recall and precision ("inside": detections
#     outside it removed before matching; "margin": a matched detection
#     outside it enters both precision terms), on the nominal cores and in
#     the censused subplots; the step from the nominal core (S0) to the
#     censused interior with the nominal stems inside it (S1) and with the
#     census references (S2, the published censused scoring), with the
#     stems held by one reference and not the other.
#  c  The share of recall from matched detections outside the scored area.
#  d  The forms against the oracle F1 lead of the structured chance
#     simulation, and a detector of fixed skill against rising nulls.
#  e  Adopted stems with several field records equally near 2021, and the
#     observed leads with those stems left out and the detections the
#     matching pairs with them ignored (drop_ignored_detections).
# The script first reproduces the paper's pooled tables, cells and simulated
# leads and stops on any difference (checks.txt).
#   CLAUDE_JOB_DIR=<paper_runs> Rscript scripts/lead_sensitivity.R [CORES=5]
#     [OUT=<job dir>_checks/lead_sensitivity]
# Reads the job directory and its siblings <job>_ql2, <job>_nosmooth and
# <job>_nosmooth_ql2 (the QL2 level and the unsmoothed baseline), read only.
# Writes under OUT: checks.txt, scores.csv, leads.csv, changes.csv,
# margin_recall.csv, membership.csv, cells.csv, tied_stems.csv,
# simulation.csv, simulation_leads.csv and fixed_skill.csv.
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
suppressMessages({ library(lidR); library(data.table) })
options(lidR.progress = FALSE)
source(.find("sweep_lib.R")); source(.find("model_bench_lib.R")); source(.find("io_bridge.R"))
source(.find("coverage_lib.R")); source(.find("census_support_lib.R"))
source(.find("master_tables_lib.R")); source(.find("census_null_lib.R"))
source(.find("lead_sensitivity_lib.R")); source(.find("out_guard_lib.R"))

LS_SITES <- c("SJER", "SOAP", "TEAK", "WREF", "ABBY")
LS_SCOPES <- c(list(`five sites` = LS_SITES), MT_REGIONS)
LS_OPTICAL <- c("deepforest", "detectree2")
LS_ARMS <- c(CN_ARMS, LS_OPTICAL)                  # the eleven of the paper's Table 3
LS_TOL <- 4; LS_K <- 200L
LS_KIND <- c(observed = "observed", null = "null", above_null = "excess",
             above_null_scaled = "corrected", corrected = "corrected")

## ---- optical detections, as paper_sensitivity.R reads them -------------------------
plot_chm <- function(cell) {
  if (is.null(cell)) return(NULL)
  las <- tryCatch(suppressWarnings(lidR::readLAS(cell$normalized)), error = function(e) NULL)
  if (is.null(las) || lidR::is.empty(las)) return(NULL)
  tryCatch(suppressWarnings(lidR::rasterize_canopy(las, res = 0.5, algorithm = lidR::p2r())),
           error = function(e) NULL)
}
site_deepforest_boxes <- function(nd) {
  fs <- Sys.glob(file.path(nd, "deepforest_boxes", "*.csv"))
  if (!length(fs)) return(NULL)
  b <- rbindlist(lapply(fs, function(f)
    tryCatch(read.csv(f, stringsAsFactors = FALSE), error = function(e) NULL)), fill = TRUE)
  if (!nrow(b)) NULL else as.data.frame(b)
}
optical_dets <- function(nd, arm, pid, cx, cy, ph, chm, df_boxes) {
  bp <- if (arm == "deepforest") df_boxes else {
    f <- file.path(nd, "detectree2_boxes", paste0(pid, ".csv"))
    if (file.exists(f)) read.csv(f, stringsAsFactors = FALSE) else NULL }
  if (is.null(bp) || is.null(chm)) return(NULL)
  bp <- bp[abs(bp$x - cx) <= ph + LS_TOL & abs(bp$y - cy) <= ph + LS_TOL, , drop = FALSE]
  boxes_to_dets(bp, chm)
}

## ---- inputs ---------------------------------------------------------------------------
# One site's plots: core stems, the plot's gated stems, the admitted census
# bundle (or NULL) and the stored native detections of the eleven detectors.
load_site <- function(d, site, declaration) {
  nd <- file.path(d, "neon", site)
  gt <- read.csv(file.path(nd, "ground_truth_stems.csv"), stringsAsFactors = FALSE)
  pc <- read.csv(file.path(nd, "plot_centroids.csv"), stringsAsFactors = FALSE)
  fz <- frozen_scope(d, site, list(), gt)
  epsg <- neon_validate_inputs(fz$gt, pc)
  bundles <- census_admitted_bundles(file.path(d, "reference_support_census_event"), site,
                                     declaration, 2019:2024)
  dfb <- site_deepforest_boxes(nd)
  cols <- c("individualID", "plotID", "E", "N", "height", "crown_class")
  lapply(intersect(fz$plots, pc$plotID), function(pid) {
    ci <- pc[pc$plotID == pid, ][1, ]
    cx <- ci$easting; cy <- ci$northing; ph <- plot_half(ci$plotType)
    all <- fz$gt[fz$gt$plotID == pid, cols, drop = FALSE]
    cell <- frozen_clip(NULL, site, pid, NA, cx, cy, ph, fz$root)
    chm <- plot_chm(cell)
    dets <- lapply(setNames(nm = LS_ARMS), function(arm) {
      det <- if (arm %in% LS_OPTICAL) optical_dets(nd, arm, pid, cx, cy, ph, chm, dfb) else
        census_cell_detections(nd, arm, site, pid, NA, fz$root, cell)
      if (is.null(det)) stop("No stored detections of ", arm, " for ", pid)
      data.frame(x = det$x, y = det$y, z = det$z)
    })
    list(site = site, pid = pid, cx = cx, cy = cy, ph = ph, epsg = epsg, stems_all = all,
         stems = all[abs(all$E - cx) <= ph & abs(all$N - cy) <= ph, , drop = FALSE],
         bundle = bundles[[pid]], dets = dets)
  })
}

## ---- one plot ---------------------------------------------------------------------------
# Counts of every detector under every scored area (observed and null), the
# observed counts with the tied stems ignored, the largest difference of the
# counts from the repository's scorers (observed copy and three shifts), and
# the stems held by one reference and not the other.
score_job <- function(j, tied_ids) {
  offs <- cn_offsets(j$site, j$pid, j$ph, LS_TOL, LS_K)
  b <- j$bundle
  refs <- if (is.null(b)) NULL else b$references[b$references$reference_selected, , drop = FALSE]
  s1 <- if (is.null(b)) NULL else j$stems[neon_support_inside(j$stems$E, j$stems$N, b$core), , drop = FALSE]
  counts <- function(sp) c(sp$n_ref, sp$n_det, sp$TP, if (sp$n_det > 0) round(sp$precision * sp$n_det) else 0)
  cells <- list(); dmax <- 0
  for (arm in names(j$dets)) {
    det <- j$dets[[arm]]
    x <- ls_plot_counts(j$stems, det, j$cx, j$cy, j$ph, offs, LS_TOL, b$core, refs)
    tied <- j$stems$individualID %in% tied_ids
    kept <- drop_ignored_detections(j$stems, det, tied, tol_xy = LS_TOL, core_cx = j$cx,
                                    core_cy = j$cy, core_half = j$ph)
    ti <- counts(score_plot(j$stems[!tied, , drop = FALSE], kept, tol_xy = LS_TOL, core_cx = j$cx,
                            core_cy = j$cy, core_half = j$ph))
    x <- rbind(x, data.frame(scheme = "ties_ignored", variant = "observed", n_ref = ti[1],
                             n_det = ti[2], TP = ti[3], tp_core = ti[4]))
    cells[[arm]] <- data.frame(site = j$site, plot = j$pid, detector = arm, x)
    for (k in 0:3) {
      dk <- if (k == 0) det else shift_detections(det, j$cx, j$cy, j$ph + LS_TOL, offs[[k]])
      mine <- ls_plot_counts(j$stems, dk, j$cx, j$cy, j$ph, list(), LS_TOL, b$core, refs)
      mine <- mine[mine$variant == "observed", ]
      box <- abs(dk$x - j$cx) <= j$ph & abs(dk$y - j$cy) <= j$ph
      sp <- function(dt) counts(score_plot(j$stems, dt, tol_xy = LS_TOL, core_cx = j$cx,
                                           core_cy = j$cy, core_half = j$ph))
      repo <- list(nominal = sp(dk), nominal_inside = sp(dk[box, , drop = FALSE]))
      if (!is.null(b)) {
        sn <- function(dt) unlist(score_neon_support(b, dt, det_epsg = j$epsg,
                                                     tol_xy = LS_TOL)[c("n_ref", "n_det", "TP", "tp_core")])
        repo$census <- sn(dk)
        repo$census_inside <- sn(dk[neon_support_inside(dk$x, dk$y, b$core), , drop = FALSE])
        if (nrow(s1)) repo$interior_nominal <- unlist(score_plot(
          s1, dk, tol_xy = LS_TOL, core_cx = NA, core_cy = NA,
          core_geometry = b$core)[c("n_ref", "n_det", "TP", "tp_core")])
      }
      for (nm in names(repo))
        dmax <- max(dmax, abs(unlist(mine[mine$scheme == nm, CN_COUNTS]) - repo[[nm]]))
    }
  }
  mem <- NULL
  if (!is.null(b)) {
    nn <- setdiff(s1$individualID, refs$individualID)
    cn <- setdiff(refs$individualID, s1$individualID)
    mem <- data.frame(site = j$site, plot = j$pid, nominal_in_interior = nrow(s1),
                      census_references = length(unique(refs$individualID)),
                      nominal_not_census = length(nn),
                      without_census_record = sum(!nn %in% b$references$individualID),
                      census_not_nominal = length(cn),
                      nominal_position_outside_core = sum(cn %in% j$stems_all$individualID &
                                                            !cn %in% j$stems$individualID),
                      not_in_nominal_reference = sum(!cn %in% j$stems_all$individualID))
  }
  list(cells = do.call(rbind, cells), dmax = dmax, membership = mem)
}

## ---- main ----------------------------------------------------------------------------------
run_main <- function() {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  d <- .job_dir(create = FALSE)
  OUT <- if (is.null(A[["OUT"]]))
    file.path(dirname(d), paste0(basename(d), "_checks"), "lead_sensitivity") else A[["OUT"]]
  CORES <- as.integer(if (is.null(A[["CORES"]])) 5 else A[["CORES"]])
  stop_if_inside(OUT, paste0(d, c("", "_ql2", "_nosmooth", "_nosmooth_ql2")))
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
  log <- character()
  say <- function(...) { s <- sprintf(...); cat(s, "\n"); log <<- c(log, s)
    writeLines(log, file.path(OUT, "checks.txt")) }
  check <- function(ok, ...) { say(...); if (!ok) stop("Parity check failed; see checks.txt") }
  parity <- function(label, mine, pub, keys, cols = c("estimate", "lower", "upper")) {
    if (anyDuplicated(mine[keys]) || anyDuplicated(pub[keys])) stop("Duplicated keys: ", label)
    m <- merge(mine, pub, by = keys, suffixes = c("", ".pub"))
    diff <- if (nrow(m)) max(abs(as.matrix(m[cols]) - as.matrix(m[paste0(cols, ".pub")]))) else Inf
    ok <- nrow(pub) > 0 && nrow(m) == nrow(pub) && diff < 1e-9
    check(ok, "%s: %d of %d published rows matched, largest difference %.2g: %s",
          label, nrow(m), nrow(pub), diff, if (ok) "PASS" else "FAIL")
  }
  rd <- function(...) read.csv(file.path(...), stringsAsFactors = FALSE,
                               colClasses = c(rung = "character"))
  weights <- function(x) mt_plot_weights(x$site, x$plot, MT_N_BOOT, MT_SEED)
  say("Lead sensitivity on %s: %d resamples, seed %d, %d shifts, match radius %g m",
      d, MT_N_BOOT, MT_SEED, LS_K, LS_TOL)

  ## ---- a. forms from the persisted cells ---------------------------------------------------
  nominal <- function(dir, file) {
    x <- rd(dir, "sensitivity", file)
    x$variant[x$variant == "baseline"] <- "observed"
    x$scheme <- x$rung
    x[c("scheme", "variant", "site", "plot", "detector", CN_COUNTS)]
  }
  n4 <- rbind(nominal(d, "null_cells.csv"), nominal(paste0(d, "_ql2"), "null_cells.csv"))
  n4 <- n4[n4$detector %in% LS_ARMS, ]
  u4 <- rbind(nominal(paste0(d, "_nosmooth"), "null_cells.csv"),
              nominal(paste0(d, "_nosmooth_ql2"), "null_cells.csv"))
  if (!all(u4$detector == "chm_vwf")) stop("The unsmoothed job directories hold other detectors")
  u4$detector <- "chm_vwf_unsmoothed"
  n4 <- rbind(n4, u4)
  n2 <- nominal(d, "null_tol2_cells.csv")
  n2 <- n2[n2$detector %in% LS_ARMS & n2$scheme == "native", ]
  census <- function(file) {
    x <- rd(d, "sensitivity", "census_null", file)
    x <- x[x$rung == "native" & x$variant %in% c("observed", "null"), ]
    rbind(cbind(scheme = "nominal", cn_family_rows(x, "box")),
          cbind(scheme = "census", cn_family_rows(x, "census")))[c("scheme", "variant", "site",
                                                                    "plot", "detector", CN_COUNTS)]
  }
  c4 <- census("census_null_cells.csv")
  geo <- read.csv(file.path(d, "sensitivity", "census_null", "census_null_geometry.csv"),
                  stringsAsFactors = FALSE)
  outside <- paste(geo$site, geo$plot)[geo$n_ref_outside_box > 0]
  sets <- list(nominal = n4, nominal_2m = n2, censused = c4,
               censused_2m = census("census_null_tol2_cells.csv"),
               censused_strict = census("census_null_nearest_strict_cells.csv"),
               censused_inside_box = c4[!paste(c4$site, c4$plot) %in% outside, ])
  say("Sets: %s plots; %d plots hold a censused reference outside the nominal core",
      paste(sprintf("%s %d", names(sets), vapply(sets, function(x)
        length(unique(paste(x$site, x$plot))), 1L)), collapse = ", "), length(outside))
  W106 <- weights(n4); W57 <- weights(c4)
  P <- lapply(names(sets), function(nm) ls_pool(sets[[nm]], weights(sets[[nm]]), LS_SCOPES,
    changes = if (startsWith(nm, "censused")) list(c("nominal", "census")) else list()))
  names(P) <- names(sets)
  P$nominal_vs_unsmoothed <- ls_pool(n4, W106, LS_SCOPES, base = "chm_vwf_unsmoothed")
  P$nominal_vs_unsmoothed$scores <- NULL
  lead_of <- function(nm) P[[nm]]$leads

  # Parity with the paper's pooled tables.
  pub_nominal <- function(dir, file) {
    x <- rd(dir, "sensitivity", file)
    x <- x[x$stratum == "all" & x$metric == "F1" & x$scope %in% names(LS_SCOPES) &
             x$detector %in% LS_ARMS, ]
    x$scheme <- x$rung; x$form <- unname(LS_KIND[x$kind])
    x
  }
  k4 <- c("scope", "scheme", "detector", "form")
  parity("Nominal 4 m leads, every density (null_leads.csv, both job directories)",
         lead_of("nominal"), rbind(pub_nominal(d, "null_leads.csv"),
                                   pub_nominal(paste0(d, "_ql2"), "null_leads.csv")), k4)
  p2 <- pub_nominal(d, "null_tol2_leads.csv")
  parity("Nominal 2 m leads, native (null_tol2_leads.csv)", lead_of("nominal_2m"),
         p2[p2$scheme == "native", ], k4)
  dl <- rbind(rd(d, "sensitivity", "null_delta.csv"), rd(paste0(d, "_ql2"), "sensitivity", "null_delta.csv"))
  dl <- dl[dl$stratum == "all" & dl$metric == "F1_scaled" & dl$scope %in% names(LS_SCOPES) &
             dl$detector %in% LS_ARMS, ]
  dl$scheme <- dl$rung
  sc <- P$nominal$scores; sc <- sc[sc$detector != "chm_vwf_unsmoothed", ]
  parity("Nominal 4 m corrected F1, every density (null_delta.csv)",
         setNames(sc[c("scope", "scheme", "detector", "corrected", "corrected_lower", "corrected_upper")],
                  c("scope", "scheme", "detector", "estimate", "lower", "upper")),
         dl[c("scope", "scheme", "detector", "estimate", "lower", "upper")], c("scope", "scheme", "detector"))
  bs <- rd(d, "sensitivity", "baseline_smoothing_corrected_leads.csv")
  bs <- bs[bs$radius_m == 4 & bs$metric == "F1", ]
  bs$scheme <- bs$rung; bs$form <- bs$kind; bs$detector <- sub("\\|.*", "", bs$to)
  parity("Leads over the smoothed baseline (baseline_smoothing_corrected_leads.csv)",
         lead_of("nominal"), bs[bs$contrast == "lead over smoothed", ], k4)
  parity("Leads over the unsmoothed baseline (baseline_smoothing_corrected_leads.csv)",
         lead_of("nominal_vs_unsmoothed"), bs[bs$contrast == "lead over unsmoothed", ], k4)
  pub_census <- function(file, plot_set = "all") {
    x <- rd(d, "sensitivity", "census_null", file)
    x <- x[x$plot_set == plot_set & x$rung == "native" & x$metric == "F1" &
             x$scope %in% names(LS_SCOPES), ]
    x$scheme <- ifelse(x$family == "box", "nominal", "census")
    if ("kind" %in% names(x)) x$form <- unname(LS_KIND[x$kind])
    x
  }
  for (z in list(c("censused", "census_null", "all"), c("censused_2m", "census_null_tol2", "all"),
                 c("censused_strict", "census_null_nearest_strict", "all"),
                 c("censused_inside_box", "census_null", "inside_box"))) {
    parity(sprintf("%s leads (%s_leads.csv, %s)", z[1], z[2], z[3]), lead_of(z[1]),
           pub_census(paste0(z[2], "_leads.csv"), z[3]), k4)
    pp <- pub_census(paste0(z[2], "_pooled.csv"), z[3]); pp <- pp[pp$variant == "corrected", ]
    parity(sprintf("%s corrected F1 (%s_pooled.csv, %s)", z[1], z[2], z[3]),
           setNames(P[[z[1]]]$scores[c("scope", "scheme", "detector", "corrected",
                                       "corrected_lower", "corrected_upper")],
                    c("scope", "scheme", "detector", "estimate", "lower", "upper")),
           pp, c("scope", "scheme", "detector"))
  }

  ## ---- d. the chance simulation and a detector of fixed skill ------------------------------
  simdir <- file.path(d, "sensitivity", "chance_simulation")
  sim <- ls_simulation(read.csv(file.path(simdir, "chance_simulation_structure_detectors.csv"),
                                stringsAsFactors = FALSE))
  sl <- read.csv(file.path(simdir, "chance_simulation_structure_leads.csv"), stringsAsFactors = FALSE)
  sl$detector <- sub("^d_split_crowns_", "split_", sl$comparison)
  sm <- merge(sim$leads, sl, by = c("pattern", "D", "p", "ref", "tol", "detector"))
  sdiff <- max(abs(c(sm$observed - sm$obs_F1_lead, sm$corrected - sm$corr_F1_lead,
                     sm$oracle - sm$oracle_F1_lead)))
  n_sl <- sum(sl$detector %in% sim$leads$detector)
  check(nrow(sm) == n_sl && n_sl == 300L && sdiff < 1e-9,
        "Simulated observed, corrected and oracle leads (chance_simulation_structure_leads.csv): %d of %d rows matched, largest difference %.2g: %s",
        nrow(sm), n_sl, sdiff, if (nrow(sm) == n_sl && sdiff < 1e-9) "PASS" else "FAIL")
  sim$summary <- sim$summary[sim$summary$detector %in% sl$detector, ]   # the report's comparisons
  fixed <- rbind(ls_fixed_skill(0.3, 0.6, c(0.3, 0.4, 0.5)), ls_fixed_skill(0.45, 0.45, c(0.3, 0.4, 0.5)))

  ## ---- e. tied field records ------------------------------------------------------------------
  pop <- read.csv(file.path(frozen_root(d, NULL), "population_stems.csv"), stringsAsFactors = FALSE)
  pop <- pop[pop$population == "adopted", ]
  tied <- do.call(rbind, lapply(LS_SITES, function(site) {
    ai <- as.data.frame(readRDS(file.path(d, "neon", site, "vst", paste0(tolower(site),
                                                                         "_vst_allyears.rds")))$vst_apparentindividual)
    p <- pop[pop$site == site, ]
    kept <- neon_nearest_measurements(ai, 2021L)
    kept <- kept[match(p$individualID, kept$individualID), ]
    same <- identical(as.numeric(kept$height), as.numeric(p$height)) &&
      identical(as.numeric(kept$stemDiameter), as.numeric(p$stemDiameter))
    if (!same) stop("The reference's record differs from the nearest record at ", site)
    t <- ls_tied_records(ai, p$individualID)
    if (nrow(t)) cbind(site = site, t) else NULL
  }))
  say("Adopted stems: %d; the nearest record of every one gives its reference height and diameter: PASS",
      nrow(pop))
  say("Tied records: %d stems, %d spanning census events, %d differing in height, %d in diameter, %d with an alternative that changes eligibility",
      nrow(tied), sum(tied$events > 1), sum(tied$height_differs), sum(tied$diameter_differs),
      sum(tied$eligibility_changes))

  ## ---- b. re-scoring the stored native detections ------------------------------------------
  declaration <- jsonlite::read_json(file.path(.ROOT, "docs", "census-support-declaration-nearest.json"),
                                     simplifyVector = TRUE)
  t0 <- Sys.time()
  jobs <- do.call(c, lapply(LS_SITES, function(s) load_site(d, s, declaration)))
  say("Loaded %d plots (%d with an admitted census) in %.0f s", length(jobs),
      sum(vapply(jobs, function(j) !is.null(j$bundle), NA)),
      as.numeric(difftime(Sys.time(), t0, units = "secs")))
  res <- parallel::mclapply(jobs, function(j) tryCatch(score_job(j, tied$individualID),
    error = function(e) paste(j$pid, conditionMessage(e))), mc.cores = CORES, mc.preschedule = FALSE)
  bad <- Filter(Negate(is.list), res)
  if (length(bad)) stop("Scoring failed: ", paste(unlist(bad), collapse = "; "))
  say("Scored in %.0f s", as.numeric(difftime(Sys.time(), t0, units = "secs")))
  cells <- do.call(rbind, lapply(res, `[[`, "cells"))
  membership <- do.call(rbind, lapply(res, `[[`, "membership"))
  dmax <- max(vapply(res, `[[`, 0, "dmax"))
  check(dmax == 0, "Re-scored counts against score_plot / score_neon_support (observed and three shifts, every scored area, plot and detector): largest difference %g: %s",
        dmax, if (dmax == 0) "PASS" else "FAIL")
  key <- c("variant", "site", "plot", "detector")
  cmp <- function(label, mine, pub) {
    m <- merge(mine, pub, by = key, suffixes = c("", ".pub"))
    diff <- max(abs(as.matrix(m[CN_COUNTS]) - as.matrix(m[paste0(CN_COUNTS, ".pub")])))
    ok <- nrow(m) == nrow(pub) && nrow(m) == nrow(mine) && diff < 1e-9
    check(ok, "%s: %d of %d cells matched, largest count difference %.2g: %s",
          label, nrow(m), nrow(pub), diff, if (ok) "PASS" else "FAIL")
  }
  cmp("Re-scored nominal cells, native (null_cells.csv)", cells[cells$scheme == "nominal", ],
      n4[n4$scheme == "native" & n4$detector %in% LS_ARMS, ])
  admitted <- paste(cells$site, cells$plot) %in% paste(c4$site, c4$plot)
  for (s in c("nominal", "census"))
    cmp(sprintf("Re-scored %s cells, 57 plots (census_null_cells.csv)", s),
        cells[cells$scheme == s & admitted & cells$detector %in% CN_ARMS, ], c4[c4$scheme == s, ])

  rename <- function(x, from, to) { x <- x[x$scheme == from, ]; x$scheme <- to; x }
  rs_nominal <- rbind(rename(cells, "nominal", "published"), rename(cells, "nominal_inside", "inside"),
                      ls_margin_in_both(rename(cells, "nominal", "margin")))
  rc <- cells[admitted & cells$detector %in% CN_ARMS, ]
  rs_census <- rbind(rename(rc, "nominal", "S0"), rename(rc, "interior_nominal", "S1"),
                     rename(rc, "census", "published"), rename(rc, "census_inside", "inside"),
                     ls_margin_in_both(rename(rc, "census", "margin")))
  P$rescored_nominal <- ls_pool(rs_nominal, W106, LS_SCOPES,
                                changes = list(c("published", "inside"), c("published", "margin")))
  P$rescored_censused <- ls_pool(rs_census, W57, LS_SCOPES, changes = list(
    c("S0", "S1"), c("S1", "published"), c("S0", "published"),
    c("published", "inside"), c("published", "margin")))
  ties <- rbind(rename(cells[cells$variant == "observed", ], "nominal", "published"),
                cells[cells$scheme == "ties_ignored", ])
  P$ties <- ls_pool(ties, W106, LS_SCOPES, changes = list(c("published", "ties_ignored")))

  ## ---- outputs --------------------------------------------------------------------------------
  bind <- function(part) do.call(rbind, lapply(names(P), function(nm)
    if (!is.null(P[[nm]][[part]])) cbind(set = nm, P[[nm]][[part]])))
  scores <- bind("scores")
  pub <- scores[scores$set %in% c("nominal", "censused") & scores$scheme %in% c("native", "census") &
                  scores$detector != "chm_vwf_unsmoothed", ]
  margin <- data.frame(pub[c("set", "scope", "detector", "n_ref", "TP", "tp_core")],
                       margin_matches = pub$TP - pub$tp_core,
                       margin_recall_points = 100 * (pub$TP - pub$tp_core) / pub$n_ref,
                       share_of_recall = (pub$TP - pub$tp_core) / pub$TP)
  write.csv(scores, file.path(OUT, "scores.csv"), row.names = FALSE)
  write.csv(bind("leads"), file.path(OUT, "leads.csv"), row.names = FALSE)
  write.csv(bind("changes"), file.path(OUT, "changes.csv"), row.names = FALSE)
  write.csv(margin, file.path(OUT, "margin_recall.csv"), row.names = FALSE)
  write.csv(membership, file.path(OUT, "membership.csv"), row.names = FALSE)
  write.csv(cells, file.path(OUT, "cells.csv"), row.names = FALSE)
  write.csv(tied, file.path(OUT, "tied_stems.csv"), row.names = FALSE)
  write.csv(sim$summary, file.path(OUT, "simulation.csv"), row.names = FALSE)
  write.csv(sim$leads, file.path(OUT, "simulation_leads.csv"), row.names = FALSE)
  write.csv(fixed, file.path(OUT, "fixed_skill.csv"), row.names = FALSE)
  say("Wrote %s", OUT)
}

if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }
