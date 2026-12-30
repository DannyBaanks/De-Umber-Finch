#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Instala o actualiza De-Umber Finch. No cambia Claude Desktop: eso lo decides tú.
#   --avisar     además, apt lo escanea y te avisa cuando Claude Desktop cambie (opcional)
#   --sin-aviso  quita ese aviso
set -euo pipefail
di() { case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) echo "$1";; *) echo "$2";; esac; }
gancho=/etc/apt/apt.conf.d/90de-umber-finch
case "${1:-}" in ""|--avisar|--sin-aviso) ;; *) di "No conozco «$1». Opciones: --avisar, --sin-aviso" "Unknown option: $1. Options: --avisar (alert me after updates), --sin-aviso (stop alerts)"; exit 1;; esac
[ "$(id -u)" = 0 ] || { di "Córrelo con: sudo ./instalar.sh" "Run it with: sudo ./instalar.sh"; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
[ "$(uname -m)" = x86_64 ] || { di "Por ahora solo funciona en PC de 64 bits (x86_64); no instalo nada." "It only works on 64-bit PCs (x86_64) for now; nothing was installed."; exit 1; }
sha256sum -c --quiet bin/SHA256SUMS || { di "El programa no coincide con su suma; no instalo nada." "The program does not match its checksum; nothing was installed."; exit 1; }
install -d -m 755 /opt/de-umber-finch
install -m 755 bin/de-umber-finch packaging/avisar.sh /opt/de-umber-finch/
install -m 644 ventana.py LICENSE NOTICE docs/HALLAZGOS.md docs/FINDINGS.md /opt/de-umber-finch/
install -Dm 644 packaging/de-umber-finch.policy /usr/share/polkit-1/actions/de-umber-finch.policy
install -Dm 644 packaging/de-umber-finch.desktop /usr/share/applications/de-umber-finch.desktop
install -d -m 755 /usr/local/bin
ln -sfn /opt/de-umber-finch/de-umber-finch /usr/local/bin/de-umber-finch
di "Listo. Abre De-Umber Finch desde tus aplicaciones, o usa: de-umber-finch forense" "Done. Open De-Umber Finch from your applications."
case "${1:-}" in
  --avisar)
    [ -d "${gancho%/*}" ] || { di "Aquí no hay apt; el aviso no se instaló." "apt was not found here; alerts were not installed."; exit 1; }
    install -m 644 packaging/90de-umber-finch "$gancho"
    di "Te avisaré cuando apt cambie Claude Desktop. Para quitarlo: sudo ./instalar.sh --sin-aviso" "I will alert you when apt changes Claude Desktop. To stop: sudo ./instalar.sh --sin-aviso"
    /opt/de-umber-finch/avisar.sh;;
  --sin-aviso) rm -f "$gancho" /var/lib/de-umber-finch/aviso-apt; di "Ya no te avisaré." "Alerts are off.";;
esac
/usr/bin/python3 -I -c 'import gi; gi.require_version("Adw", "1"); from gi.repository import Adw' 2>/dev/null || di "Para la ventana falta: sudo apt install python3-gi gir1.2-adw-1" "The window also needs: sudo apt install python3-gi gir1.2-adw-1"
