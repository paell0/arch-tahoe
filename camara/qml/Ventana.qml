import QtQuick
import QtQuick.Window
import QtCore
import QtMultimedia
import org.kde.kirigami as Kirigami
import Camara
Window {
    id: v
    width: 980; height: 660; minimumWidth: 560; minimumHeight: 420
    title: "Cámara"; color: "#0c0c0d"; visible: true
    property bool enVideo: false
    property bool panel: true
    property int cuenta: 0
    property string problema: ""
    readonly property bool lista: visor.info.encendida ?? false
    readonly property real zoom: visor.info.local?.zoom ?? 1
    Settings { id: aj; category: "camara"; property bool espejo: true; property bool micro: true; property bool espera: false }

    function disparar() {
        if (visor.grabando) { visor.parar(); return }
        if (cuenta > 0) { cuenta = 0; tic.stop(); return }
        if (!lista) return
        if (aj.espera) { cuenta = 3; tic.start() } else ya()
    }
    function ya() { if (enVideo) visor.grabar(aj.micro); else { visor.foto(); destello.restart() } }
    Timer { id: tic; interval: 1000; repeat: true; onTriggered: if (--v.cuenta === 0) { stop(); v.ya() } }
    Visor { id: visor; pantalla: salida.videoSink; onFallo: q => { v.problema = q; olvido.restart() } }
    Timer { id: olvido; interval: 6000; onTriggered: v.problema = "" }
    Shortcut { sequences: ["Ctrl+,"]; onActivated: v.panel = !v.panel }
    onClosing: if (visor.grabando) visor.parar()

    Item {
        id: marco
        anchors { left: parent.left; top: parent.top; bottom: abajo.top; right: lateral.left }
        clip: true; focus: true
        Keys.onSpacePressed: v.disparar()
        VideoOutput {
            id: salida
            anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit; opacity: v.lista ? 1 : 0
            transform: Scale { origin.x: salida.width / 2; xScale: aj.espejo ? -1 : 1 }
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }
        MouseArea { // mover el encuadre cuando hay zoom; la rueda acerca y aleja
            anchors.fill: parent; enabled: v.lista
            cursorShape: v.zoom > 1 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
            property point p0; property real x0; property real y0
            onPressed: e => { marco.forceActiveFocus(); p0 = Qt.point(e.x, e.y); x0 = visor.info.local?.x ?? .5; y0 = visor.info.local?.y ?? .5 }
            onPositionChanged: e => {
                if (v.zoom <= 1) return
                const r = salida.contentRect, k = 1 / (v.zoom - 1)
                visor.ajustar({ x: Math.max(0, Math.min(1, x0 - (aj.espejo ? -1 : 1) * (e.x - p0.x) / r.width * k)), y: Math.max(0, Math.min(1, y0 - (e.y - p0.y) / r.height * k)) })
            }
            onWheel: w => visor.ajustar({ zoom: Math.max(1, Math.min(4, v.zoom + w.angleDelta.y / 1200)) })
        }
        Rectangle { id: blanco; anchors.fill: parent; color: "white"; opacity: 0; NumberAnimation { id: destello; target: blanco; property: "opacity"; from: .85; to: 0; duration: 380; easing.type: Easing.OutQuad } }
        Text { anchors.centerIn: parent; visible: v.cuenta > 0; text: v.cuenta; color: "white"; style: Text.Outline; styleColor: "#60000000"; font { pixelSize: 150; weight: Font.Light } }
        Column {
            anchors.centerIn: parent; width: Math.min(parent.width - 48, 380); spacing: 8; visible: !v.lista
            Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; width: 72; height: 72; source: "accessories-camera"; opacity: .9 }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: "#f0f0f0"; font { pixelSize: 19; weight: Font.DemiBold } wrapMode: Text.Wrap
                text: !visor.info.conectada ? "No hay ninguna cámara" : visor.info.error ? "La cámara no responde" : "Encendiendo la cámara…" }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: "#a5a5a8"; font.pixelSize: 14; wrapMode: Text.Wrap; visible: text
                text: !visor.info.conectada ? "Conéctala o, si es la del portátil, comprueba que no esté desactivada." : visor.info.error ?? "" }
        }
        Rectangle { // tiempo grabado
            anchors { top: parent.top; topMargin: 14; horizontalCenter: parent.horizontalCenter }
            visible: visor.grabando; width: t.width + 40; height: 28; radius: 14; color: "#c4231b"
            Rectangle { x: 13; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: "white"; SequentialAnimation on opacity { running: visor.grabando; loops: -1; NumberAnimation { to: .2; duration: 600 } NumberAnimation { to: 1; duration: 600 } } }
            Text { id: t; x: 28; anchors.verticalCenter: parent.verticalCenter; color: "white"; font { pixelSize: 13; weight: Font.DemiBold; features: { "tnum": 1 } } text: Math.floor(visor.segundos / 60) + ":" + String(visor.segundos % 60).padStart(2, "0") }
        }
        Rectangle { anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter } visible: v.problema !== ""; width: Math.min(pr.implicitWidth + 32, parent.width - 24); height: pr.height + 16; radius: 14; color: "#e02a2a2c"
            Text { id: pr; x: 16; y: 8; width: parent.width - 32; text: v.problema; color: "white"; wrapMode: Text.Wrap; font.pixelSize: 13 } }
    }

    component Redondo: Rectangle {
        id: rd
        property string icono
        property string nombre
        property bool puesto
        signal tocar
        width: 40; height: 40; radius: 20; color: puesto ? "#e8e8e8" : rh.containsMouse ? "#48484a" : "#2e2e30"
        border { width: activeFocus ? 2 : 0; color: "#0a7aff" }
        activeFocusOnTab: true; Keys.onSpacePressed: tocar()
        Accessible.role: Accessible.Button; Accessible.name: nombre; Accessible.checked: puesto; Accessible.onPressAction: tocar()
        Kirigami.Icon { anchors.centerIn: parent; width: 20; height: 20; source: rd.icono; isMask: true; color: rd.puesto ? "#161616" : "#f0f0f0" }
        MouseArea { id: rh; anchors.fill: parent; hoverEnabled: true; onClicked: rd.tocar() }
        Rectangle { visible: rh.containsMouse; z: 9; anchors { bottom: parent.top; bottomMargin: 8; horizontalCenter: parent.horizontalCenter } width: rt.width + 16; height: 24; radius: 7; color: "#48484a"; Text { id: rt; anchors.centerIn: parent; text: rd.nombre; color: "white"; font.pixelSize: 12 } }
    }
    Rectangle {
        id: abajo
        z: 2; anchors { left: parent.left; right: lateral.left; bottom: parent.bottom } height: 112; color: "#161617"
        Rectangle { // última captura
            anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
            width: 72; height: 48; radius: 8; color: "#2e2e30"; clip: true; visible: visor.ultima != ""
            Image { anchors.fill: parent; source: visor.ultimaEsVideo ? "" : visor.ultima; fillMode: Image.PreserveAspectCrop; sourceSize.width: 144; asynchronous: true }
            Kirigami.Icon { anchors.centerIn: parent; width: 24; height: 24; visible: visor.ultimaEsVideo; source: "media-playback-start"; isMask: true; color: "white" }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: visor.abrir() }
            Accessible.role: Accessible.Button; Accessible.name: "Abrir la última captura"; Accessible.onPressAction: visor.abrir()
        }
        Row { // Foto | Vídeo
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 } opacity: visor.grabando ? .3 : 1; enabled: !visor.grabando
            Repeater { model: ["Foto", "Vídeo"]
                Item { required property string modelData; required property int index; readonly property bool puesto: v.enVideo === (index === 1); width: 62; height: 24
                    Text { anchors.centerIn: parent; text: parent.modelData; color: parent.puesto ? "white" : "#a5a5a8"; font { pixelSize: 13; weight: parent.puesto ? Font.DemiBold : Font.Normal } }
                    MouseArea { anchors.fill: parent; onClicked: v.enVideo = parent.index === 1 }
                    Accessible.role: Accessible.RadioButton; Accessible.name: modelData; Accessible.checked: puesto; Accessible.onPressAction: v.enVideo = index === 1 } }
        }
        Rectangle { // disparador
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
            width: 60; height: 60; radius: 30; color: "transparent"; border { width: 3; color: "white" } opacity: v.lista || visor.grabando ? 1 : .35
            Rectangle { anchors.centerIn: parent; width: visor.grabando ? 24 : dm.pressed ? 42 : 48; height: width; radius: visor.grabando ? 6 : width / 2; color: v.enVideo ? "#ff3b30" : "white"; Behavior on width { NumberAnimation { duration: 130 } } }
            MouseArea { id: dm; anchors.fill: parent; onClicked: v.disparar() }
            Accessible.role: Accessible.Button; Accessible.name: visor.grabando ? "Parar" : v.enVideo ? "Grabar" : "Hacer foto"; Accessible.onPressAction: v.disparar()
        }
        Row {
            anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 10
            Redondo { visible: v.enVideo; icono: aj.micro ? "audio-input-microphone-symbolic" : "microphone-sensitivity-muted-symbolic"; nombre: aj.micro ? "Con sonido" : "Sin sonido"; puesto: aj.micro; onTocar: if (!visor.grabando) aj.micro = !aj.micro }
            Redondo { icono: "chronometer-symbolic"; nombre: "Esperar 3 segundos"; puesto: aj.espera; onTocar: aj.espera = !aj.espera }
            Redondo { icono: "configure-symbolic"; nombre: v.panel ? "Ocultar ajustes" : "Ver ajustes"; puesto: v.panel; onTocar: v.panel = !v.panel }
        }
    }
    Rectangle {
        id: lateral
        z: 3; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } width: v.panel ? 270 : 0; color: "#1f1f21"; clip: true
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Ajustes { width: 270; height: parent.height; visor: visor; espejo: aj.espejo; onEspejar: s => aj.espejo = s; enabled: v.lista; opacity: v.lista ? 1 : .45 }
    }
}
