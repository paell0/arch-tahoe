import QtQuick
GridView {
    id: g
    required property var v
    required property var carpeta
    readonly property int lado: v.lado
    readonly property int columnas: Math.max(1, Math.floor((width - 24) / (lado + 52)))
    clip: true; model: carpeta; boundsBehavior: Flickable.StopAtBounds; interactive: false
    leftMargin: 12; rightMargin: 12; topMargin: 66; bottomMargin: 16
    cellWidth: Math.floor((width - 24) / columnas); cellHeight: lado + 62
    keyNavigationEnabled: false
    currentIndex: -1
    function paso(tecla) { return tecla === Qt.Key_Left ? -1 : tecla === Qt.Key_Right ? 1 : tecla === Qt.Key_Up ? -columnas : columnas }
    function ver(i) { positionViewAtIndex(i, GridView.Contain); if (contentY < cellHeight * Math.floor(i / columnas) && false) return
        const y = Math.floor(i / columnas) * cellHeight; if (y < contentY + 66) contentY = Math.max(-topMargin, y - 66) }
    function pagina() { return columnas * Math.max(1, Math.floor((height - 80) / cellHeight)) }
    WheelHandler { onWheel: e => { const p = e.pixelDelta.y || e.angleDelta.y / 120 * 90; g.contentY = Math.max(-g.topMargin, Math.min(Math.max(-g.topMargin, g.contentHeight - g.height + g.bottomMargin), g.contentY - p)) } }
    Fondo { parent: g; z: -1; v: g.v; carpeta: g.carpeta; flick: g
        filasEn: (x, y, w, h) => { const l = []; const c0 = Math.max(0, Math.floor(x / g.cellWidth)), c1 = Math.min(g.columnas - 1, Math.floor((x + w) / g.cellWidth))
            for (let f = Math.max(0, Math.floor(y / g.cellHeight)); f <= Math.floor((y + h) / g.cellHeight); f++) for (let c = c0; c <= c1; c++) if (f * g.columnas + c < g.count) l.push(f * g.columnas + c); return l } }
    delegate: Item {
        id: d
        required property int index
        required property string nombre
        required property string icono
        required property string mini
        required property url url
        required property bool carpeta
        required property bool elegido
        required property bool oculto
        width: g.cellWidth; height: g.cellHeight
        Component.onCompleted: g.carpeta.pedirMini(index)
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 6; spacing: 4
            Item {
                id: marco
                anchors.horizontalCenter: parent.horizontalCenter; width: g.lado + 12; height: g.lado + 12
                Rectangle { anchors.fill: parent; radius: 10; color: a.sobre ? Qt.alpha(Tema.azul, .3) : d.elegido ? Tema.marcado : "transparent" }
                Icono { anchors.centerIn: parent; width: g.lado; height: g.lado; icono: d.icono; mini: d.mini; atenuado: d.oculto }
            }
            Nombre { id: nom; width: g.cellWidth - 8; v: g.v; url: d.url; nombre: d.nombre; elegido: d.elegido }
        }
        Agarre { id: a; z: -1; x: (parent.width - width) / 2; width: Math.max(marco.width, 96); height: marco.height + 40; v: g.v; carpeta: g.carpeta; fila: d.index; url: d.url; esCarpeta: d.carpeta; imagen: marco }
    }
}
