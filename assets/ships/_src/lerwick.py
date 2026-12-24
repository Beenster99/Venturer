"""Lerwick in Shetland in winter: stone houses standing with their gables in the water, a timber pier, herring sheds and trawlers.
The gabled houses with their own slips, called lodberries, are the town's true character; this row of them is invented, not a survey.
From 1942 it was the port where Norway patrols began and ended (patrol histories on uboat.net): fuel and provisions, no large submarine depot."""
from town import *
S = Town('lerwick', 5); T = 1.7; Q = 5.6; r = S.r
S.quay(-46, 58, Q, 26, T, (-20, 24), (-30, -8, 14, 36))
# ---- the quayside: fish store with loading doors, the harbour office, houses behind ----
S.gable_house(-44, -14, 14, 25, T, 6.0, 3.6, 'wall2', 'x', 1, 2)
for x in (-39, -31, -23): S.doorway(x, 13.98, T, 2.6, 2.9); S.box(x - 1.6, x + 1.6, 13.3, 14, T + 3.15, T + 3.3, 'iron')
S.rod((-27, 14, T + 8.2), (-27, 12.0, T + 8.2), .1, 'wood'); S.rod((-27, 12.2, T + 8.1), (-27, 12.2, T + 5.6), .02, 'rope', seg=4)
S.gable_house(-9, 1, 14.5, 25, T, 6.2, 4.2, 'wall', 'y', 2, 2); S.gable_house(1.5, 14, 15.5, 25, T, 5.6, 3.6, 'wall3', 'x', 2, 2); S.gable_house(17, 26, 14, 26, T, 6.4, 4.4, 'wall2', 'y', 2, 2); S.gable_house(29, 56, 15, 25, T, 4.2, 2.8, 'iron', 'x', 0, 1, 'iron')
for x, y in ((-4, 14.45), (7.5, 15.45), (21.5, 13.95)): S.doorway(x + 2.3, y, T)
for x in (35, 45): S.doorway(x, 14.95, T, 3.4, 3.2)
# ---- lodberries: gables straight out of the sea, small slips between, running away ahead and astern ----
def row(x, end, step):
    while (x < end) if step > 0 else (x > end):
        w = r.uniform(7.0, 10.5); a, b = (x, x + w) if step > 0 else (x - w, x); q = Q + r.uniform(-1.0, 7.0); al = 'y' if r.random() < .72 else 'x'
        S.gable_house(a, b, q, q + r.uniform(10, 15), T + r.uniform(-.2, .5), r.uniform(4.6, 7.0), r.uniform(3.2, 4.6), r.choice(('wall', 'wall2', 'wall2', 'wall3')), al, 2, 2)
        g = r.uniform(1.5, 5.5); c, d = (b, b + g) if step > 0 else (a - g, a); S.box(c, d, q + 2.5, q + 14, -2, T - .3, 'stone')
        for k in range(6): S.box(c, d, q + 2.5 - .4 * (k + 1), q + 2.6 - .4 * k, -2, T - .5 - .33 * k, 'stone')
        x = d if step > 0 else c
row(102, 205, 1); row(-50, -190, -1)
# ---- the town climbing the hill behind ----
def ground(x, y): return T + max(0, y - 26) * .17 + 1.6 * math.sin(x / 37) * min(1, max(0, y - 26) / 30)
xs = np.linspace(-330, 330, 45); ys = np.concatenate([np.linspace(17, 120, 12), np.linspace(140, 420, 8)]); v = [(x, y, (ground(x, y) if y > 20 else .5) - (max(0, abs(x) - 215) / 115) ** 1.5 * (6 + y * .17)) for y in ys for x in xs]; n = len(xs)
S.add(v, [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(len(ys) - 1) for i in range(n - 1)], 'turf', True)
for j in range(6):
    x = -190 + r.uniform(0, 10); y = 34 + j * 19
    while x < 195:
        w = r.uniform(8, 14)
        if r.random() < .84 - j * .06: S.gable_house(x, x + w, y + r.uniform(0, 5), y + r.uniform(12, 15), ground(x + w / 2, y), r.uniform(4.6, 6.4), r.uniform(3.0, 4.2), r.choice(('wall', 'wall2', 'wall3', 'wall')), 'x' if r.random() < .7 else 'y', 2, 2)
        x += w + r.uniform(1.5, 9)
x, y = 44, 118; z = ground(x, y); S.box(x - 3.5, x + 3.5, y - 3.5, y + 3.5, z - 3, z + 24, 'wall'); S.box(x - 3.9, x + 3.9, y - 3.9, y + 3.9, z + 23.6, z + 24.3, 'trim'); S.gable_house(x + 3.5, x + 30, y - 7, y + 7, z, 9, 7, 'wall', 'x', 0, 1)
for a in (-1, 1):
    for b in (-1, 1): S.lathe((x + a * 3.2, y + b * 3.2, z + 24), [(.7, 0), (.6, 1.6), (.02, 4.6)], 'trim', 8)
# ---- timber pier on piles, running out ahead of the berth ----
S.box(58, 100, 14.1, 19.7, T - .16, T, 'wood'); S.box(58, 100, 14.0, 14.2, T - .5, T - .16, 'pile'); S.box(58, 100, 19.6, 19.8, T - .5, T - .16, 'pile')
for px in np.arange(60, 101, 4.0):
    for y in (14.0, 19.8): S.rod((px, y, -3), (px, y, T + (.9 if px % 8 < 4 else -.1)), .19, 'pile', seg=9)
    S.rod((px, 14.0, -.6), (px, 19.8, T - .3), .09, 'pile', seg=6); S.rod((px, 19.8, -.6), (px, 14.0, T - .3), .09, 'pile', seg=6)
S.gable_house(63, 78, 24, 35, T, 5.2, 3.4, 'wall3', 'x', 2, 2); S.gable_house(82, 91, 23, 35, T, 6.0, 4.2, 'wall2', 'y', 2, 2); S.box(58, 101, 19.8, 36, -2, T - .05, 'stone')
# ---- gear ----
for x in (-24, 4, 32): S.lamp(x, Q + 2.0)
S.stores(9, 8.8); S.stores(-18, 9.4, 5); S.drums(-6, 9.4); S.torpedo(26, 8.4)
for i in range(24):          # herring barrels in tiers
    k, t = i % 8, i // 8; S.lathe((38 + k * .74 + t * .37, 9.8, T + t * .92), [(.27, 0), (.33, .25), (.345, .46), (.33, .67), (.27, .92), (.25, .9), (.02, .9)], 'wood', 14)
for i in range(4): S.lathe((-37 + i * 1.6, 9.4, T - .05), [(.75, 0), (.8, .15), (.62, .38), (.3, .55), (.02, .6)], 'net', 14)
S.box(9.2, 10.1, .9, Q + 1.0, T - .02, T + .06, 'wood')
for x in (9.2, 10.1): S.rail([(x, 1.0, T + .05), (x, Q + .9, T + .05)], 'metal', wires=2, step=1.5)
for x, y, f, m in ((11.4, 7.4, -1.7, 'duffel'), (24.4, 9.4, .6, 'duffel'), (28, 9.5, -2.4, 'oilskin'), (-7, 8.3, 1.0, 'uniform'), (-15, 7.2, -1.6, 'duffel'), (-16.1, 7.5, -1.2, 'uniform'), (3.0, 7.0, -1.5, 'oilskin')): S.crew(x, y, T, f, 'stand', m)
S.rowing_boat(66, 4.6); S.rowing_boat(-54, 3.4)
if __name__ == '__main__': S.save()
