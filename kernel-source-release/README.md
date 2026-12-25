# Astro Recompiled — kernel 4.9 + KernelSU-Next para el Motorola One Fusion (astro)

Kernel Linux **4.9.227** para el **Motorola One Fusion** (codename `astro`, SoC Qualcomm
Snapdragon 710 / **SDM710**, arquitectura **arm64**), basado en el código oficial de Motorola
([`MotorolaMobilityLLC/kernel-msm`](https://github.com/MotorolaMobilityLLC/kernel-msm), tags
`MMI-RPLS31.Q2-63-10-2-4` y `-9`), compilado con **Clang 18 + LLD** e integrado con
**KernelSU-Next** (rama *legacy*, hooks manuales). Se instala como ZIP flasheable (AnyKernel3)
en la partición `boot`.

> **Aviso.** Proyecto no oficial y sin relación con Motorola, Qualcomm ni los autores de KernelSU.
> Flashear un kernel puede dejar el teléfono sin arrancar. Hazlo bajo tu responsabilidad, con el
> bootloader desbloqueado, TWRP y una copia de tu partición `boot` original.

**English summary.** Linux 4.9.227 kernel for the Motorola One Fusion (`astro`, SDM710, arm64),
built from Motorola's `kernel-msm` sources with Clang 18 + ld.lld and KernelSU-Next (legacy branch,
manual hooks). It runs on the stock Android 11 vendor (build `RPLS31.Q2-63-10-2-9`) underneath a
GSI (ArrowOS 13.1 was the tested one). See [BUILD.md](BUILD.md) to build it, [CHANGELOG.md](CHANGELOG.md)
for what changed, [LICENSES.md](LICENSES.md) for licensing (kernel: GNU GPL version 2, see `COPYING`; some
components carry other licenses) and
[SOURCE_AUDIT.md](SOURCE_AUDIT.md) for the audit of this source package. Documentation is written in Spanish.

## Datos rápidos

| | |
|---|---|
| Nombre del kernel | Astro Recompiled (`uname -r` = `4.9.227-perf-astro-recompiled`) |
| Dispositivo | Motorola One Fusion, codename `astro`, modelo probado XT2073-2 |
| SoC / arquitectura | Qualcomm Snapdragon 710 (SDM710) / arm64 |
| Versión de Linux | 4.9.227 (`Roaring Lionus`) |
| Base | Motorola `kernel-msm`, tag `MMI-RPLS31.Q2-63-10-2-4` + delta oficial hasta `-9` |
| Vendor/firmware con el que se probó | `RPLS31.Q2-63-10-2-9` (Android 11), bajo un GSI ArrowOS 13.1 (Android 13) |
| Compilador usado | Ubuntu clang 18.1.3 + LLD 18.1.3 (el kernel de fábrica usa Clang 10.0.7) |
| Root | KernelSU-Next legacy `v3.4.0-legacy-33-ge5f5ec99`, modo de hooks manual, manager `com.rifsxd.ksunext` |
| Defconfig | `arch/arm64/configs/astro_recompiled_defconfig` |
| Versión publicada | v14 (tag `v14`) |

## Características

* **KernelSU-Next** integrado en un kernel 4.9 no GKI con hooks manuales (`exec`, `read`, `faccessat`,
  `stat`, `input`, `reboot`) y los ajustes de SELinux/seccomp que necesita. SELinux y seccomp siguen activos.
* Compila con **Clang 18 / ld.lld** (el árbol original solo compilaba con el Clang 10 de Motorola).
* Los módulos de fábrica del vendor (compilados con Clang 10) siguen cargando: se conserva el orden de
  `va_list` que usa `genksyms`, de modo que los CRC de `modversions` coinciden.
* El kernel publica por sí mismo el registro «unit info» de Motorola en SMEM (módem), como respaldo del
  módulo `mmi_info.ko`.
* El `ksud` de KernelSU-Next puede ejecutarse desde `init` aunque `/data` esté montado `nosuid`
  (los módulos se actualizan en un reinicio completo).
* No se tocan EFS, persist, FSG, modemst1/2, Device Tree de fábrica ni drivers propietarios.

## Cambios principales respecto al kernel de Motorola

Resumen; el detalle está en [CHANGELOG.md](CHANGELOG.md) y los parches en
[`astro/patches/`](astro/patches/):

1. Integración de KernelSU-Next + arreglos para compilar con Clang 18 / LLD.
2. Arreglos de la v10: flood de AVC en SELinux, sección RTIC bajo LLD, hooks de `exec`/`read`, compatibilidad
   de `modversions` con `seccomp.h`, `ARM64_MODULE_PLTS` seleccionable, overlays del Device Tree con `dtc` externo.
3. Sincronización con el tag oficial `MMI-RPLS31.Q2-63-10-2-9` (el del vendor instalado).
4. `CONFIG_MMI_UNIT_INFO_FALLBACK` (módem).
5. Compatibilidad de CRC de `va_list` con los módulos del vendor (Wi-Fi) y red de seguridad opcional.
6. `init` → `ksud` bajo `nosuid`.
7. Nombre del kernel `-perf-astro-recompiled` (v14, sin cambios de código respecto a v13).

## Estado actual del desarrollo

Probado por el mantenedor en un solo equipo (XT2073-2, vendor `RPLS31.Q2-63-10-2-9`, ArrowOS 13.1).

| Función | Estado | Detalle |
|---|---|---|
| Arranque, táctil, linterna | funciona | desde la v9–v10 |
| Root y perfiles de aplicaciones (KernelSU-Next) | funciona | v10 |
| Cámara; banda base (señal, llamadas) | funciona | v11 |
| Wi-Fi y punto de acceso a 2.4 GHz | funciona | v12 |
| Actualizar/quitar módulos de KernelSU tras un reinicio completo | funciona | v13 |
| Metamódulo Magic Mount-rs | funciona | tras recrear su `config.toml` (era del módulo, no del kernel) |
| Wi-Fi a **5 GHz** | **no disponible** | el driver solo anuncia 2.4 GHz; no es un interruptor del kernel (ver CHANGELOG) |
| Reinicio suave de KernelSU-Next sin parpadeos | **sin probar** | hay un arreglo de espacio de usuario (wake lock), solo probado en simulación |
| Nombre `…-perf-astro-recompiled` (v14) | **sin probar** | mismo código que v13; solo cambia el nombre |
| Consumo en reposo / deep sleep | **sin medir** | la herramienta de medición nunca se ejecutó |
| Bluetooth | **sin verificar** | `dmesg` muestra `bt-reset-gpio not provided in devicetree` |

No se declara «estable» hasta cerrar los puntos sin probar. Limitaciones conocidas en [CHANGELOG.md](CHANGELOG.md).

## Compilar

Requisitos y detalles completos en [BUILD.md](BUILD.md). Resumen (Linux x86-64, probado en Ubuntu 24.04):

```bash
sudo apt install build-essential bc bison libssl-dev openssl perl git zip unzip xz-utils \
                 clang-18 lld-18 llvm-18

git clone <URL-de-este-repositorio> astro-recompiled-kernel
cd astro-recompiled-kernel
./build.sh              # genera out/arch/arm64/boot/Image.gz-dtb (descarga solo el dtc externo)
```

`./build.sh -h` muestra las opciones (salida, defconfig, trabajos, toolchain, versión «#N»).

## Generar el archivo final (ZIP flasheable)

```bash
astro/packaging/make-zip.sh          # crea out/Astro-Recompiled.zip con AnyKernel3
```

El script descarga AnyKernel3 en el commit exacto usado para los ZIP v10–v14 y conserva su `LICENSE` dentro del ZIP.

## Instalar

1. Copia el ZIP al teléfono.
2. Reinicia a recovery (TWRP) y flashea el ZIP (el mismo procedimiento con el que se instalaron las v10–v14).
3. Instala el manager de KernelSU-Next cuyo paquete es `com.rifsxd.ksunext`.

Para volver atrás, flashea de nuevo tu `boot` original o un ZIP anterior.

## Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `arch/`, `drivers/`, `fs/`, `include/`, `kernel/`, `security/`, … | árbol del kernel (Motorola `kernel-msm` + cambios de este proyecto) |
| `KernelSU/` | KernelSU-Next legacy `e5f5ec99` incorporado como archivos propios, con 10 archivos modificados |
| `arch/arm64/configs/astro_recompiled_defconfig` | configuración de producción de la v14 |
| `build.sh` | script de compilación configurable |
| `astro/` | herramientas del proyecto: `fetch-dtc.sh`, `packaging/` (ZIP), `patches/`, `extras/`, `audit/`, `docs/` |
| `BUILD.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `LICENSES.md`, `SOURCE_AUDIT.md` | documentación |

## Créditos

* **Motorola Mobility LLC** — código fuente del kernel del dispositivo (`kernel-msm`).
* **Qualcomm / Code Aurora Forum / The Linux Foundation** — código de plataforma SDM710/SDM670.
* **Linus Torvalds, Greg Kroah-Hartman y los autores del kernel Linux** — Linux 4.9.x estable.
* **KernelSU** (tiann y colaboradores) y **KernelSU-Next** — [github.com/KernelSU-Next/KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next).
* **osm0sis** — [AnyKernel3](https://github.com/osm0sis/AnyKernel3) (empaquetado del ZIP).
* **LineageOS** — binario `dtc` de [`android_prebuilts_misc`](https://github.com/LineageOS/android_prebuilts_misc).
* Análisis, parches y documentación elaborados con la ayuda de Claude (Anthropic).

## Licencia

El kernel y los cambios de este proyecto se distribuyen bajo **GNU GPL versión 2** (ver [`COPYING`](COPYING));
cada componente de terceros conserva su propia licencia. Inventario, atribuciones y puntos pendientes de revisión
en [LICENSES.md](LICENSES.md). Los archivos nuevos del proyecto (`build.sh`, `astro/…`) llevan
`SPDX-License-Identifier: GPL-2.0-only`.

Motorola, Moto, Qualcomm, Snapdragon, Android, KernelSU y los demás nombres citados pertenecen a sus propietarios y se usan
solo para indicar compatibilidad y origen: este proyecto es independiente y **no está afiliado ni respaldado** por ellos.
El software se ofrece «tal cual», sin garantía, como establece la GPL.
