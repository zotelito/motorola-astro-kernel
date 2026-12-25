# Astro Recompiled v14 — source release

Kernel Linux **4.9.227** (`4.9.227-perf-astro-recompiled`) para el **Motorola One Fusion** (`astro`, XT2073-2,
Snapdragon 710 / SDM710, arm64) con **KernelSU-Next** (rama *legacy*, ganchos manuales), compilado con
Clang 18.1.3 + ld.lld. Código fuente completo, con historial git, base: Motorola `kernel-msm`, etiqueta
`MMI-RPLS31.Q2-63-10-2-9`.

*English:* source release of the Linux 4.9.227 kernel for the Motorola One Fusion (astro, SDM710) with
KernelSU-Next (legacy branch, manual hooks), built with Clang 18. Documentation is in Spanish; see `BUILD.md`.

## Qué es esta publicación

* **Solo código fuente** (más documentación, scripts de compilación y el historial git). **No hay binarios del
  kernel adjuntos.** Para compilarlo: `./build.sh` (ver `BUILD.md`).
* `kernel-source-release.tar.xz`: el mismo repositorio, ya con `.git`, para tenerlo sin conexión.
* `SHA256SUMS.txt`: hash del `.tar.xz`. Comprueba con `sha256sum -c SHA256SUMS.txt`.

## Estado (resumen honesto)

| Funciona (confirmado en el teléfono) | Con la v… |
|---|---|
| Arranque, táctil, linterna, KernelSU-Next (perfil de aplicaciones y root) | v10 |
| Cámara, banda base (señal y llamadas) | v11 |
| Wi-Fi y punto de acceso a 2,4 GHz | v12 |
| Actualizar/quitar módulos de KernelSU-Next tras reinicio completo, metamódulo | v13 |

* **Sin probar en el teléfono:** el nombre nuevo de la v14 (`…-perf-astro-recompiled`; mismo código que la v13) y el
  arreglo del reinicio suave (`astro/extras/softreboot/`).
* **No disponible:** Wi-Fi de 5 GHz (no depende de un ajuste del kernel).
* **Sin verificar:** Bluetooth, consumo en reposo / sueño profundo.
* Detalle y limitaciones: `CHANGELOG.md`.

## Comprobación del código fuente

Una compilación desde un clon limpio con `./build.sh` reprodujo la v14: mismo `.config`, mismo `Module.symvers`,
mismo DTB y los mismos 132 344 símbolos (nombre y tamaño) en `vmlinux`. Detalles y límites de esa comprobación:
`SOURCE_AUDIT.md`.

## Licencia

GNU GPL versión 2 para el kernel (ver `COPYING`); cada componente de terceros conserva su licencia
(KernelSU-Next: GPL-2.0 en `kernel/` y GPL-3.0 en el resto; AnyKernel3: su propia licencia). Inventario y
asuntos por revisar: `LICENSES.md`.

## Advertencia

Instalar un kernel modificado puede dejar el teléfono sin arrancar y anular garantías. Ten **bootloader
desbloqueado, TWRP y una copia de tu partición `boot` original** antes de probar cualquier ZIP. Se entrega sin
garantía alguna (ver `COPYING`).
