# Genera el tema de Plasma: marcos de nueve trozos con esquinas amplias y cristal claro.
import os, sys
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'Tahoe')
def marco(ruta, r, m, relleno, alfa, borde=None, ab=0, mascara=True):
    o, c = [], 20
    def pieza(pref, col, a, linea):
        f = (f'class="ColorScheme-{col}" fill="currentColor"' if col[0] != '#' else f'fill="{col}"') + f' fill-opacity="{a}"'
        # El borde va relleno, no trazado: el trazo agranda la caja de cada trozo y deja costuras
        g = lambda i, d, l='': o.append(f'<g id="{pref}{i}"><path d="{d}" {f}/>' + (f'<path d="{l}" class="ColorScheme-{borde}" fill="currentColor" fill-opacity="{ab}"/>' if linea and l else '') + '</g>')
        x, y = r + c, r + c; W, H = 2*r + c, 2*r + c; q = r - 1
        g('topleft', f'M0 {r}A{r} {r} 0 0 1 {r} 0V{r}Z', f'M0 {r}A{r} {r} 0 0 1 {r} 0V1A{q} {q} 0 0 0 1 {r}Z')
        g('top', f'M{r} 0H{x}V{r}H{r}Z', f'M{r} 0H{x}V1H{r}Z')
        g('topright', f'M{x} 0A{r} {r} 0 0 1 {W} {r}H{x}Z', f'M{x} 0A{r} {r} 0 0 1 {W} {r}H{W-1}A{q} {q} 0 0 0 {x} 1Z')
        g('left', f'M0 {r}H{r}V{y}H0Z', f'M0 {r}H1V{y}H0Z')
        g('center', f'M{r} {r}H{x}V{y}H{r}Z')
        g('right', f'M{x} {r}H{W}V{y}H{x}Z', f'M{W-1} {r}H{W}V{y}H{W-1}Z')
        g('bottomleft', f'M0 {y}H{r}V{H}A{r} {r} 0 0 1 0 {y}Z', f'M0 {y}H1A{q} {q} 0 0 0 {r} {H-1}V{H}A{r} {r} 0 0 1 0 {y}Z')
        g('bottom', f'M{r} {y}H{x}V{H}H{r}Z', f'M{r} {H-1}H{x}V{H}H{r}Z')
        g('bottomright', f'M{x} {y}H{W}A{r} {r} 0 0 1 {x} {H}Z', f'M{W} {y}A{r} {r} 0 0 1 {x} {H}V{H-1}A{q} {q} 0 0 0 {W-1} {y}Z')
    pieza('', relleno, alfa, bool(borde))
    if mascara: pieza('mask-', '#000', 1, False)
    B = 2*r + c + 30
    o.append(f'<rect id="hint-stretch-borders" x="{B}" y="20" width="1" height="1"/>')
    for n, w, h in (('top', 1, m), ('bottom', 1, m), ('left', m, 1), ('right', m, 1)):
        o.append(f'<rect id="hint-{n}-margin" x="{B}" y="0" width="{w}" height="{h}" fill="#f0f"/>')
    p = os.path.join(D, ruta); os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{B+40}" height="{B+40}"><style id="current-color-scheme" type="text/css">.ColorScheme-Background{{color:#f6f6f8}}.ColorScheme-Text{{color:#1d1d1f}}</style>' + ''.join(o) + '</svg>')
marco('dialogs/background.svg', 20, 10, 'Background', .80, 'Text', .13)
marco('widgets/tooltip.svg', 12, 8, 'Background', .92, 'Text', .12)
marco('widgets/panel-background.svg', 2, 1, '#ffffff', 0.0, mascara=False)
# Sin la rayita que Plasma pinta bajo el elemento abierto de la barra
open(os.path.join(D, 'widgets/tabbar.svg'), 'w').write('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>')
