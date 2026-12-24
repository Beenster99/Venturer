"""Heinkel He 115 B/C twin-float patrol aircraft: 17.30 m long, 22.28 m span, 6.60 m high. The main dimensions are published; the shapes follow
two photographs on a 1942 recognition card, so sections and strut positions are estimates. Origin at the wing, on the fuselage centre line."""
from warship import *
S = Ship('he115', 17.3); L = 17.3
def body(xs, w, up, dn, zc, y=0.0, top='top', low='belly', p=2.2, n=9):
    """A streamlined body: half-width, height above and depth below its centre line, all curves of the station."""
    def ring(x, a0, a1, h): return [(x, y + w(x) * math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)), zc(x) + h(x) * math.copysign(abs(math.sin(a)) ** (2 / p), math.sin(a))) for a in np.linspace(a0, a1, n)]
    S.loft([ring(x, -.25, pi + .25, up) for x in xs], top, cap=False, closed=False); S.loft([ring(x, pi + .25, 2 * pi - .25, dn) for x in xs], low, cap=False, closed=False)
fx = [0.0, .5, 2, 4, 6.5, 9, 11, 13, 14.6, 15.4]
xs = sorted(set(fx + list(np.linspace(0, 15.4, 26))))
fw = curve([0, 2, 6.5, 9, 13, 15.4], [.10, .30, .60, .70, .70, .60]); fu = curve([0, 2, 6.5, 9, 13, 15.4], [.16, .42, .78, .86, .80, .62]); fd = curve([0, 2, 6.5, 9, 13, 15.4], [.16, .42, .82, .92, .86, .66]); fz = curve([0, 6.5, 15.4], [.34, .02, -.05])
body(xs, fw, fu, fd, fz)
# glazed nose with its frames, gunner's cup at the tip
nose = [(15.4, 1.0), (15.9, .95), (16.4, .84), (16.8, .68), (17.1, .46), (17.26, .22), (17.3, .02)]
S.loft([[(x, .60 * k * math.cos(a), -.05 + .64 * k * math.sin(a)) for a in np.linspace(0, 2 * pi, 20, endpoint=False)] for x, k in nose], 'glass', cap=False)
for x, k in nose[:-2]: S.pipe([(x, .612 * k * math.cos(a), -.05 + .652 * k * math.sin(a)) for a in np.linspace(0, 2 * pi, 17)], .022, 'top', 5)
for a in np.linspace(0, 2 * pi, 8, endpoint=False): S.pipe([(x, .612 * k * math.cos(a), -.05 + .652 * k * math.sin(a)) for x, k in nose[:-1]], .02, 'top', 5)
S.rod((17.0, 0, .1), (17.95, 0, .02), .022, 'gun', seg=6); S.lathe((15.7, 0, -1.0), [(.24, 0), (.26, .25), (.2, .42)], 'glass', 14)       # bomb sight window under the nose
# long greenhouse over pilot, radio and gunner
can = curve([7.2, 7.6, 9.0, 12.6, 13.4, 14.1], [.0, .34, .42, .46, .36, .0]); cx = np.linspace(7.2, 14.1, 24); cw = curve([7.2, 7.8, 13.2, 14.1], [.28, .44, .46, .30])
def hoop(x, g=0.0): return [(x, (cw(x) + g) * math.cos(a), fz(x) + fu(x) * .86 + (can(x) + g + .12) * math.sin(a) ** .8) for a in np.linspace(.02, pi - .02, 9)]
S.loft([hoop(x) for x in cx], 'glass', cap=False, closed=False)
for x in cx[1:-1:2]: S.pipe(hoop(x, .012), .02, 'top', 5)
for k in (2, 4, 6): S.pipe([hoop(x, .012)[k] for x in cx], .018, 'top', 5)
S.rod((8.0, 0, 1.15), (6.75, 0, 1.45), .024, 'gun', seg=6); S.rod((9.7, 0, 1.25), (9.4, 0, 2.15), .025, 'metal', seg=6)
for x in (12.9, 7.9): S.lathe((x, 0, .86), [(.12, 0), (.13, .14), (.08, .26), (.02, .3)], 'uniform', 12); S.box(x - .18, x + .18, -.24, .24, .5, .87, 'uniform')
# ---- wings: straight middle, long tapered and rounded outer panels ----
def wing(y): 
    t = abs(y) / 11.14; c = 5.3 * (1 - .52 * max(t - .28, 0) / .72) if t < .82 else 5.3 * (1 - .52 * .75) * max(1 - ((t - .82) / .185) ** 2, .0) ** .5
    le = 12.35 - 1.55 * max(t - .28, 0) / .72 - (.0 if t < .82 else (5.3 * .61 - c) * .42); return le, max(c, .12), -.18 + .62 * max(t - .28, 0)
def foil(y, up):
    le, c, z = wing(y); r = []; th = .165 - .06 * min(abs(y) / 11.14, 1)
    for u in (1 - np.cos(np.linspace(0, pi, 15))) / 2: r.append((le - c * u, y, z + (1 if up else -.55) * c * th * 3.0 * (.2969 * u ** .5 - .126 * u - .3516 * u * u + .2843 * u ** 3 - .1015 * u ** 4) * 1.0))
    return r
for s in (1, -1):
    ys = [s * y for y in (0, 1.5, 3.1, 4.6, 6, 7.4, 8.6, 9.2, 9.8, 10.3, 10.7, 10.95, 11.08, 11.14)]
    for up in (True, False):
        rr = [foil(y, up) for y in ys]; S.loft(rr if (s > 0) != up else [q[::-1] for q in rr], 'top' if up else 'belly', cap=False, closed=False)
    S.pipe([(wing(s * y)[0] - wing(s * y)[1] * .78, s * y, wing(s * y)[2] + wing(s * y)[1] * .036) for y in (4.6, 6, 7.4, 8.8, 9.9)], .012, 'dark', 4)       # aileron gap
    S.lathe((wing(10.9)[0] - .15, s * 10.95, wing(10.9)[2] + .03), [(.05, 0), (.05, .1), (.01, .14)], 'red' if s < 0 else 'green', 8, (.2, s, 0))
# ---- engines, cowls, propellers ----
for s in (1, -1):
    y = s * 3.05; n = 's' if s > 0 else 'p'; w = curve([8.6, 10, 12, 12.9], [.05, .42, .66, .68]); body(np.linspace(8.6, 12.9, 12), w, w, w, lambda x: -.12, y)
    S.lathe((12.75, y, -.12), [(.60, 0), (.79, .04), (.80, .75), (.74, .98), (.62, 1.08), (.55, 1.02), (.55, .5)], 'cowl', 30, (1, 0, 0), cap=False); S.lathe((13.0, y, -.12), [(.56, 0), (.56, .03)], 'dark', 24, (1, 0, 0))
    for k in range(9): a = 2 * pi * k / 9; S.rod((13.3, y + .2 * math.cos(a), -.12 + .2 * math.sin(a)), (13.3, y + .54 * math.cos(a), -.12 + .54 * math.sin(a)), .1, 'metal', seg=8)
    S.lathe((13.2, y, -.12), [(.24, 0), (.22, .5), (.13, .62)], 'metal', 16, (1, 0, 0)); S.pipe([(12.7, y - s * .74, -.5), (11.9, y - s * .8, -.62)], .075, 'soot', 8)
    S.part('prop_' + n, (13.95, y, -.12)); S.lathe((13.8, y, -.12), [(.17, 0), (.17, .2), (.12, .36), (.02, .44)], 'metal', 16, (1, 0, 0))
    for k in range(3):
        a = 2 * pi * k / 3 + .3; u = np.array([0, math.cos(a), math.sin(a)]); v = np.array([0, -math.sin(a), math.cos(a)]); c = np.array([13.95, y, -.12]); f = np.array([1.0, 0, 0])
        S.loft([[c + u * r + (v * math.cos(t) + f * math.sin(t)) * w2, c + u * r + (f * math.cos(t) - v * math.sin(t)) * .02, c + u * r - (v * math.cos(t) + f * math.sin(t)) * w2, c + u * r - (f * math.cos(t) - v * math.sin(t)) * .02] for r, w2, t in ((.14, .06, .9), (.5, .12, .75), (1.0, .14, .5), (1.4, .115, .36), (1.62, .05, .3))], 'blade')
    S.part('body')
# ---- floats on their struts ----
fl = curve([4.2, 5.0, 7.4, 9.2, 12.0, 13.6, 14.35, 14.6], [.06, .26, .5, .60, .60, .44, .2, .02])
keel = curve([4.2, 7.4, 9.18, 9.22, 11.5, 13.2, 14.3, 14.6], [-2.72, -3.32, -3.58, -3.78, -3.86, -3.62, -3.05, -2.85]); deck = curve([4.2, 7, 10, 13, 14.6], [-2.62, -2.52, -2.5, -2.56, -2.82])
for s in (1, -1):
    y = s * 2.95; r = [4.2, 4.6, 5.0, 6, 7.4, 8.4, 9.18, 9.22, 10.2, 11.5, 12.4, 13.2, 13.8, 14.2, 14.45, 14.6]
    def sect(x):
        w = fl(x); d, k = deck(x), keel(x); m = d + (k - d) * .52
        return [(x, y + w * .96, m), (x, y + w, d + (k - d) * .3), (x, y + w * .72, d + .02 * w), (x, y, d + .1 * w), (x, y - w * .72, d + .02 * w), (x, y - w, d + (k - d) * .3), (x, y - w * .96, m)]
    S.loft([sect(x) for x in r], 'floats', cap=False, closed=False); S.loft([[sect(x)[-1], (x, y, keel(x)), sect(x)[0]] for x in r], 'floats', cap=False, closed=False)
    for a, b, t in (((12.0, y, -.5), (12.1, y, -2.5), .15), ((9.0, y, -.42), (8.9, y, -2.5), .10), ((10.9, y, -.55), (9.1, y, -2.5), .09), ((12.0, s * .66, -.62), (12.1, y - s * .1, -2.45), .075), ((9.0, s * .66, -.6), (8.9, y - s * .1, -2.45), .07)): S.rod(a, b, t, 'belly', seg=12)
    S.box(4.25, 4.9, y - .03, y + .03, -3.3, -2.8, 'metal'); S.rod((13.2, y, -2.5), (13.2, y, -2.36), .06, 'metal')
S.rod((12.1, -2.4, -2.95), (12.1, 2.4, -2.95), .07, 'belly', seg=10); S.rod((8.9, -2.5, -2.95), (8.9, 2.5, -2.95), .07, 'belly', seg=10)
# ---- tail: tall fin, braced tailplane ----
def slab(root, tip, th, axis, mats):        # root, tip = (leading, trailing, height or span)
    r = []
    for q in np.linspace(0, 1, 9):
        k = max(1 - max((q - .72) / .3, 0) ** 2, .05) ** .5; le = root[0] + (tip[0] - root[0]) * q; te = root[1] + (tip[1] - root[1]) * q; m = (le + te) / 2 + (te - le) * .04; c = (le - te) * k; w = root[2] + (tip[2] - root[2]) * q
        r.append([(m + c * (.5 - u), v, w) if axis == 'z' else (m + c * (.5 - u), w, v) for u, v in ((0, 0), (.12, th), (.4, th * 1.25), (.75, th * .7), (1, .01), (.75, -th * .7), (.4, -th * 1.25), (.12, -th))])
    return r
fin = slab((2.9, -.05, .3), (1.55, .1, 2.74), .10, 'z', None); S.loft(fin, 'top'); S.rod((1.15, .125, .5), (1.05, .09, 2.5), .012, 'dark', seg=4); S.rod((1.15, -.125, .5), (1.05, -.09, 2.5), .012, 'dark', seg=4)
for s in (1, -1):
    t = [[(x, y, z + .62) for x, y, z in q] for q in slab((2.7, .55, s * .1), (1.9, .75, s * 3.5), .09, 'y', None)]
    S.loft([[q[i] for i in ((4, 3, 2, 1, 0) if s > 0 else (0, 1, 2, 3, 4))] for q in t], 'top', cap=False, closed=False); S.loft([[q[i] for i in ((0, 7, 6, 5, 4) if s > 0 else (4, 5, 6, 7, 0))] for q in t], 'belly', cap=False, closed=False)
    S.rod((1.7, s * 1.75, .58), (1.75, s * .22, .1), .04, 'belly', seg=8)
# ---- crosses on wings and sides ----
def cross(f, r):       # f(u, v) puts a flat mark on the skin
    for a, b, c, d, m, k in ((-r, r, -.21 * r, .21 * r, 'black', .0), (-.21 * r, .21 * r, -r, r, 'black', .004), *[q for i in (1, -1) for q in ((.27 * r, r, i * .27 * r, i * .42 * r, 'white', .002), (-r, -.27 * r, i * .27 * r, i * .42 * r, 'white', .002), (i * .27 * r, i * .42 * r, .27 * r, r, 'white', .002), (i * .27 * r, i * .42 * r, -r, -.27 * r, 'white', .002))]):
        q = [np.array(f(u, v, .012 + k)) for u, v in ((a, c), (b, c), (b, d), (a, d))]; S.add(q, [(0, 1, 2, 3), (3, 2, 1, 0)], m, False)
def on_wing(s, up):
    def f(u, v, g):
        y = s * 7.6 + v; le, c, z = wing(y); x = le - c * .45 + u; r = foil(y, up); zz = np.interp(-x, [-q[0] for q in r], [q[2] for q in r]); return (x, y, zz + (g if up else -g))
    return f
for s in (1, -1):
    cross(on_wing(s, True), .8); cross(on_wing(s, False), .95); cross(lambda u, v, g: (4.7 + u, s * (fw(4.7 + u) + g + .012), fz(4.7) + .05 + v), .46)
if __name__ == '__main__': S.build(int(os.environ.get('AO', 1024)))
