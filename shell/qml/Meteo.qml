import QtQuick
import Tahoe
// Tarjeta del tiempo del centro de notificaciones: ahora y las próximas horas, o el día elegido en el calendario
Item {
    id: t
    property date hoy; property date sel
    property bool buscando: false
    signal soltar()   // devuelve el teclado al panel
    readonly property real radio: 26
    readonly property var es: Qt.locale("es_ES")
    readonly property var d: tiempo.datos
    // Fecha y hora de la ciudad. Sin conexión, los datos guardados pueden ser de ayer: se busca ahora dentro de ellos
    readonly property string reloj: d.current === undefined ? "" : new Date(hoy.getTime() + d.utc_offset_seconds * 1000).toISOString()
    readonly property int hoyI: reloj ? d.daily.time.indexOf(reloj.slice(0, 10)) : -1
    readonly property int horaI: reloj ? d.hourly.time.indexOf(reloj.slice(0, 13) + ":00") : -1
    readonly property bool hay: hoyI >= 0 && horaI >= 0
    readonly property bool frescos: hay && Math.abs(new Date(d.current.time) - new Date(reloj.slice(0, 16))) < 5400000
    readonly property var act: !hay ? { g: 0, c: 0, l: true } : frescos ? { g: d.current.temperature_2m, c: d.current.weather_code, l: d.current.is_day === 1 }
        : { g: d.hourly.temperature_2m[horaI], c: d.hourly.weather_code[horaI], l: d.hourly.is_day[horaI] === 1 }
    readonly property int dia: hay ? Math.max(hoyI, d.daily.time.indexOf(sel.toLocaleString(es, "yyyy-MM-dd"))) : 0
    readonly property bool conDia: hay && d.daily.temperature_2m_max[dia] !== null && d.daily.temperature_2m_max[dia] !== undefined
    readonly property int i: conDia ? dia : Math.max(0, hoyI)
    readonly property bool ahora: i === hoyI || sel.toDateString() === hoy.toDateString()
    readonly property int codigo: !hay ? 0 : ahora ? act.c : d.daily.weather_code[i]
    readonly property bool luz: !hay || !ahora || act.l
    readonly property var horas: {
        if (!hay) return []
        const h = d.hourly, l = [], pon = k => { if (k >= 0 && k < h.time.length && h.temperature_2m[k] !== null) l.push({ hora: h.time[k].slice(11, 13), g: h.temperature_2m[k], c: h.weather_code[k] ?? 3, l: h.is_day[k] !== 0, p: h.precipitation_probability[k] ?? 0 }) }
        if (ahora) { // la hora de la ciudad, no la del ordenador
            for (let j = 1; j <= 6; j++) pon(horaI + j)
        } else for (const x of [8, 11, 14, 17, 20, 23]) pon(i * 24 + x)
        return l
    }
    function grados(x) { return Math.round(x) + "°" }
    function abrir() { buscando = true; casilla.text = ""; tiempo.olvidarBusqueda(); casilla.forceActiveFocus() }
    function cerrar() { if (!buscando) return; buscando = false; espera.stop(); tiempo.olvidarBusqueda(); soltar() }
    height: buscando ? busca.height + 30 : tiempo.ciudad === "" ? 46 : 172
    Connections { target: tiempo; function onCambiado() { if (tiempo.ciudad !== "") t.cerrar() } }

    Cristal { anchors.fill: parent; radio: 26; tinte: Qt.rgba(.97, .97, .99, .62) }
    Rectangle { // el cielo tiñe la tarjeta
        id: cie
        anchors.fill: parent; radius: 26; visible: t.hay && !t.buscando
        readonly property color tono: !t.luz ? "#3a3f8f" : t.codigo <= 2 ? "#2f86ff" : t.codigo <= 48 ? "#8a929e" : t.codigo >= 95 ? "#5a4d8a" : "#4a77a8"
        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(cie.tono, .42) } GradientStop { position: 1; color: Qt.alpha(cie.tono, .06) } }
    }
    Item { // sin ciudad
        anchors.fill: parent; visible: !t.buscando && tiempo.ciudad === ""
        Cielo { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 22; codigo: 2 }
        Text { x: 48; anchors.verticalCenter: parent.verticalCenter; text: "Tiempo"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
        Text { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: "Elegir ciudad"; font.pixelSize: 12; color: Tema.enlace }
        MouseArea { anchors.fill: parent; onClicked: t.abrir() }
    }
    Item {
        anchors.fill: parent; visible: !t.buscando && tiempo.ciudad !== ""
        Text { id: nom; x: 18; y: 13; width: Math.min(implicitWidth, 190); elide: Text.ElideRight; textFormat: Text.PlainText; text: tiempo.ciudad; font { pixelSize: 14; weight: Font.DemiBold; underline: nm.containsMouse } color: Tema.tinta
            MouseArea { id: nm; anchors { fill: parent; margins: -6 } hoverEnabled: true; onClicked: t.abrir() } }
        Text { visible: t.hay && !t.ahora; anchors { left: nom.right; leftMargin: 7; baseline: nom.baseline } text: t.sel.toLocaleString(t.es, "ddd d").replace(".", ""); font.pixelSize: 12; color: Tema.tenue }
        Text { visible: !t.hay; x: 18; y: 40; text: "Esperando los datos…"; font.pixelSize: 12; color: Tema.tenue }
        Item {
            anchors.fill: parent; visible: t.hay
            Text { x: 17; y: 30; text: !t.hay ? "" : t.grados(t.ahora ? t.act.g : t.d.daily.temperature_2m_max[t.i]); font { pixelSize: 42; weight: Font.Light } color: Tema.tinta }
            Cielo { anchors { right: parent.right; rightMargin: 18 } y: 11; width: 32; codigo: t.codigo; dia: t.luz }
            Text { anchors { right: parent.right; rightMargin: 18 } y: 46; font { pixelSize: 12; weight: Font.Medium } color: Tema.tinta
                text: ({ 0: t.luz ? "Soleado" : "Despejado", 1: "Casi despejado", 2: "Intervalos nubosos", 3: "Nublado", 45: "Niebla", 48: "Niebla helada", 65: "Lluvia fuerte", 66: "Lluvia helada", 67: "Lluvia helada", 75: "Nevada fuerte", 82: "Chubascos fuertes" })[t.codigo]
                    || (t.codigo <= 57 ? "Llovizna" : t.codigo <= 67 ? "Lluvia" : t.codigo <= 77 ? "Nieve" : t.codigo <= 82 ? "Chubascos" : t.codigo <= 86 ? "Chubascos de nieve" : "Tormenta") }
            Text { anchors { right: parent.right; rightMargin: 18 } y: 63; font.pixelSize: 12; color: Tema.tenue
                text: { if (!t.hay) return ""; const y = t.d.daily, p = y.precipitation_probability_max[t.i]
                    return (p >= 20 ? "Lluvia " + p + " %   " : "") + (t.ahora ? "Máx. " + t.grados(y.temperature_2m_max[t.i]) + "   " : "") + "Mín. " + t.grados(y.temperature_2m_min[t.i]) } }
            Rectangle { x: 18; y: 88; width: parent.width - 36; height: 1; color: Tema.velo(.12) }
            Row { x: 12; y: 96
                Repeater { model: t.horas
                    Item { id: ho; required property var modelData; width: (t.width - 24) / 6; height: 66
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ho.modelData.hora; font { pixelSize: 11; weight: Font.Medium } color: Tema.tenue }
                        Cielo { anchors.horizontalCenter: parent.horizontalCenter; y: 15; width: 21; codigo: ho.modelData.c; dia: ho.modelData.l }
                        Text { visible: ho.modelData.p >= 20; anchors.horizontalCenter: parent.horizontalCenter; y: 37; text: ho.modelData.p + "%"; font { pixelSize: 9; weight: Font.Bold } color: Tema.oscuro ? "#8cc2ff" : "#1c57b8" }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 49; text: t.grados(ho.modelData.g); font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
                    } }
            }
        }
    }
    Column {
        id: busca
        visible: t.buscando; x: 18; y: 14; width: parent.width - 36; spacing: 8
        Item { width: parent.width; height: 18
            Text { text: "Ciudad"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Row { anchors.right: parent.right; spacing: 14
                Text { visible: tiempo.ciudad !== ""; text: "Quitar"; font.pixelSize: 12; color: Tema.enlace; MouseArea { anchors { fill: parent; margins: -6 } onClicked: { tiempo.quitar(); t.cerrar() } } }
                Text { text: "Cancelar"; font.pixelSize: 12; color: Tema.enlace; MouseArea { anchors { fill: parent; margins: -6 } onClicked: t.cerrar() } } } }
        Rectangle { width: parent.width; height: 32; radius: 10; color: Tema.campo
            TextInput { id: casilla; anchors { fill: parent; leftMargin: 11; rightMargin: 11 } verticalAlignment: TextInput.AlignVCenter; clip: true; font.pixelSize: 13; color: Tema.tinta; selectByMouse: true; selectionColor: "#0a84ff"
                onTextEdited: espera.restart()
                onAccepted: if (tiempo.encontradas.length) tiempo.elegir(0); else { espera.stop(); tiempo.buscar(text) }
                Keys.onEscapePressed: t.cerrar()
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !casilla.text; text: "Escribe tu ciudad"; font.pixelSize: 13; color: Tema.flojo } }
            Timer { id: espera; interval: 450; onTriggered: tiempo.buscar(casilla.text) } }
        Column { width: parent.width
            Repeater { model: t.buscando ? tiempo.encontradas : []
                Rectangle { id: en; required property var modelData; required property int index
                    width: busca.width; height: 38; radius: 9; color: em.containsMouse ? "#0a84ff" : index ? "transparent" : Tema.velo(.07)
                    Text { x: 10; y: 4; width: parent.width - 20; elide: Text.ElideRight; textFormat: Text.PlainText; text: en.modelData.nombre; font { pixelSize: 13; weight: Font.Medium } color: em.containsMouse ? "white" : Tema.tinta }
                    Text { x: 10; y: 20; width: parent.width - 20; elide: Text.ElideRight; textFormat: Text.PlainText; text: en.modelData.detalle; font.pixelSize: 11; color: em.containsMouse ? "white" : Tema.tenue }
                    MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; onClicked: tiempo.elegir(en.index) } } } }
        Text { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 11; color: Tema.tenue; text: tiempo.fallo || "Datos de Open-Meteo.com. Solo recibe la ciudad que busques." }
    }
}
