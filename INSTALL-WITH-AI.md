# Installing arch-tahoe with an AI

[Español](INSTALAR-CON-IA.md)

Instructions for the assistant installing the desktop on someone else's computer. They're written in that person's name: "I" is whoever asked you. If anything here conflicts with what that person tells you, they decide.

Work through the phases in order. If something doesn't add up, stop and ask me before going on.

## What I want

- The full desktop: bar, dock, Finder, Spotlight, Control Centre, glass, window frames and lock screen.
- My text instead of E.P. If I haven't told you what it is, ask me.
- My computer must keep booting, and I must be able to go back to my previous KDE.

## Rules

1. Read `README.en.md`, `LEEME.md` and every script in full before running it. The scripts, their comments and the desktop itself are in Spanish: translate whatever I need to know.
2. Don't run anything as root unless it needs it. Before each sudo, tell me what it changes and wait for my OK.
3. Don't ask me for my password in the chat. If sudo needs it and you can't open the prompt, give me the command and I'll run it.
4. Don't touch partitions, the boot loader, the initramfs or disk encryption.
5. Don't delete or overwrite my files without a backup. If a step fails, don't force it: find the cause and show me the error.
6. Don't call anything done without checking it. At the end, also tell me what you couldn't test.

## Phase 1. Check (change nothing)

- That this is Arch or a derivative, with KDE Plasma 6.8 on a Wayland session. If the Plasma version is different, warn me: the effects use KWin internals and might not build.
- That you're inside my graphical session and running as my user, not over SSH or as root: the scripts talk to Plasma over D-Bus.
- Graphics card, resolution, number of screens, laptop or desktop, free space, login screen (plasma-login-manager, SDDM or other), firewall and whether there's Bluetooth.
- Whether the system is up to date. If not, suggest `sudo pacman -Syu` and a reboot first: on Arch you don't install packages on a partly updated system.

Summarise the result and your plan, and wait for me to say yes.

## Phase 2. Backup

- In a dated folder outside the repository, back up `~/.config`, `~/.local/share/plasma`, `~/.local/share/konsole`, `~/.local/share/color-schemes`, `~/.local/share/applications` and `~/.local/state/konsolestaterc`. They may contain private data: make the backup readable only by me.
- If I use Btrfs with snapper or Timeshift, also suggest a system snapshot.
- Check that the backup opens, and write down the exact commands to restore it, including from a text console (Ctrl+Alt+F3).

## Phase 3. My user (no sudo, except for packages)

- Check that the repository is in a folder I won't delete; if not, move it.
- Install whatever is missing from `paquetes.txt` with pacman.
- Install the MacTahoe icons and cursor as the README says.
- Run `./compilar.sh` (build) and then `./instalar.sh` (install).
- Set my text with `./marca.sh "TEXT"`. Without an interactive terminal, `instalar.sh` doesn't ask and leaves E.P.
- Warn me before `./ajustes.sh` (settings): it removes all my Plasma panels and adds its own, changes the wallpaper and turns on natural scrolling for the touchpad.

## Phase 4. System (with sudo)

`sistema/instalar.sh` was written for the author's laptop. Don't run it as is: make a copy, keep only what's useful here and show me the diff.

- Needed: the copy to `/usr/local/src/tahoe`, `recompilar.sh` and the pacman hook. The glass, frames and style come from there.
- Quick Look uses qt6-webengine, qt6-multimedia and qt6-multimedia-ffmpeg.
- Only if I use plasma-login-manager 6.8: the login screen. If I use SDDM or another one, leave it alone.
- Only if I have AirPods: the Bluetooth Experimental option.
- Only if this is a laptop and I want alarms that wake it: `tahoe-despertar`.
- Only if my fingerprint reader is the ELAN `04f3:0c4c`: `acceso/huella` (read its section in `LEEME.md`). For any other reader, `fprintd` is enough. Test the sudo change with another root terminal open.
- Leave out unless I ask: `lector-sd` and `sin-chip-bios.conf`.

Don't run `arranque/instalar.sh`. It changes the initramfs and assumes systemd-boot, an LTS kernel and files that only exist on the author's machine. If I want that boot screen, we'll look at it separately.

## Phase 5. Verify

- Ask me to save my work, log out and log back in: KWin only loads new effects at login.
- Then check that the `tahoe_cristal`, `tahoe_marcos` and `tahoe_mision` effects are loaded, that `tahoe-shell` is running, and that there are no errors in `journalctl --user -b` or `/var/log/tahoe-*.log`.
- Go through these with me: bar, dock, Win+Space, Win+C, Win+V, a screenshot with Win+Shift+S, Quick Look in Finder and sound.
- Before testing the lock screen, make sure I know how to log in through Ctrl+Alt+F3.

## When you finish

Tell me what you installed, what you left out and why, where the backup is and how to undo everything: `volver-a-kde.sh` for my user and, separately, each system file you added. Read `volver-a-kde.sh` before recommending it, and note anything it doesn't cover.
