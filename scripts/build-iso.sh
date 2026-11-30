#!/usr/bin/env bash
# Construye la ISO arrancable de Rinux: kernel ELF + initramfs + GRUB con consola serie.
# Requiere: grub-mkrescue, xorriso, mtools, y un kernel ya compilado.
set -euo pipefail
RINUX_HOME="${RINUX_HOME:-/home/atton/rinux}"
RINUX_BASE="${RINUX_BASE:-/home/atton/src/asterinas}"
OUT="${1:-$RINUX_HOME/build/rinux.iso}"
KERNEL="${KERNEL:-$RINUX_BASE/target/osdk/asterinas-osdk-bin.elf}"
INITRD="${INITRD:-$RINUX_HOME/build/initramfs.cpio.gz}"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

[ -f "$KERNEL" ] || { echo "FALLO: kernel no encontrado: $KERNEL" >&2; exit 2; }
[ -f "$INITRD" ] || { echo "FALLO: initramfs no encontrado: $INITRD" >&2; exit 2; }

mkdir -p "$STAGE/boot/grub"
cp -f "$KERNEL" "$STAGE/boot/kernel.elf"
cp -f "$INITRD" "$STAGE/boot/initramfs.cpio.gz"
cp -f "$RINUX_HOME/boot/grub/grub.cfg" "$STAGE/boot/grub/grub.cfg"

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$STAGE" -- -volid RINUX >/dev/null 2>&1 \
  || { echo "FALLO: grub-mkrescue" >&2; exit 1; }
echo "ISO: $OUT ($(du -h "$OUT" | cut -f1))"
