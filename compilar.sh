#!/bin/bash
# Compila todo. La decoración se instala aparte porque necesita sudo.
set -e; cd "$(dirname "$0")"
for d in ventanas cristal marcos estilo shell finder camara huella; do cmake -S $d -B ~/.cache/tahoe-$d -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr >/dev/null; ninja -C ~/.cache/tahoe-$d; done
cmake -S acceso/greeter -B ~/.cache/tahoe-acceso -G Ninja -DCMAKE_BUILD_TYPE=Release >/dev/null; ninja -C ~/.cache/tahoe-acceso
echo "Para la decoración: sudo install -m755 $(find ~/.cache/tahoe-ventanas -name '*tahoedecoration.so' | head -1) /usr/lib/qt6/plugins/org.kde.kdecoration3/org.tahoe.decoration.so"
