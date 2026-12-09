#!/usr/bin/env bash
# Fixed-window control of the CHM-VWF baseline: every run behind
# results/fixed-window-control-results.md, as declared in
# docs/fixed-window-control-protocol.md. CHM-VWF's own pipeline with one
# constant window diameter (WINDOWS, metres) in place of the variable window,
# with the declared smoothing rule and with the smoothing off, on the sealed
# 2021 root and on the QL2 rung's root. Each run has its own job directory
# under OUT, named ws<window>[_nosmooth][_ql2], with the paper's ground truth
# and plot centroids and its sealed root linked; "variable" runs repeat the
# variable window through the same driver for the parity check. Nothing is
# written to the roots or to the paper's job directories.
#   bash scripts/run_fixed_window_control.sh [WORK=work] [OUT=<WORK>/fixed_window_runs]
#     [STAGES=detect,null,census,analyze,probe] [WINDOWS=2.5,3,5] [PRIMARY=2.5]
#     [JOBS=4] [CORES=8]
# Stages:
#   detect   detect_lidrplugins_sweep.R ARMS=chm_vwf [WS_FIXED=<m>]
#            [SMOOTH_BELOW=0] CORES=1 per site, JOBS job directories at a time
#            (each is its own R process; lasR runs single-threaded)
#   null     the chance null of every fixed-window run at 4 m and 2 m
#            (paper_sensitivity.R MODE=null K=200 ARMS=chm_vwf); the parity
#            runs need none
#   census   the primary window's scores inside censused subplots
#            (score_census_support.R, the headline declaration)
#   analyze  fixed_window_control.R: parity and support checks, then the
#            pooled tables under OUT/analysis
#   probe    probe_lidrplugins_detectors.R: the two lidRplugins detectors that
#            do not run, with the outcome of each call
# A stage stops the script when one of its calls fails; logs are under each
# job directory's logs/.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$REPO/work"; OUT=""; STAGES="detect null census analyze probe"
WINDOWS="2.5 3 5"; PRIMARY="2.5"; JOBS=4; CORES=8
for a in "$@"; do
  case "$a" in
    WORK=*) WORK="${a#WORK=}" ;; OUT=*) OUT="${a#OUT=}" ;;
    STAGES=*) STAGES="${a#STAGES=}"; STAGES="${STAGES//,/ }" ;;
    WINDOWS=*) WINDOWS="${a#WINDOWS=}"; WINDOWS="${WINDOWS//,/ }" ;;
    PRIMARY=*) PRIMARY="${a#PRIMARY=}" ;;
    JOBS=*) JOBS="${a#JOBS=}" ;; CORES=*) CORES="${a#CORES=}" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done
WORK="$(cd "$WORK" && pwd -P)" || exit 2          # physical path, as realpath gives for OUT
[ -n "$OUT" ] || OUT="$WORK/fixed_window_runs"
P="$WORK/paper_runs"; ROOT="$WORK/neon/frozen_2021"; ROOT_QL2="$WORK/neon/frozen_2021_ql2"
SITES="SJER SOAP TEAK WREF ABBY"
DECL="$REPO/docs/census-support-declaration-nearest.json"
SUP="$P/reference_support_census_event"
# Refused before anything is created: an OUT inside a job directory of the
# paper (paper_runs and its _nosmooth, _ql2 and other siblings) or a sealed root.
OUT="$(realpath -m "$OUT")"
case "$OUT/" in "$WORK"/paper_runs*/*|"$(realpath -m "$ROOT")"/*|"$(realpath -m "$ROOT_QL2")"/*)
  echo "OUT must lie outside the paper's job directories and the sealed roots" >&2; exit 2 ;; esac
mkdir -p "$OUT" || exit 2
# Windows name job directories as the analysis does ("%g": 3.0 is ws3).
norm() { local w; w="$(printf '%g' "$1" 2>/dev/null)" || { echo "not a window: $1" >&2; exit 2; }; echo "$w"; }
W_NORM=""; for w in $WINDOWS; do W_NORM="$W_NORM $(norm "$w")" || exit 2; done
WINDOWS="${W_NORM# }"; PRIMARY="$(norm "$PRIMARY")" || exit 2
# Two windows with one name would share a job directory, and a primary window
# that is not run would leave the census stage empty: refused before any stage.
[ -z "$(printf '%s\n' $WINDOWS | sort | uniq -d)" ] || { echo "WINDOWS repeats a window: $WINDOWS" >&2; exit 2; }
case " $WINDOWS " in *" $PRIMARY "*) ;; *) echo "PRIMARY=$PRIMARY is not one of WINDOWS: $WINDOWS" >&2; exit 2 ;; esac
for need in "$P/neon" "$ROOT/clip_manifest.csv" "$ROOT_QL2/clip_manifest.csv"; do
  [ -e "$need" ] || { echo "missing $need" >&2; exit 2; }
done
cd "$REPO" || exit 2

# Job names: the variable-window parity runs first, then one per window.
TAGS="variable"; for w in $WINDOWS; do TAGS="$TAGS ws$w"; done
NAMES=""
for t in $TAGS; do for sm in "" _nosmooth; do for q in "" _ql2; do
  NAMES="$NAMES $t$sm$q"; done; done; done

root_of() { case "$1" in *_ql2) echo "$ROOT_QL2" ;; *) echo "$ROOT" ;; esac; }
# The driver arguments a job name stands for.
detect_args() {
  local n=$1 args="ARMS=chm_vwf CORES=1 FROZEN_ROOT=$(root_of "$1")"
  case "$n" in ws*) local w="${n#ws}"; w="${w%%_*}"; args="$args WS_FIXED=$w" ;; esac
  case "$n" in *_nosmooth*) args="$args SMOOTH_BELOW=0" ;; esac
  echo "$args"
}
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
# Runs the function $1 for every name in $2..., JOBS at a time.
fan_out() {
  local fn=$1; shift; local running=0 failed=0
  for n in "$@"; do
    "$fn" "$n" &
    running=$((running + 1))
    if [ "$running" -ge "$JOBS" ]; then wait -n || failed=1; running=$((running - 1)); fi
  done
  while [ "$running" -gt 0 ]; do wait -n || failed=1; running=$((running - 1)); done
  return $failed
}

detect_job() {
  local n=$1 s; link_job "$n"
  for s in $SITES; do
    # shellcheck disable=SC2046
    run "$n" "detect_$s" scripts/detect_lidrplugins_sweep.R SITE="$s" $(detect_args "$n") || return 1
  done
}
null_job() {
  local n=$1 t
  for t in 4 2; do
    # shellcheck disable=SC2046
    run "$n" "null_tol$t" scripts/paper_sensitivity.R MODE=null K=200 TOL="$t" ARMS=chm_vwf \
      CORES="$CORES" $(rung_args "$n") || return 1
  done
}
census_job() {
  local n=$1
  # shellcheck disable=SC2046
  run "$n" census scripts/score_census_support.R DECLARATION="$DECL" ARMS=chm_vwf SUPPORT="$SUP" \
    OUT="$OUT/$n/census_support_scores/nearest_ladder" $(rung_args "$n")
}

for stage in $STAGES; do
  echo "== $stage ($(date -Is))"
  case "$stage" in
    detect)
      # shellcheck disable=SC2086
      fan_out detect_job $NAMES || exit 1 ;;
    null)
      # One job directory at a time: the null itself runs on CORES workers.
      for n in $NAMES; do
        case "$n" in variable*) continue ;; esac
        null_job "$n" || exit 1
      done ;;
    census)
      for n in $NAMES; do
        case "$n" in ws"$PRIMARY"|ws"$PRIMARY"_*) census_job "$n" || exit 1 ;; esac
      done ;;
    analyze)
      mkdir -p "$OUT/analysis"
      CLAUDE_JOB_DIR="$P" Rscript scripts/fixed_window_control.R FIXED="$OUT" \
        WINDOWS="${WINDOWS// /,}" PRIMARY="$PRIMARY" OUT="$OUT/analysis" \
        2>&1 | tee "$OUT/analysis/fixed_window_control.log"
      [ "${PIPESTATUS[0]}" -eq 0 ] || exit 1 ;;
    probe)
      CLAUDE_JOB_DIR="$P" Rscript scripts/probe_lidrplugins_detectors.R \
        OUT="$OUT/lidrplugins_probe.csv" || exit 1 ;;
    *) echo "unknown stage: $stage" >&2; exit 2 ;;
  esac
done
echo "== done ($(date -Is))"
