#!/usr/bin/env bash
# Sirve una peticion HTTP real: python http.server en el invitado sobre virtio-net,
# curl desde el host a traves de hostfwd de QEMU.
set -uo pipefail
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
cd "$RINUX_HOME" || exit 1
W=$(mktemp -d); ROOT="$W/root"
mkdir -p "$ROOT"/{bin,dev,proc,sys,tmp,etc} "$ROOT/lib64" "$ROOT/lib/x86_64-linux-gnu" "$ROOT/usr/lib/x86_64-linux-gnu"

cp -f /bin/busybox "$ROOT/bin/busybox"; chmod 755 "$ROOT/bin/busybox"
for a in sh mount echo sleep cat ls ip ifconfig route timeout wget ping kill; do ln -sf busybox "$ROOT/bin/$a"; done

copy_bin() {
  local src=$1 dst=$2
  [ -e "$src" ] || return 0
  mkdir -p "$ROOT$(dirname "$dst")"
  cp -Lf "$src" "$ROOT$dst" || return 1
  chmod 755 "$ROOT$dst"
  ldd "$src" 2>/dev/null | grep -oE '/[^ ]+\.so[^ ]*' | sort -u | while read -r lib; do
    case "$lib" in */vdso*) continue;; esac
    mkdir -p "$ROOT$(dirname "$lib")"; cp -Lf "$lib" "$ROOT$lib" 2>/dev/null || true
  done
}

copy_bin /usr/bin/python3 /usr/bin/python3
for d in /usr/lib/python3.*; do [ -d "$d" ] && { mkdir -p "$ROOT/usr/lib"; cp -a "$d" "$ROOT/usr/lib/" 2>/dev/null || true; }; done
cp -Lf /lib64/ld-linux-x86-64.so.2 "$ROOT/lib64/ld-linux-x86-64.so.2"
cp -Lf /lib/x86_64-linux-gnu/libc.so.6 "$ROOT/usr/lib/x86_64-linux-gnu/libc.so.6"
cp -Lf /lib/x86_64-linux-gnu/libc.so.6 "$ROOT/lib/x86_64-linux-gnu/libc.so.6"
[ -f /etc/ld.so.cache ] && cp -f /etc/ld.so.cache "$ROOT/etc/ld.so.cache"
cp -f tests/kernel/net-http/init "$ROOT/init"; chmod 755 "$ROOT/init"

( cd "$ROOT" && find . | cpio -o -H newc --quiet | gzip -9 ) > "$W/initramfs.cpio.gz"
echo "initramfs: $(du -h "$W/initramfs.cpio.gz" | cut -f1)"

STAGE=$(mktemp -d); mkdir -p "$STAGE/boot/grub"
cp -f build/kernel.elf "$STAGE/boot/kernel.elf"
cp -f "$W/initramfs.cpio.gz" "$STAGE/boot/initramfs.cpio.gz"
cp -f boot/grub/grub.cfg "$STAGE/boot/grub/grub.cfg"
grub-mkrescue -o "$W/net.iso" "$STAGE" -- -volid RINUX >/dev/null 2>&1
rm -rf "$STAGE"

cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
LOG="$RINUX_HOME/tests/artifacts/net-http.log"; rm -f "$LOG"
timeout 150 qemu-system-x86_64 -m 2G -smp 2 -enable-kvm -cpu host -machine q35 -vga std \
  -display none -monitor none -cdrom "$W/net.iso" -boot d -no-reboot -serial "file:$LOG" \
  -netdev user,id=n0,hostfwd=tcp::18000-:8000 \
  -object filter-dump,id=f1,netdev=n0,file=/home/atton/rinux/tests/artifacts/net-http.pcap \
  -device virtio-net-pci,netdev=n0,disable-legacy=on,disable-modern=off \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd >/dev/null 2>&1 &
QP=$!

echo '== esperando HTTP_SERVER_UP =='
UP=0
for i in $(seq 1 120); do
  grep -q 'HTTP_SERVER_UP' "$LOG" 2>/dev/null && { UP=1; echo "servidor arriba a los ${i}s"; break; }
  kill -0 $QP 2>/dev/null || break
  sleep 1
done

RESP=""; CURL_RC=1
if [ $UP -eq 1 ]; then
  sleep 1
  RESP=$(curl -s --max-time 8 http://127.0.0.1:18000/ 2>&1); CURL_RC=$?
  echo "primer_intento rc=$CURL_RC body=[$RESP]"
  sleep 3
  RESP2=$(curl -s --max-time 8 http://127.0.0.1:18000/ 2>&1); CURL2_RC=$?
  echo "segundo_intento rc=$CURL2_RC body=[$RESP2]"
fi

sleep 1
kill $QP 2>/dev/null; wait $QP 2>/dev/null
rm -rf "$W"

CLEAN=$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$LOG")
echo; echo '== configuracion de red en el invitado =='
echo "$CLEAN" | grep -E '^(link_rc|addr_rc|route_rc|inet |eth0|1: eth0|    link)' | head -8
echo; echo '== respuesta del servidor al host =='
echo "curl_rc=$CURL_RC body=[$RESP]"
echo; echo '== log del servidor dentro del invitado =='
echo "$CLEAN" | grep -iE 'http|GET /|Traceback|Error|refused' | head -10
echo; echo '== syscalls no implementadas =='
echo "$CLEAN" | grep -o 'Unimplemented syscall number: [0-9]*' | sort -u | head

if [ "$CURL_RC" -eq 0 ] && [ "$RESP" = "HTTP_BODY_OK" ]; then echo 'RESULTADO: PASS'; exit 0; fi
if [ "${CURL2_RC:-1}" -eq 0 ] && [ "${RESP2:-}" = "HTTP_BODY_OK" ]; then echo 'RESULTADO: PASS (en el segundo intento)'; exit 0; fi
echo 'RESULTADO: FAIL'; exit 1
