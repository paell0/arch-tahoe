#!/bin/bash
# Parte del sistema (necesita sudo): fuentes de root, enganche de pacman y primera compilación.
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
rm -rf /usr/local/src/tahoe; install -d /usr/local/src/tahoe
cp -r "$R/cristal" "$R/marcos" "$R/ventanas" "$R/estilo" "$R/acceso" /usr/local/src/tahoe/; chown -R root:root /usr/local/src/tahoe; chmod -R go-w /usr/local/src/tahoe
install -Dm755 "$R/sistema/recompilar.sh" /usr/local/lib/tahoe/recompilar.sh
install -Dm644 "$R/sistema/tahoe.hook" /etc/pacman.d/hooks/tahoe.hook
/usr/local/lib/tahoe/recompilar.sh
# Ayudante que despierta el portátil para las alarmas: el permiso lo lleva solo este programa
cc -O2 -Wall -o /usr/local/bin/tahoe-despertar.n "$R/sistema/despertar.c"; chmod 755 /usr/local/bin/tahoe-despertar.n
setcap cap_wake_alarm=ep /usr/local/bin/tahoe-despertar.n; mv -f /usr/local/bin/tahoe-despertar{.n,}
# Pantalla de inicio de sesión: la de Tahoe, con la de KDE detrás si algo falla
install -d /usr/local/share/tahoe; F=$(getent passwd "$(stat -c %U "$R")" | cut -d: -f6)/.local/share/tahoe/fondo.png; [ -f "$F" ] && [ ! -L "$F" ] || F="$R/fondo/boveda.png"; install -m644 "$F" /usr/local/share/tahoe/fondo.png
install -Dm755 "$R/acceso/acceso.sh" /usr/local/lib/tahoe/acceso.sh
if [ -x /usr/local/lib/tahoe/tahoe-acceso ]; then
  install -d /etc/systemd/user/plasma-login.service.d
  printf '[Service]\nExecStart=\nExecStart=/usr/local/lib/tahoe/acceso.sh\n' > /etc/systemd/user/plasma-login.service.d/tahoe.conf
fi
# AirPods: BlueZ solo deja vigilar los anuncios de la caja con esta opción
sed -i 's/^#\? *Experimental *=.*/Experimental = true/' /etc/bluetooth/main.conf
# Suspensión: el lector de tarjetas la cancelaba
install -Dm755 "$R/sistema/lector-sd" /usr/lib/systemd/system-sleep/lector-sd
install -Dm644 "$R/sistema/sin-chip-bios.conf" /etc/modprobe.d/sin-chip-bios.conf
# Vista rápida de Finder: PDF, vídeo y música
pacman -S --needed --noconfirm qt6-webengine qt6-multimedia qt6-multimedia-ffmpeg
