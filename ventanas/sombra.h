#pragma once
// Sombra de las ventanas, común a la decoración y al efecto de marcos
#include <QImage>
#include <QPainter>
#include <algorithm>
#include <vector>

constexpr int kAireSombra = 64; // lo que sobresale por cada lado

// Desenfoque de caja en una dimensión; tres pasadas aproximan una gaussiana.
inline void caja(std::vector<float> &v, int w, int h, int r, bool horizontal)
{
    std::vector<float> out(v.size());
    const int n = horizontal ? w : h, m = horizontal ? h : w;
    for (int j = 0; j < m; ++j) {
        auto at = [&](int i) -> float { return (i < 0 || i >= n) ? 0.f : v[horizontal ? j * w + i : i * w + j]; };
        float s = 0;
        for (int i = -r; i <= r; ++i) s += at(i);
        for (int i = 0; i < n; ++i) {
            out[horizontal ? j * w + i : i * w + j] = s / (2 * r + 1);
            s += at(i + r + 1) - at(i - r);
        }
    }
    v.swap(out);
}

inline QImage imagenSombra(bool activa, qreal radio)
{
    const int pad = kAireSombra, dy = activa ? 18 : 8, blur = activa ? 15 : 9, lado = 2 * int(radio) + 90;
    const int t = lado + 2 * pad;
    QImage img(t, t, QImage::Format_ARGB32_Premultiplied);
    img.fill(Qt::transparent);
    QImage base(t, t, QImage::Format_Grayscale8);
    base.fill(0);
    {
        QPainter p(&base);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        p.drawRoundedRect(QRectF(pad, pad + dy, lado, lado), radio, radio);
    }
    std::vector<float> v(t * t);
    for (int y = 0; y < t; ++y) for (int x = 0; x < t; ++x) v[y * t + x] = base.constScanLine(y)[x] / 255.f;
    for (int k = 0; k < 3; ++k) { caja(v, t, t, blur, true); caja(v, t, t, blur, false); }
    const float a = activa ? 0.42f : 0.24f;
    for (int y = 0; y < t; ++y) {
        auto *l = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < t; ++x) l[x] = qRgba(0, 0, 0, int(v[y * t + x] * a * 255));
    }
    {   // el hueco de la propia ventana queda limpio
        QPainter p(&img);
        p.setRenderHint(QPainter::Antialiasing);
        p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::black);
        p.drawRoundedRect(QRectF(pad, pad, lado, lado), radio, radio);
    }
    return img;
}
