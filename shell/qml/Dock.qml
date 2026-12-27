import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TM

Window {
    id: dock
    signal abrirApps()

    readonly property int icono: 54        // tamaño en reposo
    readonly property int paso: 62         // celda en reposo
    readonly property int relleno: 9       // aire lateral
    readonly property int alto: 72         // alto del cristal
    readonly property int bajo: 6          // separación del borde
    readonly property real aumento: .55    // cuánto crece el icono bajo el cursor
    readonly property real alcance: 150    // hasta dónde llega el aumento
    readonly property int sep: 17          // ancho del separador

    visible: true
    color: "transparent"
    height: 230
    width: Screen.width
    title: "Dock"

    readonly property bool debeVerse: true // al volver la pantalla se crea de nuevo (main.cpp)
    onVisibleChanged: if (visible) Qt.callLater(refrescar)
    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: alto + bajo + 4
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    TM.TasksModel {
        id: tareas
        groupMode: TM.TasksModel.GroupApplications
        sortMode: TM.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        groupInline: false
        filterByVirtualDesktop: false
        filterByActivity: false
        onLauncherListChanged: if (listo) shell.lanzadores = launcherList
        property bool listo: false
        Component.onCompleted: { launcherList = shell.lanzadores; listo = true }
    }

    // --- geometría: Apps + tareas + separador + Descargas + Papelera
    readonly property int nTareas: rep.count
    readonly property var anchos: {
        let a = [paso]
        for (let i = 0; i < nTareas; i++) a.push(paso)
        a.push(sep, paso, paso)
        return a
    }
    readonly property real anchoReposo: anchos.reduce((x, y) => x + y, 0)
    readonly property real izqReposo: (width - anchoReposo) / 2
    property real cursor: 0
    readonly property real prueba: shell.prueba()
    property real fuerza: prueba > 0 ? 1 : zona.hovered && !menu.visible ? 1 : 0
    Behavior on fuerza { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    // Cada celda crece según su distancia al cursor; el punto bajo el cursor no se mueve.
    readonly property var plano: {
        const u = cursor - izqReposo, n = anchos.length
        let xs = [], es = [], rep = 0, pos = 0, ancla = 0, dentro = false
        for (let i = 0; i < n; i++) {
            const w = anchos[i], c = rep + w / 2, dd = (c - u) / alcance
            const e = w === sep ? 1 : 1 + aumento * fuerza * Math.exp(-dd * dd * 1.6)
            if (u >= rep && u < rep + w) { ancla = pos + (u - rep) * e; dentro = true }
            xs.push(pos); es.push(e); pos += w * e; rep += w
        }
        if (!dentro) ancla = u < 0 ? 0 : pos
        const uu = Math.max(0, Math.min(anchoReposo, u))
        const libre = izqReposo + uu - ancla, centro = (width - pos) / 2
        return { x: xs, e: es, total: pos, izq: centro + (libre - centro) * fuerza }
    }

    readonly property int encima: {
        if (!zona.hovered) return -1
        const u = cursor - plano.izq
        for (let i = 0; i < anchos.length; i++)
            if (anchos[i] !== sep && u >= plano.x[i] && u < plano.x[i] + anchos[i] * plano.e[i]) return i
        return -1
    }

    function refrescar() {
        shell.cristal(dock, lamina.x, lamina.y, lamina.width, lamina.height, lamina.radio)
        const h = zona.hovered ? 150 : alto + bajo
        shell.ponerAnchoDock(Math.round(anchoReposo + 2 * relleno))
        shell.raton(dock, lamina.x, height - h, lamina.width, h)
    }
    onPlanoChanged: Qt.callLater(refrescar)
    onWidthChanged: Qt.callLater(refrescar)
    Component.onCompleted: { if (prueba > 0) cursor = prueba; Qt.callLater(refrescar) }

    Cristal {
        id: lamina
        x: Math.round(dock.plano.izq - dock.relleno)
        width: Math.round(dock.plano.total + 2 * dock.relleno)
        y: dock.height - dock.alto - dock.bajo
        height: dock.alto
        radio: 24
    }

    component Celda: Item {
        id: celda
        property int n
        property var fuente
        property string texto
        property bool punto: false
        property bool aviso: false
        property bool arrancando: false
        signal pulsado(var raton)
        readonly property real e: dock.plano.e[n] ?? 1
        x: dock.plano.izq + (dock.plano.x[n] ?? 0)
        width: dock.paso * e
        height: dock.icono * e
        y: dock.height - dock.bajo - 12 - height - salto
        property real salto: 0
        SequentialAnimation on salto {
            running: celda.arrancando || celda.aviso
            loops: celda.arrancando ? Animation.Infinite : 3
            NumberAnimation { to: 34; duration: 330; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 330; easing.type: Easing.InQuad }
            onRunningChanged: if (!running) celda.salto = 0
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: dock.icono * celda.e; height: width
            source: celda.fuente
            roundToIconSize: false; smooth: true; animated: false
            opacity: toque.pressed ? .68 : 1
        }
        Rectangle { // app abierta
            visible: celda.punto
            width: 4; height: 4; radius: 2; color: Tema.velo(.72)
            anchors.horizontalCenter: parent.horizontalCenter
            y: dock.height - dock.bajo - 8 - celda.y
        }
        Rectangle { // etiqueta
            visible: dock.encima === celda.n && !menu.visible && celda.texto !== ""
            width: et.implicitWidth + 24; height: 28; radius: 14
            color: Tema.etiqueta; border { width: 1; color: Tema.velo(.1) }
            anchors.horizontalCenter: parent.horizontalCenter; y: -40
            Text { id: et; anchors.centerIn: parent; text: celda.texto; font.pixelSize: 13; font.weight: Font.Medium; color: Tema.tinta }
        }
        MouseArea {
            id: toque
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: m => celda.pulsado(m)
        }
    }

    Celda { n: 0; fuente: "tahoe-apps"; texto: "Apps"; onPulsado: dock.abrirApps() }

    Repeater {
        id: rep
        model: tareas
        delegate: Celda {
            id: tarea
            required property int index
            required property var model
            n: index + 1
            fuente: model.decoration
            texto: model.AppName || model.display || ""
            punto: !model.IsLauncher && !model.IsStartup
            arrancando: model.IsStartup === true
            aviso: model.IsDemandingAttention === true
            onPulsado: m => {
                const i = tareas.makeModelIndex(index)
                if (m.button === Qt.RightButton) { menu.mostrar(tarea, index, model); return }
                if (m.button === Qt.MiddleButton || model.IsLauncher) { tareas.requestNewInstance(i); return }
                if (model.IsGroupParent) {
                    // Trae la siguiente ventana de la app
                    let sig = 0
                    const k = tareas.rowCount(i)
                    for (let j = 0; j < k; j++) if (tareas.data(tareas.makeModelIndex(index, j), TM.AbstractTasksModel.IsActive)) sig = (j + 1) % k
                    tareas.requestActivate(tareas.makeModelIndex(index, sig))
                } else if (model.IsActive && !model.IsMinimized) tareas.requestToggleMinimized(i)
                else tareas.requestActivate(i)
            }
            Timer { // KWin necesita saber adónde minimizar
                interval: 400; running: true; repeat: false
                onTriggered: publicar()
            }
            onNChanged: Qt.callLater(publicar)
            onPuntoChanged: Qt.callLater(publicar)
            function publicar() {
                if (tareas && tarea && punto) tareas.requestPublishDelegateGeometry(tareas.makeModelIndex(index),
                    Qt.rect(x, dock.height - 70, width, 60), tarea)
            }
        }
    }

    Rectangle {
        x: dock.plano.izq + (dock.plano.x[dock.nTareas + 1] ?? 0) + dock.sep / 2
        y: lamina.y + 14; width: 1; height: dock.alto - 28
        color: Tema.velo(.22)
    }
    Celda { n: dock.nTareas + 2; fuente: "folder-download"; texto: "Descargas"; onPulsado: shell.abrir("file://" + shell.casa() + "/Descargas") }
    Celda { n: dock.nTareas + 3; fuente: "user-trash"; texto: "Papelera"; onPulsado: shell.abrir("trash:/") }

    Item { // encima de las celdas: ve pasar el ratón sin quedarse los clics
        anchors.fill: parent; z: 10
        HoverHandler {
            id: zona
            blocking: false
            onPointChanged: dock.cursor = point.position.x
            onHoveredChanged: Qt.callLater(dock.refrescar)
        }
    }
    MenuDock {
        id: menu
        onVisibleChanged: Qt.callLater(dock.refrescar)
        function mostrar(celda, fila, m) {
            const idx = tareas.makeModelIndex(fila), url = m.LauncherUrlWithoutIcon
            const abierta = !m.IsLauncher, fijada = tareas.launcherPosition(url) !== -1
            let ops = []
            if (m.IsGroupParent) {
                for (let j = 0; j < tareas.rowCount(idx); j++) {
                    const h = tareas.makeModelIndex(fila, j)
                    ops.push({ texto: tareas.data(h, 0), hacer: () => tareas.requestActivate(h) })
                }
                ops.push({ sep: true })
            }
            ops.push({ texto: abierta ? "Nueva ventana" : "Abrir", hacer: () => tareas.requestNewInstance(idx) })
            ops.push({ sep: true })
            ops.push(fijada ? { texto: "Quitar del Dock", hacer: () => tareas.requestRemoveLauncher(url) }
                            : { texto: "Mantener en el Dock", hacer: () => tareas.requestAddLauncher(url) })
            if (abierta) ops.push({ sep: true }, { texto: "Salir", hacer: () => tareas.requestClose(idx) })
            abrir(celda.x + celda.width / 2, dock.alto + dock.bajo + 8, ops)
        }
    }
}
