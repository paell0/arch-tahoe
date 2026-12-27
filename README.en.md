# arch-tahoe

[Español](README.md) · [Try it on the web](https://arch.epastor.es/en/)

A custom desktop for Arch Linux, on top of KDE Plasma 6.8 and KWin (Wayland), with the look of macOS Tahoe: refracting glass, dock, Finder, Spotlight, Control Centre, Mission Control, screenshots, clipboard history, AirPods, login, lock and boot screens.

Read the scripts before running them, and try it first with another user or in a virtual machine. The desktop, its scripts and the code comments are in Spanish for now.

## Install

```sh
sudo pacman -S --needed - < paquetes.txt

# icons and cursor
git clone --depth 1 https://github.com/vinceliuice/MacTahoe-icon-theme /tmp/icons
/tmp/icons/install.sh && /tmp/icons/cursors/install.sh

./compilar.sh      # build
./instalar.sh      # install; first backs up your KDE settings to ~/.local/share/respaldo
./ajustes.sh       # sets up the bar, the theme and the effects

less sistema/instalar.sh   # carries fixes specific to my laptop: remove what you don't need
sudo sistema/instalar.sh   # glass, windows and login screen
```

Prefer to let an AI do it? There is a [ready-to-paste text](https://arch.epastor.es/en/#ia) that tells it to follow [INSTALL-WITH-AI.md](INSTALL-WITH-AI.md): check your computer, make a backup and leave out what you don't need.

Log out and back in. To undo it, `./volver-a-kde.sh`.

How each piece works (in Spanish): [LEEME.md](LEEME.md).

## Your initials instead of E.P

`instalar.sh` asks the first time. After that, whenever you like:

```sh
./marca.sh "J.M"        # initials, a name or a word (up to 16 characters)
./marca.sh logo.svg     # your own drawing, as a silhouette; add --color to keep its colours
./marca.sh --original   # back to E.P
sudo arranque/marca.sh  # also on the boot screen, if you have it installed
```

## Credits

The idea for the calendar, the alarms and the AI usage in the menu bar comes from [arch-rice-dotfiles](https://github.com/GodGMN/arch-rice-dotfiles) by GodGMN ([@SergioGMN on X](https://x.com/SergioGMN)).

## Licence

GPL-3.0. The wallpapers are original: `boveda.png` is AI-generated (Gemini) and the rest are drawn by code. Icons and cursor are from [MacTahoe](https://github.com/vinceliuice/MacTahoe-icon-theme) (GPL-3.0) and the typeface is [Inter](https://rsms.me/inter/) (OFL); the handwriting comes from the Hershey fonts (A. V. Hershey, U.S. National Bureau of Standards). Brands and logos belong to their owners. Not affiliated with Apple.
