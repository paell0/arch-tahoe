import QtQuick
import org.kde.kirigami as Kirigami
import QtQuick.Effects
// Barra superior: flota sobre el contenido, que se desvanece por debajo
Item {
    id: b
    required property var v
    property bool buscando: false
    height: 58
    function buscar() { buscando = true; campo.forceActiveFocus(); campo.selectAll() }
    function dejar() { campo.text = ""; buscando = false }
    function mostrarBusqueda(t) { campo.text = t; buscando = t !== ""; espera.stop() } // al cambiar de pestaña
    property real franja: 0 // alto de la tira de pestañas
    Rectangle { anchors { fill: parent; bottomMargin: -14 - b.franja }
        gradient: Gradient { GradientStop { position: 0; color: Tema.fondo } GradientStop { position: .72; color: Qt.alpha(Tema.fondo, .94) } GradientStop { position: 1; color: Qt.alpha(Tema.fondo, 0) } } }
    // Mover solo al arrastrar: si empezara al pulsar, el doble clic ampliaría a medio movimiento
    MouseArea { anchors.fill: parent; property point ini; onPressed: e => ini = Qt.point(e.x, e.y)
        onPositionChanged: e => { if (pressed && Math.hypot(e.x - ini.x, e.y - ini.y) > 4) b.v.startSystemMove() }
        onDoubleClicked: b.v.ampliar() }
    Row {
        id: izq
        anchors { left: parent.left; leftMargin: b.v.conLateral ? 14 : 92; verticalCenter: parent.verticalCenter }
        spacing: 14
        Boton { visible: !b.v.conLateral; botones: [{ icono: "qrc:/qt/qml/Finder/iconos/lateral.svg", hacer: () => b.v.conLateral = true }] }
        Boton { botones: [
            { icono: "go-previous-symbolic", activo: b.v.atras.length > 0, hacer: () => b.v.volver() },
            { icono: "go-next-symbolic", activo: b.v.adelante.length > 0, hacer: () => b.v.avanzar() }] }
    }
    Text {
        anchors { left: izq.right; leftMargin: 14; right: der.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: b.v.titulo; textFormat: Text.PlainText; elide: Text.ElideMiddle; color: Tema.tinta; font { pixelSize: 15; weight: Font.Bold }
    }
    Row {
        id: der
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 10
        Boton { visible: b.v.enPapelera && !b.buscando; botones: [{ icono: "edit-undo-symbolic", activo: b.v.elegidas.length > 0, hacer: () => b.v.orden("restaurar") }, { icono: "user-trash-symbolic", activo: (b.v.carpeta?.cuenta ?? 0) > 0, hacer: () => b.v.orden("vaciar") }] }
        Boton { visible: !b.buscando || b.width > 640; botones: ["view-grid-symbolic", "view-list-symbolic", "view-file-columns-symbolic", "qrc:/qt/qml/Finder/iconos/galeria.svg"].map((n, i) => ({ icono: n, marcado: b.v.vista === i, hacer: () => b.v.ponerVista(i) })) }
        Boton { visible: b.width > 560; botones: [
            { icono: "view-sort-ascending-symbolic", hacer: (o) => b.v.menuOrden(o) },
            { icono: "qrc:/qt/qml/Finder/iconos/mas.svg", hacer: (o) => b.v.menuCarpeta(o) }] }
        Item {
            width: b.buscando ? 210 : 36; height: 36
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            RectangularShadow { anchors.fill: fc; radius: 18; blur: 14; offset.y: 3; color: Qt.rgba(0, 0, 0, Tema.oscuro ? .35 : .13) }
            Rectangle { id: fc; anchors.fill: parent; radius: 18; color: Tema.capsula; border { width: campo.activeFocus ? 2 : 1; color: campo.activeFocus ? Qt.alpha(Tema.azul, .55) : Tema.linea } }
            Kirigami.Icon { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; source: "edit-find-symbolic"; isMask: true; color: Tema.tinta; opacity: .85 }
            TextInput {
                id: campo
                visible: b.buscando; clip: true
                anchors { left: parent.left; leftMargin: 34; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                color: Tema.tinta; selectionColor: Tema.azul; selectByMouse: true
                Text { visible: !campo.text; text: "Buscar"; color: Tema.tenue; font: campo.font }
                onTextChanged: espera.restart()
                onActiveFocusChanged: if (!activeFocus && !text) b.buscando = false
                Keys.onEscapePressed: { b.dejar(); b.v.enfocar() }
                Keys.onReturnPressed: { espera.stop(); b.v.buscar(text); b.v.enfocar() }
                Keys.onDownPressed: b.v.enfocar()
            }
            Timer { id: espera; interval: 380; onTriggered: b.v.buscar(campo.text) }
            MouseArea { anchors.fill: parent; enabled: !b.buscando; onClicked: b.buscar() }
        }
    }
}
