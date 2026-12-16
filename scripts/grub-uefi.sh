#!/usr/bin/env bash
# Optional x86_64 UEFI packager for an unprivileged, relocatable GRUB toolchain.
# Matches the invocation used by cargo-osdk: DIRECTORY -o IMAGE.
set -euo pipefail
if [[ ${1:-} == --version ]]; then exec grub-mkimage --version; fi
if [[ $# != 3 || $2 != -o || $3 != *.iso || ! -f $1/boot/grub/grub.cfg ]]; then
    echo "Usage: grub-uefi.sh DIRECTORY -o IMAGE.iso" >&2
    exit 2
fi
stage=$1
out=$3
work=$(mktemp -d "$(dirname "$out")/esp.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/iso/EFI/BOOT"
cat > "$work/early.cfg" <<'EOF'
search --no-floppy --file --set=root /boot/grub/grub.cfg
set prefix=($root)/boot/grub
EOF
grub-mkimage -O x86_64-efi -d "${RINUX_GRUB_DIR:?Missing GRUB module directory}" \
    -o "$work/BOOTX64.EFI" -p /boot/grub -c "$work/early.cfg" \
    iso9660 part_gpt part_msdos fat search search_fs_file normal configfile \
    serial terminal echo test multiboot2 boot efi_gop all_video
cp "$work/BOOTX64.EFI" "$work/iso/EFI/BOOT/"
esp="$work/iso/efi.img"
mformat -i "$esp" -C -T 16384 ::
mmd -i "$esp" ::/EFI ::/EFI/BOOT
mcopy -i "$esp" "$work/BOOTX64.EFI" ::/EFI/BOOT/BOOTX64.EFI
xorriso -as mkisofs -R -V RINUX -o "$out" -e efi.img -no-emul-boot \
    "$stage" "$work/iso"
