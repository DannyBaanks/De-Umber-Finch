#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Quita De-Umber Finch. No deshace un bloqueo: para eso, antes usa «Deshacer» en la ventana.
# Los recibos en /var/lib/de-umber-finch se quedan.
set -uo pipefail
di() { case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) echo "$1";; *) echo "$2";; esac; }
[ "$(id -u)" = 0 ] || { di "Córrelo con: sudo ./desinstalar.sh" "Run it with: sudo ./desinstalar.sh"; exit 1; }
rm -f /etc/apt/apt.conf.d/90de-umber-finch /var/lib/de-umber-finch/aviso-apt /usr/local/bin/de-umber-finch /usr/share/applications/de-umber-finch.desktop /usr/share/polkit-1/actions/de-umber-finch.policy
for f in de-umber-finch avisar.sh ventana.py LICENSE NOTICE HALLAZGOS.md FINDINGS.md; do rm -f "/opt/de-umber-finch/$f"; done
rmdir /opt/de-umber-finch 2>/dev/null
di "De-Umber Finch ya no está." "De-Umber Finch has been removed."
