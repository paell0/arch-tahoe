#!/usr/bin/env python3
"""Fondo «tinta»: un túnel de palabras escritas a mano, una figura que cae y tentáculos. tinta.py fuente.ttf salida.png [ancho]"""
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
random.seed(11); FUENTE, SALIDA = sys.argv[1:3]
W, H = 3840, 2400
CX, CY = W * .5, H * .56
FRASES = ("el código que escribes de noche no duerme", "cada palabra es un peldaño y no hay escalera", "cae despacio y mira las paredes", "todo lo que olvidas se queda escrito aquí",
  "si err distinto de nil vuelve a empezar", "no hay fondo solo más letras", "respira y sigue bajando", "alguien dejó la luz encendida arriba", "un hilo espera a otro hilo", "lee entre líneas",
  "la salida estaba en la primera frase", "nadie firma las paredes", "silencio", "vuelve", "otra vez", "despierta", "el eco también sabe leer", "guarda los cambios antes de caer",
  "mañana borrarán la mitad", "escribo para no perder el camino", "la tinta pesa más que el cuerpo")
def texto():
    while True:
        f = random.choice(FRASES); yield from (f.upper() if random.random() < .22 else f); yield " "
masc = Image.new("L", (W, H), 0); fuentes = {}
def fuente(t):
    t = max(6, int(t)); 
    if t not in fuentes: fuentes[t] = ImageFont.truetype(FUENTE, t)
    return fuentes[t]
gen = texto(); r = 330.0; lim = math.hypot(max(CX, W - CX), max(CY, H - CY)) * 1.08
while r < lim:
    t = r * .068; fu = fuente(t); ola = random.random() * 6
    for arriba in (True, False):            # cada mitad se lee del derecho
        a, fin, sg = (math.pi, 2 * math.pi, 1) if arriba else (math.pi, 0, -1)
        while (a - fin) * sg < 0:
            c = next(gen); an = fu.getlength(c) * 1.02 + t * .03
            am = a + sg * an / 2 / r; rr = r * (1 + .008 * math.sin(am * 5 + ola)); x, y = CX + rr * math.cos(am), CY + rr * math.sin(am)
            if c != " " and -t < x < W + t and -t < y < H + t:
                k = int(t * 1.9); g = Image.new("L", (k, k), 0); d = ImageDraw.Draw(g)
                d.text((k / 2, k / 2), c, font=fu, fill=255, anchor="mm", stroke_width=int(t * .02 + random.random() * .8))
                g = g.rotate(-math.degrees(am) - 90 * sg + random.uniform(-6, 6), Image.BICUBIC)
                p = (int(x - k / 2), int(y - k / 2)); caja = (p[0], p[1], p[0] + k, p[1] + k)
                masc.paste(ImageChops.lighter(masc.crop(caja), g), p)
            a += sg * an / r
    r *= 1.064
M = np.asarray(masc, np.float32) / 255
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); dx, dy = xx - CX, yy - CY; R = np.hypot(dx, dy); sen = dy / np.maximum(R, 1)
suave = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
luz = suave(-.15, .95, sen) * suave(420, 1250, R)              # la luz entra por abajo
papel = .02 + .84 * luz
tinta = np.where(luz > .22, .02, .20 + .34 * suave(400, 1900, R) - luz * .5)
mez = suave(.16, .3, luz); tinta = (1 - mez) * (.16 + .36 * suave(380, 1900, R)) + mez * .03
im = papel * (1 - M) + tinta * M
im *= suave(290, 640, R) ** .8                                   # la boca negra
rng = np.random.default_rng(3); im += rng.normal(0, .008, im.shape)
base = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8))

def curva(p, n=160):  # Catmull-Rom
    p = [np.array(q, float) for q in p]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; s = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            a, b, c, d = p[i-1:i+3]; s.append(.5 * ((2*b) + (c-a)*t + (2*a-5*b+4*c-d)*t*t + (3*b-a-3*c+d)*t**3))
    return np.array(s)
def tentaculo(im, pts, ancho, punta=6, lado=1):
    c = curva(pts); n = len(c); d = np.gradient(c, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; nor = np.stack([-d[:, 1], d[:, 0]], 1)
    s = np.linspace(0, 1, n); w = punta + (ancho - punta) * (1 - s) ** .85
    A, B = c + nor * w[:, None], c - nor * w[:, None]; pol = [tuple(q) for q in A] + [tuple(q) for q in B[::-1]]
    sombra = Image.new("L", im.size, 0); ImageDraw.Draw(sombra).polygon([(x + 26, y + 34) for x, y in pol], fill=170)
    im.paste(0, (0, 0), sombra.filter(ImageFilter.GaussianBlur(26)))
    m = Image.new("L", im.size, 0); ImageDraw.Draw(m).polygon(pol, fill=255)
    piel = Image.new("L", im.size, 205); q = ImageDraw.Draw(piel)
    for i in range(0, n - 1):   # volumen: más oscuro en un borde
        for k in range(9):
            u = -1 + 2 * (k + .5) / 9; v = u * lado; g = int(222 - 78 * max(0, v) ** 1.4 - 26 * max(0, -v) ** 4)
            a = c[i] + nor[i] * w[i] * (u - .13); b = c[i] + nor[i] * w[i] * (u + .13); e = c[i+1] + nor[i+1] * w[i+1] * (u + .13); f = c[i+1] + nor[i+1] * w[i+1] * (u - .13)
            q.polygon([tuple(a), tuple(b), tuple(e), tuple(f)], fill=g)
    piel = piel.filter(ImageFilter.GaussianBlur(5)); q = ImageDraw.Draw(piel)
    for _ in range(int(n * ancho / 95)):   # rayado a plumilla, a lo largo
        i = random.randrange(0, n - 4); u = lado * (1 - abs(random.gauss(0, .55))) if random.random() < .8 else random.uniform(-1, 1)
        if abs(u) > .97: continue
        L = int(random.uniform(.04, .13) * n / len(pts) * 3); idx = range(i, min(n, i + L), 2); u2 = u + random.uniform(-.05, .05)
        pp = [tuple(c[j] + nor[j] * w[j] * (u + (u2 - u) * (j - i) / max(1, L))) for j in idx]
        if len(pp) > 1: q.line(pp, fill=random.randrange(12, 60), width=random.choice((2, 3, 3, 4)), joint="curve")
    im.paste(piel, (0, 0), m); ImageDraw.Draw(im).line(pol + [pol[0]], fill=6, width=9, joint="curve")
T = [
  ([(-160, 330), (190, 420), (430, 640), (470, 900), (320, 1050), (150, 1000), (140, 830), (270, 790)], 165, 1),
  ([(-160, 1500), (150, 1420), (330, 1500), (400, 1660), (350, 1740)], 105, -1),
  ([(330, 2620), (400, 2240), (700, 2060), (850, 1800), (740, 1610), (560, 1620), (510, 1760), (600, 1850)], 175, 1),
  ([(-120, 2560), (260, 2380), (760, 2330), (1180, 2420), (1450, 2310), (1470, 2160), (1350, 2080), (1240, 2150)], 145, -1),
  ([(4010, 120), (3640, 260), (3430, 520), (3420, 760), (3550, 870), (3680, 780), (3640, 650), (3540, 650)], 160, -1),
  ([(4010, 1120), (3690, 1130), (3500, 1290), (3480, 1470), (3570, 1520)], 110, 1),
  ([(3560, 2640), (3520, 2300), (3230, 2130), (3060, 1920), (3110, 1740), (3280, 1700), (3370, 1820), (3290, 1930)], 172, -1),
]
for p, a, l in T: tentaculo(base, p, a, 7, l)

# la figura que cae, en blanco con cuatro sombras a tinta
fig = Image.new("L", (W, H), 0); osc = Image.new("L", (W, H), 0); f, o = ImageDraw.Draw(fig), ImageDraw.Draw(osc); E = 2.15; g0 = math.radians(28)
def P(x, y): return (CX + E * (x * math.cos(g0) - y * math.sin(g0)), CY + E * (x * math.sin(g0) + y * math.cos(g0)))
def miembro(pts, an, d=f, col=255):
    c = curva(pts, 24); k = np.linspace(0, len(an) - 1, len(c)); w = np.interp(k, range(len(an)), an)
    for (x, y), z in zip(c, w): X, Y = P(x, y); d.ellipse([X - z * E, Y - z * E, X + z * E, Y + z * E], fill=col)
miembro([(-14, -36), (-40, -56), (-58, -84), (-66, -108)], [8, 6.5, 5, 3.6]); miembro([(-66, -108), (-71, -118), (-68, -125)], [4, 4.2, 2])
miembro([(16, -34), (44, -42), (70, -30), (92, -36)], [8, 6.5, 5, 3.6]); miembro([(92, -36), (101, -39), (108, -36)], [4, 4.2, 2])
miembro([(-9, 22), (-24, 52), (-20, 84), (-34, 116)], [12, 10, 7.5, 4.6]); miembro([(-34, 116), (-41, 124), (-52, 125)], [5, 5, 3])
miembro([(9, 22), (26, 48), (44, 70), (40, 104)], [12, 10, 7.5, 4.6]); miembro([(40, 104), (42, 113), (52, 118)], [5, 5, 3])
miembro([(0, -40), (0, -14), (0, 22)], [18, 15.5, 16]); miembro([(0, -50), (3, -58)], [6, 6]); miembro([(4, -70), (6, -75)], [11, 10.5])
miembro([(10, -34), (11, -10), (12, 20), (30, 46)], [5, 4, 5, 3], o); miembro([(-2, 28), (-15, 54), (-14, 84)], [4, 3, 2], o); miembro([(12, -66), (12, -76)], [4, 4], o); miembro([(24, -35), (46, -37)], [3, 2], o)
for x in (-10, -4, 3): miembro([(x, -30), (x + 3, -12), (x - 1, 8)], [.8, 1, .6], o)
miembro([(-15, 18), (0, 21), (15, 18)], [1.4, 1.4, 1.4], o)
halo = fig.filter(ImageFilter.MaxFilter(9)); base.paste(0, (0, 0), halo); base.paste(238, (0, 0), fig); base.paste(28, (0, 0), ImageChops.darker(osc, fig))
# los lados, más oscuros: ahí van los iconos del escritorio y sus nombres en blanco
x = np.arange(W); lado = np.clip(np.minimum(x, W - 1 - x) / 700, 0, 1); lado = .36 + .64 * lado * lado * (3 - 2 * lado)
base = Image.fromarray((np.asarray(base, float) * lado).astype("uint8"))
base.convert("RGB").save(SALIDA)
