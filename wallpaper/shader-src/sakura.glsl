// Sakura: a sharp blossoming branch in front of a soft, out-of-focus spring canopy,
// lit from behind by a low sun. Petals drift past at three depths; the nearest are
// large and defocused.

// Branch skeleton in "stage" space: x from the left edge, y down, units of screen height.
const vec4 SEG[14] = vec4[14](
    vec4(-.08, -.03, .22, -.12), vec4(.22, -.12, .47, -.18), vec4(.47, -.18, .69, -.24),
    vec4(.69, -.24, .89, -.22), vec4(.89, -.22, 1.05, -.28),
    vec4(.22, -.12, .33, -.29), vec4(.33, -.29, .40, -.47), vec4(.33, -.29, .24, -.41),
    vec4(.47, -.18, .57, -.07), vec4(.57, -.07, .69, .0), vec4(.57, -.07, .53, .05),
    vec4(.69, -.24, .79, -.35), vec4(.79, -.35, .83, -.48), vec4(.89, -.22, .97, -.13));
const vec2 SR[14] = vec2[14](
    vec2(.030, .024), vec2(.024, .017), vec2(.017, .012), vec2(.012, .008), vec2(.008, .0035),
    vec2(.013, .009), vec2(.009, .004), vec2(.0065, .003),
    vec2(.010, .007), vec2(.007, .003), vec2(.0045, .002),
    vec2(.008, .005), vec2(.005, .0025), vec2(.005, .0025));
// gentle curvature per segment (perpendicular bow, stage units)
const float BOW[14] = float[14](.012, -.01, .008, -.006, .006, -.012, .01, .008, .01, -.008, .006, -.008, .006, .005);

vec2 rot2(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }

// One five-petal blossom. d in stage units relative to its centre. Returns rgb + coverage.
vec4 blossom(vec2 d, float R, float seed, vec3 sunC, float px, float bl) {
    vec3 hh = h33(vec3(seed, seed * 1.37, 4.1));
    // foreshortening: each flower faces a slightly different way
    float ta = hh.z * TAU;
    vec2 dir = vec2(cos(ta), sin(ta));
    float tilt = .62 + .38 * hh.y;
    float al = dot(d, dir);
    d += dir * al * (1. / tilt - 1.);
    d /= R;
    float r = length(d);
    if (r > 1.08 + bl) return vec4(0.);
    float a = atan(d.y, d.x) + hh.x * TAU;
    float sec = TAU / 5.;
    float k = floor(a / sec + .5);
    float ph = a - k * sec;
    float px_ = r * cos(ph), py = r * sin(ph);
    float pv = h11(seed * 9.1 + k);                  // per-petal variation
    // obovate petal, widest near the tip, with the sakura notch
    float L = .93 + .07 * pv;
    float e = length(vec2((px_ - .5 * L) / (.5 * L), py / (.36 + .05 * pv)));
    float sd = (e - 1.) * .36;
    sd = max(sd, .1 - length(vec2(px_ - L - .02, py * 1.25)));
    float cov = clamp(.5 - sd * R * px, 0., 1.);

    float sharp = clamp(1. - bl * 4., 0., 1.);       // detail fades out when defocused
    vec3 edge = mix(ACC, vec3(1., .99, .985), .8);
    vec3 base = mix(ACC, vec3(1., .93, .95), .25);
    vec3 col = mix(base, edge, smoothstep(.12, .75, r));
    // fine veins fanning out from the base, soft ruffle
    col *= 1. - .035 * sharp * (.5 + .5 * cos(ph * 60. + r * 4.)) * smoothstep(.2, .8, r);
    col *= 1. - .03 * sharp * sin(r * 18. + pv * 6.);
    // slight shading where neighbouring petals overlap
    col *= 1. - .07 * smoothstep(.4, .62, abs(ph)) * smoothstep(.25, .6, r);
    // translucency: backlit petals glow warm, strongest toward the thin edges
    col += sunC * (.06 + .1 * smoothstep(.45, 1., r)) * (.7 + .3 * hh.y);
    col *= .95 + .07 * hh.y;

    // small reddish eye at the base of the petals
    float eye = smoothstep(.13 + bl, .04, r);
    vec3 eyeC = mix(hueRot(ACC, -12.) * vec3(.85, .42, .5), vec3(.55, .6, .25), .25);
    col = mix(col, eyeC, eye * .85);
    // stamens: pale filaments ending in yellow anthers
    float NF = 20.;
    float fa = a * NF / TAU;
    float fid = floor(fa);
    float fl = .3 + .14 * h11(fid + seed * 3.);
    float dp = r * (fract(fa) - .5) * TAU / NF;
    float fil = smoothstep(.016, .004, abs(dp)) * sharp * step(r, fl) * smoothstep(.08, .14, r);
    col = mix(col, mix(vec3(1., .95, .96), base, .35), fil * .85);
    float an = smoothstep(.04, .02, length(vec2(r - fl, dp))) * sharp;
    col = mix(col, mix(vec3(.95, .78, .35), vec3(.7, .45, .2), h11(fid * 1.3 + seed)), an);
    // a blurred flower shows only a soft warm heart
    col = mix(col, mix(base, vec3(.95, .8, .55), .35), (1. - sharp) * smoothstep(.45, .1, r) * .6);
    cov = max(cov, max(eye, max(fil, an)) * step(r, .6));
    return vec4(col, cov);
}

// Single falling petal; d in petal units (length 1 = petal radius). Returns signed distance.
float petalSD(vec2 q) {
    float x = q.x, y = abs(q.y);
    float w = .52 * sqrt(max(0., 1. - x * x)) * (.45 + .55 * clamp((x + 1.) * .6, 0., 1.));
    float sd = max(y - w, abs(x) - 1.);
    sd = max(sd, .2 - length(vec2(x - 1.04, q.y * 1.3)));
    return sd;
}

void main() {
    vec2 fc = qt_TexCoord0;
    float asp = RES.x / RES.y;
    float px = RES.y;                                // pixels per stage unit
    vec2 q = vec2(fc.x * asp, fc.y - .5);            // stage coords, y down
    float t = T;

    // ---- sky: pale blue overhead, warm peach toward the low sun ----
    vec2 sunP = vec2(asp * .8, .14);
    float sd0 = length(q - sunP);
    vec3 sunC = mix(vec3(1., .86, .66), ACC, .15);
    vec3 col = mix(vec3(.62, .74, .88), vec3(.84, .86, .9), smoothstep(-.5, .1, q.y));
    col = mix(col, mix(vec3(1., .86, .78), ACC, .18), smoothstep(-.1, .45, q.y) * .8);
    col = mix(col, vec3(1., .9, .8), .45 * exp(-sd0 * 2.2));
    col += sunC * (.16 * exp(-sd0 * 9.) + .1 * exp(-sd0 * 3.5));

    // ---- distant canopy: blurred blossoming trees ----
    float cv = vnoise(vec2(q.x * 2.2, 3.) + t * .01) * .6 + vnoise(q * 5.5 + 7.) * .4;
    float canopy = smoothstep(-.12, .25, q.y + (cv - .5) * .55);
    vec3 canC = mix(mix(ACC, vec3(1.), .55), mix(ACC, vec3(.55, .45, .55), .55), smoothstep(.15, .5, q.y));
    canC = mix(canC, mix(ACC, vec3(1.), .8), .35 * exp(-sd0 * 3.));
    float sh = vnoise(q * vec2(3.2, 5.) + 11.37);
    // shadowed hollows and the hint of trunks deep in the blurred grove
    canC = mix(canC, mix(ACC, vec3(.42, .36, .44), .62), smoothstep(.45, .8, sh) * smoothstep(-.05, .3, q.y) * .55);
    canC *= .93 + .1 * vnoise(q * 9.);
    col = mix(col, canC, canopy * .88);

    // bokeh highlights in the canopy (two sizes)
    for (int l = 0; l < 2; l++) {
        float cs = l == 0 ? .11 : .055;
        vec2 g = (q + vec2(t * .004 * float(l + 1), 0.)) / cs + float(l) * 17.3;
        vec2 id = floor(g);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 cid = id + vec2(i, j);
            vec3 hb = h33(vec3(cid, float(l) * 5.));
            vec2 c = (cid + .5 + (hb.xy - .5) * .8) * cs - float(l) * 17.3 * cs;
            c.x -= t * .004 * float(l + 1);
            float rb = cs * (.35 + .4 * hb.z);
            float dd = length(q - c);
            float yfac = smoothstep(-.35, .2, c.y);
            if (hb.x > .2 + .12 * float(l) || dd > rb) continue;
            float blur = rb * .18;
            float disc = smoothstep(rb, rb - blur, dd);
            disc *= .75 + .25 * smoothstep(rb * .55, rb, dd);         // soft lens rim
            vec3 bc = mix(mix(ACC, vec3(1.), .6), sunC, exp(-length(c - sunP) * 3.));
            col = mix(col, bc * 1.1, disc * (.06 + .28 * hb.y * hb.y) * yfac * (.5 + .9 * exp(-length(c - sunP) * 2.5)));
        }
    }

    // ---- far falling petals (behind the branch) and near ones (in front) ----
    float gust = .22 * sin(t * .13) + .1 * sin(t * .31 + 1.3) + .05 * sin(t * .71 + 2.);
    vec4 midP = vec4(0.), nearP = vec4(0.);
    for (int l = 0; l < 3; l++) {
        float z = l == 0 ? .55 : (l == 1 ? 1. : 3.);
        float size = .0125 * z;
        float cell = size * mix(13., 7., DENS) * (l == 2 ? 2. : 1.);
        vec2 g = q;
        g.x -= (t * .028 + gust) * z;
        g.y -= t * .018 * z;
        g = g / cell + float(l) * 31.7;
        vec2 id = floor(g);
        vec4 la = vec4(0.);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 cid = id + vec2(i, j);
            vec3 hp = h33(vec3(cid, float(l) + 11.));
            if (hp.x > mix(.12, .5, DENS) * (l == 2 ? .5 : 1.)) continue;
            float ph = hp.y * TAU;
            vec2 c = cid + .5 + (hp.yz - .5) * .5;
            c.x += .28 * sin(t * (.6 + .5 * hp.z) + ph);        // side-to-side flutter
            c.y += .12 * sin(t * (1.1 + .4 * hp.x) + ph * 2.);
            vec2 d = (g - c) * cell / size;
            if (dot(d, d) > 2.6) continue;
            // 3D tumble: spin in plane plus two tilt axes
            float ca = cos(t * (1.2 + 1.3 * hp.z) + ph);
            float cb = cos(t * (.7 + .9 * hp.y) + ph * 1.7);
            d = rot2(d, t * (.5 + hp.x) + ph * 3.);
            vec2 lq = vec2(d.x / max(.18, abs(ca)), d.y / max(.25, abs(cb)));
            float sdv = petalSD(lq) * min(abs(ca), abs(cb) + .2);
            float face = ca * cb;
            float blurPx = l == 2 ? size * px * .5 : (l == 0 ? .9 : .6);
            float cov = smoothstep(blurPx, -blurPx, sdv * size * px);
            vec3 pc = mix(mix(ACC, vec3(1.), .3), mix(ACC, vec3(1.), .78), .35 + .65 * abs(face));
            pc = face < 0. ? pc * vec3(.95, .9, .93) : pc;
            pc = mix(pc, hueRot(ACC, -8.) * vec3(1., .8, .86), smoothstep(-.2, -.95, lq.x) * .5);
            pc += sunC * .25 * (1. - abs(face));                  // edge-on petals catch the light
            float alpha = cov * (l == 2 ? .8 : (l == 0 ? .75 : .95));
            la.rgb = la.rgb * (1. - alpha) + pc * alpha;   // premultiplied
            la.a = la.a + alpha * (1. - la.a);
        }
        if (l == 0) col = col * (1. - la.a) + la.rgb;
        else if (l == 1) midP = la;
        else nearP = la;
    }

    // ---- branch (swaying gently from its root) ----
    vec2 root = vec2(-.08, -.03);
    vec2 b = q - root;
    float sway = .010 * sin(t * .45) + .004 * sin(t * 1.17 + 1.);
    b = rot2(b, -sway * length(b));
    b += root;
    vec2 bw = b + (vec2(vnoise(b * 14.), vnoise(b * 14. + 5.)) - .5) * .008;
    float best = 1e5, bv = 0., bs = 0., br = .01, bi = 0.;
    vec2 bn = vec2(0., 1.);
    for (int i = 0; i < 14; i++) {
        vec2 A = SEG[i].xy, B = SEG[i].zw;
        vec2 ba = B - A, pa = bw - A;
        float L = length(ba);
        vec2 tdir = ba / L, nrm = vec2(-tdir.y, tdir.x);
        float tt = clamp(dot(pa, tdir) / L, 0., 1.);
        float perp = dot(pa, nrm) - BOW[i] * 4. * tt * (1. - tt);
        float along = dot(pa, tdir) - tt * L;
        float rr = mix(SR[i].x, SR[i].y, tt);
        float dist = length(vec2(along, perp)) - rr;
        if (dist < best) { best = dist; bv = perp / rr; bs = tt * L + float(i) * 1.3; br = rr; bn = nrm; bi = float(i); }
    }
    best += (vnoise(b * 420.) - .5) * .0012;                       // rough bark outline
    float bcov = clamp(.5 - best * px, 0., 1.);
    if (bcov > 0.) {
        float v = clamp(bv, -1., 1.);
        // cherry bark: dark red-brown, horizontal lenticels, rough grain, lichen on the top side
        float grain = vnoise(vec2(bs * 90., v * 2.5 + bi));
        float lent = smoothstep(.7, .85, vnoise(vec2(bs * 300., v * 2.6 + bi * 3.))) * smoothstep(.95, .4, abs(v));
        vec3 bark = mix(vec3(.11, .065, .06), vec3(.27, .18, .16), grain * grain);
        bark = mix(bark, vec3(.46, .4, .37), lent * .7);           // pale horizontal lenticels
        float up = -bn.y * v;                             // >0 on the sky-facing side
        float lich = smoothstep(.5, .8, vnoise(vec2(bs * 25., v * 2. + 9.))) * smoothstep(.0, .6, up);
        bark = mix(bark, vec3(.42, .46, .36), lich * .5);
        // cylinder shading + warm rim from the backlight
        float shade = .55 + .45 * sqrt(max(0., 1. - v * v));
        vec2 toSun = normalize(sunP - q);
        float rim = smoothstep(.45, 1., abs(v)) * max(0., dot(bn * sign(v), toSun));
        bark = bark * shade + sunC * rim * .45;
        col = mix(col, bark, bcov);
    }
    // soft contact shadow of the branch on nothing: a faint halo darkens petals near it
    col *= 1. - .08 * smoothstep(.02, .0, best) * (1. - bcov);

    // ---- blossom clusters along the branch ----
    for (int i = 0; i < 14; i++) {
        vec2 A = SEG[i].xy, B = SEG[i].zw;
        vec2 ba = B - A, nrm = normalize(vec2(-ba.y, ba.x));
        for (int c = 0; c < 3; c++) {
            vec3 hc = h33(vec3(float(i), float(c), 2.));
            if (hc.x > .45 + .5 * DENS) continue;
            float tc = c == 2 ? 1. : .15 + .8 * hc.y;
            float rr = mix(SR[i].x, SR[i].y, tc);
            vec2 att = A + ba * tc + nrm * BOW[i] * 4. * tc * (1. - tc);      // spur on the branch
            vec2 cc = att + nrm * (hc.z - .5) * 2. * (rr + .02);
            if (length(b - cc) > .09) continue;
            for (int f = 0; f < 4; f++) {
                float seed = float(i * 16 + c * 4 + f) + 1.;
                vec2 o = (h22(vec2(seed, 3.7)) - .5) * .075;
                float R = .019 + .014 * h11(seed * 5.3);
                vec2 fp = cc + o;
                // blossoms tremble a little on their stalks
                fp += vec2(sin(t * 1.3 + seed), cos(t * 1.1 + seed * 2.)) * .0012;
                // pedicel from the spur to the flower
                vec2 sa = b - att, sb = fp - att;
                float sh = clamp(dot(sa, sb) / dot(sb, sb), 0., 1.);
                float sdist = length(sa - sb * (sh - .04 * sin(sh * 3.14) * 0.)) - .0011 * (1.3 - sh * .5);
                col = mix(col, mix(vec3(.32, .2, .16), vec3(.5, .42, .28), sh) * (.8 + .4 * sh), clamp(.5 - sdist * px, 0., 1.));
                vec2 d = b - fp;
                if (dot(d, d) > R * R * 2.8) continue;
                if (h11(seed * 2.9) < .18) {
                    // closed bud: deep pink teardrop pointing away from the spur
                    vec2 ax = normalize(sb + 1e-4);
                    vec2 bd = vec2(dot(d, ax), dot(d, vec2(-ax.y, ax.x))) / (R * .3);
                    float e = length(vec2(bd.x * .58, bd.y * (1.1 + .45 * max(bd.x, 0.))));
                    vec3 budC = mix(mix(ACC, hueRot(ACC, -10.) * vec3(.9, .55, .62), .6), mix(ACC, vec3(1.), .45), smoothstep(-.8, .9, bd.x));
                    budC += sunC * .15 * smoothstep(.5, 1., e);
                    col = mix(col, budC, clamp(.5 - (e - 1.) * R * .3 * px, 0., 1.));
                    continue;
                }
                vec4 fl = blossom(d, R, seed, sunC, px, 0.);
                col = mix(col, fl.rgb, fl.a);
            }
        }
    }

    // ---- mid-depth falling petals ----
    col = col * (1. - midP.a) + midP.rgb;

    // ---- foreground: large out-of-focus blossoms poking into the corners ----
    for (int k = 0; k < 5; k++) {
        vec3 hk = h33(vec3(float(k), 7.7, 1.3));
        bool lower = k < 3;
        vec2 c = lower ? vec2(.02 + float(k) * .13 + hk.x * .06, .44 + hk.y * .08)
                       : vec2(asp - .03 - float(k - 3) * .14 - hk.x * .05, -.47 + hk.y * .06);
        c += vec2(sin(t * .3 + hk.z * 6.), cos(t * .25 + hk.x * 5.)) * .005;
        float R = .1 + .05 * hk.z;
        float bl = .22 + .08 * hk.y;
        vec4 fb = blossom(q - c, R, 50. + float(k) * 7., sunC, 1. / (R * .09), bl);
        col = mix(col, fb.rgb * 1.02, fb.a * .82);
    }

    // ---- big defocused petals right in front of the lens ----
    col = col * (1. - nearP.a) + nearP.rgb;

    // ---- grade: warm lift from the sun, gentle vignette, dither ----
    col += sunC * .05 * exp(-sd0 * 1.5);
    vec2 vq = fc - .5;
    col *= 1. - .28 * dot(vq, vq) * 1.6;
    col = clamp(col, 0., 1.);
    col += (h21(fc * RES + 17.) - .5) / 255.;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
