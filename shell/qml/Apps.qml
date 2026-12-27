import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell

Capa {
    id: v
    title: "Apps"
    LayerShell.Window.scope: "apps"
    lamina: caja
    property var todas: []
    readonly property var vistas: {
        const q = campo.text.trim().toLowerCase()
        return q === "" ? todas : todas.filter(a => (a.nombre + " " + a.extra).toLowerCase().includes(q))
            .sort((a, b) => b.nombre.toLowerCase().startsWith(q) - a.nombre.toLowerCase().startsWith(q))
    }
    function alternar() { visible ? cerrar() : abrir() }
    function abrir() { todas = shell.apps(); campo.text = ""; visible = true; requestActivate(); campo.forceActiveFocus() }
    function lanzar(i) { if (vistas[i]) { shell.lanzar(vistas[i].id); cerrar() } }

    Cristal { id: caja; width: 860; height: 640; x: Math.round((v.width - width) / 2); y: v.height - height - 96; radio: 34; tinte: Qt.rgba(.96, .96, .98, .6) }
    Item {
    x: caja.x; y: caja.y; width: caja.width; height: caja.height
    Kirigami.Icon { x: 28; y: 24; width: 22; height: 22; source: "search"; color: Tema.tenue; isMask: true }
    TextInput {
        id: campo
        x: 62; y: 8; width: parent.width - 100; height: 54
        verticalAlignment: Text.AlignVCenter; font.pixelSize: 21; color: Tema.tinta; selectionColor: "#0a84ff"
        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Buscar apps"; font: campo.font; color: Tema.flojo; visible: campo.text === "" }
        onTextChanged: rejilla.currentIndex = 0
        Keys.onEscapePressed: v.cerrar()
        Keys.onReturnPressed: v.lanzar(rejilla.currentIndex)
        Keys.onDownPressed: rejilla.moveCurrentIndexDown()
        Keys.onUpPressed: rejilla.moveCurrentIndexUp()
        Keys.onTabPressed: rejilla.moveCurrentIndexRight()
    }
    GridView {
        id: rejilla
        x: 20; y: 74; width: parent.width - 40; height: parent.height - 90
        clip: true; model: v.vistas; cellWidth: Math.floor(width / 7); cellHeight: 118
        delegate: Item {
            id: a
            required property int index
            required property var modelData
            width: rejilla.cellWidth; height: rejilla.cellHeight
            Rectangle { anchors { fill: parent; margins: 4 } radius: 18; color: Tema.velo(sobre.hovered || (campo.text !== "" && a.GridView.isCurrentItem) ? .08 : 0) }
            Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 64; height: 64; source: a.modelData.icono }
            Text { y: 82; x: 6; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: a.modelData.nombre; textFormat: Text.PlainText; font.pixelSize: 12; color: Tema.tinta }
            HoverHandler { id: sobre }
            TapHandler { onTapped: v.lanzar(a.index) }
        }
    }
    }
}
