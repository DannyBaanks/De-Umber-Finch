#!/usr/bin/env bash
# Uso: pruebas/prueba.sh APP_ASAR_CON_UMBER_FINCH CARPETA_TEMPORAL_VACIA
# Trabaja siempre sobre una copia. Deja los archivos en la carpeta para inspección.
set -u
aqui="$(realpath "$(dirname "$0")")"; bin="${DUF_BIN:-$aqui/../bin/de-umber-finch}"
orig="$1"; t="$2"; mkdir -p "$t/app/resources"; a="$t/app/resources/app.asar"; reg="$t/registro"
fallos=0; hechas=0
juez() { python3 -I "$aqui/juez.py" "$@"; }
sha() { sha256sum "$1" | cut -d' ' -f1; }
duf() { "$bin" "$@" --idioma es --registro "$reg" > "$t/salida.txt" 2>&1; rc=$?; }
ok() { hechas=$((hechas+1)); if [ "$2" = "$3" ]; then echo "ok     $1"; else echo "FALLA  $1: esperaba «$3», salió «$2»"; sed 's/^/       | /' "$t/salida.txt"; fallos=$((fallos+1)); fi; }
dice() { grep -c "^$1" "$t/salida.txt"; }

cp -- "$orig" "$a"; s0="$(sha "$a")"
duf observar "$a";              ok "observar lo detecta" "$rc $(dice PRESENTE)" "1 1"
ok "observar no cambia nada" "$(sha "$a")" "$s0"
duf bloquear "$a";              ok "bloquear sin --confirmo solo enseña el plan" "$rc $(dice PLAN) $(sha "$a")" "1 1 $s0"
duf permitir "$a" --confirmo;   ok "permitir no cambia la app" "$rc $(sha "$a")" "0 $s0"
duf observar "$a";              ok "observar respeta lo permitido" "$rc $(dice PERMITIDO)" "0 1"
duf bloquear "$a" --confirmo;   ok "bloquear con --confirmo" "$rc $(dice BLOQUEADO)" "0 1"
s1="$(sha "$a")"; ok "el bloqueo cambió el archivo" "$([ "$s1" != "$s0" ] && echo si)" "si"
duf observar "$a";              ok "observar lo ve bloqueado" "$rc $(dice BLOQUEADO)" "0 1"
ok "juez: sumas internas válidas" "$(juez integridad "$a" | cut -d' ' -f1-2)" "integridad correcta"
juez cambiados "$orig" "$a" > "$t/cambiados.txt"
ok "juez: solo cambian 3 archivos internos" "$(wc -l < "$t/cambiados.txt") $(grep -c 'umber-finch.bin$' "$t/cambiados.txt")" "3 1"
juez extraer "$orig" exports.sendUmberFinch "$t/antes.js"; juez extraer "$a" exports.sendUmberFinch "$t/despues.js"
if [ "$(sha "$t/antes.js")" = 2491857b46e0e97a3f63bc66e5b6aaf0c4f7d75cb245f7908ee0fff95a3dbed4 ]; then
  ok "control: el original intenta 3 envíos" "$(node "$aqui/lanzador.cjs" "$t/antes.js" | grep -o '"envios":[0-9]*')" '"envios":3'
  ok "el bloqueado intenta 0 envíos" "$(node "$aqui/lanzador.cjs" "$t/despues.js" | grep -o '"envios":[0-9]*')" '"envios":0'
else echo "OMITIDA conducta del lanzador: solo conozco los nombres internos de 19.56994.1"; fi
duf bloquear "$a" --confirmo;   ok "bloquear dos veces no hace nada" "$rc $(sha "$a")" "0 $s1"
duf restaurar "$a";             ok "restaurar pide --confirmo" "$(sha "$a")" "$s1"
duf restaurar "$a" --confirmo;  ok "restaurar deja el original exacto" "$rc $(sha "$a")" "0 $s0"
duf recibos;                    ok "la cadena de recibos cuadra" "$rc $(dice 'CADENA OK')" "0 1"

cp -r -- "$reg" "$t/registro-bueno"; sed -i '1s/permitir/bloquear/' "$reg/recibos.jsonl"
duf recibos;                    ok "detecta un recibo alterado" "$rc $(dice ROTO)" "2 1"
duf bloquear "$a" --confirmo;   ok "con el registro roto no bloquea" "$rc $(sha "$a")" "2 $s0"
cp -- "$t/registro-bueno/recibos.jsonl" "$reg/recibos.jsonl"

base='"umber-finch.bin":"xx","l.js":"\"umber-finch\" \"4002574122\" sendUmberFinch device_check_token"'
prueba_sint() { juez sintetico "$t/s.asar" "$2"; z="$(sha "$t/s.asar")"; duf bloquear "$t/s.asar" --confirmo; ok "$1" "$rc $(dice "$3") $([ "$(sha "$t/s.asar")" = "$z" ] && echo igual || echo cambió)" "$4"; }
prueba_sint "sintético completo se bloquea"           "{$base}" BLOQUEADO "0 1 cambió"
prueba_sint "en caché precompilada: duda y no toca"   "{$base,\"l.js.jsc\":\"4002574122\"}" DUDOSO "3 1 igual"
prueba_sint "sin interruptor conocido: duda y no toca" '{"umber-finch.bin":"xx","l.js":"umber-finch \"4999999999\" sendUmberFinch"}' DUDOSO "3 1 igual"
prueba_sint "app sin el módulo: limpia"               '{"l.js":"hola"}' LIMPIO "0 1 igual"
head -c 5000 "$orig" > "$t/roto.asar"; duf bloquear "$t/roto.asar" --confirmo; ok "archivo truncado: error, sin reventar" "$rc $(dice ERROR)" "2 1"
ok "no quedan temporales" "$(find "$t" -name '*-tmp' | wc -l)" "0"
echo "$((hechas-fallos)) de $hechas correctas"; [ "$fallos" = 0 ]
