import QtQuick
import org.kde.kirigami as Kirigami
import Finder
// Columnas: cada carpeta elegida abre otra a su derecha
Item {
    id: c
    required property var v
    // Un ListModel conserva las columnas de la izquierda al añadir o quitar por la derecha
    ListModel { id: rutas }
    function empezar() { rutas.clear(); rutas.append({ ruta: v.dir.toString() }); columna = 0; ficha = null }
    Component.onCompleted: empezar()
    property var activa: null
    property int columna: 0
    function paso(t) { return t === Qt.Key_Up ? -1 : t === Qt.Key_Down ? 1 : 0 }
    function ver(i) { const x = rep.itemAt(columna); if (x) x.ver(i) }
    function pagina() { return 12 }
    // Las flechas a izquierda y derecha cambian de columna
    function lado(d) {
        const n = columna + d, x = rep.itemAt(n)
        if (!x) return
        if (d < 0) activa.nada()
        columna = n; activa = x.carpeta
        if (d > 0 && activa.cuenta) { v.actual = 0; activa.elegir(0, 0) } else v.actual = activa.filaDe(activa.elegidos[0] ?? "")
    }
    function cambio(k, urls, esCarpeta) {
        const sig = urls.length === 1 && esCarpeta ? urls[0].toString() : ""
        if (rutas.count > k + 1 && rutas.get(k + 1).ruta !== sig || !sig) while (rutas.count > k + 1) rutas.remove(rutas.count - 1)
        if (sig && rutas.count === k + 1) rutas.append({ ruta: sig })
        ficha = urls.length === 1 && !esCarpeta ? fs.ficha(urls[0]) : null
        elegida = urls.length === 1 ? urls[0] : ""
        if (ficha) fs.previa(elegida, 512)
        foto = ficha && ficha.clase === "imagen" ? elegida : ""
        Qt.callLater(() => flick.contentX = Math.max(0, flick.contentWidth - flick.width))
    }
    property var ficha: null
    property url elegida
    property string foto
    Connections { target: fs; function onPreviaLista(u, i) { if (u.toString() === c.elegida.toString() && c.ficha && c.ficha.clase !== "imagen") c.foto = i } }
    Connections { target: c.v; function onDirChanged() { c.empezar() } }
    // Hueco a la derecha de la última columna
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: e => { c.v.enfocar(); if (e.button === Qt.RightButton && c.activa) fs.menu([], c.activa.url, c.v.ventana, mapToItem(null, e.x, e.y)) } }
    Flickable {
        id: flick
        anchors { fill: parent; topMargin: 58 } contentWidth: fila.width; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: false
        WheelHandler { orientation: Qt.Horizontal; onWheel: e => flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - (e.pixelDelta.x || e.angleDelta.x))) }
        Row {
            id: fila
            height: flick.height
            Repeater {
                id: rep
                model: rutas
                Item {
                    id: k
                    required property int index
                    required property string ruta
                    readonly property alias carpeta: ca
                    function seguir() {
                        const e = ca.elegidos
                        if (!e.length && c.columna !== k.index) return
                        if (e.length) { c.columna = k.index; c.activa = ca }
                        c.cambio(k.index, e, e.length === 1 && ca.esCarpeta(ca.filaDe(e[0])))
                    }
                    function ver(i) { li.positionViewAtIndex(i, ListView.Contain) }
                    width: 230; height: fila.height
                    Carpeta { id: ca; url: k.ruta; ocultos: c.v.carpeta.ocultos
                        onElegidosChanged: k.seguir()
                        onListo: if (k.index === 0 && c.v.porElegir.length) { const l = c.v.porElegir; c.v.porElegir = []; const f = filaDe(l[0]); if (f >= 0) { elegirUrls(l); c.v.actual = f; Qt.callLater(() => k.ver(f)) } } }
                    Component.onCompleted: if (index === 0) c.activa = ca
                    ListView {
                        id: li
                        anchors { fill: parent; leftMargin: 6; rightMargin: 7 } clip: true; model: ca; interactive: false; topMargin: 6; bottomMargin: 8
                        WheelHandler { onWheel: e => { const p = e.pixelDelta.y || e.angleDelta.y / 120 * 78; li.contentY = Math.max(-6, Math.min(Math.max(-6, li.contentHeight - li.height + 8), li.contentY - p)) } }
                        Fondo { parent: li; z: -1; v: c.v; carpeta: ca; flick: li }
                        delegate: Item {
                            id: d
                            required property int index
                            required property string nombre
                            required property string icono
                            required property string mini
                            required property url url
                            required property bool carpeta
                            required property bool elegido
                            required property bool oculto
                            readonly property bool azul: elegido && c.v.active && c.activa === ca
                            width: li.width; height: 26
                            Component.onCompleted: ca.pedirMini(index)
                            Rectangle { anchors.fill: parent; radius: 7; color: a.sobre ? Qt.alpha(Tema.azul, .3) : d.azul ? Tema.azul : d.elegido ? Tema.marcado : "transparent" }
                            Agarre { id: a; anchors.fill: parent; v: c.v; carpeta: ca; fila: d.index; url: d.url; esCarpeta: d.carpeta; imagen: ic; onElegidoAqui: { c.columna = k.index; c.activa = ca } }
                            Icono { id: ic; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; icono: d.icono; mini: d.mini; atenuado: d.oculto }
                            Nombre { x: 30; width: parent.width - 48; height: parent.height; v: c.v; url: d.url; nombre: d.nombre; centrado: false; lineas: 1; tinta: d.azul ? "white" : Tema.tinta }
                            Text { visible: d.carpeta; anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } text: "›"; font.pixelSize: 15; color: d.azul ? "white" : Tema.tenue }
                        }
                    }
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Tema.linea }
                }
            }
            Item {
                visible: c.ficha !== null; width: visible ? 260 : 0; height: fila.height
                Column {
                    anchors { left: parent.left; right: parent.right; margins: 18 } y: 20; spacing: 6
                    Item { width: parent.width; height: 190
                        Image { id: im; anchors.fill: parent; source: c.foto; fillMode: Image.PreserveAspectFit; asynchronous: true; autoTransform: true; sourceSize: Qt.size(512, 512) }
                        Kirigami.Icon { anchors.centerIn: parent; width: 120; height: 120; visible: im.status !== Image.Ready; source: c.ficha?.icono ?? "" } }
                    Text { width: parent.width; text: c.ficha?.nombre ?? ""; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; color: Tema.tinta; font { pixelSize: 14; weight: Font.Bold } }
                    Text { width: parent.width; text: [c.ficha?.tipo, c.ficha?.tamano, c.ficha?.medidas].filter(x => x).join(" · "); textFormat: Text.PlainText; wrapMode: Text.Wrap; color: Tema.tenue; font.pixelSize: 12 }
                    Text { width: parent.width; text: c.ficha?.fecha ?? ""; wrapMode: Text.Wrap; color: Tema.tenue; font.pixelSize: 12 }
                }
            }
        }
    }
}
