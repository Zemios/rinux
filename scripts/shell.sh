#!/usr/bin/env bash
# Launch a terminal only through the same firmware and image paths as the tests.
set -euo pipefail
exec python3 -B "$(dirname "$0")/run_guest.py" shell
