import QtQuick
import org.kde.plasma.workspace.dbus as DBus
// La alarma que suena, para pararla sin desbloquear. El sonido y la hora los lleva tahoe-shell.
Item {
    id: m
    property Item lienzo
    property string hora
    property string etiqueta
    readonly property bool hay: hora !== ""
    signal suena()
    width: 340; height: etiqueta ? 178 : 154
    opacity: hay ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
    function llamar(x) { return DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: x }) }
    function poner(t) { const p = String(t).split("\t"); if (p[0]) { etiqueta = p[1] || ""; hora = p[0]; suena() } else hora = "" }
    DBus.SignalWatcher { busType: DBus.BusType.Session; service: "org.tahoe.Shell"; path: "/Shell"; iface: "org.tahoe.Shell"
        function dbusalarmaCambiada(t) { m.poner(t) } }
    Component.onCompleted: { const p = llamar("alarmaSonando"); p.finished.connect(() => { if (p.isValid && !p.isError) m.poner(p.value) }) }

    Item { id: forma; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 28; color: "white" } }
    Loader { anchors.fill: parent; active: !!m.lienzo && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: Vidrio { fondo: m.lienzo; mascara: forma; claro: .03; moverse: [m.x, m.y, m.height] } }
    Rectangle { anchors.fill: parent; radius: 28; color: Qt.rgba(.1, .1, .11, .42); border { width: 1; color: Qt.rgba(1, 1, 1, .2) } }
    MouseArea { anchors.fill: parent }
    Text { x: 20; y: 15; text: "Alarma"; color: "white"; opacity: .7; font { family: "Inter"; pixelSize: 13; weight: Font.DemiBold } }
    Text { x: 18; y: 29; text: m.hora; color: "white"; font { family: "Inter"; pixelSize: 50; weight: Font.Light; features: { "tnum": 1 } } }
    Text { x: 20; y: 91; width: parent.width - 40; elide: Text.ElideRight; textFormat: Text.PlainText; text: m.etiqueta; color: "white"; font { family: "Inter"; pixelSize: 14 } }
    Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 } spacing: 10
        Repeater { model: [["Posponer 9 min", "alarmaPosponer"], ["Parar", "alarmaParar"]]
            Rectangle { id: b; required property var modelData; required property int index; width: 147; height: 38; radius: 19; color: index ? "white" : Qt.rgba(1, 1, 1, z.containsMouse ? .32 : .2); opacity: index && z.containsMouse ? .85 : 1
                Text { anchors.centerIn: parent; text: b.modelData[0]; color: b.index ? "#1d1d1f" : "white"; font { family: "Inter"; pixelSize: 13; weight: Font.DemiBold } }
                MouseArea { id: z; anchors.fill: parent; hoverEnabled: true; onClicked: m.llamar(b.modelData[1]) } } } }
}
