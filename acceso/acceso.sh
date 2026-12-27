#!/bin/bash
# Abre la pantalla de inicio de Tahoe; si no es la versión probada, falla o se pide con F12, abre la de KDE.
v=$(pacman -Q plasma-login-manager 2>/dev/null)
if [[ ${v#* } == 6.8.* ]]; then
  /usr/local/lib/tahoe/tahoe-acceso && exit 0
  echo "tahoe-acceso terminó con código $?; abro la pantalla de KDE" >&2
fi
exec ${TAHOE_KDE:-/usr/lib/plasma-login-greeter}
