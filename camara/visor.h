#pragma once
#include <QAudioInput>
#include <QCamera>
#include <QElapsedTimer>
#include <QMediaCaptureSession>
#include <QMediaDevices>
#include <QMediaRecorder>
#include <QPointer>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <QVideoFrame>
#include <QVideoFrameInput>
#include <QVideoSink>
#include <QtQml/qqmlregistration.h>
#include <atomic>
// Enseña la cámara, hace fotos, graba y cambia sus ajustes. Lo normal es la webcam del equipo; si otro programa presta una
// cámara virtual y sabe ajustarla, su servicio de D-Bus se escribe en ~/.config/tahoe/camara-externa y manda mientras esté
class Visor : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVideoSink *pantalla MEMBER m_pantalla)
    Q_PROPERTY(QVariantMap info READ info NOTIFY infoChanged) // conectada, encendida, error, capacidades, valores, fabrica, local, propia
    Q_PROPERTY(bool grabando READ grabando NOTIFY grabandoChanged)
    Q_PROPERTY(int segundos READ segundos NOTIFY segundosChanged)
    Q_PROPERTY(QUrl ultima READ ultima NOTIFY ultimaChanged)
    Q_PROPERTY(bool ultimaEsVideo READ ultimaEsVideo NOTIFY ultimaChanged)
public:
    explicit Visor(QObject *padre = nullptr);
    ~Visor() override;
    QVariantMap info() const { return m_info; }
    bool grabando() const { return m_grabador.recorderState() == QMediaRecorder::RecordingState; }
    int segundos() const { return int(m_grabador.duration() / 1000); }
    QUrl ultima() const { return m_ultima; }
    bool ultimaEsVideo() const { return m_ultima.path().endsWith(".mp4"); }
    Q_INVOKABLE void ajustar(const QVariantMap &v);
    Q_INVOKABLE void foto();
    Q_INVOKABLE void grabar(bool micro);
    Q_INVOKABLE void parar() { m_grabador.stop(); }
    Q_INVOKABLE void abrir();
Q_SIGNALS:
    void infoChanged();
    void grabandoChanged();
    void segundosChanged();
    void ultimaChanged();
    void fallo(const QString &que);
private Q_SLOTS:
    void cambia(const QString &json);
private:
    void preguntar();
    void leer(bool si);
    void imagen(const QVideoFrame &f);
    void decidir();
    void soltar();
    void leerAjustes();
    void ajustarPropia(const QVariantMap &v);
    QVideoFrame retocar(const QVideoFrame &f) const;
    QString m_externa;   // servicio de D-Bus de la cámara prestada, si hay
    QVariantMap m_ext;   // lo último que ha dicho
    QMediaDevices m_equipos;
    QMediaCaptureSession m_toma;
    QVideoSink m_llega;
    QCamera *m_camara = nullptr;
    int m_fd = -1;       // solo para los ajustes de la webcam
    double m_zoom = 1, m_x = .5, m_y = .5;
    bool m_byn = false;
    QPointer<QVideoSink> m_pantalla;
    QVariantMap m_info;
    QVideoFrame m_actual;
    QThread *m_hilo = nullptr;
    std::atomic<bool> m_sigue = false;
    QMediaCaptureSession m_sesion;
    QMediaRecorder m_grabador;
    QVideoFrameInput m_entrada;
    QAudioInput m_micro;
    QElapsedTimer m_reloj;
    QUrl m_ultima;
};
