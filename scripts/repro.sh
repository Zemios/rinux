#!/usr/bin/env bash
# Ejecuta un caso de reproducción de kernel y compara con el comportamiento de Linux.
#   scripts/repro.sh procfs-sleep
# Código de salida: 0 si el caso se comporta como Linux, 1 si reproduce el bug.
set -uo pipefail
CASE="${1:-procfs-sleep}"
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
CASE_DIR="$RINUX_HOME/tests/kernel/$CASE"
OUT="$RINUX_HOME/tests/artifacts/repro-$CASE.log"
MARKER="REPRO_SURVIVED"

[ -f "$CASE_DIR/init" ] || { echo "FALLO: no existe el caso $CASE" >&2; exit 2; }
[ -f "$RINUX_HOME/build/kernel.elf" ] || { echo "FALLO: ejecuta 'make build' primero" >&2; exit 2; }

WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK"/{bin,dev,proc,sys,tmp,etc}
cp -f /bin/busybox "$WORK/bin/busybox"; chmod 755 "$WORK/bin/busybox"
for a in sh mount echo sleep cat ls ip ifconfig route timeout readlink; do ln -sf busybox "$WORK/bin/$a"; done
cp -f "$CASE_DIR/init" "$WORK/init"; chmod 755 "$WORK/init"
( cd "$WORK" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$WORK/initramfs.cpio.gz"

STAGE=$(mktemp -d); mkdir -p "$STAGE/boot/grub"
cp -f "$RINUX_HOME/build/kernel.elf" "$STAGE/boot/kernel.elf"
cp -f "$WORK/initramfs.cpio.gz" "$STAGE/boot/initramfs.cpio.gz"
cp -f "$RINUX_HOME/boot/grub/grub.cfg" "$STAGE/boot/grub/grub.cfg"
grub-mkrescue -o "$WORK/repro.iso" "$STAGE" -- -volid RINUX >/dev/null 2>&1
rm -rf "$STAGE" "$WORK/initramfs.cpio.gz"

cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
rm -f "$OUT"
timeout 60 qemu-system-x86_64 -m 2G -smp 1 -enable-kvm -cpu host -machine q35 -vga std \
    -netdev user,id=n0 -device virtio-net-pci,netdev=n0,disable-legacy=on,disable-modern=off \
  -display none -monitor none -cdrom "$WORK/repro.iso" -boot d -no-reboot -serial "file:$OUT" \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!
for _ in $(seq 1 55); do
  grep -q "$MARKER" "$OUT" 2>/dev/null && break
  kill -0 $QP 2>/dev/null || break
  sleep 1
done
kill $QP 2>/dev/null; wait $QP 2>/dev/null

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$OUT")
RUNS=$(echo "$CLEAN" | grep -c "REPRO_START")
echo "caso:      $CASE"
echo "inits:     $RUNS (1 = sano)"
echo "marcador:  $(echo "$CLEAN" | grep -c "$MARKER")"
echo "log:       $OUT"
if echo "$CLEAN" | grep -q "$MARKER" && [ "$RUNS" -le 1 ]; then
  echo "RESULTADO: PASS (se comporta como Linux)"; exit 0
fi
echo "RESULTADO: FAIL (bug presente, ver tests/kernel/$CASE/README.md)"; exit 1
