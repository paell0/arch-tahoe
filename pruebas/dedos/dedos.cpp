// Trackpad simulado, solo para el banco de pruebas: org.tahoe.Dedos en /Dedos
#include <core/inputdevice.h>
#include <effect/effect.h>
#include <input.h>
#include <QDBusConnection>
#include <QTimer>
namespace KWin {
class Trackpad : public InputDevice {
    Q_OBJECT
public:
    QString name() const override { return "Trackpad de pruebas"; }
    bool isEnabled() const override { return true; }
    void setEnabled(bool) override {}
    bool isKeyboard() const override { return false; }
    bool isPointer() const override { return true; }
    bool isTouchpad() const override { return true; }
    bool isTouch() const override { return false; }
    bool isTabletTool() const override { return false; }
    bool isTabletPad() const override { return false; }
    bool isTabletModeSwitch() const override { return false; }
    bool isLidSwitch() const override { return false; }
};
class Dedos : public Effect {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.tahoe.Dedos")
public:
    Dedos() { input()->addInputDevice(&t); QDBusConnection::sessionBus().registerObject("/Dedos", this, QDBusConnection::ExportScriptableSlots); }
    ~Dedos() override { input()->removeInputDevice(&t); }
public Q_SLOTS:
    // desliza dx,dy en ms; espera «quieto» ms antes de levantar los dedos
    Q_SCRIPTABLE void desliza(int dedos, int dx, int dy, int ms, int quieto) {
        Q_EMIT t.swipeGestureBegin(dedos, ahora(), &t);
        pasos(ms, [=, this](int n) { Q_EMIT t.swipeGestureUpdate(QPointF(double(dx) / n, double(dy) / n), ahora(), &t); }, quieto, [this] { Q_EMIT t.swipeGestureEnd(ahora(), &t); });
    }
    Q_SCRIPTABLE void pellizca(int dedos, double escala, int ms, int quieto) {
        Q_EMIT t.pinchGestureBegin(dedos, ahora(), &t);
        auto k = std::make_shared<int>(0);
        pasos(ms, [=, this](int n) { ++*k; Q_EMIT t.pinchGestureUpdate(1 + (escala - 1) * *k / n, 0, QPointF(), ahora(), &t); }, quieto, [this] { Q_EMIT t.pinchGestureEnd(ahora(), &t); });
    }
private:
    static std::chrono::microseconds ahora() { return std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now().time_since_epoch()); }
    void pasos(int ms, std::function<void(int)> f, int quieto, std::function<void()> fin) {
        const int n = std::max(1, ms / 8); auto i = std::make_shared<int>(0); auto *r = new QTimer(this);
        connect(r, &QTimer::timeout, this, [=, this] { f(n); if (++*i >= n) { r->stop(); r->deleteLater(); QTimer::singleShot(quieto, this, fin); } });
        r->start(8);
    }
    Trackpad t;
};
}
KWIN_EFFECT_FACTORY(KWin::Dedos, "metadata.json")
#include "dedos.moc"
