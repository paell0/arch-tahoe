import QtQuick
import QtQuick.Shapes
// Pila con su nivel y el rayo de carga
Row {
    id: p
    property int nivel: -1
    property bool carga: false
    property int letra: 13
    spacing: 5
    Item { width: 26; height: 12; anchors.verticalCenter: parent.verticalCenter; visible: p.nivel >= 0
        Rectangle { width: 23; height: 12; radius: 3.5; color: "transparent"; border { width: 1; color: Tema.tenue } }
        Rectangle { x: 24; y: 4; width: 1.5; height: 4; radius: 1; color: Tema.tenue }
        Rectangle { x: 2; y: 2; width: Math.max(2, 19 * p.nivel / 100); height: 8; radius: 2; color: p.nivel <= 20 && !p.carga ? "#ff3b30" : p.carga ? "#30b158" : Tema.tinta }
        Shape { x: 7; y: -1; width: 9; height: 14; visible: p.carga; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: 1; strokeColor: Tema.oscuro ? "#1d1d1f" : "#ffffff"; fillColor: Tema.tinta; PathSvg { path: "M5.500 .500L1 8H4L3.500 13.500L8 6H5Z" } } }
    }
    Text { anchors.verticalCenter: parent.verticalCenter; text: p.nivel < 0 ? "—" : p.nivel + " %"; font { pixelSize: p.letra; weight: Font.DemiBold; features: { "tnum": 1 } } color: p.nivel < 0 ? Tema.tenue : Tema.tinta }
}
