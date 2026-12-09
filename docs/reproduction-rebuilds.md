# Rebuild record

This record keeps the history of the benchmark's reproduction archive: each
staging, each rebuild of a staged archive and what the rebuilds found. The
[archive guide](reproduction-archive.md), which every staged archive carries as
its README, describes what an archive holds, how to rebuild it, the tolerances
of the comparison, the layout and what is left out.

## Archive of 5 October 2026

The archive was staged on 5 October 2026 from commit `da13583` (36,250
files, 5.5 GB). It was rebuilt in the clean container on CPU with 8 cores on
5 October (55 minutes; 1,207 of 1,221 files byte-identical, 2 equal within
1e-8, 2 within the length and overlap allowances, 7 figure images and 3
native QL2 cross-check rows intermediate, none differing) and again on
6 October with the report kept: 55 minutes, exit status 0, 1,204 files
byte-identical, 2 equal within 1e-8, 2 within the allowances (SJER: height
RMSE 1.2 mm, summed crown IoU 0.0026), 13 intermediate (the 7 figure images,
the native QL2 cross-check's per-plot and pooled rows, two re-detected
treetop caches and the treetop export they feed, all lasR tie-break or
millimetre height differences), and none differing, missing or extra. The
steps of that rebuild took about an hour on 8 cores. The 6 October
`reproduction_report.csv` and console log are kept beside the archive under
`work/zenodo/reproduction_2026-10-06/`; the rebuild of the archive staged for
deposit keeps its own (last section).

## Steps added after it

The archive of 5 October does not hold the outputs of the steps added to the
rebuild script later. The archives staged on 18 November and 2 December 2026
(last two sections) hold them, and their clean-container rebuilds ran them;
before them, only the two tests below, on staged copies on the development
machine, had:

- from October: the chance-agreement null with its seed and minimum-shift
  checks, the leave-out and chance-corrected rank correlations, the baseline
  smoothing sensitivity, the instance audit, the density-routed pipeline and
  the redrawn figures;
- from the revision of 17 November 2026: the density of the scored plot cores
  and the routing banded by it (the whole-clip banding kept as a sensitivity),
  the unsmoothed baseline at the QL2 rung (`paper_runs_nosmooth_ql2/`) and the
  chance null of both unsmoothed runs, the chance null inside censused
  subplots (over the declared and the unsmoothed baseline) and on plot
  subsets, the chance-correction simulation with the clustering of the
  reference stems, the native QL2 cross-check with
  noise-class and withheld points removed, the count of noise-class points in
  the frozen clips, the reference and fire audit, and the figures redrawn on
  core densities;
- from 18 November 2026: the split-crown diagnostic
  (`paper_runs/sensitivity/split_crowns/`), which re-reads the persisted
  native-density detections, and Figure 2 redrawn as the evaluation protocol
  alone.

## Differences from the October run

Three points differ from the October run. The two runs of the baseline without
its smoothing are re-scored from their archived detections and not re-detected,
because lasR's canopy-model maxima change by one tree top in a few cells from
run to run (measured in the [baseline smoothing
sensitivity](../results/baseline-smoothing-sensitivity-results.md) study). The
reference audit runs offline from the perimeter responses archived in
`paper_runs/reference_audit/fire_cache/`. And dated backups of re-run outputs
(names holding `.YYYY-MM-DD`) are left out of the archive.

## Test rebuilds of 17 November 2026

A test of 17 November 2026, which staged a copy of the work directory and
rebuilt it on the development machine (not in the clean container), rebuilt
1,470 files: 1,424 byte-identical, 25 equal within the declared tolerances, 15
intermediate, and 6 that differed. Those six were put right in the work
directory and the code before the next staging. The matcher sensitivity's lead
table had been written before the code added its rows of lead changes. The
QL2 rung's matcher grid and chance null are written in the order of the run's
detector list, which differed from the rebuild script's, so the routing
contracts, which record those files' checksums, differed too. These were
regenerated with the script's own commands; their values are unchanged. The
script for the chance-corrected rank correlations paired detectors by their
position in two files, so with the rebuild's order it paired two detectors
wrongly at the QL2 rung; it now pairs each detector with itself, and the
archived correlations, computed from files in matching order, are unchanged.
The sixth file was the simulation's settings record, which then held its run
time.

A second test, staged from the finished branch on the evening of 17 November
2026 after these repairs and after the simulation's split-crown detectors and
the reference-stem clustering were added, rebuilt 1,483 files: 1,462
byte-identical, 7 equal within the declared tolerances, 14 intermediate, and
none differing, missing or extra. The intermediate files are the figures'
PDFs, two cached CHM-VWF tree-top files, and the native QL2 cross-check's
detection results, whose counts move by a tree or two between runs. The
split-crown diagnostic was added to the rebuild script the next day; run
separately against that staged copy and against the work directory, with one
core and with eight, it wrote byte-identical outputs; the archive staged on
18 November 2026 is the first to hold them.

With the steps added on 17 November 2026, the test rebuild took about three
hours on 8 cores, about 50 minutes of them for the chance null inside censused
subplots and 50 for the chance-correction simulation.

## Archive staged on 18 November 2026

An archive for deposit was staged on 18 November 2026 from commit `2ad0bbc`
(37,715 files and ten relative links from the run folders to the frozen
roots they share, 5.6 GB). It was rebuilt the same day in the clean container
(the image built that day from `reproduce/Dockerfile`), on CPU with 8 cores
and with the container's network switched off, from a source export of that
commit: 79 steps, exit status 0 after 3 hours 48 minutes, the first two of
them shared with a second rebuild on the same machine. Of the 1,503 files
compared, 1,475 were byte-identical, 5 equal within 1e-8, 1 within the length
allowance (SJER's fusion table: height RMSE 0.7 mm), 22 intermediate, and none
differing, missing or extra. The intermediate files are the PDF and PNG of
the nine figures, the native QL2 cross-check's detection results at SOAP and
TEAK with their pooled table (counts moving by one or two detections), and
one re-detected tree-top cache at WREF (one height 1 mm apart).

A trial staging from the branch's preceding commit (`2c05f6e`), rebuilt the
same way earlier that day, compared the same 1,503 files with none differing
(1,472 byte-identical, 5 equal, 2 within the length allowance, 24
intermediate). The archive was staged again because the review of the
revision then added the admitted-support rows to the reference-stem
clustering tables, corrected the labels of one split-crown table and left a
superseded figure folder out of the archive.

`scripts/package_deposit.sh` packed the archive with a source snapshot of
`2ad0bbc`, the rebuild's `reproduction_report.csv`, its console log and a
checksum list. The package was kept under
`work/zenodo/deposit-2026-11-18/deposit/` and was not deposited: the archive
was staged again for deposit in December 2026 (next section).

## Archive staged for deposit

The archive for deposit was staged on 2 December 2026, after the
pulse-thinning check and the repeat runs of ForestFormer3D and TreeisoNet were
merged; it does not hold their outputs (the archive guide lists what it
leaves out). It holds the same 37,715 file paths and ten links as the archive
staged on 18 November, and 55 of the files differ:

- `CODE_COMMIT` and the README;
- six contracts that record checksums of the scoring code: the three
  `master_contract.json` of the master tables, `core_density_contract.json`
  and the two `routing_contract.json`. The pulse-thinning check added
  whole-pulse thinning to `scripts/model_bench_lib.R`, whose MD5 the first
  four record, and the routing contracts record the SHA-256 of the master
  tables' contract, so the six were written again with their scripts' own
  commands; every table those commands wrote again was byte-identical;
- 45 cached NEON woody-vegetation tables, in nine job folders, in which the
  new staging step replaced 63 distinct addresses of field staff, in 451,897
  values, by pseudonyms, and the reference audit's cached CAL FIRE perimeter
  response, from which it removed a contact address, with the cache manifest
  that gives the response's size and SHA-256. The archive guide lists these
  edits, and says what it keeps: the ORCID iDs by which NEON names its staff
  from 2019 on, and a few staff initials in remarks.

Its `CODE_COMMIT` is `645f781`. It was rebuilt the same day in the clean
container (the image built on 18 November 2026 from `reproduce/Dockerfile`),
on CPU with 8 cores and with the container's network switched off, from a
source export of that commit: 79 steps, exit status 0 after 2 hours 58
minutes. The console log gives its times in UTC, four hours behind local
time, so its dates read 1 December. Of the 1,503 files compared, 1,474 were
byte-identical, 5 equal within 1e-8, 1 within the length and overlap
allowances (SJER's fusion table: height RMSE 1.2 mm, summed crown IoU
0.0026), 23 intermediate, and none differing, missing or extra. The
intermediate files are the PDF and PNG of the nine figures, the native QL2
cross-check's detection results at SOAP and TEAK with their pooled table
(counts moving by one or two detections), one re-detected tree-top cache at
ABBY, in which one apex moved by a 0.5 m cell to an equal canopy maximum, and
the tree-top export it feeds.

`scripts/package_deposit.sh` packed the archive with a source snapshot of
`645f781`, the rebuild's `reproduction_report.csv`, its console log and a
checksum list. The package was deposited at Zenodo on 8 December 2026
([doi:10.5281/zenodo.24963430](https://doi.org/10.5281/zenodo.24963430)); a
copy is kept under `work/zenodo/deposit-2026-12-02-645f781/deposit/`. On 9
December 2026 the source snapshot in the record was replaced by one that
leaves out the manuscript of the paper and the files that only serve it, with
a note that lists them, and the checksum list by one that names the new
snapshot; the DOI did not change. The two replacements are kept under
`work/zenodo/deposit-2026-12-02-645f781/deposit-without-paper/`. The record's
six files have the MD5 checksums of those two files and of the other four of
the first copy: the archive, its README, the rebuild report and the console
log are as deposited. A change to any archived output now needs a new
staging, a new rebuild and a new version of the Zenodo record.

The public repository was started anew on 9 December 2026, without its
earlier history. The commits this record names, the archive's `CODE_COMMIT`
among them, are therefore not in it: the code of `645f781` is the source
snapshot deposited with the archive. The README deposited with the archive
tells the reader to clone the repository at that commit; the [archive
guide](reproduction-archive.md) now tells the reader to unpack the source
snapshot instead.

Four stagings of 1 December were set aside:

- from commit `f1a7c2b`, before its rebuild finished, because the review of
  the staging step then corrected the archive's README;
- from `3131b9d`, because this section was written after it, and the
  deposited source snapshot should describe the archive it is deposited with.
  Its archive differs from the deposited one only in `CODE_COMMIT` and the
  README. Its rebuild, in the same container, ran to the end: 79 steps, exit
  status 0 after 3 hours 12 minutes; of the 1,503 files compared, 1,475 were
  byte-identical, 5 equal within 1e-8, 1 within the length allowance (SJER's
  coverage-gap table: height RMSE 0.7 mm) and 22 intermediate, and none
  differed, was missing or was extra;
- from `62c8e41` and from `0f31051`, before their rebuilds finished, because
  the reviews of the branch then found that from 2019 on NEON identifies its
  staff by ORCID iD. The archive's README now says that the archive keeps
  these iDs and the staff initials in some remarks, names the support bundles
  among the records that keep absolute paths, and says that the cached
  fire-perimeter responses stay under their publishers' terms.

The final staging's redaction step was also made stricter than in those
stagings: its checks read attributes, calls and raw text in the tables too,
and it replaces the tables only when all pass. Run on copies of the tables
and fire cache of the archive staged on 18 November, it writes every file as
the earlier stagings did.
