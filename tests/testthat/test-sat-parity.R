# Unit tests for the SegmentAnyTree parity check and the ForestFormer3D smoke
# run shared by the Hainan and TEMPL comparisons (scripts/sat_parity_lib.R,
# scripts/mask_run_lib.R): partitions identical up to renumbering, the
# agreement measure, parts (b) and (c) and the smoke run against stored
# outputs, each study's plumbing comparison on unique coordinates, the fixed
# record and lock paths, the commands under the studies' container flags, and
# a whole run with a stand-in for docker that copies fixtures (no container
# runs). Synthetic data only.
suppressMessages({ library(lidR); library(data.table) })
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_run_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "sat_parity_lib.R"), local = TRUE)

# A LAS of the given coordinates with integer extra fields (and PointSourceID).
write_fields <- function(path, xyz, fields) {
  las <- suppressMessages(lidR::LAS(data.frame(X = xyz$X, Y = xyz$Y, Z = xyz$Z)))
  for (nm in names(fields)) {
    v <- as.integer(fields[[nm]]) + 0L
    if (nm == "PointSourceID") las@data$PointSourceID <- v else
      las <- lidR::add_lasattribute(las, v, nm, nm)
  }
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  hainan_write_las(las, path)
  invisible(path)
}
grid_xyz <- function(n, seed = 1) {
  set.seed(seed)
  data.frame(X = 257500 + round(runif(n, 0, 90), 2), Y = 4110600 + round(runif(n, 0, 90), 2),
             Z = 100 + round(runif(n, 0, 30), 2))
}

test_that("partitions compare up to renumbering, with a one-to-one agreement measure", {
  a <- c(0, 1, 1, 2, 2, 3, NA); b <- c(NA, 7, 7, 5, 5, 9, 0)
  expect_true(parity_same_partition(a, b))
  expect_false(parity_same_partition(a, c(0, 7, 7, 7, 5, 9, 0)))      # merged two
  expect_false(parity_same_partition(a, c(4, 7, 7, 5, 5, 9, 0)))      # background moved
  expect_false(parity_same_partition(a, b[-1]))
  ag <- parity_agreement(c(1, 1, 1, 1, 2, 2, 2, 2, 0), c(5, 5, 5, 5, 6, 6, 6, 8, 0))
  expect_equal(c(ag$n_a, ag$n_b, ag$matched), c(2L, 3L, 2L))
  expect_equal(ag$matched_share, 2 / 3)
  expect_equal(ag$point_share, 7 / 8)
  expect_false(ag$identical)
})

test_that("part (b) needs the same rows, part (c) one label per row", {
  dir <- tempfile("par_"); xyz <- grid_xyz(300)
  xyz <- xyz[order(xyz$X, xyz$Y, xyz$Z), ]
  lab <- sample(0:12, 300, TRUE)
  write_fields(file.path(dir, "stored.las"), xyz, list(PredInstance = lab))
  write_fields(file.path(dir, "same.las"), xyz, list(PredInstance = ifelse(lab > 0, lab + 100, 0)))
  b <- parity_compare_merged(file.path(dir, "same.las"), file.path(dir, "stored.las"))
  expect_true(b$coordinates_identical); expect_true(b$identical)
  lab2 <- lab; lab2[lab2 == 3] <- 4
  write_fields(file.path(dir, "diff.las"), xyz, list(PredInstance = lab2))
  expect_false(parity_compare_merged(file.path(dir, "diff.las"), file.path(dir, "stored.las"))$identical)
  moved <- xyz; moved$Z[1] <- moved$Z[1] + 0.01
  write_fields(file.path(dir, "moved.las"), moved, list(PredInstance = lab))
  m <- parity_compare_merged(file.path(dir, "moved.las"), file.path(dir, "stored.las"))
  expect_false(m$coordinates_identical); expect_false(m$identical)
  rows <- seq_len(300) - 1L
  write_fields(file.path(dir, "c_stored.las"), xyz, list(pred_instance = lab, sat_row = rows))
  write_fields(file.path(dir, "c_new.las"), xyz,
               list(pred_instance = ifelse(lab > 0, 13 - lab, 0), sat_row = rows))
  cc <- parity_compare_rowexact(file.path(dir, "c_new.las"), file.path(dir, "c_stored.las"), 300)
  expect_true(cc$one_label_per_row); expect_true(cc$identical)
  write_fields(file.path(dir, "c_short.las"), xyz[-1, ],
               list(pred_instance = lab[-1], sat_row = rows[-300]))
  cs <- parity_compare_rowexact(file.path(dir, "c_short.las"), file.path(dir, "c_stored.las"), 300)
  expect_false(cs$one_label_per_row); expect_false(cs$identical)
  unlink(dir, recursive = TRUE)
})

test_that("the ForestFormer3D smoke run is judged by the declared threshold", {
  dir <- tempfile("par_"); xyz <- grid_xyz(400, 2)
  base <- rep(1:20, each = 20); rows <- seq_len(400) - 1L
  write_fields(file.path(dir, "stored.laz"), xyz, list(PointSourceID = base, ff3d_row = rows))
  # Instances 19 and 20 merged: the merged one still matches 19 at IoU 0.5,
  # so 19 of 20 match (0.95) and the count changes by 1 (5%).
  near <- base; near[near == 20] <- 19
  write_fields(file.path(dir, "near.laz"), xyz, list(PointSourceID = near, ff3d_row = rows))
  ok <- parity_compare_ff3d(file.path(dir, "near.laz"), file.path(dir, "stored.laz"), 400)
  expect_true(ok$pass); expect_false(ok$identical); expect_equal(ok$matched_share, 19 / 20)
  # Half the instances split in two: matched share falls below 0.80.
  far <- base; far[far <= 10 & seq_along(far) %% 2 == 0] <- far[far <= 10 & seq_along(far) %% 2 == 0] + 100
  write_fields(file.path(dir, "far.laz"), xyz, list(PointSourceID = far, ff3d_row = rows))
  expect_false(parity_compare_ff3d(file.path(dir, "far.laz"), file.path(dir, "stored.laz"), 400)$pass)
  write_fields(file.path(dir, "short.laz"), xyz[-1, ], list(PointSourceID = base[-1], ff3d_row = rows[-400]))
  expect_false(parity_compare_ff3d(file.path(dir, "short.laz"), file.path(dir, "stored.laz"), 400)$pass)
  expect_error(parity_compare_ff3d(file.path(dir, "near.laz"), file.path(dir, "stored.laz"), 400,
                                   min_matched_share = NA), "not declared")
  expect_equal(c(SAT_PARITY$ff3d_min_matched_share, SAT_PARITY$ff3d_max_count_change), c(0.8, 0.1))
  unlink(dir, recursive = TRUE)
})

test_that("a plumbing run is compared on rows whose coordinates are unique in both outputs", {
  dir <- tempfile("par_"); xyz <- grid_xyz(500, 3)
  xyz[2, ] <- xyz[1, ]                                    # one repeated coordinate in the clip
  lab <- sample(0:15, 500, TRUE); lab[2] <- lab[1]
  write_fields(file.path(dir, "rowexact.las"), xyz,
               list(pred_instance = lab, sat_row = seq_len(500) - 1L, src_index = seq_len(500)))
  # The arm's merged output: rows sorted, coordinates on a 1 mm grid with a
  # truncation, the repeated coordinate multiplied by the outer join.
  m <- xyz; ml <- ifelse(lab > 0, lab + 50, 0)
  m$X <- floor(m$X * 1000 - 0.4) / 1000
  m <- rbind(m, m[1, ], m[1, ]); ml <- c(ml, ml[1], ml[1])
  o <- order(m$X, m$Y, m$Z)
  write_fields(file.path(dir, "merged.las"), m[o, ], list(PredInstance = ml[o]))
  r <- parity_compare_plumbing(file.path(dir, "rowexact.las"), file.path(dir, "merged.las"), 500)
  expect_true(r$one_label_per_row); expect_true(r$pass)
  expect_equal(r$compared_rows, 498L)
  expect_equal(c(r$repeated_rows_rowexact, r$repeated_rows_merged), c(2L, 4L))
  ml2 <- ml; ml2[ml2 == 55] <- 56
  write_fields(file.path(dir, "merged2.las"), m[o, ], list(PredInstance = ml2[o]))
  expect_false(parity_compare_plumbing(file.path(dir, "rowexact.las"),
                                       file.path(dir, "merged2.las"), 500)$pass)
  write_fields(file.path(dir, "noindex.las"), xyz,
               list(pred_instance = lab, sat_row = seq_len(500) - 1L, src_index = rev(seq_len(500))))
  expect_false(parity_compare_plumbing(file.path(dir, "noindex.las"),
                                       file.path(dir, "merged.las"), 500)$one_label_per_row)
  unlink(dir, recursive = TRUE)
})

test_that("the record and the lock live at fixed paths under the repository's work directory", {
  w <- mask_work_dir()
  common <- system2("git", c("rev-parse", "--git-common-dir"), stdout = TRUE)
  expect_equal(w, file.path(dirname(normalizePath(common)), "work"))
  expect_equal(mask_lock_path(), file.path(w, "locks", "mask-comparison.lock"))
  expect_equal(sat_parity_record_path(), file.path(w, "sat_parity", "segmentanytree_parity.json"))
  expect_null(sat_parity_record(tempfile()))
})

# A stand-in for docker: copies fixtures to the output paths among its
# arguments and prints a checksum for sha256sum. Exits with $FIX_EXIT.
stand_in <- function(dir, fix) {
  f <- file.path(dir, "docker"); dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(c("#!/bin/bash", paste0('source "', file.path(dir, "fixtures.sh"), '"'),
               'for a in "$@"; do case "$a" in',
               '  */merged.las) cp "$FIX_MERGED" "$a";;',
               '  */predictions.laz) cp "$FIX_PRED" "$a";;',
               '  */scene.laz) cp "$FIX_SCENE" "$a";;', 'esac; done',
               'for a in "$@"; do if [ "$a" = sha256sum ]; then echo "== CUDA =="; echo "$FIX_SHA  /opt/segment-any-tree/model_file/PointGroup-PAPER.pt"; fi; done',
               'exit ${FIX_EXIT:-0}'), f)
  Sys.chmod(f, "755")
  writeLines(paste0("FIX_", names(fix), '="', unlist(fix), '"'), file.path(dir, "fixtures.sh"))
  f
}

test_that("a parity run under the studies' flags writes receipts and a record that decides", {
  dir <- tempfile("par_"); work <- file.path(dir, "work")
  xs <- grid_xyz(300, 4); xs <- xs[order(xs$X, xs$Y, xs$Z), ]; ls_ <- sample(0:9, 300, TRUE)
  write_fields(file.path(work, SAT_PARITY$stored_sat), xs, list(PredInstance = ls_))
  xf <- grid_xyz(200, 5); lf <- sample(0:7, 200, TRUE); rf <- seq_len(200) - 1L
  write_fields(file.path(work, SAT_PARITY$fgi_stored), xf, list(pred_instance = lf, sat_row = rf))
  xd <- grid_xyz(250, 6); ld <- rep(1:25, each = 10); rd <- seq_len(250) - 1L
  write_fields(file.path(work, SAT_PARITY$stored_ff3d), xd, list(PointSourceID = ld, ff3d_row = rd))
  fx <- file.path(dir, "fix")
  write_fields(file.path(fx, "merged.las"), xs, list(PredInstance = ifelse(ls_ > 0, ls_ + 1, 0)))
  write_fields(file.path(fx, "pred.laz"), xf, list(pred_instance = lf, sat_row = rf))
  write_fields(file.path(fx, "scene.laz"), xd, list(PointSourceID = ld, ff3d_row = rd))
  store <- file.path(dir, "store"); dir.create(store); writeLines("x", file.path(store, "f.py"))
  dk <- stand_in(file.path(dir, "bin"), list(MERGED = file.path(fx, "merged.las"),
    PRED = file.path(fx, "pred.laz"), SCENE = file.path(fx, "scene.laz"),
    SHA = SAT_PARITY$checkpoint_sha256))
  inputs <- list(sat_ply = file.path(dir, "in", "sat", "clip.ply"),
                 ff3d_laz = file.path(dir, "in", "ff3d", "rawground.laz"),
                 fgi_las = file.path(dir, "in", "fgi", "geometry.las"))
  cfg <- list(image = "sha256:rebuilt", ff3d_image = "sha256:ff3d", gpu = file.path(dir, "gpu"),
              ff3d_store = store, dir = file.path(dir, "run"), inputs = inputs,
              user = "1000:1000", docker = dk)
  cmds <- parity_commands(cfg)
  expect_equal(names(cmds), c("a_checkpoint", "b_run1", "b_run2", "c_rowexact", "ff3d_smoke"))
  for (cm in cmds) {
    a <- cm$argv
    expect_false(any(grepl("ipc", a)))
    expect_equal(a[which(a == "--user") + 1], "1000:1000")
    expect_equal(a[which(a == "--shm-size") + 1], "8g")
    expect_equal(a[which(a == "--memory") + 1], "16g")
    rw <- a[which(a == "-v") + 1]; rw <- rw[!grepl(":ro$", rw)]
    expect_equal(rw, paste0(cm$out_dir, ":", cm$out_dir))
  }
  expect_equal(sum(cmds$a_checkpoint$argv == "-v"), 1L)   # only its own output directory
  lock <- file.path(dir, "locks", "mask-comparison.lock")
  rc <- parity_run(cmds, lock, min_gb = 0, timeout_s = 30, gpu_idle_mib = Inf)
  expect_equal(names(rc), names(cmds))
  expect_true(all(vapply(rc, function(r) r$status == "ok", logical(1))))
  expect_true(file.exists(file.path(cfg$dir, "ff3d_smoke", "workspace", "f.py")))
  expect_false(dir.exists(lock))
  recp <- file.path(dir, "record.json")
  rec <- parity_evaluate(cfg$dir, work, "sha256:rebuilt", 200, recp)
  expect_true(rec$a); expect_true(rec$b_run1$identical); expect_true(rec$c$identical)
  expect_true(rec$pass)
  expect_equal(sat_parity_record(recp)$image_id, "sha256:rebuilt")
  sm <- parity_evaluate_ff3d(cfg$dir, work, "sha256:ff3d", 250, file.path(dir, "smoke.json"))
  expect_true(sm$pass); expect_equal(sm$matched_share, 1)
  # A changed label in part (b) fails the image; a wrong checksum fails (a).
  write_fields(file.path(cfg$dir, "b_run2", "merged.las"), xs, list(PredInstance = rev(ls_)))
  expect_false(parity_evaluate(cfg$dir, work, "sha256:rebuilt", 200, recp)$pass)
  writeLines("0000  /opt/x", file.path(cfg$dir, "a_checkpoint", "run.log"))
  expect_false(parity_evaluate(cfg$dir, work, "sha256:rebuilt", 200, recp)$a)
  # A failing command stops the run at that command.
  writeLines('FIX_EXIT=3', file.path(dir, "bin", "fixtures.sh"))
  cfg$dir <- file.path(dir, "run2")
  rc2 <- parity_run(parity_commands(cfg), lock, min_gb = 0, timeout_s = 30, gpu_idle_mib = Inf)
  expect_equal(names(rc2), "a_checkpoint"); expect_equal(rc2[[1]]$status, "failed")
  unlink(dir, recursive = TRUE)
})

test_that("a held lock is waited for, then refused", {
  lk <- file.path(tempfile("par_"), "locks", "mask-comparison.lock")
  mask_lock(lk, "templ cpu")
  t0 <- Sys.time()
  expect_error(mask_lock(lk, "hainan", wait_s = 1, poll = 0.2), "held by templ cpu")
  expect_gte(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  mask_unlock(lk)
  expect_silent(mask_lock(lk, "hainan", wait_s = 2, poll = 0.2)); mask_unlock(lk)
})

test_that("the runner reads a container's own memory and the GPU's", {
  expect_true(is.na(mask_cidfile(c("docker", "run", "--rm"))))
  argv <- mask_docker("img", "true", character(), tempdir(), "1:1", cidfile = "/x/c.cid")
  expect_equal(mask_cidfile(argv), "/x/c.cid")
  expect_equal(argv[3:5], c("--rm", "--cidfile", "/x/c.cid"))
  expect_true(is.na(mask_container_peak_mib(NA)))
  f <- tempfile(); writeLines("deadbeef", f)
  expect_true(is.na(mask_container_peak_mib(f)))
  r <- mask_run_command(c("sleep", "0.2"), tempfile(fileext = ".log"), 10)
  expect_true(all(c("container_peak_mib", "gpu_peak_used_mib", "gpu_used_before_mib",
                    "min_available_gb") %in% names(r)))
  expect_true(is.na(r$gpu_peak_used_mib)); expect_true(r$min_available_gb > 0)
  expect_true("container_anon_shmem_peak_mib" %in% names(r))
  expect_equal(mask_memory_stat_mib(c("anon 1048576", "file 4194304", "shmem 2097152")), 3)
  expect_true(is.na(mask_memory_stat_mib(c("file 1"))))
  expect_true(is.na(mask_container_unreclaimable_mib(f)))
  e <- tempfile(); file.create(e)                       # docker has not written the ID yet
  expect_silent(expect_true(is.na(mask_container_unreclaimable_mib(e))))
  expect_silent(expect_true(is.na(mask_container_peak_mib(e))))
  writeLines(strrep("0", 64), e)                        # a container that is gone
  expect_silent(expect_true(is.na(mask_container_unreclaimable_mib(e))))
})

test_that("a container starts only on an idle GPU", {
  expect_equal(mask_require_gpu_idle(1024, used = 310), 310)
  expect_error(mask_require_gpu_idle(1024, used = 5000), "5000 MiB in use")
  expect_error(mask_require_gpu_idle(1024, used = NA_real_), "in use")
  expect_true(is.na(mask_require_gpu_idle(Inf, used = stop("not read"))))
})

test_that("part (a) reads the checksum after the image's banner", {
  f <- tempfile(fileext = ".log")
  ck <- SAT_PARITY$checkpoint_sha256; pth <- SAT_PARITY$checkpoint_in_image
  writeLines(c("==========", "== CUDA ==", "CUDA Version 12.8.0", "",
               paste0(ck, "  ", pth)), f)
  expect_equal(parity_read_checksum(f), ck)
  writeLines(c("banner", paste0(strrep("0", 64), "  /opt/other.pt")), f)
  expect_true(is.na(parity_read_checksum(f)))
  writeLines(c(paste0(ck, "  ", pth), paste0(ck, "  ", pth)), f)
  expect_true(is.na(parity_read_checksum(f)))
  expect_true(is.na(parity_read_checksum(tempfile())))
})
