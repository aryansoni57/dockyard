float height(vec2 X, float M, vec2 p) {
    float v = gnoise3(vec3(X, T * .05)) + .5 * gnoise3(vec3(X * 2. + 11., T * .08 + 4.));
    vec2 hp = RES * vec2(.5 + .32 * sin(T * .13 + 1.), .5 + .3 * sin(T * .17));
    float hr2 = pow(M * .1, 2.);
    vec2 dd = p - hp;
    return v + .55 * exp(-dot(dd, dd) / hr2);
}

void main() {
    vec2 fc = qt_TexCoord0;
    vec2 p = fc * RES;
    float M = max(RES.x, RES.y), u = unitPx();
    vec3 col = mix(vec3(.102, .133, .122), vec3(.043, .063, .055), smoothstep(0., .8, length(p - RES * vec2(.4, .35)) / M));
    float gs = M / 12.;
    vec2 gp = abs(fract(p / gs + .5) - .5) * gs;
    col += vec3(.035) * (clamp(1. - gp.x, 0., 1.) + clamp(1. - gp.y, 0., 1.));

    float L = 10. + floor(DENS * 18. + .5);
    float v = height(p / M * 3., M, p);
    float s = (v + .85) / 1.85 * L;
    float w = fwidth(s);
    float k = floor(s + .5);
    float major = mod(k, 5.) < .5 ? 1. : 0.;
    float dist = abs(s - k) / max(w, 1e-4);
    float half_ = (major > .5 ? 1.8 : .9) * u * 1.3 * .5;
    float line = clamp(half_ - dist + .5, 0., 1.) * (major > .5 ? .95 : .5);
    float inRange = step(0., k) * step(k, L - 1.);
    vec3 lc = mix(darken(hueRot(ACC, -150.), .2), ACC, clamp(k / (L - 1.), 0., 1.));
    col = mix(col, lc, line * inRange);
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
