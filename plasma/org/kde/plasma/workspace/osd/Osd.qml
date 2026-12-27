import QtQuick
// Sustituye al cuadro de volumen y brillo de KDE por nada: lo pinta tahoe-shell, que escucha
// las señales osdProgress y osdText. Con el cuadro desactivado en plasmarc Plasma no las emite.
QtObject {
    property bool visible: false
    property int timeout: 0
    property int width: 0
    property int height: 0
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText
    property string icon
    property bool showingProgress: false
    function show() {}
    function hide() {}
}
