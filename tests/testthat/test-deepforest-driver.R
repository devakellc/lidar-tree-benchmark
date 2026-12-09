source(file.path("..", "..", "scripts", "deepforest_pin_lib.R"), local = TRUE)

# The DeepForest sweep's handling of the runner, with stand-in interpreters
# (shell scripts called as PYTHON) and the driver's own all_boxes(), parsed
# from scripts/detect_deepforest_sweep.R. DeepForest is never run.
PROV <- file.path("..", "..", "docs", "model-provenance.json")
PIN <- df_read_pin(PROV)

stand_in <- function(dir, name, body) {
  f <- file.path(dir, name)
  writeLines(c("#!/bin/sh", body), f)
  Sys.chmod(f, "0755")
  f
}
# A stand-in runner (an Rscript called as PYTHON) that writes the box file
# (its third argument) and, optionally, a model record beside it holding
# `record` and the box file's SHA-256.
writer <- function(dir, name, record = NULL) {
  f <- file.path(dir, name)
  rec <- if (is.null(record)) "NULL" else
    paste(deparse(record), collapse = " ")
  writeLines(c("#!/usr/bin/env Rscript",
               "a <- commandArgs(TRUE); out <- a[3]",
               "writeLines(c('x,y,score,w_m,h_m', '1,2,0.5,3,3'), out)",
               paste0("rec <- ", rec),
               "if (!is.null(rec)) {",
               "  rec$boxes_sha256 <- digest::digest(file = out, algo = 'sha256')",
               "  jsonlite::write_json(rec, sub('[.]csv$', '.model.json', out), auto_unbox = TRUE)",
               "}"), f)
  Sys.chmod(f, "0755")
  f
}

# Evaluates one function definition parsed from this repository's own script
# (the pattern detect_canopyrs_sweep.R uses for plot_chm()); nothing else of
# the file runs.
parse_fun <- function(file, name, env) {
  for (x in parse(file)) {
    lhs <- if (is.call(x) && identical(x[[1]], as.name("<-"))) as.character(x[[2]]) else ""
    if (identical(lhs, name)) { eval(x, env); return(invisible(TRUE)) }
  }
  stop("No definition of ", name, " in ", file)
}

# An environment holding the driver's all_boxes() over a scratch site with one
# 2021 tile, with the real cache contract (neon_check_manifest) and stubs for
# the geometry checks, which need real rasters.
driver_env <- function(python) {
  e <- new.env(parent = environment())
  site <- tempfile("df_site_")
  dir.create(file.path(site, "rgb", "2021"), recursive = TRUE)
  file.create(file.path(site, "rgb", "2021", "2021_SOAP_5_1_2_image.tif"))
  parse_fun(file.path("..", "..", "scripts", "detect_deepforest_sweep.R"), "all_boxes", e)
  parse_fun(file.path("..", "..", "scripts", "neon_spatial_lib.R"), "neon_check_manifest", e)
  assign("nd", site, e); assign("YEAR", "2021", e); assign("PATCH", 400L, e)
  assign("SCORE_THRESH", 0, e); assign("PYTHON", python, e)
  assign("RUNNER", "run_deepforest.py", e); assign("PROVENANCE", PROV, e)
  assign("neon_validate_inputs", function(...) 32611L, e)
  for (f in c("neon_reference_epoch", "neon_validate_acquisition", "neon_validate_files"))
    assign(f, function(...) invisible(TRUE), e)
  assign("neon_year", function(y) as.integer(y), e)
  assign("neon_file_signature", function(f) basename(f), e)
  e
}

test_that("the record's pin is read and an incomplete record is refused", {
  expect_identical(PIN$repo, "https://huggingface.co/weecology/deepforest-tree")
  expect_identical(PIN$revision, "cc21436bc5d572dde8ff5f93c1e71a32f563cace")
  expect_match(PIN$weights_sha256, "^d37a7af0")
  expect_match(PIN$config_sha256, "^[0-9a-f]{64}$")
  rec <- jsonlite::read_json(PROV)
  rec$arms$deepforest$config <- NULL
  f <- tempfile(fileext = ".json"); jsonlite::write_json(rec, f, auto_unbox = TRUE)
  expect_error(df_read_pin(f), "config_sha256")
  expect_error(df_read_pin(tempfile()), "No model provenance record")
  expect_identical(df_record_path("/a/b/t.csv"), "/a/b/t.model.json")
})

test_that("each runner failure stops the tile with its reason", {
  dir <- tempfile("df_bin_"); dir.create(dir)
  out <- file.path(dir, "t.csv")
  run <- function(py) df_run_tile(py, "run_deepforest.py", "t.tif", out, 400L, PIN)
  expect_error(run(stand_in(dir, "refuse", "exit 3")), "refused the model on t.tif \\(status 3\\)")
  expect_error(run(stand_in(dir, "fail", "exit 1")), "failed on t.tif with status 1")
  expect_error(run(stand_in(dir, "silent", "exit 0")), "wrote no box file")
  expect_error(run(writer(dir, "norecord")), "without a model record")
  unlink(out)
  other <- PIN; other$revision <- strrep("f", 40)
  expect_error(run(writer(dir, "other", other)), "model other than")
  unlink(c(out, df_record_path(out)))
  expect_silent(run(writer(dir, "ok", c(PIN, list(written_utc = "x")))))
  expect_true(file.exists(df_record_path(out)))
  # A box file replaced after its record was written is refused.
  writeLines(c("x,y,score,w_m,h_m", "9,9,0.9,3,3"), out)
  expect_error(df_check_record(out, PIN), "does not match the SHA-256 in its record")
})

test_that("the driver stops on a refusal and on any other failure", {
  dir <- tempfile("df_bin_"); dir.create(dir)
  e <- driver_env(stand_in(dir, "refuse", "exit 3"))
  expect_error(e$all_boxes(NULL, NULL), "refused the model on 2021_SOAP_5_1_2_image.tif")
  boxes <- file.path(e$nd, "deepforest_boxes")
  expect_identical(list.files(boxes, "[.]csv$"), character())
  e <- driver_env(stand_in(dir, "fail", "exit 1"))
  expect_error(e$all_boxes(NULL, NULL), "with status 1")
  e <- driver_env(writer(dir, "ok", PIN))
  b <- e$all_boxes(NULL, NULL)
  expect_identical(nrow(b), 1L)
  man <- jsonlite::read_json(file.path(e$nd, "deepforest_boxes", "coordinate_manifest.json"),
                             simplifyVector = TRUE)
  expect_identical(man$model, PIN)
  # A second run reads the cache, checking the record, without the runner.
  e$PYTHON <- stand_in(dir, "never", "exit 1")
  expect_identical(nrow(e$all_boxes(NULL, NULL)), 1L)
  cached <- file.path(e$nd, "deepforest_boxes", "2021_SOAP_5_1_2_image.csv")
  writeLines(c("x,y,score,w_m,h_m", "9,9,0.9,3,3"), cached)
  expect_error(e$all_boxes(NULL, NULL), "does not match the SHA-256")
  unlink(file.path(e$nd, "deepforest_boxes", "2021_SOAP_5_1_2_image.model.json"))
  expect_error(e$all_boxes(NULL, NULL), "without a model record")
})

test_that("box caches written without the pin, or with another, are refused", {
  dir <- tempfile("df_bin_"); dir.create(dir)
  e <- driver_env(stand_in(dir, "never", "exit 1"))
  boxes <- file.path(e$nd, "deepforest_boxes"); dir.create(boxes)
  writeLines("x,y,score,w_m,h_m", file.path(boxes, "2021_SOAP_5_1_2_image.csv"))
  expect_error(e$all_boxes(NULL, NULL), "Unversioned cache")
  jsonlite::write_json(list(year = 2021L, epsg = 32611L, sources = "2021_SOAP_5_1_2_image.tif"),
                       file.path(boxes, "coordinate_manifest.json"), auto_unbox = TRUE)
  expect_error(e$all_boxes(NULL, NULL), "Cache contract differs")
  other <- PIN; other$weights_sha256 <- strrep("0", 64)
  jsonlite::write_json(list(year = 2021L, epsg = 32611L, sources = "2021_SOAP_5_1_2_image.tif",
                            model = other),
                       file.path(boxes, "coordinate_manifest.json"), auto_unbox = TRUE)
  expect_error(e$all_boxes(NULL, NULL), "Cache contract differs")
})
