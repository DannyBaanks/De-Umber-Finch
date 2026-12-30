#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Instala o actualiza De-Umber Finch. No escanea ni cambia nada: eso lo decides tú.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Córrelo con: sudo ./instalar.sh"; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
[ "$(uname -m)" = x86_64 ] || { echo "Por ahora solo funciona en PC de 64 bits (x86_64); no instalo nada."; exit 1; }
sha256sum -c --quiet bin/SHA256SUMS || { echo "El programa no coincide con su suma; no instalo nada."; exit 1; }
install -d -m 755 /opt/de-umber-finch
install -m 755 bin/de-umber-finch /opt/de-umber-finch/
install -m 644 ventana.py LICENSE NOTICE docs/HALLAZGOS.md /opt/de-umber-finch/
install -Dm 644 packaging/de-umber-finch.policy /usr/share/polkit-1/actions/de-umber-finch.policy
install -Dm 644 packaging/de-umber-finch.desktop /usr/share/applications/de-umber-finch.desktop
install -d -m 755 /usr/local/bin
ln -sfn /opt/de-umber-finch/de-umber-finch /usr/local/bin/de-umber-finch
echo "Listo. Abre De-Umber Finch desde tus aplicaciones, o usa: de-umber-finch forense"
/usr/bin/python3 -I -c 'import gi; gi.require_version("Adw", "1"); from gi.repository import Adw' 2>/dev/null || echo "Para la ventana falta: sudo apt install python3-gi gir1.2-adw-1"
