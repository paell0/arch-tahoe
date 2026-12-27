import QtQuick
import org.kde.kirigami as Kirigami
// Tira de pestañas bajo la barra. Se arrastran para ordenarlas o, hacia abajo, para llevarlas a otra ventana.
Item {
    id: t
    required property var v
    readonly property real ancho: (carril.width - 4) / Math.max(1, v.pestanas.count)
    height: 30
    Rectangle { id: carril; anchors { fill: parent; rightMargin: 38 } radius: 15; color: Tema.encima }
    ListView {
        id: tira
        anchors { fill: carril; margins: 2 }
        orientation: ListView.Horizontal; interactive: false; clip: true; model: t.v.pestanas
        move: Transition { NumberAnimation { property: "x"; duration: 160; easing.type: Easing.OutCubic } }
        moveDisplaced: Transition { NumberAnimation { property: "x"; duration: 160; easing.type: Easing.OutCubic } }
        removeDisplaced: Transition { NumberAnimation { property: "x"; duration: 160; easing.type: Easing.OutCubic } }
        delegate: Item {
            id: d
            required property int index
            required property var hoja
            readonly property bool es: t.v.p === hoja
            width: t.ancho; height: tira.height
            z: m.arrastra ? 2 : 1
            opacity: m.fuera ? .45 : 1
            // Raya entre pestañas, salvo junto a la elegida
            Rectangle { visible: d.index > 0 && !d.es && t.v.pestanas.get(d.index - 1)?.hoja !== t.v.p; width: 1; height: 14; anchors.verticalCenter: parent.verticalCenter; color: Tema.linea }
            Rectangle { anchors.fill: parent; radius: 13; border { width: d.es ? 1 : 0; color: Tema.linea }
                color: suelta.containsDrag ? Qt.alpha(Tema.azul, .3) : d.es ? Tema.capsula : m.containsMouse ? Tema.encima : "transparent" }
            Text { anchors { fill: parent; leftMargin: 28; rightMargin: 28 } horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: d.hoja?.titulo ?? ""; textFormat: Text.PlainText; elide: Text.ElideMiddle; color: d.es ? Tema.tinta : Tema.tenue; font { pixelSize: 12; weight: d.es ? Font.DemiBold : Font.Normal } }
            MouseArea {
                id: m
                anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                property real ini: 0
                property bool arrastra: false
                property bool fuera: false
                onPressed: e => {
                    ini = e.x; arrastra = fuera = false
                    if (e.button === Qt.LeftButton) t.v.elegirPestana(d.hoja)
                    else if (e.button === Qt.RightButton) t.v.menuPestana(d.hoja, mapToItem(null, e.x, e.y))
                }
                onPositionChanged: e => {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    if (Math.abs(e.x - ini) > 8) arrastra = true
                    fuera = t.v.pestanas.count > 1 && (e.y > 70 || e.y < -90)
                    if (!arrastra || fuera) return
                    // Cambia de sitio al pasar de la mitad de la vecina
                    const n = Math.max(0, Math.min(t.v.pestanas.count - 1, Math.floor(mapToItem(carril, e.x, 0).x / t.ancho)))
                    if (n !== d.index && !tira.moveDisplaced.running) t.v.moverPestana(d.index, n)
                }
                onReleased: e => { const f = fuera; arrastra = fuera = false; if (f) t.v.sacarPestana(d.hoja) }
                onCanceled: arrastra = fuera = false
                onClicked: e => { if (e.button === Qt.MiddleButton) t.v.cerrarPestana(d.hoja) }
            }
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; visible: m.containsMouse || cx.containsMouse; color: cx.containsMouse ? Tema.marcado : "transparent"
                Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 9; color: Tema.tinta }
                MouseArea { id: cx; anchors { fill: parent; margins: -3 } hoverEnabled: true; onClicked: t.v.cerrarPestana(d.hoja) } }
            // Con archivos en la mano: soltarlos la mueve a esa carpeta; esperar encima, la abre
            DropArea { id: suelta; anchors.fill: parent; keys: ["text/uri-list"]
                onDropped: e => { e.accept(Qt.CopyAction); fs.soltar(e.urls, d.hoja.dir) } }
            Timer { interval: 700; running: suelta.containsDrag && !d.es; onTriggered: t.v.elegirPestana(d.hoja) }
        }
    }
    Rectangle {
        anchors.right: parent.right; width: 30; height: 30; radius: 15; color: mas.containsMouse ? Tema.marcado : Tema.encima
        Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: "list-add-symbolic"; isMask: true; color: Tema.tinta; opacity: .8 }
        MouseArea { id: mas; anchors.fill: parent; hoverEnabled: true; onClicked: t.v.nuevaPestana(fs.casa()) }
    }
}
