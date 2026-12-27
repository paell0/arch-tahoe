import QtQuick
// Entre el inicio de sesión y el escritorio solo se ve el fondo, como en macOS
Rectangle {
    id: r
    property int stage
    color: "#000000"
    Image { anchors.fill: parent; source: "images/fondo.png"; fillMode: Image.PreserveAspectCrop; asynchronous: false }
}
