#!/usr/bin/env bash
# Uso: pruebas/prueba_aviso.sh CARPETA_TEMPORAL_VACIA
# El aviso opcional, con apt de verdad dentro de una jaula sin red. Instala y actualiza un «claude-desktop» de mentira.
# Necesita Claude Desktop instalado solo porque la jaula tapa su carpeta; no lo toca. Las notificaciones se anotan, no se muestran.
set -u; aqui="$(realpath "$(dirname "$0")/..")"; mkdir -p "$1"; t="$(realpath "$1")"; f=0; n=0
[ -d /usr/lib/claude-desktop ] || { echo "OMITIDA: hace falta la carpeta /usr/lib/claude-desktop"; exit 0; }
mkdir -p "$t"/{opt,bin,apps,polkit,conf,claude,deb,falso,run/user/1000} "$t"/var/{log/apt,lib/apt/lists/partial,lib/dpkg/{info,updates},cache/apt/archives/partial}
: > "$t/var/lib/dpkg/status"; python3 -I -c 'import socket,sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$t/run/user/1000/bus"
# Falsos: runuser ejecuta sin cambiar de usuario (la jaula solo tiene uno) y notify-send anota.
printf '#!/bin/sh\necho "usuario $2" >> /run/avisos\nshift 3; exec "$@"\n' > "$t/falso/runuser"
printf '#!/bin/sh\necho "$DBUS_SESSION_BUS_ADDRESS|$*" >> /run/avisos\n' > "$t/falso/notify-send"; chmod +x "$t"/falso/*
en() { bwrap --unshare-all --uid 0 --gid 0 --die-with-parent --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --bind "$t/deb" /tmp/deb --bind "$t/opt" /opt --bind "$t/bin" /usr/local/bin --bind "$t/apps" /usr/share/applications \
  --bind "$t/polkit" /usr/share/polkit-1/actions --bind "$t/conf" /etc/apt/apt.conf.d --bind "$t/claude" /usr/lib/claude-desktop --bind "$t/var" /var --bind "$t/run" /run --ro-bind "$t/falso/runuser" /usr/sbin/runuser \
  --ro-bind "$t/falso/notify-send" /usr/bin/notify-send --ro-bind "$aqui" "$aqui" --tmpfs /root --setenv HOME /root --setenv LC_ALL "${L:-es_ES.UTF-8}" --chdir / "$@"; }
dice() { n=$((n+1)); if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: «$2», esperaba «$3»"; tail -20 "$t/salida.txt" | sed 's/^/       | /'; f=$((f+1)); fi; }
CON='{"umber-finch.bin":"xx","l.js":"\"umber-finch\" \"4002574122\" sendUmberFinch device_check_token"}'
hacer() { d="$t/pk-$2"; mkdir -p "$d/DEBIAN" "$d/usr/lib/claude-desktop/resources"; python3 -I "$aqui/pruebas/juez.py" sintetico "$d/usr/lib/claude-desktop/resources/app.asar" "$3"
  printf 'Package: %s\nVersion: %s\nArchitecture: amd64\nMaintainer: prueba <prueba@invalid>\nDescription: paquete de prueba\n' "$1" "$2" > "$d/DEBIAN/control"; dpkg-deb --root-owner-group -b "$d" "$t/deb/$2.deb" >/dev/null; }
hacer claude-desktop 1.0 '{"l.js":"hola"}'; hacer claude-desktop 2.0 "$CON"; hacer claude-desktop 3.0 '{"l.js":"adios"}'; hacer claude-desktop 4.0 '{"l.js":"umber-finch \"4999999999\" sendUmberFinch"}'
mkdir -p "$t/pk-otro/DEBIAN"; printf 'Package: otro\nVersion: 9\nArchitecture: all\nMaintainer: prueba <prueba@invalid>\nDescription: otro paquete\n' > "$t/pk-otro/DEBIAN/control"; dpkg-deb --root-owner-group -b "$t/pk-otro" "$t/deb/otro.deb" >/dev/null
apt_() { : > "$t/run/avisos"; en apt-get -y -o APT::Sandbox::User=root --reinstall install "/tmp/deb/$1.deb" > "$t/salida.txt" 2>&1; rc=$?; }
linea() { grep -c "^De-Umber Finch: $1" "$t/salida.txt"; }
avisos() { grep -c '|' "$t/run/avisos"; }
asar() { sha256sum "$t/claude/resources/app.asar" | cut -c1-64; }

en "$aqui/instalar.sh" > "$t/salida.txt" 2>&1; dice "sin --avisar no toca apt" "$? $(find "$t/conf" -type f | wc -l)" "0 0"
apt_ 1.0; dice "sin --avisar apt no dice nada" "$rc $(linea '')" "0 0"
en "$aqui/instalar.sh" --avisar > "$t/salida.txt" 2>&1; dice "--avisar instala el aviso y revisa" "$? $(find "$t/conf" -type f | wc -l) $(linea 'Claude Desktop cambió. No encontré')" "0 1 1"
apt_ otro; dice "otro paquete: silencio" "$rc $(linea '') $(avisos)" "0 0 0"
apt_ 2.0; dice "una actualización lo trae: avisa en apt y con notificación" "$rc $(linea 'Claude Desktop cambió y trae Umber Finch') $(avisos)" "0 1 1"
dice "avisar no modifica la app" "$(asar)" "$(sha256sum "$t/pk-2.0/usr/lib/claude-desktop/resources/app.asar" | cut -c1-64)"
dice "la notificación va al bus de esa persona" "$(grep -c '^unix:path=/run/user/1000/bus|' "$t/run/avisos") $(grep -c '^usuario ' "$t/run/avisos")" "1 1"
apt_ otro; dice "no repite el mismo aviso" "$rc $(linea '') $(avisos)" "0 0 0"
en /opt/de-umber-finch/de-umber-finch bloquear /usr/lib/claude-desktop --confirmo > "$t/salida.txt" 2>&1; apt_ otro; dice "si lo quitaste, no molesta con notificaciones" "$rc $(linea 'Umber Finch sigue quitado') $(avisos)" "0 1 0"
apt_ 3.0; dice "una actualización limpia: solo una línea" "$rc $(linea 'Claude Desktop cambió. No encontré') $(avisos)" "0 1 0"
L=C.UTF-8 apt_ 4.0; dice "rastros desconocidos: avisa, en inglés o en el idioma del sistema" "$rc $(linea 'Claude Desktop c') $(avisos)" "0 1 1"
chmod 644 "$t/opt/de-umber-finch/de-umber-finch"; touch "$t/claude/resources/app.asar"; apt_ otro; dice "si el escáner falla, apt termina bien y lo dice" "$rc $(linea 'Claude Desktop cambió y no pude')" "0 1"
en "$aqui/instalar.sh" --sin-aviso > "$t/salida.txt" 2>&1; dice "--sin-aviso lo quita" "$? $(find "$t/conf" -type f | wc -l)" "0 0"
en "$aqui/instalar.sh" --avisar > "$t/salida.txt" 2>&1; en "$aqui/desinstalar.sh" > "$t/salida.txt" 2>&1; dice "desinstalar también lo quita" "$(find "$t"/{conf,opt} -mindepth 1 | wc -l)" 0
echo "$((n-f)) de $n correctas"; [ "$f" = 0 ]
