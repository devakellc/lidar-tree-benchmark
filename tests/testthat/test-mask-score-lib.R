# Unit tests for the shared crown-mask scorer (scripts/mask_score_lib.R): rows
# excluded from both sides, 0 and NA as unassigned, per-class counts, the tie
# rule (prediction number, then tree number), the overlap table, splits and
# merges by the majority definition, scored trees without rows kept in every
# denominator, F1 of 0 without a true positive, the instance filter, a plot
# reconciled by hand with excluded rows under both overlap choices, pooling,
# intervals and paired comparisons with their guards, and the refusals. The
# reviewer's cases B, C, D, F, G, H, K, M and N of 8 December 2026 are marked.
# The Hainan wrappers are tested in test-hainan-compare.R. Synthetic labels
# only.
suppressMessages(library(data.table))
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_score_lib.R"), local = TRUE)

# A plot scored with nothing excluded and nothing ignored, for short cases.
sc <- function(pred, ref, scored, ignored = integer(), ...)
  mask_score_plot(pred, ref, scored, ignored, excluded = rep(FALSE, length(ref)), ...)

## ---- a plot with excluded rows -----------------------------------------------------------------
# 32 rows. Tree 1 (scored, live): rows 1-10, rows 9-10 excluded. Tree 2
# (scored, snag): rows 11-16. Tree 3 (scored, live): rows 17-20. Tree 4
# (ignored): rows 21-25. Unlabelled: rows 26-32, rows 31-32 excluded.
# Predictions: 1 on rows 1-8 and the excluded rows 31-32; 5 only on the
# excluded rows 9-10; 2 on rows 11-13 and the unlabelled rows 26-28; 3 on
# tree 4; 4 on the unlabelled rows 29-30. Rows 14-20 are unassigned (0).
EX <- local({
  ref <- c(rep(1, 10), rep(2, 6), rep(3, 4), rep(4, 5), rep(0, 7))
  pred <- c(rep(1, 8), 5, 5, 2, 2, 2, rep(0, 7), rep(3, 5), 2, 2, 2, 4, 4, 1, 1)
  excluded <- seq_along(ref) %in% c(9, 10, 31, 32)
  list(ref = ref, pred = pred, excluded = excluded,
       classes = data.frame(tree_id = c(1, 2, 3), class = c("live", "snag", "live")))
})
score_ex <- function(unlabelled, excluded = EX$excluded)
  mask_score_plot(EX$pred, EX$ref, scored = c(1, 2, 3), ignored = 4, excluded = excluded,
                  unlabelled = unlabelled, classes = EX$classes)

test_that("a plot with excluded rows reconciles by hand, -1 rows kept in overlaps", {
  s <- score_ex("keep"); r <- s$row
  expect_equal(c(r$n_rows, r$n_excluded, r$n_points, r$n_unlabelled), c(32L, 4L, 28L, 5L))
  # Prediction 5 lies wholly on excluded rows and vanishes.
  expect_equal(s$predictions$pred_id, 1:4)
  expect_equal(c(r$TP, r$FP, r$FN, r$matched_ignored, r$left_out), c(1L, 0L, 2L, 1L, 2L))
  expect_equal(s$predictions$iou[1], 1)
  expect_equal(s$overlap$iou[s$overlap$pred_id == 2], 3 / 9)
  expect_equal(s$predictions$status, c("tp", "left_out", "matched_ignored", "left_out"))
  expect_equal(c(r$left_out_points, r$left_out_unlabelled_points), c(8L, 5L))
  expect_equal(r$sum_iou, 1)
  expect_equal(r$coverage, (1 + 3 / 9 + 0) / 3)
  expect_equal(r$F1, 2 * 1 / (2 * 1 + 0 + 2))
  expect_equal(r$FP_all, 2L)
  expect_equal(r$F1_all, 2 / (2 + 2 + 2))
  pc <- s$per_class
  expect_equal(pc$class, c("live", "snag"))
  expect_equal(c(pc$n, pc$TP, pc$FN), c(2L, 1L, 1L, 0L, 1L, 1L))
  expect_equal(pc$sum_maxiou, c(1, 3 / 9))
})

test_that("dropping -1 rows from overlaps lets prediction 2 match tree 2", {
  s <- score_ex("drop"); r <- s$row
  expect_equal(c(r$TP, r$FP, r$FN, r$matched_ignored, r$left_out), c(2L, 0L, 1L, 1L, 1L))
  expect_equal(s$overlap$iou[s$overlap$pred_id == 2], 0.5)
  expect_equal(r$sum_iou, 1.5)
  expect_equal(r$coverage, (1 + 0.5 + 0) / 3)
  expect_equal(s$per_class$TP, c(1L, 1L))
})

test_that("excluded rows are removed from both sides", {
  s <- score_ex("keep", excluded = rep(FALSE, 32))
  expect_equal(s$row$n_excluded, 0L)
  expect_equal(s$overlap$iou[s$overlap$pred_id == 1], 8 / 12)
  expect_equal(s$predictions$status[s$predictions$pred_id == 5], "fp")
  e <- score_ex("keep")
  expect_equal(e$trees$n_points[e$trees$tree_id == 1], 8L)
  expect_equal(e$predictions$n_points[1], 8L)
})

test_that("0 and NA both mean unassigned or unlabelled", {
  a <- score_ex("keep")
  pred <- EX$pred; pred[pred == 0] <- NA
  ref <- EX$ref; ref[ref == 0] <- NA
  b <- mask_score_plot(pred, ref, c(1, 2, 3), 4, EX$excluded, "keep", EX$classes)
  expect_equal(b$row, a$row)
})

test_that("equal overlaps go to the lower prediction, then the lower tree (case B)", {
  s <- sc(c(5, 5, 3, 3), c(1, 1, 1, 1), scored = 1)
  expect_equal(s$predictions$status, c("tp", "fp"))
  expect_equal(s$predictions$pred_id[s$predictions$status == "tp"], 3L)
  s2 <- sc(c(7, 7, 7, 7), c(6, 6, 2, 2), scored = c(2, 6))
  expect_equal(s2$predictions$ref_id, 2L)
  # Case B: an IoU of exactly 0.5 with a scored and an ignored tree goes to the
  # lower tree number, whichever role it has.
  b1 <- sc(rep(1, 8), c(rep(5, 4), rep(3, 4)), scored = 5, ignored = 3)
  expect_equal(c(b1$row$TP, b1$row$FN, b1$row$matched_ignored), c(0L, 1L, 1L))
  b2 <- sc(rep(1, 8), c(rep(3, 4), rep(5, 4)), scored = 3, ignored = 5)
  expect_equal(c(b2$row$TP, b2$row$FN, b2$row$matched_ignored), c(1L, 0L, 0L))
})

test_that("F1 is 0, not missing, without a true positive (case C)", {
  ref <- c(rep(1, 10), rep(2, 10))
  pred <- c(rep(1, 4), rep(2, 4), rep(3, 4), rep(4, 4), rep(5, 4))
  s <- sc(pred, ref, scored = c(1, 2))
  expect_equal(c(s$row$TP, s$row$FP, s$row$FN), c(0L, 5L, 2L))
  expect_equal(s$row$F1, 0)
  expect_equal(s$row$precision, 0)
  expect_equal(s$row$RQ, 0)
  good <- sc(ref, ref, scored = c(1, 2))$row
  rows <- rbind(cbind(method = "a", plot = c("p1", "p2"), rbind(good, good)),
                cbind(method = "b", plot = c("p1", "p2"), rbind(good, s$row)))
  pr <- mask_paired(rows, "a", "b", "F1", B = 50L, seed = 1L, plots = c("p1", "p2"))
  expect_equal(pr$summary$pooled_a, 1)
  expect_equal(pr$summary$pooled_b, 2 * 2 / (2 * 2 + 5 + 2))
  # With no prediction at all F1 is 0 and precision is undefined.
  e <- sc(rep(0, 20), ref, scored = c(1, 2))
  expect_equal(e$row$F1, 0)
  expect_true(is.na(e$row$precision))
})

test_that("a commission share of exactly one half is left out (case D)", {
  ref <- c(rep(1, 10), rep(NA, 10)); pred <- c(rep(1, 3), rep(2, 2), rep(0, 5), rep(2, 2), rep(0, 8))
  s <- sc(pred, ref, scored = 1)
  expect_equal(s$predictions$scored_share[2], 0.5)
  expect_equal(s$predictions$status[2], "left_out")
})

test_that("a scored tree without rows stays in every denominator (case F)", {
  ref <- c(rep(1, 10), rep(2, 10)); pred <- c(rep(1, 10), rep(0, 10))
  ex <- c(rep(FALSE, 10), rep(TRUE, 10))
  s <- mask_score_plot(pred, ref, scored = c(1, 2), ignored = integer(), excluded = ex)
  expect_equal(c(s$row$n_scored, s$row$n_scored_absent, s$row$TP, s$row$FN), c(2L, 1L, 1L, 1L))
  expect_equal(s$row$recall, 0.5)
  expect_equal(s$row$coverage, 0.5)
  t2 <- s$trees[s$trees$tree_id == 2, ]
  expect_true(t2$absent); expect_equal(t2$status, "fn"); expect_equal(t2$max_iou, 0)
  expect_equal(t2$n_points, 0L)
  expect_equal(s$splits$trees$category[s$splits$trees$tree_id == 2], "missed")
  # A listed tree absent from the reference altogether counts the same way.
  a <- sc(c(1, 1, 0), c(1, 1, 0), scored = c(1, 9), ignored = 8)
  expect_equal(c(a$row$n_scored, a$row$n_scored_absent, a$row$n_ignored_absent, a$row$FN),
               c(2L, 1L, 1L, 1L))
})

test_that("the overlap table lists every shared pair", {
  ref <- c(rep(1, 10), rep(2, 10), rep(3, 10), rep(4, 3))
  pred <- c(rep(1, 5), rep(2, 5), rep(3, 4), rep(0, 6), rep(3, 4), rep(0, 6), 3, 0, 0)
  s <- sc(pred, ref, scored = 1:3, ignored = 4)
  o <- s$overlap
  expect_equal(o$pred_id, c(1L, 2L, 3L, 3L, 3L))
  expect_equal(o$ref_id, c(1L, 1L, 2L, 3L, 4L))
  expect_equal(o$inter, c(5L, 5L, 4L, 4L, 1L))
  expect_equal(o$role, c("scored", "scored", "scored", "scored", "ignored"))
  expect_equal(o$matched, c(TRUE, FALSE, FALSE, FALSE, FALSE))
})

test_that("splits and merges follow the majority definition", {
  ref <- c(rep(1, 10), rep(2, 10), rep(3, 10), rep(4, 10), rep(5, 10))
  pred <- c(rep(1, 6), rep(2, 3), 0,          # tree 1: 6 + 3 of 10 -> single
            rep(3, 3), rep(4, 3), rep(5, 3), 0,  # tree 2: 3 + 3 + 3 -> split
            rep(6, 4), rep(0, 6),             # tree 3: 4 of 10 -> missed
            rep(7, 6), rep(0, 4),             # tree 4: 6 of 10 by prediction 7 ...
            rep(7, 6), rep(0, 4))             # tree 5: ... which also holds 6: merged
  s <- sc(pred, ref, scored = 1:5)
  sp <- s$splits
  expect_equal(sp$trees$category, c("single", "split", "missed", "merged", "merged"))
  expect_equal(c(sp$n_single, sp$n_split, sp$n_missed, sp$n_merged), c(1L, 1L, 1L, 2L))
  expect_equal(sp$trees$held_max, c(0.6, 0.3, 0.4, 0.6, 0.6))
  expect_equal(sp$trees$held_total, c(0.9, 0.9, 0.4, 0.6, 0.6))
  # Held 5 / 5: no prediction holds more than half; together they do.
  s2 <- sc(c(rep(1, 5), rep(2, 5)), rep(1, 10), scored = 1)
  expect_equal(s2$splits$trees$category, "split")
  # Holding more than half of an ignored tree does not make a merge.
  s3 <- sc(rep(1, 20), c(rep(1, 10), rep(2, 10)), scored = 1, ignored = 2)
  expect_equal(s3$splits$trees$category, "single")
})

test_that("the instance filter unassigns small and flat predictions before matching", {
  ref <- c(rep(1, 50), rep(2, 30), rep(3, 50))
  pred <- c(rep(1, 50), rep(2, 30), rep(3, 50))
  z <- c(seq(0, 10, length.out = 50), seq(0, 10, length.out = 30), rep(5, 50) + (1:50) / 100)
  # Prediction 2 has 30 rows (under 40); prediction 3 spans 0.49 m (under 1.5 m).
  f <- sc(pred, ref, scored = 1:3, z = z, min_points = 40, min_extent = 1.5)
  expect_equal(c(f$row$n_pred_filtered, f$row$TP, f$row$FN), c(2L, 1L, 2L))
  expect_equal(c(f$row$filter_min_points, f$row$filter_min_extent), c(40, 1.5))
  n <- sc(pred, ref, scored = 1:3)
  expect_equal(c(n$row$n_pred_filtered, n$row$TP), c(0L, 3L))
  expect_equal(mask_filtered_ids(pred, z, 40, 1.5), c(2L, 3L))
  # The filter judges all of a prediction's rows, before exclusion.
  ex <- c(rep(FALSE, 50), rep(TRUE, 10), rep(FALSE, 70))
  fe <- mask_score_plot(pred, ref, 1:3, integer(), ex, z = z, min_points = 25, min_extent = 1.5)
  expect_equal(fe$row$n_pred_filtered, 1L)               # 2 keeps its 30 rows; 3 is flat
  expect_error(sc(pred, ref, 1:3, min_points = 40), "one z per row")
})

test_that("per-class tables pool by summing", {
  pc <- mask_pool_classes(rbind(score_ex("keep")$per_class, score_ex("drop")$per_class))
  expect_equal(pc$class, c("live", "snag"))
  expect_equal(pc$n, c(4L, 2L))
  expect_equal(pc$recall, c(0.5, 0.5))
  expect_equal(pc$coverage, c(2 / 4, (3 / 9 + 0.5) / 2))
})

test_that("pooling needs the declared plots, one method and one setting (case G)", {
  good <- sc(c(rep(1, 10), rep(2, 10)), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  rows <- cbind(plot = c("a", "b"), rbind(score_ex("keep")$row, score_ex("keep")$row))
  pl <- mask_pool(rows, c("a", "b"))
  expect_equal(c(pl$n_excluded, pl$n_rows, pl$TP, pl$left_out), c(8, 64, 2, 4))
  expect_equal(pl$F1, 2 * 2 / (2 * 2 + 0 + 4))
  expect_error(mask_pool(rows), "declare the plots")
  expect_error(mask_pool(rows, c("a", "b", "c")), "declared plots")
  r1 <- cbind(method = "a", plot = "p1", good); r2 <- cbind(method = "b", plot = "p2", good)
  expect_error(mask_pool(rbind(r1, r2), c("p1", "p2")), "more than one method")
  v <- cbind(variant = c("x", "y"), plot = c("p1", "p2"), rbind(good, good))
  expect_error(mask_pool(v, c("p1", "p2")), "more than one variant")
  expect_error(mask_pool(rows[, setdiff(names(rows), "n_excluded")], c("a", "b")), "lack")
})

test_that("a paired comparison refuses different settings (case H)", {
  ref <- c(rep(1, 10), rep(NA, 4)); pred <- rep(1, 14)
  gd <- sc(pred, ref, scored = 1, unlabelled = "drop")$row
  gk <- sc(pred, ref, scored = 1, unlabelled = "keep")$row
  rows <- rbind(cbind(method = "a", plot = c("p1", "p2"), rbind(gd, gd)),
                cbind(method = "b", plot = c("p1", "p2"), rbind(gk, gk)))
  expect_error(mask_paired(rows, "a", "b", "F1", B = 10L, seed = 1L, plots = c("p1", "p2")),
               "more than one unlabelled")
  z <- seq(0, 3, length.out = 14)
  gf <- sc(pred, ref, scored = 1, z = z, min_points = 5, min_extent = 1)$row
  rows2 <- rbind(cbind(method = "a", plot = c("p1", "p2"), rbind(gd, gd)),
                 cbind(method = "b", plot = c("p1", "p2"), rbind(gf, gf)))
  expect_error(mask_paired(rows2, "a", "b", "F1", B = 10L, seed = 1L, plots = c("p1", "p2")),
               "more than one filter_min_points")
  expect_error(mask_paired(rows, "a", "b", "F1", plots = c("p1", "p2")), "declare the number")
})

test_that("intervals need declared draws, keep every draw, and support coverage (case N)", {
  good <- sc(c(rep(1, 10), rep(2, 10)), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  bad <- sc(rep(0, 20), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  rows <- rbind(cbind(plot = "p1", good), cbind(plot = "p2", bad), cbind(plot = "p3", bad))
  P3 <- c("p1", "p2", "p3")
  iv <- mask_pooled_interval(rows, "F1", B = 500L, seed = 7L, plots = P3)
  expect_equal(iv$estimate, 2 * 2 / (2 * 2 + 0 + 4))
  expect_equal(iv$lo, 0)                     # draws of only the failed plots give F1 0
  expect_equal(iv$hi, 1)
  for (m in c("coverage", "recall")) {
    w <- mask_pooled_interval(rows, m, B = 200L, seed = 7L, plots = P3)
    expect_true(w$lo <= w$estimate && w$estimate <= w$hi)
  }
  # Precision is undefined in draws of only the failed plots: the interval stops.
  expect_error(mask_pooled_interval(rows, "precision", B = 500L, seed = 7L, plots = P3),
               "undefined in")
  expect_error(mask_pooled_interval(rows, "F1", plots = P3), "declare the number")
  expect_error(mask_pooled_interval(rows, "F1", B = 10L, plots = P3), "declare the number")
})

test_that("the sign-flip test is exact over all patterns", {
  good <- sc(c(rep(1, 10), rep(2, 10)), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  mk <- function(d) do.call(rbind, lapply(seq_along(d), function(i) {
    a <- good; b <- good; a$F1 <- 0.5 + d[i]; b$F1 <- 0.5
    rbind(cbind(method = "a", plot = paste0("p", i), a),
          cbind(method = "b", plot = paste0("p", i), b)) }))
  pp <- paste0("p", 1:6)
  expect_equal(mask_paired(mk(rep(0.1, 6)), "a", "b", "F1", 20L, 1L, pp)$summary$p_signflip,
               2 / 64)
  expect_gt(mask_paired(mk(c(rep(0.1, 5), -0.05)), "a", "b", "F1", 20L, 1L, pp)$summary$p_signflip,
            2 / 64)
})

test_that("the scorer refuses inputs that would let it pass on nothing (cases K, M)", {
  expect_error(sc(integer(), integer(), 1), "labels no row")
  expect_error(sc(1:3, 1:2, 1), "labels 3 rows")
  expect_error(mask_score_plot(c(1, 1), c(1, 1), 1, integer(), c(TRUE, TRUE)), "every row")
  expect_error(mask_score_plot(c(1, 1), c(1, 1), 1, integer(), c(TRUE, NA)), "one TRUE or FALSE")
  expect_error(mask_score_plot(c(1, 1), c(1, 1), 1, integer(), TRUE), "one TRUE or FALSE")
  expect_error(mask_score_plot(c(1, 1), c(1, 1), 1, integer()), "excluded")
  expect_error(sc(c(1, 1), c(1, 1), integer()), "no scored tree")
  expect_error(sc(c(1, 1), c(1, 2), 1, ignored = 1), "both scored and ignored")
  expect_error(sc(c(1, 1), c(1, 2), 1), "neither scored nor ignored")
  expect_error(sc(c(1, 1), c(0, 0), 1), "no scored tree has a row")
  expect_error(sc(c(1, 1), c(1, 1), c(1, 1)), "distinct")
  expect_error(sc(c(1, 1), c(1, 1), 1, gate = 0), "gate")
  expect_error(sc(c(1, 1), c(1, 1), 1, share = 1), "share")
  expect_error(sc(c(1, 1), c(1, 1), 1, unlabelled = "ignore"))
  # Case K: labels must be numbers, whole, non-negative, finite and in range.
  expect_error(mask_labels(c("1", "a")), "must be numbers")
  expect_error(mask_labels(factor(c(1, 2))), "must be numbers")
  expect_error(mask_labels(c(1, -1)), "neither 0")
  expect_error(mask_labels(c(1, 2.5)), "neither 0")
  expect_error(mask_labels(c(1, Inf)), "neither 0")
  expect_error(mask_labels(c(1, NaN)), "neither 0")
  expect_error(mask_labels(c(1, 3e9)), "neither 0")
  expect_equal(mask_labels(c(NA, NA)), c(NA_integer_, NA_integer_))
  expect_equal(mask_labels(c(0, 2)), c(NA, 2L))
  # Case M: a tree with two class rows, conflicting or not, is refused.
  expect_error(sc(rep(1, 10), rep(1, 10), 1,
                  classes = data.frame(tree_id = c(1, 1), class = c("live", "snag"))),
               "more than one class")
  expect_error(sc(rep(1, 10), rep(1, 10), 1,
                  classes = data.frame(tree_id = c(1, 1), class = c("live", "live"))),
               "more than one class")
  expect_error(sc(rep(1, 10), rep(1, 10), 1, classes = c(`1` = "live", `1` = "snag")),
               "more than one class")
  expect_error(sc(c(1, 1), c(1, 2), c(1, 2), classes = c(`1` = "live")), "have no class")
})

test_that("intervals leave the caller's random state and generator alone", {
  good <- sc(c(rep(1, 10), rep(2, 10)), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  bad <- sc(rep(0, 20), c(rep(1, 10), rep(2, 10)), scored = c(1, 2))$row
  rows <- rbind(cbind(plot = "p1", good), cbind(plot = "p2", bad), cbind(plot = "p3", bad))
  P3 <- c("p1", "p2", "p3")
  old_kind <- RNGkind()
  RNGkind("L'Ecuyer-CMRG"); set.seed(99); before <- .Random.seed
  a <- mask_pooled_interval(rows, "F1", B = 200L, seed = 7L, plots = P3)
  expect_identical(.Random.seed, before)
  expect_equal(RNGkind()[1], "L'Ecuyer-CMRG")
  # The interval does not depend on the caller's generator.
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  expect_identical(mask_pooled_interval(rows, "F1", B = 200L, seed = 7L, plots = P3), a)
  pr <- rbind(cbind(method = "a", rows), cbind(method = "b", rows))
  set.seed(5); before <- .Random.seed
  invisible(mask_paired(pr, "a", "b", "F1", B = 50L, seed = 3L, plots = P3))
  expect_identical(.Random.seed, before)
  do.call(RNGkind, as.list(old_kind))
})

test_that("per-class pooling refuses inconsistent rows", {
  pc <- score_ex("keep")$per_class
  expect_error(mask_pool_classes(pc[, -2]), "lack n")
  bad <- pc; bad$TP[1] <- 5L
  expect_error(mask_pool_classes(bad), "inconsistent")
  bad <- pc; bad$sum_iou[1] <- NA
  expect_error(mask_pool_classes(bad), "missing")
  twice <- rbind(cbind(plot = "a", pc), cbind(plot = "a", pc))
  expect_error(mask_pool_classes(twice), "twice in one plot")
  mixed <- rbind(cbind(method = "x", plot = "a", pc), cbind(method = "y", plot = "b", pc))
  expect_error(mask_pool_classes(mixed), "more than one method")
  expect_error(mask_pool_classes(pc[0, ]), "nothing to pool")
  ok <- mask_pool_classes(rbind(cbind(plot = "a", pc), cbind(plot = "b", pc)))
  expect_equal(ok$n, c(4L, 2L))
})
