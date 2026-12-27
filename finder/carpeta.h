#pragma once
#include <KDirSortFilterProxyModel>
#include <KFileItem>
#include <QCache>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <qqmlregistration.h>

class KDirModel;

// Miniaturas en memoria: image://mini/<clave>
class Miniaturas : public QQuickImageProvider
{
public:
    Miniaturas() : QQuickImageProvider(Image) {}
    QImage requestImage(const QString &id, QSize *t, const QSize &) override;
    static void guardar(const QString &clave, const QImage &i);
    static bool hay(const QString &clave);
    static QString clave(const KFileItem &f, int lado);
private:
    static QCache<QString, QImage> s_cache;
    static QMutex s_mutex;
};

// Contenido de una carpeta, ordenado, con su selección
class Carpeta : public KDirSortFilterProxyModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QUrl url READ url WRITE setUrl NOTIFY urlChanged)
    Q_PROPERTY(bool ocultos READ ocultos WRITE setOcultos NOTIFY ocultosChanged)
    Q_PROPERTY(int orden READ orden NOTIFY ordenChanged)
    Q_PROPERTY(bool ascendente READ ascendente NOTIFY ordenChanged)
    Q_PROPERTY(int cuenta READ cuenta NOTIFY cuentaChanged)
    Q_PROPERTY(bool cargando READ cargando NOTIFY cargandoChanged)
    Q_PROPERTY(QString error READ error NOTIFY cargandoChanged)
    Q_PROPERTY(QList<QUrl> elegidos READ elegidos NOTIFY elegidosChanged)
public:
    enum Rol { NombreRol = Qt::UserRole + 900, IconoRol, UrlRol, CarpetaRol, TamanoRol, FechaRol, TipoRol, MiniRol, OcultoRol, ElegidoRol, EnlaceRol };
    explicit Carpeta(QObject *p = nullptr);
    QUrl url() const { return m_url; }
    void setUrl(const QUrl &u);
    bool ocultos() const { return m_ocultos; }
    void setOcultos(bool o);
    int orden() const { return m_orden; }
    bool ascendente() const { return m_asc; }
    int cuenta() const { return rowCount(); }
    bool cargando() const { return m_cargando; }
    QString error() const { return m_error; }
    QList<QUrl> elegidos() const;
    QHash<int, QByteArray> roleNames() const override;
    QVariant data(const QModelIndex &i, int rol) const override;

    Q_INVOKABLE void ordenar(int columna, bool asc);
    Q_INVOKABLE void elegir(int fila, int modo); // 0 solo, 1 alternar, 2 rango desde el ancla
    Q_INVOKABLE void elegirFilas(const QList<int> &filas, bool sumar);
    Q_INVOKABLE void elegirUrls(const QList<QUrl> &urls);
    Q_INVOKABLE void todos();
    Q_INVOKABLE void nada();
    Q_INVOKABLE int filaDe(const QUrl &u) const;
    Q_INVOKABLE QUrl urlDe(int fila) const;
    Q_INVOKABLE bool esCarpeta(int fila) const;
    Q_INVOKABLE int filaQueEmpieza(const QString &t, int desde) const;
    Q_INVOKABLE void pedirMini(int fila);
    Q_INVOKABLE void recargar();
Q_SIGNALS:
    void urlChanged();
    void ocultosChanged();
    void ordenChanged();
    void cuentaChanged();
    void cargandoChanged();
    void elegidosChanged();
    void listo();
protected:
    bool lessThan(const QModelIndex &a, const QModelIndex &b) const override;
private:
    KFileItem item(int fila) const;
    void avisarElegidos(const QSet<QUrl> &antes);
    void lanzarMinis();
    KDirModel *m_dir;
    QUrl m_url;
    QSet<QUrl> m_sel;
    QUrl m_ancla;
    QList<QUrl> m_pendientes;
    QSet<QString> m_pedidas;
    QTimer m_espera;
    QString m_error;
    int m_orden = 0;
    bool m_asc = true, m_ocultos = false, m_cargando = false;
};
