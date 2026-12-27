pragma Singleton
import QtQuick
// Colores del shell. Siguen al modo claro u oscuro del sistema.
QtObject {
    readonly property bool oscuro: Application.styleHints.colorScheme === Qt.Dark
    readonly property color tinta: oscuro ? "#f5f5f7" : "#1d1d1f"
    readonly property color tenue: oscuro ? "#b4b4ba" : "#5c5c61"
    readonly property color flojo: oscuro ? "#8e8e94" : "#8a8a90"
    readonly property color boton: oscuro ? "#48484c" : "#f4f4f6"
    readonly property color campo: oscuro ? "#1c1c1e" : "#ffffff"
    readonly property color enlace: oscuro ? "#4aa3ff" : "#0a6cdc"
    readonly property color etiqueta: oscuro ? Qt.rgba(.15, .15, .16, .94) : Qt.rgba(.97, .97, .98, .94)
    // Relleno suave sobre el cristal: oscurece en claro y aclara en oscuro
    function velo(a) { return oscuro ? Qt.rgba(1, 1, 1, a * 1.15) : Qt.rgba(0, 0, 0, a) }
}
