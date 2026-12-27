import QtQuick
// Detrás de los archivos: soltar aquí, menú de la carpeta y selección por recuadro
Item {
    id: f
    required property var v
    required property var carpeta
    required property Flickable flick
    property var filasEn: null      // (x, y, w, h) en coordenadas del contenido → [filas]
    anchors.fill: parent
    DropArea { id: da; anchors.fill: parent; keys: ["text/uri-list"]; onDropped: e => { e.accept(Qt.CopyAction); fs.soltar(e.urls, f.carpeta.url) } }
    MouseArea {
        id: m
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point a; property bool activo: false; property var base: []
        onPressed: e => {
            f.v.enfocar()
            if (!(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) f.carpeta.nada()
            if (e.button === Qt.RightButton) { fs.menu([], f.carpeta.url, f.v.ventana, mapToItem(null, e.x, e.y)); return }
            a = Qt.point(e.x + f.flick.contentX, e.y + f.flick.contentY); activo = f.filasEn !== null; base = e.modifiers & Qt.ControlModifier
            r.visible = false
        }
        onPositionChanged: e => {
            if (!activo || !(e.buttons & Qt.LeftButton)) return
            const x = e.x + f.flick.contentX, y = e.y + f.flick.contentY
            const q = Qt.rect(Math.min(x, a.x), Math.min(y, a.y), Math.abs(x - a.x), Math.abs(y - a.y))
            if (q.width + q.height < 6) return
            r.x = q.x - f.flick.contentX; r.y = q.y - f.flick.contentY; r.width = q.width; r.height = q.height; r.visible = true
            f.carpeta.elegirFilas(f.filasEn(q.x, q.y, q.width, q.height), !!base)
        }
        onReleased: { activo = false; r.visible = false }
        onCanceled: { activo = false; r.visible = false }
    }
    Rectangle { id: r; visible: false; color: Qt.rgba(.5, .5, .55, .18); border { width: 1; color: Qt.rgba(.5, .5, .55, .5) } }
    Rectangle { anchors { fill: parent; margins: 3 } radius: 14; color: "transparent"; border { width: 3; color: Tema.azul } visible: da.containsDrag }
    Text { anchors.centerIn: parent; width: parent.width - 60; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Tema.tenue; font.pixelSize: 14; textFormat: Text.PlainText
        visible: f.carpeta.cuenta === 0 && !f.carpeta.cargando
        text: f.carpeta.error || (f.v.buscado ? "No hay resultados" : f.v.enPapelera ? "La papelera está vacía" : "Carpeta vacía") }
}
