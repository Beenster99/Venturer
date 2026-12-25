"""One compartment of a boat: its shell, frames, bulkheads, doors, deck, pipes and lamps. Rooms add their own fittings, then save.

Bow is -Z, starboard +X, deck plates y = 0, and every room shares the boat's origin.
"""
import json, os, sys
from parts import *
from kit import _grid_faces


def door_outline(w=.62, h=1.80, y0=.07, r=None, k=8):
    """Anticlockwise outline of a watertight doorway: straight sides and round ends."""
    r = r or w/2-.001
    return [(x, y+y0+h/2) for x, y in rect(w, h, r, k)]


class Room:
    def __init__(self, name, z0, z1, radius=2.44, seed=76, chunk=1.7, fast=False):
        """radius is the pressure hull's: a number, or a function of z where the hull tapers."""
        self.name, self.z0, self.z1, self.chunk, self.fast = name, z0, z1, chunk, fast
        self.r = radius if callable(radius) else (lambda z: radius)
        self.rnd = np.random.default_rng(seed); self.nodes, self.chunks, self.n_solid = [], {}, 0; self.uv = {}
        self.paint = {}                 # paints this boat uses in place of the usual ones
        self.riveted = True             # False for a welded hull

    # ---------- placing things ----------
    def put(self, part, m=I4, swap=None):
        """Add fixed geometry to the piece of room it stands in, so that unseen pieces are not drawn."""
        if not part.items: return
        if self.paint: swap = {**self.paint, **{k: self.paint.get(v, v) for k, v in (swap or {}).items()}}
        pt = m[:3, 3]
        if np.allclose(pt, 0):
            v = np.concatenate([g.v for _, g in part.items]); pt = (m @ np.append((v.min(0)+v.max(0))/2, 1))[:3]
        k = (int((pt[2]-self.z0+2)//self.chunk), "p" if pt[0] < 0 else "s")
        if k not in self.chunks: self.chunks[k] = Node(f"Fixed_{k[1]}{k[0]}"); self.nodes.append(self.chunks[k])
        self.chunks[k].part.put(part, m, swap)

    def add(self, mat, geo, m=I4): self.put(Part().add(mat, geo), m)

    def solid(self, c, s, yaw=0.0):
        self.nodes.append(Node(f"Solid_{self.n_solid}", T(*c) @ R("y", yaw), None, None, solid=list(s))); self.n_solid += 1

    def node(self, name, m, parent=None, part=None, **meta):
        if self.paint and part is not None: q = Part(); q.put(part, I4, self.paint); part = q
        n = Node(name, m, parent, part, **meta); self.nodes.append(n); return n

    def face(self, name, w, h, m): self.put(plate(self.uv[name], w, h), m)

    def dial(self, d, name, m, turn=0.0, rim="brass", needle_mat="needle", **k):
        """A gauge whose needle stays put. Returns the height of its face."""
        g, z = gauge(d, self.uv[name], rim, **k); self.put(g, m); self.put(needle(d*.36, needle_mat), m @ T(0, 0, z) @ R("z", turn)); return z

    def pointer(self, path, m, part, lo, hi, vlo, vhi, **meta):
        """A needle the game moves, driven by a value in the crew's snapshot."""
        return self.node("Needle_"+path.replace(".", "_")+f"_{len(self.nodes)}", m, None, part, gauge=path, axis=[0, 0, 1], min_deg=lo, max_deg=hi, min_value=vlo, max_value=vhi, **meta)

    def control(self, cid, title, m, part, area, lo=0.0, hi=90.0, axis=(0, 0, 1), slide=None, parent=None, kind="lever", name=None, **meta):
        """Something the crew works. area = (centre, size) of what they point at, in the control's own space."""
        e = dict(control_id=cid, title=title, axis=list(axis), kind=kind, area=[*area[0], *area[1]], **meta); e.update({"slide_m": slide} if slide else {"min_deg": lo, "max_deg": hi})
        return self.node(name or "Ctl_"+cid, m, parent, part, **e)

    def spare(self, k, x, y, z, roll, straps, node=None):
        """Spare torpedo number k in its rack, with the straps that go when it goes. (x, y, z) is its middle. The node's origin is the tip of the
        tail and its nose is towards -Z, the same as in assets/parts/torpedo_mesh.glb, so one can take the other's place."""
        p = Part(); p.put(torpedo(), T(0, 0, -3.29)); p.put(straps, R("z", -roll) @ T(0, 0, -3.29)); (node or self.node)(f"Spare_{k}", T(x, y, z+3.29) @ R("z", roll), None, p, alone=1)

    def leak(self, where, title, m, d=.13, r=.030):
        """A flanged valve that can weep. The wheel is the control; the body is fixed. Pipe along X, wheel towards +Z."""
        s = min(d*.23, r*1.3); self.put(valve(d, stem=.08, s=s, with_wheel=False), m); self.control(f"leak_{where}", title, m @ T(0, 0, s*2.8+.06), handwheel(d, 5, "red_paint", "brass"), ((0, 0, .02), (d*1.3, d*1.3, .12)), 0, -540, kind="valve")

    def extinguisher(self, where, m):
        """Red extinguisher on a bracket, its back towards -Z, foot at the origin."""
        self.put(Part().add("steel", box(.05, .34, .012, .003), T(0, .24, -.07)).add("steel", torus(.064, .005, 24, 6), T(0, .30, 0) @ R("x", 90)).add("steel", torus(.064, .005, 24, 6), T(0, .10, 0) @ R("x", 90)), m)
        g = Part(); g.add("red_paint", lathe([(0, 0), (.053, 0), (.058, .01), (.058, .36), (.044, .42), (.02, .44), (.02, .46)], 26, .003), R("x", -90)); g.add("brass", lathe([(.024, .455), (.024, .485), (.012, .50), (0, .50)], 18, .001), R("x", -90)); g.add("black", sweep(fillet([(0, .47, .01), (0, .47, .07), (.02, .36, .085), (.03, .20, .07)], .03), .007, 8))
        self.control("extinguisher_"+where, "Fire extinguisher", m, g, ((0, .24, .02), (.16, .52, .18)), 0, 0, kind="tool")

    def phone(self, where, m): self.control("telephone_"+where, "Telephone", m, telephone(), ((0, 0, .06), (.24, .24, .16)), 0, 0, kind="telephone")

    # ---------- where the hull is ----------
    def hull(self, side, y, z, out=0.0):
        """Frame on the hull side, +Z into the room, +Y up along the plating."""
        r = self.r(z); a = math.asin(np.clip(y/r, -1, 1)); n = np.array([-side*math.cos(a), -math.sin(a), 0]); return frame(np.array([side*r*math.cos(a), y, z])+n*out, n)

    def over(self, phi, z, out=0.0):
        """Frame overhead, phi degrees from the crown (starboard positive), +Z down into the room, +Y towards the bow."""
        a = math.radians(phi); n = np.array([-math.sin(a), -math.cos(a), 0]); return frame(-n*(self.r(z)-out)+np.array([0, 0, z]), n, (0, 0, -1))

    def pc(self, phi, out, z):
        """Point at phi degrees from the crown, out metres in from the plating."""
        a = math.radians(phi); r = self.r(z)-out; return (r*math.sin(a), r*math.cos(a), z)

    def half(self, y, z=None, out=0.0):
        """Half-breadth of the room at height y."""
        return math.sqrt(max((self.r(self.z0 if z is None else z)-out)**2-y*y, 0))

    # ---------- structure ----------
    def shell(self, mat="cork", frame_mat="cream", skip=None, pitch=.52, low=-93, first=.26, gap=None):
        """gap = (from z, to z, degrees): frames there stop short of the crown, to clear a trunk."""
        zs = np.arange(self.z0, self.z1+.049, .1); ph = np.radians(np.arange(low, -low+.1, 2.5 if not self.fast else 5)); rr = np.array([self.r(z)-.012 for z in zs])[:, None]
        zz, pp = np.meshgrid(zs, ph, indexing="ij"); V = np.stack([rr*np.sin(pp), rr*np.cos(pp), zz], -1).reshape(-1, 3); N = np.stack([-np.sin(pp), -np.cos(pp), 0*pp], -1).reshape(-1, 3)
        f = _grid_faces(len(zs), len(ph), False); c = V[f].mean(1)
        if skip: keep = np.array([not skip(*q) for q in c]); f, c = f[keep], c[keep]
        for a in np.arange(self.z0, self.z1, self.chunk):
            s = f[(c[:, 2] >= a) & (c[:, 2] < a+self.chunk)]
            if len(s): self.add(mat, Geo(V, N, None, None, s))
        for z in np.arange(self.z0+first, self.z1-.1, pitch):
            r = self.r(z); spans = [(low+3, -low-3)] if not gap or not gap[0] < z < gap[1] else [(low+3, -gap[2]), (gap[2], -low-3)]
            t, W, H = .008, .038, .07; sec = [(-W, H-t), (-t/2, H-t), (-t/2, -H), (t/2, -H), (t/2, H-t), (W, H-t), (W, H), (-W, H)]
            p = Part(); rv = rivet(.0085)
            for a0, a1 in spans: a = np.radians(np.arange(a0, a1+.1, 4 if not self.fast else 9)); p.add(frame_mat, sweep(np.stack([(r-.075)*np.sin(a), (r-.075)*np.cos(a), 0*a+z], 1), section=sec, up=(0, 0, 1)))
            q = np.arange(low+5, -low-4, 3.4)
            for s in (-1, 1) if self.riveted else (): p.add(frame_mat, merge([rv.moved(self.over(k, z+s*.022, .147)) for k in q]))
            self.put(p)

    def bulkhead(self, z, side, doors=(), stiff=(), mat="cream", rim=None, below=0.0, thick=.012, back=False):
        """Transverse bulkhead. side = +1 is seen from aft, -1 from forward. doors: (centre x, width, height, sill). back paints the far face too."""
        r = self.r(z)-.02; m = T(0, 0, z) @ (I4 if side > 0 else R("y", 180)); mx = 1 if side > 0 else -1; holes = []
        a0 = math.asin(min(below/r, .95)); a = np.linspace(-a0, math.pi+a0, 73); outline = [(r*math.cos(t), r*math.sin(t)) for t in a]
        for x, w, h, sill in doors: holes.append([(q+mx*x, y) for q, y in door_outline(w, h, sill)][::-1])
        p = Part().add(mat, extrude(outline, thick, .001, back, holes=holes))
        for hole in holes:
            p.add(rim or mat, sweep([(q, y, .024) for q, y in hole], section=[(-.028, -.026), (.028, -.026), (.028, .026), (-.028, .026)], up=(0, 0, 1), closed=True))
        for x in stiff:      # upright stiffeners, broken where a doorway stands
            x *= mx; lo, hi = -below, math.sqrt(max(r*r-x*x, 0))-.05
            for dx, w, h, sill in doors:
                if abs(x-mx*dx) < w/2+.07: lo = h+sill+.07
            if hi-lo < .1: continue
            p.add(mat, box(.012, hi-lo, .07, .002).moved(T(x, (lo+hi)/2, .045))); p.add(mat, box(.06, hi-lo, .010, .002).moved(T(x, (lo+hi)/2, .082)))
            if self.riveted: p.add(mat, merge([rivet(.007).moved(T(x+s, y, .087)) for y in np.arange(lo+.06, hi, .13) for s in (-.02, .02)]))
        self.put(p, m); return m

    def door_leaf(self, x, z, side, w=.62, h=1.80, sill=.07, hinge=1, angle=100, mat="cream", to=None, title="Watertight door", tag=""):
        """A watertight door hung open. hinge = +1 on the starboard side of the opening. It swings towards side."""
        W, H = w+.09, h+.09; g = Part(); out = [(q+hinge*-W/2, y) for q, y in door_outline(W, H, 0)]
        g.add(mat, extrude(out, .022, .006, True)); mid = -hinge*W/2
        g.add("rubber", sweep([(mid+(q-mid)*.94, H/2+(y-H/2)*.975, .024) for q, y in out], .009, 8, closed=True, up=(0, 0, 1)))
        for y in (.32, .5, .68): g.add(mat, box(W*.8, .05, .03, .004).moved(T(mid, H*y, -.012)))
        g.add("steel", box(.03, H*.72, .02, .003).moved(T(mid-hinge*W*.33, H/2, -.012)))
        for y in (.18, .5, .82):    # clips, each with its handle
            g.add("steel", cyl(.018, .06, 12, .001, -.05).moved(T(mid-hinge*W*.40, H*y, 0))); g.add("bright", sweep([(mid-hinge*W*.40, H*y, -.045), (mid-hinge*W*.40, H*y+.14, -.060)], .009, 8))
        for y in (.25, .75): g.add("steel", box(.16, .045, .018, .003).moved(T(-hinge*.06, H*y, -.016))); g.add("steel", cyl(.014, .09, 12, .001, -.045).moved(T(0, H*y, -.006) @ R("x", 90)))
        # The leaf rests shut; its control swings it about its own hinge.
        self.control(f"door_{to}", title, T(x+hinge*W/2, sill-.045, z+side*.035), g, ((mid, H/2, 0), (W, H, .16)), 0, hinge*side*angle, axis=(0, 1, 0), kind="door", name=f"Door_{to}{tag}", body=[mid, H/2, 0, W, H, .05])

    def wall(self, x, z0, z1, h=2.02, face=1, mat="wood", trim="wood_dark", y0=0.0, solid=True, t=.03, plinth=True):
        """A panelled fore-and-aft partition with its framed face towards face * X."""
        L = z1-z0; m = T(x, y0, (z0+z1)/2) @ R("y", 90*face); p = Part().add(mat, box(L, h, t, .002).moved(T(0, h/2, -t/2)))
        n = max(1, int(round(L/.62)))
        for i in range(n+1): p.add(trim, box(.055, h, .018, .003).moved(T(min(max(-L/2+i*L/n, -L/2+.028), L/2-.028), h/2, .008)))
        for y, hh in (((.07, .14),) if plinth else ())+((h*.48, .05), (h-.035, .07)): p.add(trim, box(L, hh, .022, .003).moved(T(0, y, .010)))
        self.put(p, m)
        if solid: self.solid((x-face*t/2, y0+h/2, (z0+z1)/2), (t+.06, h, L))
        return m

    def cross_wall(self, z, x0, x1, h=2.02, face=1, mat="wood", trim="wood_dark", solid=True, y0=0.0):
        """An athwartships partition, its top cut to the curve of the hull."""
        r = self.r(z)-.03; t = .03; xs = np.linspace(x0, x1, 24); top = [min(y0+h, math.sqrt(max(r*r-x*x, 0))) for x in xs]
        out = [(x0, y0), (x1, y0)]+[(x, y) for x, y in zip(xs[::-1], top[::-1])]; m = T(0, 0, z) @ (I4 if face > 0 else R("y", 180))
        if face < 0: out = [(-x, y) for x, y in out][::-1]
        p = Part().add(mat, extrude(out, t, .002, True, -t/2))
        for s in (1, -1):
            for y in (.07+y0, y0+h*.48): p.add(trim, box(x1-x0, .05 if y > .1+y0 else .14, .014, .003).moved(T((x0+x1)/2*(1 if face > 0 else -1), y, s*(t/2+.004))))
        self.put(p, m)
        if solid: self.solid(((x0+x1)/2, y0+h/2, z), (x1-x0, h, t+.05))

    def plates(self, x0, x1, z0, z1, mat="chequer", w=.62, l=1.04, gap=.006, y=0.0, t=.012, lift=True):
        """Loose steel deck plates with finger holes and countersunk screws."""
        nx, nz = max(1, round((x1-x0)/w)), max(1, round((z1-z0)/l)); dx, dz = (x1-x0)/nx, (z1-z0)/nz
        self.add("dark", box(x1-x0, .004, z1-z0, .0005), T((x0+x1)/2, y-t-.004, (z0+z1)/2))
        for i in range(nx):
            for j in range(nz):
                c = T(x0+dx*(i+.5), y-t+self.rnd.normal(0, .0006), z0+dz*(j+.5)) @ R("x", -90) @ R("z", self.rnd.normal(0, .08)); w1, h1 = dx-gap, dz-gap
                holes = [[(q+a, b+e) for q, b in circle(.013, 10, 0, 0, True)] for a, e in ((0, h1*.42), (0, -h1*.42))] if lift else []
                p = Part().add(mat, extrude(rect(w1, h1, .008, 2), t, .0018, holes=holes)); p.add("steel", merge([dome(.008, .0016, 9, 1).moved(T(a*(w1/2-.03), b*(h1/2-.04), t)) for a in (-1, 1) for b in (-1, 1)])); self.put(p, c)

    def floor(self): self.solid((0, -.05, (self.z0+self.z1)/2), (5, .1, self.z1-self.z0+.2))

    def sides(self, x0, x1): z = (self.z0+self.z1)/2; L = self.z1-self.z0; self.solid((x0-.15, 1.0, z), (.3, 2.2, L)); self.solid((x1+.15, 1.0, z), (.3, 2.2, L))

    def outside(self, z0, z1, x0, x1):
        for a, b in ((-2.5, x0), (x1, 2.5)):
            if b-a > .05: self.solid(((a+b)/2, 1.0, (z0+z1)/2), (b-a, 2.2, z1-z0))

    # ---------- services overhead ----------
    def longs(self, phis=(20, 44), density=1.0, out=.155, second=True, side=(-1, 1), z0=None, z1=None):
        """Bundles of pipe that follow the hull, with flanges, unions and hangers."""
        z0 = self.z0+.02 if z0 is None else z0; z1 = self.z1-.02 if z1 is None else z1; rnd = self.rnd; sizes = (.034, .018, .018, .011, .011, .024, .014, .036, .012, .012, .020, .016, .026, .011, .030)
        for s in side:
            ph = phis[0]; k = int(rnd.integers(0, 9))
            while ph < phis[1]:
                r = sizes[k % len(sizes)]; k += 1; half = math.degrees((r+.004)/2.2); ph += half; phi = s*ph; ph += half+rnd.random()*.5/density
                cur = out+r; z = z0; pts = [self.pc(phi, cur, z)]
                while z < z1-.7:
                    z += .55+rnd.random()*1.2
                    if z > z1-.3: break
                    if rnd.random() < .35 and r < .025: nr = out+r+(0 if cur > out+r+.001 else r*2.4+.012); pts += [self.pc(phi, cur, z), self.pc(phi, nr, z+.10)]; cur = nr; z += .1
                    else: pts.append(self.pc(phi, cur, z))
                pts.append(self.pc(phi, cur, z1)); mat = "cream" if rnd.random() < .86 else ("brass", "red_paint", "green_paint", "copper")[int(rnd.random()*4)]
                self.long_pipe(pts, r, mat)
            if second:
                for q, r2, mt in ((phis[0]+3.5, .032, "cream"), (phis[0]+8, .040, "cream"), (phis[0]+12.5, .024, "copper" if s > 0 else "cream"), (phis[0]+17, .030, "cream")):
                    if q < phis[1]: self.long_pipe([self.pc(s*q, out+.10+r2, z) for z in np.arange(z0, z1+.01, (z1-z0)/max(2, round((z1-z0)/1.5)))], r2, mt)
            for z in np.arange(z0+.5, z1-.1, 1.04):
                a = np.arange(phis[0]-1, min(phis[1]+1, phis[0]+20), 3); o = out+(.19 if second else .08); path = [self.pc(s*q, o, z) for q in a]; self.add("steel", sweep(path, section=[(-.012, -.0015), (.012, -.0015), (.012, .0015), (-.012, .0015)], up=(0, 0, 1)))
                for q in (a[0], a[-1]): self.add("steel", sweep([self.pc(s*q, .01, z), self.pc(s*q, o+.01, z)], .006, 8))

    def long_pipe(self, pts, r, mat, every=1.6, n=None):
        """A pipe split between the pieces of room it runs through."""
        path = fillet(pts, r*4, 4); g = sweep(path, r, n or (8 if r < .013 else 12 if r < .025 else 16 if r < .06 else 26), cap=False); c = g.v[g.f].mean(1)[:, 2]
        cuts = np.arange(path[:, 2].min(), path[:, 2].max(), self.chunk)
        for i, a in enumerate(cuts):
            s = g.f[(c >= a-(9 if i == 0 else 0)) & (c < (a+self.chunk if i < len(cuts)-1 else 99))]
            if len(s): self.add(mat, Geo(g.v, g.n, g.uv, g.w, s))
        if every:
            for z in np.arange(path[0, 2]+.3+self.rnd.random(), path[-1, 2]-.15, every*(.8+self.rnd.random()*.6)):
                i = min(max(1, int(np.searchsorted(path[:, 2], z))), len(path)-1); a, b = path[i-1], path[i]; t = (z-a[2])/max(b[2]-a[2], 1e-6); d = b-a
                if d[2] < .02: continue
                self.put(flange(r, mat) if r > .019 else union(r, "brass" if self.rnd.random() < .5 else "cream"), frame(a+d*t, d))

    def looms(self, phis=(-15, 15), n=8, z0=None, z1=None, out=.165):
        """Cables laced together with cord."""
        z0 = self.z0+.05 if z0 is None else z0; z1 = self.z1-.05 if z1 is None else z1
        for phi in phis:
            for k in range(n):
                o = (k % 4-1.5)*.55; w = [self.pc(phi+o+self.rnd.normal(0, .06), out+.0145*(k//4)+.004*abs(math.sin(z*3+k)), z) for z in np.arange(z0, z1+.01, .3)]; self.long_pipe(w, .0068, "cable" if k % 3 else "cream", None, 7)
            for z in np.arange(z0+.2, z1, .4): self.add("rope", torus(.036, .0032, 16, 5), self.over(phi, z, out+.015) @ R("x", 90) @ S(1.15, .72, 1))

    def cross_pipe(self, z, x0, x1, y, r, mat="cream", drop=.32, valves=()):
        self.put(pipe([(x0, y-drop, z), (x0+.18, y, z), (x1-.18, y, z), (x1, y-drop, z)], r, mat)); self.put(flange(r, mat), frame(((x0+x1)/2+.1, y, z), (1, 0, 0)))
        for x, d in valves: self.put(valve(d, wheel="black" if self.rnd.random() < .6 else "steel", stem=.09, s=min(d*.23, r*1.3)), frame((x, y, z), (0, -.72, .69), (0, 1, 0)))

    def droppers(self, n, z0=None, z1=None, ys=(1.86, 1.96), xs=(.72, 1.05)):
        """Valves hung below the pipes on short branches."""
        z0 = self.z0+.4 if z0 is None else z0; z1 = self.z1-.4 if z1 is None else z1
        for i in range(n):
            s = 1 if i % 2 else -1; z = z0+(i+.5+self.rnd.normal(0, .2))*(z1-z0)/n; y = ys[0]+self.rnd.random()*(ys[1]-ys[0]); x = s*(xs[0]+self.rnd.random()*(xs[1]-xs[0])); d = .10+self.rnd.random()*.06
            self.put(pipe([(x*1.25, y+.16, z-.02), (x, y+.03, z)], .016)); self.put(valve(d, wheel=("black", "steel", "brass", "steel")[int(self.rnd.random()*4)], stem=.07, s=.024), frame((x, y, z), (-s*.75, -.55, .3)))

    def boxes(self, n, side=(-1, 1), y=(1.15, 1.6), z0=None, z1=None, out=.18):
        """Junction boxes on the hull side with their conduit."""
        z0 = self.z0+.4 if z0 is None else z0; z1 = self.z1-.4 if z1 is None else z1
        for s in side:
            for i in range(n):
                z = z0+(i+.5+self.rnd.normal(0, .18))*(z1-z0)/n; m = self.hull(s, y[0]+self.rnd.random()*(y[1]-y[0]), z, out); w, h = .14+self.rnd.random()*.14, .14+self.rnd.random()*.14; mt = "black" if self.rnd.random() < .22 else "cream"
                self.put(switch_box(w, h, .09, mt) if self.rnd.random() < .3 else junction_box(w, h, .09, mt, (3, 1)), m)
                self.put(cable_run([[(w*(k/3-.33)*.8, h/2+.02, .036), (w*(k/3-.33)*.8, h/2+.12, .02), (w*(k/3-.33)*.8, h/2+.30, -.05)] for k in range(3)], .0055, "cream"), m)

    # ---------- light ----------
    def lamp(self, name, m, bare=False, energy=.6, reach=3.0, shadow=True, color="white", scale=1.0, part=None, offset=None, spot=None, kind=None):
        p, g = part or (bare_lamp() if bare else bulkhead_lamp()); self.put(p, m @ S(scale)); q = Part(); q.put(g, S(scale), {"lamp_white": "lamp_red" if color == "red" else "lamp_white"})
        self.node(f"Lamp_{color}_{name}", m, None, q, lamp=kind or color, energy=energy, range=reach, shadow=int(shadow), offset=offset if offset is not None else (.16 if bare else .12)*scale, **({"spot": spot} if spot else {}))

    # ---------- finish ----------
    def save(self, path, rays=64):
        tris = {}
        for n in self.nodes:
            for mat, g in n.part.items: tris[mat] = tris.get(mat, 0)+len(g.f)
        print(self.name, "triangles", sum(tris.values()), dict(sorted(tris.items(), key=lambda q: -q[1])[:6]), "nodes", len(self.nodes))
        ao = bake_ao(self.nodes, 20 if self.fast else rays); write_glb(path, self.nodes+shadow_nodes(self.nodes), ao); print("written", os.path.getsize(path)//1048576, "MB")
        if not self.fast and self.name not in ("bridge", "conning_tower"): import trim; trim.trim(path)
        import needles; needles.match(path)
