"""What the two big German ships share, on top of warship.py: armoured turrets, ball-shaped directors, tower mast galleries, cranes, catapults."""
from warship import *

FLAK_105 = [(1.5, .3), (1.7, 1.0), (1.2, 2.3), (.3, 2.6), (-1.4, 2.6)]
TURRET_150 = [(2.7, .3), (2.7, 1.35), (.9, 2.75), (-2.4, 2.75), (-2.9, 2.0)]

def ring(cx, a, b, z, n=28): return [(cx + a * math.cos(t), b * math.sin(t), z) for t in np.linspace(0, 2 * pi, n, endpoint=False)]

class Battleship(Warship):
    def heavy_turret(self, name, x, z, face, prof, width, tall, ln, barrel, spread, ears, bar=6.0):
        """z = deck; tall = how far the armoured barbette stands above it; ears = half width over the rangefinder hoods."""
        self.lathe((x, 0, z - .4), [(bar, 0), (bar, tall + .4)], 'paint', 40)
        self.shield_gun(name, x, z + tall, face, prof, width, barrel, ln, 3, 2.0, twin=spread, back=True); self.part(name); rear = min(p[0] for p in prof); roof = max(p[1] for p in prof)
        for s in (1, -1):
            a, b = sorted((s * width * .8, s * ears)); self.box(x + face * (rear + 3.0) - .8, x + face * (rear + 3.0) + .8, a, b, z + tall + roof - 1.75, z + tall + roof - .55, 'paint', .06)
            self.lathe((x + face * (rear + 3.8), s * (ears - .4), z + tall + roof - 1.15), [(.2, 0), (.2, .05)], 'glass', 12, (face, 0, 0)); self.ladder((x + face * (rear + 1.5), s * width * .92, z + tall + .4), (x + face * (rear + 1.6), s * width * .88, z + tall + roof))
        for k in (.25, .62): self.box(x + face * rear * k - .45, x + face * rear * k + .45, -.45, .45, z + tall + roof - .02, z + tall + roof + .16, 'trim')
        self.rail([(x + face * q, y, z + tall + roof) for q, y in ((rear + 1.2, width * .8), (-1.0, width * .85))]); self.rail([(x + face * q, -y, z + tall + roof) for q, y in ((rear + 1.2, width * .8), (-1.0, width * .85))])
        self.part('body')

    def turret_150(self, name, x, y, z, face, tall=.9):
        self.lathe((x, y, z - .3), [(2.5, 0), (2.5, tall + .3)], 'paint', 28); self.shield_gun(name, x, z + tall, face, TURRET_150, 2.45, .115, 6.2, 5, 1.6, y=y, twin=.8, back=True); self.part(name)
        for s in (1, -1): self.box(x - face * 1.4 - .4, x - face * 1.4 + .4, y + s * 2.6 - .5, y + s * 2.6 + .5, z + tall + 1.5, z + tall + 2.2, 'paint')
        self.part('body')

    def flak(self, name, x, y, z, face):
        self.lathe((x, y, z), [(1.75, 0), (1.65, .7)], 'paint', 24); self.shield_gun('flak_' + name, x, z + .7, face, FLAK_105, 1.55, .075, 4.4, 16, 1.6, y=y, twin=.38, back=False)

    def light_flak(self, pts, twin=2, tub=True):
        for x, y, z, f in pts:
            if tub: self.lathe((x, y, z), [(1.35, 0), (1.35, .95)], 'paint', 20, cap=False)
            self.gun_aa(x, y, z + .02, twin, 2.3, 30, f)

    def ball(self, name, x, y, z0, z, r=1.95):
        """A stabilised anti-aircraft director under its round cover, on a stalk from z0 up to z."""
        self.lathe((x, y, z0), [(1.6, 0), (1.45, .4), (1.35, z - z0 - .2), (r * .95, z - z0), (r * .95, z - z0 + .3)], 'paint', 24); self.part(name, (x, y, z + r))
        self.lathe((x, y, z + .3), [(r * .82 * math.sin(a) + .02, r * .82 * (1 - math.cos(a))) for a in np.linspace(.25, pi, 14)], 'paint', 28); self.rod((x, y - r, z + r), (x, y + r, z + r), .24, 'paint', seg=12); self.part('body')

    def gallery(self, cx, a, b, z, h=1.05):
        o = [(p[0], p[1]) for p in ring(cx, a, b, 0, 28)]; self.deck(o, z, 'deck', .22, 'paint'); self.bulwark(o, z, h)

    def director(self, name, x, z, half, r, h, radar=None):
        """A rangefinder hood, with a radar aerial on its face where the ship had one: (half width, height)."""
        self.lathe((x, 0, z - .5), [(r * .95, 0), (r * .95, .5)], 'paint', 28); self.rangefinder(name, x, z, half, r, h)
        if radar:
            w, t = radar; self.part(name); self.box(x + r + .15, x + r + .3, -w, w, z + h * .3, z + h * .3 + t, 'paint')
            for k in range(int(t / .33) + 1): self.rod((x + r + .36, -w, z + h * .3 + .05 + k * .33), (x + r + .36, w, z + h * .3 + .05 + k * .33), .03, 'rail', seg=4)
            for y in np.linspace(-w, w, 9): self.rod((x + r + .34, y, z + h * .3), (x + r + .34, y, z + h * .3 + t), .025, 'rail', seg=4)
            for y in (-w * .6, w * .6): self.rod((x + r * .5, y, z + h * .5), (x + r + .2, y, z + h * .5), .09, 'metal')
            self.part('body')

    def jib(self, foot, base, tip, w=.55, n=11):
        """A lattice crane: its post stands at foot, the arm runs from base to tip."""
        f, a, b = (np.array(p, float) for p in (foot, base, tip)); self.lathe(f, [(1.1, 0), (.95, .4), (.8, a[2] - f[2] - .3), (1.0, a[2] - f[2]), (.9, a[2] - f[2] + .5)], 'paint', 20)
        d = (b - a) / np.linalg.norm(b - a); side = np.cross(d, [0, 0, 1.0]); side /= np.linalg.norm(side); up = np.cross(side, d); c = lambda k, i: a + (b - a) * k / n + (1 - .7 * k / n) * w * ((-side, side, up * 1.4)[i])
        for i in range(3): self.rod(c(0, i), c(n, i), .1, 'paint', r1=.07, seg=6)
        for k in range(n):
            for i in range(3): self.rod(c(k, i), c(k + 1, (i + 1) % 3), .045, 'paint', seg=4)
        self.wires((b, f + [0, 0, a[2] - f[2] + 3.0]), (b, b - [0, 0, 2.2])); self.rod(b - [0, 0, 2.2], b - [0, 0, 2.7], .14, 'metal', seg=6)

    def track(self, a, b, z0, z1, n=14, w=.7):
        """Catapult girder between two points (station, abeam)."""
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); q = np.array([-d[1], d[0]]) * w; P = lambda k, s, z: (*(a + (b - a) * k / n + q * s), z)
        for s in (1, -1):
            for z in (z0, z1): self.rod(P(0, s, z), P(n, s, z), .11, 'metal', seg=6)
            for k in range(n): self.rod(P(k, s, z0 if k % 2 else z1), P(k + 1, s, z1 if k % 2 else z0), .055, 'metal', seg=4)
        for k in range(n + 1): self.rod(P(k, -1, z1), P(k, 1, z1), .06, 'metal', seg=4)

    def breakwater(self, x, half, run, top, h=1.1):
        """A low V-shaped wall across the forecastle, point forward."""
        for s in (1, -1):
            p = [(x - run * t ** 1.4, s * t * half, top(x - run * t ** 1.4) + .1) for t in np.linspace(0, 1, 8)]
            for a, b in zip(p[:-1], p[1:]): self.add([a, b, (b[0] + .35, b[1], b[2] + h), (a[0] + .35, a[1], a[2] + h)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
            for a in p[1:-1:2]: self.rod((a[0] - 1.0, a[1], a[2]), (a[0] + .25, a[1], a[2] + h * .8), .05, 'paint', seg=5)

    def dress(self, o, z0, z1, seed=1):
        """Lockers, ventilation trunks, pipes and ladders along the walls of a deckhouse."""
        g = np.random.default_rng(seed); half = [p for p in o if p[1] > .01]
        for (x0, y0), (x1, y1) in zip(half[:-1], half[1:]):
            ln = math.hypot(x1 - x0, y1 - y0); n = int(ln / 1.7)
            if abs(x1 - x0) < 1.2: continue
            for s in (1, -1):
                for k in range(n):
                    u = (k + g.uniform(.25, .75)) / n; x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u; r = g.random(); e = lambda d: sorted((s * (y - .1), s * (y + d)))
                    if r < .24: self.box(x - .45, x + .45, *e(.42), z0, z0 + g.uniform(.7, 1.1), 'paint', .03)
                    elif r < .42: self.box(x - .28, x + .28, *e(.36), z0 + .3, z1 - .2, 'paint', .02); self.box(x - .22, x + .22, *e(.39), z1 - .8, z1 - .35, 'dark')
                    elif r < .66: self.pipe([(x, s * (y + .09), z0), (x, s * (y + .09), z1)], .06 + .05 * g.random(), 'paint', 7)
                    elif r < .74: self.ladder((x, s * (y + .14), z0), (x, s * (y + .14), z1 + .9))
                    elif r < .84: self.lathe((x, s * (y + .05), z0 + 1.2), [(.34, 0), (.34, .06), (.12, .08), (.12, .28), (.34, .3), (.34, .36)], 'trim', 14, (0, s, 0))
