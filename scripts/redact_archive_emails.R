#!/usr/bin/env Rscript
# Removes e-mail addresses from a staged reproduction archive
# (stage_archive.sh), in place, after portable_rds.R. No table that the
# rebuild compares depends on them: of its steps only the reference audit
# reads remarks, and only for fire words, which no address or pseudonym
# contains.
#
# - NEON tables (.rds): neonUtilities keeps the addresses of NEON's field
#   staff in measuredBy, recordedBy and identifiedBy, and in remarks, some of
#   them written without their domain suffix (<name>@field-ops). Each
#   address becomes a pseudonym, neon-staff-NN, the same for the same
#   spelling in every table: the distinct addresses of all .rds files,
#   compared exactly, are sorted (C locale) and numbered, so a handle and
#   its full address, or two letter cases of one address, get different
#   pseudonyms. The mapping is one to one, so values that differed still
#   differ, and no table built from them changes. Every table is rewritten
#   and checked before any replaces its file, so a stop in this step leaves
#   the tables as they were (the fire cache and the final check come after
#   it), and a directory whose tables hold pseudonyms as well as addresses
#   is refused, since numbering again would reuse them. The ORCID iDs by
#   which NEON names its staff from 2019 on are kept.
# - Cached fire-perimeter responses (reference_population_audit.R): an
#   address in a service's text is replaced by "[e-mail address removed]",
#   and the rows of the cache manifest that list the file get its new size
#   and SHA-256, so the offline audit still verifies it.
#
# Then every .rds and every text file under the directory is checked, and the
# run stops if an "@" is left between characters an address can hold (an
# address, or one the pattern does not match), or a pseudonym or the
# placeholder sits beside a character that can belong to an address (part of
# an address the pattern missed). The check matches bytes, so a string that is
# not valid UTF-8 is read too. In an .rds it reads every character value,
# factor level and attribute (names, row names, dimnames and the rest),
# deparsed calls and formulas, the code of functions other than package code,
# and raw vectors that hold text. It evaluates nothing in the tables, so an
# .rds holding an environment other than the global, base or a package one,
# or serialized or compressed data in a raw vector, stops the run unread. Files with a NUL
# byte in their first 8000 bytes are binary and skipped, as are LiDAR,
# raster, image, PDF and GeoPackage files and archives (.gz, .zip, .tar) by
# their extension.
#   Rscript scripts/redact_archive_emails.R <dir>

# An address: a local part of letters, digits, ._%+- and inner apostrophes,
# "@" and a domain of labels separated by dots. The domain need not hold a
# dot, so a handle such as <name>@field-ops counts as an address.
EMAIL_RE <- "[A-Za-z0-9._%+-]+(?:'[A-Za-z0-9._%+-]+)*@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*"
EMAIL_REMOVED <- "[e-mail address removed]"
PSEUDONYM_RE <- "neon-staff-[0-9]+"
# An "@" between a character that can end an address's local part and one
# that can start its domain, non-ASCII bytes included: every address has one,
# and shell ("$@"), diff ("@@") and BibTeX (@misc) syntax, or an R slot read
# after a call (f(x)@data), has none. A PROJ grid list (+nadgrids=@null) is
# not an address. Matched on bytes.
AT_RE <- "(?:[A-Za-z0-9!#$%&'*+/=?^_`{|}~.-]|[\\x80-\\xff])(?<!grids=)@(?:[A-Za-z0-9\\[-]|[\\x80-\\xff])"
# A pseudonym or the placeholder right after a character that can end the
# first part of an address's local part, or right before an underscore or a
# non-ASCII byte (a domain the pattern cut short), with or without a dot
# between. Non-ASCII bytes count, except those of the curly quotes, dashes
# and no-break space that NEON's remarks put around words (UTF-8 E2 80
# 93/94/98/99/9C/9D and C2 A0). The rarer characters an address may hold,
# such as {, |, } and the backtick, are left out: markup puts them around a
# pseudonym. Matched on bytes.
TOKEN_RE <- "(?:neon-staff-[0-9]+|\\[e-mail address removed\\])"
NOT_PUNCT_BEFORE <- "(?<!\\xe2\\x80[\\x93\\x94\\x98\\x99\\x9c\\x9d])(?<!\\xc2\\xa0)"
NOT_PUNCT_AFTER <- "(?!\\xe2\\x80[\\x93\\x94\\x98\\x99\\x9c\\x9d])(?!\\xc2\\xa0)"
PARTIAL_RE <- paste0("(?:[A-Za-z0-9._%+!#$&*/=?^~-]|[\\x80-\\xff]", NOT_PUNCT_BEFORE,
                     "|[A-Za-z0-9]')", TOKEN_RE, "|", TOKEN_RE,
                     "(?:_|\\.?", NOT_PUNCT_AFTER, "[\\x80-\\xff])")
BINARY_EXT <- "\\.(laz|las|tif|tiff|png|jpe?g|pdf|gpkg|gz|zip|tar|rds)$"

# The regular files under dir. Symbolic links are not followed: the job
# directories' links to the frozen roots would list the roots again.
re_files <- function(dir) {
  out <- character(); todo <- dir
  while (length(todo)) {
    e <- list.files(todo[1], all.files = TRUE, no.. = TRUE, full.names = TRUE)
    todo <- todo[-1]
    link <- nzchar(Sys.readlink(e))
    sub <- !link & dir.exists(e)
    out <- c(out, e[!link & !sub])
    todo <- c(todo, e[sub])
  }
  sort(out, method = "radix")
}

# Applies f to every character vector in x (list elements, data-frame
# columns), keeping the attributes. Classed lists are walked unclassed, as
# their methods can return objects of their own class. Attributes and
# factor levels are not rewritten: an address in one stops the run.
re_walk <- function(x, f) {
  if (is.factor(x)) {
    if (any(grepl(EMAIL_RE, levels(x), perl = TRUE)))
      stop("A factor's levels hold an e-mail address; convert it to character first")
    return(x)
  }
  if (is.list(x)) {
    y <- lapply(unclass(x), re_walk, f = f)
    attributes(y) <- attributes(x)
    return(y)
  }
  if (is.character(x)) return(f(x))
  x
}

# Environments that are not data: the global, base and empty environments,
# namespaces and attached packages.
re_system_env <- function(e) {
  identical(e, globalenv()) || identical(e, baseenv()) || identical(e, emptyenv()) ||
    isNamespace(e) || any(vapply(search(), function(s) identical(e, as.environment(s)), logical(1)))
}

# The text of a raw vector that holds text: valid UTF-8 with no NUL and no
# control byte but tab, newline and carriage return. Serialized R objects and
# compressed data (zlib, gzip, bzip2, xz, zstd, zip) stop the run, since an
# address inside them cannot be read as bytes; other binary data, such as
# digests or numbers, gives NA.
re_raw_text <- function(r) {
  if (!any(r < as.raw(0x20) & !(r %in% as.raw(c(9, 10, 13)))) && !any(r == as.raw(0x7f))) {
    s <- rawToChar(r)
    if (validUTF8(s)) return(s)
  }
  starts <- function(m) length(r) >= length(m) && identical(r[seq_along(m)], m)
  zlib <- length(r) >= 2L && r[1] == as.raw(0x78) &&
    (as.integer(r[1]) * 256L + as.integer(r[2])) %% 31L == 0L
  if (length(r) >= 2L && r[2] == as.raw(0x0a) && r[1] %in% charToRaw("XAB") || zlib ||
      starts(as.raw(c(0x1f, 0x8b))) || starts(charToRaw("BZh")) ||
      starts(as.raw(c(0xfd, 0x37, 0x7a, 0x58, 0x5a, 0x00))) ||
      starts(as.raw(c(0x28, 0xb5, 0x2f, 0xfd))) || starts(as.raw(c(0x50, 0x4b, 0x03, 0x04))))
    stop("It holds serialized or compressed data in a raw vector, which the check does not read")
  NA_character_
}

# Every string in x, without NA: character values, factor levels, every
# attribute (source references aside), deparsed calls and formulas, the code
# of functions other than package code, and raw vectors that hold text. An
# environment other than a system one stops the run: reading it could run
# code (promises), and its contents are not data this archive holds.
re_strings <- function(x) {
  out <- list()
  add <- function(s) out[[length(out) + 1L]] <<- s
  visit <- function(x) {
    if (is.environment(x)) {
      if (re_system_env(x)) return(invisible())
      stop("It holds an environment, which the check does not read; save the data without it")
    }
    if (is.primitive(x)) return(invisible())
    if (is.function(x)) {
      if (isNamespace(topenv(environment(x)))) return(invisible())
      add(deparse(x))
      visit(environment(x))
    } else if (is.language(x)) {
      add(deparse(x))
    } else if (is.factor(x)) {
      add(levels(x))
    } else if (is.list(x)) {
      for (e in unclass(x)) visit(e)
    } else if (is.character(x)) {
      add(x)
    } else if (is.raw(x)) {
      add(re_raw_text(x))
    }
    a <- attributes(x)
    for (n in setdiff(names(a), c("srcref", "srcfile", "wholeSrcref"))) visit(a[[n]])
  }
  visit(x)
  s <- unlist(out, use.names = FALSE)
  s[!is.na(s)]
}

# The strings of the object saved in file f; a failure names the file.
re_file_strings <- function(f) {
  tryCatch(re_strings(readRDS(f)), error = function(e) stop(f, ": ", conditionMessage(e), call. = FALSE))
}

# Every address in x; whether a pseudonym in x sits beside part of one; and
# whether strings hold an address or part of one by the final check's rules.
re_addresses <- function(x) {
  s <- re_strings(x)
  unique(unlist(regmatches(s, gregexpr(EMAIL_RE, s, perl = TRUE)), use.names = FALSE))
}
re_partial <- function(x) any(grepl(PARTIAL_RE, re_strings(x), perl = TRUE, useBytes = TRUE))
re_flagged <- function(s) {
  any(grepl(AT_RE, s, perl = TRUE, useBytes = TRUE)) ||
    any(grepl(PARTIAL_RE, s, perl = TRUE, useBytes = TRUE))
}

# The pseudonym of each address: the addresses sorted (C locale) and
# numbered, neon-staff-01, neon-staff-02, ...
re_pseudonyms <- function(addresses) {
  a <- sort(unique(as.character(addresses)), method = "radix")
  if (!length(a)) return(setNames(character(), character()))
  setNames(sprintf("neon-staff-%0*d", max(2L, nchar(length(a))), seq_along(a)), a)
}

# Replaces each address in v by its pseudonym; every address must be mapped.
re_replace <- function(v, map) {
  idx <- which(!is.na(v) & grepl(EMAIL_RE, v, perl = TRUE))
  if (!length(idx)) return(v)
  w <- v[idx]
  m <- gregexpr(EMAIL_RE, w, perl = TRUE)
  regmatches(w, m) <- lapply(regmatches(w, m), function(a) {
    p <- unname(map[a])
    if (anyNA(p)) stop("No pseudonym for an address found in a table")
    p
  })
  v[idx] <- w
  v
}

# Pseudonymizes every address in the .rds files under dir. Every table is
# rewritten to a temporary file and checked first; the files are replaced
# only when all pass. Returns the number of files rewritten, of values
# changed and of distinct addresses.
re_redact_rds <- function(dir) {
  files <- grep("\\.rds$", re_files(dir), value = TRUE, ignore.case = TRUE)
  earlier <- FALSE
  per_file <- lapply(files, function(f) {
    s <- re_file_strings(f)
    if (any(grepl(PSEUDONYM_RE, s, perl = TRUE, useBytes = TRUE))) earlier <<- TRUE
    a <- unique(unlist(regmatches(s, gregexpr(EMAIL_RE, s, perl = TRUE)), use.names = FALSE))
    if (!length(a) && re_flagged(s)) stop("An address is left in ", f)
    a
  })
  addresses <- unlist(per_file, use.names = FALSE)
  if (earlier && length(addresses))
    stop("Pseudonyms of an earlier run and addresses are both in ", dir,
         "; stage again into a new directory")
  map <- re_pseudonyms(addresses)
  tmp <- character()
  on.exit(unlink(tmp), add = TRUE)
  n_files <- 0L; n_values <- 0L
  for (i in seq_along(files)) {
    if (!length(per_file[[i]])) next
    y <- re_walk(readRDS(files[[i]]), function(v) {
      n_values <<- n_values + sum(!is.na(v) & grepl(EMAIL_RE, v, perl = TRUE))
      re_replace(v, map)
    })
    s <- re_strings(y)
    if (any(grepl(AT_RE, s, perl = TRUE, useBytes = TRUE))) stop("An address is left in ", files[[i]])
    if (any(grepl(PARTIAL_RE, s, perl = TRUE, useBytes = TRUE)))
      stop("A pseudonym sits beside part of an address in ", files[[i]])
    t <- paste0(files[[i]], ".redact-tmp")
    saveRDS(y, t)
    tmp <- c(tmp, t)
    n_files <- n_files + 1L
  }
  if (!all(file.rename(tmp, sub("\\.redact-tmp$", "", tmp))))
    stop("Could not replace the rewritten tables in ", dir)
  tmp <- character()
  list(files = n_files, values = n_values, addresses = length(map))
}

# Replaces every address in the files a fire cache's manifest lists, and
# updates their size and SHA-256 in the manifest. Returns the number of
# files changed.
re_redact_fire_cache <- function(cache) {
  mf <- file.path(cache, "manifest.csv")
  man <- read.csv(mf, stringsAsFactors = FALSE, colClasses = "character")
  if (!all(c("file", "bytes", "sha256") %in% names(man)))
    stop("Not a fire-cache manifest (file, bytes, sha256): ", mf)
  changed <- 0L
  for (name in unique(man$file)) {
    f <- file.path(cache, name)
    if (!file.exists(f)) stop("Fire cache manifest lists a missing file: ", f)
    raw <- readBin(f, "raw", file.size(f))
    if (any(raw == as.raw(0))) next
    txt <- rawToChar(raw)
    if (!grepl(EMAIL_RE, txt, perl = TRUE, useBytes = TRUE)) next
    new <- gsub(EMAIL_RE, EMAIL_REMOVED, txt, perl = TRUE, useBytes = TRUE)
    if (grepl(AT_RE, new, perl = TRUE, useBytes = TRUE)) stop("An address is left in ", f)
    if (grepl(PARTIAL_RE, new, perl = TRUE, useBytes = TRUE))
      stop("The placeholder sits beside part of an address in ", f)
    writeBin(charToRaw(new), f)
    rows <- man$file == name
    man$bytes[rows] <- as.character(file.size(f))
    man$sha256[rows] <- digest::digest(file = f, algo = "sha256")
    changed <- changed + 1L
  }
  if (changed) write.csv(man, mf, row.names = FALSE)
  changed
}

# Every fire cache under dir: a manifest.csv in a directory named fire_cache.
re_fire_caches <- function(dir) {
  mfs <- grep("/manifest\\.csv$", re_files(dir), value = TRUE)
  dirname(mfs[basename(dirname(mfs)) == "fire_cache"])
}

# The files under dir that still hold an address or part of one, and how
# many .rds and text files were read.
re_check <- function(dir) {
  files <- re_files(dir)
  is_rds <- grepl("\\.rds$", files, ignore.case = TRUE)
  rds <- files[is_rds]
  other <- files[!is_rds & !grepl(BINARY_EXT, files, ignore.case = TRUE)]
  left <- rds[vapply(rds, function(f) re_flagged(re_file_strings(f)), logical(1), USE.NAMES = FALSE)]
  n_text <- 0L
  for (f in other) {
    raw <- readBin(f, "raw", file.size(f))
    if (any(raw[seq_len(min(8000L, length(raw)))] == as.raw(0))) next
    n_text <- n_text + 1L
    if (any(raw == as.raw(0))) raw <- raw[raw != as.raw(0)]
    if (re_flagged(rawToChar(raw))) left <- c(left, f)
  }
  list(left = left, rds = length(rds), text = n_text)
}

redact_archive_emails <- function(dir) {
  r <- re_redact_rds(dir)
  fire <- sum(vapply(re_fire_caches(dir), re_redact_fire_cache, integer(1)))
  chk <- re_check(dir)
  if (length(chk$left))
    stop("E-mail addresses are left in:\n  ", paste(chk$left, collapse = "\n  "))
  c(r, list(fire_files = fire, checked_rds = chk$rds, checked_text = chk$text))
}

if (sys.nframe() == 0L) {
  dir <- commandArgs(TRUE)[1]
  if (is.na(dir) || !dir.exists(dir)) stop("usage: redact_archive_emails.R <dir>")
  r <- redact_archive_emails(dir)
  cat(sprintf(paste0("redact_archive_emails: %d addresses pseudonymized in %d values of %d .rds ",
                     "files; %d cached fire responses redacted; none left in %d .rds and %d ",
                     "text files\n"),
              r$addresses, r$values, r$files, r$fire_files, r$checked_rds, r$checked_text))
}
