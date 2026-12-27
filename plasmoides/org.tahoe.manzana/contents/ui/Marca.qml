// Lo escribe iconos/ep/generar.py
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
Item {   // Shape cambia su propio tamaño por el del trazo: el bueno lo da este
    implicitWidth: 31.64; implicitHeight: 15.96
    Shape {
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        transform: [Translate { x: -2; y: 6 }, Scale { xScale: 0.1400; yScale: 0.1400 }]
        ShapePath { strokeWidth: 12.00; strokeColor: Kirigami.Theme.textColor; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: "M80.55 24.00C84.24 8.00 73.09 0.00 58.63 2.00 41.16 4.00 28.16 17.00 28.70 32.00 29.24 47.00 43.16 56.00 57.39 55.00 70.62 54.00 75.31 38.00 62.54 37.00 49.78 36.00 15.54 50.00 9.77 75.00 5.85 92.00 17.77 101.00 34.00 100.00 50.23 99.00 65.54 89.00 76.54 76.00M88.69 97.00L88.89 97.00M169.85 14.00C162.85 40.00 156.77 62.00 149.62 80.00 144.15 95.00 132.54 102.00 121.23 99.00 109.92 96.00 109.46 85.00 119.31 77.00M133.93 44.00C125.55 24.00 150.86 1.00 182.86 1.00 208.86 1.00 217.85 14.00 212.16 30.00 205.77 49.00 181.23 60.00 162.62 54.00" } }
    }
}
