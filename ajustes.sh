#!/bin/bash
# Aplica los ajustes de KDE para esta apariencia
k(){ kwriteconfig6 --file "$@"; }
for x in font menuFont toolBarFont; do k kdeglobals --group General --key $x "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
k kdeglobals --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
k kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
k kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
k kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
k plasmanotifyrc --group Notifications --key PopupPosition TopRight
k kwinrc --group Plugins --key magiclampEnabled true
k kwinrc --group Plugins --key squashEnabled false
k kwinrc --group Plugins --key blurEnabled true
k kwinrc --group Effect-blur --key BlurStrength 9
k kwinrc --group Effect-blur --key NoiseStrength 0
# Temas propios en el selector claro/oscuro de Ajustes. MODO=claro ./ajustes.sh para el claro
k kdeglobals --group KDE --key DefaultLightLookAndFeel org.tahoe.claro
k kdeglobals --group KDE --key DefaultDarkLookAndFeel org.tahoe.oscuro
plasma-apply-lookandfeel -a org.tahoe.${MODO:-oscuro}
# Konsole: negro neutro, sin barras (el menú va en la barra de arriba)
K="$(dirname "$(realpath "$0")")/konsole"
mkdir -p ~/.local/share/{konsole,color-schemes}
cp "$K"/Tahoe.profile "$K"/TahoeNegro.colorscheme ~/.local/share/konsole/; cp "$K"/TahoeNegro.colors ~/.local/share/color-schemes/
k konsolerc --group "Desktop Entry" --key DefaultProfile Tahoe.profile
k konsolerc --group KonsoleWindow --key RememberWindowSize false
k konsolerc --group UiSettings --key ColorScheme TahoeNegro
# QMainWindow::saveState con las dos barras de botones ocultas: Konsole no lee otra clave para esto
kwriteconfig6 --file ~/.local/state/konsolestaterc --group MainWindow --key State "AAAA/wAAAAD9AAAAAAAAAAAAAAAAAAAABAAAAAQAAAAIAAAACPwAAAABAAAAAgAAAAIAAAAWAG0AYQBpAG4AVABvAG8AbABCAGEAcgAAAAAA/////wAAAAAAAAAAAAAAHABzAGUAcwBzAGkAbwBuAFQAbwBvAGwAYgBhAHIAAAAAAP////8AAAAAAAAAAA=="
k kcminputrc --group Mouse --key cursorSize 24
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
panels().forEach(p => p.remove());
const p = new Panel; p.location = "top"; p.floating = false; p.lengthMode = "fill";
["org.tahoe.manzana","org.tahoe.app","org.kde.plasma.appmenu","org.kde.plasma.panelspacer","org.tahoe.consumo","org.tahoe.bateria","org.kde.plasma.systemtray","org.tahoe.control","org.tahoe.reloj"].forEach(w => p.addWidget(w));
p.height = 30;
desktops().forEach(d => { d.currentConfigGroup = ["General"]; d.writeConfig("arrangement", 1); d.writeConfig("alignment", 1); d.wallpaperPlugin = "org.kde.image"; d.currentConfigGroup = ["Wallpaper","org.kde.image","General"]; d.writeConfig("Image", "file://'$HOME'/.local/share/wallpapers/boveda.png"); });'
qdbus6 org.kde.KWin /KWin reconfigure
# Plasma crea las barras flotantes y a veces ignora el cambio hasta que existen en pantalla
for i in 1 2 3 4 5; do sleep 1
  r=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'panels().filter(p => p.screen >= 0 && p.screen < screenCount).forEach(p => { p.floating = false; p.height = 30 }); print(panels()[0].height + " " + panels()[0].floating)')
  [ "$(echo $r)" = "30 false" ] && [ $i -gt 1 ] && break
done
echo "barra: $r"
# En la barra solo queda el wifi; la batería es un módulo propio. Los avisos los pinta tahoe-shell, así que el módulo de KDE sobra.
for i in 1 2 3 4 5; do sleep 1
  r=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
const c = panels()[0].widgets("org.kde.plasma.systemtray")[0];
if (c) { c.currentConfigGroup = ["General"];
  const extra = String(c.readConfig("extraItems")).split(",").filter(x => x && x !== "org.kde.plasma.notifications" && x !== "org.kde.plasma.battery");
  if (extra.length) { c.writeConfig("extraItems", extra.join(","));
  c.writeConfig("shownItems", "org.kde.plasma.networkmanagement");
  c.writeConfig("hiddenItems", "org.kde.plasma.bluetooth,org.kde.plasma.volume,org.kde.plasma.brightness,org.kde.plasma.clipboard,org.kde.plasma.devicenotifier,org.kde.plasma.mediacontroller");
  c.reloadConfig(); print("bandeja " + c.id) } }')
  case "$r" in *bandeja*) echo $r; break;; esac
done

# Cristal líquido (efecto propio; necesita sistema/instalar.sh). Sin él queda el desenfoque de KWin.
kwriteconfig6 --file kwinrc --group Plugins --key tahoe_cristalEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key tahoe_marcosEnabled true
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect tahoe_cristal >/dev/null 2>&1 || true
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect tahoe_marcos >/dev/null 2>&1 || true
# Mission Control propio en lugar de la vista general de KDE, con dos espacios para empezar
k kwinrc --group Plugins --key tahoe_misionEnabled true
k kwinrc --group Plugins --key overviewEnabled false
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect overview >/dev/null 2>&1 || true
qdbus6 org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.unregister kwin Overview >/dev/null 2>&1 || true   # libera Meta+W
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect tahoe_mision >/dev/null 2>&1 || true
[ "$(qdbus6 org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager.count)" = 1 ] && qdbus6 org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager.createDesktop 1 "Escritorio 2"
# Trackpad como en el Mac: desplazamiento natural y clic derecho con dos dedos
for d in $(qdbus6 org.kde.KWin | grep '^/org/kde/KWin/InputDevice/event'); do
  [ "$(qdbus6 org.kde.KWin $d org.freedesktop.DBus.Properties.Get org.kde.KWin.InputDevice touchpad)" = true ] || continue
  for p in naturalScroll clickMethodClickfinger; do qdbus6 org.kde.KWin $d org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice $p true; done
done
