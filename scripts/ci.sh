#!/usr/bin/env bash
# Verificación completa del proyecto en un comando. Falla si cualquier paso falla.
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
cd "$RINUX_HOME" || exit 1
FAILED=""

step() {
  printf '\n=== %s ===\n' "$1"
}

step "1/4 entorno"
bash scripts/doctor.sh || FAILED="$FAILED doctor"

step "2/4 build (initramfs + kernel + ISO)"
bash scripts/run.sh build || FAILED="$FAILED build"

step "3/4 arranque (marcador)"
bash scripts/run.sh boot || FAILED="$FAILED boot"

step "4/4 estabilidad de PID 1 (60 s)"
bash scripts/stability.sh || FAILED="$FAILED stability"

echo
echo "=================================="
if [ -z "$FAILED" ]; then
  echo "CI: PASS (doctor, build, boot, stability)"
  exit 0
fi
echo "CI: FAIL en:$FAILED"
exit 1
