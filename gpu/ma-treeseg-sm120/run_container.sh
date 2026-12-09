#!/usr/bin/env bash
# Starts one mode of ma_treeseg_runner.py in the MA-TreeSeg runtime with the
# container settings of Amendment 1: no network, the caller's non-root user,
# 16 GB of memory and no swap beyond it, a read-only root file system with a
# private /tmp, and every mount read-only except the run's output folder.
# The GPU modes refuse to start unless ALLOW_GPU=1 is given. HARDEN=0 drops the
# three settings added beyond Amendment 1's list (the read-only root, the
# dropped capabilities, no privilege escalation), should the GPU runtime refuse
# them; the settings Amendment 1 requires are kept either way.
#
#   bash gpu/ma-treeseg-sm120/run_container.sh import-check OUT=<new folder>
#   bash gpu/ma-treeseg-sm120/run_container.sh card-check OUT=<new folder> ALLOW_GPU=1
#   bash gpu/ma-treeseg-sm120/run_container.sh install-check OUT=<new folder> ALLOW_GPU=1 [WRAPPER=0]
#   bash gpu/ma-treeseg-sm120/run_container.sh cell CELL=<cell folder> ALLOW_GPU=1 [WRAPPER=0]
#
# A cell folder is one written by scripts/ma_treeseg_pilot.R STAGE=prepare; the
# run goes to <cell>/out (or <cell>/out-nowrapper with WRAPPER=0), which must
# not exist yet. RELEASE= is the inventory run's unpacked folder and SAM= the
# folder holding sam_vit_h_4b8939.pth; both default to the pilot's job folder.
# Beside the output folder, <name>.docker.txt records the image ID, the command
# and the exit code, and <name>.console.log the container's output.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:-}"; shift || true
JOB="${CLAUDE_JOB_DIR:-$PWD/work}"
RELEASE="$JOB/ma_treeseg_pilot/inventory-20261208T052024Z/unpacked"
SAM="$JOB/ma_treeseg_pilot/weights/sam/fetch-20261208T055354Z"
IMAGE="matreeseg-sm120:2026-12-08"
OUT=""; CELL=""; WRAPPER=1; ALLOW_GPU=0; HARDEN=1
for a in "$@"; do
  case "$a" in
    OUT=*) OUT="${a#OUT=}" ;; CELL=*) CELL="${a#CELL=}" ;;
    RELEASE=*) RELEASE="${a#RELEASE=}" ;; SAM=*) SAM="${a#SAM=}" ;;
    IMAGE=*) IMAGE="${a#IMAGE=}" ;; WRAPPER=*) WRAPPER="${a#WRAPPER=}" ;;
    ALLOW_GPU=*) ALLOW_GPU="${a#ALLOW_GPU=}" ;; HARDEN=*) HARDEN="${a#HARDEN=}" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done
case "$MODE" in import-check|card-check|install-check|cell) ;;
  *) echo "mode is import-check, card-check, install-check or cell" >&2; exit 2 ;; esac

pinned_id="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["image"]["id"])' "$HERE/pins.json")"
image_id="$(docker image inspect "$IMAGE" --format '{{.Id}}')"
[ "$image_id" = "$pinned_id" ] || { echo "$IMAGE is $image_id, pinned $pinned_id" >&2; exit 1; }

CODE="$RELEASE/TreeSegAgent/TreeSegAgent/TreeSegAgent"
LISTING="$RELEASE/TreeSegAgent.listing.csv"
DATA="$RELEASE/data_pth_and_demo/data_pth_and_demo/data_pth_and_demo"
for p in "$CODE" "$DATA" "$SAM"; do [ -d "$p" ] || { echo "missing folder $p" >&2; exit 1; }; done
[ -f "$LISTING" ] || { echo "missing $LISTING" >&2; exit 1; }

gpu=()
if [ "$MODE" != import-check ]; then
  [ "$ALLOW_GPU" = 1 ] || { echo "$MODE needs the GPU; pass ALLOW_GPU=1 when the card is free" >&2; exit 1; }
  gpu=(--gpus all)
fi
extra=(); mounts=()
if [ "$MODE" = cell ]; then
  [ -n "$CELL" ] && [ -f "$CELL/input.npz" ] || { echo "CELL= must hold input.npz" >&2; exit 1; }
  CELL="$(cd "$CELL" && pwd)"
  OUT="$CELL/out"; [ "$WRAPPER" = 1 ] || OUT="$CELL/out-nowrapper"
  mounts+=(-v "$CELL/input.npz:/cell/in/input.npz:ro")
  extra+=(--input /cell/in/input.npz)
else
  [ -n "$OUT" ] || { echo "OUT= is required" >&2; exit 2; }
fi
[ -e "$OUT" ] && { echo "$OUT exists; every run takes a new folder" >&2; exit 1; }
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
case "$MODE" in
  install-check) extra+=(--demo /release/data/plot_23_annotated.npz) ;; esac
case "$MODE" in
  cell|install-check|card-check)
    extra+=(--model /release/data/NIBIO.pth --sam /weights/sam/sam_vit_h_4b8939.pth) ;; esac
if [ "$WRAPPER" != 1 ]; then extra+=(--no-wrapper); fi
harden=(--read-only --tmpfs /tmp:rw,size=4g --cap-drop ALL --security-opt no-new-privileges)
[ "$HARDEN" = 1 ] || harden=()

cmd=(docker run --rm "${gpu[@]}" --network none --user "$(id -u):$(id -g)"
     --memory=16g --memory-swap=16g "${harden[@]}"
     -v "$CODE:/release/code:ro" -v "$LISTING:/release/TreeSegAgent.listing.csv:ro"
     -v "$DATA:/release/data:ro" -v "$SAM:/weights/sam:ro" -v "$HERE:/opt/matreeseg:ro"
     "${mounts[@]}" -v "$OUT:/cell/out"
     "$IMAGE" python3 /opt/matreeseg/ma_treeseg_runner.py "$MODE"
     --code /release/code --listing /release/TreeSegAgent.listing.csv --out /cell/out
     "${extra[@]}")
rec="$OUT.docker.txt"
{ echo "image $IMAGE"; echo "image_id $image_id"; echo "started_utc $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 'command'; printf ' %q' "${cmd[@]}"; echo; } > "$rec"
set +e
"${cmd[@]}" 2>&1 | tee "$OUT.console.log"
st=${PIPESTATUS[0]}
set -e
{ echo "finished_utc $(date -u +%Y-%m-%dT%H:%M:%SZ)"; echo "exit $st"; } >> "$rec"
exit "$st"
