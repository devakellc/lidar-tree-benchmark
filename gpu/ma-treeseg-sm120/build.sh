#!/usr/bin/env bash
# Builds the MA-TreeSeg pilot runtime: a thin layer on the ForestFormer3D image
# (ff3d-sm120:2026-06-09), with the packages of requirements.lock installed by
# hash and without their dependencies. Refuses another base image, and a build
# when less than 12 GB of memory is available. Records the image ID, the
# version lock (matreeseg_freeze.txt) and pip check (matreeseg_pip_check.txt)
# beside this script; no GPU and no network are given to the recording runs.
#   bash gpu/ma-treeseg-sm120/build.sh [IMAGE=matreeseg-sm120:2026-12-08]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
IMAGE="matreeseg-sm120:2026-12-08"
for a in "$@"; do
  case "$a" in IMAGE=*) IMAGE="${a#IMAGE=}" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;; esac
done
BASE="ff3d-sm120:2026-06-09"
BASE_ID="sha256:fd60f5cdc5ae880af13b339f4aa1f1e891a3809c7f39fb15d2b5ff04978799f3"
got="$(docker image inspect "$BASE" --format '{{.Id}}' 2>/dev/null)" ||
  { echo "missing base image $BASE (gpu/forestformer3d-sm120)" >&2; exit 1; }
[ "$got" = "$BASE_ID" ] || { echo "$BASE is $got, not $BASE_ID; not building" >&2; exit 1; }
avail_mb="$(awk '/MemAvailable/ {print int($2 / 1024)}' /proc/meminfo)"
[ "$avail_mb" -ge 12288 ] || { echo "only ${avail_mb} MB available; need 12 GB" >&2; exit 1; }

docker build -t "$IMAGE" "$HERE"
id="$(docker image inspect "$IMAGE" --format '{{.Id}}')"
# --entrypoint skips the base image's banner, so the records hold pip's output only.
pipr() { docker run --rm --network none --user "$(id -u):$(id -g)" --entrypoint pip "$IMAGE" "$@"; }
pipr freeze 2>/dev/null > "$HERE/matreeseg_freeze.txt"
pipr check 2>/dev/null | grep -v '^DEPRECATION' > "$HERE/matreeseg_pip_check.txt" || true
{
  echo "image $IMAGE"
  echo "image_id $id"
  echo "base $BASE $BASE_ID"
  echo "recorded_utc $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "requirements_lock_sha256 $(sha256sum "$HERE/requirements.lock" | cut -d' ' -f1)"
  echo "dockerfile_sha256 $(sha256sum "$HERE/Dockerfile" | cut -d' ' -f1)"
} > "$HERE/matreeseg_build_facts.txt"
cat "$HERE/matreeseg_build_facts.txt"
echo "pip check:"; cat "$HERE/matreeseg_pip_check.txt"
