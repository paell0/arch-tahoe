import QtQuick
Item {
    id: i
    property string texto
    property bool puesto
    signal cambiar(bool si)
    width: parent?.width ?? 0; height: 34
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox; Accessible.name: texto; Accessible.checked: puesto; Accessible.onPressAction: cambiar(!puesto)
    Keys.onSpacePressed: cambiar(!puesto)
    Text { anchors { left: parent.left; right: r.left; rightMargin: 8; verticalCenter: parent.verticalCenter } text: i.texto; color: "#ededed"; font.pixelSize: 13; elide: Text.ElideRight }
    Rectangle {
        id: r
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 40; height: 24; radius: 12; color: i.puesto ? "#e8e8e8" : "#4a4a4c"
        border { width: i.activeFocus ? 2 : 0; color: "#0a7aff" }
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle { x: i.puesto ? 18 : 2; y: 2; width: 20; height: 20; radius: 10; color: i.puesto ? "#161616" : "white"; Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } } }
    }
    MouseArea { anchors.fill: parent; onClicked: i.cambiar(!i.puesto) }
}
