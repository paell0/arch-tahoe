import QtQuick
import QtQuick.Shapes
// Marca de cada herramienta, a línea: un destello para Claude, una estrella para Antigravity y un cursor de terminal para Codex
Shape {
    id: g
    property string de; property color tinta: Tema.tinta
    width: 14; height: 14; preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeWidth: 1.6; strokeColor: g.tinta; fillColor: g.de === "antigravity" ? g.tinta : "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathSvg { path: g.de === "claude" ? "M7 1V13M1 7H13M2.8 2.8L11.2 11.2M11.2 2.8L2.8 11.2" : g.de === "antigravity" ? "M7 .8C7.5 4.8 9.2 6.5 13.2 7C9.2 7.5 7.5 9.2 7 13.2C6.5 9.2 4.8 7.5 .8 7C4.8 6.5 6.5 4.8 7 .8Z" : "M2 3L6 7L2 11M8 11.5H12.5" } }
}
