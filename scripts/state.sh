#!/usr/bin/env bash
# Summarize just this checkout. Only a successful runner certifies a whole run.
set -euo pipefail
cd "${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
echo "== repo =="
git log --oneline -3
git status --porcelain
echo "== artefactos locales =="
for file in build/{kernel.elf,initramfs.cpio.gz,rinux.iso}; do
    if [[ -f $file ]]; then sha256sum "$file"; else echo "  falta $file"; fi
done
echo "== últimas trazas, no un resultado de CI =="
python3 -B - <<'PY'
from pathlib import Path
from scripts.check_results import BOOT_RECORDS, EXPECTED, validate

reference = ("reference", "threads-reference")
for name in (*reference, *BOOT_RECORDS, "conformance", "shell-smoke", *EXPECTED):
    artifacts = Path("tests/artifacts")
    runs = artifacts.glob(f"storage-smoke.*/{name}" if name.startswith("storage-") else f"{name}.*")
    run = max((path for path in runs if path.is_dir()), key=lambda path: path.stat().st_mtime, default=None)
    if run is None:
        print(f"{name}: sin ejecutar")
        continue
    try:
        log = run / ("linux.log" if name in reference else "serial.log")
        validate(log.read_bytes().decode("utf-8", errors="replace"), name)
        message = "traza completa"
    except (OSError, ValueError):
        message = "sin traza válida o en curso"
    print(f"{run}: {message}")
PY
