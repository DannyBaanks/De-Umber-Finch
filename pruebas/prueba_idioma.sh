#!/usr/bin/env bash
# Uso: pruebas/prueba_idioma.sh CARPETA_TEMPORAL_VACIA. Todo es sintético.
# Corre los mismos casos en español y en inglés: mismo código de salida y mismos archivos, y nada en español dentro del inglés.
set -u
aqui="$(realpath "$(dirname "$0")")"; bin="${DUF_BIN:-$aqui/../bin/de-umber-finch}"; t="$1"; mkdir -p "$t"; t="$(realpath "$t")"; f=0; n=0
dice() { n=$((n+1)); if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: «$2», esperaba «$3»"; f=$((f+1)); fi; }
juez() { python3 -I "$aqui/juez.py" "$@"; }
CON='{"umber-finch.bin":"xx","l.js":"\"umber-finch\" \"4002574122\" sendUmberFinch device_check_token"}'

# Idioma: el del sistema, o el que se pida. Las rutas de ejemplo no llevan palabras en español.
primera() { env -u LC_ALL -u LC_MESSAGES -u LANG "$@" 2>&1 | head -1 | grep -oE 'detecta|finds|accepts|acepta'; }
dice "sistema en español" "$(primera LANG=es_MX.UTF-8 "$bin" ayuda)" detecta
dice "sistema en inglés" "$(primera LANG=en_US.UTF-8 "$bin" ayuda)" finds
dice "otro idioma o ninguno: inglés" "$(primera LANG=fr_FR.UTF-8 "$bin" ayuda) $(primera "$bin" ayuda)" "finds finds"
dice "LC_ALL manda sobre LANG" "$(primera LC_ALL=en_US.UTF-8 LANG=es_MX.UTF-8 "$bin" ayuda)" finds
dice "--idioma y --lang mandan sobre el sistema" "$(primera LANG=en_US.UTF-8 "$bin" help --idioma es) $(primera LANG=es_MX.UTF-8 "$bin" help --lang en)" "detecta finds"
"$bin" scan --lang xx >/dev/null 2>&1; dice "un idioma desconocido es un error" "$?" 2

# Los mismos casos, con las órdenes de cada idioma.
correr() { # idioma observar bloquear permitir restaurar forense recibos --confirmo --registro --casa
  local i="$1" d="$t/$1"; mkdir -p "$d/app" "$d/n"; : > "$d/salida.txt"; : > "$d/codigos.txt"
  v() { "$bin" "$@" --idioma "$i" >> "$d/salida.txt" 2>&1; echo "$?" >> "$d/codigos.txt"; [ -f "$d/app/app.asar" ] && sha256sum < "$d/app/app.asar" >> "$d/codigos.txt"; }
  local a="$d/app/app.asar" r="$9" c="$8"
  juez sintetico "$a" "$CON"
  v "$2" "$a" "$r" "$d/log"; v "$3" "$a" "$r" "$d/log"; v "$4" "$a" "$r" "$d/log"; v "$4" "$a" "$c" "$r" "$d/log"; v "$2" "$a" "$r" "$d/log"
  v "$3" "$a" "$c" "$r" "$d/log"; v "$2" "$a" "$r" "$d/log"; v "$5" "$a" "$r" "$d/log"; v "$5" "$a" "$c" "$r" "$d/log"; v "$7" "$r" "$d/log"
  sed -i '1s/permitir/bloquear/' "$d/log/recibos.jsonl"; v "$7" "$r" "$d/log"; v "$3" "$a" "$c" "$r" "$d/log"
  juez sintetico "$d/n/duda.asar" '{"l.js":"umber-finch \"4999999999\" sendUmberFinch"}'; v "$2" "$d/n/duda.asar"
  juez sintetico "$d/n/bien.asar" '{"l.js":"hi"}'; v "$2" "$d/n/bien.asar"; v "$5" "$d/n/bien.asar"
  echo xx > "$d/n/umber-finch.bin"; v "$2" "$d/n/umber-finch.bin"; echo xx > "$d/n/x.asar"; v "$2" "$d/n/x.asar"; v "$2" "$d/n/nope"
  mkdir "$d/n/empty"; v "$2" "$d/n/empty"; v nope; v "$2" --nope; v help
  juez sintetico "$d/n/b.asar" "$CON"; "$bin" "$3" "$d/n/b.asar" "$c" "$r" "$d/log2" >/dev/null; rm -f "$d"/n/b.asar.*.json; v "$5" "$d/n/b.asar"
  # Forense: cada conclusión.
  h=""; nuevo() { h="$d/h$1"; mkdir -p "$h/.config/Claude/logs" "$h/dpkg"; echo "${2:-2026-12-23 12:08:40 upgrade claude-desktop:amd64 19.9903.1 19.56994.1}" > "$h/dpkg/dpkg.log"; }
  z() { v "$6" "$c10" "$h" --dpkg "$h/dpkg"; }; local c10="${10}"; set -- "$@"
  nuevo 1; z "$@"; nuevo 2 '2026-12-12 08:43:10 upgrade claude-desktop:amd64 18.35363.2 19.9903.1'; z "$@"
  nuevo 3 '2026-12-20 01:00:00 upgrade claude-desktop:amd64 19.9903.1 19.11111.1'; z "$@"
  nuevo 4; echo '{"k":1798000000000}' > "$h/.config/Claude/umber-finch.json"; echo '2026-12-24 10:00:00 [info] [umber-finch] not sent (Error)' > "$h/.config/Claude/logs/main.log"; z "$@"
  nuevo 5; echo '{"a":"k"}' > "$h/.config/Claude/umber-finch-3.json"; echo '{}' > "$h/.config/Claude/umber-finch.json"; z "$@"
  nuevo 6; echo '{x' > "$h/.config/Claude/umber-finch.json"; z "$@"
  nuevo 7; printf '{"timestamp":1798652730498,"features":{"4002574122":{"on":true}}}' | gzip > "$h/.config/Claude/fcache"; z "$@"
  nuevo 8; echo '{}' | gzip > "$h/.config/Claude/fcache"; rm -f "$h/dpkg/dpkg.log"; z "$@"
  nuevo 9; echo zz > "$h/.config/Claude/fcache"; chmod 000 "$h/dpkg/dpkg.log"; z "$@"; chmod 644 "$h/dpkg/dpkg.log"
  h="$d/none"; mkdir -p "$h"; z "$@"
}
correr es observar bloquear permitir restaurar forense recibos --confirmo --registro --casa
correr en scan block allow restore forensics receipts --confirm --log --home
dice "se probaron todos los casos" "$(grep -cE '^[0-9]$' "$t/es/codigos.txt")" "$(grep -cE '^[0-9]$' "$t/en/codigos.txt")"
dice "mismos códigos de salida y mismos archivos" "$(cmp "$t/es/codigos.txt" "$t/en/codigos.txt" && echo igual)" igual
dice "misma cantidad de líneas" "$(grep -c . "$t/es/salida.txt")" "$(grep -c . "$t/en/salida.txt")"
ESP='[áéíóúñ¿¡«»]|\b(de|la|el|los|las|una?|que|no se|con|sin|para|por|en|del|está|módulo|archivo|recibos|presente|limpio|bloqueado|permitido|dudoso|marca|permiso|registro|hecho|iniciado|hoy|antes)\b'
limpio() { sed -E "s#$t[^ ]*##g; s/de-umber-finch//g; s/De-Umber Finch//g; s/recibos\.jsonl//g; s/es\|en|es or en//g" "$1"; }
limpio "$t/en/salida.txt" | grep -inE "$ESP" | tee "$t/quedo.txt" | head; dice "en inglés no queda español" "$(wc -l < "$t/quedo.txt")" 0
dice "control: el filtro sí encuentra español" "$([ "$(limpio "$t/es/salida.txt" | grep -icE "$ESP")" -gt 50 ] && echo si)" si
dice "los recibos guardados no dependen del idioma" "$(grep -ohE '"(accion|resultado)":"[a-z]+"' "$t/en/log/recibos.jsonl" | md5sum)" "$(grep -ohE '"(accion|resultado)":"[a-z]+"' "$t/es/log/recibos.jsonl" | md5sum)"
# Los hallazgos en los dos idiomas: mismas tablas, versiones, huellas y nombres de archivo.
datos() { grep -oE '[0-9a-f]{8}…|[0-9]+\.[0-9]+\.[0-9]+|20[0-9]{2}-[0-9]{2}-[0-9]{2}( [0-9:]{5})?|[0-9]+ bytes|umber[-F][A-Za-z0-9.-]+' "$aqui/../docs/$1" | sort; grep -c '^|' "$aqui/../docs/$1"; grep -c '^#' "$aqui/../docs/$1"; }
dice "HALLAZGOS y FINDINGS traen los mismos datos" "$(diff <(datos HALLAZGOS.md) <(datos FINDINGS.md) >&2 && echo igual)" igual
echo "$((n-f)) de $n correctas"; [ "$f" = 0 ]
