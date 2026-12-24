"""What every S-class room starts from: her hull, the shared dials, fittings of her own, and the other classes' scripts to borrow from."""
import importlib.util, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BOATS = os.path.join(HERE, "../../.."); sys.path[:0] = [os.path.join(BOATS, "t_class/rooms/make"), os.path.join(HERE, "../../make")]
import faces
from furniture import *
from borrowing import Moved, borrow
from hull import bare

R0 = 2.30                              # pressure hull radius about the deck line, from the builder's drawings
PASS = .40                             # the passage runs this far to starboard of the middle
FAST = "--fast" in sys.argv


def make(name, z0, z1, radius=R0, seed=37):
    rm = Room(name, z0, z1, radius, seed=seed, fast=FAST); rm.uv = faces.uv; return rm


def save(rm): rm.save(os.path.join(HERE, f"../{rm.name}_mesh.glb"))


def u_class(name):
    """A U-class room script, to borrow from. The T-class ones are imported by their plain names."""
    spec = importlib.util.spec_from_file_location("u_"+name, os.path.join(BOATS, f"u_class/rooms/make/{name}.py")); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); return m


def bow(z): return R0-.055*max(0, -20.3-z)
def stern(z): return R0-.42*max(0, (z-12)/13)**2.2


# ---------- fittings of her own ----------
def surface(P, mat, thick=.004, flip=False):
    """Cloth from a grid of points, painted on both sides."""
    N = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); N /= np.linalg.norm(N, axis=-1, keepdims=True)+1e-9
    if (N[..., 1].mean() < 0) != flip: N = -N
    f = _gfr(*P.shape[:2]); v = P.reshape(-1, 3); fn = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]]); n = N.reshape(-1, 3); bad = np.sum(fn*n[f[:, 0]], 1) < 0; f = f.copy(); f[bad] = f[bad][:, ::-1]
    return Part().add(mat, Geo(P, N, None, None, f)).add(mat, Geo(P-N*thick, -N, None, None, f[:, ::-1]))


def _gfr(rows, cols):
    from kit import _grid_faces
    return _grid_faces(rows, cols, False)


def hammock(L=1.75, seed=1, asleep=False):
    """A slung hammock along X, hooks at y = 0: canvas gathered to a ring at each end by its fan of cords. asleep: with someone's blankets humped in it."""
    q = np.random.default_rng(seed); ph = q.random(6)*6; u = np.linspace(0, 1, 34); v = np.linspace(-1, 1, 19); uu, vv = np.meshgrid(u, v, indexing="ij"); half = .27*np.sin(np.pi*np.clip(uu, .03, .97))**.42+.02
    sag = -.40+.24*(2*uu-1)**2; x = (uu-.5)*L; y = sag+.17*np.abs(vv)**2.2*np.sin(np.pi*uu)**.5+.008*np.sin(uu*31+ph[0]+vv*4)*np.sin(vv*9+ph[1]); z = vv*half; p = surface(np.stack([x, y, z], -1), "canvas")
    for e in (0, -1):
        ring_ = np.array([(-1 if e == 0 else 1)*(L/2+.30), 0, 0.0]); p.add("steel", torus(.022, .004, 18, 6), T(*ring_) @ R("x", 90))
        for k in range(0, 19, 2): p.add("rope", sweep([ring_, (x[e, k], y[e, k], z[e, k])], .0030, 5))
        p.add("rope", sweep([ring_, ring_+np.array([np.sign(ring_[0])*.10, .16, 0])], .007, 7))
    for s in (0, -1): p.add("rope", sweep([(x[i, s], y[i, s], z[i, s]) for i in range(0, 34, 3)], .006, 6))
    if asleep:
        uu, vv = np.meshgrid(np.linspace(.16, .90, 30), np.linspace(-1, 1, 17), indexing="ij"); h = .25*np.sin(np.pi*np.clip(uu, .1, .95))**.4; body = .16+.05*np.exp(-((uu-.36)/.10)**2)+.045*np.exp(-((uu-.72)/.06)**2)
        P = np.stack([(uu-.5)*L, -.40+.24*(2*uu-1)**2+.03+body*np.sqrt(np.clip(1-vv**2, 0, 1))+.010*np.sin(uu*40+vv*5+ph[2])+.008*np.sin(vv*13+uu*9+ph[3]), vv*h*.86], -1); p.put(surface(P, ("blanket", "cloth_navy")[seed % 2]))
        p.put(cushion(.36, .30, .09, "canvas"), T(-L*.34, -.285, 0) @ R("z", 12))
    return p


def rolled(L=1.15, mat="canvas"):
    """A hammock lashed up for the day with seven turns, along X."""
    xs = np.linspace(-L/2, L/2, 22); rr = [.02+.085*max(math.cos(x/L*math.pi), 0)**.5 for x in xs]; p = Part(); p.add(mat, sweep([(x, 0, 0) for x in xs], .1, 14, radii=rr))
    for x in np.linspace(-.41, .41, 7)*L: p.add("rope", torus(.02+.085*math.cos(x/L*math.pi)**.5+.003, .005, 18, 5), T(x, 0, 0) @ R("y", 90))
    return p


def cot(L=1.80, d=.60, seed=1, mat="blanket", made=True):
    """A pipe cot along X: canvas laced to a bent tube with cord. Back edge at z = 0. Made up with a mattress, or bare and showing its lacing."""
    p = Part(); f = fillet([(-L/2, 0, .02), (L/2, 0, .02), (L/2, 0, d), (-L/2, 0, d)], .07, 6, True); p.add("white_worn", sweep(f, .017, 12, closed=True)); a, b = L/2-.07, d/2-.07; uu, vv = np.meshgrid(np.linspace(-1, 1, 25), np.linspace(-1, 1, 11), indexing="ij")
    p.put(surface(np.stack([uu*a, -.035*(1-uu**4)*(1-vv**2), d/2+.01+vv*b], -1), "canvas"))
    for x in np.linspace(-a+.04, a-.04, 19): [p.add("rope", sweep([(x, 0, d/2+.01+s*b), (x+.03, .004, d/2+.01+s*(b+.066))], .0028, 5)) for s in (-1, 1)]
    for z in np.linspace(-b+.04, b-.04, 6): [p.add("rope", sweep([(s*a, 0, d/2+.01+z), (s*(a+.066), .004, d/2+.01+z+.02)], .0028, 5)) for s in (-1, 1)]
    if made: p.put(mattress(L-.10, d-.08, .09, mat, seed), T(0, .004, d/2+.01))
    return p


def kitlocker(L=.9, h=.42, d=.36, doors=2, mat="grey"):
    """A riveted sheet-steel locker with a canvas pad on it, which is also the seat. Its face is at +Z."""
    p = Part(); p.add(mat, box(L, h, d, .005), T(0, h/2, 0)); w = L/doors
    for i in range(doors):
        x = (i+.5)*w-L/2; p.add(mat, box(w-.03, h-.09, .010, .004), T(x, h/2-.01, d/2+.004)); p.add("steel", merge([rivet(.005).moved(T(x+a*(w/2-.035), h/2-.01+b*(h/2-.065), d/2+.009)) for a in (-1, 1) for b in (-1, 0, 1)])); p.add("brass", torus(.015, .003, 14, 6), T(x+w*.30, h/2+.02, d/2+.014))
    p.put(cushion(L-.02, d-.02, .045, "canvas"), T(0, h, 0)); return p


def mess_table(L=1.6, w=.52, h=.73):
    """A scrubbed deal table hung on two iron rods, with a raised edge. Long side along X."""
    p = Part(); n = 4
    for i in range(n): p.add("teak", box(L, .026, w/n-.003, .003), T(0, h-.013, (i+.5)*w/n-w/2))
    for s in (-1, 1): p.add("wood", box(L+.02, .045, .016, .003), T(0, h-.008, s*(w/2+.006))); p.add("wood", box(.016, .045, w, .003), T(s*(L/2+.006), h-.008, 0)); p.add("steel", box(.03, .012, w-.06, .002), T(s*L*.36, h-.032, 0))
    return p


def hung(RM, x, z, h=.73, w=.52, L=1.6):
    """The rods a mess table hangs by. The table's long side is along the boat."""
    for q in (-1, 1):
        for s in (-1, 1): top = RM.half(x+s*w*.36, z, .06); RM.add("bright", sweep([(x+s*w*.36, h-.03, z+q*L*.36), (x+s*w*.36, top, z+q*L*.36)], .0085, 8)); RM.add("brass", lathe([(0, 0), (.020, 0), (.020, .006), (.010, .014), (0, .014)], 16, .001), T(x+s*w*.36, h, z+q*L*.36) @ R("x", -90))
