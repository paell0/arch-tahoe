import QtQuick
import org.kde.kwin

// Franja de espacios: solo los nombres hasta que el cursor sube o se arrastra una ventana hacia ella
Item {
    id: f
    required property var vista
    required property var ventanas
    readonly property var ef: vista.ef
    readonly property var lista: Workspace.desktops
    readonly property bool abierta: vista.a === 1 && (arriba.hovered || vista.arrastrada !== null)
    property real ab: abierta ? 1 : 0
    Behavior on ab { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    property int apuntado: -1         // espacio bajo la ventana arrastrada; lista.length es el botón +
    readonly property real mw: 192
    readonly property real mh: mw * vista.height / Math.max(1, vista.width)
    width: vista.width
    height: 52 + (mh + 20) * ab
    y: -height * (1 - vista.a)
    HoverHandler { id: arriba }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons } // un clic en vacío no cierra

    function quien(p) {
        if (p.y > height + 14) return -1
        const m = mas.mapFromItem(null, p.x, p.y)
        if (m.x > -20) return lista.length
        const q = fila.mapFromItem(null, p.x, p.y)
        for (let i = 0; i < rep.count; i++) { const d = rep.itemAt(i); if (q.x >= d.x - 8 && q.x < d.x + d.width + 8) return i }
        return -1
    }
    function soltar(w, p) {
        const i = quien(p)
        if (i < 0) return false
        if (i === lista.length) { nuevo(); w.desktops = [Workspace.desktops[Workspace.desktops.length - 1]]; return true }
        if (lista[i] === vista.actual) return false
        w.desktops = [lista[i]]
        return true
    }
    function nuevo() { Workspace.createDesktop(lista.length, "Escritorio " + (lista.length + 1)) }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .62) }
            GradientStop { position: .8; color: Qt.rgba(0, 0, 0, .46) }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    Row {
        id: fila
        anchors.horizontalCenter: parent.horizontalCenter
        y: 11; spacing: 18
        Repeater {
            id: rep
            model: f.lista
            Item {
                id: d
                required property var modelData
                required property int index
                readonly property bool actual: modelData === f.vista.actual
                width: 104 + (f.mw - 104) * f.ab
                height: 30 + (f.mh + 24) * f.ab
                Item { // miniatura del espacio
                    id: caja
                    width: f.mw; height: f.mh
                    scale: parent.width / f.mw; transformOrigin: Item.TopLeft
                    opacity: Math.max(0, f.ab * 2 - 1)
                    visible: opacity > 0
                    clip: true
                    Loader {
                        active: f.ab > 0
                        sourceComponent: Item {
                            width: f.vista.width; height: f.vista.height
                            scale: f.mw / width; transformOrigin: Item.TopLeft
                            DesktopBackground { anchors.fill: parent; desktop: d.modelData; activity: Workspace.currentActivity; outputName: f.vista.pantalla.name }
                            Repeater {
                                model: WindowFilterModel {
                                    windowModel: f.ventanas; desktop: d.modelData; activity: Workspace.currentActivity; screenName: f.vista.pantalla.name; minimizedWindows: false
                                    windowType: ~WindowFilterModel.Dock & ~WindowFilterModel.Desktop & ~WindowFilterModel.Notification & ~WindowFilterModel.CriticalNotification
                                }
                                WindowThumbnail {
                                    required property var window
                                    wId: window.internalId; visible: !window.hidden; z: window.stackingOrder
                                    x: window.x - f.vista.geo.x; y: window.y - f.vista.geo.y; width: window.width; height: window.height
                                }
                            }
                        }
                    }
                }
                Rectangle { // contorno del actual o del que va a recibir la ventana
                    anchors { fill: caja; margins: -4 }
                    radius: 8; color: "transparent"; opacity: caja.opacity
                    border { width: 3; color: f.apuntado === d.index ? "#0a84ff" : d.actual ? "white" : "transparent" }
                }
                Rectangle {
                    width: nombre.implicitWidth + 24; height: 26; radius: 13
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                    color: d.actual ? Qt.rgba(1, 1, 1, .26) : toque.containsMouse ? Qt.rgba(1, 1, 1, .12) : "transparent"
                    Text { id: nombre; anchors.centerIn: parent; text: "Escritorio " + (d.index + 1); color: "white"; font { family: "Inter"; pixelSize: 13; weight: Font.Medium } }
                }
                MouseArea {
                    id: toque
                    anchors.fill: parent; hoverEnabled: true
                    onClicked: { if (d.actual) f.ef.cerrar(); else f.vista.ir(d.index) }
                }
                Rectangle { // quitar espacio: sus ventanas pasan al de al lado
                    x: -9; y: -7; width: 22; height: 22; radius: 11
                    color: Qt.rgba(.93, .93, .95, .96); border { width: 1; color: Qt.rgba(0, 0, 0, .2) }
                    visible: f.lista.length > 1 && f.ab === 1 && (toque.containsMouse || cruz.containsMouse) && !f.vista.arrastrada
                    Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; font.bold: true; color: "#333" }
                    MouseArea { id: cruz; anchors.fill: parent; hoverEnabled: true; onClicked: Workspace.removeDesktop(d.modelData) }
                }
            }
        }
    }
    Rectangle { // añadir espacio
        id: mas
        width: 34 + 22 * f.ab; height: width; radius: width / 2
        x: f.width - width - 22; y: 9 + (f.mh / 2 - width / 2) * f.ab
        color: masT.containsMouse || f.apuntado === f.lista.length ? Qt.rgba(1, 1, 1, .34) : Qt.rgba(1, 1, 1, .16)
        border { width: 1; color: Qt.rgba(1, 1, 1, .28) }
        Rectangle { anchors.centerIn: parent; width: parent.width * .42; height: 2; radius: 1; color: "white" }
        Rectangle { anchors.centerIn: parent; height: parent.width * .42; width: 2; radius: 1; color: "white" }
        MouseArea { id: masT; anchors.fill: parent; hoverEnabled: true; onClicked: f.nuevo() }
    }
}
