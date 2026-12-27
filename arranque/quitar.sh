#!/bin/bash
# Devuelve el arranque a como estaba (necesita sudo)
set -e; B=/var/lib/tahoe/arranque-original; [ -d $B ] || { echo "No hay nada que deshacer"; exit 0; }
cp -a $B/envy.conf /etc/mkinitcpio.conf.d/; cp -a $B/linux-lts.preset /etc/mkinitcpio.d/; cp -a $B/vconsole.conf /etc/
cp $B/arch.conf /boot/loader/entries/arch.conf; rm -f /etc/mkinitcpio-respaldo.conf
rm -f /etc/systemd/system/plymouth-quit.service.d/tahoe.conf; systemctl daemon-reload
mkinitcpio -P; sync; rm -rf $B /usr/share/plymouth/themes/tahoe; printf '' > /etc/plymouth/plymouthd.conf
echo "Arranque original recuperado. plymouth se puede desinstalar con: pacman -Rs plymouth"
