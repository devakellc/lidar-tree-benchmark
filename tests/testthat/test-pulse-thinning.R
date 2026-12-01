source(file.path("..", "..", "scripts", "model_bench_lib.R"), local = TRUE)
suppressMessages({ library(lidR); library(data.table) })

# Synthetic pulses on a 40 x 40 m square: one pulse per 0.25 m2 spot, each with
# one to four returns that share its GPS time and drift sideways with depth,
# so some pulses cross a 5 m cell boundary.
synth_pulses <- function(seed = 7, x_origin = 0, y_origin = 0) {
  set.seed(seed)
  n <- 6400
  k <- sample(1:4, n, replace = TRUE, prob = c(0.5, 0.25, 0.15, 0.10))
  x0 <- runif(n, 0, 40); y0 <- runif(n, 0, 40)
  pts <- rbindlist(lapply(seq_len(n), function(i) {
    r <- seq_len(k[i])
    data.table(X = x_origin + x0[i] + 0.8 * (r - 1), Y = y_origin + y0[i], Z = 30 - 7 * (r - 1),
               gpstime = 1000 + i * 2.5e-6, ReturnNumber = r, NumberOfReturns = k[i],
               Classification = ifelse(r == k[i], 2L, 5L))
  }))
  las <- LAS(pts); sf::st_crs(las) <- 32610L
  las
}

test_that("pulse thinning keeps whole pulses at point thinning's first-return density", {
  las <- synth_pulses()
  set.seed(11); out <- frozen_thin_pulses(las, rung = 2, res = 5)
  kept <- out$las@data
  expect_false("pulseID" %in% names(kept))
  expect_equal(out$points_per_pulse, npoints(las) / 6400)
  # every kept pulse keeps all of its returns
  per <- kept[, .(n = .N, k = NumberOfReturns[1]), by = gpstime]
  expect_true(all(per$n == per$k))
  expect_equal(out$pulses_kept, nrow(per))
  # every cell keeps floor(q) or ceiling(q) pulses, by the cell of the first return
  first <- kept[ReturnNumber == 1L]
  q <- out$pulse_target * 25
  cells <- table(paste(floor(first$X / 5), floor(first$Y / 5)))
  expect_true(all(cells %in% c(floor(q), ceiling(q))))
  # the expected first returns are point thinning's: quota * F / N per cell
  D <- las@data; cp <- paste(floor(D$X / 5), floor(D$Y / 5))
  N <- table(cp); Fc <- table(factor(cp[D$ReturnNumber == 1L], levels = names(N)))
  expect_equal(out$expected_first, sum(pmin(as.numeric(N), 50) * as.numeric(Fc) / as.numeric(N)))
  expect_equal(nrow(first), out$expected_first, tolerance = 0.02)
  set.seed(11); pt <- decimate_points(las, homogenize(density = 2, res = 5))
  expect_equal(nrow(first), sum(pt@data$ReturnNumber == 1L), tolerance = 0.05)
  expect_equal(nrow(kept), npoints(pt), tolerance = 0.1)
  # lines of sight: point thinning keeps more distinct pulses than whole-pulse thinning
  expect_gt(uniqueN(pt@data$gpstime), 1.2 * nrow(per))
})

test_that("pulse thinning is reproducible from the seed and keeps canonical order", {
  las <- synth_pulses()
  set.seed(5); a <- frozen_thin_pulses(las, rung = 1)$las
  set.seed(5); b <- frozen_thin_pulses(las, rung = 1)$las
  expect_identical(a@data$X, b@data$X)
  expect_false(is.unsorted(a@data$gpstime))
  set.seed(6); c <- frozen_thin_pulses(las, rung = 1)$las
  expect_false(identical(a@data$X, c@data$X))
})

test_that("pulse thinning refuses GPS times that do not separate pulses", {
  las <- synth_pulses()
  las@data$gpstime <- round(las@data$gpstime, 1)   # whole flight line on few time stamps
  expect_error(frozen_thin_pulses(las, rung = 1), "does not separate pulses")
  nog <- synth_pulses(); nog@data[, gpstime := NULL]
  expect_error(frozen_thin_pulses(nog, rung = 1), "needs GPS time")
})

test_that("frozen_clip records pulse thinning and refuses a cache of the other scheme", {
  d <- tempfile(); dir.create(d)
  on.exit(unlink(d, recursive = TRUE))
  withr::local_options(lidR.progress = FALSE, lidR.verbose = FALSE)
  las <- synth_pulses(x_origin = 500000, y_origin = 4700000)
  src <- file.path(d, "source.laz"); writeLAS(las, src)
  ctg <- readLAScatalog(src, progress = FALSE)
  clip <- function(thinning, root = file.path(d, "frozen"))
    frozen_clip(ctg, "WREF", "WREF_001", 1, 500020, 4700020, 10, root, buffer = 8,
                thinning = thinning)
  p <- clip("pulses")
  mf <- jsonlite::read_json(p$manifest, simplifyVector = TRUE)
  expect_identical(mf$thinning, "pulses")
  expect_true(all(c("points_per_pulse", "pulse_target", "expected_first", "pulses_kept",
                    "merged_share") %in% names(mf)))
  expect_identical(clip("pulses")$seed, p$seed)                   # cache hit
  expect_error(clip("returns"), "thinning differs")
  r <- clip("returns", root = file.path(d, "frozen_returns"))
  expect_null(jsonlite::read_json(r$manifest, simplifyVector = TRUE)$thinning)
  expect_error(clip("chunks"), "should be one of")
})

test_that("pulse thinning caps each cell's quota at the pulses it holds", {
  # One dense 5 m cell beside two sparse ones: the uniform quota q must solve
  # sum(pmin(q, held)) = expected_first, and the sparse cells keep every pulse.
  set.seed(3)
  held <- c(2000, 20, 20)
  n <- sum(held)
  k <- sample(1:2, n, replace = TRUE)
  x0 <- unlist(lapply(seq_along(held), function(j) runif(held[j], 5 * (j - 1) + 0.5, 5 * j - 0.5)))
  y0 <- runif(n, 0.5, 4.5)
  pts <- rbindlist(lapply(seq_len(n), function(i) {
    r <- seq_len(k[i])
    data.table(X = x0[i], Y = y0[i], Z = 30 - 7 * (r - 1), gpstime = 1000 + i * 2.5e-6,
               ReturnNumber = r, NumberOfReturns = k[i],
               Classification = ifelse(r == k[i], 2L, 5L))
  }))
  las <- LAS(pts); sf::st_crs(las) <- 32610L
  set.seed(1); out <- frozen_thin_pulses(las, rung = 2, res = 5)
  q <- out$pulse_target * 25
  expect_gt(q, 20)                                   # the cap binds in the sparse cells
  expect_equal(sum(pmin(q, held)), out$expected_first, tolerance = 1e-6)
  first <- out$las@data[ReturnNumber == 1L]
  expect_equal(as.integer(table(factor(floor(first$X / 5), levels = 0:2))[2:3]), c(20L, 20L))
  expect_lt(abs(out$pulses_kept - out$expected_first), 1)   # only the dense cell rounds
})

test_that("a fractional quota is rounded per cell at random, so the expectation holds", {
  las <- synth_pulses()                              # q is about 27.5 at rung 2
  kept <- vapply(1:40, function(s) {
    set.seed(s); frozen_thin_pulses(las, rung = 2, res = 5)$pulses_kept
  }, numeric(1))
  set.seed(1); out <- frozen_thin_pulses(las, rung = 2, res = 5)
  q <- out$pulse_target * 25
  expect_gt(q - floor(q), 0.2); expect_lt(q - floor(q), 0.8)
  first <- out$las@data[ReturnNumber == 1L]
  cells <- table(paste(floor(first$X / 5), floor(first$Y / 5)))
  expect_true(all(c(floor(q), ceiling(q)) %in% cells))   # both roundings occur
  expect_equal(mean(kept), out$expected_first, tolerance = 3 / out$expected_first)
})
