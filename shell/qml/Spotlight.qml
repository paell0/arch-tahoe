import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.milou as Milou

Capa {
    id: v
    title: "Spotlight"
    LayerShell.Window.scope: "spotlight"
    lamina: caja
    function alternar() { visible ? cerrar() : abrir() }
    function abrir() { campo.text = ""; visible = true; requestActivate(); campo.forceActiveFocus() }
    function escribir(t) { campo.text = t }

    readonly property bool conResultados: campo.text !== "" && lista.count > 0

    Cristal {
        id: caja
        x: Math.round((v.width - width) / 2); y: 190; width: 700
        height: v.conResultados ? 66 + lista.height + 10 : 60
        radio: v.conResultados ? 26 : 30
        tinte: Qt.rgba(.96, .96, .98, .66)
    }
    function ejecutar(i) { if (i >= 0 && i < lista.count && res.run(res.index(i, 0))) cerrar() }
    Milou.ResultsModel { id: res; queryString: campo.text; limit: 8 }
    Item {
    x: caja.x; y: caja.y; width: caja.width; height: caja.height
    Kirigami.Icon { x: 20; y: 18; width: 24; height: 24; source: "search"; color: Tema.tenue; isMask: true }
    TextInput {
        id: campo
        x: 56; width: parent.width - 80; height: 60
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 23; color: Tema.tinta; selectionColor: "#0a84ff"; clip: true
        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Búsqueda en Spotlight"; font: campo.font; color: Tema.flojo; visible: campo.text === "" }
        Keys.onEscapePressed: text === "" ? v.cerrar() : text = ""
        Keys.onDownPressed: lista.incrementCurrentIndex()
        Keys.onUpPressed: lista.decrementCurrentIndex()
        Keys.onReturnPressed: v.ejecutar(lista.currentIndex)
        Keys.onEnterPressed: v.ejecutar(lista.currentIndex)
    }
    ListView {
        id: lista
        x: 10; y: 66; width: parent.width - 20; height: Math.min(contentHeight, 440)
        visible: v.conResultados
        model: res; clip: true
        onCountChanged: currentIndex = count ? 0 : -1
        section.property: "category"
        section.delegate: Text { required property string section; text: section; leftPadding: 12; topPadding: 8; bottomPadding: 4; font.pixelSize: 12; font.weight: Font.DemiBold; color: Tema.tenue }
        delegate: Rectangle {
            id: fila
            required property int index
            required property var model
            readonly property bool sel: ListView.isCurrentItem
            width: ListView.view.width; height: 44; radius: 12
            color: sel ? "#0a84ff" : "transparent"
            Kirigami.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; source: fila.model.decoration }
            Text { x: 52; width: parent.width - 64; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText
                text: fila.model.display + (fila.model.subtext ? "   " + fila.model.subtext : ""); font.pixelSize: 15; color: fila.sel ? "white" : Tema.tinta }
            HoverHandler { onHoveredChanged: if (hovered) lista.currentIndex = fila.index }
            TapHandler { onTapped: v.ejecutar(fila.index) }
        }
    }
    }
}
