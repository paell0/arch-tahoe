import QtQuick
import QtQuick.Effects
// Ir a la carpeta: escribir una ruta
Item {
    id: i
    required property var v
    visible: false; anchors.fill: parent; z: 60
    function mostrar() { visible = true; t.text = fs.aTexto(v.dir); t.forceActiveFocus(); t.selectAll() }
    function cerrar() { visible = false; v.enfocar() }
    MouseArea { anchors.fill: parent; onClicked: i.cerrar() }
    RectangularShadow { anchors.fill: p; radius: 18; blur: 40; offset.y: 10; color: Qt.rgba(0, 0, 0, .3) }
    Rectangle { id: p; anchors.horizontalCenter: parent.horizontalCenter; y: 90; width: Math.min(560, parent.width - 60); height: 54; radius: 18; color: Tema.fondo; border { width: 1; color: Tema.linea }
        TextInput { id: t; anchors { fill: parent; leftMargin: 20; rightMargin: 20 } verticalAlignment: TextInput.AlignVCenter; clip: true; color: Tema.tinta; font.pixelSize: 17; selectionColor: Tema.azul; selectByMouse: true
            Keys.onReturnPressed: { const u = fs.deTexto(text); i.cerrar(); i.v.ir(u) }
            Keys.onEscapePressed: i.cerrar() } }
}
