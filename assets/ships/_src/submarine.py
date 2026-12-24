"""Shared builder for the smaller British boats (U, V and S class). Each boat's own script gives her measurements; the fittings are the same pattern
as on the T-class. Stations are metres from the stern, heights from the surfaced waterline."""
from shiplib import *
pi = math.pi
def curve(xs, ys): return lambda x: interp(x, xs, ys)

class Submarine(Ship):
    def __init__(self, name, length, radius, centre, keel, casing, tail=1.0):
        """radius and centre of the pressure hull, keel depth (negative), casing = height of the casing top along the boat, tail = length of the taper."""
        super().__init__(name, length); self.R, self.C, self.K, self.top, self.t = radius, centre, keel, casing, tail

    # ---- hull ----
    def rad(self, x): return interp(x / self.t, [0, 3, 6, 9, 12, 15, 18, 22, 26], [.04, .18, .335, .47, .605, .73, .84, .943, 1]) * self.R * interp(x, [self.L - 18, self.L - 12], [1, .9])
    def mid(self, x): return interp(x / self.t, [0, 4, 8, 12, 17, 22, 26], [.06, .12, .32, .54, .77, .93, 1]) * self.C
    def hull(self, x_bow, low, high, stem, foot, crown=5, soft=.24):
        """x_bow = where the round hull starts to become the bow; low and high = half-widths under and above water; stem = outline of the bow (height to station)."""
        self.x0, self.low, self.high, self.stem, self.foot, self.crown, self.soft = x_bow, low, high, stem, foot, crown, soft; L = self.L
        xs = sorted(set([0, .15, .5, 1.2, 2.2, 3.5, 5, 7, 9, 11, 13, 15, 18, 20] + list(np.arange(22, x_bow + 4, 3.0)) + [x_bow + 5]))
        self.loft([[(x, self.rad(x) * math.cos(a), self.mid(x) + self.rad(x) * math.sin(a)) for a in np.linspace(0, 2 * pi, 40, endpoint=False)] for x in xs], 'hull')
        self.loft([self.bow_ring(x) for x in list(np.arange(x_bow + 1, L - 5, 1.3)) + [L - 5, L - 4, L - 3, L - 2.2, L - 1.5, L - 1, L - .6, L - .3, L - .1, L]], 'hull')
    def bow_half(self, x, z):
        zb, zt = self.foot(x), self.top(x); t = min(max((z - zb) / (-.6 - zb), 0), 1); lo = self.low(x) * (1 - (1 - t) ** 2.1) ** .55
        k = smooth((z + .75) / 1.35); u = min(max((z - .5) / max(zt - .5, .05), 0), 1); q = lo * (1 - k) + self.high(x) * (1 - u ** self.crown) ** self.soft * (1 - .05 * u) * k
        g = smooth((x - self.x0 - 1) / 7)          # grows out of the round hull and the casing without a step
        if g < 1: r = self.rad(x) - .02; q = q * g + (1 - g) * max(math.sqrt(max(r * r - (z - self.mid(x)) ** 2, 0)), self.wall_of_casing(x, z) - .012 if z > .1 else 0)
        return q
    def wall_of_casing(self, x, z): w, t = self.cw(x), self.top(x); return interp(z, [.2, max(t - 1.0, .5), t - .13, t - .05, t], [w + .20, w + .12, w + .03, w - .03, w - .13])
    def side(self, x, z): return self.wall_of_casing(x, z) if x < self.x0 + 3.5 else self.bow_half(x, z)
    def bow_lean(self, x, z): a = self.L - 9.0; return x if x < a else a + (x - a) * (self.stem(z) - a) / 9.0
    def bow_ring(self, x):
        zb, zt = self.foot(x), self.top(x); zs = [zb + (-.75 - zb) * u for u in (0, .03, .09, .18, .3, .45, .62, .8, 1)] + list(np.linspace(-.5, .5, 6)) + [.5 + (zt - .5) * u for u in (.2, .4, .56, .7, .82, .91, .97, 1)]
        r = [(self.bow_lean(x, z), self.bow_half(x, z), z) for z in zs]; return r + [(a, -b, c) for a, b, c in reversed(r)]
    def saddle(self, x0, x1, bulge):
        def swell(x): return max(0.0, min(1, (x - x0) / 13)) ** .75 if x < (x0 + x1) / 2 else max(0.0, min(1, (x1 - x) / 13)) ** .8
        n = [0, .4, 1.2, 2.5, 4, 6, 8.5, 11, 13]; xs = [x0 + d for d in n] + list(np.arange(x0 + 16, x1 - 14, 3.0)) + [x1 - d for d in reversed(n)]
        for s in (1, -1):
            rows = []
            for x in xs:
                r = []
                for u in np.linspace(0, 1, 19): a = math.radians(52 - 124 * u); q = self.rad(x) + bulge * swell(x) * math.sin(pi * u) ** .6 * (1 - .10 * u) - .03 * (1 - math.sin(pi * u)); r.append((x, s * q * math.cos(a), self.mid(x) + q * math.sin(a)))
                rows.append(r if s < 0 else r[::-1])
            self.loft(rows, 'hull', cap=False, closed=False); self.pipe([(x, s * (self.rad(x) + bulge * swell(x) + .02), self.mid(x) + .05) for x in np.arange(x0 + 10, x1 - 9, 3.0)], .05, 'hull', 5)
            for x in np.arange(x0 + 8, x1 - 7, 3.0): a = math.radians(43); q = self.rad(x) + .34 * bulge * swell(x); self.box(x, x + .5, s * q * math.cos(a) - .12, s * q * math.cos(a) + .12, self.mid(x) + q * math.sin(a) + .16, self.mid(x) + q * math.sin(a) + .2, 'metal')
    def ballast(self, x0, x1, w=.5): z = self.K; self.loft([[(x, w, self.C - self.R * .8), (x, w * .8, q), (x, -w * .8, q), (x, -w, self.C - self.R * .8)] for x, q in ((x0, z + 1.0), (x0 + 2.4, z + .08), (x0 + 3.4, z), (x1 - 3, z), (x1 - 1.6, z + .12), (x1, z + .8))], 'hull')

    def stern(self, y=1.15, zs=-1.5, R=.8, x=4.8, hydro=-.85, span=2.3, deep=-3.0):
        for s in (1, -1):
            self.rod((x + 8, s * y * .85, zs - .25), (x + .3, s * y, zs), .11, 'metal', seg=12)
            for z in (.5, -.2): self.rod((x + 1.6, s * y, zs), (x + 2.3, s * .3, zs + .55 + z), .08, 'hull')
            self.lathe((x + 1.2, s * y, zs), [(.12, 0), (.17, .1), (.17, .6), (.12, .7)], 'hull', 14, (1, 0, 0)); self.part('screw_' + ('s' if s > 0 else 'p'), (x, s * y, zs)); c = np.array([x, s * y, zs])
            self.lathe(c - [.28, 0, 0], [(.02, 0), (.11, .1), (.17, .28), (.15, .55)], 'brass', 16, (1, 0, 0))
            for k in range(3):
                rows = []
                for r, ch, pit in ((.15, .28, 1.0), (.35, .46, .85), (.6, .58, .62), (.8, .5, .48), (.92, .3, .42), (.97, .05, .4)):
                    row = []
                    for u in np.linspace(-.5, .5, 7): w = u * ch; a = k * 2 * pi / 3 + s * (w * math.cos(pit)) / r + s * .25 * (r - .15); row.append((c[0] + R * w * math.sin(pit) + .02, c[1] + R * r * math.cos(a), c[2] + R * r * math.sin(a)))
                    rows.append(row)
                self.loft(rows, 'brass', cap=False, closed=False); self.loft([[(p[0] - .02, p[1], p[2]) for p in reversed(r)] for r in rows], 'brass', cap=False, closed=False)
            self.part('body'); self.rod((3.4, s * (span + .1), hydro), (8.2, s * .8, hydro + .3), .05, 'hull', seg=6)
        self.box(1.2, 5.6, -.09, .09, deep * .72, -.05, 'hull', slope_f=-2.4); self.part('rudder', (2.6, 0, deep / 2))
        o = [(q * .86, z * deep / -3.45) for q, z in ((3.3, -.35), (3.4, -1.2), (3.45, -2.6), (3.2, -3.2), (2.4, -3.45), (1.3, -3.3), (.5, -2.7), (.12, -1.7), (.2, -.8), (.6, -.3))]; n = len(o)
        self.add([(q, s * (.08 if 0 < i < 9 else .05), z) for s in (1, -1) for i, (q, z) in enumerate(o)], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], 'hull', False, solid=True)
        self.part('after_planes', (2.9, 0, hydro)); self.rod((2.9, -span + .4, hydro), (2.9, span - .4, hydro), .08, 'hull')
        for s in (1, -1): self.foil([(3.5, s * .3, hydro), (1.9, s * .3, hydro)], [(3.2, s * span, hydro), (2.1, s * span, hydro)], .10, .05, 'hull')
        self.part('body')

    # ---- casing ----
    def deck_casing(self, cw, stations, slots, gap, gratings, hatches, bitts, cleats, big=()):
        self.cw = cw; stations = [x for x in stations if x < self.x0 + 3.4] + [self.x0 + 3.5]
        def ring(x):
            w, t = cw(x), self.top(x); r = [(x, w + .20, min(.2, t - .2)), (x, w + .12, max(t - 1.0, min(.5, t - .15))), (x, w + .03, t - .13), (x, w - .03, t - .05), (x, w - .13, t)]; return r + [(x, -b, c) for _, b, c in reversed(r)]
        self.loft([ring(x) for x in stations], 'casing')
        for s in (1, -1):
            for x in np.arange(slots[0], slots[1], .72):
                if not gap[0] < x < gap[1] and self.top(x) > .9: self.box(x, x + .4, s * self.side(x + .2, self.top(x) - .36) - .03, s * self.side(x + .2, self.top(x) - .36) + .03, self.top(x) - .40, self.top(x) - .32, 'dark')
            for x in big: self.box(x, x + .8, s * self.side(x + .4, .7) - .04, s * self.side(x + .4, .7) + .04, .55, .82, 'dark')
            for x in np.arange(self.x0 + 6, self.L - 4, .85): self.box(x, x + .3, s * self.bow_half(x, .15) - .02, s * self.bow_half(x + .3, .15) + .02, .10, .19, 'dark')
            for x in cleats: q = (cw(x) if x < stations[-1] else self.high(x) * .8) - .22; self.box(x, x + .5, s * q - .06, s * q + .06, self.top(x), self.top(x) + .12, 'metal')
            for x in bitts: self.lathe((x, s * min(.5, cw(x) * .8), self.top(x) - .1), [(.09, 0), (.08, .37), (.12, .41), (.12, .47)], 'metal', 10)
            self.strip(slots[0], self.L - 6, s * .66 - .01, s * .66 + .01, 'dark', .008, 40)
        for x in np.arange(slots[0] + 1, self.L - 5, 1.8):
            if not gap[0] - .2 < x < gap[1] + .2: self.strip(x - .01, x + .01, -.64, .64, 'dark', .008)
        for x, y in gratings: self.grating(x, y)
        for x in hatches:
            self.lathe((x, 0, self.top(x) - .05), [(.42, 0), (.42, .10), (.36, .15), (.05, .17)], 'casing', 24); self.rod((x - .5, 0, self.top(x) + .1), (x - .38, 0, self.top(x) + .1), .06, 'metal'); self.rod((x - .2, 0, self.top(x) + .14), (x + .2, 0, self.top(x) + .14), .02, 'metal')
    def strip(self, x0, x1, y0, y1, mat, lift=.012, n=1): self.loft([[(x, y1, self.top(x) + lift), (x, y0, self.top(x) + lift)] for x in np.linspace(x0, x1, n + 1)], mat, cap=False, closed=False)
    def grating(self, x, y, a=.9, b=.55):
        self.strip(x, x + a, y - b / 2, y + b / 2, 'dark', .014)
        for d in np.arange(.06, a, .12): self.box(x + d - .015, x + d + .015, y - b / 2, y + b / 2, self.top(x) + .015, self.top(x) + .035, 'metal')
    def capstan(self, x): self.lathe((x, 0, self.top(x) - .02), [(.24, 0), (.19, .06), (.14, .26), (.2, .36), (.2, .42), (.05, .44)], 'metal', 18)
    def anchor(self, x, z=0.0, s=1):
        y = self.bow_half(x, z) + .04; self.rod((x - .6, s * y, z), (x + .35, s * (y - .04), z), .055, 'metal'); self.rod((x + .35, s * y, z - .45), (x + .35, s * (y - .02), z + .45), .08, 'metal')
        for d in (-.45, .45): self.box(x - .05, x + .37, s * y - .08, s * y + .08, z + d - .09, z + d + .09, 'metal')
    def skin(self, x, z, s, off=.012): return (self.bow_lean(x, z), s * (self.bow_half(x, z) + off), z)
    def shutters(self, x, zs, r=.30):
        for s in (1, -1):
            for i, z in enumerate(zs): o = [self.skin(x - i * .5 + 1.1 * math.cos(a), z + r * math.sin(a), s) for a in np.linspace(0, 2 * pi, 22, endpoint=False)]; self.pipe(o + [o[0]], .016, 'dark', 4)
    def recess(self, x0, x1, z0, z1):          # the square opening high in the bow where the plane gear and cable show
        for s in (1, -1):
            xs = np.linspace(x0, x1, 5); r = [[self.skin(x, z, s, .006) for z in np.linspace(z0, z1, 5)] for x in xs]; self.loft([[(a, b, c) for a, b, c in (q if s < 0 else q[::-1])] for q in r], 'dark', cap=False, closed=False)
            o = [self.skin(x, z, s, .02) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1), (x0, z0))]; self.pipe(o, .025, 'hull', 5)
    def fore_planes(self, x, y, z, span=2.0, chord=1.8, guard=0.0):
        for s in (1, -1):
            self.lathe((x, s * (y - .2), z), [(.27, 0), (.27, .27), (.18, .35)], 'metal', 16, (0, s, 0)); self.part('fore_plane_' + ('s' if s > 0 else 'p'), (x, s * y, z))
            self.foil([(x + chord / 2, s * (y + .05), z), (x - chord / 2, s * (y + .05), z)], [(x + chord * .34, s * (y + span), z), (x - chord * .42, s * (y + span), z)], .09, .05, 'hull'); self.rod((x, s * y, z), (x, s * (y + span * .6), z), .09, 'hull', r1=.05); self.part('body')
            if guard:
                t = self.top(x) - .06; o = [(x - 1.9, .0), (x - 1.1, guard * .8), (x - .4, guard), (x + .5, guard), (x + 1.2, guard * .75), (x + 1.9, .0)]
                q = [(a, s * (y - .30), t + h) for a, h in o]; n = len(q); self.add(q + [(a, s * (y - .42), c) for a, _, c in q], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + i + 1, i + 1) for i in range(n - 1)], 'casing', False, solid=True)

    # ---- bridge and everything on it ----
    def tower(self, x0, x1, half, floor, walls, scopes, nose=1.2, tail=1.6, slots=True, lip=.16, base=None):
        """walls = height of the bridge screen along the boat; scopes = (forward, after) stations of the periscopes; base = (x0, x1, half, top) of a wider step underneath."""
        F = floor; self.F = F; z0 = min(self.top(x0), self.top(x1)) - .5
        if base: b = rounded(base[0], base[1], base[2], 1.4, 2.4); self.prism(b, z0, base[3], 'paint', top='deck'); z1 = base[3] - .05
        else: z1 = z0
        br = rounded(x0, x1, half, nose, tail); self.part('body'); self.prism(br, z1, F - .55, 'paint', top='paint'); self.part('bridge'); self.prism(br, F - .56, F, 'paint', top='wood'); self.wall(br, F - .02, [walls(x) for x, y in br], 'paint', .06)
        fx = x1 - nose - .3; fr = sorted([(x, y) for x, y in br if x > fx], key=lambda p: math.atan2(p[1], p[0] - fx + .2)); g = lambda p, k: (fx + (p[0] - fx) * k, p[1] * k)
        self.loft([[(*p, walls(p[0]) - .22), (*g(p, 1 + lip * .8), walls(p[0]) - .10), (*g(p, 1 + lip), walls(p[0]) + .02)] for p in fr], 'paint', cap=False, closed=False); self.loft([[(*g(p, 1 + lip), walls(p[0]) + .02), (*g(p, 1 + lip * .8), walls(p[0]) - .11), (*p, walls(p[0]) - .24)] for p in fr], 'paint', cap=False, closed=False)
        for s in (1, -1):
            for x in np.arange(x0 + tail, x1 - nose - .3, 1.35): self.porthole(x, s * (half - .005), F - .32 + .02, s, r=.11)
            if slots:
                for x in np.arange(x0 + tail * .7, x1 - nose, .8): self.box(x, x + .34, s * half - .03, s * half + .03, self.top(x) + .18, self.top(x) + .28, 'dark')
            self.ladder((x0 + tail + .5, s * (half + .1), self.top(x0) + .1), (x0 + tail + .5, s * (half + .04), walls(x0 + tail + .5)))
            self.box(x1 - nose - .5, x1 - nose - .15, s * half - .1, s * half + .1, F + .4, F + .7, 'red' if s < 0 else 'green'); self.lathe((x1 - nose - 1.6, s * (half - .22), F), [(.05, 0), (.05, 1.45), (.10, 1.5), (.12, 1.58)], 'metal', 10)
        a, b = scopes; T = F + 2.5
        for x in scopes: self.lathe((x, 0, F - .3), [(.36, 0), (.34, .5), (.30, .7), (.27, 2.6), (.33, 2.62), (.33, 2.8), (.22, 2.84)], 'paint', 22)
        self.prism(rounded(b - .55, a + .6, .40, .4, .4), T - .23, T, 'paint'); self.box((a + b) / 2 - .35, (a + b) / 2 + .35, -.10, .10, F + 1.25, T - .22, 'paint')
        for s in (1, -1): self.rail([(b - .35, s * .42, T), (a + .42, s * .42, T)], h=.55, wires=2, step=.9)
        self.ladder(((a + b) / 2, .16, F), ((a + b) / 2, .16, T - .1), w=.34)
        for name, x, r, t in (('periscope_fwd', a, .115, .045), ('periscope_aft', b, .115, .075)):
            self.part(name, (x, 0, F + 2.7)); self.lathe((x, 0, F - 3.95), [(r, 0), (r, 5.95), (t, 6.35), (t, 6.62), (t + .015, 6.64), (t + .015, 6.76), (t * .6, 6.80)], 'metal', 18); self.lathe((x + t + .004, 0, F + 2.74), [(t * .62, 0), (t * .6, .012), (.001, .013)], 'glass', 12, (1, 0, 0), False); self.part('bridge')
        c = x1 - nose; self.lathe((c + .5, 0, F), [(.15, 0), (.11, .1), (.11, .95), (.18, 1.0), (.18, 1.14), (.09, 1.18)], 'metal', 16); self.lathe((c, 0, F - .02), [(.38, 0), (.38, .07), (.3, .1)], 'metal', 20)
        for s in (1, -1): self.lathe((c + .25, s * .5, F), [(.05, 0), (.05, 1.15), (.12, 1.28), (.12, 1.3)], 'brass', 12)
        self.part('watch', (c, 0, F)); self.crew(c + .35, .35, F, .2, 'look', 'duffel'); self.crew(c - .1, -.55, F, -.4, 'look', 'uniform'); self.crew(b - .75, .62, F, 2.2, 'look', 'duffel'); self.crew(b - .7, -.62, F, -2.3, 'look', 'oilskin'); self.part('body'); self.scope = (a, b, T)
    def loop_mast(self, x, y, radar=0.0):
        F = self.F; self.part('mast', (x, y, F)); self.rod((x, y, F - 1), (x, y, F + 2.3), .06, 'metal', seg=10); z = F + 2.7
        for a in np.linspace(0, 2 * pi, 20, endpoint=False): p = lambda q: (x + .32 * math.cos(q), y, z + .32 * math.sin(q)); self.rod(p(a), p(a + pi / 10), .025, 'metal', seg=6, caps=False)
        if radar:
            r = x + radar; self.rod((r, -y, F - 1), (r, -y, F + 3.1), .07, 'metal', r1=.045, seg=10); self.rod((r, -y - .45, F + 3.1), (r, -y + .45, F + 3.1), .03, 'metal', seg=6)
            for d in (-.4, 0, .4): self.rod((r - .25, -y + d, F + 3.1), (r + .25, -y + d, F + 3.1), .018, 'metal', seg=5)
        self.part('body')
    def wires(self, fore, aft, stern_y=.0):
        a, b, T = self.scope; self.wire((a + .55, 0, T - .04), (fore, 0, self.top(fore) + .5), .3); self.rod((fore, 0, self.top(fore) - .1), (fore, 0, self.top(fore) + .55), .045, 'metal')
        for s in (1, -1): self.wire((b - .5, s * .22, T - .04), (aft, s * (.2 + stern_y), self.top(aft) + .4), .3); self.rod((aft, s * (.2 + stern_y), self.top(aft) - .1), (aft, s * (.2 + stern_y), self.top(aft) + .42), .035, 'metal')
    def ensign(self, x, z): self.part('ensign', (x, 0, z)); self.rod((x, 0, z - .7), (x - .4, 0, z + 1.9), .03, 'metal', seg=6); self.part('body')
    def light_gun(self, x, z, r=1.2, z0=1.5):
        self.deck([(x + r * math.cos(a), r * math.sin(a)) for a in np.linspace(0, 2 * pi, 28, endpoint=False)], z, 'deck', .1, 'paint'); self.rod((x, 0, z0), (x, 0, z - .05), .26, 'paint', seg=14)
        for a in (.7, 2.4, 3.9, 5.6): self.rod((x + .25 * math.cos(a), .25 * math.sin(a), z - 1.2), (x + (r - .15) * math.cos(a), (r - .15) * math.sin(a), z - .08), .04, 'paint', seg=6)
        self.rail([(x - (r - .05) * math.cos(a), (r - .05) * math.sin(a), z) for a in np.linspace(-2.2, 2.2, 13)], step=.9); self.part('gun_aa', (x, 0, z)); self.gun_aa(x, 0, z, barrels=1, ln=1.35, elev=12, face=-1); self.box(x - .4, x - .35, -.4, .4, z + .85, z + 1.6, 'paint'); self.part('body')
    def deck_gun(self, x, z, k=.76):
        """Three-inch gun on its pedestal; k = size beside the T-class's four-inch."""
        self.lathe((x, 0, z - .35), [(.85, 0), (.85, .06), (.5, .12), (.42, .4)], 'metal', 24); self.part('gun', (x, 0, z)); g = lambda q: [(a * k, b * k) for a, b in q]
        self.lathe((x, 0, z), g([(.5, 0), (.52, .2), (.34, .3)]), 'gun', 20); c = np.array([x, 0, z + .82 * k + .12]); d = np.array([math.cos(.07), 0, math.sin(.07)])
        for y in (-.34 * k, .34 * k): self.box(x - .4 * k, x + .35 * k, y - .05, y + .05, z + .15, c[2] + .1, 'gun', slope_f=.15, slope_a=.1)
        self.lathe(c - d * k, g([(.10, 0), (.24, .04), (.24, .62), (.21, .66), (.21, 1.5), (.155, 1.6), (.12, 2.9), (.09, 4.75), (.11, 4.8), (.11, 4.98), (.06, 4.985)]), 'gun', 22, d); self.lathe(c + d * 3.99 * k, [(.04, 0), (.001, .001)], 'dark', 14, d, False)
        self.rod(c - d * .2 + [0, 0, .21], c + d * .8 + [0, 0, .21], .07, 'gun', seg=12)
        for y in (-.62 * k, .62 * k): self.box(x - .5, x - .2, y - .15, y + .15, z + .3, z + .34, 'metal'); self.rod((x - .25, y * .6, z + .1), (x - .35, y, z + .3), .03, 'metal'); self.lathe((x + .1, y * .72, c[2] - .1), [(.12, 0), (.12, .03)], 'metal', 14, (0, 1 if y > 0 else -1, 0)); self.rod((x - .4, y * .7, c[2]), (x + .2, y * .7, c[2] + .06), .035, 'gun')
        self.part('body')
    def save(self): self.build(int(os.environ.get('AO', 2048)), out=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../boats/%s/exterior' % self.name)))
