import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.notificationmanager as NM

// Avisos emergentes arriba a la derecha. Guarda además el historial de la sesión.
Window {
    id: v
    property bool silencio: false
    property alias historial: hist
    // Con el centro abierto los avisos van directos a su lista.
    property bool apartado: false
    onApartadoChanged: if (apartado) vivos.clear()
    readonly property int ancho: 356
    visible: vivos.count > 0
    color: "transparent"
    width: ancho + 24; height: 900
    title: "Avisos"
    readonly property bool debeVerse: vivos.count > 0
    onVisibleChanged: if (visible) Qt.callLater(cristal)
    LayerShell.Window.scope: "avisos"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    property int arriba: 0   // sitio que ocupa el indicador de volumen
    LayerShell.Window.margins.top: 30 + arriba
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    ListModel { id: hist }
    ListModel { id: vivos }
    // El cuerpo llega con marcas de HTML: aquí se enseña como texto normal
    function plano(t) {
        const e = { lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ", amp: "&" }
        return t.replace(/\s*<br\s*\/?>\s*/gi, "\n").replace(/<[^>]*>/g, "").replace(/&(?:#(\d+)|#x([0-9a-f]+)|(\w+));/gi, (m, d, h, n) => d ? String.fromCodePoint(+d) : h ? String.fromCodePoint(parseInt(h, 16)) : e[n] ?? m).trim()
    }
    function indice(m, id) { for (let i = 0; i < m.count; i++) if (m.get(i).ident === id) return i; return -1 }
    function quitar(id) { const i = indice(vivos, id); if (i >= 0) vivos.remove(i) }
    function olvidar(id) { const i = indice(hist, id); if (i >= 0) hist.remove(i) }
    function pulsar(d) {
        const x = fila(d.ident)
        if (d.defecto && x) srv.invokeDefaultAction(x, NM.Notifications.Close)
        else if (d.app !== "") shell.lanzar(d.app + ".desktop")
        quitar(d.ident); olvidar(d.ident)
    }

    // Este modelo levanta el servidor de avisos (org.freedesktop.Notifications) dentro de tahoe-shell.
    NM.Notifications { id: srv; showExpired: false; showDismissed: false; showJobs: false }
    function fila(id) { for (let i = 0; i < srv.count; i++) { const x = srv.index(i, 0); if (srv.data(x, NM.Notifications.IdRole) === id) return x } return null }
    function cerrarAviso(id) { const x = fila(id); if (x) srv.close(x) }
    function caducar(id) { const x = fila(id); if (x) srv.expire(x) }
    function borrarTodo() { for (let i = srv.count - 1; i >= 0; i--) srv.close(srv.index(i, 0)); hist.clear() }
    function responder(id, n) { const x = fila(id); if (x) srv.invokeAction(x, n, NM.Notifications.Close) }
    Instantiator {
        model: srv
        delegate: QtObject {
            required property var model
            readonly property int ident: model.notificationId ?? 0
            // Un programa puede cambiar un aviso suyo que ya está puesto
            readonly property string dicho: (model.summary ?? "") + "\n" + (model.body ?? "")
            property bool listo: false
            onDichoChanged: if (listo) Qt.callLater(meter)
            Component.onCompleted: { listo = true; meter() }
            function meter() {
                const m = model, d = {
                    ident: ident, titulo: String(m.summary ?? ""), texto: plano(String(m.body ?? "")),
                    icono: String(m.iconName || m.applicationIconName || "preferences-desktop-notification"), nombre: String(m.applicationName ?? ""),
                    app: String(m.desktopEntry ?? ""), hora: new Date().toLocaleString(Qt.locale("es_ES"), "HH:mm"),
                    defecto: m.hasDefaultAction === true, critico: m.urgency === NM.Notifications.CriticalUrgency,
                    acciones: JSON.stringify((m.actionNames ?? []).map((a, i) => [a, m.actionLabels[i]]))
                }
                if (d.titulo === "" && d.texto === "") return
                const ya = v.indice(vivos, ident)
                v.olvidar(ident)
                hist.insert(0, d); if (hist.count > 60) hist.remove(60, hist.count - 60)
                if (ya >= 0) vivos.set(ya, d)
                else if (!v.apartado && (!v.silencio || d.critico)) { vivos.insert(0, d); if (vivos.count > 4) vivos.remove(4, vivos.count - 4) }
            }
        }
    }

    function cristal() {
        let l = [], alto = 1
        for (let i = 0; i < rep.count; i++) { const t = rep.itemAt(i); if (t) { l.push({ x: t.x + col.x + t.corrido, y: t.y + col.y, w: t.width, h: t.height, r: 22 }); alto = Math.max(alto, t.y + t.height + col.y) } }
        shell.cristales(v, l); shell.raton(v, 0, 0, width, alto)
    }
    Column {
        id: col
        x: 12; y: 10; spacing: 10; width: v.ancho
        onHeightChanged: Qt.callLater(v.cristal)
        Repeater {
            id: rep
            model: vivos
            onCountChanged: Qt.callLater(v.cristal)
            delegate: Aviso {
                id: av
                required property var model
                dato: model
                width: v.ancho
                onYChanged: Qt.callLater(v.cristal)
                onMovido: v.cristal()
                onPulsado: v.pulsar(av.dato)
                // Responder o cerrar puede destruir este aviso a mitad: se guarda la ventana antes
                onCerrado: { const id = av.dato.ident, y = v; y.cerrarAviso(id); y.olvidar(id); y.quitar(id) }
                onAccion: n => { const id = av.dato.ident, y = v; y.responder(id, n); y.quitar(id); y.olvidar(id) }
                Timer { interval: 5500; running: !av.dato.critico && !av.encima && !av.corrido; onTriggered: { const id = av.dato.ident
                        // Si tiene botones se deja viva, para poder responder luego desde el centro.
                        if (av.dato.acciones === "[]" && !av.dato.defecto) v.caducar(id)
                        v.quitar(id) } }
            }
        }
    }
}
