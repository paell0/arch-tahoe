#pragma once
#include <QDBusConnection>
#include <QDBusMessage>
#include <QObject>
#include <QStringList>
#include <QtQml/qqmlregistration.h>
#include <functional>
// Habla con fprintd. Todo es asíncrono: registrar espera a la contraseña y al dedo.
class Lector : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString estado MEMBER m_estado NOTIFY cambio) // buscando, inicio, permiso, registrando, hecho, probando, reconocido, fallo
    Q_PROPERTY(int total MEMBER m_total NOTIFY cambio)
    Q_PROPERTY(int pasos MEMBER m_pasos NOTIFY cambio)
    Q_PROPERTY(QStringList puestos MEMBER m_puestos NOTIFY cambio)
    Q_PROPERTY(bool deWindows MEMBER m_deWindows CONSTANT) // la huella se registró en Windows: aquí solo se prueba
    Q_PROPERTY(QString error MEMBER m_error NOTIFY cambio)
public:
    explicit Lector(QObject *p = nullptr);
    ~Lector() override;
    Q_INVOKABLE void registrar(const QString &dedo);
    Q_INVOKABLE void reforzar(const QString &dedo); // otra huella del mismo dedo, guardada con un nombre libre
    Q_INVOKABLE void probar();
    Q_INVOKABLE void parar(); // deja el lector libre y vuelve al principio
Q_SIGNALS:
    void cambio();
    void bien();
    void repite(const QString &motivo); // sucio, poco, centro, otra, nadie
private Q_SLOTS:
    void alRegistrar(const QString &r, bool fin);
    void alProbar(const QString &r, bool fin);
private:
    using Sigue = std::function<void(const QDBusMessage &)>;
    void pide(const QString &m, const QVariantList &a, Sigue s, bool sinError = false);
    void pon(const QString &estado, const QString &error = {});
    void suelta(const QString &parada, std::function<void()> luego = {});
    void falla(const QDBusMessage &r);
    void lista();
    void empieza(const QString &nombre);
    void borra(QStringList nombres, std::function<void()> luego);
    QDBusConnection m_bus;
    QString m_ruta, m_estado = "buscando", m_error;
    int m_total = 9, m_pasos = 0, m_turno = 0;
    bool m_mio = false, m_deWindows = false;
    QStringList m_puestos, m_todos; // m_todos incluye los refuerzos
    QString m_nombre, m_refuerza; // nombre que se registra y dedo al que refuerza
};
