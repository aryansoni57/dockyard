// Diwali: a festival night. Fireworks burst over a temple skyline, sky lanterns
// drift upward, and a row of clay diyas flickers on the ground in front of a rangoli.

// Accent-derived palette: hue spread around the accent.
vec3 pal(float h) { return hueRot(ACC, (h - .5) * 150.); }

vec3 flameCol(float v) {
    // v: 0 base .. 1 tip
    return mix(vec3(1., .96, .7), mix(vec3(1., .55, .08), vec3(.9, .18, .02), v), smoothstep(.05, .8, v));
}

void main() {
    vec2 fc = qt_TexCoord0;
    float asp = RES.x / RES.y;
    float px = RES.y;
    vec2 q = vec2(fc.x * asp, fc.y);        // y down, 0..1
    float t = T;

    // ---- night sky: indigo to plum to ember at the horizon ----
    vec3 col = mix(vec3(.02, .01, .09), vec3(.13, .04, .20), smoothstep(0., .55, q.y));
    col = mix(col, mix(vec3(.38, .09, .16), ACC * .55, .35), smoothstep(.45, .88, q.y));
    // drifting smoke haze
    float hz = vnoise(vec2(q.x * 2.2 + t * .01, q.y * 3.)) * .6 + vnoise(q * 6. - t * .02) * .4;
    col += mix(vec3(.1, .03, .1), ACC * .25, q.y) * hz * .35 * smoothstep(.1, .8, q.y);

    // stars
    {
        vec2 g = q * vec2(70., 70.);
        vec2 id = floor(g);
        float hs = h21(id);
        if (hs > .93) {
            vec2 c = id + .3 + .4 * h22(id);
            float d = length(g - c);
            float tw = .55 + .45 * sin(t * (1. + 3. * hs) + hs * 40.);
            col += vec3(.9, .9, 1.) * smoothstep(.12, 0., d) * tw * (1. - smoothstep(.3, .75, q.y)) * .8;
        }
    }

    // ---- fireworks ----
    vec3 fire = vec3(0.);
    for (int b = 0; b < 3; b++) {
        float P = 6.2;
        float tt = t + float(b) * 2.07;
        float cyc = floor(tt / P);
        float ph = (tt - cyc * P);
        vec3 hh = h33(vec3(cyc, float(b) * 3.1, 4.7));
        vec2 ctr = vec2(asp * (.14 + .72 * fract(hh.x + float(b) * .33)), .13 + .27 * hh.y);
        float cx0 = ctr.x + (hh.z - .5) * .25;
        const float RISE = 1.0;
        if (ph < RISE) {
            float e = ph / RISE;
            float ee = 1. - (1. - e) * (1. - e);
            vec2 pos = mix(vec2(cx0, .84), ctr, ee);
            // short trail
            for (int s = 0; s < 6; s++) {
                float ep = max(0., e - float(s) * .025);
                vec2 pp = mix(vec2(cx0, .84), ctr, 1. - (1. - ep) * (1. - ep));
                vec2 dd = q - pp;
                fire += vec3(1., .75, .4) * 2.2e-5 / (dot(dd, dd) + 1.2e-5) * (1. - float(s) / 6.) * .55;
            }
            continue;
        }
        float e = ph - RISE;
        const float LIFE = 3.6;
        if (e > LIFE) continue;
        float fade = 1. - e / LIFE;
        fade *= fade;
        vec3 c1 = pal(hh.x), c2 = pal(fract(hh.x + .45));
        int shape = int(floor(hh.z * 3.));
        // quick bounding test to skip distant pixels
        vec2 rel = q - ctr;
        if (dot(rel, rel) > .3) continue;
        float flash = exp(-e * 5.) * exp(-length(rel) * 3.);
        fire += mix(c1, vec3(1.), .5) * .12 * flash;
        for (int k = 0; k < 40; k++) {
            float kf = float(k);
            float hk = h11(kf * 7.13 + cyc * 3.7 + float(b));
            float a = kf / 40. * TAU + hh.y * 6.;
            float sp = .03 + .2 * sqrt(hk);
            if (shape == 1) sp = (k % 2 == 0) ? .2 : .11;       // two-ring burst
            if (shape == 2) sp = .09 + .13 * hk * hk * 3.;
            vec2 dir = vec2(cos(a), sin(a));
            vec3 pc = (k % 2 == 0) ? c1 : c2;
            for (int tl = 0; tl < 3; tl++) {
                float el = e - float(tl) * .07;
                if (el < 0.) continue;
                float drag = 1. - exp(-el * 1.9);
                vec2 pos = ctr + dir * sp * drag * 1.15;
                pos.y += .035 * el * el;
                vec2 dd = q - pos;
                float tw = .7 + .3 * sin(el * 30. + kf * 2.);
                float f = (1. - el / LIFE);
                f = max(f, 0.);
                fire += pc * 1.3e-4 / (dot(dd, dd) + 2.6e-5) * f * f * tw * (1. - float(tl) * .33) * .75;
            }
        }
    }
    col += fire;

    // ---- sky lanterns drifting upward ----
    for (int l = 0; l < 3; l++) {
        float z = l == 0 ? .5 : (l == 1 ? 1. : 2.1);
        float size = .0165 * z;
        float cell = size * mix(11., 6., DENS) * (l == 2 ? 1.7 : 1.);
        vec2 g = q;
        g.y += t * .015 * z;
        g.x += sin(t * .17 + float(l)) * .05 * z;
        g = g / cell + float(l) * 19.1;
        vec2 id = floor(g);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 cid = id + vec2(i, j);
            vec3 hp = h33(vec3(cid, float(l) + 3.));
            if (hp.x > mix(.05, .26, DENS) * (l == 2 ? .6 : 1.)) continue;
            vec2 c = cid + .5 + (hp.yz - .5) * .45;
            c.x += .15 * sin(t * (.4 + .4 * hp.z) + hp.y * TAU);
            vec2 d = (g - c) * cell / size;
            float dl = length(d);
            if (dl > 5.) continue;
            float fl = .85 + .15 * sin(t * (6. + 6. * hp.x) + hp.y * 30.) + .05 * sin(t * 23. + hp.z * 9.);
            vec3 lc = mix(ACC, vec3(1., .75, .35), .45 + .3 * hp.z);
            // soft glow
            col += lc * exp(-dl * (l == 2 ? 1.1 : 1.6)) * .22 * fl * (.6 + .4 * hp.y);
            // body: slightly flared paper box
            vec2 p = d;
            float hw = .62 + .14 * p.y;
            float sdb = max(abs(p.x) - hw, abs(p.y) - .85);
            float blur = l == 2 ? .45 : .12;
            float body = smoothstep(blur, -blur * .5, sdb);
            // brighter near the flame at the bottom, darker rim
            float inner = mix(.55, 1.15, smoothstep(-.7, .9, p.y));
            vec3 bc = mix(lc, vec3(1., .95, .75), smoothstep(.2, 1., p.y) * .6) * inner * fl;
            bc *= .8 + .2 * smoothstep(.9, .3, abs(p.x) / hw);
            // vertical ribs
            bc *= 1. - .08 * smoothstep(.7, .95, abs(sin(p.x * 6.))) * (l == 2 ? 0. : 1.);
            col = mix(col, bc, body * (l == 2 ? .8 : .95));
        }
    }

    // ---- temple skyline silhouette ----
    float baseY = .835;
    {
        float x = q.x;
        float bw = 1. / 9.;
        float bi = floor(x / bw);
        float u = (x / bw - bi) * 2. - 1.;           // -1..1 within block
        float hb = h11(bi * 1.7 + 3.);
        float top = baseY - (.03 + .045 * hb);
        if (hb > .4) top -= sqrt(max(0., 1. - u * u * 1.15)) * (.04 + .03 * hb);        // dome
        if (hb > .4 && abs(u) < .04) top -= .03;                                       // kalash finial
        // far, lighter layer
        float bw2 = 1. / 26.;
        float bi2 = floor((x + 1.3) / bw2);
        float hb2 = h11(bi2 * 2.3 + 11.);
        float u2 = (((x + 1.3) / bw2) - bi2) * 2. - 1.;
        float top2 = baseY - (.02 + .05 * hb2) - (hb2 > .6 ? sqrt(max(0., 1. - u2 * u2)) * .02 : 0.);
        vec3 far = mix(vec3(.18, .05, .17), ACC * .22, .35);
        float farM = smoothstep(top2 - 1.2 / px, top2 + 1.2 / px, q.y) * step(q.y, baseY + .03);
        col = mix(col, far, farM);
        float m = smoothstep(top - 1.2 / px, top + 1.2 / px, q.y) * step(q.y, baseY + .03);
        vec3 sil = vec3(.035, .012, .05);
        // warm rim from below
        sil += ACC * .14 * smoothstep(top + .05, top, q.y);
        // lit windows
        vec2 wg = vec2(x / (bw * .07), (q.y - top) / .02);
        vec2 wid = floor(wg);
        vec2 wf = fract(wg);
        float wh = h21(wid + bi * 13.);
        float win = step(.8, wh) * step(wf.x, .55) * step(wf.y, .6) * step(.5, wid.y) * step(abs(u), .8);
        win *= .7 + .3 * sin(t * (.5 + wh * 2.) + wh * 40.);
        sil = mix(sil, mix(ACC, vec3(1., .85, .5), .55) * 1.1, win * .85 * step(.2, hb));
        col = mix(col, sil, m);
    }

    // ---- ground ----
    float gy = .875;
    vec3 grd = mix(vec3(.09, .025, .06), vec3(.03, .008, .03), smoothstep(gy, 1., q.y));
    col = mix(col, grd, smoothstep(gy - .002, gy + .002, q.y));

    // ---- rangoli ----
    {
        vec2 rc = vec2(asp * .5, .945);
        vec2 p = (q - rc) * vec2(1., 3.4);
        float r = length(p) / .36;
        if (r < 1.05) {
            float a = atan(p.y, p.x);
            float ring = 0.;
            vec3 rcol = vec3(0.);
            // petal ring
            float pr = .62 + .16 * cos(a * 12.);
            float petal = smoothstep(.07, .0, abs(r - pr) - .035);
            rcol += pal(fract(a / TAU * 12. + .1)) * petal;
            // outer dotted ring
            float da = fract(a / TAU * 36.) - .5;
            float dot_ = smoothstep(.22, .12, length(vec2(da * .5, (r - .9) * 3.)));
            rcol += mix(vec3(1., .85, .4), pal(.8), .3) * dot_;
            // inner star
            float star = smoothstep(.04, .0, abs(r - (.3 + .08 * cos(a * 8.))) - .02);
            rcol += mix(vec3(1., .95, .8), pal(.2), .5) * star;
            rcol += vec3(1., .75, .3) * smoothstep(.12, .08, r);
            float lit = .45 + .35 * (.5 + .5 * sin(t * 1.3));
            col += rcol * lit * smoothstep(1.05, .9, r) * .4;
        }
    }

    // ---- diyas along the bottom ----
    {
        float sp = .15;
        float ci = floor(q.x / sp);
        for (int i = -2; i <= 2; i++) {
            float id = ci + float(i);
            float cx = (id + .5) * sp;
            float cy = .952 + .004 * sin(id * 2.3);
            float sc = .85 + .15 * h11(id * 3.1);
            float ph = id * 1.37;
            float flick = .82 + .12 * sin(t * 9. + ph) + .08 * sin(t * 15.3 + ph * 2.1) + .06 * sin(t * 4.7 + ph);
            vec2 fp = vec2(cx, cy - .014 * sc);
            vec2 rel = q - fp;
            // glow on everything nearby
            float gl = exp(-length(rel * vec2(1., 1.2)) * 20. / sc);
            col += vec3(1., .55, .12) * gl * .4 * flick;
            col += vec3(1., .35, .05) * exp(-length(rel * vec2(.6, 1.6)) * 9.) * .035 * flick;
            // bowl: lower half ellipse, rim ellipse
            vec2 bp = (q - vec2(cx, cy)) / (vec2(.034, .0185) * sc);
            float bowl = step(0., bp.y) * smoothstep(1.05, .95, length(vec2(bp.x, bp.y * .95)));
            float rim = smoothstep(1.05, .95, length(vec2(bp.x, (bp.y + .02) * 3.2)));
            vec3 clay = mix(vec3(.85, .38, .13), vec3(.25, .07, .03), smoothstep(-.1, 1., bp.y));
            // lit from the flame: warm top, darker base, gold painted band
            clay += vec3(1., .6, .2) * .3 * flick * smoothstep(.6, 0., bp.y);
            clay = mix(clay, vec3(1., .8, .3), smoothstep(.12, .0, abs(bp.y - .45)) * smoothstep(.9, .5, abs(bp.x)) * .5);
            col = mix(col, clay, bowl);
            vec3 oil = vec3(.35, .1, .02) + vec3(.9, .45, .1) * .35 * flick;
            col = mix(col, oil, rim * .95);
            // flame
            vec2 fl = q - vec2(cx, cy - .004 * sc);
            float fh = .042 * sc * (.9 + .15 * flick);
            float fy = -fl.y / fh;
            if (fy > 0. && fy < 1.) {
                float bend = (sin(t * 6. + ph) * .004 + sin(t * 13. + ph * 2.) * .0018) * fy * fy * sc;
                float w = .0105 * sc * pow(max(0., 1. - fy), .75) * sqrt(min(1., fy * 5.)) * (1. - .1 * fy);
                float cov = smoothstep(w + 1.2 / px, w - 1.2 / px, abs(fl.x - bend));
                vec3 fcn = flameCol(fy);
                // blue-ish base
                fcn = mix(fcn, vec3(.4, .5, 1.), smoothstep(.2, 0., fy) * .35);
                col = mix(col, fcn * (.9 + .25 * flick), cov);
                col += vec3(1., .8, .4) * cov * .15;
            }
        }
    }

    // ---- floating embers over everything ----
    {
        vec2 g = vec2(q.x, q.y + t * .035) * vec2(34., 20.);
        g.x += sin(g.y * .7 + t * .6) * .6;
        vec2 id = floor(g);
        float hs = h21(id + 71.);
        if (hs > mix(.94, .85, DENS)) {
            vec2 c = id + .5 + (h22(id) - .5) * .5;
            float d = length(g - c);
            float tw = .5 + .5 * sin(t * (2. + hs * 4.) + hs * 50.);
            col += mix(ACC, vec3(1., .85, .5), .6) * smoothstep(.2, 0., d) * tw * smoothstep(.2, .75, q.y) * .7;
        }
    }

    // ---- grade ----
    vec2 vq = fc - .5;
    col *= 1. - .35 * dot(vq, vq) * 1.6;
    col = col / (1. + col * .25);          // soft shoulder to keep glows from clipping
    col = clamp(col * 1.08, 0., 1.);
    col += (h21(fc * RES + 17.) - .5) / 255.;
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
