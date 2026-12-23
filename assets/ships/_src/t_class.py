"""British T-class submarine, first group, as in 1942. Proportions measured from the 1939 inquiry model of a sister boat:
stations are metres from the stern, 83.8 m overall, waterline 4.5 m above the keel."""
from shiplib import *
S = Ship('t_class', 83.8); L = 83.8
pi = math.pi

# ---- main hull: a tapering tube, blending into a deep, bulbous bow ----
def rad(x): return interp(x, [0, 3, 6, 9, 12, 15, 18, 22, 26, 62, 66, 70], [.10, .45, .82, 1.15, 1.48, 1.78, 2.05, 2.3, 2.44, 2.44, 2.36, 2.2])
def mid(x): return interp(x, [0, 4, 8, 12, 17, 22, 26, 70], [.12, -.12, -.42, -.75, -1.12, -1.38, -1.5, -1.5])
xs = [0, .15, .5, 1.2, 2.2, 3.5, 5, 7, 9, 11, 13, 15, 18, 22, 26] + list(np.arange(30, 65, 4.0)) + [66, 70]
S.loft([[(x, rad(x) * math.cos(a), mid(x) + rad(x) * math.sin(a)) for a in np.linspace(0, 2 * pi, 40, endpoint=False)] for x in xs], 'hull')

def ctop(x):      # top of the casing
    return interp(x, [0, 5, 10, 13.5, 16.8, 20, 49.6, 53.6, 62, 68, 74, 78, 80.5, 82, 83.2, 83.8], [.24, .55, .86, 1.05, 2.05, 2.12, 2.12, 1.58, 1.62, 1.78, 2.14, 2.26, 2.16, 1.92, 1.45, .95])
def bot(x): return interp(x, [58, 66, 72, 78, 81, 83.8], [-3.94, -3.9, -3.8, -3.62, -3.45, -3.2])
def low(x): return interp(x, [58, 64, 68, 72, 76, 79, 81.5, 83, 83.8], [2.44, 2.36, 2.16, 1.8, 1.32, .92, .5, .2, .02])
def bulb(x): return interp(x, [58, 64, 70, 74, 78, 80.5, 82, 83, 83.5, 83.8], [1.35, 1.46, 1.72, 1.82, 1.72, 1.42, 1.08, .68, .38, .02])
def bow_half(x, z):
    zb, zt = bot(x), ctop(x); wl, hb = low(x), bulb(x)
    t = min(max((z - zb) / (-.6 - zb), 0), 1); lo = wl * (1 - (1 - t) ** 2.1) ** .55
    k = smooth((z + .75) / 1.35); u = min(max((z - .5) / max(zt - .5, .05), 0), 1)
    hi = hb * (1 - u ** 5) ** .24 * (1 - .05 * u)
    return lo * (1 - k) + hi * k
def bow_lean(x, z):
    stem = interp(z, [-3.4, -2.6, -.6, .1, .6, 1.0, 1.5, 2.0, 2.3], [81.3, 82.1, 82.55, 82.9, 83.6, 83.8, 83.7, 83.1, 82.2])
    return x if x < 74 else 74 + (x - 74) * (stem - 74) / 9.8
def bow_ring(x):
    zb, zt = bot(x), ctop(x); zs = [zb + (-.75 - zb) * u for u in (0, .03, .09, .18, .3, .45, .62, .8, 1)] + list(np.linspace(-.5, .5, 6)) + [.5 + (zt - .5) * u for u in (.2, .4, .56, .7, .82, .91, .97, 1)]
    r = [(bow_lean(x, z), bow_half(x, z), z) for z in zs]
    return r + [(a, -b, c) for a, b, c in reversed(r)]
S.loft([bow_ring(x) for x in list(np.arange(60, 78, 1.5)) + [78, 79.2, 80.3, 81.2, 82, 82.6, 83.1, 83.45, 83.7, 83.8]], 'hull')

# ---- saddle tanks ----
def swell(x): return max(0.0, min(1, (x - 19) / 15)) ** .75 if x < 40 else max(0.0, min(1, (69.5 - x) / 13)) ** .8
for sgn in (1, -1):
    rows = []
    for x in [19, 19.4, 20.2, 21.5, 23, 25, 27.5, 30, 33, 36, 40, 44, 48, 52, 56, 58, 60, 62, 64, 66, 67.5, 68.6, 69.2, 69.5]:
        k = swell(x); r = []
        for u in np.linspace(0, 1, 19):
            a = math.radians(52 - 124 * u); g = 1.6 * k * math.sin(pi * u) ** .6 * (1.0 - .10 * u) - .03 * (1 - math.sin(pi * u)); q = rad(x) + g
            r.append((x, sgn * q * math.cos(a), mid(x) + q * math.sin(a)))
        rows.append(r)
    if sgn > 0: rows = [list(reversed(r)) for r in rows]
    S.loft(rows, 'hull', cap=False, closed=False)
    # flood holes along the bottom and vents on top of the tanks
    for x in np.arange(27, 63, 3.0):
        a = math.radians(43); q = rad(x) + .55 * swell(x); S.box(x, x + .5, sgn * (q * math.cos(a)) - .12, sgn * (q * math.cos(a)) + .12, mid(x) + q * math.sin(a) + .16, mid(x) + q * math.sin(a) + .20, 'metal')
    S.pipe([(x, sgn * (rad(x) + 1.6 * swell(x) + .02) * 1.0, mid(x) + .05) for x in np.arange(30, 61, 3.0)], .05, 'hull', 5)

# ---- ballast keel, shafts, screws, rudder, after planes ----
S.loft([[(x, .55, -3.6), (x, .42, z), (x, -.42, z), (x, -.55, -3.6)] for x, z in ((14.6, -3.4), (17, -4.42), (18, -4.5), (68.4, -4.5), (69.6, -4.35), (71, -3.7))], 'hull')
blade = []
for sgn in (1, -1):
    S.rod((15.5, sgn * 1.25, -1.9), (5.9, sgn * 1.42, -1.62), .13, 'metal', seg=12)
    S.rod((7.4, sgn * 1.4, -1.66), (8.2, sgn * .35, -.55), .09, 'hull'); S.rod((7.4, sgn * 1.4, -1.66), (8.2, sgn * .35, -1.3), .09, 'hull')
    S.lathe((7.0, sgn * 1.41, -1.65), [(.14, 0), (.2, .1), (.2, .7), (.14, .8)], 'hull', 14, (1, 0, 0))
    S.part('screw_' + ('s' if sgn > 0 else 'p'), (5.6, sgn * 1.42, -1.62))
    c = np.array([5.6, sgn * 1.42, -1.62]); S.lathe(c - [.32, 0, 0], [(.02, 0), (.13, .1), (.2, .32), (.18, .62)], 'brass', 16, (1, 0, 0))
    for k in range(3):
        a0 = k * 2 * pi / 3; rows = []
        for r, ch, pit in ((.15, .28, 1.0), (.35, .46, .85), (.6, .58, .62), (.8, .5, .48), (.92, .3, .42), (.97, .05, .4)):
            row = []
            for u in np.linspace(-.5, .5, 7):
                w = u * ch; a = a0 + sgn * (w * math.cos(pit)) / r + sgn * .25 * (r - .15); row.append((c[0] + w * math.sin(pit) + .02, c[1] + r * math.cos(a), c[2] + r * math.sin(a)))
            rows.append(row)
        S.loft(rows, 'brass', cap=False, closed=False); S.loft([[(p[0] - .02, p[1], p[2]) for p in reversed(r)] for r in rows], 'brass', cap=False, closed=False)
    S.part('body')
def foil(pts_root, pts_tip, t0, t1, mat):   # lens-shaped wing between a root chord and a tip chord
    a0, a1 = map(np.array, pts_root); b0, b1 = map(np.array, pts_tip); up = np.cross(a1 - a0, b0 - a0); up = up / np.linalg.norm(up); rows = []
    for v in np.linspace(0, 1, 6):
        k = v if v < 1 else 1; p, q = a0 + (b0 - a0) * k, a1 + (b1 - a1) * k; th = (t0 + (t1 - t0) * v) * (1 if v < 1 else .15); row = []
        us = np.linspace(0, 1, 9)
        for u in us: row.append(p + (q - p) * u + up * th * math.sin(pi * u ** .75) ** .8)
        for u in us[::-1][1:-1]: row.append(p + (q - p) * u - up * th * math.sin(pi * u ** .75) ** .8)
        rows.append(row)
    S.loft(rows, mat)
S.box(1.4, 6.2, -.10, .10, -2.6, -.05, 'hull', slope_f=-2.8)           # skeg
S.part('rudder', (3.0, 0, -1.6))
prof = [(3.3, -.35), (3.4, -1.2), (3.45, -2.6), (3.2, -3.2), (2.4, -3.45), (1.3, -3.3), (.5, -2.7), (.12, -1.7), (.2, -.8), (.6, -.3)]
v = [(x, s * (.09 if 0 < i < 9 else .05), z) for s in (1, -1) for i, (x, z) in enumerate(prof)]; n = len(prof)
S.add(v, [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], 'hull', False, solid=True)
S.part('after_planes', (3.4, 0, -1.05))
S.rod((3.4, -2.3, -1.05), (3.4, 2.3, -1.05), .09, 'hull')
for sgn in (1, -1): foil([(4.0, sgn * .35, -1.05), (2.3, sgn * .35, -1.05)], [(3.75, sgn * 2.9, -1.05), (2.5, sgn * 2.9, -1.05)], .11, .05, 'hull')
S.part('body')
for sgn in (1, -1): S.rod((4.1, sgn * 3.0, -1.05), (9.5, sgn * .9, -.7), .06, 'hull', seg=6)      # screw guards

# ---- casing with its flood slots ----
def cw(x): return interp(x, [8.5, 10, 13.5, 17, 22, 30, 50, 60, 64], [.18, .42, .85, 1.12, 1.34, 1.46, 1.46, 1.36, 1.44])
cx = [8.5, 9.2, 10.5, 12, 13.5, 14.6, 15.7, 16.8, 18, 20] + list(np.arange(23, 49, 3.0)) + [49.6, 50.6, 51.6, 52.6, 53.6, 56, 59, 62.5]
def cas(x):
    w, t = cw(x), ctop(x); r = [(x, w + .20, .2), (x, w + .12, max(.7, t - 1.0) if t > 1.2 else .5), (x, w + .03, t - .17), (x, w - .03, t - .06), (x, w - .13, t)]
    return r + [(x, -b, c) for _, b, c in reversed(r)]
S.loft([[(p[0], p[1], min(p[2], ctop(x))) for p in cas(x)] for x in cx], 'casing')
def strip(x0, x1, y0, y1, mat, lift=.012, n=1):       # flat fitting that follows the deck
    r = [[(x, y1, ctop(x) + lift), (x, y0, ctop(x) + lift)] for x in np.linspace(x0, x1, n + 1)]; S.loft(r, mat, cap=False, closed=False)
for sgn in (1, -1):
    for x in np.arange(17.6, 63.5, .72):
        if 36.8 < x < 49.4: continue
        w, t = cw(x), ctop(x); S.box(x, x + .42, sgn * (w + .055) - .03, sgn * (w + .055) + .03, t - .40, t - .32, 'dark')
    for x in list(np.arange(20, 36, 2.4)) + list(np.arange(54.5, 62, 2.4)):
        w = cw(x); S.box(x, x + .85, sgn * (w + .15) - .04, sgn * (w + .15) + .04, .62, .92, 'dark')
    for x in np.arange(66, 80, .9): S.box(x, x + .3, sgn * bow_half(x, .15) - .02, sgn * bow_half(x + .3, .15) + .02, .10, .19, 'dark')
    strip(18, 49.5, sgn * 1.02 - .01, sgn * 1.02 + .01, 'dark', .008, 16); strip(53.6, 78, sgn * .82 - .01, sgn * .82 + .01, 'dark', .008, 16)
for x in list(np.arange(18.5, 36, 1.8)) + list(np.arange(54, 79, 1.8)): strip(x - .01, x + .01, -.8, .8, 'dark', .008)
def grating(x, y, a=1.0, b=.6):
    strip(x, x + a, y - b / 2, y + b / 2, 'dark', .014)
    for d in np.arange(.06, a, .12): S.box(x + d - .015, x + d + .015, y - b / 2, y + b / 2, ctop(x) + .015, ctop(x) + .035, 'metal')
for x, y in ((19.6, .5), (19.6, -.5), (24, 0), (29.5, .55), (29.5, -.55), (33, 0), (54.4, .55), (54.4, -.55), (57.2, 0), (61, .5), (61, -.5), (66, 0), (72.5, 0), (76.5, .45), (76.5, -.45)): grating(x, y)
for x in (21.8, 31.4, 59.3, 68.3):                      # hatches
    S.lathe((x, 0, ctop(x) - .05), [(.42, 0), (.42, .10), (.36, .15), (.05, .17)], 'casing', 24); S.rod((x - .5, 0, ctop(x) + .1), (x - .38, 0, ctop(x) + .1), .06, 'metal')
    S.rod((x - .2, 0, ctop(x) + .14), (x + .2, 0, ctop(x) + .14), .02, 'metal')
S.lathe((74.6, 0, ctop(74.6) - .02), [(.26, 0), (.2, .06), (.15, .28), (.22, .4), (.22, .46), (.05, .48)], 'metal', 18)     # capstan
for x in (12.2, 70.5, 78.2): 
    for y in (-.55, .55): S.lathe((x, y * min(1, cw(x) if x < 64 else 1), ctop(x) - .10), [(.09, 0), (.08, .37), (.12, .41), (.12, .47)], 'metal', 10)
for sgn in (1, -1):
    for x in (15.6, 25.8, 56, 72): S.box(x, x + .5, sgn * (cw(x) if x < 64 else 1.2) - .06 - sgn * .22, sgn * (cw(x) if x < 64 else 1.2) + .06 - sgn * .22, ctop(x), ctop(x) + .12, 'metal')
# anchor in its pocket, starboard bow
x = 77.6; y = bow_half(x, -.1) + .04; S.rod((x - .7, y, -.05), (x + .4, y - .05, -.05), .06, 'metal'); S.rod((x + .4, y, -.55), (x + .4, y - .02, .45), .09, 'metal'); 
for d in (-.55, .45): S.box(x - .05, x + .42, y - .06, y + .1, d - .1, d + .1, 'metal')

# ---- torpedo tubes outside the pressure hull ----
def mouth(x, y, z, r, tail_x, tail_y):
    d = np.array([tail_x - x, tail_y - y, 0.0]); ln = np.linalg.norm(d)
    S.lathe((x, y, z), [(r * .86, 0), (r, .06), (r, ln * .45), (r * .82, ln * .72), (r * .4, ln * .93), (.02, ln)], 'hull', 22, d)
    S.lathe((x, y, z), [(r * .84, -.004), (.001, -.004)], 'dark', 22, d, False); S.lathe((x, y, z), [(r * .72, -.012), (r * .3, -.05), (.001, -.06)], 'metal', 22, d, False)
for sgn in (1, -1):
    mouth(81.0, sgn * .98, .78, .43, 73.5, sgn * 1.62)
    mouth(53.2, sgn * 1.66, .92, .40, 42.0, sgn * 1.30)
    for z, x in ((-.95, 79.6), (-1.75, 79.0), (-2.55, 78.4)):      # bow shutters, shut flush
        h = lambda q: bow_half(q, z) + .012
        o = [(x + 1.15 * math.cos(a), sgn * bow_half(x + 1.15 * math.cos(a), z + .31 * math.sin(a)) + sgn * .02, z + .31 * math.sin(a)) for a in np.linspace(0, 2 * pi, 22, endpoint=False)]
        S.pipe(o + [o[0]], .016, 'dark', 4)

# ---- folding fore planes ----
for sgn in (1, -1):
    x, y, z = 70.6, 1.62, 1.2
    S.lathe((x, sgn * (y - .15), z), [(.3, 0), (.3, .22), (.2, .3)], 'metal', 16, (0, sgn, 0))
    S.part('fore_plane_' + ('s' if sgn > 0 else 'p'), (x, sgn * y, z))
    foil([(x + 1.0, sgn * (y + .05), z), (x - 1.05, sgn * (y + .05), z)], [(x + .75, sgn * (y + 2.25), z), (x - .85, sgn * (y + 2.25), z)], .10, .05, 'hull')
    S.rod((x, sgn * y, z), (x, sgn * (y + 1.4), z), .1, 'hull', r1=.06)
    S.part('body')

# ---- bridge ----
def rounded(x0, x1, w, nose, tail, n=12):       # plan outline, starboard side from aft to forward then back
    s = [(x0 + tail * (1 - math.sin(a)), w * (1 - math.cos(a)) ** .5 if False else w * math.sin(a) ** .0 * math.cos(pi / 2 - a)) for a in np.linspace(0, pi / 2, n)]
    s += [(x1 - nose * (1 - math.cos(a)), w * math.cos(pi / 2 - (pi / 2 - a)) ** 1.0) for a in []]
    f = [(x1 - nose + nose * math.sin(a), w * math.cos(a)) for a in np.linspace(0, pi / 2, n)]
    st = s + f; return st + [(x, -y) for x, y in reversed(st[1:-1])]
def wall(o, z0, tops, mat, th=.05, closed=True):       # upstand with an inside face and a rolled edge
    o = np.array(o, float); n = len(o); c = o.mean(0); z0 = np.broadcast_to(z0, n); tops = np.broadcast_to(tops, n)
    nx = np.roll(o, -1, 0) - np.roll(o, 1, 0); nm = np.stack([nx[:, 1], -nx[:, 0]], 1); nm /= np.linalg.norm(nm, axis=1)[:, None] + 1e-9
    sg = np.sign((nm * (o - c)).sum(1)); nm *= np.where(sg == 0, 1, sg)[:, None]; i2 = o - nm * th
    m = n if closed else n - 1; vo = [(*o[i], z0[i]) for i in range(n)] + [(*o[i], tops[i]) for i in range(n)] + [(*i2[i], tops[i]) for i in range(n)] + [(*i2[i], z0[i]) for i in range(n)]
    f = []
    for i in range(m):
        j = (i + 1) % n; f += [(i, j, n + j, n + i), (n + i, n + j, 2 * n + j, 2 * n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i), (3 * n + i, 3 * n + j, j, i)]
    S.add(vo, f, mat, True, solid=True)
    for i in range(m):
        j = (i + 1) % n; S.rod((*((o[i] + i2[i]) / 2), tops[i]), (*((o[j] + i2[j]) / 2), tops[j]), .035, mat, seg=6, caps=False)
base = rounded(37.0, 49.5, 1.32, 1.5, 3.2); G = 3.55
S.prism(base, 1.7, G, 'paint', top='deck')
wall(base, G - .02, [interp(x, [37, 41, 45, 46, 48, 49.5], [3.6, 3.95, 3.95, 4.1, 4.3, 4.3]) for x, y in base], 'paint')
br = rounded(37.9, 45.3, 1.22, 1.25, 2.2); F = 4.35
def btop(x): return interp(x, [37.9, 39, 40.5, 42.5, 43.5, 45.3], [4.4, 4.55, 5.1, 5.55, 5.75, 5.82])
S.prism(br, G - .1, F, 'paint', top='wood'); wall(br, F - .02, [btop(x) for x, y in br], 'paint', .06)
# spray deflector round the front of the bridge
fr = [(x, y) for x, y in br if x > 43.2]; fr = sorted(fr, key=lambda p: math.atan2(p[1], p[0] - 43.0))
S.loft([[(x, y, btop(x) - .22), (43.6 + (x - 43.6) * 1.13, y * 1.13, btop(x) - .10), (43.6 + (x - 43.6) * 1.16, y * 1.16, btop(x) + .02)] for x, y in fr], 'paint', cap=False, closed=False)
S.loft([[(43.6 + (x - 43.6) * 1.16, y * 1.16, btop(x) + .02), (43.6 + (x - 43.6) * 1.13, y * 1.13, btop(x) - .11), (x, y, btop(x) - .24)] for x, y in fr], 'paint', cap=False, closed=False)
for sgn in (1, -1):
    for x in np.arange(38.6, 48, .95): S.box(x, x + .34, sgn * 1.30 - .03, sgn * 1.30 + .03, 1.98, 2.10, 'dark')
    for x in (39.8, 41.2, 42.6): S.porthole(x, sgn * 1.215, 4.05, sgn, r=.11)
    S.ladder((40.6, sgn * 1.42, 2.1), (40.6, sgn * 1.36, 5.0))
    S.box(43.4, 43.75, sgn * 1.24 - .1, sgn * 1.24 + .1, 4.75, 5.05, 'red' if sgn < 0 else 'green')
    S.lathe((41.9, sgn * 1.0, F), [(.05, 0), (.05, 1.45), (.10, 1.5), (.12, 1.58)], 'metal', 10)
# periscope standards and their bracket
for x, r in ((42.27, .30), (39.95, .30)):
    S.lathe((x, 0, F - .3), [(r + .06, 0), (r + .04, .5), (r, .7), (r - .03, 2.6), (r + .03, 2.62), (r + .03, 2.8), (r - .08, 2.84)], 'paint', 22)
S.prism(rounded(39.4, 42.9, .40, .4, .4), 6.62, 6.86, 'paint'); S.box(40.4, 41.8, -.10, .10, 5.6, 6.62, 'paint')
S.rail([(39.6, .42, 6.86), (42.7, .42, 6.86)], h=.55, wires=2, step=1.0); S.rail([(39.6, -.42, 6.86), (42.7, -.42, 6.86)], h=.55, wires=2, step=1.0)
S.ladder((41.1, .14, F), (41.1, .14, 6.7), w=.36)
for name, x, r, t in (('periscope_fwd', 42.27, .115, .045), ('periscope_aft', 39.95, .115, .075)):
    S.part(name, (x, 0, 7.05))
    S.lathe((x, 0, .4), [(r, 0), (r, 5.95), (t, 6.35), (t, 6.62), (t + .015, 6.64), (t + .015, 6.76), (t * .6, 6.80)], 'metal', 18)
    S.lathe((x + t + .004, 0, 7.09), [(t * .62, 0), (t * .6, .012), (.001, .013)], 'glass', 12, (1, 0, 0), False); S.part('body')
S.part('mast', (38.6, .35, 4.4)); S.rod((38.6, .35, 1.2), (38.6, .35, 6.6), .06, 'metal', seg=10); S.rod((38.6, .35, 6.6), (38.6, .35, 7.4), .02, 'metal', seg=6)
for a0 in np.linspace(0, 2 * pi, 20, endpoint=False):      # direction-finding loop
    p = lambda a: (38.6 + .32 * math.cos(a), .35, 7.0 + .32 * math.sin(a)); S.rod(p(a0), p(a0 + pi / 10), .025, 'metal', seg=6, caps=False)
S.part('body')
# instruments, bell, voice pipes, signal lamp
S.lathe((44.6, 0, F), [(.16, 0), (.12, .1), (.12, .95), (.2, 1.0), (.2, 1.16), (.1, 1.2)], 'metal', 16); S.lathe((44.0, .55, F), [(.05, 0), (.05, 1.15), (.12, 1.28), (.12, 1.3)], 'brass', 12); S.lathe((44.0, -.55, F), [(.05, 0), (.05, 1.15), (.12, 1.28), (.12, 1.3)], 'brass', 12)
S.lathe((45.0, .5, 5.25), [(.10, 0), (.12, .12), (.12, .2)], 'lamp', 12, (1, 0, 0)); S.lathe((43.4, 0, F - .02), [(.38, 0), (.38, .07), (.3, .1)], 'metal', 20)
# after platform with its light gun
S.deck([(36.4 + 1.35 * math.cos(a), 1.35 * math.sin(a)) for a in np.linspace(0, 2 * pi, 28, endpoint=False)], 3.6, 'deck', .1, 'paint')
S.rod((36.4, 0, 2.0), (36.4, 0, 3.55), .28, 'paint', seg=14)
for a in (.7, 2.4, 3.9, 5.6): S.rod((36.4 + .25 * math.cos(a), .25 * math.sin(a), 2.3), (36.4 + 1.2 * math.cos(a), 1.2 * math.sin(a), 3.52), .04, 'paint', seg=6)
S.rail([(36.4 - 1.3 * math.cos(a), 1.3 * math.sin(a), 3.6) for a in np.linspace(-2.2, 2.2, 13)], step=.9)
S.part('gun_aa', (36.4, 0, 3.6)); S.gun_aa(36.4, 0, 3.6, barrels=1, ln=1.35, elev=12, face=-1); S.box(36.0, 36.05, -.45, .45, 4.45, 5.3, 'paint'); S.part('body')
# ---- four-inch gun in its breastwork ----
S.lathe((47.6, 0, G - .05), [(.95, 0), (.95, .06), (.6, .1), (.5, .3)], 'metal', 24)
S.part('gun', (47.6, 0, 3.8))
S.lathe((47.6, 0, 3.8), [(.5, 0), (.52, .2), (.34, .3)], 'gun', 20); c = np.array([47.6, 0, 4.62]); d = np.array([math.cos(.07), 0, math.sin(.07)])
for y in (-.34, .34): S.box(47.2, 47.95, y - .05, y + .05, 3.95, 4.72, 'gun', taper=0, slope_f=.2, slope_a=.15)
S.lathe(c - d * 1.0, [(.10, 0), (.24, .04), (.24, .62), (.21, .66), (.21, 1.5), (.155, 1.6), (.125, 2.9), (.098, 4.55), (.12, 4.6), (.12, 4.78), (.06, 4.785)], 'gun', 22, d); S.lathe(c + d * 3.79, [(.055, 0), (.001, .001)], 'dark', 14, d, False)
S.rod(c + d * -.2 + [0, 0, .28], c + d * 1.0 + [0, 0, .28], .09, 'gun', seg=12); S.rod(c - d * .5 + [0, .45, 0], c + d * .3 + [0, .45, .12], .045, 'gun'); S.rod(c - d * .5 + [0, -.45, 0], c + d * .3 + [0, -.45, .12], .045, 'gun')
for y in (-.62, .62):
    S.box(47.0, 47.35, y - .16, y + .16, 4.05, 4.1, 'metal'); S.rod((47.2, y * .7, 3.85), (47.2, y, 4.05), .035, 'metal'); S.lathe((47.75, y * .72, 4.45), [(.13, 0), (.13, .03)], 'metal', 14, (0, 1 if y > 0 else -1, 0))
S.part('body')
for y in (-.95, .95): S.box(45.55, 46.1, y - .16, y + .16, G, G + .5, 'metal')
# ---- jumping wires with insulators, ensign staff ----
top = np.array([42.9, 0, 6.8]); aft = np.array([39.4, 0, 6.8])
def wire(a, b, sag=.25, n=8):
    a, b = np.array(a, float), np.array(b, float); p = [a + (b - a) * u - [0, 0, sag * 4 * u * (1 - u)] for u in np.linspace(0, 1, n)]; S.pipe(p, .018, 'wire', 3)
    for u in (.06, .1): q = a + (b - a) * u - [0, 0, sag * 4 * u * (1 - u)]; e = (b - a) / np.linalg.norm(b - a); S.lathe(q, [(.03, 0), (.06, .05), (.04, .1), (.06, .15), (.03, .2)], 'metal', 8, e)
wire(top, (79.0, 0, 2.7)); S.rod((79.0, 0, 2.2), (79.0, 0, 2.75), .05, 'metal')
for s in (1, -1): wire(aft + [0, s * .25, 0], (10.5, s * .25, 1.35))
S.part('ensign', (37.6, 0, 4.4)); S.rod((37.6, 0, 3.6), (37.2, 0, 6.2), .03, 'metal', seg=6); S.part('body')
# ---- bridge watch, only on deck when the boat is up ----
S.part('watch', (43.5, 0, F))
S.crew(44.35, .35, F, .2, 'look', 'duffel'); S.crew(43.9, -.6, F, -.4, 'look', 'uniform'); S.crew(41.0, .75, F, 2.2, 'look', 'duffel'); S.crew(41.1, -.75, F, -2.3, 'look', 'oilskin')
S.part('body')
if __name__ == '__main__':
    out = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../boats/t_class/exterior'))
    S.build(int(os.environ.get('AO', 2048)), out=out)
