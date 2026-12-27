#version 300 es
// Bóveda barroca en blanco y negro, dibujada entera por código: un relieve (altura) con luz, sombra y un cielo de nubes.
precision highp float;
uniform vec2 tam, origen;   // tamaño total y esquina del trozo que se pinta
out vec4 sal;
#ifdef LUZ
uniform sampler2D relieve; uniform vec2 margen;
#endif
const float PI = 3.14159265, N = 16.;
float azar(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ruido(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6. - 15.) + 10.); return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + 1.), f.x), f.y); }
float fbm(vec2 p, int n) { float s = 0., a = .5; for (int i = 0; i < n; i++) { s += a * ruido(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3; a *= .5; } return s; }
float smax(float a, float b, float k) { float h = clamp(.5 + .5 * (a - b) / k, 0., 1.); return mix(b, a, h) + k * h * (1. - h); }
float toro(float x, float w) { float t = 1. - x * x / (w * w); return t > 0. ? sqrt(t) * w : 0.; }          // media caña
float caja(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
// voluta de acanto: espiral con lóbulos por fuera y nervios
float voluta(vec2 p, float R, float giro) {
  float r = length(p), f = atan(p.y, p.x) + giro, b = .19, l = -log(max(r, 1e-4) / R) / b, n = floor((l - f) / (2. * PI) + .5), t = f + 2. * PI * n, h = 0.;
  for (int k = 0; k < 2; k++) {
    float q = t + (k == 0 ? 0. : 2. * PI); if (q < -1.2 || q > 13.) continue;
    float e = R * exp(-b * q), d = r - e, lob = pow(abs(sin(q * 3.2)), .55), w = e * (.17 + (d > 0. ? .26 * lob : .05)) * smoothstep(-1.2, .3, q);
    float c = toro(d, w) * (1. + .22 * cos(d / e * 46.) * smoothstep(w, 0., abs(d))); h = max(h, c * .95);
  }
  float o = R * exp(-b * 13.); return max(h, toro(r, o * 2.6) * 1.1);
}
float flor(vec2 p, float R, float n) { // rosetón de dos coronas
  float r = length(p), a = atan(p.y, p.x), h = 0.;
  for (int k = 0; k < 2; k++) { float q = k == 0 ? 1. : .6, w = R * q * (.62 + .38 * pow(abs(cos(a * n * .5 + float(k) * PI * .5)), .6)); if (r < w) h = max(h, (.3 + .22 * float(k)) * R * pow(1. - pow(r / w, 3.), .5) * (.72 + .28 * pow(abs(cos(a * n * .5 + float(k) * PI * .5)), .4)) * (.55 + .5 * r / w)); }
  return max(h, toro(r, R * .2) * 2.6);
}
float hojas(float a, float v, float n) { // fila de hojas que apuntan hacia fuera; v 0..1
  float s = (fract(a * n) - .5) * 2., w = pow(max(0., 1. - v), .45) * (1. - .22 * abs(sin(v * 13.))); float d = abs(s) / max(w, 1e-3);
  return d < 1. ? sqrt(1. - d * d) * (.75 + .25 * cos(s * 16.)) * (.6 + .4 * sin(v * PI)) + .25 * smoothstep(.14, 0., abs(s)) : 0.;
}
float ovas(float a, float v, float n) { float s = (fract(a * n) - .5) * 2., d = length(vec2(s * 1.35, (v - .5) * 2.1)); return max(d < .9 ? sqrt(1. - d * d / .81) : 0., .55 * smoothstep(.12, .0, abs(abs(s) - .92)) * smoothstep(1., .2, v)) + .3 * smoothstep(.1, 0., abs(d - 1.02)); }
float perlas(float a, float v, float n) { float s = (fract(a * n) - .5) * 2.; float d = length(vec2(s, (v - .5) * 2.)); return d < .92 ? sqrt(1. - d * d / .8464) : 0.; }
float cuerda(float a, float v, float n) { float x = (v - .5) * 2.; return sqrt(max(0., 1. - x * x)) * (.7 + .3 * abs(sin((a * n + v * .9) * PI))); }
float tramo(float r, float a, float b) { return clamp((r - a) / (b - a), 0., 1.); }
bool en(float r, float a, float b) { return r >= a && r < b; }
const float O = .47;   // radio del cielo
float marco(float r, float a) { // del borde del cielo hacia fuera, r relativo a 1
  if (en(r, 1., 1.045)) return .05 + .03 * cuerda(a, tramo(r, 1., 1.045), 96.);
  if (en(r, 1.045, 1.16)) return .055 + .05 * ovas(a, tramo(r, 1.045, 1.16), 48.);
  if (en(r, 1.16, 1.19)) return .1;
  if (en(r, 1.19, 1.235)) return .085 + .028 * perlas(a, tramo(r, 1.19, 1.235), 144.);
  if (en(r, 1.235, 1.30)) return .13 + toro(r - 1.267, .034);
  if (en(r, 1.30, 1.50)) return .055 + .075 * hojas(a, tramo(r, 1.30, 1.50), 40.) + .03 * tramo(r, 1.5, 1.3);
  if (en(r, 1.50, 1.535)) return .09;
  return 0.;
}
float cornisa(float x, float a, float n) { // x 0..1
  if (x < .2) return .10 + .05 * cuerda(a, x / .2, n * 7.);
  if (x < .5) return .06 + (fract(a * n * 4.) < .62 ? .10 : 0.) * smoothstep(.2, .24, x) * smoothstep(.5, .46, x);
  if (x < .62) return .19;
  if (x < .8) return .13 + .06 * perlas(a, (x - .62) / .18, n * 9.);
  return .2 - .12 * (x - .8) / .2;
}
float casetones(vec2 p, float r, float a, float r0, float r1, float fila) {
  float s = fract(a * N + (fila == 1. ? .5 : 0.)) - .5, m = (r0 + r1) * .5, u = s * 2. * PI / N * r, v = r - m, an = PI / N * r, al = (r1 - r0) * .5;
  float nerv = an * .24, h; vec2 q = vec2(u, v), b = vec2(an - nerv, al - .035 * m);
  float d = caja(q, b, an * .16);
  if (d > 0.) { // nervio con guirnalda
    float e = an - abs(u); h = .13 * m + .4 * toro(e, nerv * .42) ;
    float lado = u > 0. ? 1. : -1., g = fract(v / (an * .42)) - .5; float anc = .30 * pow(clamp(.5 - g, 0., 1.), .5) * smoothstep(-.5, -.3, g), ee = e / nerv; if (abs(ee) < anc) h = max(h, .13 * m + .055 * m * sqrt(1. - ee * ee / anc / anc) * (.72 + .28 * cos(ee * 34.)));
    return h + .02 * m * smoothstep(.02 * m, 0., abs(d - .02 * m));
  }
  float k = -d / m; h = .115; h = k > .012 ? .085 : h; h = k > .036 ? .055 : h; h = k > .045 ? .02 : h;
  if (en(k, .014, .034)) h += .02 * abs(sin((atan(q.y / b.y, q.x / b.x)) * 22.));
  h *= m;
  if (k > .045) {
    vec2 c = b - .05 * m; float R = min(c.x, c.y), f0 = h;
    if (fila == 1.) { // cuatro volutas alrededor de una flor
      vec2 w = abs(q); h = max(h, f0 + 1.9 * voluta(w - vec2(R * .50, c.y * .50), R * .47, 2.4));
      h = max(h, f0 + 1.4 * flor(q, R * .30, 6.)); h = max(h, f0 + toro(w.x, R * .055) * step(R * .2, w.y) * step(w.y, c.y * .95)); h = max(h, f0 + 1.2 * flor(vec2(q.x, w.y - c.y * .90), R * .17, 5.));
    } else {
      h = max(h, f0 + 1.25 * flor(q, R * .80, fila == 0. ? 8. : 10.)); vec2 w = abs(q) - c * .86; h = max(h, f0 + .9 * flor(w, R * .17, 5.));
    }
  }
  return h;
}
float altura(vec2 p) {
  float r = length(p), a = atan(p.y, p.x) / (2. * PI) + .5 + .25; a = fract(a);
  if (r < O) return -.35;
  float h;
  if (r < O * 1.535) h = marco(r / O, a) * O * 1.5;
  else if (r < 1.03) h = casetones(p, r, a, O * 1.535, 1.03, 0.);
  else if (r < 1.17) h = cornisa((r - 1.03) / .14, a, N) * 1.0;
  else if (r < 1.62) h = casetones(p, r, a, 1.17, 1.62, 1.) ;
  else if (r < 1.76) h = cornisa((r - 1.62) / .14, a, N) * 1.1;
  else h = casetones(p, r, a, 1.76, 2.5, 2.);
  return h + (fbm(p * 60., 3) - .5) * .004;
}
#ifdef LUZ
float bola(vec2 p) { vec2 i = floor(p), f = fract(p); float d = 1.; for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { vec2 o = vec2(x, y), c = o + .5 + .42 * sin(6.2831 * vec2(azar(i + o), azar(i + o + 31.7))) - f; d = min(d, dot(c, c)); } return 1. - d; }
float nube(vec2 p) { float b = 0., a = .5, f = 1.9; vec2 q = p + .16 * (vec2(fbm(p * 3., 3), fbm(p * 3. + 9.1, 3)) - .5); for (int i = 0; i < 6; i++) { b += a * bola(q * f); a *= .5; f *= 2.13; q += 3.7; } return b * .62 + .62 * fbm(p * 1.25 + 4.4, 4); }
vec3 cielo(vec2 p) { // cúmulos iluminados desde arriba a la izquierda
  vec2 q = p * 1.75 + vec2(5.2, 3.4); float d = nube(q), n = smoothstep(.66, .80, d), s = 0.;
  for (int i = 1; i < 7; i++) s += max(0., nube(q + vec2(-.55, .8) * float(i) * .055) - .66);
  float luz = exp(-s * 2.1), r = length(p) / O, hondo = smoothstep(.66, 1.02, d);
  float c = mix(.035 + .10 * (1. - r * r), .05 + .72 * luz * (.45 + .55 * hondo), n) * (1.62 - .8 * r * r); return vec3(c);
}
float A(vec2 p) { return texture(relieve, (p * .5 * tam.y + .5 * tam - origen + margen) / vec2(textureSize(relieve, 0))).r; }
void main() {
  vec2 px = gl_FragCoord.xy + origen, p = (px - .5 * tam) / (.5 * tam.y); float r = length(p), col;
  if (r < O) { col = cielo(p).r * smoothstep(0., .035, O - r) ; col *= mix(.35, 1., smoothstep(0., .12, O - r)); }
  else {
    float e = 1.4 / tam.y * 1.2, h = A(p); vec3 n = normalize(vec3(A(p - vec2(e, 0)) - A(p + vec2(e, 0)), A(p - vec2(0, e)) - A(p + vec2(0, e)), 2. * e * 1.15));
    vec2 dentro = -p / r; vec3 l1 = normalize(vec3(dentro * .95, .62)), l2 = normalize(vec3(-.55, .75, .55));
    float som = 1.; for (int i = 1; i <= 22; i++) { float t = float(i) * .0055; som = min(som, 1. - smoothstep(0., .03, A(p + dentro * t) - h - t * .62)); }
    float oc = 0.; for (int i = 0; i < 26; i++) { float f = float(i) * 2.399963, t = .075 * sqrt((float(i) + .5) / 26.); oc += clamp((A(p + vec2(cos(f), sin(f)) * t) - h) / t, 0., 1.6); } oc = exp(-oc / 26. * 2.6);
    float cae = 1. / (1. + 1.9 * (r - O) * (r - O)); float bri = pow(max(0., dot(n, normalize(l1 + vec3(0, 0, 1)))), 34.);
    float mate = .82 + .36 * (fbm(p * 9., 4) - .5) + .22 * (fbm(p * 140., 2) - .5);
    col = oc * mate * (.028 + (.36 * max(0., dot(n, l1)) * som + .42 * bri * som) * cae + .085 * max(0., dot(n, l2)) * (.4 + .6 * cae));
  }
  col *= .92 - .42 * smoothstep(.8, 1.9, r);
  col = pow(max(col, 0.), 1. / 1.9); col = clamp(col * 1.12 - .075, 0., 1.);
  sal = vec4(vec3(col) * vec3(.985, .99, 1.015), 1.);
}
#else
void main() { sal = vec4(altura((gl_FragCoord.xy + origen - .5 * tam) / (.5 * tam.y)), 0., 0., 1.); }
#endif
