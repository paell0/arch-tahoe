#pragma once
#include <QJSValue>
#include <QMap>
#include <QObject>
#include <QPointF>
#include <QUrl>
#include <QVariant>
#include <QQuickWindow>

class KFilePlacesModel;
class KJob;

// Operaciones con archivos y barra lateral. Todo pasa por KIO, así que hay papelera, deshacer y avisos de conflicto.
class Archivos : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList lugares READ lugares NOTIFY lugaresChanged)
    Q_PROPERTY(QVariantList trabajos READ trabajos NOTIFY trabajosChanged)
    Q_PROPERTY(bool deshacible READ deshacible NOTIFY deshacerChanged)
    Q_PROPERTY(QString textoDeshacer READ textoDeshacer NOTIFY deshacerChanged)
public:
    explicit Archivos(QObject *p = nullptr);
    QVariantList lugares() const;
    QVariantList trabajos() const;
    Q_INVOKABLE void cancelar(int id);
    bool deshacible() const;
    QString textoDeshacer() const;

    Q_INVOKABLE QUrl casa() const;
    Q_INVOKABLE QUrl deTexto(const QString &t) const;
    Q_INVOKABLE QString aTexto(const QUrl &u) const;
    Q_INVOKABLE QString nombre(const QUrl &u) const;
    Q_INVOKABLE QUrl padre(const QUrl &u) const;
    Q_INVOKABLE QUrl busqueda(const QString &t, const QUrl &en) const;
    Q_INVOKABLE QVariantMap ficha(const QUrl &u) const;
    Q_INVOKABLE void previa(const QUrl &u, int lado);
    Q_INVOKABLE QString espacio(const QUrl &u) const;

    Q_INVOKABLE void abrir(const QList<QUrl> &l);
    Q_INVOKABLE void copiar(const QList<QUrl> &l, bool cortar);
    Q_INVOKABLE bool puedePegar() const;
    Q_INVOKABLE void pegar(const QUrl &destino);
    Q_INVOKABLE void papelera(const QList<QUrl> &l, QQuickWindow *w);
    Q_INVOKABLE void borrar(const QList<QUrl> &l, QQuickWindow *w);
    Q_INVOKABLE void vaciarPapelera(QQuickWindow *w);
    Q_INVOKABLE void restaurar(const QList<QUrl> &l);
    Q_INVOKABLE void renombrar(const QUrl &u, const QString &n);
    Q_INVOKABLE void nuevaCarpeta(const QUrl &en, QObject *ventana);
    Q_INVOKABLE void duplicar(const QList<QUrl> &l);
    Q_INVOKABLE void soltar(const QList<QUrl> &l, const QUrl &destino);
    Q_INVOKABLE void deshacer();
    Q_INVOKABLE void info(const QList<QUrl> &l);
    Q_INVOKABLE void terminal(const QUrl &en);
    Q_INVOKABLE void menu(const QList<QUrl> &l, const QUrl &en, QQuickWindow *w, const QPointF &p);
    Q_INVOKABLE void menuLugar(int fila, QQuickWindow *w, const QPointF &p);
    Q_INVOKABLE void desplegar(const QJSValue &opciones, QQuickWindow *w, const QPointF &p); // [{texto, marcado, vivo, hacer}]; {} separa
    Q_INVOKABLE void anadirLugar(const QUrl &u);
    Q_INVOKABLE void montar(int fila);
    Q_INVOKABLE void expulsar(int fila);
    Q_INVOKABLE void ventana(const QUrl &u, const QList<QUrl> &elegir = {}) { Q_EMIT pedirVentana(u, elegir); }
Q_SIGNALS:
    void lugaresChanged();
    void trabajosChanged();
    void deshacerChanged();
    void montado(int fila, const QUrl &u);
    void previaLista(const QUrl &u, const QString &imagen);
    void fallo(const QString &texto);
    void pedirVentana(const QUrl &u, const QList<QUrl> &elegir);
    void fusion(QQuickWindow *en);
private:
    void vigilar(KJob *j, const QString &que = {});
    struct Trabajo { KJob *job; QString que; int parte; bool visible; };
    QMap<int, Trabajo> m_trabajos;
    int m_siguiente = 0;
    void borrarO(const QList<QUrl> &l, int tipo, QQuickWindow *w);
    KFilePlacesModel *m_lugares;
};
