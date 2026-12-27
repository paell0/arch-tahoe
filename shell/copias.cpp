#include "copias.h"
#include <KSystemClipboard>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeData>
#include <QBuffer>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>

static constexpr int TopeTexto = 2 << 20, TopeImagen = 40 << 20, Buscable = 20000, Cuantas = 120, Imagenes = 30;
static QString sitio()
{
    const QString d = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/tahoe/copias");
    QDir().mkpath(d);
    QFile::setPermissions(d, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return d;
}
static bool volcar(const QString &r, const QByteArray &d)
{
    QSaveFile f(r);
    if (!f.open(QIODevice::WriteOnly)) return false;
    f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    f.write(d);
    return f.commit();
}
static QByteArray sacar(const QString &r) { QFile f(r); return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray(); }
QString Copias::ruta(const QString &id, const QString &fin) const { return sitio() + '/' + id + fin; }

Copias::Copias(QObject *padre) : QObject(padre)
{
    for (const auto &v : QJsonDocument::fromJson(sacar(sitio() + "/indice.json")).array()) {
        const auto o = v.toObject();
        Copia c{o["id"].toString(), o["tipo"].toString(), {}, QByteArray::fromHex(o["huella"].toString().toLatin1()), o["largo"].toInt(), o["ancho"].toInt(), o["alto"].toInt(), o["cuando"].toInteger(), o["fija"].toBool(), o["html"].toBool()};
        if (QUuid::fromString('{' + c.id + '}').isNull()) continue;
        if (c.tipo == "imagen") { if (!QFile::exists(ruta(c.id, ".png"))) continue; }
        else { c.texto = QString::fromUtf8(sacar(ruta(c.id, ".txt"))).left(Buscable); if (c.texto.isEmpty()) continue; }
        m_l << c;
    }
    m_espera.setSingleShot(true);
    m_espera.setInterval(180); // algunos programas lo cambian varias veces seguidas
    connect(&m_espera, &QTimer::timeout, this, &Copias::leer);
    m_guardar.setSingleShot(true);
    m_guardar.setInterval(800);
    connect(&m_guardar, &QTimer::timeout, this, &Copias::escribir);
    connect(KSystemClipboard::instance(), &KSystemClipboard::changed, this, [this](QClipboard::Mode m) { if (m == QClipboard::Clipboard) m_espera.start(); });
}
void Copias::leer()
{
    const auto *m = KSystemClipboard::instance()->mimeData(QClipboard::Clipboard);
    if (!m || m->hasFormat("x-kde-passwordManagerHint") || m->hasFormat("application/x-tahoe-copia")) return;
    Copia c;
    QByteArray datos, html;
    if (m->hasUrls() && m->urls().first().isLocalFile()) {
        c.tipo = QStringLiteral("archivos");
        QStringList l;
        for (const auto &u : m->urls()) l << u.toString(QUrl::FullyEncoded);
        c.texto = l.join('\n');
        datos = c.texto.toUtf8();
        c.largo = l.size();
    } else if (m->hasText() && !m->text().trimmed().isEmpty()) {
        const QString t = m->text();
        datos = t.toUtf8();
        if (datos.size() > TopeTexto) return;
        c.tipo = QStringLiteral("texto");
        c.texto = t.left(Buscable);
        c.largo = t.size();
        if (m->hasHtml()) { html = m->html().toUtf8(); if (html.size() > TopeTexto) html.clear(); }
    } else {
        datos = m->hasFormat("image/png") ? m->data("image/png") : QByteArray();
        QImage i;
        if (!datos.isEmpty()) i.loadFromData(datos, "PNG");
        else if (m->hasImage()) {
            i = qvariant_cast<QImage>(m->imageData());
            QBuffer b(&datos);
            b.open(QIODevice::WriteOnly);
            i.save(&b, "PNG", 80);
        }
        if (i.isNull() || datos.isEmpty() || datos.size() > TopeImagen) return;
        c.tipo = QStringLiteral("imagen");
        c.ancho = i.width();
        c.alto = i.height();
    }
    meter(c, datos, html);
}
void Copias::meter(Copia c, const QByteArray &datos, const QByteArray &html)
{
    c.huella = QCryptographicHash::hash(c.tipo.toUtf8() + datos, QCryptographicHash::Sha256);
    c.cuando = QDateTime::currentSecsSinceEpoch();
    for (int i = 0; i < m_l.size(); ++i) if (m_l[i].huella == c.huella) { // ya estaba: sube
        m_l[i].cuando = c.cuando;
        m_l.move(i, 0);
        m_guardar.start();
        Q_EMIT cambio();
        return;
    }
    c.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
    c.html = !html.isEmpty();
    if (!volcar(ruta(c.id, c.tipo == "imagen" ? ".png" : ".txt"), datos)) return;
    if (c.html) volcar(ruta(c.id, ".html"), html);
    m_l.prepend(c);
    podar();
    m_guardar.start();
    Q_EMIT cambio();
}
void Copias::podar()
{
    int n = 0, im = 0;
    for (int i = 0; i < m_l.size();) {
        if (m_l[i].fija) { ++i; continue; }
        const bool es = m_l[i].tipo == "imagen";
        if (++n > Cuantas || (es && ++im > Imagenes)) soltar(m_l.takeAt(i));
        else ++i;
    }
}
void Copias::soltar(const Copia &c) { for (const char *f : {".png", ".txt", ".html"}) QFile::remove(ruta(c.id, f)); }
void Copias::escribir()
{
    QJsonArray a;
    for (const auto &c : m_l) a << QJsonObject{{"id", c.id}, {"tipo", c.tipo}, {"huella", QString::fromLatin1(c.huella.toHex())}, {"largo", c.largo}, {"ancho", c.ancho}, {"alto", c.alto}, {"cuando", c.cuando}, {"fija", c.fija}, {"html", c.html}};
    volcar(sitio() + "/indice.json", QJsonDocument(a).toJson(QJsonDocument::Compact));
}
static QString llano(const QString &t)
{
    QString r;
    for (const QChar c : t.normalized(QString::NormalizationForm_D)) if (c.category() != QChar::Mark_NonSpacing) r += c.toLower();
    return r;
}
QVariantList Copias::buscar(const QString &t) const
{
    const auto partes = llano(t).split(' ', Qt::SkipEmptyParts);
    QVariantList fijas, resto;
    for (const auto &c : m_l) {
        const QString en = c.tipo == "imagen" ? QStringLiteral("imagen captura foto") : c.tipo == "archivos" ? QStringLiteral("archivo ") + llano(QUrl::fromPercentEncoding(c.texto.toUtf8())) : partes.isEmpty() ? QString() : llano(c.texto);
        if (!std::all_of(partes.begin(), partes.end(), [&](const QString &p) { return en.contains(p); })) continue;
        QString ver = c.texto;
        if (c.tipo == "archivos") {
            QStringList n;
            for (const auto &u : c.texto.split('\n')) n << QUrl(u).fileName();
            ver = n.join(QStringLiteral(", "));
        }
        (c.fija ? fijas : resto) << QVariantMap{{"id", c.id}, {"tipo", c.tipo}, {"texto", ver.trimmed().left(300)}, {"largo", c.largo}, {"ancho", c.ancho}, {"alto", c.alto}, {"cuando", c.cuando}, {"fija", c.fija},
            {"archivo", c.tipo == "imagen" ? QUrl::fromLocalFile(ruta(c.id, ".png")).toString() : QString()}};
    }
    return fijas + resto;
}
bool Copias::poner(const QString &id)
{
    for (int i = 0; i < m_l.size(); ++i) {
        if (m_l[i].id != id) continue;
        const Copia c = m_l[i];
        const QByteArray d = sacar(ruta(id, c.tipo == "imagen" ? ".png" : ".txt"));
        if (d.isEmpty()) return false;
        auto *m = new QMimeData;
        if (c.tipo == "imagen") m->setData("image/png", d);
        else if (c.tipo == "archivos") {
            QList<QUrl> l;
            for (const auto &u : QString::fromUtf8(d).split('\n')) l << QUrl(u);
            m->setUrls(l);
        } else {
            m->setText(QString::fromUtf8(d));
            if (c.html) m->setHtml(QString::fromUtf8(sacar(ruta(id, ".html"))));
        }
        m->setData("application/x-tahoe-copia", "1"); // para no volver a leerlo
        KSystemClipboard::instance()->setMimeData(m, QClipboard::Clipboard);
        m_l[i].cuando = QDateTime::currentSecsSinceEpoch();
        m_l.move(i, 0);
        m_guardar.start();
        Q_EMIT cambio();
        return true;
    }
    return false;
}
void Copias::borrar(const QString &id)
{
    for (int i = 0; i < m_l.size(); ++i) if (m_l[i].id == id) { soltar(m_l.takeAt(i)); break; }
    m_guardar.start();
    Q_EMIT cambio();
}
void Copias::fijar(const QString &id, bool si)
{
    for (auto &c : m_l) if (c.id == id) c.fija = si;
    m_guardar.start();
    Q_EMIT cambio();
}
void Copias::vaciar()
{
    for (int i = m_l.size() - 1; i >= 0; --i) if (!m_l[i].fija) soltar(m_l.takeAt(i));
    m_guardar.start();
    Q_EMIT cambio();
}
