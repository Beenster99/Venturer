"""Ankara, German motor cargo ship (Atlas Levante-Linie, 1937), on the Libya supply run in 1942.
Shape measured from photographs of her sister Cairo; wartime guns, rafts and paint are a best guess."""
from shiplib import *
L = 134.0; S = Ship('ankara', L)
# heights above the loaded waterline
def deck(x): return interp(x, [0, 14, 40, 67, 95, 107], [5.3, 4.6, 4.2, 4.2, 4.7, 5.3])
def poop(x): return deck(x) + interp(x, [0, 17], [2.3, 2.3])
def fcsl(x): return interp(x, [106, 116, 126, 134], [7.7, 8.4, 9.3, 10.3])
def keel(x): return interp(x, [0, 3, 6, 10, 124, 129, 134], [-1.0, -3.0, -6.6, -7.2, -7.2, -6.4, -3])
def stem(z): return interp(z, [-7.2, -5.5, -3, 0, 5, 10.3], [125.5, 128.0, 129.0, 129.8, 131.6, 134])
def tail(z): return interp(z, [-7.2, -6.0, -2.2, -.6, 1.5, 4, 7.6], [9.5, 7.0, 3.6, 1.6, .55, .1, 0])
def half(x, z):
    up = min(max((z + 7.2) / 17, 0), 1); mid = 64.0; s, t0 = stem(z), tail(z)
    if x > mid + 14:
        t = min((x - mid - 14) / (s - mid - 14), 1); p = 1.75 + 1.7 * up; f = 1 - t ** p
    elif x < mid - 14:
        t = min((mid - 14 - x) / (mid - 14 - t0), 1); p = 1.9 + 3.2 * max(up - .22, 0); q = .5 if z > -1.5 else .9; f = (1 - t ** (p / q)) ** q
    else: f = 1.0
    zk = keel(x)
    if z < 0:
        d = (z - zk) / max(-zk, .1); r = 0.05 if d <= 0 else min(1, (1 - (1 - min(d / .28, 1)) ** 2.2) ** .6); f *= r + (1 - r) * .45 * (1 - abs(x - mid) / 70) * (d > 0)
    return max(8.65 * f, 0.0)
def lean(x, z):
    if x > 108: return 108 + (x - 108) * (stem(z) - 108) / 26
    if x < 17: return 17 - (17 - x) * (17 - tail(z)) / 17
    return x
def hull(xs, top, mat='hull', base=None):
    for sgn in (1, -1):
        rows = []
        for x0 in xs:
            zk, zt = keel(x0), top(x0); r = []
            zs = [zk + (0 - zk) * u for u in (0, .02, .06, .12, .2, .28, .4, .55, .7, .85, 1)] + [zt * u for u in np.linspace(0, 1, 9)[1:]]
            if base: zs = [base(x0) + (zt - base(x0)) * u for u in np.linspace(0, 1, 5)]
            for z in zs: x = lean(x0, z); r.append((x, sgn * half(x, z), z))
            rows.append(r)
        if sgn < 0: rows = [list(reversed(r)) for r in rows]
        S.loft(rows, mat, cap=False, closed=False)
aft = [0, .15, .4, .8, 1.4, 2.2, 3.4, 5, 7, 9.5, 12, 14.5, 17]
mid = [17] + list(np.arange(19.5, 106, 3.4)) + [107]
fwd = [107] + list(np.arange(109.5, 128, 2.2)) + [128.5, 130, 131, 132, 132.8, 133.4, 133.8, 134]
hull(aft, poop); hull(mid, deck); hull(fwd, fcsl)
# bulwark amidships, with freeing ports left as dark slots
def strip(xs, top, mat='deck', camber=.22, inset=.03):
    rows = [[(lean(x, top(x)), max(half(lean(x, top(x)), top(x)) - inset, .001) * s, top(x) + camber * (1 - s * s) * min(half(lean(x, top(x)), top(x)) / 6, 1)) for s in np.linspace(1, -1, 9)] for x in xs]
    S.loft(rows, mat, cap=False, closed=False)
strip(aft, poop, 'wooddeck'); strip(mid, deck); strip(fwd, fcsl)
for x, za, zb in ((17, deck, poop), (107, deck, fcsl)):
    b0, b1 = half(x, za(x)), half(x, zb(x)); v = [(x, b0, za(x)), (x, b1, zb(x)), (x, -b1, zb(x)), (x, -b0, za(x))]; S.add(v, [(0, 1, 2, 3), (3, 2, 1, 0)], 'white', False)
    for y in (-4.5, 4.5): S.box(x - .06, x + .06, y - .4, y + .4, za(x) + .3, za(x) + 2.1, 'trim')
for s in (1, -1):
    for xs in (list(np.arange(17.4, 49, 2.6)), list(np.arange(72, 107, 2.5)) + [106.9]):
        a = [(x, s * (half(x, deck(x)) - .02), deck(x)) for x in xs]; b = [(x, s * (half(x, deck(x)) + .0), deck(x) + 1.15) for x in xs]; c = [(x, s * (half(x, deck(x)) - .1), deck(x) + 1.15) for x in xs]; d = [(x, s * (half(x, deck(x)) - .1), deck(x)) for x in xs]
        rows = [list(r) for r in zip(a, b, c, d)]; S.loft(rows if s > 0 else [list(reversed(r)) for r in rows], 'hull', cap=True, closed=True)
        for i in range(1, len(xs) - 1, 2):
            x = xs[i]; y = s * (half(x, deck(x)) + .008); S.add([(x - .6, y, deck(x) + .12), (x + .6, y, deck(x) + .12), (x + .6, y, deck(x) + .5), (x - .6, y, deck(x) + .5)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'dark', False)
    for x in list(np.arange(50, 70, 2.1)): S.porthole(x, s * half(x, 2.9), 2.9, s, r=.17)
    for x in list(np.arange(111, 124, 2.2)): S.porthole(x, s * half(x, 6.4), 6.4, s, r=.17, nx=(half(x, 6.4) - half(x + .5, 6.4)) * 2)
    for x in list(np.arange(4, 16, 2.0)): S.porthole(lean(x, 5.8), s * half(lean(x, 5.8), 5.8), 5.8, s, r=.17, nx=-(half(x + .5, 5.8) - half(x, 5.8)) * 2)
    # rubbing band, anchor and hawse
    S.pipe([(x, s * (half(x, deck(x) - .15) + .03), deck(x) - .12) for x in np.linspace(17, 107, 30)], .07, 'hull', 5)
    x = 127.8; z = 6.6; y = half(x, z); S.lathe((x, s * (y - .15), z), [(.55, 0), (.62, .2), (.42, .26)], 'hull', 16, (.35, s, -.1)); S.rod((x + .1, s * (y + .18), z), (x - .2, s * (half(x - .2, z - 1.3) + .2), z - 1.4), .13, 'dark')
    for d in (-1, 1): S.rod((x - .2, s * (y - .1), z - 1.35), (x - .2 + d * .8, s * (y + .06), z - .75), .13, 'dark', r1=.05)
    for x0 in np.arange(45, 88, 4): S.box(x0, x0 + 4, s * 8.0 - .02, s * 8.0 + .02, -5.6, -5.3, 'hull')
# rudder and screw
S.box(4.0, 6.4, -.14, .14, -6.6, -1.6, 'hull'); S.lathe((6.9, 0, -4.4), [(.05, 0), (.42, .4), (.5, 1.4)], 'brass', 14, (1, 0, 0)); S.box(6.4, 9.8, -.2, .2, -7.1, -6.7, 'hull')
for k in range(4):
    a = k * math.pi / 2 + .4; c = np.array([7.6, 0, -4.4]); R = lambda r, w, dx: c + np.array([dx, r * math.cos(a) - w * math.sin(a), r * math.sin(a) + w * math.cos(a)])
    S.add([R(.4, -.25, -.25), R(1.3, -.75, -.4), R(2.1, -.3, -.2), R(2.1, .3, .2), R(1.3, .7, .4), R(.4, .25, .25)], [(0, 1, 2, 3, 4, 5), (5, 4, 3, 2, 1, 0)], 'brass', False)

# ---- hatches, coamings, winches ----
def hatch(x0, x1, w, top, tarp=True):
    z = max(top(x0), top(x1)) + .15; S.box(x0, x1, -w, w, min(top(x0), top(x1)), z + .95, 'paint')
    n = int((x1 - x0) / 1.3); rows = [[(x0 + .1 + (x1 - x0 - .2) * i / n, y, z + .95 + .16 * (1 - (y / w) ** 2) + (.03 if i % 2 else 0)) for y in np.linspace(w - .05, -w + .05, 7)] for i in range(n + 1)]
    S.loft(rows, 'canvas' if tarp else 'wood', cap=False, closed=False)
    for s in (1, -1):
        S.box(x0, x1, s * w - .04, s * w + .04, z + .55, z + .68, 'metal')
        for x in np.arange(x0 + .8, x1, 1.6): S.box(x - .04, x + .04, s * (w + .12) - .12, s * (w + .12) + .12, z - .2, z + .85, 'paint')
def winch(x, y, z, r=.36):
    S.box(x - .8, x + .8, y - .9, y + .9, z, z + .14, 'metal'); S.rod((x, y - .75, z + .7), (x, y + .75, z + .7), r, 'metal', seg=14); S.rod((x, y - 1.15, z + .7), (x, y + 1.15, z + .7), .2, 'metal', seg=12)
    for q in (-.75, .75): S.rod((x, y + q - .04, z + .7), (x, y + q + .04, z + .7), .56, 'metal', seg=18)
    S.box(x + .35, x + .95, y - .45, y + .45, z, z + .85, 'metal')
for a, b in ((20, 28.5), (37.5, 46.5)): hatch(a, b, 3.2, deck)
for a, b in ((73.5, 83.0), (95, 104.5)): hatch(a, b, 3.4, deck)
hatch(111.5, 116.5, 2.3, fcsl)

# ---- superstructure ----
z0 = 4.15
S.prism([(47.5, -7.1), (70.8, -7.1), (71.6, -6.2), (71.6, 6.2), (70.8, 7.1), (47.5, 7.1)], z0, 6.75, 'white', top='wooddeck')
S.deck([(46.6, -8.3), (71.9, -8.3), (71.9, 8.3), (46.6, 8.3)], 6.85, 'wooddeck', .14, 'white')
for s in (1, -1):
    for x in np.arange(47.2, 72, 2.75): S.rod((x, s * 8.15, z0), (x, s * 8.15, 6.75), .06, 'white', seg=6)
    S.rail([(46.7, s * 8.2, 6.85), (62.0, s * 8.2, 6.85)]); S.rail([(47, s * 8.3, z0 + .1), (71.6, s * 8.3, z0 + .1)])
    for x in np.arange(48.6, 70, 1.9): S.porthole(x, s * 7.1, 5.6, s, r=.18)
    for x in (52.3, 63.5): S.door(x, s * 7.1, z0, s, .8, 1.9)
def deckhouse(o, z0, z1, over, mat='white', dz=.12):
    S.prism(o, z0, z1, mat, top='wooddeck'); c = np.mean(np.array(o), 0); S.deck([tuple(c + (np.array(p) - c) * (1 + over)) for p in o], z1 + dz, 'wooddeck', dz, mat)
boat_dk = [(47.6, -4.4), (60.4, -4.4), (60.4, 4.4), (47.6, 4.4)]; deckhouse(boat_dk, 6.85, 9.0, .06)
b1 = [(60.6, -5.9), (68.6, -5.9), (70.6, -4.4), (71.1, 0), (70.6, 4.4), (68.6, 5.9), (60.6, 5.9)]; deckhouse(b1, 6.85, 9.25, .07)
b2 = [(62.2, -5.2), (68.2, -5.2), (70.0, -3.9), (70.5, 0), (70.0, 3.9), (68.2, 5.2), (62.2, 5.2)]; deckhouse(b2, 9.4, 11.7, .05)
b3 = [(63.4, -3.4), (68.0, -3.4), (69.2, -2.6), (69.5, 0), (69.2, 2.6), (68.0, 3.4), (63.4, 3.4)]; deckhouse(b3, 11.85, 14.0, .10)
S.prism([(66.8, -8.5), (68.9, -8.5), (69.6, -4), (69.6, 4), (68.9, 8.5), (66.8, 8.5), (66.8, 3.4), (66.8, -3.4)], 11.72, 11.86, 'white', top='wooddeck')
wing = [(66.8, -8.5), (68.9, -8.5), (69.9, -3.4)]
for s in (1, -1):
    p = [(66.8, s * 8.45), (68.85, s * 8.45), (69.55, s * 4.2)]
    for a, b in zip(p[:-1], p[1:]):
        v = [(*a, 11.86), (*b, 11.86), (*b, 12.95), (*a, 12.95)]; S.add(v, [(0, 1, 2, 3), (3, 2, 1, 0)], 'white', False)
    S.rod((66.9, s * 8.3, 11.75), (66.9, s * 5.9, 9.3), .07, 'white', seg=6); S.rod((68.7, s * 8.3, 11.75), (68.2, s * 5.9, 9.3), .07, 'white', seg=6)
    S.box(67.6, 68.1, s * 8.55 - .12, s * 8.55 + .12, 12.2, 12.7, 'red' if s < 0 else 'green')
    for x in (61.8, 63.6, 65.4, 67.2): S.porthole(x, s * 5.9, 8.2, s, r=.2)
    for x in (63.5, 65.2, 66.8): S.porthole(x, s * 5.2, 10.7, s, r=.2)
    S.door(61.2, s * 5.9, 6.85, s); S.door(64.3, s * 3.4, 11.85, s)
    S.rail([(60.7, s * 6.2, 9.37), (67.6, s * 6.2, 9.37)]); S.rail([(62.4, s * 5.4, 11.85), (66.7, s * 5.4, 11.85)]); S.rail([(63.4, s * 3.7, 14.12), (67.6, s * 3.7, 14.12), (69.6, s * 2.8, 14.12), (69.9, 0, 14.12)])
    S.ladder((60.2, s * 5.2, 6.9), (61.2, s * 5.2, 9.3)); S.ladder((61.8, s * 4.4, 9.4), (62.6, s * 4.4, 11.8)); S.ladder((62.9, s * 2.4, 11.9), (63.4, s * 2.4, 14.1))
    S.gun_aa(67.6, s * 7.4, 11.86, 1, 1.5, 40)
def windows(poly, z0, z1, n0, n1, wd=.6, gap=.2, ctr=(66, 0)):
    for i in range(n0, n1):
        a, b = np.array(poly[i], float), np.array(poly[i + 1], float); d = b - a; ln = np.linalg.norm(d); d /= ln; n = np.array([d[1], -d[0]])
        if np.dot(n, (a + b) / 2 - ctr) < 0: n = -n
        k = int((ln + gap) / (wd + gap)); st = (ln - k * wd - (k - 1) * gap) / 2
        for j in range(k):
            p = a + d * (st + j * (wd + gap)) + n * .012; q = p + d * wd; S.add([(*p, z0), (*q, z0), (*q, z1), (*p, z1)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'glass', False); f = n * .02
            for (u, za), (w, zb) in (((p, z0), (q, z0)), ((p, z1), (q, z1)), ((p, z0), (p, z1)), ((q, z0), (q, z1))): S.rod((*(u + f), za), (*(w + f), zb), .03, 'wood', seg=4)
windows(b3, 12.75, 13.55, 0, 6); windows(b2, 10.35, 11.05, 1, 5, .55, .55); windows(b1, 7.9, 8.6, 1, 5, .55, .7)
# compass platform with splinter mats
S.lathe((67.2, 0, 14.12), [(.18, 0), (.16, 1.0), (.26, 1.1), (.26, 1.35), (.1, 1.5)], 'brass', 14)
S.rail([(63.4, -3.7, 14.12), (63.4, 3.7, 14.12)])
for y in np.arange(-2.6, 2.7, .65): S.lathe((69.75, y, 14.55), [(.2, 0), (.24, .25), (.2, .5)], 'canvas', 8)
# ---- funnel with the line's colours painted out ----
def ov(cx, a, b, z, n=32): return [(cx + a * math.cos(t), b * math.sin(t), z) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
S.loft([ov(56.0, 2.75, 1.9, 9.0), ov(56.0, 2.55, 1.72, 9.25), ov(55.9, 2.5, 1.68, 12), ov(55.75, 2.5, 1.68, 17.2)], 'funnel', cap=False)
S.loft([ov(55.75, a, b, z) for a, b, z in ((2.5, 1.68, 17.2), (2.62, 1.8, 17.25), (2.62, 1.8, 18.75), (2.5, 1.68, 19.0), (2.35, 1.53, 18.95), (2.3, 1.5, 17.6))], 'soot', cap=False); S.add(ov(55.75, 2.3, 1.5, 17.7), [tuple(range(32))], 'dark', False)
for z in (11.2, 14.4): S.loft([ov(55.85, a, b, z + h) for a, b, h in ((2.5, 1.68, 0), (2.56, 1.74, .02), (2.56, 1.74, .12), (2.5, 1.68, .14))], 'funnel', cap=False)
S.pipe([(58.9, .5, 9), (58.65, .5, 18.6)], .1, 'white'); S.pipe([(58.9, -.4, 9), (58.65, -.4, 17.5)], .07, 'white'); S.lathe((58.66, .5, 16.0), [(.14, 0), (.2, .25), (.12, .4)], 'brass', 10)
S.ladder((53.05, 0, 9), (53.1, 0, 17.4))
S.box(49.0, 52.2, -2.4, 2.4, 9.1, 10.4, 'white', .15)
for x in np.arange(49.4, 52, .85):
    for s in (1, -1): S.box(x, x + .55, s * 1.2 - .5, s * 1.2 + .5, 10.38, 10.46, 'glass')
for x, y, h, r in ((61.4, 5.0, 4.4, .42), (61.4, -5.0, 4.4, .42), (53.4, 3.3, 5.0, .46), (53.4, -3.3, 5.0, .46), (59.3, 3.3, 3.6, .38), (59.3, -3.3, 3.6, .38)): S.cowl(x, y, 9.05, h, r, 'white')
for x, y, h, r, z in ((72.9, 5.6, 9.4, .5, 4.2), (72.9, -5.6, 9.4, .5, 4.2), (46.0, 5.6, 5.4, .48, 4.2), (46.0, -5.6, 5.4, .48, 4.2), (48.2, 3.7, 1.8, .3, 9.0), (18.6, 3.4, 1.5, .34, 4.6), (18.6, -3.4, 1.5, .34, 4.6), (109, 3.6, 1.4, .34, 7.8), (109, -3.6, 1.4, .34, 7.8)): S.cowl(x, y, z, h, r, 'white')
for s in (1, -1):
    for x in (51.2, 57.4): S.boat(x, s * 6.4, 7.6, 7.4, 2.2); S.davits(x, s * 6.2, 6.85, s, 7.4, 3.4); S.box(x - 2, x - 1.8, s * 6.4 - .7, s * 6.4 + .7, 6.85, 7.65, 'white'); S.box(x + 1.8, x + 2, s * 6.4 - .7, s * 6.4 + .7, 6.85, 7.65, 'white')
    S.raft(32.5, s * 7.2, 6.1, 3.0, 1.9, s * 1.0); S.raft(89.0, s * 7.2, 6.5, 3.0, 1.9, s * 1.0)

# ---- masts, houses at their feet, derricks ----
def mast(x, zt, zl, z0, r, rake=0.0):
    S.rod((x, 0, z0), (x + rake * (zl - z0), 0, zl), r, 'mast', r1=r * .72, seg=16); S.rod((x + .35, 0, zl - 3), (x + .35, 0, zt), r * .42, 'mast', r1=.07, seg=10)
    S.box(x - .5, x + .8, -1.0, 1.0, zl - 3.1, zl - 2.9, 'mast'); S.rail([(x - .5, -1, zl - 2.9), (x + .8, -1, zl - 2.9), (x + .8, 1, zl - 2.9), (x - .5, 1, zl - 2.9)], step=.8, closed=True)
    S.rod((x, -2.6, zl - .9), (x, 2.6, zl - .9), .11, 'mast', seg=8); S.ladder((x - r - .1, 0, z0), (x - r * .75 - .1, 0, zl - 3))
W = lambda p, q, r=.012: S.rod(p, q, r, 'wire', seg=3, caps=False)
def derrick(foot, head, r, top):
    S.lathe((foot[0], foot[1], foot[2] - .7), [(.2, 0), (.2, .8)], 'mast', 10); f, h = np.array(foot, float), np.array(head, float); m = (f + h) / 2; S.rod(f, m, r * .7, 'mast', r1=r, seg=10); S.rod(m, h, r, 'mast', r1=r * .65, seg=10); W(h, top, .02); W(h, (h[0], h[1] * .3, foot[2]), .012); S.rod(h, h - [0, 0, .5], .09, 'metal', seg=6)
S.box(86.0, 91.0, -4.6, 4.6, 4.4, 6.9, 'white'); S.deck([(85.4, -5.2), (91.6, -5.2), (91.6, 5.2), (85.4, 5.2)], 7.0, 'deck', .12, 'white')
S.box(30.8, 35.6, -4.4, 4.4, 4.2, 6.7, 'white'); S.deck([(30.2, -5), (36.2, -5), (36.2, 5), (30.2, 5)], 6.8, 'deck', .12, 'white')
mast(88.5, 40.0, 32.0, 7.0, .52); mast(33.2, 31.0, 23.5, 6.8, .42, -.01)
for y in (-1.5, 1.5): S.rod((88.7, y, 7), (88.7, y, 21.5), .3, 'mast', r1=.24, seg=12); S.lathe((88.7, y, 21.5), [(.42, 0), (.42, .15), (.1, .3)], 'mast', 12)
for y in (-2.0, 2.0): S.rod((33.2, y, 6.8), (33.2, y, 11.5), .3, 'mast', seg=12); S.lathe((33.2, y, 11.5), [(.45, 0), (.5, .3), (.3, .7)], 'mast', 12)
T = (88.5, 0, 30.5); T2 = (33.2, 0, 22)
S.rod((90.2, 0, 8.3), (108.0, 0, 10.4), .34, 'mast', r1=.26, seg=14); W((107.6, 0, 10.6), T, .03); S.box(107.6, 108.4, -.5, .5, 9.6, 10.2, 'metal')     # the heavy derrick, stowed forward
for s in (1, -1):
    derrick((90.4, s * 3.0, 8.0), (106.6, s * 3.4, 8.9), .15, T); derrick((86.6, s * 3.0, 8.0), (74.6, s * 3.6, 9.9), .15, T)
    derrick((34.8, s * 2.6, 7.8), (45.3, s * 5.2, 14.6), .14, T2); derrick((31.6, s * 2.6, 7.8), (21.5, s * 5.0, 15.0), .14, T2)
    for x, y in ((92.2, 2.4), (84.8, 2.4)): winch(x, s * y, 4.75 if x > 88 else 4.6)
    winch(90, s * 3.7, 7.0); winch(87, s * 3.7, 7.0); winch(36.9, s * 2.4, 4.3); winch(29.6, s * 2.4, 4.3)
    for d in (-3.4, -1.2, 1.2, 3.4): W((88.5, 0, 31), (88.5 + d, s * 8.4, 5.6), .022)
    for d in (-3, 0, 3): W((33.2, 0, 22.8), (33.2 + d, s * 8.3, 5.2), .022)
    # after kingposts by the engine casing
    S.rod((47.0, s * 3.2, 9), (47.0, s * 3.2, 17.5), .26, 'mast', r1=.2, seg=12); S.lathe((47.0, s * 3.2, 17.5), [(.3, 0), (.5, .4), (.1, .8)], 'mast', 12); derrick((46.4, s * 3.2, 9.9), (39.2, s * 5.0, 16.2), .13, (47.0, s * 3.2, 17.2))
W((88.8, 0, 39.4), (133.4, 0, 11.3), .018); W((88.5, 0, 31.6), (126, 0, 9.5), .025); W((33.5, 0, 30.6), (2.5, 0, 9.2), .018)
def sag(p, q, d=1.4, n=12):
    p, q = np.array(p, float), np.array(q, float); u = [p + (q - p) * k / n - [0, 0, d * 4 * (k / n) * (1 - k / n)] for k in range(n + 1)]
    for a, b in zip(u[:-1], u[1:]): W(a, b, .01)
for s in (1, -1): sag((88.8, s * .9, 38.5), (33.5, s * .9, 30.2))
S.rod((88.85, -1.0, 38.5), (88.85, 1.0, 38.5), .05, 'mast', seg=6); S.rod((33.55, -1.0, 30.2), (33.55, 1.0, 30.2), .05, 'mast', seg=6)

# ---- forecastle and poop ----
z = fcsl(121) + .2
S.box(119.6, 122.6, -1.6, 1.6, z, z + .2, 'metal'); S.rod((121, -1.9, z + .95), (121, 1.9, z + .95), .45, 'metal', seg=16); S.box(121.3, 122.4, -.7, .7, z, z + 1.3, 'metal')
for s in (1, -1):
    S.rod((121, s * .85 - .12, z + .95), (121, s * .85 + .12, z + .95), .72, 'metal', seg=18); S.pipe([(121.7, s * .85, z + 1.2), (124.2, s * 1.3, fcsl(124) + .3), (127.4, s * 2.2, fcsl(127) - .1)], .1, 'dark', 6)
    for x in (113, 118, 125, 129): S.bollards(x, s * (half(x, fcsl(x)) - .6), fcsl(x) + .06)
    for x in (6, 12): S.bollards(x, s * (half(x, poop(x)) - .7), poop(x) + .05)
    for x in (24, 41, 76, 100): S.bollards(x, s * 7.6, deck(x) + .05)
    pts = [lean(x, fcsl(x)) for x in np.linspace(107.3, 133.7, 12)]; S.rail([(x, s * max(half(x, fcsl(min(x, 134))) - .12, .02), fcsl(x)) for x in pts])
    pts = [lean(x, poop(x)) for x in np.linspace(.3, 16.8, 9)]; S.rail([(x, s * max(half(x, poop(x)) - .12, .02), poop(x)) for x in pts])
    S.ladder((107.9, s * 5.4, 5.3), (107.1, s * 5.4, 7.8)); S.ladder((17.6, s * 5.4, 4.6), (16.9, s * 5.4, 6.8))
    S.gun_aa(14.6, s * 4.2, poop(14) + .05, 1, 1.5, 35, -1)
S.prism([(8.2, -2.7), (13.2, -2.7), (13.2, 2.7), (8.2, 2.7)], 6.8, 9.1, 'white', top='deck'); S.deck([(4.2, -3.3), (13.8, -3.3), (13.8, 3.3), (4.2, 3.3)], 9.25, 'deck', .14, 'white')
for s in (1, -1): S.door(10.6, s * 2.7, 6.95, s); S.rod((4.6, s * 3, 7.2), (4.6, s * 3, 9.15), .08, 'white'); S.rail([(4.3, s * 3.2, 9.25), (13.7, s * 3.2, 9.25)])
# the low-angle gun merchant ships carried aft
S.lathe((7.4, 0, 9.25), [(1.1, 0), (1.05, .15), (.7, .3), (.6, .9)], 'gun', 20); S.part('gun_aft', (7.4, 0, 10.2)); d = np.array([-1, 0, .06]); d /= np.linalg.norm(d)
S.lathe(np.array([7.4, 0, 10.6]) - d * .9, [(.2, 0), (.24, .05), (.24, .8), (.16, .9), (.15, 1.9), (.10, 2.1), (.07, 4.3), (.09, 4.35), (.09, 4.5)], 'gun', 14, d); S.box(7.0, 7.9, -.4, .4, 10.1, 10.75, 'gun')
for s in (1, -1): S.add([(6.6, s * .2, 10.0), (6.3, s * 1.2, 10.0), (6.6, s * 1.2, 11.7), (6.9, s * .2, 11.7)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'gun', False)
S.part('body')
S.rod((1.2, 0, 7.6), (.1, 0, 11.4), .05, 'mast')
# deck cargo: lorries under canvas and crated stores for the desert army
def lorry(x, y, z, face=1):
    q = lambda a, b: sorted((x + face * a, x + face * b)); a = q(-3.0, 1.2); S.box(*a, y - 1.15, y + 1.15, z + .75, z + 1.0, 'sand')
    r = [[(x + face * k, y + 1.12 * math.cos(t), z + 1.0 + (1.75 * math.sin(t) ** .55 if 0 < t < math.pi else 0)) for t in np.linspace(0, math.pi, 9)] for k in (-3.0, -1.0, 1.1)]; S.loft(r if face > 0 else r[::-1], 'canvas', cap=True, closed=True)
    a = q(1.25, 2.5); S.box(*a, y - 1.0, y + 1.0, z + .75, z + 2.3, 'sand', .08); a = q(2.5, 3.5); S.box(*a, y - .7, y + .7, z + .75, z + 1.55, 'sand', .1); a = q(2.42, 2.52); S.box(*a, y - .8, y + .8, z + 1.65, z + 2.15, 'glass')
    for k in (-2.2, -1.1, 2.9):
        for s in (1, -1): S.rod((x + face * k, y + s * .75, z + .48), (x + face * k, y + s * 1.05, z + .48), .48, 'dark', seg=14)
for x, y, z, f in ((77.6, -1.6, 5.75, 1), (77.6, 1.6, 5.75, 1), (99.6, -1.5, 6.15, -1), (99.6, 1.5, 6.15, 1), (41.8, 1.5, 5.35, 1)): lorry(x, y, z, f)
rs = np.random.default_rng(4)
for x0, y0, z in ((40.0, -1.4, 5.35), (24.2, 1.5, 5.6), (24.4, -1.4, 5.6)):
    for i in range(3):
        for j in range(2):
            w, h = rs.uniform(.55, .8), rs.uniform(.8, 1.5); x, y = x0 + (i - 1) * 1.8, y0 + (j - .5) * 1.5; S.box(x - w, x + w, y - .65, y + .65, z, z + h, 'wood')
            for k in (-w, w): S.box(x + k - .05, x + k + .05, y - .68, y + .68, z, z + h + .02, 'wood')
for x, y, z, f, p in ((69.3, 6.6, 11.86, .3, 'look'), (69.0, -7.2, 11.86, -.2, 'look'), (68.9, 1.0, 14.12, 0, 'look'), (68.0, -1.4, 14.12, 0, 'stand'), (110, 1.9, 7.95, 2.2, 'stand'), (124, .4, 9.1, .2, 'look'), (55, 7.4, 6.85, 1.4, 'stand'), (49, -7.5, 6.85, -1.5, 'stand'), (9.6, 1.2, 9.25, 3, 'stand'), (8.8, -1.5, 9.25, 3.2, 'look'), (93.4, -5.8, 4.8, -1, 'stand'), (30, 6.0, 4.3, 1.2, 'stand')): S.crew(x, y, z, f, p)
if __name__ == '__main__': S.build(int(os.environ.get('AO', '2048')), 32)
