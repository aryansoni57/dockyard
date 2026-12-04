layout(binding = 1) uniform sampler2D glyphs;

void main() {
    vec2 fc = qt_TexCoord0;
    vec2 p = fc * RES;
    float fs = max(12., min(RES.x, RES.y) / 34.);
    vec2 cell = floor(p / fs), inner = fract(p / fs);
    float rows = ceil(RES.y / fs) + 1.;
    float cid = cell.x;
    float hA = h11(cid * 1.37 + .1), hB = h11(cid * 2.91 + 3.3), hC = h11(cid * 4.13 + 7.7);
    float v = 7. + 13. * hA;
    float len = floor((8. + 18. * hB) * (.6 + DENS * .8));
    float cyc = rows + len + 6.;
    float ph = T * v * .8 + hC * cyc * 3.;
    float cycIdx = floor(ph / cyc);
    bool on = h11(cid * 7.1 + cycIdx * 13.3) < .35 + .6 * DENS;
    float head = floor(mod(ph, cyc)) - 3.;
    float k = head - cell.y;

    vec3 col = vec3(.004, .031, .016);
    if (on && k >= 0. && k < len) {
        float a = pow(1. - k / len, 2.) * .9;
        float seed = k < 1. ? floor(T * 14.) : floor(T * .7 * (.4 + h21(cell * 3.)) + h21(cell) * 10.);
        float idx = floor(h21(cell + seed * 17.3) * 63.99);
        vec2 g = vec2(mod(idx, 8.), floor(idx / 8.));
        float ga = texture(glyphs, (g + .1 + .8 * inner) / 8.).a;
        vec3 c = k < 1. ? lighten(ACC, .8) : ACC;
        float aa = k < 1. ? 1. : a;
        col += c * ga * aa + ACC * .05 * aa * (1. - k / len);
    }
    col *= 1. - .4 * smoothstep(.25, 0., fc.y) - .45 * smoothstep(.8, 1., fc.y);
    fragColor = vec4(col, 1.) * ubuf.qt_Opacity;
}
