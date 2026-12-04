// Aurora over a still mountain lake.
// The aurora is a folded ribbon (a curtain whose foot snakes across the sky in depth).
// It is sampled on a stack of horizontal height slices; because the same footprint is
// hit at every height, the slices line up into vertical rays. The lake mirrors the
// sky and mountains with a gentle ripple.

float n1(float x) {
    float i = floor(x), f = fract(x);
    f = f * f * (3. - 2. * f);
    return mix(h11(i), h11(i + 1.), f);
}

// Curtain footprint offset (depth) as a function of the along-ribbon coordinate.
float fold(float x, float t, float seed) {
    return .95 * sin(x * .42 + t * .045 + seed)
         + .45 * sin(x * 1.13 - t * .07 + seed * 2.3)
         + .32 * sin(x * 2.37 + t * .09 + seed * 4.1)
         + .14 * sin(x * 4.91 - t * .15 + seed * 1.3);
}

// Mountain ridge height (screen-space, y up) for layer k.
float ridge(float x, float k) {
    float h = 0., a = .5, f = 1.;
    for (int i = 0; i < 4; i++) {
        float n = n1(x * f * (2.2 + k * 1.3) + k * 17.3);
        h += a * (1. - abs(n * 2. - 1.));   // ridged: sharp peaks
        f *= 2.07; a *= .48;
    }
    return h;
}

const int STEPS = 30;

// Aurora emission along a ray (camera at origin, y up).
vec3 aurora(vec3 rd, float jit) {
    vec3 acc = vec3(0.);
    if (rd.y < .01) return acc;
    vec3 cLow = lighten(ACC, .25);
    vec3 cMid = ACC;
    vec3 cTop = hueRot(ACC, 125.) * .85;           // green -> violet / magenta crowns
    float t = T;
    float act = .5 + .6 * DENS;
    float sharp = exp(-abs(rd.x / rd.y) * 1.1);   // fine rays only where slices stay coherent
    for (int i = 0; i < STEPS; i++) {
        float fi = (float(i) + jit) / float(STEPS);
        float hgt = .92 + pow(fi, 2.2) * 3.4;             // slice height, denser near the foot
        float d = hgt / rd.y;
        vec2 p = rd.xz * d;                          // footprint position (x along, z depth)
        float fade = exp(-d * .035);
        if (fade < .02) break;
        // two ribbons: main and a fainter, farther one
        float z1 = p.y - (5.2 + fold(p.x * .35, t, 1.7));
        float z2 = p.y - (10.5 + fold(p.x * .3 + 4., t * .8, 5.1) * 2.2);
        // foot height varies along the ribbon
        float foot1 = 1.1 + .1 * sin(p.x * .6 + t * .03) + .05 * sin(p.x * 1.7 - t * .05);
        float h1 = hgt - foot1;
        float e1 = h1 < 0. ? exp(h1 * 16.) : exp(-h1 * (1.25 - .3 * DENS)) * (.45 + 1.1 * exp(-h1 * 7.));
        float w1 = .17 + .3 * fi;
        float I1 = exp(-z1 * z1 / (w1 * w1)) * e1;
        float h2 = hgt - 1.05;
        float e2 = h2 < 0. ? exp(h2 * 12.) : exp(-h2 * .9) * (.5 + exp(-h2 * 5.));
        float gap = smoothstep(-.4, .6, sin(p.x * .21 - t * .04 + 2.) + .4 * sin(p.x * .53 + 1.));
        float I2 = exp(-z2 * z2 / (.6 * .6)) * e2 * gap * (.15 + .6 * DENS);
        // vertical striations: fine structure along the ribbon, drifting
        float s = vnoise(vec2(p.x * 19. + z1 * 1.5 - t * .35, t * .25 + fi * .8));
        float lo = .5 + .3 * sin(p.x * 1.7 - t * .07 + 3.) + .2 * sin(p.x * 4.3 + t * .13);
        float rays = mix(1., .25 + 1.6 * s * s, sharp * exp(-d * .04)) * (.35 + 1.1 * lo * lo);
        float I = (I1 * rays + I2 * (.5 + s)) * fade;
        vec3 c = mix(cLow, cMid, smoothstep(.0, .12, fi));
        c = mix(c, cTop, smoothstep(.25, .85, fi));
        acc += c * I;
    }
    return acc * (19. / float(STEPS)) * act;
}

// Sky + aurora + mountains for a view coordinate (y up, horizon at 0).
vec3 scene(vec2 v, float jit, bool refl) {
    vec3 rd = normalize(vec3(v.x, max(v.y, 0.) + .002, 1.25));
    float el = max(v.y, 0.);
    // night sky gradient with airglow near the horizon
    vec3 col = mix(vec3(.012, .022, .055), vec3(.002, .005, .016), smoothstep(0., .7, el));
    col += vec3(.025, .04, .05) * exp(-el * 7.) + mix(ACC, vec3(1., .65, .4), .5) * .05 * exp(-el * 18.);

    {
        // milky way: soft band with dust lanes
        vec2 mw = vec2(v.x * .5 - v.y * .87, v.x * .87 + v.y * .5) + vec2(0., .35);
        float band = exp(-pow((mw.y - .08) * 3., 2.));
        float fb = vnoise(mw * 3.) * .55 + vnoise(mw * 7. + 3.) * .3 + vnoise(mw * 17.) * .15;
        float dust = smoothstep(.45, .75, vnoise(mw * vec2(5., 11.) + 7.)) * exp(-pow((mw.y - .07) * 9., 2.));
        col += vec3(.1, .105, .13) * band * fb * fb * 1.6 * (1. - .85 * dust) * smoothstep(0., .3, el);

        // stars, two magnitudes of cell grids
        vec2 sp = v * RES.y;
        for (int k = 0; k < 2; k++) {
            float cs = k == 0 ? 7. : 23.;
            vec2 g = sp / cs, id = floor(g), f = fract(g);
            float hh = h21(id + float(k) * 41.);
            vec2 pos = .2 + .6 * h22(id + 3.1);
            float dd = length((f - pos) * cs);
            float mag = k == 0 ? pow(hh, 24.) * (1. + 3. * band) : pow(hh, 9.);
            float tw = .65 + .35 * sin(T * (1.5 + 3. * hh) + hh * 90.);
            float sz = k == 0 ? .7 : 1.1;
            vec3 sc = mix(vec3(.75, .85, 1.), vec3(1., .88, .72), h21(id + 9.));
            col += sc * mag * tw * exp(-dd * dd / (sz * sz)) * (k == 0 ? 1.3 : 2.) * smoothstep(0., .1, el);
        }
    }

    // mountain ridge heights first, so hidden sky skips the aurora march
    float x = v.x;
    float hy[3];
    for (int k = 0; k < 3; k++) {
        float fk = float(k);
        float base = .03 - .018 * fk;
        float amp = (.13 + .02 * fk) * (k == 1 ? 1.1 : 1.) * (k == 2 ? smoothstep(.05, .95, abs(x * .6 + .1)) * 1.5 : 1.);
        hy[k] = base + amp * ridge(x * (1.1 - fk * .3) + fk * 3.7, fk);
    }
    {
        // spruce line along the near shore
        float tw = .0085, tx = x / tw, tid = floor(tx);
        float th = h11(tid * 1.7 + 3.);
        float tr = 1. - abs(fract(tx) - .5) * 2.;
        float shore = .003 + .03 * smoothstep(.3, .9, n1(x * 2.3 + 5.)) + .012 * n1(x * 9.);
        hy[2] = shore + step(.25, th) * (.008 + .03 * th) * pow(tr, 1.5) * smoothstep(.006, .03, shore);
    }
    bool hidden = v.y < hy[1] || v.y < hy[2];

    // aurora (only an ambient estimate where a near ridge hides the sky)
    vec3 au = hidden ? mix(ACC, vec3(.5), .3) * (.05 + .08 * DENS) : aurora(rd, jit);
    col += au;

    // mountains: three ridges with atmospheric depth
    for (int k = 0; k < 3; k++) {
        float fk = float(k);
        float base = .03 - .018 * fk;
        if (v.y < hy[k]) {
            float depth = 1. - fk / 2.;              // 1 far .. 0 near
            vec3 m = mix(vec3(.004, .006, .01), vec3(.035, .05, .08), depth * depth);
            // snow on upper slopes catches the aurora glow
            float rel = (v.y - base) / max(1e-3, hy[k] - base);
            float tex = vnoise(vec2(x * 30. + fk * 11., v.y * 30.));
            float snow = smoothstep(.2, 1., rel) * (.4 + .6 * tex) * step(fk, 1.5);
            m += (ACC * .03 + au * .14 + vec3(.008, .011, .018)) * snow * (.5 + .5 * depth);
            // haze between layers
            m = mix(m, col * .4 + vec3(.012, .02, .032), .35 * depth);
            col = m;
        }
    }
    return col;
}

void main() {
    vec2 fc = qt_TexCoord0;
    float asp = RES.x / RES.y;
    vec2 v = vec2((fc.x - .5) * asp, .5 - fc.y);
    float hz = -.2;                                  // shoreline (horizon)
    v.y -= hz;
    float jit = fract(52.9829189 * fract(dot(fc * RES, vec2(.06711056, .00583715))) + h21(fc * RES) * .35 + fract(T * 7.13) * .618);
    vec3 col;
    if (v.y >= 0.) {
        col = scene(v, jit, false);
    } else {
        // calm lake: mirror with soft ripples, darker and slightly blurred
        float dpt = -v.y;
        vec2 r = vec2(v.x, dpt);
        float wob = (vnoise(vec2(v.x * 8., dpt * 90. / (dpt + .05) - T * .6)) - .5);
        r.x += wob * .012 * dpt;
        r.y += wob * .006 + dpt * .02;
        col = scene(r, jit, true);
        float fres = .3 + .55 * exp(-dpt * 7.);
        col = col * fres + vec3(.004, .007, .012);
        // shoreline glint
        col += ACC * .05 * exp(-dpt * 220.);
    }
    // tonemap, vignette, dither
    col = 1. - exp(-col * 1.25);
    vec2 vq = fc - .5;
    col *= 1. - .35 * dot(vq, vq);
    col = pow(col, vec3(1. / 1.08));
    col += (h21(fc * RES + 17.) - .5) / 255.;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
