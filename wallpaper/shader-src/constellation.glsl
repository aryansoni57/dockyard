vec2 decoy;

vec2 pointAt(vec2 id, vec2 off) {
    vec2 n = h22(id + off);
    vec2 pos = off + sin(n * T * .35 + n * TAU) * .4;
    vec2 w = id + pos;
    vec2 d = decoy - w;
    float k = smoothstep(2.6, 0., length(d)) * .32;
    return clamp(pos + d * k, off - .46, off + .46);
}
float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0., 1.));
}
float line(vec2 p, vec2 a, vec2 b, float px) {
    float d = segDist(p, a, b), l = length(a - b);
    return smoothstep(px, 0., d) * smoothstep(1.15, .55, l);
}

void main() {
    vec2 fc = qt_TexCoord0;
    float asp = RES.x / RES.y;
    float scale = 4. + 6. * DENS;
    vec2 g = vec2(fc.x * asp, fc.y) * scale;
    float px = scale / RES.y * max(.9, unitPx()) * 1.7;
    decoy = vec2(asp * (.5 + .3 * sin(T * .23)), .5 + .25 * sin(T * .31 + 1.)) * scale;

    vec2 id = floor(g), gv = fract(g);
    vec2 P[9];
    int k = 0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { P[k++] = pointAt(id, vec2(x, y)); }
    float m = 0., sp = 0.;
    for (int i = 0; i < 9; i++) {
        m += line(gv, P[4], P[i], px);
        vec2 j = (P[i] - gv) * (RES.y / scale) / (1.6 * unitPx());
        sp += 1. / (1. + dot(j, j) * .6) * (.6 + .4 * sin(T * 3. + float(i) * 2. + P[i].x * 9.));
    }
    m += line(gv, P[1], P[3], px) + line(gv, P[1], P[5], px) + line(gv, P[7], P[3], px) + line(gv, P[7], P[5], px);

    float dd = length(g - decoy);
    float lit = 1. + 1.6 * smoothstep(2.4, 0., dd);
    vec3 bg = mix(darken(hueRot(ACC, 20.), .78), vec3(.016, .024, .05), smoothstep(0., .75, length(fc - vec2(.5, .4))));
    vec3 col = bg + ACC * min(m, 1.) * .5 * lit + lighten(ACC, .6) * sp * .55;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
