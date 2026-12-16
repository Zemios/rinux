#!/usr/bin/env bash
set -euo pipefail
case ${1:-} in
  "") suite=conformance ;;
  --host-only) suite=reference ;;
  *) echo "Usage: conformance.sh [--host-only]" >&2; exit 2 ;;
esac
exec python3 -B "$(dirname "$0")/run_guest.py" "$suite"
