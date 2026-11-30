#!/usr/bin/env bash
# Inventario de unsafe: exige comentario // SAFETY: (AGENTS.md §2.3).
set -uo pipefail
cd /home/atton/rinux
ROOTS="${RINUX_SRC_ROOTS:-kernel architecture drivers compatibility filesystem networking security boot}"
MISSING=0
echo "== bloques unsafe por modulo =="
for d in $ROOTS; do
  [ -d "$d" ] || continue
  n=$(grep -rn --include='*.rs' -E '^\s*unsafe\s*\{' "$d" 2>/dev/null | wc -l)
  [ "$n" -gt 0 ] && printf '  %-16s %s\n' "$d" "$n"
done
while IFS= read -r hit; do
  f=${hit%%:*}; rest=${hit#*:}; ln=${rest%%:*}
  start=$((ln>2 ? ln-2 : 1))
  sed -n "${start},${ln}p" "$f" | grep -qi 'SAFETY' || { echo "  SIN JUSTIFICAR $f:$ln"; MISSING=$((MISSING+1)); }
done < <(grep -rn --include='*.rs' -E '^\s*unsafe\s*\{' $ROOTS 2>/dev/null)
echo "== bloques sin justificar: $MISSING =="
[ "$MISSING" -eq 0 ] || exit 1
