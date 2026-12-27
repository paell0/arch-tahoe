import QtQuick
import Finder
// Lo que enseña una pestaña: su carpeta, historial, vista, búsqueda y selección. La ventana solo pone el marco.
Item {
    id: p
    readonly property var yo: p // dentro de los componentes, «v: p» apuntaría al componente
    required property var ventana
    property url inicio
    property var elegirAlAbrir: []
    property url dir: inicio
    property var atras: []
    property var adelante: []
    property string buscado: ""
    property int vista: 0
    property url renombrando: ""
    property int actual: -1
    property var porElegir: elegirAlAbrir
    property url porRenombrar: ""
    readonly property int lado: ventana.lado
    readonly property bool active: ventana.active
    readonly property alias carpeta: principal
    readonly property var vistaActual: vistas.item
    readonly property var activa: vista === 2 && !buscado ? (vistas.item?.activa ?? principal) : principal
    readonly property var elegidas: activa ? activa.elegidos : []
    readonly property bool enPapelera: dir.toString().startsWith("trash:")
    readonly property string titulo: buscado ? "Buscando «" + buscado + "»" : fs.nombre(dir)

    function enfocar() { ventana.enfocar() }
    function poner(u) { ventana.dejarBusqueda(p); buscado = ""; renombrando = ""; actual = -1; dir = u; principal.url = u; enfocar() }
    function ir(u) { if (u.toString() === dir.toString() && !buscado) return; atras = atras.concat([dir]); adelante = []; poner(u) }
    function volver() { if (!atras.length) return; const l = atras.slice(), u = l.pop(); adelante = adelante.concat([dir]); atras = l; const de = dir; poner(u); porElegir = [de] }
    function avanzar() { if (!adelante.length) return; const l = adelante.slice(), u = l.pop(); atras = atras.concat([dir]); adelante = l; poner(u) }
    function subir() { const de = dir, u = fs.padre(dir); if (u.toString() === dir.toString()) return; ir(u); porElegir = [de] }
    function buscar(t) { t = t.trim(); if (t === buscado) return; buscado = t; actual = -1; principal.url = t.length > 1 ? fs.busqueda(t, dir) : dir; if (t.length < 2) buscado = "" }
    function abrir(l, esCarpeta) { if (l.length === 1 && esCarpeta) ir(l[0]); else fs.abrir(l) }
    function creada(u) { porRenombrar = u; intento.vueltas = 0; intento.restart() }
    // La carpeta nueva tarda un instante en aparecer en la lista
    Timer { id: intento; interval: 80; property int vueltas: 0; onTriggered: { const f = p.activa.filaDe(p.porRenombrar); if (f >= 0) { p.actual = f; p.activa.elegir(f, 0); vistas.item.ver(f); p.renombrando = p.porRenombrar } else if (++vueltas < 25) restart() } }
    function orden(que) {
        const l = elegidas, a = activa, aqui = a.url.toString().startsWith("filenamesearch") ? dir : a.url, rapida = ventana.rapida
        if (que === "abrir") abrir(l, l.length === 1 && a.esCarpeta(a.filaDe(l[0])))
        else if (que === "nueva") fs.nuevaCarpeta(aqui, p)
        else if (que === "pegar") fs.pegar(aqui)
        else if (que === "copiar") fs.copiar(l, false)
        else if (que === "cortar") fs.copiar(l, true)
        else if (que === "papelera") fs.papelera(l, ventana)
        else if (que === "borrar") fs.borrar(l, ventana)
        else if (que === "vaciar") fs.vaciarPapelera(ventana)
        else if (que === "restaurar") fs.restaurar(l)
        else if (que === "duplicar") fs.duplicar(l)
        else if (que === "ocultos") principal.ocultos = !principal.ocultos
        else if (que === "renombrar") { if (l.length === 1 && !enPapelera) renombrando = l[0] }
        else if (que === "vista") { if (rapida.visible) rapida.cerrar(); else if (l.length) rapida.mostrar(l[0]) }
    }
    function mover(n, rango) {
        const c = activa.cuenta; if (!c) return
        const f = Math.max(0, Math.min(c - 1, actual < 0 ? 0 : actual + n)); actual = f
        activa.elegir(f, rango ? 2 : 0); vistas.item.ver(f)
        if (ventana.rapida.visible) ventana.rapida.mostrar(activa.urlDe(f))
    }
    function teclear(t) { const f = activa.filaQueEmpieza(t, 0); if (f >= 0) { actual = f; activa.elegir(f, 0); vistas.item.ver(f) } }

    Carpeta { id: principal; url: p.inicio
        Component.onCompleted: ordenar(p.ventana.orden0, p.ventana.asc0)
        onListo: if (p.porElegir.length && p.vista !== 2) { const l = p.porElegir; p.porElegir = []; const f = filaDe(l[0]); if (f >= 0) { elegirUrls(l); p.actual = f; Qt.callLater(() => vistas.item?.ver(f)) } } }
    Loader {
        id: vistas
        anchors.fill: parent
        readonly property int cual: p.buscado && p.vista === 2 ? 1 : p.vista
        sourceComponent: [iconos, lista, columnas, galeria][cual]
    }
    Component { id: iconos; VistaIconos { v: yo; carpeta: principal } }
    Component { id: lista; VistaLista { v: yo; carpeta: principal } }
    Component { id: columnas; VistaColumnas { v: yo } }
    Component { id: galeria; VistaGaleria { v: yo; carpeta: principal } }
}
