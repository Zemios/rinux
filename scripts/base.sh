#!/usr/bin/env bash
# Gestiona la base kernel vendorizada: checkout del commit fijado + parches propios.
#
#   scripts/base.sh fetch     clona la base en el commit de kernel/base.lock
#   scripts/base.sh apply     aplica patches/*.patch en orden
#   scripts/base.sh revert    revierte los parches (deja la base limpia)
#   scripts/base.sh status    muestra commit real, parches aplicados y desviación
#   scripts/base.sh check     exige commits de la base y del vDSO y todos los parches
#   scripts/base.sh verify    fetch + apply + comprobación de que aplica limpio
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"

RINUX_HOME="${RINUX_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"
LOCK="$RINUX_HOME/kernel/base.lock"
BASE="${RINUX_BASE:-$(sed -n 's/^path *= *"\(.*\)"/\1/p' "$LOCK" | head -1)}"
BASE="${BASE/#\~/$HOME}"
URL=$(sed -n 's/^url *= *"\(.*\)"/\1/p' "$LOCK" | head -1)
COMMIT=$(sed -n 's/^commit *= *"\(.*\)"/\1/p' "$LOCK" | head -1)
VDSO_URL=$(sed -n 's/^url *= *"\(.*\)"/\1/p' "$LOCK" | sed -n '2p')
VDSO_COMMIT=$(sed -n 's/^commit *= *"\(.*\)"/\1/p' "$LOCK" | sed -n '2p')
VDSO_PATH=$(sed -n 's/^path *= *"\(.*\)"/\1/p' "$LOCK" | sed -n '2p')
VDSO_PATH="${VDSO_PATH/#\~/$HOME}"
VDSO_PATH="${VDSO_LIBRARY_DIR:-$VDSO_PATH}"

die() { echo "FALLO: $*" >&2; exit 1; }

patch_files() {
    grep -o '"patches/[^"]*"' "$LOCK" | tr -d '"'
}

do_fetch() {
    mkdir -p "$(dirname "$BASE")"
    if [ -d "$BASE/.git" ]; then
        echo "  base ya existe: $BASE"
    else
        echo "  clonando $URL -> $BASE"
        git clone -q "$URL" "$BASE" || die "clonar base"
    fi
    if ! git -C "$BASE" cat-file -e "$COMMIT^{commit}" 2>/dev/null; then
        git -C "$BASE" fetch -q origin "$COMMIT" || die "fetch $COMMIT"
    fi
    git -C "$BASE" checkout -q "$COMMIT" || die "checkout $COMMIT"
    echo "  base en $COMMIT"

    if [ ! -d "$VDSO_PATH/.git" ]; then
        mkdir -p "$(dirname "$VDSO_PATH")"
        git clone -q "$VDSO_URL" "$VDSO_PATH" || die "clonar vdso"
    fi
    if ! git -C "$VDSO_PATH" cat-file -e "$VDSO_COMMIT^{commit}" 2>/dev/null; then
        git -C "$VDSO_PATH" fetch -q origin "$VDSO_COMMIT" || die "fetch vdso"
    fi
    git -C "$VDSO_PATH" checkout -q "$VDSO_COMMIT" || die "checkout vdso"
    echo "  vdso en $VDSO_COMMIT"
}

do_apply() {
    cd "$BASE" || die "no existe la base: $BASE"
    for p in $(patch_files); do
        f="$RINUX_HOME/$p"
        [ -f "$f" ] || die "falta el parche $p"
        if git apply --reverse --check "$f" >/dev/null 2>&1; then
            echo "  ya aplicado: $p"
        else
            git apply --check "$f" >/dev/null 2>&1 || die "$p no aplica limpio sobre $COMMIT"
            git apply "$f" || die "aplicando $p"
            echo "  aplicado: $p"
        fi
    done
}

do_revert() {
    cd "$BASE" || die "no existe la base: $BASE"
    for p in $(patch_files | tac); do
        f="$RINUX_HOME/$p"
        if git apply --reverse --check "$f" >/dev/null 2>&1; then
            git apply --reverse "$f" && echo "  revertido: $p"
        fi
    done
}

do_check() {
    local p
    [[ "$COMMIT" =~ ^[0-9a-f]{40}$ && "$VDSO_COMMIT" =~ ^[0-9a-f]{40}$ ]] || die "lock incompleto"
    [[ "$(git -C "$BASE" rev-parse HEAD)" == "$COMMIT" ]] || die "HEAD de Asterinas distinto del lock"
    [[ "$(git -C "$VDSO_PATH" rev-parse HEAD)" == "$VDSO_COMMIT" ]] || die "HEAD del vDSO distinto del lock"
    patch_files >/dev/null || die "lista de parches vacía"
    while IFS= read -r p; do
        git -C "$BASE" apply --reverse --check "$RINUX_HOME/$p" >/dev/null 2>&1 ||
            die "parche ausente o incompatible: $p"
        echo "  [aplicado] $p"
    done < <(patch_files)
    echo "  commits y parches del lock comprobados"
}

do_status() {
    cd "$BASE" || die "no existe la base: $BASE"
    echo "  ruta:      $BASE"
    echo "  fijado:    $COMMIT"
    echo "  actual:    $(git rev-parse HEAD)"
    echo "  rama:      $(git rev-parse --abbrev-ref HEAD)"
    echo "  modificado:"
    git status --porcelain | sed 's/^/    /' | head -20
    echo "  parches del lock:"
    for p in $(patch_files); do
        if git apply --reverse --check "$RINUX_HOME/$p" >/dev/null 2>&1; then
            echo "    [aplicado] $p"
        else
            echo "    [pendiente] $p"
        fi
    done
}

case "${1:-}" in
    fetch)  do_fetch ;;
    apply)  do_apply ;;
    revert) do_revert ;;
    status) do_status ;;
    check)  do_check ;;
    verify) do_fetch; do_apply; do_check; do_status ;;
    *) echo "uso: scripts/base.sh <fetch|apply|revert|status|check|verify>" >&2; exit 2 ;;
esac
