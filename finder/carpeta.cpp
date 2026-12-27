#include "carpeta.h"
#include <KDirLister>
#include <KDirModel>
#include <KIO/Global>
#include <KIO/PreviewJob>
#include <QCryptographicHash>
#include <QLocale>
#include <QPixmap>

QCache<QString, QImage> Miniaturas::s_cache(220 * 1024); // KiB
QMutex Miniaturas::s_mutex;

QImage Miniaturas::requestImage(const QString &id, QSize *t, const QSize &)
{
    QMutexLocker l(&s_mutex);
    const QImage *i = s_cache.object(id);
    if (t) *t = i ? i->size() : QSize();
    return i ? *i : QImage();
}
void Miniaturas::guardar(const QString &c, const QImage &i)
{
    QMutexLocker l(&s_mutex);
    s_cache.insert(c, new QImage(i), std::max<qsizetype>(1, i.sizeInBytes() / 1024));
}
bool Miniaturas::hay(const QString &c) { QMutexLocker l(&s_mutex); return s_cache.contains(c); }
QString Miniaturas::clave(const KFileItem &f, int lado)
{
    // Una huella evita los problemas de escapar rutas dentro de otra URL
    const QByteArray h = f.url().toEncoded() + '|' + QByteArray::number(f.time(KFileItem::ModificationTime).toMSecsSinceEpoch()) + '|' + QByteArray::number(lado);
    return QString::fromLatin1(QCryptographicHash::hash(h, QCryptographicHash::Sha1).toHex());
}

static QString fecha(const QDateTime &d)
{
    static const QLocale es(QLocale::Spanish);
    if (!d.isValid()) return QStringLiteral("--");
    const QDate hoy = QDate::currentDate();
    const QString h = d.toString("H:mm");
    if (d.date() == hoy) return "hoy, " + h;
    if (d.date() == hoy.addDays(-1)) return "ayer, " + h;
    return es.toString(d.date(), "d MMM yyyy") + ", " + h;
}

Carpeta::Carpeta(QObject *p) : KDirSortFilterProxyModel(p), m_dir(new KDirModel(this))
{
    auto *l = m_dir->dirLister();
    l->setAutoErrorHandlingEnabled(false);
    l->setDelayedMimeTypes(true);
    setSourceModel(m_dir);
    setSortFoldersFirst(true);
    sort(KDirModel::Name, Qt::AscendingOrder);
    setDynamicSortFilter(true);
    connect(l, &KCoreDirLister::started, this, [this] { m_cargando = true; m_error.clear(); Q_EMIT cargandoChanged(); });
    auto fin = [this] { m_cargando = false; Q_EMIT cargandoChanged(); Q_EMIT listo(); };
    connect(l, &KCoreDirLister::completed, this, fin);
    connect(l, &KCoreDirLister::canceled, this, fin);
    connect(l, &KCoreDirLister::jobError, this, [this](KIO::Job *j) { m_error = j->errorString(); Q_EMIT cargandoChanged(); });
    // Si la carpeta abierta desaparece, se sube a la primera que exista
    connect(l, &KCoreDirLister::itemsDeleted, this, [this](const KFileItemList &x) {
        const auto antes = m_sel;
        for (const auto &f : x) m_sel.remove(f.url());
        if (antes != m_sel) Q_EMIT elegidosChanged();
    });
    connect(l, &KCoreDirLister::redirection, this, [this](const QUrl &, const QUrl &n) { m_url = n; Q_EMIT urlChanged(); });
    for (auto s : {&QAbstractItemModel::rowsInserted, &QAbstractItemModel::rowsRemoved}) connect(this, s, this, &Carpeta::cuentaChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &Carpeta::cuentaChanged);
    m_espera.setSingleShot(true);
    m_espera.setInterval(60);
    connect(&m_espera, &QTimer::timeout, this, &Carpeta::lanzarMinis);
}

void Carpeta::setUrl(const QUrl &u)
{
    if (u == m_url || !u.isValid()) return;
    m_url = u;
    m_sel.clear(); m_ancla.clear(); m_pendientes.clear(); m_pedidas.clear();
    Q_EMIT elegidosChanged();
    Q_EMIT urlChanged();
    m_dir->dirLister()->openUrl(u);
}
void Carpeta::recargar() { m_pedidas.clear(); m_dir->dirLister()->openUrl(m_url, KDirLister::Reload); }
void Carpeta::setOcultos(bool o)
{
    if (o == m_ocultos) return;
    m_ocultos = o;
    m_dir->dirLister()->setShowHiddenFiles(o);
    m_dir->dirLister()->emitChanges();
    Q_EMIT ocultosChanged();
}
void Carpeta::ordenar(int c, bool asc)
{
    static constexpr int col[] = {KDirModel::Name, KDirModel::ModifiedTime, KDirModel::Size, KDirModel::Type};
    m_orden = std::clamp(c, 0, 3); m_asc = asc;
    sort(col[m_orden], asc ? Qt::AscendingOrder : Qt::DescendingOrder);
    Q_EMIT ordenChanged();
}
bool Carpeta::lessThan(const QModelIndex &a, const QModelIndex &b) const { return KDirSortFilterProxyModel::lessThan(a, b); }

QHash<int, QByteArray> Carpeta::roleNames() const
{
    return {{NombreRol, "nombre"}, {IconoRol, "icono"}, {UrlRol, "url"}, {CarpetaRol, "carpeta"}, {TamanoRol, "tamano"}, {FechaRol, "fecha"},
            {TipoRol, "tipo"}, {MiniRol, "mini"}, {OcultoRol, "oculto"}, {ElegidoRol, "elegido"}, {EnlaceRol, "enlace"}};
}
KFileItem Carpeta::item(int f) const
{
    const auto i = index(f, 0);
    return i.isValid() ? m_dir->itemForIndex(mapToSource(i)) : KFileItem();
}
QVariant Carpeta::data(const QModelIndex &i, int rol) const
{
    if (rol < NombreRol || rol > EnlaceRol) return KDirSortFilterProxyModel::data(i, rol);
    const KFileItem f = m_dir->itemForIndex(mapToSource(i));
    if (f.isNull()) return {};
    switch (rol) {
    case NombreRol: return f.text();
    case IconoRol: return f.iconName();
    case UrlRol: return f.url();
    case CarpetaRol: return f.isDir();
    case TamanoRol: return f.isDir() || f.size() == KIO::filesize_t(-1) ? QStringLiteral("--") : QLocale(QLocale::Spanish).formattedDataSize(f.size(), 1, QLocale::DataSizeSIFormat).replace("kB", "KB");
    case FechaRol: return fecha(f.time(KFileItem::ModificationTime));
    case TipoRol: return f.isDir() ? QStringLiteral("Carpeta") : f.mimeComment();
    case MiniRol: { const QString c = Miniaturas::clave(f, 256); return Miniaturas::hay(c) ? "image://mini/" + c : QString(); }
    case OcultoRol: return f.isHidden();
    case ElegidoRol: return m_sel.contains(f.url());
    case EnlaceRol: return f.isLink();
    }
    return {};
}

QList<QUrl> Carpeta::elegidos() const
{
    if (m_sel.size() < 2) return m_sel.values();
    QList<QUrl> l; // en el orden en que se ven
    for (int f = 0; f < rowCount(); ++f) if (const QUrl u = item(f).url(); m_sel.contains(u)) l << u;
    return l;
}
void Carpeta::avisarElegidos(const QSet<QUrl> &antes)
{
    if (antes == m_sel) return;
    if (rowCount()) Q_EMIT dataChanged(index(0, 0), index(rowCount() - 1, 0), {ElegidoRol});
    Q_EMIT elegidosChanged();
}
void Carpeta::elegir(int fila, int modo)
{
    const QUrl u = urlDe(fila);
    if (u.isEmpty()) return;
    const auto antes = m_sel;
    if (modo == 1) {
        if (!m_sel.remove(u)) m_sel.insert(u);
        m_ancla = u;
    } else if (modo == 2 && filaDe(m_ancla) >= 0) {
        const int a = filaDe(m_ancla);
        m_sel.clear();
        for (int f = std::min(a, fila); f <= std::max(a, fila); ++f) m_sel.insert(urlDe(f));
    } else {
        m_sel = {u};
        m_ancla = u;
    }
    avisarElegidos(antes);
}
void Carpeta::elegirFilas(const QList<int> &filas, bool sumar)
{
    const auto antes = m_sel;
    if (!sumar) m_sel.clear();
    for (int f : filas) if (const QUrl u = urlDe(f); !u.isEmpty()) m_sel.insert(u);
    avisarElegidos(antes);
}
void Carpeta::elegirUrls(const QList<QUrl> &l) { const auto antes = m_sel; m_sel = QSet<QUrl>(l.begin(), l.end()); if (!l.isEmpty()) m_ancla = l.first(); avisarElegidos(antes); }
void Carpeta::todos() { const auto antes = m_sel; for (int f = 0; f < rowCount(); ++f) m_sel.insert(urlDe(f)); avisarElegidos(antes); }
void Carpeta::nada() { const auto antes = m_sel; m_sel.clear(); avisarElegidos(antes); }
int Carpeta::filaDe(const QUrl &u) const
{
    if (u.isEmpty()) return -1;
    const auto i = mapFromSource(m_dir->indexForUrl(u));
    return i.isValid() ? i.row() : -1;
}
QUrl Carpeta::urlDe(int f) const { const auto x = item(f); return x.isNull() ? QUrl() : x.url(); }
bool Carpeta::esCarpeta(int f) const { const auto x = item(f); return !x.isNull() && x.isDir(); }
int Carpeta::filaQueEmpieza(const QString &t, int desde) const
{
    const int n = rowCount();
    for (int k = 0; k < n; ++k) if (const int f = (std::max(0, desde) + k) % n; item(f).text().startsWith(t, Qt::CaseInsensitive)) return f;
    return -1;
}

void Carpeta::pedirMini(int fila)
{
    const KFileItem f = item(fila);
    if (f.isNull() || f.isDir()) return;
    const QString c = Miniaturas::clave(f, 256);
    if (m_pedidas.contains(c) || Miniaturas::hay(c)) return;
    m_pedidas.insert(c);
    m_pendientes << f.url();
    m_espera.start();
}
void Carpeta::lanzarMinis()
{
    KFileItemList l;
    for (const QUrl &u : std::as_const(m_pendientes)) if (const int f = filaDe(u); f >= 0) l << item(f);
    m_pendientes.clear();
    if (l.isEmpty()) return;
    const QStringList todas = KIO::PreviewJob::availablePlugins();
    auto *j = KIO::filePreview(l, QSize(256, 256), &todas);
    j->setScaleType(KIO::PreviewJob::ScaledAndCached);
    connect(j, &KIO::PreviewJob::gotPreview, this, [this](const KFileItem &f, const QPixmap &p) {
        Miniaturas::guardar(Miniaturas::clave(f, 256), p.toImage());
        if (const int fila = filaDe(f.url()); fila >= 0) Q_EMIT dataChanged(index(fila, 0), index(fila, 0), {MiniRol});
    });
}
