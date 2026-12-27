# arch-tahoe

[English](README.en.md) · [Pruébalo en la web](https://arch.epastor.es)

Escritorio propio para Arch Linux, sobre KDE Plasma 6.8 y KWin (Wayland), con el aspecto de macOS Tahoe: cristal que refracta, dock, Finder, Spotlight, Centro de control, Mission Control, capturas, historial del portapapeles, AirPods, inicio de sesión, bloqueo y arranque.

Lee los guiones antes de ejecutarlos y pruébalo primero con otro usuario o en una máquina virtual.

## Instalar

```sh
sudo pacman -S --needed - < paquetes.txt

# iconos y cursor
git clone --depth 1 https://github.com/vinceliuice/MacTahoe-icon-theme /tmp/iconos
/tmp/iconos/install.sh && /tmp/iconos/cursors/install.sh

./compilar.sh
./instalar.sh      # guarda antes tu configuración de KDE en ~/.local/share/respaldo
./ajustes.sh       # pone la barra, el tema y los efectos

less sistema/instalar.sh   # trae arreglos propios de mi portátil: quita lo que no te sirva
sudo sistema/instalar.sh   # cristal, ventanas e inicio de sesión
```

¿Prefieres que lo haga una IA? Hay un [texto listo para pegar](https://arch.epastor.es/#ia) que le pide seguir [INSTALAR-CON-IA.md](INSTALAR-CON-IA.md): comprobar tu equipo, hacer una copia y dejar fuera lo que no te sirva.

Cierra la sesión y vuelve a entrar. Para deshacerlo, `./volver-a-kde.sh`.

Cómo funciona cada pieza: [LEEME.md](LEEME.md).

## Tus letras en lugar de E.P

`instalar.sh` pregunta la primera vez. Después, cuando quieras:

```sh
./marca.sh "J.M"        # iniciales, un nombre o una palabra (hasta 16 letras)
./marca.sh logo.svg     # un dibujo tuyo, en silueta; con --color, con sus colores
./marca.sh --original   # vuelve al E.P
sudo arranque/marca.sh  # además, en la pantalla de arranque, si la tienes instalada
```

## Créditos

La idea del calendario, las alarmas y el uso de la IA en la barra viene de [arch-rice-dotfiles](https://github.com/GodGMN/arch-rice-dotfiles), de GodGMN ([@SergioGMN en X](https://x.com/SergioGMN)).

## Licencia

GPL-3.0. Los fondos son propios: `boveda.png` está generado con IA (Gemini) y los demás, dibujados por código. Los iconos y el cursor son de [MacTahoe](https://github.com/vinceliuice/MacTahoe-icon-theme) (GPL-3.0) y la letra es [Inter](https://rsms.me/inter/) (OFL); el trazo manuscrito sale de las letras de Hershey (A. V. Hershey, U.S. National Bureau of Standards). Las marcas y logotipos son de sus dueños. Sin relación con Apple.
