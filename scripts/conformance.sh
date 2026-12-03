#!/usr/bin/env bash
# Prueba de conformidad diferencial: ejecuta el mismo binario estatico en Linux
# (referencia) y en Rinux (QEMU), y compara resultado por prueba.
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
SRC="$RINUX_HOME/tests/conformance/syscalls.c"
BIN="$RINUX_HOME/build/conformance"
EVID="$RINUX_HOME/tests/evidence"
cd "$RINUX_HOME" || exit 1

echo "== 1. compilar (estatico) =="
gcc -static -O2 -o "$BIN" "$SRC" || { echo "FALLO: compilacion"; exit 1; }
file -b "$BIN" | cut -c1-60

echo "== 2. referencia en Linux (host) =="
mkdir -p /tmp
HOST_OUT=$(mktemp)
"$BIN" > "$HOST_OUT" 2>&1 || true
HOST_PASS=$(grep -c " PASS$" "$HOST_OUT" || true)
HOST_FAIL=$(grep -c " FAIL$" "$HOST_OUT" || true)
echo "  host: pass=$HOST_PASS fail=$HOST_FAIL"

echo "== 3. ejecutar en Rinux =="
W=$(mktemp -d)
mkdir -p "$W/root"/{bin,dev,proc,sys,tmp}
cp -f /bin/busybox "$W/root/bin/busybox"; chmod 755 "$W/root/bin/busybox"
for a in sh mount echo cat ls; do ln -sf busybox "$W/root/bin/$a"; done
cp -f "$BIN" "$W/root/conformance"; chmod 755 "$W/root/conformance"
cat > "$W/root/init" <<'EOF'
#!/bin/sh
mount -t proc proc /proc
mount -t devtmpfs devtmpfs /dev
mount -t tmpfs tmpfs /tmp
echo GUEST_START
/conformance
echo "GUEST_EXIT=$?"
EOF
chmod 755 "$W/root/init"
( cd "$W/root" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$W/i.cpio.gz"

STAGE=$(mktemp -d); mkdir -p "$STAGE/boot/grub"
cp -f build/kernel.elf "$STAGE/boot/kernel.elf"
cp -f "$W/i.cpio.gz" "$STAGE/boot/initramfs.cpio.gz"
cp -f boot/grub/grub.cfg "$STAGE/boot/grub/grub.cfg"
grub-mkrescue -o "$W/c.iso" "$STAGE" -- -volid RINUX >/dev/null 2>&1
rm -rf "$STAGE"

cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
LOG="$RINUX_HOME/tests/artifacts/conformance.log"; rm -f "$LOG"
timeout 120 qemu-system-x86_64 -m 2G -smp 2 -enable-kvm -cpu host -machine q35 -vga std \
  -display none -monitor none -cdrom "$W/c.iso" -boot d -no-reboot -serial "file:$LOG" \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!
for i in $(seq 1 110); do
  grep -q "CONFORMANCE_END" "$LOG" 2>/dev/null && break
  kill -0 $QP 2>/dev/null || break
  sleep 1
done
kill $QP 2>/dev/null; wait $QP 2>/dev/null
rm -rf "$W"

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$LOG")
GUEST_OUT=$(mktemp)
echo "$CLEAN" | grep -E "^TEST |^RESULT |^GUEST_EXIT" | tr -d '\r' > "$GUEST_OUT"

echo "== 4. comparacion =="
printf "%-18s %-8s %-8s %s\n" "PRUEBA" "LINUX" "RINUX" "VEREDICTO"
DIVERGE=0
for name in $(grep -oE "^TEST [a-z0-9_]+" "$HOST_OUT" | awk '{print $2}'); do
  h=$(grep -E "^TEST $name " "$HOST_OUT" | awk '{print $3}' | tr -d '\r')
  g=$(grep -E "^TEST $name " "$GUEST_OUT" | awk '{print $3}' | tr -d '\r')
  g=${g:-MISSING}
  if [ "$h" = "$g" ]; then v="igual"; else v="DIVERGE"; DIVERGE=$((DIVERGE+1)); fi
  printf "%-18s %-8s %-8s %s\n" "$name" "$h" "$g" "$v"
done

GUEST_RESULT=$(grep "^RESULT " "$GUEST_OUT" | head -1)
GUEST_EXIT=$(grep "^GUEST_EXIT" "$GUEST_OUT" | head -1)
echo
echo "host:  $(grep '^RESULT ' "$HOST_OUT" | head -1)"
echo "rinux: ${GUEST_RESULT:-<sin resumen>}  ${GUEST_EXIT:-}"
echo "pruebas que divergen: $DIVERGE"

mkdir -p "$EVID"
REPORT="$EVID/conformance-$(date +%Y%m%d-%H%M).txt"
{
  echo "# Conformidad diferencial (host Linux vs Rinux en QEMU)"
  echo "# fecha: $(date -Iseconds)"
  echo "# kernel: $(git -C "$RINUX_HOME" log --oneline -1 2>/dev/null)"
  echo
  echo "== LINUX (host) =="; cat "$HOST_OUT"
  echo; echo "== RINUX (QEMU) =="; cat "$GUEST_OUT"
} > "$REPORT"
rm -f "$HOST_OUT" "$GUEST_OUT"
echo "informe: $REPORT"

[ "$DIVERGE" -eq 0 ] && { echo "CONFORMIDAD: sin divergencias"; exit 0; }
echo "CONFORMIDAD: $DIVERGE divergencia(s)"; exit 1
