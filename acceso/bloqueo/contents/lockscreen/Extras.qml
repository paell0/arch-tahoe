import QtQuick
import org.kde.plasma.private.battery
import org.kde.plasma.private.keyboardindicator as Teclado
import org.kde.plasma.workspace.dbus as DBus
Item {
    readonly property bool mayus: tecla.locked
    readonly property int bateria: b.hasInternalBatteries ? b.percent : -1
    readonly property bool cargando: b.pluggedIn
    function encender() { DBus.SessionBus.asyncCall({ service: "org.freedesktop.ScreenSaver", path: "/ScreenSaver", iface: "org.freedesktop.ScreenSaver", member: "SimulateUserActivity" }) }
    BatteryControlModel { id: b }
    Teclado.KeyState { id: tecla; key: Qt.Key_CapsLock }
}
