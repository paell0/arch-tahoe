#include "lector.h"
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QSettings>
static const QString S = "net.reactivated.Fprint", D = "net.reactivated.Fprint.Device";

Lector::Lector(QObject *p)
    : QObject(p)
    , m_bus(qEnvironmentVariable("TAHOE_HUELLA_BUS") == "sesion" ? QDBusConnection::sessionBus() : QDBusConnection::systemBus()) // «sesion» es para las pruebas
{
    m_deWindows = QSettings().value("windows").toBool();
    auto m = QDBusMessage::createMethodCall(S, "/net/reactivated/Fprint/Manager", "net.reactivated.Fprint.Manager", "GetDefaultDevice");
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        const auto r = w->reply();
        if (r.type() == QDBusMessage::ErrorMessage) return pon("fallo", "No encuentro ningún lector de huellas.");
        m_ruta = r.arguments().value(0).value<QDBusObjectPath>().path();
        m_bus.connect(S, m_ruta, D, "EnrollStatus", this, SLOT(alRegistrar(QString, bool)));
        m_bus.connect(S, m_ruta, D, "VerifyStatus", this, SLOT(alProbar(QString, bool)));
        pon("inicio");
        lista();
    });
}
Lector::~Lector()
{
    if (m_mio) m_bus.call(QDBusMessage::createMethodCall(S, m_ruta, D, "Release"), QDBus::NoBlock);
}
void Lector::pide(const QString &m, const QVariantList &a, Sigue s, bool sinError)
{
    auto q = QDBusMessage::createMethodCall(S, m_ruta, D, m);
    q.setArguments(a);
    q.setInteractiveAuthorizationAllowed(true);
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(q, 180000), this);
    const int t = m_turno;
    connect(w, &QDBusPendingCallWatcher::finished, this, [=, this] {
        w->deleteLater();
        const auto r = w->reply();
        if (m == "Claim" && r.type() != QDBusMessage::ErrorMessage) m_mio = true;
        if (t != m_turno) { // se canceló mientras contestaba
            if (m_mio && (m == "Claim" || m.endsWith("Start"))) suelta(m == "EnrollStart" ? "EnrollStop" : m == "VerifyStart" ? "VerifyStop" : "");
            return;
        }
        if (r.type() == QDBusMessage::ErrorMessage && !sinError) return falla(r);
        if (s) s(r);
    });
}
void Lector::pon(const QString &e, const QString &x) { m_estado = e; m_error = x; Q_EMIT cambio(); }
void Lector::falla(const QDBusMessage &r)
{
    const QString n = r.errorName();
    const QString x = n.endsWith("AlreadyInUse") ? "El lector está ocupado. Si tienes un registro abierto en la consola, ciérralo con Ctrl+C."
        : n.endsWith("PermissionDenied") || n.endsWith("AccessDenied") ? "Hace falta tu contraseña para registrar un dedo."
        : n.endsWith("NoEnrolledPrints") ? "Todavía no hay ningún dedo registrado."
        : "El lector ha dado un error: " + r.errorMessage();
    ++m_turno;
    suelta("");
    pon("fallo", x);
}
void Lector::suelta(const QString &parada, std::function<void()> luego)
{
    if (!m_mio) { if (luego) luego(); return; }
    m_mio = false;
    const auto fin = [this, luego](const QDBusMessage &) { pide("Release", {}, [luego](const QDBusMessage &) { if (luego) luego(); }, true); };
    if (parada.isEmpty()) fin({}); else pide(parada, {}, fin, true);
}
void Lector::lista()
{
    pide("ListEnrolledFingers", {QString()}, [this](const QDBusMessage &r) {
        m_todos = r.type() == QDBusMessage::ErrorMessage ? QStringList() : r.arguments().value(0).toStringList();
        m_puestos.clear();
        QSettings a;
        for (const QString &d : std::as_const(m_todos)) {
            const QString base = a.value("refuerzos/" + d, d).toString(); // un refuerzo cuenta como su dedo
            if (!m_puestos.contains(base)) m_puestos << base;
        }
        Q_EMIT cambio();
    }, true);
}
void Lector::registrar(const QString &dedo) { m_refuerza.clear(); empieza(dedo); }
void Lector::reforzar(const QString &dedo)
{
    // fprintd guarda una huella por nombre de dedo: usamos uno libre, empezando por los menos usados
    for (const char *n : {"left-little-finger", "right-little-finger", "left-ring-finger", "right-ring-finger", "left-thumb", "right-thumb", "left-middle-finger", "right-middle-finger", "left-index-finger", "right-index-finger"})
        if (n != dedo && !m_todos.contains(QLatin1String(n))) { m_refuerza = dedo; return empieza(QLatin1String(n)); }
    pon("fallo", "No queda sitio para más huellas.");
}
void Lector::empieza(const QString &dedo)
{
    if (m_ruta.isEmpty()) return;
    m_nombre = dedo;
    ++m_turno; m_pasos = 0; pon("permiso");
    pide("Claim", {QString()}, [=, this](const QDBusMessage &) {
        auto q = QDBusMessage::createMethodCall(S, m_ruta, "org.freedesktop.DBus.Properties", "Get");
        q << D << "num-enroll-stages";
        auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(q), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
            w->deleteLater();
            const int n = w->reply().arguments().value(0).value<QDBusVariant>().variant().toInt();
            if (n > 0) { m_total = n; Q_EMIT cambio(); }
        });
        // Al repetir un dedo sobran sus refuerzos: el lector lo reconocería y no dejaría empezar
        QStringList sobran;
        QSettings a;
        if (m_refuerza.isEmpty())
            for (const QString &d : std::as_const(m_todos)) if (d != dedo && a.value("refuerzos/" + d).toString() == dedo) sobran << d;
        borra(sobran, [=, this] { pide("EnrollStart", {dedo}, [this](const QDBusMessage &) { if (m_estado == "permiso") pon("registrando"); }); });
    });
}
void Lector::borra(QStringList n, std::function<void()> luego)
{
    if (n.isEmpty()) return luego();
    const QString d = n.takeFirst();
    pide("DeleteEnrolledFinger", {d}, [=, this](const QDBusMessage &) {
        m_todos.removeAll(d);
        QSettings().remove("refuerzos/" + d);
        borra(n, luego);
    });
}
void Lector::probar()
{
    if (m_ruta.isEmpty()) return;
    ++m_turno; pon("probando");
    pide("Claim", {QString()}, [this](const QDBusMessage &) { pide("VerifyStart", {QStringLiteral("any")}, {}); });
}
void Lector::parar()
{
    const QString antes = m_estado;
    ++m_turno; m_pasos = 0;
    pon(m_ruta.isEmpty() ? "fallo" : "inicio", m_ruta.isEmpty() ? m_error : QString());
    suelta(antes == "registrando" ? "EnrollStop" : antes == "probando" ? "VerifyStop" : "");
}
static QString motivo(const QString &r)
{
    return r.endsWith("remove-and-retry") ? "sucio" : r.endsWith("too-short") ? "poco" : r.endsWith("not-centered") ? "centro" : "otra";
}
void Lector::alRegistrar(const QString &r, bool fin)
{
    if (m_estado == "permiso") pon("registrando");
    if (m_estado != "registrando") return;
    if (!fin) {
        if (r == "enroll-stage-passed") { m_pasos = qMin(m_pasos + 1, m_total); Q_EMIT cambio(); Q_EMIT bien(); }
        else Q_EMIT repite(motivo(r));
        return;
    }
    ++m_turno;
    // fprintd no empieza si reconoce el dedo, que al reforzar es lo normal: basta con volver a tocar
    if (r == "enroll-duplicate" && !m_refuerza.isEmpty() && !m_pasos) {
        Q_EMIT repite("conocido");
        pide("EnrollStop", {}, [this](const QDBusMessage &) { pide("EnrollStart", {m_nombre}, {}); }, true);
        return;
    }
    if (r == "enroll-completed") {
        QSettings a;
        if (m_refuerza.isEmpty()) a.remove("refuerzos/" + m_nombre); else a.setValue("refuerzos/" + m_nombre, m_refuerza);
    }
    suelta("EnrollStop", [this] { lista(); });
    if (r == "enroll-completed") { m_pasos = m_total; pon("hecho"); return; }
    pon("fallo", r == "enroll-duplicate" ? "Este dedo ya está guardado en el lector. Prueba con otro."
        : r == "enroll-data-full" ? "El lector no tiene sitio para más huellas."
        : r == "enroll-disconnected" ? "El lector se ha desconectado."
        : "El registro no ha terminado (" + r + "). Inténtalo otra vez.");
}
void Lector::alProbar(const QString &r, bool fin)
{
    if (m_estado != "probando") return;
    if (!fin) { Q_EMIT repite(motivo(r)); return; }
    if (r == "verify-no-match") { // seguimos escuchando
        Q_EMIT repite("nadie");
        pide("VerifyStop", {}, [this](const QDBusMessage &) { pide("VerifyStart", {QStringLiteral("any")}, {}); }, true);
        return;
    }
    ++m_turno;
    suelta("VerifyStop");
    if (r == "verify-match") pon("reconocido");
    else pon("fallo", "La prueba no ha terminado (" + r + ").");
}
