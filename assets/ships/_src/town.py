"""Quays and waterside buildings, shared by the harbours. x runs along the quay (towards the boat's bow), y away from the boat, z up from the water."""
from shiplib import *
import random
pi = math.pi

class Town(Ship):
    def __init__(self, name, seed): super().__init__(name, 0); self.r = random.Random(seed)
    def quay(self, x0, x1, q, back, top, ladders=(), posts=(), stone='stone', cap='trim'):
        """A wall of long stone courses with a worn edge, iron ladders, fenders and bollards."""
        self.Q, self.T = q, top; r = self.r; n = int((top + 1.4) / .62)
        for c in range(n):
            z = top - .42 - .62 * (c + 1); x = x0 + (c % 2) * .8
            while x < x1: w = r.uniform(1.5, 2.5); d = r.uniform(-.05, .04); self.box(x + .015, min(x + w, x1) - .015, q + .12 - d, q + 1.2, z + .012, z + .608, stone); x += w
        x = x0
        while x < x1: w = r.uniform(1.7, 2.8); self.box(x + .012, min(x + w, x1) - .012, q, q + 1.3, top - .42, top + r.uniform(-.012, .012), cap); x += w
        self.box(x0, x1, q + 1.2, back, -1, top - .03, 'setts')
        for x in ladders: self.ladder((x, q - .06, -1), (x, q - .06, top), 'metal')
        for x in posts:
            self.lathe((x, q + .75, top - .05), [(.3, 0), (.24, .1), (.2, .45), (.30, .55), (.32, .68), (.2, .78), (.02, .8)], 'metal', 16)
            self.lathe((x + 4, q - .42, -.7), [(.1, 0), (.42, .2), (.46, .9), (.42, 1.6), (.1, 1.8)], 'rope', 12); self.rod((x + 4, q - .42, 1.0), (x + 4, q + .2, top), .03, 'rope', seg=5)
    def arch_wall(self, x0, x1, y, z0, spring, top, bays, pier, mat='wall', depth=.8, face=-1, broken=()):
        """A wall pierced by round arches. face = -1 looks towards the water. broken = bays that a bomb has opened to the sky."""
        w = (x1 - x0) / bays; r = w / 2 - pier; yb = y - face * depth
        for i in range(bays + 1): c = x0 + i * w; self.box(max(c - pier, x0), min(c + pier, x1), min(y, yb), max(y, yb), z0, spring, mat); self.box(c - pier - .08, c + pier + .08, min(y + face * .07, yb), max(y + face * .07, yb), spring - .22, spring, 'trim')
        for i in range(bays):
            if i in broken: continue
            c = x0 + (i + .5) * w; a = np.linspace(0, pi, 15); p = [(c + r * math.cos(t), spring + r * math.sin(t)) for t in a]
            for (ax, az), (bx, bz) in zip(p[:-1], p[1:]):
                for q, m in ((y, mat), (yb, mat)): self.add([(ax, q, az), (ax, q, top), (bx, q, top), (bx, q, bz)], [(0, 1, 2, 3), (3, 2, 1, 0)], m, False)
                self.add([(ax, y, az), (bx, y, bz), (bx, yb, bz), (ax, yb, az)], [(0, 1, 2, 3), (3, 2, 1, 0)], mat, False)
            for e in (-1, 1): self.box(c + e * (r + pier / 2) - pier / 2, c + e * (r + pier / 2) + pier / 2, min(y, yb), max(y, yb), spring, top, mat)
            for t in np.linspace(0, pi, 12)[:-1]: k = t + pi / 22; self.box(c + (r + .16) * math.cos(k) - .14, c + (r + .16) * math.cos(k) + .14, y + face * .05, y, spring + (r + .16) * math.sin(k) - .14, spring + (r + .16) * math.sin(k) + .14, 'trim')
    def window(self, x, y, z, w=.9, h=1.4, face=-1, mat='pane', frame='trim'):
        f = lambda a, b: (min(y + face * a, y + face * b), max(y + face * a, y + face * b))
        self.box(x - w / 2, x + w / 2, *f(-.1, .02), z, z + h, mat); self.box(x - w / 2 - .12, x + w / 2 + .12, *f(0, .12), z - .16, z, frame); self.box(x - w / 2 - .1, x + w / 2 + .1, *f(0, .07), z + h, z + h + .2, frame)
        self.box(x - .03, x + .03, *f(0, .05), z, z + h, 'door'); self.box(x - w / 2, x + w / 2, *f(0, .05), z + h * .48, z + h * .54, 'door')
    def doorway(self, x, y, z, w=1.1, h=2.1, face=-1):
        f = lambda a, b: (min(y + face * a, y + face * b), max(y + face * a, y + face * b)); self.box(x - w / 2, x + w / 2, *f(-.1, .05), z, z + h, 'door'); self.box(x - w / 2 - .15, x + w / 2 + .15, *f(0, .1), z + h, z + h + .25, 'trim')
        for k in np.arange(x - w / 2 + .18, x + w / 2, .22): self.box(k - .012, k + .012, *f(.05, .06), z, z + h, 'dark')
    def gable_house(self, x0, x1, y0, y1, z, eaves, ridge, mat, along='y', chimneys=2, floors=2, roof='roof'):
        """A plain stone house. along = the way its ridge runs; 'y' turns a gable to the water."""
        self.box(x0, x1, y0, y1, z - 1.6, z + eaves, mat); e = .22; top = z + eaves; o = .12
        if along == 'y':
            m = (x0 + x1) / 2; ends = [[(x0, y, top), (x1, y, top), (m, y, top + ridge)] for y in (y0, y1)]; sl = [[(x, y0 - o, top - .06), (x, y1 + o, top - .06), (m, y1 + o, top + ridge), (m, y0 - o, top + ridge)] for x in (x0 - e, x1 + e)]
        else:
            m = (y0 + y1) / 2; ends = [[(x, y0, top), (x, y1, top), (x, m, top + ridge)] for x in (x0, x1)]; sl = [[(x0 - o, y, top - .06), (x1 + o, y, top - .06), (x1 + o, m, top + ridge), (x0 - o, m, top + ridge)] for y in (y0 - e, y1 + e)]
        for t in ends: self.add(t, [(0, 1, 2), (2, 1, 0)], mat, False)
        for q in sl: self.add(q + [(a, b, c + .16) for a, b, c in q], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], roof, False, solid=True)
        for i in range(chimneys):
            if along == 'y': cx, cy = m, (y0 + .5 if i == 0 else y1 - .5)
            else: cx, cy = (x0 + .5 if i == 0 else x1 - .5), m
            self.box(cx - .5, cx + .5, cy - .35, cy + .35, top + ridge - .9, top + ridge + 1.1, mat); self.box(cx - .58, cx + .58, cy - .43, cy + .43, top + ridge + 1.1, top + ridge + 1.25, 'trim')
            for d in (-.24, .24): self.lathe((cx + d, cy, top + ridge + 1.25), [(.14, 0), (.11, .5), (.13, .55)], 'roof2', 10)
        w = x1 - x0; n = max(1, int(w / 2.6))
        for fl in range(floors):
            for i in range(n):
                if self.r.random() < .88: self.window(x0 + w * (i + .5) / n, y0, z + .95 + fl * 2.7, .8, 1.25, mat='pane' if self.r.random() < .8 else 'dark')
        if along == 'y' and ridge > 2.4: self.window(m, y0, top + .35, .7, .9)
    def lamp(self, x, y, face=-1):
        t = self.T; self.lathe((x, y, t - .02), [(.17, 0), (.15, .5), (.085, .7), (.065, 4.7)], 'metal', 12); self.pipe([(x, y, t + 4.6), (x, y + face * .25, t + 5.0), (x, y + face * .8, t + 5.1), (x, y + face * 1.25, t + 4.95)], .035, 'metal', 6)
        self.lathe((x, y + face * 1.3, t + 4.62), [(.42, 0), (.40, .03), (.14, .26), (.07, .36)], 'metal', 16, cap=False); self.lathe((x, y + face * 1.3, t + 4.68), [(.02, 0), (.10, .03), (.11, .09), (.05, .16)], 'bulb', 12)
    def crate(self, x, y, z, a, b, h, t):
        c, s = math.cos(t), math.sin(t); f = lambda u, v, w: (x + c * u - s * v, y + s * u + c * v, z + w)
        self.add([f(-a, -b, 0), f(a, -b, 0), f(a, b, 0), f(-a, b, 0), f(-a, -b, h), f(a, -b, h), f(a, b, h), f(-a, b, h)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'wood', False, solid=True)
        for u in (-a * .8, a * .8): self.add([f(u - .05, -b - .02, 0), f(u + .05, -b - .02, 0), f(u + .05, -b - .02, h), f(u - .05, -b - .02, h)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'wood', False)
    def stores(self, x, y, n=7):
        for i in range(n): h = self.r.uniform(.5, .85); a = self.r.uniform(.45, .8); self.crate(x + (i % 4) * 1.75 + self.r.uniform(-.1, .1), y + (i // 4) * 1.4, self.T - .02, a, a * .7, h, self.r.uniform(-.35, .35))
        self.crate(x + .2, y, self.T + .62, .5, .4, .5, .3)
    def drums(self, x, y, n=8):
        for i in range(n): self.lathe((x + (i % 4) * .68 + self.r.uniform(-.05, .05), y + (i // 4) * .68, self.T - .02), [(.28, 0), (.29, .02), (.285, .29), (.3, .3), (.285, .31), (.285, .58), (.3, .59), (.285, .6), (.29, .87), (.27, .88), (.02, .87)], 'drum', 16)
    def torpedo(self, x, y):
        z = self.T + .72; self.lathe((x + 3.3, y, z), [(.02, 0), (.13, .03), (.21, .16), (.255, .45), (.267, .8), (.267, 5.2), (.24, 5.7), (.17, 6.15), (.08, 6.45), (.03, 6.6)], 'torpedo', 24, (-1, 0, 0))
        for a in (0, pi / 2, pi, 1.5 * pi): p = np.array([0, math.cos(a), math.sin(a)]); q = np.array([x - 2.6, y, z]); self.add([q + p * .15, q + p * .34 - [.35, 0, 0], q + p * .34 - [.6, 0, 0], q + p * .07 - [.65, 0, 0]], [(0, 1, 2, 3), (3, 2, 1, 0)], 'torpedo', False)
        for d in (-1.7, 1.7):
            self.box(x + d - .12, x + d + .12, y - .55, y + .55, self.T + .32, self.T + .52, 'wood')
            for s in (-.6, .6): self.lathe((x + d, y + s - .05, self.T + .22), [(.24, 0), (.24, .1)], 'dark', 16, (0, 1, 0))
        self.box(x - 1.8, x + 1.8, y - .06, y + .06, self.T + .3, self.T + .38, 'metal')
    def rowing_boat(self, x, y, z=-.25, ln=5.2, mat='boat', turn=0.0): self.boat(x, y, z, ln, 1.7, mat, cover=False)
    def save(self, ao=2048, samples=24): self.build(int(os.environ.get('AO', ao)), samples, out=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../world/harbour')))
