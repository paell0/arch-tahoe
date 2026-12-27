import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
// Cápsula flotante con uno o varios botones: [{icono, activo, marcado, ayuda, hacer}]
Item {
    id: c
    property var botones: []
    implicitHeight: 36; implicitWidth: Math.max(36, fila.implicitWidth + 6)
    RectangularShadow { anchors.fill: f; radius: 18; blur: 14; offset.y: 3; color: Qt.rgba(0, 0, 0, Tema.oscuro ? .35 : .13) }
    Rectangle { id: f; anchors.fill: parent; radius: 18; color: Tema.capsula; border { width: 1; color: Tema.linea } }
    Row {
        id: fila
        anchors.centerIn: parent
        Repeater {
            model: c.botones
            Item {
                id: b
                required property var modelData
                readonly property bool vivo: modelData.activo !== false
                width: c.botones.length > 1 ? 34 : 30; height: 30
                Rectangle { anchors.fill: parent; radius: 15; color: b.modelData.marcado ? Tema.marcado : m.containsMouse && b.vivo ? Tema.encima : "transparent" }
                Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: b.modelData.icono; isMask: true; color: Tema.tinta; opacity: b.vivo ? .85 : .28 }
                MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; enabled: b.vivo; onClicked: b.modelData.hacer(b) }
            }
        }
    }
}
