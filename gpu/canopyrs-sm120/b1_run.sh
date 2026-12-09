#!/bin/bash
# Phase B1 wrapper: one GPU container, after the memory and GPU checks; logs
# card memory every second and compute processes every 10 s while it runs.
# Usage: b1_run.sh <label> <docker run arguments after the common ones>
set -u
J=/home/alex/projects/lidar_tree_benchmarks/work/canopyrs_arm
L=$J/run/b1_logs; mkdir -p "$L"
label=$1; shift
avail=$(free -m | awk '/^Mem:/{print $7}')
apps=$(nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader)
used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)
echo "$(date -u +%FT%TZ) $label pre: avail_mb=$avail gpu_used_mib=$used compute_apps=[$apps]" | tee -a "$L/b1_events.log"
if [ "$avail" -lt 12288 ]; then echo "STOP: available memory ${avail} MB below 12 GB" | tee -a "$L/b1_events.log"; exit 90; fi
if [ -n "$apps" ]; then echo "STOP: a compute process is on the GPU" | tee -a "$L/b1_events.log"; exit 91; fi
nvidia-smi --query-gpu=timestamp,memory.used,utilization.gpu --format=csv,noheader,nounits -lms 1000 > "$L/${label}_gpu.csv" 2>&1 &
m1=$!
nvidia-smi --query-compute-apps=timestamp,pid,process_name,used_memory --format=csv,noheader -l 10 > "$L/${label}_apps.csv" 2>&1 &
m2=$!
start=$(date -u +%FT%TZ)
docker run --rm --name "canopyrs-b1-$label" --gpus all --network none --memory=16g --memory-swap=16g \
  --shm-size=8g --user "$(id -u):$(id -g)" -e HOME=/tmp "$@" > "$L/${label}.log" 2>&1
rc=$?
end=$(date -u +%FT%TZ)
kill $m1 $m2 2>/dev/null
peak=$(awk -F', ' 'BEGIN{m=0}{if($2+0>m)m=$2+0}END{print m}' "$L/${label}_gpu.csv")
util=$(awk -F', ' 'BEGIN{m=0}{if($3+0>m)m=$3+0}END{print m}' "$L/${label}_gpu.csv")
others=$(awk -F', ' '{print $3}' "$L/${label}_apps.csv" | sort -u | tr '\n' ';')
echo "$(date -u +%FT%TZ) $label start=$start end=$end exit=$rc peak_card_mib=$peak peak_util=$util apps=[$others]" | tee -a "$L/b1_events.log"
exit $rc
