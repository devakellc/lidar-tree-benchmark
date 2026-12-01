#!/usr/bin/env Rscript
# Run-to-run variation of the learned arms. Compares a second inference run of
# repeated arms (ForestFormer3D and TreeisoNet by default: same image,
# checkpoints, settings, sealed root and population, run into REPEATS=) with
# the first (BASE=, the paper's re-run job directory) on the rungs the repeat
# covers. For each repeated arm it writes the pooled scores of both runs and
# the share of cells whose counts repeat (repeats.csv); its arm-minus-arm F1
# contrasts in every scope with the first run replaced by the repeat, the other
# arms and the plot resamples fixed, and its change from native density in both
# runs (repeat_contrasts.csv); and, with the density routing's cell table, the
# GPU pick of the QL1-or-denser band, whose cells are all native, recomputed
# with the repeat on the routing's own resamples (band_a.csv); the first run
# must reproduce the routing's pick, scores, margin and margin interval
# (routing_picks.csv and routing_contrasts.csv next to ROUTING). Equal support
# is enforced: every arm must cover every declared cell of the repeated rungs.
#   Rscript scripts/analyze_learned_repeats.R BASE=<job dir> REPEATS=<job dir>
#     [ARMS=forestformer3d,treeisonet]
#     [OTHERS=segmentanytree,chm_vwf,multichm,lmfauto,ptrees,ams3d]
#     [RUNGS=native,1] [SITES=SJER,SOAP,TEAK,WREF,ABBY] [POP=adopted]
#     [FROZEN_ROOT=<BASE>/neon/frozen_2021] [N_BOOT=1000] [SEED=20261002]
#     [ROUTING=<BASE>/density_routing/routing_cells.csv]
#     [OUT=<REPEATS>/neon/learned_repeats]
# Writes status.csv, repeats.csv, repeat_contrasts.csv, scope_changes.csv,
# band_a.csv (with the routing table) and tables.md under OUT.
.bs_file <- grep("^--file=", commandArgs(FALSE), value = TRUE)
bs <- Find(file.exists, c(
  if (length(.bs_file)) file.path(dirname(sub("^--file=", "", .bs_file[1])), "bootstrap.R"),
  file.path("scripts", "bootstrap.R"), file.path("..", "..", "scripts", "bootstrap.R")))
if (!length(bs)) stop("bootstrap.R not found")
source(bs[1]); rm(bs, .bs_file)
source(.find("analyze_forestmamba.R"))   # its helpers; run_main() runs only as a script

# The GPU route's candidates: the eight arms run at every density.
LR_GPU_ARMS <- c("chm_vwf", "multichm", "lmfauto", "ptrees", "ams3d",
                 "forestformer3d", "treeisonet", "segmentanytree")

# Rows of one arm in one job directory over the declared cells (fma_arm_rows
# with the arm's registry row), or a status saying why it cannot enter.
lr_rows <- function(dir, arm, sites, root, root_id, pop, need_key, nref)
  fma_arm_rows(dir, sites, MT_ARMS[MT_ARMS$arm == arm, ], root, root_id, pop, need_key, nref)

# Pooled scores of every arm on a set of cells, for the run whose rows replace
# the repeated arms' (`swap`, a list arm -> rows), with the pick (highest F1),
# runner-up and margin among `candidates`. `rows` holds every arm's first run.
lr_pick <- function(rows, swap, candidates) {
  x <- rows[!rows$detector %in% names(swap), , drop = FALSE]
  for (a in names(swap)) x <- rbind(x, swap[[a]][, names(x)])
  x <- x[x$detector %in% candidates, , drop = FALSE]
  tp_core <- x$tp_core; tp_core[x$n_det == 0] <- 0
  agg <- aggregate(cbind(TP = x$TP, n_ref = x$n_ref, tp_core = tp_core, n_det = x$n_det),
                   list(detector = x$detector), sum)
  agg$recall <- agg$TP / agg$n_ref
  agg$precision <- ifelse(agg$n_det > 0, agg$tp_core / agg$n_det, NA_real_)
  agg$F1 <- with(agg, ifelse(recall + precision > 0, 2 * recall * precision /
                                (recall + precision), NA_real_))
  agg <- agg[order(-agg$F1, agg$detector), , drop = FALSE]
  agg$rank <- seq_len(nrow(agg))
  agg
}

# The routing's QL1-or-denser band (band A): its cells, all at native density,
# per region; the pick of each run (first, then each repeat), which is the
# California pick in every scope as the routing applies it, the best other
# candidate of each scope as runner-up, and the bootstrap interval of the
# pick-minus-runner-up F1 on the routing's
# resamples: one draw over every plot of the population (`plots`), each scope
# taking its rows, and plots without a band-A cell counting zero.
lr_band_a <- function(rows, reps, routing, plots, regions = MT_REGIONS, n_boot = MT_N_BOOT,
                      seed = MT_SEED, candidates = LR_GPU_ARMS) {
  cells <- routing[routing$band == "A", , drop = FALSE]
  if (any(cells$level != "native")) stop("Band A holds a cell that is not at native density")
  key <- function(x) paste(x$site, x$plot, sep = "::")
  if (!all(key(cells) %in% plots)) stop("A band-A cell lies outside the resampled plots")
  Wall <- mt_plot_weights(sub("::.*$", "", plots), sub("^[^:]*::", "", plots), n_boot, seed)
  zero_fill <- function(x, ids) {
    out <- do.call(rbind, lapply(split(x, x$detector), function(d) {
      m <- d[match(ids, key(d)), c("TP", "n_ref", "n_det", "tp_core")]
      m[is.na(m)] <- 0
      data.frame(site = sub("::.*$", "", ids), plot = sub("^[^:]*::", "", ids),
                 detector = d$detector[1], rung = "native", m, stringsAsFactors = FALSE)
    }))
    rownames(out) <- NULL
    out
  }
  nat <- rows[rows$rung == "native" & key(rows) %in% key(cells), , drop = FALSE]
  runs <- c(list(first = list()), lapply(reps, function(r)
    lapply(r, function(x) x[x$rung == "native" & key(x) %in% key(cells), , drop = FALSE])))
  scopes <- c(list("five sites" = unlist(regions, use.names = FALSE)), regions)
  ca <- regions[["California"]]
  route <- lapply(runs, function(r) {
    xc <- nat[nat$site %in% ca, , drop = FALSE]
    if (!nrow(xc)) return(NULL)
    lr_pick(xc, lapply(r, function(x) x[x$site %in% ca, , drop = FALSE]), candidates)$detector[1]
  })
  out <- list()
  for (sc in names(scopes)) {
    xs <- nat[nat$site %in% scopes[[sc]], , drop = FALSE]
    if (!nrow(xs)) next
    W <- Wall[sub("::.*$", "", rownames(Wall)) %in% scopes[[sc]], , drop = FALSE]
    for (n in names(runs)) {
      swap <- lapply(runs[[n]], function(x) x[x$site %in% scopes[[sc]], , drop = FALSE])
      p <- lr_pick(xs, swap, candidates)
      if (!is.null(route[[n]])) {
        p <- p[order(p$detector != route[[n]], p$rank), , drop = FALSE]
        p$rank <- seq_len(nrow(p))
      }
      xr <- xs[!xs$detector %in% names(swap), , drop = FALSE]
      for (a in names(swap)) xr <- rbind(xr, swap[[a]][, names(xr)])
      two <- xr[xr$detector %in% p$detector[1:2], , drop = FALSE]
      two$tp_core[two$n_det == 0] <- 0
      s <- mt_boot_scores(zero_fill(two, rownames(W)), W, c("detector", "rung"))
      ci <- mt_contrast(s, paste(p$detector[2], "native", sep = "|"),
                        paste(p$detector[1], "native", sep = "|"), "F1")
      out[[length(out) + 1]] <- cbind(
        data.frame(scope = sc, run = n, cells = length(unique(key(xs))),
                   stems = sum(xs$n_ref[xs$detector == xs$detector[1]]),
                   stringsAsFactors = FALSE),
        p[, c("detector", "rank", "recall", "precision", "F1")],
        margin = p$F1[1] - p$F1[2], margin_lower = ci$lower, margin_upper = ci$upper)
    }
  }
  do.call(rbind, out)
}

# The first run must reproduce the routing's band-A pick, runner-up, F1,
# margin and margin interval (routing_picks.csv, routing_contrasts.csv).
lr_check_routing <- function(ba, routing_dir, tol = 1e-12) {
  pk <- read.csv(file.path(routing_dir, "routing_picks.csv"), stringsAsFactors = FALSE)
  pk <- pk[pk$route == "gpu" & pk$band == "A", , drop = FALSE]
  rc <- read.csv(file.path(routing_dir, "routing_contrasts.csv"), stringsAsFactors = FALSE)
  f <- ba[ba$run == "first" & ba$rank <= 2, , drop = FALSE]
  ca <- f[f$scope == "California", , drop = FALSE]
  if (nrow(pk) != 1 || ca$detector[1] != pk$pick || ca$detector[2] != pk$ca_runner_up ||
      abs(ca$F1[1] - pk$ca_F1) > tol || abs(ca$F1[2] - pk$ca_runner_up_F1) > tol ||
      abs(ca$margin[1] - pk$ca_margin) > tol)
    stop("The first run does not reproduce the routing's band-A pick")
  for (sc in unique(f$scope)) {
    y <- f[f$scope == sc, , drop = FALSE]
    r <- rc[rc$scope == sc & rc$slice == "A" & rc$policy == "gpu_route" &
              rc$versus == y$detector[2] & rc$metric == "F1", , drop = FALSE]
    if (nrow(r) != 1 || max(abs(c(y$margin[1] - r$estimate, y$margin_lower[1] - r$lower,
                                  y$margin_upper[1] - r$upper))) > tol)
      stop("The first run's band-A margin in ", sc, " differs from routing_contrasts.csv")
  }
  invisible(TRUE)
}

# The reading of a contrast, as the paper words it: level when its interval
# includes zero, narrow when it excludes zero but ends within 0.01 of it,
# clear otherwise.
lr_reading <- function(lower, upper)
  ifelse(lower <= 0 & upper >= 0, "level",
         ifelse(pmin(abs(lower), abs(upper)) < 0.01, "narrow", "clear"))

# Per repeated arm, scope and rung: the change of the arm's own F1 between the
# first run and each repeat (every contrast with a fixed arm moves by it), and
# the contrasts whose reading changes.
lr_scope_changes <- function(rc) {
  ct <- rc[rc$kind == "contrast", , drop = FALSE]
  f <- ct[ct$run == "first", , drop = FALSE]; r <- ct[ct$run != "first", , drop = FALSE]
  m <- merge(f, r, by = c("focus", "scope", "from", "rung"), suffixes = c("", ".rep"))
  if (!nrow(m)) return(NULL)
  m$read <- lr_reading(m$lower, m$upper); m$read.rep <- lr_reading(m$lower.rep, m$upper.rep)
  key <- paste(m$focus, m$scope, m$rung, m$run.rep, sep = "\r")
  out <- do.call(rbind, lapply(split(m, factor(key, levels = unique(key))), function(x) {
    ch <- x$read != x$read.rep
    data.frame(focus = x$focus[1], scope = x$scope[1], rung = x$rung[1], run = x$run.rep[1],
               f1_change = mean(x$estimate.rep - x$estimate), contrasts = nrow(x),
               reading_changes = sum(ch),
               which = paste(sprintf("%s: %s to %s", sub("\\|.*", "", x$from[ch]), x$read[ch],
                                     x$read.rep[ch]), collapse = "; "),
               stringsAsFactors = FALSE)
  }))
  rownames(out) <- NULL
  out
}

lr_tables <- function(rp, rc, ba, arms, sch = lr_scope_changes(rc)) {
  f3 <- function(v) ifelse(is.na(v), "NA", sprintf("%.3f", v))
  sg <- function(v) ifelse(is.na(v), "NA", sprintf("%+.3f", v))
  ci <- function(e, l, u) sprintf("%s [%s, %s]", sg(e), sg(l), sg(u))
  md <- c("### Pooled scores of each run", "",
          "| Arm | Run | Rung | Cells | Cells with the first run's counts | Recall | Precision | F1 |",
          "| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |")
  for (i in seq_len(nrow(rp))) md <- c(md, sprintf("| %s | %s | %s | %d | %.0f%% | %s | %s | %s |",
    rp$arm[i], rp$run[i], rp$rung[i], rp$cells[i], 100 * rp$same_counts[i],
    f3(rp$recall[i]), f3(rp$precision[i]), f3(rp$F1[i])))
  md <- c(md, "", "### Five-site F1 contrasts (repeated arm minus arm) and change from native", "",
          "| Arm | Contrast | Rung | First run | Repeat |", "| --- | --- | --- | --- | --- |")
  five <- rc[rc$scope == "five sites", , drop = FALSE]
  for (a in arms) {
    x <- five[five$focus == a, , drop = FALSE]
    for (k in unique(paste(x$kind, x$from, x$rung))) {
      y <- x[paste(x$kind, x$from, x$rung) == k, , drop = FALSE]
      lab <- if (y$kind[1] == "rung_change") "change from native" else
        sprintf("minus %s", sub("\\|.*", "", y$from[1]))
      md <- c(md, sprintf("| %s | %s | %s | %s | %s |", a, lab, y$rung[1],
        ci(y$estimate[y$run == "first"], y$lower[y$run == "first"], y$upper[y$run == "first"]),
        paste(sapply(which(y$run != "first"), function(j)
          ci(y$estimate[j], y$lower[j], y$upper[j])), collapse = "; ")))
    }
  }
  md <- c(md, "", "### F1 change of the repeated arm by scope, and contrasts whose reading changes", "",
          "| Arm | Scope | Rung | F1, repeat minus first | Contrasts | Reading changes | Which |",
          "| --- | --- | --- | ---: | ---: | ---: | --- |")
  for (i in seq_len(nrow(sch))) md <- c(md, sprintf("| %s | %s | %s | %s | %d | %d | %s |",
    sch$focus[i], sch$scope[i], sch$rung[i], sg(sch$f1_change[i]), sch$contrasts[i],
    sch$reading_changes[i], sch$which[i]))
  if (!is.null(ba)) {
    md <- c(md, "", "### QL1-or-denser band (all native cells): GPU pick of each run", "",
            "| Scope | Run | Cells | Pick | F1 | Runner-up | F1 | Margin [95% interval] |",
            "| --- | --- | ---: | --- | ---: | --- | ---: | --- |")
    for (k in unique(paste(ba$scope, ba$run))) {
      y <- ba[paste(ba$scope, ba$run) == k, , drop = FALSE]
      md <- c(md, sprintf("| %s | %s | %d | %s | %s | %s | %s | %s |", y$scope[1], y$run[1],
        y$cells[1], y$detector[1], f3(y$F1[1]), y$detector[2], f3(y$F1[2]),
        ci(y$margin[1], y$margin_lower[1], y$margin_upper[1])))
    }
  }
  md
}

lr_main <- function() {
  args <- strsplit(commandArgs(TRUE), "=", fixed = TRUE)
  A <- setNames(lapply(args, function(x) paste(x[-1], collapse = "=")), sapply(args, `[`, 1))
  split_arg <- function(x, default) strsplit(if (is.null(x)) default else x, ",")[[1]]
  if (is.null(A[["BASE"]]) || is.null(A[["REPEATS"]]))
    stop("BASE= and REPEATS= job directories are required")
  BASE    <- normalizePath(A[["BASE"]])
  REPEATS <- normalizePath(split_arg(A[["REPEATS"]], ""))
  ARMS    <- split_arg(A[["ARMS"]], "forestformer3d,treeisonet")
  OTHERS  <- setdiff(split_arg(A[["OTHERS"]],
                               "segmentanytree,chm_vwf,multichm,lmfauto,ptrees,ams3d"), ARMS)
  RUNGS   <- split_arg(A[["RUNGS"]], "native,1")
  SITES   <- split_arg(A[["SITES"]], "SJER,SOAP,TEAK,WREF,ABBY")
  POP     <- if (is.null(A[["POP"]])) "adopted" else A[["POP"]]
  ROOT    <- frozen_root(BASE, A[["FROZEN_ROOT"]])
  N_BOOT  <- as.integer(if (is.null(A[["N_BOOT"]])) MT_N_BOOT else A[["N_BOOT"]])
  SEED    <- as.integer(if (is.null(A[["SEED"]])) MT_SEED else A[["SEED"]])
  ROUTING <- if (is.null(A[["ROUTING"]]))
    file.path(BASE, "density_routing", "routing_cells.csv") else A[["ROUTING"]]
  OUT     <- if (is.null(A[["OUT"]])) file.path(REPEATS[1], "neon", "learned_repeats") else A[["OUT"]]
  if (!all(c(ARMS, OTHERS) %in% MT_ARMS$arm)) stop("Unknown arm")
  if (!frozen_sealed(ROOT)) stop("No sealed frozen root at ", ROOT)
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
  root_id <- frozen_root_id(ROOT)
  pop <- read.csv(file.path(ROOT, "population.csv"), stringsAsFactors = FALSE)
  pst <- read.csv(file.path(ROOT, "population_stems.csv"), stringsAsFactors = FALSE)
  cm  <- frozen_clip_manifest(ROOT)
  inpop <- pop[pop$site %in% SITES & pop[[paste0("in_", POP)]], , drop = FALSE]
  nref <- table(paste(pst$site[pst$population == POP], pst$plotID[pst$population == POP],
                      sep = "::"))
  bad <- setdiff(RUNGS, c("native", as.character(frozen_root_rungs(ROOT))))
  if (length(bad)) stop("Rung ", paste(bad, collapse = ","), " is not a rung of ", ROOT)
  need <- cm[cm$status == "ok" & cm$rung %in% RUNGS &
               paste(cm$site, cm$plot) %in% paste(inpop$site, inpop$plotID), , drop = FALSE]
  need_key <- paste(need$site, need$plot, need$rung, sep = "::")

  first <- lapply(c(ARMS, OTHERS), lr_rows, dir = BASE, sites = SITES, root = ROOT,
                  root_id = root_id, pop = POP, need_key = need_key, nref = nref)
  reps <- lapply(REPEATS, function(dir) lapply(ARMS, lr_rows, dir = dir, sites = SITES,
    root = ROOT, root_id = root_id, pop = POP, need_key = need_key, nref = nref))
  status <- rbind(cbind(run = "first", do.call(rbind, lapply(first, `[[`, "status"))),
                  do.call(rbind, lapply(seq_along(reps), function(i)
                    cbind(run = paste0("repeat", i), do.call(rbind, lapply(reps[[i]], `[[`, "status"))))))
  write.csv(status, file.path(OUT, "status.csv"), row.names = FALSE)
  print(status, row.names = FALSE)
  if (any(status$status != "included"))
    stop("Every arm and run must cover the declared cells on the sealed root; see status.csv")
  rows <- do.call(rbind, lapply(first, `[[`, "rows"))
  eq <- mt_equal_support(rows, c(ARMS, OTHERS))
  if (length(attr(eq, "dropped")))
    stop("Arms disagree on support: ", paste(head(attr(eq, "dropped")), collapse = ", "))
  reps <- setNames(lapply(reps, function(r) setNames(lapply(r, `[[`, "rows"), ARMS)),
                   paste0("repeat", seq_along(reps)))

  # Band A first, so a failed check leaves the other outputs untouched. It is
  # recomputed only with the routing's GPU candidates, and checked only when
  # the run covers the routing's sites, population, draws and seed
  # (routing_contract.json next to ROUTING).
  ba <- NULL
  cand <- intersect(LR_GPU_ARMS, c(ARMS, OTHERS))
  if (file.exists(ROUTING) && "native" %in% RUNGS) {
    routing <- read.csv(ROUTING, stringsAsFactors = FALSE, colClasses = c(level = "character"))
    cf <- file.path(dirname(ROUTING), "routing_contract.json")
    ct <- if (file.exists(cf)) jsonlite::read_json(cf, simplifyVector = TRUE)
    if (!setequal(cand, if (is.null(ct)) LR_GPU_ARMS else ct$candidates$gpu)) {
      cat("band A skipped: ARMS and OTHERS do not hold the routing's GPU candidates\n")
    } else {
      whole <- !is.null(ct) && setequal(SITES, unique(routing$site)) && N_BOOT == ct$n_boot &&
        SEED == ct$seed && identical(POP, ct$population)
      routing <- routing[routing$site %in% SITES, , drop = FALSE]
      allpop <- pop[pop[[paste0("in_", POP)]], , drop = FALSE]
      ba <- lr_band_a(eq, reps, routing, sort(unique(paste(allpop$site, allpop$plotID, sep = "::"))),
                      n_boot = N_BOOT, seed = SEED, candidates = cand)
      if (whole) lr_check_routing(ba, dirname(ROUTING)) else
        cat("band A not checked against the routing (other sites, population, draws or seed)\n")
    }
  } else cat("no routing cells at ", ROUTING, "; band A skipped\n", sep = "")

  # Each arm's table carries its F1 minus every other arm's; the columns are
  # aligned over the repeated arms (an arm has no difference with itself).
  d_cols <- paste0("d_F1_", c(ARMS, OTHERS))
  rp <- do.call(rbind, lapply(ARMS, function(a) {
    runs <- c(list(first = eq[eq$detector == a, , drop = FALSE]),
              lapply(reps, `[[`, a))
    x <- cbind(arm = a, fma_repeats(runs, eq[eq$detector != a, , drop = FALSE]))
    for (k in setdiff(d_cols, names(x))) x[[k]] <- NA_real_
    x[, c(setdiff(names(x), d_cols), d_cols)]
  }))
  write.csv(rp, file.path(OUT, "repeats.csv"), row.names = FALSE)
  rc <- do.call(rbind, lapply(ARMS, function(a) {
    x <- fma_repeat_contrasts(eq, lapply(reps, `[[`, a), a, SITES, N_BOOT, SEED)
    x$run[x$run == "seed0"] <- "first"
    cbind(focus = a, x)
  }))
  write.csv(rc, file.path(OUT, "repeat_contrasts.csv"), row.names = FALSE)
  write.csv(lr_scope_changes(rc), file.path(OUT, "scope_changes.csv"), row.names = FALSE)
  if (!is.null(ba)) write.csv(ba, file.path(OUT, "band_a.csv"), row.names = FALSE)
  writeLines(c(sprintf("Population %s, %d plots, rungs %s; root %s; %d draws, seed %d.",
                       POP, length(unique(paste(eq$site, eq$plot))), paste(RUNGS, collapse = ", "),
                       substr(root_id, 1, 12), N_BOOT, SEED),
               "", lr_tables(rp, rc, ba, ARMS)), file.path(OUT, "tables.md"))
  cat(sprintf("learned repeats -> %s\n", OUT))
}

if (sys.nframe() == 0L) lr_main()
