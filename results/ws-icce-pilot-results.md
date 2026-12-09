# WS–ICCE crown splitting: feasibility record

Checked on 7 December 2026. WS–ICCE is its authors' name for watershed
segmentation (WS) followed by improved connection centre evolution (ICCE)
clustering (Li et al., 2023). This record asks whether the published
implementation can be compared with its own watershed stage on this benchmark's
frozen NEON clips (defined in the pilot section below), and documents why that
comparison was not run here. No upstream code was sourced or run; the upstream
example LAS file was read as data. Nothing here measures WS–ICCE's accuracy.

## Findings

- **The upstream code is pinned and was read, not run:** commit `d664a2c` of
  [liyi-rs/ITS_WS_ICCE](https://github.com/liyi-rs/ITS_WS_ICCE), 17 files,
  archive SHA-256 `d8ef3352…1ef7e`
  ([ws-icce-upstream.json](../docs/ws-icce-upstream.json)).
- **It cannot run here.** The splitting stage is MATLAB, which this machine
  lacks; its LAS writer calls `range`, a Statistics and Machine Learning Toolbox
  function, so base MATLAB alone would stop before any splitting. The repository
  states no licence, and its R and Python stages need package versions this
  benchmark does not use.
- **The paper's sentence on marker-controlled watershed does not match its
  table.** It puts WS–ICCE's F1 (the harmonic mean of recall and precision; the
  paper's F-score) on 14 NEWFOR plots 0.02 below the marker-controlled
  watershed, but its Table 8 gives 0.48 against 0.28; the 0.02 gap is to
  point-cloud region growing, and its matching-rate gap of 0.16 fits no row.
- **Against the paper's watershed (WS) row, WS–ICCE matches more trees at about
  the same F1** on both of the paper's data sets.
- **Two hazards from reading the code:** the watershed and split tables can
  count trees differently (limit 5), and the sparse density levels would hang on
  a mean-shift bandwidth of 0 (limit 6).

## The method

A canopy height model (CHM) is a raster of the highest vegetation height per
cell; a pit-free CHM closes the pits that laser pulses leave by merging surfaces
built above several height thresholds (Khosravipour et al., 2014). Watershed
segmentation floods the inverted CHM so that each crown becomes a basin, from
the surface alone (marker-free) or from detected tree tops (marker-controlled).
Its crowns tend to merge neighbours (paper, Figure 4).

WS–ICCE splits each watershed segment using its points in three dimensions. Mean
shift first reduces the points to a few cluster centres: a window of fixed
radius, the bandwidth, moves to the mean of the points inside it until it stops,
and points whose windows end together form one cluster. Connection centre
evolution (CCE; Geng and Tang, 2020) then builds a similarity matrix from a
Gaussian kernel of the size-weighted distances between centres and raises it to
successive powers; at each power a centre more strongly connected to itself than
to any other becomes a connection centre, the others join the one they are most
connected to, and higher powers leave fewer centres. A partition is accepted if
every part looks like one tree: its x and y widths differ by less than their
mean, and its highest point lies in the central three-quarters of its extent
along both axes. The paper keeps the passing partition with the most clusters,
the code the first passing one in order of power. A tree's position and height
are those of its highest point.

## What the paper reports

The paper (Li et al., 2023; CC BY 4.0) was read in full in its PubMed Central
copy (PMC10338759).

**Data.** Five drone LiDAR plots in Saihanba, China (birch, mixed, larch,
spruce, Mongolian pine; 30 × 30 or 50 × 50 m; 298 to 3,976 points/m², Table 2),
referenced by stems seen in terrestrial laser scans and corrected in the field;
and 14 airborne plots of the public NEWFOR benchmark in the Alps (Eysn et al.,
2015; 11 to 121 points/m², Table 3), referenced by its tree inventory. CHM
resolution was 0.2 m for the airborne data and 0.05 or 0.1 m for the drone data.

**Metrics.** A true positive (TP) is a detection matched to a reference tree, a
false positive (FP) an unmatched detection, a false negative (FN) an unmatched
reference tree. The matching rate TP / (TP + FN) is recall, the extraction rate
(TP + FP) / (TP + FN) detections per reference tree, the commission rate FP /
(TP + FP) one minus precision; F1 is the harmonic mean of recall and precision.
Matching follows Eysn et al. (2015), which the paper cites but does not restate.
Section 3.3 says:

> Although the F‐score by our algorithm is 0.02 lower than that by MCWS, our
> matching rate is 0.16 higher.

MCWS is the Digital Forestry Toolbox's marker-controlled watershed, WS lidR's
watershed, and PCS the point-cloud region growing of Li et al. (2012), which
this benchmark runs as its Li 2012 arm. Tables 8 (NEWFOR) and 6 (Saihanba
averages) give:

| Data | Method | Matching rate | Extraction rate | F1 | Commission rate |
| --- | --- | ---: | ---: | ---: | ---: |
| NEWFOR (Table 8) | WS | 0.52 | 1.28 | 0.47 | 0.47 |
| | MCWS | 0.21 | 0.35 | 0.28 | 0.23 |
| | PCS | 0.38 | 0.50 | 0.50 | 0.19 |
| | WS–ICCE | 0.56 | 1.41 | 0.48 | 0.50 |
| Saihanba (Table 6) | WS | 0.74 | 1.11 | 0.70 | 0.28 |
| | MCWS | 0.34 | 0.48 | 0.46 | 0.16 |
| | PCS | 0.57 | 0.58 | 0.71 | 0.02 |
| | WS–ICCE | 0.78 | 1.21 | 0.70 | 0.33 |

On NEWFOR WS–ICCE's F1 is 0.20 above MCWS and 0.02 below PCS, and its matching
rate 0.35, 0.18 and 0.04 above MCWS, PCS and WS: the table supports neither
figure of the sentence. Crossref records no correction. Against the WS row, on
both data sets WS–ICCE's matching rate is 0.04 higher, its extraction rate 0.10
to 0.13 higher, its commission rate 0.03 to 0.05 higher and its F1 equal or 0.01
higher. The paper does not say whether its WS row is its pipeline's own first
stage; Table 10 gives WS a neighbourhood (`ext`) of 2 pixels, where the
published first stage uses 1.

**Aggregation.** Table 6's WS–ICCE row is the mean of the five per-plot rows of
Table 5 (F1 0.68, 0.67, 0.66, 0.74 and 0.75 average 0.70). Table 8 has no
per-plot values and no stated aggregation, and its rows do not all follow from
the paper's own Equations 15 and 17 applied to their matching and extraction
rates: the commission rate fails Equation 15 in every row, and F1 fails Equation
17 in three rows, point-cloud region growing being within rounding. For WS–ICCE,
precision is 0.56 / 1.41 = 0.397, so Equation 15 gives a commission rate of 1 −
0.397 = 0.603 against 0.50 printed, and Equation 17 gives F1 = 2 × 0.56 × 0.397
/ (0.56 + 0.397) = 0.465 against 0.48 printed. Equation 17 reduces to F1 = 2 ×
matching rate / (1 + extraction rate), which gives 0.46 for WS (0.47 printed),
0.31 for MCWS (0.28) and 0.51 for PCS (0.50, within the rounding of its inputs).

**Settings, cost, code.** Table 10's settings are compared with the code below;
Figure 11 shows the metrics barely changing with σ². A 2,500 m² drone plot at
over 1,500 points/m² ran in under 6 minutes (Table 11; 8 to 358 s per plot on an
Intel i7-8700); no runtime is given for the airborne plots. The data
availability statement says the code "can be downloaded freely" from the
repository.

## The published pipeline

Commit `d664a2ca15649aa1e628ea42da8b2c89b44253cf` is the last on the default
branch (pushed 14 September 2022; four commits, no tags or releases). Of
GitHub's 251,226 bytes of MATLAB, 229,644 are the LAS reader and writer of
Matthew Parkan's Digital Forestry Toolbox: `LASread.m` is byte-identical to the
toolbox's revision of 25 February 2020 (commit `4713c83`, git blob `0ea3c09`),
and `LASwrite.m` is that revision with one added `fwrite` (line 2388) and edited
comments. `its_ws_icce_batch.txt` copies `its_ws_icce_batch.m` byte for byte,
`Readme.txt` repeats `README.md` without its first two lines, and `R/.Rhistory`
is empty. Line numbers refer to the pinned files.

| Stage | File (language) | Input | What it does | Output |
| --- | --- | --- | --- | --- |
| 1. Watershed | `R/individual_tree_seg_ws_li2012_batch.R` (R, lidR) | Every file in one folder, read as `<name>.las`: not normalized, class 1 vegetation and class 2 ground (README) | Terrain by triangulation (TIN) at 0.2 m (line 22); TIN height normalization (27); pit-free CHM at 0.2 m (32); tree tops with a 4 m window (37), unused; marker-free `watershed(chm)` with lidR's defaults (39); unlabelled points dropped (41); ground labels set to 0 (45) | `<name>_seg_ws.las`, normalized, with `treeID` (48–49); also `_dtm.tif`, `_chm.tif`, `_normalized.las`, all in the same placeholder folder |
| 2. Bandwidth | `Python/getbandwidth.py` (numpy, scikit-learn, laspy 1.x) | Every `*.las` in one folder (14) | z divided by 6 (21–23); `den0` = point count over the x–y bounding-box area, rounded (29); `estimate_bandwidth(P, quantile = den0 / n)` (30) | `bandwidth.txt`: file name, tab, bandwidth (13, 16–32) |
| 3a. Watershed table | `its_ws_icce_batch.m` (MATLAB) with `get_treelabel_new.m`, `get_tree_metric_color.m`, `randcolor.m`, `LASread.m`, `LASwrite.m` | Stage 1 files, names ending `_seg_ws.las` (23); bandwidth by file name (11, 24–25) | Labels renumbered 0, 1, 2, … (29); tree count from the original labels (30); per label the highest point and the mean of the x and y extents as `Crown` (33) | `<name>_ws.csv` (`FID`, `Position_X`, `Position_Y`, `Crown`, `Height`; 34–35), then `<name>_ws.las` (37–41) |
| 3b. Splitting | the same, with `cce_seg.m`, `MeanShiftCluster.m`, `CCE.m` | Same points, z divided by 6 (46) | Tree count from the renumbered labels (43); per label flat-kernel mean shift (`cce_seg.m` 6), cluster sizes as weights (13, 17), CCE with `sigSq2 = 10` (batch 47), normalization and up to 100 powers (`cce_seg.m` 22); first passing partition replaces the label (39–83) | `<name>_ws_icce.csv` and `.las` (50–60) |

| Setting | Code | Paper |
| --- | --- | --- |
| CHM and terrain resolution | 0.2 m (R lines 22, 32) | 0.2 m (ALS); README: set it "according to the densities" |
| Pit-free CHM | lidR defaults: layers 0, 2, 5, 10, 15 m; maximum edge 0 and 1 m; no subcircle (`pitfree()` in lidR 3.2.2's CRAN source and in lidR 4.3.2) | Layers 0, 2, 5, 10 and 15 m |
| Watershed `th_tree`, `tol`, `ext` | lidR defaults 2 m, 1 m, 1 pixel (R line 39; `watershed(chm, th_tree = 2, tol = 1, ext = 1)` in lidR 3.2.2 and 4.3.2) | Tolerance 1 m, `ext` 2 pixels (Table 10) |
| Vertical factor | z divided by 6 before squaring: weight 1/36 on Δz² (Python 21, batch 46; `cce_seg.m` 39 multiplies z back by 6) | Vr = 1/6 multiplying Δz² (Equation 1) |
| Size weights | n_i n_j on the whole squared distance (`CCE.m` 55) | n_i × n_j in Equation 1, reach unclear as printed |
| Kernel | `sigSq2 = 10`, "the square of variance" (`CCE.m` 9), used as σ² in exp(−d²/σ²) (`CCE.m` 60–63): σ ≈ 3.2 | σ = 30 (Table 10); 10 against 30 if that value is really σ², as Figure 11's axis suggests |
| Normalized cut (Equation 9) | Computed (`CCE.m` 125), used only to stop when it reaches 0 (134) | Chooses among powers that give the same clusters with slightly different results |
| CCE stopping | Up to 100 powers; powers with over 50 centres skipped; stop after ten one-cluster powers (`CCE.m` 101–103, 138–143) | Not given |
| Shape tests | Margins of 1/8 of each extent (`cce_seg.m` 49–61) | 1/8, chosen in Table 9 |
| Plantation merge | Commented out (batch 61–96) | Applied "for plantations" |

The paper does not say which form of σ or Vr produced its results.

**The intermediate watershed result.** Stage 1 writes every kept point's
watershed label (`<name>_seg_ws.las`). Stage 3 writes `<name>_ws.csv` before any
splitting, with the same function and columns as the final `<name>_ws_icce.csv`:
each label's highest point, as the benchmark reads apexes of instance clouds.
The two differ only by the splitting step when the labels meet the precondition
of limit 5. Their `Crown` column, the mean of the axis-aligned x and y extents,
matches neither NEON crown-diameter definition.

**Further points to watch** (static reading):

- No random seed is set: `MeanShiftCluster.m` picks random start points (line
  47) and `randcolor.m` a colour per tree (line 3) from one generator, which
  MATLAB starts in a fixed state (Mersenne Twister, seed 0, unless settings
  change it; MathWorks `rng` page), so results depend on earlier files.
- All paths are placeholders (`"~"`) joined with backslashes (R lines 6–12 and
  19, Python 10 and 13, batch 9–14). All stage-1 outputs go to one folder, so
  the later stages, which read every `*.las` there, would also pick up
  `<name>_normalized.las`. The MATLAB stage opens files by bare name (line 22),
  so the input folder must be the current folder or on the MATLAB path (line 10
  adds a placeholder folder).

## Reuse terms

Facts, each checked on 7 December 2026:

- **GitHub** reports no licence: the repository API returns `"license": null`
  and `/repos/liyi-rs/ITS_WS_ICCE/license` returns 404 Not Found.
- **Files.** No file at any depth is named `LICENSE`, `LICENCE`, `COPYING`,
  `COPYRIGHT` or `NOTICE`. The READMEs state no terms; they thank lidR, Matthew
  Parkan for "the corresponding MATLAB functions", NEWFOR for the test data and
  Xiurui Geng for the CCE code.
- **Headers.** `LASread.m` (line 46) and `LASwrite.m` (line 63): "Licence: GNU
  General Public Licence (GPL), see <https://www.gnu.org/licenses/gpl.html> for
  details", no version named. `CCE.m` credits Hairong Tang and Xiurui Geng
  (2018) and Yi Li (2022, revised), `MeanShiftCluster.m` Bryan Feldman (2006),
  and the batch file gives a code name, the author's contact details,
  affiliation and date; none of these, nor any other file, states a licence.
- **Paper.** CC BY 4.0 for the article (Crossref); no licence for the code.
- **Example file.** `test_data/03_ALS_csf.las` matches plot 03 of the NEWFOR
  data, which this repository uses under the Etalab Open Licence 2.0 (limit 8);
  the authors obtained their copy earlier, under terms not recorded here.

GitHub's documentation on licensing a repository says that without a licence
"the default copyright laws apply, meaning that you retain all rights to your
source code and no one may reproduce, distribute, or create derivative works
from your work", and that "other users of GitHub.com have the right to view and
fork your repository".

This is not legal advice. This project's cautious practice treats reading,
describing, citing and linking the code and recording hashes as needing no
further permission, and anything that copies or changes the files as needing a
licence or the authors' written permission: running edited copies, even
privately, committing the files or edited copies here, adding them to the
archive or a shared image, or an adapter or port reproducing their code. The
published drivers (the R script, the Python script and the batch file) cannot
run without edits, because their paths are placeholders; the MATLAB functions
take their inputs as arguments, and a new driver that calls them unmodified is
also treated here as needing a licence or permission. No contact with the
authors was made. The two GPL-headed files are treated as available under the
GPL from the Digital Forestry Toolbox; their headers are not read as covering
the other files. An implementation from the paper's equations alone would copy
no code, but would not be the published implementation either (limit 7).

## What running it needs: limits and remedies

Four functions decide where stage 3 can run. Every other function it calls is
base MATLAB: MathWorks pages were read for `importdata`, `inputParser`, `histc`,
`uigetfile` and `randi`, and the core language, mathematics and file functions
were not looked up one by one. The Octave column is Octave's own list of missing
MATLAB functions (`scripts/help/__unimplemented__.m`, 11.3.1, stable branch,
commit `50d7066`) and the index of its `datatypes` package (1.6.3, GPL, Octave
11.1 or later).

| Function | Called in | MATLAB (MathWorks page) | GNU Octave 11.3.1 |
| --- | --- | --- | --- |
| `range` | `LASwrite.m` 2116, on the main path of both calls (batch 41, 60) | Statistics and Machine Learning Toolbox (`/help/stats/range.html`) | Core |
| `table` | batch 34, 53 | Base, since R2013b | `datatypes` package |
| `writetable` | batch 35, 54 | Base, since R2013b | Unimplemented; not in `datatypes` |
| `string`, joined with `+` | `cce_seg.m` 84, whenever any partition passes the shape tests | Base, since R2016b | `datatypes` package |

1. **MATLAB, with one toolbox function.** `which matlab` finds nothing, and no
   installation exists under `/usr/local` or `/opt`. Without the toolbox, base
   MATLAB would stop at batch line 41, after `_ws.csv` is written and before
   `_ws.las` and any splitting. *Remedy:* MATLAB R2016b or later (README:
   R2018b) with the Statistics and Machine Learning Toolbox, or the Digital
   Forestry Toolbox's later GPL `LASwrite.m`: its commit `9c08910` (10 October
   2020) changes only the `range` line, to `max(...) - min(...)`, and the header
   date. The swap changes the file set and drops the upstream's added line 2388
   (effect not checked), and leaves the unlicensed files as they are. Run each
   clip in a fresh session; record the release and the `rng` setting.
2. **GNU Octave, untested and doubtful.** Octave is not installed. Core Octave
   has `range` but lacks the other three functions, and `datatypes` documents
   `table` and `string` classes but no `writetable`. The LAS files' headers
   claim testing on Octave 5.2.0 (`LASread.m` line 36, `LASwrite.m` line 53).
   Octave's random-number initialization was not checked. *Remedy:* Octave 11.1
   or later with `datatypes` and a replacement for `writetable`, which is an
   edit (limit 3); then compare with MATLAB on the example file.
3. **No licence** (see Reuse terms). *Remedy:* a licence, or the authors'
   written permission covering edited copies, publishing scores and, if wanted,
   an adapter here. Until then the upstream files stay outside this repository,
   its archive and any shared image; the inventory script fetches them from
   GitHub and checks them by hash.
4. **Package versions.** Stage 1 calls `lasnormalize`, `tree_detection` and
   `lastrees` (lines 27, 37, 39), which lidR 4.3.2, pinned here, does not export
   (`getNamespaceExports`) and lidR 3.2.2 keeps as deprecated functions. Its
   `writeRaster(..., format = "GTiff")` (lines 25, 35) is raster's interface;
   lidR 3.2.2 lists raster under `Depends`, and lidR 4 no longer attaches it
   (item 1 of the 4.0.0 backward incompatibilities in lidR's `NEWS.md`);
   EBImage, for the watershed, is installed. Stage 2 calls `laspy.file.File`
   (line 18), which laspy 2.0 removed ("laspy 2.0 does not have the *laspy.File*
   class anymore", migration guide); scikit-learn and laspy are not installed
   (checked by `import`). *Remedy:* an R library with lidR 3.2.2 and raster,
   named with `R_LIBS` (the README suggests R 4.1.0 if lidR fails to install),
   and a Python environment with scikit-learn and laspy below 2.0; or a
   benchmark-owned stage 1 against lidR 4 (`normalize_height`,
   `rasterize_canopy(pitfree())`, `segment_trees(watershed())`) writing the same
   `_seg_ws.las` contract, whose standing under the reuse terms is not assessed
   here.
5. **Input preparation.** The frozen clips are LAZ, which `LASread.m` does not
   read (no LAZ code found) and the R stage's `.las` naming (lines 17, 19) does
   not expect. One native clip per site was checked: all hold classes 1, 2 and 5
   (unclassified, ground, high vegetation) and three also class 7 (low noise),
   while the README expects 1 and 2 and the code filters none. The CHM is fixed
   at 0.2 m. Stage 1 drops points and carries no point index (`LASread.m` keeps
   extra-byte fields under lower-case names, line 2056, so lidR's `treeID`
   arrives as `pc.record.treeid`). The two tables count trees differently:
   `_ws.csv` loops from 1 to the largest original label (batch line 30) over
   renumbered labels, `_ws_icce.csv` uses the renumbered count (line 43); they
   agree only if the original labels run exactly from 0 to K. lidR does not
   renumber watershed labels (lidR 3.2.2 `segment_trees` with `uniqueness =
   "incremental"`), and a 0.2 m cell (0.04 m²) holds about one point at the
   densest native clips (native all-return medians of 16.6 to 22.4 points/m² by
   site and plot type, up to about 26; frozen-clip study) and far fewer on the
   thinned levels, so a small basin can hold no point and gaps are to be
   expected. If no ground point carries a label, the first tree becomes label 0
   and is dropped as ground. MATLAB's handling of an empty label was not
   checked. *Remedy:* a preparation step fixed before any score is read, writing
   copies and never touching the sealed root (pilot section): decompress to LAS;
   map classes 1 and 5 to 1, keep 2, drop 7 and withheld points; add a
   point-index attribute and confirm that `LASwrite.m` writes it back (not
   checked), or map rows back by x, y and GPS time; set the resolution in R
   lines 22 and 32 by the benchmark's density rule (pilot section; an edit,
   limit 3); give each stage's outputs their own folder; renumber the stage-1
   labels to 1..K with ground 0, stop unless a ground point carries 0, and check
   that `_ws.csv` has K rows.
6. **The sparse density levels would hang** (static reading, untested).
   scikit-learn's `estimate_bandwidth` (read at release 1.1.2 and on its main
   branch) uses `int(n × quantile)` neighbours, at least one, among which each
   point is its own nearest at distance 0. With `quantile = den0 / n` that is
   `den0`, or one fewer when the product falls just below `den0`, and one
   neighbour gives a bandwidth of 0. `MeanShiftCluster.m` then has a stopping
   threshold of 0 (line 38) that `norm(...) < 0` never meets (line 78), so its
   loop (lines 53–105) never ends. Python rounds halves to even, so a density of
   the points stage 1 kept, over their bounding box, below 1.5 points/m² gives a
   `den0` of 0 or 1 and a bandwidth of 0; a `den0` of 2 does so for 26,377 of
   the point counts from 1,000 to 200,000 (13%). `den0` was not computed for the
   frozen clips. *Remedy:* stop before stage 3 on a zero bandwidth and report a
   failed cell, or declare a bandwidth floor as a change to the method.
7. **Code and paper settings differ:** σ, the watershed `ext` and Vr (settings
   table). *Remedy:* declare before scoring a primary run with the code's values
   (`sigSq2 = 10`, z divided by 6, `ext = 1`) and one sensitivity run with Table
   10's values as printed, `ext = 2` and σ = 30 (`sigSq2 = 900`). These edits
   fall under limit 3 like any other. The vertical scaling stays as coded,
   because dividing z by 6 is what the published code does.
8. **The paper's NEWFOR numbers cannot be checked directly.** Table 8 cannot be
   recomputed (see Aggregation), and the example file has no expected output;
   its bounding box equals that of `03_ALS.laz` in the NEWFOR release this
   repository pins, with 157,665 points against 163,166 and other class counts.
   The NEWFOR criterion of Eysn et al. (2015) is not implemented here; this
   repository's [NEWFOR validation](newfor-multichm-results.md) uses its own
   greedy 4 m matcher. *Remedy:* run the published code on the 14 NEWFOR plots
   of the pinned release, score it with the benchmark's matcher and with an
   implementation of the Eysn criterion declared beforehand, and compare the
   matching and extraction rates, from which the paper defines the other
   metrics, with Table 8, treating the printed values that do not follow from
   them as unexplained.
9. **No crown reference at NEON.** NEON supplies field crown diameters, not
   delineated crowns, so splits and merges cannot be adjudicated. This limits
   what a pilot could score, not whether it could run.

## The pilot this record proposes

This benchmark's frozen NEON clips are point clouds around each NEON plot, cut
once and stored with SHA-256 hashes in a sealed root that every detector arm
reads and none writes ([frozen-clip study](frozen-clips-results.md)). The 2021
root holds native density and thinned levels (rungs) of 8, 4, 2 and 1 points/m²
of all returns; the 3.2 points/m² level, the QL2 rung, is frozen in a separate
sealed root with the same population and native clips ([master
tables](master-tables-results.md#the-ql2-rung)). The pilot would:

- run on the native and thinned clips of the adopted population (106 plots at
  five sites; live mapped stems of at least 10 cm diameter, in plots holding at
  least six), read only, after the preparation of limit 5;
- set the CHM resolution from measured first-return density as CHM-VWF, the
  benchmark's baseline detector (CHM local maxima within a window that grows
  with tree height), does: 0.25 m at 8 pulses/m² or more, else 0.5 m;
- keep a source-row map, the frozen-clip row of every output point;
- score `<name>_ws.csv` and `<name>_ws_icce.csv` from one run under identical
  reference and edge rules: greedy one-to-one matching within 4 m with the
  benchmark's height gate inside the nominal plot core (the plot's nominal 40 ×
  40 m tower or 20 × 20 m distributed square), and the censused scorer inside
  the censused subplots, where NEON's census mapped every eligible stem
  ([censused-subplot study](census-support-results.md));
- report stem recall, precision and F1 pooled by summing counts, the change in
  detection count, each stage's wall time per plot, and F1 corrected for chance
  agreement, because detections beside trees earn matches by chance and
  splitting adds such detections.

## Where this leaves the question

No WS–ICCE score on NEON exists, and this record claims nothing about its
accuracy here.

- **The paper's evidence on the splitting step is small** (its WS row, above),
  and in Table 8 the highest F1 belongs to point-cloud region growing, which
  this benchmark already runs.
- **This repository has scored a similar watershed, for crown width only.** The
  [crown benchmark](crown-segmentation-results.md)'s marker-free arm calls the
  same `watershed()` with the same defaults, but on its own pit-free CHM (layers
  0, 10 and 20 m, maximum edge 0 and 1.5 m, subcircle 0.2 m, 0.5 m cells;
  `crown_metrics_sweep.R` line 386) from the frozen normalized clip, where
  WS–ICCE uses lidR's default pit-free settings at 0.2 m on its own
  normalization. On the historical three-site population that arm had the
  largest equivalent-circle diameter bias of the original five, +2.31 m
  (marker-controlled watershed +1.64 m). Over-grown crowns may include merged
  trees, which a diameter bias does not count and were not measured. No result
  here scores watershed segments as stem detections.
- **Split detections raise recall partly by chance.** The [split-crown
  diagnostic](split-crown-diagnostic-results.md) found the point-cloud
  segmenters splitting crowns at an equivalent rate of about 0.15 to 0.45. In
  the loosely clustered stands of the [chance-correction
  simulation](chance-correction-simulation-results.md), split crowns at a rate
  of 0.5 raise chance-corrected recall but leave chance-corrected F1 at most
  0.011 higher with every tree mapped, lower with fewer. A step that adds
  detections at constant F1, as WS–ICCE does in the paper, needs raw and
  chance-corrected scores read together: a design point, not a prediction.

## Reproduce

The inventory fetches the pinned archive over HTTPS, refuses it unless size,
SHA-256 and header commit match the pin or if an entry is unsafe, unpacks it
with R's own tar reader into an empty `src/` and checks every file against the
pin. It runs nothing it downloads. A cached archive that matches is reused; one
that differs is kept as `.cached.rejected`.

```sh
export CLAUDE_JOB_DIR=$(pwd)/work/ws_icce_pilot
Rscript scripts/inventory_ws_icce_upstream.R   # PIN= and OUT= optional
# -> ws_icce_upstream/: upstream_files.csv, upstream_record.json, archive/, src/
```

Four downloads on 7 December 2026, two by hand and two by the script, gave
identical bytes: 17 files, 4,679,562 bytes, no licence file. Tests:
`tests/testthat/test-ws-icce-inventory.R`.

## References

- Eysn, L., et al. (2015). A benchmark of lidar-based single tree detection
  methods using heterogeneous forest data from the Alpine Space. *Forests* 6,
  1721–1747.
- Geng, X., & Tang, H. (2020). Clustering by connection center evolution.
  *Pattern Recognition* 98, 107063.
- Khosravipour, A., et al. (2014). Generating pit-free canopy height models from
  airborne lidar. *Photogramm. Eng. Remote Sens.* 80, 863–872.
- Li, W., et al. (2012). A new method for segmenting individual trees from the
  lidar point cloud. *Photogramm. Eng. Remote Sens.* 78, 75–84.
- Li, Y., Xie, D., Wang, Y., Jin, S., Zhou, K., Zhang, Z., Li, W., Zhang, W.,
  Mu, X., & Yan, G. (2023). Individual tree segmentation of airborne and UAV
  LiDAR point clouds based on the watershed and optimized connection center
  evolution clustering. *Ecology and Evolution* 13(7), e10297,
  [doi:10.1002/ece3.10297](https://doi.org/10.1002/ece3.10297).
