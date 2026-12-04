#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 accent;
    vec2 res;
    float time;
    float density;
} ubuf;

#define TAU 6.28318530718
#define ACC ubuf.accent.rgb
#define RES ubuf.res
#define T ubuf.time
#define DENS ubuf.density

float h11(float p) { p = fract(p * .1031); p *= p + 33.33; p *= p + p; return fract(p); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
vec3 h33(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }

float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6. - 15.) + 10.);
    return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float gnoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * f * (f * (f * 6. - 15.) + 10.);
    float v[8];
    for (int k = 0; k < 8; k++) {
        vec3 o = vec3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
        v[k] = dot(normalize(h33(i + o) * 2. - 1.), f - o);
    }
    return mix(mix(mix(v[0], v[1], u.x), mix(v[2], v[3], u.x), u.y),
               mix(mix(v[4], v[5], u.x), mix(v[6], v[7], u.x), u.y), u.z);
}

vec3 hueRot(vec3 c, float deg) {
    vec4 K = vec4(0., -1. / 3., 2. / 3., -1.);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y), e = 1e-10;
    vec3 hsv = vec3(abs(q.z + (q.w - q.y) / (6. * d + e)) + deg / 360., d / (q.x + e), q.x);
    vec3 r = clamp(abs(fract(hsv.xxx + vec3(1., 2. / 3., 1. / 3.)) * 6. - 3.) - 1., 0., 1.);
    return hsv.z * mix(vec3(1.), r, hsv.y);
}
vec3 lighten(vec3 c, float k) { return mix(c, vec3(1.), k); }
vec3 darken(vec3 c, float k) { return mix(c, vec3(0.), k); }
float unitPx() { return max(.35, min(RES.x, RES.y) / 720.); }
