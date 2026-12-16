#!/usr/bin/env bash
# Construye la ISO arrancable de Rinux: kernel ELF + initramfs + GRUB con consola serie.
# Requiere: grub-mkrescue, xorriso, mtools, y un kernel ya compilado.
set -euo pipefail
RINUX_HOME="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
OUT="${1:-$RINUX_HOME/build/rinux.iso}"
KERNEL="${KERNEL:-$RINUX_HOME/build/kernel.elf}"
INITRD="${INITRD:-$RINUX_HOME/build/initramfs.cpio.gz}"
mkdir -p "$RINUX_HOME/build"
STAGE=$(mktemp -d "$RINUX_HOME/build/iso.XXXXXXXX")
trap 'rm -rf "$STAGE"' EXIT

[ -f "$KERNEL" ] || { echo "FALLO: kernel no encontrado: $KERNEL" >&2; exit 2; }
[ -f "$INITRD" ] || { echo "FALLO: initramfs no encontrado: $INITRD" >&2; exit 2; }

mkdir -p "$STAGE/boot/grub"
cp -f "$KERNEL" "$STAGE/boot/kernel.elf"
cp -f "$INITRD" "$STAGE/boot/initramfs.cpio.gz"
case ${RINUX_BOOT_LOGLEVEL:-info} in
  info) cp -f "$RINUX_HOME/boot/grub/grub.cfg" "$STAGE/boot/grub/grub.cfg" ;;
  warn) sed 's/loglevel=info/loglevel=warn/' "$RINUX_HOME/boot/grub/grub.cfg" > "$STAGE/boot/grub/grub.cfg" ;;
  *) echo "Unsupported RINUX_BOOT_LOGLEVEL" >&2; exit 2 ;;
esac

mkdir -p "$(dirname "$OUT")"
if [[ -n ${RINUX_GRUB_DIR:-} ]]; then
  "$RINUX_HOME/scripts/grub-uefi.sh" "$STAGE" -o "$OUT"
else
  grub-mkrescue -o "$OUT" "$STAGE" -- -volid RINUX
fi
echo "ISO: $OUT ($(du -h "$OUT" | cut -f1))"
