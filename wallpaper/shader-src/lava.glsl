void main() {
    vec2 fc = qt_TexCoord0;
    vec2 p = fc * RES;
    float S = min(RES.x, RES.y) * 1.1;
    int nb = 4 + int(floor(DENS * 9. + .5));
    float f = 0.;
    for (int i = 0; i < 13; i++) {
        if (i >= nb) break;
        float fi = float(i) * 1.618 + .3;
        float bx = .12 + .76 * h11(fi), br = .07 + .07 * h11(fi * 2.1), ph = TAU * h11(fi * 3.3);
        float sp = .07 + .1 * h11(fi * 4.7), wx = .02 + .05 * h11(fi * 5.9), wp = TAU * h11(fi * 7.1);
        vec2 b = vec2((bx + wx * sin(T * sp * 1.7 + wp)) * RES.x, (.5 - .56 * sin(T * sp + ph)) * RES.y);
        float R2 = 2.5 * br * S * br * S;
        vec2 d = p - b;
        float q = 1. - dot(d, d) / R2;
        if (q > 0.) f += q * q * 2.78;
    }
    float poolH = RES.y * .1, yb = RES.y - p.y;
    f += (yb < poolH * 2. ? .9 * pow(1. - yb / (poolH * 2.), 2.) * 2.2 : 0.)
       + (p.y < poolH ? .7 * pow(1. - p.y / poolH, 2.) * 2. : 0.);

    vec3 bg = darken(hueRot(ACC, -35.), .86), glow = darken(ACC, .35), edge = ACC, core = lighten(hueRot(ACC, 25.), .45);
    f = clamp(f, 0., 2.);
    vec3 c;
    if (f < .7) c = mix(bg, glow, pow(f / .7, 3.) * .45);
    else if (f < 1.) c = mix(mix(bg, glow, .45), edge, pow((f - .7) / .3, 2.));
    else c = mix(edge, core, clamp(f - 1., 0., 1.));
    c *= 1. - .45 * smoothstep(.18, 0., fc.x) - .45 * smoothstep(.85, 1., fc.x);
    c += .04 * smoothstep(.18, 0., abs(fc.x - .12));
    fragColor = vec4(c, 1.) * ubuf.qt_Opacity;
}
