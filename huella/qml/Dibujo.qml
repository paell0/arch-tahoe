import QtQuick
import QtQuick.Shapes
// La huella: cada toque bueno rellena una parte de las crestas.
Item {
    id: h
    property int total: 9; property int pasos: 0; property bool exito: false; property bool mal: false; property bool espera: false; property bool oscuro: true
    width: 170; height: 206
    function late() { pulso.restart() }
    function tiembla() { temblor.restart() }
    readonly property color viva: exito ? "#34c759" : mal ? "#ff9f0a" : "#ff375f"
    // [momento en que se rellena, de 0 a 1; trazo]
    readonly property var crestas: [
        [0.879, "M78.9 201.0 L77.9 192.0 L77.2 183.0 L76.6 174.0 L76.2 165.0 L76.0 156.0 L76.1 147.0 L76.3 138.0 L76.4 135.0"],
        [0.182, "M76.9 123.0 L77.5 114.0 L78.2 105.0 L79.0 96.0 L79.1 95.0 L79.3 94.0 L79.7 93.1 L80.1 92.2 L80.8 91.4 L81.5 90.8 L82.3 90.2 L83.1 89.8 L84.1 89.6 L85.0 89.5 L85.9 89.6 L86.9 89.8 L87.7 90.2 L88.5 90.8 L89.2 91.4 L89.9 92.2 L90.3 93.1 L90.7 94.0 L90.9 95.0 L91.0 96.0 L90.2 105.0 L89.4 114.0 L89.0 120.0"],
        [0.667, "M88.1 132.0 L87.6 141.0 L87.2 150.0 L87.0 159.0 L86.9 168.0 L86.9 177.0 L87.1 186.0 L87.5 195.0 L87.8 201.0"],
        [0.485, "M69.4 198.0 L68.5 189.0 L67.8 180.0 L67.3 171.0 L67.0 162.0 L66.8 153.0 L66.9 144.0 L67.1 135.0 L67.2 132.0"],
        [0.061, "M67.7 120.0 L68.3 111.0 L68.9 102.0 L69.4 95.1 L69.7 92.5 L70.4 90.0 L71.5 87.6 L72.9 85.4 L74.6 83.5 L76.5 81.9 L78.7 80.6 L81.0 79.7 L83.4 79.2 L85.8 79.2 L88.2 79.5 L90.6 80.3 L92.8 81.4 L94.8 82.9 L96.6 84.7 L98.1 86.8 L99.3 89.1"],
        [0.030, "M100.1 102.0 L99.4 111.0 L98.7 120.0 L98.2 129.0 L97.7 138.0 L97.3 147.0 L97.0 156.0 L96.9 165.0 L96.9 174.0 L97.0 177.0"],
        [0.242, "M59.9 195.0 L59.1 186.0 L58.5 177.0 L58.0 168.0 L57.7 159.0 L57.6 150.0 L57.6 141.0 L57.8 132.0 L58.0 126.0"],
        [0.000, "M58.6 114.0 L59.2 105.0 L59.8 96.0 L60.1 91.7 L61.0 87.6 L62.5 83.6 L64.6 80.0 L67.2 76.8 L70.2 74.0 L73.6 71.8 L77.2 70.1 L81.1 69.1 L85.0 68.8 L88.9 69.1 L92.8 70.1 L96.4 71.8 L99.8 74.0"],
        [0.121, "M106.8 82.4 L108.5 86.2 L109.6 90.3 L110.2 94.6 L109.8 102.0 L109.1 111.0 L108.5 120.0 L108.0 129.0 L107.6 138.0 L107.3 147.0 L107.1 156.0 L107.0 165.0 L107.0 168.0"],
        [0.758, "M107.1 180.0 L107.3 189.0 L107.6 195.0"],
        [0.818, "M50.5 192.0 L49.7 183.0 L49.1 174.0 L48.7 165.0 L48.5 156.0 L48.4 147.0 L48.4 138.0 L48.5 132.0"],
        [0.091, "M48.9 120.0 L49.3 111.0 L49.8 102.0 L50.2 94.0 L51.0 88.2 L52.5 82.5 L54.9 77.2"],
        [0.576, "M61.7 68.1 L66.0 64.5 L70.8 61.7 L76.0 59.7 L81.4 58.6 L86.8 58.5 L92.2 59.2 L97.5 60.9 L102.4 63.5 L106.9 66.8 L110.9 70.9 L114.2 75.5 L116.8 80.7 L118.6 86.3 L119.6 92.1 L119.6 99.0 L119.4 102.0"],
        [0.545, "M118.7 114.0 L118.2 123.0 L117.8 132.0 L117.4 141.0 L117.2 150.0 L117.0 159.0 L117.0 168.0 L117.1 177.0 L117.3 186.0 L117.5 192.0"],
        [0.212, "M40.6 183.0 L40.0 174.0 L39.5 165.0 L39.3 156.0 L39.1 147.0 L39.1 138.0"],
        [0.152, "M39.3 126.0 L39.6 117.0 L40.0 108.0 L40.4 99.0 L40.8 91.0 L42.1 83.6 L44.4 76.5 L47.8 69.9 L52.0 63.9 L57.1 58.7 L62.8 54.5 L69.1 51.2 L75.8 49.1 L80.4 48.3"],
        [0.606, "M91.9 48.6 L98.7 50.4 L105.2 53.3 L111.1 57.2 L116.4 62.1 L120.9 67.8 L124.6 74.2 L127.2 81.2 L128.9 88.5 L129.4 96.0 L128.9 105.0 L128.4 114.0 L128.0 123.0 L127.9 126.0"],
        [0.455, "M127.4 138.0 L127.2 147.0 L127.1 156.0 L127.0 165.0 L127.1 174.0 L127.3 183.0 L127.4 186.0"],
        [0.909, "M30.8 174.0 L30.4 165.0 L30.1 156.0 L29.9 147.0 L29.8 138.0 L29.9 129.0 L30.1 120.0 L30.4 111.0 L30.7 102.0 L30.9 99.0"],
        [0.424, "M31.7 86.9 L33.6 78.0 L36.9 69.5 L41.3 61.7 L46.8 54.8 L53.3 48.8 L55.6 47.1"],
        [0.333, "M65.6 41.6 L73.8 39.0 L82.2 37.8 L90.6 38.0 L99.0 39.7 L104.4 41.6"],
        [0.515, "M114.4 47.1 L121.1 52.7 L127.0 59.3 L131.8 66.8 L135.4 75.1 L137.8 83.9 L138.9 92.9 L138.7 102.0 L138.4 108.0"],
        [0.697, "M137.9 120.0 L137.6 129.0 L137.3 138.0 L137.2 147.0 L137.1 156.0 L137.1 162.0"],
        [0.394, "M21.1 162.0 L20.8 153.0 L20.6 144.0 L20.5 135.0 L20.6 126.0 L20.7 117.0 L21.0 108.0 L21.1 105.0"],
        [0.273, "M21.5 92.4 L22.8 81.7 L25.6 71.4 L29.9 61.7 L33.5 55.6"],
        [0.727, "M42.4 45.0 L50.4 38.4 L59.1 33.3 L68.5 29.7 L78.4 27.7 L88.3 27.4 L98.2 28.8 L104.7 30.7"],
        [0.939, "M116.8 36.5 L125.0 42.6 L132.3 50.0 L138.3 58.6 L143.1 68.1 L146.4 78.2 L148.3 88.8"],
        [0.788, "M148.4 102.0 L148.0 111.0 L147.7 120.0 L147.5 129.0 L147.3 138.0 L147.1 147.0 L147.1 156.0 L147.1 165.0"],
        [0.364, "M11.3 141.0 L11.2 132.0 L11.2 123.0 L11.3 114.0 L11.5 105.0 L11.8 96.0 L12.7 83.6 L15.4 71.6"],
        [0.848, "M21.6 56.5 L28.1 46.2 L36.0 37.2 L45.1 29.7 L55.2 23.8 L66.1 19.6 L77.3 17.4 L81.2 17.1"],
        [0.636, "M96.5 17.9 L107.6 20.8 L118.2 25.6 L128.0 32.0 L136.8 40.1 L144.2 49.5 L148.4 56.5"],
        [0.303, "M154.6 71.6 L157.3 83.6 L158.2 96.0 L157.9 105.0 L157.7 114.0 L157.4 123.0 L157.3 132.0 L157.1 141.0 L157.1 144.0"],
        [0.970, "M43.6 18.6 L55.3 12.5 L67.8 8.5 L80.7 6.7 L93.7 7.1 L106.4 9.6"]
    ]
    SequentialAnimation { id: pulso; NumberAnimation { target: h; property: "scale"; to: 1.06; duration: 110; easing.type: Easing.OutQuad } NumberAnimation { target: h; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
    SequentialAnimation { id: temblor
        NumberAnimation { target: mueve; property: "x"; to: 9; duration: 50 } NumberAnimation { target: mueve; property: "x"; to: -8; duration: 80 }
        NumberAnimation { target: mueve; property: "x"; to: 5; duration: 70 } NumberAnimation { target: mueve; property: "x"; to: 0; duration: 60 } }
    transform: Translate { id: mueve }
    SequentialAnimation on opacity { running: h.espera && h.pasos === 0; loops: Animation.Infinite; onStopped: h.opacity = 1
        NumberAnimation { to: .5; duration: 850; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 850; easing.type: Easing.InOutSine } }
    Repeater {
        model: h.crestas
        Shape {
            id: s
            required property var modelData
            readonly property bool llena: modelData[0] < h.pasos / h.total
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 4.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                strokeColor: s.llena || (h.mal && h.pasos === 0) ? h.viva : h.oscuro ? "#4a4a4d" : "#cfcfd4"
                Behavior on strokeColor { ColorAnimation { duration: 320 } }
                PathSvg { path: s.modelData[1] }
            }
        }
    }
}
