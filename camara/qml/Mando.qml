import QtQuick
// Deslizador con nombre. Doble clic: vuelve al valor de fábrica
Item {
    id: m
    property string texto
    property real desde: 0
    property real hasta: 100
    property real paso: 1
    property real valor: 0
    property var fabrica
    property string rotulo: hasta > desde ? Math.round(parte * 100) + " %" : ""
    property bool vivo: true
    signal cambiar(real v)
    property real mano: 0
    readonly property bool cogido: t.pressed
    readonly property real visto: cogido || espera.running ? mano : valor
    readonly property real parte: hasta > desde ? Math.max(0, Math.min(1, (visto - desde) / (hasta - desde))) : 0
    width: parent?.width ?? 0; height: 46; opacity: vivo ? 1 : .4; enabled: vivo
    activeFocusOnTab: vivo
    function poner(v) { const p = paso > 0 ? paso : (hasta - desde) / 100; v = Math.max(desde, Math.min(hasta, desde + Math.round((v - desde) / p) * p)); if (v === visto && espera.running) return; mano = v; espera.restart(); cambiar(v) }
    Timer { id: espera; interval: 900 } // hasta que la cámara confirme, manda la mano
    Keys.onLeftPressed: poner(visto - Math.max(paso, (hasta - desde) / 50))
    Keys.onRightPressed: poner(visto + Math.max(paso, (hasta - desde) / 50))
    Accessible.role: Accessible.Slider; Accessible.name: texto
    Text { text: m.texto; color: "#ededed"; font.pixelSize: 13 }
    Text { anchors.right: parent.right; text: m.rotulo; color: "#a5a5a8"; font { pixelSize: 12; features: { "tnum": 1 } } }
    Rectangle {
        id: via
        y: 29; width: parent.width; height: 4; radius: 2; color: "#4a4a4c"
        Rectangle { width: bola.x + 9; height: 4; radius: 2; color: "#e8e8e8" }
        Rectangle { id: bola; x: m.parte * (via.width - 18); y: -7; width: 18; height: 18; radius: 9; color: "white"; border { width: m.activeFocus ? 2 : 0; color: "#0a7aff" } }
    }
    MouseArea {
        id: t
        y: 18; width: parent.width; height: 26; preventStealing: true
        function ir(x) { m.poner(m.desde + Math.max(0, Math.min(1, (x - 9) / (width - 18))) * (m.hasta - m.desde)) }
        onPressed: e => { m.mano = m.valor; ir(e.x) }
        onPositionChanged: e => ir(e.x)
        onDoubleClicked: if (m.fabrica !== undefined) m.poner(m.fabrica)
    }
}
