import QtQuick
import Qt.labs.platform as P
// Menús de la barra superior del escritorio
P.MenuBar {
    id: b
    required property var v
    window: v
    readonly property bool hay: v.elegidas.length > 0
    P.Menu { title: "Archivo"
        P.MenuItem { text: "Nueva ventana del Finder"; shortcut: "Ctrl+N"; onTriggered: fs.ventana(fs.casa()) }
        P.MenuItem { text: "Nueva pestaña"; shortcut: "Ctrl+T"; onTriggered: b.v.nuevaPestana(fs.casa()) }
        P.MenuItem { text: "Nueva carpeta"; shortcut: "Ctrl+Shift+N"; onTriggered: b.v.orden("nueva") }
        P.MenuItem { text: "Abrir"; enabled: b.hay; onTriggered: b.v.orden("abrir") }
        P.MenuItem { text: "Abrir en la terminal"; onTriggered: fs.terminal(b.v.dir) }
        P.MenuItem { text: "Cerrar pestaña"; shortcut: "Ctrl+W"; visible: b.v.conPestanas; onTriggered: b.v.cerrarPestana(b.v.p) }
        P.MenuItem { text: "Cerrar ventana"; shortcut: b.v.conPestanas ? "Ctrl+Shift+W" : "Ctrl+W"; onTriggered: b.v.close() }
        P.MenuSeparator {}
        P.MenuItem { text: "Obtener información"; onTriggered: fs.info(b.hay ? b.v.elegidas : [b.v.dir]) }
        P.MenuItem { text: "Renombrar"; shortcut: "F2"; enabled: b.v.elegidas.length === 1; onTriggered: b.v.orden("renombrar") }
        P.MenuItem { text: "Duplicar"; shortcut: "Ctrl+D"; enabled: b.hay; onTriggered: b.v.orden("duplicar") }
        P.MenuItem { text: "Vista rápida"; enabled: b.hay; onTriggered: b.v.orden("vista") }
        P.MenuSeparator {}
        P.MenuItem { text: "Trasladar a la papelera"; enabled: b.hay; onTriggered: b.v.orden("papelera") }
        P.MenuItem { text: "Vaciar papelera…"; onTriggered: b.v.orden("vaciar") }
    }
    P.Menu { title: "Edición"
        P.MenuItem { text: fs.deshacible ? fs.textoDeshacer : "Deshacer"; enabled: fs.deshacible; onTriggered: fs.deshacer() }
        P.MenuSeparator {}
        P.MenuItem { text: "Cortar"; enabled: b.hay; onTriggered: b.v.orden("cortar") }
        P.MenuItem { text: "Copiar"; enabled: b.hay; onTriggered: b.v.orden("copiar") }
        P.MenuItem { text: "Pegar"; onTriggered: b.v.orden("pegar") }
        P.MenuItem { text: "Seleccionar todo"; onTriggered: b.v.activa.todos() }
    }
    P.Menu { title: "Visualización"
        P.MenuItem { text: "Como iconos"; shortcut: "Ctrl+1"; checkable: true; checked: b.v.vista === 0; onTriggered: b.v.ponerVista(0) }
        P.MenuItem { text: "Como lista"; shortcut: "Ctrl+2"; checkable: true; checked: b.v.vista === 1; onTriggered: b.v.ponerVista(1) }
        P.MenuItem { text: "Como columnas"; shortcut: "Ctrl+3"; checkable: true; checked: b.v.vista === 2; onTriggered: b.v.ponerVista(2) }
        P.MenuItem { text: "Como galería"; shortcut: "Ctrl+4"; checkable: true; checked: b.v.vista === 3; onTriggered: b.v.ponerVista(3) }
        P.MenuSeparator {}
        P.MenuItem { text: b.v.conLateral ? "Ocultar barra lateral" : "Mostrar barra lateral"; onTriggered: b.v.conLateral = !b.v.conLateral }
        P.MenuItem { text: b.v.conRuta ? "Ocultar barra de ruta" : "Mostrar barra de ruta"; onTriggered: b.v.conRuta = !b.v.conRuta }
        P.MenuItem { text: "Mostrar archivos ocultos"; checkable: true; checked: (b.v.carpeta?.ocultos ?? false); onTriggered: b.v.orden("ocultos") }
    }
    P.Menu { title: "Ir"
        P.MenuItem { text: "Atrás"; enabled: b.v.atras.length > 0; onTriggered: b.v.volver() }
        P.MenuItem { text: "Adelante"; enabled: b.v.adelante.length > 0; onTriggered: b.v.avanzar() }
        P.MenuItem { text: "Carpeta contenedora"; onTriggered: b.v.subir() }
        P.MenuSeparator {}
        P.MenuItem { text: "Inicio"; onTriggered: b.v.ir(fs.casa()) }
        P.MenuItem { text: "Papelera"; onTriggered: b.v.ir("trash:/") }
        P.MenuItem { text: "Ir a la carpeta…"; shortcut: "Ctrl+L"; onTriggered: b.v.irA() }
    }
    P.Menu { title: "Ventana"
        P.MenuItem { text: "Minimizar"; onTriggered: b.v.showMinimized() }
        P.MenuItem { text: "Ampliar"; onTriggered: b.v.ampliar() }
        P.MenuSeparator {}
        P.MenuItem { text: "Pestaña anterior"; shortcut: "Ctrl+Shift+Tab"; enabled: b.v.conPestanas; onTriggered: b.v.pasarPestana(-1) }
        P.MenuItem { text: "Pestaña siguiente"; shortcut: "Ctrl+Tab"; enabled: b.v.conPestanas; onTriggered: b.v.pasarPestana(1) }
        P.MenuItem { text: "Reabrir pestaña cerrada"; shortcut: "Ctrl+Shift+T"; enabled: b.v.cerradas.length > 0; onTriggered: b.v.reabrirPestana() }
        P.MenuItem { text: "Mover pestaña a una ventana nueva"; enabled: b.v.conPestanas; onTriggered: b.v.sacarPestana(b.v.p) }
        P.MenuItem { text: "Fusionar todas las ventanas"; onTriggered: fs.fusion(b.v) }
    }
}
