import QtQuick
import QtQuick.Shapes
// Dibujo propio de un auricular («izq», «der») o de la caja («caja»), en una casilla de 64 x 64
Item {
    id: a
    property string pieza: "izq"
    property bool pro: false
    width: 64; height: 64
    readonly property color canto: Tema.oscuro ? Qt.rgba(0, 0, 0, .35) : Qt.rgba(0, 0, 0, .22)
    readonly property color negro: "#2a2a2d"
    Shape {
        anchors.fill: parent; visible: a.pieza !== "caja"; preferredRendererType: Shape.CurveRenderer
        transform: Scale { origin.x: 32; xScale: a.pieza === "der" ? -1 : 1 }
        ShapePath { // almohadilla
            strokeWidth: a.pro ? 1 : 0; strokeColor: a.pro ? a.canto : "transparent"; fillColor: a.pro ? "#c9c9ce" : "transparent"
            PathSvg { path: "M43 13C50 10 55 14 55.5 20C56 27 51 31 45 29.500Z" } }
        ShapePath { // palo
            strokeWidth: 1; strokeColor: a.canto
            fillGradient: LinearGradient { x1: 20; x2: 32; y1: 0; y2: 0
                GradientStop { position: 0; color: "#d5d5da" } GradientStop { position: .45; color: "#ffffff" } GradientStop { position: 1; color: "#dcdce0" } }
            PathSvg { path: a.pro ? "M20 22H32V46A6 6 0 0 1 20 46Z" : "M20 22H31V53A5.500 5.500 0 0 1 20 53Z" } }
        ShapePath { // cabeza
            strokeWidth: 1; strokeColor: a.canto
            fillGradient: RadialGradient { centerX: 31; centerY: 15; focalX: 31; focalY: 15; centerRadius: 24
                GradientStop { position: 0; color: "#ffffff" } GradientStop { position: .6; color: "#f1f1f4" } GradientStop { position: 1; color: "#c4c4ca" } }
            PathSvg { path: "M20 26C18 14 25 6 35 6.500C44 7 49 13 48.500 21C48 29 42 34 36 33.500C34 33.300 32.500 32.500 32 34H20Z" } }
        ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: a.negro // micrófono y rejilla
            PathSvg { path: "M26.500 14.500L33.500 11.500A1.500 1.500 0 0 1 34.700 14.200L27.700 17.200A1.500 1.500 0 0 1 26.500 14.500Z" } }
    }
    Shape {
        anchors.fill: parent; visible: a.pieza === "caja"; preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1; strokeColor: a.canto
            fillGradient: LinearGradient { x1: 0; x2: 0; y1: 11; y2: 55
                GradientStop { position: 0; color: "#ffffff" } GradientStop { position: .55; color: "#f1f1f4" } GradientStop { position: 1; color: "#c9c9cf" } }
            PathSvg { path: "M20 11H44A16 16 0 0 1 60 27V39A16 16 0 0 1 44 55H20A16 16 0 0 1 4 39V27A16 16 0 0 1 20 11Z" } }
        ShapePath { strokeWidth: 1; strokeColor: Qt.rgba(0, 0, 0, .28); fillColor: "transparent"; PathSvg { path: "M4.500 26H59.500" } }
        ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#30b158"; PathSvg { path: "M30.200 34A1.800 1.800 0 1 1 33.800 34A1.800 1.800 0 1 1 30.200 34Z" } }
    }
}
