# Tahoe

Escritorio a medida sobre KWin y Plasma, con el aspecto de macOS Tahoe.

- `ventanas/`: decoración de ventanas (C++, KDecoration3). Hay que recompilarla si cambia la versión de `kdecoration`.
- `shell/`: Dock, Spotlight, Apps, Centro de control y avisos (C++ y QML).
- `finder/`: gestor de archivos (C++ con KIO, y QML).
- `plasmoides/`: menú del sistema, nombre de la app y reloj de la barra.
- `tema/`: marcos de cristal y colores, generados con Python.
- `fondo/`, `iconos/`: fondo e iconos propios. El resto de iconos y el cursor son de MacTahoe (vinceliuice, GPL-3.0).

`compilar.sh` compila, `instalar.sh` instala y `ajustes.sh` aplica la configuración.
`volver-a-kde.sh` recupera el escritorio original.

## Cristal líquido (`cristal/`)
Efecto de KWin en C++ y GLSL. Lee la zona de desenfoque de las ventanas de `tahoe-shell`, saca de ella cada lámina y su
radio, y dibuja una lente: el borde es un cuarto de círculo de vidrio (n = 1,5) y desvía el fondo según la ley de Snell.
- Instalar la parte del sistema: `sudo sistema/instalar.sh`. Deja un enganche de pacman que recompila al actualizar KWin.
- Ajustes en `~/.config/kwinrc`, grupo `[Effect-tahoe_cristal]`: `Desenfoque` (3), `Niveles` (2), `Bisel` (22), `Grosor` (14), `Suelo` (0.52, luz mínima bajo el texto).
- KWin no recarga la biblioteca en marcha: tras recompilar hay que cerrar la sesión y volver a entrar.

## Menús de las aplicaciones (`estilo/`, `gtk/` y `cristal/`)
- `estilo/`: estilo Qt «Tahoe», que es Brisa con los menús cambiados. Pinta un tinte y pide desenfoque con su forma. Si falta, Qt usa Brisa.
- `gtk/`: forma y selección de los menús GTK 3 y 4 (`~/.config/gtk-*/tahoe.css`). El fondo es liso a propósito.
- El resto (Chrome, Zen, GTK, Electron) lo hace `cristal`: en cada ventana emergente busca un color de fondo dominante, lo vuelve transparente y pone el vidrio debajo. Si no lo encuentra, no toca nada. Se quita con `Menus=false` en `[Effect-tahoe_cristal]`.
- No llega a los menús que una aplicación dibuja dentro de su propia ventana (Slack, VS Code, Ajustes del sistema).
- Ojo: KWin no siempre emite `windowDeleted`. Las conexiones a la superficie llevan la ventana como contexto para no usarla ya destruida.

## Konsole (`konsole/`)
Perfil `Tahoe` (letra, márgenes, tamaño), paleta de texto `TahoeNegro.colorscheme` y esquema de ventana `TahoeNegro.colors`, para que la barra de título sea del mismo negro. Los pone `ajustes.sh`.
- Las barras de botones se ocultan con `State` en `~/.local/state/konsolestaterc`; `ajustes.sh` debe correr con Konsole cerrada, porque al cerrarse reescribe esa clave.
- Se pueden mostrar otra vez en Preferencias > Barras de herramientas mostradas.

## Finder (`finder/`)
Vistas de iconos, lista, columnas y galería; vista rápida con la barra espaciadora. Las operaciones las hace KIO, así que hay deshacer y papelera.
- La ventana dibuja sus propios botones: la decoración (`integrada()` en `ventanas/decoracion.cpp`) solo pone esquinas y sombra.
- `instalar.sh` lo deja como gestor predeterminado y como servicio `org.freedesktop.FileManager1` («Mostrar en carpeta»). `volver-a-kde.sh` devuelve ambos a Dolphin.
- Los menús son QMenu y los viste el estilo Qt «Tahoe». Los que salen de QML pasan por `fs.desplegar`.
- Pestañas: `Pestana.qml` guarda todo lo de una carpeta abierta (historial, vista, búsqueda, selección); `Ventana.qml` solo reenvía a la visible (`p`). `Pestanas.qml` es la tira. En las vistas, `v` es la pestaña y `v.ventana` la ventana.

Vista rápida (espacio): imágenes, texto, PDF (`VistaPdf.qml`, QtQuick.Pdf, que viene en `qt6-webengine`), vídeo y música (`VistaMedio.qml`, `qt6-multimedia`) y carpetas.

## Marcos (`marcos/`)
Efecto de KWin para las ventanas que dibujan su propio marco (Zen, Chrome, VS Code, T3 Code, Telegram...). No hay lista de aplicaciones:
- Una ventana dibuja su marco si lo que entrega es mayor que su tamaño (lo que sobra es su sombra). KWin la recorta con `setBorderRadius` y se añaden nuestra sombra (`ventanas/sombra.h`) y el borde.
- `buscar.h` localiza en la esquina superior izquierda el trío × – □ y encima se pinta el semáforo. Los clics llegan a los botones reales.
- Si no los encuentra (botones a la derecha o dibujo distinto), la ventana conserva los suyos.
- Depende de `button-layout`/`gtk-decoration-layout` = `close,minimize,maximize:`, que KDE copia a GTK desde `ButtonsOnLeft` de KWin.
- Probarlo: `QT_LOGGING_RULES=tahoe.marcos.debug=true`.

## Arranque, inicio de sesión y bloqueo
- `marca.sh`: cambia el E.P por otro texto o por un SVG. Guarda lo elegido en `~/.local/share/tahoe/marca`, y de ahí salen el menú (`Marca.qml`), los iconos y, con `sudo arranque/marca.sh`, el arranque.
- `iconos/ep/`: `trazos.py` tiene el E.P dibujado a mano, `letra.py` compone cualquier otro texto con el alfabeto Hershey (`letra.jhf`, una sola línea por letra, así también se escribe solo al arrancar), `generar.py` hace los SVG y `fondo.svg` es el fondo desenfocado.
- `arranque/`: tema de plymouth. `sudo arranque/instalar.sh` lo pone solo en la entrada «Arch Linux»; la LTS sigue en texto como respaldo. `sudo arranque/quitar.sh` lo deshace.
- `acceso/comun`: interfaz compartida; `acceso/bloqueo`: bloqueo (lo elige `PLASMA_DEFAULT_SHELL` solo para KWin); `acceso/greeter`: inicio de sesión (`acceso.sh` vuelve al de KDE si falla, cambia la versión 6.8 o se pulsa F12); `acceso/entrada`: paso al escritorio.
- La distribución de teclado de la contraseña del disco sale de `XKBLAYOUT` en `/etc/vconsole.conf`.

## Lector de huellas (`acceso/huella`)
Solo para el ELAN `04f3:0c4c`, que libfprint oficial no admite. `PKGBUILD` compila un commit fijo del controlador `elanmoc2` y `sin-borrado.patch` le quita la orden de vaciar y solo le deja borrar huellas creadas por libfprint: el lector guarda también las huellas de otros sistemas y, sin el parche, fprintd lo vacía antes del primer registro. Instalar: `makepkg -si` ahí y `pacman -S fprintd`.
- Bloqueo: kscreenlocker lanza `kde-fingerprint` en paralelo a la contraseña; el aviso sale solo cuando el lector espera un dedo.
  Escucha desde que se bloquea, aunque la pantalla duerma o esté apagada; no hace falta mover el ratón. PAM se rinde a los 30 s y tarda unos 3 en volver a escuchar. Sin lector, tras 10 intentos solo insiste con la pantalla despierta. Se para al suspender y sigue al volver.
- Huella de Windows: las registradas desde Arch acertaban muy poco, así que se usa la registrada en Windows. `lee-huella-windows.c` (`gcc … -lusb-1.0`, como root) lee el identificador de la cuenta de Windows, `enlaza.py` lo apunta como dedo de fprintd y el parche lo acepta. Repetirlo si se reinstala Windows. En Huella, `~/.config/tahoe/tahoe-huella.conf` con `windows=true` oculta los botones de registro.
- sudo: `acceso/huella/sudo` va en `/etc/pam.d/sudo`. Tres intentos y 10 segundos, solo en terminal local.
- Inicio de sesión: sin huella, porque la cartera de KDE se abre con la contraseña.
- Registrar: aplicación Huella (`huella/`, `tahoe-huella`). Pide el dedo toque a toque y dice qué corregir. Para probarla sin lector: `pruebas/fprintd-falso.py` y `TAHOE_HUELLA_BUS=sesion`.
- El lector contesta `40 ff` en todos los huecos, estén libres u ocupados: el registro usa el hueco siguiente a los que dice tener. El parche separa «sucio» (`remove-and-retry`) de «no cubre bastante» (`swipe-too-short`).
- El registro pide 8 muestras: el lector no admite más (rechaza todos los toques desde el noveno). La pausa entre toques importa: sin ella lee el dedo a medio levantar y lo da por sucio. Repetir un dedo en Huella borra antes su registro del lector.

## Mission Control y gestos (`mision/`)
Efecto de KWin solo en QML (`~/.local/share/kwin/effects/tahoe_mision`), sin compilar. `main.qml` lleva los gestos y el estado (`avance` 0-1), `Vista.qml` la pantalla, `Espacio.qml` el reparto de ventanas y `Franja.qml` los espacios. Sustituye a la vista general de KDE (Meta+W; Meta+Mayús+W para la app activa).
Gestos: 3 o 4 dedos arriba/abajo/lados; pellizco de 4 o 5 (los manda al shell: `juntar` y `separar`).
Pruebas: `pruebas/dedos` es un trackpad simulado para el banco (D-Bus `/Dedos`). KWin guarda el QML en memoria: tras un cambio hay que cerrar la sesión.

## Fondos (`fondo/`)
`boveda.png`, el de serie, es una imagen original generada con Gemini y ampliada con Real-ESRGAN. Los demás están dibujados por código. `casetones.frag` es una cúpula en relieve con luz, sombra y nubes; `casetones.py salida.png [ancho alto]` la pinta con la gráfica (necesita Chrome y playwright). `tinta.py fuente.ttf salida.png` dibuja el túnel de palabras con una fuente manuscrita.
Para usar otro fondo en el escritorio, el bloqueo y el inicio de sesión: `~/.local/share/tahoe/fondo.png`, y repetir `instalar.sh` y `sistema/instalar.sh`.

## Reiniciar en Windows (`utiles/tahoe-windows`)
Lo llama el menú E.P, que solo muestra la opción si el cargador ofrece `auto-windows`. Elige Windows para un solo arranque (`SetRebootToBootLoaderEntry`) y cierra la sesión con `org.kde.Shutdown`. Si el cierre se cancela, anula la elección.
Prueba sin reiniciar: `systemd-run --user -E TAHOE_CERRAR=/bin/true ~/.local/bin/tahoe-windows`. En el banco, ocupar antes `org.kde.Shutdown` y `org.kde.LogoutPrompt`: esos botones apagan el equipo de verdad.

## Autofirma con Zen (`utiles/autofirma-zen`)
El paquete solo conoce Firefox. Este lanzador apunta Autofirma al `profiles.ini` de Zen, añade ahí su certificado local (para `wss://127.0.0.1`) y fija el almacén «Mozilla / Firefox» también para las llamadas desde webs. `instalar.sh` sustituye con él el `.desktop` del paquete.
- Usa Java 17 y tema GTK claro: Autofirma pinta fondos blancos fijos.
- El certificado personal vive en el perfil de Zen. Para cambiarlo: Ajustes de Zen > Certificados.
- Probarlo sin tocar el perfil: `AFIRMA_NSS_PROFILES_INI=otro/profiles.ini autofirma-zen listaliases -store mozilla`.

## Cámara
La tecla con el dibujo de la cámara cierra la tapa y desconecta la cámara del USB: con ella cerrada no existe `/dev/video*` y ningún programa la ve. `Shell::vigilarCamara` (`shell/main.cpp`) lo nota y muestra «Cámara activada/desactivada». Solo cuenta la integrada (`removable` = `fixed`).
Probarlo sin la tecla: `echo 0 | sudo tee /sys/bus/usb/devices/3-3/authorized` (y `1` para volver).

## Contraseñas de Bitwarden en cualquier aplicación (`shell/claves.*`, `shell/qml/Claves.qml`)
Meta+Mayús+P abre el panel; la cuenta elegida se teclea en la ventana que estaba activa. La extensión de Zen sigue siendo mejor para webs, porque comprueba la dirección; esto no.
- Usa la CLI oficial (`bitwarden-cli-bin` de AUR; el paquete de Arch cambiaría Node por el 22) con `bw serve --hostname fd+connected://97`: un par de sockets heredado, sin puerto ni archivo. Exige `Host: localhost:8087` aunque no haya puerto.
- Al QML solo llegan nombre, usuario y webs. La contraseña se pide al elegirla y se borra tras teclearla.
- Bloquear es matar `bw`: a los 10 minutos sin uso, al bloquear la pantalla y al suspender.
- Teclea con `org_kde_kwin_fake_input` v6 (`keyboard_keysym`), que KWin concede por `X-KDE-Wayland-Interfaces` en `org.tahoe.shell.desktop`. Comprobarlo: `tahoe-shell --permiso`.
- Solo escribe si el foco vuelve a la misma ventana, y se corta si cambia. Nunca pulsa Intro. Las cuentas con «volver a pedir contraseña maestra» no se escriben.
- `utiles/tahoe-bitwarden`: primer inicio de sesión. Pruebas sin cuenta real: vaultwarden local y `BITWARDENCLI_APPDATA_DIR`.

## Consumo de IA (`utiles/tahoe-consumo`, `shell/qml/Consumo.qml`, `plasmoides/org.tahoe.consumo`)
- En la barra sale lo que queda de la semana en Claude y en Codex. Si a algún límite le queda menos del 10 %, sale ese en rojo. Con un clic o Windows+U se abre el panel.
- `tahoe-consumo` imprime un JSON y no deja nada en marcha. La cuota la dan las propias herramientas: `claude -p /usage` y `codex app-server`. Ninguna de las dos gasta tokens; si `/usage` llegara a gastar, crea `~/.cache/tahoe/claude-parado` y no vuelve a preguntar hasta que se borre.
- Los tokens por día salen de `~/.claude/projects` y `~/.codex/sessions` (también las sesiones comprimidas), así que solo cuentan lo usado en este ordenador. La cuota es de la cuenta entera. Cada respuesta se cuenta una vez por su identificador; lo ya leído queda en `~/.cache/tahoe/consumo.db`.
- Antigravity: los límites salen de `agy usage --json`, con una copia temporal de la sesión que guarda T3 Code (en memoria, se borra al terminar). Hay dos grupos: los anillos son los modelos Gemini y las dos filas de más, los de Claude y GPT. Los tokens salen de las bases SQLite de `~/.t3/userdata/providers/antigravity/*/antigravity-acp/conversations` y de `~/.gemini/antigravity-cli`.
- Anillo grueso: la semana; anillo fino: las 5 horas. La marca roja es lo que quedaría gastando siempre al mismo ritmo. Las ondas son los tokens por día, apilados, y la franja de abajo sigue al día bajo el ratón.

## Calendario (`shell/agenda.*`, `shell/qml/Centro.qml`)
- En el centro de notificaciones (Windows+N o clic en la hora). Lee calendarios por su dirección privada `.ics` (Google, Outlook); es de solo lectura.
- Las direcciones se guardan en `~/.config/tahoe/calendarios.json`, que solo puede leer su dueño: quien tenga una ve la agenda entera. Se descargan cada 15 minutos y la copia sirve sin conexión.
- Cinco minutos antes de cada evento con hora sale un aviso; si lleva un enlace de Teams, Meet, Zoom o Slack, con el botón «Entrar».
- El tiempo (`shell/tiempo.*`, `shell/qml/Meteo.qml`) viene de Open-Meteo, sin cuenta. Se le envía el nombre que se busca y las coordenadas de la ciudad con dos decimales; la ciudad se guarda en `~/.config/tahoe/tiempo.json`. Se pide al abrir el panel, como mucho cada 20 minutos. Al elegir otro día en el calendario, la tarjeta enseña su previsión (16 días).
- `TAHOE_PRUEBAS=1` permite direcciones `file://`.

## Alarmas (`shell/alarmas.*`, `shell/qml/Alarmas.qml`, `shell/qml/Timbre.qml`)
- En el centro de notificaciones, bajo el calendario. Sin días marcados suenan una vez. Se guardan en `~/.config/tahoe/alarmas.json`.
- Suenan aunque la pantalla esté bloqueada (se paran desde ella: `acceso/bloqueo/.../Alarma.qml`) y con No molestar. Si el sonido está quitado o por debajo del 70 %, se sube al 70 % y al parar vuelve a como estaba.
- Con el portátil suspendido lo despierta `/usr/local/bin/tahoe-despertar` (`sistema/despertar.c`), que solo espera a una hora y lleva el permiso `cap_wake_alarm`. No se da a la sesión entera porque rompe `bwrap`. Apagado no puede sonar: al encender avisa de la alarma perdida.
- Desde 90 segundos antes, y mientras suena, no se deja suspender.
- Si nadie la para, calla a los diez minutos; con la tapa cerrada vuelve a suspenderse. «Posponer» son nueve minutos.
- El sonido lo crea `utiles/sonido-alarma.py`.

## AirPods (`shell/airpods.*`, `shell/qml/Auriculares.qml`)
Al abrir la tapa cerca del portátil se conectan solos y sale una tarjeta con la batería del izquierdo, el derecho y la caja; al cerrarla se va. Conectados, la batería está también en el Centro de control; y fuera de la caja, en la barra, al lado de la del portátil (la del que antes se va a acabar; al pulsar, los tres).
- La primera vez: caja abierta al lado del portátil, botón de atrás pulsado hasta que la luz parpadee en blanco, y «Conectar» en la tarjeta.
- La tapa y los niveles vienen en los anuncios Bluetooth de la caja. Los vigila BlueZ con `AdvertisementMonitor`, sin buscar todo el rato; necesita `Experimental = true` en `/etc/bluetooth/main.conf`.
- Conectados se abre su canal propio (L2CAP 0x1001): da la batería al 1 %, dice si están puestos (entonces el sonido va a ellos) y entrega las claves con las que se reconoce esa caja y no la de otra persona. Se guardan en `~/.config/tahoe/airpods.json`, solo legible por el usuario.
- Al quitarse uno se pausa lo que esté sonando por ellos, y sigue al volver a ponérselo. Al desconectarse se olvida.
- `TAHOE_AIRPODS_ZOCALO` cambia ese canal por un zócalo local, para probar sin AirPods.

Control de ruido: orden 0x09, ajuste 0x0d (1 normal, 2 cancelación, 3 transparencia, 4 adaptativo); el selector sale en el Centro de control si los auriculares dicen en qué modo están. Aviso de batería al 20 % y al 10 % del que se esté usando.

## Centro de control (`shell/qml/Control.qml`)
Las cápsulas con flecha abren una lista: redes wifi, dispositivos Bluetooth (conectar, desconectar y enlazar otros) y el mezclador. Bajo el volumen están las salidas (un toque y cambia); el mezclador da a cada aplicación su volumen, la silencia al pulsar su icono y elige el micrófono. Bluetooth solo busca aparatos nuevos si se le pide, porque buscar corta el sonido inalámbrico.

## Capturas (`shell/capturas.*`, `shell/qml/Captura.qml`, `shell/qml/Miniatura.qml`)
Impr Pant o Meta+Mayús+S congelan la pantalla (`org.kde.KWin.ScreenShot2`, permiso `X-KDE-DBUS-Restricted-Interfaces` en `org.tahoe.shell.desktop`): arrastrar una zona, pulsar una ventana, Intro para todo, Esc para dejarlo. Mayús+Impr Pant captura entera la pantalla del ratón. Siempre se copia y nunca se guarda sola: el PNG vive en `/run/user/1000/tahoe-capturas` (memoria, los 8 últimos) para la miniatura, que se puede arrastrar, editar (Spectacle) o guardar en `Imágenes/Capturas`.

## Historial del portapapeles (`shell/copias.*`, `shell/qml/Copias.qml`)
Meta+V. Guarda textos, imágenes y archivos (120, de ellos 30 imágenes, más lo fijado) en `~/.local/share/tahoe/copias`, solo legible por el usuario pero sin cifrar aparte del disco. Lo que lleve `x-kde-passwordManagerHint` no entra; una contraseña copiada desde un programa que no lo marque, sí. Al elegir pega con Ctrl+V, o Ctrl+Mayús+V si la ventana es una terminal.

## Suspensión
- `sistema/sin-chip-bios.conf` quita el acceso al chip de la BIOS (`spi_intel_pci`): al despertar se quedaba 5 s esperando.
- `sistema/lector-sd` descarga el lector de tarjetas antes de dormir y apaga la vigilancia de avisos del núcleo; sin eso la suspensión se cancelaba.
- Al despertar con la tapa abierta, `tahoe-shell` insiste hasta que KWin enciende la pantalla (`Alarmas::dormir`).

## Varios monitores
- `Shell::igualarMonitores`: al conectar uno se le pone el fondo de la principal (y lo sigue, salvo que se le elija otro a mano) y la barra de arriba, sin bandeja del sistema. No añadir la bandeja: activaría los avisos de KDE.
- El dock, los avisos, la alarma y el indicador de volumen van en la principal según KWin (`shell/principal.h`) y se rehacen cuando vuelve una pantalla. Los paneles se abren en el monitor donde se pincha.

## Cámara (`camara/`)
- Vista previa, fotos (`Imágenes/Cámara`), vídeo (`Vídeos/Cámara`) y ajustes. Usa la webcam del equipo; para elegir otra, `TAHOE_CAMARA=/dev/video2 tahoe-camara`.
- El brillo, la exposición, los blancos y el enfoque se cambian en la propia cámara (V4L2) y solo salen los que ella admite. El zoom y el blanco y negro los hace la aplicación.
- Si otro programa presta una cámara virtual, su servicio de D-Bus puede llevar los ajustes: se escribe su nombre en `~/.config/tahoe/camara-externa`. Tiene que ofrecer en `/Camara`, con la interfaz `<nombre>.Camara`, los métodos `Estado` y `Ajustar` y la señal `Cambia`, todos con texto JSON. Mientras diga que está conectada, manda sobre la webcam.
