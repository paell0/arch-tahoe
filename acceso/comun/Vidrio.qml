import QtQuick
import QtQuick.Effects
// Trozo de fondo desenfocado y aclarado, recortado con la forma de `mascara`
Item {
    id: v
    required property Item fondo
    required property Item mascara
    property real claro: .16
    property var moverse              // lo que cambia su posición en pantalla
    ShaderEffectSource { id: trozo; anchors.fill: parent; sourceItem: v.fondo; visible: false; sourceRect: { v.moverse; v.fondo.height; v.width; const p = v.mapToItem(v.fondo, 0, 0); return Qt.rect(p.x, p.y, v.width, v.height) } }
    MultiEffect {
        anchors.fill: parent; source: trozo; autoPaddingEnabled: false
        blurEnabled: true; blur: 1; blurMax: 40; brightness: v.claro; saturation: .25
        maskEnabled: true; maskSource: v.mascara; maskThresholdMin: .5; maskSpreadAtMin: 1
    }
}
