#include "claves.h"
#include "wayland-fake-input-client-protocol.h"
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <chrono>
#include <cstring>
#include <fcntl.h>
#include <sys/socket.h>
#include <thread>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

static constexpr int FD = 97; // lejos de los que QProcess usa por dentro

Claves::Claves(QObject *padre) : QObject(padre)
{
    m_olvido.setSingleShot(true);
    m_olvido.setInterval(10 * 60 * 1000);
    connect(&m_olvido, &QTimer::timeout, this, &Claves::bloquear);
    QDBusConnection::sessionBus().connect("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "ActiveChanged", this, SLOT(pantalla(bool)));
    QDBusConnection::systemBus().connect("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PrepareForSleep", this, SLOT(pantalla(bool)));
}
Claves::~Claves() { parar(); }

void Claves::poner(const QString &e, const QString &err)
{
    m_estado = e;
    m_error = err;
    Q_EMIT cambio();
}

void Claves::abrir()
{
    if (m_estado == "abierto") { m_olvido.start(); return; }
    if (m_estado == "bloqueado" && m_bw) { poner(m_estado); return; }
    if (m_estado == "cargando") return;
    arrancar(); // también si faltaba la sesión: puede haberse iniciado entretanto
}

void Claves::arrancar()
{
    parar();
    const QString bw = QStandardPaths::findExecutable("bw");
    if (bw.isEmpty()) { poner("falta"); return; }
    int s[2];
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, s)) { poner("cerrado", "No se pudo hablar con Bitwarden"); return; }
    poner("cargando");
    m_bw = new QProcess(this);
    m_bw->setStandardOutputFile(QProcess::nullDevice());
    m_bw->setStandardInputFile(QProcess::nullDevice());
    m_bw->setChildProcessModifier([h = s[1]] { dup2(h, FD); }); // dup2 quita CLOEXEC a la copia
    connect(m_bw, &QProcess::finished, this, [this, p = m_bw] {
        if (p != m_bw) return;
        const bool sinSesion = p->readAllStandardError().contains("not logged in"); // sin cuenta no llega a escuchar
        parar();
        m_lista.clear();
        Q_EMIT listaCambiada();
        if (sinSesion) poner("sin-sesion"); else poner("cerrado", "Bitwarden se ha cerrado");
    });
    m_bw->start(bw, {"serve", "--port", "8087", "--hostname", QStringLiteral("fd+connected://%1").arg(FD)});
    ::close(s[1]);
    m_canal = new QLocalSocket(this);
    m_canal->setSocketDescriptor(s[0]);
    connect(m_canal, &QLocalSocket::readyRead, this, &Claves::leer);
    pedir("GET", "/status", {}, [this](bool ok, const QJsonObject &o) {
        const QString st = o["data"]["template"]["status"].toString();
        if (!ok || st.isEmpty()) poner("cerrado", "Bitwarden no responde");
        else if (st == "unauthenticated") { parar(); poner("sin-sesion"); }
        else if (st == "unlocked") { poner("abierto"); m_olvido.start(); cargarLista(true); }
        else poner("bloqueado");
    });
}

void Claves::parar()
{
    m_olvido.stop();
    m_cola.clear();
    m_ocupado = false;
    m_buf.fill(0);
    m_buf.clear();
    if (m_canal) { m_canal->disconnect(this); m_canal->abort(); m_canal->deleteLater(); m_canal = nullptr; }
    if (auto *p = std::exchange(m_bw, nullptr)) {
        p->disconnect(this);
        connect(p, &QProcess::finished, p, &QObject::deleteLater);
        p->kill();
    }
}

void Claves::bloquear()
{
    if (m_estado == "cerrado") return;
    parar();
    m_lista.clear();
    Q_EMIT listaCambiada();
    poner("cerrado");
}

void Claves::pedir(const QByteArray &metodo, const QByteArray &ruta, const QJsonObject &cuerpo, Respuesta f)
{
    const QByteArray c = cuerpo.isEmpty() ? QByteArray() : QJsonDocument(cuerpo).toJson(QJsonDocument::Compact);
    QByteArray d = metodo + ' ' + ruta + " HTTP/1.1\r\nHost: localhost:8087\r\nConnection: keep-alive\r\n";
    if (metodo == "POST") d += "Content-Type: application/json\r\nContent-Length: " + QByteArray::number(c.size()) + "\r\n";
    m_cola.enqueue({d + "\r\n" + c, std::move(f)});
    siguiente();
}
void Claves::siguiente()
{
    if (m_ocupado || m_cola.isEmpty() || !m_canal) return;
    m_ocupado = true;
    m_canal->write(m_cola.head().datos);
    m_cola.head().datos.fill(0);
}
void Claves::leer()
{
    m_buf += m_canal->readAll();
    const int fin = m_buf.indexOf("\r\n\r\n");
    if (fin < 0 || m_cola.isEmpty()) return;
    qsizetype largo = -1;
    for (const auto &l : m_buf.left(fin).split('\n'))
        if (l.toLower().startsWith("content-length:")) largo = l.mid(15).trimmed().toLongLong();
    if (largo < 0) { parar(); poner("cerrado", "Respuesta de Bitwarden no reconocida"); return; }
    if (m_buf.size() < fin + 4 + largo) return;
    const QJsonObject o = QJsonDocument::fromJson(m_buf.mid(fin + 4, largo)).object();
    m_buf.fill(0);
    m_buf.clear();
    const auto p = m_cola.dequeue();
    m_ocupado = false;
    p.f(o["success"].toBool(), o); // puede parar() y vaciar la cola
    siguiente();
}

void Claves::desbloquear(const QString &maestra)
{
    if (m_estado != "bloqueado" || maestra.isEmpty()) return;
    poner("cargando");
    pedir("POST", "/unlock", {{"password", maestra}}, [this](bool ok, const QJsonObject &o) {
        if (!ok) { poner("bloqueado", o["message"].toString().contains(QRegularExpression("password|decrypt", QRegularExpression::CaseInsensitiveOption)) ? QStringLiteral("Contraseña incorrecta") : o["message"].toString()); return; }
        poner("abierto");
        m_olvido.start();
        cargarLista(true);
    });
}

void Claves::cargarLista(bool sincronizar)
{
    pedir("GET", "/list/object/items", {}, [this](bool ok, const QJsonObject &o) {
        if (!ok) return;
        QVariantList l;
        for (const auto &v : o["data"]["data"].toArray()) {
            const auto i = v.toObject();
            if (i["type"].toInt() != 1) continue; // solo inicios de sesión
            const auto g = i["login"].toObject();
            QStringList webs;
            for (const auto &u : g["uris"].toArray()) webs << u.toObject()["uri"].toString();
            l << QVariantMap{{"id", i["id"].toString()}, {"nombre", i["name"].toString()}, {"usuario", g["username"].toString()},
                             {"webs", webs.join(' ')}, {"codigo", !g["totp"].toString().isEmpty()}, {"protegida", i["reprompt"].toInt() != 0}};
        }
        m_lista = l;
        Q_EMIT listaCambiada();
    });
    // Primero lo guardado, para no hacer esperar; después lo que haya cambiado en el servidor
    if (sincronizar) pedir("POST", "/sync", {}, [this](bool ok, const QJsonObject &) { if (ok) cargarLista(false); });
}

void Claves::preparar(const QString &id, const QString &modo)
{
    if (m_estado != "abierto") return;
    m_olvido.start();
    for (const auto &v : std::as_const(m_lista))
        if (const auto c = v.toMap(); c["id"] == id && c["protegida"].toBool()) { Q_EMIT fallo("Esa cuenta pide la contraseña maestra cada vez: ábrela en Bitwarden"); return; }
    const QByteArray q = QUrl::toPercentEncoding(id);
    if (modo == "codigo") {
        pedir("GET", "/object/totp/" + q, {}, [this](bool ok, const QJsonObject &o) {
            if (!ok) { Q_EMIT fallo("Esa cuenta no tiene código de verificación"); return; }
            m_texto = o["data"]["data"].toString();
            Q_EMIT preparado();
        });
        return;
    }
    pedir("GET", "/object/item/" + q, {}, [this, modo](bool ok, const QJsonObject &o) {
        const auto g = o["data"]["login"].toObject();
        const QString u = g["username"].toString(), c = g["password"].toString();
        m_texto = modo == "usuario" ? u : modo == "clave" ? c : u.isEmpty() ? c : c.isEmpty() ? u : u + '\t' + c;
        if (!ok || m_texto.isEmpty()) { Q_EMIT fallo("Esa cuenta no tiene nada que escribir"); return; }
        Q_EMIT preparado();
    });
}

void Claves::descartar()
{
    m_texto.fill(QChar(0));
    m_texto.clear();
    if (m_corte) *m_corte = true;
}

namespace {
struct Teclado {
    org_kde_kwin_fake_input *f = nullptr;
    static void alta(void *d, wl_registry *r, uint32_t n, const char *i, uint32_t v)
    {
        if (!strcmp(i, "org_kde_kwin_fake_input") && v >= 6)
            static_cast<Teclado *>(d)->f = static_cast<org_kde_kwin_fake_input *>(wl_registry_bind(r, n, &org_kde_kwin_fake_input_interface, 6));
    }
    static void baja(void *, wl_registry *, uint32_t) {}
};
}

bool Claves::permiso()
{
    Teclado k;
    static const wl_registry_listener oyente = {Teclado::alta, Teclado::baja};
    auto *d = wl_display_connect(nullptr);
    if (!d) return false;
    wl_registry_add_listener(wl_display_get_registry(d), &oyente, &k);
    wl_display_roundtrip(d);
    wl_display_disconnect(d);
    return k.f;
}

// Teclea el texto en la ventana activa, en un hilo y con una conexión propia a KWin
void Claves::escribir()
{
    m_corte = std::make_shared<std::atomic_bool>(false);
    QList<uint32_t> t;
    for (const char32_t c : m_texto.toUcs4()) t << (c == '\t' ? XKB_KEY_Tab : xkb_utf32_to_keysym(c));
    m_texto.fill(QChar(0));
    m_texto.clear();
    std::thread([t = std::move(t), corte = m_corte, this]() mutable {
        using namespace std::chrono_literals;
        QString mal;
        Teclado k;
        static const wl_registry_listener oyente = {Teclado::alta, Teclado::baja};
        if (auto *d = wl_display_connect(nullptr)) {
            wl_registry_add_listener(wl_display_get_registry(d), &oyente, &k);
            wl_display_roundtrip(d);
            if (k.f) {
                org_kde_kwin_fake_input_authenticate(k.f, "Tahoe", "Escribir una contraseña elegida en el panel");
                for (const uint32_t s : t) {
                    if (*corte) { mal = "Has cambiado de ventana: he dejado de escribir"; break; }
                    org_kde_kwin_fake_input_keyboard_keysym(k.f, s, WL_KEYBOARD_KEY_STATE_PRESSED);
                    wl_display_roundtrip(d);
                    std::this_thread::sleep_for(6ms);
                    org_kde_kwin_fake_input_keyboard_keysym(k.f, s, WL_KEYBOARD_KEY_STATE_RELEASED);
                    if (wl_display_roundtrip(d) < 0) { mal = "KWin ha cortado la escritura"; break; }
                    std::this_thread::sleep_for(s == XKB_KEY_Tab ? 120ms : 6ms);
                }
                org_kde_kwin_fake_input_destroy(k.f);
            } else mal = "KWin no deja escribir a Tahoe";
            wl_display_flush(d);
            wl_display_disconnect(d);
        } else mal = "No hay conexión con KWin";
        t.fill(0);
        if (!mal.isEmpty()) QMetaObject::invokeMethod(this, [this, mal] { Q_EMIT fallo(mal); });
    }).detach(); // Claves vive tanto como el programa
}

void Claves::pegar(bool consola)
{
    std::thread([consola] {
        using namespace std::chrono_literals;
        Teclado k;
        static const wl_registry_listener oyente = {Teclado::alta, Teclado::baja};
        auto *d = wl_display_connect(nullptr);
        if (!d) return;
        wl_registry_add_listener(wl_display_get_registry(d), &oyente, &k);
        wl_display_roundtrip(d);
        if (k.f) {
            org_kde_kwin_fake_input_authenticate(k.f, "Tahoe", "Pegar lo elegido en el portapapeles");
            // teclas físicas (evdev), para que los modificadores cuenten: Ctrl 29, Mayús 42, V 47
            QList<uint32_t> t{29};
            if (consola) t << 42;
            t << 47;
            for (const uint32_t c : t) { org_kde_kwin_fake_input_keyboard_key(k.f, c, WL_KEYBOARD_KEY_STATE_PRESSED); wl_display_roundtrip(d); std::this_thread::sleep_for(12ms); }
            for (int i = t.size() - 1; i >= 0; --i) { org_kde_kwin_fake_input_keyboard_key(k.f, t[i], WL_KEYBOARD_KEY_STATE_RELEASED); wl_display_roundtrip(d); }
            org_kde_kwin_fake_input_destroy(k.f);
        }
        wl_display_flush(d);
        wl_display_disconnect(d);
    }).detach();
}

void Claves::iniciarSesion()
{
    QProcess::startDetached("konsole", {"-e", QDir::homePath() + "/.local/bin/tahoe-bitwarden"});
}
