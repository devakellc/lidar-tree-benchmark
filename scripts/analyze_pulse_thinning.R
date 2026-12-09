#!/usr/bin/env Rscript
# Whole-pulse against single-return thinning, plot by plot. Reads the arms run
# on pulse-thinned roots (freeze_clips.R THIN=pulses) and the same arms run on
# the point-thinned roots that hold the same rungs (the canonical root for the
# 8/4/2/1 rungs, the QL2 root for 3.2), on the cells both schemes froze for the
# declared population of the pulse roots' sites. The two roots must declare the
# same plots and reference stems. Per rung the cells every arm scored under
# both schemes are kept; scores pool summed counts, and one set of paired
# plot-level bootstrap draws (plots resampled within site, as in the master
# tables) is shared by both schemes, every arm and every scope, so the
# pulse-minus-return differences, each arm's lead over the baseline under each
# scheme and the change of that lead are paired. NOSMOOTH_* add the baseline
# run without its smoothing as a second baseline. With DENSITY=1 each scored
# clip's first returns, returns and lines of sight (distinct pulses) inside the
# plot core are counted from its normalized clip. With INSTANCES=1 the two
# segmenters' persisted instance clouds give, per scheme, the share of core
# points grouped into an instance (instance_audit.R's counts). The arms' native
# rows (NATIVE=) give the rank stability of each thinned rung under each
# scheme, as the master tables compute it.
#   Rscript scripts/analyze_pulse_thinning.R PULSE=<job dir>:<pulse root>[,...]
#     RETURNS=<job dir>:<root>[,<job dir>:<root>]
#     [NOSMOOTH_PULSE=<job dir>:<pulse root>[,...]]
#     [NOSMOOTH_RETURNS=<job dir>:<root>,...]
#     [ARMS=chm_vwf,multichm,lmfauto,ptrees,ams3d,forestformer3d,treeisonet,segmentanytree]
#     [RUNGS=<the pulse roots' rungs>] [SITES=<the pulse roots' sites>] [POP=adopted]
#     [NATIVE=<job dir>:<root>, default the RETURNS part whose root holds the
#     most rungs]
#     [N_BOOT=1000] [SEED=20261002] [DENSITY=1] [INSTANCES=1] [CORES=8]
#     [OUT=<first pulse job dir>/neon/pulse_thinning]
# Each rung must be held by exactly one root of each scheme.
# Writes status.csv, cells.csv, scores.csv, scheme_contrasts.csv, leads.csv,
# lead_changes.csv, density.csv, density_summary.csv and density_paired.csv
# (DENSITY=1), instances.csv and instances_summary.csv (INSTANCES=1, from the
# segmenters' persisted instance clouds), rank_stability.csv and tables.md
# under OUT.
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("analyze_forestmamba.R"))   # fma_arm_rows and the master-tables helpers
source(.find("core_density_lib.R"))

PT_SCHEMES <- c("returns", "pulses")
PT_BASE <- "chm_vwf"
PT_NOSMOOTH <- "chm_vwf_nosmooth"

# "<job dir>:<root>" -> list(dir, root, rungs).
pt_part <- function(x) {
  p <- strsplit(x, ":", fixed = TRUE)[[1]]
  if (length(p) != 2) stop("Expected <job dir>:<root>, got ", x)
  if (!frozen_sealed(p[2])) stop("No sealed frozen root at ", p[2])
  list(dir = normalizePath(p[1]), root = normalizePath(p[2]),
       rungs = as.character(frozen_root_rungs(p[2])))
}

pt_thinning <- function(root) {
  f <- file.path(root, "freeze_contract.json")
  th <- if (file.exists(f)) jsonlite::read_json(f, simplifyVector = TRUE)$thinning
  if (is.null(th)) "returns" else th
}

# The declared population of `sites` in a root: plots and reference stems.
pt_population <- function(root, sites, pop) {
  p <- read.csv(file.path(root, "population.csv"), stringsAsFactors = FALSE)
  s <- read.csv(file.path(root, "population_stems.csv"), stringsAsFactors = FALSE)
  p <- p[p$site %in% sites & p[[paste0("in_", pop)]], c("site", "plotID", "core_half"), drop = FALSE]
  s <- s[s$site %in% sites & s$population == pop, c("site", "plotID", "individualID"), drop = FALSE]
  list(plots = p[order(p$site, p$plotID), , drop = FALSE],
       stems = s[order(s$site, s$plotID, s$individualID), , drop = FALSE])
}

pt_same_population <- function(a, b) {
  strip <- function(x) { rownames(x) <- NULL; x }
  identical(strip(a$plots), strip(b$plots)) && identical(strip(a$stems), strip(b$stems))
}

# One arm's rows of one part over its keys, labelled arm@scheme, or a status.
pt_rows <- function(part, arm, label, sites, pop, keys, nref) {
  spec <- MT_ARMS[MT_ARMS$arm == arm, , drop = FALSE]
  r <- fma_arm_rows(part$dir, sites, spec, part$root, frozen_root_id(part$root), pop, keys, nref)
  r$status$arm <- label
  if (!is.null(r$rows)) r$rows$detector <- label
  r
}

# Scores of one rung's equal set under shared draws, per scope; the long table,
# the pulse-minus-return contrast of every arm and metric, each arm's lead over
# the baselines under each scheme and the change of that lead.
pt_scores <- function(eq, sites, arms, bases, n_boot = MT_N_BOOT, seed = MT_SEED,
                      regions = MT_REGIONS, metrics = c("recall", "precision", "F1")) {
  long <- list(); sch <- list(); lead <- list(); chg <- list()
  r <- unique(eq$rung)
  if (length(r) != 1) stop("One rung at a time")
  W <- mt_plot_weights(eq$site, eq$plot, n_boot, seed)
  site_of <- sub("::.*", "", rownames(W))
  here <- intersect(sites, unique(eq$site))
  scopes <- c(list("all sites" = here), setNames(as.list(here), here),
              lapply(regions, function(s) intersect(s, here)))
  scopes <- scopes[vapply(scopes, length, integer(1)) > 0]
  scopes <- scopes[!duplicated(lapply(scopes, sort))]
  g <- function(arm, scheme) paste0(arm, "@", scheme, "|", r)
  present <- unique(eq$detector)
  for (sc in names(scopes)) {
    keep <- site_of %in% scopes[[sc]]
    s <- mt_boot_scores(eq[eq$site %in% scopes[[sc]], , drop = FALSE], W[keep, , drop = FALSE],
                        c("detector", "rung"))
    long[[length(long) + 1]] <- cbind(scope = sc, mt_intervals(s, metrics))
    for (a in c(arms, bases)) {
      if (!all(paste0(a, "@", PT_SCHEMES) %in% present)) next
      for (m in metrics) sch[[length(sch) + 1]] <- cbind(scope = sc, rung = r, arm = a,
        mt_contrast(s, g(a, "returns"), g(a, "pulses"), m))
    }
    for (b in bases) for (a in setdiff(arms, b)) {
      if (!all(c(paste0(a, "@", PT_SCHEMES), paste0(b, "@", PT_SCHEMES)) %in% present)) next
      d <- list()
      for (sch_ in PT_SCHEMES) {
        ct <- mt_contrast(s, g(b, sch_), g(a, sch_), "F1")
        lead[[length(lead) + 1]] <- cbind(scope = sc, rung = r, arm = a, base = b,
                                          scheme = sch_, ct)
        i <- match(c(g(b, sch_), g(a, sch_)), s$groups)
        d[[sch_]] <- list(est = s$estimate$F1[i[2]] - s$estimate$F1[i[1]],
                          draws = s$draws$F1[, i[2]] - s$draws$F1[, i[1]])
      }
      chg[[length(chg) + 1]] <- cbind(
        data.frame(scope = sc, rung = r, arm = a, base = b, metric = "F1",
                   estimate = d$pulses$est - d$returns$est, stringsAsFactors = FALSE),
        mt_interval(d$pulses$draws - d$returns$draws))
    }
  }
  list(long = do.call(rbind, long), schemes = do.call(rbind, sch),
       leads = do.call(rbind, lead), changes = do.call(rbind, chg))
}

# Core counts of one normalized clip, with its lines of sight: the distinct
# pulses (equal GPS time) that left a return inside the core after the
# provider's height filter.
pt_density_cell <- function(file, cx, cy, core_half, buffer) {
  las <- lidR::readLAS(file, select = "xyztr")
  cnt <- cd_counts_las(las, cx, cy, core_half, buffer)
  las <- lidR::retrieve_pulses(las)
  d <- las@data
  core <- d$Z >= CD_Z_MIN & d$Z < CD_Z_MAX & abs(d$X - cx) <= core_half & abs(d$Y - cy) <= core_half
  first <- d$ReturnNumber == 1L
  multi <- tabulate(d$pulseID[first], nbins = max(d$pulseID))
  cnt$n_los_core <- length(unique(d$pulseID[core]))
  cnt$core_los <- cnt$n_los_core / (2 * core_half)^2
  cnt$merged_share <- sum(multi > 1L) / max(1L, sum(multi > 0L))
  cnt
}

pt_density <- function(cells, parts, cores = 1L) {
  todo <- unique(cells[, c("site", "plot", "rung", "scheme")])
  geo <- function(i) {
    part <- parts[[todo$scheme[i]]][[todo$rung[i]]]
    cm <- frozen_clip_manifest(part$root)
    row <- cm[cm$site == todo$site[i] & cm$plot == todo$plot[i] & cm$rung == todo$rung[i], ]
    fp <- frozen_files(frozen_dir(part$root, todo$site[i], todo$plot[i], todo$rung[i]))
    cbind(todo[i, ], pt_density_cell(fp$normalized, row$cx, row$cy, row$core_half, row$buffer),
          manifest_frdens = row$frdens, manifest_pdens = row$pdens)
  }
  res <- parallel::mclapply(seq_len(nrow(todo)), geo, mc.cores = cores)
  bad <- !vapply(res, is.data.frame, logical(1))
  if (any(bad)) stop("Density failed for ", sum(bad), " clips: ",
                     paste(format(res[[which(bad)[1]]]), collapse = " "))
  out <- do.call(rbind, res)
  rownames(out) <- NULL
  out
}

pt_density_summary <- function(den) {
  q <- function(v, p) unname(stats::quantile(v, p, names = FALSE))
  do.call(rbind, lapply(split(den, paste(den$rung, den$scheme)), function(x) data.frame(
    rung = x$rung[1], scheme = x$scheme[1], cells = nrow(x),
    clip_frdens = median(x$clip_frdens), clip_pdens = median(x$clip_pdens),
    core_frdens = median(x$core_frdens), core_frdens_q25 = q(x$core_frdens, 0.25),
    core_frdens_q75 = q(x$core_frdens, 0.75), core_pdens = median(x$core_pdens),
    core_los = median(x$core_los), los_per_first = median(x$core_los / x$core_frdens),
    returns_per_los = median(x$core_pdens / x$core_los),
    max_merged_share = max(x$merged_share), stringsAsFactors = FALSE)))
}

# Instance assignment of one persisted segmenter cloud inside the plot core, as
# instance_audit.R counts it: the points the model labels as tree
# (SegmentAnyTree's semantic head), the points grouped into an instance, and
# the instances with their sizes.
PT_INSTANCE_ARMS <- c("segmentanytree", "forestformer3d")
pt_instance_cell <- function(file, arm, cx, cy, core_half) {
  las <- tryCatch(lidR::readLAS(file), error = function(e) NULL)
  if (is.null(las) || lidR::is.empty(las)) return(NULL)
  p <- as.data.frame(las@data)
  p <- p[abs(p$X - cx) <= core_half & abs(p$Y - cy) <= core_half, , drop = FALSE]
  if (arm == "segmentanytree") { tree <- p$PredSemantic == 1; inst <- p$PredInstance } else {
    tree <- rep(NA, nrow(p)); inst <- p$PointSourceID }
  sz <- table(inst[inst > 0])
  data.frame(n_core_points = nrow(p), n_tree = sum(tree), n_assigned = sum(inst > 0),
             n_tree_assigned = sum(tree & inst > 0), n_instances = length(sz), pts_sum = sum(sz))
}

pt_instances <- function(cells, parts, arms, cores = 1L) {
  todo <- merge(unique(cells[, c("site", "plot", "rung", "scheme")]),
                data.frame(arm = arms, stringsAsFactors = FALSE))
  one <- function(i) {
    part <- parts[[todo$scheme[i]]][[todo$rung[i]]]
    cm <- frozen_clip_manifest(part$root)
    row <- cm[cm$site == todo$site[i] & cm$plot == todo$plot[i] & cm$rung == todo$rung[i], ]
    f <- file.path(part$dir, "neon", todo$site[i], paste0(todo$arm[i], "_instances"),
                   sprintf("%s_%s.laz", todo$plot[i], todo$rung[i]))
    x <- if (file.exists(f)) pt_instance_cell(f, todo$arm[i], row$cx, row$cy, row$core_half)
    if (is.null(x)) return(NULL)
    cbind(todo[i, ], x)
  }
  res <- parallel::mclapply(seq_len(nrow(todo)), one, mc.cores = cores)
  if (any(vapply(res, inherits, logical(1), "try-error"))) stop("Instance audit failed")
  out <- do.call(rbind, res)
  if (is.null(out)) return(NULL)
  rownames(out) <- NULL
  attr(out, "missing") <- nrow(todo) - nrow(out)
  out
}

# Pooled over cells, per arm, rung and scheme, on the cells both schemes hold.
pt_instance_summary <- function(inst) {
  key <- paste(inst$site, inst$plot, inst$rung, inst$arm)
  both <- key %in% intersect(key[inst$scheme == "pulses"], key[inst$scheme == "returns"])
  inst <- inst[both, , drop = FALSE]
  out <- do.call(rbind, lapply(split(inst, paste(inst$arm, inst$rung, inst$scheme)), function(x)
    data.frame(arm = x$arm[1], rung = x$rung[1], scheme = x$scheme[1], cells = nrow(x),
               tree_share = sum(x$n_tree) / sum(x$n_core_points),
               assigned_share = sum(x$n_assigned) / sum(x$n_core_points),
               assigned_of_tree = sum(x$n_tree_assigned) / sum(x$n_tree),
               instances = sum(x$n_instances), mean_points = sum(x$pts_sum) / sum(x$n_instances),
               stringsAsFactors = FALSE)))
  out <- out[order(match(out$arm, PT_INSTANCE_ARMS), -as.numeric(out$rung), out$scheme), ]
  rownames(out) <- NULL
  out
}

# Each plot's pulse-thinned clip against its point-thinned clip: the ratios of
# the core and clip densities and of the core's lines of sight, summarised per
# rung and scope (all sites, then each site).
pt_density_paired <- function(den) {
  k <- c("site", "plot", "rung")
  v <- c("clip_frdens", "core_frdens", "core_pdens", "core_los")
  m <- merge(den[den$scheme == "pulses", c(k, v)], den[den$scheme == "returns", c(k, v)],
             by = k, suffixes = c(".p", ".r"))
  if (!nrow(m)) return(NULL)
  rows <- function(x, scope) do.call(rbind, lapply(v, function(col) {
    q <- x[[paste0(col, ".p")]] / x[[paste0(col, ".r")]]
    data.frame(scope = scope, rung = x$rung[1], quantity = col, plots = nrow(x),
               median = median(q), q25 = unname(stats::quantile(q, 0.25)),
               q75 = unname(stats::quantile(q, 0.75)), min = min(q), max = max(q),
               stringsAsFactors = FALSE)
  }))
  out <- do.call(rbind, lapply(split(m, m$rung), function(x)
    rbind(rows(x, "all sites"), do.call(rbind, lapply(split(x, x$site), function(y)
      rows(y, y$site[1]))))))
  rownames(out) <- NULL
  out
}

pt_tables <- function(sc, den_sum, arms, bases, rungs, scope_label, den_pair = NULL,
                      inst_sum = NULL, rank = NULL) {
  f3 <- function(v) ifelse(is.na(v), "NA", sprintf("%.3f", v))
  sg <- function(v) ifelse(is.na(v), "NA", sprintf("%+.3f", v))
  ci <- function(x) if (!nrow(x)) "NA" else sprintf("%s [%s, %s]", sg(x$estimate), sg(x$lower), sg(x$upper))
  md <- character()
  if (!is.null(den_sum)) {
    md <- c(md, "### Density of the scored clips, median per cell", "",
            "| Rung | Thinning | Cells | Clip first returns/m² | Core first returns/m² [IQR] | Core returns/m² | Core lines of sight/m² | Lines of sight per first return | Returns per line of sight |",
            "| --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |")
    for (i in seq_len(nrow(den_sum))) md <- c(md, with(den_sum[i, ], sprintf(
      "| %s | %s | %d | %.2f | %.2f [%.2f, %.2f] | %.2f | %.2f | %.2f | %.2f |", rung, scheme,
      cells, clip_frdens, core_frdens, core_frdens_q25, core_frdens_q75, core_pdens, core_los,
      los_per_first, returns_per_los)))
    md <- c(md, "")
  }
  if (!is.null(den_pair)) {
    lab <- c(clip_frdens = "Clip first returns", core_frdens = "Core first returns",
             core_pdens = "Core returns", core_los = "Core lines of sight")
    md <- c(md, "### Pulse-thinned over point-thinned clip, plot by plot: median ratio [range]", "",
            paste0("| Rung | Scope | Plots | ", paste(lab, collapse = " | "), " |"),
            paste0("| --- | --- | ---: |", strrep(" --- |", length(lab))))
    for (k in unique(paste(den_pair$rung, den_pair$scope))) {
      x <- den_pair[paste(den_pair$rung, den_pair$scope) == k, , drop = FALSE]
      md <- c(md, sprintf("| %s | %s | %d | %s |", x$rung[1], x$scope[1], x$plots[1],
        paste(vapply(names(lab), function(q) with(x[x$quantity == q, ],
          sprintf("%.2f [%.2f, %.2f]", median, min, max)), character(1)), collapse = " | ")))
    }
    md <- c(md, "")
  }
  if (!is.null(inst_sum)) {
    na3 <- function(v) ifelse(is.na(v), "—", sprintf("%.2f", v))
    md <- c(md, "### Instance assignment inside the plot cores", "",
            "| Arm | Rung | Thinning | Cells | Tree share | Assigned share | Assigned share of tree points | Core instances | Mean points per instance |",
            "| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |")
    for (i in seq_len(nrow(inst_sum))) md <- c(md, with(inst_sum[i, ], sprintf(
      "| %s | %s | %s | %d | %s | %s | %s | %d | %.0f |", arm, rung, scheme, cells,
      na3(tree_share), na3(assigned_share), na3(assigned_of_tree), instances, mean_points)))
    md <- c(md, "")
  }
  if (!is.null(rank)) {
    md <- c(md, sprintf("### Rank stability: Spearman correlation of the %d arms' F1 with their native-density F1",
                        rank$arms[1]), "", "| Rung | Returns | Pulses |", "| --- | --- | --- |")
    cell <- function(r, sch_) { x <- rank[rank$rung == r & rank$scheme == sch_, , drop = FALSE]
      if (!nrow(x)) "NA" else sprintf("%.2f [%.2f, %.2f]", x$estimate, x$lower, x$upper) }
    for (r in rungs) md <- c(md, sprintf("| %s | %s | %s |", r, cell(r, "returns"), cell(r, "pulses")))
    md <- c(md, "")
  }
  L <- sc$long; S <- sc$schemes
  for (r in rungs) {
    md <- c(md, sprintf("### Rung %s, %s: scores under each thinning", r, scope_label), "",
            "| Arm | Detections per stem, returns | pulses | Recall, returns | pulses | Precision, returns | pulses | F1, returns | F1, pulses | F1, pulses minus returns | Recall, pulses minus returns | Precision, pulses minus returns |",
            "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- | --- |")
    for (a in c(bases, arms)) {
      v <- function(sch_, m) { x <- L[L$scope == "all sites" & L$rung == r & L$metric == m &
                                       L$detector == paste0(a, "@", sch_), , drop = FALSE]
                               if (nrow(x)) x else NULL }
      if (is.null(v("returns", "F1")) || is.null(v("pulses", "F1"))) next
      dps <- function(sch_) { x <- v(sch_, "F1"); x$n_det / x$n_ref }
      ct <- function(m) ci(S[S$scope == "all sites" & S$rung == r & S$arm == a & S$metric == m, ])
      md <- c(md, sprintf("| %s | %.2f | %.2f | %s | %s | %s | %s | %s | %s | %s | %s | %s |", a,
        dps("returns"), dps("pulses"), f3(v("returns", "recall")$estimate),
        f3(v("pulses", "recall")$estimate), f3(v("returns", "precision")$estimate),
        f3(v("pulses", "precision")$estimate), f3(v("returns", "F1")$estimate),
        f3(v("pulses", "F1")$estimate), ct("F1"), ct("recall"), ct("precision")))
    }
    md <- c(md, "")
    for (b in bases) {
      ld <- sc$leads[sc$leads$scope == "all sites" & sc$leads$rung == r & sc$leads$base == b, ]
      if (!nrow(ld)) next
      md <- c(md, sprintf("### Rung %s, %s: F1 lead over %s", r, scope_label, b), "",
              "| Arm | Lead, returns | Lead, pulses | Change of the lead |", "| --- | --- | --- | --- |")
      for (a in unique(ld$arm)) {
        ch <- sc$changes[sc$changes$scope == "all sites" & sc$changes$rung == r &
                           sc$changes$base == b & sc$changes$arm == a, ]
        md <- c(md, sprintf("| %s | %s | %s | %s |", a, ci(ld[ld$arm == a & ld$scheme == "returns", ]),
                            ci(ld[ld$arm == a & ld$scheme == "pulses", ]), ci(ch)))
      }
      md <- c(md, "")
    }
    md <- c(md, sprintf("### Rung %s: F1, pulses minus returns, by scope", r), "",
            paste0("| Arm | ", paste(unique(S$scope), collapse = " | "), " |"),
            paste0("| --- |", strrep(" --- |", length(unique(S$scope)))))
    for (a in c(bases, arms)) {
      x <- S[S$rung == r & S$arm == a & S$metric == "F1", , drop = FALSE]
      if (!nrow(x)) next
      md <- c(md, paste0("| ", a, " | ", paste(vapply(unique(S$scope), function(s_)
        ci(x[x$scope == s_, , drop = FALSE]), character(1)), collapse = " | "), " |"))
    }
    md <- c(md, "")
  }
  md
}

pt_main <- function() {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  split_arg <- function(x, default) strsplit(if (is.null(x)) default else x, ",")[[1]]
  if (is.null(A[["PULSE"]]) || is.null(A[["RETURNS"]])) stop("PULSE= and RETURNS= are required")
  pulses <- lapply(split_arg(A[["PULSE"]], ""), pt_part)
  for (p in pulses) if (pt_thinning(p$root) != "pulses")
    stop("PULSE root is not pulse-thinned: ", p$root)
  returns <- lapply(split_arg(A[["RETURNS"]], ""), pt_part)
  if (any(vapply(returns, function(p) pt_thinning(p$root), "") != "returns"))
    stop("RETURNS roots must be point-thinned")
  root_sites <- lapply(pulses, function(p)
    jsonlite::read_json(file.path(p$root, "freeze_contract.json"), simplifyVector = TRUE)$sites)
  SITES <- split_arg(A[["SITES"]], paste(Reduce(intersect, root_sites), collapse = ","))
  held <- unlist(lapply(pulses, `[[`, "rungs"))
  RUNGS <- split_arg(A[["RUNGS"]], paste(held[order(-as.numeric(held))], collapse = ","))
  if (length(setdiff(RUNGS, held))) stop("RUNGS must be rungs of the pulse roots")
  ARMS  <- split_arg(A[["ARMS"]], paste(MT_ARMS$arm[MT_ARMS$rungs == "native,8,4,2,1"],
                                        collapse = ","))
  if (!all(ARMS %in% MT_ARMS$arm)) stop("Unknown arm in ", paste(ARMS, collapse = ","))
  POP   <- if (is.null(A[["POP"]])) "adopted" else A[["POP"]]
  N_BOOT <- as.integer(if (is.null(A[["N_BOOT"]])) MT_N_BOOT else A[["N_BOOT"]])
  SEED  <- as.integer(if (is.null(A[["SEED"]])) MT_SEED else A[["SEED"]])
  CORES <- as.integer(if (is.null(A[["CORES"]])) 8 else A[["CORES"]])
  DENSITY <- is.null(A[["DENSITY"]]) || A[["DENSITY"]] != "0"
  INSTANCES <- is.null(A[["INSTANCES"]]) || A[["INSTANCES"]] != "0"
  OUT   <- if (is.null(A[["OUT"]])) file.path(pulses[[1]]$dir, "neon", "pulse_thinning") else
    A[["OUT"]]
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

  # Each rung's part under a scheme: the one root of that scheme that holds it.
  part_for <- function(parts, r, what) {
    hit <- Filter(function(p) r %in% p$rungs, parts)
    if (length(hit) != 1) stop("Rung ", r, " must be held by exactly one ", what, " root")
    hit[[1]]
  }
  popn <- pt_population(pulses[[1]]$root, SITES, POP)
  for (p in c(pulses[-1], returns)) if (!pt_same_population(popn, pt_population(p$root, SITES, POP)))
    stop(pulses[[1]]$root, " and ", p$root, " declare different plots or stems")
  nref <- table(paste(popn$stems$site, popn$stems$plotID, sep = "::"))
  inpop <- paste(popn$plots$site, popn$plots$plotID)
  ok_keys <- function(root, r) {
    cm <- frozen_clip_manifest(root)
    cm <- cm[cm$status == "ok" & cm$rung == r & paste(cm$site, cm$plot) %in% inpop, ]
    paste(cm$site, cm$plot, cm$rung, sep = "::")
  }
  parts_arg <- function(key) if (is.null(A[[key]])) list() else lapply(split_arg(A[[key]], ""), pt_part)
  nos_pulse <- parts_arg("NOSMOOTH_PULSE"); nos_ret <- parts_arg("NOSMOOTH_RETURNS")
  for (p in nos_pulse) if (pt_thinning(p$root) != "pulses")
    stop("NOSMOOTH_PULSE root is not pulse-thinned: ", p$root)
  for (p in nos_ret) if (pt_thinning(p$root) != "returns")
    stop("NOSMOOTH_RETURNS root is not point-thinned: ", p$root)
  for (p in c(nos_pulse, nos_ret)) if (!pt_same_population(popn, pt_population(p$root, SITES, POP)))
    stop(pulses[[1]]$root, " and ", p$root, " declare different plots or stems")
  BASES <- c(PT_BASE, if (length(nos_pulse) && length(nos_ret)) PT_NOSMOOTH)
  # The arms' native rows, for the rank stability, are resolved and checked
  # before anything is written. By default they come from the RETURNS part whose
  # root holds the most thinned rungs (the canonical root), whatever the order
  # of the parts.
  nat <- if (is.null(A[["NATIVE"]]))
    returns[[which.max(vapply(returns, function(p) length(p$rungs), integer(1)))]] else
      pt_part(A[["NATIVE"]])
  if (!pt_same_population(popn, pt_population(nat$root, SITES, POP)))
    stop(pulses[[1]]$root, " and ", nat$root, " declare different plots or stems")
  nrows <- lapply(ARMS, function(a) pt_rows(nat, a, a, SITES, POP, ok_keys(nat$root, "native"), nref))
  if (!all(vapply(nrows, function(x) x$status$status == "included", logical(1))))
    stop("native rows of ", nat$dir, " are incomplete; set NATIVE= to the job directory ",
         "of the arms' native runs")

  status <- list(); rows <- list(); parts <- list(returns = list(), pulses = list())
  for (r in RUNGS) {
    pp <- part_for(pulses, r, "PULSE"); rp <- part_for(returns, r, "RETURNS")
    kp <- ok_keys(pp$root, r); kr <- ok_keys(rp$root, r)
    keys <- intersect(kp, kr)
    if (length(setdiff(union(kp, kr), keys)))
      cat(sprintf("rung %s: %d cells frozen under one scheme only: %s\n", r,
                  length(setdiff(union(kp, kr), keys)),
                  paste(head(setdiff(union(kp, kr), keys)), collapse = ", ")))
    parts$returns[[r]] <- rp; parts$pulses[[r]] <- pp
    got <- list()
    for (a in ARMS) got <- c(got, list(
      pt_rows(rp, a, paste0(a, "@returns"), SITES, POP, keys, nref),
      pt_rows(pp, a, paste0(a, "@pulses"), SITES, POP, keys, nref)))
    if (PT_NOSMOOTH %in% BASES) {
      nr <- part_for(nos_ret, r, "NOSMOOTH_RETURNS"); np <- part_for(nos_pulse, r, "NOSMOOTH_PULSE")
      # The unsmoothed baseline of each scheme runs on that scheme's root of the rung.
      if (!identical(nr$root, rp$root) || !identical(np$root, pp$root))
        stop("Rung ", r, ": a NOSMOOTH root is not the root of its scheme (", nr$root, ", ", np$root, ")")
      got <- c(got, list(
        pt_rows(nr, PT_BASE, paste0(PT_NOSMOOTH, "@returns"), SITES, POP, keys, nref),
        pt_rows(np, PT_BASE, paste0(PT_NOSMOOTH, "@pulses"), SITES, POP, keys, nref)))
    }
    for (x in got) {
      status[[length(status) + 1]] <- cbind(rung = r, x$status)
      rows[[length(rows) + 1]] <- x$rows
    }
  }
  status <- do.call(rbind, status)
  write.csv(status, file.path(OUT, "status.csv"), row.names = FALSE)
  print(status, row.names = FALSE)
  if (any(status$status != "included"))
    stop("Every arm must cover the declared cells under both schemes; see status.csv")
  rows <- do.call(rbind, rows)
  labels <- unique(rows$detector)
  eq <- mt_equal_support(rows, labels)
  if (length(attr(eq, "dropped")))
    stop("Arms disagree on support: ", paste(head(attr(eq, "dropped")), collapse = ", "))
  eq$arm <- sub("@.*", "", eq$detector); eq$scheme <- sub(".*@", "", eq$detector)
  write.csv(eq, file.path(OUT, "cells.csv"), row.names = FALSE)

  res <- lapply(RUNGS, function(r) pt_scores(eq[eq$rung == r, setdiff(names(eq), c("arm", "scheme"))],
                                             SITES, setdiff(ARMS, PT_BASE), BASES, N_BOOT, SEED))
  sc <- lapply(c(long = "long", schemes = "schemes", leads = "leads", changes = "changes"),
               function(k) do.call(rbind, lapply(res, `[[`, k)))
  sc$long$arm <- sub("@.*", "", sc$long$detector); sc$long$scheme <- sub(".*@", "", sc$long$detector)
  write.csv(sc$long, file.path(OUT, "scores.csv"), row.names = FALSE)
  write.csv(sc$schemes, file.path(OUT, "scheme_contrasts.csv"), row.names = FALSE)
  write.csv(sc$leads, file.path(OUT, "leads.csv"), row.names = FALSE)
  write.csv(sc$changes, file.path(OUT, "lead_changes.csv"), row.names = FALSE)
  # Rank stability under each scheme: Spearman correlation of the arms' F1 at
  # native density with their F1 at each thinned rung, on the same plots.
  nat_rows <- do.call(rbind, lapply(nrows, `[[`, "rows"))
  rk <- do.call(rbind, lapply(RUNGS, function(r) do.call(rbind, lapply(PT_SCHEMES, function(sch_) {
    x <- eq[eq$rung == r & eq$scheme == sch_ & eq$arm %in% ARMS, names(nat_rows), drop = FALSE]
    x$detector <- sub("@.*", "", x$detector)
    rs <- mt_rank_stability(rbind(nat_rows, x), "native", r, N_BOOT, SEED)
    if (is.null(rs)) NULL else cbind(rung = r, scheme = sch_, rs)
  }))))
  if (!is.null(rk)) write.csv(rk, file.path(OUT, "rank_stability.csv"), row.names = FALSE)
  den_sum <- NULL; den_pair <- NULL
  if (DENSITY) {
    cells <- unique(eq[, c("site", "plot", "rung", "scheme")])
    den <- pt_density(cells, parts, CORES)
    den_sum <- pt_density_summary(den)
    write.csv(den, file.path(OUT, "density.csv"), row.names = FALSE)
    write.csv(den_sum, file.path(OUT, "density_summary.csv"), row.names = FALSE)
    den_pair <- pt_density_paired(den)
    write.csv(den_pair, file.path(OUT, "density_paired.csv"), row.names = FALSE)
  }
  inst_sum <- NULL
  inst_arms <- intersect(PT_INSTANCE_ARMS, ARMS)
  if (INSTANCES && length(inst_arms)) {
    inst <- pt_instances(unique(eq[, c("site", "plot", "rung", "scheme")]), parts, inst_arms, CORES)
    if (!is.null(inst)) {
      if (attr(inst, "missing") > 0)
        cat(sprintf("instance audit: %d clouds missing or empty\n", attr(inst, "missing")))
      inst_sum <- pt_instance_summary(inst)
      write.csv(inst, file.path(OUT, "instances.csv"), row.names = FALSE)
      write.csv(inst_sum, file.path(OUT, "instances_summary.csv"), row.names = FALSE)
    }
  }
  scope_label <- sprintf("%s pooled", paste(SITES, collapse = ", "))
  writeLines(c(sprintf("Population %s at %s, %d plots; rungs %s; pulse root %s; %d draws, seed %d.",
                       POP, paste(SITES, collapse = ", "), length(unique(paste(eq$site, eq$plot))),
                       paste(RUNGS, collapse = ", "),
                       paste(vapply(pulses, function(p) substr(frozen_root_id(p$root), 1, 12), ""),
                             collapse = ", "), N_BOOT, SEED), "",
               pt_tables(sc, den_sum, setdiff(ARMS, PT_BASE), BASES, RUNGS, scope_label,
                         den_pair, inst_sum, rk)),
             file.path(OUT, "tables.md"))
  cat(sprintf("pulse thinning -> %s\n", OUT))
}

if (sys.nframe() == 0L) pt_main()
