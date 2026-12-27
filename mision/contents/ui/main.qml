import QtQuick
import org.kde.kwin

// Mission Control, App Exposé y los gestos del trackpad.
// «avance» va de 0 (escritorio normal) a 1 (abierto) y sigue a los dedos mientras dura el gesto.
SceneEffect {
    id: raiz
    readonly property var ef: raiz
    property real avance: 0
    property string modo: "todo"      // "todo" = Mission Control, "app" = ventanas de la app activa
    property string clase: ""
    property bool conDedos: false
    property real lateral: 0          // deslizamiento entre espacios con Mission Control abierto

    delegate: Vista { ef: raiz }

    NumberAnimation {
        id: anim
        target: ef; property: "avance"
        onFinished: if (ef.avance === 0) ef.visible = false
    }
    function animar(a) {
        conDedos = false
        anim.stop()
        anim.to = a
        anim.duration = Math.max(90, 330 * Math.abs(a - avance))
        anim.easing.type = Easing.OutCubic
        anim.start()
    }
    function preparar(m) {
        if (visible) return modo === m
        if (m === "app") {
            const v = Workspace.activeWindow
            if (!v || !v.normalWindow) return false
            clase = v.resourceClass
        }
        modo = m; avance = 0; lateral = 0; visible = true
        return true
    }
    function abrir(m) { if (preparar(m)) animar(1) }
    function cerrar() { if (visible) animar(0) }
    function alternar(m) { visible && anim.to !== 0 ? cerrar() : abrir(m) }

    // Al bloquear la pantalla se cierra sin animación
    Connections {
        target: Workspace
        function onWindowAdded(w) { if (ef.visible && (w.lockScreen || String(w.resourceClass).startsWith("kscreenlocker"))) { anim.stop(); ef.avance = 0; ef.visible = false } }
    }
    // Un gesto: sigue a los dedos y al soltar termina o vuelve atrás
    component Vertical: SwipeGestureHandler {
        id: g
        property string abre: ""
        property real hasta: 0
        property bool cerrando: false
        property bool mio: false
        onProgressChanged: {
            if (progress <= 0) return
            if (!mio) {
                if (ef.visible && !ef.conDedos) {
                    // el gesto contrario cierra lo que esté abierto
                    if ((ef.modo === "todo") === (direction === SwipeGestureHandler.Direction.Up)) return
                    cerrando = true
                } else if (!ef.visible) {
                    if (!ef.preparar(abre)) return
                    cerrando = false
                } else return
                anim.stop(); mio = true; ef.conDedos = true
            }
            hasta = progress
            ef.avance = cerrando ? 1 - progress : progress
        }
        onActivated: soltar(true)
        onCancelled: soltar(hasta > .22)
        function soltar(si) { if (mio) { mio = false; hasta = 0; ef.animar(si !== cerrando ? 1 : 0) } }
    }
    Vertical { direction: SwipeGestureHandler.Direction.Up; fingerCount: 3; abre: "todo" }
    Vertical { direction: SwipeGestureHandler.Direction.Up; fingerCount: 4; abre: "todo" }
    Vertical { direction: SwipeGestureHandler.Direction.Down; fingerCount: 3; abre: "app" }
    Vertical { direction: SwipeGestureHandler.Direction.Down; fingerCount: 4; abre: "app" }

    // De lado, KWin ya cambia de espacio; aquí solo se acompaña el movimiento si Mission Control está abierto
    component Lateral: SwipeGestureHandler {
        property int signo: 1
        onProgressChanged: if (ef.visible && ef.modo === "todo") ef.lateral = signo * progress
        onActivated: ef.lateral = 0
        onCancelled: ef.lateral = 0
    }
    Lateral { direction: SwipeGestureHandler.Direction.Left; fingerCount: 3; signo: 1 }
    Lateral { direction: SwipeGestureHandler.Direction.Left; fingerCount: 4; signo: 1 }
    Lateral { direction: SwipeGestureHandler.Direction.Right; fingerCount: 3; signo: -1 }
    Lateral { direction: SwipeGestureHandler.Direction.Right; fingerCount: 4; signo: -1 }

    // Pellizcar abre Apps; separar los dedos enseña el escritorio. Cada uno deshace el otro.
    component AlShell: DBusCall { service: "org.tahoe.Shell"; path: "/Shell"; dbusInterface: "org.tahoe.Shell" }
    AlShell { id: juntar; method: "juntar" }
    AlShell { id: separar; method: "separar" }
    property real anchoDock: 0
    AlShell { id: medir; method: "anchoDock"; onFinished: r => ef.anchoDock = r[0] }
    property bool oscuro: false
    AlShell { id: modo_; method: "modoOscuro"; onFinished: r => ef.oscuro = r[0] }
    onVisibleChanged: if (visible) { medir.call(); modo_.call() }
    component Pellizco: PinchGestureHandler {
        onActivated: {
            if (ef.visible) { ef.cerrar(); return }
            (direction === PinchGestureHandler.Direction.Contracting ? juntar : separar).call()
        }
    }
    Pellizco { direction: PinchGestureHandler.Direction.Contracting; fingerCount: 4 }
    Pellizco { direction: PinchGestureHandler.Direction.Contracting; fingerCount: 5 }
    Pellizco { direction: PinchGestureHandler.Direction.Expanding; fingerCount: 4 }
    Pellizco { direction: PinchGestureHandler.Direction.Expanding; fingerCount: 5 }

    ShortcutHandler { name: "Tahoe Mission Control"; text: "Mission Control"; sequence: "Meta+W"; onActivated: ef.alternar("todo") }
    ShortcutHandler { name: "Tahoe App Expose"; text: "Ventanas de la app"; sequence: "Meta+Shift+W"; onActivated: ef.alternar("app") }
}
