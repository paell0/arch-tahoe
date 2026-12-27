#include "agenda.h"
#include <KCalendarCore/ICalFormat>
#include <KCalendarCore/OccurrenceIterator>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimeZone>
#include <QUrl>
#include <algorithm>
using namespace KCalendarCore;

static QString conf() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/tahoe/calendarios.json"; }
static QString copia(const QString &id) { return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/tahoe/calendarios/" + id + ".ics"; }
// La dirección privada da acceso a la agenda entera: solo la lee su dueño
static bool escribir(const QString &ruta, const QByteArray &d)
{
    QDir().mkpath(QFileInfo(ruta).path());
    QSaveFile f(ruta);
    return f.open(QIODevice::WriteOnly) && f.setPermissions(QFile::ReadOwner | QFile::WriteOwner) && f.write(d) == d.size() && f.commit();
}

Agenda::Agenda(QObject *padre) : QObject(padre)
{
    QFile f(conf());
    if (f.open(QIODevice::ReadOnly))
        for (const auto &v : QJsonDocument::fromJson(f.readAll()).array()) {
            const auto o = v.toObject();
            Fuente x{o["id"].toString(), o["nombre"].toString(), o["url"].toString()};
            if (QFile c(copia(x.id)); c.open(QIODevice::ReadOnly)) cargar(x, c.readAll());
            m_fuentes << x;
        }
    m_red.setTransferTimeout(20000);
    m_red.setRedirectPolicy(QNetworkRequest::NoLessSafeRedirectPolicy);
    connect(this, &Agenda::cambiado, this, [this] { m_cercaHora = 0; });
    connect(&m_reloj, &QTimer::timeout, this, [this] { refrescar(); avisar(); });
    m_reloj.start(30000);
    QTimer::singleShot(3000, this, [this] { refrescar(true); });
}

Agenda::Fuente *Agenda::buscar(const QString &id)
{
    for (auto &f : m_fuentes) if (f.id == id) return &f;
    return nullptr;
}

QVariantList Agenda::fuentes() const
{
    QVariantList l;
    for (const auto &f : m_fuentes) if (!f.nueva) l << QVariantMap{{"id", f.id}, {"nombre", f.nombre}, {"fallo", f.fallo}};
    return l;
}

bool Agenda::guardar()
{
    QJsonArray a;
    for (const auto &f : m_fuentes) if (!f.nueva) a << QJsonObject{{"id", f.id}, {"nombre", f.nombre}, {"url", f.url}};
    return escribir(conf(), QJsonDocument(a).toJson());
}

bool Agenda::cargar(Fuente &f, const QByteArray &ics)
{
    if (!ics.left(2000).contains("BEGIN:VCALENDAR")) return false;
    auto c = MemoryCalendar::Ptr::create(QTimeZone::systemTimeZone());
    ICalFormat fmt;
    if (!fmt.fromRawString(c, ics)) return false;
    f.cal = c;
    if (f.nombre.isEmpty()) {
        static const QRegularExpression re(QStringLiteral("^X-WR-CALNAME[^:\r\n]*:([^\r\n]+)"), QRegularExpression::MultilineOption);
        f.nombre = re.match(QString::fromUtf8(ics)).captured(1).replace("\\,", ",").trimmed();
        if (f.nombre.isEmpty()) f.nombre = QUrl(f.url).host();
    }
    return true;
}

void Agenda::anadir(const QString &direccion)
{
    QString d = direccion.trimmed();
    if (d.startsWith("webcal://", Qt::CaseInsensitive)) d.replace(0, 6, "https");
    const QUrl u(d, QUrl::StrictMode);
    const bool prueba = qEnvironmentVariableIsSet("TAHOE_PRUEBAS") && u.isLocalFile();
    if (!prueba && (u.scheme() != "https" || u.host().isEmpty())) { Q_EMIT anadido(QStringLiteral("La dirección tiene que empezar por https:// o webcal://")); return; }
    const QString id = QString::fromLatin1(QCryptographicHash::hash(d.toUtf8(), QCryptographicHash::Sha256).toHex().left(16));
    if (buscar(id)) { Q_EMIT anadido(QStringLiteral("Ese calendario ya está añadido")); return; }
    Fuente f{id, {}, d};
    f.nueva = true;
    m_fuentes << f;
    bajar(id);
}

void Agenda::quitar(const QString &id)
{
    m_fuentes.removeIf([&](const Fuente &f) { return f.id == id; });
    QFile::remove(copia(id));
    guardar();
    Q_EMIT cambiado();
}

void Agenda::refrescar(bool forzar)
{
    const qint64 t = QDateTime::currentSecsSinceEpoch();
    QStringList ids;
    for (const auto &f : m_fuentes) if (!f.nueva && t - f.bajado > (forzar ? 60 : 900)) ids << f.id;
    for (const auto &id : ids) bajar(id);
}

void Agenda::bajar(const QString &id)
{
    auto *f = buscar(id);
    f->bajado = QDateTime::currentSecsSinceEpoch();
    QNetworkRequest q{QUrl(f->url)};
    q.setHeader(QNetworkRequest::UserAgentHeader, "calendario/1.0");
    auto *r = m_red.get(q);
    ++m_bajando;
    connect(r, &QNetworkReply::downloadProgress, r, [r](qint64 n) { if (n > 30'000'000) r->abort(); });
    connect(r, &QNetworkReply::finished, this, [this, r, id] {
        r->deleteLater();
        --m_bajando;
        auto *f = buscar(id);
        if (!f) { Q_EMIT cambiado(); return; } // lo han quitado mientras bajaba
        const QByteArray d = r->readAll();
        const int http = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QString fallo;
        if (http == 401 || http == 403 || http == 404 || http == 410) fallo = QStringLiteral("La dirección ya no vale o no es la privada");
        else if (r->error() != QNetworkReply::NoError) fallo = QStringLiteral("Sin conexión con el calendario");
        else if (!cargar(*f, d)) fallo = QStringLiteral("Esa dirección no devuelve un calendario");
        else escribir(copia(id), d);
        f->fallo = fallo;
        if (f->nueva) {
            f->nueva = false;
            if (!fallo.isEmpty()) m_fuentes.removeIf([&](const Fuente &x) { return x.id == id; });
            else if (!guardar()) fallo = QStringLiteral("No se ha podido guardar");
            Q_EMIT anadido(fallo);
        }
        Q_EMIT cambiado();
    });
    Q_EMIT cambiado();
}

static QString reunion(const Event::Ptr &e)
{
    static const QRegularExpression re(QStringLiteral("https://(?:teams\\.microsoft\\.com/(?:l/meetup-join|meet)/|teams\\.live\\.com/meet/|meet\\.google\\.com/|[\\w.-]*zoom\\.us/(?:j|my)/|app\\.slack\\.com/huddle/)[^\\s\"'<>\\])]+"));
    for (const QString &t : {e->nonKDECustomProperty("X-MICROSOFT-SKYPETEAMSMEETINGURL"), e->nonKDECustomProperty("X-GOOGLE-CONFERENCE"), e->url().toString(), e->location(), e->description()})
        if (const auto m = re.match(t); m.hasMatch()) return m.captured();
    return {};
}

QVariantList Agenda::eventos(const QDate &desde, const QDate &hasta) const
{
    QVariantList l;
    if (!desde.isValid() || !hasta.isValid()) return l;
    for (const auto &f : m_fuentes) {
        if (!f.cal) continue;
        // Desde un mes antes: así entran los que empezaron antes y siguen
        OccurrenceIterator it(*f.cal, desde.addDays(-31).startOfDay(), hasta.endOfDay());
        while (it.hasNext()) {
            it.next();
            const auto e = it.incidence().dynamicCast<Event>();
            if (!e || e->status() == Incidence::StatusCanceled) continue;
            const bool todo = e->allDay();
            const QDateTime a = todo ? it.occurrenceStartDate() : it.occurrenceStartDate().toLocalTime();
            QDateTime b = todo ? it.occurrenceEndDate() : it.occurrenceEndDate().toLocalTime();
            if (!b.isValid() || b < a) b = a;
            QDate ult = b.date();
            if (!todo && b > a && b.time() == QTime(0, 0)) ult = ult.addDays(-1); // acaba a medianoche: ese día ya no
            for (QDate d = std::max(a.date(), desde); d <= std::min(ult, hasta); d = d.addDays(1))
                l << QVariantMap{{"dia", d.toString(Qt::ISODate)}, {"titulo", e->summary().isEmpty() ? QStringLiteral("(sin título)") : e->summary()},
                    {"todo", todo || (d > a.date() && d < ult)}, {"hora", d == a.date() ? a.toString("HH:mm") : QString()}, {"fin", d == ult && b > a ? b.toString("HH:mm") : QString()},
                    {"inicio", a.toSecsSinceEpoch()}, {"final", b.toSecsSinceEpoch()}, {"lugar", e->location().simplified()}, {"enlace", reunion(e)},
                    {"calendario", f.nombre}, {"id", e->uid() + QString::number(a.toSecsSinceEpoch())}};
        }
    }
    std::stable_sort(l.begin(), l.end(), [](const QVariant &x, const QVariant &y) {
        const auto p = x.toMap(), q = y.toMap();
        if (p["dia"] != q["dia"]) return p["dia"].toString() < q["dia"].toString();
        if (p["todo"] != q["todo"]) return p["todo"].toBool();
        return p["inicio"].toLongLong() < q["inicio"].toLongLong();
    });
    return l;
}

// Cinco minutos antes de cada evento con hora, un aviso; si es una videollamada, con el botón para entrar
void Agenda::avisar()
{
    const qint64 t = QDateTime::currentSecsSinceEpoch();
    if (t - m_cercaHora > 600) { m_cerca = eventos(QDate::currentDate(), QDate::currentDate().addDays(1)); m_cercaHora = t; }
    for (const auto &v : std::as_const(m_cerca)) {
        const auto e = v.toMap();
        const qint64 falta = e["inicio"].toLongLong() - t;
        const QString id = e["id"].toString(), enlace = e["enlace"].toString();
        if (e["todo"].toBool() || falta < -30 || falta > 300 || m_avisados.contains(id)) continue;
        m_avisados << id;
        const qint64 min = (falta + 59) / 60;
        QString texto = (min <= 0 ? QStringLiteral("Empieza ahora") : min == 1 ? QStringLiteral("Empieza en 1 minuto") : QStringLiteral("Empieza en %1 minutos").arg(min)) + ", a las " + e["hora"].toString();
        if (const QString lugar = e["lugar"].toString(); !lugar.isEmpty() && !lugar.startsWith("http")) texto += "\n" + lugar;
        QStringList a{"-a", "Calendario", "-i", "office-calendar", "-u", "critical"};
        if (!enlace.isEmpty()) a << "--action=entrar=Entrar";
        a << "--" << e["titulo"].toString() << texto.toHtmlEscaped();
        auto *p = new QProcess(this);
        connect(p, &QProcess::finished, this, [p, enlace] { if (p->readAllStandardOutput().trimmed() == "entrar") QDesktopServices::openUrl(QUrl(enlace)); p->deleteLater(); });
        connect(p, &QProcess::errorOccurred, p, [p](QProcess::ProcessError x) { if (x == QProcess::FailedToStart) p->deleteLater(); });
        p->start("notify-send", a);
    }
}
