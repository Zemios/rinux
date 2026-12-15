#!/usr/bin/env bash
# Construye un initramfs minimo con busybox estatico. Sin Nix, sin Docker.
# RINUX_INIT_MODE=stability|shell  (por defecto stability)
set -euo pipefail
RINUX_HOME="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
ROOT="$RINUX_HOME/boot/initramfs"
OUT="${1:-$RINUX_HOME/build/initramfs.cpio.gz}"
MODE=${RINUX_INIT_MODE:-stability}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK"/{bin,dev,proc,sys,tmp,etc}
echo "$MODE" > "$WORK/etc/rinux-mode"
cp -f "${RINUX_BUSYBOX:-/bin/busybox}" "$WORK/bin/busybox"
chmod 755 "$WORK/bin/busybox"
for applet in sh ls cat mount umount echo uname sleep poweroff reboot ps mkdir grep wc readlink id; do
  ln -sf busybox "$WORK/bin/$applet"
done
cp -f "$ROOT/init" "$WORK/init"
chmod 755 "$WORK/init"

mkdir -p "$(dirname "$OUT")"
( cd "$WORK" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$OUT"
echo "initramfs: $OUT ($(du -h "$OUT" | cut -f1), modo=$MODE)"
