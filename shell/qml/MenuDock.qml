import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.layershell as LayerShell

// Menú contextual del Dock
Capa {
    id: v
    property var opciones: []      // [{texto, hacer}] ; {sep: true} es una línea
    property real centro: 0        // x del icono
    property real suelo: 0         // distancia del menú al borde inferior
    title: "Menú del Dock"
    LayerShell.Window.scope: "dock-menu"
    lamina: caja

    function abrir(x, y, ops) { centro = x; suelo = y; opciones = ops; visible = true; requestActivate(); teclas.forceActiveFocus() }

    Item { id: teclas; focus: true; Keys.onEscapePressed: v.cerrar() }

    Cristal {
        id: caja
        width: Math.max(190, col.implicitWidth + 12); height: col.height + 12
        x: Math.round(Math.max(8, Math.min(v.width - width - 8, v.centro - width / 2)))
        y: Math.round(v.height - v.suelo - height)
        radio: 16; tinte: Qt.rgba(.96, .96, .98, .88)
        Column {
            id: col
            x: 6; y: 6; width: parent.width - 12
            Repeater {
                model: v.opciones
                delegate: Item {
                    id: op
                    required property var modelData
                    required property int index
                    readonly property bool linea: modelData.sep === true
                    implicitWidth: linea ? 0 : Math.min(320, t.implicitWidth + 24)
                    width: col.width; height: linea ? 11 : 26
                    Rectangle { visible: op.linea; x: 10; y: 5; width: parent.width - 20; height: 1; color: Tema.velo(.13) }
                    Rectangle { visible: !op.linea; anchors.fill: parent; radius: 9; color: raton.containsMouse ? "#0a84ff" : "transparent" }
                    Text {
                        id: t
                        visible: !op.linea; x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                        text: op.modelData.texto ?? ""; textFormat: Text.PlainText; elide: Text.ElideRight
                        font.pixelSize: 13; color: raton.containsMouse ? "white" : Tema.tinta
                    }
                    MouseArea { id: raton; anchors.fill: parent; enabled: !op.linea; hoverEnabled: true
                        onClicked: { const f = v.opciones[op.index].hacer; v.cerrar(); f() } }
                }
            }
        }
    }
}
