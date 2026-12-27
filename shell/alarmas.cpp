#include "alarmas.h"
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QScreen>
#include <QSocketNotifier>
#include <QStandardPaths>
#include <QUuid>
#include <algorithm>
#include <ctime>
#include <sys/timerfd.h>
#include <unistd.h>

// Solo para las pruebas: TAHOE_PRUEBAS_ALARMA=6 deja «diez minutos» en seis segundos
static const int Prueba = qEnvironmentVariableIntValue("TAHOE_PRUEBAS_ALARMA");
static constexpr int Tarde = 600;      // pasado este tiempo ya no se toca: se avisa de que se ha perdido
static const int Duracion = Prueba ? Prueba : 600;   // si nadie la para
static const int Pausa = Prueba ? Prueba : 540;      // posponer
static qint64 ahora() { return QDateTime::currentSecsSinceEpoch(); }
static constexpr int Vela = 90;        // tan cerca de la hora ya no se deja dormir: el reloj no llega a tiempo de despertarlo
static constexpr double Minimo = .7;   // volumen mínimo para que se oiga, también con la tapa cerrada
static QString hhmm(int m) { return QStringLiteral("%1:%2").arg(m / 60, 2, 10, QLatin1Char('0')).arg(m % 60, 2, 10, QLatin1Char('0')); }
static QString conf() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/tahoe/alarmas.json"; }
static QDBusInterface logind() { return QDBusInterface("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", QDBusConnection::systemBus()); }

Alarmas::Alarmas(QObject *padre) : QObject(padre)
{
    QFile f(conf());
    if (f.open(QIODevice::ReadOnly)) {
        const auto o = QJsonDocument::fromJson(f.readAll()).object();
        for (const auto &v : o["alarmas"].toArray()) {
            const auto a = v.toObject();
            m_lista << Alarma{a["id"].toString(), a["etiqueta"].toString(), std::clamp(a["minuto"].toInt(), 0, 1439), a["dias"].toInt() & 127, a["activa"].toBool(), qint64(a["cuando"].toDouble())};
        }
        m_pospuesta = o["pospuesta"].toObject().toVariantMap();
    }
    // Reloj de pared: salta en hora aunque se cambie la hora del sistema o se vuelva de la suspensión
    m_reloj = timerfd_create(CLOCK_REALTIME, TFD_CLOEXEC | TFD_NONBLOCK);
    m_aviso = new QSocketNotifier(m_reloj, QSocketNotifier::Read, this);
    connect(m_aviso, &QSocketNotifier::activated, this, [this] { quint64 n; [[maybe_unused]] const auto r = read(m_reloj, &n, sizeof n); mirar(); });
    m_tope.setSingleShot(true);
    connect(&m_tope, &QTimer::timeout, this, [this] { callar(true); });
    connect(&m_repaso, &QTimer::timeout, this, [this] { // por si cambia la zona horaria
        tzset();
        for (auto &a : m_lista) if (a.activa && a.dias && a.cuando > ahora()) a.cuando = siguiente(a, ahora());
        armar();
    });
    m_repaso.start(600000);
    m_vela.setSingleShot(true);
    connect(&m_vela, &QTimer::timeout, this, &Alarmas::velar);
    m_reintento.setInterval(700);
    connect(&m_reintento, &QTimer::timeout, this, &Alarmas::velar);
    QDBusConnection::systemBus().connect("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PrepareForSleep", this, SLOT(dormir(bool)));
    QTimer::singleShot(4000, this, &Alarmas::mirar); // da tiempo a que el servidor de avisos esté listo
}

Alarmas::~Alarmas()
{
    if (!m_sonando.isEmpty()) callar(false); // devuelve el volumen
    if (m_despertador) { m_despertador->disconnect(this); m_despertador->kill(); m_despertador->waitForFinished(500); }
    if (m_reloj >= 0) close(m_reloj);
}

qint64 Alarmas::siguiente(const Alarma &a, qint64 tras)
{
    const QDate hoy = QDateTime::fromSecsSinceEpoch(tras).date();
    for (int i = 0; i < 9; ++i) {
        const QDate d = hoy.addDays(i);
        if (a.dias && !(a.dias >> (d.dayOfWeek() - 1) & 1)) continue;
        if (const qint64 t = QDateTime(d, QTime(a.minuto / 60, a.minuto % 60)).toSecsSinceEpoch(); t > tras) return t;
    }
    return 0;
}

QVariantList Alarmas::lista() const
{
    auto o = m_lista;
    std::stable_sort(o.begin(), o.end(), [](const Alarma &a, const Alarma &b) { return a.minuto < b.minuto; });
    QVariantList l;
    for (const auto &a : o) l << QVariantMap{{"id", a.id}, {"hora", hhmm(a.minuto)}, {"dias", a.dias}, {"etiqueta", a.etiqueta}, {"activa", a.activa}, {"cuando", a.cuando}};
    return l;
}

qint64 Alarmas::proxima() const
{
    qint64 t = m_pospuesta["cuando"].toLongLong();
    for (const auto &a : m_lista) if (a.activa && a.cuando && (!t || a.cuando < t)) t = a.cuando;
    return t;
}

void Alarmas::escribir()
{
    QJsonArray l;
    for (const auto &a : m_lista) l << QJsonObject{{"id", a.id}, {"etiqueta", a.etiqueta}, {"minuto", a.minuto}, {"dias", a.dias}, {"activa", a.activa}, {"cuando", double(a.cuando)}};
    QDir().mkpath(QFileInfo(conf()).path());
    QSaveFile f(conf());
    if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(QJsonObject{{"alarmas", l}, {"pospuesta", QJsonObject::fromVariantMap(m_pospuesta)}}).toJson()); f.commit(); }
    armar();
    Q_EMIT cambiado();
}

void Alarmas::armar()
{
    const qint64 t = proxima();
    const itimerspec s{{0, 0}, {time_t(t), 0}}; // 0 lo desarma; si ya ha pasado, salta enseguida
    timerfd_settime(m_reloj, TFD_TIMER_ABSTIME, &s, nullptr);
    velar();
    if (t == m_despertadorHora && (!t || m_despertador)) return;
    m_despertadorHora = t;
    if (m_despertador) { auto *p = m_despertador; m_despertador = nullptr; p->disconnect(this); connect(p, &QProcess::finished, p, &QObject::deleteLater); p->kill(); }
    static const QString util = QStringLiteral("/usr/local/bin/tahoe-despertar");
    if (!t || t <= ahora() || !QFileInfo(util).isExecutable()) return;
    m_despertador = new QProcess(this);
    connect(m_despertador, &QProcess::finished, this, [this] { m_despertador->deleteLater(); m_despertador = nullptr; });
    m_despertador->start(util, {QString::number(t)});
}

void Alarmas::guardar(const QString &id, int hora, int minuto, int dias, const QString &etiqueta)
{
    Alarma n{id, etiqueta.simplified().left(80), std::clamp(hora, 0, 23) * 60 + std::clamp(minuto, 0, 59), dias & 127};
    n.cuando = siguiente(n, ahora());
    const auto i = std::find_if(m_lista.begin(), m_lista.end(), [&](const Alarma &a) { return a.id == id; });
    if (i != m_lista.end()) *i = n;
    else { n.id = QUuid::createUuid().toString(QUuid::Id128); m_lista << n; }
    escribir();
}
void Alarmas::activar(const QString &id, bool si)
{
    for (auto &a : m_lista) if (a.id == id) { a.activa = si; a.cuando = si ? siguiente(a, ahora()) : 0; }
    escribir();
}
void Alarmas::borrar(const QString &id) { m_lista.removeIf([&](const Alarma &a) { return a.id == id; }); escribir(); }
void Alarmas::olvidarPospuesta() { m_pospuesta.clear(); escribir(); }
static void encender()
{
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", "wakeup"));
}
// KWin deja la pantalla apagada al despertar hasta que se toca algo, y la primera petición se pierde
// porque aún no está listo: se insiste hasta verla encendida.
static void insistir(QObject *o, int veces)
{
    const QDir d("/sys/class/drm");
    for (const auto &p : d.entryList({"card*-eDP-*"})) {
        QFile f(d.filePath(p + "/dpms"));
        if (f.open(QIODevice::ReadOnly) && f.readAll().trimmed() == "On") return;
    }
    encender();
    if (veces > 0) QTimer::singleShot(250, o, [o, veces] { insistir(o, veces - 1); });
}
void Alarmas::dormir(bool antes)
{
    if (antes) return;
    if (!logind().property("LidClosed").toBool()) insistir(this, 20);
    velar();
    mirar();
}

// Mientras suena, y desde poco antes, el portátil no se puede dormir: cerrar la tapa en ese momento la dejaría muda
void Alarmas::velar()
{
    const qint64 falta = proxima() ? proxima() - ahora() : -1;
    const bool hace = !m_sonando.isEmpty() || (falta >= 0 && falta <= Vela);
    m_vela.stop();
    if (!hace) {
        m_reintento.stop();
        m_sinDormir = QDBusUnixFileDescriptor();
        if (falta > Vela) m_vela.start(int(std::min<qint64>(falta - Vela, 86400)) * 1000);
        return;
    }
    if (!m_sinDormir.isValid()) {
        const QDBusReply<QDBusUnixFileDescriptor> r = logind().call("Inhibit", "sleep", "Tahoe", "Hay una alarma sonando o a punto de sonar", "block");
        if (r.isValid()) m_sinDormir = r.value();
    }
    // Al volver de la suspensión logind lo niega durante un instante: se insiste hasta tenerlo
    m_sinDormir.isValid() ? m_reintento.stop() : m_reintento.start();
}

// Lo que ya ha llegado a su hora: suena o, si es demasiado tarde, se avisa
void Alarmas::mirar()
{
    const qint64 t = ahora();
    bool algo = false;
    if (const qint64 c = m_pospuesta.value("cuando").toLongLong(); c && c <= t) {
        const auto p = m_pospuesta;
        m_pospuesta.clear();
        algo = true;
        t - c > Tarde ? perdida(p["hora"].toString(), p["etiqueta"].toString(), QStringLiteral("El portátil estaba apagado")) : tocar(p["hora"].toString(), p["etiqueta"].toString());
    }
    for (auto &a : m_lista) {
        if (!a.activa || !a.cuando || a.cuando > t) continue;
        algo = true;
        t - a.cuando > Tarde ? perdida(hhmm(a.minuto), a.etiqueta, QStringLiteral("El portátil estaba apagado")) : tocar(hhmm(a.minuto), a.etiqueta);
        if (a.dias) a.cuando = siguiente(a, t); else { a.activa = false; a.cuando = 0; }
    }
    if (algo) escribir(); else armar();
}

static QString orden(const QString &p, const QStringList &a)
{
    QProcess q;
    q.start(p, a);
    q.waitForFinished(1000);
    return QString::fromUtf8(q.readAllStandardOutput());
}
static const QString Salida = QStringLiteral("@DEFAULT_AUDIO_SINK@");

void Alarmas::tocar(const QString &hora, const QString &etiqueta)
{
    const bool ya = !m_sonando.isEmpty();
    if (ya) { // coincide con otra: una sola tarjeta
        QStringList e{m_sonando["etiqueta"].toString(), etiqueta};
        e.removeAll(QString());
        e.removeDuplicates();
        m_sonando = {{"hora", hora}, {"etiqueta", e.join(QStringLiteral(" · "))}};
        Q_EMIT suena();
        return;
    }
    m_sonando = {{"hora", hora}, {"etiqueta", etiqueta}};
    velar();
    // Que se encienda la pantalla
    encender();
    m_volAntes = m_volPuesto = -1;
    m_fuerza = .4;
    nota();
    m_tope.start(Duracion * 1000);
    Q_EMIT suena();
}

// Una alarma tiene que oírse: con el sonido quitado o bajo, se sube, y al parar se deja como estaba.
// Se mira en cada repetición: al despertar, los altavoces tardan un poco en volver.
void Alarmas::subir()
{
    if (m_volAntes >= 0) return;
    const QString v = orden("wpctl", {"get-volume", Salida}); // «Volume: 0.40 [MUTED]»
    bool bien = false;
    const double n = v.section(' ', 1, 1).trimmed().toDouble(&bien);
    const bool mudo = v.contains("[MUTED]");
    if (!bien || (n >= Minimo && !mudo)) return;
    m_volAntes = n;
    m_mudoAntes = mudo;
    m_volPuesto = std::max(n, Minimo);
    orden("wpctl", {"set-volume", Salida, QString::number(m_volPuesto, 'f', 2)});
    if (mudo) orden("wpctl", {"set-mute", Salida, "0"});
}

// El arpegio se repite, cada vez un poco más fuerte
void Alarmas::nota()
{
    subir();
    m_sonido = new QProcess(this);
    auto *p = m_sonido;
    const qint64 t0 = QDateTime::currentMSecsSinceEpoch();
    auto otra = [this, p, t0] {
        p->deleteLater();
        if (m_sonido != p) return;
        m_sonido = nullptr;
        m_fuerza = std::min(1., m_fuerza + .1);
        // Si no ha podido sonar, con calma: no hay que lanzar programas sin parar
        QTimer::singleShot(QDateTime::currentMSecsSinceEpoch() - t0 < 1500 ? 3000 : 0, this, [this] { if (!m_sonando.isEmpty() && !m_sonido) nota(); });
    };
    connect(p, &QProcess::finished, this, otra);
    connect(p, &QProcess::errorOccurred, this, [otra](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) otra(); });
    p->start("pw-play", {"--media-role", "Notification", "--volume", QString::number(m_fuerza, 'f', 2), QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/tahoe/alarma.wav"});
}

void Alarmas::callar(bool sola)
{
    if (m_sonando.isEmpty()) return;
    const auto s = m_sonando;
    m_sonando.clear();
    m_tope.stop();
    if (auto *p = m_sonido) { m_sonido = nullptr; p->kill(); }
    if (m_volAntes >= 0) { // solo si no lo ha tocado nadie mientras tanto
        const QString v = orden("wpctl", {"get-volume", Salida});
        if (std::abs(v.section(' ', 1, 1).trimmed().toDouble() - m_volPuesto) < .011 && !v.contains("[MUTED]")) {
            orden("wpctl", {"set-volume", Salida, QString::number(m_volAntes, 'f', 2)});
            if (m_mudoAntes) orden("wpctl", {"set-mute", Salida, "1"});
        }
        m_volAntes = -1;
    }
    velar();
    if (sola) perdida(s["hora"].toString(), s["etiqueta"].toString(), QStringLiteral("Ha sonado diez minutos"));
    // Nadie la ha parado y la tapa sigue cerrada: a dormir
    if (sola && !m_sinDormir.isValid() && logind().property("LidClosed").toBool()) {
        const auto p = QGuiApplication::screens();
        if (std::none_of(p.begin(), p.end(), [](QScreen *x) { return !x->name().startsWith("eDP"); })) logind().asyncCall("Suspend", false);
    }
    Q_EMIT suena();
}

void Alarmas::parar() { callar(false); }
void Alarmas::posponer()
{
    if (m_sonando.isEmpty()) return;
    m_pospuesta = m_sonando;
    m_pospuesta["cuando"] = ahora() + Pausa;
    callar(false);
    escribir();
}

void Alarmas::perdida(const QString &hora, const QString &etiqueta, const QString &porque)
{
    QProcess::startDetached("notify-send", {"-a", "Alarmas", "-i", "clock", "-u", "critical", "--", "Alarma perdida: " + hora, (etiqueta.isEmpty() ? porque : etiqueta + "\n" + porque).toHtmlEscaped()});
}
