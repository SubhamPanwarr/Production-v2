#!/usr/bin/env bash
set -euo pipefail

script_name="$(basename "$0")"

if [ "$#" -ne 1 ]; then
    echo "Usage: ${script_name} <process_name>" >&2
    exit 1
fi

process_name="$1"

if [ -z "$process_name" ]; then
    echo "ERROR: Process name cannot be empty." >&2
    exit 1
fi

status=0
pgrep -x -- "$process_name" >/dev/null 2>&1 || status=$?

case "$status" in
    0)
        echo "HEALTHY: Process '${process_name}' is running."
        exit 0
        ;;
    1)
        echo "UNHEALTHY: Process '${process_name}' is not running." >&2
        exit 2
        ;;
    *)
        echo "ERROR: Process check failed for '${process_name}' (pgrep exit code: ${status})." >&2
        exit 3
        ;;
esac
