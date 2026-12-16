#!/usr/bin/env bash
# Check the selected checkout and the toolchain pinned by its kernel base.
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"
ROOT="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
BASE="${RINUX_BASE:-$HOME/asterinas}"
OVMF="${RINUX_OVMF_DIR:-/usr/share/OVMF}"
BUSYBOX="${RINUX_BUSYBOX:-/bin/busybox}"
profile="${1:-build}"
case "$profile" in
  build|--verify|--extended) ;;
  *) echo "Usage: scripts/doctor.sh [--verify|--extended]" >&2; exit 2 ;;
esac
FAIL=0
ok()   { printf '  [ok]    %s\n' "$1"; }
bad()  { printf '  [FALTA] %s\n' "$1"; FAIL=1; }
warn() { printf '  [aviso] %s\n' "$1"; }

echo "== sistema =="
if [[ $(uname -s) == Linux && $(uname -m) == x86_64 ]]; then
  ok "Linux $(uname -r) x86_64"
else
  bad "Linux x86_64 required"
fi
toolchain="$BASE/rust-toolchain.toml"
if [[ -f $toolchain ]]; then
  channel=$(sed -n 's/^channel *= *"\([^"]*\)"/\1/p' "$toolchain")
  if [[ -n $channel ]] && sysroot=$(rustc "+$channel" --print sysroot 2>/dev/null) &&
     [[ -d "$sysroot/lib/rustlib/src/rust/library" ]]; then
    ok "$channel + rust-src"
  else
    bad "rust-src for ${channel:-unknown toolchain}"
  fi
else
  bad "missing $toolchain (make setup)"
fi
tools=(cargo cargo-osdk python3 gcc make cpio gzip file qemu-system-x86_64 xorriso
       mformat mcopy realpath find sort touch)
if [[ $profile != build ]]; then tools+=(curl ldd); fi
if [[ -n ${RINUX_GRUB_DIR:-} ]]; then
  tools+=(grub-mkimage mmd)
  [[ -f "$RINUX_GRUB_DIR/multiboot2.mod" ]] || bad "$RINUX_GRUB_DIR/multiboot2.mod"
else
  tools+=(grub-mkrescue)
fi
for tool in "${tools[@]}"; do
  if command -v "$tool" >/dev/null; then ok "$tool"; else bad "$tool"; fi
done
if command -v cpio >/dev/null; then
  help=$(LC_ALL=C cpio --help)
  [[ $help == *--reproducible* ]] || bad "GNU cpio with --reproducible"
fi
if [[ $profile != build ]]; then
  for binary in /usr/bin/python3 /usr/bin/git /bin/true /bin/echo /bin/dash; do
    if [[ -x "$binary" ]]; then ok "$binary"; else bad "$binary"; fi
  done
  if command -v gcc >/dev/null; then
    libc=$(gcc -print-file-name=libc.a)
    if [[ -f $libc ]]; then ok "static libc"; else bad "static libc required by native reference"; fi
  fi
fi
if [[ -x $BUSYBOX ]] && LC_ALL=C file -Lb "$BUSYBOX" | grep -Eq 'static(ally linked|-pie linked)'; then
  ok "$BUSYBOX (static)"
  if [[ $profile != build ]]; then
    applets=$(LC_ALL=C "$BUSYBOX" --list)
    needed=(sh mount sleep cat readlink timeout ip ifconfig grep)
    if [[ $profile == --extended ]]; then needed+=(chmod cmp dd ls mkdir mke2fs mv stat sync truncate umount); fi
    for name in "${needed[@]}"; do
      grep -Fxq -- "$name" <<< "$applets" || bad "BusyBox applet $name"
    done
  fi
else
  bad "static BusyBox: $BUSYBOX"
fi
for firmware in "$OVMF"/OVMF_{CODE,VARS}_4M.fd; do
  if [[ -r $firmware ]]; then ok "$firmware"; else bad "$firmware"; fi
done

echo "== recursos =="
case ${RINUX_ACCEL:-auto} in
  tcg) ok "TCG" ;;
  kvm|auto)
    if [[ -r /dev/kvm && -w /dev/kvm ]]; then ok "KVM"
    elif [[ ${RINUX_ACCEL:-auto} == kvm ]]; then bad "KVM requested but inaccessible"
    else warn "sin KVM, se usará TCG"; fi ;;
  *) bad "RINUX_ACCEL must be auto, kvm or tcg" ;;
esac
avail=$(df -BG --output=avail "$ROOT" | tail -1 | tr -dc '0-9')
if [[ -z $avail || $avail -le 1 ]]; then bad "insufficient disk space"
elif [[ $avail -lt 20 ]]; then warn "${avail}G libres, se recomiendan 20G para una compilación limpia"
else ok "${avail}G libres"; fi

if [[ $FAIL -eq 0 ]]; then echo "  entorno OK"; else echo "  entorno INCOMPLETO"; fi
exit "$FAIL"
