"""Parts that warships share, on top of shiplib: a faired hull, guns in shields, funnels, masts, torpedo tubes, depth charge gear.
Stations are metres from the stern, y to starboard, z up from the waterline."""
from shiplib import *
pi = math.pi

def circ(cx, r, n=28, cy=0.0): return [(cx + r * math.cos(a), cy + r * math.sin(a)) for a in np.linspace(0, 2 * pi, n, endpoint=False)]
def curve(xs, ys): return lambda x: interp(x, xs, ys)
def mirrored(half): return half + [(x, -y) for x, y in reversed(half) if y > .001]     # an outline from its starboard half

class Warship(Ship):
    port, pane = 'dark', 'glass'      # what shows through scuttles and cabin windows; a ship lit at night names others
    aft = (2.2, 1.9)      # how slowly the stern draws in, at the keel and how much more at the deck
    def lines(self, beam, keel, stem, tail, mid, full=(1.75, .62), shoulder=1.3, bilge=.75, flare=.13):
        """keel, stem, tail are curves; full = how full the bow and the stern are."""
        self.B, self.keel, self.stem, self.tail, self.mid, self.full, self.shoulder, self.bilge, self.flare = beam, keel, stem, tail, mid, full, shoulder, bilge, flare
        self.deep = -min(keel(x) for x in np.linspace(0, self.L, 60))
        return self

    def half(self, x, z):
        zk = self.keel(x); up = min(max((z + self.deep) / (self.deep * 2.6), 0), 1); a, b = self.stem(z), self.tail(z)
        if x > self.mid:
            t = (x - self.mid) / (a - self.mid); p = self.full[0] + self.shoulder * up; f = 1 - max(t, 0) ** p if t < 1 else 0
        else:
            t = (self.mid - x) / (self.mid - b); p = self.aft[0] + self.aft[1] * up; k = self.full[1]
            f = 1 - k * max(t, 0) ** p if t < .93 else (1 - k * .93 ** p) * max(1 - ((t - .93) / .07) ** 2, 0) ** .5
        if z < 0:
            d = (z - zk) / max(-zk, .1); f *= 0 if d <= 0 else min(1, (1 - (1 - min(d / self.bilge, 1)) ** 2.3) ** .62)
        return max((self.B / 2 - self.flare + self.flare * smooth(z / 3)) * f, 0.0)

    def lean(self, x, z):
        """Slide the end stations along so that the last one lies on the stem or the stern."""
        n = self.L * .125; m = self.L * .107
        if x > self.L - n: return self.L - n + (x - self.L + n) * (self.stem(z) - self.L + n) / n
        if x < m: return m - (m - x) * (m - self.tail(z)) / (m + .15)
        return x

    def stations(self, a=None, b=None, step=1.8):
        """Close together near the ends, even between."""
        L = self.L; k = L / 90.0
        s = [q * k for q in (-.15 / k, 0, .2, .5, .9, 1.4, 2.2, 3.5, 5)] + list(np.arange(7 * k, L - 6 * k, step * k)) + [L - q * k for q in (5.3, 4.3, 3.3, 2.5, 1.9, 1.4, .9, .5, .2, 0)]
        a = s[0] if a is None else a; b = s[-1] if b is None else b
        return [a] + [x for x in s if a + .25 < x < b - .25 or (x in (s[0], s[1]) and a == s[0] and x > a) or (x > L - 1.5 * k and a < x < b)] + [b]

    def sides(self, xs, top, mat='hull', n=11):
        for sgn in (1, -1):
            rows = []
            for x0 in xs:
                zk, zt = self.keel(x0), top(x0); r = []
                for u in np.linspace(0, 1, n) ** 1.5:
                    z = zk * (1 - u); x = self.lean(x0, z); r.append((x, sgn * self.half(x, z), z))
                for u in np.linspace(0, 1, 9)[1:]: z = zt * u; x = self.lean(x0, z); r.append((x, sgn * self.half(x, z), z))
                rows.append(r)
            self.loft([list(reversed(r)) for r in rows] if sgn < 0 else rows, mat, cap=False, closed=False)

    def weather_deck(self, xs, top, mat='deck', camber=.12):
        rows = []
        for x0 in xs:
            z = top(x0); x = self.lean(x0, z); b = max(self.half(x, z) - .02, .001); rows.append([(x, b * s, z + camber * (1 - s * s) * min(b / 4, 1)) for s in np.linspace(1, -1, 9)])
        self.loft(rows, mat, cap=False, closed=False)

    def deck_break(self, x, low, high, run=3.4):
        """Where the forecastle drops to the main deck: a bulkhead with doors and a curved cut-down in the side."""
        zl, zh = low(x), high(x)
        for sgn in (1, -1):
            r = [(x, sgn * self.half(x, zl), zl)] + [(x - run * math.sin(a), sgn * self.half(x - run * math.sin(a), zl + (zh - zl) * (1 - math.sin(a))), zl + (zh - zl) * (1 - math.sin(a))) for a in np.linspace(0, pi / 2, 9)]
            n = len(r); self.add(r, [tuple(range(n)), tuple(reversed(range(n)))], 'hull', False)
        self.add([(x, self.half(x, z) * s, z) for z, s in ((zl, 1), (zh, 1), (zh, -1), (zl, -1))], [(0, 1, 2, 3)], 'paint', False)
        for y in (-.55, .55): self.box(x - .06, x, y * self.half(x, zl) - .35, y * self.half(x, zl) + .35, zl + .2, zl + 1.95, 'trim')

    def bulkhead(self, x, low, high, doors=(-.45, .45)):
        """A plain wall across the ship where one deck stands higher than the next."""
        zl, zh = low(x), high(x); self.add([(x, self.half(x, z) * s, z) for z, s in ((zl, 1), (zh, 1), (zh, -1), (zl, -1))], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
        for y in doors: self.box(x - .06, x + .06, y * self.half(x, zl) - .35, y * self.half(x, zl) + .35, zl + .2, zl + 1.95, 'trim')

    def hatch(self, x0, x1, half, z, coaming=.9):
        self.box(x0, x1, -half, half, z, z + coaming, 'paint'); n = max(3, int((x1 - x0) / 1.5))
        self.loft([[(x, half + .05, z + coaming - .05), (x, half * .5, z + coaming + .16), (x, 0, z + coaming + .22), (x, -half * .5, z + coaming + .16), (x, -half - .05, z + coaming - .05)] for x in np.linspace(x0 - .05, x1 + .05, n)], 'canvas', cap=False, closed=False)
        for x in np.linspace(x0 + .8, x1 - .8, n): self.rod((x, -half - .06, z + coaming + .1), (x, half + .06, z + coaming + .1), .035, 'metal', seg=5)

    def derrick(self, foot, head, mast_top, r=.17):
        """A cargo boom with its tackle back to the masthead."""
        self.rod(foot, head, r, 'mast', r1=r * .6, seg=10); self.wires((head, mast_top), r=.018); f = np.array(foot, float); h = np.array(head, float); self.rod(h - [0, 0, .1], h - [0, 0, .7], .12, 'metal', seg=6)
        self.wires((h - [0, 0, .7], f + [0, 0, .6]), r=.014)

    def scuttles(self, xs, z, r=.16):
        for x in xs:
            for s in (1, -1): zz = z(x) if callable(z) else z; self.porthole(x, s * self.half(x, zz), zz, s, self.port, r=r, nx=(self.half(x, zz) - self.half(x + .5, zz)) * 2)

    def deck_rail(self, xs, top, inset=.1):
        for s in (1, -1): self.rail([(x, s * max(self.half(x, top(x)) - inset, .02), top(x) + .02) for x in xs])

    def strake(self, x0, x1, z, r=.05):
        for s in (1, -1): self.pipe([(x, s * (self.half(x, z(x) if callable(z) else z) + .03), z(x) if callable(z) else z) for x in np.linspace(x0, x1, 18)], r, 'hull', 5)

    def deck_gear(self, top, bitts, hatches=(), vents=()):
        for x in bitts:
            for s in (1, -1): self.bollards(x, s * (self.half(x, top(x)) - .45), top(x) + .04)
        for x, y in hatches: z = top(x) + .08; self.box(x - .55, x + .55, y - .5, y + .5, z, z + .32, 'paint', .04)
        for x, y in vents: self.cowl(x, y, top(x), .8, .22)

    def anchors(self, x, z, cable_x, deck, size=1.0):
        for s in (1, -1):
            y = self.half(x, z); k = size; self.lathe((x, s * (y - .12), z), [(.42 * k, 0), (.5 * k, .16), (.34 * k, .2)], 'hull', 14, (.25, s, -.1))
            self.rod((x + .1, s * (y + .12), z - .05), (x - .25 * k, s * (self.half(x - .25, z - k) + .16), z - .9 * k), .09 * k, 'dark')
            for d in (-1, 1): self.rod((x - .25 * k, s * (y - .1), z - .85 * k), (x - .25 * k + d * .55 * k, s * (y - .02), z - .45 * k), .1 * k, 'dark', r1=.04)
            zc = deck(cable_x); self.lathe((cable_x, s * .8 * k, zc + .08), [(.42 * k, 0), (.42 * k, .1), (.26 * k, .2), (.24 * k, .55 * k), (.36 * k, .68 * k), (.3 * k, .75 * k)], 'metal', 16)
            self.pipe([(cable_x + .2, s * .95 * k, zc + .16), ((cable_x + x) / 2, s * 1.05 * k, deck((cable_x + x) / 2) + .16), (x - .4, s * min(1.25 * k, self.half(x, deck(x)) - .2), deck(x) + .16)], .07 * k, 'dark', 6)

    def screws(self, xs, ys, z, R=1.15, blades=3):
        for y in ys:
            s = 0 if abs(y) < .1 else (1 if y > 0 else -1); x = xs
            self.rod((x + 10, y * .95, z + .25), (x + .6, y, z), .14 * R, 'hull'); self.rod((x + 1.4, y, z), (x + 1.4, y * .4, z + 1.4 * R), .1 * R, 'hull')
            name = 'screw_' + {1: 's', -1: 'p', 0: 'm'}[s]; self.part(name, (x, y, z)); c = np.array([x, y, z]); self.lathe(c - [.35, 0, 0], [(.02, 0), (.2 * R, .15), (.24 * R, .6)], 'brass', 12, (1, 0, 0))
            for k in range(blades):
                a = k * 2 * pi / blades; q = lambda r, w, dx: c + np.array([dx, r * math.cos(a) - w * math.sin(a), r * math.sin(a) + w * math.cos(a)]) * [1, R / 1.15, R / 1.15]
                self.add([q(.2, -.12, -.1), q(.7, -.38, -.22), q(1.15, -.1, -.1), q(1.12, .15, .1), q(.7, .34, .2), q(.2, .12, .1)], [(0, 1, 2, 3, 4, 5), (5, 4, 3, 2, 1, 0)], 'brass', False)
            self.part('body')

    # ---- marks on the side, and lamps ----
    def mark(self, x0, x1, z0, z1, mat, off=.035):
        """A painted patch that follows the hull on both sides."""
        xs = [x0] + [x for x in self.stations() if x0 + .2 < x < x1 - .2] + [x1]; zs = np.linspace(z0, z1, max(2, int((z1 - z0) / .6) + 1))
        for s in (1, -1):
            r = [[(self.lean(x, z), s * (self.half(self.lean(x, z), z) + off), z) for z in zs] for x in xs]
            self.loft(r if s > 0 else [q[::-1] for q in r], mat, cap=False, closed=False)

    def cross(self, x, z, size=4.2, mat='red', put=None):
        """A red cross of five equal squares, by default on both sides of the hull."""
        a, b = size / 2, size / 6; put = put or self.mark; put(x - b, x + b, z - a, z + a, mat); put(x - a, x - b, z - b, z + b, mat); put(x + b, x + a, z - b, z + b, mat)

    def flag(self, x, y, z, ln, h, rows, lee=-1):
        """A flag blowing aft from its halyard at (x, y), hanging down from z. rows(u, v) gives the cloth's colour, u along and v down, both 0..1."""
        nu, nv = 18, 12; P = lambda i, j: (x + lee * ln * i / nu * .95, y + .16 * ln * (i / nu) ** .8 * math.sin(i / nu * 8.5 + j * .12), z - h * j / nv - .10 * ln * (i / nu) ** 2)
        for i in range(nu):
            for j in range(nv):
                m = rows((i + .5) / nu, (j + .5) / nv); self.add([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], [(0, 1, 2, 3), (3, 2, 1, 0)], m, True)

    def bulb(self, x, y, z, kind=0, r=.09):
        """An electric lamp that burns when the ship is lit: 0 plain, 1 red, 2 green, 3 masthead. Its place is also written into the scene."""
        self.lathe((x, y, z - r), [(.001, 0), (r * .8, r * .4), (r, r), (r * .8, r * 1.6), (.001, r * 2)], 'bulb', 8); self.lamps = getattr(self, 'lamps', []) + [(y, z, self.L / 2 - x, kind)]

    def write_lamps(self):
        p = os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), '..', self.name + '.tscn'); t = [q for q in open(p).read().split('\n') if not q.startswith('lamps = ')]
        t.insert(next(i for i, q in enumerate(t) if q.startswith('model = ')), 'lamps = PackedVector4Array(%s)' % ', '.join('%.2f, %.2f, %.2f, %d' % q for q in self.lamps)); open(p, 'w').write('\n'.join(t))

    # ---- houses ----
    def house(self, o, z0, z1, over=.12, ports=None, port_x=(), doors=(), rail=True, r=.15):
        """A deckhouse with a deck on top that overhangs a little."""
        self.prism(o, z0, z1, 'paint'); c = np.mean(o, 0); o2 = [(x + np.sign(x - c[0]) * over, y + np.sign(y) * over) for x, y in o]
        self.deck(o2, z1 + .06, 'deck', .12, 'paint')
        half = sorted([(x, y) for x, y in o if y > 0]); side = lambda x: interp(x, [p[0] for p in half], [p[1] for p in half])
        for s in (1, -1):
            for x in port_x: self.porthole(x, s * side(x), ports or (z0 + 1.6), s, self.port, r=r)
            for x in doors: self.door(x, s * side(x), z0 - .05, s)
        if rail: self.rail([(x, y, z1 + .06) for x, y in o2], closed=True)

    def windows(self, poly, z0, z1, first, last, centre, wd=.52, gap=.17, mat='glass'):
        for i in range(first, last):
            a, b = np.array(poly[i], float), np.array(poly[i + 1], float); d = b - a; ln = np.linalg.norm(d); d /= ln; nrm = np.array([d[1], -d[0]])
            if np.dot(nrm, (a + b) / 2 - [centre, 0]) < 0: nrm = -nrm
            k = int((ln + gap) / (wd + gap)); st = (ln - k * wd - (k - 1) * gap) / 2
            for j in range(k):
                p = a + d * (st + j * (wd + gap)) + nrm * .012; q = p + d * wd; self.add([(*p, z0), (*q, z0), (*q, z1), (*p, z1)], [(0, 1, 2, 3), (3, 2, 1, 0)], mat, False); f = nrm * .02
                for u, za, w, zb in ((p, z0, q, z0), (p, z1, q, z1), (p, z0, p, z1), (q, z0, q, z1)): self.rod((*(u + f), za), (*(w + f), zb), .025, 'trim', seg=4)

    def bulwark(self, o, z, h=1.0):
        self.wall(o, z, z + h, 'paint', .05)

    # ---- guns ----
    def shield_gun(self, name, x, z, face, prof, width, barrel, ln, el=4, axis=1.35, y=0.0, twin=0.0, back=None):
        """One mounting that turns. prof = the shield's side outline (forward, up) from its front foot over the top; back = closed at the rear."""
        self.lathe((x, y, z), [(width * .92, 0), (width * .92, .12), (width * .7, .2), (width * .66, .65)], 'gun', 24); self.part(name, (x, y, z + .6))
        w = [width * k for k in np.interp(range(len(prof)), [0, 1, len(prof) - 1], [.92, 1, .86])]; rear = prof[-1][0]
        c0 = np.array([x + face * (prof[0][0] + rear) / 2, y, z + 1.2])
        def plate(v):      # the outer skin, and for a shield open at the back an inner one 5 cm in, cut into the same triangles so that they never cross
            v = [np.array(p, float) for p in v]; m = np.mean(v, 0); nrm = np.cross(v[1] - v[0], v[2] - v[0]); nrm /= max(np.linalg.norm(nrm), 1e-9)
            if np.dot(nrm, m - c0) > 0: v = v[::-1]      # station and beam change places on the way to Blender, which mirrors the winding
            else: nrm = -nrm
            n = len(v); fan = [(i, (i + 1) % n, n) for i in range(n)] if n > 4 else [(0, 1, 2), (0, 2, 3)]
            self.add(v + [m], fan, 'paint', False)
            if not back: self.add([p - nrm * .05 for p in v + [m]], [f[::-1] for f in fan], 'paint', False)
        foot = prof[0][1]; P = lambda i, s: (x + face * prof[i][0], y + s * w[i], z + prof[i][1])
        for s in (1, -1):
            r = [P(i, s) for i in range(len(prof))] + [(x + face * rear, y + s * w[-1], z + foot)]; plate(r)
        q = plate
        for i in range(len(prof) - 1): q([P(i, -1), P(i, 1), P(i + 1, 1), P(i + 1, -1)])
        if back: q([(x + face * rear, y - w[-1], z + foot), (x + face * rear, y + w[-1], z + foot), P(len(prof) - 1, 1), P(len(prof) - 1, -1)])
        e = math.radians(el); d = np.array([face * math.cos(e), 0, math.sin(e)])
        for o in (twin if isinstance(twin, tuple) else (-twin, twin) if twin else (0,)):
            c = np.array([x, y + o, z + axis]); b = barrel; lb = max(p[0] for p in prof)
            self.lathe(c - d * ln * .2, [(b * 1.7, 0), (b * 2.3, .05), (b * 2.3, ln * .17), (b * 1.8, ln * .2), (b * 1.8, ln * .2 + lb * .9), (b * 1.45, ln * .2 + lb * 1.05), (b * 1.25, ln * .65), (b, ln * 1.14), (b * 1.18, ln * 1.15), (b * 1.18, ln * 1.195), (b * .6, ln * 1.2)], 'gun', 16, d)
            self.lathe(c + d * ln * 1.001, [(b * .55, 0), (.001, .001)], 'dark', 10, d, False)
        if not back:
            for s in (-1, 1): self.box(x - .5, x + .4, y + s * width * .42 - .08, y + s * width * .42 + .08, z + .6, z + axis + .2, 'gun')
        self.part('body')

    def quad20(self, x, y, z, face=1, el=30):
        self.lathe((x, y, z), [(.75, 0), (.7, .1), (.35, .25), (.35, .8)], 'gun', 16); e = math.radians(el); d = np.array([face * math.cos(e), 0, math.sin(e)])
        for dy in (-.42, .42):
            for dz in (.98, 1.28): c = np.array([x, y + dy, z + dz]); self.rod(c - d * .6, c + d * .4, .06, 'gun', seg=6); self.rod(c + d * .4, c + d * 1.7, .03, 'gun', seg=6)
        self.box(x + face * .35 - .03, x + face * .35 + .03, y - .85, y + .85, z + .5, z + 1.75, 'paint'); self.box(x - .45, x + .2, y - .65, y + .65, z + .7, z + .95, 'gun')

    def tubes(self, name, x, y, z, n, ln=8.3, cal=.27, gap=.68):
        """A bank of torpedo tubes on its turntable, muzzles forward."""
        self.lathe((x, y, z), [(1.1, 0), (1.05, .15), (.7, .2), (.7, .55)], 'paint', 20); self.part(name, (x, y, z + .5))
        for k in range(n):
            o = y + (k - (n - 1) / 2) * gap; a = x - ln * .55; r = cal
            self.lathe((a, o, z + 1.05), [(r * 1.1, 0), (r * 1.2, .1), (r * 1.05, .3), (r * 1.05, ln * .97), (r * 1.18, ln * .975), (r * 1.18, ln), (r * .96, ln), (r * .96, ln - 1)], 'paint', 16, (1, 0, 0), False)
            self.lathe((a + ln * .86, o, z + 1.05), [(r * .95, 0), (r * .65, .6), (.001, .8)], 'dark', 12, (1, 0, 0), False); self.lathe((a, o, z + 1.05), [(r * 1.1, 0), (.001, -.12)], 'paint', 12, (1, 0, 0), False)
            for q in (.25, .5, .75): self.lathe((a + ln * q, o, z + 1.05), [(r * 1.22, 0), (r * 1.22, .12)], 'paint', 16, (1, 0, 0))
        w = n * gap / 2; self.box(x - 1.2, x + 1.2, y - w, y + w, z + .5, z + .78, 'paint'); self.box(x - 1.8, x - .6, y - .4, y + .4, z + 1.35, z + 2.0, 'paint'); self.part('body')

    # ---- funnels and masts ----
    def funnel(self, x, z0, z1, a, b, rake=.08, cap=.9, slope=.0, base=.2):
        """a, b = half length and half breadth; rake leans aft for each metre up; slope tilts the top, higher forward."""
        n = 32; o = lambda z, g, t=0.0: [(x - rake * (z - z0) + (a + g) * np.sign(math.cos(k)) * abs(math.cos(k)) ** .85, (b + g) * math.sin(k)) for k in np.linspace(0, 2 * pi, n, endpoint=False)]
        c1 = x - rake * (z1 - z0); tilt = lambda px, h=0.0: z1 + (px - c1) * slope + h
        self.loft([[(px, py, z) for px, py in o(z, g)] for z, g in ((z0, base), (z0 + .3, base * .3), (z0 + 1.2, 0), (z0 + (z1 - z0) * .6 - a * slope, 0))] + [[(px, py, tilt(px, -cap)) for px, py in o(z1 - cap, 0)]], 'funnel', cap=False)
        rg = [[(px, py, tilt(px, h)) for px, py in o(z1, g)] for g, h in ((0, -cap), (.12, -cap + .03), (.14, -.2), (.06, 0), (-.05, .02), (-.1, -.12), (-.12, -1.4))]
        self.loft(rg, 'soot', cap=False); self.add(rg[-1], [tuple(range(n))], 'dark', False)
        for f in (.35, .62):
            z = z0 + (z1 - z0) * f - a * slope * .5; self.loft([[(px, py, z + h) for px, py in o(z, g)] for g, h in ((0, 0), (.045, .02), (.045, .1), (0, .12))], 'funnel', cap=False)
        self.pipe([(x - a - .1, 0, z0 + .2), (c1 - a - .1, 0, tilt(c1 - a) - .3), (c1 - a - .12, 0, tilt(c1 - a) + .5)], .09, 'paint'); self.pipe([(x + a + .1, .35, z0 + .2), (c1 + a + .1, .35, tilt(c1 + a) + .3)], .08, 'paint')
        self.lathe((c1 + a + .12, .35, z1 - 1.4), [(.12, 0), (.16, .2), (.1, .35)], 'brass', 10); self.ladder((x - .3, b + .06, z0 + .3), (c1 - .2, b + .06, z1 - cap)) 

    def wires(self, *pairs, r=.012):
        for p, q in pairs: self.rod(p, q, r, 'wire', seg=3, caps=False)

    def aerial(self, p, q, d=.5, n=8):
        p, q = np.array(p, float), np.array(q, float); pts = [p + (q - p) * k / n - [0, 0, d * 4 * (k / n) * (1 - k / n)] for k in range(n + 1)]
        self.wires(*zip(pts[:-1], pts[1:]), r=.01)

    def tripod(self, x, z0, z1, zt, legs=(1.6, 1.3), aft=True, r=.19, rake=.06):
        """Main pole to z1 with two struts, then a lighter topmast to zt."""
        m = lambda z: np.array([x - rake * (z - z0), 0, z]); self.rod(m(z0), m(z1), r, 'paint', r1=r * .72, seg=12); self.rod(m(z1), m(zt), r * .5, 'paint', r1=r * .22, seg=8)
        d = -1 if aft else 1
        for s in (1, -1): self.rod((x + d * legs[0], s * legs[1], z0), m(z0 + (z1 - z0) * .88), r * .55, 'paint', r1=r * .4, seg=8)
        return m

    def yard(self, p, half, r=.05): self.rod((p[0], -half, p[2]), (p[0], half, p[2]), r, 'paint', seg=6)

    def rangefinder(self, name, x, z, half=1.6, r=1.0, h=1.2, y=0.0):
        """A turning director hood with its long horizontal arms."""
        self.part(name, (x, y, z)); self.lathe((x, y, z), [(r, 0), (r, h * .7), (r * .8, h), (.05, h * 1.05)], 'paint', 24); self.rod((x + r * .35, y - half, z + h * .6), (x + r * .35, y + half, z + h * .6), .15, 'paint', seg=12)
        for s in (1, -1): self.lathe((x + r * .35 + .1, y + s * (half - .15), z + h * .6), [(.09, 0), (.09, .08)], 'glass', 10, (1, 0, 0))
        for q in (-.45, 0, .45): self.box(x + r * .9, x + r * 1.01, y + q * r - .12, y + q * r + .12, z + h * .4, z + h * .62, 'dark')
        self.part('body')

    def light(self, name, x, y, z, r=.5):
        """Searchlight on its fork, shining forward."""
        self.lathe((x, y, z), [(r * .6, 0), (r * .5, .1), (r * .25, .2)], 'metal', 12); self.part(name, (x, y, z + r * 1.6)); c = z + r * 1.6
        for s in (-1, 1): self.box(x - .08, x + .08, y + s * r * 1.12 - .04, y + s * r * 1.12 + .04, z + .1, c + .05, 'metal')
        self.lathe((x - r * .8, y, c), [(r * .6, 0), (r, r * .3), (r * 1.04, r * 1.7), (r, r * 1.74)], 'metal', 22, (1, 0, 0)); self.lathe((x + r * .88, y, c), [(r * .98, 0), (.001, .02)], 'lamp', 22, (1, 0, 0), False); self.part('body')

    # ---- depth charges ----
    def thrower(self, x, y, z, s):
        self.box(x - .5, x + .5, y - .45, y + .45, z, z + .18, 'metal'); self.rod((x, y, z + .18), (x, y + s * .55, z + 1.0), .16, 'gun', seg=12); self.rod((x, y + s * .5, z + .95), (x, y + s * .72, z + 1.3), .06, 'gun'); self.rod((x - .42, y + s * .82, z + 1.5), (x + .42, y + s * .82, z + 1.5), .23, 'charge', seg=16)
        for k in (0, 1): self.rod((x + 1.05, y - s * (.8 - k * .55), z + .26), (x + 1.9, y - s * (.8 - k * .55), z + .26), .23, 'charge', seg=16)

    def charge_rack(self, x0, x1, y, top):
        for q in (-.38, .38):
            for z in (.35, 1.0): self.rod((x0, y + q, top(x0) + z), (x1, y + q, top(x1) + z + .12), .035, 'metal', seg=5)
            for x in np.linspace(x0, x1, 4): self.rod((x, y + q, top(x)), (x, y + q, top(x) + 1.05), .035, 'metal', seg=5)
        for x in np.arange(x0 + .4, x1 - .1, .56): self.rod((x, y - .42, top(x) + .66), (x, y + .42, top(x) + .66), .23, 'charge', seg=16)

    def men(self, *who):
        for w in who: self.crew(*w)

    def life_raft_stack(self, x, y, z, n=2):
        for k in range(n): self.raft(x, y, z + .22 + k * .42)

SHIELD_127 = [(1.75, .25), (1.95, .95), (1.45, 2.15), (.5, 2.45), (-1.2, 2.45)]     # sloped front of the German 127 mm single mounting
SHIELD_105 = [(1.25, .3), (1.4, .85), (1.0, 1.85), (.3, 2.1), (-.7, 2.1)]
