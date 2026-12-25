"""Makes a finished room smaller on disk without changing how it looks: python3 trim.py room_mesh.glb ...
(rooms one walks through only, never the open bridge). Needs pip install meshoptimizer.

First every surface is thinned to within THIN of its shape, which is less than a dot of the screen at arm's length. Then the triangles
go that nobody aboard can ever see: the backs of pipes and lockers, what is buried in other things, the insides of boxes. Some hundreds of eyes are spread through the space a head can reach, a little way into the rooms next door as well, and a triangle stays
if any of them sees any part of it, or if it shares a side with one that does. What moves hides nothing."""
import json, struct, sys, time
import ctypes as C
import numpy as np
from meshoptimizer.simplifier import lib
from lighten import KIND, WIDE

EYES, REACH, SEED = 700, 2.5, 7           # how many eyes; how far into the next room some of them stand, in metres
SIDE, LOW, HIGH = 1.35, .30, 2.20         # the space a head can reach at all, from the middle of the deck
FINE = .05                                # one sample point for each so many metres of a triangle's longest side
THIN, BEND, SHADE, WORN = .0008, .10, .01, .06    # in metres: how far a surface may move, and what a full turn of it, a full step of its
                                          # darkness and of its wear count for. Wear sits on thin edges and must not run out over the face
CLEAR = ("glass", "lamp", "lens", "needle", "tea")


_U, _F = C.POINTER(C.c_uint), C.POINTER(C.c_float); _simplify = lib.meshopt_simplifyWithAttributes; _simplify.restype = C.c_size_t
_simplify.argtypes = [_U, _U, C.c_size_t, _F, C.c_size_t, C.c_size_t, _F, C.c_size_t, _F, C.c_size_t, C.POINTER(C.c_ubyte), C.c_size_t, C.c_float, C.c_uint, _F]
ABSOLUTE = 4                              # the error is given in metres


def thin(v, n, c, f, within=THIN, bend=BEND):
    """The same surface in fewer triangles, on the same vertices."""
    f = f.reshape(-1).astype(np.uint32).copy(); v = np.ascontiguousarray(v, np.float32).copy(); a = np.ascontiguousarray(np.c_[n, c[:, :2]/255.], np.float32).copy(); w = np.array([bend]*3+[SHADE, WORN], np.float32); out = np.zeros(len(f), np.uint32)
    k = _simplify(out.ctypes.data_as(_U), f.ctypes.data_as(_U), len(f), v.ctypes.data_as(_F), len(v), 12, a.ctypes.data_as(_F), 20, w.ctypes.data_as(_F), 5, None, 3, within, ABSOLUTE, None); return out[:k].astype(int).reshape(-1, 3)


class Scene:
    def __init__(self, tri):
        from embreex import rtcore_scene as rtcs
        from embreex.mesh_construction import TriangleMesh
        self.s = rtcs.EmbreeScene(); TriangleMesh(self.s, tri.astype(np.float32))

    def clear(self, a, b, slack):
        """True where nothing stands between a and b, but for the last little bit before b."""
        d = b-a; n = np.linalg.norm(d, axis=1); d = d/np.maximum(n, 1e-9)[:, None]
        return self.s.run(a.astype(np.float32), d.astype(np.float32), n.astype(np.float32), query="DISTANCE") >= n-slack


def eyes(scene, z0, z1, rng):
    """Places a head can be: in clear view of the middle of the way through, and not up against anything."""
    good = []; n = 0
    while n < EYES:
        p = np.c_[rng.uniform(-SIDE, SIDE, 4000), rng.uniform(LOW, HIGH, 4000), rng.uniform(z0-REACH, z1+REACH, 4000)]
        up = rng.random(4000) < .12; p[up, 1] = rng.uniform(HIGH, 3.4, up.sum()); p[up, 0] *= .5       # up a ladder, if there is a hatch
        ok = np.zeros(4000, bool)
        for x in (0, .4, -.3, .75):
            s = np.c_[np.full(4000, x), np.where(up, 1.9, 1.45), p[:, 2]]; s[up, 0] = p[up, 0]; ok |= scene.clear(s, p, 0) & (np.linalg.norm(p-s, axis=1) < 1.7)
        for d in np.r_[np.eye(3), -np.eye(3)]: ok &= scene.clear(p, p+d*.07, 0)
        good.append(p[ok]); n += ok.sum()
        if len(good) > 60: break
    return np.concatenate(good)[:EYES]


def samples(tri, rng):
    """Points on each triangle: near its corners, in its middle, and more along long ones."""
    L = np.max([np.linalg.norm(tri[:, a]-tri[:, b], axis=1) for a, b in ((0, 1), (1, 2), (2, 0))], axis=0); more = np.clip(np.ceil(L/FINE), 1, 40).astype(int)-1
    own, w = [], []
    for c in ((.9, .05, .05), (.05, .9, .05), (.05, .05, .9), (1/3, 1/3, 1/3)): own.append(np.arange(len(tri))); w.append(np.tile(c, (len(tri), 1)))
    k = np.repeat(np.arange(len(tri)), more); r = np.sqrt(rng.random(len(k))); q = rng.random(len(k)); own.append(k); w.append(np.c_[1-r, r*(1-q), r*q])
    own, w = np.concatenate(own), np.concatenate(w); return own, np.einsum("ij,ijk->ik", w, tri[own])


def seen(tri, solid, z0, z1):
    rng = np.random.default_rng(SEED); scene = Scene(tri[solid]); E = eyes(scene, z0, z1, rng); own, pts = samples(tri, rng)
    n = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); at = np.einsum("ij,ij->i", n, tri[:, 0]); got = np.zeros(len(tri), bool)
    for i, e in enumerate(E):
        if i % 12 == 0: left = ~got[own]; own, pts = own[left], pts[left]
        k = np.flatnonzero((n@e-at)[own] > 0); k = k[~got[own[k]]]
        if len(k): p = pts[k]; hit = scene.clear(np.tile(e, (len(k), 1)), p, .0025); got[own[k[hit]]] = True
    return got


def trim(path):
    t0 = time.time(); raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; js = json.loads(raw[20:20+n]); data = raw[28+n:]
    if js["asset"].get("extras", {}).get("trimmed"): return print(path, "was trimmed before")
    def read(i):
        a = js["accessors"][i]; w = js["bufferViews"][a["bufferView"]]; k = WIDE[a["type"]]; x = np.frombuffer(data, KIND[a["componentType"]], a["count"]*k, w.get("byteOffset", 0)+a.get("byteOffset", 0)); return x.reshape(-1, k) if k > 1 else x
    mats = [m["name"] for m in js["materials"]]; work = []; full = 0
    for i in js["scenes"][0]["nodes"]:
        nd = js["nodes"][i]
        if nd["name"].startswith("Fixed_") and "mesh" in nd and "matrix" not in nd:
            for q in js["meshes"][nd["mesh"]]["primitives"]: v = read(q["attributes"]["POSITION"]).astype(float); f = read(q["indices"]).astype(int).reshape(-1, 3); full += len(f); f = f if "TEXCOORD_0" in q["attributes"] else thin(v, read(q["attributes"]["NORMAL"]), read(q["attributes"]["COLOR_0"]), f); work.append((q, v, f, mats[q["material"]].startswith(CLEAR)))
    tri = np.concatenate([v[f] for _, v, f, _ in work]); solid = np.concatenate([np.full(len(f), not c) for _, _, f, c in work]); z = tri[:, :, 2]; got = seen(tri, solid, z.min(), z.max())
    buf = bytearray(); views, accs = [], []; done = {}
    def store(arr, a, target):
        while len(buf) % 4: buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": arr.nbytes, **({"target": target} if target else {})}); buf.extend(arr.tobytes()); accs.append({**{k: x for k, x in a.items() if k not in ("bufferView", "byteOffset")}, "bufferView": len(views)-1}); return len(accs)-1
    p = 0; new = {}
    for q, v, f, _ in work:
        g = got[p:p+len(f)]; p += len(f); _, same = np.unique(np.round(v, 4), axis=0, return_inverse=True); same = same.reshape(-1); touched = np.zeros(same.max()+1, bool); touched[same[f[g]].reshape(-1)] = True; keep = g | (touched[same[f]].sum(1) > 1)
        new[id(q)] = f[keep]
    for m in js["meshes"]:
        out = []
        for q in m["primitives"]:
            old = lambda i: js["accessors"][i]; tgt = lambda i: js["bufferViews"][old(i)["bufferView"]].get("target")
            if id(q) not in new:
                for k, i in list(q["attributes"].items())+[("", q["indices"])]:
                    if i not in done: done[i] = store(read(i), old(i), tgt(i))
                out.append({**q, "attributes": {k: done[i] for k, i in q["attributes"].items()}, "indices": done[q["indices"]]}); continue
            f = new[id(q)]
            if not len(f): continue
            used, inv = np.unique(f, return_inverse=True); at = {}
            for k, i in q["attributes"].items():
                x = read(i)[used]; a = {**old(i), "count": len(used)}
                if "min" in a: a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
                at[k] = store(x, a, tgt(i))
            wide = len(used) > 65535; out.append({**q, "attributes": at, "indices": store(inv.reshape(-1).astype("<u4" if wide else "<u2"), {"componentType": 5125 if wide else 5123, "count": f.size, "type": "SCALAR"}, 34963)})
        m["primitives"] = out
    bare = {i for i, m in enumerate(js["meshes"]) if not m["primitives"]}
    for nd in js["nodes"]:
        if nd.get("mesh") in bare: del nd["mesh"]
    js["meshes"] = [m if m["primitives"] else {"name": m["name"], "primitives": js["meshes"][next(i for i in range(len(js["meshes"])) if i not in bare)]["primitives"][:1]} for m in js["meshes"]]
    while len(buf) % 4: buf.append(0)
    js.update(accessors=accs, bufferViews=views, buffers=[{"byteLength": len(buf)}]); js["asset"]["extras"] = {"trimmed": True}; j = json.dumps(js, separators=(",", ":")).encode(); j += b" "*(-len(j) % 4)
    with open(path, "wb") as o: o.write(struct.pack("<4sII", b"glTF", 2, 28+len(j)+len(buf))+struct.pack("<I4s", len(j), b"JSON")+j+struct.pack("<I4s", len(buf), b"BIN\0")+buf)
    print(path.split("boats/")[-1], "triangles", full, "->", len(tri), "->", sum(len(f) for f in new.values()), " MB", len(raw)//1000000, "->", (len(buf)+len(j))//1000000, " s", int(time.time()-t0), flush=True)


if __name__ == "__main__": [trim(p) for p in sys.argv[1:]]
