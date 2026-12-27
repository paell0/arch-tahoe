import QtQuick
import org.kde.plasma.private.battery
import org.kde.plasma.private.keyboardindicator as Teclado
Item {
    readonly property bool mayus: tecla.locked
    readonly property int bateria: b.hasInternalBatteries ? b.percent : -1
    readonly property bool cargando: b.pluggedIn
    BatteryControlModel { id: b }
    Teclado.KeyState { id: tecla; key: Qt.Key_CapsLock }
}
