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
    onEsperaChanged: if (!espera && pendiente) { const p = pendiente; pendiente = ""; authenticator.respond(p) }

    Connections {
        target: authenticator
        function onFailed(clase) {
            if (clase != 0) return // huella y tarjeta avisan por otro lado
            a.fallo("Contraseña incorrecta")
            authenticator.startAuthenticating()
        }
        function onSucceeded() {
            authenticator.stopAuthenticating()
            if (authenticator.hadPrompt) Qt.quit()
            else { a.ocupado = false; a.libre = true; a.despertar() }
        }
        function onInfoMessageChanged() { if (authenticator.infoMessage) a.aviso = authenticator.infoMessage }
        function onErrorMessageChanged() { if (authenticator.errorMessage) a.aviso = authenticator.errorMessage }
    }
    SessionManagement { id: ses; onAboutToSuspend: a.borrar() }
    ScreenLocker.ActiveScreenMonitor { lockscreenState: ScreenLocker.LockscreenState; window: root.Window.window; onActiveChanged: if (!active) a.dormir() }
    // PAM deja de esperar al cabo de un rato: se mantiene atento mientras la pantalla está despierta
    Timer { interval: 1000; repeat: true; running: a.despierta && !authenticator.unlocked; onTriggered: authenticator.startAuthenticating() }

    Acceso {
        id: a
        anchors.fill: parent
        fondo: Qt.resolvedUrl("fondo.png")
        usuario: kscreenlocker_userName
        foto: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
        mayus: extras.item?.mayus ?? false
        bateria: extras.item?.bateria ?? -1
        cargando: extras.item?.cargando ?? false
        onDespertada: { root.Window.window?.requestActivate(); authenticator.startAuthenticating() }
        onDormida: authenticator.stopAuthenticating()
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
