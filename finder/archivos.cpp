#include "archivos.h"
#include "carpeta.h"
#include <KDesktopFile>
#include <KFileItemActions>
#include <KFileItemListProperties>
#include <KFilePlacesModel>
#include <KIO/CopyJob>
#include <KIO/DeleteOrTrashJob>
#include <KIO/FileUndoManager>
#include <KIO/JobUiDelegateFactory>
#include <KIO/MkdirJob>
#include <KIO/OpenUrlJob>
#include <KIO/Paste>
#include <KIO/PasteJob>
#include <KIO/PreviewJob>
#include <KIO/RestoreJob>
#include <KIO/SimpleJob>
#include <KPropertiesDialog>
#include <KTerminalLauncherJob>
#include <KUrlMimeData>
#include <Solid/Device>
#include <Solid/StorageVolume>
#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QImageReader>
#include <QLocale>
#include <QMenu>
#include <QMimeData>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTimer>
#include <QUrlQuery>

static QString bytes(qint64 n) { return QLocale(QLocale::Spanish).formattedDataSize(n, 1, QLocale::DataSizeSIFormat).replace("kB", "KB"); }

Archivos::Archivos(QObject *p) : QObject(p), m_lugares(new KFilePlacesModel(this))
{
    for (auto s : {&QAbstractItemModel::rowsInserted, &QAbstractItemModel::rowsRemoved}) connect(m_lugares, s, this, &Archivos::lugaresChanged);
    connect(m_lugares, &QAbstractItemModel::dataChanged, this, &Archivos::lugaresChanged);
    connect(m_lugares, &QAbstractItemModel::rowsMoved, this, &Archivos::lugaresChanged);
    connect(m_lugares, &QAbstractItemModel::modelReset, this, &Archivos::lugaresChanged);
    connect(m_lugares, &KFilePlacesModel::errorMessage, this, &Archivos::fallo);
    connect(m_lugares, &KFilePlacesModel::setupDone, this, [this](const QModelIndex &i, bool bien) { if (bien) Q_EMIT montado(i.row(), m_lugares->url(i)); });
    auto *d = KIO::FileUndoManager::self();
    connect(d, &KIO::FileUndoManager::undoAvailable, this, &Archivos::deshacerChanged);
    connect(d, &KIO::FileUndoManager::undoTextChanged, this, &Archivos::deshacerChanged);
}
// Errores y conflictos con los diálogos de KIO; el progreso, en una cápsula dentro de la ventana si tarda
void Archivos::vigilar(KJob *j, const QString &que)
{
    j->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    if (que.isEmpty()) return;
    const int id = ++m_siguiente;
    m_trabajos[id] = {j, que, 0, false};
    QTimer::singleShot(700, j, [this, id] { if (m_trabajos.contains(id)) { m_trabajos[id].visible = true; Q_EMIT trabajosChanged(); } });
    connect(j, &KJob::percentChanged, this, [this, id](KJob *, unsigned long p) {
        if (auto i = m_trabajos.find(id); i != m_trabajos.end() && i->parte != int(p)) { i->parte = int(p); if (i->visible) Q_EMIT trabajosChanged(); }
    });
    connect(j, &KJob::finished, this, [this, id] { m_trabajos.remove(id); Q_EMIT trabajosChanged(); });
}
QVariantList Archivos::trabajos() const
{
    QVariantList l;
    for (auto i = m_trabajos.begin(); i != m_trabajos.end(); ++i) if (i->visible) l << QVariantMap{{"id", i.key()}, {"que", i->que}, {"parte", i->parte}};
    return l;
}
void Archivos::cancelar(int id) { if (m_trabajos.contains(id)) m_trabajos[id].job->kill(KJob::EmitResult); }

QVariantList Archivos::lugares() const
{
    QVariantList l;
    for (int f = 0; f < m_lugares->rowCount(); ++f) {
        const auto i = m_lugares->index(f, 0);
        if (m_lugares->isHidden(i)) continue;
        const auto g = m_lugares->groupType(i);
        // La partición cifrada del sistema ya está abierta: su contenido sale como disco aparte
        if (m_lugares->isDevice(i)) if (auto *vol = m_lugares->deviceForIndex(i).as<Solid::StorageVolume>(); vol && vol->usage() == Solid::StorageVolume::Encrypted && g != KFilePlacesModel::RemovableDevicesType) continue;
        const QUrl u = m_lugares->url(i);
        QString grupo;
        if (g == KFilePlacesModel::PlacesType) grupo = "Favoritos";
        else if (g == KFilePlacesModel::DevicesType || g == KFilePlacesModel::RemovableDevicesType || g == KFilePlacesModel::RemoteType) grupo = "Ubicaciones";
        else if (u.scheme() == "recentlyused" && u.path().startsWith("/files")) grupo = "Favoritos";
        else continue;
        QString icono = m_lugares->data(i, KFilePlacesModel::IconNameRole).toString();
        if (!icono.endsWith("-symbolic")) icono += "-symbolic";
        const bool saca = m_lugares->isDevice(i) && (m_lugares->isTeardownAllowed(i) || m_lugares->isEjectAllowed(i)) && g == KFilePlacesModel::RemovableDevicesType;
        l << QVariantMap{{"fila", f}, {"texto", u.scheme() == "recentlyused" ? QStringLiteral("Recientes") : m_lugares->text(i)}, {"icono", icono}, {"url", u},
                         {"grupo", grupo}, {"sacar", saca && !m_lugares->setupNeeded(i)}, {"montar", m_lugares->setupNeeded(i)}};
    }
    std::stable_sort(l.begin(), l.end(), [](const QVariant &a, const QVariant &b) {
        auto n = [](const QVariant &x) { const auto m = x.toMap(); return m["grupo"].toString() == "Ubicaciones" ? 2 : m["url"].toUrl().scheme() == "recentlyused" ? 0 : 1; };
        return n(a) < n(b);
    });
    return l;
}
void Archivos::montar(int f) { m_lugares->requestSetup(m_lugares->index(f, 0)); }
void Archivos::expulsar(int f)
{
    const auto i = m_lugares->index(f, 0);
    if (m_lugares->isEjectAllowed(i)) m_lugares->requestEject(i); else m_lugares->requestTeardown(i);
}
void Archivos::anadirLugar(const QUrl &u) { if (m_lugares->closestItem(u).isValid() && m_lugares->url(m_lugares->closestItem(u)) == u) return; m_lugares->addPlace(nombre(u), u, "folder"); }

QUrl Archivos::casa() const { return QUrl::fromLocalFile(QDir::homePath()); }
QUrl Archivos::deTexto(const QString &t) const
{
    QString x = t.trimmed();
    if (x == "~" || x.startsWith("~/")) x.replace(0, 1, QDir::homePath());
    return QUrl::fromUserInput(x, QDir::homePath(), QUrl::AssumeLocalFile);
}
QString Archivos::aTexto(const QUrl &u) const { return u.toDisplayString(QUrl::PreferLocalFile); }
QString Archivos::nombre(const QUrl &u) const
{
    const QString s = u.scheme();
    if (s == "trash" && u.path().size() < 2) return "Papelera";
    if (s == "recentlyused") return "Recientes";
    if (s == "filenamesearch") return "Buscando «" + QUrlQuery(u).queryItemValue("search", QUrl::FullyDecoded) + "»";
    if (u.isLocalFile() && u.path() == "/") return "Arch";
    const QString n = u.adjusted(QUrl::StripTrailingSlash).fileName();
    return n.isEmpty() ? (u.host().isEmpty() ? s : u.host()) : n;
}
QUrl Archivos::padre(const QUrl &u) const { return KIO::upUrl(u); }
QUrl Archivos::busqueda(const QString &t, const QUrl &en) const
{
    QUrl u; u.setScheme("filenamesearch"); u.setPath("/");
    QUrlQuery q; q.addQueryItem("search", QString::fromLatin1(QUrl::toPercentEncoding(t))); q.addQueryItem("url", QString::fromLatin1(QUrl::toPercentEncoding(en.toString())));
    u.setQuery(q);
    return u;
}
QVariantMap Archivos::ficha(const QUrl &u) const
{
    KFileItem f(u);
    QVariantMap m{{"nombre", f.text()}, {"icono", f.iconName()}, {"tipo", f.isDir() ? QStringLiteral("Carpeta") : f.mimeComment()},
                  {"tamano", f.isDir() ? QString() : bytes(f.size())}, {"clase", "otro"},
                  {"fecha", QLocale(QLocale::Spanish).toString(f.time(KFileItem::ModificationTime), "d 'de' MMMM 'de' yyyy, H:mm")}};
    if (!u.isLocalFile()) return m;
    if (f.isDir()) {
        const int n = QDir(u.toLocalFile()).entryList(QDir::AllEntries | QDir::NoDotAndDotDot).size();
        m["tamano"] = n == 0 ? QStringLiteral("vacía") : n == 1 ? QStringLiteral("1 elemento") : QStringLiteral("%1 elementos").arg(n);
        return m;
    }
    const QMimeType t = f.determineMimeType();
    if (t.name().startsWith("image/") && QImageReader::supportedMimeTypes().contains(t.name().toLatin1())) {
        m["clase"] = "imagen";
        QImageReader r(u.toLocalFile());
        r.setAutoTransform(true);
        if (const QSize s = r.size(); s.isValid()) m["medidas"] = QString("%1 × %2").arg(s.width()).arg(s.height());
    } else if (t.inherits("application/pdf")) {
        m["clase"] = "pdf";
    } else if (t.name().startsWith("video/") || t.name().startsWith("audio/")) {
        m["clase"] = "medio";
    } else if (t.inherits("text/plain")) {
        QFile a(u.toLocalFile());
        if (a.open(QIODevice::ReadOnly)) { m["clase"] = "texto"; m["texto"] = QString::fromUtf8(a.read(128 * 1024)); }
    }
    return m;
}
void Archivos::previa(const QUrl &u, int lado)
{
    const KFileItem f(u);
    if (f.isDir()) return;
    const QStringList todas = KIO::PreviewJob::availablePlugins();
    auto *j = KIO::filePreview({f}, QSize(lado, lado), &todas);
    j->setScaleType(KIO::PreviewJob::Scaled);
    j->setIgnoreMaximumSize(true);
    connect(j, &KIO::PreviewJob::gotPreview, this, [this, u, lado](const KFileItem &x, const QPixmap &p) {
        const QString c = Miniaturas::clave(x, lado);
        Miniaturas::guardar(c, p.toImage());
        Q_EMIT previaLista(u, "image://mini/" + c);
    });
}
QString Archivos::espacio(const QUrl &u) const
{
    if (!u.isLocalFile()) return {};
    const QStorageInfo s(u.toLocalFile());
    return s.isValid() ? bytes(s.bytesAvailable()) + " disponibles" : QString();
}

void Archivos::abrir(const QList<QUrl> &l)
{
    for (const QUrl &u : l) {
        auto *j = new KIO::OpenUrlJob(u);
        vigilar(j);
        // Un ejecutable o script no se lanza por un doble clic sin preguntar
        j->setShowOpenOrExecuteDialog(true);
        j->start();
    }
}
void Archivos::copiar(const QList<QUrl> &l, bool cortar)
{
    if (l.isEmpty()) return;
    auto *m = new QMimeData;
    KUrlMimeData::setUrls(l, l, m);
    KIO::setClipboardDataCut(m, cortar);
    QGuiApplication::clipboard()->setMimeData(m);
}
bool Archivos::puedePegar() const { return KIO::canPasteMimeData(QGuiApplication::clipboard()->mimeData()); }
void Archivos::pegar(const QUrl &d)
{
    if (!puedePegar()) return;
    auto *j = KIO::paste(QGuiApplication::clipboard()->mimeData(), d, KIO::HideProgressInfo);
    vigilar(j, "Pegando en «" + nombre(d) + "»");
}
void Archivos::borrarO(const QList<QUrl> &l, int tipo, QQuickWindow *w)
{
    using A = KIO::AskUserActionInterface;
    auto *j = new KIO::DeleteOrTrashJob(l, A::DeletionType(tipo), A::DefaultConfirmation, this);
    Q_UNUSED(w)
    j->start();
}
void Archivos::papelera(const QList<QUrl> &l, QQuickWindow *w)
{
    if (l.isEmpty()) return;
    borrarO(l, l.first().scheme() == "trash" ? KIO::AskUserActionInterface::Delete : KIO::AskUserActionInterface::Trash, w);
}
void Archivos::borrar(const QList<QUrl> &l, QQuickWindow *w) { if (!l.isEmpty()) borrarO(l, KIO::AskUserActionInterface::Delete, w); }
void Archivos::vaciarPapelera(QQuickWindow *w) { borrarO({}, KIO::AskUserActionInterface::EmptyTrash, w); }
void Archivos::restaurar(const QList<QUrl> &l) { if (!l.isEmpty()) vigilar(KIO::restoreFromTrash(l, KIO::HideProgressInfo), "Restaurando"); }
void Archivos::renombrar(const QUrl &u, const QString &n)
{
    if (n.isEmpty() || n == u.fileName()) return;
    if (n == "." || n == "..") { Q_EMIT fallo("Ese nombre no es válido."); return; }
    QUrl d = u.adjusted(QUrl::RemoveFilename);
    d.setPath(d.path() + KIO::encodeFileName(n));
    auto *j = KIO::moveAs(u, d, KIO::HideProgressInfo);
    vigilar(j);
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Rename, {u}, d, j);
}
static QUrl libre(const QUrl &en, const QString &base, const QString &ext = {})
{
    for (int n = 1;; ++n) {
        QUrl u = en.adjusted(QUrl::StripTrailingSlash);
        u.setPath(u.path() + '/' + base + (n > 1 ? ' ' + QString::number(n) : QString()) + ext);
        if (!u.isLocalFile() || !QFileInfo::exists(u.toLocalFile())) return u;
    }
}
void Archivos::nuevaCarpeta(const QUrl &en, QObject *v)
{
    const QUrl u = libre(en, "carpeta sin título");
    auto *j = KIO::mkdir(u);
    vigilar(j);
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Mkdir, {}, u, j);
    connect(j, &KJob::result, v, [v, u](KJob *x) { if (!x->error()) QMetaObject::invokeMethod(v, "creada", Q_ARG(QVariant, u)); });
}
void Archivos::duplicar(const QList<QUrl> &l)
{
    static const QMimeDatabase db;
    for (const QUrl &u : l) {
        const bool dir = u.isLocalFile() && QFileInfo(u.toLocalFile()).isDir();
        QString ext = dir ? QString() : db.suffixForFileName(u.fileName());
        if (!ext.isEmpty()) ext.prepend('.');
        const QUrl d = libre(u.adjusted(QUrl::RemoveFilename), u.fileName().chopped(ext.size()) + " copia", ext);
        auto *j = KIO::copyAs(u, d, KIO::HideProgressInfo);
        vigilar(j, "Duplicando «" + u.fileName() + "»");
        KIO::FileUndoManager::self()->recordCopyJob(j);
    }
}
void Archivos::soltar(const QList<QUrl> &todos, const QUrl &destino)
{
    if (destino.scheme() == "trash") { papelera(todos, nullptr); return; }
    const auto t = QGuiApplication::queryKeyboardModifiers();
    const QUrl d = destino.adjusted(QUrl::StripTrailingSlash);
    QList<QUrl> l;
    for (const QUrl &u : todos) {
        const QUrl x = u.adjusted(QUrl::StripTrailingSlash);
        if (x == d || x.isParentOf(d)) continue;                                      // una carpeta dentro de sí misma
        if (!(t & Qt::ControlModifier) && x.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash) == d) continue; // ya está ahí
        l << u;
    }
    if (l.isEmpty()) return;
    // Como en el Mac: en el mismo disco se mueve y entre discos se copia. Ctrl copia y Mayús mueve.
    bool mover = false;
    if (t & Qt::ControlModifier) mover = false;
    else if (t & Qt::ShiftModifier) mover = true;
    else if (l.first().isLocalFile() && d.isLocalFile()) mover = QStorageInfo(l.first().toLocalFile()).device() == QStorageInfo(d.toLocalFile()).device();
    KIO::CopyJob *j = mover ? KIO::move(l, d, KIO::HideProgressInfo) : KIO::copy(l, d, KIO::HideProgressInfo);
    vigilar(j, QString(mover ? "Moviendo %1 a «%2»" : "Copiando %1 a «%2»").arg(l.size() == 1 ? "«" + l.first().fileName() + "»" : QString::number(l.size()) + " elementos", nombre(d)));
    KIO::FileUndoManager::self()->recordCopyJob(j);
}
bool Archivos::deshacible() const { return KIO::FileUndoManager::self()->isUndoAvailable(); }
QString Archivos::textoDeshacer() const { return KIO::FileUndoManager::self()->undoText().remove('&'); }
void Archivos::deshacer() { if (deshacible()) KIO::FileUndoManager::self()->undo(); }
void Archivos::info(const QList<QUrl> &l) { if (!l.isEmpty()) KPropertiesDialog::showDialog(l, nullptr, false); }
void Archivos::terminal(const QUrl &en)
{
    auto *j = new KTerminalLauncherJob(QString());
    j->setWorkingDirectory(en.isLocalFile() ? en.toLocalFile() : QDir::homePath());
    vigilar(j);
    j->start();
}

static void enPestana(QQuickWindow *w, const QUrl &u)
{
    QMetaObject::invokeMethod(w, "nuevaPestana", Q_ARG(QVariant, u), Q_ARG(QVariant, QVariantList()), Q_ARG(QVariant, false));
}
static QMenu *crearMenu()
{
    auto *m = new QMenu;
    m->setAttribute(Qt::WA_TranslucentBackground); // antes de crear la ventana, o sale opaca
    m->setAttribute(Qt::WA_DeleteOnClose);
    return m;
}
static void mostrar(QMenu *m, QQuickWindow *w, const QPointF &p)
{
    m->winId();
    m->windowHandle()->setTransientParent(w);
    m->popup(w->mapToGlobal(p).toPoint());
}
void Archivos::menu(const QList<QUrl> &l, const QUrl &en, QQuickWindow *w, const QPointF &p)
{
    auto *m = crearMenu();
    auto pedir = [w](const char *que) { return [w, que] { QMetaObject::invokeMethod(w, "orden", Q_ARG(QVariant, QString::fromLatin1(que))); }; };
    auto poner = [m](const QString &icono, const QString &t, auto f) { return m->addAction(QIcon::fromTheme(icono), t, f); };
    const bool cubo = en.scheme() == "trash";
    if (l.isEmpty()) {
        if (cubo) poner("trash-empty", "Vaciar papelera…", pedir("vaciar"));
        else {
            poner("folder-new", "Nueva carpeta", pedir("nueva"));
            poner("documentinfo", "Obtener información", [this, en] { info({en}); });
            m->addSeparator();
            poner("edit-paste", "Pegar", pedir("pegar"))->setEnabled(puedePegar());
            m->addSeparator();
            poner("utilities-terminal", "Abrir en la terminal", [this, en] { terminal(en); });
            poner("bookmark-new", "Añadir a la barra lateral", [this, en] { anadirLugar(en); });
        }
        m->addSeparator();
        poner("view-hidden", "Mostrar u ocultar archivos ocultos", pedir("ocultos"));
    } else if (cubo) {
        poner("edit-undo", "Restaurar", pedir("restaurar"));
        m->addSeparator();
        poner("edit-delete", "Eliminar definitivamente…", pedir("papelera"));
    } else {
        KFileItemList fs;
        for (const QUrl &u : l) fs << KFileItem(u);
        const bool dir = l.size() == 1 && fs.first().isDir();
        poner("document-open", "Abrir", pedir("abrir"));
        auto *act = new KFileItemActions(m);
        act->setItemListProperties(KFileItemListProperties(fs));
        act->setParentObject(this);
        if (dir) {
            const QUrl u = l.first();
            poner("tab-new", "Abrir en pestaña nueva", [w, u] { enPestana(w, u); });
            poner("window-new", "Abrir en ventana nueva", [this, u] { Q_EMIT pedirVentana(u, {}); });
            poner("utilities-terminal", "Abrir en la terminal", [this, u] { terminal(u); });
            poner("bookmark-new", "Añadir a la barra lateral", [this, u] { anadirLugar(u); });
        } else act->insertOpenWithActionsTo(nullptr, m, {});
        m->addSeparator();
        poner("user-trash", "Trasladar a la papelera", pedir("papelera"));
        m->addSeparator();
        poner("documentinfo", "Obtener información", [this, l] { info(l); });
        if (l.size() == 1) poner("edit-rename", "Renombrar", pedir("renombrar"));
        poner("edit-duplicate", "Duplicar", pedir("duplicar"));
        poner("view-visible", "Vista rápida", pedir("vista"));
        m->addSeparator();
        poner("edit-copy", "Copiar", pedir("copiar"));
        poner("edit-cut", "Cortar", pedir("cortar"));
        m->addSeparator();
        // Lo propio del escritorio de KDE sobra aquí; quedan Comprimir y las acciones de otras aplicaciones
        act->addActionsTo(m, KFileItemActions::MenuActionSource::All, {}, {"kactivitymanagerd_fileitem_linking_plugin", "tagsfileitemaction", "setfoldericonitemaction", "movetonewfolderitemaction"});
    }
    mostrar(m, w, p);
}
void Archivos::desplegar(const QJSValue &l, QQuickWindow *w, const QPointF &p)
{
    auto *m = crearMenu();
    for (int i = 0, n = l.property("length").toInt(); i < n; ++i) {
        const QJSValue o = l.property(i);
        if (!o.hasProperty("texto")) { m->addSeparator(); continue; }
        QAction *a = m->addAction(o.property("texto").toString(), this, [f = o.property("hacer")] { f.call(); });
        if (o.hasProperty("marcado")) { a->setCheckable(true); a->setChecked(o.property("marcado").toBool()); }
        if (o.hasProperty("vivo")) a->setEnabled(o.property("vivo").toBool());
    }
    mostrar(m, w, p);
}
void Archivos::menuLugar(int f, QQuickWindow *w, const QPointF &p)
{
    const auto i = m_lugares->index(f, 0);
    auto *m = crearMenu();
    const QUrl u = m_lugares->url(i);
    if (!m_lugares->setupNeeded(i)) m->addAction("Abrir en pestaña nueva", this, [w, u] { enPestana(w, u); });
    if (!m_lugares->setupNeeded(i)) m->addAction("Abrir en ventana nueva", this, [this, u] { Q_EMIT pedirVentana(u, {}); });
    if (u.scheme() == "trash") m->addAction("Vaciar papelera…", this, [this, w] { vaciarPapelera(w); });
    if (m_lugares->isDevice(i)) {
        if (m_lugares->isEjectAllowed(i) || m_lugares->isTeardownAllowed(i)) m->addAction("Expulsar", this, [this, f] { expulsar(f); });
    } else m->addAction("Quitar de la barra lateral", this, [this, idx = QPersistentModelIndex(i)] { if (idx.isValid()) m_lugares->setPlaceHidden(idx, true); });
    if (m->isEmpty()) { delete m; return; }
    mostrar(m, w, p);
}
