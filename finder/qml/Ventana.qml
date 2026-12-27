import QtQuick
import QtQuick.Window
import QtCore
import Finder
Window {
    id: v
    readonly property var yo: v // dentro de los componentes, «v: v» apuntaría a sí mismo
    property url inicio
    property var elegirAlAbrir: []
    // Pestañas: cada «hoja» es una Pestana.qml; p es la que se ve
    readonly property alias pestanas: hojas
    property var p: null
    property var cerradas: []
    readonly property bool conPestanas: hojas.count > 1
    // Lo que las demás piezas preguntan a la ventana se refiere a la pestaña visible
    readonly property url dir: p?.dir ?? ""
    readonly property var atras: p?.atras ?? []
    readonly property var adelante: p?.adelante ?? []
    readonly property int vista: p?.vista ?? 0
    readonly property var carpeta: p?.carpeta ?? null
    readonly property var activa: p?.activa ?? null
    readonly property var elegidas: p?.elegidas ?? []
    readonly property bool enPapelera: p?.enPapelera ?? false
    readonly property string titulo: p?.titulo ?? ""
    readonly property alias rapida: rapida
    readonly property int orden0: ajustes.orden
    readonly property bool asc0: ajustes.asc
    property bool conLateral: ajustes.lateral
    property bool conRuta: ajustes.ruta
    property int lado: ajustes.lado
    property int esperando: -1
    title: titulo
    width: ajustes.ancho; height: ajustes.alto; minimumWidth: 520; minimumHeight: 320
    color: Tema.fondo
    visible: true
    Component.onCompleted: nuevaPestana(inicio, elegirAlAbrir)

    Settings { id: ajustes; category: "ventana"; property int vista: 0; property bool lateral: true; property bool ruta: false; property int lado: 64; property int ancho: 980; property int alto: 600; property int orden: 0; property bool asc: true }
    onConLateralChanged: ajustes.lateral = conLateral
    onConRutaChanged: ajustes.ruta = conRuta
    onLadoChanged: ajustes.lado = lado
    onWidthChanged: if (visibility === Window.Windowed) ajustes.ancho = width
    onHeightChanged: if (visibility === Window.Windowed) ajustes.alto = height

    function enfocar() { teclas.forceActiveFocus() }
    function ampliar() { visibility === Window.Maximized ? showNormal() : showMaximized() }
    function dejarBusqueda(hoja) { if (hoja === p) barra.dejar() }
    function ponerVista(n) { p.vista = n; ajustes.vista = n; enfocar() }
    function ir(u) { p.ir(u) }
    function volver() { p.volver() }
    function avanzar() { p.avanzar() }
    function subir() { p.subir() }
    function buscar(t) { p.buscar(t) }
    function irA() { iraA.mostrar() }
    function orden(que) { p.orden(que) }

    ListModel { id: hojas; dynamicRoles: true }
    Component { id: moldeHoja; Pestana { id: ph; anchors.fill: parent; ventana: v; visible: v.p === ph } }
    function indice(h) { for (let i = 0; i < hojas.count; i++) if (hojas.get(i).hoja === h) return i; return -1 }
    // detras: se abre sin pasar a ella
    function nuevaPestana(u, elegir, detras) {
        const h = moldeHoja.createObject(sitio, { inicio: u, elegirAlAbrir: elegir ?? [], vista: p ? p.vista : ajustes.vista })
        hojas.insert(p ? indice(p) + 1 : hojas.count, { hoja: h })
        if (!detras || !p) elegirPestana(h)
        return h
    }
    function elegirPestana(h) {
        if (!h || h === p) return
        rapida.cerrar(); if (p) p.renombrando = ""
        p = h; barra.mostrarBusqueda(h.buscado); enfocar()
    }
    function pasarPestana(n) { const c = hojas.count; elegirPestana(hojas.get(((indice(p) + n) % c + c) % c).hoja) }
    function moverPestana(de, a) { hojas.move(de, a, 1) }
    function cerrarPestana(h) {
        if (hojas.count < 2) { close(); return }
        const i = indice(h); if (i < 0) return
        cerradas = cerradas.concat([h.dir]).slice(-20)
        if (h === p) elegirPestana(hojas.get(i + 1 < hojas.count ? i + 1 : i - 1).hoja)
        hojas.remove(i); h.visible = false; h.destroy(400)
    }
    function reabrirPestana() { if (!cerradas.length) return; const l = cerradas.slice(), u = l.pop(); cerradas = l; nuevaPestana(u) }
    function sacarPestana(h) { if (hojas.count < 2) return; const u = h.dir, l = Array.from(h.elegidas); cerrarPestana(h); cerradas = cerradas.slice(0, -1); fs.ventana(u, l) }
    function cerrarOtras(h) { elegirPestana(h); for (let i = hojas.count - 1; i >= 0; i--) if (hojas.get(i).hoja !== h) cerrarPestana(hojas.get(i).hoja) }
    function menuPestana(h, donde) { fs.desplegar([
        { texto: "Nueva pestaña", hacer: () => nuevaPestana(fs.casa()) }, { texto: "Duplicar pestaña", hacer: () => nuevaPestana(h.dir) }, {},
        { texto: "Cerrar pestaña", hacer: () => cerrarPestana(h) }, { texto: "Cerrar las demás pestañas", vivo: hojas.count > 1, hacer: () => cerrarOtras(h) }, {},
        { texto: "Mover pestaña a una ventana nueva", vivo: hojas.count > 1, hacer: () => sacarPestana(h) }], v, donde) }

    function menuEn(items, o) { fs.desplegar(items, v, o.mapToItem(null, 0, o.height + 6)) }
    function menuOrden(o) { const c = p.carpeta; menuEn(["Nombre", "Fecha de modificación", "Tamaño", "Clase"].map((t, i) => ({ texto: t, marcado: c.orden === i, hacer: () => { c.ordenar(i, c.orden === i ? !c.ascendente : i === 0 || i === 3); ajustes.orden = i; ajustes.asc = c.ascendente } })), o) }
    function menuCarpeta(o) { menuEn([
        { texto: "Nueva carpeta", hacer: () => orden("nueva") }, { texto: "Pegar", vivo: fs.puedePegar(), hacer: () => orden("pegar") }, { texto: "Abrir en la terminal", hacer: () => fs.terminal(dir) }, {},
        { texto: "Archivos ocultos", marcado: p.carpeta.ocultos, hacer: () => orden("ocultos") }, { texto: "Barra de ruta", marcado: conRuta, hacer: () => conRuta = !conRuta }, {},
        { texto: "Iconos más grandes", vivo: vista === 0 && lado < 160, hacer: () => lado += 16 }, { texto: "Iconos más pequeños", vivo: vista === 0 && lado > 32, hacer: () => lado -= 16 }], o) }

    Connections { target: fs
        function onMontado(f, u) { if (v.esperando === f) { v.esperando = -1; v.ir(u) } }
        function onFallo(t) { if (v.active) { aviso.texto = t; aviso.restart() } }
        // «Fusionar todas las ventanas»: las demás entregan sus pestañas y se cierran
        function onFusion(w) { if (w === v) return; for (let i = hojas.count - 1; i >= 0; i--) w.nuevaPestana(hojas.get(i).hoja.dir, [], true); v.close() } }
    Menus { v: yo }

    Item {
        id: teclas
        anchors.fill: parent; focus: true
        property string escrito: ""
        Timer { id: olvida; interval: 900; onTriggered: teclas.escrito = "" }
        Keys.onPressed: e => {
            const c = e.modifiers & Qt.ControlModifier, s = e.modifiers & Qt.ShiftModifier, alt = e.modifiers & Qt.AltModifier, k = e.key
            e.accepted = true
            if (c && k === Qt.Key_T) s ? v.reabrirPestana() : v.nuevaPestana(fs.casa())
            else if (c && (k === Qt.Key_Tab || k === Qt.Key_Backtab)) v.pasarPestana(s ? -1 : 1)
            else if (c && (k === Qt.Key_PageDown || k === Qt.Key_PageUp)) v.pasarPestana(k === Qt.Key_PageUp ? -1 : 1)
            else if (c && (k === Qt.Key_Return || k === Qt.Key_Enter)) { for (const u of Array.from(v.elegidas)) if (v.activa.esCarpeta(v.activa.filaDe(u))) v.nuevaPestana(u, [], true) }
            else if (alt && k === Qt.Key_Left) v.volver()
            else if (alt && k === Qt.Key_Right) v.avanzar()
            else if (alt && k === Qt.Key_Up || k === Qt.Key_Backspace) v.subir()
            else if (k === Qt.Key_Escape) { if (rapida.visible) rapida.cerrar(); else if (v.p.buscado || barra.buscando) { barra.dejar(); v.buscar("") } else v.activa.nada() }
            else if (k === Qt.Key_Space && !teclas.escrito) v.orden("vista")
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { rapida.cerrar(); v.orden("abrir") }
            else if (k === Qt.Key_F2) v.orden("renombrar")
            else if (k === Qt.Key_F5) v.activa.recargar()
            else if (k === Qt.Key_Delete) v.orden(s ? "borrar" : "papelera")
            else if (c && k === Qt.Key_C) v.orden("copiar")
            else if (c && k === Qt.Key_X) v.orden("cortar")
            else if (c && k === Qt.Key_V) v.orden("pegar")
            else if (c && k === Qt.Key_Z) fs.deshacer()
            else if (c && k === Qt.Key_A) v.activa.todos()
            else if (c && k === Qt.Key_F) barra.buscar()
            else if (c && k === Qt.Key_H) v.orden("ocultos")
            else if (c && k === Qt.Key_L) v.irA()
            else if (c && k === Qt.Key_D) v.orden("duplicar")
            else if (c && k === Qt.Key_W) s ? v.close() : v.cerrarPestana(v.p)
            else if (c && k === Qt.Key_N) s ? v.orden("nueva") : fs.ventana(v.dir)
            else if (c && k >= Qt.Key_1 && k <= Qt.Key_4) v.ponerVista(k - Qt.Key_1)
            else if (c && (k === Qt.Key_Plus || k === Qt.Key_Equal)) v.lado = Math.min(160, v.lado + 16)
            else if (c && k === Qt.Key_Minus) v.lado = Math.max(32, v.lado - 16)
            else if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k)) {
                const p = v.p.vistaActual.paso(k)
                if (p) v.p.mover(p, s); else if (v.vista === 2 && !v.p.buscado) v.p.vistaActual.lado(k === Qt.Key_Right ? 1 : -1)
            }
            else if (k === Qt.Key_Home) v.p.mover(-1e6, s)
            else if (k === Qt.Key_End) v.p.mover(1e6, s)
            else if (k === Qt.Key_PageUp) v.p.mover(-v.p.vistaActual.pagina(), s)
            else if (k === Qt.Key_PageDown) v.p.mover(v.p.vistaActual.pagina(), s)
            else if (!c && !alt && e.text.length === 1 && e.text >= " ") {
                teclas.escrito += e.text; olvida.restart()
                v.p.teclear(teclas.escrito)
            } else e.accepted = false
        }
        Item {
            id: zona
            anchors { fill: parent; leftMargin: v.conLateral ? 226 : 0; bottomMargin: v.conRuta ? 28 : 0 }
            Behavior on anchors.leftMargin { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Item { id: sitio; anchors { fill: parent; topMargin: v.conPestanas ? 36 : 0 }
                Behavior on anchors.topMargin { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
            Barra { id: barra; width: parent.width; v: yo; franja: sitio.anchors.topMargin }
            Pestanas { v: yo; y: 57; x: 14; width: parent.width - 28; visible: v.conPestanas; opacity: sitio.anchors.topMargin / 36 }
        }
        Item {
            visible: v.conRuta
            anchors { left: zona.left; right: parent.right; bottom: parent.bottom } height: 28
            Rectangle { width: parent.width; height: 1; color: Tema.linea }
            Text { anchors { left: parent.left; leftMargin: 16; right: es.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideMiddle; textFormat: Text.PlainText; color: Tema.tenue; font.pixelSize: 12
                text: fs.aTexto(v.elegidas.length === 1 ? v.elegidas[0] : v.dir).split("/").filter(x => x).join("  ›  ") }
            Text { id: es; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } color: Tema.tenue; font.pixelSize: 12
                text: (v.elegidas.length ? v.elegidas.length + " de " : "") + (v.activa?.cuenta ?? 0) + " elementos" + (v.enPapelera ? "" : ", " + fs.espacio(v.dir)) }
        }
        Lateral { x: v.conLateral ? 8 : -230; y: 8; width: 210; height: parent.height - 16; v: yo; visible: x > -225
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
        // Sin barra lateral, el semáforo pasa a la barra
        Semaforo { visible: !v.conLateral; x: 18; y: 22; ventana: v }
    }
    VistaRapida { id: rapida; v: yo }
    IrA { id: iraA; v: yo }
    Column {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 } z: 40; spacing: 8
        Repeater { model: fs.trabajos
            Rectangle { id: tr; required property var modelData; width: Math.min(420, v.width - 60); height: 52; radius: 26; color: Tema.capsula; border { width: 1; color: Tema.linea }
                Text { x: 22; y: 9; width: parent.width - 80; elide: Text.ElideMiddle; textFormat: Text.PlainText; text: tr.modelData.que; color: Tema.tinta; font.pixelSize: 12 }
                Rectangle { x: 22; y: 33; width: parent.width - 80; height: 5; radius: 3; color: Tema.marcado; Rectangle { width: parent.width * tr.modelData.parte / 100; height: 5; radius: 3; color: Tema.azul } }
                Rectangle { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } width: 24; height: 24; radius: 12; color: Tema.marcado; Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: Tema.tinta } MouseArea { anchors.fill: parent; onClicked: fs.cancelar(tr.modelData.id) } } } } }
    Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 } z: 70; visible: aviso.running; radius: 12; color: "#2c2c2f"; width: ta.width + 32; height: ta.height + 20
        Text { id: ta; anchors.centerIn: parent; width: Math.min(implicitWidth, v.width - 80); wrapMode: Text.Wrap; textFormat: Text.PlainText; text: aviso.texto; color: "white" } }
    Timer { id: aviso; property string texto; interval: 5000 }
}
