#!/usr/bin/env bash
# Arranque verificable en QEMU.
#   scripts/qemu-boot.sh --kernel <img> --initrd <img|none> --append "..." --marker "TEXT" [--timeout 120]
# Devuelve 0 solo si el marcador aparece en la consola de serie antes del timeout.
set -uo pipefail

KERNEL=""; INITRD=""; APPEND="console=ttyS0"; MARKER=""; TIMEOUT=120
MEM="2G"; CPUS="2"; LOG_DIR="/home/atton/rinux/tests/artifacts"; TAG="boot"
EXTRA=()

while [ $# -gt 0 ]; do
  case "$1" in
    --kernel) KERNEL="$2"; shift 2;;
    --initrd) INITRD="$2"; shift 2;;
    --append) APPEND="$2"; shift 2;;
    --marker) MARKER="$2"; shift 2;;
    --timeout) TIMEOUT="$2"; shift 2;;
    --memory) MEM="$2"; shift 2;;
    --cpus) CPUS="$2"; shift 2;;
    --tag) TAG="$2"; shift 2;;
    --extra) EXTRA+=("$2"); shift 2;;
    -h|--help) sed -n '2,6p' "$0"; exit 0;;
    *) echo "argumento desconocido: $1" >&2; exit 2;;
  esac
done

[ -f "$KERNEL" ] || { echo "FALLO: no existe el kernel $KERNEL" >&2; exit 2; }
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$TAG-$(date +%Y%m%d-%H%M%S).log"

ACCEL=""
if [ -r /dev/kvm ]; then ACCEL="-enable-kvm -cpu host"; else echo "AVISO: sin /dev/kvm, usando TCG (lento)" >&2; ACCEL="-cpu max"; fi

ARGS=(-nographic -no-reboot -m "$MEM" -smp "$CPUS" $ACCEL
      -kernel "$KERNEL"
      -append "$APPEND"
      -serial "file:$LOG"
      -display none
      -monitor none)
[ -n "$INITRD" ] && [ "$INITRD" != "none" ] && ARGS+=(-initrd "$INITRD")
[ ${#EXTRA[@]} -gt 0 ] && ARGS+=("${EXTRA[@]}")

echo "== qemu: ${ARGS[*]}"
echo "== log: $LOG"

timeout --foreground -k 5 "$TIMEOUT" qemu-system-x86_64 "${ARGS[@]}" &
QPID=$!
# Espera activa al marcador; si aparece, termina QEMU de inmediato.
DEADLINE=$((SECONDS + TIMEOUT))
while [ $SECONDS -lt $DEADLINE ]; do
  if [ -n "$MARKER" ] && grep -qF -- "$MARKER" "$LOG" 2>/dev/null; then
    echo "== marcador encontrado: $MARKER"
    kill "$QPID" 2>/dev/null; wait "$QPID" 2>/dev/null
    echo "RESULTADO: PASS"; exit 0
  fi
  kill -0 "$QPID" 2>/dev/null || break
  sleep 0.5
done
kill "$QPID" 2>/dev/null; wait "$QPID" 2>/dev/null

if [ -n "$MARKER" ] && grep -qF -- "$MARKER" "$LOG" 2>/dev/null; then
  echo "RESULTADO: PASS (marcador tras salir QEMU)"; exit 0
fi
echo "== ultimas 40 lineas de consola =="; tail -40 "$LOG"
echo "RESULTADO: FAIL (marcador '$MARKER' no encontrado en ${TIMEOUT}s)"; exit 1
