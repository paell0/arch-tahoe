import QtQuick
import org.kde.kirigami as Kirigami
// Cápsula de volumen y brillo. kscreenlocker busca un elemento «onScreenDisplay», le pone estas propiedades y llama a show()
Item {
    id: v
    objectName: "onScreenDisplay"
    property Item lienzo
    property int timeout: 1700
    property var osdValue: 0
    property int osdMaxValue: 100
    property string osdAdditionalText
    property string icon
    property bool showingProgress: false
    // Copia tomada en show(): así no se ven a medias
    property string tipo; property string titulo; property string izq; property string der; property bool barra: false; property real valor: 0
    function show() {
        const mudo = icon === "audio-volume-muted", t = /^audio-volume/.test(icon) ? "sonido" : /keyboard/.test(icon) ? "teclado" : /brightness/.test(icon) ? "pantalla" : "otro"
        barra = showingProgress || mudo
        titulo = mudo ? "Sonido silenciado" : !showingProgress ? String(osdValue) : osdAdditionalText || ({ sonido: "Sonido", teclado: "Luz del teclado", pantalla: "Pantalla" })[t] || (/microphone/.test(icon) ? "Micrófono" : "")
        izq = mudo ? "audio-volume-muted-symbolic" : t === "sonido" ? "audio-volume-low-symbolic" : t === "pantalla" ? "low-brightness" : t === "teclado" ? "keyboard-brightness-symbolic" : /touchpad/.test(icon) ? "input-touchpad-symbolic" : icon
        der = t === "sonido" ? "audio-volume-high-symbolic" : t === "pantalla" ? "high-brightness" : ""
        suave.enabled = opacity > 0 && tipo === t; tipo = t
        valor = mudo ? 0 : showingProgress ? Math.max(0, Math.min(1, Number(osdValue) / 100)) : 0
        opacity = 1; fin.restart()
    }
    width: 300; height: barra ? 62 : 48
    opacity: 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
    Timer { id: fin; interval: v.timeout > 0 ? v.timeout : 1700; onTriggered: v.opacity = 0 }

    Item { id: forma; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 24; color: "white" } }
    Loader { anchors.fill: parent; active: !!v.lienzo && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: Vidrio { fondo: v.lienzo; mascara: forma; claro: .03; moverse: [v.x, v.y, v.height] } }
    Rectangle { anchors.fill: parent; radius: 24; color: Qt.rgba(.1, .1, .11, .42); border { width: 1; color: Qt.rgba(1, 1, 1, .2) } }
    component Icono: Kirigami.Icon { width: 17; height: 17; isMask: true; color: "white" }
    component Rotulo: Text { elide: Text.ElideRight; textFormat: Text.PlainText; text: v.titulo; color: "white"; font { family: "Inter"; pixelSize: 13; weight: Font.DemiBold } }
    Item { anchors.fill: parent; visible: !v.barra
        Icono { x: 17; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; source: v.izq }
        Rotulo { x: 48; width: parent.width - 64; anchors.verticalCenter: parent.verticalCenter } }
    Item { anchors.fill: parent; visible: v.barra
        Rotulo { x: 18; y: 10; width: parent.width - 36 }
        Icono { x: 17; y: 34; source: v.izq }
        Icono { x: parent.width - 34; y: 34; visible: v.der !== ""; source: v.der }
        Rectangle { id: pista; x: 44; y: 40; width: parent.width - (v.der === "" ? 62 : 88); height: 6; radius: 3; color: Qt.rgba(1, 1, 1, .22)
            property real n: v.valor
            Behavior on n { id: suave; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Rectangle { height: 6; radius: 3; color: "white"; width: Math.max(pista.n > 0 ? 6 : 0, pista.width * pista.n) } } }
}
