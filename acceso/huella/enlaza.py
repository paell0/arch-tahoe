#!/usr/bin/env python3
"""Enlaza la huella registrada en Windows con el usuario de Arch. Uso: enlaza.py usuario fichero-de-prueba
Crea la ficha de fprintd con el SID de la cuenta de Windows; la huella sigue solo en el lector."""
import os, sys, time
from gi.repository import GLib
u, f = sys.argv[1:3]; d = open(f, 'rb').read(); hueco, info = d[0], d[1:]
assert info[0] == 0x40 and info[2] == 1 and info[9] == 5, 'no parece una huella de Windows'
sid = info[2:2 + 8 + 4 * info[3]]
T = GLib.VariantType
b = GLib.VariantBuilder.new(T('(issbymsmsia{sv}v)'))
V = GLib.Variant
dato = V('(yay)', (hueco, list(sid)))
for v in (V('i', 1), V('s', 'elanmoc2'), V('s', '0'), V('b', True), V('y', 7), V('ms', u), V('ms', None),
          V('i', int(time.time() // 86400) + 719163), V('a{sv}', {}), V('v', V('v', dato))): b.add_value(v)
o = f'/var/lib/fprint/{u}/elanmoc2/0/7'
datos = b'FP3' + b.end().get_data_as_bytes().get_data()
if len(sys.argv) > 3: o = sys.argv[3]
elif os.path.exists(o): os.replace(o, '/root/huella-arch-anterior')
with open(os.open(o, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'wb') as g: g.write(datos)
print('enlazada en', o)
