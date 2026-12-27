pragma Singleton
import QtQuick
QtObject {
    readonly property bool oscuro: Application.styleHints.colorScheme === Qt.Dark
    readonly property color fondo: oscuro ? "#1e1e20" : "#ffffff"
    readonly property color lateral: oscuro ? "#2a2a2d" : "#f4f5f7"
    readonly property color tinta: oscuro ? "#f2f2f4" : "#1d1d1f"
    readonly property color tenue: oscuro ? "#9a9aa0" : "#7c7c82"
    readonly property color linea: oscuro ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(0, 0, 0, .09)
    readonly property color capsula: oscuro ? Qt.rgba(.24, .24, .26, .92) : Qt.rgba(1, 1, 1, .92)
    readonly property color encima: oscuro ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(0, 0, 0, .06)
    readonly property color marcado: oscuro ? Qt.rgba(1, 1, 1, .15) : Qt.rgba(0, 0, 0, .09)
    readonly property color franja: oscuro ? Qt.rgba(1, 1, 1, .04) : Qt.rgba(0, 0, 0, .032)
    readonly property color azul: "#0a7aff"
}
