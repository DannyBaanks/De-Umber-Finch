#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Quita De-Umber Finch. No deshace un bloqueo: para eso, antes usa «Deshacer» en la ventana.
# Los recibos en /var/lib/de-umber-finch se quedan.
set -uo pipefail
[ "$(id -u)" = 0 ] || { echo "Córrelo con: sudo ./desinstalar.sh"; exit 1; }
rm -f /usr/local/bin/de-umber-finch /usr/share/applications/de-umber-finch.desktop /usr/share/polkit-1/actions/de-umber-finch.policy
for f in de-umber-finch ventana.py LICENSE NOTICE HALLAZGOS.md; do rm -f "/opt/de-umber-finch/$f"; done
rmdir /opt/de-umber-finch 2>/dev/null
echo "De-Umber Finch ya no está."
