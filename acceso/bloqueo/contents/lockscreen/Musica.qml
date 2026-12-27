import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
// Lo que está sonando, sobre el usuario. Solo aparece si hay algo en marcha o en pausa.
Item {
    id: m
    property Item lienzo                 // fondo de la pantalla, para el vidrio
    readonly property var jug: modelo.currentPlayer
    readonly property bool sonando: jug?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool hay: !!jug && (jug.track ?? "") !== "" && (sonando || jug.playbackStatus === Mpris.PlaybackStatus.Paused)
    readonly property real largo: jug?.length ?? 0
    readonly property real punto: Math.max(0, Math.min(largo, jug?.position ?? 0))
    width: 330; height: largo > 0 ? 152 : 122
    opacity: hay ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
    Mpris.Mpris2Model { id: modelo }
    Timer { interval: 1000; repeat: true; running: m.sonando && m.visible; triggeredOnStart: true; onTriggered: m.jug.updatePosition() }
    function reloj(us) { const s = Math.floor(us / 1e6), h = Math.floor(s / 3600), n = x => String(x).padStart(2, "0"); return (h ? h + ":" + n(Math.floor(s / 60) % 60) : Math.floor(s / 60)) + ":" + n(s % 60) }

    Item { id: forma; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 26; color: "white" } }
    Loader { anchors.fill: parent; active: !!m.lienzo && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: Vidrio { fondo: m.lienzo; mascara: forma; claro: .03; moverse: [m.x, m.y, m.height] } }
    Rectangle { anchors.fill: parent; radius: 26; color: Qt.rgba(.1, .1, .11, .42); border { width: 1; color: Qt.rgba(1, 1, 1, .2) } }

    // Carátula
    Item {
        id: marco
        x: 16; y: 16; width: 54; height: 54
        Rectangle { id: hueco; anchors.fill: parent; radius: 11; color: Qt.rgba(1, 1, 1, .16); layer.enabled: true
            Kirigami.Icon { anchors.centerIn: parent; width: 26; height: 26; source: "view-media-track"; isMask: true; color: "white"; opacity: .7; visible: foto.status !== Image.Ready } }
        Image { id: foto; anchors.fill: parent; source: m.jug?.artUrl ?? ""; visible: false; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(108, 108) }
        Item { id: molde; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 11 } }
        MultiEffect { anchors.fill: parent; source: foto; visible: foto.status === Image.Ready; maskEnabled: true; maskSource: molde; maskThresholdMin: .5; maskSpreadAtMin: 1 }
    }
    Column {
        x: 82; width: parent.width - 98; anchors.verticalCenter: marco.verticalCenter; spacing: 3
        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; maximumLineCount: 1; text: m.jug?.track ?? ""; color: "white"; font { family: "Inter"; pixelSize: 14; weight: Font.DemiBold } }
        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; maximumLineCount: 1; text: m.jug?.artist || m.jug?.identity || ""; color: "white"; opacity: .68; font { family: "Inter"; pixelSize: 13 } }
    }
    // Avance
    Item {
        visible: m.largo > 0; x: 16; y: 82; width: parent.width - 32; height: 22
        Rectangle { width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, .22)
            Rectangle { height: 5; radius: 2.5; color: "white"; opacity: .92; width: m.largo > 0 ? Math.max(5, parent.width * m.punto / m.largo) : 0 } }
        component Hora: Text { y: 9; color: "white"; opacity: .6; font { family: "Inter"; pixelSize: 11; features: { "tnum": 1 } } }
        Hora { text: m.reloj(m.punto) }
        Hora { anchors.right: parent.right; text: "-" + m.reloj(m.largo - m.punto) }
    }
    // Mandos
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 11 } spacing: 26
        component Mando: Item {
            id: b
            property string icono; property int lado: 24
            signal pulsado()
            width: 34; height: 30; opacity: enabled ? (zona.pressed ? .5 : 1) : .35
            onIconoChanged: dibujo.requestPaint()
            Canvas { // macizos y con las puntas redondeadas
                id: dibujo
                anchors.centerIn: parent; width: b.lado + 4; height: b.lado
                onPaint: {
                    const c = getContext("2d"), h = height, tri = (x, an, al, s) => { c.beginPath(); c.moveTo(x, h / 2 - al); c.lineTo(x + s * an, h / 2); c.lineTo(x, h / 2 + al); c.closePath(); c.fill(); c.stroke() }
                    c.reset(); c.fillStyle = c.strokeStyle = "white"; c.lineJoin = c.lineCap = "round"; c.lineWidth = 2.4
                    if (b.icono === "pausa") { c.lineWidth = 5.4; for (const x of [width / 2 - 5, width / 2 + 5]) { c.beginPath(); c.moveTo(x, h / 2 - 7.5); c.lineTo(x, h / 2 + 7.5); c.stroke() } }
                    else if (b.icono === "tocar") tri(width / 2 - 6.5, 15, 9, 1)
                    else { const s = b.icono === "sigue" ? 1 : -1; tri(width / 2 - s * 10.5, 9.5, 6.2, s); tri(width / 2 + s * .5, 9.5, 6.2, s) }
                } }
            MouseArea { id: zona; anchors.fill: parent; onClicked: b.pulsado() }
        }
        Mando { icono: "antes"; enabled: m.jug?.canGoPrevious ?? false; onPulsado: m.jug.Previous() }
        Mando { icono: m.sonando ? "pausa" : "tocar"; lado: 30; enabled: m.jug?.canControl ?? false; onPulsado: m.jug.PlayPause() }
        Mando { icono: "sigue"; enabled: m.jug?.canGoNext ?? false; onPulsado: m.jug.Next() }
    }
}
