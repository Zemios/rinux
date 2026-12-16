#!/usr/bin/env bash
# Arranque verificable en QEMU. Devuelve 0 solo si el marcador aparece en la consola serie.
#   scripts/qemu-boot.sh --kernel <img> [--initrd <img>] --marker "TEXT"
#   scripts/qemu-boot.sh --cdrom <iso> --marker "TEXT"
set -uo pipefail
KERNEL=""; INITRD=""; CDROM=""; APPEND="console=ttyS0"; MARKER=""; TIMEOUT=120
MEM="2G"; CPUS="2"; LOG_DIR="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}/tests/artifacts"; TAG="boot"; EXTRA=()

while [ $# -gt 0 ]; do
  case "$1" in
    --kernel) KERNEL="$2"; shift 2;;
    --initrd) INITRD="$2"; shift 2;;
    --cdrom) CDROM="$2"; shift 2;;
    --append) APPEND="$2"; shift 2;;
    --marker) MARKER="$2"; shift 2;;
    --timeout) TIMEOUT="$2"; shift 2;;
    --memory) MEM="$2"; shift 2;;
    --cpus) CPUS="$2"; shift 2;;
    --tag) TAG="$2"; shift 2;;
    --extra) EXTRA+=("$2"); shift 2;;
    -h|--help) sed -n '2,4p' "$0"; exit 0;;
    *) echo "argumento desconocido: $1" >&2; exit 2;;
  esac
done

mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$TAG-$(date +%Y%m%d-%H%M%S).log"

ACCEL=()
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then ACCEL=(-enable-kvm -cpu host); else echo "AVISO: sin KVM, TCG (lento)" >&2; ACCEL=(-cpu max); fi

ARGS=(-nographic -no-reboot -m "$MEM" -smp "$CPUS" "${ACCEL[@]}"
      -serial "file:$LOG" -display none -monitor none)
if [ -n "$CDROM" ]; then
  # Con ISO manda la cmdline de GRUB: -append no es valido aqui.
  [ -f "$CDROM" ] || { echo "FALLO: no existe $CDROM" >&2; exit 2; }
  ARGS+=(-cdrom "$CDROM" -boot d)
else
  [ -f "$KERNEL" ] || { echo "FALLO: no existe el kernel $KERNEL" >&2; exit 2; }
  ARGS+=(-kernel "$KERNEL" -append "$APPEND")
  [ -n "$INITRD" ] && [ "$INITRD" != "none" ] && ARGS+=(-initrd "$INITRD")
fi
# --extra admite varios tokens en un solo argumento ("-machine q35 -smp 4")
for e in "${EXTRA[@]:-}"; do
  read -r -a parts <<< "$e"
  ARGS+=("${parts[@]}")
done

echo "== qemu: ${ARGS[*]}"
echo "== log: $LOG"

timeout --foreground -k 5 "$TIMEOUT" qemu-system-x86_64 "${ARGS[@]}" &
QPID=$!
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
  echo "RESULTADO: PASS"; exit 0
fi
echo "== ultimas 40 lineas =="; tail -40 "$LOG" 2>/dev/null
echo "RESULTADO: FAIL"; exit 1
