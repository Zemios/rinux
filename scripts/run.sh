#!/usr/bin/env bash
# Adaptador Rinux -> base técnica. Hoy: Asterinas (pendiente de ratificar en ADR-0001).
# Uso: scripts/run.sh <build|boot|test|lint|clean|image>
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"
export VDSO_LIBRARY_DIR="${VDSO_LIBRARY_DIR:-$HOME/linux_vdso}"
# OJO (H-05): la ruta de la base NO puede contener "src/"; rompe el parser de componentes.
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
RINUX_HOME="${RINUX_HOME:-$HOME/rinux}"
ART="$RINUX_HOME/build"
ISO="$RINUX_BASE/target/osdk/asterinas-osdk-bin.iso"
MARKER="RINUX_BOOT_COMPLETE"

die() { echo "FALLO: $*" >&2; exit 1; }
[ -d "$RINUX_BASE/kernel" ] || die "no existe la base en $RINUX_BASE (ejecuta 'make setup')"

build_initramfs() {
  bash "$RINUX_HOME/scripts/build-initramfs.sh" "$ART/initramfs.cpio.gz" || die "initramfs"
}
build_kernel() {
  ( cd "$RINUX_BASE/kernel" && cargo osdk build --initramfs "$ART/initramfs.cpio.gz" ) \
    || die "compilación"
}

case "${1:-}" in
  build)
    build_initramfs
    build_kernel
    echo "OK: $ISO"
    ;;
  image)
    build_initramfs
    build_kernel
    echo "ISO: $ISO"
    ;;
  boot)
    [ -f "$ISO" ] || { build_initramfs; build_kernel; }
    cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
    bash "$RINUX_HOME/scripts/qemu-boot.sh" --cdrom "$ISO" --marker "$MARKER" \
      --timeout "${BOOT_TIMEOUT:-180}" --memory 4G --cpus 2 --tag rinux-boot \
      --extra "-machine q35" \
      --extra "-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd" \
      --extra "-drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd"
    ;;
  test)
    ( cd "$RINUX_BASE" && cargo test --workspace --exclude asterinas 2>&1 | tail -20 )
    ;;
  lint)
    ( cd "$RINUX_BASE" && cargo fmt --all -- --check ) || die "fmt"
    ( cd "$RINUX_BASE" && cargo clippy --workspace -- -D warnings 2>&1 | tail -20 ) || die "clippy"
    ;;
  clean)
    ( cd "$RINUX_BASE" && cargo clean )
    rm -rf "$ART"
    ;;
  *) die "uso: run.sh <build|boot|test|lint|clean|image>" ;;
esac
