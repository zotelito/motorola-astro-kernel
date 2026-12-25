# SOURCE_AUDIT.md — Auditoría del paquete de código fuente

Qué se encontró, qué se hizo y qué se comprobó al preparar este repositorio para publicarlo (2026-12-22 a 2026-12-24).
Lo que figura como «comprobado» se ejecutó de verdad en esa preparación; lo que no se pudo comprobar está en el apartado 11.

## 1. Datos clave

| Dato | Valor |
|---|---|
| Kernel | Linux **4.9.227** «Roaring Lionus» (`Makefile`: `VERSION=4 PATCHLEVEL=9 SUBLEVEL=227`); base: Motorola `kernel-msm`, etiqueta `MMI-RPLS31.Q2-63-10-2-9` |
| Versión que informa el kernel compilado | `4.9.227-perf-astro-recompiled` (`CONFIG_LOCALVERSION="-perf-astro-recompiled"`) |
| Defconfig | `arch/arm64/configs/astro_recompiled_defconfig` |
| Dispositivo / SoC | Motorola One Fusion (`astro`, XT2073-2) / Qualcomm SDM710, arm64 |
| Toolchain utilizada realmente | Ubuntu Clang **18.1.3** (1ubuntu1) + Ubuntu LLD 18.1.3 + `llvm-ar/nm/objcopy/objdump/strip` 18; GCC 13.3.0 solo para las herramientas del anfitrión; GNU Make 4.3; `dtc` externo «DTC 1.4.2-Android-build». (El kernel original de fábrica se compiló con Clang 10.0.7.) |
| Entradas rastreadas por git | 61 311 = 61 249 archivos + 62 enlaces simbólicos; ≈ 694 MiB (cifra exacta en `astro/audit/inventory.txt`) |
| Commits | 14 = 10 del historial original (reescritos solo en sus hashes, apartado 5) + 4 de esta publicación |
| Paquete | `kernel-source-release.tar.xz`; su tamaño y su SHA-256 están en `SHA256SUMS.txt`, que se entrega **junto al paquete y no dentro** (no puede contener su propio hash) |

## 2. Método y entorno

* Todo el trabajo se hizo sobre una **copia** del repositorio de trabajo (`kernel-astro-v12`). **El original y las demás carpetas de
  trabajo no se modificaron ni se borraron.**
* Inventario y licencias: [`astro/audit/license-scan.py`](astro/audit/license-scan.py) (Python estándar, solo lectura).
* Entorno: Ubuntu 24.04.5 x86_64, 2 CPUs, git 2.43.0; sin el teléfono (nada se pudo probar en el dispositivo) y sin poder ejecutar
  binarios ARM64.
* No se usó ninguna credencial del usuario y no se publicó nada.

## 3. Estado de partida (repositorio original)

* Clon **superficial** (*shallow*) de `https://github.com/MotorolaMobilityLLC/kernel-msm`: 10 commits, dos «raíces» cortadas por
  `.git/shallow` (`183e0b70…` y `5f40e777…`), `.git` de 181 MiB y 61 122 archivos rastreados.
* Ramas: `experimental`, `v13-test` y `v14` apuntaban al mismo commit; además `v11-test` y `v12-test`. Etiquetas anotadas de
  Motorola: `MMI-RPLS31.Q2-63-10-2-4` y `MMI-RPLS31.Q2-63-10-2-9`.
* Remoto `origin` → `https://github.com/MotorolaMobilityLLC/kernel-msm` (sin credenciales), con una *refspec* que forzaba una
  etiqueta, e identidad local de git `Astro Kernel Builder <build@astro.local>` (nombre ficticio).
* `git status`: solo `?? KernelSU/`. KernelSU-Next era un **clon anidado sin registrar** (no había `.gitmodules`): origen
  `https://github.com/KernelSU-Next/KernelSU-Next`, rama `legacy`, commit `e5f5ec99` (`v3.4.0-legacy-33-ge5f5ec99`), **10 archivos
  modificados** (+162 −15) y `.git` propio de 21 MiB.
* Los otros dos árboles de trabajo (`kernel-astro`, 4 commits; `kernel-astro-v11`, 7 commits): **todos sus commits tienen un árbol
  de archivos que ya está en este repositorio** (comprobado por hash de árbol el 2026-12-24); no aportan contenido nuevo.

## 4. Cambios hechos en la copia de publicación

Respecto al último commit original (`v13-test`): **189 archivos nuevos, 4 modificados y 0 eliminados** (ningún archivo rastreado
del original falta en la copia).

| Nuevos | Cantidad |
|---|---:|
| `KernelSU/` (153 entradas: 152 archivos + 1 enlace simbólico) | 153 |
| `astro/` (scripts, parches, extras, auditoría, documentación) | 29 |
| `astro_recompiled_defconfig`, `build.sh`, `BUILD.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `LICENSES.md`, `SOURCE_AUDIT.md` | 7 |

| Modificados | Qué cambió |
|---|---|
| `drivers/Makefile` | +15 líneas: fija la versión de KernelSU (apartado 10, problema C). **Es el único cambio funcional de código**. |
| `.gitignore` | se volvió al de Motorola (etiqueta `-9`) y se añadió una sección propia (`/out/`, `/.toolchain/`, `*.zip`, `*.tar.*`, excepción para los parches, `!.gitattributes`) |
| `.gitattributes` | se añadieron las reglas de fin de línea de los scripts y de los parches |
| `README.md` | reescrito (el anterior estaba obsoleto, problema I) |

Commits de preparación sobre `main` (que parte de `v13-test`): `28b9858e` KernelSU-Next incluido como archivos normales;
`27ccda87` `astro_recompiled_defconfig`; `8ff8440c` `build.sh`, descargas de `dtc`/AnyKernel3, parches y extras; y un último
commit de documentación, auditoría y fijado de la versión de KernelSU.

## 5. Historial git

* **Se reescribieron los 10 commits y las 2 etiquetas anotadas, solo en la copia**, para que los dos commits del límite superficial
  pasaran a ser raíces normales (mediante un *graft* y `git filter-branch`); `.git/shallow` dejó de existir.
* Para cada uno de los 10 commits se comprobó que el **árbol de archivos, autor, fecha de autor, committer, fecha y mensaje
  completo son idénticos** a los del original; solo cambian los hashes (tabla en
  [`astro/docs/git-history-map.txt`](astro/docs/git-history-map.txt)).
* Por qué: un clon superficial no es una base fiable para publicar en un repositorio nuevo, y traer toda la historia de Motorola no
  era viable. Que GitHub rechazara o no un clon superficial **no se probó** (no se publicó nada).
* **Ramas finales:** `main`, `experimental` (se avanzó hasta `main`; antes coincidía con `v13-test`), `v11-test`, `v12-test` y
  `v13-test` (sin cambios de contenido). La rama `v14` se **sustituyó por la etiqueta `v14`** para evitar un nombre ambiguo
  (apuntaba al mismo commit que `v13-test`, que se conserva). **Etiquetas:** `MMI-RPLS31.Q2-63-10-2-4` y `MMI-RPLS31.Q2-63-10-2-9`
  (reescritas; mismo mensaje y autor) y `v14` (anotada, sobre el commit final de `main`).
* En `.git/config`: el remoto `origin` pasó a llamarse **`motorola-upstream`** (referencia documental, URL pública sin credenciales,
  **sin** *refspec* de descarga: un `git fetch` accidental no puede pisar las etiquetas reescritas) y se eliminó la identidad local.
  Se borraron los *reflogs* y los objetos no referenciados, y los archivos temporales de git (`FETCH_HEAD`, `info/refs`).
* Los mensajes de commit anteriores incluyen `Co-Authored-By: Claude …` y `Claude-Session: https://claude.ai/code/session_…`; ese
  texto **quedará público**. El mensaje del primer commit del proyecto dice que KernelSU se añadió «como submódulo»; no es exacto
  (era un clon sin registrar). Se conservó el texto original tal cual (no se reescriben mensajes sin permiso).

## 6. Inventario de archivos

Detalle completo, con tamaños por carpeta y por extensión: [`astro/audit/inventory.txt`](astro/audit/inventory.txt).
La suma de las filas es 61 249; los 62 enlaces simbólicos restantes no se cuentan por carpeta.

| Carpeta de primer nivel | Archivos | MiB |
|---|---:|---:|
| `drivers` | 23 488 | 410.4 |
| `arch` | 18 026 | 101.7 |
| `fs` | 1 859 | 34.1 |
| `sound` | 1 928 | 29.7 |
| `include` | 4 791 | 28.4 |
| `net` | 1 719 | 24.7 |
| `Documentation` | 5 390 | 24.1 |
| `tools` | 1 900 | 8.4 |
| `kernel` | 373 | 7.4 |
| `firmware` | 151 | 5.6 |
| `lib` | 321 | 3.4 |
| `mm` | 113 | 3.2 |
| `crypto` | 155 | 3.1 |
| `scripts` | 315 | 2.7 |
| `security` | 194 | 2.0 |
| `block` | 80 | 1.0 |
| `astro` | 29 | 0.9 |
| `KernelSU` | 152 | 0.8 |
| `(raiz)` | 38 | 0.7 |
| `samples` | 150 | 0.5 |
| `virt` | 33 | 0.3 |
| `ipc` | 14 | 0.2 |
| `init` | 14 | 0.2 |
| `usr` | 5 | 0.0 |
| `certs` | 6 | 0.0 |
| `techpack` | 5 | 0.0 |

Extensiones con más archivos (las 10 primeras; la lista de 25 está en el inventario):

| Extensión | Archivos | MiB |
|---|---:|---:|
| `.c` | 25 262 | 464.2 |
| `.h` | 19 750 | 154.5 |
| `.txt` | 4 024 | 17.8 |
| `Makefile` | 2 481 | 1.7 |
| `.dts` | 1 690 | 5.9 |
| `.dtsi` | 1 530 | 11.4 |
| `.S` | 1 450 | 10.0 |
| `Kconfig` | 1 342 | 4.8 |
| `.rst` | 547 | 2.4 |
| `.gitignore` | 184 | 0.0 |

El archivo rastreado más grande pesa 2,0 MiB (`drivers/gpu/drm/amd/include/asic_reg/bif/bif_5_1_sh_mask.h`); **ninguno se acerca
a los 100 MB** que GitHub no admite. Hay 26 archivos binarios rastreados, todos en `Documentation/` (imágenes GIF/PNG y PDF del
propio kernel). No hay `.ko`, `.o`, `.img`, `.zip`, `.tar*`, `Image`, `vmlinux` ni `System.map` rastreados.

## 7. Componentes detectados

| Componente | Dónde | Notas |
|---|---|---|
| Kernel Linux 4.9.227 (estable) | todo el árbol | |
| Código de Motorola para `astro` (SDM710/SDM670) | `arch/arm64/boot/dts/qcom/sdm710-astro-*` (`.dts`/`.dtsi`) y `sdm710-camera-sensor-mot-astro-overlay.dtsi`; drivers en `drivers/` | **Device Tree sin tocar**: 0 archivos `.dts/.dtsi/.dtso` distintos entre la etiqueta `MMI-RPLS31.Q2-63-10-2-9` y `main` (comprobado) |
| Configuración de Motorola | `arch/arm64/configs/vendor/sdm670*_defconfig` + fragmentos `arch/arm64/configs/ext_config/*.config` (p. ej. `astro-default.config`) | el original **no** trae un defconfig completo de astro |
| `astro_recompiled_defconfig` (nuevo) | `arch/arm64/configs/` | difiere de la base de Motorola en 54 símbolos (`astro/docs/config-vs-motorola-base.txt`) |
| KernelSU-Next *legacy* (ganchos manuales) | `KernelSU/` + puntos de enganche en `fs/exec.c`, `fs/read_write.c`, `fs/open.c`, `fs/stat.c`, `drivers/input/input.c`, `kernel/reboot.c`, `security/selinux/`, `include/linux/seccomp.h` | detalle en CHANGELOG |
| Parches del proyecto | `astro/patches/commits/` (8) y `astro/patches/kernelsu-next/` (1) | regenerados desde el historial y comprobados (apartado 11) |
| Scripts de compilación | `build.sh`, `astro/fetch-dtc.sh`, `astro/packaging/make-zip.sh` | nuevos: el original solo traía archivos de integración con Android (`AndroidKernel.mk`, `Androidbp`, `defconfig.mk`, `build.config.*`, `gen_headers_*.bp`, `kernel_headers.py`), **conservados y no probados** aquí |
| Material de diagnóstico para el teléfono | `astro/extras/` | incluye un ejecutable ARM64 incrustado en `astro-check2.sh`, con su fuente en `astro/extras/diagnostics/nlband/` |
| Auditoría | `astro/audit/` | |

Directorios de primer nivel del kernel, conservados tal cual vienen: `arch`, `block`, `certs`, `crypto`, `Documentation`,
`drivers`, `firmware`, `fs`, `include`, `init`, `ipc`, `kernel`, `lib`, `mm`, `net`, `samples`, `scripts`, `security`, `sound`,
`techpack`, `tools`, `usr`, `virt`.

## 8. Dependencias externas

| Dependencia | Cómo se obtiene | Fijada por |
|---|---|---|
| `dtc` 1.4.2-Android (el `dtc` del árbol, 1.4.1, rechaza `-@`) | `astro/fetch-dtc.sh` (LineageOS `android_prebuilts_misc`) | commit `6fbf6999…` y SHA-256 `46b5bf79…` |
| AnyKernel3 (empaquetado del ZIP) | `astro/packaging/make-zip.sh` (`osm0sis/AnyKernel3`) | commit `41f04bdb…` |
| Clang/LLD 18, GCC, Make, bison, bc, perl, openssl… | paquetes de la distribución | versiones en `BUILD.md` |
| `motorola-kernel-modules` de Motorola (módulo externo `mmi_info.ko`) | **no se incluye ni hace falta para compilar**; solo fue la referencia para escribir `drivers/soc/qcom/mmi-unit-info-fallback.c` | según la cabecera de ese archivo: `MotorolaMobilityLLC/motorola-kernel-modules`, `drivers/mmi_info/mmi_unit_info.c`, etiqueta `MMI-RPLS31.Q2-63-10-2-9` |
| Submódulos git | **ninguno** (no hay `.gitmodules`) | KernelSU-Next va como archivos normales |
| Firmware y módulos del `vendor` del teléfono | no se incluyen ni hacen falta | partición `vendor` de `RPLS31.Q2-63-10-2-9` |

## 9. Archivos excluidos y motivo

**Del código fuente, licencias, parches y configuraciones no se excluyó nada.** Lo que no se copió a este paquete, y por qué
(**no se borró nada**: todo sigue en la máquina de compilación mientras exista):

| Excluido | Tamaño aprox. | Motivo |
|---|---:|---|
| `.git` propio de KernelSU-Next (dentro del original) | 21 MiB | historial de un proyecto ajeno; se registran el commit exacto de origen (`e5f5ec99`) y la diferencia local (parche en `astro/patches/kernelsu-next/`) |
| Salidas de compilación `out-v12`, `out-v11`, `out-prod` (y `out-base`, `out-cfgcheck`, <1 MiB c/u) | ≈ 3,4 GiB c/u | archivos generados, no son código fuente; los reproduce `build.sh` |
| 15 ZIP flasheables: `Astro-Recompiled-v14.zip`, `KernelSU-Next-astro-v4` … `-v10`, `-v11-test`, `-v12-test`, `-v13-test`, tres `KernelSU-Next-astro-20261208*.zip` y `astro-v4-PRUEBA-sin-KernelSU.zip` | 211 MiB en total | binarios; `make-zip.sh` rehace el de la v14; ninguno de los ZIP anteriores incluía el `LICENSE` de AnyKernel3 (problema G) |
| Carpetas de referencia `v8-ref` … `v13-ref` (p. ej. `v13-ref`: `Image`, `Image.gz-dtb`, `vmlinux`, `System.map`, `Module.symvers`, `.config`, ZIP) | 274–312 MiB c/u | salidas de compilación de cada versión |
| `v9-bugrep`, `vend-probe`, `apk-check` (vacía) | 640 MiB, 63 KiB, 0 | informes de error y volcados **del teléfono del usuario**: pueden contener identificadores del equipo y de la cuenta; no se publican |
| `build-v4.log`, `build-v4-noksu.log`, `build-restore-ksu.log`, `config-v3-debug.bak`, `config-v4-ksu.bak` | 32–37 KiB y 140 KiB | registros y copias intermedias de pruebas muy antiguas |
| `v11-docs/`, `v12-docs/`, `v13-docs/`, `v14-docs/`: `CAMBIOS-v11.md` … `CAMBIOS-v14.md`, `BUILD-v14.txt`, `config-v14.txt`, `config-v11-before-logbuf.txt`, `hooks.c.v12.orig`, `verify-v12.py`, `astro-diag.sh`, `astro-report.sh`, `astro-check.sh`, carpetas `patches/` y `tools/`, y `recoger-logs-astro.sh` | 25–274 KiB por carpeta | notas y herramientas por versión ya recogidas o superadas: `CHANGELOG.md` consolida los `CAMBIOS-v*.md`; los parches están en `astro/patches/`; los scripts vigentes y `nlband` están en `astro/extras/`; el resto son copias de seguridad o versiones antiguas |
| `moto-4-to-9.patch` (dentro de `v11-docs`) | 49 KiB | idéntico byte a byte a `git diff MMI-RPLS31.Q2-63-10-2-4 MMI-RPLS31.Q2-63-10-2-9` (comprobado), que se regenera con las dos etiquetas del repositorio |
| `astro-kernelsu-patches.patch` (carpeta temporal de la sesión) | — | parche antiguo **defectuoso**; se pidió no subirlo; lo sustituye `astro/patches/kernelsu-next/` |
| `AnyKernel3`, `AnyKernel3-noksu` | 21 MiB c/u | copias de un proyecto ajeno; `make-zip.sh` lo descarga con el commit fijado |
| `tools/linux-dtc*` (4 carpetas), `tools/misc-dtc`, `ksun-dev`, `moto-modules-9` | 11–12 MiB c/u, 1,3 MiB, 5 MiB, 35 MiB | copias de referencia de proyectos ajenos (con licencias propias); `fetch-dtc.sh` descarga el `dtc` necesario |
| Árboles de trabajo `kernel-astro` y `kernel-astro-v11` | 4,3 GiB y 894 MiB | su contenido versionado ya está en el historial (apartado 3); el resto son salidas |
| `out/`, `.toolchain/` | — | no existen en la copia: los crea `build.sh` y `.gitignore` los ignora |

**Archivos sospechosos:** no hizo falta eliminar ninguno. Por nombre solo coinciden `Documentation/security/credentials.txt`
(documentación del kernel), `certs/verity.x509.pem` y `verity_dev_keys.x509` (empiezan por `BEGIN CERTIFICATE`: **certificados
públicos**, no claves privadas).

## 10. Problemas encontrados

| ID | Problema | Impacto | Estado |
|---|---|---|---|
| A | Clon superficial | no se podía subir con fiabilidad a un repositorio nuevo | Resuelto (apartado 5) |
| B | KernelSU-Next era un clon anidado **sin registrar** | publicar tal cual habría dejado el kernel sin KernelSU y sin los cambios locales | Resuelto: archivos normales + parche con la diferencia |
| C | **La versión de KernelSU se calcula con git y, dentro de este repositorio, caía a «versión 1 / v0.0.1»** (no hay `.git` propio de KernelSU) | el manager no habría reconocido bien el kernel compilado desde el repositorio. Lo detectó la compilación de verificación: la cadena del `Image` pasó de `version 33327` a `version 1` (2 676 544 bytes distintos) | Resuelto: `drivers/Makefile` fija 33327 / `v3.4.0-legacy` (los valores del clon original: 3 038 commits y etiqueta `v3.4.0-legacy`); con el arreglo la diferencia con la v14 baja a 1 193 bytes |
| D | Reglas de ignorado heredadas (`.*`, `*.patch`, `*.bin`, `*.gz`, `*.xz`, `patches`, `series`…) y `manager` en `KernelSU/.gitignore` | habrían dejado fuera los parches y 13 archivos de KernelSU (`kernel/manager/`, `.clang-format`, `.vscode/`…) | Resuelto con excepciones y `git add -f`. Hay 22 archivos rastreados que coinciden con alguna regla (13 de KernelSU y 9 heredados de Motorola/Linux); los ya versionados no se ven afectados. Nota para contribuir en `CONTRIBUTING.md` |
| E | El original **no tenía defconfig completo de astro** ni scripts de compilación | no se podía reproducir | Resuelto: `astro_recompiled_defconfig` y `build.sh` |
| F | El `dtc` del árbol (1.4.1) no admite `-@` | falla la compilación de los Device Tree | Resuelto con un `dtc` externo fijado (`fetch-dtc.sh`) |
| G | Los ZIP v10–v14 entregados **no incluyen el `LICENSE` de AnyKernel3** | incumple la condición de su licencia al redistribuir | Resuelto en `make-zip.sh`; los ZIP antiguos siguen sin él |
| H | `astro-check2.sh` llevaba un **ejecutable ARM64 en base64 sin fuente** en el repositorio | binario sin código fuente | Resuelto: se añadió el fuente y un `build.sh` que lo recompila; reproduce el binario incrustado byte a byte |
| I | El README anterior era obsoleto: citaba `astro_defconfig` (**no existe**) y la etiqueta `-4`, sin KernelSU como parte del árbol | información falsa | Resuelto: reescrito |
| J | 20 290 archivos de código sin marcador de licencia; mezcla GPL-2.0 / GPL-3.0 en `KernelSU/uapi` | revisión legal pendiente | **Pendiente**: `LICENSES.md`, apartado 7 |
| K | El `Image` **no sale idéntico byte a byte** entre compilaciones | no se puede comparar el hash del `Image` | Normal: cada compilación incrusta la fecha y un certificado nuevo de firma de módulos (`BUILD.md`) |
| L | El entorno de verificación **se reinició dos veces** durante la compilación de comprobación | no hay una compilación continua medida | La compilación es incremental y se reanudó; ver apartado 11 |
| M | Los mensajes de commit llevan `Co-Authored-By`/`Claude-Session`; el primero habla de «submódulo»; el autor del proyecto es un nombre ficticio | información pública no deseada o inexacta | **Pendiente de decisión del titular** (`astro/docs/GITHUB_PUBLISHING.md`, apartado 0) |
| N | Bluetooth sin analizar, consumo en reposo sin medir, 5 GHz no disponible (el *phy* solo anuncia 2,4 GHz), v14 y arreglo del reinicio suave **sin probar en el teléfono** | estado funcional real | Documentado en README y CHANGELOG |

## 11. Verificaciones

**Comprobado sobre el árbol final antes de empaquetar (2026-12-24):**

| Comprobación | Resultado |
|---|---|
| `git fsck --full --no-dangling` | sin errores (código de salida 0) |
| 10 commits originales frente a los reescritos: árbol, autor, fechas, mensaje | idénticos (se repite sobre el paquete extraído en `VERIFICACION-PAQUETE.txt`) |
| Archivos del original que faltan en la copia | 0 de 61 122 |
| Serie `astro/patches/commits` aplicada con `git am` sobre `b922aa38` (raíz de la etiqueta `-4`) | produce el árbol `0e07732d…`, **idéntico** al de `v13-test` |
| `astro/patches/kernelsu-next/0001-…` aplicado sobre upstream `e5f5ec99` (extraído del clon anidado del original) | `diff -r` frente a `KernelSU/` **vacío** |
| Device Tree: `.dts/.dtsi/.dtso` distintos entre la etiqueta `-9` y `main` | 0 |
| Secretos (claves privadas, tokens de GitHub/AWS/Slack/Google/Anthropic, claves SSH públicas) en todos los archivos rastreados | 0 archivos |
| Datos personales (15 dígitos, MAC, correos) en `astro/`, `*.md`, `build.sh` | solo un correo público de un autor del kernel dentro de un parche de Motorola |
| Binarios rastreados | 26, todos en `Documentation/` (imágenes y PDF) |
| Sintaxis de los 9 scripts de shell del proyecto (`bash -n` o `dash -n`) y compilación de `license-scan.py` | correcta |

**Compilación de verificación desde un clon limpio** (2026-12-22/23; `git clone` del repositorio en `8ff8440c`, `./build.sh -j 2 -v 14`;
`build.sh` descargó el `dtc` con `fetch-dtc.sh`):

* El `.config` generado desde `astro_recompiled_defconfig` es **idéntico al de la v14** (md5 `49150403869c4f8989cec005a679cc4b`),
  igual que `Module.symvers` (md5 `c6437e67c37b9e79feedbfbcea122e54`) y el DTB `sdm710-astro-base.dtb` (md5 `472c1aad…`).
  `kernel.release` = `4.9.227-perf-astro-recompiled`.
* **Los 132 344 símbolos de `vmlinux` salen idénticos** según `llvm-nm -S` (0 diferencias), los 121 434 nombres de `System.map`
  también; mismos 6 módulos `.ko`, mismos 2 overlays `.dtbo` y mismos 3 487 objetos que la v14.
* `Image` de 30 576 664 bytes (igual que la v14). Primera pasada: difería en 2 676 544 bytes por el problema C. **Tras el arreglo
  de `drivers/Makefile` difiere en 1 193 bytes**, y las cadenas distintas son solo la fecha de compilación y el certificado de
  firma de módulos generado en cada compilación.
* **Límite:** el entorno se reinició dos veces y mató la compilación (a los 567 y a los 2 654 objetos de 3 487); `make` es
  incremental y se reanudó (`build.log`, dos marcas «REANUDAR»). El último tramo tardó 205 s. **No hay una compilación continua
  medida de principio a fin.** El arreglo de `drivers/Makefile` se probó con una compilación incremental de 29 s en el clon, con el
  archivo copiado a mano (idéntico al que va en el commit final); el resto de cambios del commit final es documentación, líneas
  `SPDX` en scripts y archivos de `astro/`. La comprobación sobre el commit final está en `VERIFICACION-PAQUETE.txt`.

**Comprobado en pasadas anteriores de esta preparación (no repetido hoy):** `savedefconfig` de `astro_recompiled_defconfig`
idéntico al `.config` de producción; `astro/fetch-dtc.sh` (descarga, idempotencia y SHA-256); `make-zip.sh` genera un ZIP con las
26 entradas comunes **idénticas** al ZIP v14 entregado más el `LICENSE` de AnyKernel3 (27 entradas); `nlband/build.sh` reproduce el
binario incrustado (SHA-256 `aaf7214a…`).

**No verificado (límites reales):**

* Que `Astro-Recompiled-v14.zip` —ni un ZIP hecho con esta compilación— **arranque en el teléfono**: no hay dispositivo en el
  entorno. El estado funcional de README/CHANGELOG sale de lo que informó el usuario o de informes capturados en su teléfono.
* El comportamiento de GitHub al subir el repositorio (no se publicó nada).
* Otras versiones de Clang, otros `dtc` u otros sistemas del anfitrión; los archivos de integración con Android de Motorola
  (`AndroidKernel.mk`, `Androidbp`…).
* Los scripts de `astro/extras/` se ejecutaron con datos simulados, no en el teléfono tras su última edición.
* Las licencias de los binarios que incluye AnyKernel3 y del `dtc` de LineageOS (`LICENSES.md`, apartado 4).

## 12. Elementos que necesitan revisión manual

1. Lo listado en [`LICENSES.md`](LICENSES.md), apartado 7: licencias de `KernelSU/uapi`, archivos sin marcador, elección de licencia
   para lo nuevo (propuesta `GPL-2.0-only`, **pendiente de confirmación del titular**), `scripts/genksyms/compat/stdarg.h`.
2. **Decidir qué es público:** el nombre y correo ficticios de los commits (`Astro Kernel Builder <build@astro.local>`), las líneas
   `Co-Authored-By`/`Claude-Session` de los mensajes y el texto «submódulo» del primer commit.
3. **Probar en el teléfono** la v14 y el arreglo del reinicio suave antes de adjuntar cualquier ZIP a un *Release*.
4. **Reconstruir el ZIP** con `make-zip.sh` (incluye el `LICENSE` de AnyKernel3) si se va a distribuir.
5. Confirmar el nombre del repositorio y su descripción (propuestos en `astro/docs/GITHUB_PUBLISHING.md`).
6. Opcional: conservar una copia del `.git` superficial original (≈ 181 MiB) si se quiere poder demostrar los hashes antiguos; la
   equivalencia de hashes está en `astro/docs/git-history-map.txt`.

## 13. Cómo repetir esta auditoría

```bash
python3 -I astro/audit/license-scan.py --out astro/audit        # inventario y licencias (≈ 25 s)
git fsck --full --no-dangling; git rev-list --all --count        # integridad y número de commits
git grep -I -l -E -e '-----BEGIN ((RSA|EC|DSA|OPENSSH|PGP|ENCRYPTED) )?PRIVATE KEY' -e 'ghp_[A-Za-z0-9]{30,}' -e 'github_pat_[A-Za-z0-9_]{30,}'   # secretos: debe salir vacío
./build.sh && strings -a out/arch/arm64/boot/Image | grep 'welcome to KernelSU'   # compilación; debe decir «version 33327»
```
