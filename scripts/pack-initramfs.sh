#!/usr/bin/env bash
# Package a disposable staging tree. Do not pass a checkout or a system directory.
set -euo pipefail
export LC_ALL=C TZ=UTC
umask 022

if [[ $# != 2 ]]; then
    echo "Usage: pack-initramfs.sh STAGING_ROOT ARCHIVE.cpio.gz" >&2
    exit 2
fi
root=$(realpath -e -- "$1")
out=$(realpath -m -- "$2")
epoch=${SOURCE_DATE_EPOCH:-0}
if [[ ! -f $root/init || ! -d $root/bin || ! -d $root/proc || $root == / || $out == "$root/"* ]]; then
    echo "Expected a staged initramfs and an output path outside it" >&2
    exit 2
fi
if [[ ! $epoch =~ ^[0-9]{1,10}$ ]] || (( 10#$epoch > 4294967295 )); then
    echo "SOURCE_DATE_EPOCH must fit the newc unsigned timestamp" >&2
    exit 2
fi

mkdir -p "$(dirname "$out")"
archive=$(mktemp "$(dirname "$out")/.initramfs.XXXXXXXX")
trap 'rm -f -- "$archive"' EXIT
# Directory modes and archive ownership cannot depend on the caller's umask.
find "$root" -type d -exec chmod 0755 -- {} +
if [[ -d "$root/tmp" && ! -L "$root/tmp" ]]; then chmod 1777 "$root/tmp"; fi
find "$root" -exec touch -h -d "@$epoch" -- {} +
(
    cd "$root"
    find . -print0 | sort -z | cpio --null -o -H newc --reproducible --owner=0:0 --quiet | gzip -n -3
) > "$archive"
chmod 0644 "$archive"
mv -f -- "$archive" "$out"
