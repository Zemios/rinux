#!/usr/bin/env bash
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"
FAIL=0
ok()   { printf '  [ok]    %s\n' "$1"; }
bad()  { printf '  [FALTA] %s\n' "$1"; FAIL=1; }
warn() { printf '  [aviso] %s\n' "$1"; }
echo "== sistema =="
[ "$(uname -s)" = "Linux" ] && ok "Linux $(uname -r)" || bad "no es Linux (usa WSL2)"
command -v cargo >/dev/null && ok "cargo $(cargo --version | awk '{print $2}')" || bad "cargo"
command -v rustc >/dev/null && ok "rustc $(rustc --version | awk '{print $2}')" || bad "rustc"
rustup component list --toolchain nightly 2>/dev/null | grep -q 'rust-src (installed)' && ok "rust-src" || bad "rust-src (nightly)"
command -v qemu-system-x86_64 >/dev/null && ok "$(qemu-system-x86_64 --version | head -1)" || bad "qemu"
command -v gcc >/dev/null && ok "gcc $(gcc -dumpversion)" || bad "gcc"
command -v cpio >/dev/null && ok "cpio" || bad "cpio"
command -v busybox >/dev/null && ok "busybox" || bad "busybox"
[ -f /bin/busybox ] && file -b /bin/busybox | grep -q 'statically linked' && ok "busybox estático" || warn "busybox no estático"
echo "== rendimiento =="
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then ok "KVM disponible"; else warn "sin /dev/kvm (TCG, lento)"; fi
echo "== disco =="
AVAIL=$(df -BG --output=avail /home/atton | tail -1 | tr -dc '0-9')
[ "${AVAIL:-0}" -gt 20 ] && ok "ext4 con ${AVAIL}G libres" || bad "poco espacio: ${AVAIL}G"
echo "== resultado =="
[ "$FAIL" -eq 0 ] && { echo "  entorno OK"; exit 0; } || { echo "  entorno INCOMPLETO"; exit 1; }
