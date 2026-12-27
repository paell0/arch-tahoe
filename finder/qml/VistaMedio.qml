import QtQuick
import QtMultimedia
import org.kde.kirigami as Kirigami
// Vídeo o música, con lo justo para manejarlo
Item {
    id: r
    property url fuente
    property var ficha
    readonly property bool mal: m.error !== MediaPlayer.NoError
    readonly property bool video: m.hasVideo
    readonly property string pie: ""
    function reloj(ms) { const s = Math.floor(ms / 1000), h = Math.floor(s / 3600), n = Math.floor(s / 60) % 60; return (h ? h + ":" + String(n).padStart(2, "0") : n) + ":" + String(s % 60).padStart(2, "0") }
    function alternar() { m.playing ? m.pause() : m.play() }
    MediaPlayer { id: m; source: r.fuente; autoPlay: true; videoOutput: sal; audioOutput: AudioOutput { id: au } }
    VideoOutput { id: sal; anchors { fill: parent; bottomMargin: 54 } visible: r.video; TapHandler { onTapped: r.alternar() } }
    Column { anchors { centerIn: parent; verticalCenterOffset: -27 } visible: !r.video && !r.mal; spacing: 14
        Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; width: 150; height: 150; source: r.ficha?.icono ?? "" }
        Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, r.width - 40); elide: Text.ElideRight; textFormat: Text.PlainText; color: Tema.tinta; font { pixelSize: 17; weight: Font.Bold } text: m.metaData.stringValue(MediaMetaData.Title) || (r.ficha?.nombre ?? "") }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: text !== ""; textFormat: Text.PlainText; color: Tema.tenue; text: m.metaData.stringValue(MediaMetaData.ContributingArtist) || m.metaData.stringValue(MediaMetaData.AlbumArtist) } }
    Rectangle {
        visible: !r.mal; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } width: Math.min(parent.width, 620); height: 42; radius: 21; color: Tema.encima
        component Bo: Item { id: b; property string ic; signal hacer(); width: 34; height: 34; anchors.verticalCenter: parent.verticalCenter
            Rectangle { anchors.fill: parent; radius: 17; color: Tema.marcado; visible: z.containsMouse }
            Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: b.ic; isMask: true; color: Tema.tinta }
            MouseArea { id: z; anchors.fill: parent; hoverEnabled: true; onClicked: b.hacer() } }
        Bo { x: 4; ic: m.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; onHacer: r.alternar() }
        Text { id: va; x: 46; anchors.verticalCenter: parent.verticalCenter; text: r.reloj(m.position); color: Tema.tenue; font { pixelSize: 12; features: { "tnum": 1 } } }
        Item { id: ba; anchors { left: va.right; right: to.left; margins: 12 } height: parent.height
            readonly property real parte: mb.pressed ? Math.max(0, Math.min(1, mb.mouseX / width)) : m.duration > 0 ? m.position / m.duration : 0
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: Tema.linea
                Rectangle { width: parent.width * ba.parte; height: 5; radius: 2.5; color: Tema.tinta } }
            Rectangle { x: ba.parte * ba.width - 7; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: Tema.tinta }
            MouseArea { id: mb; anchors.fill: parent; enabled: m.seekable; onReleased: m.position = ba.parte * m.duration } }
        Text { id: to; anchors { right: si.left; rightMargin: 6; verticalCenter: parent.verticalCenter } text: r.reloj(m.duration); color: Tema.tenue; font { pixelSize: 12; features: { "tnum": 1 } } }
        Bo { id: si; anchors { right: parent.right; rightMargin: 4 } ic: au.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"; onHacer: au.muted = !au.muted }
    }
}
