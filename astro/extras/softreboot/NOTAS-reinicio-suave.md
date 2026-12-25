# Reinicio suave de KernelSU Next (emulated soft reboot): notas

Que hace (ksud/src/soft_reboot.rs): pone sys.boot_completed=0, ejecuta la etapa
"emulated-soft-reboot" del metamodulo, detiene zygote/zygote_secondary, surfaceflinger y netd
(`stop`), vuelve a correr post-fs-data (actualiza/elimina modulos, monta, registra el log),
hace `start`, corre las etapas services y boot-completed. NO reinicia los HAL del vendor
(composer/pantalla, sensores, luces), solo el framework. Mata todas las apps (incluida Termux).

Registro de un reinicio suave anterior (kernel v11, 17-dic): framework de vuelta en ~13 s, sin
errores del kernel (nada de panel/DSI/backlight/suspend en dmesg), SF reconecta con el HWC
("Same state transition is requested": la pantalla ya estaba encendida). Al terminar el arranque
el brillo pasa del valor por defecto de arranque (0.3976) al ajuste del usuario; en ese registro
el ajuste era el minimo (1 / 0.0) y lo mismo ocurre en un arranque completo (misma linea 1 minuto
antes), asi que ese registro NO muestra el sintoma actual. No hay evidencia de causa todavia.

Hipotesis sin probar: (1) brillo/backlight (panel WLED, bl-min-level 27 de 4095), (2) el
framework arranca mas de una vez (zygote/system_server) por modulos (ReZygisk, TrickyStore),
(3) el boton power no reacciona mientras el framework arranca, (4) primer montaje real de
Magic Mount durante el reinicio suave (antes fallaba por falta de config.toml).

Herramienta: astro-softreboot.sh (antes / despues). Solo lectura; agranda el buffer de logcat en
memoria, anota una marca, deja un observador (backlight, DSI dpms/enabled, IRQ del boton power,
props y pids de SF/zygote/HWC) que se apaga solo, y arma un informe en /sdcard/Download.
Probado en el sandbox con dash y bash y con datos simulados mas el registro real de v11; NO
probado en el telefono todavia.

## Resultado de la captura en el telefono (21-dic, kernel v13) -> causa encontrada
Ver CHANGELOG.md (seccion "Reinicio suave de KernelSU-Next (fuera del kernel)"). Resumen: al morir el framework el kernel se suspende
(27 veces; la primera 7,5 s), el panel se apaga/enciende en cada suspension y ksud queda congelado
hasta que una pulsacion de power despierta el sistema. Arreglo: wake lock del kernel durante el reinicio suave
(astro-softreboot-fix.sh). El brillo alto->bajo es el comportamiento normal de Android al terminar de arrancar.
Las secciones de logcat del informe salieron vacias por un {300} en un sed (corregido en v13b).
