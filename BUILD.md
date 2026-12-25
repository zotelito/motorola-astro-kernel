# BUILD.md — Cómo compilar el kernel «Astro Recompiled»

Esta guía describe **la receta que realmente se usó** para compilar la v14 y que se
volvió a ejecutar desde un clon limpio de este repositorio (ver [SOURCE_AUDIT.md](SOURCE_AUDIT.md),
sección «Verificación»). No se ha probado ninguna otra combinación de herramientas; donde
algo no está verificado, se dice.

| Dato | Valor |
|---|---|
| Kernel | Linux **4.9.227** «Roaring Lionus» (rama Qualcomm/CAF + Motorola `MMI-RPLS31.Q2-63-10-2-9`) |
| Versión que muestra `uname -r` | `4.9.227-perf-astro-recompiled` |
| Dispositivo | Motorola One Fusion (`astro`, XT2073-2, SDM710), arquitectura `arm64` |
| Defconfig | `arch/arm64/configs/astro_recompiled_defconfig` |
| Compilador | Clang **18.1.3** (paquete Ubuntu 24.04 `clang-18`) + LLD 18.1.3 |
| Compilador de host | GCC 13.3.0 (solo para las herramientas que corren en el PC: `scripts/`, etc.) |
| Resultado principal | `arch/arm64/boot/Image.gz-dtb` (lo empaqueta `astro/packaging/make-zip.sh`) |

> **Clang 18 es una decisión de este proyecto, no del kernel original.** Motorola compiló
> el kernel de fábrica con Clang 10.0.7. Aquí se usó Clang 18 porque es lo que había
> disponible en la máquina de compilación; el código tiene los arreglos necesarios para eso
> (ver [CHANGELOG.md](CHANGELOG.md)). Con Clang 10 a 17 **no está probado**.

---

## 1. Compilación rápida (Linux, Debian/Ubuntu)

```bash
# 1) Dependencias (Ubuntu 24.04; en otras distribuciones busca los paquetes equivalentes)
sudo apt update
sudo apt install build-essential bc bison libssl-dev openssl perl git \
                 zip unzip xz-utils clang-18 lld-18 llvm-18

# 2) Obtener el código (o descomprimir kernel-source-release.tar.xz, que ya trae .git)
git clone <URL-de-este-repositorio> astro-recompiled-kernel
cd astro-recompiled-kernel

# 3) Compilar (usa los valores verificados de la v14)
./build.sh
```

Si tus herramientas de Clang se llaman `clang-18`, `ld.lld-18`… (sin enlaces `clang`, `ld.lld`),
apunta el script a la carpeta que las contiene:

```bash
./build.sh -t /usr/lib/llvm-18/bin
```

`build.sh` descarga solo el `dtc` externo necesario (apartado 4), genera `.config`, compila y
crea `Image.gz-dtb`. Al final imprime tamaños y SHA-256. Todo se escribe en `./out` (o en el
directorio que indiques con `-o`); **no borra nada**.

Para empaquetar el ZIP flasheable con AnyKernel3:

```bash
astro/packaging/make-zip.sh          # crea out/Astro-Recompiled.zip (no sobrescribe uno existente)
```

Variables opcionales de `make-zip.sh`: `OUT` (salida de `build.sh`), `IMAGE`, `ZIP` (nombre del ZIP) y
`ANYKERNEL_DIR`. Descarga AnyKernel3 en el commit exacto que se usó (`41f04bdb…`) y deja su `LICENSE` en el ZIP.

Instalación en el teléfono (TWRP): ver el README.

---

## 2. Dependencias exactas usadas en la verificación

Entorno donde se compiló y verificó (Ubuntu 24.04.5, x86_64, 2 CPUs, ~7 GB de RAM):

| Herramienta | Versión usada | Para qué |
|---|---|---|
| `clang` | 18.1.3 (1ubuntu1) | compilador del kernel (apunta a `aarch64-linux-gnu`) |
| `ld.lld` | LLD 18.1.3 | enlazador |
| `llvm-ar`, `llvm-nm`, `llvm-objcopy`, `llvm-objdump`, `llvm-strip` | 18 | utilidades binarias |
| `gcc` | 13.3.0 | compilador de herramientas de host |
| `make` | GNU Make 4.3 | |
| `bison` | 3.8.2 | |
| `bc` | 1.07.1 | |
| `perl` | 5.38.2 | |
| `openssl` + `libssl-dev` | 3.0.13 | claves de firma de módulos (`CONFIG_MODULE_SIG=y`) y `sign-file` |
| `binutils` | 2.42 | utilidades del host |
| `python3`, `zip`, `unzip`, `xz-utils` 5.4.5, `git` 2.43.0 | | scripts auxiliares, ZIP, empaquetado |
| `dtc` externo | `DTC 1.4.2-Android-build` (descarga automática) | Device Tree (apartado 4) |

**No estaban instalados y la compilación funcionó igual:** `flex`, `libelf-dev`, `cpio`, `lz4`,
`rsync`, `kmod`, `device-tree-compiler`. El árbol trae los analizadores léxicos ya generados
(`*_shipped`) y esta configuración no los necesita. Con otra configuración podrían hacer falta;
si `make` se queja de alguno, instálalo.

`build.sh` comprueba antes de empezar que estén `make`, `clang` (o lo que pongas en `CC`), `ld.lld`,
las utilidades `llvm-*`, `gcc`, `bc`, `bison`, `openssl` y `perl`, y se detiene con un mensaje claro
si falta alguna. Si tu Clang no es la 18.1.3, avisa pero continúa (solo la 18.1.3 está verificada).

---

## 3. Qué hace `build.sh` y cómo configurarlo

```text
Uso: ./build.sh [opciones]            (cada opción equivale a una variable de entorno)
  -o DIR     Directorio de salida                      OUT          (def.: ./out)
  -d NOMBRE  Defconfig de arch/arm64/configs/          DEFCONFIG    (def.: astro_recompiled_defconfig)
  -j N       Trabajos paralelos                        JOBS         (def.: número de CPUs)
  -t DIR     Carpeta con clang, ld.lld y llvm-*        TOOLCHAIN_BIN (se antepone al PATH)
  -D RUTA    dtc externo                               DTC          (def.: .toolchain/misc-dtc/…)
  -v N       Número que aparece como "#N" en uname -v  KBUILD_BUILD_VERSION
  -r         Regenerar .config aunque ya exista        RECONFIG=1
  -n         Simulación: muestra los comandos sin ejecutarlos
  -h         Ayuda
Otras variables: ARCH=arm64  CROSS_COMPILE=aarch64-linux-gnu-  CC=clang  LD=ld.lld  AR=llvm-ar
                 NM=llvm-nm  OBJCOPY=llvm-objcopy  OBJDUMP=llvm-objdump  STRIP=llvm-strip
                 KSU_MANAGER_PACKAGE=com.rifsxd.ksunext  EXTRA_MAKE_ARGS=""
```

Notas:

* `CROSS_COMPILE=aarch64-linux-gnu-` **no necesita** un GCC cruzado: con `CC=clang` solo sirve para
  que Clang apunte a `aarch64-linux-gnu`.
* `ARCH` solo está verificado con `arm64`; es una variable por flexibilidad, no una promesa de que otras
  arquitecturas compilen con este árbol.
* `-n` (simulación) permite ver la orden `make` completa sin ejecutarla.
* El script se niega a continuar si el árbol fuente tiene un `.config` o `include/config` propios
  (compilación «en el árbol»), porque `O=` exige un árbol limpio. Bórralos tú mismo si los creaste
  (`make mrproper` los elimina; el script nunca borra por ti).
* Se avisa si queda poco disco (la salida ocupa ≈3,4 GB).

---

## 4. dtc externo (imprescindible)

El `dtc` que viene dentro del kernel (`scripts/dtc`, «DTC 1.4.1-g53bf130b») **no acepta `-@`** y la
compilación de Device Tree falla con `invalid option -- '@'`: este árbol compila los DTB con
`-@` (símbolos para overlays) y construye `sdm710-astro-evb-overlay.dtbo` y
`sdm710-astro-dvt1a-overlay.dtbo`.

La solución que se usó (y que `build.sh` automatiza) es un `dtc` externo:

* Origen: `https://github.com/LineageOS/android_prebuilts_misc.git`, commit
  `6fbf69992aa3099c6fdf548dd236ae1815907809`, ruta `linux-x86/dtc/dtc`.
* Versión: `DTC 1.4.2-Android-build` (ELF x86-64).
* SHA-256 esperado: `46b5bf79dee40514a4877878ce9a8fd3f2dd0396a16c6f54a9572ae0bf9a7ead`.
* `astro/fetch-dtc.sh` lo descarga (clon parcial de una sola carpeta), **comprueba el SHA-256** y lo deja en
  `.toolchain/misc-dtc/linux-x86/dtc/dtc` (carpeta ignorada por git). Si ya está, no vuelve a descargar.
* En máquinas no x86-64, o sin acceso a GitHub, usa `-D /ruta/a/otro/dtc` (hace falta un `dtc` ≥ 1.4.2 con
  soporte de `-@`; otro `dtc` distinto del anterior **no está verificado**).

---

## 5. Receta manual (equivale a lo que ejecuta `build.sh`)

```bash
OUT=$PWD/out                     # directorio de salida, FUERA del árbol fuente
DTC=$PWD/.toolchain/misc-dtc/linux-x86/dtc/dtc     # lo deja astro/fetch-dtc.sh

# Configuración
make O="$OUT" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- CC=clang LD=ld.lld \
     AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip \
     astro_recompiled_defconfig

# Compilación (objetivo por defecto: Image.gz + DTBs + 6 módulos del árbol)
make -j"$(nproc)" O="$OUT" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- CC=clang LD=ld.lld \
     AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip \
     DTC="$DTC" KBUILD_BUILD_VERSION=14 LOCALVERSION= \
     KSU_MANAGER_PACKAGE=com.rifsxd.ksunext

# Imagen que se flashea: Image.gz + el DTB base de astro
cat "$OUT/arch/arm64/boot/Image.gz" \
    "$OUT/arch/arm64/boot/dts/qcom/sdm710-astro-base.dtb" > "$OUT/arch/arm64/boot/Image.gz-dtb"
```

Por qué cada parámetro importante:

| Parámetro | Motivo |
|---|---|
| `DTC=…` | ver apartado 4 |
| `LOCALVERSION=` (vacío) | evita que el kernel añada un `+` al nombre cuando el árbol git tiene cambios o no es una etiqueta; el nombre sale de `CONFIG_LOCALVERSION` |
| `KBUILD_BUILD_VERSION=14` | número que aparece como `#14` en `uname -v`; opcional |
| `KSU_MANAGER_PACKAGE=com.rifsxd.ksunext` | variable del Kbuild de KernelSU-Next (`-DKSU_MANAGER_PACKAGE`): paquete del manager que el kernel reconoce. **Si se omite, cambia la detección del manager** (el binario resultante ya no es el de la v14) |
| *(versión de KernelSU-Next)* | **no hace falta pasar nada**: `drivers/Makefile` fija `KSU_VERSION_OVERRIDE=33327` y `KSU_VERSION_TAG_OVERRIDE=v3.4.0-legacy`. Motivo: KernelSU-Next calcula su versión con su propio historial git (`30000 + nº de commits + 289`); aquí está incluido **sin** `.git`, así que sin esa línea se compilaría como «versión 1 / v0.0.1» y el manager no lo reconocería. Durante la compilación verás los avisos de KernelSU `KSU_GIT_VERSION not defined!`, `version fallback: 1` y `KSU_VERSION_TAG not defined!`, y a continuación `version override: 33327` y `tag: v3.4.0-legacy`: **es normal**, vale el último |
| `Image.gz-dtb` | el objetivo por defecto **no** lo crea (`CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE` no está activo); se concatena a mano |

`make` también deja los overlays `sdm710-astro-evb-overlay.dtbo` y `sdm710-astro-dvt1a-overlay.dtbo`
y 6 módulos (`drivers/char/rdbg.ko`, `drivers/media/platform/msm/dvb/adapter/mpq-adapter.ko`,
`drivers/media/platform/msm/dvb/demux/mpq-dmx-hw-plugin.ko`, `drivers/soc/qcom/llcc_perfmon.ko`,
`drivers/video/backlight/lcd.ko`, `net/bridge/br_netfilter.ko`). **El ZIP de AnyKernel3 solo
flashea la partición `boot`** (`do.modules=0`): ni los overlays ni los módulos se instalan.

### Resultados de referencia de la v14

| Elemento | Valor |
|---|---|
| `Image` | 30 576 664 bytes |
| `Image.gz` | 11 078 936 bytes |
| `.config` (md5) | `49150403869c4f8989cec005a679cc4b` |
| `Module.symvers` (md5) | `c6437e67c37b9e79feedbfbcea122e54` |
| `uname -v` | `#14 SMP PREEMPT Mon Dec 21 14:10:34 -05 2026` |
| Cadena de KernelSU en `Image` | `KernelSU: welcome to KernelSU version 33327, package name com.rifsxd.ksunext` |

Comprobar la versión de KernelSU de tu compilación (debe decir `33327`, nunca `version 1`):

```bash
strings -a out/arch/arm64/boot/Image | grep 'welcome to KernelSU'
```

**La compilación no sale idéntica byte a byte, pero casi.** Cada compilación incrusta la fecha y hora (`uname -v`) y
genera un certificado de firma de módulos nuevo y aleatorio, así que el `Image` y su hash SHA-256 cambian siempre.
En la verificación (ver [SOURCE_AUDIT.md](SOURCE_AUDIT.md)) una compilación desde un clon limpio difirió de la
v14 en 1 193 bytes de los 30 576 664 del `Image`; `.config`, `Module.symvers` y el DTB salieron idénticos, y los
132 344 símbolos de `vmlinux` coincidieron en nombre y tamaño. Compara esos, no el hash del `Image`.

---

## 6. El defconfig

`arch/arm64/configs/astro_recompiled_defconfig` es el `make savedefconfig` del `.config` de producción de la
v14 (660 líneas). Se comprobó el viaje de ida y vuelta: `make … astro_recompiled_defconfig` regenera un
`.config` **idéntico** (md5 `49150403869c4f8989cec005a679cc4b`).

Este árbol **no trae** un defconfig propio de astro de Motorola: las configuraciones de Motorola están en
`arch/arm64/configs/vendor/sdm670*_defconfig` más fragmentos en `arch/arm64/configs/ext_config/`
(`astro-default.config`, etc.). Si partes de ellos, la configuración de producción de este proyecto se
diferencia en **54 símbolos**; la lista completa está en
[`astro/docs/config-vs-motorola-base.txt`](astro/docs/config-vs-motorola-base.txt) (entre otros: CoreSight
desactivado, criptografía ARM64 CE desactivada, KASLR/RELOCATABLE desactivados, `MODULE_SIG_FORCE`
desactivado, `HZ` 300, `LOG_BUF_SHIFT` 19, `MMI_UNIT_INFO_FALLBACK=y`, `MODVERSIONS_VALIST_COMPAT=y`).

Opciones relevantes de esta configuración: `CONFIG_KSU=y`, `CONFIG_KSU_MANUAL_HOOK=y` (ganchos manuales,
no kprobes), `CONFIG_MODVERSIONS=y`, `CONFIG_PM_WAKELOCKS=y`, `CONFIG_SECCOMP_FILTER=y` y SELinux activo
(modo *enforcing* conservado). No se activó ninguna opción moderna incompatible con 4.9, ni se tocaron
frecuencias o voltajes.

**Firma de módulos:** con `CONFIG_MODULE_SIG=y` y `CONFIG_MODULE_SIG_KEY="certs/signing_key.pem"` la
compilación **genera una clave nueva** en `<salida>/certs/` (nunca dentro del árbol fuente). `MODULE_SIG_FORCE`
no está activo, así que no hace falta conservar esa clave para cargar módulos. No la subas a ningún sitio.

---

## 7. Errores frecuentes y su causa (todos encontrados en este proyecto)

| Síntoma | Causa / solución |
|---|---|
| `dtc: invalid option -- '@'` | se está usando el `dtc` del árbol; usa el externo (apartado 4) |
| `The source tree is not clean, please run 'make mrproper'` | hay `.config`/`include/config` dentro del árbol; la salida debe ir con `O=` |
| La versión sale `4.9.227-perf-astro-recompiled+` | falta `LOCALVERSION=` (vacío) en la orden `make` |
| Wi-Fi (módulo `wlan`) no carga: `disagrees about version of symbol vsnprintf` (o `vprintk`, `seq_vprintf`…) | el orden de los `typedef` de `va_list` en el `<stdarg.h>` de Clang ≥ 18 cambia el CRC de esas exportaciones. Este árbol preprocesa para `genksyms` con `scripts/genksyms/compat/stdarg.h` y trae `CONFIG_MODVERSIONS_VALIST_COMPAT` como red de seguridad. Si cambias de compilador, comprueba que `Module.symvers` siga igual (md5 de referencia en el apartado 5) |
| El manager de KernelSU-Next no se reconoce | se omitió `KSU_MANAGER_PACKAGE` (apartado 5), o el kernel se compiló con la versión de KernelSU «1» (comprueba con el `strings` del apartado 5; si sale `version 1`, falta el fijado de `drivers/Makefile`) |
| Avisos `-Wdangling-pointer` en `scripts/kconfig` o «deprecated» de OpenSSL en `sign-file` | avisos de GCC 13 y OpenSSL 3 sobre herramientas de host; inofensivos |
| `Image.gz-dtb` no existe | el objetivo por defecto no lo crea; `build.sh` lo crea, o concatena a mano (apartado 5) |
| Falta de espacio | la salida ocupa ≈3,4 GB; añade el árbol fuente (~0,5 GB tras descomprimir, sin contar `.git`) |

---

## 8. Cuánto tarda

No se pudo medir una compilación completa continua: el entorno de verificación (2 CPUs) se reinició dos veces y
mató la compilación a medias; `make` es incremental y se reanudó (ver [SOURCE_AUDIT.md](SOURCE_AUDIT.md)).
Lo único medido es el último tramo: unos 830 de los ≈3 490 objetos más el enlazado y los módulos tardaron 205 s.
El tiempo total de una compilación completa no se midió; depende mucho del equipo.

---

## 9. Qué NO se ha verificado

* Otras versiones de Clang/LLD, o compilar con GCC.
* Otro `dtc` distinto del indicado.
* Compilar en macOS, Windows/WSL o en una arquitectura de host distinta de x86-64.
* Otros defconfigs de Motorola (`vendor/sdm670*_defconfig`) con este árbol.
* Que el ZIP resultante de **esta** compilación de verificación arranque en el teléfono (la v14 de
  `Astro-Recompiled-v14.zip` sigue sin probarse en el dispositivo; ver el estado en el README).
