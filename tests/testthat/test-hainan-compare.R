# Unit tests for the Hainan Bawangling crown-mask comparison scorer and its
# adapters (docs/hainan-mask-audit-protocol.md, Amendment 2): the scored and
# ignored reference trees, each rule of the audit's Amendment 1, item 5 (an
# ignored edge tree matched, a prediction wholly on unlabelled points, a
# prediction split between a scored and an ignored tree, a scored tree with no
# prediction, two predictions on one tree, an empty prediction set), a plot
# whose totals are reconciled by hand under both choices for unlabelled
# points, the refusals, the reconciliation with the audit's counts, pooling
# over plots, paired differences, and the adapters' round trips (by row, by
# coordinates, through LAZ and PLY, and the staged copy). Synthetic data only.
suppressMessages({ library(lidR); library(data.table) })
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "io_bridge.R"), local = TRUE)
source(file.path("..", "..", "scripts", "newfor_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_score_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_run_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_compare_lib.R"), local = TRUE)

## ---- a synthetic plot ---------------------------------------------------------------------------
# 100 m x 100 m, its rectangle fixed by four unlabelled corner points. Groups
# of points, in row order: T1 (tree 1, 200 points at 20, 20), U1 (40
# unlabelled points next to it), T2a and T2b (tree 2, 120 + 80 points at 50,
# 50), T3 (tree 3, 100 points at 80, 20), T4a and T4b (tree 4, 150 + 50 points
# at 99.5, 50, within 1 m of the east side), T5a and T5b (tree 5, 30 + 120
# points at 20, 80), U2 (60 unlabelled points at 80, 80). Trees 1, 2, 3 and 5
# are scored; tree 4 touches the edge and is ignored.
cmp_plot <- function(seed = 1) {
  set.seed(seed)
  blob <- function(part, cx, cy, n, ref)
    data.frame(part = part, x = cx + runif(n, -0.2, 0.2), y = cy + runif(n, -0.2, 0.2),
               z = 400 + runif(n, 0, 20), ref = ref, stringsAsFactors = FALSE)
  rbind(data.frame(part = "corner", x = c(0, 100, 0, 100), y = c(0, 0, 100, 100), z = 380,
                   ref = -1, stringsAsFactors = FALSE),
        blob("T1", 20, 20, 200, 1), blob("U1", 22, 22, 40, -1),
        blob("T2a", 50, 50, 120, 2), blob("T2b", 50, 50, 80, 2),
        blob("T3", 80, 20, 100, 3),
        blob("T4a", 99.5, 50, 150, 4), blob("T4b", 99.5, 50, 50, 4),
        blob("T5a", 20, 80, 30, 5), blob("T5b", 20, 80, 120, 5),
        blob("U2", 80, 80, 60, -1))
}
P <- cmp_plot()
TREES <- hainan_reference_trees(P$x, P$y, P$ref)
SCORED <- TREES$tree_id[TREES$scored]

# A prediction vector from a list of instance id -> parts (or row indices).
cmp_pred <- function(spec, d = P) {
  out <- rep(NA_integer_, nrow(d))
  for (nm in names(spec)) {
    rows <- spec[[nm]]
    if (is.character(rows)) rows <- which(d$part %in% rows)
    out[rows] <- as.integer(nm)
  }
  out
}
COMPOSITE <- cmp_pred(list(`10` = c("T1", "U1"), `11` = "T2a", `12` = "T2b", `13` = "T4a",
                           `14` = "U2", `15` = c("T4b", "T5a"), `16` = "T5b"))

test_that("the edge and 100-point rules give the scored and ignored trees", {
  expect_equal(TREES$tree_id, 1:5)
  expect_equal(TREES$n_points, c(200L, 200L, 100L, 200L, 150L))
  expect_equal(TREES$touches_edge, c(FALSE, FALSE, FALSE, TRUE, FALSE))
  expect_equal(SCORED, c(1, 2, 3, 5))
})

test_that("a plot's totals reconcile by hand, with -1 points kept", {
  s <- hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "keep")
  r <- s$row
  expect_equal(c(r$n_points, r$n_unlabelled, r$n_ref_trees, r$n_scored, r$n_ignored),
               c(954L, 104L, 5L, 4L, 1L))
  expect_equal(c(r$n_pred_all, r$TP, r$FP, r$FN, r$matched_ignored, r$left_out),
               c(7L, 3L, 1L, 1L, 1L, 2L))
  # IoUs: P10/T1 = 200/240, P11/T2 = 120/200, P16/T5 = 120/150.
  expect_equal(r$sum_iou, 200 / 240 + 0.6 + 0.8)
  expect_equal(r$SQ, (200 / 240 + 0.6 + 0.8) / 3)
  expect_equal(r$RQ, 3 / (3 + 0.5 * 1 + 0.5 * 1))
  expect_equal(r$PQ, r$SQ * 0.75)
  expect_equal(c(r$precision, r$recall, r$F1), c(0.75, 0.75, 0.75))
  # Coverage over the scored trees only: T1 200/240, T2 0.6, T3 0, T5 0.8.
  expect_equal(r$coverage, (200 / 240 + 0.6 + 0 + 0.8) / 4)
  # Every unmatched prediction counted as a false positive: FP 3.
  expect_equal(r$FP_all, 3)
  expect_equal(r$RQ_all, 3 / (3 + 1.5 + 0.5))
  expect_equal(r$PQ_all, r$SQ * 0.6)
  # The left-out predictions: P14 (60 points, all -1) and P15 (80, none -1).
  expect_equal(c(r$left_out_points, r$left_out_unlabelled_points), c(140L, 60L))
  pr <- s$predictions
  expect_equal(pr$status, c("tp", "tp", "fp", "matched_ignored", "left_out", "left_out", "tp"))
  expect_equal(pr$ref_id, c(1L, 2L, NA, 4L, NA, NA, 5L))
  tr <- s$trees
  expect_equal(tr$status, c("tp", "tp", "fn", "matched_ignored", "tp"))
  expect_equal(tr$max_iou[tr$tree_id == 4], 0.75)
})

test_that("removing -1 points from predictions changes only the overlaps", {
  k <- hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "keep")$row
  d <- hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "drop")$row
  # P10 loses its 40 unlabelled points: IoU 1 with T1.
  expect_equal(d$sum_iou, 1 + 0.6 + 0.8)
  expect_equal(d$coverage, (1 + 0.6 + 0 + 0.8) / 4)
  expect_equal(d$PQ, 0.8 * 0.75)
  same <- c("TP", "FP", "FN", "matched_ignored", "left_out", "left_out_points",
            "left_out_unlabelled_points", "FP_all")
  expect_equal(unlist(d[same]), unlist(k[same]))
  # The default is the first choice, drop.
  expect_equal(hainan_score_plot(COMPOSITE, P$ref, SCORED)$row$unlabelled, "drop")
  # A prediction whose IoU clears the gate only once its -1 points are removed:
  # T3 (100 points) with all 60 points of U2 and 40 of U1: keep 100 / 200, drop 1.
  q <- cmp_pred(list(`1` = c("T3", "U2", "U1")))
  expect_equal(hainan_score_plot(q, P$ref, SCORED, unlabelled = "keep")$row$TP, 1L)
  q2 <- cmp_pred(list(`1` = c("T3", "U2", "U1", "corner")))
  sk <- hainan_score_plot(q2, P$ref, SCORED, unlabelled = "keep")
  sd <- hainan_score_plot(q2, P$ref, SCORED, unlabelled = "drop")
  expect_equal(sk$row$TP, 0L)            # 100 / 204 < 0.5
  expect_equal(sk$predictions$status, "left_out")   # 100 of 204 points scored: not over half
  expect_equal(sd$row$TP, 1L)
})

test_that("an ignored edge tree matched by a prediction is neither a TP nor an FP", {
  s <- hainan_score_plot(cmp_pred(list(`7` = c("T4a", "T4b"))), P$ref, SCORED)
  expect_equal(s$predictions$status, "matched_ignored")
  expect_equal(c(s$row$TP, s$row$FP, s$row$FN, s$row$matched_ignored, s$row$FP_all),
               c(0L, 0L, 4L, 1L, 0L))
  expect_equal(s$row$n_pred, 0L)
  expect_true(is.na(s$row$precision))
  expect_equal(s$trees$status[s$trees$tree_id == 4], "matched_ignored")
})

test_that("a prediction wholly on unlabelled points is left out, not a false positive", {
  for (u in HAINAN_UNLABELLED) {
    s <- hainan_score_plot(cmp_pred(list(`3` = "U2")), P$ref, SCORED, unlabelled = u)
    expect_equal(s$predictions$status, "left_out")
    expect_equal(s$predictions$scored_share, 0)
    expect_equal(c(s$row$FP, s$row$left_out, s$row$FP_all), c(0L, 1L, 1L))
    expect_equal(c(s$row$left_out_points, s$row$left_out_unlabelled_points), c(60L, 60L))
  }
})

test_that("a prediction split between a scored and an ignored tree follows its majority", {
  # 50 points of ignored tree 4 and 30 of scored tree 5: 30 / 80 scored -> left out.
  s <- hainan_score_plot(cmp_pred(list(`5` = c("T4b", "T5a"))), P$ref, SCORED)
  expect_equal(s$predictions$status, "left_out")
  expect_equal(s$predictions$scored_share, 30 / 80)
  # 20 points of tree 4 and 30 of tree 5: 30 / 50 scored -> a false positive.
  t4b <- which(P$part == "T4b")[1:20]
  s2 <- hainan_score_plot(cmp_pred(list(`5` = c(t4b, which(P$part == "T5a")))), P$ref, SCORED)
  expect_equal(s2$predictions$status, "fp")
  expect_equal(c(s2$row$FP, s2$row$left_out), c(1L, 0L))
  # Exactly half is not more than half: 30 of tree 4 and 30 of tree 5 -> left out.
  t4c <- which(P$part == "T4b")[1:30]
  s3 <- hainan_score_plot(cmp_pred(list(`5` = c(t4c, which(P$part == "T5a")))), P$ref, SCORED)
  expect_equal(s3$predictions$status, "left_out")
})

test_that("a scored tree with no prediction is a miss with coverage 0", {
  s <- hainan_score_plot(cmp_pred(list(`1` = "T1")), P$ref, SCORED)
  expect_equal(c(s$row$TP, s$row$FP, s$row$FN), c(1L, 0L, 3L))
  expect_equal(s$trees$status, c("tp", "fn", "fn", "ignored", "fn"))
  expect_equal(s$trees$max_iou[s$trees$tree_id %in% c(2, 3, 5)], c(0, 0, 0))
  expect_equal(s$row$coverage, 1 / 4)
  expect_equal(s$row$recall, 1 / 4)
})

test_that("two predictions on one tree give one TP and one FP", {
  s <- hainan_score_plot(cmp_pred(list(`1` = "T2a", `2` = "T2b")), P$ref, SCORED)
  expect_equal(s$predictions$status, c("tp", "fp"))
  expect_equal(s$predictions$iou, c(0.6, NA))
  expect_equal(c(s$row$TP, s$row$FP, s$row$FN), c(1L, 1L, 3L))
  # The tree's coverage is its best IoU, 0.6, not the sum of the two.
  expect_equal(s$trees$max_iou[s$trees$tree_id == 2], 0.6)
})

test_that("splits and merges follow the shared majority definition", {
  # The composite plot: tree 2 held 120 / 80 and tree 5 held 120 / 30 (one
  # prediction holds more than half of each), tree 3 has no prediction.
  s <- hainan_score_plot(COMPOSITE, P$ref, SCORED)
  sp <- s$splits$trees
  expect_equal(sp$tree_id, c(1L, 2L, 3L, 5L))
  expect_equal(sp$category, c("single", "single", "missed", "single"))
  # Tree 2 held 100 / 100: no prediction holds more than half, both together
  # do, so it is split.
  half <- which(P$ref == 2)
  s2 <- hainan_score_plot(cmp_pred(list(`1` = half[1:100], `2` = half[101:200])), P$ref, SCORED)
  expect_equal(s2$splits$trees$category[s2$splits$trees$tree_id == 2], "split")
  # One prediction holding all of tree 1 and 120 of tree 5's 150 merges both.
  s3 <- hainan_score_plot(cmp_pred(list(`1` = c("T1", "T5b"))), P$ref, SCORED)
  expect_equal(s3$splits$n_merged, 2L)
  expect_equal(s3$splits$trees$category[s3$splits$trees$tree_id %in% c(1, 5)],
               c("merged", "merged"))
})

test_that("an empty prediction set scores zero, with every scored tree missed", {
  s <- hainan_score_plot(rep(NA_integer_, nrow(P)), P$ref, SCORED)
  r <- s$row
  expect_equal(c(r$n_pred_all, r$n_assigned, r$TP, r$FP, r$FN, r$left_out), c(0L, 0L, 0L, 0L, 4L, 0L))
  expect_equal(r$PQ, 0)
  expect_equal(r$coverage, 0)
  expect_true(is.na(r$SQ))
  expect_true(is.na(r$precision))
  expect_equal(r$recall, 0)
  expect_equal(nrow(s$predictions), 0L)
})

test_that("a match needs an IoU of at least the gate", {
  # 100 of tree 2's 200 points: IoU exactly 0.5.
  half <- which(P$ref == 2)[1:100]
  s <- hainan_score_plot(cmp_pred(list(`1` = half)), P$ref, SCORED)
  expect_equal(s$row$TP, 1L)
  s2 <- hainan_score_plot(cmp_pred(list(`1` = half[-1])), P$ref, SCORED)
  expect_equal(c(s2$row$TP, s2$row$FP), c(0L, 1L))
})

test_that("the scorer refuses inputs that would let it pass on nothing", {
  expect_error(hainan_score_plot(integer(), integer(), 1), "labels no point")
  expect_error(hainan_score_plot(rep(NA, nrow(P)), rep(-1, nrow(P)), 1), "no tree")
  expect_error(hainan_score_plot(rep(NA, nrow(P)), P$ref, integer()), "no scored")
  expect_error(hainan_score_plot(rep(NA, nrow(P) - 1), P$ref, SCORED), "labels 953 points")
  bad <- P$ref; bad[5] <- NA
  expect_error(hainan_score_plot(rep(NA, nrow(P)), bad, SCORED), "missing labels")
  bad <- P$ref; bad[5] <- 0
  expect_error(hainan_score_plot(rep(NA, nrow(P)), bad, SCORED), "neither -1")
  bad <- P$ref; bad[5] <- 2.5
  expect_error(hainan_score_plot(rep(NA, nrow(P)), bad, SCORED), "neither -1")
  expect_error(hainan_score_plot(COMPOSITE, P$ref, c(1, 9)), "absent from the reference")
  expect_error(hainan_score_plot(COMPOSITE, P$ref, c(1, 1)), "distinct")
  z <- COMPOSITE; z[is.na(z)] <- 0L
  expect_error(hainan_score_plot(z, P$ref, SCORED), "unassigned value to NA")
  expect_error(hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "ignore"))
  # Mapping the method's own unassigned value first is accepted.
  expect_equal(hainan_score_plot(hainan_unassigned_to_na(z, 0L), P$ref, SCORED)$row$TP, 3L)
})

test_that("the scorer's totals reconcile with the audit's counts", {
  s <- hainan_score_plot(COMPOSITE, P$ref, SCORED)
  ap <- data.frame(plot = "syn", n_points = 954L, n_trees = 5L, n_scored = 4L,
                   n_edge_or_lt100 = 1L)
  at <- data.frame(plot = "syn", tree_id = c(5, 1, 2, 3, 4),
                   n_points = c(150L, 200L, 200L, 100L, 200L),
                   scored = c(TRUE, TRUE, TRUE, TRUE, FALSE))
  ch <- hainan_reconcile(s, ap, at)
  expect_true(all(ch$ok))
  at$scored[5] <- TRUE
  ap$n_scored <- 5L
  ch <- hainan_reconcile(s, ap, at)
  expect_equal(ch$ok, c(TRUE, TRUE, FALSE, TRUE, FALSE))
})

test_that("pooling sums counts over plots and refuses mixed settings", {
  a <- hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "keep")$row
  b <- hainan_score_plot(cmp_pred(list(`1` = "T1")), P$ref, SCORED, unlabelled = "keep")$row
  rows <- cbind(plot = c("p1", "p2"), rbind(a, b))
  pl <- hainan_pool(rows, plots = c("p1", "p2"))
  expect_equal(c(pl$TP, pl$FP, pl$FN, pl$n_scored, pl$FP_all), c(4, 1, 4, 8, 3))
  expect_equal(pl$sum_iou, a$sum_iou + 1)
  expect_equal(pl$RQ, 4 / (4 + 0.5 + 2))
  expect_equal(pl$PQ, (a$sum_iou + 1) / 4 * 4 / 6.5)
  expect_equal(pl$coverage, (a$sum_maxiou + b$sum_maxiou) / 8)
  expect_equal(pl$RQ_all, 4 / (4 + 1.5 + 2))
  # Not the mean of the per-plot rates.
  expect_false(isTRUE(all.equal(pl$PQ, mean(c(a$PQ, b$PQ)))))
  d <- hainan_score_plot(COMPOSITE, P$ref, SCORED, unlabelled = "drop")$row
  expect_error(hainan_pool(cbind(plot = c("p1", "p2"), rbind(a, d)), c("p1", "p2")),
               "more than one unlabelled")
  expect_error(hainan_pool(cbind(plot = c("p1", "p1"), rbind(a, b)), c("p1", "p2")), "twice")
  expect_error(hainan_pool(rows), "declared plots")      # the study declares all six
})

test_that("paired differences use the same plots and an exact sign-flip test", {
  mk <- function(method, pq) data.frame(method = method, plot = paste0("r", 1:6), PQ = pq,
                                        stringsAsFactors = FALSE)
  base <- hainan_score_plot(COMPOSITE, P$ref, SCORED)$row
  rows <- do.call(rbind, lapply(1:12, function(i) base))
  rows$method <- rep(c("A", "B"), each = 6); rows$plot <- rep(paste0("r", 1:6), 2)
  rows$PQ <- c(0.6, 0.5, 0.7, 0.4, 0.55, 0.65, 0.5, 0.45, 0.6, 0.3, 0.5, 0.6)
  R6 <- paste0("r", 1:6)
  pr <- hainan_paired(rows, "A", "B", "PQ", B = 200L, plots = R6)
  expect_equal(pr$per_plot$diff, c(0.1, 0.05, 0.1, 0.1, 0.05, 0.05))
  expect_equal(c(pr$summary$above, pr$summary$below), c(6L, 0L))
  expect_equal(pr$summary$p_signflip, 2 / 64)        # all six agree: the smallest p
  expect_equal(pr$summary$pooled_diff, 0)            # same counts in every row
  expect_equal(c(pr$summary$lo, pr$summary$hi), c(0, 0))
  # Mixed signs: the sign-flip p is larger than its floor.
  rows$PQ[2] <- 0.4
  expect_gt(hainan_paired(rows, "A", "B", "PQ", B = 10L, plots = R6)$summary$p_signflip, 2 / 64)
  expect_error(hainan_paired(rows[-12, ], "A", "B", plots = R6), "declared plots")
  iv <- hainan_pooled_interval(rows[rows$method == "A", ], "TP", B = 200L, plots = R6)
  expect_true(iv$lo <= iv$estimate && iv$estimate <= iv$hi)
  expect_identical(iv, hainan_pooled_interval(rows[rows$method == "A", ], "TP", B = 200L,
                                              plots = R6))
})

## ---- adapters -----------------------------------------------------------------------------------
test_that("labels come back in source order from rows, 1-based or 0-based", {
  set.seed(3)
  n <- 500
  truth <- sample(c(0L, 1:20), n, replace = TRUE)
  o <- sample(n)                                    # the method's output order
  got <- hainan_restore_by_row(o, truth[o], n)
  expect_equal(as.numeric(got), ifelse(truth == 0L, NA, truth))
  expect_equal(attr(got, "n_missing"), 0L)
  got0 <- hainan_restore_by_row(o - 1L, truth[o], n, base = 0L)
  expect_equal(as.numeric(got0), as.numeric(got))
  # Points the output lacks are unassigned and counted.
  part <- o[-(1:10)]
  got2 <- hainan_restore_by_row(part, truth[part], n)
  expect_equal(attr(got2, "n_missing"), 10L)
  expect_true(all(is.na(got2[o[1:10]])))
  expect_error(hainan_restore_by_row(c(o, o[1]), c(truth[o], 1L), n), "more than once")
  expect_error(hainan_restore_by_row(c(o[-1], n + 1L), truth[o], n), "outside")
  expect_error(hainan_restore_by_row(o + 0.5, truth[o], n), "whole numbers")
})

test_that("a method's output comes back in source order through src_index", {
  set.seed(7)
  n <- 200
  truth <- sample(c(0L, 1:9), n, replace = TRUE)
  src <- data.frame(X = runif(n), Y = runif(n), Z = runif(n))
  # An export onto the input rows (ForestFormer3D, ForestMamba, the row-exact
  # SegmentAnyTree export): src_index kept, a 0-based row counter added.
  ff <- data.frame(src, src_index = seq_len(n) + 0L, ff3d_row = seq_len(n) - 1L,
                   PointSourceID = truth)
  got <- hainan_restore_output(ff, n, "PointSourceID", row_field = "ff3d_row")
  expect_equal(as.numeric(got), ifelse(truth == 0L, NA, truth))
  bad <- ff; bad$ff3d_row[3] <- 7L
  expect_error(hainan_restore_output(bad, n, "PointSourceID", row_field = "ff3d_row"), "disagree")
  # A subset in another order (Treeiso writes its non-ground rows only).
  keep <- sample(which(truth != 0L))
  ti <- data.frame(src[keep, ], src_index = keep, treeiso = truth[keep])
  got2 <- hainan_restore_output(ti, n, "treeiso")
  expect_equal(attr(got2, "n_missing"), n - length(keep))
  expect_equal(as.numeric(got2), ifelse(truth == 0L, NA, truth))
  # Without src_index only an output that repeats the source in order is accepted.
  tn <- data.frame(src, tree_pred = truth)
  expect_equal(as.numeric(hainan_restore_output(tn, n, "tree_pred", src = src)),
               ifelse(truth == 0L, NA, truth))
  expect_error(hainan_restore_output(tn[rev(seq_len(n)), ], n, "tree_pred", src = src),
               "does not repeat")
  # An output that repeats a staged copy (a height copy that left points out)
  # takes the copy's src_index.
  kept <- sort(sample(n, 150))
  staged <- data.frame(src[kept, ], src_index = kept)
  tk <- data.frame(src[kept, ], tree_pred = truth[kept])
  got3 <- hainan_restore_output(tk, n, "tree_pred", src = staged)
  expect_equal(attr(got3, "n_missing"), n - 150L)
  expect_equal(as.numeric(got3[kept]), ifelse(truth[kept] == 0L, NA, truth[kept]))
  expect_error(hainan_restore_output(tk, n, "tree_pred", src = staged[, 1:3]), "need src_index")
  expect_error(hainan_restore_output(tn, n, "treeID", src = src), "no label field")
  # A lidR segmenter's NA unassigned value passes through unchanged.
  li <- data.frame(src, src_index = seq_len(n) + 0L,
                   treeID = ifelse(truth == 0L, NA_integer_, truth))
  expect_equal(as.numeric(hainan_restore_output(li, n, "treeID")),
               ifelse(truth == 0L, NA, truth))
})

test_that("labels come back in source order from coordinates", {
  set.seed(4)
  n <- 400
  src <- data.frame(x = 302983.9153 + round(runif(n, 0, 100), 4),
                    y = 2110168.7028 + round(runif(n, 0, 100), 4),
                    z = 749.0004 + round(runif(n, 0, 70), 4))
  truth <- sample(c(0L, 1:15), n, replace = TRUE)
  o <- sample(n)
  out <- src[o, ]
  out$x <- out$x + runif(n, -4e-5, 4e-5)            # within half of 0.0001 m
  got <- hainan_restore_by_xyz(src, out, truth[o], scale = 1e-4)
  expect_equal(as.numeric(got), ifelse(truth == 0L, NA, truth))
  expect_equal(c(attr(got, "n_missing"), attr(got, "n_shared"), attr(got, "n_repeated")),
               c(0L, 0L, 0L))
  # Two source points with the same coordinates take the label they share.
  src2 <- rbind(src, src[1, ]); lab2 <- c(truth, truth[1])
  got2 <- hainan_restore_by_xyz(src2, src2[c(o, n + 1L), ], lab2[c(o, n + 1L)], 1e-4)
  expect_equal(attr(got2, "n_shared"), 2L)
  expect_equal(attr(got2, "n_repeated"), 1L)
  lab3 <- lab2; lab3[n + 1L] <- 99L
  expect_error(hainan_restore_by_xyz(src2, src2, lab3, 1e-4), "conflicting")
  moved <- out; moved$z[1] <- moved$z[1] + 0.01
  expect_error(hainan_restore_by_xyz(src, moved, truth[o], 1e-4), "match no source")
  got3 <- hainan_restore_by_xyz(src, out[-(1:5), ], truth[o][-(1:5)], 1e-4)
  expect_equal(attr(got3, "n_missing"), 5L)
})

test_that("a detector input survives LAZ and PLY staging and its labels come back in order", {
  set.seed(5)
  n <- 300
  d <- data.frame(x = 310004.093648 + runif(n, 0, 100), y = 2112090.3 + runif(n, 0, 100),
                  z = 1016 + runif(n, 0, 110), red = sample(0:255, n, TRUE),
                  green = sample(0:255, n, TRUE), blue = sample(0:255, n, TRUE))
  attr(d, "ply_types") <- c(x = "double", y = "double", z = "double", red = "uchar",
                            green = "uchar", blue = "uchar")
  dir <- tempfile("hcmp_"); dir.create(dir)
  laz <- file.path(dir, "cloud.laz")
  hainan_write_las(hainan_input_las(d)$las, laz)
  las <- .hainan_read_input(laz)
  expect_equal(as.numeric(las@data$src_index), as.numeric(seq_len(n)))
  # SegmentAnyTree's staging: a double PLY of the LAZ (laz_to_ply, as its arm
  # does). Its reader warns that return numbers are 0, which is by design here.
  ply <- file.path(dir, "clip.ply")
  withCallingHandlers(laz_to_ply(laz, ply), warning = function(w)
    if (grepl("equal to 0 found", conditionMessage(w))) invokeRestart("muffleWarning"))
  pl <- read_ply(ply)
  expect_equal(nrow(pl), n)
  expect_identical(pl$x, las@data$X); expect_identical(pl$z, las@data$Z)
  # A method's output: the points in another order with an instance id.
  truth <- sample(c(0L, 1:12), n, replace = TRUE)
  o <- sample(n)
  out <- data.frame(x = pl$x[o], y = pl$y[o], z = pl$z[o])
  got <- hainan_restore_by_xyz(data.frame(x = las@data$X, y = las@data$Y, z = las@data$Z),
                               out, truth[o], scale = HAINAN_XYZ_SCALE)
  expect_equal(as.numeric(got), ifelse(truth == 0L, NA, truth))
  # ForestFormer3D's staging is a copy of the LAZ; its export writes a 0-based row.
  got_row <- hainan_restore_by_row(o - 1L, truth[o], n, base = 0L)
  expect_equal(as.numeric(got_row), as.numeric(got))
  unlink(dir, recursive = TRUE)
})

test_that("a staged copy keeps the points, their order and src_index", {
  set.seed(6)
  n <- 250
  d <- data.frame(x = 301346.5 + runif(n, 0, 100), y = 2111960.5 + runif(n, 0, 100),
                  z = 380 + runif(n, 0, 45))
  dir <- tempfile("hcmp_"); dir.create(dir)
  laz <- file.path(dir, "cloud.laz")
  hainan_write_las(hainan_input_las(d)$las, laz)
  las <- .hainan_read_input(laz)
  terrain <- 380 + 0.3 * (las@data$X - min(las@data$X))
  hag <- las@data$Z - terrain
  cls <- ifelse(hag < 0.5, 2L, 1L)
  out <- file.path(dir, "staged.laz")
  hainan_stage_las(las, out, z = hag, classification = cls)
  b <- .hainan_read_input(out)
  expect_equal(as.numeric(b@data$src_index), as.numeric(seq_len(n)))
  expect_lt(max(abs(b@data$Z - hag)), HAINAN_XYZ_SCALE / 2 + 1e-9)
  expect_identical(b@data$X, las@data$X)
  expect_equal(b@data$Classification, cls)
  # An input whose index is out of order is refused.
  las2 <- las; las2@data$src_index <- rev(las2@data$src_index)
  expect_error(hainan_stage_las(las2, file.path(dir, "bad.laz")), "not 1..n")
  unlink(dir, recursive = TRUE)
})

## ---- costs --------------------------------------------------------------------------------------
test_that("the cost measures count voxels, cylinders and blocks", {
  # Two points per 0.2 m voxel on a 10 x 10 x 2 grid of voxels.
  # A point at the origin fixes the minima, so no point lies on a voxel edge.
  g <- expand.grid(i = 0:9, j = 0:9, k = 0:1)
  x <- c(0, c(g$i, g$i) * 0.2 + c(rep(0.05, nrow(g)), rep(0.15, nrow(g))))
  y <- c(0, c(g$j, g$j) * 0.2 + 0.05); z <- c(0, c(g$k, g$k) * 0.2 + 0.05)
  expect_equal(hainan_voxel_count(x, y, z, 0.2), 200L)
  expect_equal(hainan_voxel_count(x, y, z, c(0.1, 0.2, 0.2)), 400L)
  # One voxel per 1 m cell on a 41 x 41 m square: a 16 m cylinder at the
  # corner holds about a quarter disc, the centre one a full disc.
  h <- rbind(data.frame(x = 0, y = 0), expand.grid(x = 0:40 + 0.55, y = 0:40 + 0.55))
  cl <- hainan_cylinder_load(h$x, h$y, rep(0, nrow(h)), size = 0.2, radius = 16, step = 20)
  expect_equal(cl$centres, 9L)
  expect_equal(cl$max, sum((outer(0:40, 0:40, function(a, b) (a + 0.5 - 20)^2 +
                                                     (b + 0.5 - 20)^2) <= 256)))
  bt <- hainan_block_tiles(c(0, 1, 13, 14), c(0, 1, 0, 1), c(0, 30, 0, 5))
  expect_equal(c(bt$tiles, bt$over_cap), c(2L, 1L))
})

## ---- staging, routes back and the terrain test -------------------------------------------------
# A detector input of n points as the audit writes it, at `path`.
syn_input <- function(path, n, x0 = 310004.093648, y0 = 2112090.3, z0 = 1016, seed = 8) {
  set.seed(seed)
  d <- data.frame(x = x0 + runif(n, 0, 100), y = y0 + runif(n, 0, 100), z = z0 + runif(n, 0, 60),
                  red = sample(0:255, n, TRUE), green = sample(0:255, n, TRUE),
                  blue = sample(0:255, n, TRUE))
  attr(d, "ply_types") <- c(x = "double", y = "double", z = "double", red = "uchar",
                            green = "uchar", blue = "uchar")
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  hainan_write_las(hainan_input_las(d)$las, path)
  invisible(path)
}
# A method's output written onto `las`'s rows with integer extra fields.
syn_output <- function(las, path, fields) {
  for (nm in names(fields)) {
    v <- as.integer(fields[[nm]]) + 0L
    if (nm == "PointSourceID") las@data$PointSourceID <- v else
      las <- lidR::add_lasattribute(las, v, nm, nm)
  }
  hainan_write_las(las, path)
  invisible(path)
}

test_that("the detector copies are staged once, sealed, and their labels come back by row", {
  root <- tempfile("hcmp_in_"); out <- tempfile("hcmp_stage_")
  syn_input(file.path(root, "region_a", "cloud.laz"), 400, seed = 8)
  syn_input(file.path(root, "region_b", "cloud.laz"), 250, seed = 9)
  newfor_seal(root)
  msha <- frozen_sha256(file.path(root, "freeze_manifest.csv"))
  expect_error(hainan_stage_detector(root, out, c("region_a", "region_b")), "not the audit's")
  tab <- hainan_stage_detector(root, out, c("region_a", "region_b"), manifest_sha256 = msha)
  expect_equal(nrow(tab), 4L)
  expect_equal(tab$points, c(400L, 400L, 250L, 250L))
  ff <- tab[tab$method == "forestformer3d", ]
  expect_equal(ff$sha256, ff$source_sha256)               # a byte copy, as the arm stages
  expect_true(file.exists(file.path(out, "freeze_manifest.csv")))
  expect_true(file.exists(file.path(out, "segmentanytree", "region_a", "geometry.las")))
  expect_error(hainan_stage_detector(root, out, "region_a", manifest_sha256 = msha),
               "written once")
  # SegmentAnyTree's row-exact export: the staged rows with pred_instance and
  # sat_row; ForestFormer3D's export: the input rows with PointSourceID and
  # ff3d_row. Both come back in source order.
  set.seed(10); truth <- sample(c(0L, 1:30), 400, TRUE)
  sat_in <- .hainan_read_input(file.path(out, "segmentanytree", "region_a", "geometry.las"))
  sat_out <- file.path(out, "sat_predictions.laz")
  syn_output(sat_in, sat_out, list(pred_instance = truth, sat_row = seq_len(400) - 1L))
  got <- hainan_read_route("segmentanytree", sat_out, 400L, given = sat_in@data)
  expect_equal(as.numeric(got), ifelse(truth == 0L, NA, truth))
  expect_equal(attr(got, "n_missing"), 0L)
  ff_in <- .hainan_read_input(file.path(out, "forestformer3d", "region_a", "cloud.laz"))
  ff_out <- file.path(out, "ff3d_scene.laz")
  syn_output(ff_in, ff_out, list(PointSourceID = truth, ff3d_row = seq_len(400) - 1L))
  expect_equal(as.numeric(hainan_read_route("forestformer3d", ff_out, 400L, ff_in@data)),
               ifelse(truth == 0L, NA, truth))
  bad <- file.path(out, "ff3d_bad.laz")
  syn_output(ff_in, bad, list(PointSourceID = truth, ff3d_row = c(1L, 0L, seq(2, 399))))
  expect_error(hainan_read_route("forestformer3d", bad, 400L, ff_in@data), "disagree")
  expect_error(hainan_read_route("nosuch", ff_out, 400L), "no route")
  unlink(c(root, out), recursive = TRUE)
})

test_that("a height copy keeps -1 to 80 m and its methods' labels come back by row", {
  dir <- tempfile("hcmp_h_"); f <- file.path(dir, "cloud.laz")
  syn_input(f, 300, seed = 11)
  las <- .hainan_read_input(f)
  set.seed(12)
  hag <- runif(300, -0.4, 30); hag[1:4] <- c(-3, -1.01, 80, 95); hag[5] <- -1
  ground <- hag < 0.3
  hc <- file.path(dir, "height.laz")
  kept <- hainan_height_copy(las, hag, ground, hc)
  expect_equal(kept, setdiff(seq_len(300), 1:4))
  b <- .hainan_read_input(hc)
  expect_equal(as.numeric(b@data$src_index), as.numeric(kept))
  expect_lt(max(abs(b@data$Z - hag[kept])), HAINAN_XYZ_SCALE / 2 + 1e-9)
  expect_equal(b@data$Classification, ifelse(ground[kept], 2L, 1L))
  truth <- sample(c(0L, 1:20), length(kept), TRUE)
  # ForestMamba's export onto the height copy's rows, its counter 0-based.
  fm <- file.path(dir, "fm.laz")
  syn_output(b, fm, list(PointSourceID = truth, ff3d_row = seq_along(kept) - 1L))
  got <- hainan_read_route("forestmamba", fm, 300L, given = b@data)
  expect_equal(attr(got, "n_missing"), 4L)
  expect_true(all(is.na(got[1:4])))
  expect_equal(as.numeric(got[kept]), ifelse(truth == 0L, NA, truth))
  # TreeisoNet's aligned LAZ keeps src_index; Treeiso returns non-ground rows only.
  tn <- file.path(dir, "tn.laz")
  syn_output(b, tn, list(tree_pred = truth))
  expect_equal(as.numeric(hainan_read_route("treeisonet", tn, 300L, b@data)[kept]),
               ifelse(truth == 0L, NA, truth))
  ng <- lidR::filter_poi(b, Classification != 2L)
  ti <- file.path(dir, "ti.laz")
  syn_output(ng, ti, list(treeiso = truth[b@data$Classification != 2L] + 1L))
  gti <- hainan_read_route("treeiso", ti, 300L, b@data)
  expect_equal(attr(gti, "n_missing"), 4L + sum(b@data$Classification == 2L))
  unlink(dir, recursive = TRUE)
})

test_that("the terrain criteria pass a sound terrain and fail each fault", {
  set.seed(13)
  g <- expand.grid(x = seq(0.5, 49.5, 1), y = seq(0.5, 49.5, 1))
  x <- c(g$x, runif(5000, 0, 50)); y <- c(g$y, runif(5000, 0, 50))
  ground <- c(rep(TRUE, nrow(g)), rep(FALSE, 5000))
  hag <- c(rnorm(nrow(g), 0, 0.05), runif(5000, 2, 30))
  alt <- hag + rnorm(length(hag), 0, 0.1)
  ok <- hainan_terrain_criteria(x, y, ground, hag, alt)
  expect_true(ok$geometric_ok)
  expect_equal(ok$cells, 100L)
  # Coverage: ground only in a 10 m strip.
  strip <- ground & x < 10
  c1 <- hainan_terrain_criteria(x, y, strip, hag, alt)
  expect_false(c1$c1_coverage); expect_false(c1$geometric_ok)
  expect_gt(c1$cells_without_near_ground, 0L)
  # Below the surface: 2% of points 1 m under it.
  h2 <- hag; h2[1:150] <- -1
  expect_false(hainan_terrain_criteria(x, y, ground, h2, h2)$c2_below)
  # The distance to another run's terrain is description only (criterion 3 was
  # dropped): it decides nothing.
  st <- hainan_terrain_criteria(x, y, ground, hag, hag + 2)
  expect_equal(st$stability_m, 2)
  expect_true(st$geometric_ok)
  expect_true(is.na(hainan_terrain_criteria(x, y, ground, hag)$stability_m))
  # Canopy: a surface resting on the canopy leaves heights under 10 m.
  h4 <- pmin(hag, 6)
  expect_false(hainan_terrain_criteria(x, y, ground, h4, h4)$c4_canopy)
  u <- data.frame(usable = TRUE); v <- data.frame(usable = FALSE)
  expect_true(hainan_terrain_decision(rbind(u, u, u, u, u, u)))
  expect_false(hainan_terrain_decision(rbind(u, u, u, u, u, v)))
  expect_false(hainan_terrain_decision(rbind(u, u, u, u, u)))
})

# A synthetic slope of 60 m x 60 m rising `slope` m per m, with ground points
# (2 per m2) and 16 trees of 15 to 25 m (crowns and stems), as a detector input.
syn_slope <- function(slope, seed = 14) {
  set.seed(seed)
  surface <- function(x, y) 400 + slope * x + 0.5 * sin(y / 5)
  gx <- runif(7200, 0, 60); gy <- runif(7200, 0, 60)
  trees <- expand.grid(cx = seq(7.5, 52.5, 15), cy = seq(7.5, 52.5, 15))
  trees$h <- runif(nrow(trees), 15, 25)
  crown <- do.call(rbind, lapply(seq_len(nrow(trees)), function(i) {
    h <- runif(400, 0.4, 1) * trees$h[i]; r <- (trees$h[i] - h) * 0.3; a <- runif(400, 0, 2 * pi)
    stem <- runif(30, 0.2, 0.4) * trees$h[i]
    data.frame(x = c(trees$cx[i] + r * cos(a), trees$cx[i] + rnorm(30, 0, 0.1)),
               y = c(trees$cy[i] + r * sin(a), trees$cy[i] + rnorm(30, 0, 0.1)),
               h = c(h, stem))
  }))
  d <- data.frame(x = 310000 + c(gx, crown$x), y = 2110000 + c(gy, crown$y),
                  z = c(surface(gx, gy), surface(crown$x, crown$y) + crown$h))
  list(las = hainan_input_las(d)$las, height = c(rep(0, 7200), crown$h),
       is_ground = seq_len(nrow(d)) <= 7200)
}

test_that("the terrain test admits a gentle synthetic slope", {
  s <- syn_slope(0.2)                                       # 11 degrees
  g <- hainan_ground(s$las)
  expect_gt(mean(g[s$is_ground]), 0.95)
  expect_lt(mean(g[!s$is_ground]), 0.01)
  h <- hainan_heights(s$las, g)
  expect_lt(stats::median(abs(h$hag - s$height)), 0.1)
  res <- hainan_terrain_plot(s$las)
  expect_true(res$criteria$geometric_ok)
  expect_false(res$criteria$usable)           # criterion 5 needs the labels
  expect_true(is.na(res$criteria$c5_labels))
  expect_null(hainan_heights(s$las, rep(FALSE, length(g))))
  expect_true(is.numeric(hainan_mem_available_gb()))
})

test_that("on a 31 degree slope the declared run finds the ground and the test admits it", {
  # A cloth of 1 m, the dropped criterion's second run, finds little of this
  # ground; the declared run (0.5 m) finds it.
  s <- syn_slope(0.6)
  g <- hainan_ground(s$las)
  expect_gt(mean(g[s$is_ground]), 0.9)
  h <- hainan_heights(s$las, g)
  expect_lt(stats::quantile(abs(h$hag - s$height), 0.95), 0.1)
  expect_lt(mean(hainan_ground(s$las, "csf_1m")[s$is_ground]), 0.2)
  res <- hainan_terrain_plot(s$las)$criteria
  expect_true(res$c1_coverage && res$c2_below && res$c4_canopy)
  expect_true(res$geometric_ok)
})

test_that("the test cannot see a cloth resting on understorey, and catches a missed slope", {
  # Ground returns only in gaps covering about 10% of the area, under an
  # understorey 1 to 3 m high: the terrain rests on the understorey, about
  # 2 m too high, and every criterion passes. This is the limitation the
  # correction of 8 December 2026 states.
  g10 <- hainan_synthetic_plot(0.6, 0.1, side = 50, crown_density = 15,
                               understorey_density = 5, seed = 3)
  r <- hainan_terrain_plot(g10$las)
  err <- abs(g10$las@data$Z - r$hag - g10$terrain)
  expect_gt(stats::quantile(err, 0.95), 1)
  expect_true(r$criteria$geometric_ok)
  # Criterion 5 sees it: the scored trees' lowest labelled points (crown
  # bases here) lie far above this terrain.
  tt <- hainan_reference_trees(g10$las@data$X, g10$las@data$Y, g10$labels)
  r5 <- hainan_terrain_plot(g10$las, g10$labels, tt$tree_id[tt$scored])$criteria
  expect_false(r5$c5_labels); expect_false(r5$usable)
  expect_gt(r5$label_median, 2)
  # At 52 degrees the declared run misses ground over whole cells and
  # criterion 1 rejects the plot; criterion 2 does not react.
  s52 <- hainan_synthetic_plot(1.3, NA, side = 60, crown_density = 15,
                               understorey_density = 5, seed = 4)
  r52 <- hainan_terrain_plot(s52$las)$criteria
  expect_false(r52$c1_coverage)
  expect_true(r52$c2_below)
  expect_false(r52$usable)
})

test_that("criterion 5 admits stems reaching correct terrain and rejects a cloth on understorey", {
  run5 <- function(...) {
    syn <- hainan_synthetic_plot(side = 48, crown_density = 15, understorey_density = 5, ...)
    tt <- hainan_reference_trees(syn$las@data$X, syn$las@data$Y, syn$labels)
    hainan_terrain_plot(syn$las, syn$labels, tt$tree_id[tt$scored])$criteria
  }
  ok <- run5(slope = 0.6, stem_from = 0, seed = 21)
  expect_true(ok$c5_labels); expect_true(ok$usable)
  expect_gte(ok$label_within, HAINAN_TERRAIN$label_share)
  # No ground returns, stems to the ground: the terrain sits on the
  # understorey and the stem bases lie below it.
  no <- run5(slope = 0.6, ground_density = 0, stem_from = 0, seed = 22)
  expect_true(no$geometric_ok); expect_false(no$c5_labels)
  expect_lt(no$label_median, -0.25)
  # No returns near the ground: stems seen only from 5 m, understorey 2 to 6 m.
  hi <- run5(slope = 0.6, ground_density = 0, stem_from = 5, understorey = c(2, 6), seed = 23)
  expect_false(hi$c5_labels); expect_gt(hi$label_median, 0.5)
})

test_that("criterion 5 reads each scored tree's lowest point and applies the declared rule", {
  z <- c(10, 5, 7, 20, 3, 4); hag <- c(9, 0.2, 2, 19, -0.1, 1)
  lab <- c(1, 1, 1, 2, 2, -1)
  lh <- hainan_lowest_heights(z, hag, lab, c(1, 2))
  expect_equal(lh$height, c(0.2, -0.1))                 # tree 1 at z 5, tree 2 at z 3
  expect_error(hainan_lowest_heights(z, hag, lab, c(1, 2, 9)), "no labelled point")
  ck <- hainan_label_check(data.frame(tree_id = 1:10, height = c(rep(0.1, 8), -2, 3)))
  expect_equal(ck$label_within, 0.8); expect_true(ck$c5_labels)
  ck2 <- hainan_label_check(data.frame(tree_id = 1:10, height = c(rep(0.1, 7), -2, 3, 3)))
  expect_false(ck2$c5_labels)                           # 70% within the window
  ck3 <- hainan_label_check(data.frame(tree_id = 1:10, height = rep(0.8, 10)))
  expect_false(ck3$c5_labels)                           # all within, median above 0.5
})
