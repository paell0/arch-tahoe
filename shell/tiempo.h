#pragma once
// El tiempo de la ciudad elegida, de Open-Meteo (sin cuenta ni clave). Solo se le envía lo que se escribe en el buscador y las coordenadas de esa ciudad.
#include <QNetworkAccessManager>
#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class Tiempo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString ciudad READ ciudad NOTIFY cambiado)
    Q_PROPERTY(QVariantMap datos READ datos NOTIFY cambiado)          // lo último que se supo, tal cual llega
    Q_PROPERTY(QVariantList encontradas READ encontradas NOTIFY buscado)
    Q_PROPERTY(QString fallo READ fallo NOTIFY buscado)
public:
    explicit Tiempo(QObject *padre = nullptr);
    QString ciudad() const { return m_sitio["nombre"].toString(); }
    QVariantMap datos() const { return m_datos; }
    QVariantList encontradas() const { return m_encontradas; }
    QString fallo() const { return m_fallo; }
    Q_INVOKABLE void buscar(const QString &nombre);
    Q_INVOKABLE void olvidarBusqueda();
    Q_INVOKABLE void elegir(int i);
    Q_INVOKABLE void quitar();
    Q_INVOKABLE void refrescar();
Q_SIGNALS:
    void cambiado();
    void buscado();
private:
    QNetworkReply *pedir(const QString &direccion, const QList<QPair<QString, QString>> &que);
    QNetworkAccessManager m_red;
    QVariantMap m_sitio, m_datos;
    QVariantList m_encontradas;
    QString m_fallo;
    qint64 m_hora = 0;   // cuándo llegaron los datos
    bool m_pidiendo = false;
    int m_busqueda = 0, m_vez = 0;
};
