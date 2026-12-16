#!/usr/bin/env bash
# Check the actual initramfs builder, not a separately generated fixture.
set -euo pipefail
root="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
mkdir -p "$root/build"
tmp=$(mktemp -d "$root/build/initramfs-check.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
builder="$root/scripts/build-initramfs.sh"

(
    umask 077
    SOURCE_DATE_EPOCH=1234567890 RINUX_INIT_MODE=stability bash "$builder" "$tmp/a/initramfs.cpio.gz"
)
sleep 1
(
    umask 002
    SOURCE_DATE_EPOCH=1234567890 RINUX_INIT_MODE=stability bash "$builder" "$tmp/b/initramfs.cpio.gz"
)
cmp "$tmp/a/initramfs.cpio.gz" "$tmp/b/initramfs.cpio.gz"
SOURCE_DATE_EPOCH=1234567890 RINUX_INIT_MODE=shell bash "$builder" "$tmp/b/shell.cpio.gz"
if cmp -s "$tmp/a/initramfs.cpio.gz" "$tmp/b/shell.cpio.gz"; then
    echo "FAIL: a different mode produced identical bytes" >&2
    exit 1
fi
for pair in a/initramfs.cpio.gz:stability b/initramfs.cpio.gz:stability b/shell.cpio.gz:shell; do
    path="${pair%:*}"; mode="${pair#*:}"
    gzip -t "$tmp/$path"
    value=$(gzip -dc "$tmp/$path" | cpio -i --quiet --to-stdout etc/rinux-mode)
    [[ "$value" == "$mode" ]]
done
if SOURCE_DATE_EPOCH=invalid bash "$builder" "$tmp/a/initramfs.cpio.gz" >"$tmp/error.log" 2>&1; then
    echo "FAIL: invalid SOURCE_DATE_EPOCH was accepted" >&2
    exit 1
fi
grep -Fq 'SOURCE_DATE_EPOCH must fit' "$tmp/error.log"
cmp "$tmp/a/initramfs.cpio.gz" "$tmp/b/initramfs.cpio.gz"
echo "PASS: same initramfs bytes across time, path and umask; different shell mode"
( cd "$tmp" && sha256sum a/initramfs.cpio.gz b/initramfs.cpio.gz b/shell.cpio.gz )
