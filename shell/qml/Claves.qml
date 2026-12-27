import QtQuick
import Tahoe
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TM

// Panel de contraseñas: se elige una cuenta y se teclea en la ventana que estaba activa.
Capa {
    id: v
    title: "Contraseñas"
    LayerShell.Window.scope: "claves"
    lamina: caja
    signal aviso(string icono, string texto)

    // Ventana de destino: la última activa antes de abrir el panel
    property string destino; property string destinoNombre; property var destinoIcono; property string destinoPistas
    property string ultima; property string modoUltimo
    property int espera: 0
    TM.TasksModel { id: ventanas; groupMode: TM.TasksModel.GroupDisabled; filterByVirtualDesktop: false; filterByActivity: false }
    function activa() { const a = ventanas.activeTask; return a.valid ? String(ventanas.data(a, TM.AbstractTasksModel.WinIdList)) : "" }

    function alternar() { visible ? cerrar() : abrir() }
    function abrir() {
        const a = ventanas.activeTask
        destino = activa()
        destinoNombre = a.valid ? ventanas.data(a, TM.AbstractTasksModel.AppName) || "" : ""
        destinoIcono = a.valid ? ventanas.data(a, Qt.DecorationRole) : ""
        destinoPistas = a.valid ? [destinoNombre, ventanas.data(a, TM.AbstractTasksModel.AppId), ventanas.data(a, Qt.DisplayRole)].join(" ") : ""
        campo.text = ""; claves.abrir(); visible = true; requestActivate(); enfocar(); filtrar()
    }
    function enfocar() { if (claves.estado === "sin-sesion") boton.forceActiveFocus(); else campo.forceActiveFocus() }
    onVisibleChanged: if (!visible) campo.text = ""

    function llano(t) { return String(t).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    function filtrar() {
        const abierto = claves.estado === "abierto", q = llano(campo.text).split(/\s+/).filter(x => x)
        const pistas = llano(destinoPistas).split(/[^a-z0-9]+/).filter(x => x.length > 2 && !/^(com|org|desktop|app|www|the|usr|bin|net|https?)$/.test(x))
        const r = []
        if (abierto) for (const c of claves.lista) {
            const n = llano(c.nombre), t = n + " " + llano(c.usuario) + " " + llano(c.webs)
            if (!q.every(x => t.includes(x))) continue
            let p = 0
            for (const x of pistas) if (n.split(/[^a-z0-9]+/).includes(x)) p += 4; else if (llano(c.webs).split(/[^a-z0-9]+/).includes(x)) p += 3
            if (c.id === ultima && p > 0) p += 1
            if (q.length && n.startsWith(q[0])) p += 2
            r.push(Object.assign({ puntos: p }, c))
        }
        r.sort((a, b) => b.puntos - a.puntos || a.nombre.localeCompare(b.nombre))
        lista.model = r.slice(0, 60)
        lista.currentIndex = r.length ? 0 : -1
    }
    function elegir(modo) {
        const c = lista.model[lista.currentIndex]
        if (!c) return
        if (destino === "") { nota.text = "No hay ninguna ventana activa donde escribir"; return }
        ultima = c.id; claves.preparar(c.id, modo)
    }
    Connections {
        target: claves
        function onCambio() { nota.text = claves.error; if (v.visible) { v.enfocar(); v.filtrar() } }
        function onListaCambiada() { if (v.visible) v.filtrar() }
        function onPreparado() { v.cerrar(); v.espera = 0; vuelta.restart() }
        function onFallo(t) { if (v.visible) nota.text = t; else v.aviso("dialog-warning-symbolic", t) }
    }
    // Solo se escribe si el foco vuelve a la misma ventana, y se corta si cambia a mitad
    Timer {
        id: vuelta
        interval: 60; repeat: true
        onTriggered: {
            if (v.activa() === v.destino) { if (++v.espera >= 4) { stop(); vigila.restart(); claves.escribir() } return }
            v.espera = 0
            if (++fallos > 20) { stop(); claves.descartar(); v.aviso("dialog-warning-symbolic", "La ventana ha cambiado: no he escrito nada") }
        }
        property int fallos: 0
        onRunningChanged: fallos = 0
    }
    Timer { id: vigila; interval: 10000 }
    Connections { target: ventanas; function onActiveTaskChanged() { if (vigila.running && v.activa() !== v.destino) { vigila.stop(); claves.descartar() } } }

    Cristal {
        id: caja
        readonly property bool abierto: claves.estado === "abierto"
        x: Math.round((v.width - width) / 2); y: 190; width: 600
        height: abierto ? 60 + Math.max(lista.height, 44) + 48 : claves.estado === "sin-sesion" || claves.estado === "falta" ? 170 : 96
        radio: 28
        tinte: Qt.rgba(.96, .96, .98, .66)
    }
    Item {
        x: caja.x; y: caja.y; width: caja.width; height: caja.height
        Kirigami.Icon { x: 20; y: 18; width: 24; height: 24; source: caja.abierto ? "search" : "object-locked-symbolic"; color: Tema.tenue; isMask: true }
        TextInput {
            id: campo
            readonly property bool maestra: claves.estado !== "abierto"
            x: 56; width: parent.width - 80 - (chapa.visible ? chapa.width + 10 : 0); height: 60
            visible: claves.estado !== "sin-sesion" && claves.estado !== "falta"
            readOnly: claves.estado === "cargando" || claves.estado === "cerrado"
            echoMode: maestra ? TextInput.Password : TextInput.Normal
            inputMethodHints: maestra ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone
            onMaestraChanged: text = ""
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 21; color: Tema.tinta; selectionColor: "#0a84ff"; clip: true
            onTextChanged: { if (!maestra) v.filtrar(); else if (text !== "") nota.text = "" }
            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; font: campo.font; color: Tema.flojo; visible: campo.text === ""
                text: claves.estado === "abierto" ? "Buscar una cuenta" : claves.estado === "bloqueado" ? "Contraseña maestra" : claves.estado === "cargando" ? "Abriendo Bitwarden…" : "Bitwarden está cerrado" }
            Keys.onEscapePressed: text === "" ? v.cerrar() : text = ""
            Keys.onDownPressed: lista.incrementCurrentIndex()
            Keys.onUpPressed: lista.decrementCurrentIndex()
            Keys.onPressed: e => {
                if (e.key !== Qt.Key_Return && e.key !== Qt.Key_Enter) return
                e.accepted = true
                if (e.isAutoRepeat) return
                if (claves.estado === "bloqueado") { const t = text; text = ""; claves.desbloquear(t) }
                else if (claves.estado === "cerrado") claves.abrir()
                else if (claves.estado === "abierto") v.elegir(e.modifiers & Qt.ControlModifier ? "clave" : e.modifiers & Qt.AltModifier ? "usuario" : e.modifiers & Qt.ShiftModifier ? "codigo" : "todo")
            }
        }
        // Dónde se va a escribir
        Row {
            id: chapa
            visible: caja.abierto && v.destino !== ""
            anchors { right: parent.right; rightMargin: 20 } y: 19; spacing: 6
            Kirigami.Icon { width: 22; height: 22; source: v.destinoIcono }
            Text { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 150); elide: Text.ElideRight; textFormat: Text.PlainText; text: v.destinoNombre; font.pixelSize: 13; color: Tema.tenue }
        }
        Column {
            visible: claves.estado === "sin-sesion" || claves.estado === "falta"
            x: 56; y: 20; width: parent.width - 80; spacing: 12
            Text { width: parent.width; wrapMode: Text.WordWrap; font { pixelSize: 17; weight: Font.DemiBold } color: Tema.tinta; text: claves.estado === "falta" ? "Falta la herramienta de Bitwarden" : "Conecta tu cuenta de Bitwarden" }
            Text { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: Tema.tenue
                text: claves.estado === "falta" ? "Instálala con: yay -S bitwarden-cli-bin" : "Solo hace falta una vez. Se abre una ventana que te pide el correo, la contraseña maestra y el código de verificación." }
            Rectangle {
                id: boton
                visible: claves.estado === "sin-sesion"
                width: 130; height: 32; radius: 16; color: "#0a84ff"
                function pulsar() { v.cerrar(); claves.iniciarSesion() }
                Text { anchors.centerIn: parent; text: "Iniciar sesión"; font { pixelSize: 13; weight: Font.DemiBold } color: "white" }
                TapHandler { onTapped: boton.pulsar() }
                Keys.onReturnPressed: pulsar()
                Keys.onEnterPressed: pulsar()
                Keys.onEscapePressed: v.cerrar()
            }
        }
        ListView {
            id: lista
            x: 10; y: 60; width: parent.width - 20; height: Math.min(contentHeight, 320)
            visible: caja.abierto; clip: true
            delegate: Rectangle {
                id: fila
                required property int index
                required property var modelData
                readonly property bool sel: ListView.isCurrentItem
                width: ListView.view.width; height: 46; radius: 12
                color: sel ? "#0a84ff" : "transparent"
                Rectangle {
                    x: 10; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: 8; color: fila.sel ? Qt.rgba(1, 1, 1, .22) : Tema.velo(.1)
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: (fila.modelData.nombre || "?").charAt(0).toUpperCase(); font { pixelSize: 15; weight: Font.DemiBold } color: fila.sel ? "white" : Tema.tinta }
                }
                Text { x: 52; y: 6; width: parent.width - 110; elide: Text.ElideRight; textFormat: Text.PlainText; text: fila.modelData.nombre; font { pixelSize: 14; weight: Font.DemiBold } color: fila.sel ? "white" : Tema.tinta }
                Text { x: 52; y: 25; width: parent.width - 110; elide: Text.ElideRight; textFormat: Text.PlainText; text: fila.modelData.usuario; font.pixelSize: 12; color: fila.sel ? Qt.rgba(1, 1, 1, .8) : Tema.tenue }
                Text { visible: fila.modelData.codigo; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "código"; font.pixelSize: 11; color: fila.sel ? Qt.rgba(1, 1, 1, .8) : Tema.flojo }
                HoverHandler { onHoveredChanged: if (hovered) lista.currentIndex = fila.index }
                TapHandler { onTapped: { lista.currentIndex = fila.index; v.elegir("todo") } }
            }
        }
        Text { visible: caja.abierto && lista.count === 0; x: 56; y: 72; text: claves.lista.length ? "Ninguna cuenta coincide" : "Cargando tus cuentas…"; font.pixelSize: 14; color: Tema.tenue }
        Text {
            id: nota
            x: 24; width: parent.width - 48; anchors { bottom: parent.bottom; bottomMargin: 16 }
            visible: text !== ""; elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: 12; color: "#ff6961"
        }
        Text {
            visible: nota.text === "" && (caja.abierto || claves.estado === "bloqueado")
            x: 24; width: parent.width - 48; anchors { bottom: parent.bottom; bottomMargin: 16 }
            elide: Text.ElideRight; font.pixelSize: 12; color: Tema.tenue
            text: caja.abierto ? "↩ usuario y contraseña    Ctrl ↩ contraseña    Alt ↩ usuario    Mayús ↩ código" : "Se vuelve a bloquear a los 10 minutos, al bloquear la pantalla y al suspender"
        }
    }
}
