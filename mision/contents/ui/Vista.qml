import QtQuick
import org.kde.kwin

FocusScope {
    id: v
    required property var ef
    readonly property var pantalla: SceneView.screen
    readonly property var geo: pantalla.geometry
    readonly property var actual: Workspace.currentDesktopForScreen ? (Workspace.currentDesktop, Workspace.currentDesktopForScreen(pantalla)) : Workspace.currentDesktop
    readonly property int indice: Math.max(0, Workspace.desktops.indexOf(actual))
    readonly property real a: ef.avance
    property var arrastrada: null     // ventana que se está llevando a otro espacio
    focus: true
    Keys.onEscapePressed: ef.cerrar()
    Keys.onReturnPressed: ef.cerrar()
    Keys.onLeftPressed: ir(indice - 1)
    Keys.onRightPressed: ir(indice + 1)
    function ir(i) { if (i >= 0 && i < Workspace.desktops.length) Workspace.setCurrentDesktopForScreen(Workspace.desktops[i], pantalla) }

    // posición continua entre espacios
    property real pos: indice
    property bool listo: false
    Component.onCompleted: { pos = Qt.binding(() => indice); listo = true }
    Behavior on pos { enabled: v.listo; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    property real dedo: ef.lateral
    Behavior on dedo { enabled: ef.lateral === 0; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    readonly property real donde: Math.max(-.12, Math.min(Workspace.desktops.length - .88, pos + dedo))

    WindowModel { id: todas }

    Rectangle { anchors.fill: parent; color: "black" }
    Repeater {
        model: Workspace.desktops
        Loader {
            required property var modelData
            required property int index
            width: v.width; height: v.height
            x: (index - v.donde) * (v.width + 24)
            active: Math.abs(index - v.donde) < 1.3
            visible: Math.abs(index - v.donde) < 1.02
            sourceComponent: Espacio { vista: v; ventanas: todas; espacio: modelData; esActual: index === v.indice }
        }
    }

    Franja { id: franja; vista: v; ventanas: todas; visible: ef.modo === "todo" }

    // El Dock se queda en su sitio; la barra de arriba deja paso a la franja de espacios
    Repeater {
        model: WindowFilterModel { windowModel: todas; screenName: v.pantalla.name; windowType: WindowFilterModel.Dock }
        Item {
            id: fijo
            required property var window
            readonly property bool barra: window.y - v.geo.y < 5 && window.height < 100
            x: window.x - v.geo.x; y: window.y - v.geo.y; width: window.width; height: window.height
            visible: !window.hidden
            opacity: barra && ef.modo === "todo" ? 1 - Math.min(1, v.a * 2) : 1
            Rectangle { // las miniaturas no llevan el cristal de KWin: lámina propia detrás del Dock
                visible: !fijo.barra && ef.anchoDock > 0
                width: ef.anchoDock; height: 72; radius: 24
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                color: ef.oscuro ? Qt.rgba(.13, .13, .14, .8) : Qt.rgba(.86, .86, .88, .72); border { width: 1; color: Qt.rgba(1, 1, 1, ef.oscuro ? .18 : .5) }
            }
            WindowThumbnail { anchors.fill: parent; wId: fijo.window.internalId }
        }
    }
    readonly property bool franjaAbierta: franja.abierta
    function resaltar(p) { franja.apuntado = p ? franja.quien(p) : -1 }
    function soltarEn(w, p) { return franja.soltar(w, p) }
}
