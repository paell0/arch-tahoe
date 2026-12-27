import QtQuick
import QtQuick.Window
import Tahoe
import org.kde.layershell as LayerShell
// La alarma que está sonando. No coge el teclado: lo que se esté escribiendo no la para sin querer.
Window {
    id: v
    readonly property bool suena: alarmas.sonando.hora !== undefined
    property var dato: ({})
    onSuenaChanged: if (suena) dato = alarmas.sonando
    Connections { target: alarmas; function onSuena() { if (v.suena) v.dato = alarmas.sonando } }
    visible: suena
    onVisibleChanged: Qt.callLater(cristal)
    color: "transparent"; width: 372; height: 230
    title: "Alarma"
    readonly property bool debeVerse: suena
    LayerShell.Window.scope: "alarma"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.margins.top: 40
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    function cristal() { if (visible) shell.cristal(v, tar.x, tar.y, tar.width, tar.height, 28) }
    Item {
        id: tar
        x: 16; y: 8; width: 340; height: 196
        Cristal { anchors.fill: parent; radio: 28; tinte: Qt.rgba(.97, .97, .99, .62) }
        Campana { id: cam; x: 20; y: 21; transformOrigin: Item.Center
            SequentialAnimation on rotation { running: v.visible; loops: Animation.Infinite
                NumberAnimation { to: 13; duration: 70 } NumberAnimation { to: -13; duration: 110 } NumberAnimation { to: 10; duration: 110 } NumberAnimation { to: -10; duration: 110 } NumberAnimation { to: 0; duration: 70 } PauseAnimation { duration: 900 } } }
        Text { x: 49; y: 22; text: "Alarma"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tenue }
        Text { x: 18; y: 42; text: v.dato.hora ?? ""; font { pixelSize: 54; weight: Font.Light; features: { "tnum": 1 } } color: Tema.tinta }
        Text { x: 20; y: 107; width: parent.width - 40; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.dato.etiqueta || ""; font.pixelSize: 14; color: Tema.tinta }
        Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 } spacing: 10
            Repeater { model: [["Posponer 9 min", false], ["Parar", true]]
                Rectangle { id: b; required property var modelData; width: 147; height: 38; radius: 19
                    color: modelData[1] ? Tema.tinta : Tema.velo(bz.containsMouse ? .2 : .12); opacity: modelData[1] && bz.containsMouse ? .85 : 1
                    Text { anchors.centerIn: parent; text: b.modelData[0]; font { pixelSize: 13; weight: Font.DemiBold } color: b.modelData[1] ? (Tema.oscuro ? "#1d1d1f" : "white") : Tema.tinta }
                    MouseArea { id: bz; anchors.fill: parent; hoverEnabled: true; onClicked: b.modelData[1] ? alarmas.parar() : alarmas.posponer() } } } }
    }
}
