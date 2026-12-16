#!/usr/bin/env bash
# Host-only regression against Asterinas' real Coeff, with debug assertions.
set -euo pipefail
root="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
base="${RINUX_BASE:-$HOME/asterinas}"
window="$base/kernel/core/comps/time/src/tsc/window.rs"
coeff="$base/kernel/libs/aster-util/src/coeff.rs"
if [[ ! -f $window || ! -f $coeff ]]; then
    echo "BLOCKED: apply the pinned patches before testing the TSC window" >&2
    exit 2
fi
mkdir -p "$root/build"
work=$(mktemp -d "$root/build/clock.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$root/tests/clock/limits.rs" "$window" "$coeff" "$work/"
(
    cd "$base"
    rustc --edition 2024 --test -D warnings -C debug-assertions=yes \
        "$work/limits.rs" -o "$work/check-clock"
)
"$work/check-clock"
