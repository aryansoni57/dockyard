// Rain on glass.
// Behind the pane: an out-of-focus night city (bokeh discs, slow traffic, haze).
// On the pane: misted glass, static beads and drops that cling, then slide down
// leaving a clear trail that slowly fogs over again. Each drop is a small lens:
// it shows a minified, upside-down, sharper view of the scene behind it.
// Coordinates: p.x in [0, aspect], p.y in [0, 1] with y pointing down.

float S(float a, float b, float t) { return smoothstep(a, b, t); }

vec3 gPal[6];
float gPx;

struct Drop { vec2 c; vec2 v; float r; float m; };

void consider(inout Drop b, vec2 c, vec2 v, float r, float m) {
    if (m > b.m) { b.c = c; b.v = v; b.r = r; b.m = m; }
}

// Soft, antialiased lens edge. len is distance from centre in units of r.
float lensMask(float len, float rScreen) {
    float aa = clamp(1.8 * gPx / rScreen, .05, .7);
    return S(1., 1. - aa, len);
}

// ---------------------------------------------------------------- background

vec3 sky(vec2 p) {
    vec3 c = mix(vec3(.016, .022, .042), vec3(.05, .045, .06), S(0., .9, p.y));
    c += ACC * .07 * exp(-pow((p.y - .8) * 3.5, 2.));           // city glow
    c += ACC * .035 * vnoise(p * 1.6 + vec2(T * .006, 0.)) * S(.2, 1., p.y);
    return c;
}

// One light per cell, 3x3 neighbourhood. cs = cell size, rmax in cell units (<= 1).
vec3 bokeh(vec2 p, float cs, float seed, float blur, float rmax, float yLo, float yHi) {
    vec2 g = p / cs, id = floor(g);
    vec3 acc = vec3(0.);
    float w = mix(.07, .55, blur);
    for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
        vec2 cid = id + vec2(i, j);
        vec3 n = h33(vec3(cid, seed));
        float cy = (cid.y + .5) * cs;
        if (n.z > .03 + .62 * S(yLo, yHi, cy)) continue;
        vec2 c = cid + .5 + (n.xy - .5) * .9;
        float r = rmax * (.4 + .6 * fract(n.z * 17.3));
        float d = length(g - c) / r;
        if (d > 1.) continue;
        float disk = S(1., 1. - w, d);
        float rim = mix(1., .72 + .45 * S(.35, 1., d), 1. - blur);   // brighter rim when in focus
        float fl = .78 + .22 * sin(T * (.15 + n.x * .4) + n.y * 40.);
        float br = .25 + .95 * pow(fract(n.y * 23.1), 2.);
        acc += gPal[int(fract(n.x * 13.7) * 6.)] * disk * rim * fl * br;
    }
    return acc;
}

// Far, tiny lights: one cell only (radius limited so the disc stays in its cell).
vec3 farLights(vec2 p, float blur) {
    float cs = .028;
    vec2 g = p / cs, id = floor(g);
    vec3 n = h33(vec3(id, 5.));
    if (n.z > .5 * S(.5, .85, (id.y + .5) * cs)) return vec3(0.);
    float r = .18 + .2 * fract(n.z * 9.1);
    vec2 c = id + .5 + (n.xy - .5) * (1. - 2. * r);
    float d = length(g - c) / r;
    float fl = .6 + .4 * sin(T * (.1 + n.x * .3) + n.y * 30.);
    return gPal[int(fract(n.y * 7.3) * 6.)] * S(1., 1. - mix(.1, .6, blur), d) * fl * .45;
}

// Slow traffic: rows of head/tail lights drifting sideways.
vec3 traffic(vec2 p, float blur) {
    float cs = .055;
    vec2 g = p / cs;
    vec3 acc = vec3(0.);
    float w = mix(.07, .55, blur);
    float row0 = floor(g.y);
    for (int j = -1; j <= 1; j++) {
        float row = row0 + float(j);
        float ry = (row + .5) * cs;
        if (ry < .74 || ry > .95) continue;
        float hr = h11(row * 3.7 + 1.3);
        float dir = hr < .5 ? -1. : 1.;
        float sp = dir * (.012 + .02 * fract(hr * 11.)) / cs;
        float gx = g.x - T * sp;
        float cx0 = floor(gx);
        vec3 lc = dir > 0. ? vec3(1., .86, .66) : vec3(1., .2, .1);
        for (int i = -1; i <= 1; i++) {
            float cx = cx0 + float(i);
            vec3 n = h33(vec3(cx, row, 9.));
            if (n.z > .45) continue;
            vec2 c = vec2(cx + .5 + (n.x - .5) * .5, row + .5 + (n.y - .5) * .4);
            float r = .45 + .4 * n.y;
            float d = length(vec2(gx, g.y) - c) / r;
            if (d > 1.) continue;
            acc += lc * S(1., 1. - w, d) * mix(1., .75 + .4 * S(.35, 1., d), 1. - blur) * (.4 + .4 * n.x);
        }
    }
    return acc;
}

vec3 scene(vec2 p, float blur) {
    vec3 c = sky(p);
    c += farLights(p, blur);
    c += bokeh(p, .085, 1., blur, .75, .4, .85) * .55;
    c += traffic(p, blur) * .55;
    c += bokeh(p, .2, 2., min(1., blur + .25), .95, .25, .95) * .22;   // near, very soft
    return c;
}

// ------------------------------------------------------------------- glass

float pathX(float y, vec3 n) {
    return sin(y * (7. + n.x * 7.) + n.y * 6.28) * .55 + sin(y * (19. + n.z * 9.) + n.x * 12.) * .3;
}

// One sliding drop per column per cycle. Returns (fog clear, bead wipe) for its trail.
vec2 slideLayer(vec2 p, float cols, float seed, float pres, inout Drop best) {
    float cw = 1. / cols;
    float ci = floor(p.x / cw);
    float period = 14. + 12. * h11(ci * 7.31 + seed);
    float ph = T / period + h11(ci * 3.17 + seed * 1.7);
    float k = floor(ph), tau = fract(ph);
    vec3 n = h33(vec3(ci, k, seed));
    vec3 n2 = h33(vec3(k + 3.1, ci, seed + 7.));
    if (n.x > pres) return vec2(0.);

    float r = cw * (.2 + .18 * n.y);
    float y0 = -.04 + n.z * .78;
    float cling = .08 + .3 * n2.x;                                     // fraction of the cycle spent still
    float tc = tau * period;
    float tCling = cling * period;
    float tSlide = max(0., tc - tCling);
    float avail = (.82 - cling) * period;
    float spd = max((.1 + .2 * n2.y) * (r / (cw * .3)), (1.2 - y0) / avail);
    float wv = 1.2 + 1.8 * n2.z;
    float s = spd * (tSlide - .6 * sin(tSlide * wv) / wv);           // stop-and-go
    float yd = y0 + s;

    float grow = S(0., tCling + .5, tc);                               // fed by condensation while clinging
    float r2 = r * (.35 + .65 * grow);
    float amp = cw * .12;
    float xc = (ci + .5 + (n2.x - .5) * .3) * cw;
    float endFade = S(1., .86, tau);

    // the drop itself
    vec2 d = p - vec2(xc + amp * pathX(yd, n), yd);
    vec2 v = d / r2;
    float moving = S(0., .6, tSlide);
    v.y = v.y < 0. ? v.y / (1. + .7 * moving) : v.y * (1. + .08 * moving);   // tail stretches up
    v.x *= 1. + .12 * moving * S(-1., 0., v.y);
    consider(best, p - d, v, r2, lensMask(length(v), r2) * S(0., .015, tau));

    // trail between landing point and drop
    if (p.y < y0 || p.y > yd) return vec2(0.);
    float tx = abs(p.x - xc - amp * pathX(p.y, n));
    float age = max(0., tSlide - (p.y - y0) / spd);
    float tw = r * mix(.75, .4, S(0., 20., age));
    float inT = S(tw, tw * .2, tx) * endFade;
    float clearF = inT * exp(-age / 9.);
    float wipe = inT * exp(-age / 22.);

    // leftover beads along the trail
    float seg = r * 1.3;
    float sid = floor((p.y - y0) / seg);
    vec3 hb = h33(vec3(sid, ci + k * 13., seed + 2.));
    float by = y0 + (sid + .5) * seg;
    if (hb.x < .6 && by < yd - r2 * 1.3) {
        float rb = r * (.1 + .22 * hb.y) * (.4 + .6 * exp(-age / 30.));
        vec2 cb = vec2(xc + amp * pathX(by, n) + (hb.z - .5) * r * .5, by + (hb.y - .5) * seg * .3);
        vec2 vb = (p - cb) / rb;
        consider(best, cb, vb, rb, lensMask(length(vb), rb) * endFade);
    }
    return vec2(clearF, wipe);
}

// Static condensation beads. One per cell, slow life cycle, wiped away by trails.
void beads(vec2 p, float cells, float seed, float pres, float wipe, inout Drop best) {
    vec2 g = p * cells, id = floor(g), f = g - id;
    vec3 n = h33(vec3(id, seed));
    if (n.z > pres) return;
    float life = fract(T / (50. + 40. * n.x) + n.y);
    float a = S(0., .25, life) * S(1., .8, life);
    float r = (.1 + .3 * n.x * n.x) * (.5 + .5 * a);
    vec2 c = r + vec2(n.y, fract(n.x * 31.7)) * (1. - 2. * r);
    vec2 v = (f - c) / r;
    v.y *= v.y > 0. ? .88 : 1.05;                                      // sag under gravity
    float rs = r / cells;
    consider(best, (id + c) / cells, v, rs, lensMask(length(v), rs) * a * (1. - wipe));
}

void main() {
    gPal[0] = ACC;
    gPal[1] = vec3(1., .78, .5);          // sodium
    gPal[2] = vec3(.78, .86, 1.);         // cool white
    gPal[3] = vec3(1., .3, .2);           // tail light
    gPal[4] = hueRot(ACC, -28.);
    gPal[5] = mix(hueRot(ACC, 165.), vec3(1.), .25);

    float asp = RES.x / RES.y;
    vec2 fc = qt_TexCoord0;
    vec2 p = vec2(fc.x * asp, fc.y);
    gPx = 1. / RES.y;
    float dn = clamp(DENS, 0., 1.);

    Drop best;
    best.c = p; best.v = vec2(0.); best.r = 1.; best.m = 0.;

    vec2 trA = slideLayer(p, 13., 1., mix(.12, .85, dn), best);
    vec2 trB = slideLayer(p, 27., 2., mix(.0, .65, dn), best);
    float clearF = max(trA.x, trB.x);
    float wipe = max(trA.y, trB.y);
    beads(p, 75., 3., mix(.12, .7, dn), wipe, best);
    beads(p, 36., 4., mix(.04, .4, dn), wipe, best);

    // misted glass
    float fogN = vnoise(p * 2.2 + vec2(0., T * .003)) * .6 + vnoise(p * 8.5 + 3.) * .4;
    float fog = (.4 + .6 * fogN) * (.7 + .3 * S(.2, 1., p.y)) * (1. - clearF);

    // one scene lookup: refracted (flipped, minified, sharper) inside a lens, plain blur outside
    vec2 lv = best.v;
    float l2 = dot(lv, lv);
    vec2 refr = best.c - lv * (best.r * (4. + 3. * l2) + .05);
    vec2 sp = mix(p, refr, best.m);
    float blur = mix(mix(.6, 1., fog), mix(.4, .1, S(.003, .012, best.r)), best.m);
    vec3 col = scene(sp, blur);

    vec3 fogTint = sky(p) * 1.5 + vec3(.028, .032, .042);
    vec3 glass = mix(col, col * .75 + fogTint, fog * .45);

    float len = sqrt(l2);
    vec3 dc = col * 1.18;
    dc *= mix(1., .3, S(.45, 1., len));                                  // dark refractive rim
    float spec = S(.34, 0., length((lv - vec2(-.3, -.42)) * vec2(1., 1.3)));
    dc += vec3(1., .97, .92) * spec * spec * .8;
    dc += mix(ACC, vec3(1.), .45) * S(.2, .95, lv.y) * S(1., .7, len) * .1;   // focused light at the bottom
    dc += vec3(.6, .7, .85) * .07 * S(.7, 1., len) * S(.2, -.8, lv.y);         // sky reflected on top edge
    col = mix(glass, dc, best.m);

    col = 1. - exp(-col * 1.35);
    col *= 1. - .3 * dot(fc - .5, fc - .5) * 2.;
    col += (h21(fc * RES + fract(T) * 61.) - .5) / 255.;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
