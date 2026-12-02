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
  h <- ra_save(data.frame(measuredBy = "jo!hn@x.org"), d, "h.rds")
  expect_error(re_redact_rds(d), "part of an address")
  unlink(h)
  # A non-ASCII letter before the part the pattern matches, or after the
  # part of the domain it matches, leaves a residue beside the pseudonym.
  h <- ra_save(data.frame(measuredBy = "andré.smith@x.org"), d, "h.rds")
  expect_error(re_redact_rds(d), "part of an address")
  unlink(h)
  h <- ra_save(data.frame(measuredBy = "a@münchen.de"), d, "h.rds")
  expect_error(re_redact_rds(d), "part of an address")
  unlink(h)
  # An address the pattern cannot match at all still has an "@" between
  # non-space characters.
  ra_save(data.frame(measuredBy = "josé@x.org"), d, "h.rds")
  expect_error(re_redact_rds(d), "address is left")
})

test_that("an address in an attribute, a call or raw text is found", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  # Attributes are not rewritten, so the run stops instead of leaving them.
  f <- ra_save(structure(data.frame(m = "a@x.org"), contact = "b@x.org"), d, "f.rds")
  expect_error(re_redact_rds(d), "address is left")
  unlink(f)
  f <- ra_save(data.frame(m = 1, row.names = "a@x.org"), d, "f.rds")
  expect_error(re_redact_rds(d), "address is left")
  unlink(f)
  # The final check reads them too.
  for (x in list(structure(list(1), label = "a@x.org"), list(call = quote(f("a@x.org"))),
                 list(blob = charToRaw("a@x.org")), list(ascii = serialize("a@x.org", NULL, ascii = TRUE)))) {
    f <- ra_save(x, d, "f.rds")
    expect_equal(re_check(d)$left, normalizePath(f))
    unlink(f)
  }
})

test_that("what the check cannot read without running code stops the run", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  e <- new.env()
  assign("a@x.org", 1L, envir = e)
  named <- new.env()
  attr(named, "name") <- "staff"
  # A model fitted inside a function keeps that function's frame.
  fit <- function(d, ...) lm(h ~ dbh, data = d, ...)
  for (x in list(list(env = e), list(env = named), fit(data.frame(h = c(10, 20, 30), dbh = c(12, 30, 45))))) {
    f <- ra_save(x, d, "f.rds")
    expect_error(re_check(d), "f.rds: It holds an environment")
    unlink(f)
  }
  for (x in list(serialize(list("a@x.org"), NULL), memCompress(charToRaw("a@x.org"), "gzip"),
                 memCompress(charToRaw("a@x.org"), "xz"), as.raw(c(0x1f, 0x8b, 0x08, 0x00)))) {
    f <- ra_save(list(blob = x), d, "f.rds")
    expect_error(re_check(d), "serialized or compressed")
    unlink(f)
  }
})

test_that("text that is not an address passes the check", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  notes <- c('exec "$@"', 'echo "${@:3}"', "mkdir -p $(dir $@)", '"patch": "@@ -258,6 +258,7 @@"',
             "h <- readLAS(f)@data$Z", '"srs": "+proj=merc +a=6378137 +nadgrids=@null +wktext"',
             "@misc{neon, title = {Vegetation structure}}", "13.9m @ 91.1 degrees",
             "a pseudonym such as `neon-staff-07`, “neon-staff-07” or ‘neon-staff-07’s",
             "`[e-mail address removed]`")
  writeLines(enc2utf8(notes), file.path(d, "notes.txt"), useBytes = TRUE)
  formula <- y ~ x
  environment(formula) <- globalenv()
  ra_save(list(crs = "+proj=merc +nadgrids=@null", model = formula, f = stats::median, g = methods::show,
               digest = as.raw(c(0x00, 0xff, 0x40, 0x41, 0x40, 0x7a)), text = charToRaw("plain text\n")),
          d, "t.rds")
  chk <- re_check(d)
  expect_length(chk$left, 0)
  expect_equal(chk$text, 1L)
  # Curly quotes and dashes around an address in a remark stay outside it.
  d2 <- ra_dir(); on.exit(unlink(d2, recursive = TRUE), add = TRUE)
  f <- ra_save(data.frame(remarks = "ask ‘a@x.org’ – or “b@x.org”"), d2, "f.rds")
  expect_equal(re_redact_rds(d2)$files, 1L)
  expect_identical(readRDS(f)$remarks, "ask ‘neon-staff-01’ – or “neon-staff-02”")
})

test_that("a string that is not valid UTF-8 cannot hide an address", {
  skip_if(!isTRUE(l10n_info()$`UTF-8`), "needs a UTF-8 locale")
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  ra_save(data.frame(remarks = "caf\xe9 a@x.org"), d, "f.rds")
  expect_error(suppressWarnings(re_redact_rds(d)), "address is left")
  expect_length(suppressWarnings(re_check(d))$left, 1)
})

test_that("a stop in the table step leaves every table as it was", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  a <- ra_save(data.frame(measuredBy = "b@x.org"), d, "a.rds")
  ra_save(data.frame(measuredBy = factor("a@x.org"), recordedBy = "c@x.org"), d, "b.rds")
  before <- unname(tools::md5sum(a))
  expect_error(re_redact_rds(d), "factor's levels")
  expect_identical(unname(tools::md5sum(a)), before)
  expect_length(list.files(d, pattern = "redact-tmp", recursive = TRUE, all.files = TRUE), 0)

  # Pseudonyms of an earlier run beside addresses: numbering again would
  # give two people one pseudonym.
  unlink(file.path(d, "b.rds"))
  saveRDS(data.frame(measuredBy = "neon-staff-01"), a)
  ra_save(data.frame(measuredBy = "c@x.org"), d, "b.rds")
  expect_error(re_redact_rds(d), "earlier run")
})

test_that("classed objects keep their class and attributes", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  t <- as.POSIXlt("2021-01-01", tz = "UTC")
  v <- packageVersion("base")
  f <- ra_save(list(who = "a@x.org", t = t, v = v), d, "f.rds")
  dt <- data.table::data.table(measuredBy = c("b@x.org", "a@x.org"), n = 2:1)
  data.table::setkey(dt, n)
  g <- ra_save(dt, d, "g.rds")
  # Upper-case extensions are read too.
  h <- ra_save(data.frame(measuredBy = "c@x.org"), d, "h.RDS")

  expect_equal(re_redact_rds(d), list(files = 3L, values = 4L, addresses = 3L))
  y <- readRDS(f)
  expect_identical(y$who, "neon-staff-01")
  expect_identical(y$t, t)
  expect_identical(y$v, v)
  z <- readRDS(g)
  expect_identical(class(z), class(dt))
  expect_identical(data.table::key(z), "n")
  expect_identical(z$measuredBy, c("neon-staff-01", "neon-staff-02"))
  expect_identical(readRDS(h)$measuredBy, "neon-staff-03")
})

test_that("a directory without .rds files is checked too", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  writeLines("plain text", file.path(d, "readme.txt"))
  r <- redact_archive_emails(d)
  expect_equal(r$files, 0L)
  expect_equal(r$checked_text, 1L)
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

test_that("every manifest row that lists the edited response is updated", {
  d <- ra_dir(); on.exit(unlink(d, recursive = TRUE))
  fx <- ra_cache(d)
  mf <- file.path(fx$cache, "manifest.csv")
  man <- read.csv(mf, stringsAsFactors = FALSE, colClasses = "character")
  man <- rbind(man, transform(man[1, ], accessed_utc = "2026-11-18T09:00:00Z"))
  write.csv(man, mf, row.names = FALSE)
  expect_equal(re_redact_fire_cache(fx$cache), 1L)
  man2 <- read.csv(mf, stringsAsFactors = FALSE, colClasses = "character")
  g <- file.path(fx$cache, "calfire_frap_layer_4b04.json")
  rows <- man2$file == "calfire_frap_layer_4b04.json"
  expect_equal(sum(rows), 2L)
  expect_true(all(man2$sha256[rows] == digest::digest(file = g, algo = "sha256")))
  expect_true(all(man2$bytes[rows] == as.character(file.size(g))))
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
  # A NUL byte after the first 8000 bytes does not hide what follows it.
  writeBin(c(charToRaw(strrep("x", 9000)), as.raw(0), charToRaw("late@example.org")), big)
  expect_equal(re_check(d)$left, normalizePath(big))
  unlink(big)
  # Markup around a pseudonym or the placeholder is not part of an address.
  ok <- file.path(d, "paper_runs", "README.md")
  writeLines("a pseudonym such as `neon-staff-07`, or `[e-mail address removed]`", ok)
  expect_length(re_check(d)$left, 0)
  unlink(ok)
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

  # An address left fails the script, so the staging stops.
  ra_save(data.frame(measuredBy = "josé@x.org"), d, "left.rds")
  out <- suppressWarnings(system2(rscript, shQuote(c(script, d)), stdout = TRUE, stderr = TRUE))
  expect_false(is.null(attr(out, "status")))
  expect_match(paste(out, collapse = "\n"), "address is left")
})
