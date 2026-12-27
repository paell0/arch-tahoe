#pragma once
// Alarmas: suenan también con la pantalla bloqueada y despiertan el portátil si está suspendido (sistema/despertar.c).
#include <QDBusUnixFileDescriptor>
#include <QDateTime>
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class QSocketNotifier;
class Alarmas : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList lista READ lista NOTIFY cambiado)
    Q_PROPERTY(qint64 proxima READ proxima NOTIFY cambiado)       // segundos; 0 si no hay
    Q_PROPERTY(QVariantMap pospuesta READ pospuesta NOTIFY cambiado)
    Q_PROPERTY(QVariantMap sonando READ sonando NOTIFY suena)     // {hora, etiqueta}, vacío en silencio
public:
    explicit Alarmas(QObject *padre = nullptr);
    ~Alarmas() override;
    QVariantList lista() const;
    qint64 proxima() const;
    QVariantMap pospuesta() const { return m_pospuesta; }
    QVariantMap sonando() const { return m_sonando; }
    // id vacío: nueva. dias: bit 0 lunes … bit 6 domingo; 0, una sola vez
    Q_INVOKABLE void guardar(const QString &id, int hora, int minuto, int dias, const QString &etiqueta);
    Q_INVOKABLE void activar(const QString &id, bool si);
    Q_INVOKABLE void borrar(const QString &id);
    Q_INVOKABLE void olvidarPospuesta();
public Q_SLOTS:
    void parar();
    void posponer();
    void dormir(bool antes); // PrepareForSleep de logind
Q_SIGNALS:
    void cambiado();
    void suena();
private:
    struct Alarma { QString id, etiqueta; int minuto = 0, dias = 0; bool activa = true; qint64 cuando = 0; };
    static qint64 siguiente(const Alarma &a, qint64 tras);
    void escribir();
    void armar();
    void mirar();
    void tocar(const QString &hora, const QString &etiqueta);
    void nota();
    void subir();
    void velar();
    void callar(bool perdida);
    void perdida(const QString &hora, const QString &etiqueta, const QString &porque);
    QList<Alarma> m_lista;
    QVariantMap m_pospuesta, m_sonando;
    int m_reloj = -1;
    QSocketNotifier *m_aviso = nullptr;
    QProcess *m_despertador = nullptr, *m_sonido = nullptr;
    qint64 m_despertadorHora = 0;
    QTimer m_tope, m_repaso, m_vela, m_reintento;
    double m_fuerza = 0, m_volAntes = -1, m_volPuesto = -1;
    bool m_mudoAntes = false;
    QDBusUnixFileDescriptor m_sinDormir;
};
