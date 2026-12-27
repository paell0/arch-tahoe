import QtQuick

// Cinco dedos para elegir. La izquierda va del meñique al pulgar y la derecha al revés.
Item {
    id: m
    property bool derecha: false; property string elegido; property var puestos: []; property bool oscuro: true
    signal elegir(string dedo)
    readonly property var dedos: ["little", "ring", "middle", "index", "thumb"].map(d => (derecha ? "right-" : "left-") + (d === "thumb" ? d : d + "-finger"))
    readonly property var nombres: ["Meñique", "Anular", "Corazón", "Índice", "Pulgar"]
    readonly property var altos: [44, 60, 68, 60, 40]
    width: 5 * 30; height: 100
    Repeater {
        model: 5
        Rectangle {
            id: d
            required property int index
            readonly property string dedo: m.dedos[index]
            readonly property bool puesto: m.puestos.includes(dedo)
            readonly property bool sel: m.elegido === dedo
            x: (m.derecha ? 4 - index : index) * 30 + 2; y: 70 - height + (index === 4 ? 12 : 0)
            width: 25; height: m.altos[index]; radius: 12.5
            color: sel ? "#0a84ff" : puesto ? "#34c759" : m.oscuro ? (a.containsMouse ? "#5a5a5e" : "#424246") : (a.containsMouse ? "#c4c4ca" : "#d8d8dd")
            border { width: activeFocus ? 2 : 0; color: m.oscuro ? "white" : "#1d1d1f" }
            activeFocusOnTab: visible
            Behavior on color { ColorAnimation { duration: 120 } }
            Text { visible: d.puesto; anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 } text: "✓"; color: "white"; font { pixelSize: 13; weight: Font.Bold } }
            MouseArea { id: a; anchors.fill: parent; hoverEnabled: true; onClicked: m.elegir(d.dedo) }
            Keys.onSpacePressed: m.elegir(dedo); Keys.onReturnPressed: m.elegir(dedo)
            Accessible.role: Accessible.RadioButton; Accessible.checked: sel
            Accessible.name: m.nombres[index] + (m.derecha ? " derecho" : " izquierdo") + (puesto ? ", registrado" : ""); Accessible.onPressAction: m.elegir(dedo)
        }
    }
    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 86; text: m.derecha ? "Mano derecha" : "Mano izquierda"; color: m.oscuro ? "#a5a5a8" : "#5c5c61"; font.pixelSize: 12 }
}
