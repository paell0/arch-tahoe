# Instalar arch-tahoe con una IA

[English](INSTALL-WITH-AI.md)

Instrucciones para el asistente que instala el escritorio en el equipo de otra persona. Están escritas en su nombre: «yo» es quien te lo ha pedido. Si algo de aquí choca con lo que te diga esa persona, manda ella.

Trabaja por fases, en orden. Si algo no cuadra, para y pregúntame antes de seguir.

## Qué quiero

- El escritorio completo: barra, dock, Finder, Spotlight, Centro de control, cristal, marcos de ventana y bloqueo.
- Mi texto en lugar de E.P. Si no te lo he dicho, pregúntamelo.
- Mi equipo tiene que seguir arrancando, y tengo que poder volver a mi KDE de antes.

## Reglas

1. Lee `README.md`, `LEEME.md` y cada guion entero antes de ejecutarlo. Están en español.
2. No ejecutes nada como root salvo lo que lo necesite. Antes de cada sudo, dime qué cambia y espera mi visto bueno.
3. No me pidas la contraseña en el chat. Si sudo la necesita y no puedes abrir el diálogo, dame la orden y la ejecuto yo.
4. No toques particiones, cargador de arranque, initramfs ni cifrado del disco.
5. No borres ni sobrescribas archivos míos sin copia. Si un paso falla, no lo fuerces: busca la causa y enséñame el error.
6. No des nada por hecho sin comprobarlo. Al acabar, dime también lo que no hayas podido probar.

## Fase 1. Comprobar (sin cambiar nada)

- Que sea Arch o un derivado, con KDE Plasma 6.8 y sesión Wayland. Si la versión de Plasma es otra, avísame: los efectos usan partes internas de KWin y podrían no compilar.
- Que estés dentro de mi sesión gráfica y con mi usuario, no por SSH ni como root: los guiones hablan con Plasma por D-Bus.
- Gráfica, resolución, número de pantallas, portátil o sobremesa, espacio libre, pantalla de inicio de sesión (plasma-login-manager, SDDM u otra), cortafuegos y si hay Bluetooth.
- Si el sistema está al día. Si no, propón `sudo pacman -Syu` y reiniciar antes: en Arch no se instalan paquetes sobre un sistema a medio actualizar.

Resúmeme el resultado y tu plan, y espera a que te diga que sí.

## Fase 2. Copia de seguridad

- Guarda en una carpeta con fecha, fuera del repositorio, una copia de `~/.config`, `~/.local/share/plasma`, `~/.local/share/konsole`, `~/.local/share/color-schemes`, `~/.local/share/applications` y `~/.local/state/konsolestaterc`. Pueden contener datos privados: que solo pueda leerla yo.
- Si uso Btrfs con snapper o Timeshift, propón además una instantánea del sistema.
- Comprueba que la copia se abre y escríbeme las órdenes exactas para restaurarla, también desde una consola de texto (Ctrl+Alt+F3).

## Fase 3. Mi usuario (sin sudo, salvo los paquetes)

- Comprueba que el repositorio está en una carpeta que no vaya a borrar; si no, muévelo.
- Instala lo que falte de `paquetes.txt` con pacman.
- Instala los iconos y el cursor MacTahoe como dice el README.
- Ejecuta `./compilar.sh` y después `./instalar.sh`.
- Pon mi texto con `./marca.sh "TEXTO"`. Sin una terminal interactiva, `instalar.sh` no lo pregunta y deja E.P.
- Antes de `./ajustes.sh`, avísame: quita todas mis barras de Plasma y pone las suyas, cambia el fondo y activa el desplazamiento natural del panel táctil.

## Fase 4. Sistema (con sudo)

`sistema/instalar.sh` se escribió para el portátil del autor. No lo ejecutes tal cual: haz una copia, deja solo lo que sirva aquí y enséñame la diferencia.

- Hace falta: la copia a `/usr/local/src/tahoe`, `recompilar.sh` y el enganche de pacman. De ahí salen el cristal, los marcos y el estilo.
- La vista rápida usa qt6-webengine, qt6-multimedia y qt6-multimedia-ffmpeg.
- Solo si uso plasma-login-manager 6.8: la pantalla de inicio de sesión. Si uso SDDM u otra, déjala como está.
- Solo si tengo AirPods: la opción Experimental de Bluetooth.
- Solo si es un portátil y quiero alarmas que lo despierten: `tahoe-despertar`.
- Solo si mi lector de huellas es el ELAN `04f3:0c4c`: `acceso/huella` (lee su sección en `LEEME.md`). Con otro lector basta con `fprintd`. Prueba el cambio de sudo con otra terminal de root abierta.
- Fuera, salvo que lo pida: `lector-sd` y `sin-chip-bios.conf`.

No ejecutes `arranque/instalar.sh`. Cambia el initramfs y da por hechos systemd-boot, un núcleo LTS y archivos que solo tiene el equipo del autor. Si quiero esa pantalla de arranque, lo vemos aparte.

## Fase 5. Comprobar

- Pídeme que guarde el trabajo, cierre la sesión y vuelva a entrar: KWin solo carga los efectos nuevos al iniciar sesión.
- Después comprueba que los efectos `tahoe_cristal`, `tahoe_marcos` y `tahoe_mision` están cargados, que `tahoe-shell` funciona y que no hay errores en `journalctl --user -b` ni en `/var/log/tahoe-*.log`.
- Repasa conmigo: barra, dock, Win+Espacio, Win+C, Win+V, una captura con Win+Mayús+S, la vista rápida de Finder y el sonido.
- Antes de probar el bloqueo, asegúrate de que sé entrar por Ctrl+Alt+F3.

## Al terminar

Dime qué has instalado, qué has dejado fuera y por qué, dónde está la copia y cómo deshacerlo todo: `volver-a-kde.sh` para mi usuario y, aparte, cada archivo de sistema que hayas puesto. Lee `volver-a-kde.sh` antes de recomendármelo, y apunta lo que no cubra.
