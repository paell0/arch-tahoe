import QtQuick
import QtQuick.Pdf
import QtQuick.Controls.Basic as QQC
// Un PDF entero, con sus páginas seguidas
Item {
    id: r
    clip: true
    property url fuente
    readonly property bool mal: doc.status === PdfDocument.Error // roto o con contraseña
    readonly property string pie: doc.pageCount > 0 ? (doc.pageCount === 1 ? "1 página" : "Página " + (vista.currentPage + 1) + " de " + doc.pageCount) : ""
    PdfDocument { id: doc; source: r.fuente }
    PdfMultiPageView {
        id: vista
        anchors.fill: parent; document: doc
        property bool ajustado: false
        function ajustar() { if (!ajustado && doc.status === PdfDocument.Ready && width > 100) { ajustado = true; scaleToWidth(width - 40, height) } }
        onWidthChanged: ajustar()
        Connections { target: doc; function onStatusChanged() { vista.ajustar() } }
        // La página ya cabe a lo ancho: fuera la barra horizontal
        function sinBarra(i) { if (i.policy !== undefined && i.orientation === Qt.Horizontal) i.policy = QQC.ScrollBar.AlwaysOff; for (const h of i.children) sinBarra(h) }
        Component.onCompleted: { sinBarra(this); ajustar() }
    }
}
