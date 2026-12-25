#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# =============================================================================
#  fetch-dtc.sh - descarga el dtc externo que necesita este kernel.
#
#  Por que hace falta: el dtc que trae el arbol (scripts/dtc, "DTC 1.4.1-g53bf130b") no
#  acepta la opcion -@ que scripts/Makefile.lib usa para los overlays del Device Tree
#  ("invalid option -- '@'"). La v14 se compilo con "DTC 1.4.2-Android-build", un binario
#  precompilado (x86-64) del repositorio LineageOS/android_prebuilts_misc.
#
#  Uso:   astro/fetch-dtc.sh [carpeta-destino]
#         (por defecto: <raiz del repo>/.toolchain/misc-dtc)
#
#  Descarga solo la carpeta linux-x86/dtc de ese commit (clon parcial + sparse checkout)
#  y comprueba el SHA-256 del binario. Si ya existe, no hace nada.
# =============================================================================
set -Eeuo pipefail

URL="https://github.com/LineageOS/android_prebuilts_misc.git"
COMMIT="6fbf69992aa3099c6fdf548dd236ae1815907809"     # "Update flex", 2018-08-21
REL="linux-x86/dtc/dtc"
SHA256="46b5bf79dee40514a4877878ce9a8fd3f2dd0396a16c6f54a9572ae0bf9a7ead"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${1:-$ROOT/.toolchain/misc-dtc}"

die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
trap 'printf "\nERROR: fetch-dtc.sh se detuvo en la linea %s (comando: %s)\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

verify() {
  local f="$DEST/$REL" got
  [ -x "$f" ] || return 1
  got="$(sha256sum "$f" | cut -d' ' -f1)"
  [ "$got" = "$SHA256" ] || die "El SHA-256 de $f no coincide (esperado $SHA256, obtenido $got). Borra $DEST y vuelve a ejecutar."
  printf 'dtc listo: %s\n  %s\n' "$f" "$("$f" -v 2>&1 | head -n1)"
}

if verify 2>/dev/null; then exit 0; fi

command -v git >/dev/null 2>&1 || die "Hace falta git (en Ubuntu/Debian: sudo apt install git)."
[ "$(uname -m)" = "x86_64" ] || printf 'AVISO: este dtc es un binario x86-64 y tu maquina es %s; usa un dtc propio con build.sh -D.\n' "$(uname -m)" >&2

mkdir -p "$DEST"
if [ ! -d "$DEST/.git" ]; then git -C "$DEST" init -q; fi
git -C "$DEST" remote get-url origin >/dev/null 2>&1 || git -C "$DEST" remote add origin "$URL"
git -C "$DEST" sparse-checkout set --cone linux-x86/dtc
printf 'Descargando %s (commit %s)...\n' "$URL" "${COMMIT:0:12}"
git -C "$DEST" fetch -q --depth 1 --filter=blob:none origin "$COMMIT"
git -C "$DEST" checkout -q FETCH_HEAD
[ "$(git -C "$DEST" rev-parse HEAD)" = "$COMMIT" ] || die "El commit descargado no es el esperado ($COMMIT)."
verify || die "No se encontro $REL despues de la descarga."
