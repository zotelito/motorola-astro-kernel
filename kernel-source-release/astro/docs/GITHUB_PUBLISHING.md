# Guía para publicar este kernel en GitHub (paso a paso, desde una terminal Linux)

Esta guía es para quien **no domina GitHub**. Todo lo hace **tu** cuenta, desde **tu** equipo: nadie más (ni Claude)
publica nada ni usa tus credenciales. Donde pone `TU_USUARIO` escribe tu nombre de usuario de GitHub.

> **Qué se probó y qué no.** Los pasos de `git` que se ejecutan en tu equipo (comprobar el paquete, añadir el remoto, subir
> la rama principal, el resto de ramas y las etiquetas) se ensayaron en el entorno de preparación (Ubuntu 24.04, git 2.43)
> contra un repositorio remoto **local** de prueba. Lo que depende de GitHub —crear el repositorio, iniciar sesión con `gh`,
> *topics*, *Release* y lo que se ve en la web— **no se pudo probar** (no se usaron tus credenciales): sigue la documentación
> de GitHub y de `gh`, que puede cambiar con el tiempo. Si un comando de `gh` falla, el equivalente en la web (indicado en
> cada paso) hace lo mismo.

> **Resumen en 8 líneas** (los detalles, abajo):
> 1. Descarga `kernel-source-release.tar.xz` y `SHA256SUMS.txt`, comprueba el hash y extrae.
> 2. Instala `git` y `gh`; inicia sesión con `gh auth login`.
> 3. Crea en la web un repositorio público **vacío** llamado `astro-recompiled-kernel`.
> 4. `git remote add origin https://github.com/TU_USUARIO/astro-recompiled-kernel.git`
> 5. `git push -u origin main`
> 6. `git push origin --all` y `git push origin --tags`
> 7. Descripción y *topics* en la web.
> 8. *Release* `v14` con el `.tar.xz` y el `SHA256SUMS.txt` adjuntos.

---

## 0. Antes de empezar: qué se hará público

Al publicar el repositorio **todo su historial** se hace público. Revisa esto una vez:

| Dato | Qué llevará |
|---|---|
| Autores de los commits | los de Motorola/Linux (los 2 commits base), y `Astro Kernel Builder <build@astro.local>` (un nombre **ficticio** de la máquina de compilación) para el trabajo del proyecto. Ningún dato personal tuyo. |
| Mensajes de commit | incluyen líneas `Co-Authored-By: Claude …` y `Claude-Session: https://claude.ai/code/session_…`. Ese enlace es de una sesión privada (otras personas no pueden abrirla) pero queda visible. Si prefieres quitarlo **antes** de publicar, avísalo: implica reescribir el historial otra vez. |
| Tus commits nuevos a partir de ahora | usarán el nombre/correo que configures en el paso 2. Para no exponer tu correo real, usa el correo `noreply` de GitHub (paso 2). |
| Credenciales | ninguna: se comprobó que el paquete no contiene contraseñas, tokens ni claves privadas (ver `SOURCE_AUDIT.md`). |

Comprueba tú mismo los autores que se publicarán:

```bash
git log --all --format='%an <%ae>' | sort | uniq -c
```

---

## 1. Descargar, verificar y extraer el paquete

Pon `kernel-source-release.tar.xz` y `SHA256SUMS.txt` en la misma carpeta (por ejemplo `~/Descargas`) y:

```bash
cd ~/Descargas

# 1.1 Comprobar que el archivo no está dañado (debe decir: kernel-source-release.tar.xz: OK)
sha256sum -c SHA256SUMS.txt

# 1.2 Comprobar que el XZ está íntegro (no imprime nada si va bien)
xz -t kernel-source-release.tar.xz

# 1.3 Extraer (crea la carpeta kernel-source-release/ ; necesita algo más de 1 GB libre)
tar -xf kernel-source-release.tar.xz
cd kernel-source-release

# 1.4 Comprobar que el repositorio git funciona
git status                      # debe decir que estás en la rama main y que no hay nada que confirmar
git log --oneline | head -5     # los últimos commits
git branch -a                   # main, experimental, v11-test, v12-test, v13-test
git tag                         # MMI-RPLS31.Q2-63-10-2-4, MMI-RPLS31.Q2-63-10-2-9, v14
```

> Si `git status` se queja de «dubious ownership» (propietario dudoso), es porque extrajiste con otro usuario;
> ejecuta `git config --global --add safe.directory "$PWD"` y repite.

---

## 2. Instalar herramientas y configurar tu identidad

```bash
# CachyOS / Arch:
sudo pacman -S --needed git github-cli xz
# Debian / Ubuntu:
# sudo apt install git gh xz-utils
```

Tu nombre y correo para los commits **que hagas tú** (no cambia los commits ya existentes):

```bash
git config --global user.name  "Tu Nombre o tu usuario"
git config --global user.email "ID+TU_USUARIO@users.noreply.github.com"
```

El correo `noreply` evita publicar tu correo real. Tu `ID` y tu correo `noreply` están en GitHub →
**Settings → Emails** (activa «Keep my email addresses private» y «Block command line pushes that expose my email»).

Iniciar sesión en GitHub desde la terminal (opción más sencilla; se abre el navegador, y **tú** autorizas):

```bash
gh auth login        # elige: GitHub.com → HTTPS → "Login with a web browser"
gh auth setup-git    # deja que git use esa sesión al hacer push
gh auth status       # comprobar
```

<details>
<summary>Alternativa sin <code>gh</code>: token de acceso personal</summary>

GitHub ya no acepta la contraseña de la cuenta por HTTPS. Crea un token en **Settings → Developer settings →
Personal access tokens → Fine-grained tokens → Generate new token**: «Repository access» = solo el repositorio nuevo
(créalo antes, paso 3) y «Permissions → Contents: Read and write». Al hacer `git push`, git pide usuario y contraseña:
usa tu usuario y **el token como contraseña**. No lo guardes en archivos del proyecto ni lo compartas.
</details>

---

## 3. Crear el repositorio público (vacío) en GitHub

**Nombre recomendado:** `astro-recompiled-kernel` (alternativa más «clásica» para kernels Android:
`android_kernel_motorola_astro`).

En la web (https://github.com/new):

1. **Owner:** tu cuenta. **Repository name:** `astro-recompiled-kernel`.
2. **Description** (copia y pega):
   `Linux 4.9.227 kernel for the Motorola One Fusion (astro / SDM710) built with Clang 18 and KernelSU-Next (legacy, manual hooks). Based on Motorola's kernel-msm (MMI-RPLS31.Q2-63-10-2-9).`
3. **Public**.
4. ⚠️ **NO marques** «Add a README file», «Add .gitignore» ni «Choose a license». El repositorio debe quedar
   **completamente vacío**; todo eso ya viene en el paquete. Si lo marcas, el primer `push` será rechazado.
5. Pulsa **Create repository**.

Alternativa por terminal (hace lo mismo; el repositorio queda vacío):

```bash
gh repo create TU_USUARIO/astro-recompiled-kernel --public \
  --description "Linux 4.9.227 kernel for the Motorola One Fusion (astro / SDM710) built with Clang 18 and KernelSU-Next (legacy, manual hooks). Based on Motorola's kernel-msm (MMI-RPLS31.Q2-63-10-2-9)."
```

---

## 4. Subir el código conservando todo el historial

Dentro de `kernel-source-release/`:

```bash
# 4.1 Ver los remotos que trae el paquete: solo "motorola-upstream" (referencia documental, sin credenciales)
git remote -v

# 4.2 Añadir TU repositorio como "origin"
git remote add origin https://github.com/TU_USUARIO/astro-recompiled-kernel.git

# 4.3 Confirmar que la rama principal se llama main
git branch --show-current          # debe imprimir: main

# 4.4 Subir la rama principal (esto sube también todo su historial: ~175 MB, puede tardar varios minutos)
git push -u origin main

# 4.5 Subir el resto de ramas y todas las etiquetas
git push origin --all
git push origin --tags
```

Notas:

* **No hace falta `--force`.** Si git dice `rejected … fetch first`, es que creaste el repositorio con README/licencia:
  bórralo en GitHub (Settings → Danger Zone → Delete) y créalo otra vez **vacío** (paso 3).
* Si falla con `RPC failed; HTTP 400` o `curl 55 … unexpected disconnect` (subidas grandes por HTTPS):
  `git config http.postBuffer 524288000` y repite el `push`.
* El historial **no se reescribe** al subirlo: lo que hay en el paquete es lo que se publica. Los hashes de los
  commits antiguos no coinciden con los del repositorio de trabajo original; la tabla de equivalencias está en
  [`astro/docs/git-history-map.txt`](git-history-map.txt).
* Las etiquetas `MMI-RPLS31.Q2-63-10-2-4` y `-9` son copias, con el mismo nombre que las de Motorola, de las etiquetas
  de Motorola (para documentar de dónde sale el código); **no** son los objetos originales de Motorola.

---

## 5. Rama principal

Al subir a un repositorio vacío, GitHub toma `main` como rama por defecto. Compruébalo en la web:
**Settings → General → Default branch** debe decir `main`. Si dice otra cosa:

```bash
gh repo edit TU_USUARIO/astro-recompiled-kernel --default-branch main
```

---

## 6. Descripción y *topics*

En la web: en la página del repositorio, a la derecha de «About», pulsa la rueda ⚙ y rellena la descripción (la del
paso 3) y los *topics*:

```text
android kernel linux-kernel kernelsu kernelsu-next motorola motorola-one-fusion sdm710 snapdragon-710 astro clang arm64 android-kernel anykernel3
```

Por terminal:

```bash
gh repo edit TU_USUARIO/astro-recompiled-kernel \
  --add-topic android --add-topic kernel --add-topic linux-kernel --add-topic kernelsu \
  --add-topic kernelsu-next --add-topic motorola --add-topic motorola-one-fusion \
  --add-topic sdm710 --add-topic snapdragon-710 --add-topic astro --add-topic clang \
  --add-topic arm64 --add-topic android-kernel --add-topic anykernel3
```

---

## 7. Primera versión (etiqueta) y *Release*

La etiqueta anotada **`v14`** ya viene creada en el paquete, apuntando al commit final de `main`. El paso 4.5 ya la
subió. Compruébalo: `git ls-remote --tags origin v14` (debe mostrar una línea).

Crear el *Release* en la web:

1. Repositorio → **Releases** → **Draft a new release**.
2. **Choose a tag:** selecciona la existente `v14`.
3. **Release title:** `Astro Recompiled v14 — source release`.
4. **Description:** pega el contenido de [`astro/docs/RELEASE_NOTES_v14.md`](RELEASE_NOTES_v14.md).
5. **Attach binaries:** arrastra `kernel-source-release.tar.xz` y `SHA256SUMS.txt` (el límite de GitHub es 2 GiB por archivo).
6. **Publish release**.

Por terminal (ejecuta desde `kernel-source-release/`; ajusta la ruta de la carpeta donde están los dos archivos):

```bash
gh release create v14 \
  --repo TU_USUARIO/astro-recompiled-kernel \
  --title "Astro Recompiled v14 — source release" \
  --notes-file astro/docs/RELEASE_NOTES_v14.md \
  ~/Descargas/kernel-source-release.tar.xz \
  ~/Descargas/SHA256SUMS.txt
```

> **ZIP flasheable (opcional, no incluido):** si algún día adjuntas también un ZIP para TWRP, hazlo **después de
> probarlo en el teléfono** y créalo con `astro/packaging/make-zip.sh` (incluye el `LICENSE` de AnyKernel3, que los
> ZIP v10–v14 antiguos no llevaban). Quien reciba un binario de un kernel GPL tiene derecho a su código fuente: déjalo
> enlazado en la misma página (este repositorio y el `.tar.xz` cumplen esa función).

---

## 8. Comprobar que todo quedó bien

```bash
# 8.1 En un clon nuevo, en otra carpeta (descarga ~175 MB):
cd /tmp
git clone https://github.com/TU_USUARIO/astro-recompiled-kernel.git prueba-clon
cd prueba-clon
git log --oneline | head -5          # el último commit debe ser el mismo que en tu copia local
git rev-list --all --count           # debe coincidir con: git -C ~/Descargas/kernel-source-release rev-list --all --count
git tag                              # v14 y las dos etiquetas MMI-…
ls                                   # README.md BUILD.md CHANGELOG.md … y las carpetas del kernel

# 8.2 Que el .tar.xz de la página de Releases es el mismo que subiste:
cd /tmp && curl -L -O https://github.com/TU_USUARIO/astro-recompiled-kernel/releases/download/v14/kernel-source-release.tar.xz
sha256sum kernel-source-release.tar.xz        # compáralo con el valor de SHA256SUMS.txt
```

En la web, abre `https://github.com/TU_USUARIO/astro-recompiled-kernel` y comprueba:

* El **README** se muestra bajo la lista de archivos (tablas y enlaces a BUILD.md, CHANGELOG.md, LICENSES.md…).
* Los enlaces de los documentos abren (BUILD, CHANGELOG, CONTRIBUTING, LICENSES, SOURCE_AUDIT).
* A la derecha puede aparecer la licencia que GitHub detecta a partir de `COPYING` (el kernel es GPL-2.0). Es solo
  informativo: GitHub no siempre reconoce la licencia en árboles tan grandes y con varias licencias; la referencia
  válida es [`LICENSES.md`](../../LICENSES.md).
* **Branches** muestra 5 ramas y **Tags** muestra 3.
* La pestaña **Releases** muestra `v14` con los dos archivos adjuntos.
* En **Settings → General** ves el nombre, la descripción y los topics.

---

## 9. Cambios futuros (después de la primera publicación)

```bash
git checkout main
# ... edita archivos ...
git add -A
git commit -m "subsistema: resumen corto en imperativo"      # ver CONTRIBUTING.md (normas de commit)
git push
```

Para una versión nueva: sube el cambio, crea la etiqueta (`git tag -a v15 -m "v15"`; `git push origin v15`) y un
nuevo *Release*. Antes de publicar un cambio, repasa [CONTRIBUTING.md](../../CONTRIBUTING.md): SELinux/Seccomp no se
debilitan, no se tocan EFS/persist/modem, no se suben binarios propietarios ni logs con IMEI/serie/MAC.

---

## 10. Problemas frecuentes

| Mensaje | Qué significa / solución |
|---|---|
| `fatal: Authentication failed` / `could not read Username` | no has iniciado sesión: `gh auth login` y `gh auth setup-git` (paso 2) |
| `remote: Permission to … denied` | estás usando otra cuenta, o el token no tiene permiso de escritura en *Contents* |
| `! [rejected] main -> main (fetch first)` | el repositorio no estaba vacío (paso 3.4): recréalo vacío |
| `error: remote origin already exists` | `git remote set-url origin https://github.com/TU_USUARIO/astro-recompiled-kernel.git` |
| `RPC failed; HTTP 400` / `unexpected disconnect` | `git config http.postBuffer 524288000` y reintenta |
| `refname 'v14' is ambiguous` | no debe pasar (el paquete no tiene una rama `v14`, solo la etiqueta); si lo ves, `git branch -a` para revisar |
| Quiero empezar de cero | borra el repositorio en GitHub (Settings → Danger Zone) y repite desde el paso 3; la carpeta local no se toca |
