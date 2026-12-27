import QtQuick
import Tahoe
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.bluezqt as BluezQt
import org.kde.notificationmanager as NM
import org.kde.plasma.networkmanagement as Red
import org.kde.plasma.private.volume as Vol
import org.kde.plasma.private.battery as Bat
import org.kde.plasma.private.batterymonitor as Ene
import org.kde.plasma.private.brightnesscontrolplugin as Bri
import org.kde.plasma.private.mpris as Mpris

// Centro de control: módulos de cristal sueltos sobre una rejilla de 4 columnas.
Capa {
    id: v
    title: "Centro de control"
    LayerShell.Window.scope: "control"
    lamina: rejilla
    readonly property int c: 74    // lado de una celda
    readonly property int g: 12    // separación
    readonly property color azul: "#0a84ff"
    property string panel: ""      // lista que se ve en lugar de los módulos: wifi, bt o sonido
    property string vpn: ""        // nombre de la primera VPN configurada
    property bool vpnActiva: false
    property string warp: ""       // on, off o sin

    function alternar() { visible ? cerrar() : abrir() }
    function abrir() { panel = ""; visible = true; requestActivate(); teclas.forceActiveFocus(); consultar() }
    function consultar() {
        shell.leer("vpn", ["nmcli", "-t", "-f", "TYPE,STATE,NAME", "connection", "show"])
        shell.leer("warp", ["warp-cli", "--accept-tos", "status"])
        shell.leer("noche", ["kreadconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active"])
    }
    property bool noche: false
    Timer { interval: 3000; repeat: true; running: v.visible; onTriggered: v.consultar() }
    Connections {
        target: shell
        function onLeido(clave, t) {
            if (clave === "vpn") {
                const l = t.split("\n").filter(x => x.startsWith("vpn:") || x.startsWith("wireguard:")).map(x => x.split(":"))
                v.vpn = l.length ? l[0].slice(2).join(":") : ""; v.vpnActiva = l.some(x => x[1] === "activated")
            } else if (clave === "warp") v.warp = /Registration Missing/.test(t) ? "sin" : /Connected/.test(t) && !/Disconnected/.test(t) ? "on" : "off"
            else if (clave === "noche") v.noche = t.trim() === "true"
        }
    }

    // cada módulo desenfoca su propia zona
    function cristal() {
        if (!visible) return
        let l = []
        for (const m of (panel ? [panelRedes, panelBt, panelSonido] : cuad.children)) if (m.esModulo && m.visible) {
            const p = m.mapToItem(null, 0, 0); l.push({ x: p.x, y: p.y, w: m.width, h: m.height, r: m.radio })
        }
        shell.cristales(v, l)
    }
    onPanelChanged: { Qt.callLater(cristal); teclas.forceActiveFocus(); if (panel !== "bt") pararBusqueda() }
    onVisibleChanged: if (!visible) pararBusqueda()

    // Bluetooth
    readonly property var btConocidos: !visible ? [] : BluezQt.Manager.devices.filter(d => d.paired).sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    readonly property var btCerca: panel !== "bt" || !buscando ? [] : BluezQt.Manager.devices.filter(d => !d.paired && d.remoteName !== "" && d.name !== "").sort((a, b) => a.name.localeCompare(b.name))
    property bool buscando: false      // solo a petición: mientras se busca, el sonido Bluetooth puede dar tirones
    property var btEstado: ({})        // dirección → lo que se le está pidiendo
    function anotar(d, t) { const e = Object.assign({}, btEstado); if (t) e[d.address] = t; else delete e[d.address]; btEstado = e }
    function buscarBt() { if (bt?.powered) { buscando = true; bt.startDiscovery(); finBusqueda.restart() } }
    function pararBusqueda() { if (buscando) { buscando = false; finBusqueda.stop(); bt?.stopDiscovery() } }
    Timer { id: finBusqueda; interval: 40000; onTriggered: v.pararBusqueda() }
    function tocarBt(d) {
        if (btEstado[d.address] === "Conectando…" || btEstado[d.address] === "Enlazando…") return
        if (d.connected) { d.disconnectFromDevice(); return }
        const unir = () => { anotar(d, "Conectando…"); const c = d.connectToDevice(); c.finished.connect(() => anotar(d, c.error ? "No se ha podido conectar" : "")) }
        if (d.paired) { unir(); return }
        pararBusqueda()
        anotar(d, "Enlazando…")
        const p = d.pair()
        p.finished.connect(() => { if (p.error) { anotar(d, "No se ha podido enlazar"); return } d.trusted = true; unir() })
        if (!/audio|head/.test(d.icon)) cerrar() // teclados y móviles piden un código en una ventana, que quedaría debajo
    }
    // fuera las tomas sin nada enchufado y las internas de otros programas
    function valeAudio(o) { return !!o && !/^(auto_null|spotifast\.)|\.monitor$/.test(o.name) && !(o.ports.length === 1 && o.ports[0].availability === Vol.Port.Unavailable) }
    function nombreCorto(o) {
        const n = o?.name ?? ""
        return /Speaker/.test(n) ? "Portátil" : /HDMI/.test(n) ? "Monitor" : /Headphones/.test(n) ? "Cable" : nombreAudio(o).replace(/^Altavoces del? /, "")
    }
    function iconoAudio(o) {
        const n = o?.name ?? ""
        return /source|input|micro/.test(n) ? "audio-input-microphone-symbolic" : /^bluez|Headphones/.test(n) ? "audio-headphones-symbolic" : /HDMI/.test(n) || !/^alsa/.test(n) ? "video-display-symbolic" : "computer-laptop-symbolic"
    }
    property var internos: ({})        // salidas que son de otro programa por dentro: lo que va a ellas no es una aplicación más
    function nombreAudio(o) {
        const n = o?.name ?? "", d = o?.description ?? ""
        return /Speaker/.test(n) ? "Altavoces del portátil" : /HDMI/.test(n) ? "Monitor (HDMI)" : /Headphones/.test(n) ? "Auriculares con cable" : /Mic1/.test(n) ? "Micrófono del portátil" : /Mic2/.test(n) ? "Micrófono con cable" : /^bluez/.test(n) ? d.replace(" - Find My", "") : d
    }

    Red.EnabledConnections { id: redOn }
    Red.Handler { id: red }
    Red.NetworkStatus { id: redEstado }
    Red.NetworkModel { id: redModelo }
    Red.AppletProxyModel { id: redLista; sourceModel: redModelo }
    NM.Settings { id: avisos }
    Bat.BatteryControlModel { id: bat }
    Ene.PowerProfilesControl { id: perfil; isSilent: true }
    Bri.ScreenBrightnessControl { id: brillo; isSilent: true }
    Mpris.Mpris2Model { id: musica }
    readonly property var jug: musica.currentPlayer
    readonly property var altavoz: Vol.PreferredDevice.sink
    readonly property var bt: BluezQt.Manager.adapters.length ? BluezQt.Manager.adapters[0] : null
    readonly property bool concentrado: !isNaN(avisos.notificationsInhibitedUntil.getTime()) && avisos.notificationsInhibitedUntil > new Date()

    function ponerVolumen(x) { if (altavoz) { altavoz.muted = false; altavoz.volume = Math.round(x * 65536) } }
    property Item barraBrillo: null
    function ponerBrillo(x) { if (barraBrillo) barraBrillo.mover(x) }
    Item { id: teclas; Keys.onEscapePressed: v.panel ? v.panel = "" : v.cerrar() }

    component Modulo: Item {
        id: m
        readonly property bool esModulo: true
        property int col; property int fila; property int an: 1; property int al: 1
        property alias radio: vid.radio
        x: col * (v.c + v.g); y: fila * (v.c + v.g)
        width: an * v.c + (an - 1) * v.g; height: al * v.c + (al - 1) * v.g
        Cristal { id: vid; anchors.fill: parent; radio: 37; tinte: Qt.rgba(.97, .97, .99, .5) }
    }
    component Disco: Rectangle { // icono redondo que se llena al activarse
        id: d
        property string icono; property bool activo: false; property color tono: v.azul
        signal tocado()
        width: 42; height: 42; radius: 21
        color: activo ? tono : Tema.velo(.11)
        scale: ma.pressed ? .9 : 1
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 90 } }
        Kirigami.Icon { anchors.centerIn: parent; width: 22; height: 22; source: d.icono; isMask: true; color: d.activo ? "white" : Tema.tinta }
        MouseArea { id: ma; anchors.fill: parent; onClicked: d.tocado() }
    }
    component Boton: Modulo { // módulo de una celda
        id: b
        property string icono; property string texto; property bool activo: false; property color tono: v.azul
        signal tocado()
        Rectangle { anchors.fill: parent; radius: b.radio; color: b.tono; opacity: b.activo ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } }
        Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 16; width: 24; height: 24; source: b.icono; isMask: true; color: b.activo ? "white" : Tema.tinta }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 45; text: b.texto; font { pixelSize: 11; weight: Font.Medium } color: b.activo ? "white" : Tema.tinta }
        scale: mb.pressed ? .95 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        MouseArea { id: mb; anchors.fill: parent; onClicked: b.tocado() }
    }
    component Flecha: Item {
        width: 7; height: 12
        Rectangle { x: -1; y: 2.6; width: 8; height: 1.8; radius: 1; color: Tema.tenue; rotation: 45; antialiasing: true }
        Rectangle { x: -1; y: 7.5; width: 8; height: 1.8; radius: 1; color: Tema.tenue; rotation: -45; antialiasing: true }
    }
    component Panel: Modulo { // lista con título, vuelta atrás e interruptor
        id: pn
        property string cual; property string titulo; property bool interruptor: true; property bool activo: true
        signal cambiar()
        visible: v.panel === cual
        x: rejilla.x; y: rejilla.y; width: rejilla.width; radio: 26
        onHeightChanged: Qt.callLater(v.cristal)
        Rectangle { x: 10; y: 11; width: tit.width + 38; height: 30; radius: 15; color: Tema.velo(mv.containsMouse ? .1 : 0)
            Flecha { x: 10; anchors.verticalCenter: parent.verticalCenter; rotation: 180 }
            Text { id: tit; x: 26; anchors.verticalCenter: parent.verticalCenter; text: pn.titulo; font { pixelSize: 15; weight: Font.Bold } color: Tema.tinta }
            MouseArea { id: mv; anchors.fill: parent; hoverEnabled: true; onClicked: v.panel = "" } }
        Rectangle { visible: pn.interruptor; x: parent.width - 60; y: 14; width: 42; height: 24; radius: 12; color: pn.activo ? "#34c759" : Tema.velo(.18)
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle { x: pn.activo ? 20 : 2; y: 2; width: 20; height: 20; radius: 10; color: "white"; Behavior on x { NumberAnimation { duration: 160 } } }
            MouseArea { anchors { fill: parent; margins: -6 } onClicked: pn.cambiar() } }
    }
    component Destino: Item { // salida de sonido, redonda
        id: ds
        property var o; property int ancho: 76
        readonly property bool vale: v.valeAudio(o)
        width: ancho; height: 68
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 42; height: 42; radius: 21; color: ds.o?.default ? v.azul : Tema.velo(md.containsMouse ? .2 : .11)
            scale: md.pressed ? .9 : 1
            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 90 } }
            Kirigami.Icon { anchors.centerIn: parent; width: 21; height: 21; source: v.iconoAudio(ds.o); isMask: true; color: ds.o?.default ? "white" : Tema.tinta } }
        Text { y: 48; width: parent.width - 4; anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.nombreCorto(ds.o); font { pixelSize: 11; weight: ds.o?.default ? Font.DemiBold : Font.Normal } color: ds.o?.default ? Tema.tinta : Tema.tenue }
        MouseArea { id: md; anchors.fill: parent; hoverEnabled: true; onClicked: if (ds.o) ds.o.default = true }
    }
    component Canal: Item { // volumen de una aplicación; el icono la silencia
        id: cn
        property var o; property bool vale: true; property string nombre; property string nota; property string icono; property bool plano: false
        readonly property bool mudo: o?.muted ?? false
        readonly property real nivel: mudo || !o ? 0 : o.volume / 65536
        function mover(x) { if (o) { o.muted = false; o.volume = Math.round(Math.max(0, Math.min(1, x)) * 65536) } }
        visible: vale; width: parent?.width ?? 0; height: vale ? 58 : 0
        Rectangle { x: 6; y: 10; width: 36; height: 36; radius: 18; color: cn.mudo ? "#ff453a" : Tema.velo(mm.containsMouse ? .2 : cn.plano ? .1 : 0)
            Kirigami.Icon { anchors.centerIn: parent; width: cn.mudo || cn.plano ? 19 : 28; height: width; isMask: cn.mudo || cn.plano; color: cn.mudo ? "white" : Tema.tinta
                source: cn.mudo ? (cn.plano ? "microphone-sensitivity-muted-symbolic" : "audio-volume-muted-symbolic") : cn.icono }
            MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: if (cn.o) cn.o.muted = !cn.o.muted } }
        Text { id: nm; x: 52; y: 8; width: Math.min(implicitWidth, parent.width - 104); elide: Text.ElideRight; textFormat: Text.PlainText; text: cn.nombre; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
        Text { x: nm.x + nm.width + 7; y: 10; width: Math.max(0, parent.width - 52 - x); elide: Text.ElideRight; textFormat: Text.PlainText; text: cn.nota; font.pixelSize: 11; color: Tema.tenue }
        Text { anchors { right: parent.right; rightMargin: 10 } y: 9; text: cn.mudo ? "Mudo" : Math.round(cn.nivel * 100) + " %"; font { pixelSize: 11; features: { "tnum": 1 } } color: cn.mudo ? "#ff453a" : Tema.tenue }
        Item { id: vi; x: 52; y: 27; width: parent.width - 62; height: 24
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: Tema.velo(.14) }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: bo.x + 10; height: 5; radius: 2.5; color: v.azul; visible: cn.nivel > 0 }
            Rectangle { id: bo; x: (parent.width - width) * Math.min(1, cn.nivel); anchors.verticalCenter: parent.verticalCenter; width: 24; height: 16; radius: 8; color: "white"; border { width: 1; color: Tema.velo(.1) } }
            MouseArea { anchors.fill: parent; preventStealing: true
                function ir(m) { cn.mover((m.x - 12) / (vi.width - 24)) }
                onPressed: m => ir(m); onPositionChanged: m => ir(m)
                onWheel: w => cn.mover(cn.nivel + (w.angleDelta.y > 0 ? .05 : -.05)) } }
    }
    component Apartado: Text { leftPadding: 10; topPadding: 8; bottomPadding: 4; font { pixelSize: 12; weight: Font.DemiBold } color: Tema.tenue }
    component Aparato: Item { // fila de un dispositivo
        id: ap
        property string icono; property string nombre; property string nota; property bool activo: false; property bool poca: false
        signal tocado()
        width: parent?.width ?? 0; height: 44
        Rectangle { anchors.fill: parent; radius: 12; color: Tema.velo(ma2.containsMouse ? .07 : 0) }
        Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: 15; color: ap.activo ? v.azul : Tema.velo(.1)
            Kirigami.Icon { anchors.centerIn: parent; width: 17; height: 17; source: ap.icono; isMask: true; color: ap.activo ? "white" : Tema.tinta } }
        Column { x: 46; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: ap.nombre; font { pixelSize: 13; weight: ap.activo ? Font.DemiBold : Font.Normal } color: Tema.tinta }
            Text { width: parent.width; visible: text !== ""; elide: Text.ElideRight; text: ap.nota; font.pixelSize: 11; color: ap.poca ? "#ff453a" : Tema.tenue } }
        MouseArea { id: ma2; anchors.fill: parent; hoverEnabled: true; onClicked: ap.tocado() }
    }
    component Pie: Rectangle {
        id: pie
        property string texto
        signal tocado()
        x: 8; width: parent.width - 16; height: 34; radius: 12; anchors { bottom: parent.bottom; bottomMargin: 8 } color: Tema.velo(mpi.containsMouse ? .07 : 0)
        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: pie.texto; font.pixelSize: 13; color: Tema.tinta }
        MouseArea { id: mpi; anchors.fill: parent; hoverEnabled: true; onClicked: pie.tocado() }
    }
    component Pildora: Modulo { // icono y dos líneas
        id: p
        an: 2
        property string icono; property string titulo; property string detalle; property bool activo; property color tono: v.azul
        property bool mas: false // lleva a una lista
        signal tocado(); signal abrirDetalle()
        Rectangle { visible: p.mas; anchors.fill: parent; radius: p.radio; color: Tema.velo(mp.containsMouse ? .07 : 0) }
        MouseArea { id: mp; anchors.fill: parent; hoverEnabled: true; onClicked: p.abrirDetalle() }
        Flecha { visible: p.mas; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
        Disco { x: 12; anchors.verticalCenter: parent.verticalCenter; icono: p.icono; activo: p.activo; tono: p.tono; onTocado: p.tocado() }
        Column {
            x: 60; width: parent.width - (p.mas ? 86 : 66); anchors.verticalCenter: parent.verticalCenter
            Text { width: parent.width; text: p.titulo; elide: Text.ElideRight; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Text { width: parent.width; text: p.detalle; visible: text !== ""; elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: 11; color: Tema.tenue }
        }
    }
    component Barra: Modulo { // deslizador
        id: s
        an: 4
        property string titulo; property string icono; property string iconoMax; property real valor: 0
        signal mover(real x)
        Text { x: 20; y: 12; text: s.titulo; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
        Kirigami.Icon { x: 18; y: 38; width: 18; height: 18; source: s.icono; isMask: true; color: Tema.tinta }
        Kirigami.Icon { x: parent.width - 36; y: 38; width: 18; height: 18; source: s.iconoMax; isMask: true; color: Tema.tinta }
        Item {
            id: via; x: 46; y: 36; width: parent.width - 92; height: 22
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Tema.velo(.14) }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: bola.x + 12; height: 6; radius: 3; color: v.azul }
            Rectangle { id: bola; x: (parent.width - width) * Math.max(0, Math.min(1, s.valor)); anchors.verticalCenter: parent.verticalCenter; width: 28; height: 18; radius: 9; color: "white"; border { width: 1; color: Tema.velo(.1) } }
            MouseArea {
                anchors { fill: parent; margins: -6 }
                function ir(m) { s.mover(Math.max(0, Math.min(1, (m.x - 6 - 14) / (via.width - 28)))) }
                onPressed: m => ir(m); onPositionChanged: m => ir(m)
                onWheel: w => s.mover(Math.max(0, Math.min(1, s.valor + (w.angleDelta.y > 0 ? .05 : -.05))))
            }
        }
    }

    Item {
        id: rejilla
        readonly property real radio: 33
        x: v.width - width - 12; y: 38
        width: 4 * v.c + 3 * v.g; height: v.panel === "wifi" ? panelRedes.height : v.panel === "bt" ? panelBt.height : v.panel === "sonido" ? panelSonido.height : cuad.height
    }
    Item {
        id: cuad
        visible: v.panel === ""
        x: rejilla.x; y: rejilla.y; width: rejilla.width; height: airpods.conectado ? 7 * (v.c + v.g) + modAir.height : 7 * v.c + 6 * v.g
        onHeightChanged: Qt.callLater(v.cristal)

        Pildora {
            col: 0; fila: 0; icono: activo ? "network-wireless-signal-excellent-symbolic" : "network-wireless-disconnected-symbolic"; titulo: "Wi-Fi"; mas: true
            activo: redOn.wirelessEnabled
            detalle: !activo ? "Desactivado" : redEstado.activeConnections.replace(/<[^>]*>/g, "").split("\n")[0].replace(/^.*?:\s*/, "").replace(/^Conectado a /, "") || "Sin conexión"
            onTocado: red.enableWireless(!activo)
            onAbrirDetalle: { v.panel = "wifi"; red.requestScan(); escaneo.restart() }
        }
        Modulo { // música
            id: mus
            col: 2; fila: 0; an: 2; al: 2; radio: 30
            Rectangle {
                x: 14; y: 14; width: 44; height: 44; radius: 10; color: Tema.velo(.1); clip: true
                Kirigami.Icon { anchors.centerIn: parent; width: caratula.status === Image.Ready ? 0 : 24; height: width; source: "view-media-track"; isMask: true; color: Tema.tenue }
                Image { id: caratula; anchors.fill: parent; source: v.jug?.artUrl ?? ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(88, 88) }
            }
            Text { x: 14; y: 70; width: parent.width - 28; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.jug?.track || "Nada en marcha"; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Text { x: 14; y: 88; width: parent.width - 28; elide: Text.ElideRight; textFormat: Text.PlainText; text: v.jug?.artist || v.jug?.identity || ""; font.pixelSize: 11; color: Tema.tenue }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: 116; spacing: 14
                opacity: v.jug ? 1 : .35; enabled: !!v.jug
                Repeater {
                    model: [["media-skip-backward-symbolic", "Previous"], ["", "PlayPause"], ["media-skip-forward-symbolic", "Next"]]
                    Kirigami.Icon {
                        required property var modelData
                        width: 24; height: 24; isMask: true; color: Tema.tinta
                        source: modelData[0] || (v.jug?.playbackStatus === Mpris.PlaybackStatus.Playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic")
                        MouseArea { anchors { fill: parent; margins: -4 } onClicked: v.jug[modelData[1]]() }
                    }
                }
            }
        }
        Pildora {
            col: 0; fila: 1; icono: "network-bluetooth-symbolic"; titulo: "Bluetooth"; mas: true
            activo: v.bt?.powered ?? false
            readonly property var unidos: v.btConocidos.filter(d => d.connected)
            detalle: !activo ? "Desactivado" : unidos.length > 1 ? unidos.length + " conectados" : unidos.length ? unidos[0].name.replace(" - Find My", "") : "Activado"
            onTocado: if (v.bt) v.bt.powered = !v.bt.powered
            onAbrirDetalle: v.panel = "bt"
        }
        Boton { col: 2; fila: 2; icono: "network-vpn-symbolic"; texto: "VPN"; activo: v.vpnActiva
            opacity: v.vpn === "" ? .5 : 1
            onTocado: if (v.vpn !== "") { shell.orden(["nmcli", "connection", activo ? "down" : "up", v.vpn]); pronto.restart() } }
        Timer { id: pronto; interval: 1200; onTriggered: v.consultar() }
        Pildora {
            col: 0; fila: 2; icono: "weather-clear-night-symbolic"; titulo: "Concentración"; tono: "#5e5ce6"
            activo: v.concentrado; detalle: activo ? "Sin avisos" : ""
            function cambiar() {
                if (activo) avisos.notificationsInhibitedUntil = new Date(NaN)
                else { const d = new Date(); d.setFullYear(d.getFullYear() + 1); avisos.notificationsInhibitedUntil = d }
                avisos.save()
            }
            onTocado: cambiar(); onAbrirDetalle: cambiar()
        }
        Boton { col: 3; fila: 2; icono: "weather-clouds-symbolic"; texto: "WARP"; tono: "#f6821f"; activo: v.warp === "on"
            // sin registrar no se puede conectar: abre su app para iniciar sesión
            onTocado: { v.warp === "sin" || v.warp === "" ? (shell.lanzarPorNombre("Cloudflare"), v.cerrar()) : shell.orden(["warp-cli", activo ? "disconnect" : "connect"]); pronto.restart() } }
        Boton { col: 0; fila: 6; icono: "redshift-status-on-symbolic"; texto: "Noche"; tono: "#ff9f0a"; activo: v.noche
            onTocado: { const si = !activo; v.noche = si
                shell.orden(["kwriteconfig6", "--notify", "--file", "kwinrc", "--group", "NightColor", "--key", "Mode", "Constant"])
                shell.orden(["kwriteconfig6", "--notify", "--file", "kwinrc", "--group", "NightColor", "--key", "Active", "--type", "bool", si ? "true" : "false"]) } }
        Repeater { // pantalla integrada
            model: brillo.displays
            Barra {
                required property int index
                required property string displayName
                required property int brightness
                required property int maxBrightness
                visible: index === 0
                col: 0; fila: 3; titulo: "Pantalla"; icono: "low-brightness"; iconoMax: "high-brightness"
                valor: maxBrightness ? brightness / maxBrightness : 0
                // nunca a cero: la pantalla se quedaría negra
                onMover: x => brillo.setBrightness(displayName, Math.round(Math.max(.01, x) * maxBrightness))
                Component.onCompleted: { if (index === 0) v.barraBrillo = this; Qt.callLater(v.cristal) }
            }
        }
        Barra {
            col: 0; fila: 4; al: 2; radio: 32; titulo: "Sonido"; icono: v.altavoz?.muted ? "audio-volume-muted-symbolic" : "audio-volume-low-symbolic"; iconoMax: "audio-volume-high-symbolic"
            valor: v.altavoz && !v.altavoz.muted ? v.altavoz.volume / 65536 : 0
            onMover: x => { if (v.altavoz) { v.altavoz.muted = false; v.altavoz.volume = Math.round(x * 65536) } }
            Row { // por dónde suena: un toque y cambia
                id: filaSal
                readonly property int cuantas: { let n = 0; for (const c of children) if (c.esSalida && c.vale) n++; return n }
                readonly property int ancho: Math.min(82, (rejilla.width - 98) / Math.max(1, cuantas))
                x: 8; y: 78
                Repeater { model: salidas
                    Destino { required property var model
                        readonly property bool esSalida: true
                        o: model.PulseObject; ancho: filaSal.ancho; visible: vale } }
            }
            Rectangle { x: parent.width - 86; y: 84; width: 1; height: 54; color: Tema.velo(.12) }
            Item { x: parent.width - 82; y: 78; width: 74; height: 68
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 42; height: 42; radius: 21; color: Tema.velo(mez.containsMouse ? .2 : .11)
                    Row { anchors.centerIn: parent; spacing: 4
                        Repeater { model: [10, 3, 7]
                            Item { required property int modelData; width: 4; height: 18
                                Rectangle { x: 1.2; width: 1.6; height: 18; radius: 1; color: Tema.tinta; opacity: .5 }
                                Rectangle { x: -.5; y: parent.modelData; width: 5; height: 5; radius: 2.5; color: Tema.tinta } } } } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 48; text: "Mezclador"; font.pixelSize: 11; color: Tema.tenue }
                MouseArea { id: mez; anchors.fill: parent; hoverEnabled: true; onClicked: v.panel = "sonido" } }
        }
        Boton { col: 3; fila: 6; icono: bat.pluggedIn ? "battery-full-charging-symbolic" : "battery-full-symbolic"; texto: bat.percent + " %"; tono: bat.percent <= 20 && !bat.pluggedIn ? "#ff3b30" : "#30b158"; activo: true
            onTocado: { shell.lanzar("kcm_powerdevilprofilesconfig.desktop"); v.cerrar() } }
        Boton {
            col: 1; fila: 6
            readonly property var orden: ["power-saver", "balanced", "performance"]
            readonly property string p: perfil.activeProfile
            texto: p === "power-saver" ? "Ahorro" : p === "performance" ? "Potencia" : "Normal"
            icono: p === "power-saver" ? "battery-profile-powersave-symbolic" : p === "performance" ? "battery-profile-performance-symbolic" : "speedometer"
            activo: p === "power-saver" || p === "performance"; tono: p === "performance" ? "#ff3b30" : "#ffb800"
            onTocado: { const l = orden.filter(x => perfil.profiles.includes(x)); perfil.setProfile(l[(l.indexOf(p) + 1) % l.length]) }
        }
        Boton { col: 2; fila: 6; icono: "camera-photo-symbolic"; texto: "Captura"; onTocado: { v.cerrar(); foto.restart() } }
        Timer { id: foto; interval: 250; onTriggered: capturas.elegir() } // cuando este panel ya no se ve
        Modulo { // AirPods conectados
            id: modAir
            col: 0; fila: 7; an: 4; visible: airpods.conectado; height: airpods.ruido > 0 ? 116 : v.c
            onHeightChanged: Qt.callLater(v.cristal)
            Rectangle { // control de ruido
                id: seg
                readonly property var modos: [[1, "Normal"], [3, "Transparencia"], [4, "Adaptativo"], [2, "Cancelación"]].filter(m => m[0] !== 4 || airpods.adaptativo)
                // cada hueco, según lo que ocupa su palabra
                readonly property var pesos: modos.map(m => m[1].length + 5)
                function hasta(i) { let a = 0, t = 0; pesos.forEach((p, j) => { t += p; if (j < i) a += p }); return width * a / t }
                readonly property int cual: Math.max(0, modos.findIndex(m => m[0] === airpods.ruido))
                visible: airpods.ruido > 0; x: 14; y: 70; width: parent.width - 28; height: 32; radius: 16; color: Tema.velo(.1)
                Rectangle { width: seg.hasta(seg.cual + 1) - seg.hasta(seg.cual) - 4; height: 28; y: 2; radius: 14; color: v.azul; x: 2 + seg.hasta(seg.cual)
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                Row { Repeater { model: seg.modos
                    Item { id: mo; required property var modelData; required property int index; width: seg.hasta(index + 1) - seg.hasta(index); height: 32
                        Text { anchors.centerIn: parent; text: mo.modelData[1]; font { pixelSize: 11; weight: airpods.ruido === mo.modelData[0] ? Font.DemiBold : Font.Normal } color: airpods.ruido === mo.modelData[0] ? "white" : Tema.tinta }
                        MouseArea { anchors.fill: parent; onClicked: airpods.ruido = mo.modelData[0] } } } }
            }
            Text { x: 20; y: 13; width: parent.width - 40; elide: Text.ElideRight; textFormat: Text.PlainText; text: airpods.nombre; font { pixelSize: 13; weight: Font.DemiBold } color: Tema.tinta }
            Row { x: 20; y: 41; spacing: 0
                Repeater { model: ["Izq.", "Der.", "Caja"]
                    Row { id: pz; required property string modelData; required property int index; width: 100; spacing: 5
                        Text { anchors.verticalCenter: parent.verticalCenter; text: pz.modelData; font.pixelSize: 11; color: Tema.tenue }
                        Pila { letra: 11; nivel: airpods.bateria[pz.index].nivel; carga: airpods.bateria[pz.index].carga } } } }
        }
    }

    Panel {
        id: panelBt
        cual: "bt"; titulo: "Bluetooth"; activo: v.bt?.powered ?? false
        onCambiar: if (v.bt) v.bt.powered = !v.bt.powered
        height: 50 + Math.min(460, colBt.height) + 50
        Flickable {
            x: 8; y: 48; width: parent.width - 16; height: Math.min(460, contentHeight); contentHeight: colBt.height; clip: true
            Column {
                id: colBt
                width: parent.width
                Text { visible: !panelBt.activo || !v.btConocidos.length; leftPadding: 10; topPadding: 8; bottomPadding: 8; text: panelBt.activo ? "Aún no hay ningún dispositivo enlazado" : "El Bluetooth está desactivado"; font.pixelSize: 13; color: Tema.tenue }
                Apartado { visible: panelBt.activo && v.btConocidos.length > 0; text: "Mis dispositivos" }
                Repeater { model: panelBt.activo ? v.btConocidos : []
                    Aparato {
                        required property var modelData
                        readonly property bool sonPods: airpods.conectado && modelData.connected && modelData.name.replace(" - Find My", "") === airpods.nombre
                        readonly property int carga: { if (!sonPods) return modelData.battery ? modelData.battery.percentage : -1
                            const l = airpods.bateria.slice(0, 2).map(x => x.nivel).filter(x => x >= 0); return l.length ? Math.min(...l) : -1 }
                        icono: (modelData.icon || "network-bluetooth") + "-symbolic"; nombre: modelData.name.replace(" - Find My", ""); activo: modelData.connected
                        poca: modelData.connected && carga >= 0 && carga <= 20
                        nota: v.btEstado[modelData.address] || (modelData.connected ? "Conectado" + (carga >= 0 ? ", " + carga + " % de batería" : "") : "Sin conectar")
                        onTocado: v.tocarBt(modelData)
                    } }
                Apartado { visible: v.buscando; text: v.btCerca.length ? "Otros dispositivos" : "Buscando…" }
                Repeater { model: v.btCerca
                    Aparato { required property var modelData
                        icono: (modelData.icon || "network-bluetooth") + "-symbolic"; nombre: modelData.name; nota: v.btEstado[modelData.address] || ""
                        onTocado: v.tocarBt(modelData) } }
            }
        }
        Pie { texto: v.buscando ? "Dejar de buscar" : "Buscar otros dispositivos"; visible: panelBt.activo; onTocado: v.buscando ? v.pararBusqueda() : v.buscarBt() }
    }

    Vol.SinkModel { id: salidas }
    Vol.SinkInputModel { id: corrientes }
    Vol.StreamRestoreModel { id: restos }
    Instantiator { model: salidas
        delegate: QtObject { required property var model; readonly property var o: model.PulseObject
            Component.onCompleted: if (/^spotifast\./.test(o?.name ?? "")) { const x = Object.assign({}, v.internos); x[o.index] = true; v.internos = x } } }
    Vol.SourceModel { id: entradas }
    Panel {
        id: panelSonido
        cual: "sonido"; titulo: "Sonido"; interruptor: false
        height: 48 + zonaSo.height + 12
        component Lista: Repeater {
            delegate: Aparato {
                required property var model
                readonly property var o: model.PulseObject
                readonly property bool vale: v.valeAudio(o)
                visible: vale; height: vale ? 44 : 0
                icono: v.iconoAudio(o)
                nombre: v.nombreAudio(o); activo: o?.default ?? false
                onTocado: if (o) o.default = true
            }
        }
        Flickable {
            id: zonaSo
            x: 8; y: 48; width: parent.width - 16; height: Math.min(v.height - 140, contentHeight); contentHeight: colSo.height; clip: true
            Column {
                id: colSo
                width: parent.width
                Apartado { text: "Aplicaciones" }
                Text { visible: !colSo.apps; leftPadding: 10; topPadding: 4; bottomPadding: 8; text: "Ahora no suena ninguna"; font.pixelSize: 13; color: Tema.tenue }
                readonly property int apps: { let n = 0; for (const c of children) if (c.esApp && c.vale) n++; return n }
                Repeater { model: corrientes
                    Canal { required property var model
                        readonly property bool esApp: true
                        readonly property string de: o?.properties["application.name"] || o?.client?.name || o?.name || ""
                        readonly property string titular: o?.properties["media.name"] ?? ""
                        o: model.PulseObject
                        vale: !!o && !v.internos[o.deviceIndex] && (!o.virtualStream || /spotifast|soloist/i.test(de + o.name))
                        nombre: /soloist|spotifast/i.test(de) ? "Spotifast" : de
                        nota: o?.corked ? "En pausa" : titular !== de && !/^(audio ?stream|playback|audio)$/i.test(titular) ? titular : ""
                        icono: { const x = o ? shell.iconoDe(nombre, o.properties["application.process.binary"] ?? "", o.iconName) : ""; return x || "audio-volume-high-symbolic" }
                    } }
                Repeater { model: restos
                    Canal { required property var model
                        o: model.PulseObject; vale: !!o && o.name === "sink-input-by-media-role:event"
                        nombre: "Avisos del sistema"; icono: "preferences-desktop-notification" } }
                Apartado { text: "Micrófono" }
                Canal { o: Vol.PreferredDevice.source; vale: !!o; nombre: "Volumen del micrófono"; icono: "audio-input-microphone-symbolic"; plano: true }
                Lista { model: entradas }
                Apartado { text: "Escuchar por" }
                Lista { model: salidas }
            }
        }
    }

    Panel { // lista de redes
        id: panelRedes
        cual: "wifi"; titulo: "Wi-Fi"; activo: redOn.wirelessEnabled
        onCambiar: red.enableWireless(!activo)
        height: 54 + Math.max(24, Math.min(420, lr.contentHeight)) + 48
        Text { visible: !panelRedes.activo; x: 18; y: 56; text: "El wifi está desactivado"; font.pixelSize: 13; color: Tema.tenue }
        ListView {
            id: lr
            x: 8; y: 50; width: parent.width - 16; height: Math.min(420, contentHeight); clip: true
            model: redLista
            property string clave: ""   // red a la que se le pide contraseña
            delegate: Item {
                id: f
                required property var model
                readonly property bool wifi: model.Type === 14 || model.Signal > 0  // 14: inalámbrica
                readonly property bool unida: model.ConnectionState === 2
                readonly property bool pide: lr.clave === model.ItemUniqueName
                visible: wifi; width: lr.width; height: !wifi ? 0 : pide ? 78 : 38
                Rectangle { anchors.fill: parent; radius: 12; color: Tema.velo(mr.containsMouse ? .07 : 0) }
                MouseArea { id: mr; width: parent.width; height: 38; hoverEnabled: true
                    onClicked: {
                        const m = f.model
                        if (f.unida) red.deactivateConnection(m.ConnectionPath, m.DevicePath)
                        else if (m.Uuid) red.activateConnection(m.ConnectionPath, m.DevicePath, m.SpecificPath)
                        else if (m.SecurityType > 0) lr.clave = m.ItemUniqueName
                        else red.addAndActivateConnection(m.DevicePath, m.SpecificPath, "")
                    } }
                Rectangle { x: 6; y: 5; width: 28; height: 28; radius: 14; color: f.unida ? v.azul : Tema.velo(.1)
                    Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; isMask: true; color: f.unida ? "white" : Tema.tinta
                        source: "network-wireless-signal-" + (f.model.Signal > 75 ? "excellent" : f.model.Signal > 50 ? "good" : f.model.Signal > 25 ? "ok" : "weak") + "-symbolic" } }
                Text { x: 44; y: 0; height: 38; width: parent.width - 84; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: f.model.ItemUniqueName ?? ""; font { pixelSize: 13; weight: f.unida ? Font.DemiBold : Font.Normal } color: Tema.tinta }
                Kirigami.Icon { x: parent.width - 28; y: 11; width: 16; height: 16; visible: (f.model.SecurityType ?? 0) > 0; source: "object-locked-symbolic"; isMask: true; color: Tema.tenue }
                Rectangle { visible: f.pide; x: 44; y: 40; width: parent.width - 54; height: 30; radius: 9; color: Tema.campo; border { width: 1; color: Tema.velo(.15) }
                    TextInput { id: pw; anchors { fill: parent; margins: 7 } echoMode: TextInput.Password; font.pixelSize: 13; color: Tema.tinta; clip: true
                        onVisibleChanged: if (visible) forceActiveFocus()
                        Text { text: "Contraseña"; color: Tema.flojo; font: pw.font; visible: pw.text === "" }
                        Keys.onEscapePressed: lr.clave = ""
                        onAccepted: { red.addAndActivateConnection(f.model.DevicePath, f.model.SpecificPath, text); text = ""; lr.clave = "" } } }
            }
        }
        Timer { id: escaneo; interval: 5000 }
        Text { visible: escaneo.running && panelRedes.activo; anchors { right: parent.right; rightMargin: 72 } y: 19; text: "Buscando…"; font.pixelSize: 12; color: Tema.tenue }
        Pie { texto: "Ajustes de red…"; onTocado: { shell.lanzar("kcm_networkmanagement.desktop"); v.cerrar() } }
    }
}
