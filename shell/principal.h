#pragma once
// Cuál es la pantalla principal según KWin. Qt en Wayland no lo sabe: da la primera que se anunció.
#include "wayland-kde-output-order-v1-client-protocol.h"
#include <QGuiApplication>
#include <QScreen>
#include <cstring>
#include <functional>

class Principal
{
public:
    explicit Principal(std::function<void()> cambio) : m_cambio(std::move(cambio))
    {
        auto *n = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        if (!n) return;
        static const wl_registry_listener reg = {
            [](void *d, wl_registry *r, uint32_t id, const char *i, uint32_t) {
                static const kde_output_order_v1_listener orden = {
                    [](void *d, kde_output_order_v1 *, const char *nombre) { // el primero de la lista es la principal
                        auto *p = static_cast<Principal *>(d);
                        if (p->m_nueva.isEmpty()) p->m_nueva = QString::fromUtf8(nombre);
                    },
                    [](void *d, kde_output_order_v1 *) {
                        auto *p = static_cast<Principal *>(d);
                        const QString n = std::exchange(p->m_nueva, QString());
                        if (n.isEmpty() || n == p->m_nombre) return;
                        p->m_nombre = n;
                        p->m_cambio();
                    }};
                if (!std::strcmp(i, kde_output_order_v1_interface.name))
                    kde_output_order_v1_add_listener(static_cast<kde_output_order_v1 *>(wl_registry_bind(r, id, &kde_output_order_v1_interface, 1)), &orden, d);
            },
            [](void *, wl_registry *, uint32_t) {}};
        wl_registry_add_listener(wl_display_get_registry(n->display()), &reg, this);
    }
    QScreen *pantalla() const
    {
        for (auto *s : QGuiApplication::screens()) if (s->name() == m_nombre) return s;
        return QGuiApplication::primaryScreen();
    }
private:
    std::function<void()> m_cambio;
    QString m_nombre, m_nueva;
};
