import QtQuick
// Ratón sobre un archivo: elegir, abrir, arrastrar, menú y, si es carpeta, recibir lo que se suelte
Item {
    id: a
    required property var v
    required property var carpeta
    required property int fila
    required property url url
    required property bool esCarpeta
    property Item imagen: null
    readonly property alias sobre: da.containsDrag
    signal elegidoAqui()
    DropArea { id: da; anchors.fill: parent; enabled: a.esCarpeta && !m.drag.active; keys: ["text/uri-list"]; onDropped: e => { e.accept(Qt.CopyAction); fs.soltar(e.urls, a.url) } }
    Item { id: fantasma
        Drag.active: m.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.hotSpot: Qt.point(20, 20)
    }
    MouseArea {
        id: m
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        drag.target: pressedButtons & Qt.LeftButton ? fantasma : null
        drag.threshold: 8
        property bool pendiente: false
        // Botón central o Ctrl+doble clic: en otra pestaña
        onClicked: e => { if (e.button === Qt.MiddleButton && a.esCarpeta) a.v.ventana.nuevaPestana(a.url, [], true) }
        onPressed: e => {
            if (e.button === Qt.MiddleButton) return
            a.v.enfocar(); a.v.actual = a.fila; a.elegidoAqui()
            const ya = a.carpeta.elegidos.some(u => u.toString() === a.url.toString())
            pendiente = false
            if (e.modifiers & Qt.ControlModifier) a.carpeta.elegir(a.fila, 1)
            else if (e.modifiers & Qt.ShiftModifier) a.carpeta.elegir(a.fila, 2)
            else if (ya) pendiente = e.button === Qt.LeftButton // puede ser el comienzo de un arrastre de varios
            else a.carpeta.elegir(a.fila, 0)
            if (e.button === Qt.RightButton) { fs.menu(a.carpeta.elegidos, a.carpeta.url, a.v.ventana, mapToItem(null, e.x, e.y)); return }
            fantasma.Drag.mimeData = { "text/uri-list": a.carpeta.elegidos.map(u => u.toString()).join("\r\n") + "\r\n" }
            if (a.imagen) a.imagen.grabToImage(r => fantasma.Drag.imageSource = r.url)
        }
        onReleased: { if (pendiente && !drag.active) a.carpeta.elegir(a.fila, 0); fantasma.x = 0; fantasma.y = 0 }
        onDoubleClicked: e => { if (e.button === Qt.LeftButton && a.esCarpeta && e.modifiers & Qt.ControlModifier) a.v.ventana.nuevaPestana(a.url)
            else if (e.button === Qt.LeftButton && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) a.v.abrir([a.url], a.esCarpeta) }
    }
}
