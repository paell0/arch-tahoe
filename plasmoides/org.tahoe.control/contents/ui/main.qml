import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    preferredRepresentation: fullRepresentation
    function llamar(m) { DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: m }) }
    fullRepresentation: Row {
        Layout.minimumWidth: 68; Layout.preferredWidth: 68; Layout.maximumWidth: 68
        MouseArea { width: 34; height: parent.height; onClicked: r.llamar("spotlight")
            Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: "search"; isMask: true; color: Kirigami.Theme.textColor } }
        MouseArea { width: 34; height: parent.height; onClicked: r.llamar("control")
            Item { // dos interruptores, el símbolo del Centro de control
                anchors.centerIn: parent; width: 17; height: 15
                Repeater { model: 2
                    Rectangle { required property int index; y: index * 8; width: 17; height: 7; radius: 3.5; color: "transparent"; border { width: 1.3; color: Kirigami.Theme.textColor }
                        Rectangle { x: parent.index ? 10 : 0; width: 7; height: 7; radius: 3.5; color: Kirigami.Theme.textColor } } }
            } }
    }
}
