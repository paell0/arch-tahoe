#!/bin/bash
# Cambia el E.P del menú, de los iconos y del arranque por lo que quieras.
#   ./marca.sh "J.M"               iniciales, un nombre o una palabra, con letra manuscrita
#   ./marca.sh logo.svg [--color]  un dibujo tuyo (SVG); sin --color sale la silueta en blanco
#   ./marca.sh --original          vuelve al E.P
#   ./marca.sh                     pregunta
set -e
[ "$(id -u)" != 0 ] || { echo "Sin sudo: la marca es de cada usuario"; exit 1; }
A="$(realpath -- "$1" 2>/dev/null || true)"; cd "$(dirname "$(realpath "$0")")"
C=~/.local/share/tahoe/marca; N=$(mktemp -d); trap 'rm -rf "${N:?}"' EXIT
if [ "$1" != --aplicar ]; then
  T=$1; [ -n "$T" ] || read -rp "¿Qué quieres que ponga? [E.P] " T
  case $T in
    --original|"") echo E.P > "$N/texto";;
    --*) sed -n '2,6s/^# \?//p' "$(basename "$0")"; exit 1;;
    *.svg) [ -r "$A" ] || { echo "No encuentro $T"; exit 1; }; cp -- "$A" "$N/imagen.svg"; [ "$2" != --color ] || touch "$N/color";;
    *.png|*.jpg|*.jpeg|*.webp) echo "Tiene que ser un SVG: así se ve nítido a cualquier tamaño"; exit 1;;
    *) [ ${#T} -le 16 ] || { echo "Como mucho 16 letras: tiene que caber en la barra"; exit 1; }; printf '%s\n' "$T" > "$N/texto";;
  esac
  # Primero se dibuja: si falla, se queda la que había
  MARCA=$N python3 iconos/ep/generar.py "$N" 2> "$N/error" || { tail -1 "$N/error" | sed 's/^[A-Za-z.]*Error: //'; exit 1; }
  rm -f "${N:?}/error"; mkdir -p "$C"; rm -f "${C:?}/texto" "${C:?}/imagen.svg" "${C:?}/color" "${C:?}/Marca.png"; cp "$N"/* "$C/"
else
  mkdir -p "$C"; MARCA=$C python3 iconos/ep/generar.py "$C"
fi
# Iconos: sustituye al logotipo del paquete y sale en «Acerca de este equipo»
for t in MacTahoe MacTahoe-light MacTahoe-dark; do
  [ -d ~/.local/share/icons/$t ] || continue
  o=; [ $t != MacTahoe-dark ] || o=-oscuro
  find ~/.local/share/icons/$t -type f \( -name 'start-here.svg' -o -name 'start-here-symbolic.svg' -o -name 'start-here-kde-plasma.svg' \) | while read -r f; do
    case $f in *symbolic*|*/16/*|*/22/*|*/24/*) cp "$C/ep-symbolic$o.svg" "$f";; *) cp "$C/ep-cristal.svg" "$f";; esac
  done
  gtk-update-icon-cache -qf ~/.local/share/icons/$t 2>/dev/null || true
done
install -Dm644 "$C/ep-cristal.svg" ~/.local/share/icons/hicolor/scalable/apps/tahoe-ep.svg
rm -f ~/.cache/icon-cache.kcache
# Menú de la barra
P=~/.local/share/plasma/plasmoids/org.tahoe.manzana/contents/ui
[ ! -d $P ] || cp "$C"/Marca.* $P/
[ "$1" != --aplicar ] || exit 0
[ ! -d $P ] || systemctl --user try-restart plasma-plasmashell.service || true
echo "Hecho."
[ ! -d /usr/share/plymouth/themes/tahoe ] || echo "Para que salga también al arrancar: sudo arranque/marca.sh"
