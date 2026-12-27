// Dock, Spotlight y Apps en un solo proceso.
#include "agenda.h"
#include "airpods.h"
#include "alarmas.h"
#include "capturas.h"
#include "copias.h"
#include "claves.h"
#include "principal.h"
#include "tiempo.h"
#include <KGlobalAccel>
#include <KGlobalShortcutInfo>
#include <KIO/ApplicationLauncherJob>
#include <KIO/OpenUrlJob>
#include <KService>
#include <KWindowEffects>
#include <QAction>
#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingReply>
#include <QDir>
#include <QFileSystemWatcher>
#include <QFont>
#include <QImageReader>
#include <QPainterPath>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QStyleHints>
#include <QTimer>

class Shell : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.tahoe.Shell")
    Q_PROPERTY(bool liquido READ liquido NOTIFY liquidoChanged)
    Q_PROPERTY(QStringList lanzadores READ lanzadores WRITE setLanzadores NOTIFY lanzadoresChanged)
public:
    using QObject::QObject;
    // ¿Está cargado el efecto de cristal con refracción? Si no, KWin pone el desenfoque normal.
    bool liquido() const { return m_liquido; }
    void mirarCristal()
    {
        auto m = QDBusMessage::createMethodCall("org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "isEffectLoaded");
        m << QStringLiteral("tahoe_cristal");
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
            const QDBusPendingReply<bool> r = *w;
            if (const bool l = !r.isError() && r.value(); l != m_liquido) { m_liquido = l; Q_EMIT liquidoChanged(); }
            w->deleteLater();
        });
    }
    // ¿Es oscura la franja del fondo que queda bajo la barra? Con eso la barra elige letra blanca o negra.
    void mirarFondo()
    {
        const QString conf = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + "/plasma-org.kde.plasma.desktop-appletsrc";
        if (!m_vigia.files().contains(conf)) m_vigia.addPath(conf); // Plasma lo reemplaza entero al guardar
        QFile f(conf);
        if (!f.open(QIODevice::ReadOnly)) return;
        static const QRegularExpression re(QStringLiteral("\\]\\[Wallpaper\\]\\[org\\.kde\\.image\\]\\[General\\]\n[^\\[]*?\\bImage=([^\n]+)"));
        QString ruta = re.match(QString::fromUtf8(f.readAll())).captured(1);
        if (ruta.startsWith("file:")) ruta = QUrl(ruta).toLocalFile();
        if (QFileInfo(ruta).isDir()) { // paquete de fondo de KDE
            const QDir d(ruta + "/contents/images");
            const auto l = d.entryList(QDir::Files, QDir::Size);
            ruta = l.isEmpty() ? QString() : d.filePath(l.first());
        }
        const QString marca = ruta + QFileInfo(ruta).lastModified().toString(Qt::ISODate);
        if (ruta.isEmpty() || marca == m_marca) return;
        QImageReader lector(ruta);
        lector.setScaledSize(QSize(96, 60));
        const QImage im = lector.read().convertToFormat(QImage::Format_Grayscale8);
        if (im.isNull()) return;
        m_marca = marca;
        int s = 0;
        for (int y = 0; y < 2; ++y) for (int x = 0; x < im.width(); ++x) s += im.constScanLine(y)[x];
        m_oscuro = s / (2 * im.width()) < 140;
        Q_EMIT fondoCambiado(m_oscuro);
    }
    void ponerAlarmas(Alarmas *a)
    {
        m_alarmas = a;
        connect(a, &Alarmas::suena, this, [this] { Q_EMIT alarmaCambiada(alarmaSonando()); });
    }
    void ponerAirPods(const QString &r) { if (r != m_airpods) { m_airpods = r; Q_EMIT airpodsCambiado(r); } }
    // Los demás monitores: el fondo de la principal (salvo que se les haya puesto otro a mano) y la misma barra. El dock no.
    void igualarMonitores()
    {
        if (QGuiApplication::screens().size() < 2) return;
        auto m = QDBusMessage::createMethodCall("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript");
        // La barra, solo al conectar: si Plasma no la dejara donde toca, no se crean más
        m << QStringLiteral("const crear = %1;").arg(m_barras ? "true" : "false") + QStringLiteral(R"JS(
const G = ['Wallpaper', 'org.kde.image', 'General'];
const leer = (d, k) => { d.currentConfigGroup = G; return String(d.readConfig(k) || '') };
const pri = desktops().find(d => d.screen === 0);
if (pri && pri.wallpaperPlugin === 'org.kde.image' && leer(pri, 'Image')) {
    const img = leer(pri, 'Image');
    desktops().filter(d => d.screen > 0 && d.wallpaperPlugin === 'org.kde.image').forEach(d => {
        const suyo = leer(d, 'Image'), nuestro = leer(d, 'FondoIgualado');
        if (suyo === img || (suyo && suyo !== nuestro)) return;
        ['FillMode', 'Blur', 'Color'].forEach(k => { const x = leer(pri, k); if (x) { d.currentConfigGroup = G; d.writeConfig(k, x) } });
        d.currentConfigGroup = G; d.writeConfig('FondoIgualado', img); d.writeConfig('Image', img);
        d.reloadConfig();
    });
}
const barra = panels().find(p => p.screen === 0 && p.location === 'top');
if (barra && crear) for (let s = 1; s < screenCount; s++) {
    if (panels().some(p => p.screen === s && p.location === 'top')) continue;
    const n = new Panel('org.kde.panel');
    n.screen = s; n.location = 'top'; n.height = barra.height; n.floating = false;
    barra.currentConfigGroup = ['General'];
    String(barra.readConfig('AppletOrder')).split(';').forEach(id => {
        const a = barra.widgetById(Number(id));
        // Sin bandeja: una segunda, al nacer, carga los avisos de KDE y se los quita a tahoe-shell
        if (a && a.type !== 'org.kde.plasma.systemtray') n.addWidget(a.type);
    });
}
)JS");
        m_barras = false;
        QDBusConnection::sessionBus().asyncCall(m);
    }
    void vigilarFondo()
    {
        m_espera.setSingleShot(true);
        m_espera.setInterval(400);
        connect(&m_vigia, &QFileSystemWatcher::fileChanged, &m_espera, qOverload<>(&QTimer::start));
        connect(&m_espera, &QTimer::timeout, this, &Shell::mirarFondo);
        // Tras conectar un monitor se espera a que Plasma recupere lo que ya tuviera guardado para él
        m_monitores.setSingleShot(true);
        m_monitores.setInterval(3000);
        connect(qApp, &QGuiApplication::screenAdded, &m_monitores, [this] { m_barras = true; m_monitores.start(); });
        connect(&m_vigia, &QFileSystemWatcher::fileChanged, &m_monitores, qOverload<>(&QTimer::start));
        connect(&m_monitores, &QTimer::timeout, this, &Shell::igualarMonitores);
        m_monitores.start();
        mirarFondo();
    }
    // La tecla de la cámara cierra la tapa y la desconecta del USB. Nadie avisa en pantalla: se nota porque cambia /dev/video*.
    static bool hayCamara()
    {
        const QString base = QStringLiteral("/sys/class/video4linux/");
        for (const auto &v : QDir(base).entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            QFile f(QFileInfo(base + v + "/device").canonicalFilePath() + "/../removable"); // «fixed»: integrada, no una webcam aparte
            if (f.open(QIODevice::ReadOnly) && f.readAll().trimmed() == "fixed") return true;
        }
        return false;
    }
    void vigilarCamara()
    {
        m_camara = hayCamara();
        m_esperaCam.setSingleShot(true);
        m_esperaCam.setInterval(120);
        connect(&m_dev, &QFileSystemWatcher::directoryChanged, &m_esperaCam, qOverload<>(&QTimer::start));
        connect(&m_esperaCam, &QTimer::timeout, this, [this] {
            const bool h = hayCamara();
            if (h == m_camara) return;
            m_camara = h;
            osdTexto(h ? QStringLiteral("camera-web-symbolic") : QStringLiteral("camera-disabled-symbolic"), h ? QStringLiteral("Cámara activada") : QStringLiteral("Cámara desactivada"));
        });
        m_dev.addPath(QStringLiteral("/dev"));
    }
    // Zona de cristal: región redondeada que KWin desenfoca
    Q_INVOKABLE void cristal(QQuickWindow *w, qreal x, qreal y, qreal an, qreal al, qreal r)
    {
        if (!w) return;
        QPainterPath p;
        p.addRoundedRect(QRectF(x, y, an, al), r, r);
        const QRegion reg(p.toFillPolygon().toPolygon());
        KWindowEffects::enableBlurBehind(w, true, reg);
        KWindowEffects::enableBackgroundContrast(w, false);
        w->update(); // la región se aplica con el siguiente fotograma
    }
    Q_INVOKABLE void ponerAnchoDock(int a) { m_anchoDock = a; }
    Q_INVOKABLE void cristales(QQuickWindow *w, const QVariantList &l)
    {
        QRegion reg;
        for (const auto &v : l) {
            const auto m = v.toMap();
            QPainterPath p;
            p.addRoundedRect(QRectF(m["x"].toReal(), m["y"].toReal(), m["w"].toReal(), m["h"].toReal()), m["r"].toReal(), m["r"].toReal());
            reg += QRegion(p.toFillPolygon().toPolygon());
        }
        if (!w) return;
        KWindowEffects::enableBlurBehind(w, !reg.isEmpty(), reg);
        w->update();
    }
    // Lanza una orden sin esperar; siempre con argumentos separados, nunca por una shell
    Q_INVOKABLE void orden(const QStringList &c) { if (!c.isEmpty()) QProcess::startDetached(c.first(), c.mid(1)); }
    // Ejecuta una consulta y entrega su salida en leido()
    Q_INVOKABLE void leer(const QString &clave, const QStringList &c)
    {
        auto *p = new QProcess(this);
        connect(p, &QProcess::finished, this, [=, this] { Q_EMIT leido(clave, QString::fromUtf8(p->readAllStandardOutput())); p->deleteLater(); });
        connect(p, &QProcess::errorOccurred, this, [=](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) p->deleteLater(); });
        p->start(c.first(), c.mid(1));
    }
    // Icono de quien suena: PipeWire casi nunca lo dice, así que se busca su aplicación
    Q_INVOKABLE QString iconoDe(const QString &nombre, const QString &binario, const QString &suyo)
    {
        const QString clave = nombre + '\n' + binario;
        if (const auto i = m_iconos.constFind(clave); i != m_iconos.cend()) return *i;
        QString r;
        const QString b = QFileInfo(binario).fileName();
        for (const auto &s : KService::allServices()) {
            if (!s->isApplication() || s->icon().isEmpty()) continue;
            const QString ej = QFileInfo(s->exec().section(' ', 0, 0)).fileName();
            if (s->name().compare(nombre, Qt::CaseInsensitive) == 0) { r = s->icon(); break; }
            if (r.isEmpty() && !b.isEmpty() && (ej == b || s->desktopEntryName().compare(b, Qt::CaseInsensitive) == 0)) r = s->icon();
        }
        if (r.isEmpty()) r = suyo;
        return m_iconos[clave] = r;
    }
    Q_INVOKABLE void lanzarPorNombre(const QString &n)
    {
        for (const auto &s : KService::allServices())
            if (s->isApplication() && !s->noDisplay() && s->name().contains(n, Qt::CaseInsensitive)) { (new KIO::ApplicationLauncherJob(s))->start(); return; }
    }
    // Zona que recibe el ratón; fuera de ella los clics pasan a lo que haya debajo
    Q_INVOKABLE void raton(QQuickWindow *w, qreal x, qreal y, qreal an, qreal al)
    {
        if (w) w->setMask(QRect(qRound(x), qRound(y), qRound(an), qRound(al)));
    }
    Q_INVOKABLE QVariantList apps() const
    {
        QVariantList l;
        for (const auto &s : KService::allServices()) {
            if (!s->isApplication() || s->noDisplay() || !s->showInCurrentDesktop() || s->exec().isEmpty()) continue;
            l << QVariantMap{{"nombre", s->name()}, {"icono", s->icon()}, {"id", s->storageId()},
                             {"extra", s->genericName() + ' ' + s->keywords().join(' ')}};
        }
        std::sort(l.begin(), l.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap()["nombre"].toString().localeAwareCompare(b.toMap()["nombre"].toString()) < 0;
        });
        return l;
    }
    Q_INVOKABLE void lanzar(const QString &id)
    {
        if (auto s = KService::serviceByStorageId(id)) (new KIO::ApplicationLauncherJob(s))->start();
    }
    Q_INVOKABLE void abrir(const QString &url) { (new KIO::OpenUrlJob(QUrl(url)))->start(); }
    Q_INVOKABLE double prueba() const { return qEnvironmentVariableIntValue("TAHOE_CURSOR"); }
    Q_INVOKABLE void ponerEscritorio(bool ver)
    {
        auto m = QDBusMessage::createMethodCall("org.kde.KWin", "/KWin", "org.kde.KWin", "showDesktop");
        m << ver;
        QDBusConnection::sessionBus().asyncCall(m);
    }
    Q_INVOKABLE void ponerConsumo(const QString &t) { if (t != m_consumo) { m_consumo = t; Q_EMIT consumoCambiado(t); } }
    Q_INVOKABLE QString casa() const { return QDir::homePath(); }

    QStringList lanzadores() const
    {
        return QSettings("tahoe", "dock").value("lanzadores", QStringList{
            "applications:org.tahoe.finder.desktop", "applications:zen.desktop", "applications:slack.desktop",
            "applications:teams-pwa.desktop", "applications:t3code.desktop", "applications:com.microsoft.VSCode.desktop",
            "applications:bitwarden.desktop", "applications:org.kde.konsole.desktop", "applications:io.dbeaver.DBeaver.desktop",
            "applications:org.telegram.desktop.desktop", "applications:spotifast.desktop", "applications:systemsettings.desktop"}).toStringList();
    }
    void setLanzadores(const QStringList &l)
    {
        if (l == lanzadores()) return;
        QSettings("tahoe", "dock").setValue("lanzadores", l);
        Q_EMIT lanzadoresChanged();
    }
public Q_SLOTS:
    Q_SCRIPTABLE void spotlight() { Q_EMIT pedirSpotlight(); }
    Q_SCRIPTABLE void buscar(const QString &t) { Q_EMIT pedirSpotlight(); Q_EMIT escribir(t); }
    Q_SCRIPTABLE bool fondoOscuro() { return m_oscuro; }
    // Ancho del cristal del Dock en reposo, para que Mission Control lo dibuje detrás
    Q_SCRIPTABLE bool modoOscuro() { return QGuiApplication::styleHints()->colorScheme() == Qt::ColorScheme::Dark; }
    Q_SCRIPTABLE int anchoDock() { return m_anchoDock; }
    Q_SCRIPTABLE void avisos() { Q_EMIT pedirAvisos(); }
    // Indicador de la barra: «claude=81,codex=100»; «!» si algún límite está casi agotado
    Q_SCRIPTABLE void consumo() { Q_EMIT pedirConsumo(); }
    Q_SCRIPTABLE QString consumoResumen() { return m_consumo; }
    // Para la pantalla de bloqueo: «07:30\tEtiqueta», o nada si no suena
    Q_SCRIPTABLE QString alarmaSonando() { const auto s = m_alarmas->sonando(); return s.isEmpty() ? QString() : s["hora"].toString() + "\t" + s["etiqueta"].toString(); }
    Q_SCRIPTABLE QString airpodsResumen() { return m_airpods; }
    Q_SCRIPTABLE void alarmaParar() { m_alarmas->parar(); }
    Q_SCRIPTABLE void alarmaPosponer() { m_alarmas->posponer(); }
    Q_SCRIPTABLE void portapapeles() { Q_EMIT pedirCopias(); }
    Q_SCRIPTABLE void captura() { Q_EMIT pedirCaptura(); }
    Q_SCRIPTABLE void contrasenas() { Q_EMIT pedirClaves(); }
    Q_SCRIPTABLE void control() { Q_EMIT pedirControl(); }
    Q_SCRIPTABLE void aplicaciones() { Q_EMIT pedirApps(); }
    // Gestos de pellizco (los manda el efecto tahoe_mision)
    Q_SCRIPTABLE void juntar() { conEscritorio([this](bool a) { if (a) ponerEscritorio(false); else Q_EMIT juntado(); }); }
    Q_SCRIPTABLE void separar() { Q_EMIT separado(); }
    // Volumen y brillo: Plasma los anuncia y aquí se pintan
    void osdProgreso(const QString &icono, int n, int maximo, const QString &texto) { Q_EMIT progreso(icono, n, maximo, texto); }
    void osdTexto(const QString &icono, const QString &texto) { Q_EMIT aviso(icono, texto); }
Q_SIGNALS:
    void progreso(const QString &icono, int n, int maximo, const QString &texto);
    void aviso(const QString &icono, const QString &texto);
    Q_SCRIPTABLE void fondoCambiado(bool oscuro);
    void liquidoChanged();
    void lanzadoresChanged();
    void pedirSpotlight();
    void pedirApps();
    void pedirClaves();
    void pedirCopias();
    void pedirCaptura();
    void pedirConsumo();
    Q_SCRIPTABLE void alarmaCambiada(const QString &cual);
    Q_SCRIPTABLE void airpodsCambiado(const QString &resumen);
    Q_SCRIPTABLE void consumoCambiado(const QString &resumen);
    void pedirControl();
    void pedirAvisos();
    void leido(const QString &clave, const QString &texto);
    void escribir(const QString &texto);
    void juntado();
    void separado();
private:
    void conEscritorio(std::function<void(bool)> f)
    {
        auto m = QDBusMessage::createMethodCall("org.kde.KWin", "/KWin", "org.freedesktop.DBus.Properties", "Get");
        m << QStringLiteral("org.kde.KWin") << QStringLiteral("showingDesktop");
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [w, f] {
            const QDBusPendingReply<QDBusVariant> r = *w;
            f(!r.isError() && r.value().variant().toBool());
            w->deleteLater();
        });
    }
    bool m_liquido = false;
    int m_anchoDock = 0;
    bool m_oscuro = false;
    QString m_marca;
    QString m_airpods;
    QHash<QString, QString> m_iconos;
    QString m_consumo;
    QTimer m_monitores;
    bool m_barras = true;
    Alarmas *m_alarmas = nullptr;
    QFileSystemWatcher m_vigia;
    QTimer m_espera;
    bool m_camara = false;
    QFileSystemWatcher m_dev;
    QTimer m_esperaCam;
};

int main(int argc, char **argv)
{
    if (argc > 1 && !qstrcmp(argv[1], "--permiso")) { // comprobación para el panel de contraseñas
        const bool si = Claves::permiso();
        puts(si ? "KWin deja teclear" : "KWin no deja teclear");
        return !si;
    }
    QQuickWindow::setDefaultAlphaBuffer(true);
    QApplication app(argc, argv);
    app.setApplicationName("tahoe-shell");
    app.setApplicationDisplayName("Tahoe");
    app.setDesktopFileName("org.tahoe.shell");
    app.setQuitOnLastWindowClosed(false);
    app.setQuitLockEnabled(false); // si no, el proceso acaba al terminar cualquier KJob
    QFont f(QStringLiteral("Inter"));
    f.setPixelSize(13);
    app.setFont(f);

    auto bus = QDBusConnection::sessionBus();
    if (!bus.registerService("org.tahoe.Shell")) return 0; // ya hay uno en marcha
    Alarmas alarmas;
    Shell shell;
    shell.ponerAlarmas(&alarmas);
    bus.registerObject("/Shell", &shell, QDBusConnection::ExportScriptableSlots | QDBusConnection::ExportScriptableSignals);

    // KDE trae ocupadas algunas (la tecla Windows sola abría su lanzador, que ya no está): se le quitan
    const auto libres = [](const QList<QKeySequence> &teclas) {
        bool chocan = false;
        for (const auto &k : teclas) for (const auto &o : KGlobalAccel::globalShortcutsByKey(k)) {
            if (o.componentUniqueName() == QLatin1String("tahoe-shell")) continue;
            chocan = true;
            auto m = QDBusMessage::createMethodCall("org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel", "setForeignShortcutKeys");
            QList<QKeySequence> resto = o.keys();
            for (const auto &x : teclas) resto.removeAll(x);
            m << QStringList{o.componentUniqueName(), o.uniqueName(), o.componentFriendlyName(), o.friendlyName()} << QVariant::fromValue(resto);
            QDBusConnection::sessionBus().call(m);
        }
        return chocan;
    };
    auto atajo = [&](const char *id, const QString &texto, const QKeySequence &k, void (Shell::*fn)()) {
        auto *a = new QAction(texto, &app);
        a->setObjectName(QLatin1String(id));
        QObject::connect(a, &QAction::triggered, &shell, fn);
        const bool chocan = libres({k});
        KGlobalAccel::self()->setDefaultShortcut(a, {k});
        KGlobalAccel::self()->setShortcut(a, {k}, chocan ? KGlobalAccel::NoAutoloading : KGlobalAccel::Autoloading);
    };
    atajo("spotlight", "Abrir Spotlight", QKeySequence(Qt::META | Qt::Key_Space), &Shell::spotlight);
    atajo("aplicaciones", "Abrir Apps", QKeySequence(Qt::META | Qt::Key_A), &Shell::aplicaciones);
    atajo("inicio", "Abrir Apps con la tecla Windows", QKeySequence(Qt::Key_Meta), &Shell::aplicaciones);

    atajo("control", "Abrir el Centro de control", QKeySequence(Qt::META | Qt::Key_C), &Shell::control);

    atajo("claves", "Escribir una contraseña de Bitwarden", QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_P), &Shell::contrasenas);
    atajo("avisos", "Abrir el Centro de notificaciones", QKeySequence(Qt::META | Qt::Key_N), &Shell::avisos);
    atajo("copias", "Abrir el historial del portapapeles", QKeySequence(Qt::META | Qt::Key_V), &Shell::portapapeles);
    atajo("consumo", "Abrir el consumo de IA", QKeySequence(Qt::META | Qt::Key_U), &Shell::consumo);
    shell.mirarCristal();
    shell.vigilarFondo();
    shell.vigilarCamara();
    bus.connect("org.kde.plasmashell", "/org/kde/osdService", "org.kde.osdService", "osdProgress", &shell, SLOT(osdProgreso(QString,int,int,QString)));
    bus.connect("org.kde.plasmashell", "/org/kde/osdService", "org.kde.osdService", "osdText", &shell, SLOT(osdTexto(QString,QString)));
    Claves claves;
    Capturas capturas;
    Copias copias;
    const auto capturar = [&](const char *id, const QString &texto, const QList<QKeySequence> &k, void (Capturas::*fn)()) {
        auto *a = new QAction(texto, &app);
        a->setObjectName(QLatin1String(id));
        QObject::connect(a, &QAction::triggered, &capturas, fn);
        libres(k);
        KGlobalAccel::self()->setDefaultShortcut(a, k);
        KGlobalAccel::self()->setShortcut(a, k, KGlobalAccel::NoAutoloading);
    };
    capturar("captura", "Capturar una zona o una ventana", {QKeySequence(Qt::Key_Print), QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_S)}, &Capturas::elegir);
    capturar("captura-entera", "Capturar la pantalla entera", {QKeySequence(Qt::SHIFT | Qt::Key_Print)}, &Capturas::entera);
    QObject::connect(&shell, &Shell::pedirCaptura, &capturas, &Capturas::elegir);
    Agenda agenda;
    Tiempo tiempo;
    AirPods airpods;
    QObject::connect(&airpods, &AirPods::cambiado, &shell, [&] { shell.ponerAirPods(airpods.resumen()); });
    QTimer::singleShot(2000, &shell, [&] { Q_EMIT shell.airpodsCambiado(shell.airpodsResumen()); }); // la barra puede tener lo de antes de un reinicio
    QQmlApplicationEngine e;
    e.addImageProvider("captura", new FotosCaptura(&capturas));
    e.rootContext()->setContextProperty("capturas", &capturas);
    e.rootContext()->setContextProperty("copias", &copias);
    e.rootContext()->setContextProperty("shell", &shell);
    e.rootContext()->setContextProperty("claves", &claves);
    e.rootContext()->setContextProperty("agenda", &agenda);
    e.rootContext()->setContextProperty("tiempo", &tiempo);
    e.rootContext()->setContextProperty("alarmas", &alarmas);
    e.rootContext()->setContextProperty("airpods", &airpods);
    QObject::connect(&e, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    e.loadFromModule("Tahoe", "Main");
    // Al suspender, KWin quita la pantalla y las ventanas ancladas mueren con ella: las que deben verse se crean de nuevo
    QTimer vuelve;
    vuelve.setSingleShot(true);
    vuelve.setInterval(250);
    bool deNuevo = false; // con una pantalla recién llegada se rehacen todas; si solo cambia la principal, las que estén en otra
    Principal principal([&vuelve] { vuelve.start(); });
    QObject::connect(&app, &QGuiApplication::screenAdded, &vuelve, [&] { deNuevo = true; vuelve.start(); });
    QObject::connect(&vuelve, &QTimer::timeout, &app, [&] {
        auto *donde = principal.pantalla();
        for (auto *w : QGuiApplication::allWindows()) {
            const QVariant debe = w->property("debeVerse"); // solo la tienen las que van en la principal
            if (!debe.isValid() || (!deNuevo && w->screen() == donde && w->isVisible() == debe.toBool())) continue;
            w->setVisible(false);
            w->destroy();
            w->setScreen(donde);
            if (debe.toBool()) w->setVisible(true);
        }
        deNuevo = false;
        shell.mirarCristal();
    });
    // Plasma puede volver a poner la barra flotante al cambiar de pantalla
    QTimer::singleShot(4000, &app, [&shell] {
        shell.mirarCristal();
        auto m = QDBusMessage::createMethodCall("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript");
        // Las barras guardadas de monitores que ahora no están no se tocan: Plasma 6.8 se cae al preguntarles
        m << QStringLiteral("panels().filter(p => p.screen >= 0 && p.screen < screenCount).forEach(p => { if (p.location == 'top' && p.floating) { p.floating = false; p.height = 30 } })");
        QDBusConnection::sessionBus().asyncCall(m);
    });
    return app.exec();
}
#include "main.moc"
