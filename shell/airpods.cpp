#include "airpods.h"
#include <QDBusArgument>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>
#include <QSaveFile>
#include <QSocketNotifier>
#include <QStandardPaths>
#include <algorithm>
#include <utility>
#include <bluetooth/bluetooth.h>
#include <bluetooth/l2cap.h>
#include <openssl/evp.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

using Interfaces = QMap<QString, QVariantMap>;
using Objetos = QMap<QDBusObjectPath, Interfaces>;
struct Patron { uchar desde = 0, tipo = 0; QByteArray datos; };
Q_DECLARE_METATYPE(Patron)
static QDBusArgument &operator<<(QDBusArgument &a, const Patron &p) { a.beginStructure(); a << p.desde << p.tipo << p.datos; a.endStructure(); return a; }
static const QDBusArgument &operator>>(const QDBusArgument &a, Patron &p) { a.beginStructure(); a >> p.desde >> p.tipo >> p.datos; a.endStructure(); return a; }

static const QString BLUEZ = QStringLiteral("org.bluez"), APARATO = QStringLiteral("org.bluez.Device1"),
                     RAIZ = QStringLiteral("/org/tahoe/AirPods"), VIGIA = RAIZ + QStringLiteral("/tapa"), AGENTE = RAIZ + QStringLiteral("/agente");
static const QString CANAL = QStringLiteral("74ec2172-0bad-4d01-8f77-997b2be0722a"); // el servicio propio de los AirPods

// QT_LOGGING_RULES=tahoe.airpods.debug=true para ver lo que dicen (nunca las claves)
Q_LOGGING_CATEGORY(traza, "tahoe.airpods", QtWarningMsg)
static QByteArray aes(const QByteArray &clave, const QByteArray &bloque, bool cifrar)
{
    if (clave.size() != 16 || bloque.size() != 16) return {};
    QByteArray r(32, 0);
    int n = 0;
    auto *c = EVP_CIPHER_CTX_new();
    const bool bien = c && EVP_CipherInit_ex(c, EVP_aes_128_ecb(), nullptr, reinterpret_cast<const uchar *>(clave.constData()), nullptr, cifrar)
        && EVP_CIPHER_CTX_set_padding(c, 0) && EVP_CipherUpdate(c, reinterpret_cast<uchar *>(r.data()), &n, reinterpret_cast<const uchar *>(bloque.constData()), 16);
    EVP_CIPHER_CTX_free(c);
    return bien && n == 16 ? r.left(16) : QByteArray();
}
bool AirPods::esDe(const QByteArray &irk, const QString &direccion)
{
    const QByteArray d = QByteArray::fromHex(direccion.toLatin1());
    if (irk.size() != 16 || d.size() != 6 || (uchar(d[0]) & 0xc0) != 0x40) return false; // solo las cambiantes que se pueden reconocer
    QByteArray k = irk;
    std::reverse(k.begin(), k.end()); // llega con el byte menor delante
    return aes(k, QByteArray(13, 0) + d.left(3), true).right(3) == d.right(3);
}
static QByteArray deApple(const QVariant &v)
{
    if (!v.canConvert<QDBusArgument>()) return {};
    QMap<quint16, QDBusVariant> m;
    v.value<QDBusArgument>() >> m;
    return m.value(0x004c).variant().toByteArray();
}
static QDBusMessage pedir(const QString &ruta, const QString &interfaz, const QString &que) { return QDBusMessage::createMethodCall(BLUEZ, ruta, interfaz, que); }

// --- Lo que nos llama BlueZ
AirPodsBus::AirPodsBus(AirPods *a) : m_a(a) {}
bool AirPodsBus::handleMessage(const QDBusMessage &m, const QDBusConnection &c)
{
    const QString que = m.member(), i = m.interface();
    static const QVariantMap vigia{{"Type", "or_patterns"}, {"Patterns", QVariant::fromValue(QList<Patron>{{0, 0xff, QByteArray::fromHex("4c0007")}})}};
    if (i == QLatin1String("org.freedesktop.DBus.ObjectManager") && que == QLatin1String("GetManagedObjects")) {
        c.send(m.createReply(QVariant::fromValue(Objetos{{QDBusObjectPath(VIGIA), {{QStringLiteral("org.bluez.AdvertisementMonitor1"), vigia}}}})));
    } else if (i == QLatin1String("org.freedesktop.DBus.Properties") && que == QLatin1String("GetAll")) {
        c.send(m.createReply(m.path() == VIGIA ? vigia : QVariantMap()));
    } else if (i == QLatin1String("org.bluez.AdvertisementMonitor1")) {
        if (que == QLatin1String("DeviceFound")) m_a->leerAparato(m.arguments().value(0).value<QDBusObjectPath>().path());
        else if (que == QLatin1String("Release")) { // BlueZ lo suelta: se vuelve a pedir
            m_a->m_adaptador.clear();
            QTimer::singleShot(3000, m_a, &AirPods::empezar);
        }
        c.send(m.createReply());
    } else if (i == QLatin1String("org.bluez.Agent1")) {
        // Solo se acepta lo que se acaba de pedir con el botón de la tarjeta
        const bool si = m_a->m_enlazando && (que == QLatin1String("RequestAuthorization") || que == QLatin1String("RequestConfirmation") || que == QLatin1String("AuthorizeService"))
            && m.arguments().value(0).value<QDBusObjectPath>().path() == m_a->m_mio;
        c.send(si || que == QLatin1String("Release") || que == QLatin1String("Cancel") ? m.createReply() : m.createErrorReply(QStringLiteral("org.bluez.Error.Rejected"), QStringLiteral("no")));
    } else return false;
    return true;
}

AirPods::AirPods(QObject *padre) : QObject(padre), m_bus(QDBusConnection::systemBus()), m_vuelta(this)
{
    qDBusRegisterMetaType<Patron>();
    qDBusRegisterMetaType<QList<Patron>>();
    qDBusRegisterMetaType<Interfaces>();
    qDBusRegisterMetaType<Objetos>();
    cargarClaves();
    m_quitar.setSingleShot(true);
    connect(&m_quitar, &QTimer::timeout, this, &AirPods::cerrar);
    m_reintento.setSingleShot(true);
    connect(&m_reintento, &QTimer::timeout, this, &AirPods::conectar);
    m_seguir.setSingleShot(true);
    m_seguir.setInterval(500);
    connect(&m_seguir, &QTimer::timeout, this, &AirPods::seguir);
    m_buscar.setInterval(1500);
    connect(&m_buscar, &QTimer::timeout, this, &AirPods::probarCandidatos);
    m_bus.registerVirtualObject(RAIZ, &m_vuelta, QDBusConnection::SubPath);
    m_bus.connect(BLUEZ, QString(), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"), this, SLOT(propiedades(QString, QVariantMap, QStringList, QDBusMessage)));
    m_bus.connect(BLUEZ, QString(), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesAdded"), this, SLOT(aparece(QDBusMessage)));
    m_bus.connect(BLUEZ, QString(), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesRemoved"), this, SLOT(desaparece(QDBusObjectPath, QStringList)));
    auto *w = new QDBusServiceWatcher(BLUEZ, m_bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(w, &QDBusServiceWatcher::serviceRegistered, this, [this] { QTimer::singleShot(800, this, &AirPods::empezar); });
    connect(w, &QDBusServiceWatcher::serviceUnregistered, this, [this] {
        m_aparatos.clear();
        m_tapas.clear();
        m_adaptador.clear();
        m_enlazando = false;
        m_buscar.stop();
        alDesconectar();
        cerrar();
    });
    empezar();
}
AirPods::~AirPods() { cortarCanal(); }

void AirPods::empezar()
{
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(pedir(QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("GetManagedObjects"))), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        const QDBusPendingReply<Objetos> r = *w;
        if (r.isError()) return; // sin Bluetooth; si aparece, avisa el vigilante del servicio
        const auto o = r.value();
        for (auto i = o.begin(); i != o.end(); ++i) {
            if (i->contains(APARATO)) poner(i.key().path(), i->value(APARATO));
            if (i->contains(QStringLiteral("org.bluez.AdvertisementMonitorManager1"))) registrar(i.key().path());
        }
    });
}
void AirPods::registrar(const QString &adaptador)
{
    if (!m_adaptador.isEmpty()) return;
    m_adaptador = adaptador;
    auto m = pedir(adaptador, QStringLiteral("org.bluez.AdvertisementMonitorManager1"), QStringLiteral("RegisterMonitor"));
    m << QVariant::fromValue(QDBusObjectPath(RAIZ));
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        if (!w->isError() || w->error().name() == QLatin1String("org.bluez.Error.AlreadyExists")) return;
        qWarning("airpods: no se puede vigilar la tapa: %s", qPrintable(w->error().message()));
        m_adaptador.clear();
        QTimer::singleShot(30000, this, &AirPods::empezar);
    });
}
void AirPods::aparece(const QDBusMessage &m)
{
    const QString ruta = m.arguments().value(0).value<QDBusObjectPath>().path();
    const auto i = qdbus_cast<Interfaces>(m.arguments().value(1));
    if (i.contains(APARATO)) poner(ruta, i.value(APARATO));
    if (i.contains(QStringLiteral("org.bluez.AdvertisementMonitorManager1"))) registrar(ruta);
}
void AirPods::desaparece(const QDBusObjectPath &ruta, const QStringList &i)
{
    if (ruta.path() == m_adaptador) m_adaptador.clear();
    if (!i.contains(APARATO)) return;
    m_aparatos.remove(ruta.path());
    if (ruta.path() == m_mio) { alDesconectar(); m_mio.clear(); cerrar(); Q_EMIT cambiado(); }
}
void AirPods::leerAparato(const QString &ruta)
{
    auto m = pedir(ruta, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
    m << APARATO;
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, ruta] {
        w->deleteLater();
        const QDBusPendingReply<QVariantMap> r = *w;
        if (!r.isError()) poner(ruta, r.value());
    });
}
void AirPods::propiedades(const QString &interfaz, const QVariantMap &c, const QStringList &invalidas, const QDBusMessage &m)
{
    if (interfaz != APARATO) return;
    if (invalidas.contains(QLatin1String("RSSI")) && m_aparatos.contains(m.path())) m_aparatos[m.path()].rssi = -127;
    poner(m.path(), c);
}
void AirPods::poner(const QString &ruta, const QVariantMap &p)
{
    Aparato &a = m_aparatos[ruta];
    const bool antes = a.conectado;
    if (p.contains("Address")) a.direccion = p["Address"].toString();
    if (p.contains("Alias")) a.nombre = p["Alias"].toString();
    if (p.contains("UUIDs")) a.servicios = p["UUIDs"].toStringList();
    if (p.contains("RSSI")) a.rssi = p["RSSI"].toInt();
    if (p.contains("Class")) a.clase = p["Class"].toInt();
    if (p.contains("Paired")) a.enlazado = p["Paired"].toBool();
    if (p.contains("Connected")) a.conectado = p["Connected"].toBool();
    if (p.contains("Modalias")) { // bluetooth:v004Cp2014dXXXX: el modelo, con los bytes al revés que en los anuncios
        const QString s = p["Modalias"].toString();
        if (s.startsWith(QLatin1String("bluetooth:v004Cp"), Qt::CaseInsensitive)) { const int n = s.mid(16, 4).toInt(nullptr, 16); a.modelo = (n & 0xff) << 8 | n >> 8; }
    }
    a.airpods = a.servicios.contains(CANAL, Qt::CaseInsensitive);
    if (a.airpods && a.enlazado && (m_mio.isEmpty() || (a.conectado && !conectado()))) { m_mio = ruta; Q_EMIT cambiado(); }
    if (ruta == m_mio && p.contains("Alias")) Q_EMIT cambiado();
    const bool ahora = a.conectado, esMio = ruta == m_mio && a.airpods;
    const QByteArray d = p.contains("ManufacturerData") ? deApple(p["ManufacturerData"]) : QByteArray();
    // desde aquí «a» puede moverse de sitio
    if (esMio && ahora && (!antes || m_estado != QLatin1String("conectados")) && !m_enlazando) alConectar(ruta);
    else if (ruta == m_mio && antes && !ahora) alDesconectar();
    if (d.size() >= 9 && d[0] == 0x07) anuncio(ruta, d);
}

// --- Anuncios de la caja
QString AirPods::dueno(const QString &ruta, int modelo) const
{
    const Aparato x = m_aparatos.value(ruta);
    if (x.enlazado && x.airpods) return ruta;
    QString posible;
    for (auto i = m_aparatos.begin(); i != m_aparatos.end(); ++i) {
        if (!i->enlazado || !i->airpods) continue;
        const auto k = m_claves.value(i->direccion);
        if (!k.irk.isEmpty()) { if (esDe(k.irk, x.direccion)) return i.key(); }
        else if (x.rssi > -65 && (!i->modelo || i->modelo == modelo)) posible = i.key(); // aún sin clave: mismo modelo y al lado
    }
    return posible;
}
void AirPods::anuncio(const QString &ruta, const QByteArray &d)
{
    const auto b = [&d](int i) { return uchar(d[i]); };
    const int modelo = b(3) << 8 | b(4);
    if (b(2) == 0 || b(2) == 7) { // modo de enlace: botón de la caja pulsado. Solo si están pegados al portátil
        if (m_enlazando || !modelo || conectado() || m_aparatos.value(ruta).rssi < -55 || m_nuevo == ruta || !dueno(ruta, modelo).isEmpty()) return;
        m_nuevo = ruta;
        m_modeloNuevo = modelo;
        ponerEstado(QStringLiteral("nuevos"));
        ensenar(60);
        return;
    }
    if (b(2) != 1) return;
    const QString mio = dueno(ruta, modelo);
    if (mio.isEmpty()) return;
    const int s = b(5);
    qCDebug(traza) << "caja" << d.left(11).toHex() << m_aparatos.value(ruta).rssi;
    const bool vuelta = !(s & 0x20), esteEnCaja = s & 0x40, los2 = s & 0x04;
    const bool enCaja = esteEnCaja || los2; // fuera de la caja no sabe cómo está la tapa
    const Tapa antes = m_tapas.value(mio), t = enCaja ? Tapa{!(b(8) & 8), b(8) & 7} : antes;
    m_tapas[mio] = t;
    const bool seAbre = enCaja && t.abierta && (antes.abierta != 1 || antes.cuenta != t.cuenta);
    if (mio == m_mio || !conectado()) {
        if (seAbre && !conectado()) m_nivel = {}; // lo de la última vez ya no cuenta
        if (mio != m_mio) { m_mio = mio; m_nivel = {}; m_exacto = {}; }
        std::array<Nivel, 3> n;
        const int alto = b(6) >> 4, bajo = b(6) & 15, caja = b(7) & 15, f = b(7) >> 4;
        const auto pon = [](int x, bool c) { return Nivel{x > 10 ? -1 : x * 10, c}; };
        n[Izq] = pon(vuelta ? alto : bajo, f & (vuelta ? 2 : 1));
        n[Der] = pon(vuelta ? bajo : alto, f & (vuelta ? 1 : 2));
        n[Caja] = pon(caja, f & 4);
        const QByteArray enc = m_claves.value(m_aparatos.value(mio).direccion).enc;
        if (d.size() >= 27 && !enc.isEmpty()) { // con la clave, al 1 %
            const QByteArray c = aes(enc, d.right(16), false);
            const int sitio[3] = {vuelta ? 2 : 1, vuelta ? 1 : 2, 3};
            for (int i = 0; i < 3 && !c.isEmpty(); ++i) {
                const int x = uchar(c[sitio[i]]), q = x & 0x7f;
                // si no cuadra con lo que va sin cifrar, la clave ya no vale
                if (q <= 100 && n[i].nivel >= 0 && qAbs(q - n[i].nivel) <= 10) n[i] = {q, bool(x & 0x80)};
            }
        }
        bool hay = false;
        for (int i = 0; i < 3; ++i) {
            if (m_exacto[i] || n[i].nivel < 0) continue;
            hay |= m_nivel[i].nivel != n[i].nivel || m_nivel[i].carga != n[i].carga;
            m_nivel[i] = n[i];
        }
        if (hay) Q_EMIT cambiado();
    }
    if (seAbre) abierta(mio);
    else if (enCaja && !t.abierta && antes.abierta == 1 && mio == m_mio) cerrada();
}
void AirPods::abierta(const QString &mio)
{
    if (conectado() && mio != m_mio) return; // ya se están usando otros
    m_intentos = 0;
    if (conectado()) { ponerEstado(QStringLiteral("conectados")); ensenar(8); return; }
    ponerEstado(QStringLiteral("conectando"));
    ensenar(25);
    conectar();
}
void AirPods::cerrada()
{
    m_reintento.stop();
    m_intentos = 99;
    if (m_tarjeta && m_estado != QLatin1String("nuevos")) cerrar();
}

// --- Conexión
void AirPods::conectar()
{
    if (m_mio.isEmpty() || conectado()) return;
    const int vez = ++m_vez;
    ++m_intentos;
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(pedir(m_mio, APARATO, QStringLiteral("Connect")), 20000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, vez] {
        w->deleteLater();
        if (vez != m_vez || conectado() || !w->isError()) return;
        if (m_intentos < 3) { m_reintento.start(1500); return; }
        if (m_intentos >= 99) return; // se ha cerrado la tapa
        qWarning("airpods: no conectan: %s", qPrintable(w->error().message()));
        ponerEstado(QStringLiteral("fallo"));
        ensenar(10);
    });
}
void AirPods::reintentar()
{
    if (!m_nuevo.isEmpty()) enlazar();
    else if (m_estado == QLatin1String("fallo") && !m_mio.isEmpty()) { m_intentos = 0; ponerEstado(QStringLiteral("conectando")); ensenar(25); conectar(); }
}
void AirPods::alConectar(const QString &)
{
    m_reintento.stop();
    m_sonidoPuesto = false;
    m_intentosCanal = 0;
    ponerEstado(QStringLiteral("conectados"));
    ensenar(8); // también si se han conectado ellos solos
    QTimer::singleShot(700, this, &AirPods::canal);
    // Si no dicen si están puestos, el sonido va a ellos igualmente
    QTimer::singleShot(6000, this, [this] { if (conectado() && m_zocalo < 0) sonido(8); });
}
void AirPods::alDesconectar()
{
    cortarCanal();
    m_exacto = {};
    if (m_estado == QLatin1String("conectados")) { ponerEstado({}); cerrar(); }
    Q_EMIT cambiado();
}
bool AirPods::conectado() const { return m_aparatos.value(m_mio).conectado; }
void AirPods::enlazar()
{
    if (m_estado != QLatin1String("nuevos") && !(m_estado == QLatin1String("fallo") && !m_nuevo.isEmpty())) return;
    // El sonido va por el Bluetooth clásico: hay que encontrarlos también ahí antes de enlazar
    m_enlazando = true;
    m_intentos = 0;
    m_buscar.start();
    ponerEstado(QStringLiteral("enlazando"));
    ensenar(60);
    auto r = pedir(QStringLiteral("/org/bluez"), QStringLiteral("org.bluez.AgentManager1"), QStringLiteral("RegisterAgent"));
    r << QVariant::fromValue(QDBusObjectPath(AGENTE)) << QStringLiteral("NoInputNoOutput");
    m_bus.asyncCall(r);
    auto f = pedir(m_adaptador, QStringLiteral("org.bluez.Adapter1"), QStringLiteral("SetDiscoveryFilter"));
    f << QVariantMap{{"Transport", "bredr"}};
    m_bus.asyncCall(f);
    m_bus.asyncCall(pedir(m_adaptador, QStringLiteral("org.bluez.Adapter1"), QStringLiteral("StartDiscovery")));
}
void AirPods::probarCandidatos()
{
    const auto parar = [this] { m_buscar.stop(); m_bus.asyncCall(pedir(m_adaptador, QStringLiteral("org.bluez.Adapter1"), QStringLiteral("StopDiscovery"))); };
    QString mejor;
    int fuerza = -70;
    for (auto i = m_aparatos.begin(); i != m_aparatos.end(); ++i) {
        if (i->enlazado || i->rssi <= fuerza) continue;
        if (!i->airpods && !(i->nombre.contains(QLatin1String("AirPods"), Qt::CaseInsensitive) && (i->clase >> 8 & 31) == 4)) continue;
        mejor = i.key();
        fuerza = i->rssi;
    }
    if (mejor.isEmpty()) {
        if (++m_intentos < 14) return;
        parar();
        m_enlazando = false;
        ponerEstado(QStringLiteral("fallo"));
        ensenar(15);
        return;
    }
    parar();
    m_mio = mejor;
    m_nivel = {};
    m_exacto = {};
    auto b = pedir(mejor, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"));
    b << APARATO << QStringLiteral("PreferredBearer") << QVariant::fromValue(QDBusVariant(QStringLiteral("bredr")));
    m_bus.asyncCall(b); // si no, puede intentar enlazar por el de bajo consumo
    auto *w = new QDBusPendingCallWatcher(m_bus.asyncCall(pedir(mejor, APARATO, QStringLiteral("Pair")), 40000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, mejor] {
        w->deleteLater();
        if (w->isError() && w->error().name() != QLatin1String("org.bluez.Error.AlreadyExists")) {
            m_enlazando = false;
            m_mio.clear();
            qWarning("airpods: no se enlazan: %s", qPrintable(w->error().message()));
            ponerEstado(QStringLiteral("fallo"));
            ensenar(15);
            return;
        }
        auto t = pedir(mejor, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"));
        t << APARATO << QStringLiteral("Trusted") << QVariant::fromValue(QDBusVariant(true));
        m_bus.asyncCall(t);
        QTimer::singleShot(1200, this, [this, mejor] { // ya con sus servicios leídos
            m_enlazando = false;
            m_nuevo.clear();
            m_mio = mejor;
            m_aparatos[mejor].enlazado = true;
            m_intentos = 0;
            if (conectado()) alConectar(mejor);
            else { ponerEstado(QStringLiteral("conectando")); ensenar(25); }
            // enlazados no significa con sonido: se piden también sus servicios
            const bool ya = conectado();
            if (ya) m_bus.asyncCall(pedir(mejor, APARATO, QStringLiteral("Connect")));
            else conectar();
        });
    });
}
// Manda el sonido del portátil a los AirPods en cuanto PipeWire los ofrece
void AirPods::sonido(int quedan)
{
    if (m_sonidoPuesto || !conectado()) return;
    const QString dir = m_aparatos.value(m_mio).direccion, bajo = QString(dir).replace(':', '_');
    auto *p = new QProcess(this);
    connect(p, &QProcess::errorOccurred, p, &QObject::deleteLater);
    connect(p, &QProcess::finished, this, [=, this] {
        p->deleteLater();
        for (const auto &l : QString::fromUtf8(p->readAllStandardOutput()).split('\n')) {
            const QString n = l.section('\t', 1, 1);
            if (!n.startsWith(QLatin1String("bluez_output")) || !(n.contains(dir, Qt::CaseInsensitive) || n.contains(bajo, Qt::CaseInsensitive))) continue;
            if (m_sonidoPuesto) return;
            m_sonidoPuesto = true;
            QProcess::startDetached(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), n});
            return;
        }
        if (quedan > 0) QTimer::singleShot(1000, this, [=, this] { sonido(quedan - 1); });
    });
    p->start(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("short"), QStringLiteral("sinks")});
}

void AirPods::ponerRuido(int n)
{
    if (n < 1 || n > 4 || !m_ruido || n == m_ruido) return;
    mandar(QByteArray::fromHex("040004000900") + char(0x0d) + char(n) + QByteArray(3, 0)); // contestan con el modo que queda
}
bool AirPods::adaptativo() const
{
    const int m = m_aparatos.value(m_mio).modelo;
    return m == 0x1420 || m == 0x2420 || m == 0x2720 || m == 0x1b20;
}
// Avisa al 20 % y al 10 % del que se está usando, una vez cada uno
void AirPods::vigilarBateria()
{
    int menos = 101;
    QStringList l;
    const char *nombres[] = {"izquierdo", "derecho"};
    for (int i : {Izq, Der}) {
        if (m_nivel[i].nivel < 0 || m_nivel[i].carga) continue;
        menos = qMin(menos, m_nivel[i].nivel);
        if (m_nivel[i].nivel <= 20) l << QStringLiteral("%1 al %2 %").arg(QLatin1String(nombres[i])).arg(m_nivel[i].nivel);
    }
    if (menos > 25) m_avisado = 0; // cargados, o los dos guardados
    const int toca = menos <= 10 ? 2 : menos <= 20 ? 1 : 0;
    if (!m_fuera || toca <= m_avisado) return;
    m_avisado = toca;
    QString t = l.join(QStringLiteral(" y "));
    t[0] = t[0].toUpper();
    auto m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"), QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
    m << QStringLiteral("AirPods") << m_aviso << QStringLiteral("audio-headphones") << QStringLiteral("Batería baja en los AirPods") << t + QStringLiteral(". Guárdalos en la caja para cargarlos.") << QStringList() << QVariantMap() << -1;
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m), this); // el del 10 % ocupa el sitio del del 20 %
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] { w->deleteLater(); const QDBusPendingReply<uint> r = *w; if (r.isValid()) m_aviso = r.value(); });
}
// Al quitarse uno se pausa lo que suene; al volver a ponérselo, sigue
static QDBusMessage alReproductor(const QString &quien, const QString &que) { return QDBusMessage::createMethodCall(quien, QStringLiteral("/org/mpris/MediaPlayer2"), QStringLiteral("org.mpris.MediaPlayer2.Player"), que); }
static QDBusPendingCallWatcher *comoEsta(const QString &quien, QObject *padre)
{
    auto m = QDBusMessage::createMethodCall(quien, QStringLiteral("/org/mpris/MediaPlayer2"), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    m << QStringLiteral("org.mpris.MediaPlayer2.Player") << QStringLiteral("PlaybackStatus");
    return new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m, 2000), padre);
}
void AirPods::oidos(int puestos)
{
    const int antes = m_oidos;
    m_oidos = puestos;
    if (antes < 0 || puestos == antes) return;
    if (puestos < antes) {
        m_seguir.stop();
        pausar(antes);
    } else if (!m_pausados.isEmpty() && puestos >= m_oidosAntes) m_seguir.start(); // un momento, por si es un roce
}
void AirPods::pausar(int antes)
{
    // Solo si se está oyendo por ellos: con el sonido en los altavoces, quitárselos no cambia nada
    auto *p = new QProcess(this);
    connect(p, &QProcess::errorOccurred, p, &QObject::deleteLater);
    connect(p, &QProcess::finished, this, [this, p, antes] {
        p->deleteLater();
        const QString salida = QString::fromUtf8(p->readAllStandardOutput()), dir = m_aparatos.value(m_mio).direccion;
        if (!salida.startsWith(QLatin1String("bluez_output")) || !(salida.contains(dir, Qt::CaseInsensitive) || salida.contains(QString(dir).replace(':', '_'), Qt::CaseInsensitive))) return;
        auto l = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus"), QStringLiteral("ListNames"));
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(l), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, antes] {
            w->deleteLater();
            const QDBusPendingReply<QStringList> r = *w;
            if (r.isError()) return;
            for (const auto &n : r.value()) {
                if (!n.startsWith(QLatin1String("org.mpris.MediaPlayer2.")) || n.endsWith(QLatin1String(".playerctld"))) continue;
                auto *e = comoEsta(n, this);
                connect(e, &QDBusPendingCallWatcher::finished, this, [this, e, n, antes] {
                    e->deleteLater();
                    const QDBusPendingReply<QDBusVariant> s = *e;
                    if (s.isError() || s.value().variant().toString() != QLatin1String("Playing")) return;
                    QDBusConnection::sessionBus().asyncCall(alReproductor(n, QStringLiteral("Pause")));
                    if (m_oidos < 0) return; // guardados o desconectados
                    if (!m_pausados.contains(n)) m_pausados << n;
                    m_oidosAntes = antes; // los que llevaba mientras sonaba
                    if (m_oidos >= m_oidosAntes) m_seguir.start(); // ya se lo ha vuelto a poner
                });
            }
        });
    });
    p->start(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")});
}
void AirPods::seguir()
{
    for (const auto &n : std::exchange(m_pausados, {})) {
        auto *e = comoEsta(n, this);
        connect(e, &QDBusPendingCallWatcher::finished, this, [e, n] {
            e->deleteLater();
            const QDBusPendingReply<QDBusVariant> s = *e;
            if (!s.isError() && s.value().variant().toString() == QLatin1String("Paused")) QDBusConnection::sessionBus().asyncCall(alReproductor(n, QStringLiteral("Play")));
        });
    }
}

// --- Canal propio de los AirPods
void AirPods::canal()
{
    if (m_zocalo >= 0 || !conectado()) return;
    int r;
    if (const QByteArray falso = qgetenv("TAHOE_AIRPODS_ZOCALO"); !falso.isEmpty()) { // para probarlo sin AirPods
        m_zocalo = ::socket(AF_UNIX, SOCK_SEQPACKET | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
        sockaddr_un u{};
        u.sun_family = AF_UNIX;
        qstrncpy(u.sun_path, falso.constData(), sizeof u.sun_path);
        r = ::connect(m_zocalo, reinterpret_cast<sockaddr *>(&u), sizeof u);
    } else {
        m_zocalo = ::socket(AF_BLUETOOTH, SOCK_SEQPACKET | SOCK_NONBLOCK | SOCK_CLOEXEC, BTPROTO_L2CAP);
        if (m_zocalo < 0) return;
        bt_security s{};
        s.level = BT_SECURITY_MEDIUM;
        ::setsockopt(m_zocalo, SOL_BLUETOOTH, BT_SECURITY, &s, sizeof s);
        sockaddr_l2 l{};
        l.l2_family = AF_BLUETOOTH;
        l.l2_psm = htobs(0x1001);
        QByteArray d = QByteArray::fromHex(m_aparatos.value(m_mio).direccion.toLatin1());
        std::reverse(d.begin(), d.end());
        if (d.size() == 6) memcpy(&l.l2_bdaddr, d.constData(), 6);
        r = ::connect(m_zocalo, reinterpret_cast<sockaddr *>(&l), sizeof l);
    }
    if (r < 0 && errno != EINPROGRESS && errno != EAGAIN) {
        cortarCanal();
        if (++m_intentosCanal < 4) QTimer::singleShot(2000, this, &AirPods::canal);
        return;
    }
    m_escribe = new QSocketNotifier(m_zocalo, QSocketNotifier::Write, this);
    connect(m_escribe, &QSocketNotifier::activated, this, [this] {
        m_escribe->setEnabled(false);
        int e = 0;
        socklen_t n = sizeof e;
        ::getsockopt(m_zocalo, SOL_SOCKET, SO_ERROR, &e, &n);
        if (e) {
            cortarCanal();
            if (++m_intentosCanal < 4) QTimer::singleShot(2000, this, &AirPods::canal);
            else qWarning("airpods: sin canal de batería: %s", strerror(e));
            return;
        }
        m_lee = new QSocketNotifier(m_zocalo, QSocketNotifier::Read, this);
        connect(m_lee, &QSocketNotifier::activated, this, &AirPods::leerCanal);
        m_saludos = 0;
        saludar();
    });
}
// Recién conectados no contestan: se repite el saludo hasta que respondan
void AirPods::saludar()
{
    if (m_zocalo < 0 || m_contesta) return;
    if (++m_saludos > 8) { qWarning("airpods: no contestan por su canal"); return; }
    mandar(QByteArray::fromHex("00000400010002000000000000000000"));
    QTimer::singleShot(1200, this, [this, z = m_zocalo] { if (z == m_zocalo) saludar(); });
}
void AirPods::cortarCanal()
{
    m_contesta = m_fuera = false;
    m_oidos = -1;
    m_ruido = 0;
    m_seguir.stop();
    m_pausados.clear();
    for (auto **n : {&m_lee, &m_escribe}) if (*n) { (*n)->setEnabled(false); (*n)->deleteLater(); *n = nullptr; }
    if (m_zocalo >= 0) ::close(m_zocalo);
    m_zocalo = -1;
}
void AirPods::mandar(const QByteArray &b)
{
    qCDebug(traza) << "manda" << b.toHex();
    if (m_zocalo >= 0 && ::send(m_zocalo, b.constData(), b.size(), MSG_NOSIGNAL) < 0) qWarning("airpods: %s", strerror(errno));
}
void AirPods::leerCanal()
{
    char t[2048];
    const auto n = ::recv(m_zocalo, t, sizeof t, 0);
    if (n > 0) {
        if (!m_contesta) {
            m_contesta = true;
            const auto luego = [this, z = m_zocalo](int ms, const char *h) { QTimer::singleShot(ms, this, [this, z, h] { if (m_zocalo == z) mandar(QByteArray::fromHex(h)); }); };
            luego(50, "040004004d00ff00000000000000");
            luego(300, "040004000f00ffffffff"); // que avise de los cambios
            luego(600, "0400040030000500");     // las claves para reconocer la caja
        }
        paquete(QByteArray(t, n));
        return;
    }
    if (n < 0 && (errno == EAGAIN || errno == EINTR)) return;
    cortarCanal();
    m_exacto = {};
    if (conectado() && ++m_intentosCanal < 4) QTimer::singleShot(2000, this, &AirPods::canal);
}
void AirPods::paquete(const QByteArray &d)
{
    if (d.size() < 7 || !d.startsWith(QByteArray::fromHex("04000400"))) return;
    const auto b = [&d](int i) { return uchar(d[i]); };
    const int que = b(4) | b(5) << 8;
    qCDebug(traza) << "recibe" << Qt::hex << que << Qt::dec << d.size() << (que == 0x04 || que == 0x06 ? d.toHex() : QByteArray());
    if (que == 0x04) { // batería
        for (int i = 0, p = 7; i < b(6) && p + 5 <= d.size(); ++i, p += 5) {
            const int c = b(p) == 4 ? Izq : b(p) == 2 ? Der : b(p) == 8 ? Caja : -1;
            if (c < 0) continue;
            const int e = b(p + 3), q = b(p + 2);
            if (e == 4 || q > 100) m_exacto[c] = false; // suelto: se queda lo último que dijo la caja
            else { m_nivel[c] = {q, e == 1}; m_exacto[c] = true; }
        }
        vigilarBateria();
        Q_EMIT cambiado();
    } else if (que == 0x09 && b(6) == 0x0d && d.size() >= 8) { // modo de ruido
        if (b(7) >= 1 && b(7) <= 4 && m_ruido != b(7)) { m_ruido = b(7); Q_EMIT cambiado(); }
    } else if (que == 0x06 && d.size() >= 8) { // 0 en la oreja, 1 fuera, 2 en la caja
        const bool fuera = b(6) != 2 || b(7) != 2;
        if (fuera != m_fuera) { m_fuera = fuera; vigilarBateria(); Q_EMIT cambiado(); }
        if (b(6) != 3 && b(7) != 3) oidos((b(6) == 0) + (b(7) == 0)); // 3: aún no lo sabe
        if (b(6) == 0 || b(7) == 0) sonido(8);
        else if (b(6) == 2 && b(7) == 2) m_sonidoPuesto = false; // la próxima vez que se los ponga, vuelve
    } else if (que == 0x31) {
        Claves k;
        for (int i = 0, p = 7; i < b(6) && p + 4 <= d.size(); ++i) {
            const int tipo = b(p), n = b(p + 1) << 8 | b(p + 2);
            const QByteArray v = d.mid(p + 4, n);
            if (v.size() == 16 && tipo == 1) k.irk = v;
            else if (v.size() == 16 && tipo == 4) k.enc = v;
            p += 4 + n;
        }
        const QString dir = m_aparatos.value(m_mio).direccion;
        auto &g = m_claves[dir];
        if (k.irk.isEmpty() || (g.irk == k.irk && g.enc == k.enc)) return;
        g = k;
        guardarClaves();
    }
}
static QString archivo() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/tahoe/airpods.json"); }
void AirPods::cargarClaves()
{
    QFile f(archivo());
    if (!f.open(QIODevice::ReadOnly)) return;
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    for (auto i = o.begin(); i != o.end(); ++i) m_claves[i.key()] = {QByteArray::fromHex(i->toObject()["irk"].toString().toLatin1()), QByteArray::fromHex(i->toObject()["enc"].toString().toLatin1())};
}
void AirPods::guardarClaves()
{
    QJsonObject o;
    for (auto i = m_claves.begin(); i != m_claves.end(); ++i) if (!i->irk.isEmpty()) o[i.key()] = QJsonObject{{"irk", QString::fromLatin1(i->irk.toHex())}, {"enc", QString::fromLatin1(i->enc.toHex())}};
    QDir().mkpath(QFileInfo(archivo()).path());
    QSaveFile f(archivo());
    if (!f.open(QIODevice::WriteOnly)) return;
    f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    f.write(QJsonDocument(o).toJson());
    f.commit();
}

// --- Tarjeta
QString AirPods::nombre() const
{
    if (m_estado == QLatin1String("nuevos") || (m_enlazando && !m_buscar.isActive() && m_mio.isEmpty()) || m_buscar.isActive()) return pro() ? QStringLiteral("AirPods Pro") : QStringLiteral("AirPods");
    QString n = m_aparatos.value(m_mio).nombre;
    n.remove(QStringLiteral(" - Find My")); // así se anuncian mientras se enlazan
    return n.isEmpty() ? QStringLiteral("AirPods") : n;
}
bool AirPods::pro() const
{
    const int m = m_estado == QLatin1String("nuevos") || m_buscar.isActive() ? m_modeloNuevo : m_aparatos.value(m_mio).modelo;
    return m == 0x0e20 || m == 0x1420 || m == 0x2420 || m == 0x2720;
}
QVariantList AirPods::bateria() const
{
    QVariantList l;
    for (const auto &n : m_nivel) l << QVariantMap{{"nivel", n.nivel}, {"carga", n.carga}};
    return l;
}
QString AirPods::resumen() const
{
    if (!m_fuera || !conectado()) return {};
    QStringList l{nombre().replace('\t', ' ')};
    for (const auto &n : m_nivel) l << QStringLiteral("%1,%2").arg(n.nivel).arg(int(n.carga));
    return l.join('\t');
}
void AirPods::ponerEstado(const QString &e) { m_estado = e; Q_EMIT cambiado(); }
void AirPods::ensenar(int segundos)
{
    m_quitar.setInterval(segundos * 1000);
    if (!m_retenida) m_quitar.start();
    if (!m_tarjeta) { m_tarjeta = true; Q_EMIT cambiado(); }
}
void AirPods::retener(bool si)
{
    m_retenida = si;
    if (si) m_quitar.stop();
    else if (m_tarjeta) m_quitar.start(qMin(m_quitar.interval(), 4000));
}
void AirPods::cerrar()
{
    m_quitar.stop();
    m_retenida = false;
    if (!m_nuevo.isEmpty() && !m_enlazando) { const QString n = m_nuevo; QTimer::singleShot(10000, this, [this, n] { if (m_nuevo == n && m_estado != QLatin1String("nuevos")) m_nuevo.clear(); }); m_estado.clear(); }
    if (m_tarjeta) { m_tarjeta = false; Q_EMIT cambiado(); }
}
