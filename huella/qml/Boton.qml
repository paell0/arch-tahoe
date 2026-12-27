import QtQuick
Rectangle {
    id: b
    property string texto; property bool principal: false; property bool oscuro: true
    signal tocado()
    activeFocusOnTab: visible && enabled
    width: Math.max(110, t.width + 36); height: 34; radius: 17; opacity: enabled ? 1 : .4
    color: principal ? (m.pressed ? "#0867c7" : m.containsMouse ? "#2b95ff" : "#0a84ff") : oscuro ? (m.containsMouse ? "#4a4a4c" : "#38383a") : (m.containsMouse ? "#d6d6da" : "#e4e4e8")
    border { width: activeFocus ? 2 : 0; color: principal ? "white" : "#0a84ff" }
    Text { id: t; anchors.centerIn: parent; text: b.texto; color: b.principal || b.oscuro ? "white" : "#1d1d1f"; font { pixelSize: 13; weight: Font.Medium } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: b.tocado() }
    Keys.onReturnPressed: tocado(); Keys.onSpacePressed: tocado(); Keys.onEnterPressed: tocado()
    Accessible.role: Accessible.Button; Accessible.name: texto; Accessible.onPressAction: tocado()
}
