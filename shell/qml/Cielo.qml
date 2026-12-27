import QtQuick
import QtQuick.Shapes
// Dibujo del tiempo según el código WMO: sol o luna, nube y lo que caiga
Item {
    id: c
    property int codigo: 0
    property bool dia: true
    readonly property string que: codigo <= 1 ? "despejado" : codigo === 2 ? "claros" : codigo === 3 ? "nubes" : codigo <= 48 ? "niebla" : codigo <= 57 ? "llovizna"
        : codigo <= 67 ? "lluvia" : codigo <= 77 ? "nieve" : codigo <= 82 ? "chubascos" : codigo <= 86 ? "nieve" : "tormenta"
    readonly property bool astro: ["despejado", "claros", "chubascos"].includes(que)
    readonly property bool nube: que !== "despejado"
    readonly property bool cae: !["despejado", "claros", "nubes"].includes(que)
    readonly property color sol: "#ffc62e"
    readonly property color agua: Tema.oscuro ? "#6cb0ff" : "#2467d6"
    width: 24; height: width
    Item {
        width: 24; height: 24; scale: c.width / 24; transformOrigin: Item.TopLeft
        Shape { // sol: entero, o asomando por detrás de la nube
            visible: c.astro && c.dia; preferredRendererType: Shape.CurveRenderer; anchors.fill: parent
            transform: [Translate { x: -12; y: -12 }, Scale { xScale: c.nube ? .72 : 1; yScale: c.nube ? .72 : 1 }, Translate { x: c.nube ? 15.5 : 12; y: c.nube ? 8.5 : 12 }]
            ShapePath { strokeWidth: 2; strokeColor: c.sol; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: "M12 1.6V3.6M12 20.4V22.4M1.6 12H3.6M20.4 12H22.4M4.65 4.65L6.05 6.05M17.95 17.95L19.35 19.35M19.35 4.65L17.95 6.05M6.05 17.95L4.65 19.35" } }
            ShapePath { strokeWidth: -1; fillColor: c.sol; PathAngleArc { centerX: 12; centerY: 12; radiusX: 5; radiusY: 5; startAngle: 0; sweepAngle: 360 } }
        }
        Shape { // luna
            visible: c.astro && !c.dia; preferredRendererType: Shape.CurveRenderer; anchors.fill: parent
            transform: [Translate { x: -12; y: -12 }, Scale { xScale: c.nube ? .7 : 1; yScale: c.nube ? .7 : 1 }, Translate { x: c.nube ? 15.5 : 12; y: c.nube ? 8 : 12 }]
            ShapePath { strokeWidth: -1; fillColor: Tema.oscuro ? "#f3e7b8" : "#8a7a3c"; PathSvg { path: "M20.5 14.6A9 9 0 1 1 9.4 3.5A7.2 7.2 0 0 0 20.5 14.6Z" } }
        }
        Shape { // nube, más alta si cae algo
            visible: c.nube; y: c.cae ? -3 : 1; width: 24; height: 24; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: Tema.oscuro ? "#e8e8ee" : "#74747c"; PathSvg { path: "M6.6 19A4.6 4.6 0 0 1 6.1 9.85A6.2 6.2 0 0 1 17.9 10.9A4.1 4.1 0 0 1 17.6 19Z" } }
        }
        Shape {
            visible: c.cae; anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: c.que === "nieve" ? 2.6 : c.que === "llovizna" ? 1.4 : 1.8; strokeColor: c.que === "niebla" ? Tema.tenue : c.que === "nieve" ? (Tema.oscuro ? "#ffffff" : "#5b8fd0") : c.que === "tormenta" ? c.sol : c.agua
                fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathSvg { path: ({ niebla: "M5 19H19M7.5 22.4H16.5", llovizna: "M8 19L7.5 20.4M12.4 19L11.9 20.4M16.8 19L16.3 20.4", nieve: "M7.6 19.6V19.61M12 22V22.01M16.4 19.6V19.61",
                    tormenta: "M13 17.6L10.6 20.2H13.4L11.2 23" })[c.que] || "M8.2 18.8L6.8 22M12.6 18.8L11.2 22M17 18.8L15.6 22" } }
        }
    }
}
