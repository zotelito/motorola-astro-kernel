#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# astro-idle.sh - prueba de Wi-Fi + consumo en reposo (pantalla apagada) para el kernel v12
#
# SOLO LEE datos (salvo encender el Wi-Fi al iniciar). Se ejecuta DOS veces con el MISMO comando:
#
#   su -c "sh /sdcard/Download/astro-idle.sh"
#
#   1a vez  -> INICIA: prueba el Wi-Fi y guarda la "foto" inicial.
#              Despues: DESENCHUFA el cable, APAGA la pantalla y no toques el telefono 20-30 min.
#   2a vez  -> TERMINA: guarda la "foto" final y crea  /sdcard/Download/astro-idle.txt
#
# (si quieres volver a empezar de cero:  su -c "sh /sdcard/Download/astro-idle.sh start")
# Se ocultan automaticamente: IMEI/serie, MAC, correos y nombres de redes Wi-Fi.

D=/data/local/tmp/astro-idle
OUT="${OUT:-/sdcard/Download/astro-idle.txt}"
[ -d "$(dirname "$OUT")" ] || OUT=/data/local/tmp/astro-idle.txt

if [ "$(id -u 2>/dev/null)" != "0" ]; then
  echo 'Falta root. Ejecuta:  su -c "sh /sdcard/Download/astro-idle.sh"'
  exit 1
fi
mkdir -p "$D" || { echo "No puedo crear $D"; exit 1; }

TO=""
command -v timeout >/dev/null 2>&1 && TO="timeout 60"

redact() {
  sed -E \
    -e 's/([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}/xx:xx:xx:xx:xx:xx/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<correo>/g' \
    -e 's/[0-9]{14,}/<numero-largo>/g' \
    -e 's/(serialno|imei|meid|barcode|macaddr|wifimacaddr|btmacaddr|SERIAL_NUMBER|serial_number)=[^ ]+/\1=<oculto>/g' \
    -e 's/(SSID[:=] ?)"[^"]*"/\1"<ssid>"/g' \
    -e 's/(mWifiInfo SSID: )[^,]*/\1<ssid>/g'
}

S()  { printf '\n##### %s #####\n' "$1"; }
RS() { S "$1"; $TO sh -c "$2" 2>&1; }

# ---------- "foto" de contadores (se toma al iniciar y al terminar) ----------
snap() {
  echo "=== SNAP $1 ==="
  RS "hora" 'echo "epoch=$(date +%s)"; date; cat /proc/uptime'
  RS "bateria" 'dumpsys battery | head -16; for f in capacity status charge_counter current_now voltage_now temp; do echo "battery/$f=$(cat /sys/class/power_supply/battery/$f 2>&1)"; done; echo "bms/charge_counter=$(cat /sys/class/power_supply/bms/charge_counter 2>&1)"'
  RS "tiempo despierto (batterystats)" 'dumpsys batterystats 2>&1 | grep -E "Time on battery|Total run time|Screen on:|Discharge:|Screen off discharge|Device deep doze discharge|Device light doze discharge|Idle mode (light|full) time|Mobile radio active|Wifi on:|Wifi running"'
  RS "suspension" 'cat /sys/kernel/debug/suspend_stats 2>&1 | head -24; echo "wakeup_count=$(cat /sys/power/wakeup_count 2>&1)"; echo "--- wake_lock:"; cat /sys/power/wake_lock 2>&1; echo "--- ultimo despertar:"; cat /sys/kernel/wakeup_reasons/last_resume_reason 2>&1; cat /sys/kernel/wakeup_reasons/last_suspend_time 2>&1'
  RS "suspend_control (HAL)" 'dumpsys suspend_control_internal 2>&1 | head -120'
  RS "wakeup_sources (debugfs)" 'cat /sys/kernel/debug/wakeup_sources 2>&1'
  RS "lpm_stats (sueno profundo CPU/SoC)" 'cat /sys/kernel/debug/lpm_stats/stats 2>&1 | grep -E "^\[|success count|total success|failed count"'
  RS "rpmh / sleep stats" 'for f in /sys/power/rpmh_stats/master_stats /sys/power/system_sleep/stats /sys/kernel/debug/rpm_stats /sys/kernel/debug/rpm_master_stats /sys/kernel/debug/qcom_stats; do [ -r "$f" ] && { echo "== $f"; cat "$f" 2>&1 | head -60; }; done'
  RS "interrupciones" 'cat /proc/interrupts'
  RS "cpuidle" 'for c in /sys/devices/system/cpu/cpu[0-9]*; do for s in $c/cpuidle/state*; do [ -d "$s" ] && echo "${c##*/} ${s##*/} $(cat $s/name 2>&1) usage=$(cat $s/usage 2>&1) time_us=$(cat $s/time 2>&1)"; done; done'
  RS "CPU acumulada por proceso" 'ps -A -o PID,TIME,ARGS 2>&1 | head -400'
  RS "pantalla/despertar (power)" 'dumpsys power 2>&1 | grep -E "mWakefulness=|Display Power: state=|mHoldingWakeLockSuspendBlocker|mHoldingDisplaySuspendBlocker|Wake Locks: size"'
}

# ---------- Wi-Fi (se prueba al iniciar, con la pantalla encendida) ----------
wifi_test() {
  echo "=== PRUEBA WI-FI ==="
  RS "kernel" 'uname -a; cat /proc/version'
  svc wifi enable >/dev/null 2>&1
  sleep 8
  RS "wlan: nodos y modulos" 'ls -l /dev/wlan 2>&1; ls /sys/module | grep -i -E "^wlan|cnss|icnss"; ls /sys/class/net; getprop wlan.driver.status'
  RS "wlan0 (interfaz)" 'ip -o link 2>&1 | grep -i -E "wlan|wlan0"; ip -o addr show wlan0 2>&1 | head -4'
  RS "dmesg: wlan / compatibilidad de modulos" 'dmesg | grep -i -E "va_list compat|disagrees|unknown symbol|exec format|invalid argument|mmi_annotate|mmi_info|wlan:|icnss: (fw|FW|Platform|WLAN)|qca_cld|cnss" | tail -80'
  RS "Wi-Fi HAL (logcat)" 'logcat -d -b main,system -v brief 2>&1 | grep -i -E "wifi.*(driver|start|fail|error)|Failed to open driver|WifiHal|WifiVendorHal" | tail -25'
  RS "estado de Wi-Fi (dumpsys wifi)" 'dumpsys wifi 2>&1 | grep -i -E "^Wi-Fi is|mWifiState|mNetworkInfo|Latest scan results|Supplicant state|isSoftAp|mWifiInfo" | head -15'
}

# ---------- flujo ----------
MODE="$1"
if [ -z "$MODE" ]; then
  if [ -s "$D/start.snap" ] && [ -s "$D/start.epoch" ]; then
    # una "foto" inicial de hace menos de 12 horas -> toca terminar
    NOW=$(date +%s); T0=$(cat "$D/start.epoch")
    if [ $((NOW - T0)) -lt 43200 ]; then MODE=stop; else MODE=start; fi
  else
    MODE=start
  fi
fi

if [ "$MODE" = "start" ]; then
  rm -f "$D"/*.snap "$D"/*.epoch
  echo "[1/2] Probando Wi-Fi y guardando la foto inicial (unos 40 s)..."
  { wifi_test; snap START; } > "$D/start.snap" 2>&1
  date +%s > "$D/start.epoch"
  echo
  echo "LISTO. Ahora:"
  echo "  1) DESENCHUFA el cable de carga."
  echo "  2) APAGA la pantalla y deja el telefono quieto 20-30 minutos (sin tocarlo)."
  echo "  3) Enciende, abre Termux y ejecuta EL MISMO comando otra vez:"
  echo '       su -c "sh /sdcard/Download/astro-idle.sh"'
  exit 0
fi

# MODE = stop
if [ ! -s "$D/start.snap" ]; then
  echo "No hay foto inicial. Ejecuta primero:  su -c \"sh /sdcard/Download/astro-idle.sh start\""
  exit 1
fi
T0=$(cat "$D/start.epoch"); T1=$(date +%s)
echo "[2/2] Guardando la foto final (han pasado $(( (T1 - T0) / 60 )) min)..."
{
  echo "astro-idle: ventana de medicion = $((T1 - T0)) s ($(( (T1 - T0) / 60 )) min)"
  cat "$D/start.snap"
  snap STOP
  RS "dmesg: suspension (ultimas lineas)" 'dmesg | grep -i -E "PM:|suspend|wakeup|resume|Abort|failed to suspend" | tail -120'
  RS "estimacion de consumo por app (batterystats)" 'dumpsys batterystats 2>&1 | grep -A 25 "Estimated power use"'
  RS "kernel wake locks acumulados (batterystats)" 'dumpsys batterystats 2>&1 | grep -E "Kernel Wake lock" | head -30'
  RS "top (muestra)" 'top -b -n 1 -m 15 2>&1 | head -30'
} 2>&1 | redact > "$OUT"
rm -f "$D"/*.snap "$D"/*.epoch
echo
echo "LISTO. Sube este archivo al chat:  $OUT"
