#!/usr/bin/env python3
"""fprintd de mentira para probar tahoe-huella (TAHOE_HUELLA_BUS=sesion). Uso: falso.py [resultado:segundos ...]"""
import os, sys
from gi.repository import Gio, GLib
X='''<node><interface name="net.reactivated.Fprint.Manager"><method name="GetDefaultDevice"><arg type="o" direction="out"/></method></interface>
<interface name="net.reactivated.Fprint.Device"><method name="ListEnrolledFingers"><arg type="s" direction="in"/><arg type="as" direction="out"/></method>
<method name="Claim"><arg type="s" direction="in"/></method><method name="Release"/><method name="EnrollStart"><arg type="s" direction="in"/></method><method name="EnrollStop"/><method name="DeleteEnrolledFinger"><arg type="s" direction="in"/></method>
<method name="VerifyStart"><arg type="s" direction="in"/></method><method name="VerifyStop"/>
<signal name="EnrollStatus"><arg type="s"/><arg type="b"/></signal><signal name="VerifyStatus"><arg type="s"/><arg type="b"/></signal>
<property name="num-enroll-stages" type="i" access="read"/></interface></node>'''
G=[a.split(':') for a in sys.argv[1:]]; puestos=os.environ.get("DEDOS","").split(); dedo=''; ver=0; vivo=0; mio=False
R='/net/reactivated/Fprint/Device/0'; I='net.reactivated.Fprint.Device'
n=Gio.DBusNodeInfo.new_for_xml(X); c=Gio.bus_get_sync(Gio.BusType.SESSION)
def manda(s,r,f): c.emit_signal(None,R,I,s,GLib.Variant('(sb)',(r,f)))
def paso(turno,lista):
    if turno!=vivo or not lista: return False
    r,_=lista[0]; fin=r in('enroll-completed','enroll-duplicate','enroll-unknown-error')
    if r=='enroll-completed': puestos.append(dedo)
    if r=="enroll-duplicate": G[:]=G[1:] # solo la primera vez
    manda('EnrollStatus',r,fin)
    if len(lista)>1: GLib.timeout_add(int(float(lista[1][1])*1000),paso,turno,lista[1:])
    return False
def prueba(turno):
    global ver
    if turno==vivo: ver+=1; manda('VerifyStatus','verify-no-match' if ver==1 else 'verify-match',True)
    return False
def llama(con,quien,ruta,i,m,a,inv):
    global dedo,vivo,mio
    print(m,a.unpack(),flush=True); r=None
    if m=='GetDefaultDevice': r=GLib.Variant('(o)',(R,))
    elif m=='ListEnrolledFingers': r=GLib.Variant('(as)',(puestos,))
    elif m=='Claim':
        if mio: inv.return_dbus_error('net.reactivated.Fprint.Error.AlreadyInUse','ocupado'); return
        mio=True
    elif m=="DeleteEnrolledFinger": puestos.remove(a.unpack()[0])
    elif m=='Release': mio=False
    elif m=='EnrollStart': dedo=a.unpack()[0]; vivo+=1; GLib.timeout_add(int(float(G[0][1])*1000),paso,vivo,G)
    elif m=='VerifyStart': vivo+=1; GLib.timeout_add(1500,prueba,vivo)
    elif m.endswith('Stop'): vivo+=1
    inv.return_value(r)
prop=lambda *a: GLib.Variant('i',9)
c.register_object('/net/reactivated/Fprint/Manager',n.interfaces[0],llama,None,None); c.register_object(R,n.interfaces[1],llama,prop,None)
Gio.bus_own_name_on_connection(c,'net.reactivated.Fprint',0,None,None); GLib.MainLoop().run()
