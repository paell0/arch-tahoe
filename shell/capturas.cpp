#include "capturas.h"
#include <KSystemClipboard>
#include <QBuffer>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusUnixFileDescriptor>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QPointer>
#include <QProcess>
#include <QQmlEngine>
#include <QScreen>
#include <QStandardPaths>
#include <QThreadPool>
#include <QUrl>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>

// En memoria (/run/user), así que ni se escribe en el disco ni sobrevive al apagado
static QDir sitio()
{
    const QDir d(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + QStringLiteral("/tahoe-capturas"));
    d.mkpath(QStringLiteral("."));
    return d;
}

Capturas::Capturas(QObject *padre) : QObject(padre) {}

void Capturas::empezar(bool entera)
{
    if (m_faltan || m_lista) return;
    m_entera = entera;
    m_fotos.clear();
    QList<QScreen *> l = QGuiApplication::screens();
    if (entera) l = l.mid(0, 1); // cuál, lo decide KWin: en Wayland aquí no se sabe dónde está el ratón
    for (auto *s : l) {
        int t[2];
        if (::pipe2(t, O_CLOEXEC) < 0) continue;
        ++m_faltan;
        const QString nombre = s->name();
        const qreal escala = s->devicePixelRatio();
        auto m = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/org/kde/KWin/ScreenShot2"), QStringLiteral("org.kde.KWin.ScreenShot2"), entera ? QStringLiteral("CaptureActiveScreen") : QStringLiteral("CaptureScreen"));
        if (!entera) m << nombre;
        m << QVariantMap{{"native-resolution", true}, {"include-cursor", false}} << QVariant::fromValue(QDBusUnixFileDescriptor(t[1]));
        ::close(t[1]); // el mensaje lleva su copia
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m, 5000), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, nombre, escala, f = t[0]] {
            w->deleteLater();
            const QDBusPendingReply<QVariantMap> r = *w;
            if (r.isError()) {
                ::close(f);
                qWarning("capturas: %s", qPrintable(r.error().message()));
                if (--m_faltan == 0) lista();
                return;
            }
            const auto d = r.value();
            const int an = d["width"].toInt(), al = d["height"].toInt(), paso = d["stride"].toInt(), formato = d["format"].toInt();
            QThreadPool::globalInstance()->start([this, f, an, al, paso, formato, nombre, escala] {
                QImage i;
                if (an > 0 && al > 0 && an < 32768 && al < 32768 && formato > QImage::Format_Invalid && formato < QImage::NImageFormats) i = QImage(an, al, QImage::Format(formato));
                qint64 lleva = 0;
                const qint64 total = i.isNull() || paso != i.bytesPerLine() ? -1 : i.sizeInBytes();
                while (lleva < total) {
                    pollfd p{f, POLLIN, 0};
                    if (::poll(&p, 1, 3000) <= 0) break;
                    const auto n = ::read(f, i.bits() + lleva, total - lleva);
                    if (n <= 0) break;
                    lleva += n;
                }
                ::close(f);
                if (lleva != total) i = QImage();
                i.setDevicePixelRatio(1);
                QMetaObject::invokeMethod(this, [this, i, nombre, escala] {
                    if (!i.isNull()) { m_fotos[nombre] = i; m_fotos[nombre].setText(QStringLiteral("escala"), QString::number(escala)); }
                    if (--m_faltan == 0) lista();
                });
            });
        });
    }
}
void Capturas::lista()
{
    if (m_fotos.isEmpty()) { Q_EMIT fallo(QStringLiteral("No se ha podido capturar la pantalla")); return; }
    m_lista = true;
    ++m_vez;
    if (m_entera) recortar(m_fotos.firstKey(), {});
    else Q_EMIT cambio();
}
QScreen *Capturas::pantalla(const QString &nombre) const
{
    for (auto *s : QGuiApplication::screens()) if (s->name() == nombre) { QQmlEngine::setObjectOwnership(s, QQmlEngine::CppOwnership); return s; }
    return nullptr;
}
void Capturas::colocar(QQuickWindow *w, const QString &nombre) const
{
    if (auto *s = pantalla(nombre); s && w) { w->setScreen(s); w->setGeometry(s->geometry()); }
}
void Capturas::cancelar()
{
    m_lista = false;
    m_fotos.clear();
    Q_EMIT cambio();
}
void Capturas::recortar(const QString &pantalla, const QRectF &zona)
{
    QImage i = m_fotos.value(pantalla);
    const qreal e = qMax(.5, i.text(QStringLiteral("escala")).toDouble());
    cancelar();
    if (!zona.isEmpty()) {
        const QPoint a(qRound(zona.left() * e), qRound(zona.top() * e)), b(qRound(zona.right() * e), qRound(zona.bottom() * e));
        i = i.copy(QRect(a, QSize(b.x() - a.x(), b.y() - a.y())).intersected(i.rect()));
    }
    if (i.isNull()) return;
    QThreadPool::globalInstance()->start([this, i = i.convertToFormat(QImage::Format_RGB32)] {
        QByteArray png;
        QBuffer b(&png);
        b.open(QIODevice::WriteOnly);
        QImage limpia = i;
        limpia.setText(QStringLiteral("escala"), QString());
        limpia.save(&b, "PNG", 80);
        const QDir d = sitio();
        const auto viejas = d.entryInfoList({"*.png"}, QDir::Files, QDir::Time);
        for (int n = 7; n < viejas.size(); ++n) QFile::remove(viejas[n].filePath());
        const QString ruta = d.filePath(QStringLiteral("Captura %1.png").arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd 'a las' HH.mm.ss"))));
        QFile f(ruta);
        const bool bien = f.open(QIODevice::WriteOnly) && f.write(png) == png.size();
        f.close();
        QMetaObject::invokeMethod(this, [this, ruta, bien, t = i.size()] {
            if (!bien) { Q_EMIT fallo(QStringLiteral("No se ha podido hacer la captura")); return; }
            m_ultima = {{"archivo", ruta}, {"ancho", t.width()}, {"alto", t.height()}};
            copiar();
            Q_EMIT hecha();
        });
    });
}
void Capturas::copiar()
{
    QFile f(m_ultima["archivo"].toString());
    if (!f.open(QIODevice::ReadOnly)) return;
    auto *m = new QMimeData;
    m->setData(QStringLiteral("image/png"), f.readAll());
    KSystemClipboard::instance()->setMimeData(m, QClipboard::Clipboard);
}
QString Capturas::guardar()
{
    const QString de = m_ultima["archivo"].toString();
    const QDir d(QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + QStringLiteral("/Capturas"));
    d.mkpath(QStringLiteral("."));
    const QFileInfo n(de);
    QString a = d.filePath(n.fileName());
    for (int i = 2; QFile::exists(a); ++i) a = d.filePath(QStringLiteral("%1 (%2).png").arg(n.completeBaseName()).arg(i));
    if (!QFile::copy(de, a)) { Q_EMIT fallo(QStringLiteral("No se ha podido guardar la captura")); return {}; }
    return a;
}
void Capturas::editar() { QProcess::startDetached(QStringLiteral("spectacle"), {QStringLiteral("--edit-existing"), m_ultima["archivo"].toString()}); }
void Capturas::enCarpeta(const QString &archivo)
{
    auto m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("/org/freedesktop/FileManager1"), QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    m << QStringList{QUrl::fromLocalFile(archivo).toString()} << QString();
    QDBusConnection::sessionBus().asyncCall(m);
}
