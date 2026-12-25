# astro/ — material propio de este proyecto

Todo lo que **no es** código original del kernel Linux/Motorola/KernelSU y se añadió para mantener, compilar,
empaquetar y auditar este kernel. Nada de aquí se compila dentro del kernel.

| Ruta | Qué contiene |
|---|---|
| `fetch-dtc.sh` | descarga el `dtc` externo necesario (commit y SHA-256 fijados; ver `BUILD.md`, apartado 4) |
| `packaging/anykernel.sh` | script de AnyKernel3 para este dispositivo (copia exacta del usado en los ZIP v10–v14) |
| `packaging/make-zip.sh` | crea el ZIP flasheable (descarga AnyKernel3 en el commit fijado y conserva su licencia) |
| `packaging/ANYKERNEL3-LICENSE.txt` | copia de la licencia de AnyKernel3 (su README exige conservarla al redistribuir binarios) |
| `patches/commits/` | los 8 commits de código desde la base de Motorola hasta la v14, como parches `git format-patch` (`git am`). `0002` («.gitignore y README») quedó reemplazado. No incluyen los commits de preparación de la publicación |
| `patches/kernelsu-next/` | diferencia exacta de `KernelSU/` respecto a upstream (commit `e5f5ec99`) |
| `docs/config-vs-motorola-base.txt` | los 54 símbolos de configuración que difieren de la base de Motorola (`sdm670-perf_defconfig` + `astro-default.config`) |
| `docs/git-history-map.txt` | equivalencia entre los hashes de commit originales y los de este repositorio |
| `docs/GITHUB_PUBLISHING.md` | guía para publicar en GitHub |
| `docs/RELEASE_NOTES_v14.md` | texto para el *Release* |
| `audit/license-scan.py` | escáner de licencias (Python estándar, solo lectura): `python3 -I astro/audit/license-scan.py --out astro/audit` |
| `audit/license-summary.txt`, `license-no-marker.txt`, `inventory.txt` | resultados del escáner (ver `LICENSES.md` y `SOURCE_AUDIT.md`) |
| `extras/softreboot/` | notas y scripts de Termux (root) sobre el «reinicio suave» de KernelSU-Next, incluida la mitigación con wake lock |
| `extras/diagnostics/` | scripts de diagnóstico de solo lectura (`astro-check2.sh`, `astro-idle.sh`); el único cambio que hace `astro-check2.sh` es recrear el `config.toml` que falte del metamódulo Magic Mount |
| `extras/diagnostics/nlband/` | código fuente (`nlband.c`) del pequeño ejecutable ARM64 que `astro-check2.sh` lleva **incrustado en base64** (consulta nl80211: bandas y canales del Wi-Fi, como `iw phy`) y `build.sh`, que lo recompila con la orden exacta y comprueba que sale **idéntico** (SHA-256 `aaf7214a…`, verificado con Clang/LLD 18.1.3) |

Los scripts de `extras/` están pensados para ejecutarse **en el teléfono** (Termux con root), no en el PC.
Cada uno explica al inicio qué hace. Los que generan informes **enmascaran** (sustituyen por `<oculto>`) IMEI/serie, MAC y nombres de redes antes de guardarlos; aun así, **revisa el informe antes de compartirlo**.
