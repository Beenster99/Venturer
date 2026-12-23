"""The moorings behind the main menu: a stone quay with stores, a crane, lamps and gear.
x runs along the quay (towards the boat's bow), y away from the boat, z up from the water."""
from shiplib import *
import random
random.seed(4)
S = Ship('harbour', 0); pi = math.pi
Q0, Q1, TOP = 5.6, 40.0, 2.3
# quay wall in long courses, each block a little proud or shy, with a worn capping
for course in range(5):
    z0 = TOP - .42 - .62 * (course + 1); x = -120 + (course % 2) * .8
    while x < 150:
        w = random.uniform(1.3, 2.1); d = random.uniform(-.05, .04)
        S.box(x + .015, x + w - .015, Q0 + .12 - d, Q0 + 1.2, z0 + .012, z0 + .608, 'stone'); x += w
x = -120
while x < 150:
    w = random.uniform(1.6, 2.6); S.box(x + .012, x + w - .012, Q0, Q0 + 1.3, TOP - .42, TOP + random.uniform(-.012, .012), 'cap', slope_f=.0); x += w
S.box(-120, 150, Q0 + 1.2, Q1, -1, TOP - .03, 'setts')
for i in range(3): S.box(4 + i * .01, 5.6, Q0 - .02, Q0 + .5, -1.2 + i * .9, -.5 + i * .9, 'dark')
# iron ladder, fenders, bollards
for x in (-31, 22, 60): S.ladder((x, Q0 - .06, -1), (x, Q0 - .06, TOP), 'metal')
for x in np.arange(-36, 40, 9.0):
    S.lathe((x, Q0 - .42, -.7), [(.1, 0), (.42, .2), (.46, .9), (.42, 1.6), (.1, 1.8)], 'rope', 14); S.rod((x, Q0 - .42, 1.0), (x, Q0 + .2, TOP), .03, 'rope', seg=5)
for x in (-46, -24, -2, 20, 42, 66):
    S.lathe((x, Q0 + .75, TOP - .05), [(.3, 0), (.24, .1), (.2, .45), (.30, .55), (.32, .68), (.2, .78), (.02, .8)], 'metal', 18)
# mooring lines to the boat (her deck fittings, seen from her own model)
def line(a, b, sag):
    p = [np.array(a) + (np.array(b) - np.array(a)) * u - [0, 0, sag * 4 * u * (1 - u)] for u in np.linspace(0, 1, 12)]; S.pipe(p, .032, 'rope', 6)
line((36.3, .5, 2.35), (42, Q0 + .75, TOP + .5), .35); line((28.6, .5, 2.15), (20, Q0 + .75, TOP + .5), .3)
line((-29.7, .4, 1.3), (-24, Q0 + .75, TOP + .5), .3); line((-29.7, .4, 1.3), (-46, Q0 + .75, TOP + .5), .5)
# brow from quay to casing
S.box(9.2, 10.1, 1.0, Q0 + 1.0, TOP - .02, TOP + .06, 'wood')
for x in (9.2, 10.1):
    S.rail([(x, 1.1, TOP + .05), (x, Q0 + .9, TOP + .05)], 'metal', wires=2, step=1.5)
for y in np.arange(1.2, Q0 + .9, .45): S.box(9.22, 10.08, y, y + .05, TOP + .06, TOP + .09, 'wood')
# rails for the crane and torpedo trolley
for y in (Q0 + 3.2, Q0 + 7.4): S.box(-120, 150, y - .035, y + .035, TOP - .03, TOP + .03, 'metal')

def store(x0, x1, y0, y1, h, ridge, mat, doors=3):
    S.box(x0, x1, y0, y1, TOP - .1, TOP + h, mat)
    m = (y0 + y1) / 2; e = .45; z = TOP + h
    for s, y in ((1, y1 + e), (-1, y0 - e)):
        zz = z - .2; v = [(x0 - .3, y, zz), (x1 + .3, y, zz), (x1 + .3, m, z + ridge), (x0 - .3, m, z + ridge)]; v2 = [(a, b, c + .16) for a, b, c in v]
        S.add(v + v2, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (0, 3, 7, 4), (1, 2, 6, 5)], 'roof', False, solid=True)
    for x in (x0, x1): S.add([(x, y0, z), (x, y1, z), (x, m, z + ridge)] , [(0, 1, 2), (2, 1, 0)], mat, False)
    n = doors
    for i in range(n):
        c = x0 + (x1 - x0) * (i + .5) / n; w = 1.5
        S.box(c - w, c + w, y0 - .07, y0 + .1, TOP, TOP + 3.1, 'door'); 
        for k in range(6): S.box(c - w + .5 * k + .02, c - w + .5 * k + .05, y0 - .09, y0 - .06, TOP, TOP + 3.1, 'dark')
        S.box(c - w - .2, c + w + .2, y0 - .13, y0 + .02, TOP + 3.1, TOP + 3.45, 'cap')
        for d in (-1, 1): 
            if h > 6: 
                S.box(c + d * 1.1 - .5, c + d * 1.1 + .5, y0 - .05, y0 + .05, TOP + 4.6, TOP + 6.0, 'pane'); S.box(c + d * 1.1 - .6, c + d * 1.1 + .6, y0 - .14, y0, TOP + 4.45, TOP + 4.6, 'cap')
                S.box(c + d * 1.1 - .03, c + d * 1.1 + .03, y0 - .08, y0, TOP + 4.6, TOP + 6.0, 'door'); S.box(c + d * 1.1 - .5, c + d * 1.1 + .5, y0 - .08, y0, TOP + 5.25, TOP + 5.31, 'door')
store(-62, -30, 19.5, 33, 7.2, 3.2, 'wall', 4); store(-26, 4, 20.5, 33, 5.0, 2.8, 'wall2', 3); store(12, 52, 19.0, 34, 7.6, 3.4, 'wall', 5); store(60, 84, 21, 33, 5.4, 2.8, 'wall2', 2)
S.box(-60.5, -59.2, 24, 25.4, TOP + 9, TOP + 12.4, 'wall'); S.box(30, 31.4, 27, 28.4, TOP + 9.5, TOP + 13, 'wall')

# travelling crane with a lattice jib
cx, cy = -13.0, Q0 + 5.3
for a in (-2.3, 2.3):
    for b in (-2.1, 2.1):
        S.rod((cx + a, cy + b, TOP), (cx + a * .55, cy + b * .55, TOP + 6.2), .13, 'crane', seg=6); S.box(cx + a - .4, cx + a + .4, cy + b - .16, cy + b + .16, TOP, TOP + .42, 'metal')
for h, k in ((1.6, .88), (3.6, .74)):
    c = [(cx - 2.3 * k, cy - 2.1 * k), (cx + 2.3 * k, cy - 2.1 * k), (cx + 2.3 * k, cy + 2.1 * k), (cx - 2.3 * k, cy + 2.1 * k)]
    for i in range(4): S.rod((*c[i], TOP + h), (*c[(i + 1) % 4], TOP + h), .07, 'crane', seg=5)
S.box(cx - 1.9, cx + 1.9, cy - 1.7, cy + 1.7, TOP + 6.2, TOP + 6.45, 'crane'); S.box(cx - 1.4, cx + 1.4, cy - .7, cy + 2.4, TOP + 6.45, TOP + 9.0, 'crane', .1); S.box(cx - .9, cx + .9, cy - .78, cy - .7, TOP + 7.4, TOP + 8.6, 'pane')
J0 = np.array([cx, cy - .6, TOP + 6.9]); J1 = np.array([cx + 7.0, cy - 7.6, TOP + 17.0]); d = (J1 - J0) / np.linalg.norm(J1 - J0); sd = np.cross(d, [0, 0, 1.0]); sd /= np.linalg.norm(sd); up = np.cross(sd, d); n = 14
def jp(u, a, b): w = .62 * (1 - .75 * u); return J0 + (J1 - J0) * u + sd * a * w + up * b * w
for a, b in ((1, 1), (1, -1), (-1, 1), (-1, -1)): S.rod(jp(0, a, b), jp(1, a, b), .055, 'crane', seg=5)
for i in range(n):
    u0, u1 = i / n, (i + 1) / n; s = 1 if i % 2 else -1
    for a, b, c, e in ((1, s, 1, -s), (-1, s, -1, -s), (s, 1, -s, 1), (s, -1, -s, -1)): S.rod(jp(u0, a, b), jp(u1, c, e), .03, 'crane', seg=4)
S.rod((cx, cy + 1.5, TOP + 11.2), (cx, cy + 1.2, TOP + 8.9), .1, 'crane'); 
for a in (-.3, .3): S.rod((cx + a, cy + 1.5, TOP + 11.2), J1 + [a * .3, 0, 0], .018, 'wire', seg=3)
S.rod(J1, J1 - [0, 0, 7.6], .018, 'wire', seg=3); S.lathe(J1 - [0, 0, 8.3], [(.05, 0), (.2, .15), (.2, .5), (.05, .7)], 'metal', 10)

# lamp posts. Shaded, as a harbour at war kept them
for x, y in ((46, Q0 + 2.1), (16, Q0 + 2.1), (-17, Q0 + 2.1), (-44, Q0 + 2.1)):
    S.lathe((x, y, TOP - .02), [(.17, 0), (.15, .5), (.085, .7), (.065, 4.7)], 'metal', 12); S.pipe([(x, y, TOP + 4.6), (x, y - .25, TOP + 5.0), (x, y - .8, TOP + 5.1), (x, y - 1.25, TOP + 4.95)], .035, 'metal', 6)
    S.lathe((x, y - 1.3, TOP + 4.62), [(.42, 0), (.40, .03), (.14, .26), (.07, .36)], 'metal', 18, cap=False); S.lathe((x, y - 1.3, TOP + 4.68), [(.02, 0), (.10, .03), (.11, .09), (.05, .16)], 'bulb', 12)
# stores waiting to go below
def crate(x, y, z, a, b, h, t):
    c, s = math.cos(t), math.sin(t); f = lambda u, v, w: (x + c * u - s * v, y + s * u + c * v, z + w)
    S.add([f(-a, -b, 0), f(a, -b, 0), f(a, b, 0), f(-a, b, 0), f(-a, -b, h), f(a, -b, h), f(a, b, h), f(-a, b, h)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'wood', False, solid=True)
    for u in (-a * .8, a * .8): S.add([f(u - .05, -b - .02, 0), f(u + .05, -b - .02, 0), f(u + .05, -b - .02, h), f(u - .05, -b - .02, h)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'wood', False)
for x, y, z, a, b, h, t in ((13, 8.6, 0, .6, .45, .7, .2), (14.4, 8.9, 0, .6, .45, .7, -.1), (13.7, 8.8, .7, .6, .45, .7, .1), (15.6, 9.8, 0, .5, .5, .9, .4), (5.0, 9.3, 0, .8, .5, .6, -.3), (5.2, 9.3, .6, .5, .4, .5, .2), (31, 9.5, 0, .7, .5, .8, .1), (32.6, 9.2, 0, .6, .5, .6, -.2)): crate(x, y, TOP - .02 + z, a, b, h, t)
for i in range(9):
    x, y = -4 + (i % 3) * .68 + random.uniform(-.05, .05), 9.2 + (i // 3) * .68; S.lathe((x, y, TOP - .02), [(.28, 0), (.29, .02), (.285, .29), (.3, .3), (.285, .31), (.285, .58), (.3, .59), (.285, .6), (.29, .87), (.27, .88), (.02, .87)], 'drum', 18)
# torpedo on its trolley
tx, ty, tz = 27.5, 7.9, TOP + .72
S.lathe((tx + 3.3, ty, tz), [(.02, 0), (.13, .03), (.21, .16), (.255, .45), (.267, .8), (.267, 5.2), (.24, 5.7), (.17, 6.15), (.08, 6.45), (.03, 6.6)], 'torpedo', 24, (-1, 0, 0))
for a in (0, pi / 2, pi, 1.5 * pi): p = np.array([0, math.cos(a), math.sin(a)]); q = np.array([tx - 2.6, ty, tz]); S.add([q + p * .15, q + p * .34 - [.35, 0, 0], q + p * .34 - [.6, 0, 0], q + p * .07 - [.65, 0, 0]], [(0, 1, 2, 3), (3, 2, 1, 0)], 'torpedo', False)
for x in (tx - 1.7, tx + 1.7):
    S.box(x - .12, x + .12, ty - .55, ty + .55, TOP + .32, TOP + .44, 'metal'); S.box(x - .1, x + .1, ty - .3, ty + .3, TOP + .42, TOP + .52, 'wood')
    for s in (-.6, .6): S.lathe((x, ty + s - .05, TOP + .22), [(.24, 0), (.24, .1)], 'dark', 16, (0, 1, 0))
S.box(tx - 1.8, tx + 1.8, ty - .06, ty + .06, TOP + .3, TOP + .38, 'metal')
# sentries and hands
S.crew(11.2, 7.4, TOP, -1.7, 'stand', 'duffel'); S.crew(25.4, 9.0, TOP, .6, 'stand', 'uniform'); S.crew(29.2, 9.1, TOP, -2.4, 'stand', 'uniform'); S.crew(-6, 8.3, TOP, 1.0, 'stand', 'oilskin')
# all of it was laid out to starboard; the picture wants it to port
for g in S.groups.values():
    g['v'] = [[-v[0], v[1], v[2]] for v in g['v']]; g['f'] = [f[::-1] for f in g['f']]
if __name__ == '__main__':
    S.build(int(os.environ.get('AO', 2048)), 24, out=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../world/harbour')))
