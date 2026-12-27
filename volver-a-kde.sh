#!/bin/bash
# Recupera la configuración de KDE guardada antes del cambio. Cierra la sesión al terminar.
set -e
R=$(ls ~/.local/share/respaldo/kde-original-*.tgz | head -1); A=~/.local/share/respaldo/tahoe-$(date +%s); mkdir -p "$A"
rm -f ~/.config/autostart/org.tahoe.shell.desktop; systemctl --user stop tahoe 2>/dev/null || true; pkill -x tahoe-shell || true
rm -f ~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service
xdg-mime default org.kde.dolphin.desktop inode/directory x-scheme-handler/trash
rm -f ~/.config/systemd/user/plasma-{kwin_wayland,plasmashell}.service.d/tahoe.conf ~/.config/ksplashrc; systemctl --user daemon-reload
for v in 3 4; do sed -i "/tahoe.css/d" ~/.config/gtk-$v.0/gtk.css 2>/dev/null || true; rm -f ~/.config/gtk-$v.0/tahoe.css; done
for f in kdeglobals konsolerc kwinrc kcminputrc plasmarc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc; do [ -e ~/.config/$f ] && mv ~/.config/$f "$A/"; done
kwriteconfig6 --file ~/.local/state/konsolestaterc --group MainWindow --key State --delete
tar -C ~ -xzf "$R" --exclude='.local/share/kwalletd*'
echo "Inicio de sesión y arranque (piden sudo):  sudo rm /etc/systemd/user/plasma-login.service.d/tahoe.conf;  sudo $(dirname "$(realpath "$0")")/arranque/quitar.sh"
echo "Listo. Cierra la sesión y vuelve a entrar. Lo de Tahoe queda en $A"
