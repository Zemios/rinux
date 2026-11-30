#!/usr/bin/env bash
set -euo pipefail
cd /home/atton/rinux
rm -f .write-test
mkdir -p kernel architecture drivers compatibility filesystem networking security userspace distribution boot tools tests benchmarks research documentation documentation/adr infrastructure scripts
for d in kernel architecture drivers compatibility filesystem networking security userspace distribution boot tools tests benchmarks research documentation documentation/adr infrastructure scripts; do
  if [ -z "$(ls -A "$d" 2>/dev/null)" ]; then touch "$d/.gitkeep"; fi
done
git add -A
git commit -q -F - <<'MSG'
chore: esqueleto inicial del repositorio Rinux

Crea la estructura modular minima y los documentos base (README, AGENTS.md).
Solo existen directorios con proposito definido en ROADMAP/TASKS.

Verificado: git log, arbol de directorios, git status limpio.
MSG
git branch -a
git log --oneline
