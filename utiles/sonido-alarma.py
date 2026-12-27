#!/usr/bin/env python3
"""Crea el sonido de la alarma: un arpegio suave, con timbre de marimba, que se repite cada 3,2 segundos."""
import math, struct, sys, wave
R, D = 48000, 3.2
notas = [(0.00, 659.26, .8), (0.16, 830.61, .8), (0.32, 987.77, .85), (0.48, 1318.5, 1), (0.96, 987.77, .7), (1.12, 1318.5, .9)]
m = [0.0] * int(R * D)
for t0, f, v in notas:
    for arm, a, caida in ((1, 1, 3.2), (3.93, .28, 9), (9.2, .07, 20)): # los parciales de una tabla de madera
        p, w = int(t0 * R), 2 * math.pi * f * arm / R
        for i in range(len(m) - p):
            m[p + i] += v * a * math.sin(w * i) * math.exp(-caida * i / R) * min(1, i / 120)
c = max(map(abs, m)) / .85
s = [x / c * min(1, (len(m) - i) / 2400) for i, x in enumerate(m)] # el final a cero, para que no chasquee al repetir
with wave.open(sys.argv[1], "wb") as o:
    o.setnchannels(1); o.setsampwidth(2); o.setframerate(R)
    o.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in s))
