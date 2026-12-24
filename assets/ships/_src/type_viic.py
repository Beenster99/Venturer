"""German Type VIIC U-boat as in 1941-42: 88 mm gun forward, one 20 mm on the platform abaft the bridge.
Stations are metres from the stern, 67.1 m overall, 6.20 m beam, waterline 4.74 m above the keel. Proportions from side views and photographs;
the shape of the underwater ends is an estimate."""
from shiplib import *
S = Ship('type_viic', 67.1); L = 67.1; pi = math.pi

# ---- main hull: round amidships, a fine raked bow, a flat duck-tail stern ----
def rad(x): return interp(x, [0, 2, 4, 6, 9, 12, 16, 21, 27, 44, 49, 54, 58], [.12, .34, .60, .92, 1.36, 1.72, 2.06, 2.28, 2.35, 2.35, 2.30, 2.12, 1.86])
def mid(x): return interp(x, [0, 4, 8, 12, 17, 23, 58], [-.10, -.55, -1.05, -1.5, -1.86, -2.05, -2.05])
xs = [0, .2, .6, 1.4, 2.6, 4, 5.5, 7, 9, 11, 13, 16, 19, 23, 27] + list(np.arange(31, 48, 4.0)) + [49, 52, 55, 57]
S.loft([[(x, rad(x) * math.cos(a), mid(x) + rad(x) * math.sin(a)) for a in np.linspace(0, 2 * pi, 40, endpoint=False)] for x in xs], 'hull')

def ctop(x): return interp(x, [0, 2, 6, 11, 17, 24, 42, 50, 57, 62, 65, 66.4, 67.1], [.12, .36, .72, 1.02, 1.24, 1.34, 1.36, 1.52, 1.82, 2.10, 2.24, 2.18, 1.96])
def cw(x): return interp(x, [0, 1, 3, 7, 12, 18, 26, 30, 38, 43, 50, 56, 60, 63, 65.4, 66.6, 67.1], [.10, .32, .56, .86, 1.10, 1.28, 1.42, 1.62, 1.62, 1.42, 1.30, 1.10, .90, .66, .38, .2, .04])

# bow, from the keel to the deck, lofted section by section
def bot(x): return interp(x, [50, 56, 60, 63, 65, 67.1], [-4.40, -4.25, -4.0, -3.7, -3.4, -3.0])
def low(x): return interp(x, [50, 54, 57, 60, 62.5, 64.5, 66, 66.8, 67.1], [2.26, 2.10, 1.86, 1.46, 1.04, .64, .32, .12, .02])
def bow_half(x, z):
    zb, zt = bot(x), ctop(x); t = min(max((z - zb) / (-2.0 - zb), 0), 1); lo = low(x) * (1 - (1 - t) ** 2.0) ** .55
    k = smooth((z + 1.6) / interp(x, [51, 60], [1.45, 2.4])); return lo * (1 - k) + (cw(x) + interp(x, [51, 58, 67], [1, .45, .2]) * interp(z, [-.15, -.15 + (zt + .15) * .42, zt - .16], [.22, .13, .05])) * k
def stem(z): return interp(z, [-4.2, -3.6, -2.6, -1.2, 0, 1.0, 1.7, 2.2], [61.0, 62.6, 64.0, 65.2, 66.0, 66.7, 67.05, 67.0])
def lean(x, z): return x if x < 57 else 57 + (x - 57) * (stem(z) - 57) / 10.1
def bow_ring(x):
    zb, zt = bot(x), ctop(x); zs = [zb + (-2.0 - zb) * u for u in (0, .03, .09, .18, .32, .5, .75, 1)] + list(np.linspace(-1.6, .6, 9)) + [.6 + (zt - .6) * u for u in (.25, .5, .75, .92, 1)]
    r = [(lean(x, z), bow_half(x, z) - (.07 if i == len(zs) - 1 else 0) * min(1, cw(x) / .3), z) for i, z in enumerate(zs)]
    return r + [(a, -b, c) for a, b, c in reversed(r)]
S.loft([bow_ring(x) for x in list(np.arange(50.5, 60, 1.5)) + [60, 61.3, 62.5, 63.6, 64.5, 65.3, 66, 66.5, 66.85, 67.1]], 'hull')

# ---- saddle tanks: the long blisters that just show at the waterline ----
def swell(x): return smooth((x - 14.5) / 11) if x < 33 else smooth((51.5 - x) / 11)
for sgn in (1, -1):
    rows = []
    for x in [14.5, 15.5, 17, 18.5, 20, 22, 24, 26, 29, 32, 35, 38, 41, 43, 45, 47, 48.5, 50, 51, 51.5]:
        k = swell(x); r = []
        for u in np.linspace(0, 1, 19):
            a = math.radians(66 - 134 * u); q = rad(x) + .78 * k * math.sin(pi * u) ** .62 * (1.02 - .12 * u) - .03 * (1 - math.sin(pi * u)); r.append((x, sgn * q * math.cos(a), mid(x) + q * math.sin(a)))
        rows.append(r)
    if sgn > 0: rows = [list(reversed(r)) for r in rows]
    S.loft(rows, 'hull', cap=False, closed=False)
    for x in np.arange(21, 46, 2.4):          # flood holes low on the tanks
        a = math.radians(-58); q = rad(x) + .42 * swell(x); S.box(x, x + .7, sgn * q * math.cos(a) - .12, sgn * q * math.cos(a) + .12, mid(x) + q * math.sin(a) - .05, mid(x) + q * math.sin(a) + .02, 'dark')

# ---- box keel, screws, planes, twin rudders ----
S.loft([[(x, .42, -4.2), (x, .34, z), (x, -.34, z), (x, -.42, -4.2)] for x, z in ((14, -4.2), (15.6, -4.66), (17, -4.74), (54, -4.74), (56, -4.66), (59, -4.2))], 'hull')
def screw(c, sgn, R):
    c = np.array(c, float); S.lathe(c - [.32, 0, 0], [(.02, 0), (.12, .1), (.17, .32), (.15, .62)], 'brass', 16, (1, 0, 0))
    for k in range(3):
        rows = []
        for r, ch, pit in ((.14, .24, 1.0), (.34, .42, .85), (.6, .54, .62), (.8, .46, .48), (.94, .28, .42), (1.0, .05, .4)):
            row = []
            for u in np.linspace(-.5, .5, 7):
                w = u * ch * R; a = k * 2 * pi / 3 + sgn * (w * math.cos(pit)) / (r * R) + sgn * .25 * r; row.append((c[0] + w * math.sin(pit) + .02, c[1] + r * R * math.cos(a), c[2] + r * R * math.sin(a)))
            rows.append(row)
        S.loft(rows, 'brass', cap=False, closed=False); S.loft([[(p[0] - .02, p[1], p[2]) for p in reversed(r)] for r in rows], 'brass', cap=False, closed=False)
for sgn in (1, -1):
    c = (5.6, sgn * 1.32, -2.05)
    S.rod((15, sgn * 1.1, -2.6), (5.8, sgn * 1.32, -2.05), .11, 'metal', seg=12); S.lathe((6.6, sgn * 1.31, -2.1), [(.13, 0), (.19, .1), (.19, .7), (.13, .8)], 'hull', 14, (1, 0, 0))
    S.rod((7.0, sgn * 1.3, -2.1), (7.8, sgn * .35, -1.2), .08, 'hull'); S.rod((7.0, sgn * 1.3, -2.1), (7.8, sgn * .3, -2.0), .08, 'hull')
    S.part('screw_' + ('s' if sgn > 0 else 'p'), c); screw(c, sgn, .62); S.part('body')
    S.part('rudder_' + ('s' if sgn > 0 else 'p'), (3.3, sgn * 1.05, -1.9))
    prof = [(3.75, -.95), (3.8, -2.0), (3.65, -2.95), (3.0, -3.1), (2.3, -2.85), (1.95, -2.0), (2.1, -1.2), (2.6, -.95)]; n = len(prof)
    S.add([(x, sgn * 1.05 + s * .05, z) for s in (1, -1) for x, z in prof], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], 'hull', False, solid=True)
    S.rod((3.3, sgn * 1.05, -1.0), (3.3, sgn * 1.05, -.55), .07, 'metal'); S.part('body')
    S.rod((3.3, sgn * 1.05, -.6), (4.2, 0, -.5), .09, 'hull'); S.rod((8.5, sgn * 1.1, -1.05), (4.4, sgn * 2.15, -1.95), .05, 'hull', seg=6)
S.part('after_planes', (4.6, 0, -1.95)); S.rod((4.6, -2.1, -1.95), (4.6, 2.1, -1.95), .08, 'hull')
for sgn in (1, -1): S.foil([(5.0, sgn * .2, -1.95), (3.95, sgn * .2, -1.95)], [(4.9, sgn * 2.25, -1.95), (4.05, sgn * 2.25, -1.95)], .08, .04, 'hull')
S.part('body')
S.lathe((2.7, 0, -.72), [(.24, 0), (.31, .06), (.34, 1.6), (.36, 3)], 'hull', 20, (1, 0, -.1)); S.lathe((2.69, 0, -.72), [(.26, 0), (.001, .001)], 'dark', 18, (1, 0, -.1), False)
for sgn in (1, -1):          # fore planes, low down, with their guards
    y = low(58.4)
    S.part('fore_plane_' + ('s' if sgn > 0 else 'p'), (58.4, sgn * y, -2.75))
    S.foil([(59.0, sgn * (y - .18), -2.75), (57.7, sgn * (y - .18), -2.75)], [(58.85, sgn * (y + 1.15), -2.75), (57.85, sgn * (y + 1.15), -2.75)], .09, .04, 'hull'); S.part('body')
    S.pipe([(60.8, sgn * (low(60.8) - .05), -2.7), (59.3, sgn * (y + 1.2), -2.75), (57.5, sgn * (y + 1.25), -2.75)], .05, 'hull', 6)
    for z, x in ((-1.55, 62.4), (-2.5, 61.7)):       # bow doors, shut flush
        o = [(x + .95 * math.cos(a), sgn * (bow_half(x + .95 * math.cos(a), z + .3 * math.sin(a)) + .012), z + .3 * math.sin(a)) for a in np.linspace(0, 2 * pi, 22, endpoint=False)]
        S.pipe([(lean(a, c), b, c) for a, b, c in o + [o[0]]], .016, 'dark', 4)

# ---- casing: tall flat sides full of flood holes ----
cx = [.4, 1, 2, 3.5, 5, 7, 9, 11, 13, 15, 17, 20, 23, 26, 28, 30, 33, 36, 38, 40.5, 43, 46, 49, 51]
def cas(x):
    w, t = cw(x), ctop(x); b = max(mid(x) + rad(x) * .80, -.4) if x < 14 else -.15
    r = [(x, w + .22, b), (x, w + .13, b + (t - b) * .42), (x, w + .05, t - .16), (x, w + .02, t - .05), (x, w - .06, t)]; return r + [(x, -p, c) for _, p, c in reversed(r)]
S.loft([cas(x) for x in cx], 'casing')
def side(x, z):
    if x > 51: return bow_half(x, z)
    b = -.15; t = ctop(x); return interp(z, [b, b + (t - b) * .42, t - .16], [cw(x) + .22, cw(x) + .13, cw(x) + .05])
def slot(x, z, a, h, sgn, r=.028):
    xs2 = (lean(x, z), lean(x + a, z)); S.loft([[(xs2[i], sgn * (side(x + a * i, z + d) + e), z + d) for d, e in ((-h / 2, -.02), (-h / 2, r), (h / 2, r), (h / 2, -.02))] for i in (0, 1)], 'dark')
for sgn in (1, -1):
    for x in np.arange(10.5, 50.5, .56):                      # two long rows of oval holes
        slot(x, ctop(x) - .42, .27, .115, sgn, .012)
        if not 30 < x < 39: slot(x, ctop(x) - .74, .27, .115, sgn, .012)
    for x in np.arange(51.5, 63.5, .60): slot(x, ctop(x) - .52, .27, .115, sgn, .012); slot(x, ctop(x) - .88, .27, .115, sgn, .012)
    for x in np.arange(18, 48, 2.2): slot(x, .16, .9, .13, sgn, .012)
def strip(x0, x1, y0, y1, mat, lift=.012, n=1):
    S.loft([[(x, y1, ctop(x) + lift), (x, y0, ctop(x) + lift)] for x in np.linspace(x0, x1, n + 1)], mat, cap=False, closed=False)
def dw(x): return max(cw(x) - .14, .02)
dx = [3, 5, 7, 9, 11, 14, 17, 20, 23, 26, 28, 30, 33, 36, 38, 40.5, 43, 46, 49, 52, 55, 58, 61, 63.5, 65]     # planked deck
S.loft([[(x, dw(x), ctop(x) + .012), (x, -dw(x), ctop(x) + .012)] for x in dx], 'deck', cap=False, closed=False)
for y in np.arange(-1.3, 1.31, .26):
    run = [x for x in np.arange(5, 64, .5) if dw(x) > abs(y) + .03 and not 30.2 < x < 38]
    seg = []
    for x in run + [999]:
        if seg and x - seg[-1] > .6:
            if len(seg) > 2: S.loft([[(q, y + .012, ctop(q) + .02), (q, y - .012, ctop(q) + .02)] for q in seg[::4] + ([seg[-1]] if seg[-1] != seg[::4][-1] else [])], 'dark', cap=False, closed=False)
            seg = []
        seg.append(x)
def grating(x, y, a=1.0, b=.6):
    strip(x, x + a, y - b / 2, y + b / 2, 'dark', .024)
    for d in np.arange(.06, a, .12): S.box(x + d - .015, x + d + .015, y - b / 2, y + b / 2, ctop(x) + .025, ctop(x) + .045, 'metal')
for x, y in ((13, 0), (19, .5), (24, -.5), (28.2, .7), (28.2, -.7), (44.5, .6), (47, -.5), (53, 0), (58.5, 0)): grating(x, y)
for x in (17.2, 26.4, 43.0, 50.8):
    S.lathe((x, 0, ctop(x) - .03), [(.40, 0), (.40, .09), (.34, .13), (.05, .15)], 'casing', 24); S.rod((x - .2, 0, ctop(x) + .13), (x + .2, 0, ctop(x) + .13), .02, 'metal')
for x in (8.5, 21.5, 47.6, 60.8):
    for y in (-.5, .5): S.lathe((x, y * min(1, dw(x) / .75), ctop(x)), [(.09, 0), (.075, .28), (.11, .32), (.11, .38)], 'metal', 10)
S.lathe((56.4, 0, ctop(56.4)), [(.26, 0), (.2, .06), (.15, .28), (.22, .4), (.22, .46), (.05, .48)], 'metal', 18)
S.lathe((62.6, 0, ctop(62.6)), [(.16, 0), (.12, .08), (.10, .42), (.25, .5), (.25, .62), (.1, .66)], 'metal', 16)       # listening gear
S.pipe([(20.8 + .75 * math.cos(a), 0, ctop(21) + .62 * math.sin(a)) for a in np.linspace(0, pi, 9)], .03, 'metal', 6)
x = 61.2; y = bow_half(x, .55) + .05; S.rod((x - .6, y, .75), (x + .35, y - .03, .75), .055, 'metal'); S.rod((x + .35, y - .02, .35), (x + .35, y - .02, 1.12), .08, 'metal')     # anchor

# ---- conning tower ----
F = 3.72
def btop(x): return interp(x, [32.6, 33.4, 34.6, 36, 37.6], [4.55, 4.80, 4.96, 5.04, 5.10])
foot = rounded(32.2, 38.3, 1.34, 1.9, 1.6); br = rounded(32.6, 37.7, 1.18, 1.7, 1.3)
S.prism(foot, 1.3, 1.62, 'paint', inset=.02); S.prism(br, 1.5, F, 'paint', top='wood'); S.wall(br, F - .02, [btop(x) for x, y in br], 'paint', .06)
def lip(z, out, h):          # the spray collar half way up and the wind collar at the top
    fr = sorted([(x, y) for x, y in br if x > 34.2], key=lambda p: math.atan2(p[1], p[0] - 34.0)); e = lambda x, y, k: (35.6 + (x - 35.6) * (1 + k), y * (1 + k))
    def zz(x): return z if z else btop(x)
    a = [[(x, y, zz(x) - h), (*e(x, y, out * .7), zz(x) - h * .45), (*e(x, y, out), zz(x) + .03)] for x, y in fr]; b = [[(*e(x, y, out), zz(x) + .03), (*e(x, y, out * .7), zz(x) - h * .55), (x, y, zz(x) - h * 1.1)] for x, y in fr]
    S.loft(a, 'paint', cap=False, closed=False); S.loft(b, 'paint', cap=False, closed=False)
lip(0, .17, .26); lip(3.55, .14, .24)
for sgn in (1, -1):
    S.ladder((33.4, sgn * 1.24, 1.5), (33.4, sgn * 1.20, 4.7)); S.box(36.0, 36.35, sgn * 1.13 - .1, sgn * 1.13 + .1, 4.3, 4.6, 'red' if sgn < 0 else 'green')
    for x in np.arange(33.2, 36.8, .6): S.box(x, x + .34, sgn * 1.17 - .03, sgn * 1.17 + .035, 1.78, 1.92, 'dark')
    S.rod((34.6, sgn * 1.21, 1.7), (34.6, sgn * 1.21, 4.8), .035, 'paint', seg=6)
S.lathe((35.9, .0, F), [(.16, 0), (.12, .1), (.10, .95), (.16, 1.0), (.16, 1.12), (.08, 1.16)], 'metal', 16)       # torpedo aiming post
S.rod((35.75, -.18, F + 1.22), (36.05, -.18, F + 1.22), .05, 'metal'); S.rod((35.75, .18, F + 1.22), (36.05, .18, F + 1.22), .05, 'metal')
S.lathe((36.8, 0, F - .02), [(.36, 0), (.36, .07), (.28, .1)], 'metal', 20); S.lathe((36.6, .62, F), [(.05, 0), (.05, 1.1), (.12, 1.24), (.12, 1.26)], 'brass', 12)
for x, r in ((35.0, .27), (33.9, .24)): S.lathe((x, 0, F - .1), [(r + .05, 0), (r + .03, .3), (r, .5), (r - .02, 1.72), (r + .02, 1.74), (r + .02, 1.88), (r - .07, 1.92)], 'paint', 22)
for name, x, r, t, z in (('periscope_fwd', 35.0, .10, .075, .2), ('periscope_aft', 33.9, .10, .04, .3)):
    S.part(name, (x, 0, 5.4)); S.lathe((x, 0, z), [(r, 0), (r, 4.9), (t, 5.25), (t, 5.5), (t + .015, 5.52), (t + .015, 5.64), (t * .6, 5.68)], 'metal', 18); S.lathe((x + t + .004, 0, z + 5.42), [(t * .62, 0), (t * .6, .012), (.001, .013)], 'glass', 12, (1, 0, 0), False); S.part('body')
S.part('mast', (36.9, .85, 5.0)); S.rod((36.9, .85, 3.2), (36.9, .85, 5.3), .04, 'metal')
for a0 in np.linspace(0, 2 * pi, 20, endpoint=False):
    p = lambda a: (36.9 + .27 * math.cos(a), .85, 5.55 + .27 * math.sin(a)); S.rod(p(a0), p(a0 + pi / 10), .022, 'metal', seg=6, caps=False)
S.part('body')
# platform abaft the bridge with the 20 mm gun
G = 3.55; plat = rounded(29.7, 33.4, 1.30, .3, 1.4)
S.deck(plat, G, 'deck', .08, 'paint')
S.loft([[(x, w, z), (x + .25, w * .7, z), (x + .25, -w * .7, z), (x, -w, z)][::-1] for x, w, z in ((32.0, .55, 1.4), (31.6, .7, 2.4), (30.8, .95, 3.48))], 'paint')
for sgn in (1, -1): S.rod((30.6, sgn * .8, 1.4), (30.5, sgn * 1.0, 3.5), .05, 'paint'); S.rod((30.6, sgn * .8, 1.4), (32.4, sgn * .9, 3.5), .035, 'paint')
S.rail([(x, y, G) for x, y in sorted([(x, y) for x, y in plat if x < 32.8], key=lambda p: math.atan2(p[1], 32.0 - p[0]))], 'rail', h=1.02, step=.7)
S.part('gun_aa', (31.0, 0, G)); S.gun_aa(31.0, 0, G, barrels=1, ln=1.35, elev=14, face=-1); S.part('body')

# ---- 88 mm gun on the casing ----
gx = 41.0; D = ctop(gx)
S.lathe((gx, 0, D - .02), [(.85, 0), (.85, .06), (.55, .1), (.46, .25)], 'metal', 24)
S.part('gun_fore', (gx, 0, D + .2)); S.lathe((gx, 0, D + .2), [(.46, 0), (.42, .4), (.30, .62)], 'gun', 20); c = np.array([gx, 0, D + 1.12]); d = np.array([math.cos(.05), 0, math.sin(.05)])
for y in (-.3, .3): S.box(gx - .4, gx + .3, y - .05, y + .05, D + .7, D + 1.24, 'gun', slope_f=.2, slope_a=.15)
S.lathe(c - d * .95, [(.09, 0), (.2, .04), (.2, .55), (.17, .6), (.17, 1.45), (.115, 1.55), (.10, 2.5), (.075, 3.75), (.095, 3.8), (.095, 3.94), (.05, 3.945)], 'gun', 22, d); S.lathe(c + d * 3.0, [(.046, 0), (.001, .001)], 'dark', 14, d, False)
S.rod(c + d * -.2 + [0, 0, .24], c + d * .95 + [0, 0, .24], .08, 'gun', seg=12)
for y in (-.55, .55):
    S.pipe([(gx - .7, y * 1.15, D + 1.35), (gx - .75, y, D + .85), (gx - .3, y * .8, D + .7)], .03, 'metal', 6); S.lathe((gx - .1, y * .85, D + 1.05), [(.13, 0), (.13, .03)], 'metal', 14, (0, 1 if y > 0 else -1, 0))
S.part('body')
# ---- jumping wires, one forward and two aft ----
S.wire((36.9, 0, 5.02), (65.3, 0, 2.7), .3); S.rod((65.3, 0, 2.2), (65.3, 0, 2.75), .05, 'metal')
for s in (1, -1): S.wire((32.9, s * .7, 4.6), (6.4, s * .3, 1.0), .3); S.rod((6.4, s * .3, .7), (6.4, s * .3, 1.05), .04, 'metal')
S.part('watch', (35, 0, F)); S.crew(36.75, .5, F, .25, 'look', 'leather'); S.crew(36.3, -.75, F, -.5, 'look', 'leather'); S.crew(33.35, .55, F, 2.4, 'look', 'oilskin'); S.crew(33.35, -.6, F, -2.5, 'look', 'leather'); S.part('body')
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
