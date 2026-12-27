#!/bin/bash
# imagenes.sh destino: dibuja las piezas del tema
D=$1; EP=$(dirname "$(realpath "$0")")/../iconos/ep; mkdir -p "$D"; N=48; X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
r() { rsvg-convert "$@"; }
# la escritura, paso a paso, y el fondo con grano fino para que el degradado no haga escalones
python3 "$EP/generar.py" cuadros "$X" $N
for i in $(seq 0 $((N-1))); do r --unlimited -o "$D/ep$i.png" "$X/ep$i.svg" & done; wait
r -o "$X/f.png" "$EP/fondo.svg"; ffmpeg -v error -y -i "$X/f.png" -vf "crop=1920:1200,format=rgb24,noise=alls=6:allf=u" "$D/fondo.png"
svg() { echo "<svg xmlns='http://www.w3.org/2000/svg' width='$2' height='$3'>$4</svg>" | r -o "$D/$1.png"; }
svg carril 240 6 "<rect width='240' height='6' rx='3' fill='#fff' fill-opacity='.24'/>"
svg izq 3 6 "<circle cx='3' cy='3' r='3' fill='#fff'/>"
svg der 3 6 "<circle cx='0' cy='3' r='3' fill='#fff'/>"
svg medio 4 6 "<rect width='4' height='6' fill='#fff'/>"
svg campo 300 38 "<rect x='.5' y='.5' width='299' height='37' rx='18.5' fill='#fff' fill-opacity='.13' stroke='#fff' stroke-opacity='.32'/>"
svg punto 8 8 "<circle cx='4' cy='4' r='3.6' fill='#fff'/>"
T="font-family='Inter' font-size='14' fill='#fff'"
svg pista 260 38 "<text x='1' y='24' $T fill-opacity='.62'>Contraseña del disco</text>"
svg mal 420 20 "<text x='210' y='15' text-anchor='middle' $T font-weight='500'>Contraseña incorrecta. Prueba otra vez.</text>"
svg mayus 420 20 "<text x='210' y='15' text-anchor='middle' $T fill-opacity='.8'>⇪ Bloq Mayús está activado</text>"
