"""Cualquier texto con el trazo del monograma: alfabeto Hershey «script», de una sola línea, suavizado con curvas.
La web hace lo mismo en su marca.js: si cambia algo aquí, cambia allí."""
import math, os, unicodedata
ESC = 100 / 21; BASE = 9            # las mayúsculas van de -12 a 9: altura 100, como el E.P
def _lee():
    r = {}
    for i, l in enumerate(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "letra.jhf"), encoding="ascii").read().split("\n")):
        if len(l) < 10: continue
        v = [ord(c) - 82 for c in l[8:]]; t = [[]]
        for x, y in zip(v[2::2], v[3::2]):
            if (x, y) == (-50, 0): t.append([])
            else: t[-1].append((x, y))
        r[chr(32 + i)] = (v[0], v[1], [_punto(p) for p in t if p])
    r["."] = (-1.5, 4.5, [[(0, 8.4)]])   # más junto, como en el E.P
    return r
def _punto(p):
    """Los puntos vienen como rombos pequeños: aquí son un toque de pluma"""
    X = [x for x, _ in p]; Y = [y for _, y in p]
    return [((min(X) + max(X)) / 2, (min(Y) + max(Y)) / 2)] if len(p) > 2 and max(X) - min(X) <= 2 and max(Y) - min(Y) <= 2 else p
LETRAS = _lee()
# Tildes: trazos alrededor de (0, 0), el punto más bajo de la marca
MARCAS = {
    "\u0301": [[(-1, 0), (3, -4)]], "\u0300": [[(1, 0), (-2, -4)]], "\u0308": [[(-2.5, -1.5)], [(2.5, -1.5)]],
    "\u0302": [[(-3, 0), (1, -4), (3, 0)]], "\u0303": [[(-4, -1), (-2, -3), (1, -1.5), (4, -3.5)]],
}
def _glifo(c):
    if c in LETRAS: return LETRAS[c]
    if c == "·": return (-4, 4, [[(0, -2)]])
    if c in "¡¿":     # las de cierre, giradas
        a, b, t = LETRAS["!" if c == "¡" else "?"]; return (-b, -a, [[(-x, -3 - y) for x, y in p] for p in t])
    d = unicodedata.normalize("NFD", c)
    if len(d) != 2 or d[0] not in LETRAS or d[1] not in MARCAS and d[1] != "\u0327": return None
    a, b, t = LETRAS[d[0]]
    if d[1] == "\u0327": x = (a + b) / 2 - 1; return (a, b, t + [[(x, 9), (x + 1, 11), (x, 13), (x - 2, 13)]])
    if d[0] in "ij": t = [p for p in t if max(y for _, y in p) > -4]   # sin el punto
    y = min(y for p in t for _, y in p); xs = [x for p in t for x, v in p if v <= y + 3]; x = (min(xs) + max(xs)) / 2 + 1
    return (a, b, t + [[(x + u, y - 3 + v) for u, v in p] for p in MARCAS[d[1]]])
def _curva(p):
    """Los puntos, en curvas que pasan por todos; los picos se respetan"""
    n = len(p); s = "M%.2f %.2f" % p[0]
    if n == 2: return s + "L%.2f %.2f" % p[1]
    def tan(i):
        if i == 0 or i == n - 1: return None
        a, b, c = p[i-1], p[i], p[i+1]; u = (b[0]-a[0], b[1]-a[1]); v = (c[0]-b[0], c[1]-b[1]); lu = math.hypot(*u); lv = math.hypot(*v)
        if u[0]*v[0] + u[1]*v[1] < .1 * lu * lv: return None
        t = (u[0]/lu + v[0]/lv, u[1]/lu + v[1]/lv); m = math.hypot(*t); return (t[0]/m, t[1]/m)
    T = [tan(i) for i in range(n)]; q = []
    for i in range(n - 1):
        a, b = p[i], p[i+1]; l = math.dist(a, b) * .36; r = ((b[0]-a[0])/3, (b[1]-a[1])/3); A, B = T[i], T[i+1]
        c = (a[0]+A[0]*l, a[1]+A[1]*l) if A else (a[0]+r[0], a[1]+r[1]); d = (b[0]-B[0]*l, b[1]-B[1]*l) if B else (b[0]-r[0], b[1]-r[1])
        q += [c, d, b]
    return s + "C" + " ".join("%.2f %.2f" % z for z in q)
def componer(texto):
    """(trazos, caja) del texto; ValueError si hay una letra que no existe"""
    x = 0; t = []
    for c in unicodedata.normalize("NFC", texto):
        g = _glifo(c)
        if g is None: raise ValueError(f"No tengo la letra «{c}». Usa letras latinas, números o signos, o un archivo SVG.")
        for p in g[2]:
            p = [((x + u - g[0]) * ESC, (v - BASE) * ESC + 100) for u, v in p]
            t.append(p if len(p) > 1 else [p[0], (p[0][0] + .2, p[0][1])])
        x += g[1] - g[0]
    if not t: raise ValueError("El texto está vacío")
    X = [a for p in t for a, _ in p]; Y = [b for p in t for _, b in p]; m = 8
    x0 = min(X) - m; y0 = min(min(Y), 0) - m; return [_curva(p) for p in t], (round(x0, 2), round(y0, 2), round(max(X) + m - x0, 2), round(max(max(Y), 100) + m - y0, 2))
