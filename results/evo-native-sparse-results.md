# Native sparse flight versus matched thinning at Evo: stage 1

Checked on 7 December 2026 under a
[protocol](../docs/evo-native-sparse-protocol.md) committed before any point
density was measured or any tree table was counted against a gate, amended
once before any cloud was read, and given a second amendment after the
results and their review. The versions, with the SHA-256 of the protocol
file:

- commit `2a8f10f`, 17:22 UTC:
  `08e8c91ea65a9b874a334bacf351d9521265382479764b1712f9d8cee9b041f1`;
- commit `8aa4364`, 17:35 UTC, the version the sealed root records:
  `c1e0b67a88dda3eeac5103d1829aa868aaebab05a7fef542090d0cd36ce0b317`;
- commit `070f5fa`, with Amendment 2 (appended in `c741433`, its sentence
  on the datum check corrected in `070f5fa`):
  `a26f7535a93e4ec53462d41303d4fd9920a4fc5bbd429b03215bd6caed4b776e`.

Stage 1 builds the plot and reference crosswalk of three open releases from
the Evo test site in southern Finland, checks the clouds, measures both
flights' point densities on common footprints, decides which plots have an
admissible field tree reference, and freezes the thinning design in a sealed
root. No detector was run and no tree was matched or scored. Sections
marked "added after the review" were measured afterwards from the sealed
clouds, without changing the root.

Evo is boreal forest in Finland. The benchmark's sites are in California
and Washington, and both earlier tests of thinning against a native sparse
flight used California plots. This study checks the same thinning on a
native sparse flight in another region and forest type; it does not add a
benchmark site, and its scores would never be pooled with those of the five
sites.

**Reading: stage 2 is not run under this protocol.** No plot has an
admissible field tree reference (0 of 119; ten are needed), and the 2014
field reference, a tree map with diameters and heights measured in the
field, is not openly accessible; the two open Evo tree tables are not field
references (see Reference admission). All 119 plots of the two airborne
flights are common to both, and the thinned root was built and sealed for
all of them.

What stage 1 found about the clouds, which a later stage would inherit:

- Matched point thinning reproduces the native first-return density (1.03
  times at the median) only because both flights hold 48% first returns;
  it holds 1.80 times the native pulses, each with about one return where a
  native pulse carries two (see Pulses, added after the review).
- The sparse release mixes its 22 May and 8 September flights on 47 plots;
  67 plots are May only and 5 September only (see Crosswalk).
- One date is not one pass: 76 of the 119 footprints hold two or three
  strips of the sparse flight (see Strips, added after the review).
- The denser flight has no ground class, so the protocol's vertical offset
  between the flights could not be computed (see Checks on the clouds).
- The releases' "about 6" and "about 0.7 points/m²" read as pulse densities
  of one strip, an inference from their flight parameters (see Strips).

## Sources

Catalogue facts read on 7 December 2026 from the Fairdata catalogue
(`https://metax.fairdata.fi/v3/datasets/<dataset>` and its file lists). The
three releases are published by the University of Eastern Finland in the
Fairdata IDA service with access type "Open".

| Release | DOI | Version, issued | Licence and terms | Files | Bytes | Access route |
| --- | --- | --- | --- | ---: | ---: | --- |
| Denser flight: Leica ALS70-HA, 900 m above ground, 240 kHz, "about 6 points/m²", 5 September 2014 | [10.23729/397dd90d-3643-4228-9768-b76ce0b6a9ac](https://doi.org/10.23729/397dd90d-3643-4228-9768-b76ce0b6a9ac) | 1, 2023-04-14 | CC BY 4.0: attribution | 119 | 27,733,698 | open, no login: Fairdata download service |
| Sparse flight: the same scanner, 2,500 m above ground, 105 kHz, "about 0.7 points/m²", 22 May and 8 September 2014 | [10.23729/958d4b59-52f4-4d84-9306-5c21d244c7e3](https://doi.org/10.23729/958d4b59-52f4-4d84-9306-5c21d244c7e3) | 1, 2023-04-14 | CC BY 4.0: attribution | 119 | 9,179,048 | open, no login: Fairdata download service |
| Terrestrial scans: Leica HDS6100 and Faro Focus 3D X330, five scan positions per plot, heights above ground, spring and summer 2014 | [10.23729/e417a814-5fde-45fb-9b4e-1a878366f662](https://doi.org/10.23729/e417a814-5fde-45fb-9b4e-1a878366f662) | 1, 2021-11-12 | CC BY 4.0: attribution | 37 | 6,154,777,678 | open, no login: Fairdata download service |

The download service gives a one-file URL to a `POST` of
`{"cr_id": <dataset>, "file": <path>}` to
`https://etsin.fairdata.fi/api/download/authorize`; the URL carries a
one-time token and is not recorded. Every file was fetched and checked
against the catalogue's size and SHA-256 on 7 December 2026; the file list is
pinned in [evo-release-files.json](../docs/evo-release-files.json). The data
are not redistributed here.

The candidate field tree references and the other open Evo tree tables,
with every attempt recorded in
[evo-reference-sources.json](../docs/evo-reference-sources.json). ETRS-TM35FIN
is Finland's national map grid: a transverse Mercator projection of zone 35
on the ETRS89 datum, EPSG:3067.

| Source | What it holds | Licence and terms | Access route |
| --- | --- | --- | --- |
| Field inventory of summer 2014 ([Yrttimaa and others 2020](https://doi.org/10.3390/rs12172672); [Liang and others 2018](https://doi.org/10.1016/j.isprsjprs.2018.06.021)) | 91 plots of 32 m by 32 m: positions measured by hand on stem cross-sections of the 2014 scans, verified and completed in the field; diameter (callipers), height (clinometer or Vertex 3.0) and status of every tree above 5 cm, measured in the field in 2014 | articles CC BY 4.0 and CC BY-NC-ND 4.0; no data licence | not published: no data availability statement, no tree table in the catalogue; it would need a request to the authors, which was not made |
| Six open plots of the international TLS benchmarking (Liang and others 2018) | scans and reference of six of its 24 Evo plots | "non-profit research" | behind a login: the stated page answers HTTP 404; its archived copy of July 2019 links a University of Helsinki SharePoint folder that answers HTTP 403 without a login |
| Scans and tree attributes of 55 plots, spring 2024 ([10.23729/c79e6546-756a-46a8-81a7-9520b8852056](https://doi.org/10.23729/c79e6546-756a-46a8-81a7-9520b8852056)) | stem positions in ETRS-TM35FIN and diameters measured on the 2024 scans | CC BY 4.0 | open, no login |
| Point clouds of 302 conifers, 2014 and 2023 ([10.23729/fd-46a3dc10-c2b3-3720-98a9-f41fd5e0ce29](https://doi.org/10.23729/fd-46a3dc10-c2b3-3720-98a9-f41fd5e0ce29)) | one table, `WDRW_trees.csv`: plot, tree, age, species, wood density and ring width; no position, diameter, height or status | CC BY 4.0 | open, no login; the table was fetched and matched its SHA-256 |

The field study's publisher page is at an MDPI address that refused
automated requests from this machine in earlier work, so it was not
requested; its text was read from
the [University of Eastern Finland repository copy](https://erepo.uef.fi/handle/123456789/23921)
of the published version, and the benchmark paper from
[the same repository](https://erepo.uef.fi/handle/123456789/6864). A further
Evo release of raw terrestrial scans is "restricted use" and holds no tree
table.

## Crosswalk

Source: `crosswalk.csv` of the root, one row per plot number.

- **Plot numbers.** The two airborne releases hold the same 119 four-digit
  numbers: 100 from 1001 to 1137 and 19 from 2005 to 2113, with gaps. The
  terrestrial release holds 37 of them and no other.
- **Geometry.** Each sparse cloud's nearest denser cloud, by the centre of
  its X and Y range, is the one of the same number, and the reverse; the
  centres lie 0.009 to 0.345 m apart (median 0.096 m). Each terrestrial box
  holds the centre of the denser cloud of the same number, and the two are
  each other's nearest; box centres lie 0.02 to 0.48 m from the denser
  centres (median 0.12 m). The joins by number and by geometry agree on all
  119 plots; there is no disagreement to list.
- **Footprints.** The released discs have radii of 25.00 to 25.25 m in the
  denser flight and 24.97 to 25.25 m in the sparse flight (largest distance
  of a point from the centre). The 17.5 m footprint lies
  inside the convex hull of both flights on all 119 plots, so all 119 are
  common plots.
- **Flight dates.** Every point of the denser flight is dated 5 September
  2014. The sparse flight's points are dated 22 May or 8 September 2014; no
  point is undated. The gap is the denser flight's date minus the sparse
  flight's date of most points.

| Sparse flight | Plots | Points from the other date | Gap (days) | Plots with scans of 2014 |
| --- | ---: | --- | ---: | ---: |
| 22 May only | 67 | none | 106 | 16 |
| mostly 22 May, also 8 September | 23 | 22 to 50% | 106 | 7 |
| mostly 8 September, also 22 May | 24 | 27 to 50% | −3 | 13 |
| 8 September only | 5 | none | −3 | 1 |

The **September subset** of the protocol is the 29 plots of the last two
rows: the sparse flight followed the denser one by three days there, against
106 days earlier on the May plots. The five plots flown on 8 September alone
are 1001, 1002, 1003, 1004 and 2058; plot 1002 also has scans of 2014. The 47
plots with points of both dates are listed in the per-plot table.

The date of most points is taken over the whole released disc, as the root
records it. Counted on the footprint instead (added after the review), four
plots change date, 1065 and 1090 to 22 May and 1131 and 2087 to 8 September,
and the subset still holds 29 plots (source: `dates.csv` of the analysis
folder). Eight plots lie within 1% of a tie on the disc: 1018, 1019, 1057,
1067, 1074, 1090, 1131 and 2108; on the footprint 1057 leaves that list and
1065 and 1124 join it.

## Checks on the clouds

Per cloud, after the drops (none of the 238 airborne clouds holds a point of
the noise classes 7 and 18 or a withheld point); medians over plots with the
range in brackets (source: `checks.csv` of the root):

| Check | Denser flight | Sparse flight |
| --- | --- | --- |
| Format | LAS 1.2, point format 1, compressed | the same |
| Points per cloud (25 m disc) | 25,279 (15,183–95,161) | 4,622 (1,717–10,250) |
| Coordinate system in the header | GeoTIFF keys only: a user-defined projected system, projection "UTM zone 35N", user-defined geographic system on the GRS80 ellipsoid, citation `UTM_35N\|GCS Name = GRS80\|Datum = GRS80\|...`; no EPSG code, no WKT | the same |
| Vertical system in the header | none: no vertical key | none |
| Classes | 1 only, on every plot: no ground class | 1 and 2 on every plot |
| Return fields | `ReturnNumber` 0–5, `NumberOfReturns` 0–7; 2,441 of 4,149,579 points (0.06%) on 93 plots have a zero, or a return number above the number of returns | 0–5 and 0–7; 53 of 561,529 points (0.01%) on 24 plots |
| First returns | 49% of points (39–73%) | 49% (41–66%) |
| Scan angle | −16° to +16°, median absolute 6° (1–15°) | −21° to +21°, median absolute 12° (0–21°) |
| GPS time | adjusted standard time: seconds since the GPS epoch of 6 January 1980, minus 10⁹ | the same |
| Pulses separated by GPS time | yes: no pulse holds two first returns on any plot | yes |
| Radius of the released disc | 25.03 m (25.00–25.25) | 25.05 m (24.97–25.25) |
| Ground elevation | no ground class | 137.6 m (125.9–166.9), plot medians of class 2 |

lidR warns about the invalid return fields when it reads the clouds; the
warnings are kept in `checks.csv`. Points with `ReturnNumber` 0 are kept and
counted as points but not as first returns, as the protocol defines them.

Without a ground class in the denser flight, a later stage needs a terrain
model for it from elsewhere: the sparse flight's ground class, or the
airborne flight of 25 June 2009 over the site (about 15 points/m²,
leaf-on, with a ground class), whose catalogue record was read but whose
files were not downloaded or examined.

The GeoTIFF keys describe a transverse Mercator projection of zone 35 on
the GRS80 ellipsoid, the projection of ETRS-TM35FIN in the releases'
"EUREF-FIN (ETRS89)". The keys do not name the ETRS89 datum; nothing was
assigned or transformed here, and no stage 1 value depends on the reading,
which the 2024 scans support: their release declares ETRS-TM35FIN, and their
ground points fall on the airborne footprints of plots 1036 and 1021
(495,409 and 84,428 of them within 17.5 m of the denser flight's centre).

**The terrestrial clouds** (source: `tls_headers.csv` of the root) are LAS
1.1, point format 0 (11 files) or 1 (26 files), with 33.7 to 86.1 million
points each and heights normalized above the ground (0 to between 18.1 and
38.7 m). Their headers carry no coordinate system and no GPS time type, yet
their X and Y are in the airborne frame: each box spans 32.1 to 44.6 m on a
side and lies on its plot (see Crosswalk).

**Ellipsoidal or orthometric heights.** Nothing in stage 1 depends on the
vertical datum: footprints, densities and thinning are horizontal. A later
stage needs only heights relative to each cloud's own ground, unless it
mixes in heights from outside. Neither the headers nor the release texts
say; by the protocol this is recorded as not stated, with the sparse
flight's ground at 125.9 to 166.9 m (plot medians, median 137.6 m). The
protocol's offset between the two flights could not be computed, because
the denser flight has no ground class (see Deviations).

A check beyond the protocol (`check_evo_datum.R`) compared two plots'
airborne ground with the ground of the georeferenced spring 2024 scans of
the same plots, whose release states heights in N2000, the Finnish
orthometric system. Every 20th scan point was read, and points within
0.05 m of the scans' own ground were kept inside the 17.5 m footprint. The
sparse flight's ground there is a TIN (triangulated irregular network: its
ground points joined into triangles, with heights interpolated linearly
across each). The scan ground minus the airborne surface, median and
interquartile range:

| Plot | Scan ground points | Minus the sparse flight's ground (class 2 TIN) | Minus the denser flight's lowest return per 1 m cell |
| --- | ---: | --- | --- |
| 1036 | 495,409 | +6.86 m (6.80 to 6.91) | +6.97 m (6.87 to 7.03) |
| 1021 | 84,428 | +8.56 m (8.50 to 8.63) | +8.64 m (8.56 to 8.71) |

Orthometric airborne heights would give about 0 m and ellipsoidal ones
roughly −17 to −19 m, the height of the geoid above the GRS80 ellipsoid in
southern Finland (a general value, not checked against a geoid model here).
Neither fits, and the two plots differ by 1.7 m, so the 2024 scans
are no consistent height reference here and the check does not settle the
question. On these two plots it does show the two flights agreeing
vertically: the denser flight's lowest returns sit 0.08 to 0.11 m above the
sparse flight's ground model, as lowest returns in a 1 m cell should. The
other 117 plots were not compared.

## Densities on the common footprints

The footprint of a common plot is a disc of 17.5 m radius around the denser
cloud's centre, 962.1 m². Every point is counted except the noise classes 7
and 18 and withheld points, of which neither release holds any. A first
return has `ReturnNumber` 1. All-return density sets the thinning target.
First-return density counts first returns: in a native cloud it is close to
the density of pulses (within 1% on these footprints, see Pulses), in a
thinned cloud it is not. The benchmark's density ladder names its rungs by
all-return target density and reports the measured first-return density
beside each ([density-ladder study](density-ladder-sweep-results.md)).

Medians over plots, with the range in brackets, in points per m² (source:
`density.csv` of the root):

| Plots | Number | Denser flight, all | Denser flight, first | Sparse flight, all | Sparse flight, first | Thinned, all | Thinned, first | Thinned first over sparse first |
| --- | ---: | --- | --- | --- | --- | --- | --- | --- |
| All common plots | 119 | 12.71 (7.60–48.75) | 5.92 (4.98–26.41) | 2.36 (0.87–5.86) | 1.18 (0.51–2.75) | 2.36 (0.89–5.82) | 1.21 (0.45–2.67) | 1.03 (0.83–1.40) |
| May, one date | 67 | 12.71 (7.75–44.43) | 5.92 (5.01–20.49) | 1.30 (0.87–4.62) | 0.62 (0.51–2.06) | 1.31 (0.89–4.63) | 0.65 (0.45–2.13) | 1.01 (0.83–1.22) |
| May, both dates | 23 | 18.28 (10.36–48.75) | 10.71 (5.14–26.41) | 3.76 (2.31–5.86) | 1.83 (0.85–2.75) | 3.75 (2.29–5.82) | 2.01 (1.11–2.67) | 1.05 (0.89–1.40) |
| September, one date | 5 | 10.07 (9.31–11.41) | 5.36 (4.98–5.41) | 1.21 (1.14–1.29) | 0.58 (0.56–0.60) | 1.21 (1.12–1.28) | 0.62 (0.61–0.65) | 1.08 (1.06–1.10) |
| September, both dates | 24 | 12.91 (7.60–36.60) | 6.02 (5.24–17.65) | 2.77 (1.71–4.45) | 1.29 (0.88–2.14) | 2.77 (1.69–4.45) | 1.31 (1.08–2.19) | 1.04 (0.92–1.22) |

"May" and "September" are the date of most of the sparse cloud's points;
"both dates" marks the 47 plots whose sparse cloud holds points of both. The
split by date was added after the first dry run (see Deviations).
Taken one date at a time, those 47 clouds hold 1.25 points per m² from
22 May (0.82–4.70) and 1.24 from 8 September (0.89–3.16), about as much as
most single-date plots. All 47 hold two or three strips of the sparse
flight on the footprint, and so do 29 single-date plots, such as 1034 with
4.62 points per m² (see Strips); the denser flight is denser on the mixed
plots too.

About 48% of the points are first returns in both flights (median share
0.48 on the footprints); for the releases' stated densities see Strips.

## Thinning

The root `work/evo_native_sparse/evo/frozen_v1` holds, for each of the 119
common plots, the canonical denser and sparse clouds and the denser cloud
thinned to the sparse cloud's all-return density on the footprint, with the
plot's own seed, `seed_for("EVO", <plot>, "matched")`; the 119 seeds are
distinct. No plot is "upsampled": the targets run from 0.87 to 5.86 points
per m², the denser flight from 7.60 to 48.75.

Point thinning keeps `round(25 × target)` points of each 5 m cell, and the
footprint cuts some cells, so how many of a cut cell's kept points fall
inside it varies: the thinned footprints hold the target plus 0.003 points
per m² at the median (−0.097 to +0.056). The thinned
clouds' first-return density is 1.03 times the native sparse flight's at the
median; it is more than 10% above on 16 plots and more than 10% below on 4.
On the 72 single-date plots the ratio is 1.02 (0.83 to 1.22), with 7 plots
more than 10% above and 3 more than 10% below. That agreement follows from
the two flights' equal share of first returns, not from thinning; see
Pulses.

Point thinning was frozen because the question is about the repository's
own thinning, which `freeze_clips.R` applies to single returns. Both
flights' GPS times separate pulses: no pulse holds more than one first
return on any plot. Thinning by whole pulses (`frozen_thin_pulses`) would
therefore be possible on Evo, unlike on the 2021 SOAP and TEAK tiles; it is
a candidate second arm for a later stage, which would need its own
amendment.

## Pulses (added after the review)

Counted on each footprint from the sealed clouds by
`scripts/analyze_evo_stage1.R` (sources: `pulses.csv` and `summary.json` of
the analysis folder `evo/after_review`). A pulse is one GPS time, which
separates pulses in both flights. It is placed at its point of lowest
return number, as the repository's pulse thinning places a pulse, so a pulse
whose first return falls outside the footprint does not count even when a
later return falls inside. Medians over the 119 plots, with the range in
brackets:

| Cloud | Pulses per m² | Points per pulse | First-return share |
| --- | --- | --- | --- |
| Denser flight | 5.92 (4.98–26.41) | 2.07 (1.37–2.52) | 0.483 (0.398–0.731) |
| Sparse flight | 1.18 (0.51–2.75) | 2.07 (1.48–2.96) | 0.482 (0.338–0.674) |
| Thinned denser flight | 2.09 (0.86–3.97) | 1.10 (1.02–1.47) | 0.494 (0.382–0.779) |

The thinned clouds hold 1.80 times the native sparse flight's pulses
(1.36 to 2.78; 1.85, from 1.52 to 2.19, on the 72 single-date plots).
Counted instead as the distinct GPS times among the points inside, as the
review counted them, the ratio is 1.68 (1.32 to 2.13). The two counts differ
because native sparse pulses carry about two returns and straddle the
footprint's edge, so counting every pulse with a point inside takes in more
of them (1.08 times the placed count at the median), while thinned pulses
carry about one return and do not (1.00).

Random point thinning gives every point about the same chance whatever its
return number, so the thinned cloud keeps the denser flight's share of first
returns. The two flights happen to have the same share, so the first-return
densities agree; over plots, the thinned-to-native first-return ratio
follows the ratio of the two flights' first-return shares (correlation
0.93). The pulses do not agree. Thinning keeps 12% of the denser cloud's
points at the median, and a kept point is usually the only one of its
pulse: 1.10 points per pulse against 2.07 in the native sparse flight. A
thinned cloud therefore holds about 1.8 times as many lines of sight, each
with about one return where a native pulse carries about two. In a thinned
cloud first-return density is not pulse density: 1.21 first returns against
2.09 pulses per m². 44% of its pulses are placed at a later return because
their first return was dropped; on a uniform footprint that moves as many
pulses in as out.

The protocol's limits say the recorded first-return densities "show how
far" thinning single returns instead of whole pulses matters. They cannot:
with equal first-return shares they agree by construction, and neither
density tells whether a detector finds trees differently with more lines of
sight carrying fewer returns. Only a detector comparison could, and a
pulse-thinned arm beside the point-thinned one would separate the two
effects. Amendment 2 of the protocol records this.

**Pulses without a first return.** Over the whole released disc, a median
4.8% of the sparse flight's pulses (0.1 to 18.0%) and 1.8% of the denser
flight's (0.1 to 13.7%) have no first return in the cloud (per plot in the
per-plot table). Their points lie near the edge of the disc, at a median
radius of 24.0 m in the sparse flight (plot medians from 22.7 to 25.1 m),
as when an oblique beam's first return falls outside the release's 25 m cut
and its later returns inside; their share rises with the sparse flight's
scan angle (Spearman correlation 0.79 over plots). Inside the 17.5 m
footprint at most 0.6% of a sparse cloud's pulses lack a first return, so
there the native first-return density counts the native pulses (1.000 first
returns per pulse, 0.993 to 1.001); over the whole disc it would undercount
them by those shares.

**The two largest first-return ratios**, those of 2087 (1.40) and 1117
(1.22), are a counting effect of the footprint, not of the flights. Their
sparse footprints hold 2.96 and 2.76 points per placed pulse and low
first-return shares (0.34 and 0.36). Yet their pulses record about as many
returns as the denser flight's (2.23 and 2.18 returns, the mean number of
returns of their first returns on the footprint, against 2.22 and 2.24),
and over the whole disc the two plots hold 1.95 and 2.00 points per pulse.
Their footprints collect later returns of pulses placed outside them:
counting every pulse with a point inside gives 1.61 and 1.46 times the
placed pulses, against a median of 1.08. Both plots also have high disc
shares of pulses without a first return (14.7 and 18.0%) and a median
sparse scan angle of 19°, as do 12 other plots. That fits the edge of one
strip's swath crossing these footprints, where beams are most oblique; this
is an inference, not checked against the flight lines' geometry.

## Strips (added after the review)

A strip is a flight line, read from the point source ID of each point, that
holds more than 2% of a footprint's points; counting runs of GPS time
without a gap of more than 30 s gives the same number on every footprint
(source: `strips.csv` of the analysis folder; per plot in the per-plot
table).

| Strips on the footprint | Denser flight | Sparse flight |
| ---: | ---: | ---: |
| 1 | 72 | 43 |
| 2 | 43 | 56 |
| 3 | 4 | 20 |

All 47 plots with sparse points of both dates hold two or three strips, and
so do 29 of the 72 single-date plots: one date is not one pass. Where one
strip covers the footprint, the denser flight holds 11.74 points and 5.66
first returns per m² at the median (72 footprints; 7.60–16.37 and
4.98–6.51), and the sparse flight 1.18 points and 0.58 first returns per m²
(43 footprints; 0.87–1.41 and 0.51–0.65). These are the like-for-like
single-pass densities; pulses per m² equal the first-return densities on
them.

The releases' figures read as the pulse density of one strip (an
inference). For flat ground, one strip's pulse density is the pulse rate
divided by the ground speed times the swath width, and the swath is about
twice the flying height times the tangent of the largest scan angle. The
releases give the pulse rates, the speed (150 knots, 77.2 m/s) and the
flying heights; the largest scan angles in the clouds, 16° and 21°, stand
in for the half fields of view and are approximate, since the plot clips
need not reach the edges of the swaths:

- denser flight: swath 2 × 900 m × tan 16° ≈ 516 m;
  240,000 / (77.2 × 516) ≈ 6.0 pulses per m²;
- sparse flight: swath 2 × 2,500 m × tan 21° ≈ 1,919 m;
  105,000 / (77.2 × 1,919) ≈ 0.71 pulses per m².

Both match the releases' "about 6" and "about 0.7 points/m²" and lie 6% and
22% above the single-strip first-return densities measured on the
footprints (5.66 and 0.58), as they would with a wider true swath or pulses
that return nothing.

## Leaf state

The denser flight's release says it was flown "in leaf-on conditions" on
5 September 2014. The sparse flight's release states no leaf condition for
either of its dates. On 22 May birch, the main broadleaf at Evo, is usually
leafing out in southern Finland, a general expectation that was not checked
against a record for 2014; "leaf-off" in May would be an assumption, and
this report does not make it. The release of the 2024 scans calls its scans
of 22 April to 14 May 2024 leaf-off, in another year.

Only the five plots flown on 8 September alone are free of the difference in
month, not the whole September subset as the protocol said (24 of its 29
plots hold 27 to 50% May points; Amendment 2 corrects this). Splitting each
sparse cloud by date would give a September-only native cloud on 52 plots,
with 0.60 first returns per m² on their footprints at the median (0.35 to
1.54); a later stage may choose that.

## Reference admission

No plot has an admissible field tree reference (source:
`reference_admission.csv` of the root, one row per plot and source):

| Source | Plots it covers | Rules failed | Positions from | Heights from |
| --- | --- | --- | --- | --- |
| Field inventory of summer 2014 | not known (91 plots; the 37 re-measured in 2019 are those of the 2014 scans) | open access, published positions, six trees | the 2014 scans, checked in the field | field |
| Six open benchmark plots | not known (six of 24) | open access, published positions, six trees | the 2014 scans, checked in the field | field |
| Scans and tree attributes of spring 2024 | 55 plot numbers, all among the 119 | field diameters of 2013 to 2015, six trees | the 2024 scans | absent |
| Point clouds of 302 conifers | 56 plot numbers, all among the 119 | published positions, field diameters of 2013 to 2015, six trees | none | absent |

"Six trees" fails wherever no tree table in the admission's shape (plot,
diameter, live status, inside the plot) was obtained, so no tree was counted
against the gate. The 2024 table was not fetched: its description already
gives diameters measured on the 2024 scans, which fail the field-diameter
rule whatever the table holds.

**What was tried.** The Fairdata catalogue was searched with ten queries
(212 records for Evo alone), and the records of three related releases were
read: the 2019 scans of the 37 plots, the restricted raw scans and the 2009
airborne flight; none holds a tree table. Catalogue and open-access indexes located
copies of the field study and the benchmark paper; both were read in full
from the University of Eastern Finland repository, after a copy of the
benchmark paper on HAL returned an error page. For the six benchmark plots:
the stated data page (HTTP 404); the web archive's index of that page, of
the whole site and of the shared folder's path; archived pages of 2015
(test data by e-mail request to the coordinators, for participants), 2018
("link coming soon") and 2019 (a link to the shared folder); the shared
folder itself (HTTP 403 without a login); and two web searches, which found
no download. An attempt to read the web archive's copy of the shared
folder's listing was stopped by this session's permission check before it
ran, and nothing was obtained. Each attempt, with its address, date and
result, is in [evo-reference-sources.json](../docs/evo-reference-sources.json).
Nobody was contacted, no account was created and no agreement was accepted.

**What would be needed.** The 2014 tree map and field inventory of the Evo
plots, published under terms that allow this use: tree positions in a stated
coordinate system (ETRS-TM35FIN, or plot coordinates with each plot's centre
and orientation), diameters, heights and live status, and the plot
boundaries. The study's authors at the University of Helsinki and the
University of Eastern Finland hold it. Three further conditions:

- a table obtained by request is not published, so it fails the protocol's
  first admission rule, and using one would need an amendment;
- the field plots' numbers must map to the 119 airborne plot numbers, which
  no accessible source does;
- the six benchmark plots carry a restriction to non-profit research, and
  alone they could not reach the ten plots stage 2 needs.

## Stage 1 reading

| Count | Plots |
| --- | ---: |
| Plot numbers in either flight | 119 |
| Common to both flights (joined by number and by geometry, footprint covered) | 119 |
| With an admissible field tree reference | 0 |
| Common and admissible | 0 |
| September subset (sparse cloud mostly flown on 8 September) | 29 |
| of which flown on 8 September only | 5 |
| September subset with an admissible field tree reference | 0 |

Stage 2 needs at least ten common plots with an admissible field tree
reference. With none, **stage 2 is not run under this protocol** (source:
`freeze.json` of the root, field `reading`; for the wording of its outcome
see Deviations). The sealed root stands ready should a reference become
available; a stage 2 would need its own amendment before any score, as the
protocol says.

## Per plot

One row per plot number; every plot is common to both flights and none has
an admissible field tree reference. Densities are per m² on the 17.5 m
footprint. The sparse flight's date of most points (month-day of 2014) and
its share are given on the whole released disc, as the root records them,
and, added after the review, on the footprint, where "switched" marks a
different date; the gap is 106 days for a May date and −3 for a September
one. Strips, pulses and pulses without a first return were added after the
review. Sources: `crosswalk.csv` and `density.csv` of the root, and the
analysis folder, whose `tables.md` holds this table as generated.

| Plot | Scans of 2014 | Sparse date, disc | Sparse date, footprint | Strips, denser / sparse | All returns per m², denser / sparse / thinned | First returns per m², denser / sparse / thinned | Thinned pulses per m² (over native) | Points per pulse, sparse / thinned | Pulses without a first return on the disc, denser / sparse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1001 | no | 09-08 (100%) | 09-08 (100%) | 1 / 1 | 10.04 / 1.21 / 1.21 | 4.98 / 0.58 / 0.61 | 1.12 (1.94) | 2.10 / 1.09 | 1.7% / 3.9% |
| 1002 | yes | 09-08 (100%) | 09-08 (100%) | 1 / 1 | 10.76 / 1.26 / 1.28 | 5.41 / 0.60 / 0.65 | 1.18 (1.96) | 2.10 / 1.09 | 1.6% / 4.6% |
| 1003 | no | 09-08 (100%) | 09-08 (100%) | 1 / 1 | 9.31 / 1.14 / 1.12 | 5.06 / 0.59 / 0.64 | 1.05 (1.77) | 1.92 / 1.07 | 2.4% / 4.5% |
| 1004 | no | 09-08 (100%) | 09-08 (100%) | 1 / 1 | 10.07 / 1.15 / 1.16 | 5.36 / 0.58 / 0.62 | 1.08 (1.86) | 1.96 / 1.07 | 2.4% / 4.8% |
| 1005 | yes | 05-22 (61%) | 05-22 (60%) | 1 / 2 | 13.84 / 3.29 / 3.27 | 6.16 / 1.58 / 1.42 | 2.66 (1.68) | 2.08 / 1.23 | 2.5% / 5.8% |
| 1007 | yes | 09-08 (56%) | 09-08 (55%) | 1 / 2 | 12.06 / 2.53 / 2.54 | 5.77 / 1.20 / 1.24 | 2.21 (1.84) | 2.11 / 1.15 | 0.7% / 4.1% |
| 1009 | yes | 09-08 (73%) | 09-08 (71%) | 2 / 2 | 24.65 / 3.63 / 3.63 | 13.45 / 1.83 / 1.99 | 3.35 (1.83) | 1.98 / 1.08 | 2.8% / 6.0% |
| 1012 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 10.44 / 1.04 / 1.03 | 5.61 / 0.57 / 0.57 | 0.97 (1.70) | 1.82 / 1.06 | 1.1% / 2.6% |
| 1013 | yes | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 27.63 / 1.30 / 1.31 | 12.51 / 0.59 / 0.60 | 1.26 (2.14) | 2.20 / 1.04 | 3.1% / 1.2% |
| 1014 | yes | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 26.94 / 1.34 / 1.35 | 13.10 / 0.60 / 0.69 | 1.30 (2.19) | 2.26 / 1.04 | 1.8% / 0.8% |
| 1015 | yes | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 23.33 / 1.09 / 1.07 | 12.47 / 0.59 / 0.60 | 1.05 (1.79) | 1.85 / 1.02 | 2.4% / 1.1% |
| 1016 | yes | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 26.07 / 1.23 / 1.23 | 12.37 / 0.59 / 0.62 | 1.19 (2.02) | 2.08 / 1.03 | 3.2% / 2.2% |
| 1018 | no | 05-22 (51%) | 05-22 (51%) | 1 / 2 | 10.36 / 2.31 / 2.29 | 5.51 / 1.17 / 1.23 | 2.01 (1.71) | 1.97 / 1.14 | 1.3% / 3.0% |
| 1019 | yes | 05-22 (51%) | 05-22 (51%) | 1 / 2 | 11.69 / 2.31 / 2.32 | 5.42 / 1.15 / 1.11 | 1.99 (1.72) | 2.00 / 1.17 | 1.6% / 3.1% |
| 1020 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 13.48 / 1.25 / 1.24 | 6.30 / 0.59 / 0.57 | 1.16 (1.98) | 2.13 / 1.07 | 1.3% / 1.4% |
| 1021 | no | 09-08 (51%) | 09-08 (52%) | 1 / 2 | 7.60 / 1.71 / 1.69 | 5.24 / 1.15 / 1.19 | 1.57 (1.36) | 1.48 / 1.08 | 2.2% / 2.6% |
| 1023 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 29.03 / 1.14 / 1.13 | 14.87 / 0.57 / 0.58 | 1.10 (1.94) | 2.00 / 1.02 | 4.2% / 4.1% |
| 1024 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 27.98 / 1.08 / 1.05 | 14.72 / 0.56 / 0.55 | 1.03 (1.83) | 1.93 / 1.02 | 3.4% / 2.6% |
| 1025 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 11.66 / 1.23 / 1.25 | 5.09 / 0.55 / 0.56 | 1.14 (2.06) | 2.21 / 1.10 | 8.5% / 2.8% |
| 1026 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 11.67 / 1.23 / 1.23 | 5.01 / 0.53 / 0.57 | 1.14 (2.15) | 2.31 / 1.08 | 3.2% / 6.7% |
| 1028 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 11.93 / 1.13 / 1.12 | 5.43 / 0.52 / 0.54 | 1.05 (2.03) | 2.19 / 1.07 | 9.8% / 5.5% |
| 1029 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 11.99 / 1.18 / 1.19 | 5.01 / 0.55 / 0.51 | 1.09 (2.00) | 2.17 / 1.09 | 11.3% / 3.7% |
| 1030 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.93 / 1.35 / 1.35 | 5.30 / 0.56 / 0.55 | 1.21 (2.17) | 2.42 / 1.12 | 1.9% / 5.0% |
| 1031 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.06 / 1.16 / 1.16 | 5.41 / 0.54 / 0.54 | 1.04 (1.93) | 2.14 / 1.11 | 1.4% / 4.3% |
| 1032 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.89 / 1.18 / 1.15 | 5.69 / 0.57 / 0.52 | 1.06 (1.86) | 2.05 / 1.08 | 2.4% / 2.5% |
| 1034 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 12.71 / 4.62 / 4.63 | 5.59 / 2.06 / 2.13 | 3.43 (1.66) | 2.24 / 1.35 | 0.1% / 6.0% |
| 1036 | no | 05-22 (70%) | 05-22 (71%) | 1 / 3 | 10.97 / 3.81 / 3.82 | 5.85 / 1.97 / 2.07 | 3.18 (1.61) | 1.94 / 1.20 | 0.2% / 4.3% |
| 1037 | no | 05-22 (72%) | 05-22 (72%) | 2 / 3 | 23.64 / 4.39 / 4.42 | 12.55 / 2.23 / 2.39 | 3.95 (1.77) | 1.97 / 1.12 | 0.2% / 4.0% |
| 1038 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 11.67 / 3.03 / 3.06 | 5.66 / 1.45 / 1.53 | 2.54 (1.75) | 2.09 / 1.21 | 1.2% / 8.0% |
| 1039 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 12.63 / 2.67 / 2.67 | 5.93 / 1.26 / 1.29 | 2.26 (1.79) | 2.12 / 1.18 | 2.6% / 8.6% |
| 1041 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 13.27 / 2.80 / 2.79 | 5.34 / 1.24 / 1.18 | 2.32 (1.86) | 2.25 / 1.20 | 2.7% / 7.5% |
| 1042 | no | 05-22 (100%) | 05-22 (100%) | 2 / 3 | 16.45 / 4.02 / 3.98 | 7.30 / 1.88 / 1.96 | 3.12 (1.66) | 2.14 / 1.28 | 9.7% / 7.7% |
| 1044 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 40.16 / 2.49 / 2.53 | 18.74 / 1.18 / 1.23 | 2.40 (2.03) | 2.10 / 1.05 | 3.5% / 5.8% |
| 1045 | yes | 05-22 (56%) | 05-22 (60%) | 2 / 3 | 32.47 / 4.40 / 4.39 | 14.89 / 1.82 / 2.05 | 3.92 (2.16) | 2.42 / 1.12 | 3.5% / 11.9% |
| 1047 | no | 05-22 (70%) | 05-22 (70%) | 2 / 3 | 26.20 / 3.74 / 3.75 | 10.71 / 1.73 / 1.54 | 3.12 (1.80) | 2.16 / 1.20 | 7.4% / 6.2% |
| 1048 | yes | 05-22 (69%) | 05-22 (69%) | 3 / 3 | 26.30 / 3.93 / 3.89 | 11.91 / 1.81 / 1.87 | 3.46 (1.91) | 2.17 / 1.12 | 11.0% / 8.0% |
| 1049 | no | 05-22 (68%) | 05-22 (69%) | 2 / 3 | 19.72 / 3.58 / 3.60 | 11.11 / 1.83 / 2.04 | 3.27 (1.79) | 1.96 / 1.10 | 10.6% / 7.8% |
| 1050 | no | 05-22 (69%) | 05-22 (69%) | 3 / 3 | 48.75 / 3.76 / 3.75 | 26.41 / 1.86 / 2.06 | 3.57 (1.92) | 2.02 / 1.05 | 4.0% / 7.6% |
| 1051 | no | 05-22 (68%) | 05-22 (68%) | 3 / 3 | 48.27 / 3.68 / 3.70 | 26.13 / 1.86 / 2.07 | 3.53 (1.90) | 1.98 / 1.05 | 4.1% / 7.2% |
| 1052 | yes | 05-22 (72%) | 05-22 (71%) | 1 / 3 | 12.71 / 4.93 / 4.90 | 5.14 / 2.12 / 2.01 | 3.36 (1.58) | 2.33 / 1.46 | 3.1% / 7.1% |
| 1053 | no | 05-22 (78%) | 05-22 (80%) | 1 / 3 | 11.95 / 5.86 / 5.82 | 5.53 / 2.75 / 2.67 | 3.97 (1.45) | 2.13 / 1.47 | 0.7% / 6.6% |
| 1054 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 13.36 / 3.96 / 3.98 | 5.98 / 1.66 / 1.82 | 3.08 (1.84) | 2.37 / 1.29 | 0.8% / 11.2% |
| 1055 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 13.29 / 2.65 / 2.65 | 6.08 / 1.18 / 1.16 | 2.26 (1.91) | 2.24 / 1.17 | 0.3% / 9.2% |
| 1057 | no | 09-08 (50%) | 09-08 (51%) | 2 / 2 | 24.24 / 2.28 / 2.26 | 12.34 / 1.12 / 1.17 | 2.12 (1.89) | 2.03 / 1.07 | 2.1% / 3.3% |
| 1058 | yes | 09-08 (63%) | 09-08 (63%) | 1 / 2 | 13.76 / 3.02 / 3.06 | 6.42 / 1.39 / 1.48 | 2.54 (1.82) | 2.17 / 1.20 | 0.6% / 8.2% |
| 1059 | yes | 09-08 (72%) | 09-08 (70%) | 1 / 2 | 12.71 / 4.34 / 4.35 | 5.75 / 1.93 / 1.99 | 3.27 (1.69) | 2.24 / 1.33 | 0.6% / 5.6% |
| 1060 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.70 / 1.26 / 1.29 | 6.03 / 0.61 / 0.64 | 1.19 (1.94) | 2.06 / 1.08 | 0.6% / 5.6% |
| 1061 | yes | 09-08 (62%) | 09-08 (61%) | 1 / 2 | 13.04 / 3.23 / 3.21 | 6.03 / 1.47 / 1.50 | 2.62 (1.78) | 2.19 / 1.23 | 1.2% / 6.3% |
| 1062 | yes | 09-08 (72%) | 09-08 (71%) | 1 / 2 | 12.05 / 4.45 / 4.45 | 5.74 / 2.14 / 2.19 | 3.33 (1.55) | 2.07 / 1.34 | 1.1% / 5.6% |
| 1063 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 13.93 / 2.68 / 2.69 | 5.78 / 1.16 / 1.10 | 2.23 (1.93) | 2.32 / 1.21 | 2.2% / 5.7% |
| 1065 | yes | 09-08 (51%) | 05-22 (51%), switched | 2 / 2 | 30.58 / 2.65 / 2.64 | 13.28 / 1.24 / 1.14 | 2.39 (1.93) | 2.14 / 1.11 | 5.4% / 5.6% |
| 1066 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 23.51 / 2.15 / 2.17 | 12.12 / 1.13 / 1.11 | 2.03 (1.80) | 1.91 / 1.07 | 1.8% / 1.1% |
| 1067 | no | 05-22 (50%) | 05-22 (50%) | 2 / 2 | 25.15 / 2.33 / 2.31 | 12.40 / 1.16 / 1.20 | 2.17 (1.86) | 2.01 / 1.07 | 2.5% / 2.6% |
| 1068 | yes | 09-08 (55%) | 09-08 (56%) | 2 / 2 | 29.00 / 2.99 / 3.04 | 12.81 / 1.39 / 1.36 | 2.68 (1.92) | 2.15 / 1.14 | 6.5% / 6.8% |
| 1069 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 16.47 / 2.36 / 2.32 | 7.55 / 1.18 / 1.16 | 2.04 (1.72) | 1.99 / 1.14 | 8.0% / 3.0% |
| 1071 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 24.64 / 2.93 / 2.93 | 11.12 / 1.35 / 1.34 | 2.65 (1.97) | 2.18 / 1.10 | 6.3% / 4.3% |
| 1072 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 10.62 / 1.14 / 1.13 | 5.65 / 0.62 / 0.62 | 1.06 (1.70) | 1.83 / 1.06 | 9.5% / 1.4% |
| 1074 | no | 09-08 (51%) | 09-08 (51%) | 2 / 2 | 36.60 / 2.42 / 2.45 | 17.65 / 1.21 / 1.22 | 2.30 (1.89) | 1.99 / 1.07 | 2.2% / 1.8% |
| 1076 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 11.59 / 2.71 / 2.70 | 5.47 / 1.30 / 1.32 | 2.28 (1.76) | 2.09 / 1.18 | 0.7% / 4.3% |
| 1077 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 10.19 / 2.48 / 2.47 | 5.16 / 1.17 / 1.24 | 2.08 (1.77) | 2.11 / 1.19 | 1.4% / 3.3% |
| 1078 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 20.27 / 2.17 / 2.17 | 11.01 / 1.28 / 1.25 | 2.05 (1.60) | 1.69 / 1.06 | 0.9% / 0.6% |
| 1079 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 9.70 / 1.18 / 1.19 | 5.66 / 0.65 / 0.69 | 1.12 (1.71) | 1.82 / 1.06 | 1.1% / 0.1% |
| 1081 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 23.20 / 1.28 / 1.27 | 11.21 / 0.65 / 0.62 | 1.22 (1.87) | 1.98 / 1.05 | 5.4% / 0.2% |
| 1082 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 44.43 / 2.71 / 2.75 | 20.49 / 1.23 / 1.30 | 2.62 (2.12) | 2.19 / 1.05 | 3.3% / 5.2% |
| 1083 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 30.00 / 1.18 / 1.15 | 16.50 / 0.64 / 0.62 | 1.11 (1.72) | 1.84 / 1.04 | 4.4% / 1.3% |
| 1085 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.50 / 1.36 / 1.37 | 5.76 / 0.64 / 0.61 | 1.27 (2.00) | 2.13 / 1.07 | 13.4% / 1.8% |
| 1086 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 11.61 / 2.34 / 2.37 | 5.72 / 1.20 / 1.21 | 2.05 (1.71) | 1.94 / 1.15 | 1.4% / 2.0% |
| 1087 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 9.97 / 1.09 / 1.07 | 5.51 / 0.60 / 0.62 | 1.02 (1.69) | 1.81 / 1.05 | 1.4% / 1.4% |
| 1089 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.58 / 1.23 / 1.23 | 5.53 / 0.61 / 0.52 | 1.13 (1.85) | 2.02 / 1.09 | 0.6% / 2.9% |
| 1090 | yes | 09-08 (51%) | 05-22 (50%), switched | 1 / 2 | 12.78 / 2.44 / 2.47 | 5.86 / 1.13 / 1.20 | 2.13 (1.88) | 2.16 / 1.16 | 1.0% / 3.8% |
| 1091 | no | 09-08 (59%) | 09-08 (58%) | 1 / 2 | 11.79 / 2.89 / 2.89 | 6.01 / 1.38 / 1.53 | 2.47 (1.79) | 2.09 / 1.17 | 0.9% / 6.1% |
| 1092 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 18.57 / 1.94 / 1.98 | 11.96 / 1.11 / 1.29 | 1.89 (1.71) | 1.75 / 1.05 | 2.7% / 2.1% |
| 1094 | yes | 09-08 (62%) | 09-08 (62%) | 1 / 2 | 14.12 / 3.30 / 3.33 | 6.15 / 1.55 / 1.47 | 2.76 (1.77) | 2.13 / 1.21 | 0.8% / 5.6% |
| 1095 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 11.59 / 2.42 / 2.45 | 5.67 / 1.18 / 1.20 | 2.10 (1.79) | 2.06 / 1.17 | 1.6% / 5.1% |
| 1097 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 19.17 / 2.36 / 2.36 | 10.86 / 1.30 / 1.39 | 2.21 (1.70) | 1.82 / 1.07 | 1.4% / 3.3% |
| 1100 | no | 05-22 (71%) | 05-22 (70%) | 3 / 3 | 44.19 / 4.24 / 4.25 | 20.77 / 2.08 / 2.04 | 3.93 (1.89) | 2.04 / 1.08 | 3.2% / 4.8% |
| 1104 | no | 05-22 (100%) | 05-22 (100%) | 1 / 3 | 12.53 / 3.79 / 3.83 | 5.45 / 1.79 / 1.71 | 2.99 (1.67) | 2.11 / 1.28 | 0.9% / 2.7% |
| 1106 | no | 05-22 (65%) | 05-22 (65%) | 2 / 3 | 21.74 / 3.29 / 3.25 | 13.10 / 1.81 / 1.99 | 3.05 (1.68) | 1.82 / 1.07 | 0.2% / 2.4% |
| 1108 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 10.13 / 2.12 / 2.11 | 6.00 / 1.19 / 1.24 | 1.91 (1.60) | 1.78 / 1.11 | 1.0% / 7.2% |
| 1109 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 10.65 / 2.23 / 2.24 | 6.04 / 1.18 / 1.30 | 2.02 (1.71) | 1.89 / 1.11 | 0.5% / 6.2% |
| 1110 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 10.30 / 2.25 / 2.25 | 5.92 / 1.23 / 1.33 | 2.00 (1.62) | 1.83 / 1.13 | 0.8% / 6.0% |
| 1111 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 10.39 / 2.25 / 2.26 | 6.01 / 1.23 / 1.31 | 2.03 (1.64) | 1.83 / 1.12 | 0.5% / 6.6% |
| 1112 | no | 05-22 (100%) | 05-22 (100%) | 1 / 2 | 13.28 / 3.48 / 3.48 | 5.79 / 1.62 / 1.54 | 2.81 (1.73) | 2.15 / 1.24 | 2.5% / 6.9% |
| 1113 | yes | 05-22 (72%) | 05-22 (72%) | 2 / 3 | 18.28 / 3.90 / 3.96 | 11.06 / 2.14 / 2.44 | 3.57 (1.67) | 1.83 / 1.11 | 1.5% / 4.5% |
| 1117 | no | 09-08 (61%) | 09-08 (52%) | 2 / 2 | 34.28 / 2.43 / 2.47 | 14.72 / 0.88 / 1.08 | 2.24 (2.54) | 2.76 / 1.11 | 5.2% / 18.0% |
| 1118 | no | 05-22 (100%) | 05-22 (100%) | 2 / 2 | 22.10 / 3.17 / 3.20 | 10.80 / 1.46 / 1.55 | 2.85 (1.94) | 2.16 / 1.12 | 4.1% / 8.9% |
| 1119 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 16.37 / 1.20 / 1.18 | 6.51 / 0.54 / 0.45 | 1.09 (2.01) | 2.22 / 1.09 | 1.0% / 3.3% |
| 1120 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 7.75 / 0.87 / 0.89 | 5.66 / 0.57 / 0.70 | 0.86 (1.52) | 1.52 / 1.03 | 0.2% / 0.9% |
| 1121 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 13.39 / 1.41 / 1.42 | 5.51 / 0.62 / 0.58 | 1.29 (2.09) | 2.27 / 1.10 | 0.3% / 1.3% |
| 1122 | no | 09-08 (65%) | 09-08 (65%) | 1 / 2 | 13.58 / 3.24 / 3.24 | 5.91 / 1.54 / 1.44 | 2.63 (1.70) | 2.10 / 1.23 | 0.4% / 6.3% |
| 1123 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.67 / 1.28 / 1.30 | 5.53 / 0.58 / 0.59 | 1.19 (2.06) | 2.21 / 1.09 | 1.4% / 2.2% |
| 1124 | no | 09-08 (52%) | 09-08 (51%) | 1 / 2 | 11.06 / 2.43 / 2.45 | 5.45 / 1.17 / 1.25 | 2.08 (1.77) | 2.07 / 1.18 | 0.8% / 4.9% |
| 1125 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 21.23 / 1.06 / 1.09 | 11.46 / 0.59 / 0.54 | 1.05 (1.76) | 1.78 / 1.04 | 3.4% / 1.2% |
| 1128 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 10.11 / 1.09 / 1.06 | 5.59 / 0.59 / 0.60 | 0.99 (1.67) | 1.84 / 1.08 | 0.3% / 1.1% |
| 1131 | yes | 05-22 (50%) | 09-08 (50%), switched | 1 / 2 | 12.22 / 2.66 / 2.67 | 5.42 / 1.24 / 1.24 | 2.22 (1.80) | 2.16 / 1.20 | 1.0% / 4.4% |
| 1132 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.17 / 1.18 / 1.21 | 5.69 / 0.59 / 0.58 | 1.13 (1.93) | 2.01 / 1.07 | 0.1% / 3.2% |
| 1134 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 22.62 / 1.11 / 1.12 | 9.18 / 0.52 / 0.46 | 1.05 (2.00) | 2.13 / 1.07 | 10.4% / 5.4% |
| 1135 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 9.90 / 0.99 / 1.00 | 5.65 / 0.52 / 0.57 | 0.94 (1.81) | 1.91 / 1.06 | 0.7% / 6.4% |
| 1136 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 11.89 / 1.10 / 1.13 | 5.79 / 0.53 / 0.55 | 1.04 (1.96) | 2.08 / 1.08 | 2.1% / 5.4% |
| 1137 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 9.83 / 0.96 / 0.97 | 5.85 / 0.51 / 0.62 | 0.93 (1.81) | 1.86 / 1.04 | 0.5% / 3.7% |
| 2005 | yes | 09-08 (64%) | 09-08 (66%) | 1 / 2 | 11.38 / 3.17 / 3.17 | 5.77 / 1.49 / 1.68 | 2.65 (1.79) | 2.13 / 1.20 | 1.5% / 6.5% |
| 2019 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 12.05 / 1.29 / 1.27 | 6.07 / 0.60 / 0.65 | 1.18 (1.96) | 2.13 / 1.08 | 0.4% / 3.1% |
| 2028 | yes | 05-22 (100%) | 05-22 (100%) | 1 / 3 | 11.69 / 3.93 / 3.87 | 5.63 / 1.95 / 1.87 | 3.01 (1.54) | 2.02 / 1.29 | 1.0% / 6.0% |
| 2033 | yes | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 35.56 / 1.01 / 1.01 | 19.56 / 0.56 / 0.54 | 0.99 (1.77) | 1.81 / 1.02 | 2.9% / 3.4% |
| 2049 | no | 05-22 (100%) | 05-22 (100%) | 2 / 1 | 15.62 / 1.10 / 1.08 | 7.15 / 0.56 / 0.51 | 1.00 (1.79) | 1.96 / 1.07 | 7.4% / 10.9% |
| 2054 | no | 09-08 (71%) | 09-08 (70%) | 2 / 2 | 29.28 / 3.47 / 3.47 | 14.67 / 1.64 / 1.72 | 3.19 (1.94) | 2.11 / 1.09 | 2.7% / 5.1% |
| 2058 | no | 09-08 (100%) | 09-08 (100%) | 1 / 1 | 11.41 / 1.29 / 1.28 | 5.41 / 0.56 / 0.62 | 1.19 (2.11) | 2.29 / 1.08 | 1.5% / 5.1% |
| 2064 | no | 05-22 (72%) | 05-22 (72%) | 1 / 3 | 11.05 / 4.03 / 4.05 | 5.73 / 1.98 / 2.12 | 3.23 (1.63) | 2.03 / 1.25 | 2.8% / 7.2% |
| 2071 | no | 05-22 (100%) | 05-22 (100%) | 1 / 1 | 10.44 / 1.15 / 1.15 | 5.65 / 0.58 / 0.67 | 1.07 (1.85) | 1.99 / 1.07 | 1.2% / 4.0% |
| 2072 | no | 05-22 (66%) | 05-22 (67%) | 1 / 3 | 12.40 / 4.32 / 4.32 | 5.34 / 1.90 / 1.82 | 3.19 (1.68) | 2.27 / 1.35 | 0.9% / 7.5% |
| 2083 | no | 09-08 (51%) | 09-08 (51%) | 1 / 2 | 11.22 / 2.23 / 2.21 | 5.68 / 1.14 / 1.14 | 1.93 (1.70) | 1.96 / 1.15 | 1.6% / 4.4% |
| 2084 | no | 05-22 (100%) | 05-22 (100%) | 2 / 3 | 37.01 / 3.63 / 3.66 | 18.44 / 1.83 / 1.84 | 3.40 (1.85) | 1.98 / 1.08 | 3.0% / 4.8% |
| 2087 | no | 05-22 (56%) | 09-08 (55%), switched | 2 / 2 | 42.64 / 2.51 / 2.50 | 19.88 / 0.85 / 1.19 | 2.36 (2.78) | 2.96 / 1.06 | 2.9% / 14.7% |
| 2092 | yes | 09-08 (53%) | 09-08 (53%) | 2 / 2 | 10.84 / 2.10 / 2.12 | 5.66 / 1.10 / 1.15 | 1.85 (1.68) | 1.91 / 1.15 | 11.9% / 6.0% |
| 2096 | no | 05-22 (74%) | 05-22 (75%) | 1 / 3 | 10.69 / 4.39 / 4.43 | 5.61 / 2.23 / 2.35 | 3.36 (1.51) | 1.97 / 1.32 | 3.2% / 6.7% |
| 2100 | no | 05-22 (62%) | 05-22 (62%) | 2 / 2 | 11.48 / 2.88 / 2.78 | 5.77 / 1.51 / 1.38 | 2.31 (1.53) | 1.90 / 1.20 | 13.7% / 8.2% |
| 2108 | yes | 09-08 (50%) | 09-08 (51%) | 1 / 2 | 11.48 / 2.34 / 2.36 | 6.06 / 1.15 / 1.26 | 2.09 (1.82) | 2.04 / 1.13 | 0.4% / 4.2% |
| 2110 | no | 09-08 (53%) | 09-08 (53%) | 1 / 2 | 11.15 / 2.49 / 2.48 | 5.45 / 1.23 / 1.23 | 2.11 (1.72) | 2.03 / 1.18 | 0.9% / 2.4% |
| 2113 | no | 09-08 (61%) | 09-08 (60%) | 2 / 2 | 32.29 / 3.10 / 3.13 | 14.32 / 1.33 / 1.41 | 2.88 (2.16) | 2.33 / 1.09 | 4.4% / 6.3% |

## Deviations from the protocol

The protocol was amended twice. The first amendment came before any cloud
was read: the footprint radius went from 20 m to 17.5 m, because the first
version's claim that no cut thinning cell reaches a 20 m footprint was
wrong, and the noise drops moved ahead of every other step. It says it came
before "any tree table counted"; by then the plot column of the open
302-conifer table had been read and its 56 plot numbers listed, so the
accurate wording is "counted against a gate". The second amendment was
appended after the results and their review; it corrects that wording, the
protocol's claims about the September subset and about what first-return
densities show, and records the change of the outcome label below.

Not run as written:

- **The vertical offset between the flights** is not computed on any plot.
  The protocol reads the sparse flight's ground points against a terrain
  model of the denser flight's class 2 points, and the denser flight has no
  class 2 point.

**The outcome's wording was changed during stage 1.** The first dry run
printed the outcome "fewer than ten admissible plots". Minutes later the
function that names it was changed to say "reference not accessible" when
no open source is a field reference of 2013 to 2015, and the root records
that wording. Both facts hold and are stated together: no plot has an
admissible field tree reference (0 of 119; ten are needed), and the 2014
field reference is not openly accessible; the two open Evo tree tables are
not field references. Whether a second stage runs does not depend on the
wording.

Beyond the protocol, during stage 1, deciding nothing:

- each flight's share of points on its date and the sparse densities of
  each date (`crosswalk.csv`, `density.csv`), added once the first dry run
  showed sparse clouds with points of both dates;
- the GeoTIFF keys of every cloud, added because the clouds carry their
  coordinate system as user-defined keys that `sf` does not read;
- the vertical datum check against the 2024 scans (Checks on the clouds),
  written during stage 1 and run on the sealed root within two minutes of
  the freeze, before the review, with its own output folder.

Added after the review, deciding nothing, without changing the root:

- the pulses, strips and footprint dates (`scripts/analyze_evo_stage1.R`),
  computed from the sealed clouds after checking them against the root's
  manifest and its id. Its first run is kept in `evo/after_review_first`;
  the second, which adds the figures of the outlier passage, the
  correlations, the edge radii and the per-plot table to the output, is in
  `evo/after_review`; every column the two runs share is identical;
- in the code: a stop when GPS times read as adjusted standard time fall
  outside the stated flight dates; the open tree table's SHA-256, now pinned
  in `docs/evo-reference-sources.json` and verified before the freeze writes
  anything; a test that the thinning is the benchmark's call; and the
  attempts and catalogue records missing from the record of what was tried.
  None of these changes a cloud or table of the root (see Reproduce for the
  root id).

Before the protocol was fixed, a test of byte ranges fetched one
terrestrial file in full; the protocol says so. Before the root was built,
the freeze was run three times into scratch roots while the terrestrial
files were still downloading: the first two read the airborne files alone,
the third also the headers of the four terrestrial files then complete.
Those roots gave the density table that the root reproduces and were
deleted. The terrestrial download was split into three parallel parts
midway, at about 1 to 2 MB/s per stream, and a last pass verified all 275
files and rewrote the download manifest, so every row there reads
"present".

## Not checked

- No horizontal registration between the two flights, or between the
  flights and any tree map, was estimated; the flights' centres agree to
  0.35 m, which says nothing about the clouds inside them.
- The sparse flight's ground class was not checked against anything but
  the 2024 scans of two plots.
- Points far above the canopy or below the ground that carry no noise
  class were not looked for; neither release uses class 7 or 18.
- Leaf state on 22 May 2014 was not checked against any phenology record.
- Whether the 91 field plots of 2014 include all 119 airborne plots, and
  which plot numbers the six open benchmark plots carry, could not be read
  from any accessible source.
- The scans of autumn 2019 and the field study's 2019 inventory were not
  assessed: their diameters fall outside 2013 to 2015.

## Outputs

All under the job directory `work/evo_native_sparse`, which is not part of
the repository:

- `external/evo/` (a link to an external drive) holds the releases under
  `raw/dense/`, `raw/sparse/` and `raw/tls/`, and `download_manifest.csv`:
  release, plot, file, dataset, path, catalogue page, bytes, SHA-256, status
  and access date of all 275 files. `reference_candidates/WDRW_trees.csv` is
  the one tree table fetched; `datum_check/` holds the two 2024 scans.
- `evo/frozen_v1/` is the sealed stage 1 root, id `1495dd6c2c3d9bee5b02910440b21dc108ff7071bf88d00bbeb9190187bc724a`
  (the SHA-256 of its `freeze_manifest.csv`). Each of the 119 plot folders
  holds `dense.laz`, `sparse.laz`, `thinned.laz` and `cell.json`. The root
  also holds `crosswalk.csv`, `checks.csv`, `tls_headers.csv`, `density.csv`,
  `reference_admission.csv` and `freeze.json`, which records the SHA-256 of
  the pinned file list, the reference sources, the protocol and every R file
  the freeze sources, the package versions, every constant and the reading.
- `evo/datum_check/` holds `datum_check.csv` and `datum_check.json`, the
  check beyond the protocol, outside the root.
- `evo/after_review/` holds the analysis added after the review:
  `pulses.csv`, `strips.csv`, `dates.csv`, `tables.md` and `summary.json`,
  which records the root id it checked, the SHA-256 of the analysis script
  and the library, and every summary figure the report quotes from it.
  `evo/after_review_first/` keeps the analysis's first run.

## Reproduce

```sh
export CLAUDE_JOB_DIR=$PWD/work/evo_native_sparse
mkdir -p "$CLAUDE_JOB_DIR"/external   # external/evo may link to a drive with 7 GB free
Rscript scripts/download_external_evo.R    # 275 files, 6.2 GB, size and SHA-256 checked
# the one tree table the freeze reads (302 conifers; SHA-256 in
# docs/evo-reference-sources.json)
Rscript -e 'source("scripts/bootstrap.R"); DL <- new.env()
  source(.find("download_external_evo.R"), local = DL)
  d <- file.path(.job_dir(), "external", "evo", "reference_candidates")
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
  DL$evo_fairdata_fetch(data.frame(dataset = "c341032d-5176-46c5-b6ca-91c5be28531a",
    pathname = "/Evo_bitemporal_pc_data_v3/WDRW_trees.csv"), file.path(d, "WDRW_trees.csv"))'
Rscript scripts/freeze_evo.R               # no detector; seals the root
Rscript scripts/check_evo_datum.R          # beyond the protocol; fetches two 2024 scans
# added after the review; reads the sealed root and checks its id
Rscript scripts/analyze_evo_stage1.R \
  ROOT_ID=1495dd6c2c3d9bee5b02910440b21dc108ff7071bf88d00bbeb9190187bc724a
```

The download took about an hour at about 2 MB/s, almost all of it the
terrestrial scans; the freeze takes under a minute on one thread and the
datum check and the analysis a few minutes each. The freeze records no time
and no path, so a second freeze of the same files with the same code and
package versions gives the same root id; one was made into a scratch root
and did. The root was built with the R files and the reference-sources file
of commit `8a3a604`, which reproduce every hash its `freeze.json` records.
A freeze of the same files with the code and sources file as changed after
the review was also made into a scratch root: its 481 clouds and tables are
byte-identical to the root's, and only `freeze.json` differs, in the code,
source and protocol hashes it records, so it gets another root id.
