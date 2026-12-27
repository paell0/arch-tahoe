import QtQuick
import org.kde.kirigami as Kirigami
// Icono del tema o miniatura, si la hay
Item {
    id: i
    property string icono
    property string mini
    property bool atenuado: false
    opacity: atenuado ? .5 : 1
    // En tamaños pequeños el tema da siluetas negras: se pide a 64 y se reduce
    Kirigami.Icon { readonly property real base: Math.max(64, i.width); anchors.centerIn: parent; width: base; height: base; scale: i.width / base; visible: foto.status !== Image.Ready; source: i.icono; fallback: "unknown"; smooth: true; layer { enabled: base !== i.width; smooth: true; mipmap: true } }
    Image { id: foto; anchors.centerIn: parent; width: parent.width; height: parent.height; source: i.mini; fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true
        Rectangle { visible: foto.status === Image.Ready; anchors.centerIn: parent; width: foto.paintedWidth; height: foto.paintedHeight; color: "transparent"; border { width: 1; color: Qt.rgba(0, 0, 0, .1) } } }
}
