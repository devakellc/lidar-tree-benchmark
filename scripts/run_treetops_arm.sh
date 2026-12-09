#!/usr/bin/env bash
# TREETOPS trial (post hoc, outside the paper's twelve arms): every run behind
# the TREETOPS results, as declared in docs/treetops-trial-protocol.md with its
# Amendment 1 (the five thinned levels only). get_TREETOPS() on the baseline's
# own unsmoothed lasR canopy model, once per cell in a child process under a
# 60-minute and an 8 GiB address-space limit, then the four configurations of
# scripts/treetops_lib.R, on the sealed 2021 root (job directory treetops,
# rungs 8, 4, 2 and 1) and on the QL2 rung's root (treetops_ql2, rung 3.2),
# each under OUT with the paper's ground truth and plot centroids and its
# sealed root linked. Nothing is written to the roots, to the paper's job
# directories or to the lidaRtRee arm's.
#   bash scripts/run_treetops_arm.sh [WORK=work] [OUT=<WORK>/treetops_runs]
#     [STAGES=detect,null,census,analyze] [JOBS=5] [CORES=8]
#     [RLIB=<library holding TREETOPS>] [REDO=0] [MIN_AVAIL_MB=6144]
#     [LIDARTREE=<WORK>/lidartree_runs] [REPEAT=<dir>] [SITES=SJER,SOAP,TEAK,WREF,ABBY]
# Stages, always run in this order whatever order STAGES= lists them in (a
# stage listed twice runs once):
#   detect   a preflight first, one short R process per job directory, one
#            after the other (tt_preflight in treetops_lib.R): the pinned
#            package and the package source of every stored cell record. Only
#            when both pass does it delete each job directory's sensitivity/ and
#            census_support_scores/ (only those two, only inside OUT/<job>), the
#            nulls and censused scores of earlier detections, then link the
#            inputs and run detect_treetops_sweep.R MODE=prepare per job
#            directory, which writes its list of cells (treetops_cells.tsv).
#            The cells of both job directories, tower plots first, then run as
#            separate R processes (MODE=cell CORES=1, lasR single-threaded),
#            JOBS at a time. A cell with a stored record (cell.rds) is not run
#            again unless REDO=1, so the stage resumes where it stopped; a cell
#            interrupted after its raster or markers were stored reuses them.
#            Before each launch the stage waits while less than MIN_AVAIL_MB of
#            memory is available, and it stops launching cells when more than
#            5% of all the cells reached a limit (time or memory): the trial is
#            then a no-go on cost (exit 3). It ends with MODE=collect per job
#            directory, which writes the site tables. A cell process that ends
#            with an error is reported and the others go on; the stage then
#            exits 1 and a second run retries the cells without a record
#   null     the chance null of the four configurations at 4 m and 2 m
#            (paper_sensitivity.R MODE=null K=200), one job directory at a time;
#            a radius whose summary exists is skipped unless REDO=1
#   census   their scores inside censused subplots (score_census_support.R,
#            the headline declaration); skipped where the scores exist unless
#            REDO=1
#   analyze  analyze_treetops.R: the protocol's checks, then the tables under
#            OUT/analysis; REPEAT= names the OUT of a second detect run (made
#            with OUT=<dir> STAGES=detect) for the repeat comparison
# SITES= other than the five sites runs the detect stage only, on those sites'
# cells: the protocol's repeat may cover two sites (OUT=<dir> SITES=SJER,SOAP
# STAGES=detect); the tables come from the run on every site. A subset is
# refused in an OUT that holds cells of another site; a site named twice
# counts once, and the five sites in any order are the full set.
# RLIB, when given, is exported as R_LIBS for every call. Logs: the stage
# messages on standard output (each finished cell on one line), each cell's
# R output under OUT/<job>/logs/cells/, the other calls under OUT/<job>/logs/.
# Stopping a detached run: kill its process group (kill -TERM -- -<PGID>);
# the child processes share it.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$REPO/work"; OUT=""; STAGES="detect null census analyze"
JOBS=5; CORES=8; RLIB=""; REDO=0; MIN_AVAIL_MB=6144; LIDARTREE=""; REPEAT=""
ALL_SITES="SJER SOAP TEAK WREF ABBY"; SITES="$ALL_SITES"
for a in "$@"; do
  case "$a" in
    WORK=*) WORK="${a#WORK=}" ;; OUT=*) OUT="${a#OUT=}" ;;
    STAGES=*) STAGES="${a#STAGES=}"; STAGES="${STAGES//,/ }" ;;
    JOBS=*) JOBS="${a#JOBS=}" ;; CORES=*) CORES="${a#CORES=}" ;;
    RLIB=*) RLIB="${a#RLIB=}" ;; REDO=*) REDO="${a#REDO=}" ;;
    MIN_AVAIL_MB=*) MIN_AVAIL_MB="${a#MIN_AVAIL_MB=}" ;;
    LIDARTREE=*) LIDARTREE="${a#LIDARTREE=}" ;; REPEAT=*) REPEAT="${a#REPEAT=}" ;;
    SITES=*) SITES="${a#SITES=}"; SITES="${SITES//,/ }" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done
for s in $STAGES; do
  case "$s" in detect|null|census|analyze) ;; *) echo "unknown stage: $s" >&2; exit 2 ;; esac
done
canonical_stages() {
  local c out=""
  for c in detect null census analyze; do
    case " $* " in *" $c "*) out="$out $c" ;; esac
  done
  echo "${out# }"
}
# shellcheck disable=SC2086
STAGES="$(canonical_stages $STAGES)"
case "$JOBS" in ''|*[!0-9]*|0) echo "JOBS must be a positive integer" >&2; exit 2 ;; esac
case "$CORES" in ''|*[!0-9]*|0) echo "CORES must be a positive integer" >&2; exit 2 ;; esac
case "$REDO" in 0|1) ;; *) echo "REDO must be 0 or 1" >&2; exit 2 ;; esac
case "$MIN_AVAIL_MB" in ''|*[!0-9]*) echo "MIN_AVAIL_MB must be a whole number of MB" >&2; exit 2 ;; esac
[ -n "${SITES// /}" ] || { echo "SITES must name at least one site" >&2; exit 2; }
for s in $SITES; do
  case " $ALL_SITES " in *" $s "*) ;; *) echo "unknown site: $s" >&2; exit 2 ;; esac
done
# The sites in the order of ALL_SITES, each once: a duplicate would list its
# cells twice, and the five sites in another order are the full set.
canon=""
for s in $ALL_SITES; do case " $SITES " in *" $s "*) canon="$canon $s" ;; esac; done
SITES="${canon# }"
if [ "$SITES" != "$ALL_SITES" ]; then
  for s in $STAGES; do
    [ "$s" = detect ] || { echo "SITES=${SITES// /,} runs the detect stage only (the tables come from the run on every site); refusing stage $s" >&2; exit 2; }
  done
fi
SITES_ARG="SITES=${SITES// /,}"
WORK="$(cd "$WORK" && pwd -P)" || exit 2
[ -n "$OUT" ] || OUT="$WORK/treetops_runs"
[ -n "$LIDARTREE" ] || LIDARTREE="$WORK/lidartree_runs"
P="$WORK/paper_runs"; ROOT="$WORK/neon/frozen_2021"; ROOT_QL2="$WORK/neon/frozen_2021_ql2"
LABELS="treetops,treetops_hmin5,treetops_d25,treetops_d15"
DECL="$REPO/docs/census-support-declaration-nearest.json"
SUP="$P/reference_support_census_event"
# Refused before anything is created: an OUT inside a job directory of the
# paper (paper_runs and its siblings), of the lidaRtRee arm or a sealed root,
# by name and by physical path.
OUT="$(realpath -m "$OUT")"
refuse_out() { echo "OUT must lie outside the paper's and the lidaRtRee arm's job directories and the sealed roots" >&2; exit 2; }
case "$OUT/" in "$WORK"/paper_runs*/*|"$WORK"/lidartree_runs*/*|"$(realpath -m "$ROOT")"/*|"$(realpath -m "$ROOT_QL2")"/*)
  refuse_out ;; esac
for pj in "$WORK"/paper_runs* "$WORK"/lidartree_runs* "$LIDARTREE"; do
  [ -e "$pj" ] || continue
  case "$OUT/" in "$(realpath -m "$pj")"/*) refuse_out ;; esac
done
if [ -n "$RLIB" ]; then
  RLIB="$(cd "$RLIB" && pwd -P)" || { echo "RLIB is not a directory" >&2; exit 2; }
  export R_LIBS="$RLIB"
fi
ANALYZE_ARGS=("LIDARTREE=$(realpath -m "$LIDARTREE")")
[ -z "$REPEAT" ] || ANALYZE_ARGS+=("REPEAT=$(realpath -m "$REPEAT")")
for need in "$P/neon" "$ROOT/clip_manifest.csv" "$ROOT_QL2/clip_manifest.csv"; do
  [ -e "$need" ] || { echo "missing $need" >&2; exit 2; }
done
# A subset of the sites may not run in an OUT that holds cells of another
# site: its detect stage would delete that run's nulls and censused scores,
# rewrite its cell list and judge the 5% rule against another total.
if [ "$SITES" != "$ALL_SITES" ]; then
  for n in treetops treetops_ql2; do
    for s in $ALL_SITES; do
      case " $SITES " in *" $s "*) continue ;; esac
      held=0
      if [ -f "$OUT/$n/treetops_cells.tsv" ] &&
         awk -F'\t' -v s="$s" 'NR > 1 && $1 == s {f = 1} END {exit !f}' "$OUT/$n/treetops_cells.tsv"; then held=1; fi
      if compgen -G "$OUT/$n/neon/$s/treetops_cells/*/cell.rds" > /dev/null; then held=1; fi
      if [ "$held" -eq 1 ]; then
        echo "OUT holds cells of $s in $n, outside SITES=${SITES// /,}; use another OUT for a subset of the sites" >&2; exit 2
      fi
    done
  done
fi
mkdir -p "$OUT" || exit 2
cd "$REPO" || exit 2

NAMES="treetops treetops_ql2"
root_of() { case "$1" in *_ql2) echo "$ROOT_QL2" ;; *) echo "$ROOT" ;; esac; }
# The levels a job directory scores: the 2021 root's thinned rungs, or the QL2
# root's own rung (native density is never run).
rung_args() { case "$1" in *_ql2) echo "RUNGS=3.2 FROZEN_ROOT=$ROOT_QL2" ;; *) echo "RUNGS=8,4,2,1" ;; esac; }

link_job() {
  local j="$OUT/$1" r; r="$(root_of "$1")"
  mkdir -p "$j/neon" "$j/logs/cells"
  ln -sfn "$r" "$j/neon/$(basename "$r")"
  for s in $SITES; do
    mkdir -p "$j/neon/$s"
    for f in ground_truth_stems.csv plot_centroids.csv; do
      ln -sfn "$(readlink -f "$P/neon/$s/$f")" "$j/neon/$s/$f"
    done
  done
}

# run <job name> <log tag> <script> [args...]: one call in a job directory.
run() {
  local n=$1 tag=$2; shift 2
  local j="$OUT/$n" lf="$OUT/$n/logs/$tag.log"
  if CLAUDE_JOB_DIR="$j" Rscript "$@" > "$lf" 2>&1; then return 0; fi
  echo "FAILED: $n $tag (see $lf)" >&2; return 1
}

check_job_dir() {
  local j="$OUT/$1"
  [ -n "$OUT" ] && [ -n "$1" ] || return 1
  if [ -e "$j" ] && [ "$(realpath -m "$j")" != "$j" ]; then
    echo "$j is not a directory of OUT; refusing it" >&2; return 1
  fi
}
PREFLIGHT_R='a <- commandArgs(TRUE); source(a[1]); tt_preflight(a[2], a[-(1:2)]); cat("preflight passed:", a[2], "\n")'
preflight() {
  local n=$1 msg
  # shellcheck disable=SC2086
  if msg="$(Rscript -e "$PREFLIGHT_R" "$REPO/scripts/treetops_lib.R" "$OUT/$n" $SITES 2>&1)"; then
    return 0
  fi
  printf 'preflight of %s failed; nothing was deleted or linked:\n%s\n' "$OUT/$n" "$msg" >&2
  return 1
}
clear_derived() {
  local n=$1 j="$OUT/$1"
  check_job_dir "$n" || return 1
  rm -rf -- "$j/sensitivity" "$j/census_support_scores"
}

## ---- the detect stage's cells --------------------------------------------------------
avail_mb() { awk '/^MemAvailable:/ {print int($2 / 1024)}' /proc/meminfo; }
wait_for_memory() {
  local said=0
  while [ "$(avail_mb)" -lt "$MIN_AVAIL_MB" ]; do
    if [ "$said" -eq 0 ]; then
      echo "[$(date +%T)] waiting: $(avail_mb) MB available, below MIN_AVAIL_MB=$MIN_AVAIL_MB"; said=1
    fi
    sleep 30
  done
  [ "$said" -eq 0 ] || echo "[$(date +%T)] memory available again: $(avail_mb) MB"
}
cell_dir() { echo "$OUT/$1/neon/$2/treetops_cells/$3__$4"; }
# Cells whose record says they reached a limit, in both job directories.
limit_failures() {
  local n=0 f
  for f in "$OUT"/treetops/neon/*/treetops_cells/*/status.txt "$OUT"/treetops_ql2/neon/*/treetops_cells/*/status.txt; do
    [ -f "$f" ] || continue
    case "$(head -n 1 "$f")" in failed:time|failed:memory) n=$((n + 1)) ;; esac
  done
  echo "$n"
}
# One cell: item "<job>|<site>|<plot>|<rung>".
run_cell() {
  local job site plot rung t0=$SECONDS
  IFS='|' read -r job site plot rung <<< "$1"
  local lf="$OUT/$job/logs/cells/${site}__${plot}__${rung}.log"
  if CLAUDE_JOB_DIR="$OUT/$job" Rscript scripts/detect_treetops_sweep.R MODE=cell SITE="$site" PLOT="$plot" \
       RUNG="$rung" CORES=1 FROZEN_ROOT="$(root_of "$job")" REDO="$REDO" > "$lf" 2>&1; then
    echo "[$(date +%T)] $job $((SECONDS - t0)) s: $(tail -n 1 "$lf")"
  else
    echo "[$(date +%T)] FAILED $job $site $plot $rung after $((SECONDS - t0)) s (see $lf): $(tail -n 1 "$lf")"
    return 1
  fi
}
# Runs the cells JOBS at a time. Sets NO_GO=1 when more than 5% of TOTAL
# cells reached a limit (no further cell is started) and CELL_ERRORS to the
# number of cell processes that ended with an error.
NO_GO=0; CELL_ERRORS=0
detect_cells() {
  local running=0 item n
  for item in "$@"; do
    n="$(limit_failures)"
    if [ $((n * 100)) -gt $((TOTAL * 5)) ]; then
      echo "[$(date +%T)] $n of $TOTAL cells reached a limit (more than 5%): no further cell is started"
      NO_GO=1; break
    fi
    wait_for_memory
    run_cell "$item" &
    running=$((running + 1))
    if [ "$running" -ge "$JOBS" ]; then wait -n || CELL_ERRORS=$((CELL_ERRORS + 1)); running=$((running - 1)); fi
  done
  while [ "$running" -gt 0 ]; do wait -n || CELL_ERRORS=$((CELL_ERRORS + 1)); running=$((running - 1)); done
  n="$(limit_failures)"
  if [ $((n * 100)) -gt $((TOTAL * 5)) ]; then NO_GO=1; fi
}

null_job() {
  local n=$1 t f
  for t in 4 2; do
    f="$OUT/$n/sensitivity/null$( [ "$t" = 4 ] || echo "_tol$t" )_delta.csv"
    if [ "$REDO" -eq 0 ] && [ -s "$f" ]; then echo "null $n at $t m: stored ($f)"; continue; fi
    # shellcheck disable=SC2046
    run "$n" "null_tol$t" scripts/paper_sensitivity.R MODE=null K=200 TOL="$t" ARMS="$LABELS" \
      CORES="$CORES" $(rung_args "$n") || return 1
  done
}
census_job() {
  local n=$1 o="$OUT/$1/census_support_scores/nearest_ladder"
  if [ "$REDO" -eq 0 ] && [ -s "$o/census_support_scores.csv" ]; then echo "census $n: stored"; return 0; fi
  # shellcheck disable=SC2046
  run "$n" census scripts/score_census_support.R DECLARATION="$DECL" ARMS="$LABELS" SUPPORT="$SUP" \
    OUT="$o" $(rung_args "$n")
}

for stage in $STAGES; do
  echo "== $stage ($(date -Is))"
  case "$stage" in
    detect)
      for n in $NAMES; do check_job_dir "$n" || exit 2; done
      for n in $NAMES; do preflight "$n" || exit 2; done
      for n in $NAMES; do clear_derived "$n" || exit 2; done
      for n in $NAMES; do
        link_job "$n"
        # shellcheck disable=SC2046
        run "$n" prepare scripts/detect_treetops_sweep.R MODE=prepare CORES=1 FROZEN_ROOT="$(root_of "$n")" \
          "$SITES_ARG" $(rung_args "$n" | sed 's/ FROZEN_ROOT=[^ ]*//') || exit 1
        tail -n 1 "$OUT/$n/logs/prepare.log"
      done
      # Every cell of both job directories, tower plots first; cells with a
      # stored record are skipped unless REDO=1.
      TOWER=(); OTHER=(); TOTAL=0; STORED=0
      for n in $NAMES; do
        while IFS=$'\t' read -r site plot ptype rung; do
          [ "$site" = site ] && continue
          TOTAL=$((TOTAL + 1))
          if [ "$REDO" -eq 0 ] && [ -f "$(cell_dir "$n" "$site" "$plot" "$rung")/cell.rds" ]; then
            STORED=$((STORED + 1)); continue
          fi
          if [ "$ptype" = tower ]; then TOWER+=("$n|$site|$plot|$rung"); else OTHER+=("$n|$site|$plot|$rung"); fi
        done < "$OUT/$n/treetops_cells.tsv"
      done
      echo "[$(date +%T)] $TOTAL cells: $STORED stored, $(( ${#TOWER[@]} + ${#OTHER[@]} )) to run, $JOBS at a time"
      detect_cells ${TOWER[@]+"${TOWER[@]}"} ${OTHER[@]+"${OTHER[@]}"}
      for n in $NAMES; do
        run "$n" collect scripts/detect_treetops_sweep.R MODE=collect CORES=1 "$SITES_ARG" || exit 1
        cat "$OUT/$n/logs/collect.log"
      done
      echo "[$(date +%T)] cells that reached a limit: $(limit_failures) of $TOTAL; cell processes with an error: $CELL_ERRORS"
      if [ "$NO_GO" -eq 1 ]; then
        echo "NO-GO on cost: more than 5% of the cells reached a limit (Amendment 1)"; exit 3
      fi
      [ "$CELL_ERRORS" -eq 0 ] || { echo "detect: $CELL_ERRORS cell processes failed; run the stage again to retry them" >&2; exit 1; } ;;
    null)
      for n in $NAMES; do null_job "$n" || exit 1; done ;;
    census)
      for n in $NAMES; do census_job "$n" || exit 1; done ;;
    analyze)
      mkdir -p "$OUT/analysis"
      CLAUDE_JOB_DIR="$P" Rscript scripts/analyze_treetops.R RUNS="$OUT" OUT="$OUT/analysis" \
        FROZEN_ROOT="$ROOT" FROZEN_ROOT_QL2="$ROOT_QL2" "${ANALYZE_ARGS[@]}" 2>&1 |
        tee "$OUT/analysis/analyze_treetops.log"
      [ "${PIPESTATUS[0]}" -eq 0 ] || exit 1 ;;
  esac
done
echo "== done ($(date -Is))"
