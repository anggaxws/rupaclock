#!/bin/sh
# Launch an isolated, preconfigured copy of the release executable for a short idle test.
set -eu
cd "$(dirname "$0")"
face=${1:-0}
duration=${2:-120}
warmup=${3:-120}
visible=${4:-1}
case "$visible" in 1|2|3|4|5|6|7) ;; *) echo "Use a widget mask from 1 to 7" >&2; exit 1;; esac
case "$face" in 0|1|2|3) ;; *) echo "Use face 0, 1, 2 or 3" >&2; exit 1;; esac
for n in "$duration" "$warmup"; do
    case "$n" in ''|*[!0-9]*) exit 1;; esac
    test "$n" -gt 0
done
workspace=$(mktemp -d "$PWD/target/idle.XXXXXX")
settings="$workspace/Library/Application Support/DesktopClock"
mkdir -p "$settings"
# An unassigned display gives each widget its default position.
printf '2 %s\n1 0 %s 1 0 0 0\n1 0 0 1 0 0 0\n1 0 0 1 0 0 0\n' "$visible" "$face" > "$settings/settings"
HOME="$workspace" target/release/rupaclock &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
trap 'exit 1' INT TERM
cpu_seconds() {
    ps -p "$pid" -o time= | awk -F: '{print $1*60+$2}'
}
echo "Clock PID $pid, widget mask $visible, warm-up $warmup s, sample $duration s"
sleep "$warmup"
kill -0 "$pid"
start=$(cpu_seconds)
sleep "$duration"
kill -0 "$pid"
end=$(cpu_seconds)
awk -v start="$start" -v end="$end" -v duration="$duration" 'BEGIN {printf "Mean CPU: %.3f%% of a core\n",100*(end-start)/duration}'
vmmap -summary "$pid" | grep -i 'physical footprint'
