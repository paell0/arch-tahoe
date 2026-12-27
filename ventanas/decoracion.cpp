// Decoración de ventanas: semáforo a la izquierda, título centrado, esquinas amplias.
#include "sombra.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>
#include <QPainter>
#include <QPainterPath>
#include <cmath>

using namespace KDecoration3;

namespace {
constexpr qreal kTitulo = 38;   // alto de la barra
constexpr qreal kRadio = 16;    // esquinas
constexpr qreal kRadioApp = 24; // ventanas con la barra dibujada por la propia aplicación
constexpr qreal kBoton = 14;    // diámetro del semáforo
constexpr qreal kPaso = 23;     // distancia entre centros
constexpr qreal kMargen = 13;   // borde izquierdo del primer botón

std::shared_ptr<DecorationShadow> sombra(bool activa, qreal radio)
{
    static std::shared_ptr<DecorationShadow> cache[2][2];
    auto &c = cache[radio > kRadio][activa];
    if (c) return c;
    const QImage img = imagenSombra(activa, radio);
    const int pad = kAireSombra, t = img.width();
    c = std::make_shared<DecorationShadow>();
    c->setPadding(QMarginsF(pad, pad, pad, pad));
    c->setInnerShadowRect(QRectF(t / 2.0 - 1, t / 2.0 - 1, 2, 2));
    c->setShadow(img);
    return c;
}
}

class Deco;
class Boton : public DecorationButton
{
    Q_OBJECT
public:
    Boton(DecorationButtonType t, Deco *d);
    void paint(QPainter *p, const QRectF &) override;
};

class Deco : public Decoration
{
    Q_OBJECT
public:
    explicit Deco(QObject *parent = nullptr, const QVariantList &args = {}) : Decoration(parent, args) {}

    bool init() override
    {
        auto *w = window();
        for (auto t : {DecorationButtonType::Close, DecorationButtonType::Minimize, DecorationButtonType::Maximize}) {
            auto *b = new Boton(t, this);
            m_botones << b;
            // Al pasar por uno se encienden los símbolos de los tres
            connect(b, &DecorationButton::hoveredChanged, this, [this] { update(titleBar()); });
        }
        connect(w, &DecoratedWindow::widthChanged, this, &Deco::colocar);
        connect(w, &DecoratedWindow::maximizedChanged, this, &Deco::colocar);
        connect(w, &DecoratedWindow::activeChanged, this, [this] { aspecto(); update(); });
        connect(w, &DecoratedWindow::captionChanged, this, [this] { update(titleBar()); });
        connect(w, &DecoratedWindow::paletteChanged, this, [this] { aspecto(); update(); });
        colocar();
        return true;
    }
    bool encima() const { for (auto *b : m_botones) if (b->isHovered()) return true; return false; }
    bool oscuro() const { return fondo().lightnessF() < 0.5; }
    QColor fondo() const
    {
        return window()->color(window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
    }
    // Aplicaciones que dibujan su barra y su semáforo: solo ponemos esquinas, borde y sombra
    bool integrada() const { return window()->windowClass().contains(QLatin1String("org.tahoe.finder")); }
    qreal radio() const { return integrada() ? kRadioApp : kRadio; }
    void paint(QPainter *p, const QRectF &repaint) override
    {
        if (integrada()) return;
        auto *w = window();
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        const QRectF barra(0, 0, size().width(), kTitulo);
        const qreal r = w->isMaximized() ? 0 : kRadio;
        QPainterPath forma;
        forma.addRoundedRect(QRectF(barra.x(), barra.y(), barra.width(), barra.height() + r), r, r);
        p->setClipRect(barra);
        p->fillPath(forma, fondo());
        QFont f(QStringLiteral("Inter"));
        f.setPixelSize(13);
        f.setWeight(QFont::DemiBold);
        p->setFont(f);
        QColor tinta = w->color(w->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::Foreground);
        if (!w->isActive()) tinta.setAlphaF(0.45);
        p->setPen(tinta);
        const qreal izq = kMargen + 3 * kPaso + 8;
        const QRectF hueco(izq, 0, barra.width() - 2 * izq, kTitulo);
        if (hueco.width() > 30)
            p->drawText(hueco, Qt::AlignCenter, p->fontMetrics().elidedText(w->caption(), Qt::ElideMiddle, int(hueco.width())));
        p->restore();
        for (auto *b : m_botones) b->paint(p, repaint);
    }

private:
    void colocar()
    {
        const bool app = integrada();
        setBorders(QMarginsF(0, app ? 0 : kTitulo, 0, 0));
        setResizeOnlyBorders(window()->isMaximized() ? QMarginsF() : QMarginsF(6, 6, 6, 6));
        setTitleBar(app ? QRectF() : QRectF(0, 0, window()->width(), kTitulo));
        for (int i = 0; i < m_botones.size(); ++i)
            m_botones[i]->setGeometry(app ? QRectF() : QRectF(kMargen + i * kPaso, (kTitulo - kBoton) / 2, kBoton, kBoton));
        aspecto();
        update();
    }
    void aspecto()
    {
        const bool max = window()->isMaximized();
        setBorderRadius(BorderRadius(max ? 0 : radio()));
        const QColor linea = oscuro() ? QColor(255, 255, 255, 46) : QColor(0, 0, 0, 34);
        setBorderOutline(max ? BorderOutline() : BorderOutline(1, linea, BorderRadius(radio())));
        setShadow(max ? nullptr : sombra(window()->isActive(), radio()));
    }
    QList<Boton *> m_botones;
};

Boton::Boton(DecorationButtonType t, Deco *d) : DecorationButton(t, d, d) {}

void Boton::paint(QPainter *p, const QRectF &)
{
    auto *d = static_cast<Deco *>(decoration());
    if (!d || !isVisible()) return;
    const bool grupo = d->encima();
    const bool vivo = isEnabled() && (d->window()->isActive() || grupo);
    QColor c;
    switch (type()) {
    case DecorationButtonType::Close: c = QColor("#ff5f57"); break;
    case DecorationButtonType::Minimize: c = QColor("#febc2e"); break;
    default: c = QColor("#28c840");
    }
    if (!vivo) c = d->oscuro() ? QColor("#55555a") : QColor("#d0d0d4");
    if (isPressed()) c = c.darker(125);
    p->save();
    p->setRenderHint(QPainter::Antialiasing);
    const QRectF g = geometry();
    p->setPen(QPen(QColor(0, 0, 0, 28), 0.7));
    p->setBrush(c);
    p->drawEllipse(g.adjusted(.35, .35, -.35, -.35));
    if (vivo && grupo) {
        p->translate(g.center());
        QPen t(QColor(0, 0, 0, 150), 1.5, Qt::SolidLine, Qt::RoundCap);
        p->setPen(t);
        if (type() == DecorationButtonType::Close) {
            p->drawLine(QPointF(-2.6, -2.6), QPointF(2.6, 2.6));
            p->drawLine(QPointF(2.6, -2.6), QPointF(-2.6, 2.6));
        } else if (type() == DecorationButtonType::Minimize) {
            p->drawLine(QPointF(-3.6, 0), QPointF(3.6, 0));
        } else {
            p->setPen(Qt::NoPen);
            p->setBrush(QColor(0, 0, 0, 150));
            const qreal s = isChecked() ? -1 : 1; // maximizada: flechas hacia dentro
            p->drawPolygon(QPolygonF({QPointF(-3.4, -3.4) * s, QPointF(1.6, -3.4) * s, QPointF(-3.4, 1.6) * s}));
            p->drawPolygon(QPolygonF({QPointF(3.4, 3.4) * s, QPointF(-1.6, 3.4) * s, QPointF(3.4, -1.6) * s}));
        }
    }
    p->restore();
}

K_PLUGIN_FACTORY_WITH_JSON(TahoeFactory, "tahoe.json", registerPlugin<Deco>();)
#include "decoracion.moc"
