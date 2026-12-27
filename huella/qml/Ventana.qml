import QtQuick
import QtQuick.Window
import Huella
Window {
    id: v
    width: 460; height: 560; minimumWidth: width; maximumWidth: width; minimumHeight: height; maximumHeight: height
    visible: true; title: "Huella"
    readonly property bool oscuro: Application.styleHints.colorScheme !== Qt.Light
    readonly property color tinta: oscuro ? "#f5f5f7" : "#1d1d1f"
    readonly property color tenue: oscuro ? "#a5a5a8" : "#5c5c61"
    color: oscuro ? "#1e1e1e" : "#f6f6f8"
    property string dedo: "right-index-finger"
    property string aviso: ""      // último motivo para repetir
    property string ultimo: ""
    property int seguidos: 0       // toques malos seguidos
    readonly property string e: lector.estado
    readonly property bool repetido: lector.puestos.includes(dedo)
    readonly property bool activo: e === "registrando" || e === "probando"
    onClosing: lector.parar()

    function nombre(d) {
        const n = { thumb: "pulgar", index: "índice", middle: "corazón", ring: "anular", little: "meñique" }
        const p = d.split("-"); return n[p[1]] + (p[0] === "right" ? " derecho" : " izquierdo")
    }
    readonly property var avisos: ({
        sucio: seguidos < 3 ? ["Otra vez", "No se ha leído bien. Levanta el dedo del todo y vuelve a apoyarlo."] : ["Límpialo y repite", "El lector ve suciedad o humedad. Pasa un paño por el lector y sécate el dedo."],
        conocido: ["Ese trozo ya lo conoce", "Toca con otra zona: más de lado o más hacia la punta."],
        poco: ["Cubre más el lector", "Apoya la yema plana, no la punta, y aprieta un poco."],
        centro: ["Más al centro", "Coloca la yema justo en medio del lector."],
        otra: ["Otra vez", "Levanta el dedo del todo y vuelve a apoyarlo."],
        nadie: ["No lo reconoce", lector.deWindows ? "Levanta el dedo y vuelve a tocar." : "Vuelve a tocar. Si le cuesta, refuerza ese dedo."]
    })
    Lector {
        id: lector
        onBien: { v.aviso = ""; v.seguidos = 0; dibujo.late() }
        onRepite: m => { v.seguidos++; v.aviso = v.ultimo = m; dibujo.tiembla(); vuelve.restart() }
        onCambio: {
            if (estado !== "registrando" && estado !== "probando") { v.aviso = ""; v.seguidos = 0 }
        }
    }
    Timer { id: vuelve; interval: 3500; onTriggered: v.aviso = "" } // y volvemos a pedir el dedo
    Item {
        anchors.fill: parent; focus: true
        Keys.onEscapePressed: v.activo || v.e === "permiso" ? lector.parar() : v.close()
        Dibujo {
            id: dibujo
            anchors.horizontalCenter: parent.horizontalCenter; y: 30
            oscuro: v.oscuro; total: lector.total
            pasos: v.e === "hecho" || v.e === "reconocido" ? total : v.e === "registrando" ? lector.pasos : 0
            exito: v.e === "hecho" || v.e === "reconocido"; mal: v.aviso !== ""; espera: v.activo && v.aviso === ""
        }
        Text {
            id: tit
            anchors.horizontalCenter: parent.horizontalCenter; y: 262; color: v.tinta; font { pixelSize: 22; weight: Font.Bold }
            text: v.aviso ? v.avisos[v.aviso][0] : ({ buscando: "Huella", inicio: "Huella", permiso: "Escribe tu contraseña", registrando: lector.pasos ? "Levanta y vuelve a tocar" : "Coloca el dedo", hecho: "Huella registrada", probando: "Toca el lector", reconocido: "Te reconoce", fallo: "No ha podido ser" })[v.e]
        }
        Text {
            id: sub
            anchors.horizontalCenter: parent.horizontalCenter; y: 298; width: 370; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: v.tenue; font.pixelSize: 13; lineHeight: 1.2
            text: v.aviso ? v.avisos[v.aviso][1] : ({
                buscando: "Buscando el lector…",
                inicio: lector.deWindows ? "Usas la huella que registraste en Windows. Para cambiarla o añadir otro dedo, hazlo allí." : v.repetido ? "Si le cuesta reconocerte, refuérzalo: añade más zonas del mismo dedo." : lector.puestos.length ? "Añade otro dedo o prueba los que ya tienes." : "Desbloquea la pantalla y usa sudo con el dedo. Elige cuál quieres registrar.",
                permiso: "El sistema la pide antes de registrar un dedo.",
                registrando: lector.pasos > 1 ? ["", "", "Ahora con el lado izquierdo de la yema.", "Ahora con el lado derecho de la yema.", "Ahora más hacia la punta.", "Ahora más hacia la base de la yema.", "Ahora con el dedo un poco girado.", "Ahora como lo pones siempre."][Math.min(lector.pasos, 7)] : "Apoya el " + v.nombre(v.dedo) + " uno o dos segundos y levántalo del todo.",
                hecho: "Ya puedes usar el " + v.nombre(v.dedo) + ". Compruébalo ahora.",
                probando: "Usa cualquiera de los dedos registrados.",
                reconocido: "Pulsa Meta+L cuando quieras y desbloquea con el dedo.",
                fallo: lector.error })[v.e]
        }
        // Progreso: un punto por toque
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 364; spacing: 8; visible: v.e === "registrando"
            Repeater { model: lector.total
                Rectangle { required property int index; width: 9; height: 9; radius: 4.5; color: index < lector.pasos ? "#ff375f" : v.oscuro ? "#48484a" : "#d1d1d6"; Behavior on color { ColorAnimation { duration: 200 } } } }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 386; visible: v.e === "registrando"; text: lector.pasos + " de " + lector.total; color: v.tenue; font.pixelSize: 12 }
        Rectangle { // tras varios fallos seguidos
            anchors.horizontalCenter: parent.horizontalCenter; y: 418; width: 380; height: tru.height + 22; radius: 12; color: v.oscuro ? "#2c2c2e" : "#e9e9ee"
            visible: v.e === "registrando" && v.seguidos >= 4
            Text { id: tru; x: 14; y: 11; width: parent.width - 28; wrapMode: Text.Wrap; color: v.tinta; font.pixelSize: 12; lineHeight: 1.2
                text: (v.ultimo === "sucio" ? "¿No hay manera? Lávate y sécate bien las manos, o cancela y prueba con otro dedo." : "¿No hay manera? Si tienes el dedo muy seco, échale el aliento antes de tocar.") + " Lo que llevas no se pierde mientras no canceles." }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 356; spacing: 34; visible: v.e === "inicio"
            Mano { oscuro: v.oscuro; elegido: v.dedo; puestos: lector.puestos; onElegir: d => v.dedo = d }
            Mano { derecha: true; oscuro: v.oscuro; elegido: v.dedo; puestos: lector.puestos; onElegir: d => v.dedo = d }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 468; visible: v.e === "inicio"; color: v.tinta; font { pixelSize: 13; weight: Font.DemiBold }
            readonly property string n: v.nombre(v.dedo); text: n[0].toUpperCase() + n.slice(1) }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
            spacing: 12
            Boton { oscuro: v.oscuro; texto: "Cancelar"; visible: v.activo || v.e === "permiso"; onTocado: lector.parar() }
            Boton { oscuro: v.oscuro; texto: "Probar"; principal: lector.deWindows; visible: v.e === "inicio" && lector.puestos.length > 0; onTocado: lector.probar() }
            Boton { oscuro: v.oscuro; texto: "Reforzar"; principal: true; visible: v.e === "inicio" && v.repetido && !lector.deWindows; onTocado: lector.reforzar(v.dedo) }
            Boton { oscuro: v.oscuro; texto: v.repetido ? "Repetir registro" : "Registrar"; principal: !v.repetido; visible: v.e === "inicio" && !lector.deWindows; onTocado: lector.registrar(v.dedo) }
            Boton { oscuro: v.oscuro; texto: lector.deWindows ? "Volver" : "Añadir otro"; visible: v.e === "hecho" || v.e === "reconocido"; onTocado: lector.parar() }
            Boton { oscuro: v.oscuro; texto: "Probar ahora"; principal: true; visible: v.e === "hecho"; onTocado: lector.probar() }
            Boton { oscuro: v.oscuro; texto: "Listo"; principal: true; visible: v.e === "reconocido"; onTocado: v.close() }
            Boton { oscuro: v.oscuro; texto: "Volver"; principal: true; visible: v.e === "fallo"; onTocado: lector.parar() }
        }
    }
}
