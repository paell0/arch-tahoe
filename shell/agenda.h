#pragma once
// Calendarios por dirección privada (.ics): se descargan, se guardan en local y aquí se resuelven repeticiones y zonas horarias.
#include <KCalendarCore/MemoryCalendar>
#include <QDate>
#include <QHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QVariantList>

class Agenda : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList fuentes READ fuentes NOTIFY cambiado)
    Q_PROPERTY(bool ocupada READ ocupada NOTIFY cambiado)
public:
    explicit Agenda(QObject *padre = nullptr);
    QVariantList fuentes() const;
    bool ocupada() const { return m_bajando > 0; }
    // Cada aparición de un evento, una por día que ocupa, en orden
    Q_INVOKABLE QVariantList eventos(const QDate &desde, const QDate &hasta) const;
    Q_INVOKABLE void anadir(const QString &direccion);
    Q_INVOKABLE void quitar(const QString &id);
    Q_INVOKABLE void refrescar(bool forzar = false);
Q_SIGNALS:
    void cambiado();
    void anadido(const QString &error); // vacío si ha ido bien
private:
    struct Fuente { QString id, nombre, url, fallo; qint64 bajado = 0; bool nueva = false; KCalendarCore::MemoryCalendar::Ptr cal; };
    Fuente *buscar(const QString &id);
    void bajar(const QString &id);
    bool cargar(Fuente &f, const QByteArray &ics);
    bool guardar();
    void avisar();
    QList<Fuente> m_fuentes;
    QNetworkAccessManager m_red;
    int m_bajando = 0;
    QTimer m_reloj;
    QVariantList m_cerca; // eventos de hoy y mañana, para los avisos
    qint64 m_cercaHora = 0;
    QSet<QString> m_avisados;
};
