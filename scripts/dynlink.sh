#!/usr/bin/env bash
set -euo pipefail
exec python3 -B "$(dirname "$0")/run_guest.py" dynamic-glibc
