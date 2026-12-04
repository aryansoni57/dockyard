float ridgeY(float x, float seed, float amp) {
    float e = abs(x - .5) * 2.;
    float n = vnoise(vec2(x * 7. + seed, seed * 3.1));
    return clamp(n * .16 * (.4 + e) * amp + mix(-.025, .01, smoothstep(.2, .4, e)), 0., .3);
}

void main() {
    vec2 fc = qt_TexCoord0;
    vec2 p = fc * RES;
    float u = unitPx(), hy = RES.y * .6;
    float cx = RES.x * .5;
    vec3 A = ACC, A2 = hueRot(ACC, 45.);
    vec3 col;

    if (p.y < hy) {
        float y = p.y / hy;
        col = mix(vec3(.031, .004, .078), vec3(.145, .031, .263), smoothstep(0., .55, y));
        col = mix(col, mix(A, vec3(.145, .031, .263), .35), smoothstep(.55, 1., y));
        vec2 sc = p / (30. * u), sid = floor(sc);
        if (h21(sid) > .86) {
            vec2 pos = .2 + .6 * h22(sid + 5.);
            float r = (.5 + h21(sid + 2.)) * u * 1.5;
            col += vec3(clamp(r - length((fract(sc) - pos) * 30. * u) + .5, 0., 1.) * (.3 + .3 * sin(T * 2. + h21(sid) * 40.)));
        }
        float R = RES.y * .24, sy = hy - R * .35;
        vec2 d = p - vec2(cx, sy);
        float dl = length(d);
        col += A * .45 * smoothstep(R * 2.2, R * .6, dl);
        // striped sun
        if (dl < R) {
            float v = (p.y - (sy - R)) / (2. * R);
            vec3 sun = v < .45 ? mix(vec3(1., .9, .42), vec3(1., .6, .3), v / .45) : mix(vec3(1., .6, .3), A, (v - .45) / .55);
            float ph = fract(T * .08);
            float cut = 0.;
            for (int i = 0; i < 7; i++) {
                float k = (float(i) + ph) / 7.;
                float y0 = sy + R * (.05 + k * .95), gh = R * .02 + R * .085 * k;
                cut = max(cut, step(y0, p.y) * step(p.y, y0 + gh));
            }
            float vis = (p.y > sy + R * .05) ? 1. - cut : 1.;
            col = mix(col, sun, vis * clamp(R - dl + .5, 0., 1.));
        }
        // mountains
        for (int l = 0; l < 2; l++) {
            float fl = float(l);
            float my = hy - ridgeY(fc.x, 3. + fl * 11., 1. - fl * .35) * RES.y * 1.4 * (1. - fl * .2);
            float dpx = p.y - my;
            vec3 fill = l == 1 ? vec3(.07, .016, .122) : vec3(.11, .024, .196);
            col = mix(col, fill, clamp(dpx + .5, 0., 1.));
            col += (l == 1 ? A * .9 : A2 * .45) * clamp(1.4 * u - abs(dpx) + .5, 0., 1.);
        }
    } else {
        float y = (p.y - hy) / (RES.y - hy);
        col = mix(vec3(.078, .012, .165), vec3(.027, 0., .063), y);
        float dz = (p.y - hy) / (RES.y - hy);
        float z = .9 / max(dz, .0005);
        float off = fract(T * .9 / 1.);
        float nh = 10. + floor(DENS * 14.);
        float zz = z + off;
        float lw = fwidth(zz);
        float hl = 1. - smoothstep(0., max(lw * 1.3, .001) * 1.5, abs(fract(zz + .5) - .5));
        hl *= step(zz, nh + 1.);
        float nv = 10. + floor(DENS * 16.);
        float xb = (p.x - cx) / max(dz, .0005);
        float step_ = RES.x * 1.6 / nv;
        float vz = xb / step_;
        float vw = fwidth(vz);
        float vl = 1. - smoothstep(0., max(vw * 1.5, .001), abs(fract(vz + .5) - .5));
        float fade = smoothstep(0., .35, dz);
        float lines = clamp(hl + vl, 0., 1.) * fade;
        col += A * .25 * lines + lighten(A, .25) * .95 * lines;
    }
    float hg = clamp(1. - abs(p.y - hy) / (6. * u), 0., 1.);
    col += mix(A, lighten(A, .5), .6) * hg * hg * .9;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
