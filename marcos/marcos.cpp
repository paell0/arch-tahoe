// Marcos Tahoe: mismo aspecto en las ventanas que dibujan su propio marco (navegadores, Electron, GTK...).
//
// KWin las recorta con nuestras esquinas, lo que de paso quita la sombra de la aplicación, y este efecto añade
// la nuestra, el borde y el semáforo. El semáforo solo se pinta: los clics llegan a los botones reales, que
// quedan debajo. Se buscan en la imagen de la ventana, así que no hace falta conocer cada aplicación; si no
// aparecen, la ventana conserva los suyos.
//
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../ventanas/sombra.h"
#include "buscar.h"

#include <compositor.h>
#include <core/rendertarget.h>
#include <core/renderviewport.h>
#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <input.h>
#include <opengl/eglcontext.h>
#include <opengl/glframebuffer.h>
#include <opengl/gltexture.h>
#include <pointer_input.h>
#include <scene/imageitem.h>
#include <scene/itemrenderer.h>
#include <scene/outlinedborderitem.h>
#include <scene/surfaceitem.h>
#include <scene/windowitem.h>
#include <scene/workspacescene.h>
#include <window.h>

#include <QElapsedTimer>
#include <QLoggingCategory>
#include <QPainterPath>
#include <QTimer>
#include <unordered_map>

Q_LOGGING_CATEGORY(MARCOS, "tahoe.marcos", QtInfoMsg)

namespace KWin
{

constexpr qreal kRadio = 16;
constexpr qreal kDisco = 14;
constexpr int kAncho = 130, kAlto = 48; // esquina donde se buscan los botones

struct Marco : public QObject {
    Q_OBJECT
public:
    Marco(EffectWindow *w, QObject *padre)
        : QObject(padre), w(w), v(w->window())
    {
        connect(v, &Window::bufferGeometryChanged, this, &Marco::revisar);
        connect(v, &Window::frameGeometryChanged, this, &Marco::revisar);
        connect(v, &Window::decorationChanged, this, &Marco::revisar);
        connect(v, &Window::maximizedChanged, this, &Marco::revisar);
        connect(v, &Window::fullScreenChanged, this, &Marco::revisar);
        connect(v, &Window::borderRadiusChanged, this, &Marco::revisar);
        connect(v, &Window::activeChanged, this, [this] { revisar(); pintar(); mirarPronto(); });
        connect(v, &Window::damaged, this, &Marco::mirarPronto);
        connect(v, &Window::closed, this, [this] { m_reloj.stop(); cerrada = true; });
        m_reloj.setSingleShot(true);
        connect(&m_reloj, &QTimer::timeout, this, &Marco::mirar);
        revisar();
    }
    ~Marco() override { if (!cerrada) quitar(); }

    void raton(const QPointF &p, Window *debajo)
    {
        bool d = false;
        if (m_semaforo && m_semaforo->explicitVisible() && debajo == v) d = m_zona.contains(p - v->frameGeometry().topLeft());
        if (d == m_encima) return;
        m_encima = d;
        pintar();
        if (!d) mirarPronto();
    }

private:
    // Dibuja su propio marco si lo que entrega es mayor que la ventana: lo que sobra es su sombra
    void revisar()
    {
        if (cerrada || m_dentro) return;
        const RectF b = v->bufferGeometry(), f = v->frameGeometry();
        if (v->isDecorated()) { if (propia) quitar(); propia = false; return; }
        if (!propia && b.width() > f.width() + 4 && b.height() > f.height() + 4) { propia = true; mirarPronto(); }
        if (!propia) return;
        const bool llena = v->isFullScreen(), max = v->maximizeMode() == MaximizeFull, suelta = !llena && !max;
        m_dentro = true;
        v->setBorderRadius(BorderRadius(suelta ? kRadio : 0));
        m_dentro = false;
        ponerSombra(suelta);
        const RectF caja(QPointF(0, 0), f.size());
        const BorderOutline linea(1, m_oscura ? QColor(255, 255, 255, 46) : QColor(0, 0, 0, 34), BorderRadius(kRadio));
        if (!m_borde) m_borde = std::make_unique<OutlinedBorderItem>(caja, linea, w->windowItem()->windowContainer());
        m_borde->setInnerRect(caja);
        m_borde->setOutline(linea);
        m_borde->setVisible(suelta);
        if (llena && m_semaforo) m_semaforo->setVisible(false);
    }
    void quitar()
    {
        m_dentro = true;
        if (propia) v->setBorderRadius(BorderRadius());
        m_dentro = false;
        for (auto &s : m_sombra) s.reset();
        m_borde.reset(); m_semaforo.reset(); m_botones.reset();
    }

    void ponerSombra(bool si)
    {
        const QSizeF t = v->frameGeometry().size();
        static std::array<QImage, 9> trozos[2];
        const bool activa = v->isActive();
        auto &g = trozos[activa];
        if (g[0].isNull()) {
            const QImage im = imagenSombra(activa, kRadio);
            const int k = im.width() / 2 - 1, x[4] = {0, k, k + 2, im.width()};
            for (int j = 0; j < 3; ++j) for (int i = 0; i < 3; ++i) g[j * 3 + i] = im.copy(x[i], x[j], x[i + 1] - x[i], x[j + 1] - x[j]);
        }
        const qreal a = kAireSombra, k = g[0].width();
        si = si && t.width() > 2 * (k - a) && t.height() > 2 * (k - a);
        const qreal x[4] = {-a, k - a, t.width() + a - k, t.width() + a}, y[4] = {-a, k - a, t.height() + a - k, t.height() + a};
        for (int i = 0; i < 9; ++i) {
            if (i == 4) continue; // el centro lo tapa la ventana
            auto &s = m_sombra[i];
            if (!s) {
                if (!si) continue;
                s = std::make_unique<ImageItem>(w->windowItem());
                s->stackBefore(w->windowItem()->windowContainer());
            }
            s->setGeometry(RectF(QPointF(x[i % 3], y[i / 3]), QPointF(x[i % 3 + 1], y[i / 3 + 1])));
            if (s->image().cacheKey() != g[i].cacheKey()) s->setImage(g[i]);
            s->setVisible(si);
        }
    }

    // Una ventana con vídeo cambia sin parar: si su barra sigue igual, se mira cada vez menos
    void mirarPronto()
    {
        if (!propia || cerrada || m_reloj.isActive() || m_encima) return;
        m_reloj.start(m_iguales < 3 ? 40 : std::min(1000, 80 * m_iguales));
    }
    void mirar()
    {
        if (cerrada || !propia || m_encima || v->isFullScreen() || !w->windowItem()->isVisible()) return;
        const QImage im = capturar();
        if (im.isNull()) return;
        if (im == m_vista) { ++m_iguales; if (m_semaforo && m_botones) m_semaforo->setVisible(true); return; }
        m_iguales = 0;
        m_vista = im;
        const auto b = buscarBotones(im, m_escala);
        qCDebug(MARCOS) << v->resourceClass() << (b ? "botones" : "sin botones");
        const auto filas = fondoPorFilas(im);
        const bool osc = qGray(filas[std::min<size_t>(filas.size() - 1, 12 * m_escala)]) < 128;
        if (osc != m_oscura) { m_oscura = osc; revisar(); }
        m_botones = b;
        if (b) situar();
        pintar();
    }
    QImage capturar()
    {
        SurfaceItem *s = w->windowItem()->surfaceItem();
        if (!s || !effects->makeOpenGLContextCurrent()) return {};
        ItemRenderer *r = effects->scene()->renderer(Compositor::self()->primaryDevice());
        if (!r) return {};
        const QSizeF t = v->frameGeometry().size();
        const RectF zona(0, 0, std::min<qreal>(kAncho, t.width()), std::min<qreal>(kAlto, t.height()));
        m_escala = v->targetScale();
        const QSize px = (zona.size() * m_escala).toSize();
        if (px.isEmpty()) return {};
        auto tex = GLTexture::allocate(GL_RGBA8, px);
        if (!tex) return {};
        tex->setContentTransform(OutputTransform::FlipY);
        GLFramebuffer fb(tex.get());
        if (!fb.valid()) return {};
        RenderTarget rt(&fb);
        RenderViewport vp(zona, m_escala, rt, QPoint());
        if (!r->beginFrame(rt, vp)) return {};
        glClearColor(0, 0, 0, 0);
        glClear(GL_COLOR_BUFFER_BIT);
        const bool ok = r->renderItem(rt, vp, s, Scene::PAINT_WINDOW_TRANSFORMED, Region::infinite(), WindowPaintData{}, {}, {});
        QImage im(px, QImage::Format_RGBA8888_Premultiplied);
        GLFramebuffer::pushFramebuffer(&fb);
        glPixelStorei(GL_PACK_ALIGNMENT, 4);
        glReadPixels(0, 0, px.width(), px.height(), GL_RGBA, GL_UNSIGNED_BYTE, im.bits());
        GLFramebuffer::popFramebuffer();
        r->endFrame();
        return ok ? im.convertToFormat(QImage::Format_ARGB32_Premultiplied) : QImage();
    }

    // Sitúa los discos con el paso de macOS, sin salirse de la zona donde responde cada botón real
    void situar()
    {
        qreal c[3], y = 0;
        for (int i = 0; i < 3; ++i) c[i] = (m_botones->dibujo[i].x() + m_botones->dibujo[i].width() / 2.0) / m_escala;
        y = (m_botones->dibujo[0].y() + m_botones->dibujo[0].height() / 2.0) / m_escala;
        const qreal r = kDisco / 2, m1 = (c[0] + c[1]) / 2, m2 = (c[1] + c[2]) / 2;
        const qreal x0 = std::clamp<qreal>(20, c[0] - 4, std::max(c[0] - 4, m1 - r - 1)), paso = std::max<qreal>(23, (m2 + r - x0) / 2);
        for (int i = 0; i < 3; ++i) m_centros[i] = QPointF(x0 + i * paso, y);
        m_zona = RectF(QPointF(std::min(m_centros[0].x(), c[0]) - 14, y - 15), QPointF(std::max(m_centros[2].x(), c[2]) + 14, y + 15))
            & RectF(1, 1, kAncho - 2, kAlto - 2);
    }
    void pintar()
    {
        if (cerrada) return;
        if (!m_botones || v->isFullScreen()) { if (m_semaforo) m_semaforo->setVisible(false); return; }
        const Rect z = m_zona.scaled(m_escala).rounded();
        QImage im(z.width(), z.height(), QImage::Format_ARGB32_Premultiplied);
        im.fill(Qt::transparent);
        QPainter p(&im);
        // Tapa los botones originales prolongando el color de la barra desde encima y debajo de cada uno
        QImage limpia = m_vista;
        for (const QRect &g : m_botones->dibujo) {
            const QRect q = g.adjusted(-2, -2, 2, 2) & limpia.rect().adjusted(0, 1, 0, -1);
            for (int x = q.left(); x <= q.right(); ++x) {
                const QRgb a = limpia.pixel(x, q.top() - 1), b = limpia.pixel(x, q.bottom() + 1);
                for (int y = q.top(); y <= q.bottom(); ++y) {
                    const qreal t = qreal(y - q.top() + 1) / (q.height() + 1);
                    limpia.setPixel(x, y, qRgba(qRed(a) + t * (qRed(b) - qRed(a)), qGreen(a) + t * (qGreen(b) - qGreen(a)), qBlue(a) + t * (qBlue(b) - qBlue(a)), qAlpha(a) + t * (qAlpha(b) - qAlpha(a))));
                }
            }
            if (!m_encima) p.drawImage(q.topLeft() - QPoint(z.x(), z.y()), limpia, q);
        }
        // Con el ratón encima la aplicación resalta su botón: se tapa toda la zona con la barra en reposo
        if (m_encima) p.drawImage(QPoint(), limpia, QRect(z.x(), z.y(), z.width(), z.height()));
        p.setRenderHint(QPainter::Antialiasing);
        p.scale(m_escala, m_escala);
        p.translate(-m_zona.topLeft());
        const bool viva = v->isActive() || m_encima;
        static const QColor color[3] = {QColor(0xff5f57), QColor(0xfebc2e), QColor(0x28c840)};
        for (int i = 0; i < 3; ++i) {
            p.save();
            p.translate(m_centros[i]);
            p.setPen(QPen(QColor(0, 0, 0, 28), .7));
            p.setBrush(viva ? color[i] : m_oscura ? QColor(0x55555a) : QColor(0xd0d0d4));
            p.drawEllipse(QPointF(), kDisco / 2 - .35, kDisco / 2 - .35);
            if (m_encima) {
                p.setPen(QPen(QColor(0, 0, 0, 150), 1.5, Qt::SolidLine, Qt::RoundCap));
                if (i == 0) { p.drawLine(QPointF(-2.6, -2.6), QPointF(2.6, 2.6)); p.drawLine(QPointF(2.6, -2.6), QPointF(-2.6, 2.6)); }
                else if (i == 1) p.drawLine(QPointF(-3.6, 0), QPointF(3.6, 0));
                else {
                    p.setPen(Qt::NoPen); p.setBrush(QColor(0, 0, 0, 150));
                    const qreal s = v->maximizeMode() == MaximizeFull ? -1 : 1;
                    p.drawPolygon(QPolygonF({QPointF(-3.4, -3.4) * s, QPointF(1.6, -3.4) * s, QPointF(-3.4, 1.6) * s}));
                    p.drawPolygon(QPolygonF({QPointF(3.4, 3.4) * s, QPointF(-1.6, 3.4) * s, QPointF(3.4, -1.6) * s}));
                }
            }
            p.restore();
        }
        p.end();
        if (!m_semaforo) m_semaforo = std::make_unique<ImageItem>(w->windowItem()->windowContainer());
        m_semaforo->setZ(1);
        m_semaforo->setGeometry(RectF(z.x() / m_escala, z.y() / m_escala, z.width() / m_escala, z.height() / m_escala));
        m_semaforo->setImage(im);
        m_semaforo->setVisible(true);
    }

    EffectWindow *w;
    Window *v;
    bool propia = false, cerrada = false, m_dentro = false, m_encima = false, m_oscura = false;
    std::array<std::unique_ptr<ImageItem>, 9> m_sombra;
    std::unique_ptr<OutlinedBorderItem> m_borde;
    std::unique_ptr<ImageItem> m_semaforo;
    std::optional<Botones> m_botones;
    QPointF m_centros[3];
    RectF m_zona;
    QImage m_vista;
    qreal m_escala = 1;
    int m_iguales = 0;
    QTimer m_reloj;
};

class Marcos : public Effect
{
    Q_OBJECT
public:
    Marcos()
    {
        connect(effects, &EffectsHandler::windowAdded, this, &Marcos::anadir);
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { effects->makeOpenGLContextCurrent(); m_marcos.erase(w); });
        connect(effects, &EffectsHandler::mouseChanged, this, &Marcos::raton, Qt::QueuedConnection); // con el foco ya al día
        for (EffectWindow *w : effects->stackingOrder()) anadir(w);
    }
    ~Marcos() override
    {
        effects->makeOpenGLContextCurrent();
        m_marcos.clear();
    }
    bool isActive() const override { return false; } // no interviene en el dibujado: solo añade piezas a la escena

private:
    void anadir(EffectWindow *w)
    {
        if (!w->window() || w->isDeleted() || !(w->isNormalWindow() || w->isDialog()) || w->isPopupWindow() || m_marcos.contains(w)) return;
        m_marcos[w] = std::make_unique<Marco>(w, nullptr);
    }
    void raton()
    {
        const QPointF p = effects->cursorPos();
        Window *f = input()->pointer()->focus();
        for (auto &[w, m] : m_marcos) m->raton(p, f);
    }
    std::unordered_map<EffectWindow *, std::unique_ptr<Marco>> m_marcos;
};

KWIN_EFFECT_FACTORY_SUPPORTED(Marcos, "metadata.json", return effects->isOpenGLCompositing();)

}

#include "marcos.moc"
