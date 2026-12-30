#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Lo llama apt al terminar, solo si instalaste con --avisar. Si Claude Desktop cambió, lo escanea y te avisa.
# No quita nada, no usa la red y nunca hace fallar a apt.
set -u; PATH=/usr/sbin:/usr/bin:/sbin:/bin
app=/usr/lib/claude-desktop; memoria=/var/lib/de-umber-finch/aviso-apt
foto="$(stat -c '%n %s %Y %i' "$app"/resources/*.asar 2>/dev/null)"
[ -n "$foto" ] && [ "$foto" != "$(cat "$memoria" 2>/dev/null)" ] || exit 0

# apt puede correr sin idioma (actualizaciones automáticas): entonces vale el del sistema.
idioma="${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}"
case "$idioma" in ""|C|C.*|POSIX) idioma="$(sed -n 's/^LANG="\{0,1\}\([^"]*\).*/\1/p' /etc/default/locale 2>/dev/null | tail -1)";; esac
di() { case "$idioma" in es*) printf '%s' "$1";; *) printf '%s' "$2";; esac; }

# En español siempre: es lo que busca «hay». El mensaje sí va en el idioma de la persona.
salida="$(timeout 120 /opt/de-umber-finch/de-umber-finch observar "$app" --idioma es 2>&1)"
hay() { grep -qE "^($1) " <<<"$salida"; }
avisa=si
if hay PRESENTE; then m="$(di 'Claude Desktop cambió y trae Umber Finch. Abre De-Umber Finch para quitarlo.' 'Claude Desktop changed and includes Umber Finch. Open De-Umber Finch to remove it.')"
elif hay 'DUDOSO|SUELTO'; then m="$(di 'Claude Desktop cambió y tiene rastros que no reconozco. Abre De-Umber Finch para ver los detalles.' 'Claude Desktop changed and has traces I do not recognize. Open De-Umber Finch for details.')"
elif hay ERROR || ! hay 'LIMPIO|BLOQUEADO|PERMITIDO'; then m="$(di 'Claude Desktop cambió y no pude revisarlo. Abre De-Umber Finch.' 'Claude Desktop changed and I could not check it. Open De-Umber Finch.')"
elif hay BLOQUEADO; then avisa=no; m="$(di 'Umber Finch sigue quitado.' 'Umber Finch is still removed.')"
elif hay PERMITIDO; then avisa=no; m="$(di 'Claude Desktop trae Umber Finch; ya lo aceptaste en esta versión.' 'Claude Desktop includes Umber Finch; you already accepted it for this version.')"
else avisa=no; m="$(di 'Claude Desktop cambió. No encontré Umber Finch.' 'Claude Desktop changed. No Umber Finch found.')"; fi
echo "De-Umber Finch: $m"
mkdir -p "${memoria%/*}" && printf '%s\n' "$foto" > "$memoria"

# Quien actualiza desde una ventana no ve la terminal: se lo dice una notificación, con los permisos de esa persona.
[ "$avisa" = si ] && for bus in /run/user/*/bus; do
  [ -S "$bus" ] || continue
  u="$(stat -c %U "$bus")"
  timeout 5 runuser -u "$u" -- env DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" notify-send -a "De-Umber Finch" -i system-search-symbolic "De-Umber Finch" "$m" >/dev/null 2>&1
done
exit 0
