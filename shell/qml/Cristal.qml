import QtQuick
import Tahoe
// Lámina de cristal. Con el efecto tahoe_cristal, KWin pone la refracción, el canto y la sombra, y aquí
// solo queda el tinte. Sin él, KWin desenfoca y el brillo se imita con degradados.
Item {
    id: c
    property real radio: 26
    property color tinte: Qt.rgba(1, 1, 1, .26)
    // En modo oscuro el mismo cristal se tiñe de negro
    readonly property color t: Tema.oscuro ? Qt.rgba(.07, .07, .08, tinte.a < .4 ? .5 : Math.min(.92, tinte.a)) : tinte
    readonly property real brillo: Tema.oscuro ? .35 : 1
    Rectangle { anchors.fill: parent; radius: c.radio; color: shell.liquido ? Qt.rgba(c.t.r, c.t.g, c.t.b, c.t.a * (c.tinte.a < .4 ? .55 : .8)) : c.t }
    Item {
        anchors.fill: parent; visible: !shell.liquido
        Rectangle {
            anchors.fill: parent; radius: c.radio
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .22 * c.brillo) }
                GradientStop { position: .35; color: Qt.rgba(1, 1, 1, .02 * c.brillo) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, .12 * c.brillo) }
            }
        }
        Rectangle { anchors.fill: parent; radius: c.radio; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, .5 * c.brillo) } }
        Rectangle { anchors { fill: parent; margins: 1 } radius: c.radio - 1; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, .14 * c.brillo) } }
    }
}
