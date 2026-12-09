# Unit tests for the Hainan comparison's run stages (Amendment 2 and its
# corrections): the terrain stage on a synthetic sealed root with raw label
# files (written once, raw files checked against a pinned list, rows aligned),
# the height-copy stage (refused unless the terrain is admitted), the shared
# lock, the CPU runner with a stub detector, the host watchdog on harmless
# commands, the GPU commands (built, not run) with their rules, and the scoring
# stage with the bundled predictions and the terrain caveat. Synthetic data
# only; no method, container or GPU runs.
suppressMessages({ library(lidR); library(data.table) })
source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "io_bridge.R"), local = TRUE)
source(file.path("..", "..", "scripts", "newfor_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_score_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "mask_run_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "sat_parity_lib.R"), local = TRUE)
source(file.path("..", "..", "scripts", "hainan_compare_lib.R"), local = TRUE)

# A raw v2 file as the release writes it: x, y, z (double), colour (uchar),
# gt_tree_id and pred_tree_id (int), binary little-endian.
write_raw_ply <- function(path, d) {
  n <- nrow(d)
  hdr <- paste0("ply\nformat binary_little_endian 1.0\nelement vertex ", n, "\n",
                "property double x\nproperty double y\nproperty double z\n",
                "property uchar red\nproperty uchar green\nproperty uchar blue\n",
                "property int gt_tree_id\nproperty int pred_tree_id\nend_header\n")
  col <- function(v, size, int = FALSE) matrix(if (int) writeBin(as.integer(v), raw(), size = size,
    endian = "little") else writeBin(as.double(v), raw(), size = size, endian = "little"),
    nrow = size)
  body <- rbind(col(d$x, 8), col(d$y, 8), col(d$z, 8),
                matrix(as.raw(rep(100L, 3 * n)), nrow = 3),
                col(d$gt, 4, TRUE), col(d$pred, 4, TRUE))
  con <- file(path, "wb"); on.exit(close(con))
  writeBin(charToRaw(hdr), con); writeBin(as.vector(body), con)
}

# A synthetic study: plots of 48 m with stems reaching correct terrain, their
# raw files (bundled predictions = the truth with tree 1 split), sealed
# detector inputs, the audit's trees.csv and plots, and the pinned list.
make_study <- function(dir, plots = c("region_a", "region_b"), ground = 3) {
  raw <- file.path(dir, "raw", "v2"); inputs <- file.path(dir, "inputs")
  audit <- file.path(dir, "audit")
  dir.create(raw, recursive = TRUE); dir.create(audit)
  trees <- list()
  for (i in seq_along(plots)) {
    syn <- hainan_synthetic_plot(0.6, side = 48, crown_density = 15, understorey_density = 5,
                                 ground_density = ground, stem_from = 0, seed = 30 + i)
    d <- data.frame(x = syn$las@data$X, y = syn$las@data$Y, z = syn$las@data$Z,
                    gt = syn$labels, pred = syn$labels)
    write_raw_ply(file.path(raw, paste0(plots[i], "_GT_Pred_RGB.ply")), d)
    r <- hainan_read_ply(file.path(raw, paste0(plots[i], "_GT_Pred_RGB.ply")))
    li <- hainan_input_las(r)
    dir.create(file.path(inputs, plots[i]), recursive = TRUE)
    hainan_write_las(li$las, file.path(inputs, plots[i], "cloud.laz"))
    tt <- hainan_reference_trees(r$x, r$y, r$gt_tree_id)
    trees[[i]] <- cbind(plot = plots[i], tt)
  }
  newfor_seal(inputs)
  tt <- do.call(rbind, trees)
  utils::write.csv(tt, file.path(audit, "trees.csv"), row.names = FALSE)
  np <- vapply(plots, function(p) nrow(hainan_read_ply(file.path(raw, paste0(p, "_GT_Pred_RGB.ply")),
                                                       fields = "x")), numeric(1))
  utils::write.csv(data.frame(plot = plots, n_points = np,
                              n_trees = as.vector(table(factor(tt$plot, plots))),
                              n_scored = as.vector(tapply(tt$scored, factor(tt$plot, plots), sum)),
                              n_edge_or_lt100 = as.vector(tapply(!tt$scored, factor(tt$plot, plots),
                                                                 sum)),
                              admitted = TRUE),
                   file.path(audit, "plots.csv"), row.names = FALSE)
  f <- paste0(plots, "_GT_Pred_RGB.ply")
  list(raw = raw, inputs = inputs, audit = audit, plots = plots,
       pinned = data.frame(filename = f, sha256 = vapply(file.path(raw, f), frozen_sha256,
                                                         character(1), USE.NAMES = FALSE)),
       msha = frozen_sha256(file.path(inputs, "freeze_manifest.csv")))
}

test_that("the terrain stage runs once on checked inputs and decides admission", {
  dir <- tempfile("hrun_"); st <- make_study(dir)
  out <- file.path(dir, "terrain")
  dec <- hainan_stage_terrain(st$inputs, st$raw, st$audit, out, st$plots, st$pinned,
                              min_gb = 0, manifest_sha256 = st$msha)
  cr <- utils::read.csv(file.path(out, "criteria.csv"))
  expect_equal(cr$plot, st$plots)
  expect_true(all(cr$c1_coverage & cr$c2_below & cr$c4_canopy & cr$c5_labels))
  expect_true(dec$admitted)
  expect_true(file.exists(file.path(out, "lowest_heights.csv")))
  expect_error(hainan_stage_terrain(st$inputs, st$raw, st$audit, out, st$plots, st$pinned,
                                    min_gb = 0, manifest_sha256 = st$msha), "runs once")
  # The height copies follow, sealed, with the recorded terrain reproduced.
  hc <- hainan_stage_heights(st$inputs, out, file.path(dir, "heights"), st$plots, min_gb = 0,
                             manifest_sha256 = st$msha)
  expect_equal(hc$plot, st$plots)
  expect_true(file.exists(file.path(dir, "heights", "freeze_manifest.csv")))
  b <- .hainan_read_input(file.path(dir, "heights", "region_a", "height.laz"))
  expect_true(all(b@data$Z >= -1 & b@data$Z < 80))
  expect_error(hainan_stage_heights(st$inputs, out, file.path(dir, "heights"), st$plots,
                                    min_gb = 0, manifest_sha256 = st$msha), "written once")
  # A terrain not admitted writes no height copy.
  t2 <- file.path(dir, "terrain_no"); dir.create(t2)
  jsonlite::write_json(list(admitted = FALSE), file.path(t2, "decision.json"), auto_unbox = TRUE)
  expect_message(res <- hainan_stage_heights(st$inputs, t2, file.path(dir, "h2"), st$plots,
                                             min_gb = 0, manifest_sha256 = st$msha),
                 "terrain source not established")
  expect_null(res); expect_false(dir.exists(file.path(dir, "h2")))
  unlink(dir, recursive = TRUE)
})

test_that("the terrain stage refuses changed raw files and misaligned inputs", {
  dir <- tempfile("hrun_"); st <- make_study(dir, plots = "region_a")
  bad <- st$pinned; bad$sha256 <- strrep("0", 64)
  expect_error(hainan_stage_terrain(st$inputs, st$raw, st$audit, file.path(dir, "t"), st$plots,
                                    bad, min_gb = 0, manifest_sha256 = st$msha), "pinned list")
  raw <- hainan_raw_plot(st$raw, "region_a")
  las <- .hainan_read_input(file.path(st$inputs, "region_a", "cloud.laz"))
  expect_silent(hainan_check_alignment(raw, las))
  raw$z[5] <- raw$z[5] + 0.01
  expect_error(hainan_check_alignment(raw, las), "lies")
  tr <- utils::read.csv(file.path(st$audit, "trees.csv")); tr$scored[1] <- !tr$scored[1]
  expect_error(hainan_scored_from_audit(hainan_raw_plot(st$raw, "region_a"), tr, "region_a"),
               "reconcile")
  expect_error(hainan_stage_terrain(st$inputs, st$raw, st$audit, file.path(dir, "t2"), st$plots,
                                    st$pinned, min_gb = 1e9, manifest_sha256 = st$msha),
               "GB available")
  unlink(dir, recursive = TRUE)
})

test_that("one lock guards every run of both comparisons", {
  lk <- file.path(tempfile("hrun_"), "locks", "mask-comparison.lock")
  mask_lock(lk, "hainan forestformer3d region_1")
  expect_error(mask_lock(lk, "templ"), "held by hainan forestformer3d region_1")
  mask_unlock(lk)
  expect_silent(mask_lock(lk, "templ")); mask_unlock(lk)
  expect_equal(mask_lock_path(), file.path(mask_work_dir(), "locks", "mask-comparison.lock"))
})

test_that("a CPU run records its outcome and peak memory", {
  dir <- tempfile("hrun_"); f <- file.path(dir, "height.laz"); dir.create(dir)
  syn <- hainan_synthetic_plot(0.2, side = 30, crown_density = 5, understorey_density = 1,
                               ground_density = 1, stem_from = 0, seed = 40)
  hainan_write_las(syn$las, f)
  stub <- function(las, inst_path) {
    las@data$treeID <- ifelse(syn$labels > 0, syn$labels, NA)
    write_instances_laz(las, inst_path, id_col = "treeID")
    data.frame(x = 1, y = 1, z = 1)
  }
  expect_equal(hainan_run_cpu("li2012", f, file.path(dir, "a"), detector = stub), "ok")
  rc <- jsonlite::read_json(file.path(dir, "a", "receipt.json"))
  expect_equal(rc$outcome, "ok"); expect_true(rc$peak_rss_mib > 0)
  lab <- hainan_read_route("li2012", file.path(dir, "a", "output.laz"), lidR::npoints(syn$las),
                           given = .hainan_read_input(f)@data)
  expect_equal(as.numeric(lab), ifelse(syn$labels > 0, syn$labels, NA))
  empty <- function(las, inst_path) data.frame(x = numeric(), y = numeric(), z = numeric())
  expect_equal(hainan_run_cpu("ptrees", f, file.path(dir, "b"), detector = empty), "empty")
  lb <- hainan_read_route("ptrees", file.path(dir, "b", "output.laz"), lidR::npoints(syn$las),
                          given = .hainan_read_input(f)@data)
  expect_true(all(is.na(lb)))
  boom <- function(las, inst_path) stop("segfault avoided")
  expect_match(hainan_run_cpu("ams3d", f, file.path(dir, "c"), detector = boom), "^failed")
  expect_error(hainan_run_cpu("li2012", f, file.path(dir, "a"), detector = stub), "exists")
  expect_true(is.function(hainan_cpu_detector("li2012")))
  unlink(dir, recursive = TRUE)
})

test_that("the shared runner stops a host process below the memory floor or past its time", {
  dir <- tempfile("hrun_"); dir.create(dir)
  ok <- mask_run_command(c("sleep", "0.3"), file.path(dir, "a.log"), floor_gb = 0,
                           timeout_s = 10, poll = 0.1)
  expect_equal(ok$status, "ok"); expect_equal(ok$exit, 0L)
  mem <- mask_run_command(c("sleep", "5"), file.path(dir, "b.log"), floor_gb = 1e9,
                            timeout_s = 10, poll = 0.1)
  expect_equal(mem$status, "stopped: memory"); expect_lt(mem$seconds, 4)
  tim <- mask_run_command(c("sleep", "5"), file.path(dir, "c.log"), floor_gb = 0,
                            timeout_s = 0.3, poll = 0.1)
  expect_equal(tim$status, "stopped: time")
  bad <- mask_run_command(c("false"), file.path(dir, "d.log"), floor_gb = 0, timeout_s = 5,
                            poll = 0.1)
  expect_equal(bad$status, "failed")
  unlink(dir, recursive = TRUE)
})

test_that("GPU commands follow the container rules and need a parity record", {
  dir <- tempfile("hrun_"); g <- file.path(dir, "gpu"); hg <- file.path(dir, "host", "gpu")
  dir.create(g, recursive = TRUE); dir.create(hg, recursive = TRUE)
  for (f in c("run_treeisonet_crowns.py", "treeisonet_export.py")) {
    writeLines("print(1)", file.path(g, f)); writeLines("print(1)", file.path(hg, f))
  }
  cfg <- list(gpu = g, store = file.path(dir, "store"), host_gpu = hg, user = "1000:1000",
              images = c(segmentanytree = "sha256:new", forestformer3d = "sha256:ff3d",
                         forestmamba = "sha256:fm"), parity = NULL)
  input <- file.path(dir, "in", "geometry.las"); out <- file.path(dir, "runs", "x")
  expect_error(hainan_gpu_command("segmentanytree", input, out, cfg), "parity record")
  cfg$parity <- list(pass = FALSE, image_id = "sha256:new")
  expect_error(hainan_gpu_command("segmentanytree", input, out, cfg), "parity record")
  cfg$parity <- list(pass = TRUE, image_id = "sha256:old")
  expect_error(hainan_gpu_command("segmentanytree", input, out, cfg), "parity record")
  cfg$parity <- list(pass = TRUE, image_id = "sha256:new")
  expect_error(hainan_gpu_command("segmentanytree", input, out, cfg), "plumbing record")
  cfg$plumbing <- list(pass = FALSE, image_id = "sha256:new")
  expect_error(hainan_gpu_command("segmentanytree", input, out, cfg), "plumbing record")
  cfg$plumbing <- list(pass = TRUE, image_id = "sha256:new")
  expect_error(hainan_gpu_command("forestformer3d", input, out, cfg), "smoke record")
  cfg$smoke <- list(pass = FALSE, image_id = "sha256:ff3d")
  expect_error(hainan_gpu_command("forestformer3d", input, out, cfg), "smoke record")
  cfg$smoke <- list(pass = TRUE, image_id = "sha256:other")
  expect_error(hainan_gpu_command("forestformer3d", input, out, cfg), "smoke record")
  cfg$smoke <- list(pass = TRUE, image_id = "sha256:ff3d")
  for (m in c("segmentanytree", "segmentanytree_arm", "forestformer3d", "forestmamba")) {
    cm <- hainan_gpu_command(m, input, out, cfg)
    a <- cm$argv
    expect_equal(a[1:3], c("docker", "run", "--rm"))
    expect_equal(a[which(a == "--user") + 1], "1000:1000")
    expect_false(any(grepl("ipc", a)))
    expect_equal(a[which(a == "--shm-size") + 1], "8g")
    expect_equal(a[which(a == "--memory") + 1], "16g")
    expect_true("PYTHONDONTWRITEBYTECODE=1" %in% a)
    mounts <- a[which(a == "-v") + 1]
    rw <- mounts[!grepl(":ro$", mounts)]
    expect_equal(rw, paste0(normalizePath(out, mustWork = FALSE), ":",
                            normalizePath(out, mustWork = FALSE)))
    expect_true(startsWith(cm$workspace, normalizePath(out, mustWork = FALSE)))
  }
  # The parity runs may use an image that has no record yet.
  cfg$parity <- NULL
  expect_silent(hainan_gpu_command("segmentanytree", input, out, cfg, parity_run = TRUE))
  tn <- hainan_gpu_command("treeisonet", input, out, cfg)
  expect_true(tn$host); expect_equal(tn$env[["PYTHONDONTWRITEBYTECODE"]], "1")
  expect_equal(tn$argv[1], file.path(hg, ".venv", "bin", "python"))
  writeLines("print(2)", file.path(hg, "treeisonet_export.py"))
  expect_error(hainan_gpu_command("treeisonet", input, out, cfg), "differs")
  expect_error(hainan_gpu_command("sam2point", input, out, cfg), "no GPU command")
  unlink(dir, recursive = TRUE)
})

test_that("the scoring stage scores every method, the bundled predictions and the caveat", {
  dir <- tempfile("hrun_"); st <- make_study(dir)
  runs <- file.path(dir, "runs")
  for (p in st$plots) {
    las <- .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))
    raw <- hainan_raw_plot(st$raw, p)
    gt <- raw$gt_tree_id
    d <- file.path(runs, "forestformer3d", p); dir.create(d, recursive = TRUE)
    f <- las; f@data$PointSourceID <- as.integer(pmax(gt, 0L))
    f <- lidR::add_lasattribute(f, seq_len(nrow(raw)) - 1L, "ff3d_row", "row")
    hainan_write_las(f, file.path(d, "scene.laz"))
    d2 <- file.path(runs, "li2012", p); dir.create(d2, recursive = TRUE)
    l2 <- las; l2@data$treeID <- ifelse(gt > 0, gt, NA)
    write_instances_laz(l2, file.path(d2, "output.laz"), id_col = "treeID")
  }
  given <- function(m, p) .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))@data
  res <- hainan_stage_score(st$raw, st$audit, runs, c("forestformer3d", "li2012", "ams3d"),
                            file.path(dir, "scores"), st$plots, given, B = 50)
  sc <- res$scores
  expect_equal(sort(unique(sc$method)), c("bundled predictions", "forestformer3d", "li2012"))
  expect_equal(nrow(sc), 3 * 2 * 4)
  expect_true(all(sc$F1[sc$method == "forestformer3d"] == 1))
  expect_true(all(sc$terrain_caveat[sc$method == "li2012"]))
  expect_false(any(sc$terrain_caveat[sc$method != "li2012"]))
  expect_equal(res$missing, c("ams3d region_a", "ams3d region_b"))
  pl <- utils::read.csv(file.path(dir, "scores", "pooled.csv"))
  expect_equal(nrow(pl), 3 * 2 * 2)
  expect_true(file.exists(file.path(dir, "scores", "splits.csv")))
  unlink(dir, recursive = TRUE)
})

test_that("the driver refuses the terrain-dependent stages and builds GPU commands", {
  dir <- tempfile("hrun_"); job <- file.path(dir, "job"); dir.create(job, recursive = TRUE)
  audit <- file.path(dir, "audit"); dir.create(audit)
  utils::write.csv(data.frame(plot = c("region_1", "region_2"), admitted = c(TRUE, FALSE)),
                   file.path(audit, "plots.csv"), row.names = FALSE)
  jsonlite::write_json(list(forestformer3d = "sha256:ff3d"), file.path(dir, "images.json"),
                       auto_unbox = TRUE)
  DR <- new.env()
  old <- Sys.getenv("CLAUDE_JOB_DIR"); Sys.setenv(CLAUDE_JOB_DIR = job)
  on.exit(Sys.setenv(CLAUDE_JOB_DIR = old), add = TRUE)
  sys.source(file.path("..", "..", "scripts", "compare_hainan_masks.R"), envir = DR)
  for (st in c("terrain", "heights", "cpu"))
    expect_error(DR$stage_refused(list(STAGE = st)), "terrain source not established")
  expect_error(DR$stage_gpu(list(METHOD = "forestmamba", AUDIT = audit)),
               "terrain source not established")
  expect_error(DR$stage_score(list(METHODS = "li2012", AUDIT = audit, RAW = dir)),
               "only segmentanytree and forestformer3d")
  smoke <- file.path(dir, "smoke.json")
  jsonlite::write_json(list(pass = FALSE, image_id = "sha256:ff3d"), smoke, auto_unbox = TRUE)
  expect_error(DR$stage_gpu(list(METHOD = "forestformer3d", AUDIT = audit, PRINT = "1",
                                 IMAGES = file.path(dir, "images.json"), SMOKE = smoke)),
               "smoke record")
  jsonlite::write_json(list(pass = TRUE, image_id = "sha256:ff3d"), smoke, auto_unbox = TRUE)
  out <- capture.output(DR$stage_gpu(list(METHOD = "forestformer3d", AUDIT = audit, PRINT = "1",
                                          IMAGES = file.path(dir, "images.json"), SMOKE = smoke)))
  expect_length(out, 1L)
  expect_match(out, "^region_1 : 'docker' 'run'")
  cm <- jsonlite::read_json(file.path(job, "hainan", "comparison", "commands",
                                      "forestformer3d.json"))
  expect_equal(cm[[1]]$plot, "region_1")
  expect_false(dir.exists(file.path(job, "hainan", "comparison", "runs")))
  expect_error(DR$stage_gpu(list(METHOD = "segmentanytree", AUDIT = audit, PRINT = "1",
                                 IMAGES = file.path(dir, "images.json"))), "parity record")
  unlink(dir, recursive = TRUE)
})

test_that("the GPU runner runs each plot once under the lock, with receipts", {
  dir <- tempfile("hrun_"); bin <- file.path(dir, "bin"); dir.create(bin, recursive = TRUE)
  fake <- file.path(bin, "docker")
  writeLines(c("#!/bin/bash", 'for a in "$@"; do case "$a" in */scene.laz) echo ran > "$a";; esac; done',
               'if [ -f "$(dirname "$0")/fail" ]; then exit 4; fi', "exit 0"), fake)
  Sys.chmod(fake, "755")
  store <- file.path(dir, "store", "forestformer3d", "ForestFormer3D"); dir.create(store, recursive = TRUE)
  writeLines("code", file.path(store, "model.py"))
  mk <- function(p) {
    od <- file.path(dir, "runs", "forestformer3d", p)
    a <- mask_docker("sha256:ff3d", c("bash", "entry.sh", "in.laz", file.path(od, "scene.laz")),
                     ro = file.path(dir, "in"), rw = od, user = "1000:1000", docker = fake)
    list(plot = p, argv = a, output = file.path(od, "scene.laz"), workspace = file.path(od, "workspace"),
         prepare = list(copy_from = store, copy_to = file.path(od, "workspace")))
  }
  lock <- file.path(dir, "locks", "mask-comparison.lock")
  lim <- HAINAN_RUN_LIMITS; lim$gpu_min_gb <- 0; lim$gpu_idle_mib <- Inf
  rc <- hainan_run_gpu(list(mk("region_1"), mk("region_2")), "forestformer3d", lock, lim)
  expect_equal(vapply(rc, `[[`, "", "status"), c("ok", "ok"))
  expect_true(all(vapply(rc, `[[`, TRUE, "output_exists")))
  rj <- jsonlite::read_json(file.path(dir, "runs", "forestformer3d", "region_1", "receipt.json"))
  expect_equal(rj$exit, 0L); expect_true(nzchar(rj$output_sha256))
  expect_true(file.exists(file.path(dir, "runs", "forestformer3d", "region_1", "workspace", "model.py")))
  expect_false(dir.exists(lock))
  expect_error(hainan_run_gpu(list(mk("region_1")), "forestformer3d", lock, lim), "made once")
  # A failing run stops the runner at that plot.
  writeLines("", file.path(bin, "fail"))
  rc2 <- hainan_run_gpu(list(mk("region_3"), mk("region_4")), "forestformer3d", lock, lim)
  expect_length(rc2, 1L); expect_equal(rc2[[1]]$status, "failed"); expect_equal(rc2[[1]]$exit, 4L)
  # The memory gate stops before anything runs.
  lim$gpu_min_gb <- 1e9
  expect_error(hainan_run_gpu(list(mk("region_5")), "forestformer3d", lock, lim), "GB available")
  expect_false(file.exists(file.path(dir, "runs", "forestformer3d", "region_5", "receipt.json")))
  unlink(dir, recursive = TRUE)
})

test_that("the GPU stage checks the staged root against its staging record", {
  dir <- tempfile("hseal_"); job <- file.path(dir, "job"); dir.create(job, recursive = TRUE)
  DR <- new.env()
  old <- Sys.getenv("CLAUDE_JOB_DIR"); Sys.setenv(CLAUDE_JOB_DIR = job)
  on.exit(Sys.setenv(CLAUDE_JOB_DIR = old), add = TRUE)
  sys.source(file.path("..", "..", "scripts", "compare_hainan_masks.R"), envir = DR)
  seal <- function(root) {
    f <- list.files(root, recursive = TRUE)
    utils::write.csv(data.frame(file = f, bytes = file.size(file.path(root, f)),
                                sha256 = vapply(file.path(root, f), frozen_sha256, "",
                                                USE.NAMES = FALSE)),
                     file.path(root, "freeze_manifest.csv"), row.names = FALSE)
    frozen_sha256(file.path(root, "freeze_manifest.csv"))
  }
  src <- file.path(dir, "audit_inputs"); dir.create(file.path(src, "a"), recursive = TRUE)
  writeLines("x", file.path(src, "a", "cloud.laz")); src_sha <- seal(src)
  staged <- file.path(dir, "cmp", "inputs"); dir.create(file.path(staged, "a"), recursive = TRUE)
  writeLines("y", file.path(staged, "a", "geometry.las")); out_sha <- seal(staged)
  rec <- file.path(dir, "cmp", "staging.json")
  expect_error(DR$.check_staged(staged), "no staging record")
  w <- function(out, ins_sha) jsonlite::write_json(list(out = normalizePath(out),
    inputs = normalizePath(src), inputs_manifest_sha256 = ins_sha,
    out_manifest_sha256 = out_sha), rec, auto_unbox = TRUE)
  w(dir, src_sha)
  expect_error(DR$.check_staged(staged), "names")
  w(staged, src_sha)
  expect_error(DR$.check_staged(staged), "not the audit's")
  w(staged, HAINAN_INPUTS_MANIFEST_SHA256)
  expect_error(DR$.check_staged(staged), "not the audit's")     # the source's own manifest
  DR$HAINAN_INPUTS_MANIFEST_SHA256 <- src_sha                    # a stand-in for the audit's record
  jsonlite::write_json(list(out = normalizePath(staged), inputs = normalizePath(src),
                            inputs_manifest_sha256 = src_sha, out_manifest_sha256 = out_sha),
                       rec, auto_unbox = TRUE)
  expect_equal(nrow(DR$.check_staged(staged)), 1L)
  writeLines("z", file.path(staged, "a", "geometry.las"))
  expect_error(DR$.check_staged(staged), "sealed files differ")
  unlink(dir, recursive = TRUE)
})

test_that("the run checks read each output back to one label per source point", {
  dir <- tempfile("hchk_"); st <- make_study(dir)
  runs <- file.path(dir, "runs")
  for (p in st$plots) {
    las <- .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))
    gt <- hainan_raw_plot(st$raw, p)$gt_tree_id
    d <- file.path(runs, "forestformer3d", p); dir.create(d, recursive = TRUE)
    f <- las; f@data$PointSourceID <- as.integer(pmax(gt, 0L))
    f <- lidR::add_lasattribute(f, seq_len(length(gt)) - 1L + 0L, "ff3d_row", "row")
    hainan_write_las(f, file.path(d, "scene.laz"))
    jsonlite::write_json(list(status = "ok", seconds = 12.5, container_peak_mib = 900,
                              gpu_used_before_mib = 310, gpu_peak_used_mib = 2000,
                              min_available_gb = 40,
                              output_sha256 = frozen_sha256(file.path(d, "scene.laz"))),
                         file.path(d, "receipt.json"), auto_unbox = TRUE)
  }
  given <- function(m, p) .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))@data
  inp <- function(m, p) file.path(st$inputs, p, "cloud.laz")
  ckpt <- file.path(dir, "epoch.pth"); writeLines("weights", ckpt)
  code <- file.path(dir, "ff3d_entry.sh"); writeLines("echo", code)
  for (p in st$plots) {
    rc <- file.path(runs, "forestformer3d", p, "receipt.json")
    x <- jsonlite::read_json(rc)
    x$argv <- c("docker", "run", paste0("sha256:", strrep("a", 64)), "bash", code, ckpt)
    jsonlite::write_json(x, rc, auto_unbox = TRUE)
  }
  ck <- hainan_check_runs(runs, "forestformer3d", c(st$plots, "region_9"), given, inp)
  ok <- ck[ck$plot %in% st$plots, ]
  expect_true(all(ok$status == "ok")); expect_true(all(is.na(ok$problem)))
  expect_equal(ok$rows_labelled, ok$points); expect_true(all(ok$n_missing == 0))
  p1 <- st$plots[1]; gt1 <- hainan_raw_plot(st$raw, p1)$gt_tree_id
  expect_equal(ok$instances[1], length(unique(gt1[gt1 > 0])))
  expect_equal(ok$assigned[1], sum(gt1 > 0))
  expect_equal(ck$status[ck$plot == "region_9"], "not run")
  expect_equal(ok$image_id[1], paste0("sha256:", strrep("a", 64)))
  expect_equal(ok$checkpoint_sha256[1], paste0("epoch.pth=", frozen_sha256(ckpt)))
  expect_equal(ok$code_sha256[1], paste0("ff3d_entry.sh=", frozen_sha256(code)))
  # An output changed after its run, and one that drops a row, are flagged.
  d1 <- file.path(runs, "forestformer3d", p1)
  las <- .hainan_read_input(file.path(st$inputs, p1, "cloud.laz"))
  keep <- seq_len(lidR::npoints(las) - 1L)
  f <- las[keep]; f@data$PointSourceID <- 1L
  f <- lidR::add_lasattribute(f, keep - 1L + 0L, "ff3d_row", "row")
  hainan_write_las(f, file.path(d1, "scene.laz"))
  ck2 <- hainan_check_runs(runs, "forestformer3d", p1, given, inp)
  expect_match(ck2$problem, "output changed since the run")
  expect_equal(ck2$n_missing, 1L)
  expect_match(ck2$problem, "1 source points lack a label")
  expect_match(ck2$problem, "row count differs")
  unlink(dir, recursive = TRUE)
})

test_that("a driver edited while it runs does not read on after run_main()", {
  dir <- tempfile("hedit_"); dir.create(dir)
  # run_main() edits its own script, as an edit made during a run does: text
  # after the offset R has reached changes (here, a fragment that does not
  # parse, as the edit of 8 December 2026 left there).
  body <- function(tail) c(
    "run_main <- function() {",
    "  cat(' <- .paths(A)', file = commandArgs(TRUE)[1], sep = '\\n', append = TRUE)",
    "}", "", tail)
  run <- function(tail) {
    f <- file.path(dir, "driver.R"); writeLines(body(tail), f)
    system2(file.path(R.home("bin"), "Rscript"), c(f, f), stdout = FALSE, stderr = FALSE,
            timeout = 60)
  }
  expect_false(run("if (sys.nframe() == 0L) run_main()") == 0L)      # the old ending
  expect_equal(run('if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }'), 0L)
  for (d in c("compare_hainan_masks.R", "sat_parity_check.R"))
    expect_equal(utils::tail(readLines(file.path("..", "..", "scripts", d)), 1),
                 'if (sys.nframe() == 0L) { run_main(); quit(save = "no", status = 0L) }')
  unlink(dir, recursive = TRUE)
})

test_that("the driver loads, in a fresh R process, every function its stages call", {
  f <- normalizePath(file.path("..", "..", "scripts", "compare_hainan_masks.R"))
  need <- c("ff3d_scene_check", "hainan_check_runs", "hainan_read_route", "hainan_run_gpu",
            "hainan_gpu_command", "hainan_check_seal", "frozen_sha256", "sat_parity_record",
            "mask_require_gpu_idle", "hainan_stage_score")
  out <- system2(file.path(R.home("bin"), "Rscript"),
                 c("-e", shQuote(sprintf("source('%s'); cat(sapply(c(%s), exists))", f,
                                         paste0("'", need, "'", collapse = ",")))),
                 stdout = TRUE, stderr = FALSE, timeout = 120)
  expect_equal(strsplit(utils::tail(out, 1), " ")[[1]], rep("TRUE", length(need)))
})

test_that("the scoring stage reconciles, pools with intervals and reads the declared contrast", {
  dir <- tempfile("hsc_"); st <- make_study(dir)
  runs <- file.path(dir, "runs")
  for (p in st$plots) {
    las <- .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))
    gt <- hainan_raw_plot(st$raw, p)$gt_tree_id
    n <- length(gt)
    d <- file.path(runs, "forestformer3d", p); dir.create(d, recursive = TRUE)
    f <- las; f@data$PointSourceID <- as.integer(pmax(gt, 0L))
    f <- lidR::add_lasattribute(f, seq_len(n) - 1L + 0L, "ff3d_row", "row")
    hainan_write_las(f, file.path(d, "scene.laz"))
    # SegmentAnyTree finds only the even-numbered trees.
    d <- file.path(runs, "segmentanytree", p); dir.create(d, recursive = TRUE)
    f <- las
    f <- lidR::add_lasattribute(f, as.integer(ifelse(gt > 0 & gt %% 2 == 0, gt, 0L)) + 0L,
                                "pred_instance", "instance")
    f <- lidR::add_lasattribute(f, seq_len(n) - 1L + 0L, "sat_row", "row")
    hainan_write_las(f, file.path(d, "predictions.laz"))
  }
  given <- function(m, p) .hainan_read_input(file.path(st$inputs, p, "cloud.laz"))@data
  out <- file.path(dir, "scores")
  ap <- utils::read.csv(file.path(st$audit, "plots.csv"))
  right <- c(points = sum(ap$n_points), trees = sum(ap$n_trees), scored = sum(ap$n_scored),
             ignored = sum(ap$n_edge_or_lt100)) + 0     # numbers, as HAINAN_AUDIT_TOTALS holds
  res <- hainan_stage_score(st$raw, st$audit, runs, c("segmentanytree", "forestformer3d"), out,
                            st$plots, given, B = 200, totals = right)
  for (f in c("scores.csv", "reconcile.csv", "splits.csv", "split_summary.csv", "pooled.csv",
              "intervals.csv", "contrast.csv", "contrast_plots.csv", "halves.csv"))
    expect_true(file.exists(file.path(out, f)), info = f)
  rc <- utils::read.csv(file.path(out, "reconcile.csv"))
  expect_true(all(rc$ok)); expect_equal(nrow(rc), 5 * 2)
  # The declared contrast: ForestFormer3D above on both plots, interval above 0.
  ct <- utils::read.csv(file.path(out, "contrast.csv"))
  pr <- ct[ct$declared, ]
  expect_equal(nrow(pr), 1L); expect_equal(pr$variant, "filter"); expect_equal(pr$unlabelled, "drop")
  expect_equal(pr$reading, "a difference: a above b")
  expect_gt(pr$lo, 0); expect_equal(pr$above, 2L)
  expect_true(all(ct$reading[!ct$declared] == "description"))
  expect_equal(nrow(ct), 4L)
  # Intervals for four measures, each method and variant; estimates are the pooled values.
  iv <- utils::read.csv(file.path(out, "intervals.csv"))
  pl <- utils::read.csv(file.path(out, "pooled.csv"))
  expect_equal(nrow(iv), 3 * 4 * 4)
  k <- iv$method == "forestformer3d" & iv$variant == "filter" & iv$unlabelled == "drop" &
    iv$measure == "F1"
  expect_equal(iv$estimate[k], 1); expect_equal(iv$B[k], 200)
  q <- pl$method == "segmentanytree" & pl$variant == "filter" & pl$unlabelled == "drop"
  k2 <- iv$method == "segmentanytree" & iv$variant == "filter" & iv$unlabelled == "drop" &
    iv$measure == "recall"
  expect_equal(iv$estimate[k2], pl$recall[q])
  expect_true(iv$lo[k2] <= iv$estimate[k2] && iv$estimate[k2] <= iv$hi[k2])
  # Halves: every scored tree in one half; ForestFormer3D's recall 1 in both.
  hv <- utils::read.csv(file.path(out, "halves.csv"))
  tr <- utils::read.csv(file.path(st$audit, "trees.csv"))
  expect_equal(sum(hv$n[hv$method == "forestformer3d" & hv$plot != "all"]), sum(tr$scored))
  expect_true(all(hv$recall[hv$method == "forestformer3d"] == 1))
  sat_all <- hv[hv$method == "segmentanytree" & hv$plot == "all", ]
  expect_equal(sum(sat_all$TP), pl$TP[q])
  # Splits: ForestFormer3D's trees are all single; SegmentAnyTree misses the odd ones.
  ss <- utils::read.csv(file.path(out, "split_summary.csv"))
  fa <- ss[ss$method == "forestformer3d" & ss$plot == "all", ]
  expect_equal(fa$single, sum(tr$scored)); expect_equal(fa$missed, 0)
  sa <- ss[ss$method == "segmentanytree" & ss$plot == "all", ]
  expect_equal(sa$missed, pl$FN[q])
  # A scoring is made once.
  expect_error(hainan_stage_score(st$raw, st$audit, runs, "forestformer3d", out, st$plots, given,
                                  B = 20), "made once")
  # A plot that does not reconcile with the audit stops before any method is read.
  ap$n_points[1] <- ap$n_points[1] + 1
  utils::write.csv(ap, file.path(st$audit, "plots.csv"), row.names = FALSE)
  expect_error(hainan_stage_score(st$raw, st$audit, runs, "forestformer3d",
                                  file.path(dir, "scores2"), st$plots, given, B = 20),
               "does not reconcile")
  # Totals other than the declared ones stop.
  ap <- utils::read.csv(file.path(st$audit, "plots.csv"))
  ap$n_points[1] <- ap$n_points[1] - 1
  utils::write.csv(ap, file.path(st$audit, "plots.csv"), row.names = FALSE)
  expect_error(hainan_stage_score(st$raw, st$audit, runs, "forestformer3d",
                                  file.path(dir, "scores3"), st$plots, given, B = 20,
                                  totals = c(points = 1, trees = 1, scored = 1, ignored = 1)),
               "totals")
  unlink(dir, recursive = TRUE)
})

test_that("each scored tree falls in one elevation half, split at the midpoint", {
  z <- c(10, 11, 30, 31, 20, 21, 50, 5)
  ref <- c(1, 1, 2, 2, 3, 3, -1, 4)
  h <- hainan_tree_halves(z, ref, c(1, 2, 3))
  expect_equal(h$tree_id, 1:3); expect_equal(h$elevation, c(10, 30, 20))
  expect_equal(h$midpoint[1], 20); expect_equal(h$half, c("lower", "upper", "lower"))
  expect_error(hainan_tree_halves(z, ref, c(1, 9)), "no labelled point")
  tr <- data.frame(tree_id = 1:4, scored = c(TRUE, TRUE, TRUE, FALSE),
                   status = c("tp", "fn", "fn", "ignored"))
  hr <- hainan_half_recall(tr, h)
  expect_equal(hr$n, c(2, 1)); expect_equal(hr$TP, c(1, 0)); expect_equal(hr$recall, c(0.5, 0))
  expect_equal(hainan_contrast_reading(data.frame(lo = 0.01, hi = 0.2, above = 6, below = 0), 6),
               "a difference: a above b")
  expect_equal(hainan_contrast_reading(data.frame(lo = 0.01, hi = 0.2, above = 5, below = 1), 6),
               "not established")
  expect_equal(hainan_contrast_reading(data.frame(lo = -0.3, hi = -0.1, above = 0, below = 6), 6),
               "a difference: b above a")
  expect_equal(hainan_contrast_reading(data.frame(lo = -0.1, hi = 0.2, above = 6, below = 0), 6),
               "not established")
})
