import QtQuick
import QtQuick.Window
import Tahoe
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TM
// Elegir qué se captura, sobre la pantalla congelada: arrastrar una zona, un clic en una ventana o Intro para todo
Instantiator {
    id: raiz
    readonly property TM.VirtualDesktopInfo escritorios: TM.VirtualDesktopInfo {}
    readonly property TM.TasksModel ventanas: TM.TasksModel { groupMode: TM.TasksModel.GroupDisabled; sortMode: TM.TasksModel.SortDisabled; filterByVirtualDesktop: true; virtualDesktop: raiz.escritorios.currentDesktop; filterByActivity: false; filterHidden: true }
    property string conRaton: "" // Intro captura la pantalla del ratón, tenga quien tenga el teclado
    function todo(suya) { capturas.recortar(capturas.pantallas.includes(conRaton) ? conRaton : suya, Qt.rect(0, 0, 0, 0)) }
    function ventanaEn(x, y) { // la de más arriba en ese punto
        let r = null, alto = -1
        for (let i = 0; i < ventanas.count; i++) {
            const m = ventanas.index(i, 0), g = ventanas.data(m, TM.AbstractTasksModel.Geometry), o = ventanas.data(m, TM.AbstractTasksModel.StackingOrder) ?? 0
            if (!g || ventanas.data(m, TM.AbstractTasksModel.IsMinimized) || ventanas.data(m, TM.AbstractTasksModel.IsLauncher) || x < g.x || y < g.y || x >= g.x + g.width || y >= g.y + g.height) continue
            if (o > alto) { alto = o; r = g }
        }
        return r
    }
    model: capturas.pantallas
    delegate: Window {
        id: v
        required property string modelData
        LayerShell.Window.screen: capturas.pantalla(modelData)
        // La pantalla se pone desde C++ y antes de enseñarse: la que se asigna en QML no llega y saldrían todas en la principal
        visible: false; Component.onCompleted: { capturas.colocar(v, modelData); visible = true }
        color: "black"; title: "Captura"
        width: Screen.width; height: Screen.height
        LayerShell.Window.scope: "captura"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
        property rect zona: Qt.rect(0, 0, 0, 0)
        property bool tirando: false
        readonly property bool hay: zona.width > 0 && zona.height > 0
        Image { anchors.fill: parent; source: "image://captura/" + v.modelData + "/" + capturas.vez; cache: false; smooth: false }
        // lo de fuera, oscurecido
        component Velo: Rectangle { color: Qt.rgba(0, 0, 0, .42) }
        Velo { width: parent.width; height: v.hay ? v.zona.y : parent.height }
        Velo { visible: v.hay; y: v.zona.y + v.zona.height; width: parent.width; height: parent.height - y }
        Velo { visible: v.hay; y: v.zona.y; width: v.zona.x; height: v.zona.height }
        Velo { visible: v.hay; x: v.zona.x + v.zona.width; y: v.zona.y; width: parent.width - x; height: v.zona.height }
        Rectangle { visible: v.hay; x: v.zona.x - 1; y: v.zona.y - 1; width: v.zona.width + 2; height: v.zona.height + 2; color: "transparent"; border { width: v.tirando ? 1 : 2; color: "white" } }
        Rectangle { // medidas
            visible: v.tirando && v.hay; width: med.implicitWidth + 14; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, .75)
            x: Math.max(4, Math.min(parent.width - width - 4, v.zona.x + v.zona.width - width)); y: v.zona.y + v.zona.height + 30 > parent.height ? v.zona.y + v.zona.height - 28 : v.zona.y + v.zona.height + 7
            Text { id: med; anchors.centerIn: parent; color: "white"; font { pixelSize: 12; features: { "tnum": 1 } } text: Math.round(v.zona.width * v.Screen.devicePixelRatio) + " × " + Math.round(v.zona.height * v.Screen.devicePixelRatio) } }
        Rectangle { // ayuda
            visible: !v.tirando; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 46 } width: ay.implicitWidth + 36; height: 36; radius: 18; color: Qt.rgba(0, 0, 0, .72); border { width: 1; color: Qt.rgba(1, 1, 1, .16) }
            Text { id: ay; anchors.centerIn: parent; textFormat: Text.StyledText; color: "white"; font.pixelSize: 13; text: "<b>Arrastra</b> una zona, <b>pulsa</b> una ventana o <b>Intro</b> para toda la pantalla" } }
        MouseArea {
            id: ra
            property point desde
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.CrossCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
            function apuntar(m) {
                const g = raiz.ventanaEn(m.x + v.Screen.virtualX, m.y + v.Screen.virtualY)
                if (!g) { v.zona = Qt.rect(0, 0, 0, 0); return }
                const x = Math.max(0, g.x - v.Screen.virtualX), y = Math.max(0, g.y - v.Screen.virtualY)
                v.zona = Qt.rect(x, y, Math.min(v.width, g.x - v.Screen.virtualX + g.width) - x, Math.min(v.height, g.y - v.Screen.virtualY + g.height) - y)
            }
            onEntered: raiz.conRaton = v.modelData
            onExited: if (!pressed) v.zona = Qt.rect(0, 0, 0, 0)
            onPressed: m => { if (m.button === Qt.RightButton) { capturas.cancelar(); return } desde = Qt.point(m.x, m.y) }
            onPositionChanged: m => {
                if (!pressed) { apuntar(m); return }
                if (!v.tirando && Math.hypot(m.x - desde.x, m.y - desde.y) > 4) v.tirando = true
                if (!v.tirando) return
                const x = Math.max(0, Math.min(v.width, m.x)), y = Math.max(0, Math.min(v.height, m.y))
                v.zona = Qt.rect(Math.min(x, desde.x), Math.min(y, desde.y), Math.abs(x - desde.x), Math.abs(y - desde.y))
            }
            onReleased: m => { if (m.button !== Qt.LeftButton) return
                if (!v.tirando) { apuntar(m); capturas.recortar(v.modelData, v.zona) }
                else if (v.zona.width > 2 && v.zona.height > 2) capturas.recortar(v.modelData, v.zona)
                else { v.tirando = false; apuntar(m) } }
        }
        Item { focus: true
            Keys.onEscapePressed: capturas.cancelar()
            Keys.onReturnPressed: raiz.todo(v.modelData)
            Keys.onEnterPressed: raiz.todo(v.modelData) }
        onVisibleChanged: if (visible) requestActivate()
    }
}
