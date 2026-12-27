#include "tiempo.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrlQuery>

static QString conf() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/tahoe/tiempo.json"; }
static QString copia() { return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/tahoe/tiempo.json"; }
static QVariantMap leer(const QString &ruta)
{
    QFile f(ruta);
    return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object().toVariantMap() : QVariantMap();
}
static void escribir(const QString &ruta, const QVariantMap &m)
{
    QDir().mkpath(QFileInfo(ruta).path());
    QSaveFile f(ruta);
    if (f.open(QIODevice::WriteOnly) && f.setPermissions(QFile::ReadOwner | QFile::WriteOwner)) { f.write(QJsonDocument(QJsonObject::fromVariantMap(m)).toJson(QJsonDocument::Compact)); f.commit(); }
}

Tiempo::Tiempo(QObject *padre) : QObject(padre)
{
    m_red.setTransferTimeout(15000);
    m_sitio = leer(conf());
    if (const auto c = leer(copia()); !m_sitio.isEmpty() && c["sitio"] == m_sitio["nombre"]) { m_datos = c["datos"].toMap(); m_hora = c["hora"].toLongLong(); }
}

QNetworkReply *Tiempo::pedir(const QString &direccion, const QList<QPair<QString, QString>> &que)
{
    QUrl u(direccion);
    QUrlQuery q;
    for (const auto &[k, v] : que) q.addQueryItem(k, QString::fromLatin1(QUrl::toPercentEncoding(v)));
    u.setQuery(q);
    QNetworkRequest r(u);
    r.setHeader(QNetworkRequest::UserAgentHeader, "tiempo/1.0");
    auto *p = m_red.get(r);
    connect(p, &QNetworkReply::finished, p, &QObject::deleteLater);
    return p;
}

void Tiempo::olvidarBusqueda()
{
    ++m_busqueda;
    m_encontradas.clear();
    m_fallo.clear();
    Q_EMIT buscado();
}

void Tiempo::buscar(const QString &nombre)
{
    olvidarBusqueda();
    if (nombre.trimmed().size() < 2) return;
    auto *r = pedir("https://geocoding-api.open-meteo.com/v1/search", {{"name", nombre.trimmed()}, {"count", "5"}, {"language", "es"}});
    connect(r, &QNetworkReply::finished, this, [this, r, vez = m_busqueda] {
        if (vez != m_busqueda) return; // ya se ha buscado otra cosa
        for (const auto &v : QJsonDocument::fromJson(r->readAll()).object().toVariantMap()["results"].toList()) {
            const auto m = v.toMap();
            QStringList d;
            for (const auto &x : {m["admin2"].toString(), m["admin1"].toString(), m["country"].toString()}) if (!x.isEmpty() && x != m["name"].toString() && !d.contains(x)) d << x;
            // Dos decimales (alrededor de 1 km): de sobra para el tiempo
            m_encontradas << QVariantMap{{"nombre", m["name"]}, {"detalle", d.join(", ")}, {"lat", QString::number(m["latitude"].toDouble(), 'f', 2)}, {"lon", QString::number(m["longitude"].toDouble(), 'f', 2)}};
        }
        m_fallo = r->error() != QNetworkReply::NoError ? QStringLiteral("Sin conexión") : m_encontradas.isEmpty() ? QStringLiteral("No hay ninguna ciudad con ese nombre") : QString();
        Q_EMIT buscado();
    });
}

void Tiempo::elegir(int i)
{
    if (i < 0 || i >= m_encontradas.size()) return;
    m_sitio = m_encontradas[i].toMap();
    escribir(conf(), m_sitio);
    m_datos.clear();
    m_hora = 0;
    m_pidiendo = false;
    ++m_vez;
    olvidarBusqueda();
    refrescar();
    Q_EMIT cambiado();
}

void Tiempo::quitar()
{
    ++m_vez;
    m_pidiendo = false;
    m_sitio.clear();
    m_datos.clear();
    QFile::remove(conf());
    QFile::remove(copia());
    olvidarBusqueda();
    Q_EMIT cambiado();
}

void Tiempo::refrescar()
{
    if (m_sitio.isEmpty() || m_pidiendo || QDateTime::currentSecsSinceEpoch() - m_hora < 1200) return;
    m_pidiendo = true;
    auto *r = pedir("https://api.open-meteo.com/v1/forecast", {{"latitude", m_sitio["lat"].toString()}, {"longitude", m_sitio["lon"].toString()},
        {"current", "temperature_2m,apparent_temperature,weather_code,is_day"}, {"hourly", "temperature_2m,weather_code,precipitation_probability,is_day"},
        {"daily", "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"}, {"timezone", "auto"}, {"forecast_days", "16"}});
    connect(r, &QNetworkReply::finished, this, [this, r, vez = m_vez] {
        if (vez != m_vez) return; // era de otra ciudad
        m_pidiendo = false;
        const auto d = QJsonDocument::fromJson(r->readAll()).object().toVariantMap();
        if (r->error() != QNetworkReply::NoError || !d.contains("current") || !d.contains("hourly") || !d.contains("daily")) return; // se queda lo anterior
        m_datos = d;
        m_hora = QDateTime::currentSecsSinceEpoch();
        escribir(copia(), {{"sitio", m_sitio["nombre"]}, {"hora", m_hora}, {"datos", d}});
        Q_EMIT cambiado();
    });
}
