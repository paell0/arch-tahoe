import QtQuick
import Tahoe
import org.kde.kirigami as Kirigami

// Una notificación, para el emergente y para el panel
Item {
    id: a
    property var dato
    property alias encima: h.hovered
    readonly property bool esModulo: true
    readonly property real radio: 22
    readonly property var botones: JSON.parse(dato?.acciones || "[]")
    signal pulsado(); signal cerrado(); signal accion(string nombre)
    height: Math.max(64, col.height + 24)
    Cristal { anchors.fill: parent; radio: a.radio; tinte: Qt.rgba(.97, .97, .99, .62) }
    HoverHandler { id: h }
    // Arrastrar a la derecha la quita
    property real corrido: 0
    transform: Translate { x: a.corrido }
    opacity: 1 - Math.min(.7, corrido / width)
    onCorridoChanged: movido()
    signal movido()
    NumberAnimation { id: vuelve; target: a; property: "corrido"; to: 0; duration: 160; easing.type: Easing.OutCubic }
    function soltar() { if (corrido > 90) cerrado(); else vuelve.restart() }
    MouseArea { anchors.fill: parent; preventStealing: tirando
        property real x0; property bool tirando: false
        onPressed: e => { x0 = mapToItem(a.parent, e.x, 0).x; tirando = false }
        onPositionChanged: e => { const d = mapToItem(a.parent, e.x, 0).x - x0; if (d > 8) tirando = true; if (tirando) a.corrido = Math.max(0, d) }
        onCanceled: vuelve.restart()
        onReleased: if (tirando) a.soltar()
        onClicked: if (!tirando) a.pulsado() }
    Kirigami.Icon { x: 12; y: 13; width: 38; height: 38; source: a.dato?.icono; roundToIconSize: false }
    Column {
        id: col
        x: 60; y: 12; width: parent.width - 76; spacing: 1
        Item { width: parent.width; height: 17
            Text { width: parent.width - 44; elide: Text.ElideRight; textFormat: Text.PlainText; text: a.dato?.titulo ?? ""; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Text { anchors.right: parent.right; y: 1; text: a.dato?.hora ?? ""; font.pixelSize: 11; color: Tema.tenue } }
        Text { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; textFormat: Text.PlainText; text: a.dato?.texto ?? ""; font.pixelSize: 13; color: Tema.tinta }
        Row {
            visible: a.botones.length > 0; spacing: 6; topPadding: 6
            Repeater { model: a.botones.slice(0, 3)
                Rectangle { required property var modelData; width: Math.min(130, tb.implicitWidth + 22); height: 26; radius: 13; color: Tema.velo(mb.containsMouse ? .16 : .09)
                    Text { id: tb; anchors.centerIn: parent; width: Math.min(implicitWidth, 112); elide: Text.ElideRight; textFormat: Text.PlainText; text: parent.modelData[1] ?? ""; font { pixelSize: 12; weight: Font.Medium } color: Tema.tinta }
                    MouseArea { id: mb; anchors.fill: parent; hoverEnabled: true; onClicked: a.accion(parent.modelData[0]) } } }
        }
    }
    Rectangle { // cerrar: al pasar el ratón, y siempre en los errores, que no se van solos
        visible: a.encima || a.dato?.critico === true; x: 3; y: 3; width: 22; height: 22; radius: 11; color: Tema.boton; border { width: 1; color: Tema.velo(.14) }
        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 10; color: Tema.tinta }
        MouseArea { anchors { fill: parent; margins: -6 } onClicked: a.cerrado() }
    }
}
