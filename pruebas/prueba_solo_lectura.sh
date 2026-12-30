#!/usr/bin/env bash
# Uso: pruebas/prueba_solo_lectura.sh CARPETA_TEMPORAL_VACIA
# Demuestra que escanear no modifica nada ni usa la red. Corre sobre tu Claude Desktop instalado y tu perfil, solo leyendo.
# Dos pruebas distintas: las llamadas que el programa hace al sistema (strace) y una foto de la instalación antes y después.
set -u; export LC_ALL=C
aqui="$(realpath "$(dirname "$0")")"; bin="${DUF_BIN:-$aqui/../bin/de-umber-finch}"; t="$1"; mkdir -p "$t"; f=0; n=0
app="${DUF_APP:-/usr/lib/claude-desktop}"
dice() { n=$((n+1)); if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: «$2», esperaba «$3»"; f=$((f+1)); fi; }
# Contenido, permisos, dueño, tamaño y fechas de modificación y cambio de cada archivo legible.
foto() { find "$1" -printf '%p %y %m %u %g %s %T@ %C@\n' 2>/dev/null | sort; find "$1" -type f -readable -print0 2>/dev/null | sort -z | xargs -0r sha256sum; }
mirar() { strace -f -qq -o "$t/$1.traza" -e trace=%file,%network,ftruncate,fchmod,fchown,fallocate,copy_file_range,sendfile,io_uring_setup "$bin" "${@:2}" --idioma es > "$t/$1.txt" 2>&1; }
# Aperturas para escribir y cambios en archivos.
escribe() { grep -E 'O_WRONLY|O_RDWR|O_CREAT|O_TRUNC|(rename|unlink|mkdir|rmdir|link|symlink|truncate|chmod|chown|utimens|mknod|setxattr|removexattr|fallocate|copy_file_range|io_uring_setup)[a-z0-9]*\(' "$t/$1.traza" | grep -vcE '"/dev/(null|tty)"|readlink(at)?\('; }
red() { grep -cE '(socket|connect|sendto|sendmsg|bind)\(' "$t/$1.traza"; }

mkdir -p "$t/muestra"; python3 -I "$aqui/juez.py" sintetico "$t/muestra/app.asar" '{"umber-finch.bin":"xx","l.js":"\"umber-finch\" \"4002574122\" sendUmberFinch device_check_token"}'
foto "$t/muestra" > "$t/m0"
mirar control bloquear "$t/muestra/app.asar" --confirmo --registro "$t/recibos-control"
foto "$t/muestra" > "$t/m1"
dice "control: strace sí ve escribir a «bloquear»" "$([ "$(escribe control)" -gt 0 ] && echo si)" si
dice "control: la foto sí nota el cambio" "$(cmp -s "$t/m0" "$t/m1" || echo si)" si

if [ -d "$app" ]; then
  foto "$app" > "$t/a0"
  mirar observar observar; mirar forense forense
  foto "$app" > "$t/a1"
  for o in observar forense; do
    dice "$o terminó y dio un resultado" "$([ -s "$t/$o.traza" ] && grep -qE 'LIMPIO|PRESENTE|BLOQUEADO|PERMITIDO|DUDOSO|SEÑALES|PERMISO|ENVIADO|EXPOSICIÓN|CONCLUYENTE' "$t/$o.txt" && echo si)" si
    dice "$o no abre nada para escribir" "$(escribe "$o")" 0
    dice "$o no usa la red" "$(red "$o")" 0
  done
  dice "la instalación queda idéntica" "$(cmp "$t/a0" "$t/a1" && echo igual)" igual
else echo "OMITIDA la instalación real: no existe $app"; fi
echo "$((n-f)) de $n correctas"; [ "$f" = 0 ]
