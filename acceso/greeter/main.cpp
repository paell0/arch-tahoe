// Pantalla de inicio de sesión de Tahoe para plasmalogin.
//
// Habla con el demonio por su socket (Connect y Login), igual que la de KDE. Cualquier salida con código
// distinto de 0 hace que acceso.sh abra la original, así que ante la duda se sale con error.
#include <LayerShellQt/Window>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QDataStream>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QLocalSocket>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickView>
#include <QScreen>
#include <QSettings>
#include <QTimer>
#include <pwd.h>

class Enlace : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString nombre MEMBER m_nombre CONSTANT)
    Q_PROPERTY(QUrl foto MEMBER m_foto CONSTANT)
    Q_PROPERTY(QUrl fondo MEMBER m_fondo CONSTANT)
    Q_PROPERTY(int bateria MEMBER m_bateria NOTIFY bateriaCambia)
    Q_PROPERTY(bool cargando MEMBER m_cargando NOTIFY bateriaCambia)
public:
    explicit Enlace(bool prueba) : m_prueba(prueba)
    {
        // Un solo usuario de verdad en el equipo: el último que entró o el primero con sesión
        const QString ultimo = QSettings(QDir::homePath() + "/.local/state/tahoe-acceso.conf", QSettings::IniFormat).value("usuario").toString();
        setpwent();
        while (const passwd *p = getpwent()) {
            if (p->pw_uid < 1000 || p->pw_uid >= 60000 || QByteArrayView(p->pw_shell).endsWith("nologin") || QByteArrayView(p->pw_shell).endsWith("false")) continue;
            const QString u = QString::fromLocal8Bit(p->pw_name);
            if (!m_usuario.isEmpty() && u != ultimo) continue;
            m_usuario = u;
            const QString g = QString::fromLocal8Bit(p->pw_gecos).section(',', 0, 0).trimmed();
            m_nombre = g.isEmpty() ? u : g;
        }
        endpwent();
        const QString cara = "/var/lib/AccountsService/icons/" + m_usuario;
        if (QFileInfo(cara).isReadable()) m_foto = QUrl::fromLocalFile(cara);
        m_fondo = QUrl::fromLocalFile("/usr/local/share/tahoe/fondo.png");
        if (m_prueba) return;
        connect(&m_s, &QLocalSocket::connected, this, [this] { m_unido = true; enviar([](QDataStream &d) { d << quint32(0); }); });
        connect(&m_s, &QLocalSocket::disconnected, this, [] { QCoreApplication::exit(0); }); // el demonio cierra al terminar
        connect(&m_s, &QLocalSocket::readyRead, this, &Enlace::leer);
        m_s.connectToServer(qEnvironmentVariable("SDDM_SOCKET"));
        QTimer::singleShot(4000, this, [this] { if (!m_unido) { qCritical("sin conexión con plasmalogin"); QCoreApplication::exit(4); } });
    }
    bool listo() const { return !m_usuario.isEmpty(); }

    Q_INVOKABLE void entrar(const QString &clave)
    {
        if (m_prueba) { QTimer::singleShot(900, this, [this, clave] { clave == "bien" ? Q_EMIT dentro() : Q_EMIT fallo(); }); return; }
        enviar([&](QDataStream &d) { d << quint32(1) << m_usuario << clave << quint32(1) << sesion(); });
    }
    Q_INVOKABLE void energia(const QString &que)
    {
        const char *m = que == "reposo" ? "Suspend" : que == "reiniciar" ? "Reboot" : "PowerOff";
        if (m_prueba) { qInfo("orden: %s", m); return; }
        auto c = QDBusMessage::createMethodCall("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", m);
        c << false;
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(c), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] { if (w->isError()) Q_EMIT mensaje(w->error().message()); w->deleteLater(); });
    }
    Q_INVOKABLE void usarKde() { QCoreApplication::exit(3); }

    void mirarBateria()
    {
        auto pedir = [this](const QString &p, auto hacer) {
            auto c = QDBusMessage::createMethodCall("org.freedesktop.UPower", "/org/freedesktop/UPower/devices/DisplayDevice", "org.freedesktop.DBus.Properties", "Get");
            c << QStringLiteral("org.freedesktop.UPower.Device") << p;
            auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(c), this);
            connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, hacer] {
                const auto r = w->reply();
                if (r.type() == QDBusMessage::ReplyMessage) { hacer(r.arguments().value(0).value<QDBusVariant>().variant()); Q_EMIT bateriaCambia(); }
                w->deleteLater();
            });
        };
        pedir("Percentage", [this](const QVariant &v) { m_bateria = qRound(v.toDouble()); });
        pedir("State", [this](const QVariant &v) { const uint e = v.toUInt(); m_cargando = e == 1 || e == 4 || e == 5; });
    }
Q_SIGNALS:
    void bateriaCambia();
    void fallo();
    void dentro();
    void mensaje(const QString &t);

private:
    template<class F> void enviar(F f)
    {
        QByteArray b;
        { QDataStream d(&b, QIODevice::WriteOnly); f(d); }
        m_s.write(b);
        m_s.flush();
    }
    void leer()
    {
        QDataStream d(&m_s);
        while (m_s.bytesAvailable()) {
            d.startTransaction();
            quint32 q; QString t;
            d >> q;
            if (q == 2) d >> t;
            if (!d.commitTransaction()) return; // aún no ha llegado entero
            if (q == 0) { recordar(); Q_EMIT dentro(); }
            else if (q == 1) Q_EMIT fallo();
            else if (q == 2) Q_EMIT mensaje(t);
        }
    }
    void recordar()
    {
        QDir().mkpath(QDir::homePath() + "/.local/state");
        QSettings(QDir::homePath() + "/.local/state/tahoe-acceso.conf", QSettings::IniFormat).setValue("usuario", m_usuario);
    }
    static QString sesion() { return QStringLiteral("plasma.desktop"); }

    bool m_prueba, m_unido = false, m_cargando = false;
    int m_bateria = -1;
    QString m_usuario, m_nombre;
    QUrl m_foto, m_fondo;
    QLocalSocket m_s;
};

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QCommandLineParser p;
    p.addOption({"prueba", "Sin conexión: la contraseña «bien» vale"});
    p.process(app);
    app.setQuitOnLastWindowClosed(false);
    Enlace enlace(p.isSet("prueba"));
    if (!enlace.listo()) { qCritical("no hay usuarios"); return 5; }
    enlace.mirarBateria();
    QTimer cada;
    QObject::connect(&cada, &QTimer::timeout, &enlace, &Enlace::mirarBateria);
    cada.start(30000);

    QQmlEngine motor;
    motor.rootContext()->setContextProperty("acceso", &enlace);
    auto abrir = [&](QScreen *s) {
        if (s->geometry().isNull()) return true;
        auto *v = new QQuickView(&motor, nullptr);
        v->setScreen(s);
        v->setColor(Qt::black);
        v->setGeometry(s->geometry());
        if (auto *l = LayerShellQt::Window::get(v)) {
            l->setScope("plasma-login-greeter");
            l->setLayer(LayerShellQt::Window::LayerTop);
            l->setExclusiveZone(-1);
            l->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityExclusive);
            l->setScreen(s);
        }
        v->setResizeMode(QQuickView::SizeRootObjectToView);
        v->loadFromModule("TahoeAcceso", "Inicio");
        if (v->status() != QQuickView::Ready) { for (const auto &e : v->errors()) qCritical() << e; return false; }
        QObject::connect(&app, &QGuiApplication::screenRemoved, v, [v](QScreen *q) { if (q == v->screen()) v->deleteLater(); });
        v->show();
        return true;
    };
    for (QScreen *s : app.screens()) if (!abrir(s)) return 6;
    QObject::connect(&app, &QGuiApplication::screenAdded, &app, abrir);
    return app.exec();
}
#include "main.moc"
