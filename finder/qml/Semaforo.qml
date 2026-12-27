import QtQuick
import QtQuick.Window
// Cerrar, minimizar y ampliar
Row {
    id: r
    required property Window ventana
    spacing: 9
    HoverHandler { id: h }
    Repeater {
        model: ["#ff5f57", "#febc2e", "#28c840"]
        Rectangle {
            id: b
            required property string modelData
            required property int index
            width: 14; height: 14; radius: 7
            readonly property bool viva: r.ventana.active || h.hovered
            color: !viva ? (Tema.oscuro ? "#55555a" : "#d0d0d4") : m.pressed ? Qt.darker(modelData, 1.25) : modelData
            border { width: 1; color: Qt.rgba(0, 0, 0, .1) }
            Canvas {
                anchors.fill: parent; visible: h.hovered
                onPaint: {
                    const c = getContext("2d"); c.reset(); c.translate(7, 7); c.strokeStyle = c.fillStyle = "rgba(0,0,0,.6)"; c.lineWidth = 1.5; c.lineCap = "round"; c.beginPath()
                    if (b.index === 0) { c.moveTo(-2.6, -2.6); c.lineTo(2.6, 2.6); c.moveTo(2.6, -2.6); c.lineTo(-2.6, 2.6); c.stroke() }
                    else if (b.index === 1) { c.moveTo(-3.5, 0); c.lineTo(3.5, 0); c.stroke() }
                    else { c.moveTo(-3.4, -3.4); c.lineTo(1.6, -3.4); c.lineTo(-3.4, 1.6); c.closePath(); c.moveTo(3.4, 3.4); c.lineTo(-1.6, 3.4); c.lineTo(3.4, -1.6); c.closePath(); c.fill() }
                }
            }
            MouseArea { id: m; anchors { fill: parent; margins: -3 }
                onClicked: b.index === 0 ? r.ventana.close() : b.index === 1 ? r.ventana.showMinimized() : r.ventana.ampliar() }
        }
    }
}
