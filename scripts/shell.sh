#!/usr/bin/env bash
# Arranca Rinux en QEMU con una shell interactiva en esta terminal.
# Uso: make shell   (Ctrl-A X para salir de QEMU)
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
cd "$RINUX_HOME" || exit 1

[ -f build/kernel.elf ] || { echo "FALLO: ejecuta 'make build' primero" >&2; exit 2; }

echo "== initramfs (modo shell) =="
RINUX_INIT_MODE=shell bash scripts/build-initramfs.sh build/initramfs.cpio.gz

STAGE=$(mktemp -d)
mkdir -p "$STAGE/boot/grub"
cp -f build/kernel.elf "$STAGE/boot/kernel.elf"
cp -f build/initramfs.cpio.gz "$STAGE/boot/initramfs.cpio.gz"
# loglevel=warn: en modo shell el kernel no debe inundar la terminal con cada syscall
sed 's/loglevel=info/loglevel=warn/' boot/grub/grub.cfg > "$STAGE/boot/grub/grub.cfg"
grub-mkrescue -o build/rinux-shell.iso "$STAGE" -- -volid RINUX >/dev/null 2>&1
rm -rf "$STAGE"

cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
echo "== arrancando Rinux =="
exec qemu-system-x86_64 -m 2G -smp 2 -enable-kvm -cpu host -machine q35 -vga std \
  -nographic -monitor none -cdrom build/rinux-shell.iso -boot d -no-reboot \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd
