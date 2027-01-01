#!/usr/bin/env bash
set -euo pipefail

script_name="$(basename "$0")"

if [ "$#" -ne 1 ]; then
    echo "Usage: ${script_name} <file_path>" >&2
    exit 1
fi

file_path="$1"

if [ -z "$file_path" ]; then
    echo "Error: File path cannot be empty." >&2
    exit 1
fi

if [ ! -e "$file_path" ]; then
    echo "ERROR: File does not exist: ${file_path}" >&2
    exit 2
fi

if [ ! -f "$file_path" ]; then
    echo "ERROR: Path is not a regular file: ${file_path}" >&2
    exit 3
fi

if [ ! -r "$file_path" ]; then
    echo "ERROR: File is not readable: ${file_path}" >&2
    exit 4
fi

echo "SUCCESS: File exists and is readable: ${file_path}"
exit 0
