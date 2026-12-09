# Unit tests for the host side of the MA-TreeSeg pilot (scripts/ma_treeseg_pilot.R):
# its arguments, the eight cells, the bars of criteria 2 to 4 against the
# protocol's numbers, each convention's origin, the labels joined back to the
# source points in any order, the trunk candidates in the plot core, the four
# criteria on synthetic counts with the decision sentence (a failed cell, a go
# that rests on a cell that fell back, a dry run), the stored results files'
# digest check, and a dry run's output refused in a real scoring. The script is
# sourced into its own environment, which defines its functions without running
# it (guarded by `if (sys.nframe() == 0L) run_main()`). No model, no container.
MP <- new.env()
source(file.path("..", "..", "scripts", "ma_treeseg_pilot.R"), local = MP)

test_that("arguments are KEY=VALUE with known keys only", {
  A <- MP$mtp_args(c("STAGE=score", "OUT=/x/y", "DRYRUN=1"))
  expect_identical(A[["STAGE"]], "score")
  expect_identical(A[["OUT"]], "/x/y")
  expect_null(A[["SRC"]])
  expect_error(MP$mtp_args("STAGE"), "KEY=VALUE")
  expect_error(MP$mtp_args(c("STAGE=score", "OUTDIR=1")), "unknown argument OUTDIR=")
  expect_error(MP$mtp_args(c("STAGE=score", "OUT=a", "OUT=b")), "given twice")
  expect_error(MP$mtp_args("STAGE=run"), "STAGE= is prepare, standin or score")
  expect_error(MP$mtp_args(c("STAGE=score", "DRYRUN=yes")), "DRYRUN= is 1 or 0")
})

test_that("the eight cells pair each plot and rung with both conventions", {
  ce <- MP$mtp_cells()
  expect_equal(nrow(ce), 8L)
  expect_setequal(ce$plot, c("SOAP_031", "WREF_002"))
  expect_true(all(ce$clip[ce$convention == "primary"] == "normalized"))
  expect_true(all(ce$clip[ce$convention == "secondary"] == "rawground"))
  expect_equal(anyDuplicated(ce$cell), 0L)
})

test_that("the bars equal the protocol's numbers", {
  s <- MP$MTP_STORED
  for (p in MP$MTP_PLOTS$plot) {
    t <- MP$mtp_thresholds(MP$MTP_PLOTS$n_ref[MP$MTP_PLOTS$plot == p],
                           s$segmentanytree[s$plot == p & s$rung == "native"],
                           s$forestformer3d[s$plot == p & s$rung == "native"],
                           s$forestformer3d[s$plot == p & s$rung == "2"])
    want <- MP$MTP_THRESHOLDS[MP$MTP_THRESHOLDS$plot == p, ]
    expect_identical(t, c(trunk = want$trunk, native = want$native, rung2 = want$rung2))
  }
  expect_equal(MP$mtp_thresholds(5, 0, 0, 0), c(trunk = 1L, native = 1L, rung2 = 1L))
})

test_that("each convention has its origin", {
  z <- c(1100.4, 1098.2, 1130)
  expect_equal(MP$mtp_origin("primary", 100, 200, 20, 25, z), c(x = 55, y = 155, z = 0))
  expect_equal(MP$mtp_origin("secondary", 100, 200, 10, 25, z), c(x = 65, y = 165, z = 1098.2))
})

test_that("labels return to their source points exactly, whatever their order", {
  pts <- MP$mtp_points(runif(50), runif(50), runif(50))
  lab <- data.frame(source_index = rev(pts$source_index),
                    instance = c(NA, rev(pts$source_index)[-1] %% 4L))
  j <- MP$mtp_join_labels(pts, lab)
  expect_identical(j$source_index, pts$source_index)
  want <- ifelse(pts$source_index == 49L, NA_integer_, as.integer(pts$source_index %% 4L))
  expect_identical(as.integer(j$instance), want)
  expect_error(MP$mtp_join_labels(pts, lab[-1, ]), "cover the source points")
  expect_error(MP$mtp_join_labels(pts, rbind(lab[-1, ], lab[2, ])), "labelled twice")
})

test_that("trunk candidates need points and the plot core", {
  base <- data.frame(id = 1:4, x = c(45, 45, 10, 45), y = c(45, 45, 45, 46))
  tc <- MP$mtp_trunk_candidates(base, c(x = 1000, y = 2000), c(1L, 1L, 3L, NA, 4L),
                                cx = 1045, cy = 2045, core_half = 20)
  expect_equal(unname(tc), c(4L, 3L, 2L))       # id 2 has no point; id 3 is outside
  expect_equal(unname(MP$mtp_trunk_candidates(NULL, c(x = 0, y = 0), 1L, 0, 0, 1)), c(0L, 0L, 0L))
})

crit_rows <- function(tp = c(13L, 10L, 8L, 6L), trunk = c(4L, NA, 7L, NA),
                      status = rep("ok", 4), path = rep("sam", 4))
  data.frame(plot = rep(c("SOAP_031", "WREF_002"), each = 2), rung = rep(c("native", "2"), 2),
             status = status, path = path, TP = tp, trunk_in_core = trunk,
             stringsAsFactors = FALSE)

test_that("the criteria are met exactly at the bars", {
  r <- MP$mtp_criteria(crit_rows(), MP$MTP_THRESHOLDS)
  expect_true(r$go)
  expect_identical(vapply(r$criteria, `[[`, "", "status"), rep("met", 4))
  s <- MP$mtp_decision_sentence(r)
  expect_match(s, "^Go, read on the four primary cells \\(heights above ground\\): criterion 1")
  expect_false(grepl("fell back", s))
  r <- MP$mtp_criteria(crit_rows(tp = c(12L, 10L, 8L, 6L)), MP$MTP_THRESHOLDS)
  expect_false(r$go)
  expect_match(MP$mtp_decision_sentence(r),
               "^No-go, .*criterion 3 \\(matched stems at native density\\) not met: SOAP_031 12 \\(at least 13\\)")
  r <- MP$mtp_criteria(crit_rows(trunk = c(3L, NA, 7L, NA)), MP$MTP_THRESHOLDS)
  expect_match(MP$mtp_decision_sentence(r), "criterion 2 .* not met: SOAP_031 3 \\(at least 4\\)")
})

test_that("a cell that did not run fails criterion 1 and leaves the others not assessable", {
  r <- MP$mtp_criteria(crit_rows(status = c("ok", "error", "ok", "error"),
                                 tp = c(13L, NA, 8L, NA)), MP$MTP_THRESHOLDS)
  st <- vapply(r$criteria, `[[`, "", "status")
  expect_identical(st, c("not met", "met", "met", "not assessable"))
  expect_false(r$go)
  expect_match(r$criteria[[1]]$detail, "ended with an error on SOAP_031 2 points/m2 and WREF_002 2 points/m2")
  expect_match(r$criteria[[4]]$detail, "SOAP_031 has no value \\(the routine did not run\\)")
  s <- MP$mtp_decision_sentence(r)
  expect_match(s, "^No-go, .*criterion 1 \\(the routine runs on all four cells\\) not met: ")
  expect_match(s, "criterion 4 \\(matched stems at the 2 points/m2 rung\\) not assessable: ")
  # A plot that ran and fails makes the criterion not met, whatever the other.
  r <- MP$mtp_criteria(crit_rows(status = c("ok", "error", "ok", "ok"), tp = c(13L, NA, 8L, 5L)),
                       MP$MTP_THRESHOLDS)
  expect_identical(r$criteria[[4]]$status, "not met")
  expect_error(MP$mtp_criteria(crit_rows()[-1, ], MP$MTP_THRESHOLDS), "four primary cells")
})

test_that("a go that rests on a cell that fell back says so; a dry run decides nothing", {
  r <- MP$mtp_criteria(crit_rows(path = c("sam", "hdbscan_fallback", "sam", "sam")),
                       MP$MTP_THRESHOLDS)
  expect_true(r$go)
  expect_match(MP$mtp_decision_sentence(r),
               "This go rests on cells where the routine fell back to HDBSCAN: SOAP_031 2\\.")
  expect_match(MP$mtp_decision_sentence(r, dryrun = TRUE), "^DRY RUN .* decides nothing\\. Go,")
})

test_that("stored results files are checked against the protocol's digests", {
  d <- file.path(tempfile("mtp"), "neon"); dir.create(file.path(d, "SOAP"), recursive = TRUE)
  dir.create(file.path(d, "WREF"))
  for (f in names(MP$MTP_RESULTS_SHA))
    write.csv(data.frame(plot = "SOAP_031", rung = "native", n_det = 1, TP = 1, tp_core = 1,
                         recall = 0, precision = 0), file.path(d, f), row.names = FALSE)
  expect_error(MP$mtp_stored(d), "has SHA-256 .* not the protocol's")
})

test_that("a dry run's output is refused in a real scoring, and the reverse", {
  cd <- tempfile("cell"); dir.create(file.path(cd, "out"), recursive = TRUE)
  jsonlite::write_json(list(cell = "SOAP_031_native_primary", plot = "SOAP_031", rung = "native",
                            convention = "primary", n_points = 3),
                       file.path(cd, "cell.json"), auto_unbox = TRUE)
  jsonlite::write_json(list(stand_in = TRUE, status = "ok", input_sha256 = "x"),
                       file.path(cd, "out", "run.json"), auto_unbox = TRUE)
  stems <- data.frame(E = 1, N = 1)
  expect_error(MP$mtp_score_cell(cd, stems, tempdir(), dryrun = FALSE),
               "a stand-in output in a real run")
  jsonlite::write_json(list(stand_in = FALSE, status = "ok", input_sha256 = "x"),
                       file.path(cd, "out", "run.json"), auto_unbox = TRUE)
  expect_error(MP$mtp_score_cell(cd, stems, tempdir(), dryrun = TRUE),
               "a real run's output in a dry run")
  file.remove(file.path(cd, "out", "run.json"))
  expect_identical(MP$mtp_score_cell(cd, stems, tempdir(), dryrun = FALSE)$status, "not run")
})

test_that("a real run's record must name the pinned checkpoints and the committed runner", {
  cd <- tempfile("cell"); dir.create(cd)
  cell <- list(cell = "SOAP_031_native_primary")
  pins <- jsonlite::read_json(file.path("..", "..", "gpu", "ma-treeseg-sm120", "pins.json"))
  run <- list(model_sha256 = paste(rep("0", 64), collapse = ""), sam_sha256 = pins$sam$sha256)
  expect_error(MP$mtp_check_run(cell, run, cd), "model_sha256 differs from the committed one")
  run$model_sha256 <- pins$model$sha256
  run$runner_sha256 <- "x"
  expect_error(MP$mtp_check_run(cell, run, cd), "runner_sha256 differs")
})

test_that("a cell that was not run or was refused stops the scoring", {
  for (st in c("not run", "refused")) {
    rows <- crit_rows(status = c("ok", st, "ok", "ok"))
    expect_error(MP$mtp_criteria(rows, MP$MTP_THRESHOLDS), paste("scoring refused: SOAP_031 2 is", st))
    expect_error(MP$mtp_assert_scorable(cbind(cell = paste(rows$plot, rows$rung), rows)),
                 paste("SOAP_031 2 is", st))
  }
  expect_true(MP$mtp_assert_scorable(crit_rows(status = c("ok", "error", "ok", "error"))))
})

test_that("code copies are checked on the host against the listing, with no bytecode", {
  d <- tempfile("mtp"); rel <- file.path(d, "release"); run <- file.path(d, "run")
  dir.create(rel, recursive = TRUE)
  files <- c("a.py" = "x = 1\n", "configs/t.yaml" = "k: 1\n")
  sha_text <- function(t) digest::digest(t, algo = "sha256", serialize = FALSE)
  listing <- data.frame(path = paste0("P/", c(names(files), "README.md", "__pycache__/a.cpython-39.pyc")),
                        bytes = 1, sha256 = c(vapply(files, sha_text, ""), "r", "b"))
  write.csv(listing, file.path(rel, "listing.csv"), row.names = FALSE)
  pins <- list(listing = list(name = "listing.csv",
                              sha256 = digest::digest(file = file.path(rel, "listing.csv"), algo = "sha256")),
               code_prefix = "P/")
  w <- file.path(run, "cells", "c1", "out", "work")
  for (f in names(files)) { dir.create(dirname(file.path(w, f)), recursive = TRUE, showWarnings = FALSE)
    writeLines(sub("\n$", "", files[[f]]), file.path(w, f)) }
  dir.create(file.path(w, "output")); writeLines("o", file.path(w, "output", "x.npz"))
  expect_equal(length(MP$mtp_check_code_copies(run, rel, pins)), 1L)
  dir.create(file.path(w, "output", "__pycache__"))
  expect_error(MP$mtp_check_code_copies(run, rel, pins), "bytecode")
  unlink(file.path(w, "output", "__pycache__"), recursive = TRUE)
  writeLines("x = 2", file.path(w, "a.py"))
  expect_error(MP$mtp_check_code_copies(run, rel, pins), "differs from the listing")
  writeLines("x = 1", file.path(w, "a.py")); writeLines("y", file.path(w, "extra.py"))
  expect_error(MP$mtp_check_code_copies(run, rel, pins), "files differ from the listing")
  pins$listing$sha256 <- "0"
  expect_error(MP$mtp_check_code_copies(run, rel, pins), "listing does not match its pin")
})

test_that("checkpoints are hashed on the host against their pins", {
  d <- tempfile("mtp"); rel <- file.path(d, "rel"); sam <- file.path(d, "sam")
  mdir <- file.path(rel, "data_pth_and_demo", "data_pth_and_demo", "data_pth_and_demo")
  dir.create(mdir, recursive = TRUE); dir.create(sam)
  writeLines("m", file.path(mdir, "M.pth")); writeLines("s", file.path(sam, "S.pth"))
  h <- function(f) digest::digest(file = f, algo = "sha256")
  pins <- list(model = list(name = "M.pth", sha256 = h(file.path(mdir, "M.pth"))),
               sam = list(name = "S.pth", sha256 = h(file.path(sam, "S.pth"))))
  expect_equal(unname(MP$mtp_check_checkpoints(rel, sam, pins)), c(pins$model$sha256, pins$sam$sha256))
  pins$sam$sha256 <- "0"
  expect_error(MP$mtp_check_checkpoints(rel, sam, pins), "S.pth does not match its pin")
})

PR <- new.env()
source(file.path("..", "..", "scripts", "ma_treeseg_post_run.R"), local = PR)

test_that("the post-run label counts join the calls to the ground class by source point", {
  cls <- c(2L, 2L, 1L, 5L, 2L)
  flags <- data.frame(source_index = c(4L, 0L, 1L, 2L, 3L), called_tree = c(1L, 1L, 0L, 1L, 1L))
  k <- PR$mpr_label_counts(cls, flags)
  expect_equal(unname(k), c(5L, 3L, 2L, 4L, 2L))   # points, ground, not ground, tree, ground called tree
  expect_error(PR$mpr_label_counts(cls, flags[-1, ]), "cover the clip's points")
  expect_error(PR$mpr_args("OUTDIR=x"), "unknown argument OUTDIR=")
})
