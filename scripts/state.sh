#!/usr/bin/env bash
# Resumen del estado verificable actual.
set -uo pipefail
cd /home/atton/rinux
echo "== repo =="
git log --oneline -3
git status --porcelain | head -5
echo "== artefactos =="
ls -lh build/*.cpio.gz 2>/dev/null || echo "  initramfs: no construido"
ls -lh /home/atton/src/asterinas/target/osdk/*.iso 2>/dev/null | awk '{print "  ISO:", $5, $9}' || echo "  ISO: no construida"
echo "== últimos arranques =="
ls -t tests/artifacts/*.log 2>/dev/null | head -3 | while read -r f; do
  printf '  %s  %s\n' "$(basename "$f")" "$(grep -c 'RINUX_BOOT_COMPLETE' "$f" 2>/dev/null || echo 0) marcador(es)"
done
