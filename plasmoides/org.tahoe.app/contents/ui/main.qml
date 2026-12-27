import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TM
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    preferredRepresentation: fullRepresentation
    TM.TasksModel {
        id: t
        groupMode: TM.TasksModel.GroupDisabled
        function leer() {
            const n = activeTask.valid ? data(activeTask, TM.AbstractTasksModel.AppName) : ""
            r.nombre = !n || n === "Dolphin" ? "Finder" : n
        }
        onActiveTaskChanged: leer()
        onDataChanged: leer()
        Component.onCompleted: leer()
    }
    property string nombre: "Finder"

    // Letra blanca o negra en toda la barra según el fondo de pantalla, como macOS. Lo decide tahoe-shell.
    property bool oscuro: false
    property Item zona: null
    function pintar() {
        let i = zona
        if (!i) return
        while (i.parent) i = i.parent
        i.Kirigami.Theme.inherit = false
        i.Kirigami.Theme.colorSet = oscuro ? Kirigami.Theme.Complementary : Kirigami.Theme.Window
        i.Kirigami.Theme.textColor = oscuro ? "#ffffff" : "#1d1d1f" // manda el fondo de pantalla, no el modo claro u oscuro
    }
    onOscuroChanged: pintar()
    function preguntar() {
        const p = DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: "fondoOscuro" })
        p.finished.connect(() => { if (p.isValid && !p.isError) { r.oscuro = Boolean(p.value); espera.stop() } })
    }
    Timer { id: espera; interval: 1500; repeat: true; running: true; triggeredOnStart: true; property int n: 0; onTriggered: { if (++n > 20) stop(); r.preguntar() } }
    DBus.SignalWatcher {
        busType: DBus.BusType.Session; service: "org.tahoe.Shell"; path: "/Shell"; iface: "org.tahoe.Shell"
        function dbusfondoCambiado(o) { r.oscuro = Boolean(o) }
    }
    fullRepresentation: Item {
        Component.onCompleted: { r.zona = this; Qt.callLater(r.pintar) }
        onWindowChanged: Qt.callLater(r.pintar)
        Layout.minimumWidth: x1.implicitWidth + 20; Layout.preferredWidth: x1.implicitWidth + 20; Layout.maximumWidth: x1.implicitWidth + 20
        Text { id: x1; anchors.centerIn: parent; text: r.nombre; textFormat: Text.PlainText; font { family: "Inter"; pixelSize: 13; weight: Font.Bold } color: Kirigami.Theme.textColor }
    }
}
