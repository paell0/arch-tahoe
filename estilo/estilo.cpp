// Estilo Tahoe para las aplicaciones Qt: es Brisa con los menús de macOS.
//
// El menú solo pinta un tinte y pide desenfoque con su forma; el vidrio lo pone el efecto tahoe_cristal
// (o el desenfoque normal de KWin si no está). Todo lo que no es un menú lo dibuja Brisa.
//
// SPDX-License-Identifier: GPL-2.0-or-later
#include <KWindowEffects>
#include <QEvent>
#include <QMenu>
#include <QPainter>
#include <QPainterPath>
#include <QProxyStyle>
#include <QStyleOption>
#include <QStylePlugin>
#include <cmath>

constexpr int kRadio = 13, kRadioFila = 8, kMargen = 5, kFila = 24, kSep = 11, kAire = 11, kMarca = 16, kFlecha = 16;

static bool oscuro(const QPalette &p) { return p.color(QPalette::Window).lightnessF() < .5; }
static QColor velo(const QPalette &p, qreal a) { return oscuro(p) ? QColor::fromRgbF(1, 1, 1, a * 1.15) : QColor::fromRgbF(0, 0, 0, a); }

// Rectángulo redondeado, línea a línea: el efecto deduce el radio por el área que falta en las esquinas
static QRegion redondo(const QSize &t)
{
    QRegion r(0, kRadio, t.width(), t.height() - 2 * kRadio);
    for (int y = 0; y < kRadio; ++y) {
        const qreal d = kRadio - y - .5;
        const int x = std::round(kRadio - std::sqrt(kRadio * kRadio - d * d));
        r += QRect(x, y, t.width() - 2 * x, 1);
        r += QRect(x, t.height() - 1 - y, t.width() - 2 * x, 1);
    }
    return r;
}

class Estilo : public QProxyStyle
{
    Q_OBJECT
public:
    Estilo() : QProxyStyle(QStringLiteral("breeze")) { }

    using QProxyStyle::polish;
    using QProxyStyle::unpolish;
    void polish(QWidget *w) override
    {
        if (!qobject_cast<QMenu *>(w)) return QProxyStyle::polish(w);
        w->setAttribute(Qt::WA_TranslucentBackground);
        w->setAttribute(Qt::WA_Hover);
        w->installEventFilter(this);
    }
    void unpolish(QWidget *w) override
    {
        if (!qobject_cast<QMenu *>(w)) return QProxyStyle::unpolish(w);
        w->removeEventFilter(this);
        w->setAttribute(Qt::WA_TranslucentBackground, false);
        if (w->windowHandle()) KWindowEffects::enableBlurBehind(w->windowHandle(), false);
    }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (e->type() == QEvent::Show || e->type() == QEvent::Resize) {
            auto w = qobject_cast<QMenu *>(o);
            if (w && w->isWindow() && w->windowHandle() && w->height() > 2 * kRadio) KWindowEffects::enableBlurBehind(w->windowHandle(), true, redondo(w->size()));
        }
        return QProxyStyle::eventFilter(o, e);
    }

    int pixelMetric(PixelMetric m, const QStyleOption *o, const QWidget *w) const override
    {
        if (!w || qobject_cast<const QMenu *>(w)) switch (m) {
            case PM_MenuPanelWidth: return 0;
            case PM_MenuHMargin: case PM_MenuVMargin: return kMargen;
            case PM_SubMenuOverlap: return -2;
            default: break;
        }
        if (m == PM_ToolTipLabelFrameWidth) return 7;
        return QProxyStyle::pixelMetric(m, o, w);
    }
    int styleHint(StyleHint h, const QStyleOption *o, const QWidget *w, QStyleHintReturn *r) const override
    {
        if (h == SH_Menu_Mask && qobject_cast<const QMenu *>(w)) return 0;
        return QProxyStyle::styleHint(h, o, w, r);
    }

    QSize sizeFromContents(ContentsType t, const QStyleOption *o, const QSize &s, const QWidget *w) const override
    {
        const auto m = qstyleoption_cast<const QStyleOptionMenuItem *>(o);
        if (t != CT_MenuItem || !m || !qobject_cast<const QMenu *>(w)) return QProxyStyle::sizeFromContents(t, o, s, w);
        if (m->menuItemType == QStyleOptionMenuItem::Separator) return m->text.isEmpty() ? QSize(20, kSep) /* con ancho 0 QMenu lo descarta */ : QSize(s.width() + 2 * kAire, kFila);
        const int ancho = izquierda(m) + QFontMetrics(m->font).horizontalAdvance(sinTeclas(m->text)) + kAire + (m->text.contains('\t') ? 28 : 0)
            + (m->menuItemType == QStyleOptionMenuItem::SubMenu ? kFlecha : 0);
        return QSize(std::max(ancho, 130), std::max(kFila, QFontMetrics(m->font).height() + 6));
    }

    void drawPrimitive(PrimitiveElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const override
    {
        if (qobject_cast<const QMenu *>(w)) {
            if (e == PE_FrameMenu) return;
            if (e == PE_PanelMenu) {
                p->save();
                p->setRenderHint(QPainter::Antialiasing);
                p->setCompositionMode(QPainter::CompositionMode_Source);
                p->setPen(Qt::NoPen);
                p->setBrush(oscuro(o->palette) ? QColor::fromRgbF(.07, .07, .08, .7) : QColor::fromRgbF(.96, .96, .98, .7));
                p->drawRoundedRect(o->rect, kRadio, kRadio);
                p->restore();
                return;
            }
        }
        QProxyStyle::drawPrimitive(e, o, p, w);
    }

    void drawControl(ControlElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const override
    {
        if (qobject_cast<const QMenu *>(w)) {
            if (e == CE_MenuEmptyArea || e == CE_MenuHMargin || e == CE_MenuVMargin) return;
            if (const auto m = qstyleoption_cast<const QStyleOptionMenuItem *>(o); m && e == CE_MenuItem) return fila(m, p);
        }
        QProxyStyle::drawControl(e, o, p, w);
    }

private:
    static QString sinTeclas(const QString &t)
    {
        QString r;
        for (int i = 0; i < t.size() && t[i] != '\t'; ++i) {
            if (t[i] == '&' && i + 1 < t.size() && t[i + 1] != '\t') ++i;
            else if (t[i] == '&') continue;
            r += t[i];
        }
        return r;
    }
    static int izquierda(const QStyleOptionMenuItem *m)
    {
        return kAire + (m->menuHasCheckableItems ? kMarca : 0) + (m->maxIconWidth > 0 ? 16 + 8 : 0);
    }

    void fila(const QStyleOptionMenuItem *m, QPainter *p) const
    {
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        const bool activa = m->state & State_Enabled, der = m->direction == Qt::RightToLeft;
        const QRect r = m->rect;
        auto sitio = [&](int x, int ancho) { return visualRect(m->direction, r, QRect(r.x() + x, r.y(), ancho, r.height())); };
        const QColor tinta = m->palette.color(QPalette::Active, QPalette::WindowText);
        if (m->menuItemType == QStyleOptionMenuItem::Separator) {
            if (m->text.isEmpty()) p->fillRect(QRectF(r.x() + kAire, r.y() + kSep / 2, r.width() - 2 * kAire, 1), velo(m->palette, .13));
            else {
                QFont f = m->font; f.setPointSizeF(f.pointSizeF() * .88); f.setWeight(QFont::DemiBold);
                QColor c = tinta; c.setAlphaF(.55);
                p->setFont(f); p->setPen(c);
                p->drawText(sitio(kAire, r.width() - 2 * kAire), Qt::AlignVCenter | (der ? Qt::AlignRight : Qt::AlignLeft) | Qt::TextHideMnemonic, m->text);
            }
            p->restore();
            return;
        }
        const bool elegida = activa && (m->state & State_Selected);
        if (elegida) {
            p->setPen(Qt::NoPen);
            p->setBrush(m->palette.color(QPalette::Active, QPalette::Highlight));
            p->drawRoundedRect(r, kRadioFila, kRadioFila);
        }
        QColor c = elegida ? m->palette.color(QPalette::Active, QPalette::HighlightedText) : tinta;
        if (!activa) c.setAlphaF(.32);
        int x = kAire;
        if (m->menuHasCheckableItems) {
            if (m->checked) {
                const QRectF q = sitio(x - 2, 12);
                QPainterPath v;
                v.moveTo(q.x() + 1, q.center().y() + .5); v.lineTo(q.x() + 4, q.center().y() + 4); v.lineTo(q.x() + 10, q.center().y() - 4.5);
                p->setBrush(Qt::NoBrush);
                p->strokePath(v, QPen(c, 1.7, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            }
            x += kMarca;
        }
        if (m->maxIconWidth > 0) {
            if (!m->icon.isNull()) {
                const QRect q = sitio(x, 16);
                const QPixmap i = m->icon.pixmap(QSize(16, 16), p->device()->devicePixelRatioF(), !activa ? QIcon::Disabled : elegida ? QIcon::Selected : QIcon::Normal, m->checked ? QIcon::On : QIcon::Off);
                if (!activa) p->setOpacity(.5);
                proxy()->drawItemPixmap(p, q, Qt::AlignCenter, i);
                p->setOpacity(1);
            }
            x += 24;
        }
        const bool sub = m->menuItemType == QStyleOptionMenuItem::SubMenu;
        const int fin = r.width() - kAire;
        QFont f = m->font;
        p->setFont(f);
        p->setPen(c);
        const int corte = m->text.indexOf('\t');
        const int lado = der ? Qt::AlignRight : Qt::AlignLeft, otro = der ? Qt::AlignLeft : Qt::AlignRight;
        p->drawText(sitio(x, fin - x), Qt::AlignVCenter | Qt::TextSingleLine | Qt::TextHideMnemonic | lado, corte < 0 ? m->text : m->text.left(corte));
        if (corte >= 0) {
            if (!elegida && activa) { QColor g = c; g.setAlphaF(.5); p->setPen(g); }
            p->drawText(sitio(x, fin - x - (sub ? kFlecha : 0)), Qt::AlignVCenter | Qt::TextSingleLine | otro, m->text.mid(corte + 1));
        }
        if (sub) {
            const QRectF q = sitio(fin - 6, 6);
            const qreal s = der ? -1 : 1, cx = q.center().x(), cy = q.center().y() + .5;
            QPainterPath v;
            v.moveTo(cx - 2 * s, cy - 4); v.lineTo(cx + 2 * s, cy); v.lineTo(cx - 2 * s, cy + 4);
            if (!elegida && activa) c.setAlphaF(.6);
            p->setBrush(Qt::NoBrush);
            p->strokePath(v, QPen(c, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        }
        p->restore();
    }
};

class Enchufe : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "tahoe.json")
public:
    QStyle *create(const QString &n) override { return n.compare(QLatin1String("tahoe"), Qt::CaseInsensitive) == 0 ? new Estilo : nullptr; }
};

#include "estilo.moc"
