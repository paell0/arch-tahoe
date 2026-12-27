import QtQuick
// La raíz no es un Item: Qt no muestra ventanas anidadas en un Item sin ventana.
QtObject {
    id: raiz
    property Dock dock: Dock { onAbrirApps: raiz.apps.alternar() }
    property Spotlight spotlight: Spotlight {}
    property Apps apps: Apps {}
    property Claves contrasenas: Claves { onAviso: (ic, t) => raiz.indicador.aviso(ic, t) }
    property Control control: Control {}
    property Avisos avisos: Avisos { silencio: raiz.control.concentrado; apartado: raiz.centro.visible || raiz.consumo.visible; arriba: raiz.indicador.hueco }
    property Indicador indicador: Indicador { apartado: raiz.control.visible || raiz.centro.visible || raiz.consumo.visible; onMovido: (t, x) => t === "sonido" ? raiz.control.ponerVolumen(x) : raiz.control.ponerBrillo(x) }
    property Centro centro: Centro { avisos: raiz.avisos }
    property Captura captura: Captura {}
    property Miniatura miniatura: Miniatura {}
    property Copias historial: Copias { onAviso: (ic, t) => raiz.indicador.aviso(ic, t) }
    property Connections cc: Connections { target: capturas; function onFallo(t) { raiz.indicador.aviso("dialog-warning-symbolic", t) } }
    property Timbre timbre: Timbre {}
    property Auriculares auriculares: Auriculares {}
    property Consumo consumo: Consumo {}
    property Connections c: Connections {
        target: shell
        function onPedirSpotlight() { raiz.apps.cerrar(); raiz.spotlight.alternar() }
        function onPedirClaves() { raiz.apps.cerrar(); raiz.spotlight.cerrar(); raiz.control.cerrar(); raiz.consumo.cerrar(); raiz.contrasenas.alternar() }
        function onPedirCopias() { raiz.apps.cerrar(); raiz.spotlight.cerrar(); raiz.control.cerrar(); raiz.consumo.cerrar(); raiz.contrasenas.cerrar(); raiz.historial.alternar() }
        function onPedirControl() { raiz.apps.cerrar(); raiz.spotlight.cerrar(); raiz.consumo.cerrar(); raiz.control.alternar() }
        function onPedirAvisos() { raiz.apps.cerrar(); raiz.spotlight.cerrar(); raiz.control.cerrar(); raiz.consumo.cerrar(); raiz.centro.alternar() }
        function onPedirConsumo() { raiz.apps.cerrar(); raiz.spotlight.cerrar(); raiz.control.cerrar(); raiz.centro.cerrar(); raiz.consumo.alternar() }
        function onProgreso(ic, n, max, t) { raiz.indicador.progreso(ic, n, max, t) }
        function onAviso(ic, t) { raiz.indicador.aviso(ic, t) }
        function onEscribir(t) { raiz.spotlight.escribir(t) }
        function onJuntado() { if (!raiz.apps.visible) { raiz.spotlight.cerrar(); raiz.apps.alternar() } }
        function onSeparado() { if (raiz.apps.visible) raiz.apps.cerrar(); else shell.ponerEscritorio(true) }
        function onPedirApps() { raiz.spotlight.cerrar(); raiz.apps.alternar() }
    }
}
