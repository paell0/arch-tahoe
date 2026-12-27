import QtQuick
import QtQuick.Shapes
// Despertador a línea
Shape {
    id: c
    property color tinta: Tema.tinta
    width: 20; height: 20; preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeWidth: 1.7; strokeColor: c.tinta; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathSvg { path: "M10 4.4A6.7 6.7 0 1 1 9.99 4.4ZM10 7.6V11.1L12.4 12.6M2 5.2A8 8 0 0 1 5.2 2.2M18 5.2A8 8 0 0 0 14.8 2.2M5 16.2L3.6 17.8M15 16.2L16.4 17.8" } }
}
