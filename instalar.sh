#!/bin/bash
# Compila e instala el escritorio. Uso: ./instalar.sh [--ajustes]   (pide sudo solo para la decoración)
set -e
cd "$(dirname "$0")"
[ -d ~/.local/share/icons/MacTahoe ] || { echo "Faltan los iconos MacTahoe (mira README.md)"; exit 1; }
[ -x ~/.cache/tahoe-shell/tahoe-shell ] || { echo "Antes hay que compilar: ./compilar.sh"; exit 1; }
# La configuración de KDE tal como estaba, solo la primera vez: es la que recupera volver-a-kde.sh
R=~/.local/share/respaldo
if ! ls $R/kde-original-*.tgz >/dev/null 2>&1; then
  mkdir -p $R; (cd ~; f=(); for x in gtk-3.0 gtk-4.0 kdedefaults kdeglobals kglobalshortcutsrc konsolerc ksplashrc kwinrc kcminputrc plasmarc plasmashellrc plasma-localerc plasmanotifyrc plasma-org.kde.plasma.desktop-appletsrc mimeapps.list; do [ -e .config/$x ] && f+=(.config/$x); done
    [ ${#f[@]} -gt 0 ] || { mkdir -p .config; touch .config/kdeglobals; f=(.config/kdeglobals); }
    tar czf $R/kde-original-$(date +%Y%m%d).tgz.n "${f[@]}" && mv $R/kde-original-$(date +%Y%m%d).tgz{.n,})
  echo "Copia de tu configuración: $(ls $R/kde-original-*.tgz)"
fi
python3 tema/generar.py; python3 tema/colores.py
mkdir -p ~/.local/share/plasma/look-and-feel; cp -r tema/globales/* ~/.local/share/plasma/look-and-feel/   # los crea tema/globales.py
mkdir -p ~/.local/{bin,share/{plasma/desktoptheme,color-schemes,wallpapers,applications}} ~/.config/autostart
rm -rf ~/.local/share/plasma/desktoptheme/Tahoe; cp -r tema/Tahoe ~/.local/share/plasma/desktoptheme/
cp tema/Tahoe{Claro,Oscuro}.colors ~/.local/share/color-schemes/
rsvg-convert -w 3840 fondo/lago.svg -o ~/.local/share/wallpapers/lago.png; cp fondo/{tinta,casetones}.png ~/.local/share/wallpapers/
# Fondo del escritorio y del bloqueo. Para usar uno tuyo sin tocar el repositorio: ~/.local/share/tahoe/fondo.png
F=~/.local/share/tahoe/fondo.png; [ -r $F ] || F=fondo/boveda.png; cp $F ~/.local/share/wallpapers/boveda.png
for p in plasmoides/*/; do kpackagetool6 -t Plasma/Applet -u "$p" >/dev/null 2>&1 || kpackagetool6 -t Plasma/Applet -i "$p"; done
install -m755 ~/.cache/tahoe-shell/tahoe-shell ~/.local/bin/tahoe-shell.nuevo; mv -f ~/.local/bin/tahoe-shell{.nuevo,}
install -m755 ~/.cache/tahoe-finder/tahoe-finder ~/.local/bin/tahoe-finder.nuevo; mv -f ~/.local/bin/tahoe-finder{.nuevo,}
install -m755 utiles/tahoe-windows utiles/tahoe-bitwarden utiles/tahoe-consumo ~/.local/bin/
mkdir -p ~/.local/share/tahoe; [ -s ~/.local/share/tahoe/alarma.wav ] || python3 utiles/sonido-alarma.py ~/.local/share/tahoe/alarma.wav
# Autofirma con los certificados de Zen (mismo nombre que el .desktop del paquete, para sustituirlo)
if [ -r /usr/share/applications/autofirma.desktop ]; then
  install -m755 utiles/autofirma-zen ~/.local/bin/
  sed "s#^Exec=.*#Exec=$HOME/.local/bin/autofirma-zen %U#" /usr/share/applications/autofirma.desktop > ~/.local/share/applications/autofirma.desktop
fi
install -m755 ~/.cache/tahoe-camara/tahoe-camara ~/.local/bin/tahoe-camara.nuevo; mv -f ~/.local/bin/tahoe-camara{.nuevo,}
cat > ~/.local/share/applications/org.tahoe.camara.desktop <<D
[Desktop Entry]
Type=Application
Name=Cámara
Comment=Fotos, vídeo y ajustes de la cámara
Keywords=camara;webcam;foto;video;camera;
Exec=$HOME/.local/bin/tahoe-camara
Icon=accessories-camera
Categories=Qt;AudioVideo;Video;
StartupWMClass=org.tahoe.camara
D
install -m755 ~/.cache/tahoe-huella/tahoe-huella ~/.local/bin/tahoe-huella.nuevo; mv -f ~/.local/bin/tahoe-huella{.nuevo,}
cat > ~/.local/share/applications/org.tahoe.huella.desktop <<D
[Desktop Entry]
Type=Application
Name=Huella
Comment=Registrar y probar dedos en el lector
Keywords=huella;dedo;touch id;lector;fingerprint;
Exec=$HOME/.local/bin/tahoe-huella
Icon=fingerprint-gui
Categories=Qt;Settings;
StartupWMClass=org.tahoe.huella
D
cat > ~/.local/share/applications/org.tahoe.finder.desktop <<D
[Desktop Entry]
Type=Application
Name=Finder
GenericName=Gestor de archivos
Keywords=archivos;carpetas;files;explorador;dolphin;
Exec=$HOME/.local/bin/tahoe-finder %U
Icon=system-file-manager
Categories=Qt;KDE;System;FileManager;
MimeType=inode/directory;x-scheme-handler/trash;
StartupNotify=true
StartupWMClass=org.tahoe.finder
D
# «Mostrar en carpeta» del navegador y demás aplicaciones: gana a la copia de Dolphin en /usr/share
mkdir -p ~/.local/share/dbus-1/services
cat > ~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service <<D
[D-BUS Service]
Name=org.freedesktop.FileManager1
Exec=$HOME/.local/bin/tahoe-finder --servicio
D
cat > ~/.local/share/applications/org.tahoe.shell.desktop <<D
[Desktop Entry]
Type=Application
Name=Tahoe
Exec=$HOME/.local/bin/tahoe-shell
NoDisplay=true
X-KDE-Wayland-Interfaces=org_kde_plasma_window_management,zkde_screencast_unstable_v1,org_kde_kwin_fake_input
X-KDE-DBUS-Restricted-Interfaces=org.kde.KWin.ScreenShot2
D
cp ~/.local/share/applications/org.tahoe.shell.desktop ~/.config/autostart/
cp iconos/tahoe-apps.svg ~/.local/share/icons/MacTahoe/apps/scalable/
# La marca del menú, los iconos y el arranque: la primera vez se pregunta; luego se cambia con ./marca.sh
M=~/.local/share/tahoe/marca
if [ ! -e $M/texto ] && [ ! -e $M/imagen.svg ] && [ -t 0 ]; then ./marca.sh || echo "Se queda el E.P. Cámbialo cuando quieras con ./marca.sh"; fi
./marca.sh --aplicar
kwriteconfig6 --file kcm-about-distrorc --group General --key LogoPath ~/.local/share/icons/hicolor/scalable/apps/tahoe-ep.svg
# Solo si están instalados
[ ! -e /usr/share/icons/hicolor/512x512/apps/t3code.png ] || iconos/encajar.sh t3code /usr/share/icons/hicolor/512x512/apps/t3code.png '#000000'
for t in MacTahoe MacTahoe-light MacTahoe-dark; do gtk-update-icon-cache -qf ~/.local/share/icons/$t 2>/dev/null || true; done
rm -f ~/.cache/icon-cache.kcache
[ ! -e ~/.local/share/applications/teams-pwa.desktop ] || sed -i 's/^Icon=.*/Icon=teams-for-linux/' ~/.local/share/applications/teams-pwa.desktop
xdg-mime default org.tahoe.finder.desktop inode/directory x-scheme-handler/trash
# El menú solo relee las aplicaciones si cambia la carpeta (no basta con reescribir un archivo) y hay una caché por entorno: se rehace la de la sesión
touch ~/.local/share/applications; systemd-run -q --user --wait --collect kbuildsycoca6 2>/dev/null || true
# Pantalla de bloqueo: paquete propio que solo usa KWin (si falla, sale la de KDE)
P=~/.local/share/plasma/shells/org.tahoe.bloqueo; rm -rf $P; mkdir -p ~/.local/share/plasma/{shells,look-and-feel}
cp -r acceso/bloqueo $P; cp acceso/comun/*.qml $P/contents/lockscreen/; cp $F $P/contents/lockscreen/fondo.png
mkdir -p ~/.config/systemd/user/plasma-kwin_wayland.service.d
printf '[Service]\nEnvironment=PLASMA_DEFAULT_SHELL=org.tahoe.bloqueo\n' > ~/.config/systemd/user/plasma-kwin_wayland.service.d/tahoe.conf
systemctl --user daemon-reload
# Paso del inicio al escritorio: solo el fondo
E=~/.local/share/plasma/look-and-feel/org.tahoe.entrada; rm -rf $E; cp -r acceso/entrada $E; mkdir -p $E/contents/splash/images; cp $P/contents/lockscreen/fondo.png $E/contents/splash/images/
kwriteconfig6 --file ksplashrc --group KSplash --key Theme org.tahoe.entrada; kwriteconfig6 --file ksplashrc --group KSplash --key Engine KSplashQML
# Menús de las aplicaciones GTK: KDE reescribe colors.css, no este archivo
for v in 3 4; do
  d=~/.config/gtk-$v.0; mkdir -p $d; if [ $v = 4 ]; then cp gtk/tahoe4.css $d/tahoe.css; else cp gtk/tahoe.css $d/tahoe.css; fi
  if ! grep -qs "tahoe.css" $d/gtk.css; then
    { printf "@import 'colors.css';\n@import 'tahoe.css';\n"; grep -sv "^@import 'colors.css';$" $d/gtk.css || true; } > $d/gtk.css.n; mv $d/gtk.css.n $d/gtk.css
  fi
done
# Mission Control y gestos
G=~/.local/share/kwin/effects/tahoe_mision; mkdir -p ~/.local/share/kwin/effects; rm -rf $G; cp -r mision $G
# El cuadro de volumen y brillo de KDE se cambia por uno vacío: lo pinta tahoe-shell
mkdir -p ~/.local/share/tahoe; rm -rf ~/.local/share/tahoe/qml; cp -r plasma ~/.local/share/tahoe/qml
mkdir -p ~/.config/systemd/user/plasma-plasmashell.service.d
printf '[Service]\nEnvironment=QML_IMPORT_PATH=%%h/.local/share/tahoe/qml\n' > ~/.config/systemd/user/plasma-plasmashell.service.d/tahoe.conf
systemctl --user daemon-reload
