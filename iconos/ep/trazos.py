"""Monograma manuscrito, de trazo continuo como el «hello» del Mac. Solo la geometría: el E.P está dibujado a mano; otro texto sale de letra.py."""
import math, os, re
INCLINA = math.tan(math.radians(13)); GROSOR = 8.8
# derecho y con altura 100; luego se inclina
CRUDO = [
  "M63 24C63 8 50 0 36 2C19 4 9 17 13 32C17 47 33 56 47 55C60 54 61 38 48 37C35 36 4 50 4 75C4 92 18 101 34 100C50 99 63 89 71 76",
  "M88 97L88.2 97",
  "M150 14C149 40 148 62 145 80C143 95 133 102 121 99C109 96 106 85 114 77",
  "M121 44C108 24 128 1 160 1C186 1 198 14 196 30C194 49 172 60 152 54",
]
def puntos(d):
    n = [float(x) for x in re.findall(r"-?\d+\.?\d*", d)]
    return [(x + (100 - y) * INCLINA, y) for x, y in zip(n[::2], n[1::2])]
TRAZOS = []
for d in CRUDO:
    p = puntos(d)
    TRAZOS.append("M%.2f %.2f" % p[0] + ("L%.2f %.2f" % p[1] if "L" in d else "C" + " ".join("%.2f %.2f" % q for q in p[1:])))
CAJA = (2, -6, 226, 114)   # x, y, ancho, alto con el grosor incluido
# Lo que ha elegido cada uno con marca.sh
def carpeta():
    if os.environ.get("MARCA"): return os.environ["MARCA"]
    u = os.environ.get("SUDO_USER"); return os.path.join(os.path.expanduser("~" + u if u else "~"), ".local/share/tahoe/marca")
def _lee(n):
    try: return open(os.path.join(carpeta(), n), encoding="utf-8").read().strip()
    except OSError: return ""
TEXTO = _lee("texto") or "E.P"
if TEXTO != "E.P":
    from letra import componer
    TRAZOS, CAJA = componer(TEXTO)
def largo(d):
    n = [float(x) for x in re.findall(r"-?\d+\.?\d*", d)]; p = list(zip(n[::2], n[1::2]))
    if len(p) == 2: return math.dist(*p)
    t = 0
    for i in range(0, len(p) - 1, 3):
        a, b, c, e = p[i:i+4]; v = a
        for k in range(1, 101):
            u = k / 100; w = 1 - u
            q = tuple(w**3*a[j] + 3*w*w*u*b[j] + 3*w*u*u*c[j] + u**3*e[j] for j in (0, 1)); t += math.dist(v, q); v = q
    return t
LARGOS = [largo(d) for d in TRAZOS]
def grupo(parte=1.0, grosor=GROSOR, color="#fff", extra=""):
    """Los trazos escritos hasta «parte» (0-1)"""
    pesos = [max(l, 26) for l in LARGOS]; queda = parte * sum(pesos); s = ""
    for d, l, p in zip(TRAZOS, LARGOS, pesos):
        if queda <= 0: break
        f = min(1, queda / p); queda -= p
        g = f' stroke-dasharray="{l*f:.2f} 9999"' if f < 1 else ""
        s += f'<path d="{d}"{g}/>'
    return f'<g fill="none" stroke="{color}" stroke-width="{grosor}" stroke-linecap="round" stroke-linejoin="round" {extra}>{s}</g>'
