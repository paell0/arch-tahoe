import QtQuick
import org.kde.kwin

// Un espacio a pantalla completa: su fondo y sus ventanas repartidas sin taparse
Item {
    id: e
    required property var vista
    required property var ventanas
    required property var espacio
    required property bool esActual
    readonly property var ef: vista.ef
    readonly property bool soloApp: ef.modo === "app"
    readonly property real a: vista.a

    DesktopBackground { anchors.fill: parent; desktop: e.espacio; activity: Workspace.currentActivity; outputName: e.vista.pantalla.name }
    Rectangle { anchors.fill: parent; color: "black"; opacity: (e.soloApp ? .38 : .12) * e.a }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: e.ef.cerrar() }

    // Reparto: filas por altura en pantalla y, dentro de cada una, de izquierda a derecha.
    // Todas con la misma escala, la mayor que quepa, para que cada ventana siga cerca de donde estaba.
    readonly property var plano: {
        let l = [], r = {}
        for (let i = 0; i < rep.count; i++) {
            const d = rep.itemAt(i)
            if (d && d.cuenta) l.push({ id: "" + d.window.internalId, x: d.nx, y: d.ny, w: d.nw, h: d.nh })
        }
        const n = l.length
        if (!n) return r
        const arriba = soloApp ? 60 : vista.franjaAbierta && esActual ? 212 : 78, zona = { x: 56, y: arriba, w: width - 112, h: height - arriba - 130 }, hueco = 34
        l.sort((p, q) => (p.y + p.h / 2) - (q.y + q.h / 2) || p.x - q.x)
        let mejor = null
        for (let f = 1; f <= n; f++) {
            let filas = [], de = 0
            for (let k = 0; k < f; k++) { const c = Math.floor((n - de) / (f - k)); filas.push(l.slice(de, de + c)); de += c }
            let s = 1, altos = 0
            for (const fila of filas) {
                s = Math.min(s, (zona.w - hueco * (fila.length - 1)) / fila.reduce((t, u) => t + u.w, 0))
                altos += Math.max(...fila.map(u => u.h))
            }
            s = Math.min(s, (zona.h - hueco * (f - 1)) / altos)
            if (s > 0 && (!mejor || s > mejor.s + .015)) mejor = { s: s, filas: filas, alto: altos * s + hueco * (f - 1) }
        }
        if (!mejor) return r
        let y = zona.y + (zona.h - mejor.alto) / 2
        for (const fila of mejor.filas) {
            fila.sort((p, q) => (p.x + p.w / 2) - (q.x + q.w / 2))
            const alto = Math.max(...fila.map(u => u.h)) * mejor.s
            let x = zona.x + (zona.w - fila.reduce((t, u) => t + u.w * mejor.s, 0) - hueco * (fila.length - 1)) / 2
            for (const u of fila) {
                r[u.id] = Qt.rect(x, y + (alto - u.h * mejor.s) / 2, u.w * mejor.s, u.h * mejor.s)
                x += u.w * mejor.s + hueco
            }
            y += alto + hueco
        }
        return r
    }

    Repeater {
        id: rep
        model: WindowFilterModel {
            windowModel: e.ventanas; desktop: e.espacio; activity: Workspace.currentActivity; screenName: e.vista.pantalla.name
            minimizedWindows: true
            windowType: ~WindowFilterModel.Dock & ~WindowFilterModel.Desktop & ~WindowFilterModel.Notification & ~WindowFilterModel.CriticalNotification
        }
        Item {
            id: t
            required property var window
            readonly property bool deLaApp: window.resourceClass === e.ef.clase
            readonly property bool cuenta: !window.skipSwitcher && !window.hidden && !window.deleted
                && (e.soloApp ? deLaApp : !window.minimized)
            readonly property real nx: window.x - e.vista.geo.x
            readonly property real ny: window.y - e.vista.geo.y
            readonly property real nw: window.width
            readonly property real nh: window.height
            readonly property var fin: e.plano["" + window.internalId] ?? Qt.rect(nx, ny, nw, nh)
            // al abrirse o cerrarse una ventana, las demás se recolocan con suavidad
            property real fx: fin.x; property real fy: fin.y; property real fw: fin.width; property real fh: fin.height
            readonly property bool suave: e.a === 1
            Behavior on fx { enabled: t.suave; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on fy { enabled: t.suave; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on fw { enabled: t.suave; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on fh { enabled: t.suave; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            x: nx + (fx - nx) * e.a; y: ny + (fy - ny) * e.a
            width: nw + (fw - nw) * e.a; height: nh + (fh - nh) * e.a
            z: arrastre.active || vuelta.running ? 1e6 : window.stackingOrder
            visible: opacity > 0
            opacity: cuenta ? (window.minimized ? e.a : 1) : window.minimized || window.hidden ? 0 : 1 - e.a

            WindowThumbnail {
                id: mini
                wId: t.window.internalId
                width: t.width; height: t.height
                // al llevarla hacia la franja encoge alrededor del cursor
                property real encoge: arrastre.active ? Math.max(.3, Math.min(1, (arrastre.centroid.scenePosition.y - 40) / 260)) : 1
                Behavior on encoge { NumberAnimation { duration: 120 } }
                transform: Scale { origin.x: arrastre.centroid.pressPosition.x; origin.y: arrastre.centroid.pressPosition.y; xScale: mini.encoge; yScale: mini.encoge }
            }
            ParallelAnimation {
                id: vuelta
                NumberAnimation { target: mini; property: "x"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { target: mini; property: "y"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            }
            Rectangle { // contorno bajo el cursor
                anchors { fill: parent; margins: -5 }
                radius: 16 * t.width / Math.max(1, t.nw) + 5
                color: "transparent"; border { width: 4; color: "#0a84ff" }
                opacity: sobre.hovered && t.cuenta && e.a === 1 && !e.vista.arrastrada ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 90 } }
            }
            Rectangle { // título
                readonly property bool ver: t.cuenta && !arrastre.active && (sobre.hovered || e.soloApp)
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 6 }
                width: Math.min(Math.max(t.width, 160), rotulo.implicitWidth + 24); height: 26; radius: 13
                color: Qt.rgba(.1, .1, .11, .78); border { width: 1; color: Qt.rgba(1, 1, 1, .16) }
                opacity: ver ? Math.max(0, e.a * 3 - 2) : 0
                visible: opacity > 0
                Text { id: rotulo; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: t.window.caption; textFormat: Text.PlainText; elide: Text.ElideRight; font { family: "Inter"; pixelSize: 12; weight: Font.Medium } color: "white" }
            }
            HoverHandler { id: sobre; enabled: t.cuenta }
            TapHandler {
                enabled: t.cuenta
                acceptedButtons: Qt.LeftButton
                onTapped: { t.window.minimized = false; Workspace.activeWindow = t.window; e.ef.cerrar() }
            }
            DragHandler {
                id: arrastre
                enabled: t.cuenta && !e.soloApp
                target: mini
                onCentroidChanged: if (active) e.vista.resaltar(centroid.scenePosition)
                onActiveChanged: {
                    if (active) { e.vista.arrastrada = t.window; punto = Qt.binding(() => active ? centroid.scenePosition : punto); return }
                    e.vista.resaltar(null)
                    const w = t.window
                    e.vista.arrastrada = null
                    if (!e.vista.soltarEn(w, ultimo)) vuelta.restart()
                }
                property point punto
                property point ultimo
                onPuntoChanged: if (active) ultimo = punto
            }
        }
    }
}
