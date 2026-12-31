# The output guard of the checks that read the paper's job directories
# (out_guard_lib.R): an output folder that does not exist yet, given as an
# absolute or a relative path or through a symbolic link.
source(file.path("..", "..", "scripts", "out_guard_lib.R"), local = TRUE)

test_that("an output folder inside an input is refused however it is written", {
  base <- normalizePath(tempfile("guard") |> (\(p) { dir.create(p); p })())
  old <- setwd(base); on.exit({ setwd(old); unlink(base, recursive = TRUE) })
  dir.create("job"); dir.create("job_checks"); dir.create("disk")
  file.symlink(file.path(base, "disk"), file.path(base, "link"))
  inputs <- c(file.path(base, "job"), "link")
  for (out in c("job", "job/new", "./job/new/sub", file.path(base, "job", "new"),
                "link/new", "disk/new", file.path(base, "link", "new", "sub"),
                "nope/../job/new", "nope/../link/new"))
    expect_error(stop_if_inside(out, inputs), "outside the inputs", info = out)
  for (out in c("job_checks", "job_checks/new", "job2/new", file.path(base, "new", "job")))
    expect_null(stop_if_inside(out, inputs), info = out)
  expect_error(stop_if_inside("", inputs), "OUT is empty")
  expect_identical(real_path("link/new"), file.path(base, "disk", "new"))
  expect_false(dir.exists("job/new"))
})
