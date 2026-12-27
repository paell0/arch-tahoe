import QtQuick
import Tahoe
import QtQuick.Window
import QtQuick.Shapes
import org.kde.layershell as LayerShell

// Consumo de Claude, Codex y Antigravity: lo que queda de cada límite y los tokens por día
Capa {
    id: v
    title: "Consumo de IA"
    LayerShell.Window.scope: "consumo"
    lamina: marco
    property var datos: ({ hora: 0, proveedores: [], dias: [] })
    property bool pidiendo: false
    property real ahora: Date.now() / 1000
    property int dia: 29   // el que enseña la franja; sin ratón encima, hoy
    readonly property var es: Qt.locale("es_ES")
    readonly property var lista: datos.proveedores.filter(p => p.estado !== "sin-programa")
    readonly property var colores: ({ claude: Tema.oscuro ? "#de7a58" : "#c75f3c", codex: Tema.oscuro ? "#f5f5f7" : "#1d1d1f", antigravity: Tema.oscuro ? "#5b9bff" : "#2467d6" })
    readonly property var orden: ["claude", "antigravity", "codex"]   // de abajo arriba en las ondas
    readonly property var nombres: ({ claude: "Claude", codex: "Codex", antigravity: "Antigravity" })
    property real entrada: 0   // 0→1 al abrir: los anillos se llenan y las ondas suben
    NumberAnimation { id: entra; target: v; property: "entrada"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
    function alternar() { visible ? cerrar() : abrir() }
    function abrir() { ahora = Date.now() / 1000; dia = datos.dias.length - 1; visible = true; entra.restart(); requestActivate(); teclas.forceActiveFocus(); if (ahora - datos.hora > 60) pedir() }
    function pedir() { if (pidiendo) return; pidiendo = true; tope.restart(); shell.leer("consumo", [shell.casa() + "/.local/bin/tahoe-consumo"]) }
    function cristal() {
        if (!visible) return
        shell.cristales(v, [cab, ...fila.children.filter(m => m.esModulo), grafico].filter(m => m.visible).map(m => { const p = m.mapToItem(null, 0, 0); return { x: p.x, y: p.y, w: m.width, h: m.height, r: m.radio } }))
    }
    // Semana de cada uno; si no la tiene, su límite más apretado
    function principal(p) { return p.ventanas.find(w => w.titulo === "Semana") || p.ventanas.slice().sort((a, b) => b.usado - a.usado)[0] }
    function queda(w) { return w.renueva && w.renueva <= ahora ? 100 : Math.max(0, Math.round(100 - w.usado)) }
    function pct(n) { return n + " %" }
    function resumir() {
        // Si a un límite le queda menos del 10 %, la barra enseña ese, en rojo
        shell.ponerConsumo(datos.proveedores.filter(p => p.estado === "ok").map(p => {
            const m = Math.min(...p.ventanas.map(w => queda(w)))
            return p.id + "=" + (m < 10 ? m + "!" : queda(principal(p)))
        }).join(","))
    }
    function falta(w) {
        if (!w || !w.renueva) return "–"
        const m = Math.ceil((w.renueva - ahora) / 60), h = Math.floor(m / 60), d = Math.floor(h / 24)
        return m <= 0 ? "ya" : d ? d + " d" + (h % 24 ? " " + h % 24 + " h" : "") : h ? h + " h" + (m % 60 ? " " + m % 60 + " min" : "") : m + " min"
    }
    function aviso(q) { return q < 10 ? (Tema.oscuro ? "#ff5a50" : "#d92d20") : q < 25 ? (Tema.oscuro ? "#f0b040" : "#9a6200") : Tema.tinta }
    // Compara lo gastado con lo que tocaría a estas alturas del periodo
    function pasado(w) { return w.renueva && w.minutos ? Math.max(0, Math.min(1, 1 - (w.renueva - ahora) / (w.minutos * 60))) : -1 }
    function ritmo(w) {
        const f = pasado(w)
        if (f < .04 || w.renueva <= ahora) return ""
        if (w.usado >= 100) return "Agotado"
        if (w.usado <= f * 100 + 1) return ""   // vas bien: ya lo dice la marca
        const fin = new Date((w.renueva - w.minutos * 60 + f * w.minutos * 60 * 100 / w.usado) * 1000)
        return "Se acaba " + (fin.toDateString() === new Date(ahora * 1000).toDateString() ? "hoy" : "el " + fin.toLocaleString(es, "dddd")) + " a las " + fin.toLocaleString(es, "HH:mm")
    }
    function total(d, p) { const x = d ? d[p] : null; return x ? x.nuevo + x.cache + x.salida : 0 }
    function todo(d) { return orden.reduce((s, p) => s + total(d, p), 0) }
    function suma(d, k) { return orden.reduce((s, p) => s + (d && d[p] ? d[p][k] : 0), 0) }
    function corto(n) {
        const [x, u] = n >= 1e9 ? [n / 1e9, " mil M"] : n >= 1e6 ? [n / 1e6, " M"] : n >= 1e3 ? [n / 1e3, " mil"] : [n, ""]
        return x.toLocaleString(es, "f", x < 10 && u ? 1 : 0).replace(/,0$/, "") + u
    }
    function nombreDia(i) {
        if (i === datos.dias.length - 1) return "Hoy"
        if (i === datos.dias.length - 2) return "Ayer"
        return new Date(datos.dias[i].dia + "T12:00").toLocaleString(es, "ddd d MMM").replace(/\./g, "").replace(/^./, c => c.toUpperCase())
    }
    Timer { interval: 600000; repeat: true; running: true; triggeredOnStart: true; onTriggered: v.pedir() }
    Timer { interval: 20000; repeat: true; running: v.visible; onTriggered: v.ahora = Date.now() / 1000 }
    Timer { id: tope; interval: 60000; onTriggered: v.pidiendo = false }
    Connections {
        target: shell
        function onLeido(clave, texto) {
            if (clave !== "consumo") return
            v.pidiendo = false
            let d; try { d = JSON.parse(texto) } catch (e) { return }
            // Un fallo suelto no borra lo último que se supo
            for (const p of d.proveedores) if (p.estado === "error") { const a = v.datos.proveedores.find(x => x.id === p.id); if (a && a.ventanas.length) { p.ventanas = a.ventanas; p.estado = "ok"; p.viejo = true } }
            const enHoy = v.dia >= v.datos.dias.length - 1
            v.ahora = Date.now() / 1000; v.datos = d; if (enHoy) v.dia = d.dias.length - 1; v.resumir()
        }
    }
    Item { id: teclas; Keys.onEscapePressed: v.cerrar()
        Keys.onLeftPressed: v.dia = Math.max(0, v.dia - 1); Keys.onRightPressed: v.dia = Math.min(v.datos.dias.length - 1, v.dia + 1) }
    Item {
        id: marco
        readonly property real radio: 26
        x: v.width - width - 12; y: 40; width: Math.max(560, 280 * v.lista.length - 12); height: grafico.visible ? grafico.y + grafico.height : fila.y + fila.height
        Item {
            id: cab
            readonly property real radio: 20
            width: parent.width; height: 40
            Cristal { anchors.fill: parent; radio: 20; tinte: Qt.rgba(.97, .97, .99, .62) }
            Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "Consumo de IA"; font { pixelSize: 14; weight: Font.Bold } color: Tema.tinta }
            Row { anchors { right: re.left; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 14
                Row { spacing: 6; visible: v.lista.some(p => p.estado === "ok")
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 3; height: 12; radius: 1.5; color: "#ff3b30" }
                    Text { text: "Ritmo constante"; font.pixelSize: 12; color: Tema.tenue } }
                Text { font.pixelSize: 12; color: Tema.tenue
                    text: v.pidiendo ? "Actualizando…" : !v.datos.hora ? "" : v.ahora - v.datos.hora < 60 ? "Ahora mismo" : "Hace " + Math.floor((v.ahora - v.datos.hora) / 60) + " min" } }
            Rectangle { id: re; anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } width: 28; height: 28; radius: 14; color: Tema.velo(rm.containsMouse ? .12 : 0)
                Text { id: flecha; anchors.centerIn: parent; text: "↻"; font.pixelSize: 17; color: Tema.tinta
                    RotationAnimation on rotation { running: v.pidiendo && v.visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onStopped: flecha.rotation = 0 } }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: v.pedir() } }
        }
        Row {
            id: fila
            y: 52; spacing: 12
            readonly property int filas: Math.max(2, ...v.lista.map(p => 2 + p.ventanas.filter(w => w.titulo !== "Semana" && w.titulo !== "5 horas").length))
            onHeightChanged: Qt.callLater(v.cristal)
            onChildrenChanged: Qt.callLater(v.cristal)
            Repeater {
                model: v.lista
                Item {
                    id: pr
                    required property var modelData
                    readonly property bool esModulo: true
                    readonly property real radio: 26
                    readonly property bool ok: modelData.estado === "ok"
                    readonly property color tono: v.colores[modelData.id]
                    readonly property var fuera: ok ? v.principal(modelData) : null
                    readonly property var dentro: ok ? modelData.ventanas.find(w => w.titulo === "5 horas" && w !== fuera) || null : null
                    readonly property string nota: ok ? modelData.ventanas.map(w => { const t = v.ritmo(w); return t ? w.titulo + ": " + t[0].toLowerCase() + t.slice(1) : "" }).find(x => x) || "" : ""
                    function marca(w) { const f = w ? v.pasado(w) : -1; return f >= 0 && w.renueva > v.ahora ? 1 - f : -1 }
                    width: (marco.width - 12 * (v.lista.length - 1)) / Math.max(1, v.lista.length); height: 268 + fila.filas * 23
                    onXChanged: Qt.callLater(v.cristal)   // la fila lo coloca después de crearlo
                    Component.onCompleted: Qt.callLater(v.cristal)
                    Cristal { anchors.fill: parent; radio: 26; tinte: Qt.rgba(.97, .97, .99, .62) }
                    Rectangle { anchors.fill: parent; radius: 26 // el color de la herramienta, desde arriba
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(pr.tono, pr.modelData.id === "codex" ? .16 : .34) }
                            GradientStop { position: .75; color: Qt.alpha(pr.tono, 0) } } }
                    Item {
                        id: aros
                        anchors.horizontalCenter: parent.horizontalCenter; y: 22; width: 156; height: 156
                        Anillo { width: 156; grosor: 15; tinta: pr.tono; q: pr.fuera ? v.queda(pr.fuera) / 100 * v.entrada : 0; marca: pr.marca(pr.fuera) }
                        Anillo { visible: pr.dentro !== null; anchors.centerIn: parent; width: 112; grosor: 8; tinta: Qt.alpha(pr.tono, .62); q: pr.dentro ? v.queda(pr.dentro) / 100 * v.entrada : 0; marca: pr.marca(pr.dentro) }
                        Text { visible: pr.ok; anchors.centerIn: parent; text: pr.ok ? Math.round(v.queda(pr.fuera) * v.entrada) + "%" : ""; font { pixelSize: 31; weight: Font.Bold; features: { "tnum": 1 } } color: pr.ok ? v.aviso(v.queda(pr.fuera)) : Tema.tinta }
                        Glifo { visible: !pr.ok; anchors.centerIn: parent; scale: 2.6; de: pr.modelData.id; tinta: pr.tono; opacity: .8 }
                    }
                    Row { anchors.horizontalCenter: parent.horizontalCenter; y: 190; spacing: 8
                        Glifo { visible: pr.ok; anchors.verticalCenter: parent.verticalCenter; de: pr.modelData.id; tinta: pr.tono }
                        Text { text: pr.modelData.nombre; font { pixelSize: 16; weight: Font.Bold } color: Tema.tinta } }
                    Rectangle { visible: pr.ok; x: 18; y: 221; width: parent.width - 36; height: 1; color: Tema.velo(.12) }
                    Column {
                        visible: pr.ok; x: 18; y: 230; width: parent.width - 36
                        Repeater {
                            model: pr.ok ? ["Semana", "5 horas"].map(t => pr.modelData.ventanas.find(w => w.titulo === t) || { titulo: t, falta: true })
                                .concat(pr.modelData.ventanas.filter(w => w.titulo !== "Semana" && w.titulo !== "5 horas")) : []
                            Item {
                                id: ve
                                required property var modelData; required property int index
                                readonly property bool no: modelData.falta === true
                                width: parent.width; height: 23; opacity: no ? .4 : 1
                                Rectangle { visible: ve.index < 2; anchors.verticalCenter: parent.verticalCenter; width: 16; radius: height / 2; height: ve.modelData.titulo === "5 horas" ? 3 : 6; color: ve.modelData.titulo === "5 horas" ? Qt.alpha(pr.tono, .62) : pr.tono }
                                Text { x: 25; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 25 - 122; elide: Text.ElideRight; text: ve.modelData.titulo; font.pixelSize: 13; color: Tema.tenue }
                                Text { anchors { right: parent.right; rightMargin: 86; verticalCenter: parent.verticalCenter } text: ve.no ? "–" : v.queda(ve.modelData) + "%"; font { pixelSize: 13; weight: Font.Bold; features: { "tnum": 1 } } color: ve.no ? Tema.tenue : v.aviso(v.queda(ve.modelData)) }
                                Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: ve.no ? "–" : v.falta(ve.modelData); font { pixelSize: 12; features: { "tnum": 1 } } color: Tema.tenue }
                            }
                        }
                    }
                    Text { visible: pr.nota !== ""; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 13 } width: parent.width - 30; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: pr.nota; font { pixelSize: 11; weight: Font.Medium } color: v.aviso(20) }
                    Text { visible: !pr.ok; x: 20; y: 217; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.pixelSize: 12; color: Tema.tenue
                        text: ({ "sin-sesion": pr.modelData.id === "antigravity" ? "Se activa en los ajustes de T3 Code" : "Sin sesión en este ordenador", "error": "No ha respondido. Se reintenta en unos minutos.",
                            "parado": "Consulta detenida: una versión nueva de Claude ha gastado tokens al preguntar." })[pr.modelData.estado] || "" }
                    Rectangle { // la sesión se inicia en la terminal, con la propia herramienta
                        visible: pr.modelData.estado === "sin-sesion"; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 } width: ini.implicitWidth + 32; height: 32; radius: 16; color: Tema.velo(im.containsMouse ? .2 : .12)
                        Text { id: ini; anchors.centerIn: parent; text: pr.modelData.id === "antigravity" ? "Abrir T3 Code" : "Iniciar sesión"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
                        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true
                            onClicked: { v.cerrar(); if (pr.modelData.id === "antigravity") shell.lanzar("t3code.desktop"); else shell.orden(["konsole", "-e", shell.casa() + "/.local/bin/tahoe-consumo", "--entrar", pr.modelData.id]) } } }
                }
            }
        }
        Item {
            id: grafico
            readonly property real radio: 26
            readonly property int ult: v.datos.dias.length - 1
            readonly property int i: Math.min(v.dia, ult)
            readonly property var d: v.datos.dias[i]
            readonly property var series: v.orden.filter(p => v.datos.dias.some(x => x[p]))
            readonly property real maximo: Math.max(1, ...v.datos.dias.map(x => v.todo(x)))
            readonly property real hoy: v.todo(d)
            readonly property bool hay: series.length > 0
            function altura(k, n) { let s = 0; for (let j = 0; j < n; j++) s += v.total(v.datos.dias[k], series[j]); return zona.height * (1 - s / maximo * v.entrada) }
            // Curva suave que no se pasa de los datos: entra y sale horizontal en cada día
            function borde(n, vuelta) {
                const p = zona.width / Math.max(1, ult); let t = ""
                for (let q = 0; q <= ult; q++) {
                    const k = vuelta ? ult - q : q, x = k * p, y = altura(k, n)
                    if (!q) { t += (vuelta ? "L" : "M") + x + " " + y; continue }
                    const x0 = (vuelta ? k + 1 : k - 1) * p, m = (x0 + x) / 2
                    t += "C" + m + " " + altura(vuelta ? k + 1 : k - 1, n) + " " + m + " " + y + " " + x + " " + y
                }
                return t
            }
            visible: v.datos.dias.length > 0
            onVisibleChanged: Qt.callLater(v.cristal)
            y: fila.y + fila.height + 12; width: parent.width; height: hay ? 312 : 74
            onYChanged: Qt.callLater(v.cristal)
            onHeightChanged: Qt.callLater(v.cristal)
            Cristal { anchors.fill: parent; radio: 26; tinte: Qt.rgba(.97, .97, .99, .62) }
            Text { x: 20; y: 16; text: "Tokens"; font { pixelSize: 15; weight: Font.Bold } color: Tema.tinta
                Text { anchors { left: parent.right; leftMargin: 6; baseline: parent.baseline } text: "30 días"; font.pixelSize: 13; color: Tema.tenue } }
            Text { visible: !grafico.hay; x: 20; y: 41; text: "Aparecerán cuando uses alguna de estas herramientas aquí."; font.pixelSize: 12; color: Tema.tenue }
            Item {
                anchors.fill: parent; visible: grafico.hay
                Text { anchors { right: parent.right; rightMargin: 20 } y: 18; text: v.corto(v.datos.dias.reduce((s, x) => s + v.todo(x), 0)) + " en total"; font.pixelSize: 13; color: Tema.tenue }
                Item {
                    id: zona
                    x: 20; y: 52; width: parent.width - 40; height: 124
                    Repeater {
                        model: grafico.series
                        Shape {
                            id: onda
                            required property string modelData; required property int index
                            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                            ShapePath { strokeWidth: -1; fillColor: v.colores[onda.modelData]
                                PathSvg { path: v.visible ? grafico.borde(onda.index + 1, false) + grafico.borde(onda.index, true) + "Z" : "" } }
                        }
                    }
                    Rectangle { y: parent.height; width: parent.width; height: 1; color: Tema.velo(.25) }
                    Rectangle { visible: rz.containsMouse || grafico.i < grafico.ult; x: grafico.i / Math.max(1, grafico.ult) * zona.width - width / 2; y: -6; width: 1.5; height: parent.height + 6; color: Tema.tenue
                        Repeater { model: grafico.series
                            Rectangle { required property int index; required property string modelData; visible: v.total(grafico.d, modelData) > 0; x: -4.25; y: 6 + grafico.altura(grafico.i, index + 1) - 5; width: 10; height: 10; radius: 5; color: v.colores[modelData]; border { width: 2; color: Tema.oscuro ? "#1c1c1e" : "#f2f2f4" } } } }
                    MouseArea { id: rz; anchors { fill: parent; margins: -16 } hoverEnabled: true
                        onPositionChanged: m => v.dia = Math.max(0, Math.min(grafico.ult, Math.round((m.x - 16) / zona.width * grafico.ult)))
                        onExited: v.dia = grafico.ult }
                    Repeater { model: [0, 10, 20, 29]
                        Text { required property int modelData; readonly property var q: v.datos.dias[modelData]
                            y: zona.height + 7; x: Math.max(0, Math.min(zona.width - width, modelData / Math.max(1, grafico.ult) * zona.width - width / 2)); font.pixelSize: 11; color: Tema.tenue
                            text: !q ? "" : modelData === 29 ? "Hoy" : new Date(q.dia + "T12:00").toLocaleString(v.es, "d MMM").replace(/\./g, "") } }
                }
                Rectangle { x: 20; y: 208; width: parent.width - 40; height: 1; color: Tema.velo(.12) }
                Text { x: 20; y: 220; text: v.nombreDia(grafico.i); font { pixelSize: 12; weight: Font.DemiBold } color: Tema.tenue }
                Text { x: 20; y: 236; text: v.corto(grafico.hoy); font { pixelSize: 30; weight: Font.Bold } color: Tema.tinta }
                Text { x: 20; y: 276; text: "tokens"; font.pixelSize: 12; color: Tema.tenue }
                Item {
                    id: franja
                    x: 158; y: 229; width: parent.width - x - 20; height: 70
                    readonly property var con: grafico.series.filter(p => v.total(grafico.d, p) > 0)
                    Rectangle { width: parent.width; height: 10; radius: 5; color: Tema.velo(.12) }
                    Row { spacing: 2
                        Repeater { model: franja.con
                            Rectangle { required property string modelData; height: 10; radius: 5; color: v.colores[modelData]
                                width: Math.max(10, (franja.width - 2 * (franja.con.length - 1) - 10 * franja.con.length) * v.total(grafico.d, modelData) / Math.max(1, grafico.hoy) + 10)
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } } } }
                    Row { y: 21; spacing: 18
                        Repeater { model: grafico.series
                            Row { id: ley; required property string modelData; spacing: 7
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: v.colores[ley.modelData] }
                                Text { text: v.nombres[ley.modelData]; font.pixelSize: 13; color: Tema.tenue }
                                Text { text: v.corto(v.total(grafico.d, ley.modelData)); font { pixelSize: 13; weight: Font.Bold } color: Tema.tinta } } } }
                    Text { y: 46; font.pixelSize: 12; color: Tema.tenue
                        text: "Nuevos " + v.corto(v.suma(grafico.d, "nuevo")) + "  ·  Respuesta " + v.corto(v.suma(grafico.d, "salida")) + "  ·  Releídos " + v.corto(v.suma(grafico.d, "cache")) }
                }
            }
        }
    }
}
