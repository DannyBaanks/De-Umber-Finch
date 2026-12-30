#!/usr/bin/env bash
# Uso: pruebas/prueba_sin_ajenos.sh. Falla si git llevaría el módulo, un paquete, un respaldo o un binario que no sea el nuestro.
set -u; raiz="$(realpath "$(dirname "$0")/..")"; cd "$raiz" || exit 1; f=0
while IFS= read -r -d '' x; do
  case "$x" in *.asar|*.deb|*.bin|*.node|*.jsc|*.wasm|*.de-umber-finch-*.json|*recibos*.jsonl) echo "FALLA  tipo prohibido: $x"; f=1;; esac
  case "$x" in bin/de-umber-finch|docs/capturas/*.png) ;; *) LC_ALL=C grep -qP '\x00' "$x" && { echo "FALLA  binario inesperado: $x"; f=1; };; esac
  h="$(sha256sum "$x" | cut -c1-64)"; cut -f7 docs/versiones.tsv | grep -qx "$h" && { echo "FALLA  es el módulo: $x"; f=1; }
done < <(git ls-files -z --cached --others --exclude-standard)
[ "$f" = 0 ] && echo "ok     ningún componente de Claude Desktop en el repositorio"; exit "$f"
