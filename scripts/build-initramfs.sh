#!/usr/bin/env bash
# Construye un initramfs mínimo con busybox estático. Sin Nix, sin Docker.
set -euo pipefail
ROOT=/home/atton/rinux/boot/initramfs
OUT=${1:-/home/atton/rinux/build/initramfs.cpio.gz}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK"/{bin,dev,proc,sys,tmp,etc}
cp -f /bin/busybox "$WORK/bin/busybox"
chmod 755 "$WORK/bin/busybox"
for applet in sh ls cat mount umount echo uname sleep poweroff reboot ps mkdir grep wc; do
  ln -sf busybox "$WORK/bin/$applet"
done
cp -f "$ROOT/init" "$WORK/init"
chmod 755 "$WORK/init"

mkdir -p "$(dirname "$OUT")"
( cd "$WORK" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$OUT"
echo "initramfs: $OUT ($(du -h "$OUT" | cut -f1))"
