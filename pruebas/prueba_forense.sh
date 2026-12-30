#!/usr/bin/env bash
# Uso: pruebas/prueba_forense.sh CARPETA_TEMPORAL_VACIA. Todo es sintético; no lee tu perfil.
set -u
aqui="$(realpath "$(dirname "$0")")"; bin="${DUF_BIN:-$aqui/../bin/de-umber-finch}"; t="$1"; fallos=0; n=0
caso() { h="$t/$1"; c="$h/.config/Claude"; mkdir -p "$c/logs" "$h/dpkg"; }
hist() { printf '%s\n' "$@" > "$h/dpkg/dpkg.log"; }
ver() { "$bin" forense --casa "$h" --dpkg "$h/dpkg" --idioma es > "$h/salida.txt" 2>&1; rc=$?; n=$((n+1))
  if [ "$rc" = "$1" ] && grep -q -- "$2" "$h/salida.txt"; then echo "ok     $(basename "$h")"; else echo "FALLA  $(basename "$h"): rc=$rc, esperaba $1 y «$2»"; cat "$h/salida.txt"; fallos=$((fallos+1)); fi; }
CON='2026-12-23 12:08:40 upgrade claude-desktop:amd64 19.9903.1 19.56994.1'
SIN='2026-12-12 08:43:10 upgrade claude-desktop:amd64 18.35363.2 19.9903.1'
FUERA='2026-12-30 12:30:18 upgrade claude-desktop:amd64 19.56994.1 20.10192.1'
caso sin_senales; hist "$SIN" "$CON" "$FUERA"; ver 0 '^  SIN SEÑALES'
caso sin_exposicion; hist "$SIN"; ver 0 'SIN EXPOSICIÓN'
caso version_desconocida; hist "$SIN" '2026-12-20 01:00:00 upgrade claude-desktop:amd64 19.9903.1 19.11111.1'; ver 0 'versiones que no he analizado'
caso permiso; hist "$CON"; echo '{"HUELLA-SECRETA":1798000000000}' > "$c/umber-finch.json"; ver 1 '^  PIDIÓ PERMISO'
n=$((n+1)); if ! grep -q HUELLA "$h/salida.txt" && grep -q '2026-12-23 .* UTC' "$h/salida.txt"; then echo "ok     muestra la hora y oculta la cuenta"; else echo "FALLA  privacidad u hora"; cat "$h/salida.txt"; fallos=$((fallos+1)); fi
caso enviado; hist "$CON"; echo '{"a":"CLAVE"}' > "$c/umber-finch-3.json"; ver 1 '^  ENVIADO'
caso intento_en_registro; hist "$CON"; echo '2026-12-24 10:00:00 [info] [umber-finch] not sent (Error)' > "$c/logs/main.log"; ver 1 '^  PIDIÓ PERMISO'
caso marca_vacia; hist "$CON"; echo '{}' > "$c/umber-finch.json"; ver 0 '^  SIN SEÑALES'
caso marca_rota; hist "$CON"; echo '{rota' > "$c/umber-finch.json"; ver 3 'NO CONCLUYENTE'
caso marca_sin_permiso; hist "$CON"; echo '{"x":1}' > "$c/umber-finch.json"; chmod 000 "$c/umber-finch.json"; ver 3 'NO CONCLUYENTE'
caso historial_gz; hist "$CON"; gzip "$h/dpkg/dpkg.log"; ver 0 '19.56994.1: TRAE'
caso gz_truncado; hist "$CON"; gzip "$h/dpkg/dpkg.log"; truncate -s 40 "$h/dpkg/dpkg.log.gz"; ver 3 'NO CONCLUYENTE'
caso interruptor; hist "$CON"; { printf 'CLF\3\0\0\0\0'; printf '{"timestamp":1798652730498,"features":{"4002574122":{"value":true,"on":true,"off":false}}}' | gzip; } > "$c/fcache"; ver 0 'guardada: ENCENDIDO'
h="$t/vacio"; mkdir -p "$h/dpkg"; ver 3 '^  SIN DATOS'
caso desinstalado; hist '2026-12-01 01:00:00 remove claude-desktop:amd64 19.56994.1 <none>'; ver 0 'SIN EXPOSICIÓN'
echo "$((n-fallos)) de $n correctas"; [ "$fallos" = 0 ]
