#!/usr/bin/env bash
# Runs a command on the host under a memory watchdog, for the TEMPL
# crown-mask comparison's TreeisoNet runs (Amendment 1 of
# docs/templ-crown-audit-protocol.md, A12 item 8). Every second it reads the
# memory the host has available (MemAvailable); when that falls below the
# floor it stops the command (TERM to the command, then KILL after 5 s; GNU
# time itself is left to write the peak) and exits 137. The
# command's peak resident memory, in KiB, is written to the peak file by GNU
# time. No address-space limit is set: CUDA reserves address space and would
# fail spuriously.
#
# Usage: templ_memory_watchdog.sh <floor KiB> <peak file> -- <command> [args...]
# Exit status: the command's, or 137 when the watchdog stopped it (the reason
# is printed to stderr and written to <peak file>.stopped).
set -u
if [ "$#" -lt 4 ] || [ "$3" != "--" ]; then
  echo "usage: $0 <floor KiB> <peak file> -- <command> [args...]" >&2
  exit 2
fi
floor_kib="$1"; peak_file="$2"; shift 3
case "$floor_kib" in ''|*[!0-9]*) echo "watchdog: the floor must be a whole number of KiB" >&2; exit 2;; esac
rm -f "$peak_file" "$peak_file.stopped"
/usr/bin/time -f "%M" -o "$peak_file" "$@" &
pid=$!
avail() { awk '/^MemAvailable:/ {print $2}' /proc/meminfo; }
while kill -0 "$pid" 2>/dev/null; do
  a=$(avail)
  if [ "$a" -lt "$floor_kib" ]; then
    msg="watchdog: ${a} KiB available, below the floor of ${floor_kib} KiB; command stopped"
    echo "$msg" >&2
    echo "$msg" > "$peak_file.stopped"
    # Stop the command, not GNU time, so that time still writes its peak.
    pkill -TERM -P "$pid" 2>/dev/null
    for _ in 1 2 3 4 5; do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
    pkill -KILL -P "$pid" 2>/dev/null
    for _ in 1 2 3 4 5; do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
    kill -KILL "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
    exit 137
  fi
  sleep 1
done
wait "$pid"
exit $?
