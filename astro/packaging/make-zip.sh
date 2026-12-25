#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# =============================================================================
#  make-zip.sh - crea el ZIP flasheable (AnyKernel3) con el kernel ya compilado.
#
#  Uso:   astro/packaging/make-zip.sh
#
#  Variables (todas opcionales):
#    OUT             directorio de salida de build.sh            (def.: <repo>/out)
#    IMAGE           kernel a empaquetar                         (def.: $OUT/arch/arm64/boot/Image.gz-dtb)
#    ZIP             ZIP que se crea (no se sobrescribe)         (def.: $OUT/Astro-Recompiled.zip)
#    ANYKERNEL_DIR   donde guardar/leer AnyKernel3               (def.: <repo>/.toolchain/AnyKernel3)
#
#  AnyKernel3 (https://github.com/osm0sis/AnyKernel3) NO se incluye en este repositorio:
#  se descarga en el commit exacto con el que se hicieron los ZIP v10..v14. El anykernel.sh
#  propio de este dispositivo es astro/packaging/anykernel.sh.
#  El LICENSE de AnyKernel3 se deja dentro del ZIP, porque su README exige conservarlo.
# =============================================================================
set -Eeuo pipefail

URL="https://github.com/osm0sis/AnyKernel3.git"
COMMIT="41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1"      # "Fix unpack exit status handling in split_boot() (#112)", 2026-10-27

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
: "${OUT:=$ROOT/out}"
: "${IMAGE:=$OUT/arch/arm64/boot/Image.gz-dtb}"
: "${ZIP:=$OUT/Astro-Recompiled.zip}"
: "${ANYKERNEL_DIR:=$ROOT/.toolchain/AnyKernel3}"

STAGE=""
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
cleanup() { if [ -n "$STAGE" ] && [ -d "$STAGE" ]; then rm -rf "$STAGE"; fi; }
trap cleanup EXIT
trap 'printf "\nERROR: make-zip.sh se detuvo en la linea %s (comando: %s)\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

for t in git zip tar sha256sum; do
  command -v "$t" >/dev/null 2>&1 || die "Falta '$t' en el PATH (Ubuntu/Debian: sudo apt install git zip tar coreutils)."
done
[ -f "$IMAGE" ] || die "No existe el kernel a empaquetar: $IMAGE
Compila primero con ./build.sh (crea Image.gz-dtb) o indica otro con IMAGE=/ruta/Image.gz-dtb."
[ -f "$HERE/anykernel.sh" ] || die "Falta $HERE/anykernel.sh."
[ ! -e "$ZIP" ] || die "El ZIP ya existe y no lo voy a sobrescribir: $ZIP
Borralo tu o usa otro nombre con ZIP=/ruta/nuevo.zip."
mkdir -p "$(dirname "$ZIP")"
ZIP="$(cd "$(dirname "$ZIP")" && pwd)/$(basename "$ZIP")"

# ---- AnyKernel3 en el commit fijado -----------------------------------------
if [ "$(git -C "$ANYKERNEL_DIR" rev-parse HEAD 2>/dev/null || true)" != "$COMMIT" ]; then
  printf 'Descargando AnyKernel3 (commit %s)...\n' "${COMMIT:0:12}"
  mkdir -p "$ANYKERNEL_DIR"
  if [ ! -d "$ANYKERNEL_DIR/.git" ]; then git -C "$ANYKERNEL_DIR" init -q; fi
  git -C "$ANYKERNEL_DIR" remote get-url origin >/dev/null 2>&1 || git -C "$ANYKERNEL_DIR" remote add origin "$URL"
  git -C "$ANYKERNEL_DIR" fetch -q --depth 1 origin "$COMMIT"
  git -C "$ANYKERNEL_DIR" checkout -q -f FETCH_HEAD
fi
[ "$(git -C "$ANYKERNEL_DIR" rev-parse HEAD)" = "$COMMIT" ] || die "AnyKernel3 no esta en el commit esperado ($COMMIT)."

# ---- carpeta de trabajo ------------------------------------------------------
STAGE="$(mktemp -d)"
git -C "$ANYKERNEL_DIR" archive HEAD | tar -x -C "$STAGE"
rm -rf "$STAGE/.github"            # no hace falta en el ZIP
rm -f  "$STAGE/README.md"          # AnyKernel3 indica excluirlo; LICENSE si se conserva
cp "$HERE/anykernel.sh" "$STAGE/anykernel.sh"
cp "$IMAGE" "$STAGE/Image.gz-dtb"

( cd "$STAGE" && zip -q -r9 "$ZIP" . -x '.git*' )

printf '\nZIP creado: %s\n  tamano : %s bytes\n  sha256 : %s\n' "$ZIP" "$(stat -c %s "$ZIP")" "$(sha256sum "$ZIP" | cut -d' ' -f1)"
printf '  Contenido (resumen):\n'; unzip -Z1 "$ZIP" | sed -n '1,40p' | sed 's/^/    /'
