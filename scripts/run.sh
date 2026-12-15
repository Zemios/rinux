#!/usr/bin/env bash
# Adaptador Rinux -> base técnica (Asterinas). Punto único de build/arranque.
# Uso: scripts/run.sh <build|image|boot|test|lint|clean>
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"

# H-05: el parche 0001 corrige el tratamiento de rutas que contienen "src/".
RINUX_BASE="${RINUX_BASE:-$HOME/asterinas}"
export RINUX_HOME="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
export VDSO_LIBRARY_DIR="${VDSO_LIBRARY_DIR:-$HOME/linux_vdso}"

ART="$RINUX_HOME/build"
ELF_SRC="$RINUX_BASE/target/osdk/asterinas-osdk-bin.elf"
KERNEL="$ART/kernel.elf"
INITRD="$ART/initramfs.cpio.gz"
ISO="$ART/rinux.iso"
MARKER="RINUX_BOOT_COMPLETE"

die() { echo "FALLO: $*" >&2; exit 1; }
[ -d "$RINUX_BASE/kernel" ] || die "no existe la base en $RINUX_BASE (ejecuta 'make setup')"

build_initramfs() { bash "$RINUX_HOME/scripts/build-initramfs.sh" "$INITRD" || die "initramfs"; }

build_kernel() {
  local -a args=()
  if [[ -n ${RINUX_GRUB_DIR:-} ]]; then
    args+=(--grub-mkrescue "$RINUX_HOME/scripts/grub-uefi.sh")
  fi
  ( cd "$RINUX_BASE/kernel" && cargo osdk build "${args[@]}" ) || die "compilación del kernel"
  [ -f "$ELF_SRC" ] || die "no se generó $ELF_SRC"
  mkdir -p "$ART"
  cp -f "$ELF_SRC" "$KERNEL" || die "copiar kernel"
  # Sin debug_info: el ELF pasa de ~159 MB a ~41 MB y GRUB lo carga mucho más rápido.
  strip --strip-debug "$KERNEL" 2>/dev/null || true
}

build_image() {
  [ -f "$KERNEL" ] || build_kernel
  [ -f "$INITRD" ] || build_initramfs
  bash "$RINUX_HOME/scripts/build-iso.sh" "$ISO" || die "ISO"
}

case "${1:-}" in
  build) build_initramfs; build_kernel; echo "OK: $KERNEL + $INITRD" ;;
  image) build_initramfs; build_image; echo "OK: $ISO" ;;
  boot)
    build_image
    cp -f /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd || die "OVMF_VARS"
    bash "$RINUX_HOME/scripts/qemu-boot.sh" --cdrom "$ISO" --marker "$MARKER" \
      --timeout "${BOOT_TIMEOUT:-150}" --memory "${BOOT_MEM:-2G}" --cpus "${BOOT_CPUS:-2}" \
      --tag rinux-boot \
      --extra "-machine q35 -vga std" \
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
  clean) ( cd "$RINUX_BASE" && cargo clean ); rm -rf "$ART" ;;
  *) die "uso: run.sh <build|image|boot|test|lint|clean>" ;;
esac
