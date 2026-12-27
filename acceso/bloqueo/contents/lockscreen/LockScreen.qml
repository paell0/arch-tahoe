import QtQuick
import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.private.sessions
// Une la pantalla común con el autenticador de KDE. Si algo de aquí no carga, kscreenlocker usa la suya.
Item {
    id: root
    // Propiedades y señales que busca kscreenlocker
    property bool locked: false
    property bool viewVisible: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    readonly property bool espera: authenticator.pamTimeout ?? authenticator.inPasswordDelay ?? false
    property string pendiente
    property bool huella: false
    property bool suspendido: false
    property bool lector: false       // el lector ha pedido el dedo alguna vez
    property int intentos: 0
    onEsperaChanged: if (!espera && pendiente) { const p = pendiente; pendiente = ""; authenticator.respond(p) }

    Connections {
        target: authenticator
        function onFailed(clase) {
            if (clase == ScreenLocker.Authenticator.Fingerprint) root.huella = false // el temporizador lo vuelve a intentar
            if (clase != 0) return // huella y tarjeta avisan por otro lado
            a.fallo("Contraseña incorrecta")
            authenticator.startAuthenticating()
        }
        function onSucceeded() {
            authenticator.stopAuthenticating()
            extras.item?.encender() // con el dedo se puede abrir con la pantalla apagada
            if (authenticator.hadPrompt) Qt.quit()
            else { a.ocupado = false; a.libre = true; a.despertar() }
        }
        // La huella va en paralelo a la contraseña; sus fallos no borran lo escrito.
        // El aviso sale al pedir el dedo: authenticatorTypes dice que hay lector aunque no haya huellas registradas
        function onNoninteractiveInfo(clase, lector) { if (clase == ScreenLocker.Authenticator.Fingerprint) root.huella = root.lector = true }
        function onNoninteractiveError(clase, lector) {
            // Cada medio minuto se agota la espera del dedo y vuelve a empezar: eso no es un fallo
            if (clase != ScreenLocker.Authenticator.Fingerprint || /timed out|tiempo/i.test(lector?.errorMessage ?? "")) return
            a.despertar(); a.avisar("Huella no reconocida")
        }
        function onInfoMessageChanged() { if (authenticator.infoMessage) a.aviso = authenticator.infoMessage }
        function onErrorMessageChanged() { if (authenticator.errorMessage) a.aviso = authenticator.errorMessage }
    }
    SessionManagement { id: ses; onAboutToSuspend: { a.borrar(); root.suspendido = true; authenticator.stopAuthenticating() }
        onResumingFromSuspend: root.suspendido = false }
    ScreenLocker.ActiveScreenMonitor { lockscreenState: ScreenLocker.LockscreenState; window: root.Window.window; onActiveChanged: if (!active) a.dormir() }
    // PAM deja de esperar al cabo de un rato: se mantiene atento todo el tiempo, para que el dedo valga sin mover el ratón.
    // Sin lector, tras unos intentos solo insiste con la pantalla despierta
    Timer { interval: 1000; repeat: true; running: !root.suspendido && !authenticator.unlocked && (a.despierta || root.lector || root.intentos < 10)
        onTriggered: { root.intentos++; authenticator.startAuthenticating() } }

    Acceso {
        id: a
        anchors.fill: parent
        fondo: Qt.resolvedUrl("fondo.png")
        usuario: kscreenlocker_userName
        foto: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
        huella: root.huella
        mayus: extras.item?.mayus ?? false
        bateria: extras.item?.bateria ?? -1
        cargando: extras.item?.cargando ?? false
        onDespertada: { root.suspendido = false; root.Window.window?.requestActivate(); authenticator.startAuthenticating() }
        onEnviar: clave => {
            if (libre) { Qt.quit(); return }
            ocupado = true
            if (root.espera) root.pendiente = clave; else authenticator.respond(clave)
        }
        opacity: 0
        Component.onCompleted: aparecer.start()
        NumberAnimation on opacity { id: aparecer; running: false; to: 1; duration: 250 }
    }
    // Aparte, para que un fallo aquí no deje sin bloqueo
    Loader { id: extras; source: "Extras.qml" }
    Loader { source: "Musica.qml"; opacity: a.opacity; x: Math.round((root.width - width) / 2); y: Math.round(a.arribaUsuario - height - 30); onLoaded: item.lienzo = a.lienzo }
    Loader { source: "Alarma.qml"; x: Math.round((root.width - width) / 2); y: Math.round(root.height * .4 - height / 2); onLoaded: item.lienzo = a.lienzo }
    Loader { source: "Indicador.qml"; x: root.width - width - 12; y: 42; onLoaded: item.lienzo = a.lienzo }
}
