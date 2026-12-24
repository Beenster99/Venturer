"""The submarine base at Malta in 1942: the old quarantine hospital, the Lazzaretto, on Manoel Island, with Valletta's bastions across the creek.
The long arcaded limestone front on the water is the real building's character; its measurements here are estimates, and so is the bomb damage."""
from town import *
S = Town('malta', 11); T = 1.5; Q = 5.6
S.quay(-105, 100, Q, 40, T, (-34, 18, 52), (-52, -28, -4, 20, 44, 68))
# ---- the Lazzaretto: an arcade on the ground, a gallery of arches above it, flat roof behind a parapet ----
def lazzaretto(x0, bays, broken=(), y=13.0):
    w = 5.2; x1 = x0 + bays * w; F = T + 5.1; H = F + 5.0
    S.arch_wall(x0, x1, y, T - .05, T + 2.5, F, bays, .62, broken=broken); S.arch_wall(x0, x1, y, F + .3, F + 2.4, H, bays, .55, broken=broken)
    for a, b in runs(bays, broken): S.box(x0 + a * w - .1, x0 + b * w + .1, y - .3, y + 5, F, F + .3, 'trim'); S.box(x0 + a * w - .15, x0 + b * w + .15, y - .35, y + 16, H, H + .35, 'trim'); S.box(x0 + a * w, x0 + b * w, y - .05, y + .4, H + .35, H + 1.25, 'wall')
    S.box(x0, x1, y + 4.6, y + 16, T - .1, H if not broken else F, 'wall2'); 
    if broken: [S.box(x0 + a * w, x0 + b * w, y + 4.6, y + 16, F, H, 'wall2') for a, b in runs(bays, broken)]
    for i in range(bays):
        c = x0 + (i + .5) * w
        if i in broken: continue
        (S.doorway if i % 3 == 1 else S.window)(c, y + 4.6, T + (0 if i % 3 == 1 else 1.0), *((1.5, 2.5) if i % 3 == 1 else (1.0, 1.6))); S.window(c, y + 4.6, F + 1.2, 1.0, 1.7)
        for k in np.arange(c - 1.8, c + 1.9, .45): S.lathe((k, y + .3, F + .3), [(.1, 0), (.07, .1), (.12, .35), (.07, .7), (.1, .8)], 'trim', 8)
        S.box(c - 2.1, c + 2.1, y + .16, y + .44, F + 1.1, F + 1.24, 'trim')
def runs(n, gone):
    out = []; a = None
    for i in range(n + 1):
        ok = i < n and i not in gone
        if ok and a is None: a = i
        if not ok and a is not None: out.append((a, i)); a = None
    return out
lazzaretto(-99, 13, (4, 5)); lazzaretto(-26, 11); 
# a taller block with a broad stair between two of the ranges, and the chapel's little belfry
S.box(-31.2, -26.2, 14.5, 29, T - .1, T + 13.2, 'wall'); S.box(-31.5, -25.9, 14.2, 29.3, T + 13.2, T + 13.6, 'trim'); [S.window(-28.7, 14.5, z, 1.2, 2.0) for z in (T + 4.2, T + 8.6)]; S.doorway(-28.7, 14.5, T, 1.8, 2.9)
S.arch_wall(-30.4, -27.0, 18, T + 13.6, T + 15.4, T + 17.2, 1, .7, 'wall', .9); S.box(-30.6, -26.8, 16.9, 18.2, T + 17.2, T + 17.5, 'trim'); S.lathe((-28.7, 17.5, T + 15.1), [(.62, 0), (.55, .1), (.42, .6), (.3, .85), (.05, .95)], 'brass', 18)
# rubble where the bomb fell, spilling over the quay
rg = S.r
for i in range(130):
    x = rg.gauss(-73, 4.2); y = 13 + abs(rg.gauss(0, 3.2)) * rg.choice((1, 1, -.7)); h = max(0, 2.4 - ((x + 73) / 4.4) ** 2 - abs(y - 15) * .3); s = rg.uniform(.15, .75); S.crate.__func__ and S.add(*(lambda f: ([f(-1, -1, 0), f(1, -1, 0), f(1, 1, 0), f(-1, 1, 0), f(-1, -1, 1), f(1, -1, 1), f(1, 1, 1), f(-1, 1, 1)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]))((lambda t, k: lambda u, v, w: (x + s * (math.cos(t) * u - math.sin(t) * v) + k * w, y + s * .7 * (math.sin(t) * u + math.cos(t) * v), T + h * rg.uniform(.9, 1.0) + s * w * .8 + .2 * k * u))(rg.uniform(0, 3), rg.uniform(-.3, .3))), 'wall', False, solid=True)
# newer sheds and the workshop on the point
S.gable_house(36, 60, 17, 31, T, 5.6, 2.6, 'wall', 'x', 0, 1, 'iron'); S.gable_house(64, 80, 15, 27, T, 4.2, 2.0, 'wall2', 'x', 0, 1, 'iron'); [S.doorway(x, 17, T, 3.2, 3.6) for x in (42, 54)]
# ---- people and gear ----
for x in (-40, -12, 16, 46): S.lamp(x, Q + 2.0)
S.stores(9, 8.6); S.stores(-22, 9.0, 5); S.drums(-4, 9.0); S.torpedo(26.5, 8.2); S.box(9.2, 10.1, .9, Q + 1.0, T - .02, T + .06, 'wood')
for x in (9.2, 10.1): S.rail([(x, 1.0, T + .05), (x, Q + .9, T + .05)], 'metal', wires=2, step=1.5)
for x, y, f, m in ((11.2, 7.4, -1.7, 'white'), (24.4, 9.2, .6, 'white'), (28.2, 9.3, -2.4, 'white'), (-6, 8.3, 1.0, 'uniform'), (-15, 7.2, -1.6, 'white'), (-16.1, 7.5, -1.2, 'white'), (3.0, 7.0, -1.5, 'uniform')): S.crew(x, y, T, f, 'stand', m)
# two of the harbour's painted boats
for x, y in ((-47, 3.6), (-55, 3.4)): S.rowing_boat(x, y, mat='luzzu'); S.pipe([(x - 2.2, y - .55, .52), (x, y - .84, .42), (x + 2.2, y - .55, .52)], .06, 'yellow', 5)
# sandbagged gun pit on the quay
for ring in range(4):
    for k in range(18 - ring): a = 2 * pi * (k + ring * .5) / (18 - ring) ; S.lathe((57 + 2.6 * math.cos(a), 10.6 + 2.6 * math.sin(a), T + .02 + ring * .24), [(.3, 0), (.42, .06), (.44, .18), (.3, .25)], 'canvas', 8)
S.gun_aa(57, 10.6, T, 1, 2.2, 50)
# ---- Valletta across the water: sloping bastions, stepped limestone houses, a spire and a dome ----
def bastion(pts, z, y_lean=7):
    c = np.mean(np.array(pts), 0); n = len(pts); lo = [(*(np.array(p) + (np.array(p) - c) / np.linalg.norm(np.array(p) - c) * y_lean), -2) for p in pts]; hi = [(*p, z) for p in pts]
    S.add(lo + hi, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], 'far', False, solid=True); r = [(*(np.array(p) + (np.array(p) - c) / np.linalg.norm(np.array(p) - c) * .8), z - 3) for p in pts]; S.pipe(r + [r[0]], .55, 'trim', 5)
VX, VY = 225, -165          # the city lies across the creek, to port and ahead
f = lambda u, v: (VX + u, VY - v)
for p, z in (([(-60, 60), (10, 10), (70, 30), (80, 160), (-60, 170)], 24), ([(70, 50), (150, 5), (215, 45), (200, 170), (70, 170)], 30), ([(205, 60), (300, 20), (345, 70), (330, 190), (200, 190)], 27), ([(-190, 90), (-110, 40), (-55, 80), (-55, 180), (-190, 190)], 20)): bastion([f(*q) for q in p], z)
for i in range(150):
    u, v = rg.uniform(-180, 330), rg.uniform(80, 180); base = 18 + v * .12; h = rg.uniform(9, 19); w, d = rg.uniform(9, 20), rg.uniform(9, 16); x, y = f(u, v); S.box(x - w / 2, x + w / 2, y - d / 2, y + d / 2, base - 8, base + h, rg.choice(('far', 'far', 'far2')))
    for fl in range(int(h / 4)):
        for k in range(int(w / 4)): S.box(x - w / 2 + 2 + k * 4 - .6, x - w / 2 + 2 + k * 4 + .6, y + d / 2 - .05, y + d / 2 + .08, base + 1.2 + fl * 4, base + 3.4 + fl * 4, 'dark')
x, y = f(120, 95); S.box(x - 5, x + 5, y - 5, y + 5, 26, 58, 'far'); S.box(x - 5.6, x + 5.6, y - 5.6, y + 5.6, 57.4, 58.6, 'trim'); S.lathe((x, y, 58.5), [(4.6, 0), (3.2, 8), (.1, 27)], 'far', 8)
x, y = f(40, 120); S.lathe((x, y, 30), [(9.5, 0), (9.5, 17)] + [(9.2 * math.cos(a), 17 + 10.5 * math.sin(a)) for a in np.linspace(0, 1.35, 9)] + [(1.8, 28), (1.7, 32), (.1, 35)], 'far2', 24)
if __name__ == '__main__': S.save()
