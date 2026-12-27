import QtQuick
Flickable {
    id: a
    required property var visor
    property bool espejo
    signal espejar(bool si)
    readonly property var c: visor.info.capacidades ?? ({})
    readonly property var v: visor.info.valores ?? ({})
    readonly property var f: visor.info.fabrica ?? ({})
    readonly property var l: visor.info.local ?? ({})
    contentHeight: col.height + 32; clip: true; boundsBehavior: Flickable.StopAtBounds
    function poner(k, x) { const o = {}; o[k] = x; visor.ajustar(o) }
    function auto(k) { return (c[k] ?? []).includes("continuous") && c[k].includes("manual") }

    component Titulo: Text { color: "#a5a5a8"; font { pixelSize: 11; weight: Font.DemiBold } topPadding: 14; bottomPadding: 6 }
    component Propio: Mando {
        required property string clave
        readonly property var r: a.c[clave]
        visible: r !== undefined && r.max > r.min
        desde: r?.min ?? 0; hasta: r?.max ?? 1; paso: r?.step ?? 1; valor: a.v[clave] ?? desde; fabrica: a.f[clave]
        onCambiar: x => a.poner(clave, x)
    }
    // Siempre a la vista: si no, no se nota que hay más abajo
    Rectangle {
        parent: a.parent; x: a.x + a.width - 9; z: 5; visible: a.visibleArea.heightRatio < 1 && a.width > 0
        y: a.y + 4 + a.visibleArea.yPosition * (a.height - 8); height: a.visibleArea.heightRatio * (a.height - 8); width: 5; radius: 2.5; color: "#80ffffff"
    }
    Column {
        id: col
        x: 18; y: 8; width: a.width - 36
        Titulo { text: "Encuadre" }
        Mando { texto: "Zoom"; rotulo: visto.toLocaleString(Qt.locale("es_ES"), "f", 1) + "×"; desde: 1; hasta: 4; paso: .05; valor: a.l.zoom ?? 1; fabrica: 1; onCambiar: x => a.poner("zoom", x) }
        Text { width: parent.width; visible: (a.l.zoom ?? 1) > 1; text: "Arrastra la imagen para moverla."; color: "#a5a5a8"; font.pixelSize: 12; bottomPadding: 6 }
        Interruptor { texto: "Verme como en un espejo"; puesto: a.espejo; onCambiar: s => a.espejar(s) }
        Titulo { text: "Imagen" }
        Propio { id: b1; clave: "brightness"; texto: "Brillo" }
        Propio { id: b2; clave: "contrast"; texto: "Contraste" }
        Propio { id: b3; clave: "saturation"; texto: "Color" }
        Propio { id: b4; clave: "sharpness"; texto: "Nitidez" }
        Interruptor { texto: "Blanco y negro"; puesto: a.l.byn ?? false; onCambiar: s => a.poner("byn", s) }
        Titulo { text: "Luz"; visible: e1.visible || e2.visible || e3.visible }
        Interruptor { id: e1; visible: a.auto("exposureMode"); texto: "Exposición automática"; puesto: a.v.exposureMode !== "manual"; onCambiar: s => a.poner("exposureMode", s ? "continuous" : "manual") }
        Propio { id: e2; clave: "exposureTime"; texto: "Exposición"; vivo: a.v.exposureMode === "manual" }
        Propio { id: e3; clave: "exposureCompensation"; texto: "Compensación" }
        Titulo { text: "Temperatura"; visible: w1.visible || w2.visible }
        Interruptor { id: w1; visible: a.auto("whiteBalanceMode"); texto: "Blancos automáticos"; puesto: a.v.whiteBalanceMode !== "manual"; onCambiar: s => a.poner("whiteBalanceMode", s ? "continuous" : "manual") }
        Propio { id: w2; clave: "colorTemperature"; texto: "Fría – cálida"; vivo: a.v.whiteBalanceMode === "manual" }
        Titulo { text: "Enfoque"; visible: f1.visible || f2.visible }
        Interruptor { id: f1; visible: a.auto("focusMode"); texto: "Enfoque automático"; puesto: a.v.focusMode !== "manual"; onCambiar: s => a.poner("focusMode", s ? "continuous" : "manual") }
        Propio { id: f2; clave: "focusDistance"; texto: "Distancia"; vivo: a.v.focusMode === "manual" }
        Item { width: 1; height: 16 }
        Rectangle {
            width: parent.width; height: 36; radius: 18; color: rm.containsMouse ? "#4a4a4c" : "#38383a"
            Text { anchors.centerIn: parent; text: "Restablecer"; color: "#ededed"; font { pixelSize: 13; weight: Font.Medium } }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: a.visor.ajustar({ restablecer: true }) }
            Accessible.role: Accessible.Button; Accessible.name: "Restablecer"; Accessible.onPressAction: a.visor.ajustar({ restablecer: true })
        }
        Text { width: parent.width; topPadding: 12; wrapMode: Text.Wrap; color: "#a5a5a8"; font.pixelSize: 12; text: visor.info.propia ? "El zoom, el blanco y negro y el espejo son solo de esta aplicación." : "Los ajustes también se aplican en las videollamadas, menos el espejo." }
    }
}
