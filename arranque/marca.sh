#!/bin/bash
# Vuelve a dibujar el arranque con la marca elegida en ./marca.sh (necesita sudo)
set -e
T=/usr/share/plymouth/themes/tahoe; [ -d $T ] || { echo "Antes hay que instalar el arranque: sudo arranque/instalar.sh"; exit 1; }
N=$(mktemp -d); trap 'rm -rf "${N:?}"' EXIT
bash "$(dirname "$(realpath "$0")")/imagenes.sh" "$N"
[ -s "$N/ep47.png" ] && install -m644 "$N"/*.png $T/
mkinitcpio -P
echo "Hecho. Se verá al encender."
