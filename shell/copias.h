#pragma once
// Historial del portapapeles: textos, imágenes y archivos. Lo que un gestor de contraseñas marca como secreto no entra.
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>

class Copias : public QObject
{
    Q_OBJECT
public:
    explicit Copias(QObject *padre = nullptr);
    Q_INVOKABLE QVariantList buscar(const QString &t) const; // {id, tipo, texto, largo, ancho, alto, archivo, cuando, fija}
    Q_INVOKABLE bool poner(const QString &id);               // al portapapeles, y arriba en la lista
    Q_INVOKABLE void borrar(const QString &id);
    Q_INVOKABLE void fijar(const QString &id, bool si);
    Q_INVOKABLE void vaciar();                               // todo menos lo fijado
Q_SIGNALS:
    void cambio();
private:
    struct Copia { QString id, tipo, texto; QByteArray huella; int largo = 0, ancho = 0, alto = 0; qint64 cuando = 0; bool fija = false, html = false; };
    void leer();
    void meter(Copia c, const QByteArray &datos, const QByteArray &html);
    void soltar(const Copia &c);
    void podar();
    void escribir();
    QString ruta(const QString &id, const QString &fin) const;
    QList<Copia> m_l;
    QTimer m_espera, m_guardar;
};
