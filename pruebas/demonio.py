#!/usr/bin/env python3
"""Hace de plasmalogin para probar tahoe-acceso: escribe lo que recibe y contesta mal, y luego bien."""
import socket, struct, sys, os
r = sys.argv[1]
if os.path.exists(r): os.remove(r)
s = socket.socket(socket.AF_UNIX); s.bind(r); s.listen(1); c, _ = s.accept()
b = b''
def lee(n):
    global b
    while len(b) < n:
        x = c.recv(4096)
        if not x: raise SystemExit('cerrado')
        b += x
    a, b = b[:n], b[n:]; return a
u32 = lambda: struct.unpack('>I', lee(4))[0]
txt = lambda: lee(u32()).decode('utf-16-be')
veces = 0
while True:
    m = u32()
    if m == 0: print('Connect', flush=True)
    elif m == 1:
        u, p, t, f = txt(), txt(), u32(), txt(); veces += 1
        print('Login', dict(usuario=u, clave_de_prueba=p, tipo=t, sesion=f), flush=True)
        if veces == 1: c.sendall(struct.pack('>II', 2, 8) + 'hola'.encode('utf-16-be')); c.sendall(struct.pack('>I', 1))
        else: c.sendall(struct.pack('>I', 0)); break
