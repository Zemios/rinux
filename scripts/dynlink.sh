#!/usr/bin/env bash
# Prueba de enlazado dinamico glibc: copia binarios reales del host con TODAS
# sus dependencias (segun ldd) al initramfs y registra que funciona y que no.
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
cd "$RINUX_HOME" || exit 1
W=$(mktemp -d); ROOT="$W/root"
mkdir -p "$ROOT"/{bin,dev,proc,sys,tmp,etc} "$ROOT/lib64" "$ROOT/lib/x86_64-linux-gnu" "$ROOT/usr/lib/x86_64-linux-gnu"

cp -f /bin/busybox "$ROOT/bin/busybox"; chmod 755 "$ROOT/bin/busybox"
for a in sh mount echo sleep cat ls readlink; do ln -sf busybox "$ROOT/bin/$a"; done

copy_bin() {
  local src=$1 dst=$2
  [ -e "$src" ] || { echo "  skip $src (no existe)"; return 0; }
  mkdir -p "$ROOT$(dirname "$dst")"
  cp -Lf "$src" "$ROOT$dst" || return 1
  chmod 755 "$ROOT$dst"
  # dependencias segun ldd
  ldd "$src" 2>/dev/null | grep -oE '/[^ ]+\.so[^ ]*' | sort -u | while read -r lib; do
    case "$lib" in */vdso*) continue;; esac
    mkdir -p "$ROOT$(dirname "$lib")"
    cp -Lf "$lib" "$ROOT$lib" 2>/dev/null || true
  done
}

echo '== copiando binarios dinamicos =='
copy_bin /bin/true /bin/true
copy_bin /bin/echo /bin/echo-dyn
copy_bin /bin/dash /bin/dash
copy_bin /usr/bin/python3 /usr/bin/python3
copy_bin /usr/bin/git /usr/bin/git

# stdlib de Python (si existe): permite distinguir "falta stdlib" de "fallo del kernel"
for d in /usr/lib/python3.*; do
  [ -d "$d" ] || continue
  mkdir -p "$ROOT/usr/lib"
  cp -a "$d" "$ROOT/usr/lib/" 2>/dev/null || true
done

# el loader siempre
cp -Lf /lib64/ld-linux-x86-64.so.2 "$ROOT/lib64/ld-linux-x86-64.so.2"
cp -Lf /lib/x86_64-linux-gnu/libc.so.6 "$ROOT/lib/x86_64-linux-gnu/libc.so.6"
cp -Lf /lib/x86_64-linux-gnu/libc.so.6 "$ROOT/usr/lib/x86_64-linux-gnu/libc.so.6"
[ -f /etc/ld.so.cache ] && cp -f /etc/ld.so.cache "$ROOT/etc/ld.so.cache"

cp -f tests/kernel/dynamic-glibc/init "$ROOT/init"; chmod 755 "$ROOT/init"

echo "== tamano del initramfs raiz: $(du -sh "$ROOT" | cut -f1) =="
( cd "$ROOT" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$W/initramfs.cpio.gz"
echo "== cpio: $(du -h "$W/initramfs.cpio.gz" | cut -f1) =="

STAGE=$(mktemp -d); mkdir -p "$STAGE/boot/grub"
cp -f build/kernel.elf "$STAGE/boot/kernel.elf"
cp -f "$W/initramfs.cpio.gz" "$STAGE/boot/initramfs.cpio.gz"
cp -f boot/grub/grub.cfg "$STAGE/boot/grub/grub.cfg"
grub-mkrescue -o "$W/dyn.iso" "$STAGE" -- -volid RINUX >/dev/null 2>&1
rm -rf "$STAGE"

cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
LOG="$RINUX_HOME/tests/artifacts/dynlink.log"; rm -f "$LOG"
timeout 120 qemu-system-x86_64 -m 2G -smp 2 -enable-kvm -cpu host -machine q35 -vga std \
  -display none -monitor none -cdrom "$W/dyn.iso" -boot d -no-reboot -serial "file:$LOG" \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!
for i in $(seq 1 110); do grep -q 'DYNLINK_END' "$LOG" 2>/dev/null && break; kill -0 $QP 2>/dev/null || break; sleep 1; done
kill $QP 2>/dev/null; wait $QP 2>/dev/null
rm -rf "$W"

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$LOG")
echo; echo '== salida del invitado =='
echo "$CLEAN" | grep -E '^(==|rc=|DYNAMIC_COREUTILS|DASH_OK|dash_pid|PYTHON_OK|python3 no|DYNLINK_)' | head -30
echo; echo '== errores del loader / libs =='
echo "$CLEAN" | grep -iE 'error while loading|cannot open shared|not found|symbol' | head -10
echo; echo '== syscalls no implementadas =='
echo "$CLEAN" | grep -o 'Unimplemented syscall number: [0-9]*' | sort -u | head
