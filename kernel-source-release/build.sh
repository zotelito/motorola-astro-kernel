#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# =============================================================================
#  build.sh - compila el kernel Linux 4.9 del Motorola One Fusion (astro, SDM710)
#             con KernelSU-Next, usando la receta que realmente se uso para la v14.
#
#  Uso:     ./build.sh [opciones]            (./build.sh -h muestra la ayuda)
#
#  Que hace:
#    1. Comprueba herramientas, arbol fuente y dtc externo.
#    2. Genera <salida>/.config desde arch/arm64/configs/<defconfig>.
#    3. Compila con el objetivo por defecto del kernel (Image.gz + dtbs + modulos).
#    4. Crea <salida>/arch/arm64/boot/Image.gz-dtb  (= Image.gz + sdm710-astro-base.dtb).
#
#  El script no borra nada. Solo escribe en el directorio de salida y, si hace falta,
#  en ./.toolchain (dtc descargado por astro/fetch-dtc.sh).
# =============================================================================
set -Eeuo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

info() { printf '\n==> %s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
trap 'printf "\nERROR: el script se detuvo en la linea %s (comando: %s)\nRevisa las ultimas lineas de arriba: ahi esta el motivo.\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

usage() {
cat <<'EOF'
Uso: ./build.sh [opciones]

Cada opcion equivale a una variable de entorno (la opcion gana sobre la variable):
  -o DIR     Directorio de salida                      OUT          (def.: ./out)
  -d NOMBRE  Defconfig de arch/arm64/configs/          DEFCONFIG    (def.: astro_recompiled_defconfig)
  -j N       Trabajos paralelos                        JOBS         (def.: numero de CPUs)
  -t DIR     Carpeta con clang, ld.lld y llvm-*        TOOLCHAIN_BIN (se antepone al PATH)
  -D RUTA    dtc externo                               DTC          (def.: .toolchain/misc-dtc/..., se
                                                                      descarga solo con astro/fetch-dtc.sh)
  -v N       Numero que aparece como "#N" en uname -v  KBUILD_BUILD_VERSION (def.: el contador del kernel)
  -r         Regenerar .config aunque ya exista        RECONFIG=1
  -n         Simulacion: muestra los comandos sin ejecutarlos
  -h         Esta ayuda

Otras variables de entorno (valores por defecto = receta verificada de la v14):
  ARCH=arm64            CROSS_COMPILE=aarch64-linux-gnu-   (solo fija el "target" de Clang)
  CC=clang              LD=ld.lld
  AR=llvm-ar            NM=llvm-nm        OBJCOPY=llvm-objcopy
  OBJDUMP=llvm-objdump  STRIP=llvm-strip
  KSU_MANAGER_PACKAGE=com.rifsxd.ksunext   (paquete del manager de KernelSU-Next que el kernel reconoce)
  EXTRA_MAKE_ARGS=""    (argumentos extra para make, separados por espacios)

Ejemplos:
  ./build.sh                                  # compilacion con los valores por defecto
  ./build.sh -o /tmp/out-astro -j 4 -v 15     # otra salida, 4 trabajos, "#15"
  ./build.sh -t /usr/lib/llvm-18/bin          # Clang/LLD de una carpeta concreta
EOF
}

# ---- valores por defecto (= receta verificada) -------------------------------
: "${ARCH:=arm64}"
: "${CROSS_COMPILE:=aarch64-linux-gnu-}"
: "${CC:=clang}"
: "${LD:=ld.lld}"
: "${AR:=llvm-ar}"
: "${NM:=llvm-nm}"
: "${OBJCOPY:=llvm-objcopy}"
: "${OBJDUMP:=llvm-objdump}"
: "${STRIP:=llvm-strip}"
: "${DEFCONFIG:=astro_recompiled_defconfig}"
: "${OUT:=$SRC/out}"
: "${JOBS:=$(nproc 2>/dev/null || echo 2)}"
: "${KSU_MANAGER_PACKAGE:=com.rifsxd.ksunext}"
: "${KBUILD_BUILD_VERSION:=}"
: "${DTC:=}"
: "${TOOLCHAIN_BIN:=}"
: "${EXTRA_MAKE_ARGS:=}"
: "${RECONFIG:=0}"
DRY_RUN=0

while getopts ':o:d:j:t:D:v:rnh' opt; do
  case "$opt" in
    o) OUT="$OPTARG" ;;
    d) DEFCONFIG="$OPTARG" ;;
    j) JOBS="$OPTARG" ;;
    t) TOOLCHAIN_BIN="$OPTARG" ;;
    D) DTC="$OPTARG" ;;
    v) KBUILD_BUILD_VERSION="$OPTARG" ;;
    r) RECONFIG=1 ;;
    n) DRY_RUN=1 ;;
    h) usage; exit 0 ;;
    :) die "La opcion -$OPTARG necesita un valor (ver ./build.sh -h)." ;;
    *) die "Opcion desconocida: -$OPTARG (ver ./build.sh -h)." ;;
  esac
done

run() { printf '+ %s\n' "$*"; if [ "$DRY_RUN" = 0 ]; then "$@"; fi; }

# ---- comprobaciones previas --------------------------------------------------
case "$JOBS" in ''|*[!0-9]*|0) die "JOBS/-j debe ser un numero entero mayor que 0 (recibido: '$JOBS')." ;; esac

[ "$ARCH" = "arm64" ] || warn "ARCH=$ARCH: este kernel y su defconfig son arm64; otras arquitecturas no estan soportadas."

if [ -n "$TOOLCHAIN_BIN" ]; then
  [ -d "$TOOLCHAIN_BIN" ] || die "TOOLCHAIN_BIN/-t no es una carpeta: $TOOLCHAIN_BIN"
  PATH="$TOOLCHAIN_BIN:$PATH"; export PATH
fi

[ -f "$SRC/Makefile" ] && [ -d "$SRC/arch/arm64" ] || die "No parece el arbol del kernel (faltan Makefile o arch/arm64 en $SRC)."
[ -f "$SRC/arch/arm64/configs/$DEFCONFIG" ] || die "No existe el defconfig arch/arm64/configs/$DEFCONFIG. Disponibles con 'astro':
$(cd "$SRC/arch/arm64/configs" && ls | grep -i astro || echo '   (ninguno)')"
[ -f "$SRC/KernelSU/kernel/Kbuild" ] || die "Falta KernelSU/kernel (drivers/Makefile y drivers/Kconfig lo necesitan). Revisa que el repositorio se haya clonado completo."

if [ -f "$SRC/.config" ] || [ -d "$SRC/include/config" ]; then
  die "El arbol fuente tiene una configuracion o restos de compilacion dentro de si mismo (.config o include/config).
Con salida separada (O=) el kernel no compila asi. Limpialo con:  make -C '$SRC' ARCH=$ARCH mrproper"
fi

missing=()
for t in make "${CC%% *}" "$LD" "$AR" "$NM" "$OBJCOPY" "$OBJDUMP" "$STRIP" gcc bc bison openssl perl; do
  command -v "$t" >/dev/null 2>&1 || missing+=("$t")
done
if [ "${#missing[@]}" -gt 0 ]; then
  die "Faltan herramientas en el PATH: ${missing[*]}
En Ubuntu/Debian (nombres de paquete): sudo apt install build-essential bc bison libssl-dev openssl perl clang-18 lld-18 llvm-18
Si tu Clang esta en otra carpeta usa -t /ruta/a/bin o la variable TOOLCHAIN_BIN. Ver BUILD.md."
fi

info "Toolchain detectada"
printf '  CC      = %s\n  LD      = %s\n' "$("${CC%% *}" --version | head -n1)" "$("$LD" --version | head -n1)"
printf '  HOSTCC  = %s\n  make    = %s\n' "$(gcc --version | head -n1)" "$(make --version | head -n1)"
case "$("${CC%% *}" --version | head -n1)" in
  *clang*18.*) : ;;
  *clang*) warn "Esta receta solo esta verificada con Clang 18.1.3. Otras versiones de Clang pueden fallar o producir otro resultado." ;;
  *) warn "El compilador no parece Clang. La receta solo esta verificada con Clang 18.1.3 + ld.lld; GCC no se ha probado." ;;
esac

# ---- dtc externo -------------------------------------------------------------
# El dtc del propio arbol (scripts/dtc, DTC 1.4.1-g53bf130b) no acepta la opcion -@ que usa
# el Makefile para los overlays; hace falta uno externo (ver BUILD.md).
if [ -z "$DTC" ]; then
  DTC="$SRC/.toolchain/misc-dtc/linux-x86/dtc/dtc"
  if [ ! -x "$DTC" ]; then
    info "dtc externo no encontrado: lo descargo con astro/fetch-dtc.sh"
    run "$SRC/astro/fetch-dtc.sh"
  fi
fi
if [ "$DRY_RUN" = 0 ]; then
  [ -x "$DTC" ] || die "El dtc indicado no existe o no es ejecutable: $DTC"
  t="$(mktemp -d)"
  printf '/dts-v1/;\n/ { };\n' > "$t/t.dts"
  if ! "$DTC" -O dtb -o "$t/t.dtb" -b 0 -@ "$t/t.dts" >/dev/null 2>&1; then
    rm -f "$t/t.dts" "$t/t.dtb"; rmdir "$t"
    die "El dtc '$DTC' no acepta la opcion -@ (o no se puede ejecutar en esta maquina). Usa astro/fetch-dtc.sh o -D con un dtc compatible."
  fi
  rm -f "$t/t.dts" "$t/t.dtb"; rmdir "$t"
  printf '  dtc     = %s (%s)\n' "$DTC" "$("$DTC" -v 2>&1 | head -n1)"
fi

# ---- salida y espacio en disco ----------------------------------------------
if [ "$DRY_RUN" = 0 ]; then
  mkdir -p "$OUT" || die "No puedo crear el directorio de salida: $OUT"
  OUT="$(cd "$OUT" && pwd)"
  avail_kb="$(df -Pk "$OUT" | awk 'NR==2 {print $4}')"
  if [ -n "$avail_kb" ] && [ "$avail_kb" -lt 6291456 ]; then
    warn "Quedan menos de 6 GiB libres en $OUT; la salida completa ocupa unos 3,4 GiB."
  fi
fi

MAKE_VARS=(
  "O=$OUT" "ARCH=$ARCH" "CROSS_COMPILE=$CROSS_COMPILE"
  "CC=$CC" "LD=$LD" "AR=$AR" "NM=$NM" "OBJCOPY=$OBJCOPY" "OBJDUMP=$OBJDUMP" "STRIP=$STRIP"
  "DTC=$DTC"
  "LOCALVERSION="                       # evita que git anada un "+" al nombre del kernel
  "KSU_MANAGER_PACKAGE=$KSU_MANAGER_PACKAGE"
)
[ -n "$KBUILD_BUILD_VERSION" ] && MAKE_VARS+=("KBUILD_BUILD_VERSION=$KBUILD_BUILD_VERSION")
read -r -a EXTRA <<< "$EXTRA_MAKE_ARGS"

info "Configuracion"
printf '  fuente        = %s\n  salida        = %s\n  defconfig     = %s\n  trabajos      = %s\n  manager KSU   = %s\n' \
  "$SRC" "$OUT" "$DEFCONFIG" "$JOBS" "$KSU_MANAGER_PACKAGE"

START=$SECONDS

# ---- 1) .config --------------------------------------------------------------
if [ ! -f "$OUT/.config" ] || [ "$RECONFIG" = 1 ]; then
  info "Generando .config desde $DEFCONFIG"
  run make -C "$SRC" "${MAKE_VARS[@]}" ${EXTRA[@]+"${EXTRA[@]}"} "$DEFCONFIG"
else
  info "Reutilizo $OUT/.config (usa -r para regenerarlo desde $DEFCONFIG)"
fi

# ---- 2) compilacion ----------------------------------------------------------
info "Compilando (esto tarda; la salida completa de make sigue abajo)"
run make -C "$SRC" -j"$JOBS" "${MAKE_VARS[@]}" ${EXTRA[@]+"${EXTRA[@]}"}

# ---- 3) Image.gz-dtb ---------------------------------------------------------
BOOT="$OUT/arch/arm64/boot"
DTB="$BOOT/dts/qcom/sdm710-astro-base.dtb"
info "Creando Image.gz-dtb (Image.gz + sdm710-astro-base.dtb)"
if [ "$DRY_RUN" = 0 ]; then
  [ -f "$BOOT/Image.gz" ] || die "No se genero $BOOT/Image.gz; la compilacion no termino bien."
  [ -f "$DTB" ]           || die "No se genero $DTB; la compilacion de dtbs no termino bien."
  cat "$BOOT/Image.gz" "$DTB" > "$BOOT/Image.gz-dtb"
  info "Listo en $((SECONDS - START)) s"
  printf '  kernel release : %s\n' "$(cat "$OUT/include/config/kernel.release" 2>/dev/null || echo '(desconocido)')"
  for f in "$BOOT/Image" "$BOOT/Image.gz" "$DTB" "$BOOT/Image.gz-dtb"; do
    printf '  %-9s %10s bytes  sha256 %s\n' "$(basename "$f")" "$(stat -c %s "$f")" "$(sha256sum "$f" | cut -d' ' -f1)"
  done
  printf '\nPara crear el ZIP flasheable (AnyKernel3):  OUT=%s astro/packaging/make-zip.sh\n' "$OUT"
else
  printf '+ cat %s/Image.gz %s > %s/Image.gz-dtb\n' "$BOOT" "$DTB" "$BOOT"
fi
