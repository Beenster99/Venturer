"""Orsa-class torpedo boat (Pegaso, Procione, Orione, Orsa) as in 1942. Traced from the published profile and plan:
stations are metres from the stern, 89.3 m overall."""
from shiplib import *
S = Ship('orsa', 89.3); L = 89.3
BREAK = 52.2     # the forecastle deck ends here

def main_deck(x): return interp(x, [0, 20, 52, 70, 89.3], [2.35, 2.1, 2.25, 2.5, 3.0])
def fc_deck(x): return interp(x, [50, 60, 70, 78, 84, 89.3], [4.72, 4.75, 4.88, 5.15, 5.45, 5.8])
def keel(x): return interp(x, [0, 2, 8, 16, 60, 84, 87, 89.3], [-.3, -.5, -1.7, -2.9, -3.1, -3.05, -2.6, -1.2])

def half(x, z):
    """Half breadth of the hull at a station and height."""
    zk = keel(x); up = min(max((z + 3.1) / 8.0, 0), 1)
    stem = interp(z, [-3.1, -2.4, 0, 3, 5.8], [84.5, 86.4, 87.5, 88.35, 89.3]); tail = interp(z, [-3, -.5, 0, 2.4], [9, 1.2, .5, -.15])
    mid = 43.0
    if x > mid:
        t = (x - mid) / (stem - mid); p = 1.75 + 1.3 * up + .5 * max(z, 0) / 5; f = 1 - max(t, 0) ** p if t < 1 else 0
    else:
        t = (mid - x) / (mid - tail); p = 2.2 + 1.9 * up; f = 1 - .62 * max(t, 0) ** p if t < .93 else (1 - .62 * .93 ** p) * max(1 - ((t - .93) / .07) ** 2, 0) ** .5
    bm = 4.72 + .13 * smooth(z / 3)
    if z < 0:
        d = (z - zk) / max(-zk, .1); r = 0 if d <= 0 else min(1, (1 - (1 - min(d / .75, 1)) ** 2.3) ** .62)
        f *= r
    return max(bm * f, 0.0)

def stem(z): return interp(z, [-3.1, -2.4, 0, 3, 5.8], [84.5, 86.4, 87.5, 88.35, 89.3])
def tail(z): return interp(z, [-3, -.5, 0, 2.4], [9, 1.2, .5, -.15])
def lean(x, z):
    """Slide the end stations along so the last one lies on the stem or the stern."""
    if x > 78: return 78 + (x - 78) * (stem(z) - 78) / 11.3
    if x < 9.5: return 9.5 - (9.5 - x) * (9.5 - tail(z)) / 9.65
    return x
ZS = np.array([0, .04, .1, .18, .28, .4, .52, .64, .76, .88, 1.0])
def hull(xs, top, mat='hull'):
    for sgn in (1, -1):
        rows = []
        for x0 in xs:
            zk, zt = keel(x0), top(x0); r = []
            for u in ZS:
                z = zk + (0 - zk) * u; x = lean(x0, z); r.append((x, sgn * half(x, z), z))
            for u in np.linspace(0, 1, 9)[1:]:
                z = zt * u; x = lean(x0, z); r.append((x, sgn * half(x, z), z))
            rows.append(r)
        if sgn < 0: rows = [list(reversed(r)) for r in rows]
        S.loft(rows, mat, cap=False, closed=False)

def stem_stern():
    pass

aft = [-.15, 0, .2, .5, .9, 1.4, 2.2, 3.5, 5] + list(np.arange(7, 52, 2.0)) + [BREAK]
fwd = [BREAK] + list(np.arange(54, 84, 1.6)) + [84, 85, 86, 86.8, 87.4, 87.9, 88.4, 88.8, 89.1, 89.3]
hull(aft, main_deck); hull(fwd, fc_deck)
# decks
def deck_strip(xs, top, mat, camber=.12):
    rows = []
    for x in xs:
        b = max(half(x, top(x)) - .02, 0.001); rows.append([(x, b * s, top(x) + camber * (1 - s * s) * min(b / 4, 1)) for s in np.linspace(1, -1, 9)])
    S.loft(rows, mat, cap=False, closed=False)
deck_strip(aft, main_deck, 'deck'); deck_strip(fwd, fc_deck, 'deck')
# curved cut-down where the forecastle side drops to the main deck
for sgn in (1, -1):
    b = half(BREAK, 3.5); r = []
    for k in range(9):
        a = k / 8 * math.pi / 2; r.append((BREAK - 3.3 * (1 - math.cos(a)) if False else BREAK - 3.4 * math.sin(a), sgn * (half(BREAK - 3.4 * math.sin(a), 3.5) - .0), main_deck(BREAK) + (fc_deck(BREAK) - main_deck(BREAK)) * (1 - math.sin(a)) ** 1.0 * (1 - .0)))
    poly = [(BREAK, sgn * b, main_deck(BREAK))] + r
    S.add(poly, [tuple(range(len(poly)))], 'hull', False); S.add([(p[0], p[1] - sgn * .04, p[2]) for p in poly], [tuple(reversed(range(len(poly))))], 'paint', False)
S.add([(BREAK, half(BREAK, z) * s, z) for z, s in ((main_deck(BREAK), 1), (fc_deck(BREAK), 1), (fc_deck(BREAK), -1), (main_deck(BREAK), -1))], [(0, 1, 2, 3)], 'paint', False)
for y in (-2.6, 2.6):
    S.box(BREAK - .06, BREAK, y - .35, y + .35, 2.5, 4.25, 'trim')
# rubbing strake and scuttles
for sgn in (1, -1):
    S.pipe([(x, sgn * (half(x, 2.6) + .03), 2.62) for x in np.linspace(56, 84, 18)], .05, 'hull', 5)
    for x in list(np.arange(55, 82, 1.75)):
        S.porthole(x, sgn * half(x, 3.75), 3.75, sgn, nx=(half(x, 3.75) - half(x + .5, 3.75)) * 2)
    for x in list(np.arange(60, 79, 1.75)): S.porthole(x, sgn * half(x, 1.75), 1.75, sgn, nx=(half(x, 1.75) - half(x + .5, 1.75)) * 2)
    for x in np.arange(6, 26, 1.9): S.porthole(x, sgn * half(x, 1.25), 1.25, sgn)
    # anchor in its hawse, bow
    x = 85.9; y = half(x, 4.4); S.lathe((x, sgn * (y - .12), 4.4), [(.42, 0), (.5, .16), (.34, .2)], 'hull', 14, (.25, sgn, -.1))
    S.rod((x + .1, sgn * (y + .12), 4.35), (x - .25, sgn * (half(x - .25, 3.4) + .16), 3.5), .09, 'dark')
    for d in (-1, 1): S.rod((x - .25, sgn * (y - .1), 3.55), (x - .25 + d * .55, sgn * (y - .02), 3.95), .1, 'dark', r1=.04)
    # shaft, bracket, screw, bilge keel
    S.rod((15, sgn * 1.7, -2.2), (5.2, sgn * 1.75, -2.35), .16, 'hull'); S.rod((6, sgn * 1.75, -2.3), (6, sgn * .6, -1.2), .1, 'hull')
    S.lathe((4.6, sgn * 1.75, -2.36), [(.02, 0), (.2, .15), (.24, .6)], 'brass', 12, (1, 0, 0))
    for k in range(3):
        a = k * 2.094; c = np.array([4.95, sgn * 1.75, -2.36]); R = lambda r, w, dx: c + np.array([dx, r * math.cos(a) - w * math.sin(a), r * math.sin(a) + w * math.cos(a)])
        S.add([R(.2, -.12, -.1), R(.7, -.38, -.22), R(1.15, -.1, -.1), R(1.12, .15, .1), R(.7, .34, .2), R(.2, .12, .1)], [(0, 1, 2, 3, 4, 5), (5, 4, 3, 2, 1, 0)], 'brass', False)
S.box(1.5, 3.3, -.09, .09, -2.7, -.4, 'hull')

# ---- after deckhouse, one level up, with the gun platform ----
H = 4.95
def house(z0, z1):
    o = [(15.2, -1.9), (18.6, -1.9), (19.2, -1.55), (44.2, -1.55), (44.2, 1.55), (19.2, 1.55), (18.6, 1.9), (15.2, 1.9)]
    S.prism(o, z0, z1, 'paint', top='deck')
house(2.0, H - .12)
circ = lambda cx, r, n=28, a0=0, a1=2 * math.pi: [(cx + r * math.cos(a), r * math.sin(a)) for a in np.linspace(a0, a1, n, endpoint=False)]
S.deck(circ(16.6, 3.05), H, 'deck', .14, 'paint')
S.deck([(17.5, -2.05), (24.6, -2.05), (24.6, 2.05), (17.5, 2.05)], H, 'deck', .14, 'paint')
S.deck([(24.6, -1.75), (28.9, -1.75), (28.9, 1.75), (24.6, 1.75)], H, 'deck', .12, 'paint')
S.deck(circ(30.6, 1.95), H + .02, 'deck', .14, 'paint')
S.deck([(32.2, -1.7), (44.4, -1.7), (44.4, 1.7), (32.2, 1.7)], H, 'deck', .12, 'paint')
for a in np.linspace(-2.4, 2.4, 9):
    p = (16.6 - 2.85 * math.cos(a), 2.85 * math.sin(a)); S.rod((*p, 2.2), (*p, H - .1), .05, 'paint', seg=6)
S.rail([(16.6 - 2.95 * math.cos(a), 2.95 * math.sin(a), H) for a in np.linspace(-2.3, 2.3, 15)])
for s in (1, -1):
    S.rail([(24.7, s * 1.7, H), (28.7, s * 1.7, H)]); S.rail([(32.5, s * 1.65, H), (44.2, s * 1.65, H)])
    S.rail([(18.7, s * 2.0, H), (24.5, s * 2.0, H)])
    for x in (21, 26.5, 34.5, 42.6): S.door(x, s * (1.55), 2.12, s)
    for x in (23.3, 24.6, 29, 37, 40): S.porthole(x, s * 1.55, 3.9, s)
    S.ladder((25.3, s * 1.95, 2.1), (25.3, s * 1.8, H))
    # ready-use lockers, vents, life rafts on the house side
    for x in (28, 35.6): S.box(x, x + 1.1, s * 1.62 if s > 0 else -2.1, s * 2.1 if s > 0 else -1.62, 2.12, 3.0, 'paint')
    S.raft(36.8, s * 1.75, H + .95, tilt=s * 1.25)
for x, r in ((33.4, .28), (38.4, .3), (41.6, .25)):
    S.lathe((x, 0, H), [(r, 0), (r, .7), (r * 1.7, .75), (r * 1.8, .95), (r * 1.2, 1.05)], 'paint', 16)
for x in (34.6, 36, 39.6):
    S.box(x, x + 1.0, -.5, .5, H, H + .28, 'paint')
S.box(26, 27.4, -.55, .55, H, H + .5, 'paint', .06)
S.gun_aa(30.6, 0, H, face=-1); S.lathe((30.6, 0, H), [(1.75, 0), (1.75, .75), (1.7, .75), (1.7, 0)], 'paint', 24, cap=False)
S.gun_aa(43.3, 0, H, face=1)

# ---- midships gap: boiler room casing, boats ----
S.box(44.4, 48.4, -1.4, 1.4, 2.1, 4.1, 'paint', .1)
for x in (45.5, 47.2):
    S.cowl(x, .7, 4.05, .8, .33); S.cowl(x, -.7, 4.05, .8, .33)
for s in (1, -1):
    S.boat(47.7, s * 3.55, 3.15, 6.6, 1.9); S.davits(47.7, s * 3.5, 2.25, s, 6.6, 3.3)
    for d in (-1.6, 1.6): S.box(47.7 + d - .1, 47.7 + d + .1, s * 3.55 - .6, s * 3.55 + .6, 2.2, 3.2, 'paint')
    S.boat(55.2, s * 3.75, 4.95, 4.6, 1.6)
S.deck([(48.2, -1.5), (52.4, -2.3), (52.4, 2.3), (48.2, 1.5)], 4.75, 'deck', .12, 'paint')
S.box(48.3, 52.2, -1.45, 1.45, 2.1, 4.65, 'paint')

# ---- funnel: one raked trunk with a sloping black cap ----
def fun(z, g=0.0):
    t = (z - 4.7) / 5.6; c = 50.35 - .55 * t; a = 1.78 + g; b = 1.05 + g
    return [(c + a * math.cos(k) , b * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 30, endpoint=False)]
rings = [[(x, y, z) for x, y in fun(z, g)] for z, g in ((4.7, .22), (4.95, .05), (6, 0), (8.2, 0))]
top = [(x, y, 9.0 + (x - 48.0) * .30) for x, y in fun(9.6)]
S.loft(rings + [top], 'funnel', cap=False)
cap = [[(x, y, 9.0 + (x - 48.0) * .30 + h) for x, y in fun(9.6, g)] for g, h in ((.0, 0), (.16, .02), (.18, .4), (.10, .62), (-.02, .66), (-.1, .5), (-.12, -.6))]
S.loft(cap, 'soot', cap=False); S.add(cap[-1], [tuple(range(30))], 'dark', False)
S.pipe([(48.4, 0, 5), (48.0, 0, 9.4), (47.95, 0, 10.0)], .09, 'paint'); S.pipe([(52.25, .35, 5), (51.8, .35, 11.3)], .08, 'paint'); S.lathe((51.83, .35, 10.6), [(.12, 0), (.16, .2), (.1, .35)], 'brass', 10)
for z in (6.4, 8.3):
    S.loft([[(x, y, z + h) for x, y in fun(z, g)] for g, h in ((0, 0), (.045, .02), (.045, .1), (0, .12))], 'funnel', cap=False)

# ---- bridge ----
D = 4.8
low = [(53.0, -1.7), (58.5, -2.25), (61.2, -2.1), (62.7, -1.1), (63.1, 0), (62.7, 1.1), (61.2, 2.1), (58.5, 2.25), (53.0, 1.7)]
S.prism(low, D - .1, 7.15, 'paint', top='deck')
mid = [(54.4, -1.75), (59, -2.2), (61.4, -2.0), (62.8, -1.0), (63.15, 0), (62.8, 1.0), (61.4, 2.0), (59, 2.2), (54.4, 1.75)]
S.deck([(x + (.35 if x > 60 else -.25), y * 1.16) for x, y in mid], 7.25, 'deck', .12, 'paint')
S.prism(mid, 7.25, 9.3, 'paint', top='deck')
wing = [(59.4, -4.25), (61.0, -4.25), (61.6, -2.4), (63.4, -1.2), (63.9, 0), (63.4, 1.2), (61.6, 2.4), (61.0, 4.25), (59.4, 4.25), (58.6, 2.4), (55.0, 1.95), (55.0, -1.95), (58.6, -2.4)]
S.deck(wing, 9.4, 'deck', .12, 'paint')
S.prism(wing, 9.4, 10.35, 'paint', cap=False); S.prism([(59.4 + (x - 59.4) * .985, y * .985) for x, y in wing][::-1], 9.4, 10.35, 'paint', cap=False)
S.add([(x, y, 10.35) for x, y in wing] + [(59.4 + (x - 59.4) * .985, y * .985, 10.35) for x, y in wing], [(i, (i + 1) % 13, 13 + (i + 1) % 13, 13 + i) for i in range(13)] + [(13 + i, 13 + (i + 1) % 13, (i + 1) % 13, i) for i in range(13)], 'paint', False)
# wheelhouse windows right round the front
def windows(poly, z0, z1, n0, n1, wd=.52, gap=.17):
    for i in range(n0, n1):
        a, b = np.array(poly[i], float), np.array(poly[i + 1], float); d = b - a; ln = np.linalg.norm(d); d /= ln; nrm = np.array([d[1], -d[0]])
        if np.dot(nrm, (a + b) / 2 - [58, 0]) < 0: nrm = -nrm
        k = int((ln + gap) / (wd + gap)); st = (ln - k * wd - (k - 1) * gap) / 2
        for j in range(k):
            p = a + d * (st + j * (wd + gap)) + nrm * .012; q = p + d * wd
            S.add([(*p, z0), (*q, z0), (*q, z1), (*p, z1)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'glass', False)
            f = nrm * .02
            for (u, za), (w, zb) in (((p, z0), (q, z0)), ((p, z1), (q, z1)), ((p, z0), (p, z1)), ((q, z0), (q, z1))): S.rod((*(u + f), za), (*(w + f), zb), .025, 'trim', seg=4)
windows(mid, 8.25, 8.9, 1, 7)
for s in (1, -1):
    for x in (54.6, 56.2, 60): S.porthole(x, s * interp(x, [53, 58.5, 61.2], [1.7, 2.25, 2.1]), 6.2, s)
    S.door(57.3, s * 2.14, D, s)
    S.rod((60.2, s * 4.05, 9.3), (60.0, s * 2.2, 7.4), .06, 'paint'); S.rod((59.6, s * 4.05, 9.3), (59.4, s * 2.2, 7.4), .06, 'paint')
    S.gun_aa(60.3, s * 3.45, 9.4, 1, 1.4, 35)
    # signal lamp, side light, flag locker
    S.lathe((62.0, s * 2.05, 10.35), [(.04, 0), (.04, .35)], 'metal', 8); S.lathe((61.8, s * 2.05, 10.85), [(.17, 0), (.2, .1), (.2, .38), (.17, .4)], 'metal', 14, (1, 0, .1)); S.lathe((62.19, s * 2.05, 10.89), [(.18, 0), (.001, .01)], 'glass', 14, (1, 0, .1), False)
    S.box(58.9, 59.3, s * 2.32 - .1, s * 2.32 + .1, 8.2, 8.6, 'red' if s < 0 else 'green')
    S.box(55.4, 57.2, s * 1.55 - .2, s * 1.55 + .2, 9.4, 10.3, 'wood')
S.box(53.2, 54.9, -1.4, 1.4, 7.15, 8.6, 'paint', .05)
# gunnery director on its tower
S.lathe((58.1, 0, 9.4), [(1.15, 0), (1.15, .9), (1.35, .95), (1.35, 1.1)], 'paint', 24)
S.part('director', (58.1, 0, 10.5)); S.prism([(56.9, -1.05), (58.9, -1.05), (59.4, -.6), (59.4, .6), (58.9, 1.05), (56.9, 1.05)], 10.52, 11.7, 'paint', inset=.08)
S.rod((58.3, -1.75, 11.25), (58.3, 1.75, 11.25), .15, 'paint', seg=12)
for y in (-.5, 0, .5): S.box(59.3, 59.42, y - .13, y + .13, 11.1, 11.35, 'dark')
S.part('body')
# searchlight platform on the mast tower
S.lathe((54.4, 0, 8.6), [(.55, 0), (.4, .3), (.36, 2.6), (.85, 2.9), (.9, 3.0)], 'paint', 16)
S.rail([(54.4 + .85 * math.cos(a), .85 * math.sin(a), 11.6) for a in np.linspace(0, 2 * math.pi, 9)], h=.9, step=.6)
S.part('searchlight', (54.4, 0, 12.4)); S.box(54.3, 54.5, -.62, .62, 11.6, 11.8, 'metal')
for y in (-.58, .58): S.box(54.3, 54.5, y - .04, y + .04, 11.6, 12.45, 'metal')
S.lathe((54.0, 0, 12.4), [(.3, 0), (.5, .15), (.52, .85), (.5, .87)], 'metal', 22, (1, 0, 0)); S.lathe((54.84, 0, 12.4), [(.49, 0), (.001, .02)], 'lamp', 22, (1, 0, 0), False)
S.part('body')

# ---- masts and rigging ----
m0, m1 = np.array([53.4, 0, 7.2]), np.array([51.75, 0, 19.6]); M = lambda z: m0 + (m1 - m0) * (z - 7.2) / 12.4
S.rod(m0, M(15), .19, 'paint', r1=.13, seg=12); S.rod(M(15), m1, .10, 'paint', r1=.05, seg=10)
for s in (1, -1): S.rod((54.9, s * 1.1, 8.5), M(14.2), .1, 'paint', r1=.07, seg=8)
for z in (9.6, 11, 12.4): S.rod((54.9 - (z - 8.5) * .37, -1.1 * (14.2 - z) / 5.7, z), (54.9 - (z - 8.5) * .37, 1.1 * (14.2 - z) / 5.7, z), .04, 'paint', seg=6)
c = M(14.1); S.lathe((c[0], 0, 14.0), [(.2, 0), (.62, .15), (.66, .95), (.6, .95), (.58, .2)], 'paint', 16, cap=False)
y = M(15.8); S.rod((y[0], -2.6, 15.8), (y[0], 2.6, 15.8), .06, 'paint', r1=.06, seg=8); y2 = M(17.4); S.rod((y2[0], -1.4, 17.4), (y2[0], 1.4, 17.4), .04, 'paint', seg=6)
a0, a1 = np.array([22.9, 0, H]), np.array([21.8, 0, 13.5]); S.rod(a0, a1, .13, 'paint', r1=.05, seg=10)
for s in (1, -1): S.rod((24.5, s * 1.2, H), a0 + (a1 - a0) * .55, .06, 'paint', seg=6)
S.rod(a0 + (a1 - a0) * .6, (20.3, 0, 11.6), .05, 'paint', r1=.03, seg=6); S.rod((22.1, -1.5, 11.6), (22.1, 1.5, 11.6), .04, 'paint', seg=6)
W = lambda p, q, r=.012: S.rod(p, q, r, 'wire', seg=3, caps=False)
def sag(p, q, d=.5, n=8):
    p, q = np.array(p, float), np.array(q, float); pts = [p + (q - p) * k / n - [0, 0, d * 4 * (k / n) * (1 - k / n)] for k in range(n + 1)]
    for u, w in zip(pts[:-1], pts[1:]): W(u, w, .01)
for s in (1, -1):
    sag((y[0], s * 2.3, 15.8), (22.1, s * 1.3, 11.6), .9); sag((y[0], s * 1.2, 15.8), (22.1, s * .7, 11.6), .9)
    W(M(17.5), (50.6, s * 2.4, 4.8)); W(M(17.2), (56.4, s * 2.0, 9.4)); W(a1, (24.6, s * 1.9, H)); W(a1, (19.4, s * 1.9, H))
    for k in range(4): W((y[0], s * (1.0 + .4 * k), 15.8), (55.6 + .3 * k, s * 1.6, 10.3), .007)
W(m1, (88.6, 0, 6.9)); W(a1, (.3, 0, 4.2))

# ---- 100 mm guns with their open-backed shields ----
def gun100(name, x, z, face, el=4):
    S.lathe((x, 0, z), [(1.05, 0), (1.05, .12), (.8, .2), (.75, .7)], 'gun', 24)
    S.part(name, (x, 0, z + .6))
    prof = [(1.45, .25), (1.55, .9), (1.15, 1.75), (.2, 2.12), (-1.25, 2.12)]    # forward, up
    w = [1.05, 1.15, 1.1, 1.0, 1.0]
    for s in (1, -1):
        rows = [(x + face * p[0], s * w[i], z + p[1]) for i, p in enumerate(prof)]; S.add(rows + [(x - face * 1.25, s * 1.0, z + .35)], [tuple(range(6)), tuple(reversed(range(6)))], 'paint', False)
    for i in range(4):
        q = [(x + face * prof[i][0], -w[i], z + prof[i][1]), (x + face * prof[i][0], w[i], z + prof[i][1]), (x + face * prof[i + 1][0], w[i + 1], z + prof[i + 1][1]), (x + face * prof[i + 1][0], -w[i + 1], z + prof[i + 1][1])]
        S.add(q, [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
    e = math.radians(el); d = np.array([face * math.cos(e), 0, math.sin(e)]); c = np.array([x, 0, z + 1.3])
    S.lathe(c - d * 1.1, [(.2, 0), (.27, .05), (.27, .9), (.2, 1.0), (.2, 2.1), (.14, 2.3), (.125, 3.2), (.088, 5.0), (.105, 5.05), (.105, 5.25), (.06, 5.26)], 'gun', 16, d)
    S.box(x - .5, x + .4, -.55, -.38, z + .6, z + 1.5, 'gun'); S.box(x - .5, x + .4, .38, .55, z + .6, z + 1.5, 'gun'); S.rod(c + [0, 0, .32], c + d * 1.3 + [0, 0, .32], .09, 'gun')
    S.part('body')
gun100('gun_fore', 68.5, 4.9, 1); gun100('gun_aft', 16.6, H, -1)
# breakwater, windlass, chains, bollards, hatches
for s in (1, -1):
    pts = [(73.4 - .22 * t * t * 4, s * t * 3.7, fc_deck(72.5) + .05) for t in np.linspace(0, 1, 6)]
    for a, b in zip(pts[:-1], pts[1:]):
        v = [a, b, (b[0] + .25, b[1], b[2] + .75), (a[0] + .25, a[1], a[2] + .75)]; S.add(v, [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
    S.lathe((81.2, s * .8, fc_deck(81.2) + .08), [(.42, 0), (.42, .1), (.26, .2), (.24, .55), (.36, .68), (.3, .75)], 'metal', 16)
    S.pipe([(81.4, s * .95, 5.55), (83.5, s * 1.1, 5.65), (85.4, s * 1.25, 5.62)], .07, 'dark', 6)
    for x in (76.5, 84.6, 58.6): S.bollards(x, s * (half(x, fc_deck(x)) - .45), fc_deck(x) + .05)
    for x in (4.5, 12, 33, 43): S.bollards(x, s * (half(x, main_deck(x)) - .4), main_deck(x) + .03)
    S.rail([(x, s * (half(x, fc_deck(x)) - .1), fc_deck(x) + .02) for x in (52.6, 56, 60, 64, 68, 72, 76, 80, 84, 87, 88.7)])
    S.rail([(x, s * (half(x, main_deck(x)) - .1), main_deck(x) + .02) for x in (2.2, 5, 9, 14, 19, 24, 29, 34)]); S.rail([(x, s * (half(x, main_deck(x)) - .1), main_deck(x) + .02) for x in (44.2, 47, 49.4)])
for x, y in ((75.2, 0), (78.4, 0), (65.5, 1.6), (65.5, -1.6), (10.5, 0), (7.4, 0)):
    z = (fc_deck if x > 52 else main_deck)(x) + .1; S.box(x - .55, x + .55, y - .5, y + .5, z, z + .32, 'paint', .04)
S.cowl(66.0, 0, 4.85, .7, .22); S.cowl(12.8, .9, 2.2, .8, .22); S.cowl(12.8, -.9, 2.2, .8, .22)
S.rod((88.7, 0, 5.7), (89.0, 0, 8.3), .035, 'paint'); S.rod((.4, 0, 2.4), (-.9, 0, 6.0), .045, 'paint')
# ---- twin torpedo tubes each side ----
for s in (1, -1):
    n = 'tubes_starboard' if s > 0 else 'tubes_port'; S.lathe((39.2, s * 3.35, 2.15), [(.9, 0), (.85, .15), (.5, .2), (.5, .55)], 'paint', 20)
    S.part(n, (39.2, s * 3.35, 2.6))
    for o in (-.33, .33):
        S.lathe((36.0, s * 3.35 + o, 3.1), [(.3, 0), (.32, .1), (.28, .3), (.28, 5.8), (.31, 5.85), (.31, 6.0), (.26, 6.0), (.26, 5.0)], 'paint', 18, (1, 0, 0), False); S.lathe((41.0, s * 3.35 + o, 3.1), [(.26, 0), (.18, .6), (.001, .8)], 'dark', 14, (1, 0, 0), False); S.lathe((36.0, s * 3.35 + o, 3.1), [(.3, 0), (.001, -.12)], 'paint', 16, (1, 0, 0), False)
        for x in (37.2, 38.6, 40.2): S.lathe((x, s * 3.35 + o, 3.1), [(.33, 0), (.33, .12)], 'paint', 18, (1, 0, 0))
    S.box(38.3, 40.1, s * 3.35 - .6, s * 3.35 + .6, 2.6, 2.85, 'paint'); S.box(37.4, 38.0, s * 3.35 - .25, s * 3.35 + .25, 3.4, 3.85, 'paint'); S.part('body')
    # depth charge throwers and their racks
    for x in (22.2, 26.5, 30.7):
        y = s * 3.3; S.box(x - .5, x + .5, y - .45, y + .45, 2.12, 2.3, 'metal'); S.rod((x, y, 2.3), (x, y + s * .55, 3.15), .16, 'gun', seg=12); S.rod((x, y + s * .5, 3.1), (x, y + s * .72, 3.42), .06, 'gun')
        S.rod((x - .42, y + s * .82, 3.62), (x + .42, y + s * .82, 3.62), .23, 'charge', seg=16)
        for k in (0, 1): S.rod((x + 1.05, s * 2.5 + s * k * .55, 2.4), (x + 1.9, s * 2.5 + s * k * .55, 2.4), .23, 'charge', seg=16)
    # stern racks
    y = s * 1.25
    for q in (-.38, .38):
        for z in (.35, 1.0): S.rod((1.2, y + q, main_deck(1) + z - .06), (6.4, y + q, main_deck(6) + z + .1), .035, 'metal', seg=5)
        for x in (1.3, 2.9, 4.5, 6.2): S.rod((x, y + q, main_deck(x)), (x, y + q, main_deck(x) + 1.05), .035, 'metal', seg=5)
    for x in np.arange(1.7, 6.2, .58): S.rod((x, y - .42, main_deck(x) + .62), (x, y + .42, main_deck(x) + .62), .23, 'charge', seg=16)
S.boxes = 0
# men on deck give the eye its scale
for x, y, z, f, p in ((62.6, .6, 9.4, 0, 'look'), (62.7, -.5, 9.4, .2, 'look'), (60.0, 3.0, 9.4, 1.2, 'stand'), (60.2, -3.0, 9.4, -1.0, 'look'), (59.3, .9, 9.4, 0, 'stand'), (67.3, 1.4, 4.9, 0, 'stand'), (67.2, -1.4, 4.9, .4, 'stand'), (79.5, 1.2, 5.2, 2.6, 'stand'),
                      (18.2, 1.3, H, 3.0, 'stand'), (18.0, -1.4, H, 2.8, 'stand'), (29.6, .9, H, 3, 'stand'), (42.4, .8, H, 0, 'stand'), (24.4, 3.2, 2.12, 1.5, 'stand'), (28.8, -3.4, 2.12, -1.4, 'stand'), (8.6, .9, 2.25, 2.9, 'stand'), (9.0, -1.2, 2.25, 3.3, 'stand')):
    S.crew(x, y, z, f, p)
if __name__ == '__main__': S.build(int(os.environ.get('AO', '2048')))
