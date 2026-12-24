"""The boats' guns and gun platforms as seen from an arm's length: the four-inch and three-inch deck guns, the 20 mm Oerlikon on the
submarine mounting (which had no shield), and for each class the platforms, rails and lockers around them.
A gun turns about its zero; in it 'elevate' turns about the trunnions and carries 'recoil', and bare points mark the muzzle, the gunner's eye, the
breech, and where the men stand and hold. They lie level and point forward.
They take the place of the plain ones in <class>.py near to. Metres; x forward, y starboard, z up. A gun's zero is its pivot.
python guns.py [names]   writes ../../boats/guns/<name>.glb and <name>_ao.png (red = shade in corners, green = edges worn by hands and sea)."""
from shiplib import *
pi = math.pi
OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../boats/guns'))

class Fine(Ship):
    def __init__(self, name): super().__init__(name, 0.0); self.at = np.zeros(3); self.nest, self.marks = {}, {}; self.part('body')
    def add(self, verts, faces, mat, smooth=True, raw=False, solid=False):
        v = np.asarray(verts, float).reshape(-1, 3).copy()
        super().add(v + self.at, faces, mat, smooth, raw, solid)

    # ---- finer solids ----
    def rbox(self, x0, x1, y0, y1, z0, z1, mat, r=.012, n=3, axis='z'):
        """Box with rounded corners and eased edges, standing along the given axis."""
        lo, hi = np.array([x0, y0, z0], float), np.array([x1, y1, z1], float); k = 'xyz'.index(axis); i, j = [(1, 2), (2, 0), (0, 1)][k]
        r = min(r, .49 * (hi - lo).min()); rings = []
        for h, s in ((lo[k], r), (lo[k] + r * .3, r * .3), (lo[k] + r, 0), (hi[k] - r, 0), (hi[k] - r * .3, r * .3), (hi[k], r)):
            q = []
            for c, (si, sj) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
                for a in np.linspace(0, pi / 2, n + 1):
                    a += c * pi / 2; p = np.zeros(3); p[k] = h
                    p[i] = (hi[i] if si > 0 else lo[i]) - si * r + (r - s) * math.cos(a); p[j] = (hi[j] if sj > 0 else lo[j]) - sj * r + (r - s) * math.sin(a); q.append(p)
            rings.append(q)
        self.loft(rings, mat)
    def tube(self, pts, r, mat, seg=10, closed=False):
        """One smooth bent tube."""
        p = [np.array(q, float) for q in pts]; n = len(p); r = np.broadcast_to(r, n); u = None; rings = []
        for i in range(n):
            t = (p[(i + 1) % n] - p[i - 1]) if closed else p[min(i + 1, n - 1)] - p[max(i - 1, 0)]; t = t / np.linalg.norm(t)
            if u is None: u = np.cross(t, [0, 0, 1.0] if abs(t[2]) < .9 else [1.0, 0, 0])
            u = u - t * np.dot(u, t); u /= np.linalg.norm(u); w = np.cross(t, u)
            rings.append([p[i] + r[i] * (math.cos(a) * u + math.sin(a) * w) for a in np.linspace(0, 2 * pi, seg, endpoint=False)])
        if closed: rings.append(rings[0])
        self.loft(rings, mat, cap=not closed)
    def bend(self, pts, r, mat, seg=10, rad=.05, n=4):
        """Tube through corner points, each corner rounded."""
        p = [np.array(q, float) for q in pts]; o = [p[0]]
        for a, b, c in zip(p[:-2], p[1:-1], p[2:]):
            q = min(rad, .45 * np.linalg.norm(a - b), .45 * np.linalg.norm(c - b)); s, e = b + (a - b) / np.linalg.norm(a - b) * q, b + (c - b) / np.linalg.norm(c - b) * q
            o += [(1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e for t in np.linspace(0, 1, n + 1)]
        self.tube(o + [p[-1]], r, mat, seg)
    def turn(self, base, prof, mat, axis=(1, 0, 0), seg=28): self.lathe(base, prof, mat, seg, axis)
    def bolt(self, p, axis, r=.012, mat='gun', washer=True):
        if washer: self.lathe(p, [(r * 1.7, 0), (r * 1.7, r * .25), (r * 1.55, r * .35)], mat, 12, axis)
        self.lathe(p, [(r * 1.15, r * .3), (r * 1.15, r * 1.0), (r * .95, r * 1.2)], mat, 6, axis); self.lathe(p, [(r * .6, r * 1.2), (r * .6, r * 1.6), (r * .45, r * 1.75)], mat, 8, axis)
    def ring_of_bolts(self, c, rad, n, axis=(0, 0, 1), r=.012, mat='gun', a0=0.0):
        d = np.array(axis, float); u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
        for k in range(n): a = a0 + 2 * pi * k / n; self.bolt(np.array(c) + rad * (math.cos(a) * u + math.sin(a) * w), axis, r, mat)
    def plate(self, prof, y0, y1, mat):
        """Flat plate cut to an outline of (x, z) points, with a hair of a bevel all round."""
        o = np.array(prof, float); c = o.mean(0); n = len(o); e = .004; i = np.array([p + (c - p) / np.linalg.norm(c - p) * e for p in o])
        v = [(p[0], y0, p[1]) for p in i] + [(p[0], y0 + e, p[1]) for p in o] + [(p[0], y1 - e, p[1]) for p in o] + [(p[0], y1, p[1]) for p in i]
        f = [(a * n + k, a * n + (k + 1) % n, (a + 1) * n + (k + 1) % n, (a + 1) * n + k) for a in range(3) for k in range(n)]
        self.add(v, f + [tuple(reversed(range(n))), tuple(range(3 * n, 4 * n))], mat, True, solid=True)
    def wheel(self, c, r, axis, mat='gun', spokes=5, grip=None, th=.011):
        c = np.array(c, float); d = np.array(axis, float); u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
        q = lambda a, k=1.0: c + r * k * (math.cos(a) * u + math.sin(a) * w)
        self.tube([q(a) for a in np.linspace(0, 2 * pi, 32, endpoint=False)], th, 'steel', 8, True); self.lathe(c - d * .022, [(.02, 0), (.028, .006), (.028, .038), (.016, .046)], mat, 14, d)
        for k in range(spokes): self.tube([c, q(2 * pi * k / spokes, .5), q(2 * pi * k / spokes)], [.010, .008, .007], mat, 6)
        if grip: p = q(.6); self.lathe(p, [(.007, 0), (.007, .02), (.016, .024), (.019, .06), (.015, .11), (.008, .115)], 'wood', 12, d)

    # ---- fittings ----
    def stanchion(self, p, h, out=(1, 0)):
        x, y, z = p; self.lathe(p, [(.052, 0), (.052, .008), (.028, .012), (.028, .07), (.019, .08)], 'paint', 14)
        for k in range(4): a = pi / 4 + k * pi / 2; self.bolt((x + .040 * math.cos(a), y + .040 * math.sin(a), z + .008), (0, 0, 1), .0055, 'paint', False)
        self.lathe(p, [(.0165, .06), (.0165, h - .02)], 'paint', 12)
    def railing(self, pts, h=1.0, wires=(.36, .68), every=2, ends=True):
        """Tube rail round a platform: pts = close-set points of the foot, every = points between stanchions."""
        pts = [np.array(p, float) for p in pts]; up = lambda q: [p + [0, 0, q] for p in pts]
        self.tube(up(h), .021, 'paint', 12)
        for w in wires: self.tube(up(h * w), .012, 'paint', 8)
        for i in range(0, len(pts), every):
            self.stanchion(pts[i], h)
            for w in (*wires, 1.0): r = .023 if w < 1 else .030; self.lathe(pts[i] + [0, 0, h * w - r * .95], [(r * .55, 0), (r * .9, r * .35), (r, r * .95), (r * .9, r * 1.55), (r * .55, r * 1.9)], 'paint', 14)
    def locker(self, x0, x1, y0, y1, z, h, front=1):
        """Watertight ready-use locker: lid on a coaming, hinges, dogs with butterfly nuts, a brass plate."""
        self.rbox(x0, x1, y0, y1, z + .03, z + h, 'paint', .014); self.rbox(x0 - .014, x1 + .014, y0 - .014, y1 + .014, z + h + .004, z + h + .036, 'paint', .012); self.rbox(x0 - .004, x1 + .004, y0 - .004, y1 + .004, z + h - .004, z + h + .006, 'rubber', .002)
        for x in (x0 + .05, x1 - .05):
            for y in (y0 + .04, y1 - .04): self.rbox(x - .02, x + .02, y - .02, y + .02, z, z + .04, 'paint', .004)
        ys = y1 if front > 0 else y0; yb = y0 if front > 0 else y1; m = (x0 + x1) / 2
        for x in np.linspace(x0 + .08, x1 - .08, 3 if x1 - x0 > .5 else 2):
            self.lathe((x - .03, yb - front * .018, z + h + .004), [(.011, 0), (.011, .06)], 'steel', 10, (1, 0, 0)); self.rbox(x - .022, x + .022, min(yb, yb - front * .012), max(yb, yb - front * .012), z + h - .08, z + h + .03, 'paint', .004)
            self.tube([(x, ys + front * .014, z + h - .07), (x, ys + front * .024, z + h + .055)], .006, 'steel', 8); self.lathe((x, ys + front * .024, z + h + .034), [(.012, 0), (.014, .008), (.009, .022)], 'brass', 10)
            for s in (-1, 1): self.rbox(x + s * .012 - .010, x + s * .012 + .010, ys + front * .024 - .003, ys + front * .024 + .003, z + h + .042, z + h + .062, 'brass', .002)
        self.bend([(m - .07, ys, z + h * .55), (m - .07, ys + front * .035, z + h * .55), (m + .07, ys + front * .035, z + h * .55), (m + .07, ys, z + h * .55)], .007, 'steel', 8, .015)
        self.rbox(m - .05, m + .05, min(ys, ys + front * .004), max(ys, ys + front * .004), z + h * .70, z + h * .82, 'brass', .002)
    def round_deck(self, x, r, z, under=True):
        """Bolted round platform of tread plate with a rolled lip, on brackets."""
        a = np.linspace(0, 2 * pi, 72, endpoint=False); o = [(x + r * math.cos(q), r * math.sin(q)) for q in a]
        self.prism(o, z - .012, z, 'deck'); self.tube([(p, q, z - .012) for p, q in o], .024, 'paint', 10, True); self.prism([(x + (r - .03) * math.cos(q), (r - .03) * math.sin(q)) for q in a], z - .09, z - .02, 'paint', cap=False)
        for k in range(28): q = 2 * pi * (k + .5) / 28; self.lathe((x + (r - .07) * math.cos(q), (r - .07) * math.sin(q), z), [(.014, 0), (.011, .005), (.003, .007)], 'deck', 10)
        for s in (-1, 1):       # the joint where the two halves meet
            self.rbox(x - r * .94, x + r * .94, s * .45 - .03, s * .45 + .03, z, z + .006, 'paint', .003)
            for t in np.linspace(-.86, .86, 15): self.lathe((x + r * t, s * .45, z + .005), [(.010, 0), (.008, .004), (.002, .006)], 'paint', 8)

    def base(self, x, z0, z1, r=.62):
        """Fixed stand under a deck gun: bolted flange, ribbed cone, roller path and the toothed training ring."""
        h = z1 - z0; self.turn((x, 0, z0), [(r + .16, 0), (r + .16, .022), (r + .13, .03), (r, .034), (r - .05, .06), (r - .10, h - .10), (r - .06, h - .085), (r - .06, h - .05), (r - .09, h - .045), (r - .09, h - .012)], 'gun', (0, 0, 1), 56)
        self.ring_of_bolts((x, 0, z0 + .026), r + .085, 20, r=.017)
        for k in range(10):
            a = 2 * pi * (k + .5) / 10; u, w = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]) * .010; c = np.array([x, 0, z0]); p = [c + u * (r + .12) + [0, 0, .03], c + u * (r - .06) + [0, 0, .03], c + u * (r - .10) + [0, 0, h * .72], c + u * (r - .06) + [0, 0, h * .72]]
            self.add([q + w for q in p] + [q - w for q in p], [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, 4 + i, 4 + (i + 1) % 4, (i + 1) % 4) for i in range(4)], 'gun', False, solid=True)
        for k in range(80):
            a = 2 * pi * k / 80; u, w = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]); c = np.array([x, 0, z1 - .046]); p = [c + u * (r - .095) + w * .013, c + u * (r - .068) + w * .007, c + u * (r - .068) - w * .007, c + u * (r - .095) - w * .013]
            self.add(p + [q + [0, 0, .030] for q in p], [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, 4 + i, 4 + (i + 1) % 4, (i + 1) % 4) for i in range(4)], 'steel', False, solid=True)

    # ---- the guns ----
    def deck_gun(self, bore, muzzle, k, H):
        """bore = calibre, muzzle = trunnions to muzzle, k = thickness beside the four-inch, H = height of the trunnions. Handwheels stand where the crew's hands are."""
        # turning carriage
        self.turn((0, 0, -.012), [(.50, 0), (.55, .012), (.55, .06), (.50, .075), (.30, .085), (.26, .13), (.10, .135)], 'gun', (0, 0, 1), 48); self.ring_of_bolts((0, 0, .062), .42, 16, r=.013)
        w = .29
        for s in (-1, 1):
            top = [(.13 * math.cos(a), H + .13 * math.sin(a)) for a in np.linspace(-.15, pi + .15, 16)]; self.plate([(.36, .07), (.34, .16), (.17, H - .22)] + top + [(-.17, H - .22), (-.36, .16), (-.38, .07)], s * w - .014, s * w + .014, 'gun')
            for e in (-1, 1): self.tube([(e * .365, s * w, .075), (e * .342, s * w, .16), (e * .172, s * w, H - .22), (e * .132, s * w, H - .03)], .017, 'gun', 8)      # rolled edge
            self.rbox(-.36, .36, s * w - .045 + s * .03, s * w + .045 + s * .03, .062, .082, 'gun', .006)
            for x in (-.30, -.15, 0, .15, .30): self.bolt((x, s * (w + .045), .082), (0, 0, 1), .012)
            for z, r in ((.27, .085), (.27 + (H - .27) * .47, .058)):           # lightening holes with their rims
                self.turn((0, s * (w + .013), z), [(r + .014, 0), (r + .012, .008), (r, .010), (r * .98, .004)], 'gun', (0, s, 0), 28); self.turn((0, s * (w + .0145), z), [(r * .98, 0), (.001, .0006)], 'dark', (0, s, 0), 28)
            # trunnion, its cap square and grease cup
            self.turn((0, s * .17, H), [(.075, 0), (.075, .15), (.066, .155), (.066, .178), (.05, .186), (.02, .188)], 'steel', (0, s, 0), 28); self.turn((0, s * (w + .012), H), [(.112, 0), (.112, .022), (.104, .030), (.080, .032)], 'gun', (0, s, 0), 32)
            self.ring_of_bolts((0, s * (w + .034), H), .095, 6, (0, s, 0), .008); self.lathe((0, s * (w + .02), H + .118), [(.008, 0), (.008, .02), (.014, .022), (.014, .042), (.006, .048)], 'brass', 12)
            # laying and training gear: gearbox, crank and wheel, shaft down to the ring
            self.rbox(-.02, .14, min(s * w, s * (w + .085)), max(s * w, s * (w + .085)), .585, .735, 'gun', .018); self.turn((.06, s * (w + .08), .66), [(.052, 0), (.052, .012), (.030, .018), (.022, .05), (.022, .07)], 'gun', (0, s, 0), 20); self.ring_of_bolts((.06, s * (w + .09), .66), .042, 5, (0, s, 0), .005)
            self.wheel((.06, s * .40, .66), .125, (0, s, 0), spokes=4)
            for q in (-1, 1): self.lathe((.06, s * .40, .66 + q * .05), [(.010, 0), (.010, .012), (.0155, .02), (.0165, .06), (.0135, .115), (.006, .12)], 'wood', 12, (0, s * q, 0))
            self.tube([(.08, s * (w + .045), .59), (.16, s * (w + .055), .36), (.24, s * (w + .065), .14)], .015, 'steel', 10)
            for z, x, y in ((.36, .16, w + .055),): self.rbox(x - .026, x + .026, s * y - .026, s * y + .026, z - .03, z + .03, 'gun', .008)
            self.rbox(.19, .30, s * (w + .07) - .045, s * (w + .07) + .045, .07, .17, 'gun', .014)
        for x, z in ((.29, .19), (-.29, .19), (.20, H - .33), (-.20, H - .33)): self.lathe((x, -w, z), [(.020, 0), (.020, 2 * w)], 'gun', 12, (0, 1, 0))      # cross stays
        self.plate([(.33, .10), (.24, .40), (-.24, .40), (-.35, .10)], -.012, .012, 'gun'); self.rbox(-.10, -.02, w + .014, w + .019, .40, .455, 'brass', .002); self.rbox(-.05, .05, -w - .019, -w - .014, .44, .49, 'brass', .002)
        # elevating arc under the cradle
        self.part('elevate', (0, 0, H)); R = .30
        for x in (0,): self.add([(q * math.sin(a), y, H - q * math.cos(a)) for y in (-.018, .018) for q in (R - .04, R) for a in np.linspace(-.75, .75, 22)], [(i, i + 1, 23 + i, 22 + i) for i in range(21)] + [(66 + i, 67 + i, 45 + i, 44 + i) for i in range(21)] + [(22 + i, 23 + i, 67 + i, 66 + i) for i in range(21)] + [(44 + i, 45 + i, 1 + i, i) for i in range(21)], 'steel', False, solid=True)
        # cradle: a sleeve round the barrel, recoil cylinder below, two run-out cylinders above
        q = lambda *p: [(r * k, x) for r, x in p]; c = (0, 0, H)
        self.turn(c, q((.150, -.46), (.188, -.45), (.192, -.44), (.192, -.40), (.178, -.39), (.178, .46), (.192, .47), (.192, .53), (.180, .54), (.176, .60), (.150, .605)), 'gun', seg=40); self.ring_of_bolts((-.462, 0, H), .170 * k, 12, (-1, 0, 0), .007)
        for x in (-.20, .24): self.turn((x, 0, H), q((.178, -.03), (.196, -.028), (.196, .028), (.178, .03)), 'gun', seg=40)
        z = H - .245 * k; self.turn((0, 0, z), [(.03, -.60), (.045, -.595), (.045, -.55), (.062 * k, -.545), (.088 * k, -.53), (.088 * k, -.49), (.078 * k, -.48), (.078 * k, .56), (.088 * k, .57), (.088 * k, .62), (.055, .635), (.055, .67), (.03, .68)], 'gun', seg=28); self.lathe((.665, 0, z), [(.034, 0), (.034, .03), (.026, .036)], 'steel', 6, (1, 0, 0))
        for x in (-.38, -.05, .34): self.rbox(x - .03, x + .03, -.075 * k, .075 * k, z, H - .12 * k, 'gun', .008)
        for y in (-.095 * k, .095 * k):
            z = H + .215 * k; self.turn((0, y, z), [(.02, -.47), (.036, -.465), (.036, -.43), (.056 * k, -.42), (.056 * k, .60), (.064 * k, .61), (.064 * k, .66), (.036, .675), (.036, .70), (.016, .705)], 'gun', seg=24)
            for x in (-.36, .02, .44): self.turn((x, y, z), [(.057 * k, -.022), (.064 * k, -.018), (.064 * k, .018), (.057 * k, .022)], 'gun', seg=24)
        self.part('recoil', (0, 0, H)); self.nest['recoil'] = 'elevate'
        for y in (-.095 * k, .095 * k): self.tube([(.45, y, H + .215 * k), (.80, y, H + .215 * k)], .014, 'steel', 10)
        self.rbox(.775, .81, -.17 * k, .17 * k, H + .10 * k, H + .27 * k, 'gun', .012)
        # barrel in its hoops, with the swell at the muzzle and the rifled bore
        m = muzzle; j = (m - .6) / 2.7; bx = lambda x: .6 + (x - .6) * j
        self.turn(c, q((.10, -.60), (.140, -.60), (.140, .82), (.134, .835), (.130, bx(1.30)), (.122, bx(1.315)), (.088, bx(2.98)), (.087, bx(3.05)), (.096, bx(3.13)), (.103, bx(3.18)), (.103, m - .04), (.097, m - .008)) + [(.085 * k, m), (bore / 2 + .004, m), (bore / 2, m - .006), (bore / 2, m - .35)], 'barrel', seg=44)
        self.turn((m - .34, 0, H), [(bore / 2, 0), (.001, .001)], 'dark', seg=28)
        for a in np.linspace(0, 2 * pi, 24, endpoint=False):
            f = lambda x, t, r=bore / 2 - .0007: (x, r * math.cos(t), H + r * math.sin(t)); self.add([f(m - .004, a), f(m - .004, a + .13), f(m - .30, a + .36), f(m - .30, a + .23)], [(0, 1, 2, 3)], 'steel', False)
        # breech ring with its block sliding to starboard, firing gear and lever
        b = .185 * k; self.rbox(-.985, -.595, -b, b, H - b * 1.02, H + b * 1.02, 'barrel', .035, 5, 'x'); self.rbox(-.93, -.70, -b - .010, b + .055, H - .105 * k, H + .105 * k, 'steel', .012, 3, 'y'); self.turn((-.984, 0, H), [(.105 * k, 0), (.105 * k, .004), (.098 * k, .006), (.092 * k, .001)], 'steel', (-1, 0, 0), 36)
        self.turn((-.984, 0, H), [(.090 * k, 0), (.090 * k, .003), (.001, .0035)], 'steel', (-1, 0, 0), 36); self.turn((-.985, 0, H), [(.032, 0), (.032, .014), (.022, .022), (.022, .05), (.012, .056)], 'brass', (-1, 0, 0), 20); self.rbox(-1.01, -.985, .045, .085, H - .02, H + .02, 'steel', .004)
        for y in (-1, 1):
            for z in (-1, 1): self.bolt((-.984, y * b * .78, H + z * b * .78), (-1, 0, 0), .012, 'steel')
        hy = b + .03; self.lathe((-.80, hy, H + .02), [(.028, 0), (.028, b * .95), (.034, b * .97), (.034, b * 1.12), (.02, b * 1.18)], 'steel', 18); hz = H + b * 1.08
        self.bend([(-.80, hy, hz), (-.86, hy - .03, hz + .015), (-.93, .12, H + .235), (-.99, .12, H + .245)], .011, 'steel', 10, .03); self.lathe((-.975, .12, H + .243), [(.013, 0), (.018, .012), (.018, .075), (.012, .085)], 'wood', 12, (-1, 0, .1))
        self.part('elevate')
        self.bend([(-.985, 0, H - .02), (-1.02, 0, H - .06), (-.95, -b - .02, H - .13 * k), (-.45, -b - .03, H - .13 * k), (.0, -.24, H - .10)], .006, 'rubber', 7, .05)        # firing lead
        # guard that keeps the crew clear of the recoil, both sides
        for s in (-1, 1): self.bend([(-.42, s * .19 * k, H - .02), (-.46, s * .27, H - .02), (-1.18, s * .27, H - .02), (-1.18, s * .27, H - .26), (-.46, s * .27, H - .26), (-.40, s * .18 * k, H - .20)], .013, 'gun', 10, .06); self.tube([(-.80, s * .27, H - .02), (-.80, s * .27, H - .26)], .010, 'gun', 8)
        # sights: a parallel bar either side, telescope with a rubber eyeguard, open ring and bead over it
        for s in (-1, 1):
            y = s * .43; z = H + .275; self.bend([(.10, s * .18 * k, H + .05), (.10, s * .32, H + .09), (.10, y, H + .16), (.10, y, z - .05)], .017, 'gun', 10, .06); self.rbox(-.07, .33, y - .016, y + .016, z - .075, z - .045, 'gun', .006)
            for x in (.0, .26): self.rbox(x - .016, x + .016, y - .020, y + .020, z - .05, z - .01, 'gun', .006); self.turn((x, y, z), [(.031, -.014), (.036, -.010), (.036, .010), (.031, .014)], 'brass', seg=20)
            self.turn((-.13, y, z), [(.020, 0), (.030, .004), (.034, .02), (.026, .05), (.022, .055)], 'rubber', seg=22); self.turn((-.075, y, z), [(.021, 0), (.021, .035), (.029, .04), (.029, .30), (.026, .305), (.026, .36), (.036, .39), (.036, .455), (.032, .458), (.031, .452)], 'gun', seg=24); self.turn((.372, y, z), [(.031, 0), (.001, .003)], 'glass', seg=20); self.turn((-.128, y, z), [(.014, .002), (.001, .001)], 'glass', seg=14)
            self.turn((.13, y, z + .028), [(.012, 0), (.018, .004), (.018, .022), (.010, .026)], 'brass', (0, 0, 1), 16); f = lambda a, r: (.30, y + r * math.cos(a), z + .095 + r * math.sin(a)); self.tube([(.30, y, z + .03), (.30, y, z + .055)], .005, 'steel', 6)
            for r in (.040, .017): self.tube([f(a, r) for a in np.linspace(0, 2 * pi, 28, endpoint=False)], .0030, 'steel', 6, True)
            for a in (0, pi / 2): self.tube([f(a, .04), f(a, -.04)], .0018, 'steel', 5)
            self.lathe((-.02, y, z + .02), [(.0035, 0), (.0020, .066), (.0032, .0675), (.0032, .073), (.001, .0755)], 'steel', 10)
        # range drum on the port sight
        self.turn((.02, -.375, H + .14), [(.055, 0), (.060, .004), (.060, .030), (.055, .034), (.012, .036), (.012, .05)], 'brass', (0, -1, 0), 32); self.tube([(.02, -.355, H + .14), (.06, -.30, H + .06)], .012, 'gun', 8); self.part('body')
        self.marks = {'muzzle': ('elevate', (m, 0, H)), 'eye': ('elevate', (-.22, -.43, H + .275 + .097)), 'breech': ('elevate', (-1.0, 0, H)), 'layer': (None, (-.30, -.60, 0)), 'trainer': (None, (-.30, .60, 0)), 'loader': (None, (-1.42, -.66, 0)), 'wheel_layer': (None, (.06, -.40, .66)), 'wheel_trainer': (None, (.06, .40, .66))}

    def oerlikon_stand(self):
        self.turn((0, 0, 0), [(.40, 0), (.40, .020), (.385, .028), (.30, .032), (.24, .06), (.20, .16), (.150, .62), (.146, .72), (.170, .735), (.170, .79), (.150, .80)], 'gun', (0, 0, 1), 44); self.ring_of_bolts((0, 0, .026), .345, 12, r=.015)
        for k in range(8):
            a = 2 * pi * k / 8 + pi / 12; u, w = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]) * .007; p = [u * .38 + [0, 0, .03], u * .20 + [0, 0, .03], u * .165 + [0, 0, .40], u * .185 + [0, 0, .40]]
            self.add([q + w for q in p] + [q - w for q in p], [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, 4 + i, 4 + (i + 1) % 4, (i + 1) % 4) for i in range(4)], 'gun', False, solid=True)
        self.turn((0, 0, .55), [(.158, 0), (.172, .006), (.172, .034), (.154, .04)], 'gun', (0, 0, 1), 36); self.wheel((-.27, 0, .46), .095, (-1, 0, 0), spokes=4, grip=True, th=.009); self.tube([(-.15, 0, .46), (-.27, 0, .46)], .014, 'steel', 10); self.rbox(-.215, -.13, -.045, .045, .41, .51, 'gun', .012); self.rbox(-.03, .03, -.171, -.166, .30, .335, 'brass', .002)
    def oerlikon(self, H=1.24):
        self.turn((0, 0, .80), [(.145, 0), (.155, .008), (.155, .05), (.120, .065), (.10, .10), (.085, .12)], 'gun', (0, 0, 1), 36); self.ring_of_bolts((0, 0, .855), .128, 10, r=.007)
        self.bend([(.155, 0, .83), (.21, 0, .83), (.21, 0, .76)], .010, 'steel', 8, .03); self.lathe((.21, 0, .70), [(.012, 0), (.016, .01), (.016, .06), (.010, .068)], 'wood', 10)       # training clamp
        # fork
        for s in (-1, 1):
            rings = []
            for t in np.linspace(0, 1, 10):
                y = s * (.05 + .075 * math.sin(t * pi / 2)); z = .90 + (H - .90) * t; a, b = .075 - .028 * t, .024
                rings.append([(a * math.cos(q) * (1 if abs(math.cos(q)) < .7 else .92), y + b * math.sin(q), z) for q in np.linspace(0, 2 * pi, 20, endpoint=False)])
            self.loft(rings, 'gun'); self.turn((0, s * .088, H), [(.050, 0), (.056, .004), (.056, .058), (.050, .064), (.030, .066), (.030, .082), (.012, .086)], 'gun', (0, s, 0), 28); self.lathe((0, s * .168, H), [(.018, 0), (.018, .014), (.014, .017)], 'steel', 6, (0, s, 0))
        # ---- the gun itself ----
        self.part('elevate', (0, 0, H)); B = H + .075
        self.rbox(-.34, .30, -.062, .062, H - .035, H + .002, 'gun', .012, 3, 'x'); self.turn((0, -.09, H), [(.034, 0), (.034, .18)], 'steel', (0, 1, 0), 24)          # cradle
        self.rbox(-.62, .22, -.056, .056, B - .068, B + .062, 'steel', .016, 4, 'x'); self.rbox(-.665, -.60, -.064, .064, B - .078, B + .070, 'gun', .014, 4, 'x'); self.rbox(.17, .245, -.066, .066, B - .076, B + .070, 'gun', .014, 4, 'x')
        for x in np.linspace(-.52, .10, 6):
            for s in (-1, 1): self.bolt((x, s * .056, B - .045), (0, s, 0), .006, 'steel', False)
        for s in (-1, 1): self.rbox(-.50, .12, s * .058 - .004, s * .058 + .004, B + .008, B + .028, 'gun', .003, 2, 'x'); self.rbox(-.36, -.20, s * .057 - .003, s * .057 + .003, B - .02, B - .004, 'dark', .002, 2, 'x')
        self.turn((-.66, 0, B), [(.052, 0), (.052, .014), (.040, .022), (.040, .05), (.022, .058)], 'gun', (-1, 0, 0), 28); self.rbox(-.09, .05, -.040, .040, H - .30 + .07, H - .035, 'gun', .012)       # ejector chute
        # barrel, the big spring round it, its sleeve and the muzzle
        self.turn((0, 0, B), [(.044, .22), (.044, .27), (.036, .28), (.034, .80), (.050, .805), (.053, .812), (.053, .845), (.048, .852), (.032, .86), (.030, 1.10), (.0235, 1.44), (.0235, 1.47), (.030, 1.475), (.033, 1.485), (.033, 1.56), (.030, 1.566), (.012, 1.567), (.0105, 1.56), (.0105, 1.46)], 'steel', seg=30); self.turn((1.47, 0, B), [(.0105, 0), (.001, .001)], 'dark', seg=16)
        n = 27; self.tube([(.255 + .54 * t / (n * 14), .0535 * math.cos(2 * pi * t / 14), B + .0535 * math.sin(2 * pi * t / 14)) for t in range(n * 14 + 1)], .0068, 'steel', 6)
        # sixty-round drum on top, with its ribs, winding boss and strap
        self.part('drum', (-.158, 0, B + .204)); self.nest['drum'] = 'elevate'; D = B + .062 + .142; self.turn((-.255, 0, D), [(.05, 0), (.128, .002), (.138, .010), (.140, .020), (.140, .034), (.134, .040), (.134, .070), (.140, .076), (.140, .100), (.134, .106), (.134, .146), (.140, .152), (.140, .176), (.136, .186), (.126, .192), (.05, .194)], 'gun', seg=52)
        for a in np.linspace(0, 2 * pi, 8, endpoint=False):
            for x, s in ((-.256, -1), (-.0605, 1)): self.tube([(x, .035 * math.cos(a), D + .035 * math.sin(a)), (x, .122 * math.cos(a), D + .122 * math.sin(a))], .0045, 'gun', 6)
        for x, s in ((-.255, -1), (-.061, 1)): self.turn((x, 0, D), [(.040, 0), (.040, .008), (.030, .014), (.018, .016), (.018, .026), (.010, .029)], 'steel', (s, 0, 0), 24)
        self.tube([(-.158 + .06 * math.cos(a), 0, D + .134 + .055 * math.sin(a)) for a in np.linspace(0, pi, 12)], .0085, 'leather', 8); self.part('elevate'); self.rbox(-.27, -.045, -.05, .05, B + .055, B + .085, 'steel', .008); self.bend([(-.27, .03, B + .075), (-.33, .03, B + .10), (-.33, .03, B + .17)], .006, 'steel', 8, .02)
        # shoulder rests, waist strap, grips
        for s in (-1, 1):
            self.bend([(-.52, s * .055, B - .02), (-.60, s * .10, B - .02), (-.70, s * .19, B - .03), (-.86, s * .19, B - .03)], .014, 'gun', 10, .06)
            arc = [(-.99 + .13 * math.cos(a), s * .19, B - .03 + .15 * math.sin(a)) for a in np.linspace(-1.9, 1.9, 22)]; self.tube(arc, [.012] + [.024] * 20 + [.012], 'rubber', 12); self.tube([(p[0] + .022, p[1], p[2]) for p in arc[3:-3]], .009, 'gun', 8)
            self.bend([(-.48, s * .055, B - .055), (-.48, s * .16, B - .055), (-.48, s * .16, B - .09)], .010, 'gun', 8, .03); self.lathe((-.48, s * .16, B - .215), [(.014, 0), (.020, .010), (.021, .06), (.017, .11), (.011, .125)], 'wood', 14)
        self.bend([(-.455, .16, B - .10), (-.43, .16, B - .115), (-.44, .16, B - .155)], .0045, 'steel', 6, .02); g = [(-1.03, .20 * math.cos(a), B - .17 - .10 * math.sin(a)) for a in np.linspace(0, pi, 14)]; self.tube([(-1.03, .19, B - .16)] + g[1:-1] + [(-1.03, -.19, B - .16)], .008, 'leather', 6)
        # cartwheel sight and its peep. Both are held from the side, and no spoke stands upright: tracer falls straight down from the point of aim and must be seen
        z = B + .235; self.bend([(.12, -.05, B + .05), (.12, -.088, B + .08), (.12, -.088, z), (.12, -.134, z)], .0065, 'steel', 8, .025); f = lambda a, r: (.12, -.250 + r * math.cos(a), z + r * math.sin(a))
        for r in (.115, .078, .040, .012): self.tube([f(a, r) for a in np.linspace(0, 2 * pi, 40 if r > .05 else 20, endpoint=False)], .0011 if r < .11 else .0019, 'steel', 6, True)
        for k in range(8): a = 2 * pi * (k + .5) / 8; self.tube([f(a, .012), f(a, .115)], .0009, 'steel', 5)
        self.bend([(-.46, -.05, B + .05), (-.46, -.150, B + .09), (-.46, -.150, z), (-.46, -.229, z)], .0032, 'steel', 8, .03); self.tube([(-.46, -.250 + .021 * math.cos(a), z + .021 * math.sin(a)) for a in np.linspace(0, 2 * pi, 20, endpoint=False)], .0009, 'steel', 6, True); self.part('body')
        self.marks = {'muzzle': ('elevate', (1.567, 0, B)), 'eye': ('elevate', (-.66, -.250, z)), 'breech': ('elevate', (-.158, 0, D)), 'grip_l': ('elevate', (-.48, -.16, B - .15)), 'grip_r': ('elevate', (-.48, .16, B - .15)), 'layer': (None, (-1.12, 0, 0)), 'loader': (None, (-.35, .72, 0))}

    def vickers(self, H=1.36):
        """Vickers .303 gas-operated gun with its pan, on a pillar socket; carried below when she dived."""
        self.turn((0, 0, 0), [(.115, 0), (.115, .012), (.105, .018), (.052, .024), (.046, .06), (.038, .09), (.036, .92), (.050, .93), (.050, 1.02), (.040, 1.03)], 'gun', (0, 0, 1), 32); self.ring_of_bolts((0, 0, .016), .085, 6, r=.009)
        self.turn((0, 0, 1.03), [(.024, 0), (.024, .12), (.034, .13), (.034, .17), (.022, .18)], 'steel', (0, 0, 1), 24); self.bend([(.045, 0, .975), (.10, 0, .975), (.10, 0, .92)], .007, 'steel', 8, .02); self.lathe((.10, 0, .87), [(.009, 0), (.013, .008), (.013, .045), (.008, .052)], 'wood', 10)
        for s in (-1, 1): self.bend([(0, s * .012, 1.19), (0, s * .050, 1.22), (0, s * .050, H + .015)], .013, 'gun', 10, .035); self.turn((0, s * .040, H), [(.024, 0), (.024, .026), (.016, .030), (.016, .040)], 'steel', (0, s, 0), 18)
        self.part('elevate', (0, 0, H)); B = H + .025
        self.rbox(-.34, .10, -.032, .032, B - .055, B + .040, 'steel', .010, 3, 'x'); self.rbox(-.375, -.33, -.036, .036, B - .060, B + .045, 'gun', .008, 3, 'x'); self.rbox(.09, .135, -.036, .036, B - .058, B + .043, 'gun', .008, 3, 'x'); self.turn((0, -.042, H), [(.018, 0), (.018, .084)], 'steel', (0, 1, 0), 18)
        self.turn((0, 0, B), [(.026, .13), (.026, .17), (.020, .18), (.018, .40), (.014, .56), (.014, .60), (.022, .605), (.024, .62), (.030, .665), (.028, .668), (.010, .64), (.004, .63)], 'barrel', seg=24)
        for x in np.arange(.19, .39, .018): self.turn((x, 0, B), [(.018, 0), (.028, .002), (.028, .006), (.018, .008)], 'barrel', seg=22)      # cooling fins
        self.turn((0, 0, B - .042), [(.012, .10), (.015, .11), (.015, .43), (.020, .435), (.020, .47), (.010, .475)], 'steel', seg=16); self.rbox(.44, .47, -.012, .012, B - .05, B - .008, 'steel', .004)      # gas cylinder
        for x in np.linspace(-.29, .06, 5):
            for s in (-1, 1): self.bolt((x, s * .032, B - .035), (0, s, 0), .004, 'steel', False)
        self.lathe((-.12, .032, B - .008), [(.007, 0), (.007, .045), (.012, .05), (.012, .065), (.006, .07)], 'steel', 12, (0, 1, 0)); self.rbox(-.30, -.06, .031, .035, B - .014, B - .002, 'dark', .001, 2, 'x')
        for s in (-1, 1): self.bend([(-.365, s * .02, B + .02), (-.40, s * .055, B + .02), (-.475, s * .062, B + .02), (-.475, s * .062, B - .015)], .007, 'steel', 8, .02); self.lathe((-.475, s * .062, B - .115), [(.011, 0), (.017, .010), (.018, .05), (.014, .09), (.009, .102)], 'wood', 14)
        self.rbox(-.392, -.375, -.012, .012, B - .035, B + .005, 'steel', .003); self.rbox(-.09, -.01, -.026, .026, B - .11, B - .05, 'gun', .008); self.turn((-.05, 0, B - .34), [(.02, 0), (.050, .02), (.055, .10), (.042, .18), (.034, .235)], 'canvas', (0, 0, 1), 18)      # bag for the empties
        self.part('drum', (-.09, 0, B + .085)); self.nest['drum'] = 'elevate'; D = B + .048; self.turn((-.09, 0, D), [(.03, -.006), (.148, 0), (.155, .006), (.155, .016), (.150, .022), (.150, .050), (.146, .058), (.10, .064), (.045, .068), (.040, .078), (.012, .080)], 'gun', (0, 0, 1), 48)
        for k in range(24): a = 2 * pi * k / 24; self.tube([(-.09 + r * math.cos(a), r * math.sin(a), D + h) for r, h in ((.052, .067), (.10, .0645), (.144, .058), (.1505, .046), (.1505, .024))], .0032, 'gun', 5)
        self.bend([(-.12, 0, D + .070), (-.12, 0, D + .095), (-.06, 0, D + .095), (-.06, 0, D + .070)], .0055, 'leather', 8, .015); self.part('elevate'); z = B + .20; f = lambda a, r: (.12, r * math.cos(a), z + r * math.sin(a))
        self.bend([(.12, .034, B + .02), (.12, .105, B + .05), (.12, .105, z), (.12, .070, z)], .0045, 'steel', 8, .02); self.bend([(-.35, .02, B + .04), (-.35, .070, B + .05), (-.35, .070, z), (-.35, .014, z)], .0035, 'steel', 8, .02)
        for r in (.070, .035, .008): self.tube([f(a, r) for a in np.linspace(0, 2 * pi, 32, endpoint=False)], .0014 if r > .05 else .0008, 'steel', 6, True)
        for k in range(4): a = pi / 2 * (k + .5); self.tube([f(a, .008), f(a, .070)], .0007, 'steel', 5)
        self.tube([(-.35, .013 * math.cos(a), z + .013 * math.sin(a)) for a in np.linspace(0, 2 * pi, 18, endpoint=False)], .0008, 'steel', 6, True); self.part('body')
        self.marks = {'muzzle': ('elevate', (.668, 0, B)), 'eye': ('elevate', (-.50, 0, z)), 'breech': ('elevate', (-.09, 0, D)), 'grip_l': ('elevate', (-.475, -.062, B - .06)), 'grip_r': ('elevate', (-.475, .062, B - .06)), 'layer': (None, (-.72, 0, 0)), 'loader': (None, (-.30, .55, 0))}

    # ---- output: shade in one channel, worn edges in the other ----
    def save(self):
        size = int(os.environ.get('AO', 2048)); os.makedirs(OUT, exist_ok=True); self.build(0, out=OUT)
        if not size: return
        from PIL import Image
        sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.world = bpy.data.worlds.new('w'); sc.world.light_settings.distance = 1.2; got = []
        for kind, samples in (('AO', 64), ('EMIT', 24)):
            sc.cycles.samples = samples; img = bpy.data.images.new(kind, size, size); img.generated_color = (1, 1, 1, 1) if kind == 'AO' else (0, 0, 0, 1); img.colorspace_settings.name = 'Non-Color'
            for m in bpy.data.materials:
                t = m.node_tree; n = t.nodes.new('ShaderNodeTexImage'); n.image = img; t.nodes.active = n
                if kind == 'EMIT':
                    bv, ge, dt, ma, em = (t.nodes.new(q) for q in ('ShaderNodeBevel', 'ShaderNodeNewGeometry', 'ShaderNodeVectorMath', 'ShaderNodeMapRange', 'ShaderNodeEmission')); bv.samples = 8; bv.inputs['Radius'].default_value = .008; dt.operation = 'DOT_PRODUCT'
                    ma.inputs['From Min'].default_value = 1.0; ma.inputs['From Max'].default_value = .80; t.links.new(bv.outputs[0], dt.inputs[0]); t.links.new(ge.outputs['Normal'], dt.inputs[1]); t.links.new(dt.outputs['Value'], ma.inputs['Value']); t.links.new(ma.outputs[0], em.inputs['Color'])
                    t.links.new(em.outputs[0], next(q for q in t.nodes if q.type == 'OUTPUT_MATERIAL').inputs['Surface'])
            bpy.ops.object.bake(type=kind, margin=6); img.filepath_raw = '/tmp/%s_%s.png' % (self.name, kind); img.file_format = 'PNG'; img.save(); got.append(Image.open(img.filepath_raw).convert('L'))
        Image.merge('RGB', (got[0], got[1], Image.new('L', (size, size), 0))).save(os.path.join(OUT, self.name + '_ao.png'))

# ---- platforms: stations measured from the middle of the boat, heights from the waterline, as in each boat's own script ----
def aa_deck(S, x, z, r):
    S.round_deck(x, r, z); S.turn((x, 0, z - 1.55), [(.30, 0), (.28, 1.35), (.40, 1.42), (.40, 1.46)], 'paint', (0, 0, 1), 32)
    for k in range(6):
        a = pi / 6 + k * pi / 3; u, w = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]) * .008; c = np.array([x, 0, z]); p = [c + u * .27 + [0, 0, -.62], c + u * .27 + [0, 0, -.09], c + u * (r - .05) + [0, 0, -.09], c + u * (r - .05) + [0, 0, -.13]]
        S.add([q + w for q in p] + [q - w for q in p], [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, 4 + i, 4 + (i + 1) % 4, (i + 1) % 4) for i in range(4)], 'paint', False, solid=True)
    S.railing([(x - (r - .06) * math.cos(a), (r - .06) * math.sin(a), z) for a in np.linspace(-2.25, 2.25, 37)], 1.0, every=4)
    S.at = np.array([x, 0, z]); S.oerlikon_stand(); S.at = np.array([x, 0, 0])       # two lockers of filled drums, against the rail
    for s in (-1, 1): S.locker(-.36, .20, *sorted((s * (r - .42), s * (r - .16))), z, .36, -s)
    S.at = np.zeros(3)
def platforms(name, L, aa, gun, deck, extra=None):
    S = Fine(name + '_decks'); k = L / 2
    if aa: aa_deck(S, aa[0] - k, aa[1], aa[2])
    S.base(gun[0] - k, deck, gun[1] - .012, .62)
    if extra: extra(S, k)
    S.save()
def t_extra(S, k):
    for s in (-1, 1): S.locker(45.50 - k, 46.12 - k, *sorted((s * .82, s * 1.14)), 3.55, .42, -s)
def s_extra(S, k):
    for s in (-1, 1): S.locker(35.0 - k, 35.6 - k, *sorted((s * .86, s * 1.18)), 3.15, .42, -s)

def gun_4in(): S = Fine('gun_4in'); S.deck_gun(.1016, 3.30, 1.0, .84); S.save()
def gun_3in(): S = Fine('gun_3in'); S.deck_gun(.0762, 2.75, .80, .84); S.save()
def oerlikon(): S = Fine('oerlikon'); S.oerlikon(); S.save()
def oerlikon_stand(): S = Fine('oerlikon_stand'); S.oerlikon_stand(); S.save()
def vickers(): S = Fine('vickers'); S.vickers(); S.save()
def t_class(): platforms('t_class', 83.8, (36.4, 3.6, 1.35), (47.6, 3.8), 3.55, t_extra)
def s_class(): platforms('s_class', 66.1, (27.3, 3.85, 1.15), (37.2, 3.5), 3.15, s_extra)
def u_class(): platforms('u_class', 58.2, None, (31.6, 1.95), 1.55)
def v_class(): platforms('v_class', 62.3, None, (33.5, 2.05), 1.66)
if __name__ == '__main__':
    for n in sys.argv[1:]: globals()[n]()
