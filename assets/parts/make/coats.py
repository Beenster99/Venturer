"""The coats that hang about the boats: a hooded duffel coat with toggles, a long oilskin and a double-breasted reefer jacket. The cloth was cut, sewn and
hung by tailor.py; here it gets its thickness, seams, pockets and fastenings. The duffel follows two wartime coats in the National Maritime Museum
(four wooden toggles on rope loops, patch pockets, a doubled shoulder, a tab at each cuff); the cut of the other two is an estimate."""
import math, os
import numpy as np
from kit import *
import trim

HERE = os.path.dirname(os.path.abspath(__file__)); KIND = {"cloth": ("duffel", "duffel"), "cloth_navy": ("reefer", "coat_navy"), "cloth_oil": ("oilskin", "cloth_oil")}
THICK = dict(duffel=.0050, oilskin=.0016, reefer=.0032, chair=.0032); FAST = dict(duffel=(.13, .27, .42, .57), oilskin=(.12, .29, .46, .63, .80), reefer=(.36, .50), chair=(.36, .50)); LAP = dict(duffel=.045, oilskin=.055, reefer=.095, chair=.095)
TIP, PIT = (.232, -.055), (.30, -.315); DOWN = np.array((math.sin(.62), -math.cos(.62))); IN = np.array((DOWN[1], -DOWN[0]))   # the shoulder, the armpit, along the sleeve and across it, on the flat cloth
BACK, RIGHT, LEFT, TOP = range(4); FAR = (0, 2, 4, 8); _done = {}


def normals(v, f, same):
    n = np.zeros((same.max()+1, 3)); g = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]]); [np.add.at(n, same[f[:, k]], g) for k in range(3)]; n = n[same]; return n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


class Cloth:
    """A hung coat, and the way from a place on its flat pieces to the same place on the folds."""
    def __init__(self, kind, number):
        z = np.load(os.path.join(HERE, f"coats/{kind}_{number}.npz")); v, self.r, f, s, self.own = z["v"].astype(float), z["r"].astype(float), z["f"].astype(int), z["s"].astype(int), z["own"]; n = len(v)
        # close the seams, and let the fastenings be
        fast = (self.own[s[:, 0]] == RIGHT) & (self.own[s[:, 1]] == LEFT); s = s[~fast]; root = np.arange(n)
        for a, b in s:
            while root[a] != a: a = root[a]
            while root[b] != b: b = root[b]
            root[max(a, b)] = min(a, b)
        for _ in range(9): root = root[root]
        _, same = np.unique(root, return_inverse=True); k = np.bincount(same); v = np.stack([np.bincount(same, v[:, i])/k for i in range(3)], 1)[same]
        e = np.unique(np.sort(same[np.concatenate([f[:, :2], f[:, 1:], f[:, [2, 0]]])], axis=1), axis=0); V = np.zeros((same.max()+1, 3)); V[same] = v; deg = np.bincount(e.ravel(), minlength=len(V))[:, None]
        for w in (.5, -.52, .5, -.52):                   # take the grain of the net out of the cloth without shrinking it
            m = np.zeros_like(V); np.add.at(m, e[:, 0], V[e[:, 1]]); np.add.at(m, e[:, 1], V[e[:, 0]]); V += w*(m/np.maximum(deg, 1)-V)
        v = V[same]; turn = self.own[f[:, 0]] == BACK; f[turn] = f[turn][:, ::-1]; top = self.own[f[:, 0]] == TOP
        g = np.cross(v[f[top][:, 1]]-v[f[top][:, 0]], v[f[top][:, 2]]-v[f[top][:, 0]]); out = v[f[top]].mean(1)-v[self.own == TOP].mean(0)
        if (g*out).sum() < 0: f[top] = f[top][:, ::-1]
        self.v, self.f, self.same, self.n = v, f, same, normals(v, f, same)

    def at(self, piece, xy, off=0.0):
        """Points on the folded cloth for places on a flat piece, lifted off it. Returns (points, normals)."""
        xy = np.atleast_2d(np.asarray(xy, float))+(FAR[piece], 0); F = self.f[self.own[self.f[:, 0]] == piece]; q = self.r[F][:, :, :2]; a, b, c = q[:, 0], q[:, 1], q[:, 2]; P, N = [], []
        d = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1])-(b[:, 1]-a[:, 1])*(c[:, 0]-a[:, 0])
        for p in xy:
            u = ((p[0]-a[:, 0])*(c[:, 1]-a[:, 1])-(p[1]-a[:, 1])*(c[:, 0]-a[:, 0]))/d; w = ((b[:, 0]-a[:, 0])*(p[1]-a[:, 1])-(b[:, 1]-a[:, 1])*(p[0]-a[:, 0]))/d; k = np.argmax(np.minimum(np.minimum(u, w), 1-u-w)); t = np.clip([1-u[k]-w[k], u[k], w[k]], 0, 1); t /= t.sum()
            P.append(t @ self.v[F[k]]); m = t @ self.n[F[k]]; N.append(m/max(np.linalg.norm(m), 1e-9))
        P, N = np.array(P), np.array(N); return P+N*np.reshape(off, (-1, 1)) if np.ndim(off) else P+N*off, N


def finish(kind, number, mat):
    c = Cloth(kind, number); p = Part(); t = THICK[kind]; free = np.sort(c.same[np.concatenate([c.f[:, :2], c.f[:, 1:], c.f[:, [2, 0]]])], axis=1); _, k, m = np.unique(free, axis=0, return_index=True, return_counts=True); rim = np.concatenate([c.f[:, :2], c.f[:, 1:], c.f[:, [2, 0]]])[k[m == 1]]
    f = trim.thin(c.v, c.n, np.zeros((len(c.v), 3)), c.f, .0013, .012); used, i = np.unique(f, return_inverse=True); i = i.reshape(-1, 3); v, n = c.v[used], c.n[used]
    p.add(mat, Geo(v, n, None, None, i)); g = trim.thin(c.v, c.n, np.zeros((len(c.v), 3)), c.f, .003, .006); used, i = np.unique(g, return_inverse=True); i = i.reshape(-1, 3); p.add(mat, Geo(c.v[used]-c.n[used]*t, -c.n[used], None, None, i[:, ::-1]))
    a, b = rim[:, 0], rim[:, 1]; A, B, An, Bn = c.v[a], c.v[b], c.n[a], c.n[b]; q = np.stack([A, B, B-Bn*t, A-An*t], 1); m = np.cross(B-A, An); m = -m/np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9); j = np.arange(len(q))[:, None]*4; F = np.concatenate([j+[0, 3, 2], j+[0, 2, 1]]); w = np.cross(q[:, 3]-q[:, 0], q[:, 2]-q[:, 0]); m = np.where((m*w).sum(1, keepdims=True) < 0, -m, m); p.add(mat, Geo(q.reshape(-1, 3), np.repeat(m, 4, 0), None, None, F))

    def seam(piece, pts, r=.0016, off=.0004, gap=.02, what=mat):
        """A seam or a row of stitches that stands a little proud."""
        pts = np.asarray(pts, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; u = np.linspace(0, s[-1], max(3, int(s[-1]/gap)+1)); P, _ = c.at(piece, np.c_[np.interp(u, s, pts[:, 0]), np.interp(u, s, pts[:, 1])], off); p.add(what, sweep(P, r, 5))

    def patch(piece, corners, high=.0045, nx=9, ny=9, sag=0.0):
        """A second thickness of cloth sewn on: corners clockwise from the top left on the flat piece."""
        a, b, d, e = (np.array(q, float) for q in corners); u, w = np.meshgrid(np.r_[0, .012, np.linspace(.06, .94, nx-4), .988, 1], np.r_[0, .012, np.linspace(.06, .94, ny-4), .988, 1]); u, w = u[..., None], w[..., None]; xy = (a*(1-u)+b*u)*(1-w)+(e*(1-u)+d*u)*w; edge = np.ones(u.shape[:2]); edge[[0, -1]] = 0; edge[:, [0, -1]] = 0
        lift = high*edge+sag*edge*np.sin(np.pi*u[..., 0])*(1-w[..., 0])**2-.0008*(1-edge); P, N = c.at(piece, xy.reshape(-1, 2), lift.ravel()); f = _grid(ny, nx); g = np.cross(P[f[:, 1]]-P[f[:, 0]], P[f[:, 2]]-P[f[:, 0]])
        if (g*N[f[:, 0]]).sum() < 0: f = f[:, ::-1]
        p.add(mat, Geo(P, normals(P, f, np.arange(len(P))), None, None, f))

    def button(piece, xy, r=.0105, what="black", eye=True):
        P, N = c.at(piece, [xy], .003); m = frame(P[0], N[0], (0, 1, 0)); p.add(what, lathe([(r*.96, 0), (r, .0018), (r*.94, .0034), (r*.72, .0034), (r*.62, .0016), (0, .0016)] if eye else [(r*.96, 0), (r, .0014), (r*.86, .0040), (r*.5, .0064), (0, .0072)], 18, .0002), m)
        if eye: [p.add("dark", disc(.0012, .0020, 8), m @ T(x, y, 0)) for x in (-.0022, .0022) for y in (-.0022, .0022)]
    lap = LAP[kind]; L = -c.r[c.own == LEFT][:, 1].min()
    for piece, s in ((RIGHT, 1), (LEFT, -1)):
        arm = [(s*x, y) for x, y in (TIP, (.243, -.12), (.256, -.20), PIT)]; seam(piece, arm, .0019 if kind != "oilskin" else .0014)
        cuff = np.array(TIP)+DOWN*(.60 if kind != "oilskin" else .61); w = .165 if kind == "duffel" else .175 if kind == "oilskin" else .150
        if kind != "duffel": seam(piece, [(cuff-DOWN*.028+IN*q)*(s, 1) for q in np.linspace(.004, w-.006, 6)], .0008)
        seam(piece, [(-s*(lap-.012), -y) for y in np.linspace(.11, L-.02, 30)], .0008); seam(piece, [(x, -L+.028) for x in np.linspace(-s*(lap-.012), s*.29, 14)], .0008)
        hip = -.585 if kind == "duffel" else -.66 if kind == "oilskin" else -.50; x0, x1, deep = (.085, .255, .205) if kind == "duffel" else (.115, .265, .19) if kind == "oilskin" else (.13, .265, .055); q = [(s*x0, hip), (s*x1, hip-.004), (s*(x1-.006), hip-deep), (s*(x0+.004), hip-deep)]; patch(piece, q, .0050 if kind == "duffel" else .0024, 11, 11, .010 if kind == "duffel" else .003)
        if kind == "duffel":
            patch(piece, [(s*.088, -.012), (s*.226, -.060), (s*.236, -.165), (s*.066, -.165)], .0034, 11, 9); tab = [(cuff-DOWN*a+IN*b)*(s, 1) for a, b in ((.075, .006), (.075, .070), (.045, .070), (.045, .006))]; patch(piece, tab, .0050, 7, 6); button(piece, (cuff-DOWN*.060+IN*.058)*(s, 1), .008, "teak")
    if kind == "duffel":
        for i, y in enumerate(FAST[kind]):               # a wooden toggle on a rope from the one side, through a loop from the other
            y = -y; tilt = (-.012, .016, -.005, .010)[i]; o, N = c.at(LEFT, [(-.004, y)], .013); ends, _ = c.at(LEFT, [(-.020, y+tilt), (.012, y-tilt)], .013); d = ends[1]-ends[0]; d = d+np.array((0, -.012 if i % 2 else .010, 0)); d /= np.linalg.norm(d); n = N[0]-d*(N[0] @ d); n /= np.linalg.norm(n); up = np.cross(n, d); m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = n, up, d, o[0]
            p.add("teak", lathe([(0, -.0290), (.0042, -.0285), (.0072, -.0200), (.0078, -.0060), (.0056, -.0040), (.0056, .0040), (.0078, .0060), (.0072, .0200), (.0042, .0285), (0, .0290)], 14, .0006), m)
            for q in (-.0045, .0045):
                A, _ = c.at(LEFT, [(x, y+q*w) for x, w in ((-.088, 1), (-.066, 1), (-.044, 1), (-.026, .8))], .0036); p.add("rope", sweep(np.r_[A, [o[0]-n*.003+up*q*.4]], .0026, 7))
                A, _ = c.at(RIGHT, [(x, y+q*w) for x, w in ((.128, 1), (.106, 1), (.084, 1), (.062, 1.1))], .0036); B, _ = c.at(LEFT, [(.034, y+q*1.5), (.016, y+q*1.7)], .0060); p.add("rope", sweep(np.r_[A, B, [o[0]-d*.004+up*q*1.6+n*.004, o[0]-d*.011+n*.007]], .0026, 7))
            for piece, x in ((LEFT, -.080), (RIGHT, .120)): A, N = c.at(piece, [(x, y)], .0040); p.add(mat, box(.030, .024, .0040, .0012), frame(A[0], N[0], (0, 1, 0)))
    elif kind == "oilskin":
        for y in FAST[kind]: button(LEFT, (.030, -y), .0100, "black")
    else:
        for y in (.24, .37, .50):
            for x in (.066, -.066): button(LEFT, (x, -y), .0105, "brass", False)
    if kind == "chair": return p, None
    hang = c.v[c.own == BACK][np.argsort(-c.v[c.own == BACK][:, 1])[:4]].mean(0); return p, hang


def _grid(ny, nx): i = np.arange((ny-1)*nx).reshape(ny-1, nx)[:, :-1].ravel(); return np.concatenate([np.c_[i, i+1, i+nx+1], np.c_[i, i+nx+1, i+nx]])


def coat(seed=1, mat="cloth_navy", h=1.0, w=.42):
    """A coat on its hook. The hook is at the origin with the wall just behind it; h is its size and w how much room it has."""
    kind, paint = KIND[mat]; key = (kind, seed % 2)
    if key not in _done: _done[key] = finish(kind, seed % 2, paint)
    body, top = _done[key]; k = .95*h; m = T(0, -.026, -.034) @ np.diag((k*w/.42*(-1 if seed//2 % 2 else 1), k, k*.86, 1)) @ T(-top[0], -top[1], 0); p = Part()
    p.add("brass", sweep(fillet([(0, .03, -.05), (0, .03, .0), (0, .0, .02), (0, -.02, .0)], .015), .004, 6)); a = (m @ np.append(top, 1))[:3]; p.add(paint, sweep(fillet([(-.020, a[1]-.012, a[2]+.002), (-.012, -.006, .008), (0, .002, .014), (.012, -.006, .008), (.020, a[1]-.012, a[2]+.002)], .008), .0028, 6))
    for name, g in body.items: p.add(name, g.moved(m) if np.linalg.det(m[:3, :3]) > 0 else turned(g, m))
    return p


def over_chair(mat="coat_navy"):
    """The reefer jacket put over the back of a chair. The origin is the middle of the chair's top rail, and the seat is towards +Z."""
    if "chair" not in _done:
        _done["chair"] = finish("chair", 0, mat)[0]
        for _, g in _done["chair"].items:                # room for the padded back, which leans out below
            x, y, z = g.v.T; ease = lambda q: (lambda t: t*t*(3-2*t))(np.clip(q, 0, 1)); g.v = g.v+np.c_[0*x, 0*x, .040*ease((z-.070)/.03)*ease((.30-np.abs(x))/.08)*ease((-.06-y)/.10)*ease((y+.62)/.22)]
    return Part().put(_done["chair"], T(0, .050, -.075))


def turned(g, m):
    """A piece in the mirror: its triangles must be wound the other way."""
    q = g.moved(m); return Geo(q.v, q.n, q.uv, q.w, q.f[:, ::-1])
