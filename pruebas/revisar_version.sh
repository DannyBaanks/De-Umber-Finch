#!/usr/bin/env bash
# Uso: pruebas/revisar_version.sh VERSION CARPETA_TEMPORAL
# Repite el análisis de una versión de docs/versiones.tsv e imprime su fila, con los mismos campos.
# Necesita el repositorio apt oficial de Claude Desktop. No instala nada: baja el paquete y extrae dos archivos.
# Si CARPETA ya tiene el .deb, lo usa. Lo descargado es código de Anthropic: no lo publiques.
set -u; export LC_ALL=C
aqui="$(realpath "$(dirname "$0")")"; bin="${DUF_BIN:-$aqui/../bin/de-umber-finch}"
v="$1"; mkdir -p "$2/$v"; d="$(realpath "$2")"; deb="$d/claude-desktop_${v}_amd64.deb"; x="$d/$v"
morir() { echo "$v: $1" >&2; exit 1; }
ficha="$(apt-cache show "claude-desktop=$v")" || morir "no está en tu índice de apt"
campo() { awk -v c="$1:" '$1==c{print $2; exit}' <<<"$ficha"; }
[ -f "$deb" ] || (cd "$d" && apt-get download "claude-desktop=$v" >&2) || morir "no se pudo descargar"
sha="$(sha256sum "$deb" | cut -c1-64)"; [ "$sha" = "$(campo SHA256)" ] || morir "el .deb no coincide con el índice de apt"
url="https://downloads.claude.ai/claude-desktop/apt/stable/$(campo Filename)"
pub="$(curl -fsSI -m 30 "$url" | tr -d '\r' | awk 'tolower($1)=="last-modified:"{$1="";print}')"
[ -n "$pub" ] && pub="$(date -u -d "$pub" +%FT%TZ)" || pub="-"

r="$x/usr/lib/claude-desktop/resources"; a="$r/app.asar"
dpkg-deb --fsys-tarfile "$deb" | tar -x -C "$x" --wildcards '*/resources/app.asar' '*/claude-native-binding.node' || morir "no se pudo extraer"
# Barrido de bytes, independiente de la herramienta.
rastros=""; for p in umber-finch umberFinch device_check_token 4002574122; do rastros="$rastros${rastros:+/}$(grep -aoF -- "$p" "$a" | wc -l)"; done
nativo="$(find "$x" -name claude-native-binding.node -exec grep -aoiE 'umber_?finch' {} + | wc -l)"
# La herramienta.
duf() { "$bin" "$@" --idioma es --registro "$x/recibos"; }
o="$(duf observar "$a")"; res="$(awk 'NR==1{print $1}' <<<"$o")"
bytes="$(sed -n 's/.*cifrado: \([0-9]*\) bytes.*/\1/p' <<<"$o")"; modulo="$(sed -n 's/.*sha256 \([0-9a-f]\{64\}\).*/\1/p' <<<"$o" | head -1)"
quita="-"
if [ "$res" = PRESENTE ]; then
  s0="$(sha256sum "$a" | cut -c1-64)"; quita=falla
  duf bloquear "$a" --confirmo >/dev/null && python3 -I "$aqui/juez.py" integridad "$a" | grep -q '^integridad correcta' &&
    duf restaurar "$a" --confirmo >/dev/null && [ "$(sha256sum "$a" | cut -c1-64)" = "$s0" ] && quita=correcto
fi
printf '%s\t' "$v" "$pub" "$res" "$rastros" "$nativo" "${bytes:--}" "${modulo:--}" "$quita" "$(campo Size)" "$sha"; printf '%s\n' "$url"
