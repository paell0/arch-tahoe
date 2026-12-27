import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5
import org.kde.plasma.private.sessions as S

PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    S.SessionManagement { id: ses }
    P5.DataSource { id: orden; engine: "executable"; onNewData: (s, d) => { if (s.endsWith("--hay")) r.windows = d.stdout.trim() === "si"; disconnectSource(s) } }
    // Reiniciar en Windows: solo si el cargador lo ofrece. Pide confirmación en el propio menú.
    readonly property string util: "$HOME/.local/bin/tahoe-windows"
    property bool windows: false
    property bool confirma: false
    Component.onCompleted: orden.connectSource(util + " --hay")
    onExpandedChanged: { r.confirma = false; if (r.expanded) orden.connectSource(util + " --hay") }
    compactRepresentation: MouseArea {
        Layout.minimumWidth: Math.max(52, marca.implicitWidth + 20); Layout.preferredWidth: Layout.minimumWidth
        onClicked: r.expanded = !r.expanded
        Rectangle { anchors { fill: parent; margins: 3 } radius: height / 2; color: Kirigami.Theme.textColor; opacity: r.expanded ? .16 : 0 }
        Marca { id: marca; anchors.centerIn: parent }   // lo cambia marca.sh
    }
    fullRepresentation: ColumnLayout {
        spacing: 0
        Layout.preferredWidth: 250; Layout.minimumWidth: 250; Layout.maximumWidth: 250
        Layout.preferredHeight: implicitHeight; Layout.minimumHeight: implicitHeight; Layout.maximumHeight: implicitHeight
        component Op: Rectangle {
            id: op
            property string t; property string k: ""
            property bool sigue: false   // no cierra el menú
            signal hacer()
            Layout.fillWidth: true; implicitHeight: 26; radius: 9
            color: raton.containsMouse ? "#0a84ff" : "transparent"
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: op.t; font.pixelSize: 13; color: raton.containsMouse ? "white" : Kirigami.Theme.textColor }
            Text { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: op.k; font.pixelSize: 12; opacity: .55; color: raton.containsMouse ? "white" : Kirigami.Theme.textColor }
            MouseArea { id: raton; anchors.fill: parent; hoverEnabled: true; onClicked: { if (!op.sigue) r.expanded = false; op.hacer() } }
        }
        component Sep: Rectangle { Layout.fillWidth: true; Layout.margins: 6; Layout.leftMargin: 12; Layout.rightMargin: 12; implicitHeight: 1; color: Kirigami.Theme.textColor; opacity: .13 }
        Op { t: "Acerca de este equipo"; onHacer: KCM.KCMLauncher.openSystemSettings("kcm_about-distro") }
        Sep {}
        Op { t: "Ajustes del Sistema…"; onHacer: KCM.KCMLauncher.openSystemSettings("kcm_landingpage") }
        Op { t: "Buscar actualizaciones…"; onHacer: orden.connectSource("konsole --hold -e yay") }
        Sep {}
        Op { t: "Forzar salida…"; k: "clic en la ventana"; onHacer: orden.connectSource("qdbus6 org.kde.KWin /KWin killWindow") }
        Sep {}
        Op { t: "Reposo"; onHacer: ses.suspend() }
        Op { t: "Reiniciar…"; onHacer: ses.requestReboot() }
        Op { visible: r.windows && !r.confirma; t: "Reiniciar en Windows…"; sigue: true; onHacer: r.confirma = true }
        ColumnLayout {
            visible: r.windows && r.confirma
            Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; Layout.topMargin: 6; Layout.bottomMargin: 8
            spacing: 8
            Text { Layout.fillWidth: true; text: "¿Reiniciar en Windows?"; font { pixelSize: 13; weight: Font.DemiBold } color: Kirigami.Theme.textColor }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Se cerrarán tus aplicaciones. Al reiniciar desde Windows volverás a Arch."; font.pixelSize: 11; opacity: .7; color: Kirigami.Theme.textColor }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                component Boton: Rectangle {
                    id: b
                    property string t; property bool azul: false
                    signal hacer()
                    Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 28; radius: 14
                    color: azul ? "#0a84ff" : Qt.alpha(Kirigami.Theme.textColor, .14)
                    opacity: rb.pressed ? .7 : 1
                    Text { anchors.centerIn: parent; text: b.t; font { pixelSize: 13; weight: Font.Medium } color: b.azul ? "white" : Kirigami.Theme.textColor }
                    MouseArea { id: rb; anchors.fill: parent; onClicked: b.hacer() }
                }
                Boton { t: "Cancelar"; onHacer: r.confirma = false }
                Boton { t: "Reiniciar"; azul: true; onHacer: { r.expanded = false; orden.connectSource("systemd-run --user --collect --quiet --unit=tahoe-windows " + r.util) } }
            }
        }
        Op { t: "Apagar equipo…"; onHacer: ses.requestShutdown() }
        Sep {}
        Op { t: "Bloquear pantalla"; k: "Win L"; onHacer: ses.lock() }
        Op { t: "Cerrar sesión…"; onHacer: ses.requestLogout() }
    }
}
