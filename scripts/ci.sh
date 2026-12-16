#!/usr/bin/env bash
# Never validate a stale image after a failed doctor, patch check or build.
set -euo pipefail
export RINUX_HOME="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$RINUX_HOME"

step() {
    local label=$1
    shift
    printf '\n=== %s ===\n' "$label"
    "$@" || { echo "CI: FAIL ($label)" >&2; exit 1; }
}

step doctor bash scripts/doctor.sh
step base bash scripts/base.sh check
step clock bash scripts/test-clock.sh
step initramfs bash scripts/test-initramfs.sh
step build bash scripts/run.sh build
step boot bash scripts/run.sh boot
step stability bash scripts/stability.sh
echo "CI: PASS (doctor, base, clock, initramfs, build, boot, stability)"
