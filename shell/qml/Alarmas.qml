import QtQuick
import Tahoe
// Tarjeta de alarmas del centro de notificaciones: plegada enseña la próxima; abierta, la lista y el editor
Item {
    id: t
    property date hoy
    property bool abierta: false
    property bool editando: false
    property string cual: ""      // id que se edita; vacío, nueva
    property int dias: 0
    signal soltar()
    readonly property real radio: abierta ? 26 : 23
    readonly property var es: Qt.locale("es_ES")
    readonly property var letras: ["L", "M", "X", "J", "V", "S", "D"]
    function cuando(s) {
        const d = new Date(s * 1000), h = d.toLocaleString(es, "HH:mm"), n = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate(), 12) - new Date(hoy.getFullYear(), hoy.getMonth(), hoy.getDate(), 12)) / 86400000)
        return (n === 0 ? "Hoy" : n === 1 ? "Mañana" : d.toLocaleString(es, "dddd").replace(/^./, c => c.toUpperCase())) + " a las " + h
    }
    function repite(a) {
        const d = a.dias
        if (!d) return a.activa ? cuando(a.cuando).replace(/ a las.*/, "") : "Una vez"
        if (d === 127) return "Todos los días"
        if (d === 31) return "De lunes a viernes"
        if (d === 96) return "Fines de semana"
        return ["lun", "mar", "mié", "jue", "vie", "sáb", "dom"].filter((x, i) => d >> i & 1).join(", ").replace(/^./, c => c.toUpperCase())
    }
    function editar(a) {
        const n = new Date(hoy.getTime() + 3600000)
        cual = a ? a.id : ""; dias = a ? a.dias : 0; nombre.text = a ? a.etiqueta : ""
        hh.text = a ? a.hora.slice(0, 2) : String(n.getHours()).padStart(2, "0"); mm.text = a ? a.hora.slice(3) : "00"
        editando = true; hh.forceActiveFocus(); hh.selectAll()
    }
    function guardar() { alarmas.guardar(cual, Number(hh.text), Number(mm.text), dias, nombre.text); editando = false; soltar() }
    function abrir() { abierta = true; if (!alarmas.lista.length) editar(null) }
    function cerrar() { if (!abierta) return; abierta = editando = false; soltar() }
    height: abierta ? col.height + 28 : 46

    Cristal { anchors.fill: parent; radio: t.radio; tinte: Qt.rgba(.97, .97, .99, .62) }
    Item {
        anchors.fill: parent; visible: !t.abierta
        Campana { x: 17; anchors.verticalCenter: parent.verticalCenter }
        Text { x: 48; anchors.verticalCenter: parent.verticalCenter; text: "Alarmas"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
        Text { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } font.pixelSize: 12; color: alarmas.proxima ? Tema.tenue : Tema.enlace
            text: alarmas.proxima ? t.cuando(alarmas.proxima) : alarmas.lista.length ? "Ninguna activa" : "Añadir" }
        MouseArea { anchors.fill: parent; onClicked: t.abrir() }
    }
    component Enlace: Text { id: en; signal hacer(); font.pixelSize: 12; color: Tema.enlace; MouseArea { anchors { fill: parent; margins: -7 } onClicked: en.hacer() } }
    Column {
        id: col
        visible: t.abierta; x: 18; y: 14; width: parent.width - 36; spacing: 8
        Item { width: parent.width; height: 20
            Text { text: !t.editando ? "Alarmas" : t.cual ? "Cambiar alarma" : "Nueva alarma"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Row { anchors.right: parent.right; spacing: 16; visible: !t.editando
                Enlace { text: "Nueva"; onHacer: t.editar(null) }
                Enlace { text: "Listo"; onHacer: t.cerrar() } } }
        Item { visible: !t.editando && alarmas.pospuesta.cuando > 0; width: parent.width; height: 24
            Text { anchors.verticalCenter: parent.verticalCenter; text: visible ? "Pospuesta: " + t.cuando(alarmas.pospuesta.cuando).toLowerCase() : ""; font.pixelSize: 12; color: Tema.tinta }
            Enlace { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Cancelar"; onHacer: alarmas.olvidarPospuesta() } }
        ListView {
            id: ls
            visible: !t.editando && count > 0; width: parent.width; height: Math.min(contentHeight, 4 * 50); clip: true; boundsBehavior: Flickable.StopAtBounds
            model: alarmas.lista
            delegate: Item {
                id: al
                required property var modelData; required property int index
                width: ls.width; height: 50
                Rectangle { visible: al.index > 0; width: parent.width; height: 1; color: Tema.velo(.1) }
                MouseArea { anchors.fill: parent; onClicked: t.editar(al.modelData) }
                Text { id: ho; anchors.verticalCenter: parent.verticalCenter; text: al.modelData.hora; opacity: al.modelData.activa ? 1 : .45; font { pixelSize: 27; weight: Font.Light; features: { "tnum": 1 } } color: Tema.tinta }
                Column { anchors { left: ho.right; leftMargin: 13; right: inter.left; rightMargin: 10; verticalCenter: parent.verticalCenter } opacity: al.modelData.activa ? 1 : .5; spacing: 1
                    Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: al.modelData.etiqueta; font { pixelSize: 13; weight: Font.Medium } color: Tema.tinta }
                    Text { width: parent.width; elide: Text.ElideRight; text: t.repite(al.modelData); font.pixelSize: 11; color: Tema.tenue } }
                Rectangle { id: inter; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 40; height: 24; radius: 12; color: al.modelData.activa ? "#34c759" : Tema.velo(.2)
                    Rectangle { y: 2; x: al.modelData.activa ? 18 : 2; width: 20; height: 20; radius: 10; color: "white" }
                    MouseArea { anchors { fill: parent; margins: -6 } onClicked: alarmas.activar(al.modelData.id, !al.modelData.activa) } }
            }
        }
        Text { visible: !t.editando && !ls.count; text: "No hay alarmas"; font.pixelSize: 12; color: Tema.tenue }
        Row { // hora: se escribe, o se cambia con la rueda y las flechas
            visible: t.editando; anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            component Cifra: Rectangle {
                id: ci
                property alias entrada: tx; property alias text: tx.text; property int tope; property int salto: 1
                property Item sigue
                function mover(n) { tx.text = String((Number(tx.text) + n + tope) % tope).padStart(2, "0"); tx.selectAll() }
                function forceActiveFocus() { tx.forceActiveFocus() }
                function selectAll() { tx.selectAll() }
                width: 78; height: 58; radius: 14; color: tx.activeFocus ? Tema.velo(.16) : Tema.velo(.08)
                TextInput { id: tx; anchors.fill: parent; horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter; maximumLength: 2; inputMethodHints: Qt.ImhDigitsOnly
                    validator: IntValidator { bottom: 0; top: ci.tope - 1 }
                    font { pixelSize: 40; weight: Font.Light; features: { "tnum": 1 } } color: Tema.tinta; selectionColor: "#0a84ff"; selectedTextColor: "white"
                    onTextEdited: if (text.length === 2 && ci.sigue) { ci.sigue.forceActiveFocus(); ci.sigue.selectAll() }
                    onActiveFocusChanged: if (!activeFocus) text = String(Number(text)).padStart(2, "0")
                    Keys.onUpPressed: ci.mover(ci.salto); Keys.onDownPressed: ci.mover(-ci.salto)
                    Keys.onReturnPressed: t.guardar(); Keys.onEnterPressed: t.guardar(); Keys.onEscapePressed: { t.editando = false; t.soltar() }
                    Keys.onTabPressed: { const s = ci.sigue || nombre; s.forceActiveFocus(); s.selectAll() } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: { tx.forceActiveFocus(); tx.selectAll() } } // al pinchar se escribe encima
                WheelHandler { onWheel: e => ci.mover(e.angleDelta.y > 0 ? 1 : -1) }
            }
            Cifra { id: hh; tope: 24; sigue: mm }
            Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; font { pixelSize: 36; weight: Font.Light } color: Tema.tinta }
            Cifra { id: mm; tope: 60; salto: 5 }
        }
        Row { visible: t.editando; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Repeater { model: t.letras
                Rectangle { id: di; required property string modelData; required property int index; readonly property bool si: t.dias >> index & 1
                    width: 34; height: 34; radius: 17; color: si ? Tema.tinta : Tema.velo(.09)
                    Text { anchors.centerIn: parent; text: di.modelData; font { pixelSize: 12; weight: Font.DemiBold } color: di.si ? (Tema.oscuro ? "#1d1d1f" : "white") : Tema.tinta }
                    MouseArea { anchors.fill: parent; onClicked: t.dias ^= 1 << di.index } } } }
        Text { visible: t.editando; anchors.horizontalCenter: parent.horizontalCenter; text: t.dias ? t.repite({ dias: t.dias, activa: true }) : "Sin días marcados, suena una sola vez"; font.pixelSize: 11; color: Tema.tenue }
        Rectangle { visible: t.editando; width: parent.width; height: 32; radius: 10; color: Tema.campo
            TextInput { id: nombre; anchors { fill: parent; leftMargin: 11; rightMargin: 11 } verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 80; font.pixelSize: 13; color: Tema.tinta; selectByMouse: true; selectionColor: "#0a84ff"
                onAccepted: t.guardar(); Keys.onEscapePressed: { t.editando = false; t.soltar() }
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !nombre.text; text: "Etiqueta (opcional)"; font.pixelSize: 13; color: Tema.flojo } } }
        Item { visible: t.editando; width: parent.width; height: 32
            Enlace { visible: t.cual !== ""; anchors.verticalCenter: parent.verticalCenter; text: "Borrar"; color: Tema.oscuro ? "#ff5a50" : "#d92d20"; onHacer: { alarmas.borrar(t.cual); t.editando = false; t.soltar() } }
            Row { anchors.right: parent.right; spacing: 14
                Enlace { anchors.verticalCenter: parent.verticalCenter; text: "Cancelar"; onHacer: { t.editando = false; t.soltar(); if (!alarmas.lista.length) t.cerrar() } }
                Rectangle { width: 84; height: 30; radius: 15; color: Tema.tinta
                    Text { anchors.centerIn: parent; text: "Guardar"; font { pixelSize: 12; weight: Font.DemiBold } color: Tema.oscuro ? "#1d1d1f" : "white" }
                    MouseArea { anchors.fill: parent; onClicked: t.guardar() } } } }
    }
}
