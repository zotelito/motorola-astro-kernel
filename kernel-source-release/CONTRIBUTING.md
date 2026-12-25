# CONTRIBUTING.md — Cómo contribuir

¡Gracias por querer ayudar! Este proyecto es un kernel Linux 4.9 para **un solo dispositivo** (Motorola
One Fusion «astro», SDM710) con KernelSU-Next. Las contribuciones más útiles son: informes de errores
bien documentados, pruebas en el teléfono, y parches pequeños y explicados.

El mantenimiento es de una sola persona y sin garantías de plazos. Sé paciente.

## 1. Antes de empezar

1. Lee el [README](README.md), [BUILD.md](BUILD.md) y las «Limitaciones conocidas» del
   [CHANGELOG](CHANGELOG.md): muchos problemas ya están identificados.
2. Compila con la receta de `build.sh` (Clang 18.1.3). Otros compiladores **no están verificados**; si usas otro,
   dilo en tu informe.
3. Todo el código del kernel es **GPL-2.0** (ver [LICENSES.md](LICENSES.md)). Al enviar un cambio aceptas que se
   publique bajo la licencia del archivo que modificas. Los archivos **nuevos** llevan
   `SPDX-License-Identifier: GPL-2.0-only` (o la que corresponda si es código de terceros; indícalo).

## 2. Reglas del proyecto (no negociables)

Estas reglas vienen de las restricciones con las que se desarrolló el kernel; un cambio que las rompa será rechazado:

* **No debilitar la seguridad:** SELinux sigue en *enforcing*, Seccomp y los filtros siguen activos. Nada de
  «poner SELinux en permisivo» como arreglo.
* **No tocar** EFS, `persist`, FSG, `modemst1` ni `modemst2`, ni código que escriba en ellos.
* **No incluir binarios propietarios** (firmware, blobs, módulos `.ko` precompilados, imágenes de boot) ni
  claves privadas. Los módulos del vendor se usan tal cual vienen en la partición `vendor` del teléfono.
* **Mantener la compatibilidad de ABI de módulos con el vendor Android 11** (`RPLS31.Q2-63-10-2-9`): si
  tu cambio altera `struct module`, `task_struct`, estructuras exportadas o el orden de `va_list` en `genksyms`,
  los módulos del vendor (Wi-Fi, sensores, etc.) dejarán de cargar. Compara `Module.symvers` antes y después.
* **No cambiar de compilador ni de `dtc`** dentro de un cambio funcional; hazlo en un cambio aparte.
* **Nada de overclock, subidas de voltaje ni opciones modernas no soportadas por 4.9.**
* **No activar opciones de configuración «a ciegas».** Explica qué hace la opción y por qué la necesitas.
* **No modificar el Device Tree sin justificación** (qué problema real resuelve y cómo se comprobó).
* No renombrar ni reformatear archivos masivamente: haz cambios pequeños y revisables.

## 3. Cómo enviar cambios

1. Haz un *fork* y crea una rama desde `main` (o desde `experimental` si es algo arriesgado):
   `git checkout -b arreglo-corto-descriptivo`.
2. Haz cambios **pequeños, de un solo propósito**, y compílalos con `./build.sh`.
3. Comprueba y cuenta qué probaste. **No digas «funciona» si solo compiló**: distingue «compila» de «probado en el
   teléfono» y di qué versión de firmware/ROM usaste.
4. Abre un *pull request* hacia `main` (o `experimental`) explicando: el problema, la causa, la solución, los
   efectos secundarios posibles y cómo revertirlo.

### Ramas

| Rama | Uso |
|---|---|
| `main` | estado publicado y verificado más reciente |
| `experimental` | cosas por probar (p. ej. ideas de Wi-Fi/5 GHz); puede no arrancar |
| `v11-test`, `v12-test`, `v13-test` | historial de las compilaciones de prueba, conservadas como referencia |

### Un detalle de `.gitignore`

El árbol hereda reglas de ignorado muy amplias (`.*`, `*.patch`, `*.bin`, `*.gz`, `*.xz`…) y `KernelSU/.gitignore` añade la regla
`manager`, que también coincide con la carpeta `KernelSU/kernel/manager/`. Los archivos que **ya** están versionados se siguen
versionando sin problema; para añadir un archivo **nuevo** que coincida con alguna de esas reglas hay que usar
`git add -f <archivo>` y comprobar con `git status` que aparece. Para saber qué regla afecta a una ruta:
`git check-ignore --no-index -v <ruta>`.

## 4. Mensajes de commit

* Primera línea de **hasta ~72 caracteres**, con el formato `subsistema: resumen en imperativo`
  (por ejemplo `selinux: let init exec ksud under nosuid /data` o `kbuild: genksyms: keep the va_list order`).
* Línea en blanco y luego el cuerpo: **qué** problema había (con síntomas/logs relevantes), **por qué** ocurría,
  **qué** cambia y **qué efectos secundarios** tiene. Cuando algo sea una hipótesis, dilo.
* Una idea por commit. No mezcles formato con cambios funcionales.
* Opcional pero bienvenido: `Signed-off-by: Tu Nombre <tu@correo>` (Developer Certificate of Origin,
  <https://developercertificate.org/>).
* Si usaste ayuda de una IA, puedes indicarlo con una línea `Co-Authored-By:`; el historial existente ya lo hace.

## 5. Cómo reportar un error

Abre un *issue* con:

1. **Versión del kernel** (`uname -r` y `uname -v`) y de qué ZIP/commit viene.
2. **Dispositivo y firmware**: modelo (`XT2073-2`, etc.), versión del vendor/firmware, ROM o GSI y su versión de Android.
3. **Cómo reproducirlo**, qué esperabas y qué pasó.
4. **Logs** relevantes: `dmesg`, `logcat` o `/sys/fs/pstore/*` si hubo reinicio. Recorta a lo necesario.
5. Si usas KernelSU-Next: versión del manager y de `ksud`, y los módulos instalados.

> **Privacidad:** antes de publicar un log, **borra** IMEI, número de serie, direcciones MAC, nombres de redes Wi-Fi
> (SSID), cuentas y números de teléfono. Estos datos aparecen en `dmesg`, `getprop` y los informes de error.
> Los scripts de `astro/extras/` evitan recoger esos datos, pero revisa el resultado tú mismo.

Los problemas de **seguridad** (por ejemplo una forma de escalar privilegios) repórtalos en privado al
mantenedor en lugar de en un *issue* público, usando la función «Report a vulnerability» de GitHub si está activada.

## 6. Qué cosas no son del kernel

Antes de abrir un *issue*, comprueba si el problema es de otra capa; se han visto varios casos en este proyecto:

* Un módulo de KernelSU (p. ej. el metamódulo Magic Mount) que falla por su propia configuración.
* El Wi-Fi de **5 GHz**: lo deciden el driver `wlan.ko`, el firmware y el framework, no un ajuste del kernel.
* El comportamiento de Android al terminar de arrancar (brillo) o al detener el framework (suspensión).
