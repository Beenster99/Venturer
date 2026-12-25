"""Small solid-modelling kit for Venturer's boats: bevelled lathes, extrusions and swept pipes, written out as GLB.

Coordinates are Godot's: metres, +X starboard, +Y up, -Z towards the bow. Parts are modelled facing +Z.
Vertex colour carries R = ambient occlusion, G = edge wear, B = a random tint per part; assets/parts/surface.gdshader reads it.
"""
import json, math, struct
import numpy as np
import mapbox_earcut as earcut

rng = np.random.default_rng(1942)
I4 = np.eye(4)


# ---------- transforms ----------
def T(x=0.0, y=0.0, z=0.0):
    m = np.eye(4); m[:3, 3] = (x, y, z); return m


def R(axis, deg):
    a = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}.get(axis, axis) if isinstance(axis, str) else axis
    x, y, z = np.asarray(a, float) / np.linalg.norm(a)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); t = 1 - c
    m = np.eye(4)
    m[:3, :3] = [[t*x*x+c, t*x*y-s*z, t*x*z+s*y], [t*x*y+s*z, t*y*y+c, t*y*z-s*x], [t*x*z-s*y, t*y*z+s*x, t*z*z+c]]
    return m


def S(x, y=None, z=None):
    m = np.eye(4); m[0, 0] = x; m[1, 1] = x if y is None else y; m[2, 2] = x if z is None else z; return m


def frame(origin, z, up=(0, 1, 0)):
    """A frame at origin whose +Z points along z and whose +Y is as near to up as it can be."""
    z = np.asarray(z, float); z = z / np.linalg.norm(z)
    x = np.cross(up, z)
    if np.linalg.norm(x) < 1e-6:
        x = np.cross((0, 0, -1), z)
    x /= np.linalg.norm(x)
    m = np.eye(4); m[:3, 0] = x; m[:3, 1] = np.cross(z, x); m[:3, 2] = z; m[:3, 3] = origin
    return m


# ---------- geometry ----------
class Geo:
    """Triangles with per-vertex normal, uv, wear."""
    __slots__ = ("v", "n", "uv", "w", "f")

    def __init__(self, v, n, uv, w, f):
        self.v = np.asarray(v, float).reshape(-1, 3); k = len(self.v)
        self.n = np.asarray(n, float).reshape(-1, 3)
        self.uv = np.zeros((k, 2)) if uv is None else np.asarray(uv, float).reshape(-1, 2)
        self.w = np.zeros(k) if w is None else np.asarray(w, float).reshape(-1)
        self.f = np.asarray(f, int).reshape(-1, 3)

    def moved(self, m):
        nm = np.linalg.inv(m[:3, :3]).T
        n = self.n @ nm.T
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        return Geo(self.v @ m[:3, :3].T + m[:3, 3], n, self.uv, self.w, self.f)


def merge(gs):
    o = 0; fs = []
    for g in gs:
        fs.append(g.f + o); o += len(g.v)
    return Geo(np.concatenate([g.v for g in gs]), np.concatenate([g.n for g in gs]), np.concatenate([g.uv for g in gs]),
               np.concatenate([g.w for g in gs]), np.concatenate(fs))


def _outline(pts, b, closed, sharp=32.0):
    """Bevel a 2D outline. Returns points, outward normals (right of travel) and wear."""
    p = [np.asarray(q, float) for q in pts]; n = len(p)
    out_p, out_n, out_w = [], [], []

    def add(q, m, w):
        out_p.append(q); out_n.append(m / max(np.linalg.norm(m), 1e-12)); out_w.append(w)
    for i in range(n):
        prv = p[i-1] if (i > 0 or closed) else None
        nxt = p[(i+1) % n] if (i < n-1 or closed) else None
        if prv is None or nxt is None:
            d = (nxt - p[i]) if prv is None else (p[i] - prv)
            add(p[i], np.array([d[1], -d[0]]), 0.0); continue
        a, c = p[i]-prv, nxt-p[i]
        la, lc = np.linalg.norm(a), np.linalg.norm(c)
        if la < 1e-9 or lc < 1e-9:
            continue
        a, c = a/la, c/lc
        na, nc = np.array([a[1], -a[0]]), np.array([c[1], -c[0]])
        turn = math.degrees(math.atan2(a[0]*c[1]-a[1]*c[0], a @ c))
        if abs(turn) < sharp:
            add(p[i], na+nc, 0.0); continue
        d = min(b, 0.3*la, 0.3*lc); convex = 1.0 if turn > 0 else 0.0
        if d < 1e-5:
            add(p[i], na, convex*.5); add(p[i], nc, convex*.5); continue
        if la > 8*d: add(p[i]-a*d*3, na, 0.0)
        add(p[i]-a*d, na, convex); add(p[i]+c*d, nc, convex)
        if lc > 8*d: add(p[i]+c*d*3, nc, 0.0)
    return np.array(out_p), np.array(out_n), np.array(out_w)


def _grid_faces(rows, cols, wrap_c, wrap_r=False):
    r = np.arange(rows if wrap_r else rows-1); c = np.arange(cols if wrap_c else cols-1)
    rr, cc = np.meshgrid(r, c, indexing="ij"); rr = rr.ravel(); cc = cc.ravel()
    r2, c2 = (rr+1) % rows, (cc+1) % cols
    a, b, d, e = rr*cols+cc, rr*cols+c2, r2*cols+c2, r2*cols+cc
    return np.concatenate([np.stack([a, b, d], 1), np.stack([a, d, e], 1)])


def lathe(profile, seg=24, b=0.0012, arc=360.0):
    """Turn (radius, z) points about Z. Go from the back centre outwards, forwards, then in: normals face out."""
    p, n, w = _outline(profile, b, False)
    full = arc >= 359.9
    a = np.linspace(0, math.radians(arc), seg, endpoint=not full)
    ca, sa = np.cos(a), np.sin(a); k = len(p)
    v = np.stack([np.outer(p[:, 0], ca), np.outer(p[:, 0], sa), np.repeat(p[:, 1:2], seg, 1)], -1).reshape(-1, 3)
    m = np.stack([np.outer(n[:, 0], ca), np.outer(n[:, 0], sa), np.repeat(n[:, 1:2], seg, 1)], -1).reshape(-1, 3)
    uv = np.stack([np.tile(a/(2*math.pi), k), np.repeat(p[:, 1], seg)], 1)
    return Geo(v, m, uv, np.repeat(w, seg), _grid_faces(k, seg, full))


def cyl(r, h, seg=20, b=0.0012, z0=0.0, back=True):
    pr = [(r, z0), (r, z0+h), (0, z0+h)]
    return lathe(([(0, z0)] if back else [])+pr, seg, b)


def ring(r0, r1, h, seg=28, b=0.0012, z0=0.0):
    return lathe([(r0, z0), (r1, z0), (r1, z0+h), (r0, z0+h), (r0, z0)], seg, b)


def disc(r, z=0.0, seg=40, uv=(0, 0, 1, 1)):
    a = np.linspace(0, 2*math.pi, seg, endpoint=False)
    v = np.vstack([[0, 0, z], np.stack([r*np.cos(a), r*np.sin(a), np.full(seg, z)], 1)])
    q = np.vstack([[.5, .5], np.stack([.5+.5*np.cos(a), .5-.5*np.sin(a)], 1)])
    q = np.array(uv[:2]) + q*(np.array(uv[2:])-np.array(uv[:2]))
    i = np.arange(seg)
    return Geo(v, np.tile([0, 0, 1.0], (seg+1, 1)), q, None, np.stack([np.zeros(seg, int), i+1, (i+1) % seg+1], 1))


def quad(w, h, uv=(0, 0, 1, 1), z=0.0, nx=1, ny=1, bend=None):
    """A picture facing +Z. bend(x, y) -> z offset gives paper its curl."""
    x = np.linspace(-w/2, w/2, nx+1); y = np.linspace(h/2, -h/2, ny+1)
    yy, xx = np.meshgrid(y, x, indexing="ij")
    zz = np.full(xx.shape, z) if bend is None else z+bend(xx, yy)
    n = np.zeros(xx.shape+(3,)); n[..., 2] = 1
    if bend is not None:
        gy, gx = np.gradient(zz, y, x); n[..., 0] = -gx; n[..., 1] = -gy; n /= np.linalg.norm(n, axis=-1, keepdims=True)
    u = uv[0]+(xx/w+.5)*(uv[2]-uv[0]); t = uv[1]+(.5-yy/h)*(uv[3]-uv[1])
    return Geo(np.stack([xx, yy, zz], -1), n, np.stack([u, t], -1), None, _grid_faces(ny+1, nx+1, False))


def _cap(ring2d, holes=()):
    pts = np.concatenate([ring2d]+list(holes)); ends = np.cumsum([len(ring2d)]+[len(h) for h in holes]).astype(np.uint32)
    return earcut.triangulate_float64(pts, ends).reshape(-1, 3)


def extrude(poly, h, b=0.002, back=False, z0=0.0, holes=()):
    """Extrude an anticlockwise outline from z0 to z0 + h with a bevelled front edge. Holes are clockwise."""
    gs = []; fronts = []; backs = []
    for k, loop in enumerate([poly]+list(holes)):
        p, n, w = _outline(loop, b, True); m = len(p)
        bb = min(b, h*.3)
        rows = [(0.0, z0, 0, 0.0)] if not back else [(3*bb, z0, 2, 0.0), (bb, z0, 2, 1.0), (0.0, z0+bb, 0, 1.0)]
        if h > 14*bb: rows += [(0.0, z0+(4*bb if back else 0), 0, 0.0), (0.0, z0+h-4*bb, 0, 0.0)]
        rows += [(0.0, z0+h-bb, 0, 1.0), (bb, z0+h, 1, 1.0), (3*bb, z0+h, 1, 0.0)]
        if k: rows = [(-o if o else o, z, q, e) for o, z, q, e in rows]
        vs, ns, ws = [], [], []
        for o, z, q, e in rows:
            off = p - n*abs(o)
            vs.append(np.column_stack([off, np.full(m, z)]))
            ns.append(np.column_stack([n, np.zeros(m)]) if q == 0 else np.tile([0, 0, 1.0 if q == 1 else -1.0], (m, 1)))
            ws.append(np.maximum(w, e) if q == 0 else np.full(m, e))
        gs.append(Geo(np.concatenate(vs), np.concatenate(ns), np.concatenate(vs)[:, :2], np.concatenate(ws), _grid_faces(len(rows), m, True)))
        fronts.append(vs[-1][:, :2]); backs.append(vs[0][:, :2])
    for z, loops, nz in ((z0+h, fronts, 1.0),)+(((z0, backs, -1.0),) if back else ()):
        f = _cap(loops[0], loops[1:]); q = np.concatenate(loops)
        gs.append(Geo(np.column_stack([q, np.full(len(q), z)]), np.tile([0, 0, nz], (len(q), 1)), q, None, f))
    return merge(gs)


def rect(w, h, r=0.0, k=4):
    if r <= 0: return [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)]
    out = []
    for cx, cy, a0 in ((w/2-r, -h/2+r, -90), (w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180)):
        for a in np.linspace(a0, a0+90, k+1):
            out.append((cx+r*math.cos(math.radians(a)), cy+r*math.sin(math.radians(a))))
    return out


def circle(r, k=24, cx=0.0, cy=0.0, cw=False):
    a = np.linspace(0, 2*math.pi, k, endpoint=False)
    p = [(cx+r*math.cos(t), cy+r*math.sin(t)) for t in a]
    return p[::-1] if cw else p


def box(sx, sy, sz, b=0.002, r=0.0):
    """Centred box, bevelled all round."""
    return extrude(rect(sx, sy, r), sz, min(b, r/4) if r > 0 else b, True, -sz/2)


def fillet(pts, r, k=6, closed=False):
    """Round the corners of a 3D polyline."""
    p = [np.asarray(q, float) for q in pts]; n = len(p); out = []
    for i in range(n):
        if not closed and i in (0, n-1):
            out.append(p[i]); continue
        a, c = p[i-1]-p[i], p[(i+1) % n]-p[i]; la, lc = np.linalg.norm(a), np.linalg.norm(c)
        a, c = a/la, c/lc; ang = math.acos(np.clip(a @ c, -1, 1))
        if ang > math.pi-.03:
            out.append(p[i]); continue
        d = min(r/math.tan(ang/2), .49*la, .49*lc); rr = d*math.tan(ang/2)
        cen = p[i]+(a+c)/np.linalg.norm(a+c)*(rr/math.sin(ang/2))
        s, e = p[i]+a*d-cen, p[i]+c*d-cen; sw = math.pi-ang
        for t in np.linspace(0, 1, max(2, int(math.ceil(k*sw/(math.pi/2))))+1):
            out.append(cen+(s*math.sin((1-t)*sw)+e*math.sin(t*sw))/math.sin(sw))
    return np.array(out)


def sweep(path, r=0.01, seg=10, closed=False, section=None, cap=True, radii=None, up=None):
    """Sweep a round pipe, or an anticlockwise 2D section, along a path."""
    p = np.asarray(path, float); n = len(p)
    if closed:
        t = np.roll(p, -1, 0)-np.roll(p, 1, 0)
    else:
        t = np.gradient(p, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12)
    ref = np.array(up if up is not None else ((0, 1, 0) if abs(t[0][1]) < .9 else (1, 0, 0)), float)
    u = ref - t[0]*(ref @ t[0]); u /= np.linalg.norm(u); us = [u]
    for i in range(1, n):
        q = (ref if up is not None else us[-1]); q = q - t[i]*(q @ t[i]); us.append(q/max(np.linalg.norm(q), 1e-9))
    us = np.array(us); vs = np.cross(t, us)
    if closed and up is None:
        q = us[-1]-t[0]*(us[-1] @ t[0]); tw = math.atan2(np.cross(us[0], q) @ t[0], us[0] @ q)
        ang = -tw*np.arange(n)/n; c, s = np.cos(ang)[:, None], np.sin(ang)[:, None]; us, vs = us*c+vs*s, vs*c-us*s
    if section is None:
        a = np.linspace(0, 2*math.pi, seg, endpoint=False)
        sp = np.stack([np.cos(a), np.sin(a)], 1); sn = sp; sw = np.zeros(seg); rad = np.full(n, r) if radii is None else np.asarray(radii)
    else:
        sp, sn, sw = _outline(section, 0.0012, True); rad = np.ones(n)
    k = len(sp)
    off = sp[None, :, 0:1]*us[:, None]+sp[None, :, 1:2]*vs[:, None]
    nor = sn[None, :, 0:1]*us[:, None]+sn[None, :, 1:2]*vs[:, None]
    v = p[:, None]+off*rad[:, None, None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    uv = np.stack([np.repeat(L, k), np.tile(np.arange(k)/k, n)], 1)
    gs = [Geo(v, nor, uv, np.tile(sw, n), _grid_faces(n, k, True, closed))]
    if cap and not closed:
        f = _cap(sp)
        for i, sgn in ((0, -1), (n-1, 1)):
            gs.append(Geo(v[i], np.tile(t[i]*sgn, (k, 1)), None, None, f))
    return merge(gs)


def torus(R0, r, seg=36, sides=10, arc=360.0, a0=0.0):
    full = arc >= 359.9
    a = np.radians(a0+np.linspace(0, arc, seg, endpoint=not full))
    return sweep(np.stack([R0*np.cos(a), R0*np.sin(a), 0*a], 1), r, sides, closed=full, up=(0, 0, 1))


def dome(r, h, seg=12, rows=4, z0=0.0):
    a = np.linspace(0, math.pi/2, rows+1)
    return lathe([(r*math.cos(t), z0+h*math.sin(t)) for t in a], seg, 0)


def ball(r, seg=14, rows=8):
    a = np.linspace(-math.pi/2, math.pi/2, rows+1)
    return lathe([(r*math.cos(t), r*math.sin(t)) for t in a], seg, 0)


# ---------- assemblies ----------
class Part:
    """Geometry grouped by material name."""

    def __init__(self):
        self.items = []

    def add(self, mat, geo, m=None):
        for g in (geo if isinstance(geo, (list, tuple)) else [geo]):
            self.items.append((mat, g if m is None else g.moved(m)))
        return self

    def put(self, other, m=I4, swap=None):
        """Place another part, optionally swapping materials."""
        for mat, g in other.items:
            self.items.append(((swap or {}).get(mat, mat), g.moved(m)))
        return self

    def tris(self):
        return sum(len(g.f) for _, g in self.items)


class Node:
    def __init__(self, name, m=I4, parent=None, part=None, **meta):
        self.name, self.m, self.parent, self.part, self.meta = name, m, parent, part or Part(), meta

    def world(self):
        return self.m if self.parent is None else self.parent.world() @ self.m


def bake_ao(nodes, rays=48, reach=0.45):
    """Ambient occlusion for every vertex, against the whole scene. Returns {(node index, item index): array}."""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    tri, owners, vs, ns = [], [], [], []
    for i, nd in enumerate(nodes):
        w = nd.world()
        for j, (mat, g) in enumerate(nd.part.items):
            h = g.moved(w); vs.append(h.v); ns.append(h.n); owners.append((i, j, len(h.v)))
            if not mat.startswith(("glass", "lamp")): tri.append(h.v[h.f])
    sc = rtcs.EmbreeScene(); TriangleMesh(sc, np.concatenate(tri).astype(np.float32))
    V, N = np.concatenate(vs), np.concatenate(ns); occ = np.zeros(len(V))
    r = np.random.default_rng(3)
    t = np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); t = np.cross(N, t); t /= np.linalg.norm(t, axis=1, keepdims=True)+1e-12
    s = np.cross(N, t); o = (V+N*0.003).astype(np.float32)
    for k in range(rays):
        u1 = (k+r.random(len(V)))/rays; ph = 2*math.pi*r.random(len(V)); c = np.sqrt(1-u1); q = np.sqrt(u1)
        d = (t*(q*np.cos(ph))[:, None]+s*(q*np.sin(ph))[:, None]+N*c[:, None]).astype(np.float32)
        dist = sc.run(o, d, np.full(len(V), reach, np.float32), query="DISTANCE")
        occ += np.where(dist < reach, 1-(dist/reach)**1.5, 0)
    ao = np.clip(1-occ/rays, 0, 1); out = {}; p = 0
    for i, j, n in owners:
        out[(i, j)] = ao[p:p+n]; p += n
    return out


NO_SHADOW = ("glass", "lamp", "dials", "needle", "paper", "tea", "lens", "shade", "cork")


def _simple(geo, budget):
    """A light stand-in for one piece, drawn in slightly so that it never shows through what it stands for."""
    import fast_simplification
    v, inv = np.unique(np.round(geo.v, 4), axis=0, return_inverse=True); inv = inv.reshape(-1); n = np.zeros_like(v); np.add.at(n, inv, geo.n); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    f = inv[geo.f]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    if not len(f): return None
    used, f2 = np.unique(f, return_inverse=True); v = (v-n*.005)[used].astype(np.float32); f = f2.reshape(-1, 3)
    if len(f) > budget: v, f = fast_simplification.simplify(v, f.astype(np.int32), target_count=int(budget), agg=6)
    return (v, f) if len(f) else None


def shadow_nodes(nodes, detail=0.8, cell=1.7):
    """Shadow-only stand-ins. Drawing the whole room again for every lamp costs far more than its picture does, so the room
    itself casts nothing. Fixed pieces and large wheels are gathered into cells; a moving periscope or a spare torpedo carries its own."""
    cells, out = {}, []
    for nd in list(nodes):
        if any(k in nd.meta for k in ("gauge", "lamp", "marker", "solid")): continue
        top = nd
        while top is not None and not {"scope", "scope_part", "alone"} & set(top.meta): top = top.parent
        for mat, g in nd.part.items:
            if mat.startswith(NO_SHADOW) or not len(g.f): continue
            size = np.sort(np.ptp(g.v, axis=0))[::-1]
            if size[0] < .09 or size[1] < .022 or ("control_id" in nd.meta and size[0] < .2): continue
            s = _simple(g, detail*np.clip(26*size[0]**.5+70*size[1], 12, 260))
            if s is None: continue
            v, f = s
            if top is None: w = nd.world(); v = v @ w[:3, :3].T+w[:3, 3]; c = v.mean(0); key = (int(c[2]//cell), "p" if c[0] < 0 else "s")
            else: key = id(nd); cells.setdefault(key, (nd, []))
            cells.setdefault(key, (None, []))[1].append((v, f))
    for key, (parent, lst) in cells.items():
        off = np.cumsum([0]+[len(v) for v, _ in lst]); V = np.concatenate([v for v, _ in lst]); F = np.concatenate([f+o for (_, f), o in zip(lst, off)]); a = V[F]; fn = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0]); N = np.zeros_like(V)
        for k in range(3): np.add.at(N, F[:, k], fn)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12); N[np.abs(N).sum(1) < .5] = (0, 1, 0); name = f"Shadow_{key[1]}{key[0]}".replace("-", "m") if parent is None else "Shadow_"+parent.name; out.append(Node(name, I4, parent, Part().add("black", Geo(V, N, None, None, F)), shadow=1))
    print("shadow stand-ins", sum(n.part.tris() for n in out), "triangles in", len(out)); return out


def write_glb(path, nodes, ao=None):
    buf = bytearray(); views, accs, meshes, gn, mats = [], [], [], [], []

    def acc(a, comp, typ, target=None, norm=False, mm=False):
        while len(buf) % 4: buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, **({"target": target} if target else {})}); buf.extend(a.tobytes())
        d = {"bufferView": len(views)-1, "componentType": comp, "count": len(a), "type": typ}
        if norm: d["normalized"] = True
        if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        accs.append(d); return len(accs)-1
    idx = {id(n): i for i, n in enumerate(nodes)}
    for i, nd in enumerate(nodes):
        g = {"name": nd.name}
        if not np.allclose(nd.m, I4): g["matrix"] = nd.m.T.ravel().tolist()
        if nd.meta: g["extras"] = nd.meta
        by = {}
        for j, (mat, geo) in enumerate(nd.part.items): by.setdefault(mat, []).append((j, geo))
        prims = []
        for mat, lst in by.items():
            m = merge([q for _, q in lst])
            a = m.v[m.f]; gnor = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0]); area = np.linalg.norm(gnor, axis=1)
            keep = area > 1e-11; f = m.f[keep]; flip = np.einsum("ij,ij->i", gnor[keep], m.n[f].sum(1)) < 0
            f[flip] = f[flip][:, ::-1]
            if not len(f): continue
            col = np.full((len(m.v), 4), 255, np.uint8); p = 0
            for j, q in lst:
                k = len(q.v)
                if ao is not None and (i, j) in ao: col[p:p+k, 0] = np.round(ao[(i, j)]*255)
                col[p:p+k, 1] = np.round(np.clip(q.w, 0, 1)*255); col[p:p+k, 2] = rng.integers(0, 256); p += k
            used, inv = np.unique(f, return_inverse=True)
            if mat not in mats: mats.append(mat)
            prims.append({"attributes": {"POSITION": acc(m.v[used].astype("<f4"), 5126, "VEC3", 34962, mm=True), "NORMAL": acc(m.n[used].astype("<f4"), 5126, "VEC3", 34962),
                          **({"TEXCOORD_0": acc(m.uv[used].astype("<f4"), 5126, "VEC2", 34962)} if mat == "dials" else {}), "COLOR_0": acc(col[used], 5121, "VEC4", 34962, True)},
                          "indices": acc(inv.reshape(-1).astype("<u4"), 5125, "SCALAR", 34963) if len(used) > 65535 else acc(inv.reshape(-1).astype("<u2"), 5123, "SCALAR", 34963), "material": mats.index(mat)})
        if prims:
            meshes.append({"name": nd.name, "primitives": prims}); g["mesh"] = len(meshes)-1
        ch = [idx[id(c)] for c in nodes if c.parent is nd]
        if ch: g["children"] = ch
        gn.append(g)
    while len(buf) % 4: buf.append(0)
    js = {"asset": {"version": "2.0", "generator": "venturer kit"}, "scene": 0, "scenes": [{"nodes": [i for i, n in enumerate(nodes) if n.parent is None]}],
          "nodes": gn, "meshes": meshes, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(buf)}],
          "materials": [{"name": m, "pbrMetallicRoughness": {}} for m in mats]}
    j = json.dumps(js, separators=(",", ":")).encode(); j += b" "*(-len(j) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28+len(j)+len(buf))); fh.write(struct.pack("<II", len(j), 0x4E4F534A)); fh.write(j)
        fh.write(struct.pack("<II", len(buf), 0x004E4942)); fh.write(buf)
    if any(nd.name.startswith("Shadow_") for nd in nodes): import lighten; lighten.lighten(path)
