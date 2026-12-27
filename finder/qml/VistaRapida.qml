import QtQuick
import QtQuick.Effects
import QtQuick.Controls.Basic as QQC
import org.kde.kirigami as Kirigami
// Vista rápida (espacio)
Item {
    id: q
    required property var v
    property url url
    property var ficha: null
    property string foto
    // PDF, vídeo y música van en ficheros aparte: así sus bibliotecas solo se cargan al abrir uno
    readonly property string pieza: ({ pdf: "VistaPdf.qml", medio: "VistaMedio.qml" })[ficha?.clase] ?? ""
    readonly property bool conPieza: pieza !== "" && dentro.item !== null && !dentro.item.mal
    onPiezaChanged: poner()
    function poner() { if (pieza) dentro.setSource(pieza, pieza === "VistaPdf.qml" ? { fuente: url } : { fuente: url, ficha: ficha }); else dentro.source = "" }
    visible: false
    anchors.fill: parent; z: 50
    function mostrar(u) { if (pieza) ficha = null; url = u; ficha = fs.ficha(u); foto = ficha.clase === "imagen" ? u : ""; if (ficha.clase === "otro") fs.previa(u, 1400); visible = true }
    function cerrar() { if (!visible) return; visible = false; ficha = null; foto = ""; v.enfocar() } // lo de dentro pudo quedarse el teclado
    Connections { target: fs; function onPreviaLista(u, i) { if (q.visible && u.toString() === q.url.toString() && q.ficha?.clase === "otro") q.foto = i } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: q.cerrar(); onWheel: {} }
    RectangularShadow { anchors.fill: p; radius: 20; blur: 50; offset.y: 14; color: Qt.rgba(0, 0, 0, .35) }
    Rectangle {
        id: p
        anchors.centerIn: parent; width: Math.min(parent.width - 60, 900); height: parent.height - 60; radius: 20; color: Tema.fondo; border { width: 1; color: Tema.linea }
        MouseArea { anchors.fill: parent }
        Rectangle { x: 14; y: 13; width: 26; height: 26; radius: 13; color: cx.containsMouse ? Tema.marcado : Tema.encima
            Text { anchors.centerIn: parent; text: "✕"; color: Tema.tinta; font.pixelSize: 12 } MouseArea { id: cx; anchors.fill: parent; hoverEnabled: true; onClicked: q.cerrar() } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 17; width: parent.width - 260; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: q.ficha?.nombre ?? ""; textFormat: Text.PlainText; color: Tema.tinta; font { pixelSize: 14; weight: Font.Bold } }
        Rectangle { anchors { right: parent.right; rightMargin: 14 } y: 12; width: ab.implicitWidth + 24; height: 28; radius: 14; color: am.containsMouse ? Tema.marcado : Tema.encima
            Text { id: ab; anchors.centerIn: parent; text: "Abrir"; color: Tema.tinta } MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: { const u = q.url; q.cerrar(); fs.abrir([u]) } } }
        Item {
            anchors { fill: parent; topMargin: 52; margins: 16 }
            Image { id: im; anchors.fill: parent; visible: q.foto !== ""; source: q.foto; fillMode: Image.PreserveAspectFit; asynchronous: true; autoTransform: true; sourceSize: Qt.size(1800, 1800) }
            QQC.ScrollView {
                anchors.fill: parent; visible: q.ficha?.clase === "texto"
                QQC.TextArea { readOnly: true; text: q.ficha?.texto ?? ""; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; font { family: "monospace"; pixelSize: 12 } color: Tema.tinta; background: null; selectByMouse: true
                    Keys.onSpacePressed: q.cerrar(); Keys.onEscapePressed: q.cerrar() }
            }
            Loader { id: dentro; anchors.fill: parent; Keys.onSpacePressed: q.cerrar(); Keys.onEscapePressed: q.cerrar() }
            Rectangle { visible: q.conPieza && dentro.item.pie !== ""; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } width: pi.implicitWidth + 24; height: 26; radius: 13; color: Qt.rgba(0, 0, 0, .62)
                Text { id: pi; anchors.centerIn: parent; text: dentro.item?.pie ?? ""; color: "white"; font.pixelSize: 12 } }
            Row { anchors.centerIn: parent; spacing: 26; visible: q.ficha !== null && !q.conPieza && q.ficha.clase !== "texto" && im.status !== Image.Ready
                Kirigami.Icon { width: 150; height: 150; source: q.ficha?.icono ?? "" }
                Column { anchors.verticalCenter: parent.verticalCenter; spacing: 5; width: 300
                    Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: q.ficha?.nombre ?? ""; textFormat: Text.PlainText; color: Tema.tinta; font { pixelSize: 20; weight: Font.Bold } }
                    Text { text: [q.ficha?.tipo, q.ficha?.tamano].filter(x => x).join(" · "); color: Tema.tenue }
                    Text { text: q.ficha?.fecha ?? ""; color: Tema.tenue } } }
        }
    }
}
