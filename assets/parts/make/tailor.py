"""Cuts, sews and hangs the coats in the boats, once. Blender's cloth does the hanging, so this needs its own Python with bpy and scipy:
python tailor.py [kind ...]. It writes coats/<kind>_<n>.npz, which coats.py turns into the finished coats; a room's script never needs Blender.

A coat is cut flat like a real one: a back, two fronts that overlap and a strip for the hood or collar. It is sewn at the shoulders,
sleeves and sides, fastened at its toggles or buttons, hung by its loop, and left to fall against the wall behind it."""
import os, sys
import numpy as np
from scipy.spatial import Delaunay

HERE = os.path.dirname(os.path.abspath(__file__)); STEP = .013
# length, half chest, half hem, sleeve (length, width at the top and at the cuff), how far the fronts overlap, height and closing of the
# hood or collar, weight and stiffness as Blender
# counts them, how much room it has on the peg, and where it is fastened: heights below the loop
KINDS = dict(
    duffel=dict(long=1.06, chest=.300, hem=.335, sleeve=(.60, .165), lap=.045, top=.34, hood=True, mass=.08, bend=.5, wide=.255, fast=(.13, .27, .42, .57)),
    oilskin=dict(long=1.14, chest=.310, hem=.370, sleeve=(.61, .175), lap=.055, top=.085, hood=False, mass=.05, bend=.12, wide=.25, fast=(.12, .29, .46, .63, .80)),
    reefer=dict(long=.80, chest=.285, hem=.300, sleeve=(.60, .150), lap=.095, top=.095, hood=False, mass=.06, bend=.20, wide=.24, fast=(.36, .50)))
KINDS["chair"] = dict(KINDS["reefer"], fast=())        # the same jacket, open, put over the back of a chair


def line(points, step=STEP):
    """Evenly spaced points along a broken line, its corners kept."""
    out = [np.array(points[0], float)]
    for a, b in zip(points, points[1:]): a, b = np.array(a, float), np.array(b, float); n = max(1, int(round(np.linalg.norm(b-a)/step))); out += [a+(b-a)*i/n for i in range(1, n+1)]
    return np.array(out)


def curve(a, b, c, n=9): t = np.linspace(0, 1, n)[:, None]; a, b, c = (np.array(q, float) for q in (a, b, c)); return ((1-t)**2*a+2*t*(1-t)*b+t**2*c).tolist()


def fill(edge):
    """Triangles inside a closed outline, on its own points and an even spread of others."""
    x0, y0 = edge.min(0); x1, y1 = edge.max(0); h = STEP*.866; rows = np.arange(y0, y1, h); P = np.concatenate([np.c_[np.arange(x0+(i % 2)*STEP/2, x1, STEP), np.full(len(np.arange(x0+(i % 2)*STEP/2, x1, STEP)), y)] for i, y in enumerate(rows)])
    a, b = edge, np.roll(edge, -1, 0)
    def inside(q):
        s = (a[:, 1] > q[:, 1:2]) != (b[:, 1] > q[:, 1:2]); d = b[:, 1]-a[:, 1]; d = np.where(d == 0, 1e-12, d); return (s & (q[:, :1] < (b[:, 0]-a[:, 0])*(q[:, 1:2]-a[:, 1])/d+a[:, 0])).sum(1) % 2 == 1
    P = P[inside(P)]; near = np.min(np.linalg.norm(P[:, None]-edge[None], axis=2), axis=1); P = np.concatenate([edge, P[near > STEP*.62]])
    f = Delaunay(P).simplices; f = f[inside(P[f].mean(1))]; q = P[f]; a, b = q[:, 1]-q[:, 0], q[:, 2]-q[:, 0]; area = a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0]; f = f[np.abs(area) > 1e-7]; area = area[np.abs(area) > 1e-7]; f[area < 0] = f[area < 0][:, ::-1]; return P, f


def cut(k):
    """The pieces: flat points, triangles, and the numbers of the points along each seam."""
    L, (sl, cuff) = k["long"], k["sleeve"]; neck, tip = np.array((.082, 0)), np.array((.232, -.055)); d = np.array((np.sin(.62), -np.cos(.62))); out = tip+d*sl; inn = out+np.array((d[1], -d[0]))*cuff
    pit = (k["chest"], -.315); upper = line([neck, tip-(tip-neck)*.12, tip+d*.03, out]); under = line([inn]+curve(inn, (pit[0]+.055, pit[1]+.0), (pit[0], pit[1]-.05))[1:]+[(k["hem"], -L)])
    if np.linalg.norm(upper[0]-neck) > 1e-9: raise ValueError
    flip = np.array((-1, 1)); pieces = {}; cuffs = line([out, inn])[1:-1]
    # the back is one piece, the same on both sides
    nb = line(curve(-neck*1, (0, -.03), neck)); hem = line([(k["hem"], -L), (-k["hem"], -L)])[1:-1]; right = np.concatenate([upper, cuffs, under]); edge = np.concatenate([nb[:-1], right, hem, (right*flip)[::-1][:-1]]); P, f = fill(edge); n = len(nb)-1; m = len(upper); c = len(cuffs)
    back = dict(P=P, f=f, neck=np.arange(n+1), up_r=n+np.arange(m), un_r=n+m+c+np.arange(len(under))); e = n+len(right)+len(hem); r = np.arange(len(right)); left = (e+len(right)-1-r) % len(edge); back.update(up_l=left[:m], un_l=left[m+c:]); pieces["back"] = back
    for s, name in ((1, "right"), (-1, "left")):        # as one looks at the coat, the +x side and the -x side
        nf = line(curve((-k["lap"], -.095), (.055, -.095), neck, 12)); hf = line([(k["hem"], -L), (-k["lap"], -L)])[1:]; front = line([(-k["lap"], -L), (-k["lap"], -.095)])[1:-1]; edge = np.concatenate([nf[:-1], right, hf, front]); P, f = fill(edge*(s, 1)); n = len(nf)-1
        pieces[name] = dict(P=P, f=f, neck=np.arange(n+1), up=n+np.arange(m), un=n+m+c+np.arange(len(under)), front=n+len(right)+np.arange(len(hf)-1, len(hf)+len(front)))
    return pieces


def sew(k, turn=0.0):
    pieces = cut(k); V, R, F, S, own = [], [], [], [], []; base = {}; n = 0
    depth = dict(back=(.075, -.050), right=(.075, .030), left=(.079, .044)); far = dict(back=0, right=2, left=4)
    for i, (name, p) in enumerate(pieces.items()):
        q = p["P"]; base[name] = n; seams = np.concatenate([p[j] for j in p if j[:2] in ("up", "un")]); near = np.min(np.linalg.norm(q[:, None]-q[seams][None], axis=2), axis=1); z, bulge = depth[name]
        V.append(np.c_[q[:, 0], q[:, 1], z+bulge*np.sin(np.minimum(near/.09, 1)*np.pi/2)+np.sign(bulge)*.003]); R.append(np.c_[q[:, 0]+far[name], q[:, 1], np.zeros(len(q))]); F.append(p["f"]+n); own.append(np.full(len(q), i)); n += len(q)
    at = lambda name, key: pieces[name][key]+base[name]
    for side, name in (("r", "right"), ("l", "left")): S += [np.c_[at("back", "up_"+side), at(name, "up")], np.c_[at("back", "un_"+side), at(name, "un")]]
    # the strip round the neck: from the left front's edge, round the back, to the right front's edge
    ring = np.concatenate([at("left", "neck"), at("back", "neck")[1:-1], at("right", "neck")[::-1]]); A = np.concatenate(V); g = A[ring]; s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(g[:, :2], axis=0), axis=1))]
    if k["hood"]: keep = (s > k["lap"]) & (s < s[-1]-k["lap"]); ring, g, s = ring[keep], g[keep], s[keep]
    s -= (s[0]+s[-1])/2; m = len(ring); rows = int(round(k["top"]/STEP)); t = np.arange(rows+1)*STEP; mid = np.abs(s)/s.max()
    r = np.stack([np.c_[s+8, np.full(m, u), np.zeros(m)] for u in t]); b = n; w = t/k["top"]
    if k["hood"]:                                        # standing up, its two halves already together along the top
        side = np.where(s < 0, -1, 1); P = np.stack([np.stack([side*(np.abs(g[:, 0])*(1-q)+.10*np.sin(np.pi*q)+.004), g[:, 1]*(1-q)+.30*q, g[:, 2]*(1-q)+(.03+np.abs(s)*.95)*q], 1) for q in w])
    else: P = np.stack([np.stack([g[:, 0]*(1+.5*q), g[:, 1]+.6*u, g[:, 2]+.02*q+.8*u*np.where(mid > .55, 1, -.12)], 1) for u, q in zip(t, w)])
    P[..., 2] = np.maximum(P[..., 2], .012); V.append(P.reshape(-1, 3)); R.append(r.reshape(-1, 3)); idx = lambda i, j: b+i*m+j; i, j = np.meshgrid(np.arange(rows), np.arange(m-1), indexing="ij"); i, j = i.ravel(), j.ravel(); odd = (i+j) % 2 == 1; quad = np.stack([idx(i, j), idx(i, j+1), idx(i+1, j+1), idx(i+1, j)], 1)
    F.append(np.where(odd[:, None], quad[:, [0, 1, 2]], quad[:, [0, 1, 3]])); F.append(np.where(odd[:, None], quad[:, [0, 2, 3]], quad[:, [1, 2, 3]])); own.append(np.full((rows+1)*m, 3)); S.append(np.c_[ring, idx(0, np.arange(m))]); n += (rows+1)*m
    if k["hood"]: h = np.arange(m//2); S.append(np.c_[idx(rows, h), idx(rows, m-1-h)])
    V, R, F, own = np.concatenate(V), np.concatenate(R), np.concatenate(F), np.concatenate(own)
    for y in k["fast"]:                                  # each fastening holds the two fronts together at one place, at both edges of the lap
        for x in (-k["lap"]*.8, k["lap"]*.8):
            a = np.flatnonzero(own == 1); c = np.flatnonzero(own == 2); S.append([[a[np.argmin(np.linalg.norm(V[a, :2]-(x, -y), axis=1))], c[np.argmin(np.linalg.norm(V[c, :2]-(x, -y), axis=1))]]])
    loop = at("back", "neck"); loop = loop[np.abs(V[loop, 0]) < .022]; return V, R, F, np.concatenate(S), own, loop


def hang(kind, number, frames=150):
    import bpy
    k = KINDS[kind]; V, R, F, S, own, loop = sew(k); rng = np.random.default_rng(number*7+len(kind)); V = V.copy(); V[:, 2] += .012*np.sin(V[:, 0]*(9+3*number)+rng.random()*6)*np.clip(-V[:, 1], 0, 1)*.6+rng.normal(0, .0006, len(V)); V[:, 2] = np.maximum(V[:, 2], .010)
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.gravity = (.25*(-1)**number, -9.81, 0 if kind == "chair" else -2.5); sc.frame_end = frames
    me = bpy.data.meshes.new("coat"); me.from_pydata(V.tolist(), [tuple(map(int, e)) for e in S], F.tolist()); me.update(); ob = bpy.data.objects.new("coat", me); sc.collection.objects.link(ob)
    ob.shape_key_add(name="Basis"); rest = ob.shape_key_add(name="rest"); rest.data.foreach_set("co", R.ravel()); rest.value = 0
    vg = ob.vertex_groups.new(name="loop"); vg.add([int(i) for i in loop], 1.0, "REPLACE")
    c = ob.modifiers.new("cloth", "CLOTH"); q = c.settings; q.quality = 7; q.mass = k["mass"]; q.tension_stiffness = q.compression_stiffness = 40; q.shear_stiffness = 12; q.bending_stiffness = k["bend"]; q.bending_damping = 1.5; q.tension_damping = q.compression_damping = 8; q.air_damping = 1.0
    q.vertex_group_mass = "" if kind == "chair" else "loop"; q.pin_stiffness = 60; q.use_sewing_springs = True; q.sewing_force_max = 8; q.rest_shape_key = rest
    z = c.collision_settings; z.use_collision = True; z.distance_min = .005; z.use_self_collision = True; z.self_distance_min = .0045; z.self_friction = 2; z.collision_quality = 4; c.point_cache.frame_start, c.point_cache.frame_end = 1, frames
    def board(name, corners, start=None, end=None):
        """Something the coat touches; one that moves closes in on it as its neighbours on the pegs would."""
        m = bpy.data.meshes.new(name); m.from_pydata(corners, [], [(0, 1, 2, 3)]); w = bpy.data.objects.new(name, m); sc.collection.objects.link(w); w.modifiers.new("c", "COLLISION"); w.collision.thickness_outer = .004; w.collision.cloth_friction = .6
        if start is not None:
            for t, at in ((1, start), (12, start), (int(frames*.62), end), (frames, end)): w.location = at; w.keyframe_insert("location", frame=t)
    if kind == "chair":                                  # the padded back it hangs on, and the seat before it
        x, y0, y1, z0, z1 = .216, -.14, .14, -.033, .033; box = bpy.data.meshes.new("back"); box.from_pydata([(a*x, y, z) for y in (y0, y1) for z in (z0, z1) for a in (-1, 1)], [], [(0, 1, 5, 4), (2, 6, 7, 3), (0, 2, 3, 1), (4, 5, 7, 6), (0, 4, 6, 2), (1, 3, 7, 5)]); box.flip_normals()
        w = bpy.data.objects.new("back", box); sc.collection.objects.link(w); w.modifiers.new("c", "COLLISION"); w.collision.thickness_outer = .006; w.collision.cloth_friction = 25
        for t, y, by in ((1, -.27, (.8, .8, .1)), (8, -.27, (.8, .8, .1)), (50, -.202, (1, 1, 1))): w.location = (0, y, .075); w.scale = by; w.keyframe_insert("location", frame=t); w.keyframe_insert("scale", frame=t)   # it grows into the coat, so no cloth starts inside it
        board("seat", [(-.4, -1.2, 0), (.4, -1.2, 0), (.4, -.36, 0), (-.4, -.36, 0)][::-1], (0, 0, .30), (0, 0, .130))
    else:
        board("wall", [(-2, -3, 0), (2, -3, 0), (2, 2, 0), (-2, 2, 0)]); wide = k["wide"]
        for side in (-1, 1): board("side%d" % side, [(0, -3, -.1), (0, -3, 1.2), (0, 1, 1.2), (0, 1, -.1)][::side], (side*.70, 0, 0), (side*wide, 0, 0))
    for i in range(1, frames+1):
        sc.frame_set(i)
        if i % 30 == 0: e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data; X = np.empty(len(V)*3); e.vertices.foreach_get("co", X); X = X.reshape(-1, 3); print(kind, number, "frame", i, "lies within", X.min(0).round(2), X.max(0).round(2), flush=True)
    os.makedirs(os.path.join(HERE, "coats"), exist_ok=True); np.savez_compressed(os.path.join(HERE, f"coats/{kind}_{number}.npz"), v=X.astype(np.float32), r=R.astype(np.float32), f=F.astype(np.uint16 if len(V) < 65536 else np.uint32), s=S.astype(np.uint16), own=own.astype(np.uint8))


if __name__ == "__main__":
    for a in sys.argv[1:] or [f"{k}_{n}" for k in KINDS for n in range(1 if k == "chair" else 2)]: kind, n = a.rsplit("_", 1); hang(kind, int(n))
