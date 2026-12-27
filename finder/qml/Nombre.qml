import QtQuick
// Nombre del archivo, editable en el sitio
Item {
    id: n
    required property var v
    required property url url
    required property string nombre
    property bool elegido: false
    property bool centrado: true
    property int lineas: 2
    property color tinta: Tema.tinta
    readonly property bool editando: v.renombrando.toString() !== "" && v.renombrando.toString() === url.toString()
    implicitHeight: t.implicitHeight + 4
    Rectangle { visible: n.centrado && n.elegido && !n.editando; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(parent.width, t.contentWidth + 12); height: t.contentHeight + 4; radius: 6; color: n.v.active ? Tema.azul : Tema.marcado }
    Text {
        id: t
        visible: !n.editando
        width: parent.width - (n.centrado ? 8 : 0); x: n.centrado ? 4 : 0; y: n.centrado ? 2 : (n.height - height) / 2
        horizontalAlignment: n.centrado ? Text.AlignHCenter : Text.AlignLeft
        text: n.nombre; textFormat: Text.PlainText; wrapMode: n.lineas > 1 ? Text.Wrap : Text.NoWrap; maximumLineCount: n.lineas; elide: n.lineas > 1 ? Text.ElideRight : Text.ElideMiddle
        color: n.centrado && n.elegido && n.v.active ? "white" : n.tinta; font.pixelSize: 13
    }
    Loader {
        active: n.editando
        anchors { left: parent.left; right: parent.right; verticalCenter: n.centrado ? undefined : parent.verticalCenter }
        sourceComponent: Rectangle {
            height: 22; radius: 5; color: Tema.fondo; border { width: 2; color: Tema.azul }
            TextInput {
                id: campo
                property bool hecho: false
                anchors { fill: parent; leftMargin: 6; rightMargin: 6 } verticalAlignment: TextInput.AlignVCenter; clip: true
                horizontalAlignment: n.centrado ? TextInput.AlignHCenter : TextInput.AlignLeft
                text: n.nombre; color: Tema.tinta; selectionColor: Tema.azul; selectByMouse: true; font.pixelSize: 13
                Component.onCompleted: { forceActiveFocus(); const p = text.lastIndexOf("."); p > 0 ? select(0, p) : selectAll() }
                function fin(vale) { if (hecho) return; hecho = true; const u = n.url, x = text, w = n.v; w.renombrando = ""; if (vale) fs.renombrar(u, x); w.enfocar() }
                Keys.onReturnPressed: fin(true)
                Keys.onEnterPressed: fin(true)
                Keys.onEscapePressed: fin(false)
                onActiveFocusChanged: if (!activeFocus) fin(true)
            }
        }
    }
}
