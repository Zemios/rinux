#!/usr/bin/env bash
# Prueba de estabilidad de PID 1: arranca, espera 60 s y exige 12 latidos sin reinicios.
# Criterio de aceptación de la fase 1 (ver ROADMAP.md).
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
ART="$RINUX_HOME/build"
LOG="$RINUX_HOME/tests/artifacts/init-stability.log"
EXPECTED=12

[ -f "$ART/rinux.iso" ] || { echo "FALLO: compila antes con 'make image'" >&2; exit 2; }
cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
rm -f "$LOG"

timeout 85 qemu-system-x86_64 -m "${BOOT_MEM:-2G}" -smp "${BOOT_CPUS:-2}" -enable-kvm -cpu host \
  -machine q35 -vga std -display none -monitor none \
  -cdrom "$ART/rinux.iso" -boot d -no-reboot -serial "file:$LOG" \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!
sleep 80
kill $QP 2>/dev/null; wait $QP 2>/dev/null

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$LOG")
ALIVE=$(echo "$CLEAN" | grep -c '^RINUX_ALIVE')
RESTARTS=$(echo "$CLEAN" | grep -c '^RINUX_BOOT_COMPLETE')
STABLE=$(echo "$CLEAN" | grep -c '^RINUX_STABLE_60S')

echo "latidos=$ALIVE/$EXPECTED  reinicios=$RESTARTS  marcador_60s=$STABLE"
if [ "$ALIVE" -ge "$EXPECTED" ] && [ "$RESTARTS" -eq 1 ] && [ "$STABLE" -eq 1 ]; then
  echo "RESULTADO: PASS"; exit 0
fi
echo "RESULTADO: FAIL"; tail -15 "$LOG"; exit 1
