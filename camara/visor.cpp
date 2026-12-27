#include "visor.h"
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QCameraDevice>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMediaFormat>
#include <QPainter>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QtConcurrentRun>
#include <algorithm>
#include <cstring>
#include <fcntl.h>
#include <linux/videodev2.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

static const QString O = QStringLiteral("/Camara");

// Ajustes de V4L2 con los nombres que usa la interfaz. Los de modo son «continuous» o «manual»
struct Ajuste { const char *clave; uint32_t id; bool modo; };
static constexpr Ajuste AJUSTES[] = {
    {"exposureMode", V4L2_CID_EXPOSURE_AUTO, true}, {"whiteBalanceMode", V4L2_CID_AUTO_WHITE_BALANCE, true}, {"focusMode", V4L2_CID_FOCUS_AUTO, true},
    {"brightness", V4L2_CID_BRIGHTNESS, false}, {"contrast", V4L2_CID_CONTRAST, false}, {"saturation", V4L2_CID_SATURATION, false}, {"sharpness", V4L2_CID_SHARPNESS, false},
    {"exposureTime", V4L2_CID_EXPOSURE_ABSOLUTE, false}, {"colorTemperature", V4L2_CID_WHITE_BALANCE_TEMPERATURE, false}, {"focusDistance", V4L2_CID_FOCUS_ABSOLUTE, false}};
// La exposición es un menú (1 = manual; el automático es 3 en casi todas y 0 en algunas); los demás modos, un sí o no
static int valorModo(int fd, uint32_t id, bool automatico)
{
    if (id != V4L2_CID_EXPOSURE_AUTO) return automatico;
    if (!automatico) return V4L2_EXPOSURE_MANUAL;
    v4l2_querymenu m{};
    m.id = id;
    m.index = V4L2_EXPOSURE_APERTURE_PRIORITY;
    return ioctl(fd, VIDIOC_QUERYMENU, &m) == 0 ? V4L2_EXPOSURE_APERTURE_PRIORITY : V4L2_EXPOSURE_AUTO;
}

static QString archivo(QStandardPaths::StandardLocation donde, const char *clase, const char *ext)
{
    const QDir d(QStandardPaths::writableLocation(donde) + "/Cámara");
    d.mkpath(".");
    const QString base = QStringLiteral("%1 %2").arg(QString::fromUtf8(clase), QDateTime::currentDateTime().toString("yyyy-MM-dd 'a las' HH.mm.ss"));
    QString n = base + ext;
    for (int i = 2; d.exists(n); ++i) n = QStringLiteral("%1 (%2)%3").arg(base).arg(i).arg(QLatin1String(ext));
    return d.filePath(n);
}

Visor::Visor(QObject *padre) : QObject(padre)
{
    m_toma.setVideoSink(&m_llega);
    connect(&m_llega, &QVideoSink::videoFrameChanged, this, [this](const QVideoFrame &f) {
        if (!m_camara || !f.isValid()) return;
        if (!m_info["encendida"].toBool()) { m_info["encendida"] = true; m_info.remove("error"); Q_EMIT infoChanged(); }
        imagen(retocar(f));
    });
    connect(&m_equipos, &QMediaDevices::videoInputsChanged, this, &Visor::decidir);
    if (QFile f(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/tahoe/camara-externa"); qEnvironmentVariableIsEmpty("TAHOE_CAMARA") && f.open(QIODevice::ReadOnly))
        m_externa = QString::fromUtf8(f.readLine(256)).trimmed();
    static const QRegularExpression nombre(QStringLiteral("^[A-Za-z_][A-Za-z0-9_]*(\\.[A-Za-z_][A-Za-z0-9_]*)+$"));
    if (nombre.match(m_externa).hasMatch()) {
        auto b = QDBusConnection::sessionBus();
        b.connect(m_externa, O, m_externa + ".Camara", "Cambia", this, SLOT(cambia(QString)));
        auto *v = new QDBusServiceWatcher(m_externa, b, QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(v, &QDBusServiceWatcher::serviceUnregistered, this, [this] { cambia("{}"); });
        connect(v, &QDBusServiceWatcher::serviceRegistered, this, &Visor::preguntar);
        preguntar();
    } else {
        m_externa.clear();
        QTimer::singleShot(0, this, &Visor::decidir);
    }
    m_sesion.setVideoFrameInput(&m_entrada);
    m_sesion.setRecorder(&m_grabador);
    QMediaFormat f(QMediaFormat::MPEG4);
    f.setVideoCodec(QMediaFormat::VideoCodec::H264);
    f.setAudioCodec(QMediaFormat::AudioCodec::AAC);
    m_grabador.setMediaFormat(f);
    m_grabador.setQuality(QMediaRecorder::HighQuality);
    connect(&m_grabador, &QMediaRecorder::recorderStateChanged, this, [this] {
        Q_EMIT grabandoChanged();
        if (!grabando() && m_grabador.error() == QMediaRecorder::NoError) { m_ultima = m_grabador.actualLocation(); Q_EMIT ultimaChanged(); }
    });
    connect(&m_grabador, &QMediaRecorder::durationChanged, this, &Visor::segundosChanged);
    connect(&m_grabador, &QMediaRecorder::errorOccurred, this, [this](auto, const QString &t) { Q_EMIT fallo("No se ha podido grabar: " + t); });
}
Visor::~Visor() { leer(false); soltar(); }

void Visor::preguntar()
{
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(m_externa, O, m_externa + ".Camara", "Estado")), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] { const QDBusPendingReply<QString> r = *w; cambia(r.isValid() ? r.value() : "{}"); w->deleteLater(); });
}
void Visor::cambia(const QString &json)
{
    m_ext = QJsonDocument::fromJson(json.toUtf8()).object().toVariantMap();
    decidir();
}
// La prestada mientras esté conectada; si no, la del equipo
void Visor::decidir()
{
    if (m_ext["conectada"].toBool()) {
        if (m_camara) { if (grabando()) parar(); soltar(); }
        m_info = m_ext;
        leer(true);
        Q_EMIT infoChanged();
        return;
    }
    if (m_hilo) { if (grabando()) parar(); leer(false); } // lo grabado hasta aquí se conserva
    const QByteArray pedida = qgetenv("TAHOE_CAMARA"); // por ejemplo /dev/video2
    QCameraDevice c = pedida.isEmpty() ? QMediaDevices::defaultVideoInput() : QCameraDevice();
    const auto todas = QMediaDevices::videoInputs();
    for (const auto &x : todas) if (x.id() == pedida || (m_camara && pedida.isEmpty() && x == m_camara->cameraDevice())) c = x; // la que ya está en marcha no se cambia
    if (m_camara && !c.isNull() && c == m_camara->cameraDevice()) return;
    if (grabando()) parar();
    soltar();
    m_info = {};
    if (!c.isNull()) {
        // La imagen más grande que vaya fluida, sin pasar de 1080p
        QCameraFormat mejor;
        const auto nota = [](const QCameraFormat &f) { const auto r = f.resolution(); return std::tuple(f.maxFrameRate() >= 24 && r.width() <= 1920, r.width() * r.height(), std::min(f.maxFrameRate(), 30.f)); };
        const auto formatos = c.videoFormats();
        for (const auto &f : formatos) if (mejor.isNull() || nota(f) > nota(mejor)) mejor = f;
        m_camara = new QCamera(c, this);
        if (!mejor.isNull()) m_camara->setCameraFormat(mejor);
        connect(m_camara, &QCamera::errorOccurred, this, [this](QCamera::Error e, const QString &t) {
            if (e == QCamera::NoError) return;
            m_info["encendida"] = false; m_info["error"] = t;
            Q_EMIT infoChanged();
        });
        m_info = {{"conectada", true}, {"encendida", false}, {"propia", true}};
        m_fd = ::open(c.id().constData(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
        leerAjustes();
        m_toma.setCamera(m_camara);
        m_camara->start();
    }
    Q_EMIT infoChanged();
}
void Visor::soltar()
{
    if (m_camara) { m_camara->stop(); m_toma.setCamera(nullptr); delete m_camara; m_camara = nullptr; m_actual = {}; }
    if (m_fd >= 0) { ::close(m_fd); m_fd = -1; }
}
void Visor::leerAjustes()
{
    QVariantMap capaz, valores, fabrica;
    for (const auto &a : AJUSTES) {
        v4l2_queryctrl q{};
        q.id = a.id;
        v4l2_control c{a.id, 0};
        if (m_fd < 0 || ioctl(m_fd, VIDIOC_QUERYCTRL, &q) < 0 || (q.flags & V4L2_CTRL_FLAG_DISABLED) || ioctl(m_fd, VIDIOC_G_CTRL, &c) < 0) continue;
        if (a.modo) {
            const auto dice = [&](int v) { return v == valorModo(m_fd, a.id, false) ? "manual" : "continuous"; };
            capaz[a.clave] = QStringList{"continuous", "manual"}; valores[a.clave] = dice(c.value); fabrica[a.clave] = dice(q.default_value);
        } else {
            capaz[a.clave] = QVariantMap{{"min", q.minimum}, {"max", q.maximum}, {"step", std::max(1, q.step)}}; valores[a.clave] = c.value; fabrica[a.clave] = q.default_value;
        }
    }
    m_info["capacidades"] = capaz; m_info["valores"] = valores; m_info["fabrica"] = fabrica;
    m_info["local"] = QVariantMap{{"zoom", m_zoom}, {"x", m_x}, {"y", m_y}, {"byn", m_byn}};
}
void Visor::ajustarPropia(const QVariantMap &pide)
{
    QVariantMap v = pide;
    if (v.value("restablecer").toBool()) { v = m_info["fabrica"].toMap(); m_zoom = 1; m_x = m_y = .5; m_byn = false; }
    if (v.contains("zoom")) m_zoom = std::clamp(v["zoom"].toDouble(), 1., 4.);
    if (v.contains("x")) m_x = std::clamp(v["x"].toDouble(), 0., 1.);
    if (v.contains("y")) m_y = std::clamp(v["y"].toDouble(), 0., 1.);
    if (v.contains("byn")) m_byn = v["byn"].toBool();
    for (const auto &a : AJUSTES) { // primero los modos: con el automático puesto, la cámara rechaza el valor a mano
        if (m_fd < 0 || !v.contains(a.clave)) continue;
        v4l2_control c{a.id, a.modo ? valorModo(m_fd, a.id, v[a.clave].toString() != "manual") : v[a.clave].toInt()};
        ioctl(m_fd, VIDIOC_S_CTRL, &c);
    }
    leerAjustes();
    Q_EMIT infoChanged();
}
// Zoom y blanco y negro. Al grabar se pasa siempre por aquí: el tamaño y el formato no pueden cambiar a mitad del vídeo
QVideoFrame Visor::retocar(const QVideoFrame &f) const
{
    if (m_zoom <= 1 && !m_byn && !grabando()) return f;
    QImage e = f.toImage();
    if (e.isNull()) return f;
    if (m_zoom > 1) {
        const QSizeF t = QSizeF(e.size()) / m_zoom;
        QImage s(e.size(), QImage::Format_RGB32);
        QPainter p(&s);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        p.drawImage(QRectF(s.rect()), e, QRectF(QPointF((e.width() - t.width()) * m_x, (e.height() - t.height()) * m_y), t));
        p.end();
        e = s;
    }
    if (m_byn) e = e.convertToFormat(QImage::Format_Grayscale8);
    return QVideoFrame(e.convertToFormat(QImage::Format_RGB32));
}
void Visor::ajustar(const QVariantMap &v)
{
    if (m_camara) { ajustarPropia(v); return; }
    if (m_externa.isEmpty()) return;
    auto m = QDBusMessage::createMethodCall(m_externa, O, m_externa + ".Camara", "Ajustar");
    m << QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(v)).toJson(QJsonDocument::Compact));
    QDBusConnection::sessionBus().asyncCall(m);
}

// La cámara prestada: quien la presta la tiene encendida mientras el dispositivo esté abierto
void Visor::leer(bool si)
{
    if (si == bool(m_hilo)) return;
    if (!si) {
        m_sigue = false;
        m_hilo->wait();
        delete m_hilo;
        m_hilo = nullptr;
        m_actual = {};
        return;
    }
    m_sigue = true;
    m_hilo = QThread::create([this, ruta = m_info["dispositivo"].toString().toUtf8()] {
        const int fd = ::open(ruta.constData(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
        v4l2_format f{};
        f.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
        if (fd < 0 || ioctl(fd, VIDIOC_G_FMT, &f) < 0 || f.fmt.pix.pixelformat != V4L2_PIX_FMT_YUYV) {
            if (fd >= 0) ::close(fd);
            QMetaObject::invokeMethod(this, [this] { Q_EMIT fallo("No se ha podido abrir la cámara."); });
            return;
        }
        const int w = f.fmt.pix.width, h = f.fmt.pix.height, paso = std::max<int>(w * 2, f.fmt.pix.bytesperline);
        v4l2_requestbuffers r{};
        r.count = 4;
        r.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
        r.memory = V4L2_MEMORY_MMAP;
        QList<std::pair<void *, size_t>> l;
        bool bien = ioctl(fd, VIDIOC_REQBUFS, &r) == 0;
        for (uint32_t i = 0; bien && i < r.count; ++i) {
            v4l2_buffer q{};
            q.index = i;
            q.type = r.type;
            q.memory = r.memory;
            bien = ioctl(fd, VIDIOC_QUERYBUF, &q) == 0;
            void *m = bien ? mmap(nullptr, q.length, PROT_READ, MAP_SHARED, fd, q.m.offset) : MAP_FAILED;
            bien = m != MAP_FAILED;
            if (bien) { l.append({m, q.length}); bien = ioctl(fd, VIDIOC_QBUF, &q) == 0; }
        }
        int tipo = r.type;
        bien = bien && ioctl(fd, VIDIOC_STREAMON, &tipo) == 0;
        if (!bien) QMetaObject::invokeMethod(this, [this] { Q_EMIT fallo("La cámara no da imagen."); });
        while (m_sigue && bien) {
            pollfd p{fd, POLLIN, 0};
            if (poll(&p, 1, 300) <= 0) continue;
            v4l2_buffer q{};
            q.type = r.type;
            q.memory = r.memory;
            if (ioctl(fd, VIDIOC_DQBUF, &q) < 0) { QThread::msleep(5); continue; }
            QVideoFrameFormat clase(QSize(w, h), QVideoFrameFormat::Format_YUYV);
            clase.setStreamFrameRate(30);
            QVideoFrame v(clase);
            if (q.index < uint32_t(l.size()) && l[q.index].second >= size_t(paso) * h && v.map(QVideoFrame::WriteOnly)) {
                for (int y = 0; y < h; ++y) std::memcpy(v.bits(0) + qsizetype(y) * v.bytesPerLine(0), static_cast<const char *>(l[q.index].first) + qsizetype(y) * paso, w * 2);
                v.unmap();
                QMetaObject::invokeMethod(this, [this, v] { imagen(v); });
            }
            ioctl(fd, VIDIOC_QBUF, &q);
        }
        ioctl(fd, VIDIOC_STREAMOFF, &tipo);
        for (const auto &m : l) munmap(m.first, m.second);
        ::close(fd);
    });
    m_hilo->start();
}
void Visor::imagen(const QVideoFrame &f)
{
    m_actual = f;
    if (m_pantalla) m_pantalla->setVideoFrame(f);
    if (!grabando()) return;
    QVideoFrame g = f;
    g.setStartTime(m_reloj.nsecsElapsed() / 1000);
    g.setEndTime(g.startTime() + 33333);
    m_entrada.sendVideoFrame(g);
}

void Visor::foto()
{
    if (!m_actual.isValid() || !m_info["encendida"].toBool()) return;
    const QString n = archivo(QStandardPaths::PicturesLocation, "Foto", ".jpg");
    (void)QtConcurrent::run([this, f = m_actual, n] {
        const bool bien = f.toImage().save(n, "JPG", 94);
        QMetaObject::invokeMethod(this, [this, bien, n] { if (bien) { m_ultima = QUrl::fromLocalFile(n); Q_EMIT ultimaChanged(); } else Q_EMIT fallo("No se ha podido guardar la foto."); });
    });
}
void Visor::grabar(bool micro)
{
    if (grabando() || !m_info["encendida"].toBool()) return;
    m_sesion.setAudioInput(micro ? &m_micro : nullptr);
    m_grabador.setOutputLocation(QUrl::fromLocalFile(archivo(QStandardPaths::MoviesLocation, "Vídeo", ".mp4")));
    m_reloj.start();
    m_grabador.record();
}
void Visor::abrir() { if (!m_ultima.isEmpty()) QDesktopServices::openUrl(m_ultima); }
