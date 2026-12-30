#!/usr/bin/env bash
# Uso: pruebas/prueba_ventana.sh CARPETA_TEMPORAL_VACIA
# Abre la ventana real en una pantalla virtual y hace clic en ella: Escanear, Quitar, Deshacer. Usa una app sintética.
set -u
aqui="$(realpath "$(dirname "$0")")"; t="$1"; D=":$((90 + RANDOM % 800))"; mkdir -p "$t/app/resources" "$t/h/.config/Claude" "$t/reg"
a="$t/app/resources/app.asar"
python3 -I "$aqui/juez.py" sintetico "$a" '{"umber-finch.bin":"xx","l.js":"\"umber-finch\" \"4002574122\" sendUmberFinch device_check_token"}'; s0="$(sha256sum "$a")"
Xvfb "$D" -screen 0 460x580x24 >/dev/null 2>&1 & x=$!
export DISPLAY="$D" GDK_BACKEND=x11 GSK_RENDERER=cairo HOME="$t/h" DUF_RUTAS="$t/app" DUF_FORENSE="--casa $t/h --dpkg $t/reg"; unset WAYLAND_DISPLAY
export LC_ALL="${IDIOMA:-es_ES.UTF-8}"; unset LANGUAGE  # IDIOMA=en_US.UTF-8 prueba la ventana en inglés
export XDG_RUNTIME_DIR="$t/run" GTK_A11Y=none ADW_DISABLE_PORTAL=1; mkdir -p -m 700 "$t/run"
# Bus propio y sin servicios: no arranca nada de tu escritorio.
printf '<busconfig><type>session</type><listen>unix:dir=%s</listen><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow receive_sender="*" eavesdrop="true"/><allow own="*"/></policy></busconfig>' "$t/run" > "$t/bus.conf"
mkdir "$t/bin"; printf '#!/bin/sh\nshift; echo "$@" > "%s/pkexec.txt"; exit 126\n' "$t" > "$t/bin/pkexec"; chmod +x "$t/bin/pkexec"; export PATH="$t/bin:$PATH"
sleep 1; dbus-run-session --config-file="$t/bus.conf" -- /usr/bin/python3 "$aqui/../ventana.py" >"$t/ventana.log" 2>&1 & v=$!
w=""; for _ in $(seq 40); do w="$(xdotool search --name '^De-Umber Finch$' 2>/dev/null | tail -1)"; [ -n "$w" ] && break; sleep .25; done
fallos=0; dice() { if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: «$2», esperaba «$3»"; fallos=1; fi; }
estado() { "$aqui/../bin/de-umber-finch" observar "$a" --idioma es --registro "$t/reg2" | awk 'NR==1{print $1}'; }
# Espera a que la ventana no tenga ningún programa trabajando, tres veces seguidas; con el disco ocupado, quitar tarda.
reposo() { local q=0; for _ in $(seq 200); do sleep .3; if pgrep -P "$(pgrep -d, -P "$v")" >/dev/null; then q=0; else q=$((q+1)); [ "$q" = 3 ] && return; fi; done; echo "FALLA  la ventana no terminó en 60 s"; fallos=1; }
clic() { eval "$(xdotool getwindowgeometry --shell "$w")"; xdotool mousemove $((X + $1)) $((Y + $2)) click 1; reposo; xdotool mousemove 1 1; sleep .7; import -window "$w" "$t/$3.png"; }
dice "la ventana abre" "$([ -n "$w" ] && echo si)" si; [ -n "$w" ] || { cat "$t/ventana.log"; kill "$v" "$x"; exit 1; }; sleep 1.5; import -window "$w" "$t/1-inicio.png"
CX="${CX:-190}"; clic "$CX" "${CY:-160}" 2-escaneado; dice "escanear no cambia la app" "$(sha256sum "$a")" "$s0"
clic "$CX" "${CY:-160}" 3-quitado; dice "un clic en Quitar la bloquea" "$(estado)" BLOQUEADO
clic "${UX:-240}" "${UY:-370}" 4-deshecho; dice "Deshacer deja el original exacto" "$(sha256sum "$a")" "$s0"
# Carpeta sin permiso: pide contraseña con pkexec. Aquí un pkexec falso la cancela.
chmod 555 "$t/app/resources"; clic "$CX" "${CY:-160}" 5-cancelado; chmod 755 "$t/app/resources"
dice "pide contraseña solo para bloquear esa ruta" "$(cat "$t/pkexec.txt" 2>/dev/null)" "bloquear $a --confirmo --idioma $(case "$LC_ALL" in es*) echo es;; *) echo en;; esac)"
dice "cancelar la contraseña no cambia la app" "$(sha256sum "$a")" "$s0"
clic "$CX" "${DY:-378}" 6-tras-detalles; d="$(xdotool search --name '^(Detalles|Details)$' 2>/dev/null | tail -1)"
dice "Ver detalles abre el reporte" "$([ -n "$d" ] && echo si)" si; [ -n "$d" ] && import -window "$d" "$t/6-detalles.png"
kill "$v" "$x" 2>/dev/null; wait 2>/dev/null; [ "$fallos" = 0 ]
