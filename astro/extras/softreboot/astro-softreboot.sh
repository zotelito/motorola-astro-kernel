#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# astro-softreboot.sh  (kernel v13, Motorola One Fusion)
# Captura lo que pasa en el "reinicio suave" de KernelSU Next. NO cambia nada del sistema:
# solo agranda en memoria el buffer de logcat (se borra al reiniciar de verdad) y deja un
# observador que anota el estado de la pantalla/brillo (se apaga solo y se borra al terminar).
#
# Uso, en Termux, en 3 pasos (antes: reinicia el telefono por completo una vez, normal, para que
# se aplique la actualizacion pendiente de modulos y Magic Mount monte con su config reparada):
#   1) su -c "sh /sdcard/Download/astro-softreboot.sh antes"
#   2) Haz el reinicio suave desde KernelSU Next. Presiona power las veces que haga falta,
#      como siempre, y espera a que el telefono quede normal (tienes 10 minutos).
#   3) su -c "sh /sdcard/Download/astro-softreboot.sh despues"
# Genera: /sdcard/Download/astro-softreboot.txt   (si el telefono se reinicia por completo
# en el medio, repite desde el paso 1).
# Oculta MAC, nombres de red (SSID), claves y numeros largos antes de guardar.

MODE=${1:-}
TMPD=${TMPD:-/data/local/tmp}
OUT=${OUT:-/sdcard/Download/astro-softreboot.txt}
SYSFS=${SYSFS:-/sys}
PROCFS=${PROCFS:-/proc}
KMSG=${KMSG:-/dev/kmsg}
KSULOG=${KSULOG:-/data/adb/ksu/log}
ADBD=${ADBD:-/data/adb}
WSLEEP=${WSLEEP:-0.5}
WMAX=${WMAX:-1200}
export SYSFS PROCFS TMPD WSLEEP WMAX

WSH="$TMPD/astro-sr-watch.sh"
WTXT="$TMPD/astro-sr-watch.txt"
WPID="$TMPD/astro-sr-watch.pid"
WSTOP="$TMPD/astro-sr-watch.stop"
BEF="$TMPD/astro-sr-before.txt"

T=""; command -v timeout >/dev/null 2>&1 && T="timeout 20"

red() {
  sed -E \
    -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/xx:xx:xx:xx:xx:xx/g' \
    -e 's/(SSID|ssid) *[=:] *"[^"]*"/\1=<oculto>/g' \
    -e 's/(SSID|ssid) *[=:] *[^,;" ]+/\1=<oculto>/g' \
    -e 's/(passphrase|Passphrase|password|Password|psk|PSK) *[=:] *[^,; ]+/\1=<oculto>/g' \
    -e 's/[0-9A-Fa-f]{12,}/<hex>/g' \
    -e 's/[0-9]{10,}/<num>/g'
}
sec() { printf '\n===== %s =====\n' "$1"; }

# detiene el observador SOLO si ese pid es de verdad el observador (el pid guardado puede ser viejo)
killwatch() {
  wp=$(cat "$WPID" 2>/dev/null)
  if [ -n "$wp" ] && tr '\0' ' ' < "$PROCFS/$wp/cmdline" 2>/dev/null | grep -q 'astro-sr-watch'; then
    kill "$wp" 2>/dev/null
  fi
  rm -f "$WPID"
}

# estado actual del brillo / panel / props (se usa en 'antes' y en 'despues')
snap() {
  for k in screen_brightness screen_brightness_float screen_brightness_mode screen_off_timeout; do
    printf '  ajuste system %s = %s\n' "$k" "$($T settings get system $k 2>/dev/null)"
  done
  for k in sys.boot_completed persist.sys.qcom-brightness persist.sys.sf.force_brightness_capability \
           debug.tracing.screen_state debug.tracing.screen_brightness; do
    printf '  prop %s = %s\n' "$k" "$(getprop $k 2>/dev/null)"
  done
  for d in "$SYSFS"/class/backlight/* "$SYSFS"/class/leds/lcd-backlight; do
    [ -d "$d" ] || continue
    for f in brightness actual_brightness max_brightness bl_power; do
      [ -r "$d/$f" ] && printf '  %s = %s\n' "${d#$SYSFS/}/$f" "$(cat "$d/$f" 2>/dev/null)"
    done
  done
  for d in "$SYSFS"/class/drm/*; do
    [ -d "$d" ] || continue
    for f in status enabled dpms; do
      [ -r "$d/$f" ] && printf '  %s = %s\n' "${d#$SYSFS/}/$f" "$(cat "$d/$f" 2>/dev/null)"
    done
  done
}

# recorta tiempos/hilos y compacta las lineas de brillo del sistema
short() {
  sed -E \
    -e 's/^([0-9]{2}-[0-9]{2} [0-9:.]+) +([0-9]+) +[0-9]+ ([VDIWEF]) /\1 \2 \3 /' \
    -e 's/BrightnessEvent: .*(brt=[^,]*),.*(initBrt=[^,]*),.*(lux=[^,]*),.*(reason=[^,]*), (autoBrightness=[a-z]*).*/BrightnessEvent \1 \2 \3 \4 \5/' \
    | cut -c1-300
}

# imprime un archivo; si pasa del maximo, deja el principio y el final
capfile() {
  n=$(wc -l < "$1" 2>/dev/null); n=${n:-0}
  if [ "$n" -le "$2" ]; then cat "$1"; else
    h=$(( $2 / 2 ))
    head -n "$h" "$1"
    printf '[... %s lineas omitidas ...]\n' $(( n - 2 * h ))
    tail -n "$h" "$1"
  fi
}

# ---------------------------------------------------------------------------------------
antes() {
  if [ "$(id -u 2>/dev/null)" != "0" ]; then
    echo "ERROR: ejecuta con root:  su -c \"sh $0 antes\""; exit 1
  fi
  # si habia un observador de una prueba anterior, se detiene
  killwatch
  rm -f "$WSTOP" "$WTXT"

  echo "1) Agrando el buffer de logs (en memoria) para que no se pierda el reinicio suave"
  logcat -b main,system,events,crash,radio -G 8M 2>/dev/null || logcat -b main,system,events,crash,radio -G 4M 2>/dev/null
  logcat -g -b main,system,events 2>/dev/null | head -n 3 | cut -c1-110 | sed 's/^/   /'
  echo on > "$PROCFS/sys/kernel/printk_devkmsg" 2>/dev/null

  echo "2) Pongo una marca en los logs y guardo el estado de brillo actual"
  date '+%m-%d %H:%M:%S' > "$TMPD/astro-sr-mark"
  echo "ASTROSR antes" > "$KMSG" 2>/dev/null
  log -t ASTROSR antes 2>/dev/null
  { echo "hora=$(date '+%Y-%m-%d %H:%M:%S') uptime=$(cut -d' ' -f1 "$PROCFS/uptime" 2>/dev/null)"; snap; } > "$BEF"

  echo "3) Dejo el observador de pantalla/brillo corriendo (10 min como maximo)"
  cat > "$WSH" <<'WEOF'
#!/system/bin/sh
# observador de pantalla (lo crea astro-softreboot.sh; se borra solo al terminar)
trap '' HUP
: "${SYSFS:=/sys}" "${PROCFS:=/proc}" "${WSLEEP:=0.5}" "${WMAX:=1200}" "${TMPD:=/data/local/tmp}"
W="$TMPD/astro-sr-watch.txt"; PIDF="$TMPD/astro-sr-watch.pid"; STOPF="$TMPD/astro-sr-watch.stop"
# salir del cgroup de la app para que no lo maten junto con la app (igual que hace ksud)
for g in /acct /dev/cg2_bpf /sys/fs/cgroup /dev/memcg/apps; do
  [ -e "$g/cgroup.procs" ] && echo $$ >> "$g/cgroup.procs" 2>/dev/null
done
echo $$ > "$PIDF"
props() {
  printf '%s/%s/%s/%s sf=%s zy=%s hwc=%s' \
    "$(getprop sys.boot_completed)" "$(getprop init.svc.bootanim)" "$(getprop init.svc.surfaceflinger)" "$(getprop init.svc.zygote)" \
    "$(getprop init.svc_debug_pid.surfaceflinger)" "$(getprop init.svc_debug_pid.zygote)" \
    "$(getprop init.svc_debug_pid.vendor.qti.hardware.display.composer)"
}
irqsum() {
  grep -i -E 'kpdpwr|power-on' "$PROCFS/interrupts" 2>/dev/null | while read -r irq rest; do
    t=0
    for w in $rest; do
      case "$w" in
        ''|*[!0-9]*) break ;;
        *) t=$(( t + w )) ;;
      esac
    done
    printf '%s=%s ' "${irq%:}" "$t"
  done
}
sig() {
  s=""
  for d in "$SYSFS"/class/backlight/*; do
    [ -d "$d" ] || continue
    b=""; a=""; p=""
    [ -r "$d/brightness" ] && read b 2>/dev/null < "$d/brightness"
    [ -r "$d/actual_brightness" ] && read a 2>/dev/null < "$d/actual_brightness"
    [ -r "$d/bl_power" ] && read p 2>/dev/null < "$d/bl_power"
    s="$s bl=$b/$a/$p"
  done
  if [ -r "$SYSFS/class/leds/lcd-backlight/brightness" ]; then
    b=""; read b 2>/dev/null < "$SYSFS/class/leds/lcd-backlight/brightness"; s="$s lcd=$b"
  fi
  for d in "$SYSFS"/class/drm/card*-DSI-*; do
    [ -d "$d" ] || continue
    st=""; en=""; dp=""
    [ -r "$d/status" ] && read st 2>/dev/null < "$d/status"
    [ -r "$d/enabled" ] && read en 2>/dev/null < "$d/enabled"
    [ -r "$d/dpms" ] && read dp 2>/dev/null < "$d/dpms"
    s="$s dsi=$st/$en/$dp"
  done
  if [ -r "$SYSFS/class/graphics/fb0/blank" ]; then
    b=""; read b 2>/dev/null < "$SYSFS/class/graphics/fb0/blank"; s="$s fb0blank=$b"
  fi
  echo "$s power_irq=[$(irqsum)]"
}
echo "# inicio $(date '+%m-%d %H:%M:%S')" > "$W"
echo "# formato: [uptime] hora  bl=brillo/real/bl_power  lcd=brillo  dsi=estado/habilitado/dpms  power_irq=IRQ=interrupciones del boton power  prop=boot_completed/bootanim/sf/zygote sf=pid zy=pid hwc=pid" >> "$W"
i=0; last=""; p=""
while [ "$i" -lt "$WMAX" ] && [ ! -e "$STOPF" ]; do
  [ $(( i % 4 )) -eq 0 ] && p="$(props)"
  cur="$(sig) prop=$p"
  if [ "$cur" != "$last" ]; then
    up=""; junk=""; read up junk 2>/dev/null < "$PROCFS/uptime"
    echo "[$up] $(date '+%H:%M:%S') $cur" >> "$W"
    last="$cur"
  fi
  i=$(( i + 1 ))
  sleep "$WSLEEP"
done
echo "# fin $(date '+%m-%d %H:%M:%S') muestras=$i" >> "$W"
rm -f "$PIDF"
WEOF
  sh "$WSH" </dev/null >/dev/null 2>&1 &
  sleep 1.5
  wp=$(cat "$WPID" 2>/dev/null)
  if [ -n "$wp" ] && kill -0 "$wp" 2>/dev/null; then
    if grep -q 'pid_' "$PROCFS/$wp/cgroup" 2>/dev/null; then
      echo "   observador activo (pid $wp) pero sigue dentro del cgroup de la app: podria morir con el reinicio suave"
    else
      echo "   observador activo (pid $wp), fuera del cgroup de la app (sobrevive al reinicio suave)"
    fi
  else
    echo "   AVISO: el observador no arranco; igual se captura todo lo demas"
  fi
  echo
  echo "LISTO. Ahora haz el reinicio suave desde KernelSU Next y deja que el telefono quede normal."
  echo "Despues, en Termux:   su -c \"sh $0 despues\""
}

# ---------------------------------------------------------------------------------------
despues() {
  if [ "$(id -u 2>/dev/null)" != "0" ]; then
    echo "ERROR: ejecuta con root:  su -c \"sh $0 despues\""; exit 1
  fi
  echo "Reuniendo datos (unos segundos)..."
  touch "$WSTOP"; sleep 1.3
  killwatch

  LC="$TMPD/astro-sr-logcat.tmp";  LCA="$TMPD/astro-sr-logcat-after.tmp"
  DM="$TMPD/astro-sr-dmesg.tmp";   DMA="$TMPD/astro-sr-dmesg-after.tmp"
  F1="$TMPD/astro-sr-f1.tmp"; F2="$TMPD/astro-sr-f2.tmp"; F3="$TMPD/astro-sr-f3.tmp"; F4="$TMPD/astro-sr-f4.tmp"
  SUMF="$TMPD/astro-sr-sum.tmp"; REP="$TMPD/astro-sr-report.tmp"

  $T logcat -d -b main,system,events,crash,radio -v threadtime > "$LC" 2>/dev/null
  dmesg > "$DM" 2>/dev/null

  # desde la ultima marca 'antes' (si no esta, desde el principio)
  MARKLC=si; MARKDM=si; MARKSRC="logcat"
  ln=$(grep -n 'ASTROSR *: *antes' "$LC" 2>/dev/null | tail -n 1 | cut -d: -f1)
  if [ -z "$ln" ]; then
    # plan B: el registro propio de ksud (30 s desde el inicio de la etapa post-fs-data)
    if [ -s "$KSULOG/logcat.log" ]; then cp "$KSULOG/logcat.log" "$LC" 2>/dev/null; MARKSRC="ksud (30 s)"; fi
    ln=1; MARKLC=no
  fi
  tail -n +"$ln" "$LC" > "$LCA"
  dn=$(grep -n 'ASTROSR antes' "$DM" 2>/dev/null | tail -n 1 | cut -d: -f1)
  [ -z "$dn" ] && { dn=1; MARKDM=no; }
  tail -n +"$dn" "$DM" > "$DMA"

  # --- cuentas del resumen ---
  c() { grep -c -E "$1" "$2" 2>/dev/null; }
  n_stop=$(c "ctl\.stop for .zygote. from" "$DMA")
  n_anim=$(c "SurfaceFlinger: Enter boot animation" "$LCA")
  n_sys=$(c "System server process [0-9]+ has been created" "$LCA")
  n_bps=$(c " boot_progress_start" "$LCA")
  n_susp=$(c "PM: suspend entry" "$DMA")
  n_fatal=$(c "Fatal signal|FATAL EXCEPTION|ANR in |WATCHDOG|Watchdog: \*\*\* GOT" "$LCA")
  n_sleep=$(c "Going to sleep due to" "$LCA")
  n_wake=$(c "Waking up from" "$LCA")
  n_dpc=$(c "DisplayPowerController\[0\]: Brightness \[" "$LCA")

  {
    echo "Marca 'antes' en logcat: $MARKLC (fuente: $MARKSRC)   en dmesg: $MARKDM"
    echo "- reinicios suaves vistos en dmesg (zygote detenido): $n_stop"
    echo "- veces que arranco system_server despues de 'antes': $n_sys   (esperado 1 por reinicio suave)"
    echo "- boot_progress_start (inicios del framework): $n_bps    animacion de arranque mostrada: $n_anim veces"
    echo "- veces que el kernel suspendio: $n_susp"
    echo "- caidas / watchdog / ANR: $n_fatal"
    echo "- 'Going to sleep' (pantalla a dormir): $n_sleep    'Waking up' (despertar): $n_wake    cambios de brillo del sistema: $n_dpc"
    echo "- brillo ANTES:"; grep -E 'brightness_float|brightness_mode|backlight/[^ ]*/(actual_)?brightness ' "$BEF" 2>/dev/null | head -n 5
    echo "- brillo AHORA:"; snap | grep -E 'brightness_float|brightness_mode|backlight/[^ ]*/(actual_)?brightness ' | head -n 5
    if [ -f "$WTXT" ]; then
      echo "- observador: $(grep -c '^\[' "$WTXT") cambios anotados; $(grep -q '^# fin' "$WTXT" && echo 'termino bien' || echo 'NO termino (murio o sigue activo)')"
    else
      echo "- observador: sin datos"
    fi
    if [ "$n_stop" = "0" ]; then
      echo "AVISO: no veo ningun reinicio suave despues de 'antes'. Si no hiciste 'antes' primero, o el telefono se"
      echo "       reinicio por completo, repite desde el paso 1 (y haz el reinicio suave antes del paso 3)."
    fi
  } > "$SUMF"

  # --- extractos ---
  P_DISP='DisplayPowerController|BrightnessEvent|BrightnessSynchronizer|PowerManagerService: |PowerGroup: |DisplayManagerService: |LocalDisplayAdapter: |LogicalDisplayMapper: (Requesting|Applying)|DisplayDeviceRepository: |SurfaceControl: |SurfaceFlinger: (Setting|Finished|Boot|Enter|Active|Using|SurfaceFlinger is)|HWComposer: |SDM +: .*(SetDisplayState|Set state|state transition|rightness|acklight|ESD|esd|PowerMode|oze|anel)|SystemSuspend|power_screen_state|screen_toggled|power_sleep_requested|power_soft_sleep|PhoneWindowManager: |ScreenObserver|screenTurn|ScreenTurn|KeyguardViewMediator: .*(creen|wake|sleep)|KeyguardUpdateMonitor: .*(creen|wake|sleep)|SensorService: (Starting|nuSensorService starting)|ASTROSR'
  P_BOOT='System server process|Exit zygote|boot_progress_|sf_stop_bootanim|wm_boot_animation_done|Boot is finished|Enter boot animation|BootAnimation: BootAnimationShownTiming|WindowManager: \*\*\*|am_crash|am_anr|Fatal signal|FATAL EXCEPTION|ANR in |WATCHDOG|Watchdog: \*\*\*|tombstone|ksud-waitsys|ASTROSR'
  P_MOD='KernelSU Next|ksud|MagicMount|magic_mount|ReZygisk|zygisk|Zygisk|zygiskd|TrickyStore|tricky|ASTROSR'
  P_KRN='PM: |suspend|Freezing|Restarting tasks|Wakeup pending|active wakeup|init: (Control message|starting service|Service)|msm_drm|sde|dsi|mdss|esd|ESD|panel|backlight|wled|lcd|LCDB|BUG:|WARNING:|Call trace|Oops|thermal|Boot completed|touch|ts_(suspend|resume)|himax|fts|ASTROSR|KernelSU: (post-fs-data|services|boot-completed|soft)'
  N_KRN='oom_reaper|msm_audio|msm_voice|msm_adsp|msm_qti|msm_pcm|msm_dai|wcdcal|cpu-boost|IRQ[0-9]+ no longer|logd: logdr|binder:|libprocessgroup: Successfully|audit|healthd|Could not find|init: .*exec [0-9]+ \('

  grep -E "$P_DISP" "$LCA" 2>/dev/null | grep -v -E 'avc: denied|SystemServerTiming|SystemServiceManager' | short > "$F1"
  grep -E "$P_BOOT" "$LCA" 2>/dev/null | grep -v 'avc: denied' | short > "$F2"
  grep -E "$P_MOD"  "$LCA" 2>/dev/null | grep -v 'avc: denied' | short > "$F3"
  grep -E "$P_KRN"  "$DMA" 2>/dev/null | grep -v -E "$N_KRN"   | cut -c1-260 > "$F4"

  {
    echo "astro-softreboot v13b  $(date '+%Y-%m-%d %H:%M:%S')"
    sec "SISTEMA"
    echo "$(uname -r) $(uname -v | cut -c1-40)"
    echo "android: $(getprop ro.build.version.release)  boot_completed: $(getprop sys.boot_completed)  uptime: $(cut -d' ' -f1 "$PROCFS/uptime" 2>/dev/null) s"
    echo "modulos KernelSU:"
    for m in "$ADBD"/modules/*/; do
      [ -d "$m" ] || continue
      id=$(basename "$m"); mk=""
      for x in remove disable update; do [ -e "$m/$x" ] && mk="$mk $x"; done
      echo "  $id${mk:+ (marcas:$mk)}"
    done
    sec "RESUMEN"
    cat "$SUMF"
    sec "OBSERVADOR: pantalla / brillo / panel / boton power (solo cambios; [uptime] hora campos)"
    if [ -f "$WTXT" ]; then capfile "$WTXT" 260; else echo "(sin datos del observador)"; fi
    sec "ESTADO ANTES (al correr 'antes')"
    cat "$BEF" 2>/dev/null || echo "(no hay)"
    sec "ESTADO AHORA"
    snap
    sec "REGISTRO: pantalla, brillo, energia, sensores (logcat desde 'antes')"
    capfile "$F1" 420
    sec "REGISTRO: arranque del framework y caidas"
    capfile "$F2" 140
    sec "REGISTRO: KernelSU Next, modulos, Magic Mount, Zygisk"
    capfile "$F3" 160
    sec "METAMODULO (Magic Mount): capturas de ksud (30 s desde cada inicio de etapa post-fs-data)"
    if [ -f "$ADBD/magic_mount/config.toml" ]; then echo "config.toml de Magic Mount: presente"
    else echo "config.toml de Magic Mount: FALTA (el montaje fallara)"; fi
    echo "kernel: 'on_module_mounted' visto $(c 'on_module_mounted' "$DM") veces desde que arranco el telefono"
    for f in "$KSULOG/logcat.old.log" "$KSULOG/logcat.log"; do
      if [ ! -f "$f" ]; then echo "- $(basename "$f"): no existe"; continue; fi
      echo "- $(basename "$f"): montaje ksud fallo=$(c 'execute metamodule mount failed' "$f") ok=$(c 'Metamodule mount script executed successfully' "$f")   Magic Mount ok=$(c 'Magic Mount Completed Successfully' "$f")"
      grep -E 'ksud::(metamodule|module|init_event)|metamodule|MagicMount' "$f" 2>/dev/null | cut -c1-200 | head -n 14
    done
    echo "(logcat.old.log = captura anterior; logcat.log = la mas reciente, o sea la del reinicio suave si lo hiciste despues)"
    sec "KERNEL (dmesg desde 'antes')"
    capfile "$F4" 260
    sec "PROCESOS CLAVE (tiempo que llevan vivos; si el hal de pantalla/sensores llevan mucho, no se reiniciaron)"
    ps -A -o PID,ETIME,NAME 2>/dev/null | grep -E 'PID|composer|surfaceflinger|sensors|light|system_server|zygote|bootanim|display|suspend|power' | head -n 30
    sec "dumpsys power (lineas clave)"
    $T dumpsys power 2>/dev/null | grep -E 'Wakefulness|mWakefulness|Display Power|mScreenBrightness|mProximity|mUserActivitySummary|mWakeLockSummary|Wake Locks|WakeLock |Suspend Blockers|mHalAutoSuspend|mHalInteractive|mLastWakeTime|mLastSleepTime|mLastSleepReason|ScreenOffTimeout' | cut -c1-200 | head -n 50
    sec "dumpsys display (lineas clave)"
    $T dumpsys display 2>/dev/null | grep -E 'mState=|rightness|mPendingState|Display Power Controller|mScreenState|mAutomatic|Ambient|mActualBacklight|mLastRequested' | cut -c1-200 | head -n 50
    sec "sensores activos ahora"
    $T dumpsys sensorservice 2>/dev/null | sed -n '/Active sensors/,/Socket Buffer/p' | head -n 25 | cut -c1-160
    sec "FIN"
  } > "$REP" 2>&1

  red < "$REP" > "$OUT"
  rm -f "$LC" "$LCA" "$DM" "$DMA" "$F1" "$F2" "$F3" "$F4" "$REP" "$WSH" "$WTXT" "$WSTOP" "$BEF" "$TMPD/astro-sr-mark"
  echo
  red < "$SUMF"
  rm -f "$SUMF"
  echo
  echo "LISTO. Envia el archivo: $OUT"
}

case "$MODE" in
  antes)   antes ;;
  despues) despues ;;
  *) echo "Uso:  su -c \"sh $0 antes\"   (antes del reinicio suave)"
     echo "      su -c \"sh $0 despues\" (cuando el telefono ya quedo normal)"; exit 1 ;;
esac
