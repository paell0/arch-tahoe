import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell

// Volumen, brillo y avisos cortos del teclado (micrófono, trackpad…): cápsula de cristal bajo la barra.
Window {
    id: v
    property bool apartado: false          // con el Centro de control abierto no hace falta
    property string tipo: ""               // "sonido", "pantalla", "teclado" u "otro"
    property string titulo; property string icono; property string iconoMax
    property bool barra: false
    property real valor: 0
    readonly property int hueco: visible ? lamina.height + 10 : 0
    signal movido(string tipo, real x)

    visible: false
    color: "transparent"
    width: 324; height: 90
    title: "Indicador"
    readonly property bool debeVerse: false
    LayerShell.Window.scope: "indicador"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.top: 30
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    function progreso(ic, n, max, texto) {
        const t = /^audio-volume/.test(ic) ? "sonido" : /keyboard/.test(ic) ? "teclado" : /brightness/.test(ic) ? "pantalla" : "otro"
        poner(t, texto || ({ sonido: "Sonido", teclado: "Luz del teclado", pantalla: "Pantalla" })[t] || (/microphone/.test(ic) ? "Micrófono" : ""),
              t === "sonido" ? "audio-volume-low-symbolic" : t === "pantalla" ? "low-brightness" : t === "teclado" ? "keyboard-brightness-symbolic" : /touchpad/.test(ic) ? "input-touchpad-symbolic" : ic,
              t === "sonido" ? "audio-volume-high-symbolic" : t === "pantalla" ? "high-brightness" : "", true, max > 0 ? Math.min(1, n / 100) : 0)
    }
    function aviso(ic, texto) {
        if (ic === "audio-volume-muted") poner("sonido", "Sonido silenciado", "audio-volume-muted-symbolic", "audio-volume-high-symbolic", true, 0)
        else poner("otro", texto, /touchpad/.test(ic) ? "input-touchpad-symbolic" : ic, "", false, 0)
    }
    function poner(t, ti, ic, mx, b, x) {
        if (apartado || (!b && ti === "")) return
        suave.enabled = visible && tipo === t
        tipo = t; titulo = ti; icono = ic; iconoMax = mx; barra = b; valor = x
        visible = true; fin.restart(); Qt.callLater(cristal)
    }
    function cristal() { if (visible) { shell.cristal(v, lamina.x, lamina.y, lamina.width, lamina.height, lamina.radio); shell.raton(v, lamina.x, lamina.y, lamina.width, lamina.height) } }
    onVisibleChanged: Qt.callLater(cristal)
    onApartadoChanged: if (apartado) visible = false
    Timer { id: fin; interval: 1700; onTriggered: encima.hovered || arrastre.pressed ? restart() : v.visible = false }

    Cristal {
        id: lamina
        x: 12; y: 10; width: 300; height: v.barra ? 62 : 48; radio: 24; tinte: Qt.rgba(.97, .97, .99, .62)
        onHeightChanged: Qt.callLater(v.cristal)
        HoverHandler { id: encima }
        Item {
            anchors.fill: parent; visible: !v.barra
            Kirigami.Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; source: v.icono; isMask: true; color: Tema.tinta }
            Text { x: 48; width: parent.width - 64; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.titulo; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
        }
        Item {
            anchors.fill: parent; visible: v.barra
            Text { x: 18; y: 10; width: parent.width - 36; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.titulo; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Kirigami.Icon { x: 17; y: 34; width: 17; height: 17; source: v.icono; isMask: true; color: Tema.tinta }
            Kirigami.Icon { x: parent.width - 34; y: 34; width: 17; height: 17; visible: v.iconoMax !== ""; source: v.iconoMax; isMask: true; color: Tema.tinta }
            Item {
                id: pista
                x: 44; y: 32; width: parent.width - (v.iconoMax === "" ? 62 : 88); height: 21
                property real n: v.valor
                Behavior on n { id: suave; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Tema.velo(.16) }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(pista.n > 0 ? 6 : 0, parent.width * pista.n); height: 6; radius: 3; color: Tema.tinta }
                MouseArea {
                    id: arrastre
                    anchors.fill: parent; enabled: v.tipo === "sonido" || v.tipo === "pantalla"
                    function mover(m) { const x = Math.max(0, Math.min(1, m.x / width)); v.valor = x; v.movido(v.tipo, x); fin.restart() }
                    onPressed: m => mover(m)
                    onPositionChanged: m => mover(m)
                }
            }
        }
    }
}
