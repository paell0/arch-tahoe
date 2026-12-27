#pragma once
#include <QDBusConnection>
#include <QJsonObject>
#include <QLocalSocket>
#include <QObject>
#include <QProcess>
#include <QQueue>
#include <QTimer>
#include <QVariantList>
#include <atomic>
#include <functional>
#include <memory>

// Contraseñas de Bitwarden para cualquier aplicación. Habla con la herramienta oficial (`bw serve`) por un par de
// sockets heredado: no hay puerto ni archivo que otro programa pueda abrir. Bloquear es matar ese proceso.
class Claves : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString estado READ estado NOTIFY cambio) // cerrado, cargando, falta, sin-sesion, bloqueado, abierto
    Q_PROPERTY(QString error READ error NOTIFY cambio)
    Q_PROPERTY(QVariantList lista READ lista NOTIFY listaCambiada) // sin contraseñas: solo id, nombre, usuario, webs y si hay código
public:
    explicit Claves(QObject *padre = nullptr);
    ~Claves() override;
    static bool permiso(); // ¿deja KWin que este programa teclee?
    QString estado() const { return m_estado; }
    QString error() const { return m_error; }
    QVariantList lista() const { return m_lista; }
    Q_INVOKABLE void abrir();
    Q_INVOKABLE void desbloquear(const QString &maestra);
    Q_INVOKABLE void iniciarSesion();
    // modo: "todo" (usuario, tabulador y contraseña), "usuario", "clave" o "codigo". Al tenerlo emite preparado()
    Q_INVOKABLE void preparar(const QString &id, const QString &modo);
    Q_INVOKABLE void escribir();
    Q_INVOKABLE void descartar();
    Q_INVOKABLE void pegar(bool consola); // Ctrl+V en la ventana activa; en una consola, Ctrl+Mayús+V
public Q_SLOTS:
    void bloquear();
    void pantalla(bool bloqueada) { if (bloqueada) bloquear(); }
Q_SIGNALS:
    void cambio();
    void listaCambiada();
    void preparado();
    void fallo(const QString &texto);
private:
    using Respuesta = std::function<void(bool, const QJsonObject &)>;
    struct Peticion { QByteArray datos; Respuesta f; };
    void poner(const QString &e, const QString &err = {});
    void arrancar();
    void parar();
    void pedir(const QByteArray &metodo, const QByteArray &ruta, const QJsonObject &cuerpo, Respuesta f);
    void siguiente();
    void leer();
    void cargarLista(bool sincronizar);
    QString m_estado = QStringLiteral("cerrado"), m_error;
    QVariantList m_lista;
    QProcess *m_bw = nullptr;
    QLocalSocket *m_canal = nullptr;
    QQueue<Peticion> m_cola;
    bool m_ocupado = false;
    QByteArray m_buf;
    QTimer m_olvido;
    QString m_texto; // lo que se va a escribir
    std::shared_ptr<std::atomic_bool> m_corte;
};
