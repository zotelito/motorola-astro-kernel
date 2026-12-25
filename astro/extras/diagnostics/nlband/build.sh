#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# =============================================================================
#  build.sh - recompila astro-nlband (nlband.c) y lo compara con el ejecutable que
#             lleva incrustado (en base64) el script ../astro-check2.sh.
#
#  Por que existe: astro-check2.sh necesita preguntar al driver Wi-Fi que bandas
#  anuncia (como "iw phy"), y el telefono no trae "iw". El ejecutable ARM64 sin
#  dependencias que lo hace esta incrustado en el script; este es su codigo fuente
#  (nlband.c) y la orden EXACTA con la que se compilo.
#
#  Uso:    ./build.sh                  (crea ./astro-nlband-arm64; no sobrescribe)
#          OUT=/ruta/otro  ./build.sh
#          CLANG=clang-18 LLVM_STRIP=llvm-strip-18 ./build.sh
#
#  Resultado esperado con Ubuntu clang 18.1.3 + LLD 18.1.3: el hash SHA-256 coincide
#  con el del binario incrustado (aaf7214a...). Con otra version de Clang/LLD puede
#  salir un binario distinto pero equivalente; el script avisa, no es un error.
# =============================================================================
set -Eeuo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${CLANG:=clang}"
: "${LLVM_STRIP:=llvm-strip}"
: "${OUT:=$HERE/astro-nlband-arm64}"
EXPECTED_SHA256="aaf7214a7ede69ab60707c31b518ba0dec415e64412a2f4e497992cb4609ce25"

die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
trap 'printf "\nERROR: el script se detuvo en la linea %s (comando: %s)\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

for t in "$CLANG" "$LLVM_STRIP" ld.lld sha256sum base64 awk; do
  command -v "$t" >/dev/null 2>&1 || die "Falta '$t' en el PATH (Ubuntu/Debian: sudo apt install clang lld llvm coreutils)."
done
[ -f "$HERE/nlband.c" ] || die "No encuentro $HERE/nlband.c"
[ ! -e "$OUT" ] || die "$OUT ya existe y no lo sobrescribo. Borralo tu o usa OUT=/otra/ruta."

printf '==> Compilador: %s\n==> Enlazador : %s\n' "$("$CLANG" --version | head -1)" "$(ld.lld --version | head -1)"

# Orden exacta usada para el binario incrustado en astro-check2.sh
"$CLANG" --target=aarch64-linux-gnu -O2 -fno-pic -fno-pie -fno-asynchronous-unwind-tables \
  -ffreestanding -fno-builtin -fno-stack-protector -nostdlib -static -fuse-ld=lld \
  -Wl,-z,max-page-size=4096 -Wl,--build-id=none -o "$OUT" "$HERE/nlband.c"
"$LLVM_STRIP" -s "$OUT"

GOT="$(sha256sum "$OUT" | cut -d' ' -f1)"
EMB="$(awk '/ASTRO_B64_EOF/{f=!f;next} f' "$HERE/../astro-check2.sh" | base64 -d | sha256sum | cut -d' ' -f1)"
printf '==> Creado %s (%s bytes)\n    SHA-256 recompilado : %s\n    SHA-256 incrustado  : %s\n' "$OUT" "$(stat -c %s "$OUT")" "$GOT" "$EMB"

if [ "$EMB" != "$EXPECTED_SHA256" ]; then
  printf 'AVISO: el binario incrustado en astro-check2.sh ya no es el que documenta este script.\n' >&2
fi
if [ "$GOT" = "$EMB" ]; then
  printf '==> IDENTICO al binario incrustado en astro-check2.sh.\n'
else
  printf 'AVISO: DISTINTO del incrustado. Es normal si tu Clang/LLD no es la 18.1.3 de Ubuntu.\n' >&2
fi
