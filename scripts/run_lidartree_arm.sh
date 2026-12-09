#!/usr/bin/env bash
# lidaRtRee arm (post hoc, outside the paper's twelve arms): every run behind
# the lidaRtRee results, as declared in docs/lidartree-arm-protocol.md.
# lidaRtRee::tree_detection() on the baseline's own lasR canopy model in the
# four configurations of scripts/lidartree_lib.R, on the sealed 2021 root (job
# directory lidartree) and on the QL2 rung's root (lidartree_ql2), each under
# OUT with the paper's ground truth and plot centroids and its sealed root
# linked. Nothing is written to the roots or to the paper's job directories.
#   bash scripts/run_lidartree_arm.sh [WORK=work] [OUT=<WORK>/lidartree_runs]
#     [STAGES=detect,null,census,analyze] [JOBS=5] [CORES=8]
#     [RLIB=<library holding lidaRtRee>] [SEED_SALT=0] [REPEAT=<dir>] [OTHER_SEED=<dir>]
# Stages, always run in this order whatever order STAGES= lists them in (a
# stage listed twice runs once):
#   detect   detect_lidartree_sweep.R CORES=1 per job directory and site, JOBS R
#            processes at a time (lasR runs single-threaded). It first runs a
#            preflight, one short R process per job directory, one after the
#            other (lt_preflight in lidartree_lib.R): the lidaRtRee and imager
#            versions and, for every site, the driver's guard of the results
#            it would overwrite (seed salt, package versions, a readable
#            results table). Only when both job directories pass does it
#            delete each job directory's sensitivity/ and
#            census_support_scores/ (only those two, only inside OUT/<job>),
#            the nulls and censused scores of earlier apexes, so that a later
#            analyze cannot pool them with new apexes, then link and detect.
#            A failed preflight exits 2, deletes and links nothing and prints
#            the reason
#   null     the chance null of the four configurations at 4 m and 2 m
#            (paper_sensitivity.R MODE=null K=200), one job directory at a time
#   census   their scores inside censused subplots (score_census_support.R,
#            the headline declaration)
#   analyze  analyze_lidartree.R: the checks, then the pooled tables under
#            OUT/analysis, on the roots the detection read (FROZEN_ROOT,
#            FROZEN_ROOT_QL2); REPEAT= and OTHER_SEED= name the job roots of
#            the repeated detection and of the detection with other seeds
# RLIB, when given, is exported as R_LIBS for every call. SEED_SALT other than 0
# (the repeat with other seeds) needs an explicit OUT= (the default OUT holds
# the salt-0 run; refused before anything else) and runs the detect stage
# only: the tables come from the salt-0 run. A stage stops the script when one
# of its calls fails; logs are under each job directory's logs/.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$REPO/work"; OUT=""; STAGES="detect null census analyze"
JOBS=5; CORES=8; RLIB=""; SEED_SALT=0; REPEAT=""; OTHER_SEED=""
for a in "$@"; do
  case "$a" in
    WORK=*) WORK="${a#WORK=}" ;; OUT=*) OUT="${a#OUT=}" ;;
    STAGES=*) STAGES="${a#STAGES=}"; STAGES="${STAGES//,/ }" ;;
    JOBS=*) JOBS="${a#JOBS=}" ;; CORES=*) CORES="${a#CORES=}" ;;
    RLIB=*) RLIB="${a#RLIB=}" ;; SEED_SALT=*) SEED_SALT="${a#SEED_SALT=}" ;;
    REPEAT=*) REPEAT="${a#REPEAT=}" ;; OTHER_SEED=*) OTHER_SEED="${a#OTHER_SEED=}" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done
for s in $STAGES; do
  case "$s" in detect|null|census|analyze) ;; *) echo "unknown stage: $s" >&2; exit 2 ;; esac
done
# The stages asked for, in the canonical order detect, null, census, analyze.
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
[[ "$SEED_SALT" =~ ^[0-9]+$ ]] || { echo "SEED_SALT must be a non-negative integer" >&2; exit 2; }
SEED_SALT=$((10#$SEED_SALT))
# The default OUT holds the salt-0 run: another salt names its own OUT.
if [ "$SEED_SALT" -ne 0 ] && [ -z "$OUT" ]; then
  echo "SEED_SALT=$SEED_SALT needs an explicit OUT= (the default OUT holds the SEED_SALT=0 run)" >&2; exit 2
fi
# The tables come from the salt-0 run: another salt only detects.
if [ "$SEED_SALT" -ne 0 ]; then
  for s in $STAGES; do
    [ "$s" = detect ] || { echo "SEED_SALT=$SEED_SALT runs the detect stage only (the null, census and analysis use the SEED_SALT=0 run); refusing stage $s" >&2; exit 2; }
  done
fi
WORK="$(cd "$WORK" && pwd -P)" || exit 2          # physical path, as realpath gives for OUT
[ -n "$OUT" ] || OUT="$WORK/lidartree_runs"
P="$WORK/paper_runs"; ROOT="$WORK/neon/frozen_2021"; ROOT_QL2="$WORK/neon/frozen_2021_ql2"
SITES="SJER SOAP TEAK WREF ABBY"
LABELS="lidartree,lidartree_hmin5,lidartree_smoothed,lidartree_res05"
DECL="$REPO/docs/census-support-declaration-nearest.json"
SUP="$P/reference_support_census_event"
# Refused before anything is created: an OUT inside a job directory of the
# paper (paper_runs and its _nosmooth, _ql2 and other siblings) or a sealed root,
# by name and by physical path (a paper job directory that is a symlink to
# another place is refused there too).
OUT="$(realpath -m "$OUT")"
refuse_out() { echo "OUT must lie outside the paper's job directories and the sealed roots" >&2; exit 2; }
case "$OUT/" in "$WORK"/paper_runs*/*|"$(realpath -m "$ROOT")"/*|"$(realpath -m "$ROOT_QL2")"/*)
  refuse_out ;; esac
for pj in "$WORK"/paper_runs*; do
  [ -e "$pj" ] || continue
  case "$OUT/" in "$(realpath -m "$pj")"/*) refuse_out ;; esac
done
# Paths given relative to the caller, resolved before the script moves to REPO.
if [ -n "$RLIB" ]; then
  RLIB="$(cd "$RLIB" && pwd -P)" || { echo "RLIB is not a directory" >&2; exit 2; }
  export R_LIBS="$RLIB"
fi
ANALYZE_ARGS=()
[ -z "$REPEAT" ] || ANALYZE_ARGS+=("REPEAT=$(realpath -m "$REPEAT")")
[ -z "$OTHER_SEED" ] || ANALYZE_ARGS+=("OTHER_SEED=$(realpath -m "$OTHER_SEED")")
for need in "$P/neon" "$ROOT/clip_manifest.csv" "$ROOT_QL2/clip_manifest.csv"; do
  [ -e "$need" ] || { echo "missing $need" >&2; exit 2; }
done
mkdir -p "$OUT" || exit 2
cd "$REPO" || exit 2

NAMES="lidartree lidartree_ql2"
root_of() { case "$1" in *_ql2) echo "$ROOT_QL2" ;; *) echo "$ROOT" ;; esac; }
# The rungs a job directory holds beyond native: the QL2 root's own rung.
rung_args() { case "$1" in *_ql2) echo "RUNGS=3.2 FROZEN_ROOT=$ROOT_QL2" ;; *) echo "" ;; esac; }

link_job() {
  local j="$OUT/$1" r; r="$(root_of "$1")"
  mkdir -p "$j/neon" "$j/logs"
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
# Runs the function $1 for every item in $2..., JOBS at a time. After a failure
# no further item is started; the running ones finish and the stage fails.
fan_out() {
  local fn=$1; shift; local running=0 failed=0
  for n in "$@"; do
    [ "$failed" -eq 0 ] || break
    "$fn" "$n" &
    running=$((running + 1))
    if [ "$running" -ge "$JOBS" ]; then wait -n || failed=1; running=$((running - 1)); fi
  done
  while [ "$running" -gt 0 ]; do wait -n || failed=1; running=$((running - 1)); done
  return $failed
}

# A job directory must be a plain directory of OUT (or absent): one that is a
# symlink to another place is refused, so nothing outside OUT is touched.
check_job_dir() {
  local j="$OUT/$1"
  [ -n "$OUT" ] && [ -n "$1" ] || return 1
  if [ -e "$j" ] && [ "$(realpath -m "$j")" != "$j" ]; then
    echo "$j is not a directory of OUT; refusing it" >&2; return 1
  fi
}
# The detect stage's preflight of one job directory (lt_preflight in
# lidartree_lib.R): one short R process; deletes, links and writes nothing.
PREFLIGHT_R='a <- commandArgs(TRUE); source(a[1]); lt_preflight(a[3], a[-(1:3)], as.integer(a[2])); cat("preflight passed:", a[3], "\n")'
preflight() {
  local n=$1 msg
  # shellcheck disable=SC2086
  if msg="$(Rscript -e "$PREFLIGHT_R" "$REPO/scripts/lidartree_lib.R" "$SEED_SALT" "$OUT/$n" $SITES 2>&1)"; then
    return 0
  fi
  printf 'preflight of %s failed; nothing was deleted or linked:\n%s\n' "$OUT/$n" "$msg" >&2
  return 1
}
# Deletes the outputs derived from a job directory's apexes (its nulls and
# censused scores), only inside OUT/<job>.
clear_derived() {
  local n=$1 j="$OUT/$1"
  check_job_dir "$n" || return 1
  rm -rf -- "$j/sensitivity" "$j/census_support_scores"
}

# One R process per job directory and site: item "<job>:<site>".
detect_one() {
  local n=${1%%:*} s=${1#*:}
  run "$n" "detect_$s" scripts/detect_lidartree_sweep.R SITE="$s" CORES=1 \
    FROZEN_ROOT="$(root_of "$n")" SEED_SALT="$SEED_SALT"
}
null_job() {
  local n=$1 t
  for t in 4 2; do
    # shellcheck disable=SC2046
    run "$n" "null_tol$t" scripts/paper_sensitivity.R MODE=null K=200 TOL="$t" ARMS="$LABELS" \
      CORES="$CORES" $(rung_args "$n") || return 1
  done
}
census_job() {
  local n=$1
  # shellcheck disable=SC2046
  run "$n" census scripts/score_census_support.R DECLARATION="$DECL" ARMS="$LABELS" SUPPORT="$SUP" \
    OUT="$OUT/$n/census_support_scores/nearest_ladder" $(rung_args "$n")
}

for stage in $STAGES; do
  echo "== $stage ($(date -Is))"
  case "$stage" in
    detect)
      # Both job directories pass the preflight (plain directories of OUT,
      # package versions, the driver's result guard) before anything is
      # deleted or linked. New apexes: the nulls and censused scores of the old
      # ones are then deleted (sensitivity/ and census_support_scores/ of each
      # job directory, nothing else). Job directories are then linked: their
      # site processes run side by side.
      for n in $NAMES; do check_job_dir "$n" || exit 2; done
      for n in $NAMES; do preflight "$n" || exit 2; done
      for n in $NAMES; do clear_derived "$n" || exit 2; done
      ITEMS=""
      for n in $NAMES; do link_job "$n"; for s in $SITES; do ITEMS="$ITEMS $n:$s"; done; done
      # shellcheck disable=SC2086
      fan_out detect_one $ITEMS || exit 1 ;;
    null)
      # One job directory at a time: the null itself runs on CORES workers.
      for n in $NAMES; do null_job "$n" || exit 1; done ;;
    census)
      for n in $NAMES; do census_job "$n" || exit 1; done ;;
    analyze)
      mkdir -p "$OUT/analysis"
      CLAUDE_JOB_DIR="$P" Rscript scripts/analyze_lidartree.R RUNS="$OUT" OUT="$OUT/analysis" \
        FROZEN_ROOT="$ROOT" FROZEN_ROOT_QL2="$ROOT_QL2" \
        ${ANALYZE_ARGS[@]+"${ANALYZE_ARGS[@]}"} 2>&1 | tee "$OUT/analysis/analyze_lidartree.log"
      [ "${PIPESTATUS[0]}" -eq 0 ] || exit 1 ;;
  esac
done
echo "== done ($(date -Is))"
