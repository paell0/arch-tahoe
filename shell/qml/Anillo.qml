import QtQuick
import QtQuick.Shapes
// Anillo de lo que queda, con la marca del ritmo constante
Item {
    id: a
    property real q: 0            // 0–1, lo que queda
    property real marca: -1       // 0–1, lo que quedaría a ritmo constante; -1 sin marca
    property real grosor: 12
    property color tinta: Tema.tinta
    readonly property real radio: width / 2 - grosor / 2
    height: width
    component Arco: Shape {
        id: s
        property real vuelta: 360; property color c; property real g: a.grosor
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: s.g; strokeColor: s.c; fillColor: "transparent"; capStyle: s.vuelta >= 360 ? ShapePath.FlatCap : ShapePath.RoundCap
            PathAngleArc { centerX: a.width / 2; centerY: a.width / 2; radiusX: a.radio; radiusY: a.radio; startAngle: -90; sweepAngle: s.vuelta } }
    }
    Arco { c: Tema.velo(.12) }
    Arco { visible: a.q > .002; c: a.tinta; vuelta: Math.min(360, a.q * 360) }
    Rectangle { // cruza el anillo
        visible: a.marca >= 0; width: 3; height: a.grosor + 6; radius: 1.5; color: "#ff3b30"; antialiasing: true
        x: a.width / 2 - 1.5; y: -3
        transform: Rotation { origin { x: 1.5; y: a.width / 2 + 3 } angle: a.marca * 360 }
    }
}
