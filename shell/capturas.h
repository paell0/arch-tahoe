#pragma once
// Capturas de pantalla: se congela lo que se ve, se elige una zona y queda copiada. No se guarda nada salvo que se pida.
#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QQuickWindow>
#include <QRectF>
#include <QScreen>
#include <QVariantMap>

class Capturas : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList pantallas READ pantallas NOTIFY cambio) // nombres de las congeladas; vacía si no se está eligiendo
    Q_PROPERTY(int vez READ vez NOTIFY cambio)
    Q_PROPERTY(QVariantMap ultima READ ultima NOTIFY hecha)        // {archivo, ancho, alto}
public:
    explicit Capturas(QObject *padre = nullptr);
    QStringList pantallas() const { return m_lista ? m_fotos.keys() : QStringList(); }
    int vez() const { return m_vez; }
    QVariantMap ultima() const { return m_ultima; }
    Q_INVOKABLE void recortar(const QString &pantalla, const QRectF &zona); // en medidas de esa pantalla; vacía, entera
    Q_INVOKABLE void cancelar();
    Q_INVOKABLE QScreen *pantalla(const QString &nombre) const;
    Q_INVOKABLE void colocar(QQuickWindow *w, const QString &nombre) const;
    Q_INVOKABLE void copiar();                  // otra vez al portapapeles
    Q_INVOKABLE QString guardar();              // a Imágenes/Capturas
    Q_INVOKABLE void editar();
    Q_INVOKABLE void enCarpeta(const QString &archivo);
    QImage foto(const QString &pantalla) const { return m_fotos.value(pantalla); }
public Q_SLOTS:
    void elegir() { m_lista ? cancelar() : empezar(false); } // otra vez la tecla, y se deja
    void entera() { empezar(true); }            // la pantalla del ratón, sin preguntar
Q_SIGNALS:
    void cambio();
    void hecha();
    void fallo(const QString &texto);
private:
    void empezar(bool entera);
    void lista();
    QMap<QString, QImage> m_fotos;
    int m_faltan = 0, m_vez = 0;
    bool m_lista = false, m_entera = false;
    QVariantMap m_ultima;
};
class FotosCaptura : public QQuickImageProvider
{
public:
    explicit FotosCaptura(Capturas *c) : QQuickImageProvider(QQuickImageProvider::Image), m_c(c) {}
    QImage requestImage(const QString &id, QSize *t, const QSize &) override { const QImage i = m_c->foto(id.section('/', 0, 0)); if (t) *t = i.size(); return i; }
private:
    Capturas *m_c;
};
