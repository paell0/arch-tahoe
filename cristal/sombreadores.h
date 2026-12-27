#pragma once
// KWin antepone la versión y la precisión.
static const char *VERTICE = R"(
uniform mat4 mvp;
in vec2 position;
in vec2 texcoord;
out vec2 uv;
out vec2 pos;
void main() { gl_Position = mvp * vec4(position, 0.0, 1.0); uv = texcoord; pos = position; }
)";

// Desenfoque Kawase doble: reducir y ampliar
static const char *REDUCIR = R"(
uniform sampler2D tex;
uniform vec2 paso;
in vec2 uv;
in vec2 pos;
out vec4 fragColor;
void main() {
    vec4 s = texture(tex, uv) * 4.0;
    s += texture(tex, uv - paso) + texture(tex, uv + paso);
    s += texture(tex, uv + vec2(paso.x, -paso.y)) + texture(tex, uv + vec2(-paso.x, paso.y));
    fragColor = s / 8.0;
}
)";
static const char *AMPLIAR = R"(
uniform sampler2D tex;
uniform vec2 paso;
in vec2 uv;
in vec2 pos;
out vec4 fragColor;
void main() {
    vec4 s = texture(tex, uv + vec2(-paso.x * 2.0, 0.0)) + texture(tex, uv + vec2(paso.x * 2.0, 0.0));
    s += texture(tex, uv + vec2(0.0, paso.y * 2.0)) + texture(tex, uv + vec2(0.0, -paso.y * 2.0));
    s += (texture(tex, uv + paso) + texture(tex, uv - paso)) * 2.0;
    s += (texture(tex, uv + vec2(paso.x, -paso.y)) + texture(tex, uv + vec2(-paso.x, paso.y))) * 2.0;
    fragColor = s / 12.0;
}
)";

// Lente: el borde es un cuarto de círculo de vidrio (n = 1,5) y desvía la luz según Snell.
static const char *LENTE = R"(
uniform sampler2D nitido;
uniform sampler2D borroso;
uniform vec2 tam;        // tamaño del fondo capturado
uniform vec4 caja;       // centro y semilados
uniform float radio;
uniform float bisel;     // ancho de la zona curva
uniform float grosor;    // vidrio plano bajo la curva
uniform float opacidad;
uniform float escala;
uniform float suelo;     // luz mínima, para que el texto oscuro se lea sobre fondos oscuros
uniform float techo;     // luz máxima: lo contrario, para el texto blanco del modo oscuro
uniform float sombra;    // 1: solo la sombra
in vec2 uv;
in vec2 pos;
out vec4 fragColor;

float forma(vec2 p) {
    vec2 q = abs(p - caja.xy) - caja.zw + radio;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radio;
}
vec2 normal(vec2 p) {
    vec2 c = p - caja.xy, q = abs(c) - caja.zw + radio, s = vec2(c.x < 0.0 ? -1.0 : 1.0, c.y < 0.0 ? -1.0 : 1.0);
    if (q.x > 0.0 && q.y > 0.0) return normalize(q) * s;
    return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}
vec3 fondo(vec2 p, float n) {
    vec2 t = clamp(vec2(p.x / tam.x, 1.0 - p.y / tam.y), 0.001, 0.999);
    return mix(texture(borroso, t).rgb, texture(nitido, t).rgb, n);
}
void main() {
    float f = forma(pos);
    if (sombra > 0.5) {
        float g = forma(pos - vec2(0.0, 5.0 * escala)) / escala;
        float a = 0.13 * (1.0 - smoothstep(-10.0, 24.0, g)) * opacidad;
        fragColor = vec4(0.0, 0.0, 0.0, a);
        return;
    }
    float d = -f;
    float x = 1.0 - clamp(d / bisel, 0.0, 1.0);
    vec2 n = normal(pos);
    float xi = min(x, 0.995);
    float desvio = tan(asin(xi) - asin(xi / 1.5)) * (bisel * sqrt(1.0 - xi * xi) + grosor);
    float claro = 0.65 * x * x;
    vec3 c;
    c.r = fondo(pos - n * desvio * 0.96, claro).r;
    c.g = fondo(pos - n * desvio, claro).g;
    c.b = fondo(pos - n * desvio * 1.04, claro).b;
    c = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.3), 0.0);

    float luz = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = suelo + luz * (1.0 - suelo) + (c - luz) * (1.0 - 0.25 * suelo);
    c *= techo;
    float brillo = 0.45 + 0.55 * step(0.999, techo);

    // luz de arriba a la izquierda, con rebote en el canto opuesto
    float l = dot(n, normalize(vec2(-0.55, -0.83)));
    float px = d / escala;
    float canto = 1.0 - smoothstep(0.4, 1.6, px);
    c += brillo * canto * (0.10 + 0.58 * pow(abs(l), 1.6));
    c += brillo * exp(-px / 7.0) * 0.14 * max(l, 0.0);
    c *= 1.0 - exp(-px / 9.0) * 0.10 * max(-l, 0.0);
    float a = clamp(0.5 - f, 0.0, 1.0) * opacidad;
    fragColor = vec4(min(c, 1.0) * a, a);
}
)";

// Menús de otras aplicaciones: quita el color de fondo (como «color a transparencia») y deja un tinte encima del cristal.
// modelViewProjectionMatrix, sampler y modulation los rellena OffscreenEffect.
static const char *VERTICE_CLAVE = R"(
uniform mat4 modelViewProjectionMatrix;
in vec2 position;
in vec2 texcoord;
out vec2 uv;
out vec2 pos;
void main() { gl_Position = modelViewProjectionMatrix * vec4(position, 0.0, 1.0); uv = texcoord; pos = position; }
)";
static const char *CLAVE = R"(
uniform sampler2D sampler;
uniform vec4 modulation;
uniform float activa;
uniform vec3 clave;
uniform vec4 tinte;
uniform vec4 caja;
uniform float radio;
in vec2 uv;
in vec2 pos;
out vec4 fragColor;
void main() {
    vec4 t = texture(sampler, uv);
    if (activa < 0.5) { fragColor = t * modulation; return; }
    vec2 q = abs(pos - caja.xy) - caja.zw + radio;
    float f = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radio;
    float dentro = clamp(0.5 - f, 0.0, 1.0);
    vec3 c = t.a > 0.0 ? t.rgb / t.a : clave;
    vec3 k = clamp(clave, 0.004, 0.996);
    vec3 d = mix((k - c) / k, (c - k) / (1.0 - k), step(k, c));
    float a = clamp(max(d.r, max(d.g, d.b)), 0.0, 1.0);
    vec4 p = vec4(clamp(c - (1.0 - a) * k, 0.0, 1.0), a) * t.a;
    p.rgb = min(p.rgb, vec3(p.a));
    p += vec4(tinte.rgb * tinte.a, tinte.a) * (1.0 - p.a);
    fragColor = p * dentro * modulation;
}
)";
