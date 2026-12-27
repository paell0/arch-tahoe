import QtQuick
import QtQuick.Effects
// Pantalla común de bloqueo e inicio de sesión. No sabe nada de contraseñas ni de PAM: quien la usa
// recibe `enviar(clave)` y contesta con `fallo()` o cerrando.
Item {
    id: a
    property url fondo
    property string usuario
    property url foto
    property string aviso
    property bool ocupado: false
    property bool siempre: false      // campo siempre a la vista (inicio de sesión)
    property bool libre: false        // ya autenticado sin contraseña: basta con pulsar
    property bool mayus: false
    property bool huella: false       // hay un lector esperando el dedo
    property int bateria: -1
    property bool cargando: false
    property string teclado
    property var ordenes: []          // [{ id, texto }] junto al borde inferior
    readonly property bool despierta: siempre || m_viva
    property bool m_viva: false
    readonly property alias lienzo: capa            // para el vidrio de lo que se ponga encima
    readonly property real arribaUsuario: quien.y
    signal enviar(string clave)
    signal orden(string id)
    signal despertada()
    signal dormida()

    function despertar() { if (!m_viva) { m_viva = true; despertada() } reposo.restart() }
    function dormir() { if (!m_viva) return; m_viva = false; campo.clear(); dormida() }
    function borrar() { campo.clear() }
    function fallo(texto) { ocupado = false; campo.clear(); aviso = texto; temblor.restart(); quitar.restart(); campo.forceActiveFocus() }
    function avisar(texto) { aviso = texto; quitar.restart() }
    function pedirFoco() { campo.forceActiveFocus() }

    Timer { id: reposo; interval: 10000; onTriggered: if (!campo.text && !a.ocupado) a.dormir() }
    Timer { id: quitar; interval: 4000; onTriggered: a.aviso = "" }

    // Fondo
    Rectangle { id: capa; anchors.fill: parent; color: "#000000"
        Image { anchors.fill: parent; source: a.fondo; fillMode: Image.PreserveAspectCrop; asynchronous: false; sourceSize: Qt.size(a.width, a.height) }
        // Un velo arriba para que el texto blanco se lea sobre cielos claros
        Rectangle { width: parent.width; height: parent.height * .45; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .5) } GradientStop { position: .5; color: Qt.rgba(0, 0, 0, .3) } GradientStop { position: 1; color: "transparent" } } } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: a.despierta ? Qt.ArrowCursor : Qt.BlankCursor
        property point antes: Qt.point(-1, -1)
        onPressed: { a.despertar(); campo.forceActiveFocus(); if (a.libre) a.enviar("") }
        onPositionChanged: e => { if (antes.x >= 0 && Math.abs(e.x - antes.x) + Math.abs(e.y - antes.y) > 3) a.despertar(); antes = Qt.point(e.x, e.y) } }

    // Reloj de cristal
    QtObject { id: ahora; property date d: new Date() }
    Timer { interval: 60050 - (ahora.d.getSeconds() * 1000 + ahora.d.getMilliseconds()); running: true; repeat: true; onTriggered: ahora.d = new Date() }
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    Column {
        id: reloj
        anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(a.height * .085); spacing: -8
        Text { id: fecha; anchors.horizontalCenter: parent.horizontalCenter; color: "white"; opacity: .92
            text: { const t = Qt.locale("es_ES").toString(ahora.d, "dddd, d 'de' MMMM"); return t[0].toUpperCase() + t.slice(1) }
            font { family: "Inter Display"; pixelSize: Math.round(a.height * .023); weight: Font.DemiBold } }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter; width: hora.width + 40; height: hora.height
            Item { id: molde; anchors.fill: parent; visible: false; layer.enabled: true; layer.smooth: true
                Text { id: hora; anchors.centerIn: parent; color: "white"; text: Qt.formatTime(ahora.d, "H:mm")
                    font { family: "Inter Display"; pixelSize: Math.round(a.height * .15); weight: Font.DemiBold; letterSpacing: -Math.round(a.height * .004) } } }
            // Sombra
            MultiEffect { source: molde; anchors { fill: parent; topMargin: 6; bottomMargin: -6 } autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 24; colorization: 1; colorizationColor: "#173a60"; brightness: -.4; opacity: .4; visible: !a.software }
            Vidrio { anchors.fill: parent; fondo: capa; mascara: molde; claro: .22; moverse: [reloj.x, reloj.y, hora.width]; visible: !a.software }
            // Tinte: más blanco arriba, como el canto de una pieza de vidrio
            Item { id: tinte; anchors.fill: parent; visible: false; layer.enabled: true
                Rectangle { anchors.fill: parent; gradient: Gradient {
                    GradientStop { position: .2; color: Qt.rgba(1, 1, 1, .78) }
                    GradientStop { position: .55; color: Qt.rgba(1, 1, 1, .46) }
                    GradientStop { position: .85; color: Qt.rgba(1, 1, 1, .66) } } } }
            MultiEffect { source: tinte; anchors.fill: parent; autoPaddingEnabled: false; maskEnabled: true; maskSource: molde; maskThresholdMin: .5; maskSpreadAtMin: 1; visible: !a.software }
            Text { visible: a.software; anchors.centerIn: parent; text: hora.text; font: hora.font; color: "white" }
        }
    }

    // Estado
    Row {
        anchors { top: parent.top; right: parent.right; topMargin: 14; rightMargin: 20 } spacing: 16
        component Etiqueta: Text { color: "white"; opacity: .92; font { family: "Inter"; pixelSize: 14; weight: Font.Medium } }
        Etiqueta { visible: a.teclado !== ""; text: a.teclado; anchors.verticalCenter: parent.verticalCenter }
        Row { visible: a.bateria >= 0; spacing: 7; anchors.verticalCenter: parent.verticalCenter
            Etiqueta { text: a.bateria + " %"; anchors.verticalCenter: parent.verticalCenter }
            Item { width: 29; height: 13; anchors.verticalCenter: parent.verticalCenter
                Rectangle { width: 26; height: 13; radius: 4; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, .6) }
                    Rectangle { x: 2; y: 2; height: 9; radius: 2.4; width: Math.max(3, 22 * a.bateria / 100); color: a.cargando ? "#34c759" : a.bateria <= 20 ? "#ff3b30" : "white" } }
                Rectangle { x: 27; y: 4; width: 2; height: 5; radius: 1; color: Qt.rgba(1, 1, 1, .6) }
                Canvas { // rayo, como en la barra del escritorio
                    visible: a.cargando; x: 8; y: -1; width: 10; height: 15
                    onPaint: { const c = getContext("2d"); c.reset(); c.beginPath(); c.moveTo(6.3, .8); c.lineTo(1, 8.4); c.lineTo(4.6, 8.4); c.lineTo(3.7, 14.2); c.lineTo(9, 6.6); c.lineTo(5.4, 6.6); c.closePath()
                        c.lineJoin = "round"; c.lineWidth = 1.6; c.strokeStyle = "#1d1d1f"; c.stroke(); c.fillStyle = "white"; c.fill() } } } }
    }

    // Usuario
    Column {
        id: quien
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 9
        y: a.height - height - (a.siempre ? 105 : 45)
        Item {
            width: 62; height: 62; anchors.horizontalCenter: parent.horizontalCenter
            Rectangle { id: disco; anchors.fill: parent; radius: 31; layer.enabled: true
                gradient: Gradient { GradientStop { position: 0; color: "#b4b4b6" } GradientStop { position: 1; color: "#77777a" } }
                Text { anchors.centerIn: parent; text: a.usuario.slice(0, 1).toUpperCase(); color: "white"; font { family: "Inter Display"; pixelSize: 29; weight: Font.DemiBold } } }
            Image { id: cara; anchors.fill: parent; source: a.foto; visible: false; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(124, 124) }
            MultiEffect { anchors.fill: parent; source: cara; visible: cara.status === Image.Ready; maskEnabled: true; maskSource: disco; maskThresholdMin: .5; maskSpreadAtMin: 1 }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: a.usuario; textFormat: Text.PlainText; color: "white"; font { family: "Inter"; pixelSize: 16; weight: Font.DemiBold } }
        Item {
            id: hueco
            anchors.horizontalCenter: parent.horizontalCenter; width: 226; height: 34
            opacity: a.despierta ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Item { id: forma; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: height / 2; color: "white" } }
            Vidrio { anchors.fill: parent; fondo: capa; mascara: forma; claro: .05; moverse: [quien.x, quien.y, hueco.x, hueco.y]; visible: !a.software }
            Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, .2); border { width: 1; color: Qt.rgba(1, 1, 1, .42) } }
            TextInput {
                id: campo
                anchors { fill: parent; leftMargin: 15; rightMargin: 38 } verticalAlignment: TextInput.AlignVCenter; clip: true; focus: true
                enabled: !a.libre; readOnly: a.ocupado
                echoMode: TextInput.Password; passwordCharacter: "●"; passwordMaskDelay: 0; maximumLength: 512
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                color: "white"; selectionColor: Qt.rgba(1, 1, 1, .35); font { family: "Inter"; pixelSize: text ? 11 : 14; letterSpacing: text ? 2 : 0 }
                cursorVisible: activeFocus && a.despierta
                onTextEdited: a.despertar()
                onAccepted: { if (!a.despierta) { a.despertar(); return } if (a.ocupado || !text) { a.despertar(); return } a.aviso = ""; a.enviar(text) }
                Keys.onEscapePressed: { clear(); if (!a.siempre) a.dormir() }
                Keys.onPressed: e => { a.despertar(); e.accepted = false }
            }
            Text { anchors { left: parent.left; leftMargin: 15; verticalCenter: parent.verticalCenter } visible: !campo.text; color: Qt.rgba(1, 1, 1, .78); font { family: "Inter"; pixelSize: 14 }
                text: a.libre ? "Pulsa para entrar" : "Introduce la contraseña" }
            Text { anchors { right: parent.right; rightMargin: campo.text ? 38 : 14; verticalCenter: parent.verticalCenter } visible: a.mayus; text: "⇪"; color: "white"; font.pixelSize: 16 }
            Rectangle { anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } width: 24; height: 24; radius: 12; visible: campo.text && !a.ocupado; color: Qt.rgba(1, 1, 1, ir.containsMouse ? .5 : .32)
                Text { anchors.centerIn: parent; text: "→"; color: "white"; font { pixelSize: 15; weight: Font.Bold } }
                MouseArea { id: ir; anchors.fill: parent; hoverEnabled: true; onClicked: campo.accepted() } }
            Item { anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } width: 16; height: 16; visible: a.ocupado
                Repeater { model: 8; Rectangle { required property int index; x: 7; y: 0; width: 2; height: 5; radius: 1; color: "white"; opacity: .25 + index * .1; transform: Rotation { origin.x: 1; origin.y: 8; angle: index * 45 } } }
                RotationAnimator on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: a.ocupado } }
            SequentialAnimation { id: temblor
                PropertyAction { target: giro; property: "x"; value: 0 }
                NumberAnimation { target: giro; property: "x"; to: -11; duration: 45 }
                NumberAnimation { target: giro; property: "x"; to: 10; duration: 80 }
                NumberAnimation { target: giro; property: "x"; to: -8; duration: 75 }
                NumberAnimation { target: giro; property: "x"; to: 5; duration: 70 }
                NumberAnimation { target: giro; property: "x"; to: 0; duration: 60 } }
            transform: Translate { id: giro }
        }
        // Con ancho fijo la columna le guarda el sitio aunque esté vacío, y nada salta al aparecer
        Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.max(226, implicitWidth); height: 18; horizontalAlignment: Text.AlignHCenter; color: "white"; textFormat: Text.PlainText; font { family: "Inter"; pixelSize: 13; weight: Font.Medium }
            text: a.aviso || (!a.despierta ? "" : a.mayus ? "Bloq Mayús está activado" : a.huella && !a.libre && !a.ocupado ? "Usa el lector de huellas" : "") }
    }

    // Reposo, reiniciar, apagar
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 30 } spacing: 34
        Repeater {
            model: a.ordenes
            Column {
                id: o
                required property var modelData
                spacing: 6
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 38; radius: 19; color: Qt.rgba(1, 1, 1, r.containsMouse ? .38 : .2); border { width: 1; color: Qt.rgba(1, 1, 1, .35) }
                    Canvas { anchors.centerIn: parent; width: 20; height: 20
                        onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = c.fillStyle = "white"; c.lineWidth = 1.8; c.lineCap = "round"; c.translate(10, 10); c.beginPath()
                            if (o.modelData.id === "reposo") { c.arc(0, 0, 7, .5, 4.2); c.bezierCurveTo(-2, 1, 1, 5, 6.1, 3.4); c.stroke() }
                            else if (o.modelData.id === "reiniciar") { c.arc(0, 0, 7, -.4, 4.9); c.stroke(); c.beginPath(); c.moveTo(7.6, -7); c.lineTo(7.2, -1.6); c.lineTo(2.6, -4.2); c.closePath(); c.fill() }
                            else { c.arc(0, .6, 7, -1, 4.14); c.moveTo(0, -8); c.lineTo(0, -1.2); c.stroke() } } }
                    MouseArea { id: r; anchors.fill: parent; hoverEnabled: true; onClicked: a.orden(o.modelData.id) } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: o.modelData.texto; color: "white"; opacity: .92; font { family: "Inter"; pixelSize: 12; weight: Font.Medium } }
            }
        }
    }
    Component.onCompleted: campo.forceActiveFocus()
}
