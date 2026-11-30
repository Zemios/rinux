#!/usr/bin/env bash
# Uso: scripts/_commit.sh "mensaje"  (desde /home/atton/rinux)
set -euo pipefail
cd /home/atton/rinux
git add -A
if git diff --cached --quiet; then echo "nada que commitear"; exit 0; fi
git commit -q -m "$1"
git log --oneline -1
