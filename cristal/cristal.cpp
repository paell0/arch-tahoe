// Cristal líquido: efecto de KWin que dobla lo que hay detrás de las ventanas de tahoe-shell y de los menús.
//
// Las formas llegan por la zona de desenfoque de cada ventana, que Wayland aplica junto con el
// contenido: así el cristal y los iconos nunca van desfasados. Este efecto se dibuja antes que
// el desenfoque de KWin y le pide que se salte esas ventanas. Si no está cargado (por ejemplo
// tras actualizar KWin sin recompilar), el desenfoque normal ocupa su lugar.
//
// Los menús de cualquier aplicación también son de cristal. Si piden desenfoque (las Qt, con el estilo Tahoe) se usa
// su forma. Si no (navegadores, GTK, Electron), se busca su color de fondo en la imagen y se vuelve transparente: el
// texto y los iconos quedan sobre el vidrio sin tocar la aplicación. Si no hay un fondo claro, se dejan como están.
//
// SPDX-License-Identifier: GPL-2.0-or-later
#include "sombreadores.h"

#include <core/rendertarget.h>
#include <core/renderviewport.h>
#include <compositor.h>
#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <effect/offscreeneffect.h>
#include <opengl/eglcontext.h>
#include <opengl/glframebuffer.h>
#include <opengl/glshader.h>
#include <opengl/glshadermanager.h>
#include <opengl/gltexture.h>
#include <opengl/glvertexbuffer.h>
#include <scene/backgroundeffectitem.h>
#include <scene/itemrenderer.h>
#include <scene/surfaceitem.h>
#include <scene/windowitem.h>
#include <scene/workspacescene.h>
#include <wayland/surface.h>
#include <window.h>

#include <KConfigGroup>
#include <KSharedConfig>
#include <QColor>
#include <QDBusConnection>
#include <QDynamicPropertyChangeEvent>
#include <QElapsedTimer>
#include <QImage>
#include <QLoggingCategory>
#include <QWindow>
#include <cmath>
#include <unordered_map>

Q_LOGGING_CATEGORY(TAHOE, "tahoe.cristal", QtInfoMsg)

namespace KWin
{

struct Lamina { RectF caja; qreal radio; };

struct Lienzo {
    std::vector<std::unique_ptr<GLTexture>> tex;
    std::vector<std::unique_ptr<GLFramebuffer>> fb;
};

// Menú de otra aplicación: su fondo es de un solo color y se cambia por cristal
struct Ajeno {
    QMetaObject::Connection dano;
    QElapsedTimer edad;
    bool vale = false, oscuro = false;
    QVector3D color;
    RectF caja; // dónde está el menú dentro de la ventana: el resto es su sombra
    qreal radio = 0;
    QSizeF tam;
};

struct Datos {
    int oscuro = -1; // -1: el del sistema
    QList<Lamina> laminas;
    bool texto = false; // lleva texto: hay que limitar la luz del fondo
    std::unordered_map<RenderView *, Lienzo> lienzos;
    std::unique_ptr<BackgroundEffectItem> item;
};

// Separa la zona en piezas y deduce el radio de cada una por el área que les falta en las esquinas.
static QList<Lamina> laminasDe(const RegionF &zona)
{
    struct Pieza { RectF caja; qreal area; QList<RectF> trozos; };
    QList<Pieza> piezas;
    for (const RectF &r : zona.rects()) {
        Pieza p{r, r.width() * r.height(), {r}};
        const RectF cerca = r.adjusted(-.5, -.5, .5, .5);
        for (int i = piezas.size() - 1; i >= 0; --i) {
            if (!piezas[i].caja.intersects(cerca)) continue;
            bool toca = false;
            for (int k = piezas[i].trozos.size() - 1; k >= 0 && !toca; --k) toca = piezas[i].trozos[k].intersects(cerca);
            if (!toca) continue;
            p.caja = p.caja.united(piezas[i].caja);
            p.area += piezas[i].area;
            p.trozos += piezas[i].trozos;
            piezas.removeAt(i);
        }
        piezas.append(p);
    }
    QList<Lamina> l;
    for (const Pieza &p : piezas) {
        const qreal tope = std::min(p.caja.width(), p.caja.height()) / 2;
        qreal r = std::round(std::sqrt(std::max(0.0, p.caja.width() * p.caja.height() - p.area) / (4 - M_PI)));
        if (r > tope - 1.5) r = tope;
        if (tope >= 4) l.append({p.caja, r});
    }
    return l;
}

class Cristal : public OffscreenEffect
{
    Q_OBJECT
    static constexpr int MARGEN = 30; // sitio para la sombra

public:
    Cristal()
    {
        auto crear = [](const char *f, const char *v = VERTICE) { return ShaderManager::instance()->generateCustomShader(ShaderTrait::MapTexture, v, f); };
        m_reducir = crear(REDUCIR);
        m_ampliar = crear(AMPLIAR);
        m_lente = crear(LENTE);
        m_clave = crear(CLAVE, VERTICE_CLAVE);
        m_vale = m_reducir && m_ampliar && m_lente && m_clave;
        if (!m_vale) { qCWarning(TAHOE) << "no compilan los sombreadores; queda el desenfoque normal"; return; }
        reconfigure(ReconfigureAll);
        // KDE avisa así cuando cambia el esquema de colores
        QDBusConnection::sessionBus().connect(QString(), "/KGlobalSettings", "org.kde.KGlobalSettings", "notifyChange", this, SLOT(colores(int,int)));
        connect(effects, &EffectsHandler::windowAdded, this, &Cristal::anadir);
        connect(effects, &EffectsHandler::windowDeleted, this, &Cristal::soltar);
        connect(effects, &EffectsHandler::viewRemoved, this, [this](RenderView *v) {
            effects->makeOpenGLContextCurrent();
            for (auto &[w, d] : m_ventanas) d.lienzos.erase(v);
        });
        for (EffectWindow *w : effects->stackingOrder()) anadir(w);
    }
    ~Cristal() override
    {
        effects->makeOpenGLContextCurrent();
        m_ventanas.clear();
        for (auto &[w, a] : m_avisos) { disconnect(a.blur); disconnect(a.fin); }
        for (auto &[w, a] : m_ajenos) if (a.vale) unredirect(w);
        m_ajenos.clear();
        m_reducir.reset(); m_ampliar.reset(); m_lente.reset(); m_clave.reset();
    }

    void reconfigure(ReconfigureFlags) override
    {
        auto c = KSharedConfig::openConfig("kwinrc");
        c->reparseConfiguration();
        const auto g = c->group("Effect-tahoe_cristal");
        m_niveles = std::clamp(g.readEntry("Niveles", 2), 1, 4);
        m_paso = std::clamp(g.readEntry("Desenfoque", 3.0), 0.5, 8.0);
        m_bisel = std::clamp(g.readEntry("Bisel", 22.0), 2.0, 80.0);
        m_grosor = std::clamp(g.readEntry("Grosor", 14.0), 0.0, 100.0);
        m_suelo = std::clamp(g.readEntry("Suelo", 0.52), 0.0, 1.0);
        m_techo = std::clamp(g.readEntry("Techo", 0.5), 0.05, 1.0);
        colores(0, 0);
        m_clases = g.readEntry("Clases", QStringList{"tahoe-shell", "org.tahoe.finder"});
        m_menus = g.readEntry("Menus", true);
        effects->addRepaintFull();
    }

    int requestedEffectChainPosition() const override { return 19; } // justo antes del desenfoque (20)
    bool isActive() const override { return m_vale && !m_ventanas.empty() && !effects->isScreenLocked(); }
    bool blocksDirectScanout() const override { return false; }

    void prePaintScreen(ScreenPrePaintData &data) override
    {
        m_vista = data.view;
        effects->prePaintScreen(data);
    }

    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override
    {
        if (auto it = m_ajenos.find(w); it != m_ajenos.end() && it->second.vale) data.setTranslucent();
        effects->prePaintWindow(view, w, data);
    }

    bool drawWindow(const RenderTarget &rt, const RenderViewport &vp, EffectWindow *w, int mask, const Region &zona, WindowPaintData &data) override
    {
        if (m_dentro) return effects->drawWindow(rt, vp, w, mask, zona, data); // es la copia que pide OffscreenEffect
        bool puesto = false;
        const bool movida = data.xScale() != 1 || data.yScale() != 1 || data.xTranslation() || data.yTranslation() || (mask & PAINT_WINDOW_TRANSFORMED);
        if (auto it = m_ventanas.find(w); it != m_ventanas.end() && !movida && !effects->activeFullScreenEffect()) {
            if (pintar(rt, vp, w, it->second, zona, w->opacity() * data.opacity())) { mask |= PAINT_WINDOW_TRANSFORMED; puesto = true; } // el desenfoque de KWin se la salta
        }
        if (auto it = m_ajenos.find(w); it != m_ajenos.end() && it->second.vale) {
            const Ajeno &a = it->second;
            const qreal e = vp.scale();
            GLShader *s = m_clave.get();
            ShaderManager::instance()->pushShader(s);
            s->setUniform("activa", puesto ? 1.f : 0.f);
            s->setUniform("clave", a.color);
            s->setUniform("tinte", a.oscuro ? QVector4D(.07, .07, .08, .7) : QVector4D(.96, .96, .98, .7));
            s->setUniform("caja", QVector4D(a.caja.center().x() * e, a.caja.center().y() * e, a.caja.width() / 2 * e, a.caja.height() / 2 * e));
            s->setUniform("radio", float(a.radio * e));
            ShaderManager::instance()->popShader();
            m_dentro = true;
            const bool ok = OffscreenEffect::drawWindow(rt, vp, w, mask, zona, data);
            m_dentro = false;
            return ok;
        }
        return effects->drawWindow(rt, vp, w, mask, zona, data);
    }

private Q_SLOTS:
    void colores(int tipo, int)
    {
        if (tipo) return;
        auto c = KSharedConfig::openConfig("kdeglobals");
        c->reparseConfiguration();
        m_oscuro = c->group("Colors:Window").readEntry("BackgroundNormal", QColor(Qt::white)).lightnessF() < .5;
        effects->addRepaintFull();
    }

private:
    void anadir(EffectWindow *w)
    {
        SurfaceInterface *s = w->surface();
        QWindow *propia = w->internalWindow(); // los menús del propio KWin (clic derecho en la barra de una ventana)
        if (!s && !propia) return;
        const QString clase = w->windowClass();
        if (w->isPopupWindow() || std::none_of(m_clases.begin(), m_clases.end(), [&](const QString &c) { return clase.contains(c, Qt::CaseInsensitive); })) {
            if (!m_menus || !w->isPopupWindow()) return;
            if (propia) { propia->installEventFilter(this); m_ajenos[w].edad.start(); }
            if (s && !m_ajenos.contains(w)) {
                Ajeno &a = m_ajenos[w];
                a.edad.start();
                a.dano = connect(w, &EffectWindow::windowDamaged, this, &Cristal::mirar);
            }
            mirar(w);
        }
        // La superficie puede vivir más que la ventana y avisar después, y KWin no siempre anuncia el cierre con
        // windowDeleted. Con w como contexto, la conexión se corta sola cuando w deja de existir.
        if (auto &a = m_avisos[w]; !a.fin) {
            if (s) a.blur = connect(s, &SurfaceInterface::blurChanged, w, [this, w] { actualizar(w); });
            a.fin = connect(w, &QObject::destroyed, this, [this, w] {
                if (!m_avisos.contains(w)) return;
                qCInfo(TAHOE) << "ventana destruida sin aviso";
                soltar(w);
            });
        }
        actualizar(w);
    }
    void soltar(EffectWindow *w) // w puede estar ya destruida: solo vale como clave
    {
        if (auto it = m_avisos.find(w); it != m_avisos.end()) { disconnect(it->second.blur); disconnect(it->second.fin); m_avisos.erase(it); }
        if (auto it = m_ajenos.find(w); it != m_ajenos.end()) { disconnect(it->second.dano); m_ajenos.erase(it); }
        olvidar(w);
    }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (e->type() == QEvent::DynamicPropertyChange && static_cast<QDynamicPropertyChangeEvent *>(e)->propertyName() == "kwin_blur")
            if (auto v = qobject_cast<QWindow *>(o)) if (EffectWindow *w = effects->findWindow(v)) actualizar(w);
        return false;
    }
    void actualizar(EffectWindow *w)
    {
        RegionF zona;
        if (w->surface()) zona = w->surface()->blurRegion();
        else if (w->internalWindow()) zona = RegionF(Region(w->internalWindow()->property("kwin_blur").value<QRegion>()));
        const QList<Lamina> l = laminasDe(zona);
        if (l.isEmpty()) {
            if (auto it = m_ajenos.find(w); it == m_ajenos.end() || !it->second.vale) olvidar(w);
            return;
        }
        if (auto it = m_ajenos.find(w); it != m_ajenos.end() && it->second.vale) { it->second.vale = false; unredirect(w); }
        poner(w, l);
    }
    void poner(EffectWindow *w, const QList<Lamina> &l)
    {
        Datos &d = m_ventanas[w];
        d.laminas = l;
        // El Dock no lleva texto: se queda transparente del todo. Los demás van en la capa superior o son menús.
        d.texto = w->window()->layer() == OverlayLayer || w->isPopupWindow() || w->isPopupMenu() || w->isDropdownMenu();
        if (!d.item) d.item = std::make_unique<BackgroundEffectItem>(w->windowItem());
        RectF caja;
        for (const Lamina &x : l) caja = caja.united(x.caja);
        d.item->setPixelsToExpandRepaintsBelowOpaqueRegions(60);
        d.item->setEffectBoundingRect(caja.adjusted(-MARGEN, -MARGEN, MARGEN, MARGEN));
    }
    // Busca el fondo del menú. Al abrirse puede venir vacío o animado, así que se repasa durante el primer medio segundo.
    void mirar(EffectWindow *w)
    {
        auto it = m_ajenos.find(w);
        if (it == m_ajenos.end() || w->isDeleted() || !w->surface() || !w->surface()->blurRegion().isEmpty()) return;
        Ajeno &a = it->second;
        const QSizeF tam = w->window()->bufferGeometry().size();
        if (a.edad.elapsed() > (a.vale ? 500 : 3000) && a.tam == tam) return;
        a.tam = tam;
        if (tam.width() > 760 || tam.height() < 14) return;
        QElapsedTimer cuanto;
        cuanto.start();
        qreal e = 1;
        const QImage im = capturar(w, e);
        const RectF antes = a.caja;
        const bool valia = a.vale;
        a.vale = !im.isNull() && analizar(im, a);
        if (a.vale) {
            const QPointF o = w->window()->bufferGeometry().topLeft() - w->frameGeometry().topLeft();
            a.caja = RectF(a.caja.x() / e + o.x(), a.caja.y() / e + o.y(), a.caja.width() / e, a.caja.height() / e);
            a.radio = std::min<qreal>(a.caja.height() < 40 ? 8 : 13, a.caja.height() / 2);
            if (!valia) { redirect(w); setShader(w, m_clave.get()); }
            if (!valia || antes != a.caja) poner(w, {{a.caja, a.radio}});
            m_ventanas[w].oscuro = a.oscuro;
        } else if (valia) {
            unredirect(w);
            olvidar(w);
        }
        qCDebug(TAHOE) << w->windowClass() << tam << (a.vale ? "cristal" : "sin fondo liso") << a.caja << a.color << cuanto.nsecsElapsed() / 1e6 << "ms";
        if (valia != a.vale || antes != a.caja) w->addRepaintFull();
    }
    static bool analizar(const QImage &im, Ajeno &a)
    {
        // Caja: lo que es casi opaco. La sombra que dibuja la aplicación se queda fuera.
        int x0 = im.width(), x1 = -1, y0 = im.height(), y1 = -1, total = 0;
        QHash<QRgb, int> cuenta;
        for (int y = 0; y < im.height(); ++y) {
            const QRgb *f = reinterpret_cast<const QRgb *>(im.constScanLine(y));
            int i = 0, j = im.width() - 1;
            while (i <= j && qAlpha(f[i]) < 215) ++i;
            while (j >= i && qAlpha(f[j]) < 215) --j;
            if (j - i < 8) continue;
            x0 = std::min(x0, i); x1 = std::max(x1, j); y0 = std::min(y0, y); y1 = y;
            if (y % 2) continue;
            for (int x = i; x <= j; x += 2) { ++cuenta[f[x]]; ++total; }
        }
        if (x1 - x0 < 20 || y1 - y0 < 12 || !total) return false;
        QRgb mejor = 0; int n = 0;
        for (auto it = cuenta.cbegin(); it != cuenta.cend(); ++it) if (it.value() > n) { n = it.value(); mejor = it.key(); }
        if (n < total * .5) return false;
        // Tiene que llegar hasta los dos lados: si no, es una imagen o un panel con otra estructura
        int lado = 0, filas = 0;
        for (int y = y0 + 14; y < y1 - 14; y += 2) { ++filas; lado += im.pixel(x0 + 3, y) == mejor && im.pixel(x1 - 3, y) == mejor; }
        if (filas > 4 && lado < filas * .5) return false;
        const QColor c = QColor::fromRgba(qUnpremultiply(mejor));
        a.color = QVector3D(c.redF(), c.greenF(), c.blueF());
        a.oscuro = qGray(c.rgb()) < 128;
        a.caja = RectF(x0 + 1, y0 + 1, x1 - x0 - 1, y1 - y0 - 1); // sin su línea de borde
        return true;
    }
    QImage capturar(EffectWindow *w, qreal &escala)
    {
        SurfaceItem *s = w->windowItem()->surfaceItem();
        if (!s || !effects->makeOpenGLContextCurrent()) return {};
        ItemRenderer *r = effects->scene()->renderer(Compositor::self()->primaryDevice());
        if (!r) return {};
        const RectF b = w->window()->bufferGeometry();
        const RectF zona(b.topLeft() - w->frameGeometry().topLeft(), b.size());
        escala = w->window()->targetScale();
        const QSize px = (zona.size() * escala).toSize();
        if (px.isEmpty()) return {};
        auto tex = GLTexture::allocate(GL_RGBA8, px);
        if (!tex) return {};
        tex->setContentTransform(OutputTransform::FlipY);
        GLFramebuffer fb(tex.get());
        if (!fb.valid()) return {};
        RenderTarget rt(&fb);
        RenderViewport vp(zona, escala, rt, QPoint());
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
    void olvidar(EffectWindow *w)
    {
        if (auto it = m_ventanas.find(w); it != m_ventanas.end()) {
            effects->makeOpenGLContextCurrent();
            m_ventanas.erase(it);
        }
    }

    bool preparar(Lienzo &l, const QSize &t, GLenum formato)
    {
        if (l.tex.size() == size_t(m_niveles + 1) && l.tex[0]->size() == t && l.tex[0]->internalFormat() == formato) return true;
        l.fb.clear(); l.tex.clear();
        for (int i = 0; i <= m_niveles; ++i) {
            auto x = GLTexture::allocate(formato, QSize(std::max(1, t.width() >> i), std::max(1, t.height() >> i)));
            if (!x) return false;
            x->setFilter(GL_LINEAR);
            x->setWrapMode(GL_CLAMP_TO_EDGE);
            auto f = std::make_unique<GLFramebuffer>(x.get());
            if (!f->valid()) return false;
            GLFramebuffer::pushFramebuffer(f.get());
            glClearColor(0, 0, 0, 0);
            glClear(GL_COLOR_BUFFER_BIT);
            GLFramebuffer::popFramebuffer();
            l.tex.push_back(std::move(x));
            l.fb.push_back(std::move(f));
        }
        return true;
    }

    bool pintar(const RenderTarget &rt, const RenderViewport &vp, EffectWindow *w, Datos &d, const Region &zona, qreal opacidad)
    {
        RectF total;
        for (const Lamina &x : d.laminas) total = total.united(x.caja);
        // Los menús miden justo lo que ocupan: su sombra va por fuera de la ventana
        const RectF marco = m_ajenos.contains(w) ? RectF(vp.renderRect()) : w->frameGeometry();
        const Rect fondo = (total.adjusted(-MARGEN, -MARGEN, MARGEN, MARGEN).translated(w->pos()) & marco).rounded();
        if (fondo.isEmpty()) return false;
        const qreal e = vp.scale();
        const Rect fondoPx = fondo.scaled(e).rounded();
        const Rect fondoDisp = vp.mapToDeviceCoordinates(fondo).rounded();

        Lienzo &l = d.lienzos[m_vista];
        if (!preparar(l, fondoPx.size(), rt.texture() ? rt.texture()->internalFormat() : GL_RGBA8)) {
            qCWarning(TAHOE) << "sin memoria para el fondo";
            d.lienzos.erase(m_vista);
            return false;
        }
        const Region sucia = vp.mapFromDeviceCoordinatesContained(zona) & fondo;
        for (const Rect &r : sucia.rects()) l.fb[0]->blitFromRenderTarget(rt, vp, r, r.translated(-fondo.topLeft()).scaled(e).rounded());

        // Vértices: un cuadro unidad para el desenfoque y, por cada lámina, los trozos que toca repintar
        QList<GLVertex2D> v;
        auto cuadro = [&v](const RectF &r, bool unidad) {
            const float x0 = r.left(), y0 = r.top(), x1 = r.right(), y1 = r.bottom();
            auto p = [&](float x, float y) { v.append(GLVertex2D{.position = QVector2D(x, y), .texcoord = unidad ? QVector2D(x, y) : QVector2D(0, 0)}); };
            p(x0, y0); p(x1, y1); p(x0, y1); p(x0, y0); p(x1, y0); p(x1, y1);
        };
        cuadro(RectF(0, 0, 1, 1), true);
        struct Tramo { RectF caja; float radio; int ini, n; };
        QList<Tramo> tramos;
        const RectF todo(0, 0, fondoPx.width(), fondoPx.height());
        for (const Lamina &x : d.laminas) {
            const RectF caja = x.caja.translated(w->pos()).translated(-RectF(fondo).topLeft()).scaled(e);
            const RectF ancho = caja.adjusted(-MARGEN * e, -MARGEN * e, MARGEN * e, MARGEN * e) & todo;
            Tramo t{caja, float(x.radio * e), int(v.size()), 0};
            if (zona == Region::infinite()) cuadro(ancho, false);
            else for (const Rect &r : zona.rects())
                if (const RectF c = RectF(r.translated(-fondoDisp.topLeft())) & ancho; !c.isEmpty()) cuadro(c, false);
            t.n = v.size() - t.ini;
            if (t.n) tramos.append(t);
        }
        if (tramos.isEmpty()) return true;

        GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
        vbo->reset();
        vbo->setAttribLayout(std::span(GLVertexBuffer::GLVertex2DLayout), sizeof(GLVertex2D));
        auto mapa = vbo->map<GLVertex2D>(v.size());
        if (!mapa) return false;
        std::copy(v.begin(), v.end(), mapa->begin());
        vbo->unmap();
        vbo->bindArrays();

        // La textura tiene el origen abajo, como el marco: con esta matriz se copia sin voltear
        QMatrix4x4 unidad;
        unidad.translate(-1, -1);
        unidad.scale(2, 2);
        auto pasada = [&](GLShader *s, int de, int a) {
            GLTexture *t = l.tex[de].get();
            s->setUniform("mvp", unidad);
            s->setUniform("paso", QVector2D(.5 * m_paso / t->width(), .5 * m_paso / t->height()));
            t->bind();
            GLFramebuffer::pushFramebuffer(l.fb[a].get());
            vbo->draw(GL_TRIANGLES, 0, 6);
            GLFramebuffer::popFramebuffer();
        };
        ShaderManager::instance()->pushShader(m_reducir.get());
        for (int i = 0; i < m_niveles; ++i) pasada(m_reducir.get(), i, i + 1);
        ShaderManager::instance()->popShader();
        ShaderManager::instance()->pushShader(m_ampliar.get());
        for (int i = m_niveles; i > 1; --i) pasada(m_ampliar.get(), i, i - 1);
        ShaderManager::instance()->popShader();

        GLShader *s = m_lente.get();
        ShaderManager::instance()->pushShader(s);
        QMatrix4x4 proy = vp.projectionMatrix();
        proy.translate(fondoPx.x(), fondoPx.y());
        s->setUniform("mvp", proy);
        s->setUniform("tam", QVector2D(fondoPx.width(), fondoPx.height()));
        s->setUniform("escala", float(e));
        s->setUniform("opacidad", float(opacidad));
        const bool oscuro = d.oscuro < 0 ? m_oscuro : d.oscuro;
        s->setUniform("suelo", d.texto && !oscuro ? m_suelo : 0.f);
        s->setUniform("techo", !oscuro ? 1.f : d.texto ? m_techo : .85f);
        s->setUniform("nitido", 0);
        s->setUniform("borroso", 1);
        glActiveTexture(GL_TEXTURE1);
        l.tex[1]->bind();
        glActiveTexture(GL_TEXTURE0);
        l.tex[0]->bind();
        glEnable(GL_BLEND);
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
        for (int modo = 1; modo >= 0; --modo) { // primero todas las sombras, luego los cristales
            s->setUniform("sombra", float(modo));
            for (const Tramo &t : tramos) {
                s->setUniform("caja", QVector4D(t.caja.x() + t.caja.width() / 2, t.caja.y() + t.caja.height() / 2, t.caja.width() / 2, t.caja.height() / 2));
                s->setUniform("radio", t.radio);
                s->setUniform("bisel", float(std::min<qreal>(m_bisel * e, std::max(4.0f, t.radio))));
                s->setUniform("grosor", float(m_grosor * e));
                vbo->draw(GL_TRIANGLES, t.ini, t.n);
            }
        }
        glDisable(GL_BLEND);
        glActiveTexture(GL_TEXTURE1);
        l.tex[1]->unbind();
        glActiveTexture(GL_TEXTURE0);
        l.tex[0]->unbind();
        ShaderManager::instance()->popShader();
        vbo->unbindArrays();
        return true;
    }

    std::unique_ptr<GLShader> m_reducir, m_ampliar, m_lente, m_clave;
    std::unordered_map<EffectWindow *, Ajeno> m_ajenos;
    std::unordered_map<EffectWindow *, Datos> m_ventanas;
    struct Avisos { QMetaObject::Connection blur, fin; };
    std::unordered_map<EffectWindow *, Avisos> m_avisos;
    RenderView *m_vista = nullptr;
    QStringList m_clases;
    bool m_vale = false, m_oscuro = false, m_menus = true, m_dentro = false;
    int m_niveles = 2;
    float m_paso = 3, m_bisel = 22, m_grosor = 14, m_suelo = .52, m_techo = .5;
};

KWIN_EFFECT_FACTORY_SUPPORTED(Cristal, "metadata.json", return effects->isOpenGLCompositing();)

}

#include "cristal.moc"
