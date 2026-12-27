// Finder de Tahoe
#include "archivos.h"
#include "carpeta.h"
#include <KDBusService>
#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDir>
#include <QFont>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickStyle>

// org.freedesktop.FileManager1: «mostrar en la carpeta» desde el navegador y otras aplicaciones
class Gestor : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.FileManager1")
public:
    explicit Gestor(Archivos *a) : QObject(a), m_a(a) {}
public Q_SLOTS:
    Q_SCRIPTABLE void ShowFolders(const QStringList &l, const QString &) { for (const auto &u : l) m_a->ventana(QUrl(u)); }
    Q_SCRIPTABLE void ShowItems(const QStringList &l, const QString &)
    {
        QMap<QUrl, QList<QUrl>> por;
        for (const auto &t : l) { const QUrl u(t); por[u.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash)] << u; }
        for (auto i = por.begin(); i != por.end(); ++i) m_a->ventana(i.key(), i.value());
    }
    Q_SCRIPTABLE void ShowItemProperties(const QStringList &l, const QString &) { QList<QUrl> u; for (const auto &t : l) u << QUrl(t); m_a->info(u); }
private:
    Archivos *m_a;
};

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    app.setApplicationName("tahoe-finder");
    app.setOrganizationName("tahoe");
    app.setOrganizationDomain("tahoe.org");
    app.setApplicationDisplayName("Finder");
    app.setDesktopFileName("org.tahoe.finder");
    app.setWindowIcon(QIcon::fromTheme("system-file-manager"));
    QFont f(QStringLiteral("Inter")); f.setPixelSize(13); app.setFont(f);
    KDBusService servicio(KDBusService::Unique);
    auto *archivos = new Archivos(&app);
    QDBusConnection::sessionBus().registerObject("/org/freedesktop/FileManager1", new Gestor(archivos), QDBusConnection::ExportScriptableSlots);
    QDBusConnection::sessionBus().registerService("org.freedesktop.FileManager1");

    QQmlEngine motor;
    motor.addImageProvider("mini", new Miniaturas);
    motor.rootContext()->setContextProperty("fs", archivos);
    QQmlComponent molde(&motor);
    molde.loadFromModule("Finder", "Ventana");
    if (molde.isError()) { qCritical() << molde.errors(); return 1; }
    auto nueva = [&](const QUrl &u, const QList<QUrl> &elegir = {}) {
        QObject *v = molde.createWithInitialProperties({{"inicio", u.isEmpty() ? archivos->casa() : u}, {"elegirAlAbrir", QVariant::fromValue(elegir)}});
        if (!v) { qCritical() << molde.errors(); return; }
        v->setParent(&app);
        if (auto *w = qobject_cast<QQuickWindow *>(v)) { w->requestActivate(); QObject::connect(w, &QWindow::visibleChanged, w, [w](bool si) { if (!si) w->deleteLater(); }); }
    };
    QObject::connect(archivos, &Archivos::pedirVentana, &app, nueva);
    auto atender = [&](const QStringList &args, const QString &dir) {
        QCommandLineParser p;
        const QCommandLineOption sel("select", "Muestra los archivos dentro de su carpeta"), ser("servicio", "Arranca sin ventana");
        p.addOptions({sel, ser});
        p.addPositionalArgument("urls", "Carpetas", "[urls...]");
        p.parse(args);
        if (p.isSet(ser)) return;
        QList<QUrl> l;
        for (const auto &t : p.positionalArguments()) l << QUrl::fromUserInput(t, dir, QUrl::AssumeLocalFile);
        if (l.isEmpty()) nueva({});
        for (const QUrl &u : l) p.isSet(sel) ? nueva(u.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash), {u}) : nueva(u);
    };
    QObject::connect(&servicio, &KDBusService::activateRequested, &app, atender);
    atender(app.arguments(), QDir::currentPath());
    return app.exec();
}
#include "main.moc"
