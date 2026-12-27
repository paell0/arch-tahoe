import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.private.battery as Bat
import org.kde.plasma.private.batterymonitor as Ene

PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    Plasmoid.status: bat.hasInternalBatteries ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    Bat.BatteryControlModel { id: bat }
    Ene.PowerProfilesControl { id: perfil; isSilent: true }
    readonly property int nivel: bat.percent
    readonly property bool enchufado: bat.pluggedIn
    readonly property bool baja: nivel <= 20 && !enchufado
    readonly property bool ahorro: perfil.activeProfile === "power-saver"
    readonly property string tiempo: {
        const m = Math.round(bat.smoothedRemainingMsec / 60000)
        if (enchufado && (nivel >= 99 || bat.state === Bat.BatteryControlModel.FullyCharged)) return "Cargada del todo"
        if (m <= 0 || m > 2880) return enchufado ? (bat.state === Bat.BatteryControlModel.Charging ? "Cargando" : "Conectada, sin cargar") : "Calculando el tiempo restante…"
        const t = m >= 60 ? Math.floor(m / 60) + " h" + (m % 60 ? " " + m % 60 + " min" : "") : m + " min"
        return enchufado ? t + " para cargarse del todo" : (m === 1 ? "Queda " : "Quedan ") + t
    }

    // AirPods fuera de la caja: {nombre, niveles: [izquierdo, derecho, caja]}, o null. Los lee tahoe-shell; aquí solo se pintan.
    property var airpods: null
    readonly property int nivelAir: { // el que antes se va a acabar de los que están en uso
        if (!airpods) return -1
        const p = airpods.niveles.slice(0, 2).filter(x => x.q >= 0), uso = p.filter(x => !x.carga), l = (uso.length ? uso : p).map(x => x.q)
        return l.length ? Math.min(...l) : -1
    }
    function leerAir(t) {
        const l = String(t ?? "").split("\t")
        r.airpods = l.length === 4 ? { nombre: l[0], niveles: l.slice(1).map(x => ({ q: Number(x.split(",")[0]), carga: x.split(",")[1] === "1" })) } : null
    }
    function preguntarAir() {
        const p = DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: "airpodsResumen" })
        p.finished.connect(() => { if (p.isValid && !p.isError) { r.leerAir(p.value); espera.stop() } })
    }
    Timer { id: espera; interval: 1500; repeat: true; running: true; triggeredOnStart: true; property int n: 0; onTriggered: { if (++n > 20) stop(); r.preguntarAir() } }
    DBus.SignalWatcher {
        busType: DBus.BusType.Session; service: "org.tahoe.Shell"; path: "/Shell"; iface: "org.tahoe.Shell"
        function dbusairpodsCambiado(t) { espera.stop(); r.leerAir(t) }
    }
    component Cascos: Item { // los dos auriculares
        id: k
        property color tinta: Kirigami.Theme.textColor
        width: 17; height: 14
        Repeater { model: 2
            Shape { required property int index; width: 17; height: 14; preferredRendererType: Shape.CurveRenderer
                transform: Scale { origin.x: 8.5; xScale: index ? -1 : 1 }
                ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: k.tinta
                    PathSvg { path: "M4 .6A3.5 3.5 0 0 1 7.5 4.1A3.4 3.4 0 0 1 4.2 7.4H3.6V12.2A1.3 1.3 0 0 1 1 12.2V3.8A3.2 3.2 0 0 1 4 .6Z" } } } }
    }

    // La pila: contorno tenue, relleno según la carga y un rayo si está enchufada
    component Pila: Item {
        id: p
        property color tinta: Kirigami.Theme.textColor
        readonly property bool blanca: tinta.hslLightness > .5
        width: 27; height: 13
        Rectangle { width: 24; height: 13; radius: 4.2; color: "transparent"; border { width: 1; color: Qt.alpha(p.tinta, .45) } }
        Rectangle { x: 25; y: 4.5; width: 1.6; height: 4; radius: .8; color: Qt.alpha(p.tinta, .5) }
        Rectangle {
            x: 2; y: 2; height: 9; radius: 2.6; width: Math.max(2.5, 20 * r.nivel / 100)
            color: r.baja ? "#ff3b30" : r.ahorro ? "#ffcc00" : r.enchufado ? "#34c759" : p.tinta
        }
        Shape { // rayo
            visible: r.enchufado; x: 7; y: -1; width: 10; height: 15; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: 1.6; strokeColor: p.blanca ? "#1d1d1f" : "white"; fillColor: p.tinta; joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M6.3 .8 L1 8.4 H4.6 L3.7 14.2 L9 6.6 H5.4 Z" } }
        }
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: fila.implicitWidth + 16; Layout.preferredWidth: fila.implicitWidth + 16
        onClicked: r.expanded = !r.expanded
        Rectangle { anchors { fill: parent; margins: 3 } radius: height / 2; color: Kirigami.Theme.textColor; opacity: r.expanded ? .16 : 0 }
        Row {
            id: fila
            anchors.centerIn: parent; spacing: 5
            Cascos { visible: r.airpods !== null; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: r.airpods !== null; rightPadding: 9; anchors.verticalCenter: parent.verticalCenter; text: r.nivelAir < 0 ? "—" : r.nivelAir + " %"; font { family: "Inter"; pixelSize: 12; weight: Font.Medium } color: r.nivelAir >= 0 && r.nivelAir <= 20 ? "#ff453a" : Kirigami.Theme.textColor }
            Text { anchors.verticalCenter: parent.verticalCenter; text: r.nivel + " %"; font { family: "Inter"; pixelSize: 12; weight: Font.Medium } color: Kirigami.Theme.textColor }
            Pila { anchors.verticalCenter: parent.verticalCenter }
        }
    }
    fullRepresentation: ColumnLayout {
        id: menu
        spacing: 0
        Layout.preferredWidth: 270; Layout.minimumWidth: 270; Layout.maximumWidth: 270
        Layout.preferredHeight: implicitHeight; Layout.minimumHeight: implicitHeight; Layout.maximumHeight: implicitHeight
        component Linea: Rectangle { Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; Layout.topMargin: 6; Layout.bottomMargin: 6; implicitHeight: 1; color: Kirigami.Theme.textColor; opacity: .13 }
        component Nota: Text { Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; elide: Text.ElideRight; font { family: "Inter"; pixelSize: 12 } color: Kirigami.Theme.textColor; opacity: .62 }
        component Op: Rectangle {
            id: op
            property string t; property bool marca: false; property bool sangria: false
            signal hacer()
            Layout.fillWidth: true; implicitHeight: 26; radius: 9; color: zona.containsMouse ? "#0a84ff" : "transparent"
            Text { visible: op.marca; x: 11; anchors.verticalCenter: parent.verticalCenter; text: "✓"; font { pixelSize: 13; weight: Font.DemiBold } color: nombre.color }
            Text { id: nombre; x: op.sangria ? 30 : 12; anchors.verticalCenter: parent.verticalCenter; text: op.t; font { family: "Inter"; pixelSize: 13 } color: zona.containsMouse ? "white" : Kirigami.Theme.textColor }
            MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: op.hacer() }
        }
        Item {
            Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 24
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "Batería"; font { family: "Inter"; pixelSize: 13; weight: Font.Bold } color: Kirigami.Theme.textColor }
            Text { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: r.nivel + " %"; font { family: "Inter"; pixelSize: 13 } color: Kirigami.Theme.textColor; opacity: .62 }
        }
        Nota { text: r.tiempo }
        Nota { Layout.topMargin: 2; text: "Fuente de alimentación: " + (r.enchufado ? "adaptador" : "batería") }
        Linea { visible: r.airpods !== null }
        Text { visible: r.airpods !== null; Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; Layout.bottomMargin: 2; elide: Text.ElideRight; textFormat: Text.PlainText; text: r.airpods?.nombre ?? ""; font { family: "Inter"; pixelSize: 13; weight: Font.Bold } color: Kirigami.Theme.textColor }
        Repeater {
            model: r.airpods ? ["Izquierdo", "Derecho", "Caja"] : []
            Item { id: au; required property string modelData; required property int index
                readonly property var n: r.airpods?.niveles[index] ?? { q: -1, carga: false }
                Layout.fillWidth: true; implicitHeight: 21
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: au.modelData; font { family: "Inter"; pixelSize: 13 } color: Kirigami.Theme.textColor }
                Text { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: au.n.q < 0 ? "—" : (au.n.carga ? "Cargando, " : "") + au.n.q + " %"; font { family: "Inter"; pixelSize: 13 } color: au.n.q >= 0 && au.n.q <= 20 && !au.n.carga ? "#ff453a" : Kirigami.Theme.textColor; opacity: color == "#ff453a" ? 1 : .62 } }
        }
        Linea { visible: perfil.profiles.length > 0 }
        Nota { visible: perfil.profiles.length > 0; Layout.bottomMargin: 3; text: "Modo de energía"; font.weight: Font.DemiBold }
        Repeater {
            model: [["power-saver", "Bajo consumo"], ["balanced", "Automático"], ["performance", "Alto rendimiento"]].filter(x => perfil.profiles.includes(x[0]))
            Op { required property var modelData; sangria: true; t: modelData[1]; marca: perfil.activeProfile === modelData[0]; onHacer: perfil.setProfile(modelData[0]) }
        }
        Linea {}
        Op { t: "Ajustes de batería…"; onHacer: { r.expanded = false; KCM.KCMLauncher.openSystemSettings("kcm_powerdevilprofilesconfig") } }
    }
}
