#!/usr/bin/env bash
set -euo pipefail
suite="${1:-procfs-sleep}"
case "$suite" in
  procfs-sleep|proc-self-exe|netlink-newaddr|ifconfig-addr) ;;
  *) echo "Unknown kernel regression: $suite" >&2; exit 2 ;;
esac
exec python3 -B "$(dirname "$0")/run_guest.py" "$suite"
