#!/usr/bin/env bash
set -euo pipefail

script_name="$(basename "$0")"

if [ "$#" -ne 2 ]; then
    echo "Usage: ${script_name} <server_name> <environment>" >&2
    exit 1
fi

server_name="$1"
environment="$2"

if [ -z "$server_name" ] || [ -z "$environment" ]; then
    echo "Error: Server name and environment cannot be empty." >&2
    exit 1
fi

echo "Server Name: ${server_name}"
echo "Environment: ${environment}"
echo "Status: Configuration accepted"
