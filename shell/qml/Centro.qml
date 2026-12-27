import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.layershell as LayerShell

// Centro de notificaciones: historial y calendario
Capa {
    id: v
    required property var avisos
    title: "Centro de notificaciones"
    LayerShell.Window.scope: "centro"
    lamina: marco
    property date hoy: new Date()
    property date mes: new Date()
    property date sel: new Date()      // día cuyos eventos se enseñan
    property bool gestion: false       // lista de calendarios y casilla para añadir
    property string fallo: ""
    readonly property date primero: new Date(mes.getFullYear(), mes.getMonth(), 1 - (mes.getDay() + 6) % 7)
    property var porDia: ({})
    function clave(d) { return d.toLocaleString(es, "yyyy-MM-dd") }
    function repasar() {
        if (!visible) return
        const m = {}, a = primero
        const mas = (l) => { for (const e of l) (m[e.dia] = m[e.dia] || []).push(e) }
        mas(agenda.eventos(a, new Date(a.getFullYear(), a.getMonth(), a.getDate() + 41)))
        if (!m[clave(sel)]) mas(agenda.eventos(sel, sel).filter(e => !m[e.dia] || !m[e.dia].some(x => x.id === e.id)))
        porDia = m
    }
    onPrimeroChanged: Qt.callLater(repasar)
    onVisibleChanged: if (!visible) { met.cerrar(); alar.cerrar(); gestion = false; fallo = "" }
    Connections { target: agenda
        function onCambiado() { Qt.callLater(v.repasar) }
        function onAnadido(e) { v.fallo = e; if (!e) url.text = "" } }
    readonly property var es: Qt.locale("es_ES")
    function alternar() { visible ? cerrar() : abrir() }
    function abrir() { hoy = new Date(); sel = hoy; agenda.refrescar(true); tiempo.refrescar(); mes = new Date(hoy.getFullYear(), hoy.getMonth(), 1); visible = true; repasar(); requestActivate(); teclas.forceActiveFocus() }
    function cristal() {
        if (!visible) return
        let l = []
        const poner = (m) => { const p = m.mapToItem(null, 0, 0); l.push({ x: p.x, y: p.y, w: m.width, h: m.height, r: m.radio }) }
        poner(met); poner(cal); poner(alar); if (cab.visible) poner(cab)
        for (const m of lista.contentItem.children) if (m.esModulo && m.visible) {
            const p = m.mapToItem(null, 0, 0), a = Math.max(p.y, marco.y + lista.y), b = Math.min(p.y + m.height, marco.y + lista.y + lista.height)
            if (b - a > 8) l.push({ x: p.x, y: a, w: m.width, h: b - a, r: Math.min(m.radio, (b - a) / 2) })
        }
        shell.cristales(v, l)
    }
    Item { id: teclas; Keys.onEscapePressed: v.cerrar() }
    Item {
        id: marco
        readonly property real radio: 22
        x: v.width - width - 12; y: 40; width: 340; height: v.height - 150
        Meteo { id: met; width: parent.width; hoy: v.hoy; sel: v.sel; onSoltar: teclas.forceActiveFocus(); onHeightChanged: Qt.callLater(v.cristal) }
        Item { // calendario
            id: cal
            y: met.height + 12
            onYChanged: Qt.callLater(v.cristal)
            readonly property real radio: 26
            width: parent.width; height: 290 + pie.height + 16
            onHeightChanged: Qt.callLater(v.cristal)
            Cristal { anchors.fill: parent; radio: 26; tinte: Qt.rgba(.97, .97, .99, .62) }
            Text { x: 18; y: 14; text: v.mes.toLocaleString(v.es, "MMMM yyyy").replace(/^./, c => c.toUpperCase()); font { pixelSize: 15; weight: Font.Bold } color: Tema.tinta }
            Row { anchors { right: parent.right; rightMargin: 12 } y: 8; spacing: 4
                Repeater { model: [["‹", -1], ["•", 0], ["›", 1]]
                    Rectangle { required property var modelData; width: 28; height: 28; radius: 14; color: Tema.velo(mm.containsMouse ? .1 : 0)
                        Text { anchors.centerIn: parent; text: parent.modelData[0]; font.pixelSize: 18; color: Tema.tinta }
                        MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: { const d = parent.modelData[1], b = d ? v.mes : v.hoy; v.mes = new Date(b.getFullYear(), b.getMonth() + d, 1); if (!d) v.sel = v.hoy } } } } }
            Grid {
                x: 10; y: 44; columns: 7
                Repeater { model: ["L", "M", "X", "J", "V", "S", "D"]
                    Text { required property string modelData; width: (cal.width - 20) / 7; height: 24; horizontalAlignment: Text.AlignHCenter; text: modelData; font { pixelSize: 11; weight: Font.DemiBold } color: Tema.tenue } }
                Repeater { model: 42
                    Item {
                        id: dia
                        required property int index
                        readonly property date d: new Date(v.mes.getFullYear(), v.mes.getMonth(), 1 - (v.mes.getDay() + 6) % 7 + index)
                        readonly property bool esHoy: d.toDateString() === v.hoy.toDateString()
                        width: (cal.width - 20) / 7; height: 34
                        readonly property bool elegido: d.toDateString() === v.sel.toDateString()
                        readonly property int n: (v.porDia[v.clave(d)] || []).length
                        Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: Tema.velo(dia.elegido ? .14 : dm.containsMouse ? .06 : 0); visible: !dia.esHoy }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { v.sel = dia.d; v.gestion = false } }
                        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 26; spacing: 2; opacity: dia.d.getMonth() === v.mes.getMonth() || dia.esHoy ? 1 : .3
                            Repeater { model: Math.min(3, dia.n); Rectangle { width: 3.5; height: 3.5; radius: 1.75; color: dia.esHoy ? "white" : Tema.tinta } } }
                        Rectangle { z: -1; anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: "#ff3b30"; visible: dia.esHoy }
                        Text { anchors { centerIn: parent; verticalCenterOffset: dia.n ? -2 : 0 } text: dia.d.getDate(); font { pixelSize: 13; weight: dia.esHoy ? Font.Bold : Font.Normal }
                            color: dia.esHoy ? "white" : Tema.tinta; opacity: dia.d.getMonth() === v.mes.getMonth() || dia.esHoy ? 1 : .3 }
                    } }
            }
            Rectangle { x: 18; y: 280; width: parent.width - 36; height: 1; color: Tema.velo(.1) }
            Column { // eventos del día elegido, o los calendarios
                id: pie
                x: 18; y: 290; width: parent.width - 36; spacing: 8
                Item {
                    width: parent.width; height: 20
                    Text { anchors.verticalCenter: parent.verticalCenter; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta
                        text: v.gestion ? "Calendarios" : v.sel.toDateString() === v.hoy.toDateString() ? "Hoy" : v.sel.toLocaleString(v.es, "dddd d 'de' MMMM").replace(/^./, c => c.toUpperCase()) }
                    Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: v.gestion ? "Listo" : agenda.fuentes.length ? "Calendarios" : "Añadir calendario"; font.pixelSize: 12; color: Tema.enlace
                        MouseArea { anchors { fill: parent; margins: -8 } onClicked: { v.gestion = !v.gestion; v.fallo = ""; if (v.gestion) url.forceActiveFocus(); else teclas.forceActiveFocus() } } }
                }
                Text { visible: !v.gestion && !evs.count; text: agenda.fuentes.length ? "Sin eventos" : "Añade tu calendario de Google o de Outlook para ver aquí tus eventos."; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: Tema.tenue }
                ListView {
                    id: evs
                    visible: !v.gestion && count > 0; width: parent.width; height: Math.min(contentHeight, 4 * 42 + 18); clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                    model: v.porDia[v.clave(v.sel)] || []
                    delegate: Item {
                        id: ev
                        required property var modelData
                        readonly property bool pasado: !modelData.todo && modelData.final < v.hoy.getTime() / 1000
                        width: evs.width; height: 36; opacity: pasado ? .5 : 1
                        Rectangle { y: 2; width: 3; height: 32; radius: 1.5; color: Tema.tinta }
                        Text { x: 12; y: 1; width: parent.width - 12 - (en.visible ? en.width + 8 : 0); elide: Text.ElideRight; textFormat: Text.PlainText; text: ev.modelData.titulo; font { pixelSize: 13; weight: Font.Medium } color: Tema.tinta }
                        Text { x: 12; y: 19; width: parent.width - 12 - (en.visible ? en.width + 8 : 0); elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: 11; color: Tema.tenue
                            text: { const e = ev.modelData, h = e.todo ? "Todo el día" : !e.hora ? "Hasta las " + e.fin : e.hora + (e.fin ? " – " + e.fin : "")
                                return [h, /^https?:/.test(e.lugar) ? "" : e.lugar, agenda.fuentes.length > 1 ? e.calendario : ""].filter(x => x).join("  ·  ") } }
                        Rectangle { id: en; visible: ev.modelData.enlace !== "" && !ev.pasado; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: et.implicitWidth + 22; height: 24; radius: 12; color: Tema.velo(eh.containsMouse ? .18 : .1)
                            Text { id: et; anchors.centerIn: parent; text: "Entrar"; font { pixelSize: 12; weight: Font.DemiBold } color: Tema.tinta }
                            MouseArea { id: eh; anchors.fill: parent; hoverEnabled: true; onClicked: { v.cerrar(); shell.abrir(ev.modelData.enlace) } } }
                    }
                }
                Repeater {
                    model: v.gestion ? agenda.fuentes : []
                    Item {
                        id: fu
                        required property var modelData
                        width: pie.width; height: modelData.fallo ? 34 : 22
                        Text { width: parent.width - 60; elide: Text.ElideRight; textFormat: Text.PlainText; text: fu.modelData.nombre; font.pixelSize: 13; color: Tema.tinta }
                        Text { visible: fu.modelData.fallo !== ""; y: 18; text: fu.modelData.fallo; font.pixelSize: 11; color: Tema.tenue }
                        Text { anchors.right: parent.right; text: "Quitar"; font.pixelSize: 12; color: Tema.enlace; MouseArea { anchors { fill: parent; margins: -5 } onClicked: agenda.quitar(fu.modelData.id) } }
                    }
                }
                Rectangle {
                    visible: v.gestion; width: parent.width; height: 32; radius: 10; color: Tema.campo
                    TextInput { id: url; anchors { fill: parent; leftMargin: 11; rightMargin: 74 } verticalAlignment: TextInput.AlignVCenter; clip: true; font.pixelSize: 13; color: Tema.tinta; selectByMouse: true; selectionColor: "#0a84ff"
                        Keys.onEscapePressed: v.cerrar(); onTextEdited: v.fallo = ""
                        onAccepted: if (text.trim()) agenda.anadir(text)
                        Text { anchors.verticalCenter: parent.verticalCenter; visible: !url.text; text: "Dirección privada (.ics)"; font.pixelSize: 13; color: Tema.flojo } }
                    Text { anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter } text: agenda.ocupada ? "…" : url.text ? "Añadir" : "Pegar"; font { pixelSize: 12; weight: Font.DemiBold } color: Tema.enlace
                        MouseArea { anchors { fill: parent; margins: -8 } onClicked: { url.forceActiveFocus(); if (url.text) url.accepted(); else url.paste() } } }
                }
                Text { visible: v.gestion; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 11; color: Tema.tenue
                    text: v.fallo || "Google: Configuración › tu calendario › Dirección secreta en formato iCal.\nOutlook: Configuración › Calendario › Calendarios compartidos › Publicar › ICS." }
            }
        }
        Alarmas { id: alar; y: cal.y + cal.height + 12; width: parent.width; hoy: v.hoy; onSoltar: teclas.forceActiveFocus(); onYChanged: Qt.callLater(v.cristal); onHeightChanged: Qt.callLater(v.cristal) }
        Item {
            id: cab
            readonly property real radio: 15
            y: alar.y + alar.height + 12; height: 30; width: tc.implicitWidth + 28 + (lista.count ? 62 : 0)
            Cristal { anchors.fill: parent; radio: 15; tinte: Qt.rgba(.97, .97, .99, .62) }
            Text { id: tc; x: 14; anchors.verticalCenter: parent.verticalCenter; text: lista.count ? "Notificaciones" : "No hay notificaciones"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Text { visible: lista.count > 0; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "Borrar"; font.pixelSize: 13; color: Tema.enlace
                MouseArea { anchors { fill: parent; margins: -8 } onClicked: v.avisos.borrarTodo() } }
            onWidthChanged: Qt.callLater(v.cristal)
        }
        ListView {
            id: lista
            y: cab.y + 42; width: parent.width; height: Math.max(0, Math.min(contentHeight, marco.height - y)); spacing: 8; clip: true
            model: v.avisos.historial
            onContentYChanged: Qt.callLater(v.cristal)
            onContentHeightChanged: Qt.callLater(v.cristal)
            onCountChanged: Qt.callLater(v.cristal)
            delegate: Aviso {
                id: av
                required property var model
                dato: model; width: lista.width
                onMovido: v.cristal()
                onPulsado: { v.cerrar(); v.avisos.pulsar(dato) }
                onCerrado: { const a = v.avisos, id = dato.ident; a.cerrarAviso(id); a.olvidar(id) }
                onAccion: n => { const a = v.avisos, id = dato.ident; v.cerrar(); a.responder(id, n); a.olvidar(id) }
            }
        }
    }
}
