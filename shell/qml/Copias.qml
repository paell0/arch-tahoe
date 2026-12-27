import QtQuick
import Tahoe
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TM
// Historial del portapapeles. Intro o un clic lo pega en la ventana en la que se estaba.
Capa {
    id: v
    title: "Portapapeles"
    LayerShell.Window.scope: "copias"
    lamina: caja
    signal aviso(string icono, string texto)
    property string destino; property bool consola: false
    TM.TasksModel { id: ventanas; groupMode: TM.TasksModel.GroupDisabled; filterByVirtualDesktop: false; filterByActivity: false }
    function activa() { const a = ventanas.activeTask; return a.valid ? String(ventanas.data(a, TM.AbstractTasksModel.WinIdList)) : "" }
    function alternar() { visible ? cerrar() : abrir() }
    function abrir() {
        const a = ventanas.activeTask
        destino = activa(); consola = a.valid && /konsole|kitty|alacritty|foot|xterm|terminal/i.test(ventanas.data(a, TM.AbstractTasksModel.AppId) || "")
        campo.text = ""; filtrar(); visible = true; requestActivate(); campo.forceActiveFocus()
    }
    function filtrar(donde) { lista.model = copias.buscar(campo.text); lista.currentIndex = lista.count ? Math.min(donde ?? 0, lista.count - 1) : -1 }
    function usar(pegar) {
        const c = lista.model[lista.currentIndex]
        if (!c || !copias.poner(c.id)) return
        cerrar()
        if (pegar && destino !== "") vuelta.restart(); else aviso("edit-copy-symbolic", "Copiado")
    }
    Connections { target: copias; function onCambio() { if (v.visible) v.filtrar(lista.currentIndex) } }
    Timer { id: vuelta; property int bien; property int van; interval: 40; repeat: true
        onRunningChanged: { bien = 0; van = 0 }
        onTriggered: { if (v.activa() === v.destino) { if (++bien >= 3) { stop(); claves.pegar(v.consola) } } else { bien = 0; if (++van > 25) stop() } } }
    function hace(s) { const d = Math.max(0, Date.now() / 1000 - s); return d < 60 ? "ahora" : d < 3600 ? "hace " + Math.floor(d / 60) + " min" : d < 86400 ? "hace " + Math.floor(d / 3600) + " h" : d < 172800 ? "ayer" : new Date(s * 1000).toLocaleString(Qt.locale("es_ES"), "d MMM").replace(".", "") }

    Cristal { id: caja; x: Math.round((v.width - width) / 2); y: Math.round(Math.max(60, v.height * .14)); width: 640; radio: 28; tinte: Qt.rgba(.96, .96, .98, .66)
        height: 60 + Math.max(60, lista.height) + 46 }
    Item {
        x: caja.x; y: caja.y; width: caja.width; height: caja.height
        Kirigami.Icon { x: 20; y: 18; width: 24; height: 24; source: "search"; color: Tema.tenue; isMask: true }
        TextInput {
            id: campo
            x: 56; width: parent.width - 80; height: 60; verticalAlignment: Text.AlignVCenter
            font.pixelSize: 21; color: Tema.tinta; selectionColor: "#0a84ff"; clip: true
            onTextChanged: v.filtrar()
            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; font: campo.font; color: Tema.flojo; visible: campo.text === ""; text: "Buscar en lo copiado" }
            Keys.onEscapePressed: text === "" ? v.cerrar() : text = ""
            Keys.onDownPressed: lista.incrementCurrentIndex()
            Keys.onUpPressed: lista.decrementCurrentIndex()
            Keys.onPressed: e => {
                const c = lista.model[lista.currentIndex]
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; if (!e.isAutoRepeat) v.usar(!(e.modifiers & Qt.ShiftModifier)) }
                else if (e.key === Qt.Key_Delete && cursorPosition === text.length && c) { e.accepted = true; copias.borrar(c.id) }
            }
        }
        Text { visible: !lista.count; x: 0; y: 60; width: parent.width; height: 60; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: campo.text ? "No hay nada con eso" : "Aquí saldrá lo que copies"; font.pixelSize: 14; color: Tema.tenue }
        ListView {
            id: lista
            x: 10; y: 60; width: parent.width - 20; height: Math.min(contentHeight, v.height * .56); clip: true; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: f
                required property int index
                required property var modelData
                readonly property bool actual: ListView.isCurrentItem
                readonly property bool imagen: modelData.tipo === "imagen"
                readonly property bool enlace: modelData.tipo === "texto" && /^https?:\/\/\S+$/.test(modelData.texto)
                readonly property bool tono: modelData.tipo === "texto" && /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(modelData.texto)
                width: lista.width; height: imagen ? 84 : 54; radius: 14; color: actual ? "#0a84ff" : Tema.velo(z.containsMouse ? .06 : 0)
                readonly property color tinta: actual ? "white" : Tema.tinta
                readonly property color tenue: actual ? Qt.rgba(1, 1, 1, .78) : Tema.tenue
                MouseArea { id: z; anchors.fill: parent; hoverEnabled: true; onClicked: { lista.currentIndex = f.index; v.usar(true) } }
                Rectangle { visible: !f.imagen; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 9; color: f.tono ? f.modelData.texto : f.actual ? Qt.rgba(1, 1, 1, .2) : Tema.velo(.08)
                    Kirigami.Icon { visible: !f.tono; anchors.centerIn: parent; width: 18; height: 18; isMask: true; color: f.tinta; source: f.modelData.tipo === "archivos" ? "document-multiple-symbolic" : f.enlace ? "link-symbolic" : "draw-text-symbolic" } }
                Rectangle { visible: f.imagen; x: 10; y: 8; width: 110; height: 68; radius: 8; color: Tema.velo(.1); clip: true
                    Image { anchors.fill: parent; source: f.modelData.archivo; asynchronous: true; sourceSize.width: 240; fillMode: Image.PreserveAspectFit } }
                Column { x: f.imagen ? 134 : 54; width: parent.width - x - 84; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; maximumLineCount: 1; font.pixelSize: 14; color: f.tinta; text: f.imagen ? "Imagen" : f.modelData.texto.replace(/\s+/g, " ") }
                    Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: 11; color: f.tenue
                        text: [f.imagen ? f.modelData.ancho + " × " + f.modelData.alto : f.modelData.tipo === "archivos" ? (f.modelData.largo === 1 ? "1 archivo" : f.modelData.largo + " archivos") : f.modelData.largo > 60 ? f.modelData.largo.toLocaleString(Qt.locale("es_ES"), "f", 0) + " caracteres" : "", v.hace(f.modelData.cuando)].filter(x => x).join(", ") } }
                Row { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } spacing: 2
                    component Mando: Item { id: mn; property string ic; property bool ver: true; signal hacer(); width: 32; height: 32; opacity: ver ? 1 : 0; enabled: ver
                        Rectangle { anchors.fill: parent; radius: 16; color: f.actual ? Qt.rgba(1, 1, 1, .2) : Tema.velo(.1); visible: mz.containsMouse }
                        Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: mn.ic; isMask: true; color: f.tinta }
                        MouseArea { id: mz; anchors.fill: parent; hoverEnabled: true; onClicked: mn.hacer() } }
                    readonly property bool cerca: hh.hovered || f.actual
                    Mando { ic: f.modelData.fija ? "window-unpin-symbolic" : "window-pin-symbolic"; ver: parent.cerca || f.modelData.fija; onHacer: copias.fijar(f.modelData.id, !f.modelData.fija) }
                    Mando { ic: "edit-delete-remove-symbolic"; ver: parent.cerca; onHacer: copias.borrar(f.modelData.id) } }
                HoverHandler { id: hh }
            }
        }
        Text { x: 22; anchors { bottom: parent.bottom; bottomMargin: 15 } text: "Intro pega, Mayús + Intro solo copia, Supr borra"; font.pixelSize: 12; color: Tema.tenue }
        Rectangle { visible: lista.count > 0; anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 9 } width: va.implicitWidth + 22; height: 28; radius: 14; color: Tema.velo(vz.containsMouse ? .16 : .08)
            Text { id: va; anchors.centerIn: parent; text: "Vaciar"; font { pixelSize: 12; weight: Font.Medium } color: Tema.tinta }
            MouseArea { id: vz; anchors.fill: parent; hoverEnabled: true; onClicked: copias.vaciar() } }
    }
}
