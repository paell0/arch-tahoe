#pragma once
// AirPods: al abrir la tapa cerca se conectan solos y se enseña la batería de cada uno y de la caja.
// La tapa se conoce por los anuncios Bluetooth que emite la caja, que vigila el propio chip (sin buscar todo el rato);
// conectados, los niveles exactos llegan por su canal propio (L2CAP 0x1001).
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusVirtualObject>
#include <QHash>
#include <QObject>
#include <QTimer>
#include <QVariantMap>
#include <array>

class QSocketNotifier;
class AirPods;
// Lo que BlueZ nos llama a nosotros: la lista de anuncios que interesan y el permiso para enlazar
class AirPodsBus : public QDBusVirtualObject
{
public:
    explicit AirPodsBus(AirPods *a);
    QString introspect(const QString &) const override { return {}; }
    bool handleMessage(const QDBusMessage &m, const QDBusConnection &c) override;
private:
    AirPods *m_a;
};

class AirPods : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool tarjeta READ tarjeta NOTIFY cambiado)
    Q_PROPERTY(bool conectado READ conectado NOTIFY cambiado)
    Q_PROPERTY(QString nombre READ nombre NOTIFY cambiado)
    Q_PROPERTY(QString estado READ estado NOTIFY cambiado) // nuevos, enlazando, conectando, conectados, fallo o ""
    Q_PROPERTY(bool pro READ pro NOTIFY cambiado)          // con almohadilla de silicona
    Q_PROPERTY(int ruido READ ruido WRITE ponerRuido NOTIFY cambiado) // 1 normal, 2 cancelación, 3 transparencia, 4 adaptativo; 0 si no tienen
    Q_PROPERTY(bool adaptativo READ adaptativo NOTIFY cambiado)
    Q_PROPERTY(QVariantList bateria READ bateria NOTIFY cambiado) // izquierdo, derecho y caja: {nivel (-1 sin dato), carga}
public:
    explicit AirPods(QObject *padre = nullptr);
    ~AirPods() override;
    bool tarjeta() const { return m_tarjeta; }
    bool conectado() const;
    QString nombre() const;
    QString estado() const { return m_estado; }
    bool pro() const;
    QVariantList bateria() const;
    int ruido() const { return m_ruido; }
    void ponerRuido(int n);
    bool adaptativo() const;
    QString resumen() const; // para la barra: nombre y nivel,carga de izquierdo, derecho y caja, con tabuladores; vacío si están guardados
    Q_INVOKABLE void cerrar();
    Q_INVOKABLE void retener(bool si); // con el ratón encima la tarjeta no se va
    Q_INVOKABLE void reintentar();     // el botón: enlaza los que están en modo de enlace al lado o vuelve a conectar
    static bool esDe(const QByteArray &irk, const QString &direccion); // ¿la dirección cambiante es de quien tiene esta clave?
Q_SIGNALS:
    void cambiado();
private Q_SLOTS:
    void propiedades(const QString &interfaz, const QVariantMap &c, const QStringList &invalidas, const QDBusMessage &m);
    void aparece(const QDBusMessage &m);
    void desaparece(const QDBusObjectPath &ruta, const QStringList &interfaces);
private:
    friend class AirPodsBus;
    enum { Izq, Der, Caja };
    struct Nivel { int nivel = -1; bool carga = false; };
    struct Aparato { // cualquier dispositivo que BlueZ conoce
        QString direccion, nombre; QStringList servicios; int modelo = 0, rssi = -127, clase = 0;
        bool enlazado = false, conectado = false, airpods = false;
    };
    struct Claves { QByteArray irk, enc; };
    void empezar();
    void registrar(const QString &adaptador);
    void poner(const QString &ruta, const QVariantMap &p);
    void leerAparato(const QString &ruta);
    void anuncio(const QString &ruta, const QByteArray &d);
    QString dueno(const QString &ruta, int modelo) const;
    void abierta(const QString &mio);
    void cerrada();
    void enlazar();
    void conectar();
    void alConectar(const QString &ruta);
    void alDesconectar();
    void ponerEstado(const QString &e);
    void ensenar(int segundos);
    void probarCandidatos();
    void canal();
    void saludar();
    void cortarCanal();
    void mandar(const QByteArray &b);
    void leerCanal();
    void paquete(const QByteArray &b);
    void sonido(int quedan);
    void oidos(int puestos);
    void pausar(int antes);
    void vigilarBateria();
    void seguir();
    void cargarClaves();
    void guardarClaves();
    QDBusConnection m_bus;
    AirPodsBus m_vuelta;
    QHash<QString, Aparato> m_aparatos;
    QHash<QString, Claves> m_claves;     // por dirección
    struct Tapa { int abierta = -1, cuenta = -1; };
    QHash<QString, Tapa> m_tapas;        // por dirección del enlazado: la que anuncia cambia cada rato
    QString m_adaptador, m_mio, m_estado, m_nuevo;
    int m_modeloNuevo = 0, m_intentos = 0, m_intentosCanal = 0, m_saludos = 0, m_vez = 0;
    std::array<Nivel, 3> m_nivel;
    std::array<bool, 3> m_exacto{};      // el nivel vino por el canal, que manda sobre los anuncios
    bool m_contesta = false, m_fuera = false, m_tarjeta = false, m_retenida = false, m_enlazando = false, m_sonidoPuesto = false;
    QTimer m_quitar, m_buscar, m_reintento;
    int m_zocalo = -1;
    uint m_aviso = 0;
    int m_ruido = 0, m_avisado = 0;      // m_avisado: 1 al 20 %, 2 al 10 %
    int m_oidos = -1, m_oidosAntes = 0;  // cuántos hay puestos, y cuántos había al pausar
    QStringList m_pausados;              // reproductores que se han pausado al quitarse uno
    QTimer m_seguir;
    QSocketNotifier *m_lee = nullptr, *m_escribe = nullptr;
};
