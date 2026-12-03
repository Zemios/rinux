#!/usr/bin/env bash
# Provisiona el entorno de desarrollo de Rinux. Idempotente.
# Requisitos: WSL2 Ubuntu con sudo sin contraseña para el usuario actual.
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"
# H-05: nada de "src/" en la ruta de la base.
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
RINUX_VDSO="${RINUX_VDSO:-$HOME/linux_vdso}"
VDSO_REV=8af571775a3d3a1df3e84fc9709b9d6b160c771a
RC=0

step() { printf '\n== %s ==\n' "$1"; }
fail() { printf '  [FALTA] %s\n' "$1"; RC=1; }

step "paquetes del sistema"
MISSING=$(for p in qemu-system-x86 gcc make cpio busybox-static xorriso grub-pc-bin; do
  dpkg -s "$p" >/dev/null 2>&1 || echo "$p"; done | tr '\n' ' ')
if [ -n "${MISSING// /}" ]; then
  echo "  instalando: $MISSING"
  sudo -n apt-get update -qq && sudo -n apt-get install -y -qq --no-install-recommends \
    qemu-system-x86 qemu-utils ovmf build-essential pkg-config libssl-dev git curl wget cpio \
    gdb bc flex bison libelf-dev zstd xz-utils python3 dosfstools mtools busybox-static \
    xorriso grub-pc-bin grub-common netcat-openbsd socat ca-certificates unzip file || fail "apt"
else
  echo "  ya instalados"
fi

step "rustup y toolchains"
if [ ! -x "$HOME/.cargo/bin/rustup" ]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable --profile minimal || fail "rustup"
fi
rustup toolchain install nightly --profile minimal --component rust-src,llvm-tools-preview \
  || fail "nightly"
rustup component add rustfmt clippy --toolchain nightly || fail "componentes nightly"

step "base fijada (kernel/base.lock) + parches"
bash "$(dirname "$0")/base.sh" fetch || fail "fetch de la base"
bash "$(dirname "$0")/base.sh" apply || fail "aplicar parches"

step "cargo-osdk"
if [ ! -x "$HOME/.cargo/bin/cargo-osdk" ]; then
  ( cd "$RINUX_BASE" && make install_osdk ) || fail "cargo-osdk"
else
  echo "  ya instalado: $("$HOME/.cargo/bin/cargo-osdk" --version 2>/dev/null || echo "?")"
fi

step "verificacion"
bash "$(dirname "$0")/doctor.sh" || RC=1

echo
[ "$RC" -eq 0 ] && echo "SETUP OK" || echo "SETUP INCOMPLETO"
exit "$RC"
