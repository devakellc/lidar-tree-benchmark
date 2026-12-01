# The staging step that removes e-mail addresses from a staged archive
# (redact_archive_emails.R): pseudonyms in the NEON tables, the fire cache's
# contact address and manifest, the final check and the file listing.
source(file.path("..", "..", "scripts", "redact_archive_emails.R"), local = TRUE)

ra_dir <- function() {
  d <- tempfile("archive")
  dir.create(d)
  normalizePath(d)
}

ra_save <- function(x, ...) {
  f <- file.path(...)
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  saveRDS(x, f)
  f
}

# A NEON-like woody-vegetation object: a list of tables, a named character
# vector and a citation. The addresses include a case variant, an inner
# apostrophe and handles without a domain suffix, one with an upper-case
# domain; the remarks hold two addresses in one value and an "@" that is not
# an address.
ra_neon <- function() {
  list(
    vst_apparentindividual = data.frame(
      individualID = c("i1", "i2", "i3", "i4"),
      height = c(1.5, 2, 3, 4),
      measuredBy = c("b@x.org", "a@x.org", NA, "A@x.org"),
      recordedBy = c("a@x.org", "a@x.org", "c@y.org", "ed'brien@field-ops.org"),
      remarks = c("measuredBy ed@field-ops; recordedBy b@x.org", "recordedBy Al@Field-ops",
                  "13.9m @ 91.1 degrees", "none"),
      stringsAsFactors = FALSE),
    vst_perplotperyear = data.frame(
      remarks = c("ask b@x.org or c@y.org about it", "none", NA), stringsAsFactors = FALSE),
    staff = c(lead = "a@x.org", note = "plain"),
    citation_10098 = "@misc{neon, title = {Vegetation structure}}")
}

test_that("each address becomes the same pseudonym in every table", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  x <- ra_neon()
  f1 <- ra_save(x, d, "paper_runs", "neon", "SJER", "vst", "sjer_vst_allyears.rds")
  f2 <- ra_save(data.frame(measuredBy = c("c@y.org", "d@z.org"), n = 1:2),
                d, "sparse_2018", "neon", "SOAP", "vst", "soap_vst_allyears.rds")
  f3 <- ra_save(list(a = 1:3), d, "paper_runs", "other.rds")
  before3 <- unname(tools::md5sum(f3))

  r <- re_redact_rds(d)
  # Sorted bytewise: A@x.org, Al@Field-ops, a@x.org, b@x.org, c@y.org,
  # d@z.org, ed'brien@field-ops.org, ed@field-ops. Exact matching keeps
  # A@x.org apart from a@x.org.
  expect_equal(r, list(files = 2L, values = 13L, addresses = 8L))
  y <- readRDS(f1)
  ai <- y$vst_apparentindividual
  expect_equal(ai$measuredBy, c("neon-staff-04", "neon-staff-03", NA, "neon-staff-01"))
  expect_equal(ai$recordedBy, c("neon-staff-03", "neon-staff-03", "neon-staff-05", "neon-staff-07"))
  expect_equal(ai$remarks, c("measuredBy neon-staff-08; recordedBy neon-staff-04", "recordedBy neon-staff-02",
                             "13.9m @ 91.1 degrees", "none"))
  expect_equal(y$vst_perplotperyear$remarks, c("ask neon-staff-04 or neon-staff-05 about it", "none", NA))
  expect_identical(y$staff, c(lead = "neon-staff-03", note = "plain"))
  expect_equal(readRDS(f2)$measuredBy, c("neon-staff-05", "neon-staff-06"))

  # Everything else is kept: other columns, attributes, the citation's "@",
  # and the file without addresses.
  expect_identical(ai[c("individualID", "height")], x$vst_apparentindividual[c("individualID", "height")])
  expect_identical(attributes(ai), attributes(x$vst_apparentindividual))
  expect_identical(names(y), names(x))
  expect_identical(y$citation_10098, x$citation_10098)
  expect_identical(unname(tools::md5sum(f3)), before3)
  expect_length(re_addresses(y), 0)
  expect_false(re_partial(y))
  # Rows that differ only in an address's case stay apart.
  z <- data.frame(measuredBy = c("A@x.org", "a@x.org"), n = 1L)
  zz <- re_walk(z, function(v) re_replace(v, re_pseudonyms(re_addresses(z))))
  expect_equal(nrow(unique(zz)), 2L)

  # A second run finds nothing to do.
  expect_equal(re_redact_rds(d), list(files = 0L, values = 0L, addresses = 0L))
})

test_that("an address in a factor level or a name, or a partial match, stops the run", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  f <- ra_save(data.frame(measuredBy = factor("a@x.org")), d, "f.rds")
  expect_error(re_redact_rds(d), "factor's levels")
  unlink(f)
  g <- ra_save(list(`a@x.org` = 1), d, "g.rds")
  expect_error(re_redact_rds(d), "address is left")
  unlink(g)
  # The pattern stops at "!", so only hn@x.org would be replaced.
  ra_save(data.frame(measuredBy = "jo!hn@x.org"), d, "h.rds")
  expect_error(re_redact_rds(d), "part of an address")
})

# A fire cache as reference_population_audit.R writes it.
ra_cache <- function(d, layer = paste0('{"name":"Perimeters","description":"&lt;p&gt;FRAP&lt;/p&gt;',
                                       '&lt;p&gt;someone@fire.ca.gov&lt;/p&gt;",',
                                       '"editingInfo":{"dataLastEditDate":1700000000000}}')) {
  cache <- file.path(d, "paper_runs", "reference_audit", "fire_cache")
  dir.create(cache, recursive = TRUE)
  writeBin(charToRaw(layer), file.path(cache, "calfire_frap_layer_4b04.json"))
  writeBin(charToRaw('{"count":3}'), file.path(cache, "calfire_frap_SJER_count_1a2b.json"))
  files <- c("calfire_frap_layer_4b04.json", "calfire_frap_SJER_count_1a2b.json")
  man <- data.frame(file = files, url = c("https://example.org/0?f=json", "https://example.org/0/query"),
                    accessed_utc = "2026-11-17T11:52:46Z",
                    bytes = as.character(file.size(file.path(cache, files))),
                    sha256 = vapply(file.path(cache, files), digest::digest, "", file = TRUE,
                                    algo = "sha256", USE.NAMES = FALSE),
                    stringsAsFactors = FALSE)
  write.csv(man, file.path(cache, "manifest.csv"), row.names = FALSE)
  list(cache = cache, layer = layer)
}

test_that("the fire cache drops the address and its manifest still verifies", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  fx <- ra_cache(d)
  mf <- file.path(fx$cache, "manifest.csv")
  before <- readLines(mf)
  man0 <- read.csv(mf, stringsAsFactors = FALSE, colClasses = "character")

  expect_equal(re_fire_caches(d), fx$cache)
  expect_equal(re_redact_fire_cache(fx$cache), 1L)
  f <- file.path(fx$cache, "calfire_frap_layer_4b04.json")
  expect_identical(rawToChar(readBin(f, "raw", file.size(f))),
                   sub("someone@fire.ca.gov", "[e-mail address removed]", fx$layer, fixed = TRUE))
  j <- jsonlite::fromJSON(f, simplifyVector = FALSE)
  expect_equal(j$name, "Perimeters")
  expect_equal(j$editingInfo$dataLastEditDate, 1700000000000)

  # The audit's own check: each listed file matches its manifest hash; the
  # edited file's size changed and is recorded.
  man <- read.csv(mf, stringsAsFactors = FALSE, colClasses = "character")
  for (i in seq_len(nrow(man))) {
    g <- file.path(fx$cache, man$file[i])
    expect_identical(digest::digest(file = g, algo = "sha256"), man$sha256[i])
    expect_identical(as.character(file.size(g)), man$bytes[i])
  }
  expect_false(identical(man$bytes[1], man0$bytes[1]))
  # Only the edited file's row changes; the format is write.csv's.
  after <- readLines(mf)
  expect_identical(after[c(1, 3)], before[c(1, 3)])
  expect_false(identical(after[2], before[2]))
  expect_identical(after[1], '"file","url","accessed_utc","bytes","sha256"')

  # A second run changes nothing.
  expect_equal(re_redact_fire_cache(fx$cache), 0L)
  expect_identical(readLines(mf), after)
})

test_that("a partial match in a cached response stops the run", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  fx <- ra_cache(d, layer = '{"description":"contact jo!hn@agency.gov"}')
  expect_error(re_redact_fire_cache(fx$cache), "part of an address")
})

test_that("the check finds addresses left in text and .rds files and skips binary ones", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  dir.create(file.path(d, "neon", "frozen_2021"), recursive = TRUE)
  writeLines(c("a,b", "1,2"), file.path(d, "neon", "frozen_2021", "clip_manifest.csv"))
  writeBin(c(as.raw(0), charToRaw("q@w.org")), file.path(d, "neon", "frozen_2021", "blob.bin"))
  writeBin(charToRaw("z@w.org"), file.path(d, "neon", "frozen_2021", "ground_dtm.tif"))
  ra_save(list(a = "fine"), d, "t.rds")
  chk <- re_check(d)
  expect_length(chk$left, 0)
  expect_equal(chk$rds, 1L)
  expect_equal(chk$text, 1L)

  dir.create(file.path(d, "paper_runs"))
  # An address past the first 8000 bytes, which only the binary test reads.
  big <- file.path(d, "paper_runs", "big.csv")
  writeLines(c(strrep("x", 9000), "late@example.org"), big)
  expect_equal(re_check(d)$left, normalizePath(big))
  unlink(big)
  u <- ra_save(list(m = "x@y.org"), d, "u.rds")
  expect_equal(re_check(d)$left, normalizePath(u))
  unlink(u)
  u <- ra_save(list(m = "ask jo!neon-staff-01"), d, "u.rds")
  expect_equal(re_check(d)$left, normalizePath(u))
  unlink(u)
  p <- file.path(d, "paper_runs", "notes.txt")
  writeLines("ask jo!neon-staff-01", p)
  expect_equal(re_check(d)$left, normalizePath(p))
  unlink(p)

  left <- file.path(d, "paper_runs", "contacts.csv")
  writeLines(c("name,mail", "x,someone@example.org"), left)
  expect_equal(re_check(d)$left, normalizePath(left))
  expect_error(redact_archive_emails(d), "E-mail addresses are left in")
})

test_that("files are listed once, without following the job directories' links", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  dir.create(file.path(d, "neon", "frozen_2021"), recursive = TRUE)
  writeLines("x", file.path(d, "neon", "frozen_2021", "population.csv"))
  dir.create(file.path(d, "paper_runs", "neon"), recursive = TRUE)
  stopifnot(file.symlink(file.path("..", "..", "neon", "frozen_2021"),
                         file.path(d, "paper_runs", "neon", "frozen_2021")))
  writeLines("y", file.path(d, "paper_runs", ".hidden"))
  expect_equal(re_files(d), sort(c(file.path(d, "neon", "frozen_2021", "population.csv"),
                                   file.path(d, "paper_runs", ".hidden")), method = "radix"))
})

test_that("the script runs on a staged directory and reports what it changed", {
  rscript <- file.path(R.home("bin"), "Rscript")
  skip_if(!file.exists(rscript), "Rscript not found")
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  ra_save(ra_neon(), d, "paper_runs", "neon", "SJER", "vst", "sjer_vst_allyears.rds")
  ra_cache(d)
  script <- normalizePath(file.path("..", "..", "scripts", "redact_archive_emails.R"))
  out <- suppressWarnings(system2(rscript, shQuote(c(script, d)), stdout = TRUE, stderr = TRUE))
  expect_null(attr(out, "status"))
  expect_match(paste(out, collapse = "\n"),
               "7 addresses pseudonymized in 11 values of 1 .rds files; 1 cached fire responses redacted")
  expect_length(re_check(d)$left, 0)
})
