#!/usr/bin/env python3
"""Dibuja la marca elegida con marca.sh (o el E.P): «generar.py CARPETA» hace los SVG y el QML del menú, y «cuadros CARPETA N», los pasos de la escritura para el arranque"""
import base64, os, subprocess, sys
sys.dont_write_bytecode = True
import trazos
from trazos import *
A = os.path.dirname(os.path.abspath(__file__)); IMAGEN = os.path.join(carpeta(), "imagen.svg"); PROPIA = os.path.exists(IMAGEN); COLOR = os.path.exists(os.path.join(carpeta(), "color"))
if PROPIA:
    # Un dibujo propio: silueta de un color, salvo que se pida con los suyos
    def png(color, alto=512):
        t = subprocess.run(["rsvg-convert", "--keep-aspect-ratio", "-w", str(alto * 4), "-h", str(alto), IMAGEN], check=True, capture_output=True).stdout
        an, al = (int.from_bytes(t[i:i+4], "big") for i in (16, 20)); u = "data:image/png;base64," + base64.b64encode(t).decode()
        if color:
            r, g, b = (int(color[i:i+2], 16) / 255 for i in (1, 3, 5))
            s = f'<svg xmlns="http://www.w3.org/2000/svg" width="{an}" height="{al}"><filter id="f" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feColorMatrix values="0 0 0 0 {r} 0 0 0 0 {g} 0 0 0 0 {b} 0 0 0 1 0"/></filter><image width="{an}" height="{al}" href="{u}" filter="url(#f)"/></svg>'
            u = "data:image/png;base64," + base64.b64encode(subprocess.run(["rsvg-convert", "--unlimited"], input=s.encode(), check=True, capture_output=True).stdout).decode()
        return u, an, al
    _, an, al = png(None); CAJA = (0, 0, round(114 * an / al, 2), 114); hechas = {}
    def dibujo(parte=1.0, px=GROSOR, color="#ffffff", extra="", suyo=False):
        c = None if suyo and COLOR else color
        if c not in hechas: hechas[c] = png(c)[0]
        return f'<g {extra} opacity="{parte:.3f}"><image width="{CAJA[2]}" height="114" href="{hechas[c]}"/></g>'
else:
    def dibujo(parte=1.0, px=GROSOR, color="#fff", extra="", suyo=False): return grupo(parte, px, color, extra)
X, Y, W, H = CAJA
def w(n, s): open(n, "w", newline="\n", encoding="utf-8").write(s + "\n")
def plano(parte=1.0, e=2.0): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{X} {Y} {W} {H}" width="{W*e:.0f}" height="{H*e:.0f}">{dibujo(parte, suyo=True)}</svg>'
def encajar(lado, ancho, alto):
    e = min(ancho / W, alto / H); return e, f'transform="translate({lado/2-(X+W/2)*e:.3f} {lado/2-(Y+H/2)*e:.3f}) scale({e:.5f})"'
if sys.argv[1] == "cuadros":
    n = int(sys.argv[3]); e = min(200 / 114, 1000 / W)
    for i in range(n):
        t = (i + 1) / n; w(f"{sys.argv[2]}/ep{i}.svg", plano(1 if i == n - 1 else t * t * (3 - 2 * t), e))
    sys.exit()
D = sys.argv[1]; os.makedirs(D, exist_ok=True); os.chdir(D)
w("ep.svg", plano())
# A 22 px no cabe un nombre: solo la inicial
todo = None
if not PROPIA and TEXTO != "E.P" and W > 420:
    from letra import componer
    todo = trazos.TRAZOS, trazos.LARGOS, CAJA
    trazos.TRAZOS, CAJA = componer(TEXTO[0]); trazos.LARGOS = [largo(d) for d in trazos.TRAZOS]; X, Y, W, H = CAJA
e, m = encajar(22, 20.4, 18)
for n, c in ("", "#363636"), ("-oscuro", "#dedede"):
    w(f"ep-symbolic{n}.svg", f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 22 22" width="22" height="22"><style id="current-color-scheme" type="text/css">.ColorScheme-Text{{color:{c}}}</style><g class="ColorScheme-Text" {m}>{dibujo(1, round(min(14, 1.264 / e), 2), c if PROPIA else "currentColor")}</g></svg>')
if todo: trazos.TRAZOS, trazos.LARGOS, CAJA = todo; X, Y, W, H = CAJA
# Icono: baldosa de cristal con el fondo desenfocado del arranque
fondo = open(os.path.join(A, "fondo.svg"), encoding="utf-8").read(); fondo = fondo[fondo.index("<defs>"):fondo.rindex("</svg>")]
e, m = encajar(256, 176, 128); g = 11 if e > .77 else round(min(8.6 / e, 16), 2)
q = "M70 8H186C228 8 248 28 248 70V186C248 228 228 248 186 248H70C28 248 8 228 8 186V70C8 28 28 8 70 8Z"
w("ep-cristal.svg", f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
<clipPath id="c"><path d="{q}"/></clipPath>
<linearGradient id="b" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset=".4" stop-color="#fff" stop-opacity=".15"/><stop offset=".65" stop-color="#fff" stop-opacity=".12"/><stop offset="1" stop-color="#fff" stop-opacity=".6"/></linearGradient>
<g clip-path="url(#c)"><g transform="translate(-77 0) scale(.2134)">{fondo}</g></g>
{dibujo(1, g, "#ffffff", m, True)}
<path d="{q}" fill="none" stroke="url(#b)" stroke-width="2.4"/>
</svg>''')
# Lo que pinta el menú de la barra
if PROPIA:
    open("Marca.png", "wb").write(base64.b64decode(png("#ffffff", 144)[0].split(",")[1]))
    w("Marca.qml", f'''// Lo escribe iconos/ep/generar.py
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
Item {{
    implicitWidth: {min(18 * W / H, 180):.1f}; implicitHeight: 18
    Image {{ id: dibujo; anchors.fill: parent; source: Qt.resolvedUrl("Marca.png"); fillMode: Image.PreserveAspectFit; mipmap: true; visible: false }}
    MultiEffect {{ anchors.fill: dibujo; source: dibujo; colorization: 1; colorizationColor: Kirigami.Theme.textColor }}
}}''')
else:
    e = min(.14, 180 / W, 22 / H)
    w("Marca.qml", f'''// Lo escribe iconos/ep/generar.py
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
Item {{   // Shape cambia su propio tamaño por el del trazo: el bueno lo da este
    implicitWidth: {W*e:.2f}; implicitHeight: {H*e:.2f}
    Shape {{
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        transform: [Translate {{ x: {-X}; y: {-Y} }}, Scale {{ xScale: {e:.4f}; yScale: {e:.4f} }}]
        ShapePath {{ strokeWidth: {1.68 / e * (e / .14) ** .6:.2f}; strokeColor: Kirigami.Theme.textColor; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg {{ path: "{"".join(trazos.TRAZOS)}" }} }}
    }}
}}''')
