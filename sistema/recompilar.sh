#!/bin/bash
# Lo ejecuta pacman (root) al actualizar KWin: compila de nuevo el cristal, los marcos, el estilo Qt y la decoración de ventanas.
# Solo usa la copia de /usr/local/src/tahoe, que es de root. Si algo falla, KDE sigue con su desenfoque normal.
set -u
export PATH=/usr/bin LC_ALL=C.UTF-8
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
hacer() { # carpeta  objetivo  destino
  local n=${1//\//-}
  if cmake -S "/usr/local/src/tahoe/$1" -B "$T/$n" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr >"$T/$n.log" 2>&1 && ninja -C "$T/$n" >>"$T/$n.log" 2>&1; then
    # archivo nuevo y cambio de nombre: no se pisa la biblioteca que KWin tiene abierta
    install -Dm755 "$T/$n/$2" "$3.nuevo" && mv -f "$3.nuevo" "$3" && echo "Tahoe: $1 recompilado"
  else
    cp "$T/$n.log" "/var/log/tahoe-$n.log"; echo "Tahoe: $1 no compila con esta versión de KWin; detalles en /var/log/tahoe-$n.log"
  fi
}
Q=/usr/lib/qt6/plugins
hacer cristal tahoe_cristal.so $Q/kwin/effects/plugins/tahoe_cristal.so &
hacer marcos tahoe_marcos.so $Q/kwin/effects/plugins/tahoe_marcos.so &
hacer ventanas libtahoedecoration.so $Q/org.kde.kdecoration3/org.tahoe.decoration.so &
hacer estilo tahoeestilo.so $Q/styles/tahoeestilo.so &
hacer acceso/greeter tahoe-acceso /usr/local/lib/tahoe/tahoe-acceso &
wait
exit 0
