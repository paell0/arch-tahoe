import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    property date ahora: new Date()
    preferredRepresentation: fullRepresentation
    // Se ajusta al cambio de minuto para no despertar el procesador cada segundo
    Timer { id: tic; running: true; repeat: true; interval: 1000 * (60 - r.ahora.getSeconds()) + 30; onTriggered: r.ahora = new Date() }
    fullRepresentation: MouseArea {
        Layout.minimumWidth: h.implicitWidth + 22; Layout.preferredWidth: h.implicitWidth + 22
        onClicked: DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: "avisos" })
        Text { id: h; anchors.centerIn: parent; font { family: "Inter"; pixelSize: 13; weight: Font.Medium } color: Kirigami.Theme.textColor
            text: r.ahora.toLocaleString(Qt.locale("es_ES"), "ddd d MMM").replace(/\./g, "") + "  " + r.ahora.toLocaleString(Qt.locale("es_ES"), "HH:mm") }
    }
}
