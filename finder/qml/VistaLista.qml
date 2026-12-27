import QtQuick
Item {
    id: l
    required property var v
    required property var carpeta
    readonly property var anchos: [Math.max(180, width - 24 - (width > 560 ? 180 : 0) - 90 - (width > 700 ? 170 : 0)), width > 560 ? 180 : 0, 90, width > 700 ? 170 : 0]
    function paso(t) { return t === Qt.Key_Up ? -1 : t === Qt.Key_Down ? 1 : 0 }
    function ver(i) { lista.positionViewAtIndex(i, ListView.Contain) }
    function pagina() { return Math.floor(lista.height / 26) }
    Row {
        x: 12; y: 62; height: 26
        Repeater {
            model: ["Nombre", "Fecha de modificación", "Tamaño", "Clase"]
            Item {
                id: c
                required property string modelData
                required property int index
                readonly property bool es: l.carpeta.orden === index
                width: l.anchos[index]; height: 26; visible: width > 0
                Text { id: tt; x: c.index === 0 ? 30 : 8; anchors.verticalCenter: parent.verticalCenter; text: c.modelData; color: c.es ? Tema.tinta : Tema.tenue; font { pixelSize: 12; weight: c.es ? Font.DemiBold : Font.Normal } }
                Text { visible: c.es; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: l.carpeta.ascendente ? "⌃" : "⌄"; color: Tema.tenue; font.pixelSize: 11 }
                Rectangle { visible: c.index > 0; width: 1; height: 14; anchors.verticalCenter: parent.verticalCenter; color: Tema.linea }
                MouseArea { anchors.fill: parent; onClicked: l.carpeta.ordenar(c.index, c.es ? !l.carpeta.ascendente : c.index === 0 || c.index === 3) }
            }
        }
    }
    Rectangle { x: 12; y: 88; width: parent.width - 24; height: 1; color: Tema.linea }
    ListView {
        id: lista
        anchors { fill: parent; topMargin: 90 } clip: true; model: l.carpeta; interactive: false; boundsBehavior: Flickable.StopAtBounds; currentIndex: -1
        topMargin: 3; bottomMargin: 12
        WheelHandler { onWheel: e => { const p = e.pixelDelta.y || e.angleDelta.y / 120 * 78; lista.contentY = Math.max(-3, Math.min(Math.max(-3, lista.contentHeight - lista.height + 12), lista.contentY - p)) } }
        Fondo { parent: lista; z: -1; v: l.v; carpeta: l.carpeta; flick: lista
            filasEn: (x, y, w, h) => { const s = []; for (let f = Math.max(0, Math.floor(y / 26)); f <= Math.floor((y + h) / 26) && f < lista.count; f++) s.push(f); return s } }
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
            required property string fecha
            required property string tamano
            required property string tipo
            readonly property bool azul: elegido && l.v.active
            width: lista.width; height: 26
            Component.onCompleted: l.carpeta.pedirMini(index)
            Rectangle { anchors { fill: parent; leftMargin: 12; rightMargin: 12 } radius: 7; color: a.sobre ? Qt.alpha(Tema.azul, .3) : d.elegido ? (d.azul ? Tema.azul : Tema.marcado) : d.index % 2 ? Tema.franja : "transparent" }
            Agarre { id: a; anchors.fill: parent; v: l.v; carpeta: l.carpeta; fila: d.index; url: d.url; esCarpeta: d.carpeta; imagen: ic }
            Icono { id: ic; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; icono: d.icono; mini: d.mini; atenuado: d.oculto }
            Nombre { x: 42; width: l.anchos[0] - 38; height: parent.height; v: l.v; url: d.url; nombre: d.nombre; centrado: false; lineas: 1; tinta: d.azul ? "white" : Tema.tinta }
            Repeater { model: [d.fecha, d.tamano, d.tipo]
                Text { required property string modelData; required property int index
                    visible: l.anchos[index + 1] > 0; x: 12 + l.anchos.slice(0, index + 1).reduce((s, n) => s + n, 0) + 8; width: l.anchos[index + 1] - 16; anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: index === 1 ? Text.AlignRight : Text.AlignLeft
                    text: modelData; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 13; color: d.azul ? Qt.rgba(1, 1, 1, .85) : Tema.tenue } }
        }
    }
}
