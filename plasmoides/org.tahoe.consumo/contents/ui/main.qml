import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

// Lo que queda de la semana en Claude, Codex y Antigravity. Lo calcula tahoe-shell; aquí solo se pinta.
PlasmoidItem {
    id: r
    toolTipMainText: ""; toolTipSubText: ""   // como en el Mac, sin etiqueta al pasar el ratón
    preferredRepresentation: fullRepresentation
    property var datos: []
    function leer(t) { r.datos = String(t).split(",").filter(x => x).map(x => { const m = x.match(/^(\w+)=(\d+)(!?)$/); return m ? { de: m[1], q: m[2], poco: m[3] === "!" } : null }).filter(x => x) }
    function llamar(m) { return DBus.SessionBus.asyncCall({ service: "org.tahoe.Shell", path: "/Shell", iface: "org.tahoe.Shell", member: m }) }
    function preguntar() { const p = llamar("consumoResumen"); p.finished.connect(() => { if (p.isValid && !p.isError) { r.leer(p.value); espera.stop() } }) }
    Timer { id: espera; interval: 1500; repeat: true; running: true; triggeredOnStart: true; property int n: 0; onTriggered: { if (++n > 20) stop(); r.preguntar() } }
    DBus.SignalWatcher {
        busType: DBus.BusType.Session; service: "org.tahoe.Shell"; path: "/Shell"; iface: "org.tahoe.Shell"
        function dbusconsumoCambiado(t) { r.leer(t) }
    }
    component Glifo: Shape { // los mismos trazos que shell/qml/Glifo.qml
        id: g
        property string de; property color tinta: Kirigami.Theme.textColor
        width: 14; height: 14; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: 1.9; strokeColor: g.tinta; fillColor: g.de === "antigravity" ? g.tinta : "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.de === "claude" ? "M7 1V13M1 7H13M2.8 2.8L11.2 11.2M11.2 2.8L2.8 11.2" : g.de === "antigravity" ? "M7 .8C7.5 4.8 9.2 6.5 13.2 7C9.2 7.5 7.5 9.2 7 13.2C6.5 9.2 4.8 7.5 .8 7C4.8 6.5 6.5 4.8 7 .8Z" : "M2 3L6 7L2 11M8 11.5H12.5" } }
    }
    fullRepresentation: MouseArea {
        Layout.minimumWidth: fila.implicitWidth + 18; Layout.preferredWidth: fila.implicitWidth + 18; Layout.maximumWidth: fila.implicitWidth + 18
        onClicked: r.llamar("consumo")
        Row {
            id: fila
            anchors.centerIn: parent; spacing: 11
            Repeater {
                model: r.datos
                Row { id: uno; required property var modelData; spacing: 5
                    Item { // anillo con la marca dentro
                        id: aro
                        readonly property color tono: uno.modelData.poco ? "#ff453a" : uno.modelData.de === "claude" ? "#de7a58" : uno.modelData.de === "antigravity" ? "#5b9bff" : Kirigami.Theme.textColor
                        anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20
                        component Arco: Shape { id: ar; property real vuelta: 360; property color c; anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                            ShapePath { strokeWidth: 2.4; strokeColor: ar.c; fillColor: "transparent"; capStyle: ar.vuelta < 360 ? ShapePath.RoundCap : ShapePath.FlatCap
                                PathAngleArc { centerX: 10; centerY: 10; radiusX: 8.6; radiusY: 8.6; startAngle: -90; sweepAngle: ar.vuelta } } }
                        Arco { c: Qt.alpha(Kirigami.Theme.textColor, .22) }
                        Arco { visible: uno.modelData.q > 0; c: aro.tono; vuelta: uno.modelData.q * 3.6 }
                        Glifo { anchors.centerIn: parent; de: uno.modelData.de; scale: .58 }
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: uno.modelData.q + " %"; font { family: "Inter"; pixelSize: 12; weight: Font.Medium } color: uno.modelData.poco ? "#ff453a" : Kirigami.Theme.textColor } }
            }
            Glifo { visible: !r.datos.length; anchors.verticalCenter: parent.verticalCenter; de: "claude"; opacity: .6 }
        }
    }
}
