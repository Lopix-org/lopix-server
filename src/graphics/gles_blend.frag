uniform highp sampler2D t0, t1, t2; uniform ivec4 u[12]; out vec4 color;
ivec4 times(ivec4 a, ivec4 b) { ivec4 t = a * b + 128; return (t + (t >> 8)) >> 8; }
ivec4 whole(vec4 v, int format) {
    ivec4 p = ivec4(v * 255.0 + 0.5);
    if (format == 0) return p;
    if (format == 1) return ivec4(p.rgb, 255);
    if (format == 2) return ivec4(0, 0, 0, p.r);
    if (format == 3) return ivec4(0, 0, 0, (p.r & 15) * 17);
    if (format == 4) return ivec4(0, 0, 0, (p.r & 1) * 255);
    int w = p.r | p.g << 8;
    int b = w & 31, g = w >> 5 & 63, r = w >> 11 & 31;
    return ivec4(b << 3 | b >> 2, g << 2 | g >> 4, r << 3 | r >> 2, 255);
}
int again(int v, int n, int how) {
    if (how == 2) return clamp(v, 0, n - 1);
    int m = how == 3 ? n * 2 : n;
    v = v < 0 ? m - 1 - (-1 - v) % m : v % m;
    return v < n ? v : m - 1 - v;
}
ivec4 at(highp sampler2D t, ivec4 size, ivec4 how, ivec2 p) {
    if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, size.zw))) {
        if (how.y == 0) return ivec4(0);
        p = ivec2(again(p.x, size.z, how.y), again(p.y, size.w, how.y));
    }
    return whole(texelFetch(t, p, 0), how.x);
}
ivec4 moved(highp sampler2D t, ivec4 size, ivec4 how, ivec4 m, ivec2 v) {
    if (how.z == 0) return at(t, size, how, (v - 1) >> 16);
    v -= 32768;
    ivec2 f = v >> 9 & 127;
    ivec2 p = v >> 16;
    ivec4 top = at(t, size, how, p) * (128 - f.x) + at(t, size, how, p + ivec2(1, 0)) * f.x;
    ivec4 low = at(t, size, how, p + ivec2(0, 1)) * (128 - f.x) + at(t, size, how, p + ivec2(1, 1)) * f.x;
    return (top * (128 - f.y) + low * f.y) >> 14;
}
void main() {
    ivec2 spot = ivec2(gl_FragCoord.xy);
    ivec4 s = SOURCE;
    ivec4 a = s.aaaa;
#ifdef MASK
    ivec4 m = MASK;
    if (u[10].z == 0) m = m.aaaa;
    s = times(s, m);
    a = times(a, m);
#endif
#ifdef EXACT
    ivec4 d = whole(texelFetch(t2, spot - u[11].xy, 0), u[10].y);
    ivec4 x = ivec4(0), y = ivec4(0);
    int op = u[10].x;
    if (op == 1 || op == 3 || op == 12) x = ivec4(255);
    if (op == 4 || op == 7 || op == 10 || op == 11) x = ivec4(255 - d.a);
    if (op == 5 || op == 9) x = d.aaaa;
    if (op == 2 || op == 4 || op == 12) y = ivec4(255);
    if (op == 3 || op == 8 || op == 9 || op == 11) y = 255 - a;
    if (op == 6 || op == 10) y = a;
    s = min(times(s, x) + times(d, y), 255);
#endif
    if (u[10].y == 2) s = s.aaaa;
    color = vec4(s) / 255.0;
}
