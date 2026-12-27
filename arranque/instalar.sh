#!/bin/bash
# Pantalla de arranque (necesita sudo). Solo cambia la entrada «Arch Linux»; la LTS queda como respaldo, con texto y sin plymouth.
# Para deshacerlo: arranque/quitar.sh
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
T=/usr/share/plymouth/themes/tahoe; B=/var/lib/tahoe/arranque-original
pacman -Q plymouth >/dev/null
# 1. copia de lo que se toca, solo la primera vez
if [ ! -d $B ]; then
  install -d -m700 $B.tmp
  cp -a /etc/mkinitcpio.conf.d/envy.conf /etc/mkinitcpio.d/linux-lts.preset /etc/vconsole.conf /boot/loader/entries/arch.conf $B.tmp/
  mv $B.tmp $B
fi
# 2. tema
install -d $T; bash "$R/arranque/imagenes.sh" $T
install -m644 "$R"/arranque/tahoe.{plymouth,script} $T/; chmod 644 $T/*
printf '[Daemon]\nTheme=tahoe\nShowDelay=0\n' > /etc/plymouth/plymouthd.conf
# la barra llega al final antes de dar paso al inicio de sesión
install -d /etc/systemd/system/plymouth-quit.service.d
printf '[Service]\nExecStartPre=-/usr/bin/plymouth update --status=tahoe-fin\nExecStartPre=-/usr/bin/sleep 0.5\n' > /etc/systemd/system/plymouth-quit.service.d/tahoe.conf
systemctl daemon-reload
# 3. plymouth lee la distribución de teclado de aquí: sin ella la contraseña se escribiría en teclado inglés
grep -q '^XKBLAYOUT=' /etc/vconsole.conf || echo XKBLAYOUT=es >> /etc/vconsole.conf
# 4. respaldo LTS con la configuración de antes
{ echo "# Configuración del núcleo LTS (respaldo): la misma de antes, sin plymouth"; echo 'BINARIES=()'; echo 'FILES=()'; grep -E '^(MODULES|HOOKS)=' $B/envy.conf; } > /etc/mkinitcpio-respaldo.conf
sed -i 's|^#\?default_config=.*|default_config="/etc/mkinitcpio-respaldo.conf"|' /etc/mkinitcpio.d/linux-lts.preset
# 5. núcleo normal con plymouth antes de pedir la contraseña del disco
grep -q plymouth /etc/mkinitcpio.conf.d/envy.conf || sed -i 's/^HOOKS=(base systemd /&plymouth /' /etc/mkinitcpio.conf.d/envy.conf
grep -q '^HOOKS=(base systemd plymouth .*sd-encrypt' /etc/mkinitcpio.conf.d/envy.conf
mkinitcpio -P
a=$(lsinitcpio -l /boot/initramfs-linux.img); l=$(lsinitcpio -l /boot/initramfs-linux-lts.img)
grep -q usr/share/plymouth/themes/tahoe/tahoe.script <<<"$a" && grep -q systemd-cryptsetup <<<"$a" && grep -q systemd-cryptsetup <<<"$l" && ! grep -q plymouth <<<"$l"
# 6. arranque limpio, lo último: si algo de arriba falla no se llega aquí
grep -q splash /boot/loader/entries/arch.conf || sed -i '/^options /s/$/ quiet splash loglevel=3 rd.udev.log_level=3 vt.global_cursor_default=0/' /boot/loader/entries/arch.conf
sync; echo "Arranque instalado"
