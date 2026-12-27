"""casetones.py salida.png [ancho alto]: pinta casetones.frag en Chrome o Chromium, a trozos y con cuatro muestras por píxel"""
import base64, io, os, sys, time
from PIL import Image
from playwright.sync_api import sync_playwright
an, al = (int(x) for x in sys.argv[2:4]) if len(sys.argv) > 3 else (1920, 1200); E = 2; T = 480
M = 160   # margen para que las sombras crucen de un trozo a otro
JS = """([fs,W,H,T,M])=>{const c=document.createElement('canvas');c.width=c.height=T;const g=c.getContext('webgl2',{preserveDrawingBuffer:true});g.getExtension('EXT_color_buffer_float');g.getExtension('OES_texture_float_linear');
const s=(t,x)=>{const o=g.createShader(t);g.shaderSource(o,x);g.compileShader(o);if(!g.getShaderParameter(o,g.COMPILE_STATUS))throw new Error(g.getShaderInfoLog(o));return o};
const pr=f=>{const p=g.createProgram();g.attachShader(p,s(g.VERTEX_SHADER,'#version 300 es\\nvoid main(){vec2 v=vec2(gl_VertexID%2*4-1,gl_VertexID/2*4-1);gl_Position=vec4(v,0,1);}'));g.attachShader(p,s(g.FRAGMENT_SHADER,f));g.linkProgram(p);if(!g.getProgramParameter(p,g.LINK_STATUS))throw new Error('enlace '+g.getProgramInfoLog(p)+g.getError());return p};
const p1=pr(fs),p2=pr(fs.replace('#version 300 es','#version 300 es\\n#define LUZ')),B=T+2*M,t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);g.texStorage2D(g.TEXTURE_2D,1,g.R32F,B,B);for(const k of [g.TEXTURE_MIN_FILTER,g.TEXTURE_MAG_FILTER])g.texParameteri(g.TEXTURE_2D,k,g.LINEAR);for(const k of [g.TEXTURE_WRAP_S,g.TEXTURE_WRAP_T])g.texParameteri(g.TEXTURE_2D,k,g.CLAMP_TO_EDGE);
const f=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,f);g.framebufferTexture2D(g.FRAMEBUFFER,g.COLOR_ATTACHMENT0,g.TEXTURE_2D,t,0);if(g.checkFramebufferStatus(g.FRAMEBUFFER)!==g.FRAMEBUFFER_COMPLETE)throw new Error('sin texturas de coma flotante');
const u=(p,n,...v)=>g.uniform2f(g.getUniformLocation(p,n),...v);
window.trozo=(x,y)=>{g.bindFramebuffer(g.FRAMEBUFFER,f);g.useProgram(p1);u(p1,'tam',W,H);u(p1,'origen',x-M,y-M);g.viewport(0,0,B,B);g.drawArrays(g.TRIANGLES,0,3);g.bindFramebuffer(g.FRAMEBUFFER,null);g.useProgram(p2);u(p2,'tam',W,H);u(p2,'origen',x,y);u(p2,'margen',M,M);g.viewport(0,0,T,T);g.drawArrays(g.TRIANGLES,0,3);if(g.isContextLost())throw new Error('contexto perdido');return c.toDataURL('image/png').split(',')[1]};const d=g.getExtension('WEBGL_debug_renderer_info');return d&&g.getParameter(d.UNMASKED_RENDERER_WEBGL)}"""
with sync_playwright() as p:
    b = p.chromium.launch(channel="chrome", args=["--use-angle=d3d11" if os.name == "nt" else "--use-angle=gl", "--ignore-gpu-blocklist", "--enable-gpu"]); g = b.new_page(); t = time.time()
    print(g.evaluate(JS, [open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "casetones.frag"), encoding="utf-8").read(), an * E, al * E, T, M]))
    im = Image.new("RGB", (an * E, al * E))
    for y in range(0, al * E, T):
        for x in range(0, an * E, T): im.paste(Image.open(io.BytesIO(base64.b64decode(g.evaluate("([x,y])=>trozo(x,y)", [x, y])))).convert("RGB"), (x, al * E - y - T))
    b.close()
im.resize((an, al), Image.LANCZOS).save(sys.argv[1]); print(f"{time.time()-t:.1f} s")
