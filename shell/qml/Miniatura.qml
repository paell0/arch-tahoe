import QtQuick
import QtQuick.Window
import Tahoe
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
// La captura recién hecha, en la esquina. Ya está copiada: si no se toca, se va y no queda nada guardado.
Window {
    id: v
    property bool ensenada: false
    property string guardada: ""
    readonly property bool debeVerse: ensenada
    readonly property string archivo: capturas.ultima.archivo ?? ""
    readonly property string url: archivo ? "file://" + archivo.split("/").map(encodeURIComponent).join("/") : ""
    readonly property real prop: (capturas.ultima.ancho ?? 16) / Math.max(1, capturas.ultima.alto ?? 9)
    readonly property int an: Math.round(Math.max(150, Math.min(240, 170 * prop)))
    readonly property int al: Math.round(Math.max(64, Math.min(170, an / prop)))
    visible: ensenada
    color: "transparent"; width: 296; height: 268
    title: "Captura copiada"
    LayerShell.Window.scope: "miniatura"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.bottom: 12
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    function cristal() { if (visible) { shell.cristal(v, tar.x, tar.y, tar.width, tar.height, 20); shell.raton(v, tar.x, tar.y, tar.width, tar.height) } }
    onVisibleChanged: Qt.callLater(cristal)
    function cerrar() { ensenada = false }
    Connections { target: capturas; function onHecha() { v.ensenada = false; v.guardada = ""; tar.corrido = 0; v.ensenada = true; llega.restart(); fin.restart() } }
    Timer { id: fin; interval: 5000; onTriggered: if (enc.hovered || foto.Drag.active) restart(); else v.cerrar() }
    Item {
        id: tar
        property real corrido: 0
        width: v.an + 16; height: v.al + 50
        x: v.width - width - 14 + corrido; y: v.height - height - 14
        onXChanged: Qt.callLater(v.cristal)
        onHeightChanged: Qt.callLater(v.cristal)
        onWidthChanged: Qt.callLater(v.cristal)
        NumberAnimation on corrido { id: llega; running: false; from: 60; to: 0; duration: 260; easing.type: Easing.OutCubic }
        Cristal { anchors.fill: parent; radio: 20; tinte: Qt.rgba(.97, .97, .99, .62) }
        HoverHandler { id: enc }
        Item { x: 8; y: 8; width: v.an; height: v.al; clip: true
            Rectangle { anchors.fill: parent; radius: 12; color: Tema.velo(.12) }
            Image { id: foto; anchors.fill: parent; source: v.ensenada ? v.url : ""; cache: false; asynchronous: true; sourceSize.width: 480; fillMode: Image.PreserveAspectFit
                // Se arrastra como archivo a cualquier ventana
                Drag.active: arr.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.mimeData: ({ "text/uri-list": v.url }); Drag.imageSource: v.url; Drag.imageSourceSize: Qt.size(v.an * .7, v.al * .7)
                Drag.onDragFinished: a => { if (a !== Qt.IgnoreAction) v.cerrar() } }
            DragHandler { id: arr; target: null }
            TapHandler { onTapped: { capturas.editar(); v.cerrar() } }
        }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 } spacing: 6
            opacity: enc.hovered ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            component Bo: Rectangle { id: bo; property string t; signal hacer(); width: tt.implicitWidth + 20; height: 26; radius: 13; color: Tema.velo(zz.containsMouse ? .2 : .1)
                Text { id: tt; anchors.centerIn: parent; text: bo.t; font { pixelSize: 12; weight: Font.Medium } color: Tema.tinta }
                MouseArea { id: zz; anchors.fill: parent; hoverEnabled: true; onClicked: bo.hacer() } }
            Bo { t: "Editar"; onHacer: { capturas.editar(); v.cerrar() } }
            Bo { t: v.guardada ? "Ver" : "Guardar"; onHacer: { if (v.guardada) { capturas.enCarpeta(v.guardada); v.cerrar() } else { v.guardada = capturas.guardar(); fin.restart() } } }
            Bo { t: "✕"; onHacer: v.cerrar() }
        }
        Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 13 } visible: !enc.hovered; text: "Copiada"; font { pixelSize: 12; weight: Font.DemiBold } color: Tema.tenue }
    }
}
