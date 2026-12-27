import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
// Barra lateral: panel flotante con el semáforo dentro
Item {
    id: l
    required property var v
    RectangularShadow { anchors.fill: p; radius: p.radius; blur: 20; offset.y: 3; color: Qt.rgba(0, 0, 0, Tema.oscuro ? .4 : .12) }
    Rectangle { id: p; anchors.fill: parent; radius: 18; color: Tema.lateral; border { width: 1; color: Tema.linea } }
    // Mover solo al arrastrar: si empezara al pulsar, el doble clic ampliaría a medio movimiento
    MouseArea { width: parent.width; height: 46; property point ini; onPressed: e => ini = Qt.point(e.x, e.y)
        onPositionChanged: e => { if (pressed && Math.hypot(e.x - ini.x, e.y - ini.y) > 4) l.v.startSystemMove() }
        onDoubleClicked: l.v.ampliar() }
    Semaforo { x: 14; y: 14; ventana: l.v }
    Item {
        anchors { right: parent.right; rightMargin: 8 } y: 7; width: 30; height: 28
        Rectangle { anchors.fill: parent; radius: 14; color: mo.containsMouse ? Tema.encima : "transparent" }
        Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: "qrc:/qt/qml/Finder/iconos/lateral.svg"; isMask: true; color: Tema.tinta; opacity: .75 }
        MouseArea { id: mo; anchors.fill: parent; hoverEnabled: true; onClicked: l.v.conLateral = false }
    }
    ListView {
        id: lista
        anchors { fill: parent; topMargin: 48; bottomMargin: 8; leftMargin: 8; rightMargin: 8 }
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: fs.lugares
        delegate: Column {
            id: d
            required property var modelData
            required property int index
            readonly property bool primero: index === 0 || fs.lugares[index - 1].grupo !== modelData.grupo
            readonly property bool actual: modelData.url.toString().replace(/\/$/, "") === l.v.dir.toString().replace(/\/$/, "")
            width: lista.width
            Text { visible: d.primero; height: d.index === 0 ? 22 : 34; verticalAlignment: Text.AlignBottom; bottomPadding: 5; leftPadding: 8; text: d.modelData.grupo; color: Tema.tenue; font { pixelSize: 11; weight: Font.Bold } }
            Item {
                width: parent.width; height: 30
                Rectangle { anchors.fill: parent; radius: 9; color: d.actual ? Tema.marcado : suelta.containsDrag ? Qt.alpha(Tema.azul, .25) : "transparent" }
                Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; source: d.modelData.icono; isMask: true; color: Tema.azul; fallback: "folder-symbolic" }
                Text { x: 34; width: parent.width - x - (sacar.visible ? 30 : 8); anchors.verticalCenter: parent.verticalCenter; text: d.modelData.texto; textFormat: Text.PlainText; elide: Text.ElideRight; color: Tema.tinta; font { pixelSize: 13; weight: d.actual ? Font.DemiBold : Font.Normal } }
                MouseArea {
                    anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton) fs.menuLugar(d.modelData.fila, l.v, mapToItem(null, e.x, e.y))
                        else if (d.modelData.montar) { l.v.esperando = d.modelData.fila; fs.montar(d.modelData.fila) }
                        else if (e.button === Qt.MiddleButton || e.modifiers & Qt.ControlModifier) l.v.nuevaPestana(d.modelData.url, [], e.button === Qt.MiddleButton)
                        else l.v.ir(d.modelData.url)
                    }
                }
                Kirigami.Icon { id: sacar; visible: d.modelData.sacar; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 14; height: 14; source: "media-eject-symbolic"; isMask: true; color: Tema.tenue
                    MouseArea { anchors { fill: parent; margins: -6 } onClicked: fs.expulsar(d.modelData.fila) } }
                DropArea { id: suelta; anchors.fill: parent; keys: ["text/uri-list"]
                    onDropped: e => { e.accept(Qt.CopyAction); fs.soltar(e.urls, d.modelData.url) } }
            }
        }
    }
}
