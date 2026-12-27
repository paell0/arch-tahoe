// Ratón simulado para el banco de pruebas. Uso: raton m X Y | l | r | k CODIGO | d/u CODIGO (pulsar/soltar tecla) | p/s (pulsar/soltar botón) | w MS ...
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "fake-input.h"
static struct org_kde_kwin_fake_input *f;
static void g(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
    if (!strcmp(i, "org_kde_kwin_fake_input")) f = wl_registry_bind(r, n, &org_kde_kwin_fake_input_interface, v < 4 ? v : 4);
}
static void gr(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener L = {g, gr};
int main(int c, char **a) {
    struct wl_display *d = wl_display_connect(NULL);
    if (!d) return 1;
    wl_registry_add_listener(wl_display_get_registry(d), &L, NULL);
    wl_display_roundtrip(d);
    if (!f) { fprintf(stderr, "sin permiso para simular el ratón\n"); return 2; }
    org_kde_kwin_fake_input_authenticate(f, "banco", "pruebas");
    for (int i = 1; i < c; i++) {
        if (*a[i] == 'm') { int x = atoi(a[++i]), y = atoi(a[++i]); org_kde_kwin_fake_input_pointer_motion_absolute(f, wl_fixed_from_int(x), wl_fixed_from_int(y)); }
        else if (*a[i] == 'l' || *a[i] == 'r') { int b = *a[i] == 'l' ? 272 : 273; org_kde_kwin_fake_input_button(f, b, 1); wl_display_roundtrip(d); usleep(60000); org_kde_kwin_fake_input_button(f, b, 0); }
        else if (*a[i] == 'k') { int k = atoi(a[++i]); org_kde_kwin_fake_input_keyboard_key(f, k, 1); wl_display_roundtrip(d); usleep(50000); org_kde_kwin_fake_input_keyboard_key(f, k, 0); }
        else if (*a[i] == 'd' || *a[i] == 'u') { int b = *a[i] == 'd'; org_kde_kwin_fake_input_keyboard_key(f, atoi(a[++i]), b); }
        else if (*a[i] == 'p' || *a[i] == 's') org_kde_kwin_fake_input_button(f, 272, *a[i] == 'p');
        else if (*a[i] == 'w') usleep(atoi(a[++i]) * 1000);
        wl_display_roundtrip(d); usleep(80000);
    }
    return 0;
}
