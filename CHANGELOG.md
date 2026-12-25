# CHANGELOG.md

Historial de cambios de **Astro Recompiled** (kernel Linux 4.9.227 para Motorola One Fusion «astro»,
SDM710, con KernelSU-Next legacy y ganchos manuales).

* Las versiones **v4 a v9** fueron compilaciones de prueba durante la integración y **no tienen
  registro individual**; su trabajo está resumido en la entrada «Integración inicial». No se inventa
  aquí un detalle que no se guardó.
* Los hashes de commit son los de **este** repositorio. El historial se reescribió una vez para
  poder publicarlo (ver [SOURCE_AUDIT.md](SOURCE_AUDIT.md), «Historial git»); la tabla de equivalencias
  con los hashes antiguos está en [`astro/docs/git-history-map.txt`](astro/docs/git-history-map.txt).
* «Probado» significa que lo confirmó el usuario en su teléfono o un informe capturado en él; lo que
  solo se comprobó compilando está marcado como **no probado en el teléfono**.
* Entorno de referencia del proyecto: Motorola One Fusion `XT2073-2`, vendor/firmware
  `RPLS31.Q2-63-10-2-9` (Android 11) y GSI ArrowOS 13.1 (Android 13).

---

## [Publicación del código fuente] — 2026-12-22/23 (etiqueta `v14` de este repositorio)

Cambios hechos al preparar este repositorio para publicarlo. **No hay cambios de código del kernel salvo uno de
compilación (el primero de la lista); el binario resultante es el de la v14.**

* **`drivers/Makefile`: se fija la versión que KernelSU-Next informa** (`KSU_VERSION_OVERRIDE=33327`,
  `KSU_VERSION_TAG_OVERRIDE=v3.4.0-legacy`). Lo descubrió la compilación de comprobación desde un clon limpio:
  KernelSU-Next calcula su versión con su propio historial git (`30000 + commits + 289`); en este repositorio va
  incluido sin `.git`, así que caía a «versión 1 / v0.0.1» y el manager no habría reconocido el kernel. Con el
  fijado, la cadena de `Image` vuelve a ser `KernelSU: welcome to KernelSU version 33327, package name
  com.rifsxd.ksunext`, como en la v10–v14. Si `KernelSU/` vuelve a ser un clon git, no se fija nada.
* KernelSU-Next deja de ser un clon anidado sin registrar y se incluye como archivos normales (153 archivos,
  con las modificaciones locales; la diferencia exacta respecto a upstream está en `astro/patches/kernelsu-next/`).
* Nuevo `arch/arm64/configs/astro_recompiled_defconfig` (equivale al `.config` de la v14; comprobado).
* Nuevos: `build.sh`, `astro/fetch-dtc.sh`, `astro/packaging/` (AnyKernel3: `anykernel.sh`, `make-zip.sh`, licencia),
  `astro/extras/`, `astro/patches/`, `astro/audit/`, `astro/docs/` y los documentos de la raíz (README, BUILD,
  CHANGELOG, CONTRIBUTING, LICENSES, SOURCE_AUDIT), `.gitignore` y `.gitattributes`.
* Cabeceras `SPDX-License-Identifier: GPL-2.0-only` en los scripts propios nuevos.
* Historial git: se convirtieron en raíces normales los dos commits que estaban en el límite del clon superficial
  (los árboles, autores, fechas y mensajes no cambian; solo los hashes). Ver
  [`astro/docs/git-history-map.txt`](astro/docs/git-history-map.txt).

---

## [v14] — 2026-12-21 — «Astro Recompiled»

**No cambia ninguna línea de código del kernel respecto a la v13; solo el nombre.**

* `CONFIG_LOCALVERSION="-perf-astro-recompiled"` y compilación con `LOCALVERSION=` vacío (sin el `+` de git):
  `uname -r` pasa de `4.9.227-perf+` a `4.9.227-perf-astro-recompiled`.
* Seguridad con los módulos del vendor: `kernel/module.c: same_magic()` (código original de Linux)
  ignora la primera palabra del `vermagic` (la versión) cuando el módulo trae CRCs, y se compara el resto
  (`SMP preempt mod_unload modversions aarch64`), idéntico al de la v13. Los módulos del vendor se cargan por
  ruta fija (`/vendor/lib/modules`).
* Se añade el defconfig `arch/arm64/configs/astro_recompiled_defconfig` (la configuración de producción de
  la v14; ver [BUILD.md](BUILD.md)).
* Verificación hecha (sin teléfono): `Module.symvers` idéntico al de la v13 (md5 `c6437e67…`, 0 CRC cambiados),
  DTB idéntico, mismos 132 344 símbolos en `vmlinux` (solo cambian de tamaño `linux_banner`, `vermagic` y
  `kernel_config_data`, +16 bytes cada uno por el nombre más largo).
* **No probada en el teléfono todavía.**
* Fuera del kernel: `astro/extras/softreboot/astro-softreboot-fix.sh` (ver «Reinicio suave» más abajo).

## [v13] — 2026-12-19 — módulos se actualizan en un arranque completo

* **Corregido** (`selinux: let init exec ksud under nosuid /data`, commit `48bfbfa0`, 1 archivo,
  `security/selinux/hooks.c`, +17 líneas): `/data` está montado `nosuid` y, en este 4.9, `check_nnp_nosuid()`
  solo acepta transiciones de dominio hacia tipos *acotados*. La acción `exec u:r:ksu:s0 root -- /data/adb/ksud
  <post-fs-data|services|boot-completed>` que lanza `init` fallaba con `EACCES`
  (`op=security_bounded_transition seresult=denied oldcontext=u:r:init:s0 newcontext=u:r:ksu:s0`, 3 veces por
  arranque). Resultado: en un arranque completo `ksud` **nunca** ejecutaba sus etapas; no se aplicaban
  actualizaciones ni eliminaciones de módulos, ni corrían los scripts de módulos ni el metamódulo. Con
  «reinicio suave» sí funcionaba (las etapas se ejecutan dentro de `ksud`, ya en dominio `ksu`).
* Ahora `check_nnp_nosuid()` llama a `is_ksu_transition()` (ya incluida en KernelSU para kernels ≤ 4.19), que solo
  acepta `u:r:init:s0` → `u:r:ksu:s0`. **SELinux sigue en *enforcing*; no se relaja ninguna otra transición;
  no se toca Seccomp.** Si KernelSU no está, la comprobación nunca da verdadero.
* Cambio de comportamiento esperado: desde la v13 los módulos instalados **sí se ejecutan en cada arranque
  completo**. Un módulo defectuoso ahora puede afectar al arranque (marcha atrás: reflashear la v12 o la v11).
* Probado (informe capturado en el teléfono con la v13): `ksud` ejecuta sus etapas en el arranque completo, la
  actualización pendiente de un módulo se aplicó y el metamódulo Magic Mount-rs montó bien
  («`Magic Mount ok=1`») una vez creado el archivo `/data/adb/magic_mount/config.toml` que le faltaba
  (era un problema del módulo, no del kernel).
* Wi-Fi 5 GHz: **no es un interruptor de kernel**; ver «Limitaciones conocidas».

## [v12] — 2026-12-19 — Wi-Fi y punto de acceso

* **Corregido** (causa raíz del Wi-Fi roto, `bcd7e4ce`): `genksyms` (4.9) no entiende `__builtin_va_list` y la forma en
  que registra `va_list` depende del **orden** de los dos `typedef` del `<stdarg.h>` del compilador (GCC y
  Clang ≤ 17: `va_list` primero; Clang ≥ 18: `__gnuc_va_list` primero). Con Clang 18 cambiaba el CRC de toda
  exportación que recibe un `va_list` (`vsnprintf`, `vscnprintf`, `vprintk`, `seq_vprintf`…) y los módulos
  precompilados del vendor (compilados con Clang 10) eran rechazados: `wlan: disagrees about version of symbol
  vsnprintf`; `mmi_annotate`/`mmi_info` tampoco cargaban. Solución: para `genksyms` (y solo para él) se
  preprocesa con `scripts/genksyms/compat/stdarg.h`, que reproduce el orden antiguo, vía `scripts/Makefile.build`.
  El código compilado **no cambia**; solo los CRC de 20 exportaciones con `va_list` (p. ej. `vsnprintf`
  `0xe772589a` → `0x99195078`).
* **Añadido** (`a37c142b`): `CONFIG_MODVERSIONS_VALIST_COMPAT` (`init/Kconfig`, `kernel/module.c`): red de
  seguridad que acepta una discrepancia de CRC únicamente para esas 20 exportaciones y lo registra en `dmesg` con
  ambos CRC. Activa en el defconfig. Si se confirma que nunca se usa, se podrá quitar.
* **Cambiado** en KernelSU-Next: el log `handle_setresuid` pasa de `pr_info` a `pr_debug` (220 líneas en 160 s).
* Probado en el teléfono: Wi-Fi y punto de acceso 2,4 GHz funcionan.

## [v11] — 2026-12-17 — cámara y banda base

* **Sincronización con el tag oficial de Motorola `MMI-RPLS31.Q2-63-10-2-9`** (el del vendor instalado,
  `38416c5a`): aplica la diferencia oficial `-4 … -9` (30 archivos: binder, adsprpc, msm_drv, kgsl, ion, tty,
  USB gadget, eventpoll, signalfd, ganchos LSM de binder, colas de espera, sctp, huge_memory, iov_iter, qrtr,
  socket). Se aplicó con fusión limpia, sin conflictos. Efecto secundario: cabeceras muy incluidas (`wait.h`,
  `lsm_hooks.h`, `security.h`, `tty.h`) ⇒ recompilación completa. De 10 946 símbolos exportados solo cambian los
  CRC de 4 funciones SCTP que ningún módulo del vendor usa.
* **Añadido** (`9a221b37`): `CONFIG_MMI_UNIT_INFO_FALLBACK` (`drivers/soc/qcom/mmi-unit-info-fallback.c`): publica
  en SMEM (ítem 134, 1024 bytes) el registro «unit info» que el firmware del módem lee y que normalmente escribe
  el módulo `mmi_info.ko`. Mismas fuentes de datos (`/chosen`, `androidboot.*`), misma estructura y tamaño; si
  luego carga `mmi_info.ko`, escribe lo mismo (inofensivo). No imprime serie ni código de barras, no crea entradas
  en `/proc` ni sysfs, y **no toca EFS, persist, FSG, modemst ni el Device Tree**. Se documentó como
  *hipótesis no demostrada*; en la práctica, con la v11 funcionaron la cámara y la banda base. (Después se supo
  que la causa de fondo de que `mmi_annotate`/`mmi_info` no cargasen era la del `va_list`, corregida en la v12.)
* **Cambiado** (configuración): `CONFIG_LOG_BUF_SHIFT` 17 → 19 (buffer de log del kernel de 128 KB a 512 KB;
  solo diagnóstico).
* Probado en el teléfono: cámara y banda base (señal y llamadas) funcionan; Wi-Fi y punto de acceso seguían rotos.

## [v10] — 2026-12-16 — KernelSU-Next funcional

Archivos: `arch/arm64/{Kconfig,Makefile}`, `arch/arm64/boot/dts/qcom/Makefile`, `fs/exec.c`, `fs/read_write.c`,
`include/linux/seccomp.h`, `init/Kconfig`, `scripts/link-vmlinux.sh`, `security/selinux/{hooks.c,ss/services.c}`
(commit `8f516941`; 10 archivos, +100 −30) y los cambios a KernelSU-Next listados más abajo.

* **Corregido — inundación del AVC.** KernelSU modifica la política en memoria y vacía el caché AVC;
  `avc_ss_reset(seqno)` con un contador privado dejaba `latest_notif` por encima de `latest_granting` y
  `avc_insert()` rechazaba todas las entradas (≈20 000 líneas/s `seqno 1 < latest_notif 2`). Se añade
  `ksu_selinux_bump_seqno()` en `security/selinux/ss/services.c`, que avanza el contador de la propia política.
* **Corregido — RTIC / ld.lld.** `selinux_enforcing` y `ss_initialized` estaban en la sección `.bss_rtic` (solo
  para RTIC, que aquí no está activo); `ld.lld` la coloca dentro de `.rodata` (solo lectura) y la primera
  escritura fallaba. Pasan a `.bss` normal; SELinux sigue en *enforcing*.
* **Cambiado — ganchos de KernelSU.** Gancho único en `do_execveat_common()` para `execve`/`execveat` nativo y
  compat (`ksu_handle_execveat_ksud` mientras `ksu_execveat_hook`, y `ksu_handle_execveat_sucompat`), en lugar de
  ganchos en cada `SYSCALL_DEFINE`; el gancho de `read()` pasa a `ksu_handle_sys_read(fd)`.
* **Cambiado — Seccomp.** `include/linux/seccomp.h`: `atomic_t filter_count` (lo usa KernelSU-Next) cabe en el
  relleno entre `mode` y `filter`, así que `sizeof(struct seccomp)` y los desplazamientos de `task_struct` no
  cambian; está oculto de `genksyms` (`#ifndef __GENKSYMS__`) para no alterar los CRC de los módulos del vendor.
  **Seccomp sigue activo.**
* **Cambiado — compatibilidad de módulos.** `CONFIG_ARM64_MODULE_PLTS` pasa a ser seleccionable (cambia el
  `module_layout`, y por tanto el CRC, que debe coincidir con los módulos del vendor).
* **Cambiado — compilación.** `KALLSYMS_BASE_RELATIVE` no se activa en ARM64 (`ld.lld` emite `_text` y otros
  símbolos como absolutos y `scripts/kallsyms` los rechaza en modo relativo); `-@` en `DTC_FLAGS` y los
  objetivos `.dtbo` de `arch/arm64/boot/dts/qcom/Makefile` se reactivan (hace falta un `dtc` externo, ver
  [BUILD.md](BUILD.md)).
* Probado en el teléfono: arranca, KernelSU-Next reconoce el kernel, el perfil de aplicaciones funciona y hay
  acceso root real. Según lo informado antes de instalar la v11, en la v10 seguían sin funcionar la cámara,
  la banda base y el Wi-Fi.

## [2026-12-08] — Integración inicial de KernelSU-Next y arreglos para Clang 18

Commit `2122db19` («arm64: astro: Add KernelSU-Next v3.4.0-legacy + Clang 18 fixes») sobre el árbol oficial
`MMI-RPLS31.Q2-63-10-2-4`:

* KernelSU-Next (rama `legacy`) para el kernel 4.9 con **ganchos manuales**: `drivers/Kconfig` y `drivers/Makefile`
  lo enlazan desde `KernelSU/`; los puntos de enganche están en `fs/exec.c`, `fs/read_write.c`, `fs/open.c`,
  `fs/stat.c`, `drivers/input/input.c`, `kernel/reboot.c`, `security/selinux/` y `include/linux/seccomp.h`. También
  se añadieron `path_umount()` (`fs/namespace.c`, `fs/internal.h`) y los accesores `selinux_cred()`/`selinux_inode()`
  que necesita KernelSU.
* Arreglos para compilar con Clang 18 + `ld.lld`: `-integrated-as` en el `Makefile`; vdso con `-fuse-ld=lld`;
  macro `dcache_by_line_op` de `arch/arm64/include/asm/assembler.h` simplificada (el ensamblador integrado no
  admite la comparación `.if`); operando `umov` y separadores `\n\t` en `arch/arm64/crypto/aes-ce-cipher-core.c`;
  `.weak` movido tras `ENTRY()` en `arch/arm64/lib/mem{cpy,move,set}.S`; `-m aarch64linux` en `cmd_make_builtin`
  (`scripts/Makefile.build`, para el enlace de directorios vacíos con `ld.lld`); `(void)` en
  `drivers/tty/diag/tty_diag.c`; detección de LLD en `arch/arm64/Makefile` (sin `-pie -shared`).
* Las versiones v4–v9 (compilaciones de prueba hasta que el kernel arrancó con KernelSU-Next) no tienen detalle
  individual; en ellas se fueron encontrando los problemas anteriores.

## Base

* `b922aa38` = tag anotado `MMI-RPLS31.Q2-63-10-2-4` («Astro push for Android 11», Marcelo Bissaro, 2022-03-25):
  fuente de Motorola `MotorolaMobilityLLC/kernel-msm` para astro, Linux 4.9.227.
* `21555cba` = tag anotado `MMI-RPLS31.Q2-63-10-2-9` (Marcelo Bissaro, 2023-06-26); solo alcanzable por esa etiqueta
  (ver git-history-map). La v11 incorporó su diferencia respecto a `-4`.

---

## Cambios en KernelSU-Next (directorio `KernelSU/`)

Base: `https://github.com/KernelSU-Next/KernelSU-Next`, rama `legacy`, commit `e5f5ec998de88b9fc43c62cff8f7ae12d3f4800a`
(`v3.4.0-legacy-33-ge5f5ec99`). En este repositorio se incluye **el código ya modificado** (commit `28b9858e`); la
diferencia exacta respecto a la base (10 archivos, +162 −15) está en
[`astro/patches/kernelsu-next/0001-local-changes-on-top-of-v3.4.0-legacy-33-ge5f5ec99.patch`](astro/patches/kernelsu-next/0001-local-changes-on-top-of-v3.4.0-legacy-33-ge5f5ec99.patch)
(se comprobó que aplicarlo sobre la base reproduce `KernelSU/` exactamente).

1. **Compatibilidad con 4.9**: se usan `ksu_kernel_read_compat()`/`ksu_kernel_write_compat()` en lugar de
   `kernel_read()`/`kernel_write()` (`apk_sign.c`, `throne_tracker.c`, `allowlist.c`, `preinit.c`, `ksud_integration.c`).
2. **Reconocimiento del manager («coronación»)**: en FBE con fscrypt v1 (kernels < 5.4) la clave se busca en los
   llaveros del proceso que llama; `ksu_cred` se creó en el arranque del kernel sin llavero de sesión, así que no
   podía leer `/data/app` en un arranque temprano. Se adopta el llavero de sesión (heredado de `init`) del primer
   proceso de usuario (`ksu_cred_adopt_session_keyring()`), se rastrea `packages.list` ya en `post-fs-data`
   (`boot_event.c`) y se repite el rastreo, con límite de frecuencia (cada 4 s, máximo 90 veces), mientras no haya
   manager (`ksu_try_crown_manager()`, llamado desde `ksu_handle_setresuid`). Más mensajes de log útiles.
3. **Nivel de UAPI**: el árbol declara UAPI 6, pero el manager y `ksud` publicados (v3.4.1/v3.4.2) exigen
   coincidencia exacta con 5 (el 6 solo añade cosas). `kernel/supercall/dispatch.c` informa `KSU_REPORT_UAPI_VERSION`
   (5 por defecto; se puede cambiar al compilar).
4. **AVC**: `kernel/selinux/rules.c` usa `ksu_selinux_bump_seqno()` (ver v10).
5. **Ruido de log**: `handle_setresuid` en `pr_debug` (v12).

Paquete del manager reconocido por el kernel: se fija con `KSU_MANAGER_PACKAGE=com.rifsxd.ksunext` al compilar.

---

## Reinicio suave de KernelSU-Next (fuera del kernel)

Problema: «Reinicio suave» desde KernelSU parpadea una vez en el logo, apaga la pantalla y hay que pulsar
power varias veces. Causa hallada (informe capturado con la v13): al detenerse el framework no queda ningún wake lock
y el kernel **entra en suspensión 27 veces**; `ksud` (el propio reinicio suave) queda congelado y el controlador de
pantalla apaga/enciende el panel en cada suspensión. El brillo alto→bajo al terminar es comportamiento normal de
Android. Es un problema de espacio de usuario (suspensión sin framework), no del kernel.

Mitigación: `astro/extras/softreboot/astro-softreboot-fix.sh instalar` crea dos scripts que KernelSU-Next ya ejecuta
(`/data/adb/emulated-soft-reboot.d/` toma un wake lock con caducidad de 120 s; `/data/adb/boot-completed.d/` lo libera).
Efecto secundario: el CPU no duerme durante los ~15–30 s del reinicio suave. **No probado en el teléfono.**
El lugar de fondo para corregirlo es `ksud` (`soft_reboot()`), candidato a aporte a KernelSU-Next.

---

## Limitaciones conocidas

* **Wi-Fi de 5 GHz no disponible.** El `phy` solo anuncia 2,4 GHz; no existe un interruptor de kernel. Lo deciden
  el driver `wlan.ko` del vendor (qcacld-3.0), el firmware/BDF, `WCNSS_qcom_cfg.ini` y el framework; el kernel
  usa la misma configuración Wi-Fi que el de fábrica. Punto de acceso solo a 2,4 GHz.
* **Bluetooth: sin verificar** (`bt-reset-gpio not provided in devicetree` en el log; no se analizó).
* **Consumo en reposo / sueño profundo: sin medir** (`astro/extras/diagnostics/astro-idle.sh` nunca se ejecutó).
* **v14 y el arreglo del reinicio suave: no probados en el teléfono.**
* **Compilador distinto al de fábrica**: Motorola usó Clang 10.0.7; aquí Clang 18.1.3. Evaluar Clang 12 queda como
  experimento pendiente.
* **Diferencias de configuración respecto a Motorola**: 54 símbolos (CoreSight, criptografía ARM64 CE, KASLR/RELOCATABLE
  y `MODULE_SIG_FORCE` desactivados, `HZ` 300…; lista en `astro/docs/config-vs-motorola-base.txt`).
* El driver táctil Himax muestra una advertencia al intentar cargar su firmware durante el *resume* con
  `usermodehelper` deshabilitado; se recupera solo. Es comportamiento del driver de Motorola.
* Los ZIP v10–v14 publicados antes **no incluían el archivo `LICENSE` de AnyKernel3** (su README lo exige para
  redistribuir binarios); el empaquetador de este repositorio (`astro/packaging/make-zip.sh`) sí lo incluye.
* La compilación **no es reproducible bit a bit**; ver [BUILD.md](BUILD.md).
