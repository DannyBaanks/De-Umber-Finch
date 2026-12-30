#!/usr/bin/env bash
# Uso: pruebas/prueba_instalar.sh CARPETA_TEMPORAL_VACIA. Instala y desinstala en una jaula; no toca tu sistema.
set -u
aqui="$(realpath "$(dirname "$0")/..")"; t="$1"; mkdir -p "$t"/{opt,bin,apps,polkit}
en() { bwrap --unshare-all --uid 0 --gid 0 --die-with-parent --ro-bind / / --dev /dev --proc /proc --bind "$t/opt" /opt --bind "$t/bin" /usr/local/bin --bind "$t/apps" /usr/share/applications --bind "$t/polkit" /usr/share/polkit-1/actions --tmpfs /root --setenv HOME /root "$@"; }
f=0; dice() { if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: «$2»"; f=1; fi; }
en "$aqui/instalar.sh" >/dev/null 2>"$t/err.txt"; dice "instala" "$?" 0
dice "deja 8 archivos y un enlace" "$(find "$t"/{opt,apps,polkit} -type f | wc -l) $(readlink "$t/bin/de-umber-finch")" "8 /opt/de-umber-finch/de-umber-finch"
en /usr/local/bin/de-umber-finch ayuda >/dev/null; dice "el programa instalado corre" "$?" 0
desktop-file-validate "$t/apps/de-umber-finch.desktop"; dice "el acceso de aplicaciones es válido" "$?" 0
xmllint --nonet --noout --nowarning "$t/polkit/de-umber-finch.policy" 2>/dev/null; dice "la política es XML válido" "$?" 0
en "$aqui/instalar.sh" >/dev/null 2>&1; dice "reinstalar encima funciona" "$?" 0
en "$aqui/desinstalar.sh" >/dev/null; dice "desinstalar no deja nada" "$(find "$t"/{opt,bin,apps,polkit} -mindepth 1 | wc -l)" 0
[ "$f" = 0 ]
