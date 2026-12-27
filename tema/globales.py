"""Temas globales «Tahoe claro» y «Tahoe oscuro»: son los que cambia Ajustes > Ajustes rápidos. globales.py destino fondo.png"""
import json, os, sys
from PIL import Image, ImageDraw
D, FONDO = sys.argv[1:3]
for id, nom, esq, ico, ven, lat, lin in (("claro", "Tahoe claro", "TahoeClaro", "MacTahoe-light", "#ffffff", "#f1f1f4", "#c9c9ce"), ("oscuro", "Tahoe oscuro", "TahoeOscuro", "MacTahoe-dark", "#18181a", "#2a2a2d", "#5a5a5e")):
    b = os.path.join(D, "org.tahoe." + id); os.makedirs(b + "/contents/previews", exist_ok=True)
    json.dump({"KPackageStructure": "Plasma/LookAndFeel", "KPlugin": {"Id": "org.tahoe." + id, "Name": nom, "Description": "Cristal líquido", "Version": "1.0"}, "X-Plasma-APIVersion": "2"}, open(b + "/metadata.json", "w", encoding="utf8"), ensure_ascii=False)
    open(b + "/contents/defaults", "w").write(f"""[kdeglobals][KDE]
widgetStyle=Tahoe

[kdeglobals][General]
ColorScheme={esq}

[kdeglobals][Icons]
Theme={ico}

[plasmarc][Theme]
name=Tahoe

[kcminputrc][Mouse]
cursorTheme=MacTahoe-cursors

[kwinrc][org.kde.kdecoration2]
library=org.tahoe.decoration
theme=

[ksplashrc][KSplash]
Theme=org.tahoe.entrada
""")
    im = Image.open(FONDO).convert("RGB").resize((1200, 750)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((260, 130, 940, 560), 34, fill=ven); d.rounded_rectangle((272, 142, 470, 548), 26, fill=lat)
    for i, c in enumerate(("#ff5f57", "#febc2e", "#28c840")): d.ellipse((292 + i * 34, 162, 314 + i * 34, 184), fill=c)
    for i in range(6): d.rounded_rectangle((296, 220 + i * 44, 430, 236 + i * 44), 8, fill=lin)
    for i in range(8): x, y = 520 + i % 4 * 102, 200 + i // 4 * 160; d.rounded_rectangle((x, y, x + 72, y + 58), 10, fill="#4aa8ee")
    d.rounded_rectangle((330, 640, 870, 730), 28, fill=lat)
    for i in range(7): d.rounded_rectangle((350 + i * 73, 654, 412 + i * 73, 716), 16, fill=("#0a84ff", "#e9e9ec", "#5e5ce6", "#30b158", "#101012", "#ff9f0a", "#8e8e94")[i])
    im.resize((600, 375), Image.LANCZOS).save(b + "/contents/previews/preview.png"); im.save(b + "/contents/previews/fullscreenpreview.jpg", quality=88)
