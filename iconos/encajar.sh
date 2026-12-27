#!/bin/bash
# Da a los iconos que el paquete no trae la misma forma y margen que los demás.
# uso: encajar.sh nombre imagen.png [fondo]
D=~/.local/share/icons/MacTahoe/apps/scalable
b64=$(base64 -w0 "$2"); f=${3:-#ffffff}
T=$(mktemp -d); cat > "$T/a.svg" <<S
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 64 64"><defs><clipPath id="c"><rect x="4" y="4" width="56" height="56" rx="13"/></clipPath></defs><g clip-path="url(#c)"><rect width="64" height="64" fill="$f"/><image x="4" y="4" width="56" height="56" xlink:href="data:image/png;base64,$b64"/></g></svg>
S
# Qt no aplica recortes en SVG: se deja ya recortado en una imagen
rsvg-convert -w 128 "$T/a.svg" -o "$T/a.png"
echo "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' viewBox='0 0 64 64'><image width='64' height='64' xlink:href='data:image/png;base64,$(base64 -w0 "$T/a.png")'/></svg>" > "$D/$1.svg"
rm -r "$T"
