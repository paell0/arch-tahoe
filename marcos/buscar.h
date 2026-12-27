#pragma once
// Busca en la esquina de una ventana sus botones de cerrar, minimizar y ampliar: ×  –  □
#include <QImage>
#include <QList>
#include <QRect>
#include <algorithm>
#include <array>
#include <cmath>
#include <optional>
#include <vector>

struct Botones {
    std::array<QRect, 3> dibujo; // en píxeles de la imagen
    bool operator==(const Botones &) const = default;
};

// Mediana de cada fila: el fondo de la barra a esa altura
inline std::vector<QRgb> fondoPorFilas(const QImage &im)
{
    std::vector<QRgb> f(im.height());
    std::vector<int> c[3];
    for (int y = 0; y < im.height(); ++y) {
        auto *l = reinterpret_cast<const QRgb *>(im.constScanLine(y));
        for (auto &v : c) v.clear();
        for (int x = 0; x < im.width(); ++x) { c[0].push_back(qRed(l[x])); c[1].push_back(qGreen(l[x])); c[2].push_back(qBlue(l[x])); }
        for (auto &v : c) std::nth_element(v.begin(), v.begin() + v.size() / 2, v.end());
        const size_t m = c[0].size() / 2;
        f[y] = qRgb(c[0][m], c[1][m], c[2][m]);
    }
    return f;
}

inline std::optional<Botones> buscarBotones(const QImage &im, qreal e)
{
    const int w = im.width(), h = im.height();
    if (w < 60 * e || h < 30 * e) return {};
    const auto fondo = fondoPorFilas(im);
    std::vector<char> m(w * h);
    for (int y = 0; y < h; ++y) {
        auto *l = reinterpret_cast<const QRgb *>(im.constScanLine(y));
        for (int x = 0; x < w; ++x)
            m[y * w + x] = std::max({std::abs(qRed(l[x]) - qRed(fondo[y])), std::abs(qGreen(l[x]) - qGreen(fondo[y])), std::abs(qBlue(l[x]) - qBlue(fondo[y]))}) > 36;
    }
    auto tinta = [&](QPoint p, int r) {
        for (int y = p.y() - r; y <= p.y() + r; ++y) for (int x = p.x() - r; x <= p.x() + r; ++x)
            if (x >= 0 && y >= 0 && x < w && y < h && m[y * w + x]) return true;
        return false;
    };
    // Trazos conectados
    std::vector<char> visto(w * h);
    QList<QRect> t;
    std::vector<QPoint> pila;
    for (int y = 0; y < h; ++y) for (int x = 0; x < w; ++x) {
        if (!m[y * w + x] || visto[y * w + x]) continue;
        int x0 = x, x1 = x, y0 = y, y1 = y;
        pila.assign(1, QPoint(x, y)); visto[y * w + x] = 1;
        while (!pila.empty()) {
            const QPoint p = pila.back(); pila.pop_back();
            x0 = std::min(x0, p.x()); x1 = std::max(x1, p.x()); y0 = std::min(y0, p.y()); y1 = std::max(y1, p.y());
            for (int b = -1; b <= 1; ++b) for (int a = -1; a <= 1; ++a) {
                const int u = p.x() + a, v = p.y() + b;
                if (u >= 0 && v >= 0 && u < w && v < h && m[v * w + u] && !visto[v * w + u]) { visto[v * w + u] = 1; pila.push_back({u, v}); }
            }
        }
        const QRect r(QPoint(x0, y0), QPoint(x1, y1));
        const qreal cy = (y0 + y1) / 2.0;
        if (x0 < 3 * e || cy < 7 * e || cy > 36 * e || (r.width() < 3 * e && r.height() < 3 * e)) continue; // esquina, borde o mota
        t.append(r);
    }
    std::sort(t.begin(), t.end(), [](const QRect &a, const QRect &b) { return a.x() < b.x(); });
    if (t.size() < 3) return {};
    const QRect a = t[0], b = t[1], c = t[2];
    auto cx = [](const QRect &r) { return r.x() + r.width() / 2.0; };
    auto cy = [](const QRect &r) { return r.y() + r.height() / 2.0; };
    auto cuadrado = [&](const QRect &r) { return r.width() >= 6 * e && r.width() <= 15 * e && std::abs(r.width() - r.height()) <= 3 * e; };
    const qreal d1 = cx(b) - cx(a), d2 = cx(c) - cx(b);
    const bool vale = cuadrado(a) && cuadrado(c) && b.width() >= 5 * e && b.width() <= 15 * e && b.height() <= std::ceil(3 * e)
        && d1 >= 18 * e && d1 <= 42 * e && std::abs(d1 - d2) <= 4 * e && std::abs(cy(a) - cy(c)) <= 2.5 * e
        && cy(b) >= a.top() && cy(b) <= a.bottom() + 3 * e
        && tinta(QPoint(int(cx(a)), int(cy(a))), 1) // el aspa pasa por el centro
        && !tinta(QPoint(int(cx(c)), int(cy(c))), 0);
    if (!vale) return {};
    return Botones{{a, b, c}};
}
