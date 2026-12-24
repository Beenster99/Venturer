"""Makes the shadow stand-ins of a finished room lighter, without building the room again: python3 lighten.py room_mesh.glb ...
A lamp that a sailor walks past draws every stand-in near it again, on up to six sides, so they come in small cells and few triangles."""
import json, struct, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import meshoptimizer                     # pip install meshoptimizer

CELL, ERROR, SPECK = .85, .010, .08      # size of a cell; how far a surface may move; what is too small for its shadow to be missed
KIND = {5120: "<i1", 5121: "<u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def pieces(v, f):
    """Splits a mesh into the parts that hang together."""
    _, same = np.unique(np.round(v, 4), axis=0, return_inverse=True); same = same.reshape(-1); g = same[f]; n = same.max()+1
    _, lab = connected_components(coo_matrix((np.ones(len(g)*2), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 2]])), shape=(n, n)), directed=False); of = lab[g[:, 0]]; order = np.argsort(of, kind="stable"); cut = np.flatnonzero(np.diff(of[order]))+1
    for part in np.split(order, cut): used, inv = np.unique(f[part], return_inverse=True); yield v[used], inv.reshape(-1, 3)


def cells(meshes, cell=CELL):
    """Fewer triangles for each piece, gathered again into small cells: {key: (vertices, faces)}."""
    out = {}
    for v, f in meshes:
        for a, b in pieces(v, f):
            if np.ptp(a, axis=0).max() < SPECK: continue
            _, first, inv = np.unique(np.round(a, 4), axis=0, return_index=True, return_inverse=True); a, b = a[first], inv.reshape(-1)[b]; b = b[(b[:, 0] != b[:, 1]) & (b[:, 1] != b[:, 2]) & (b[:, 0] != b[:, 2])]
            if not len(b): continue
            a = a.astype(np.float32).copy(order="C"); fewer = np.zeros(b.size, np.uint32); n = meshoptimizer.simplify(fewer, b.reshape(-1).astype(np.uint32), a, target_index_count=12, target_error=ERROR, options=meshoptimizer.SIMPLIFY_ERROR_ABSOLUTE); size = np.ptp(a, axis=0).max(); most = 3*int(np.clip(110*size, 24, 150))
            if n > most:                      # creased or loose leaved things do not come down that way
                rough = np.zeros(n, np.uint32); k = meshoptimizer.simplify_sloppy(rough, fewer[:n].copy(), a, target_index_count=most, target_error=min(.03/size, .12))
                if k: fewer, n = rough, k
            used, inv = np.unique(fewer[:n], return_inverse=True); a, b = a[used], inv.reshape(-1, 3)
            if not len(b): continue
            c = (a.min(0)+a.max(0))/2
            m = a[b].mean(1); along = np.floor(m[:, 2]/cell).astype(int) if np.ptp(a[:, 2]) > 2*cell else np.full(len(b), int(c[2]//cell)); port = m[:, 0] < 0 if np.ptp(a[:, 0]) > 1.5 else np.full(len(b), c[0] < 0)      # what is long or wide, such as a pipe or a frame, is shared out between cells
            low = m[:, 1] < 1.1 if np.ptp(a[:, 1]) > 1.0 else np.full(len(b), c[1] < 1.1)
            for key in {(int(k), "p" if q else "s", "b" if w else "a") for k, q, w in zip(along, port, low)}:
                t = (along == key[0]) & (port == (key[1] == "p")) & (low == (key[2] == "b")); out.setdefault(key, []).append((a, b[t]))
    done = {}
    for key, lst in out.items():
        off = np.cumsum([0]+[len(a) for a, _ in lst]); V, F = np.concatenate([a for a, _ in lst]), np.concatenate([b+o for (_, b), o in zip(lst, off)]); used, inv = np.unique(F, return_inverse=True); done[key] = (V[used].astype("<f4"), inv.reshape(-1, 3))
    return done


def lighten(path):
    raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; js = json.loads(raw[20:20+n]); data = raw[28+n:]
    def read(i):
        a = js["accessors"][i]; w = js["bufferViews"][a["bufferView"]]; w_ = WIDE[a["type"]]; x = np.frombuffer(data, KIND[a["componentType"]], a["count"]*w_, w.get("byteOffset", 0)+a.get("byteOffset", 0)); return x.reshape(-1, w_) if w_ > 1 else x
    nodes = js["nodes"]; tops = js["scenes"][0]["nodes"]; old = [i for i in tops if nodes[i]["name"].startswith("Shadow_") and "mesh" in nodes[i]]; got = []; before = 0
    for i in old:
        for q in js["meshes"][nodes[i]["mesh"]]["primitives"]: v = read(q["attributes"]["POSITION"]).astype(float); f = read(q["indices"]).astype(int).reshape(-1, 3); before += len(f); got.append((v, f))
    if not old: return print(path, "has no stand-ins")
    new = cells(got); black = js["meshes"][nodes[old[0]]["mesh"]]["primitives"][0]["material"]; extras = nodes[old[0]]["extras"]
    # Copy everything that stays, then add the new cells in place of the old ones.
    buf = bytearray(); views, accs, meshes, remap = [], [], [], {}
    def store(b, a, target):
        while len(buf) % 4: buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(b), **({"target": target} if target else {})}); buf.extend(b); accs.append({**a, "bufferView": len(views)-1, "byteOffset": 0}); return len(accs)-1
    def keep(i):
        if i not in remap: a = js["accessors"][i]; remap[i] = store(read(i).tobytes(), a, js["bufferViews"][a["bufferView"]].get("target"))
        return remap[i]
    gone = set(old); place = {}; out = []
    for i, nd in enumerate(nodes):
        if i in gone: continue
        place[i] = len(out); nd = dict(nd)
        if "mesh" in nd: m = js["meshes"][nd["mesh"]]; meshes.append({**m, "primitives": [{**q, "attributes": {k: keep(x) for k, x in q["attributes"].items()}, "indices": keep(q["indices"])} for q in m["primitives"]]}); nd["mesh"] = len(meshes)-1
        out.append(nd)
    for nd in out:
        if "children" in nd: nd["children"] = [place[c] for c in nd["children"]]
    after = 0; top = [place[i] for i in tops if i not in gone]
    for (z, side, tier), (v, f) in sorted(new.items()):
        a = v[f]; fn = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0]); N = np.zeros_like(v, dtype=float); [np.add.at(N, f[:, k], fn) for k in range(3)]; ln = np.linalg.norm(N, axis=1, keepdims=True); N = np.where(ln > 1e-12, N/np.maximum(ln, 1e-12), (0, 1, 0)).astype("<f4"); after += len(f); wide = len(v) > 65535
        pos = store(v.tobytes(), {"componentType": 5126, "count": len(v), "type": "VEC3", "min": v.min(0).tolist(), "max": v.max(0).tolist()}, 34962); nor = store(N.tobytes(), {"componentType": 5126, "count": len(v), "type": "VEC3"}, 34962); ind = store(f.reshape(-1).astype("<u4" if wide else "<u2").tobytes(), {"componentType": 5125 if wide else 5123, "count": f.size, "type": "SCALAR"}, 34963)
        name = f"Shadow_{side}{tier}{z}".replace("-", "m"); meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": pos, "NORMAL": nor}, "indices": ind, "material": black}]}); top.append(len(out)); out.append({"name": name, "extras": extras, "mesh": len(meshes)-1})
    while len(buf) % 4: buf.append(0)
    js.update(nodes=out, meshes=meshes, accessors=accs, bufferViews=views, buffers=[{"byteLength": len(buf)}]); js["scenes"][0]["nodes"] = top; j = json.dumps(js, separators=(",", ":")).encode(); j += b" "*(-len(j) % 4)
    with open(path, "wb") as fh: fh.write(struct.pack("<III", 0x46546C67, 2, 28+len(j)+len(buf))); fh.write(struct.pack("<II", len(j), 0x4E4F534A)); fh.write(j); fh.write(struct.pack("<II", len(buf), 0x004E4942)); fh.write(buf)
    print(path.split("boats/")[-1], "stand-ins", before, "->", after, "triangles,", len(old), "->", len(new), "cells")


if __name__ == "__main__": [lighten(p) for p in sys.argv[1:]]
