// Cámara de Tahoe: vista previa, fotos, vídeo y ajustes de la cámara del equipo
#include <KDBusService>
#include <QFont>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
int main(int c, char **v)
{
    QGuiApplication a(c, v);
    a.setApplicationName("tahoe-camara");
    a.setOrganizationName("tahoe");
    a.setOrganizationDomain("tahoe.org");
    a.setApplicationDisplayName("Cámara");
    a.setDesktopFileName("org.tahoe.camara");
    a.setWindowIcon(QIcon::fromTheme("accessories-camera"));
    QFont f(QStringLiteral("Inter")); f.setPixelSize(13); a.setFont(f);
    KDBusService uno(KDBusService::Unique);
    QQmlApplicationEngine m;
    m.loadFromModule("Camara", "Ventana");
    if (m.rootObjects().isEmpty()) return 1;
    auto *w = qobject_cast<QQuickWindow *>(m.rootObjects().first());
    QObject::connect(&uno, &KDBusService::activateRequested, w, [w] { w->show(); w->raise(); w->requestActivate(); });
    return a.exec();
}
