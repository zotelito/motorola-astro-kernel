#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# astro-softreboot-fix.sh  (Astro Recompiled v14, Motorola One Fusion)
#
# Arregla el "reinicio suave" de KernelSU Next. Causa (vista en el registro del kernel): al detener
# el framework, el telefono se suspendia (27 veces en una prueba): la pantalla parpadeaba y se
# apagaba, y el reinicio quedaba congelado hasta pulsar power. Este arreglo mantiene el telefono
# despierto mientras el framework se reinicia (maximo 120 s) y lo suelta cuando termina de arrancar.
#
#   Instalar : su -c "sh /sdcard/Download/astro-softreboot-fix.sh instalar"
#   Estado   : su -c "sh /sdcard/Download/astro-softreboot-fix.sh estado"
#   Quitar   : su -c "sh /sdcard/Download/astro-softreboot-fix.sh quitar"
#
# Solo crea dos scripts pequenos en carpetas que KernelSU Next ya ejecuta en esas etapas:
#   /data/adb/emulated-soft-reboot.d/astro-wakelock.sh   justo ANTES de detener el framework
#   /data/adb/boot-completed.d/astro-wakelock.sh         cuando el telefono termina de arrancar
# No toca modulos, kernel, EFS, persist ni el modem. 'quitar' lo deja como estaba. No hace falta
# reiniciar: sirve desde el siguiente reinicio suave.

MODE=${1:-}
ADBD=${ADBD:-/data/adb}
PWR=${PWR:-/sys/power}
LOCK=astro_softreboot
TMAX=120000000000
LOGF="$ADBD/astro-wakelock.log"
H1="$ADBD/emulated-soft-reboot.d/astro-wakelock.sh"
H2="$ADBD/boot-completed.d/astro-wakelock.sh"

need_root() {
  if [ "$(id -u 2>/dev/null)" != "0" ]; then
    echo "ERROR: ejecuta con root:  su -c \"sh $0 $MODE\""; exit 1
  fi
}

instalar() {
  need_root
  if [ ! -w "$PWR/wake_lock" ] || [ ! -w "$PWR/wake_unlock" ]; then
    echo "ERROR: este kernel no ofrece wake_lock ($PWR/wake_lock). No instalo nada."; exit 1
  fi
  # prueba rapida del mecanismo (3 s como maximo) antes de instalar
  echo "$LOCK 3000000000" > "$PWR/wake_lock" 2>/dev/null
  if grep -q "$LOCK" "$PWR/wake_lock" 2>/dev/null; then
    echo "prueba del wake lock del kernel: OK"
  else
    echo "$LOCK" > "$PWR/wake_unlock" 2>/dev/null
    echo "ERROR: el kernel no registro el wake lock. No instalo nada."; exit 1
  fi
  echo "$LOCK" > "$PWR/wake_unlock" 2>/dev/null

  mkdir -p "$ADBD/emulated-soft-reboot.d" "$ADBD/boot-completed.d" || { echo "ERROR: no pude crear las carpetas en $ADBD"; exit 1; }

  cat > "$H1" <<'EOF'
#!/system/bin/sh
# astro: mantiene el telefono despierto mientras el framework se reinicia (reinicio suave de KernelSU Next)
[ -f @LOGF@ ] && tail -n 40 @LOGF@ > @LOGF@.tmp 2>/dev/null && mv -f @LOGF@.tmp @LOGF@ 2>/dev/null
echo "@LOCK@ @TMAX@" > @PWR@/wake_lock 2>/dev/null && echo "$(date '+%m-%d %H:%M:%S') wake lock tomado" >> @LOGF@ 2>/dev/null
exit 0
EOF
  cat > "$H2" <<'EOF'
#!/system/bin/sh
# astro: suelta el wake lock del reinicio suave cuando el telefono termino de arrancar
echo "@LOCK@" > @PWR@/wake_unlock 2>/dev/null && echo "$(date '+%m-%d %H:%M:%S') wake lock soltado" >> @LOGF@ 2>/dev/null
exit 0
EOF
  for h in "$H1" "$H2"; do
    sed -i -e "s|@LOCK@|$LOCK|g" -e "s|@TMAX@|$TMAX|g" -e "s|@PWR@|$PWR|g" -e "s|@LOGF@|$LOGF|g" "$h"
    chmod 755 "$h"
  done
  echo
  echo "INSTALADO. Ya puedes probar el reinicio suave desde KernelSU Next (no hace falta reiniciar)."
  echo "Para comprobar despues:  su -c \"sh $0 estado\""
}

quitar() {
  need_root
  echo "$LOCK" > "$PWR/wake_unlock" 2>/dev/null
  rm -f "$H1" "$H2" "$LOGF" "$LOGF.tmp"
  rmdir "$ADBD/emulated-soft-reboot.d" 2>/dev/null
  rmdir "$ADBD/boot-completed.d" 2>/dev/null
  echo "QUITADO. KernelSU Next vuelve a hacer el reinicio suave como antes."
}

estado() {
  need_root
  for h in "$H1" "$H2"; do
    if [ -x "$h" ]; then echo "instalado: $h"; else echo "NO instalado: $h"; fi
  done
  if [ -w "$PWR/wake_lock" ]; then echo "wake lock del kernel: disponible"; else echo "wake lock del kernel: NO disponible"; fi
  echo "wake locks activos ahora: $(cat "$PWR/wake_lock" 2>/dev/null)"
  if [ -s "$LOGF" ]; then
    echo "ultimos registros del arreglo (hora en que se tomo y solto el wake lock):"
    tail -n 10 "$LOGF" | sed 's/^/  /'
  else
    echo "todavia no hay registros: aun no se ha hecho un reinicio suave con el arreglo instalado."
  fi
}

case "$MODE" in
  instalar) instalar ;;
  quitar)   quitar ;;
  estado)   estado ;;
  *) echo "Uso:  su -c \"sh $0 instalar\"   (o:  estado   |   quitar)"; exit 1 ;;
esac
