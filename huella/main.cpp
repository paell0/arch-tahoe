// Huella de Tahoe: registra y prueba dedos en el lector, con fprintd
#include <KDBusService>
#include <QFont>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
int main(int c, char **v)
{
    QGuiApplication a(c, v);
    a.setApplicationName("tahoe-huella");
    a.setOrganizationName("tahoe");
    a.setOrganizationDomain("tahoe.org");
    a.setApplicationDisplayName("Huella");
    a.setDesktopFileName("org.tahoe.huella");
    a.setWindowIcon(QIcon::fromTheme("fingerprint-gui"));
    QFont f(QStringLiteral("Inter")); f.setPixelSize(13); a.setFont(f);
    KDBusService uno(KDBusService::Unique);
    QQmlApplicationEngine m;
    m.loadFromModule("Huella", "Ventana");
    if (m.rootObjects().isEmpty()) return 1;
    auto *w = qobject_cast<QQuickWindow *>(m.rootObjects().first());
    QObject::connect(&uno, &KDBusService::activateRequested, w, [w] { w->show(); w->raise(); w->requestActivate(); });
    return a.exec();
}
