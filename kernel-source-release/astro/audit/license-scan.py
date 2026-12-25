#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""
license-scan.py - inventario de licencias, titulares de copyright y archivos del repositorio.

Uso (desde la raiz del repositorio):
    python3 -I astro/audit/license-scan.py [--out astro/audit]

Que hace (solo lectura, sin red):
  * toma la lista de archivos RASTREADOS por git (git ls-files);
  * lee la cabecera (primeros 16 KiB) de cada archivo de texto;
  * clasifica por marcadores de licencia: SPDX-License-Identifier, avisos de texto
    (GPL/LGPL/BSD/MIT/ISC/Apache/dominio publico) y MODULE_LICENSE("...");
  * cuenta titulares de copyright (lineas "Copyright (c) <anios> <titular>");
  * escribe en --out:
      license-summary.txt        resumen y conteos
      license-no-marker.txt      archivos de codigo SIN ningun marcador reconocido
      inventory.txt              archivos y bytes por directorio y por extension

Es una heuristica: un archivo "sin marcador" NO significa que no tenga licencia; en el
kernel Linux 4.9 el archivo COPYING (GPL-2.0) cubre el arbol salvo indicacion contraria.
Un archivo con marcador tampoco queda "validado legalmente": la clasificacion solo
refleja lo que dice su cabecera.
"""
import argparse
import collections
import os
import re
import subprocess
import sys

HEAD_BYTES = 16384
SOURCE_EXT = {
    ".c", ".h", ".s", ".S", ".dts", ".dtsi", ".dtso", ".lds", ".y", ".l", ".sh", ".py", ".pl",
    ".awk", ".cocci", ".mk", ".bp", ".gperf", ".ihex", ".rs",
}
SOURCE_NAMES = ("Kconfig", "Makefile", "Kbuild", "Android.mk", "Androidbp")

# La etiqueta SPDX solo cuenta si va al principio de una linea (tras un posible inicio de comentario);
# asi no se confunden las menciones en documentacion, ni este mismo script, con una etiqueta real.
SPDX_RE = re.compile(rb"(?m)^[ \t]*(?://|/\*+|\*+|#+|;+|\.\.|--|<!--|%+|@c)?[ \t]*SPDX-License-Identifier:[ \t]*([^\r\n]*)")
MODLIC_RE = re.compile(rb'MODULE_LICENSE\s*\(\s*"([^"]*)"\s*\)')
COPY_RE = re.compile(rb"(?i)copyright\s*(?:\(c\)|\xc2\xa9)?\s*(?:[0-9]{4}(?:\s*[-,]\s*[0-9]{4})*\s*[,.]?\s*)+(?:by\s+)?([^\r\n*]{3,80})")

# Subarboles de interes (componentes de fabricante / terceros) para el informe por componente.
SUBTREES = (
    "KernelSU",
    "astro",
    "arch/arm64/boot/dts/qcom",
    "arch/arm64/configs",
    "arch/arm64/crypto",
    "drivers/staging/qcacld-3.0",
    "drivers/gpu/msm",
    "drivers/gpu/drm/msm",
    "drivers/gpu/drm/amd",
    "drivers/soc/qcom",
    "drivers/media/platform/msm",
    "drivers/input/touchscreen",
    "drivers/net/wireless",
    "drivers/staging",
    "sound/soc/msm",
    "firmware",
    "scripts/dtc",
    "lib/lz4",
    "security/selinux",
    "tools",
    "Documentation",
)

TEXT_NOTICES = [
    ("GPL-2.0-or-later (aviso)", re.compile(rb"(?is)GNU\s+General\s+Public\s+License.{0,400}(any\s+later\s+version|later\s+version)")),
    ("GPL (aviso)",              re.compile(rb"(?i)GNU\s+General\s+Public\s+License|GNU\s+GPL\b|\bGPLv?2\b")),
    ("LGPL (aviso)",             re.compile(rb"(?i)Lesser\s+General\s+Public|Library\s+General\s+Public")),
    ("BSD (aviso)",              re.compile(rb"(?i)Redistribution\s+and\s+use\s+in\s+source\s+and\s+binary\s+forms")),
    ("MIT (aviso)",              re.compile(rb"(?i)Permission\s+is\s+hereby\s+granted,\s+free\s+of\s+charge")),
    ("ISC (aviso)",              re.compile(rb"(?i)Permission\s+to\s+use,\s+copy,\s+modify,?\s+(and/or\s+)?distribute\s+this\s+software\s+for\s+any\s+purpose\s+with\s+or\s+without\s+fee")),
    ("Apache-2.0 (aviso)",       re.compile(rb"(?i)Apache\s+License|apache\.org/licenses")),
    ("dominio publico (aviso)",  re.compile(rb"(?i)public[\s-]+domain")),
]


def git_files():
    out = subprocess.check_output(["git", "ls-files", "-z"])
    return [p.decode("utf-8", "surrogateescape") for p in out.split(b"\0") if p]


def is_source(path):
    base = os.path.basename(path)
    if base.startswith(SOURCE_NAMES):
        return True
    return os.path.splitext(base)[1] in SOURCE_EXT


def norm_holder(raw):
    h = raw.decode("utf-8", "replace").strip(" .,;:-\t")
    h = re.sub(r"\s+", " ", h)
    h = re.sub(r"(?i)\ball rights reserved\b.*", "", h).strip(" .,;:-")
    h = re.sub(r"<[^>]*>", "", h).strip(" .,;:-")
    return h[:60]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="astro/audit")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    files = git_files()
    by_dir = collections.defaultdict(lambda: [0, 0])
    by_ext = collections.defaultdict(lambda: [0, 0])
    spdx = collections.Counter()
    notices = collections.Counter()
    modlic = collections.Counter()
    holders = collections.Counter()
    cats = collections.Counter()
    cats_by_top = collections.defaultdict(collections.Counter)
    cats_by_sub = collections.defaultdict(collections.Counter)
    no_marker = []
    binary = []
    symlinks = []
    unreadable = []

    for p in files:
        top = p.split("/", 1)[0] if "/" in p else "(raiz)"
        try:
            if os.path.islink(p):
                symlinks.append(p)
                continue
            size = os.path.getsize(p)
        except OSError:
            unreadable.append(p)
            continue
        ext = os.path.splitext(p)[1] or os.path.basename(p)
        by_dir[top][0] += 1
        by_dir[top][1] += size
        by_ext[ext][0] += 1
        by_ext[ext][1] += size
        try:
            with open(p, "rb") as fh:
                head = fh.read(HEAD_BYTES)
        except OSError:
            unreadable.append(p)
            continue
        if b"\0" in head[:8192]:
            binary.append(p)
            continue

        labels = []
        for m in SPDX_RE.finditer(head):
            expr = re.sub(rb"\s*(\*/|-->).*$", b"", m.group(1)).strip().decode("utf-8", "replace")
            if expr:
                spdx[expr] += 1
                labels.append("SPDX:" + expr)
                break
        for name, rx in TEXT_NOTICES:
            if rx.search(head):
                notices[name] += 1
                labels.append(name)
        for m in (MODLIC_RE.finditer(head) if p.endswith((".c", ".h")) else ()):
            v = m.group(1).decode("utf-8", "replace")
            modlic[v] += 1
            labels.append("MODULE_LICENSE=" + v)
        for m in COPY_RE.finditer(head[:6000]):
            h = norm_holder(m.group(1))
            if len(h) >= 3 and not h.lower().startswith(("notice", "and ", "the following")):
                holders[h] += 1

        if any(l.startswith("SPDX:") for l in labels):
            cat = "con SPDX"
        elif labels:
            cat = "aviso en texto / MODULE_LICENSE"
        else:
            cat = "sin marcador"
        if is_source(p):
            cats[cat] += 1
            cats_by_top[top][cat] += 1
            for sub in SUBTREES:
                if p == sub or p.startswith(sub + "/"):
                    cats_by_sub[sub][cat] += 1
            if cat == "sin marcador":
                no_marker.append(p)

    src_total = sum(cats.values())
    with open(os.path.join(args.out, "license-summary.txt"), "w", encoding="utf-8") as f:
        w = f.write
        w("# Resumen del escaneo de licencias (astro/audit/license-scan.py)\n")
        w("# Solo archivos rastreados por git. Heuristica sobre la cabecera de cada archivo.\n\n")
        w(f"Archivos rastreados          : {len(files)}\n")
        w(f"  enlaces simbolicos         : {len(symlinks)}\n")
        w(f"  binarios (NUL en cabecera) : {len(binary)}\n")
        w(f"  no legibles                : {len(unreadable)}\n")
        w(f"Archivos de codigo evaluados : {src_total}\n")
        for c in ("con SPDX", "aviso en texto / MODULE_LICENSE", "sin marcador"):
            w(f"  {c:34s}: {cats[c]}\n")
        w("\n## SPDX-License-Identifier encontrados (todos los tipos de archivo)\n")
        for k, v in spdx.most_common():
            w(f"{v:7d}  {k}\n")
        w("\n## Avisos de texto (un archivo puede tener varios)\n")
        for k, v in notices.most_common():
            w(f"{v:7d}  {k}\n")
        w("\n## MODULE_LICENSE(\"...\") encontrados\n")
        for k, v in modlic.most_common():
            w(f"{v:7d}  {k}\n")
        w("\n## Archivos de codigo por directorio de primer nivel y categoria\n")
        w(f"{'directorio':22s}{'con SPDX':>10s}{'aviso/texto':>13s}{'sin marcador':>14s}\n")
        for top in sorted(cats_by_top):
            c = cats_by_top[top]
            w(f"{top:22s}{c['con SPDX']:10d}{c['aviso en texto / MODULE_LICENSE']:13d}{c['sin marcador']:14d}\n")
        w("\n## Archivos de codigo por componente (subarboles de interes; pueden solaparse)\n")
        w(f"{'subarbol':34s}{'con SPDX':>10s}{'aviso/texto':>13s}{'sin marcador':>14s}\n")
        for sub in SUBTREES:
            c = cats_by_sub[sub]
            w(f"{sub:34s}{c['con SPDX']:10d}{c['aviso en texto / MODULE_LICENSE']:13d}{c['sin marcador']:14d}\n")
        w("\n## Titulares de copyright mas frecuentes (por numero de archivos)\n")
        for k, v in holders.most_common(40):
            w(f"{v:7d}  {k}\n")
        if binary:
            w("\n## Archivos binarios rastreados (licencia a revisar a mano)\n")
            for p in binary:
                w(f"  {p}\n")
        if symlinks:
            w("\n## Enlaces simbolicos rastreados\n")
            for p in symlinks:
                w(f"  {p}\n")

    with open(os.path.join(args.out, "license-no-marker.txt"), "w", encoding="utf-8", errors="surrogateescape") as f:
        f.write("# Archivos de CODIGO sin SPDX, sin aviso de licencia reconocido y sin MODULE_LICENSE en la cabecera.\n")
        f.write("# No significa 'sin licencia': el COPYING de la raiz (GPL-2.0) cubre el arbol del kernel salvo indicacion\n")
        f.write("# contraria, pero la licencia de estos archivos no queda determinada por su propio contenido.\n")
        f.write(f"# Total: {len(no_marker)}\n")
        for p in sorted(no_marker):
            f.write(p + "\n")

    with open(os.path.join(args.out, "inventory.txt"), "w", encoding="utf-8") as f:
        f.write("# Inventario de archivos rastreados (git ls-files)\n\n")
        f.write(f"Total de archivos: {len(files)}\n")
        f.write(f"Total de bytes   : {sum(v[1] for v in by_dir.values())}\n\n")
        f.write(f"{'directorio de primer nivel':30s}{'archivos':>10s}{'MiB':>10s}\n")
        for k, v in sorted(by_dir.items(), key=lambda kv: -kv[1][1]):
            f.write(f"{k:30s}{v[0]:10d}{v[1] / 1048576:10.1f}\n")
        f.write("\nExtensiones (las 25 con mas archivos)\n")
        f.write(f"{'extension':30s}{'archivos':>10s}{'MiB':>10s}\n")
        for k, v in sorted(by_ext.items(), key=lambda kv: -kv[1][0])[:25]:
            f.write(f"{k:30s}{v[0]:10d}{v[1] / 1048576:10.1f}\n")

    print(f"escaneados {len(files)} archivos; codigo: {src_total}; sin marcador: {len(no_marker)}; binarios: {len(binary)}; salida en {args.out}")


if __name__ == "__main__":
    sys.exit(main())
