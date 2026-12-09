source(file.path("..", "..", "scripts", "hja_preflight_lib.R"), local = TRUE)

test_that("the title screen matches the declared words only", {
  expect_identical(
    hja_keyword_hit(c("Long-term growth of trees in permanent plots", "Stem-mapped stand",
                      "LiDAR data (August 2008)", "Old-growth forest", "Stream chemistry",
                      "Precipitation at the forest", NA)),
    c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE))
  expect_false(hja_keyword_hit("Streets and plotters"))   # whole words only
})

test_that("catalogue index cards parse into one row each", {
  html <- c('<article class="fsdb-eml-catalog__card" data-dbcode="TV010">',
            '<h3><a href="/data/datacatalog/TV010">TV010 (v29)</a></h3>',
            '<p><strong>Trees in permanent plots &amp; stands</strong></p>',
            '<p>A network of plots...</p>',
            '<p class="fsdb-eml-catalog__meta">Package ID: knb-lter-and.2742.29 |',
            'Data tables: 9 | Download links: 9 | Last published: 2026-11-13</p></article>',
            '<article class="fsdb-eml-catalog__card" data-dbcode="MS004">',
            '<h3>MS004 (v6)</h3><p><strong>Rain</strong></p><p>Gauges</p>',
            '<p>Package ID: knb-lter-and.5482.6 | Data tables: 6 | Download links: 6 |',
            'Last published: 2026-11-05</p></article>')
  x <- hja_parse_index(html)
  expect_identical(x$dbcode, c("TV010", "MS004"))
  expect_identical(x$version, c(29L, 6L))
  expect_identical(x$title[1], "Trees in permanent plots & stands")
  expect_identical(x$package_id, c("knb-lter-and.2742.29", "knb-lter-and.5482.6"))
  expect_identical(x$n_tables, c(9L, 6L))
  expect_identical(x$last_published[2], "2026-11-05")
  expect_identical(nrow(hja_parse_index("<html></html>")), 0L)
})

test_that("metadata documents give one row per attribute with entity and unit", {
  md <- c("# Title", "## Data Entities", "1. Trees",
          "## Entity 1: Initial tree conditions", "### Attribute list", "",
          "- **TREEID** — varchar, freetext", "", "Tree identification code", "",
          "- **XCOORD** — numeric(0.010000), range  -1.7000  426.1300, meters", "",
          "X coordinate", "", "## Entity 2: Remeasurement", "### Attribute list",
          "- **TAG** — numeric(1.000000), range  0  9999, number", "Tag",
          "- **DBH** — numeric(0.100000), range  0.1  625, centimeters", "",
          "Diameter", "  - **E** — estimated", "## Attribute Definitions", "**TAG**")
  a <- hja_parse_metadata_md(md)
  expect_identical(a$attribute, c("TREEID", "XCOORD", "TAG", "DBH"))
  expect_identical(a$entity, c(1L, 1L, 2L, 2L))
  expect_identical(a$unit, c(NA, "meters", "number", "centimeters"))
  expect_identical(a$description, c("Tree identification code", "X coordinate", "Tag",
                                    "Diameter"))
  f <- hja_entity_flags(a)
  expect_identical(f$tree_table, c(FALSE, TRUE))   # entity 1 holds no diameter
  expect_identical(f$position, c("XCOORD", ""))
})

test_that("entity flags find tree tables, heights, status and positions", {
  a <- data.frame(entity = c(1, 1, 1, 1, 1, 2, 2, 2, 3, 3, 4, 4, 5, 5), entity_title = "t",
                  attribute = c("TREE_NO", "DBH_CM", "HEIGHT", "TREE_STATUS", "XUTM",
                                "STANDID", "DISTURB1", "DIAM", "STEMTAG", "BASDIAM",
                                "TREENR", "DBH", "DECAY_STAGE", "DBH"))
  f <- hja_entity_flags(a)
  # TREENR (the cone-production record) counts; DECAY_STAGE is not a tag.
  expect_identical(f$tree_table, c(TRUE, FALSE, TRUE, TRUE, FALSE))
  expect_identical(f$height, c("HEIGHT", "", "", "", ""))
  expect_identical(f$status, c("TREE_STATUS", "", "", "", ""))
  expect_identical(f$position, c("XUTM", "", "", "", ""))   # DISTURB1 is not a distance
  ids <- c("TAG", "TAG_NO", "TAGNUM", "OLDTAG", "TREE_NR", "TREENUM", "TREE", "STAGE",
           "TAGGED", "TREETOP")
  expect_identical(grepl(HJA_TREE_ID_RE, ids, perl = TRUE),
                   c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE))
})

test_that("older-site pages give entities with their online status and attributes", {
  ent <- c("<p>ENTITY TITLES:</p>", "<p>1 Master tree identification (Feb 1 1910 - Aug 1 2023)",
           "METADATA DATA </p>", "<p>14 Spatial data for Individual tree position METADATA",
           "Data not online </p>")
  e <- hja_parse_legacy_entities(gsub("\n", " ", paste(ent, collapse = "")))
  expect_identical(e$entity, c(1L, 14L))
  expect_identical(e$entity_title, c("Master tree identification",
                                     "Spatial data for Individual tree position"))
  expect_identical(e$online, c(TRUE, FALSE))
  at <- hja_parse_legacy_attributes(c("<p>1. DBCODE</p><p> Definition: code</p>",
                                      "<p>10. XUTM</p><p>Definition: X UTM within stand</p>"))
  expect_identical(at, c("DBCODE", "XUTM"))
})

test_that("catalogue pages give bounds, coverage, licence and data files", {
  html <- c("<p>Version:</p><p> 29</p><p>EDI Package ID:</p><p>knb-lter-and.2742.29</p>",
            "<p>Temporal coverage:</p><p> 1910-02-01 to 2023-08-01</p>",
            "<p>Bounds:</p><p> W -123.99604700,</p><p> E -105.85785000,</p>",
            "<p> N 47.99100000,</p><p> S 36.56212100</p>",
            "<p> - Stand GPS spatial data</p><p>Object name: TV01007_v2.csv</p>",
            "<p>Records: 129</p><p>File size: 24681 byte</p>",
            "<p>Checksum (MD5): 42a75f061c793ffc4ef14acd2804a6f1</p>",
            "<p>License: Creative Commons Attribution 4.0 International Public License</p>",
            '<a href="/data/datacatalog/download/aHR0.abc?dbcode=TV010">DATA</a>')
  p <- hja_parse_page(html)
  expect_equal(p$bounds, c(xmin = -123.996047, ymin = 36.562121, xmax = -105.85785,
                           ymax = 47.991))
  expect_identical(p$temporal, c("1910-02-01", "2023-08-01"))
  expect_identical(p$version, 29L)
  expect_identical(p$package_id, "knb-lter-and.2742.29")
  expect_match(p$licence, "Attribution 4.0")
  expect_identical(p$files$object_name, "TV01007_v2.csv")
  expect_identical(p$files$entity_title, "Stand GPS spatial data")
  expect_identical(p$files$records, 129L)
  expect_identical(p$files$bytes, 24681)
  expect_identical(p$downloads, "/data/datacatalog/download/aHR0.abc?dbcode=TV010")
})

test_that("Andrews coverage uses the boundary bounds, then the title", {
  inside <- c(xmin = -122.26, ymin = 44.20, xmax = -122.24, ymax = 44.22)
  away <- c(xmin = -123.99, ymin = 45.0, xmax = -123.9, ymax = 45.1)
  expect_true(hja_bounds_intersect(inside, HJA_BOUNDS))
  expect_false(hja_bounds_intersect(away, HJA_BOUNDS))
  expect_true(is.na(hja_bounds_intersect(NULL, HJA_BOUNDS)))
  expect_identical(hja_at_andrews(list(inside, away, NULL, NULL),
                                  c("a", "b", "Ecosystem dynamics in Watershed 2", "Rogue River")),
                   c(TRUE, FALSE, TRUE, FALSE))
})

test_that("a redirect to the registration form is recorded as such", {
  expect_identical(
    hja_access_route(c(302L, 302L, 200L, 200L, 200L, 403L, NA),
                     c("https://x/data/data-user-registration-form?fsdb_download=abc",
                       "https://elsewhere", NA, NA, NA, NA, NA),
                     c(NA, NA, "text/csv", "text/html; charset=utf-8", NA, NA, NA)),
    c("registration form", "unknown", "public", "html page", "unknown", "refused", "unknown"))
})

test_that("only a public route stops for the gate, and an unknown route stops", {
  expect_identical(hja_tables_public(c("public", "html page", "registration form", NA)),
                   c(TRUE, FALSE, FALSE, FALSE))
  expect_identical(hja_route_problems(c("A", "B"), c("registration form", "not online")),
                   character())
  expect_match(hja_route_problems(c("A", "B"), c("public", "registration form")),
               "public tree tables for A")
  p <- hja_route_problems(c("A", "B", "C"), c("unknown", NA, "html page"))
  expect_length(p, 1L)
  expect_match(p, "access route unknown for A, B")
  # An untested route stops only a dataset that meets C1.
  nt <- "not tested: older-site data links"
  expect_identical(hja_route_problems(c("A", "B"), c(nt, "not online"), c(FALSE, FALSE)),
                   character())
  expect_match(hja_route_problems(c("A", "B"), c(nt, "not online"), c(TRUE, FALSE)),
               "untested access route for A, which meets C1")
  expect_false(hja_tables_public(nt))
})

test_that("the density box is a 1 ha square in UTM 10N around the station", {
  b <- hja_box_utm()
  expect_equal(unname(b[["xmax"]] - b[["xmin"]]), 100)
  expect_equal(unname(b[["ymax"]] - b[["ymin"]]), 100)
  ctr <- sf::st_transform(sf::st_sfc(sf::st_point(c(mean(b[c(1, 3)]), mean(b[c(2, 4)]))),
                                     crs = 32610), 4326)
  expect_equal(unname(sf::st_coordinates(ctr)[1, ]), unname(HJA_PRIMET), tolerance = 1e-7)
  expect_equal(as.numeric(sf::st_area(hja_box_sfc(b))), 1e4)
})

test_that("the PDAL pull drops noise by expression and writes format 6 in UTM", {
  p <- hja_pdal_box_pipeline("readers.copc", "https://x/t.copc.laz",
                             c(xmin = 1, ymin = 2, xmax = 3, ymax = 4), 32610,
                             c(559000, 4895000, 559100, 4895100), "o.las")
  types <- vapply(p, `[[`, "", "type")
  expect_identical(types, c("readers.copc", "filters.expression", "filters.reprojection",
                            "filters.crop", "writers.las"))
  expect_false("filters.range" %in% types)
  expect_identical(p[[2]]$expression, "Classification != 7 && Classification != 18")
  expect_identical(p[[3]]$out_srs, "EPSG:32610")
  expect_identical(p[[1]]$bounds, "([1.000, 3.000], [2.000, 4.000])")
  expect_identical(p[[5]]$dataformat_id, 6)
  expect_identical(p[[5]]$offset_x, 559000)
  expect_error(hja_pdal_box_pipeline("readers.las", "f", c(xmin = 1, ymin = 2, xmax = 3,
                                                           ymax = 4), 32610, 1:4, "o"))
})

test_that("the nearest census takes the smallest gap and the later census on a tie", {
  census <- data.frame(plot = c("A", "A", "A", "B", "B", "C"),
                       year = c(2005, 2012, 2018, 2010, 2022, 1990))
  n <- hja_nearest_census(census, c(2008, 2016))
  expect_identical(n$plot, c("A", "B", "C"))
  expect_identical(n$census_year, c(2018L, 2010L, 1990L))   # A: 2005 and 2018 tie at 2 years
  expect_identical(n$gap_years, c(2L, 2L, 18L))
  expect_identical(hja_c3(n$gap_years), c(TRUE, TRUE, FALSE))
  expect_identical(nrow(hja_nearest_census(census, numeric())), 0L)
})

test_that("the reference gate counts live stems of 10 cm at the nearest census", {
  near <- data.frame(plot = c("A", "B"), census_year = c(2018L, 2010L), gap_years = c(2L, 2L))
  trees <- data.frame(plot = c(rep("A", 8), rep("B", 6)),
                      year = c(rep(2018, 7), 2012, rep(2010, 6)),
                      live = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE,
                               TRUE, TRUE, TRUE, TRUE, TRUE, TRUE),
                      dbh = c(10, 12, 50, 99, 10.5, 30, 40, 80, 9.9, 20, 20, 20, 20, 20))
  g <- hja_gate(trees, near)
  expect_identical(g$n_ref, c(6L, 5L))   # A: dead and other-census stems out; B: 9.9 cm out
  expect_identical(g$passes, c(TRUE, FALSE))
  expect_false(hja_c2(g))
  expect_true(hja_c2(data.frame(passes = rep(TRUE, 5))))
  expect_false(hja_c2(data.frame(passes = c(rep(TRUE, 4), NA))))
})

test_that("C1 needs placed field positions and a stated accuracy of 2 m", {
  expect_identical(
    hja_c1(c(TRUE, TRUE, TRUE, TRUE, FALSE, TRUE),
           c("projected", "local with surveyed corners", "local without surveyed corners",
             "geographic", "projected", "projected"),
           c(1, 2, 0.5, NA, 1, 2.5)),
    c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE))
})

test_that("the decision is go only when one dataset meets all three criteria", {
  crit <- data.frame(dataset = c("X", "Y"), c1 = c(TRUE, TRUE), c2 = c(TRUE, NA),
                     c3 = c(FALSE, TRUE))
  expect_identical(hja_decide(crit)$decision, "hold: needs the investigators' data")
  crit$c3[1] <- TRUE
  d <- hja_decide(crit)
  expect_identical(d$decision, "go")
  expect_identical(d$datasets_go, "X")
})

test_that("sampling units give names, bounds and altitude", {
  l <- c("Spatial Sampling Units", "Methods", "Spatial Sampling Units",
         "Reference Stand RS01, H.J. Andrews EF, Willamette NF",
         "W -122.25882057, E -122.25694806, N 44.20296850, S 44.20177046",
         "Altitude: 453 to 559 meter", "Reference Stand RS13, Wildcat Mtn RNA, Willamette NF",
         "W -122.12300000, E -122.12300000, N 44.34400000, S 44.34400000", "Software",
         "W 1, E 2, N 3, S 4")
  u <- hja_parse_sampling_units(l)
  expect_identical(u$unit, c("Reference Stand RS01, H.J. Andrews EF, Willamette NF",
                             "Reference Stand RS13, Wildcat Mtn RNA, Willamette NF"))
  expect_equal(u$west, c(-122.25882057, -122.123))
  expect_equal(u$alt_max, c(559, NA))
})

test_that("flight years come from GPS where read, else the acquisition window", {
  expect_identical(hja_flight_years(c(2021, NA, NA, NA), c(NA, 2013, 2011, NA),
                                    c(NA, 2015, 2011, NA)),
                   c(2011L, 2013L, 2014L, 2015L, 2021L))
  expect_identical(hja_census_window(c(2011L, 2021L)), c(2007L, 2025L))
  expect_identical(hja_census_window(integer()), c(NA_integer_, NA_integer_))
})

test_that("GPS week time gives the weekday and the dates of a window", {
  expect_identical(hja_gps_weekday(c(0, 86399, 4 * 86400 + 69000, 6 * 86400 + 10)),
                   c("Sunday", "Sunday", "Thursday", "Saturday"))
  expect_identical(format(hja_week_dates("Thursday", "2011-10-27", "2011-11-01")), "2011-10-27")
  expect_identical(format(hja_week_dates("Tuesday", "2016-05-28", "2016-06-21")),
                   c("2016-05-31", "2016-06-07", "2016-06-14", "2016-06-21"))
})

test_that("census years and their ranges follow the flight years", {
  expect_identical(hja_census_years(c(2020L, NA, 2021L)), 2016:2025)
  expect_identical(hja_year_ranges(hja_census_years(c(2011L, 2013:2016, 2020:2021))),
                   "2007-2025")
  expect_identical(hja_year_ranges(c(2009:2012, 2015, 2017:2018)), "2009-2012, 2015, 2017-2018")
  expect_true(is.na(hja_year_ranges(integer())))
})

test_that("a table renders as Markdown with escaped pipes", {
  md <- hja_md_table(data.frame(a = c("x|y", NA), b = c(1, 2)))
  expect_identical(md, c("| a | b |", "| --- | --- |", "| x\\|y | 1 |", "|  | 2 |"))
})

test_that("not-evaluated criteria stored as NA give hold", {
  crit <- data.frame(dataset = c("TV010", "TP001"), c1 = c(FALSE, FALSE), c2 = c(NA, NA),
                     c3 = c(NA, NA))
  expect_identical(hja_decide(crit)$decision, "hold: needs the investigators' data")
})
