# LICENSES.md — Licencias, componentes de terceros y atribuciones

> **Aviso:** este documento es un inventario técnico hecho con un escáner automático
> ([`astro/audit/license-scan.py`](astro/audit/license-scan.py)) y revisión manual de los puntos importantes. **No es
> asesoría legal.** El escáner solo lee las cabeceras de los archivos; un archivo «con marcador» no queda «validado
> legalmente» y un archivo «sin marcador» no significa que no tenga licencia. Las decisiones legales finales son de la
> persona titular del proyecto.

## 1. Conclusión

* **No se encontró ningún impedimento técnico para publicar este código bajo la estructura de licencias actual.**
  El árbol es el del kernel Linux 4.9.227 distribuido por Motorola (repositorio público
  `MotorolaMobilityLLC/kernel-msm`), cuya licencia general es la **GNU GPL versión 2** (archivo [`COPYING`](COPYING),
  con la nota de que las llamadas al sistema desde programas de usuario no crean obra derivada).
* No hay en el árbol rastreado ningún binario propietario (firmware, `.ko` precompilados, imágenes de arranque):
  los únicos 26 binarios son imágenes/PDF de `Documentation/` (apartado 5).
* No hay frases de confidencialidad en ningún archivo: búsqueda de `confidential and proprietary`, `strictly
  confidential`, `company confidential`, `proprietary and confidential`, `Motorola … confidential/proprietary`,
  `Qualcomm … confidential/proprietary`, `source code is proprietary` → **0 archivos**. Tampoco existe ningún
  `MODULE_LICENSE("Proprietary")` ni similar.
* Hay **asuntos que requieren revisión manual** (apartado 7); ninguno impide publicar, pero conviene resolverlos.

## 2. Licencia de lo que se publica

| Parte | Licencia |
|---|---|
| Kernel Linux, código de Motorola, de Qualcomm/CAF/The Linux Foundation y demás código del árbol | **GPL-2.0** (cada archivo conserva su propio aviso; algunos son «GPL-2.0 o posterior» o de doble licencia: ver apartado 3) |
| `KernelSU/` (KernelSU-Next, rama *legacy*) | `KernelSU/kernel/`: GPL-2.0 (`KernelSU/kernel/LICENSE`); resto: GPL-3.0-or-later (`KernelSU/LICENSE`); ver apartados 4.3 y 7 |
| Archivos nuevos escritos para este proyecto (`build.sh`, scripts de `astro/`, `astro/extras/diagnostics/nlband/nlband.c`, `astro/audit/license-scan.py`, `drivers/soc/qcom/mmi-unit-info-fallback.c`) | `SPDX-License-Identifier: GPL-2.0-only` (o `GPL-2.0` en el archivo del kernel); la elección para lo nuevo la confirma el titular: apartado 7, punto 5 |
| `astro/packaging/anykernel.sh` | derivado de la plantilla de AnyKernel3: se rige por la licencia de AnyKernel3 (`astro/packaging/ANYKERNEL3-LICENSE.txt`) |
| Documentación escrita para este proyecto (`README.md`, `BUILD.md`, `CHANGELOG.md`, …, `astro/docs/*.md`) | sin etiqueta propia; se publica junto con el resto del repositorio (apartado 7, punto 5) |

**No se cambió ninguna licencia original ni se atribuyó autoría ajena.** Se comprobó con `git diff` contra el commit base de
Motorola que **ningún archivo de licencia original cambió**, y que las únicas líneas de copyright/licencia de archivos
existentes que difieren son tres actualizaciones de año de *The Linux Foundation* que vienen de la propia diferencia
oficial de Motorola `-4 → -9`. Lo demás relacionado con licencias son las líneas `SPDX-License-Identifier` añadidas a
scripts **nuevos** de este proyecto y el archivo nuevo `mmi-unit-info-fallback.c` (que declara GPL-2.0 y cita el
copyright de Motorola en el que se basa).

## 3. Inventario por tipo de marcador

Resultado del escáner sobre los **61 311 archivos rastreados** por git (62 enlaces simbólicos, 26 binarios, 0 ilegibles).
De ellos, **54 279** son archivos «de código» (`.c`, `.h`, `.S`, `.dts*`, `Makefile`, `Kconfig`, `Kbuild`, scripts, …):

| Categoría (archivos de código) | Archivos |
|---|---:|
| Con etiqueta `SPDX-License-Identifier` | 160 |
| Con aviso de licencia en texto o `MODULE_LICENSE(...)` | 33 829 |
| **Sin ningún marcador reconocido** | **20 290** |

**Etiquetas SPDX encontradas** (todos los tipos de archivo): `GPL-2.0` (87), `LGPL-2.1 OR MIT` (55), `GPL-2.0-only` (14),
`GPL-2.0+` (7), `GPL-2.0 WITH Linux-syscall-note` (3), `GPL-2.0-or-later` (1), `GPL-2.0 OR MIT` (1).

**Avisos en texto** (un archivo puede tener varios): GPL (30 160), GPL-2.0-or-later (10 244), MIT (2 199), BSD (2 003),
LGPL (213), dominio público (54), Apache-2.0 (17), ISC (1).

**`MODULE_LICENSE("…")`** (archivos `.c`/`.h`): `GPL` (4 339), `GPL v2` (1 348), `Dual BSD/GPL` (159),
`GPL and additional rights` (31), `Dual MPL/GPL` (19), `GPL V2` (2), `Dual MIT/GPL` (2), `BSD` (1; es
`samples/blackfin/gptimers-example.c`, un ejemplo de otra arquitectura que no se compila para arm64).

Tablas completas por carpeta y por componente, y los titulares de copyright más frecuentes (The Linux Foundation,
Intel, Red Hat, Freescale, AMD, Analog Devices, Nokia, Realtek, …):
[`astro/audit/license-summary.txt`](astro/audit/license-summary.txt). Lista completa de los 20 290 archivos sin
marcador: [`astro/audit/license-no-marker.txt`](astro/audit/license-no-marker.txt). Inventario de tamaños:
[`astro/audit/inventory.txt`](astro/audit/inventory.txt). Para repetirlo: `python3 -I astro/audit/license-scan.py --out astro/audit`.

**Archivos de licencia conservados íntegros** (todos rastreados en git): `COPYING`, `CREDITS`, `KernelSU/LICENSE`,
`KernelSU/kernel/LICENSE`, `astro/packaging/ANYKERNEL3-LICENSE.txt` (copia del `LICENSE` de AnyKernel3),
`drivers/net/LICENSE.SRC`, `drivers/net/wireless/marvell/libertas/LICENSE`, `drivers/staging/rtl8192e/license`,
`drivers/staging/rtl8192u/copying`, `fs/jffs2/LICENCE`, `arch/sparc/lib/COPYING.LIB`, `tools/usb/usbip/COPYING`,
`firmware/WHENCE` (licencias de los firmwares en árbol), `include/linux/license.h`, `Documentation/networking/LICENSE.*`,
`Documentation/scsi/LICENSE.*`, `Documentation/isdn/CREDITS`, `Documentation/usb/CREDITS`, `tools/perf/CREDITS`.

## 4. Componentes y atribuciones

### 4.1 Kernel Linux y código de Motorola, Qualcomm y terceros del árbol

| Origen | Dónde | Evidencia | Observación |
|---|---|---|---|
| **Linux 4.9.227** (Linus Torvalds, Greg Kroah-Hartman y miles de autores) | todo el árbol | `COPYING`; 432 archivos con «Linus Torvalds» como titular, más las cabeceras de los demás autores | GPL-2.0; el propio `COPYING` dice que la única versión válida de la GPL para el kernel es la 2, salvo indicación expresa |
| **Motorola Mobility LLC** | repositorio base `MotorolaMobilityLLC/kernel-msm`, etiquetas `MMI-RPLS31.Q2-63-10-2-4` y `-9` | 129 archivos con «Copyright … Motorola» | código específico del dispositivo (`astro`) y cambios de fabricante |
| **Qualcomm / Code Aurora Forum / The Linux Foundation** | `arch/arm64/boot/dts/qcom`, `drivers/gpu/msm`, `drivers/gpu/drm/msm`, `drivers/soc/qcom`, `drivers/media/platform/msm`, `drivers/input/touchscreen`, … | 190 archivos «Qualcomm», 28 «Code Aurora», 3 922 «The Linux Foundation» | avisos GPL v2 en las cabeceras |
| Terceros dentro del árbol (Intel, Red Hat, AMD, Samsung, Google, ARM, Texas Instruments, etc.) | todo el árbol | cabeceras de copyright (ver `license-summary.txt`) | cada archivo conserva su aviso |
| `drivers/staging/qcacld-3.0` (controlador Wi-Fi de Qualcomm) | **no existe en este árbol** | — | el Wi-Fi funciona con el módulo precompilado `qca_cld3_wlan.ko` de la partición `vendor` del teléfono, que **no** se incluye ni se redistribuye aquí |

### 4.2 Cambios hechos por este proyecto sobre código ajeno

Los cambios al código de Motorola/Linux (arreglos para Clang 18, ganchos de KernelSU, sincronización con la etiqueta
`-9`, SELinux/`nosuid`, compatibilidad de CRC de módulos, etc.) están en el historial git y en
`astro/patches/commits/`; **se publican con la licencia del archivo que modifican** (GPL-2.0). La lista de cambios
está en [CHANGELOG.md](CHANGELOG.md). Los autores de esos commits aparecen como `Astro Kernel Builder
<build@astro.local>` (nombre de la máquina de compilación) con líneas `Co-Authored-By: Claude …` (asistente de IA
de Anthropic que ayudó a escribir los cambios).

Archivos **nuevos** creados por este proyecto dentro del árbol del kernel:

| Archivo | Licencia |
|---|---|
| `drivers/soc/qcom/mmi-unit-info-fallback.c` | `SPDX-License-Identifier: GPL-2.0` |
| `scripts/genksyms/compat/stdarg.h` | **sin cabecera de licencia** (se dejó así a propósito para no alterar el árbol ya verificado; pendiente, apartado 7) |
| `arch/arm64/configs/astro_recompiled_defconfig` | archivo de configuración (datos); sigue la licencia del árbol |

### 4.3 KernelSU-Next (`KernelSU/`)

* Origen: `https://github.com/KernelSU-Next/KernelSU-Next`, rama `legacy`, commit
  `e5f5ec998de88b9fc43c62cff8f7ae12d3f4800a` (`v3.4.0-legacy-33-ge5f5ec99`), basado en **KernelSU** (tiann y colaboradores).
* Se incluye **con las modificaciones locales** de este proyecto (10 archivos, +162 −15); la diferencia exacta respecto a
  upstream está en `astro/patches/kernelsu-next/` y se comprobó que reproduce `KernelSU/` exactamente.
* Licencias: `KernelSU/LICENSE` es el texto de la **GPL-3.0**; `KernelSU/kernel/LICENSE` es el de la **GPL-2.0**. Según el
  README de upstream (copia guardada de la rama `next`, fecha de consulta no registrada): *«Files under the `kernel`
  directory are GPL-2.0-only. All other parts except the `kernel` directory are GPL-3.0-or-later.»*
* Dentro de `KernelSU/kernel/preinit/runner` hay **55 archivos `LGPL-2.1 OR MIT`** (la «nolibc» del propio kernel
  Linux); 82 archivos de código de KernelSU carecen de etiqueta SPDX y quedan cubiertos por `KernelSU/kernel/LICENSE`.
* ⚠️ **Posible incoherencia de licencias (de upstream, sin tocar por este proyecto):** los 6 encabezados de
  `KernelSU/uapi/*.h` no tienen etiqueta; por la regla anterior serían **GPL-3.0-or-later**, pero el código GPL-2.0-only de
  `KernelSU/kernel/` los incluye a través del enlace simbólico `KernelSU/kernel/include/uapi → ../../uapi`. Ver apartado 7.

### 4.4 AnyKernel3 (empaquetado del ZIP)

* **No se incluye** el árbol de AnyKernel3: `astro/packaging/make-zip.sh` lo descarga de
  `https://github.com/osm0sis/AnyKernel3` en el commit `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`.
* Licencia: texto propio estilo BSD de osm0sis y colaboradores, copiado en `astro/packaging/ANYKERNEL3-LICENSE.txt`. Su
  README exige que **el `LICENSE` permanezca en el ZIP final** para redistribuir binarios: `make-zip.sh` lo conserva.
  **Los ZIP v10–v14 entregados antes no lo incluían.**
* Ese `LICENSE` documenta además los **binarios precompilados** que AnyKernel3 trae (`magiskboot`/`magiskpolicy`: GPLv3+,
  `busybox`: GPLv2, y otros opcionales), cada uno con su propia licencia y condiciones de código fuente. Estas licencias
  **no se verificaron** aquí más allá de lo que dice ese archivo.

### 4.5 Herramientas externas usadas pero no incluidas

| Herramienta | Uso | Cómo se obtiene | Licencia |
|---|---|---|---|
| `dtc` «DTC 1.4.2-Android-build» (LineageOS `android_prebuilts_misc`, commit `6fbf6999…`, SHA-256 `46b5bf79…`) | compilar Device Tree | `astro/fetch-dtc.sh` (verifica el hash) | el proyecto *dtc* es GPL-2.0-or-later (así lo dice `scripts/dtc/dtc.c` del árbol); la licencia del binario de LineageOS **no se verificó** |
| Clang/LLD 18.1.3 (Ubuntu), GCC 13.3.0, GNU Make, etc. | compilar | paquetes de la distribución | las de cada paquete |

### 4.6 Ejecutable incrustado en un script de diagnóstico

`astro/extras/diagnostics/astro-check2.sh` lleva **incrustado en base64 un ejecutable ARM64 de 23 504 bytes**
(consulta nl80211 para listar bandas Wi-Fi; el teléfono no trae `iw`). Es obra de este proyecto: su código fuente está en
`astro/extras/diagnostics/nlband/nlband.c` (`GPL-2.0-only`) y `nlband/build.sh` lo recompila; se comprobó que recompilar con
Clang/LLD 18.1.3 reproduce el binario incrustado **byte a byte** (SHA-256 `aaf7214a…`). Es el único binario propio del
repositorio.

## 5. Archivos cuya licencia no puede determinarse con certeza (se enumeran expresamente)

1. **20 290 archivos de código sin marcador** de licencia (lista en `astro/audit/license-no-marker.txt`). Concentración:
   `arch` (8 861), `drivers` (5 196), `include` (2 300), `tools` (985), `fs` (983), `net` (438), `sound` (407),
   `kernel` (246). La mayoría son `Makefile`, `Kconfig`, cabeceras pequeñas y archivos antiguos del kernel cuya licencia es
   la general del árbol (`COPYING`, GPL-2.0), pero **no se puede afirmar archivo por archivo** sin revisar su historia.
   En `KernelSU/` son 82 (cubiertos por `KernelSU/kernel/LICENSE`, salvo los 6 `uapi`).
2. **26 binarios** (todos en `Documentation/`; licencia no declarada en el archivo): `Documentation/logo.gif` y 25 imágenes/PDF de
   `Documentation/media/` (`typical_media_device.pdf`, `dvbstb.*`, `crop.*`, `vbi_*.{gif,pdf}`, `pipeline.*`,
   `subdev-image-processing-*.pdf`, `fieldseq_*.{gif,pdf}`, `nv12mt*.png`, `selection.png`, `bayer.png`, `constraints.png`).
   Se publican tal cual vienen en el kernel upstream.
3. **62 enlaces simbólicos** (p. ej. los `defconfig` de `arch/arm/configs/vendor/*`, `KernelSU/kernel/include/uapi`). Git los
   guarda como enlaces; en Windows pueden extraerse como archivos de texto.
4. `firmware/` (109 archivos de código sin marcador): sus licencias se describen en `firmware/WHENCE`.
5. `scripts/genksyms/compat/stdarg.h` (creado por este proyecto) sin cabecera de licencia.

## 6. Observaciones legales (informativas)

* **Redistribución del código (GPL-2.0):** se permite redistribuir conservando avisos de copyright y el texto de la licencia.
  Se conservaron todos los avisos y archivos de licencia originales (apartados 2 y 3).
* **Redistribución de binarios** (por ejemplo un ZIP flasheable con el kernel compilado): quien distribuya el binario debe
  ofrecer el código fuente correspondiente (este repositorio y el `.tar.xz` cumplen ese papel si se enlazan junto al binario),
  incluir los textos de licencia (el ZIP de `make-zip.sh` incluye el `LICENSE` de AnyKernel3) y respetar las licencias de
  los binarios incluidos por AnyKernel3.
* **Nombres y marcas:** Motorola, Moto, Qualcomm, Snapdragon, Android, ArrowOS, KernelSU, Magisk, LineageOS y otros
  pertenecen a sus propietarios; se usan solo para identificar compatibilidad y origen. Este proyecto **no está afiliado
  ni respaldado** por ellos.
* **Sin garantía:** el software se ofrece «tal cual», como dice la GPL.
* **Firmware y módulos del vendor** (Wi-Fi, cámara, módem, etc.) siguen en el teléfono y **no** se incluyen ni se
  redistribuyen en este repositorio.

## 7. Pendientes de revisión manual

1. **`KernelSU/uapi/*.h`**: confirmar con KernelSU-Next la licencia de esos encabezados y su compatibilidad al incluirse desde
   código GPL-2.0-only. Es un asunto de upstream; este proyecto no los modificó.
2. **82 archivos de `KernelSU/` sin SPDX**: confirmar que `KernelSU/kernel/LICENSE` (GPL-2.0) los cubre, como indica upstream.
3. **`scripts/genksyms/compat/stdarg.h`**: añadir `SPDX-License-Identifier: GPL-2.0` (no se hizo para no modificar el árbol
   verificado; un comentario no cambia la compilación porque el preprocesador lo elimina, pero lo correcto es volver a
   comprobarlo tras el cambio).
4. **Binarios de AnyKernel3 y `dtc` de LineageOS**: no se verificaron sus licencias más allá del texto de AnyKernel3.
5. **Licencia de lo nuevo** (scripts, documentación, parches propios): se eligió `GPL-2.0-only` por coherencia con el kernel;
   la persona titular debe confirmarlo o cambiarlo, y decidir si la documentación (`*.md`) lleva otra licencia (por ejemplo
   CC BY 4.0). Mientras no se indique otra cosa, queda bajo los términos generales del repositorio.
6. **ZIP v10–v14 ya entregados** sin el `LICENSE` de AnyKernel3: si se publican, regenerarlos con `make-zip.sh`.
7. **Los 20 290 archivos sin marcador y los 26 binarios de `Documentation/`**: cubiertos por la licencia general del árbol; una
   revisión archivo por archivo no se hizo.
8. **Autoría de los commits**: `Astro Kernel Builder <build@astro.local>` es un nombre ficticio de la máquina de compilación. Si
   la persona titular quiere figurar con su nombre real, debe indicarlo ella misma; este proyecto no lo inventa.

## 8. Agradecimientos

Motorola Mobility LLC (código base), Qualcomm / Code Aurora Forum / The Linux Foundation (plataforma SDM710/SDM670),
Linus Torvalds, Greg Kroah-Hartman y todos los autores de Linux, tiann y colaboradores de **KernelSU**, el equipo de
**KernelSU-Next**, osm0sis y colaboradores de **AnyKernel3**, **LineageOS** (`dtc`), y Anthropic (Claude), que ayudó a
analizar, programar y documentar los cambios.
