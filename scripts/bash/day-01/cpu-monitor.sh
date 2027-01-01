#!/usr/bin/env bash
set -euo pipefail

script_name="$(basename "$0")"

if [ "$#" -ne 1 ]; then
    echo "Usage: ${script_name} <threshold_0_to_100>" >&2
    exit 1
fi

threshold="$1"

if [[ ! "$threshold" =~ ^(0|[1-9][0-9]?|100)$ ]]; then
    echo "ERROR: Threshold must be an integer between 0 and 100." >&2
    exit 1
fi

if ! cpu_line="$(LC_ALL=C top -bn2 -d 1 2>/dev/null |
    grep -E '(%Cpu\(s\)|Cpu\(s\))' |
    tail -n 1)"; then
    echo "ERROR: Failed to collect CPU metrics." >&2
    exit 3
fi

if [ -z "$cpu_line" ]; then
    echo "ERROR: Failed to measure CPU utilization from top output." >&2
    exit 3
fi

idle_raw="$(printf '%s\n' "$cpu_line" |
    awk -F',' '{
        for (i = 1; i <= NF; i++) {
            if ($i ~ /^[[:space:]]*[0-9]+(\.[0-9]+)?[[:space:]]+id[[:space:]]*$/) {
                value = $i
                sub(/^[[:space:]]*/, "", value)
                sub(/[[:space:]]+id[[:space:]]*$/, "", value)

                if (value + 0 >= 0 && value + 0 <= 100) {
                    print value
                }
                exit
            }
        }
    }')"

if [[ ! "$idle_raw" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    echo "ERROR: Unable to parse idle CPU percentage from: ${cpu_line}" >&2
    exit 3
fi

cpu_usage="$(awk -v idle="$idle_raw" 'BEGIN {
    used = 100 - idle;
    if (used < 0) used = 0;
    if (used > 100) used = 100;
    printf "%d", (used + 0.5);
}')"

echo "CPU Utilization: ${cpu_usage}% (Threshold: ${threshold}%)"

if [ "$cpu_usage" -ge "$threshold" ]; then
    echo "ALERT: CPU utilization (${cpu_usage}%) reached or exceeded threshold (${threshold}%)." >&2
    exit 2
fi

echo "HEALTHY: CPU utilization (${cpu_usage}%) is below threshold (${threshold}%)."
exit 0
