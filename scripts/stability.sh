#!/usr/bin/env bash
# Estabilidad de PID 1: exige 12 latidos y el marcador de 60 s, sin reinicios.
# Criterio de fase 1 (ROADMAP.md). Sondea el log en vez de dormir un tiempo fijo:
# la emulación puede tardar más que el reloj de pared del invitado.
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
ART="$RINUX_HOME/build"
LOG="$RINUX_HOME/tests/artifacts/init-stability.log"
DEADLINE=150

[ -f "$ART/rinux.iso" ] || { echo "FALLO: compila antes con 'make image'" >&2; exit 2; }
cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
rm -f "$LOG"

timeout 160 qemu-system-x86_64 -m "${BOOT_MEM:-2G}" -smp "${BOOT_CPUS:-2}" -enable-kvm -cpu host \
  -machine q35 -vga std -display none -monitor none \
  -cdrom "$ART/rinux.iso" -boot d -no-reboot -serial "file:$LOG" \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!

START=$SECONDS
while [ $((SECONDS - START)) -lt $DEADLINE ]; do
  grep -q "RINUX_STABLE_60S" "$LOG" 2>/dev/null && break
  kill -0 $QP 2>/dev/null || break
  sleep 1
done
kill $QP 2>/dev/null; wait $QP 2>/dev/null

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$LOG")
ALIVE=$(echo "$CLEAN" | grep -c "RINUX_ALIVE")
RESTARTS=$(echo "$CLEAN" | grep -c "RINUX_BOOT_COMPLETE")
STABLE=$(echo "$CLEAN" | grep -c "RINUX_STABLE_60S")
ELAPSED=$((SECONDS - START))

echo "latidos=$ALIVE  reinicios=$RESTARTS  marcador_60s=$STABLE  t=${ELAPSED}s"
if [ "$ALIVE" -ge 12 ] && [ "$RESTARTS" -eq 1 ] && [ "$STABLE" -ge 1 ]; then
  echo "RESULTADO: PASS"; exit 0
fi
echo "RESULTADO: FAIL"
tail -12 "$LOG"
exit 1
