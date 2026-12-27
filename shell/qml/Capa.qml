import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

// Capa transparente a pantalla completa con una lámina de cristal dentro.
// Un clic fuera de la lámina, o Esc, la cierra.
Window {
    id: v
    required property Item lamina
    default property alias contenido: raiz.data
    color: "transparent"
    width: Screen.width; height: Screen.height
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.wantsToBeOnActiveScreen: true // se abre en el monitor donde se ha pinchado
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    function cerrar() { visible = false }
    function cristal() { if (visible) shell.cristal(v, lamina.x, lamina.y, lamina.width, lamina.height, lamina.radio) }
    onVisibleChanged: Qt.callLater(cristal)
    onHeightChanged: Qt.callLater(cristal)
    Connections {
        target: v.lamina
        function onXChanged() { Qt.callLater(v.cristal) }
        function onYChanged() { Qt.callLater(v.cristal) }
        function onWidthChanged() { Qt.callLater(v.cristal) }
        function onHeightChanged() { Qt.callLater(v.cristal) }
    }
    Item {
        id: raiz
        anchors.fill: parent
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: v.cerrar() }
        // lo que caiga en la lámina, fuera de sus botones, no cierra
        MouseArea { x: v.lamina.x; y: v.lamina.y; width: v.lamina.width; height: v.lamina.height; acceptedButtons: Qt.AllButtons }
    }
}
