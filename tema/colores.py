# Esquemas de color claro y oscuro
import os
az='10,132,255'
def s(k,bg,alt,fg,g,d): return f'''[Colors:{k}]
BackgroundAlternate={alt}
BackgroundNormal={bg}
DecorationFocus={az}
DecorationHover={az}
ForegroundActive={az}
ForegroundInactive={g}
ForegroundLink={'74,163,255' if d else '0,104,218'}
ForegroundNegative={'255,105,97' if d else '215,0,21'}
ForegroundNeutral={'255,179,64' if d else '201,86,0'}
ForegroundNormal={fg}
ForegroundPositive={'48,209,88' if d else '36,138,61'}
ForegroundVisited={'191,140,220' if d else '137,68,171'}

'''
def esquema(id,nombre,d,n,g,ven,ven2,vis,vis2,bot,bot2,inf,inf2,ina):
    t=f'[General]\nColorScheme={id}\nName={nombre}\n\n[KDE]\ncontrast=2\n\n'
    for k,a,b,f in (('Window',ven,ven2,n),('View',vis,vis2,n),('Button',bot,bot2,n),('Header',ven,ven,n),('Header][Inactive',ven,ven,g),('Selection',az,'0,110,230','255,255,255'),('Tooltip',inf,inf2,n),('Complementary','40,40,43','50,50,54','255,255,255')):
        t+=s(k,a,b,f,g,d)
    t+=f'[WM]\nactiveBackground={ven}\nactiveBlend={ven}\nactiveForeground={n}\ninactiveBackground={ven}\ninactiveBlend={ven}\ninactiveForeground={ina}\n'
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)),id+'.colors'),'w').write(t)
esquema('TahoeClaro','Tahoe claro',0,'29,29,31','110,110,115','246,246,248','238,238,241','255,255,255','246,246,248','255,255,255','232,232,236','250,250,252','240,240,243','142,142,147')
esquema('TahoeOscuro','Tahoe oscuro',1,'242,242,244','160,160,166','32,32,34','40,40,42','24,24,26','30,30,32','58,58,61','70,70,74','44,44,47','52,52,55','130,130,136')
