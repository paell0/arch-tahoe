import QtQuick
import org.kde.kirigami as Kirigami
// Galería: el elegido en grande y una tira debajo
Item {
    id: g
    required property var v
    required property var carpeta
    readonly property url elegida: carpeta.elegidos.length ? carpeta.elegidos[0] : ""
    property var ficha: null
    property string foto
    function paso(t) { return t === Qt.Key_Left ? -1 : t === Qt.Key_Right ? 1 : 0 }
    function ver(i) { tira.positionViewAtIndex(i, ListView.Contain) }
    function pagina() { return 8 }
    onElegidaChanged: { ficha = elegida.toString() ? fs.ficha(elegida) : null; foto = ficha?.clase === "imagen" ? elegida : ""; if (ficha) fs.previa(elegida, 1024) }
    Connections { target: fs; function onPreviaLista(u, i) { if (u.toString() === g.elegida.toString() && g.ficha?.clase !== "imagen") g.foto = i } }
    Connections { target: g.carpeta; function onListo() { if (g.visible && !g.carpeta.elegidos.length && g.carpeta.cuenta) g.carpeta.elegir(0, 0) } }
    Component.onCompleted: if (!carpeta.elegidos.length && carpeta.cuenta) carpeta.elegir(0, 0)
    Fondo { v: g.v; carpeta: g.carpeta; flick: tira }
    Image { id: im; anchors { fill: parent; topMargin: 72; bottomMargin: 168; leftMargin: 30; rightMargin: 30 } source: g.foto; fillMode: Image.PreserveAspectFit; asynchronous: true; autoTransform: true; sourceSize: Qt.size(1600, 1600) }
    Kirigami.Icon { anchors.centerIn: im; width: Math.min(220, im.height); height: width; visible: im.status !== Image.Ready && g.ficha !== null; source: g.ficha?.icono ?? "" }
    Column { anchors { horizontalCenter: parent.horizontalCenter; bottom: tira.top; bottomMargin: 12 } spacing: 2
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: g.ficha?.nombre ?? ""; textFormat: Text.PlainText; width: Math.min(implicitWidth, g.width - 40); elide: Text.ElideMiddle; color: Tema.tinta; font { pixelSize: 14; weight: Font.Bold } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: [g.ficha?.tipo, g.ficha?.tamano, g.ficha?.medidas].filter(x => x).join(" · "); textFormat: Text.PlainText; color: Tema.tenue; font.pixelSize: 12 } }
    ListView {
        id: tira
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 } height: 84; orientation: ListView.Horizontal; clip: true; model: g.carpeta; spacing: 4; interactive: false
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => tira.contentX = Math.max(0, Math.min(Math.max(0, tira.contentWidth - tira.width), tira.contentX - (e.pixelDelta.x || e.pixelDelta.y || e.angleDelta.y))) }
        delegate: Item {
            id: d
            required property int index
            required property string icono
            required property string mini
            required property url url
            required property bool carpeta
            required property bool elegido
            required property bool oculto
            width: 78; height: 78
            Component.onCompleted: g.carpeta.pedirMini(index)
            Rectangle { anchors.fill: parent; radius: 10; color: d.elegido ? Tema.marcado : "transparent" }
            Icono { id: ic; anchors.centerIn: parent; width: 62; height: 62; icono: d.icono; mini: d.mini; atenuado: d.oculto }
            Agarre { anchors.fill: parent; v: g.v; carpeta: g.carpeta; fila: d.index; url: d.url; esCarpeta: d.carpeta; imagen: ic }
        }
    }
}
