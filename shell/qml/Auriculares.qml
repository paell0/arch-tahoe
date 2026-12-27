import QtQuick
import QtQuick.Window
import Tahoe
import org.kde.layershell as LayerShell
// Tarjeta que sale al abrir la tapa de los AirPods. No coge el teclado.
Window {
    id: v
    readonly property bool debeVerse: airpods.tarjeta
    readonly property string e: airpods.estado
    readonly property bool boton: e === "nuevos" || e === "fallo"
    readonly property bool sinDatos: e === "nuevos" || e === "enlazando"
    visible: airpods.tarjeta
    onVisibleChanged: { if (visible) entra.restart(); Qt.callLater(cristal) }
    color: "transparent"; width: 412; height: 300
    title: "AirPods"
    LayerShell.Window.scope: "airpods"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.margins.top: alarmas.sonando.hora !== undefined ? 262 : 40
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    function cristal() { if (visible) shell.cristal(v, tar.x, tar.y, tar.width, tar.height, 30) }
    Item {
        id: tar
        x: 16; y: 8; width: 380; height: v.boton ? 252 : 204
        onHeightChanged: Qt.callLater(v.cristal)
        Cristal { anchors.fill: parent; radio: 30; tinte: Qt.rgba(.97, .97, .99, .62) }
        HoverHandler { onHoveredChanged: airpods.retener(hovered) }
        Text { y: 18; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 96; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: airpods.nombre; font { pixelSize: 17; weight: Font.Bold } color: Tema.tinta }
        Text { y: 41; anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 12; color: Tema.tenue
            text: ({ nuevos: "Listos para enlazar con este portátil", enlazando: "Enlazando…", conectando: "Conectando…", conectados: "Conectados", fallo: "No se han podido conectar" })[v.e] ?? "" }
        Rectangle { x: parent.width - 38; y: 14; width: 24; height: 24; radius: 12; color: Tema.velo(mx.containsMouse ? .2 : .1)
            Repeater { model: [45, -45]; Rectangle { required property int modelData; anchors.centerIn: parent; width: 10; height: 1.6; radius: 1; color: Tema.tinta; rotation: modelData } }
            MouseArea { id: mx; anchors.fill: parent; hoverEnabled: true; onClicked: airpods.cerrar() } }
        Row {
            id: fila; anchors.horizontalCenter: parent.horizontalCenter; y: 68
            Repeater {
                model: [["izq", "Izquierdo"], ["der", "Derecho"], ["caja", "Caja"]]
                Item {
                    id: c
                    required property var modelData
                    required property int index
                    readonly property var b: airpods.bateria[index]
                    width: 116; height: 122
                    AirPod { id: dib; anchors.horizontalCenter: parent.horizontalCenter; pieza: c.modelData[0]; pro: airpods.pro
                        layer.enabled: opacity < 1; opacity: !v.sinDatos && c.b.nivel < 0 ? .45 : 1
                        NumberAnimation on y { id: entra1; running: false; from: 14; to: 0; duration: 420; easing.type: Easing.OutBack }
                        Connections { target: entra; function onStarted() { entra1.restart() } } }
                    Text { y: 72; anchors.horizontalCenter: parent.horizontalCenter; text: c.modelData[1]; font.pixelSize: 12; color: Tema.tenue }
                    Pila { y: 93; anchors.horizontalCenter: parent.horizontalCenter; visible: !v.sinDatos; nivel: c.b.nivel; carga: c.b.carga }
                }
            }
        }
        Rectangle { visible: v.boton; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 } width: 300; height: 38; radius: 19; color: Tema.tinta; opacity: bz.containsMouse ? .85 : 1
            Text { anchors.centerIn: parent; text: v.e === "nuevos" ? "Conectar" : "Volver a probar"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.oscuro ? "#1d1d1f" : "white" }
            MouseArea { id: bz; anchors.fill: parent; hoverEnabled: true; onClicked: airpods.reintentar() } }
        opacity: 1
        NumberAnimation on opacity { id: entra; running: false; from: 0; to: 1; duration: 200 }
    }
}
