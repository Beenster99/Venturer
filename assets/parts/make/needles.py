"""Gives every moving needle a colour that stands out from its dial: dark over a pale face, pale over a dark one. python3 needles.py room_mesh.glb ...
It looks at the dials picture under each needle, so it also serves faces that a class has replaced by her own."""
import json, os, re, struct, sys
import numpy as np
from PIL import Image
from lighten import KIND, WIDE

BOATS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../boats"); ROOT = os.path.join(BOATS, "../..")
PALE, DARK = "needle", "needle_dark"
NEAR = .20                                # a needle's dial is no further off than this, in metres


def dials(path):
    """The picture of dial faces that a room uses, in shades of grey."""
    here = os.path.dirname(os.path.abspath(path)); own = os.path.basename(here); page = os.path.join(here, "dials_rooms.tres" if own == "rooms" else f"dials_{own}.tres")
    return np.asarray(Image.open(os.path.join(ROOT, re.search(r'res://(\S+?\.png)', open(page).read())[1])).convert("L"))


def match(path):
    raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; js = json.loads(raw[20:20+n]); data = raw[28+n:]; names = [m["name"] for m in js["materials"]]; top = [js["nodes"][i] for i in js["scenes"][0]["nodes"]]
    def read(i):
        a = js["accessors"][i]; w = js["bufferViews"][a["bufferView"]]; k = WIDE[a["type"]]; return np.frombuffer(data, KIND[a["componentType"]], a["count"]*k, w.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, k)
    moving = [x for x in top if "mesh" in x and ("gauge" in x.get("extras", {}) or "telegraph" in x.get("extras", {}))]; P, U = [], []
    for x in top:
        if not x["name"].startswith("Fixed_") or "mesh" not in x: continue
        for q in js["meshes"][x["mesh"]]["primitives"]:
            if names[q["material"]] == "dials": f = read(q["indices"]).reshape(-1, 3).astype(int); P.append((read(q["attributes"]["POSITION"]).astype(float)+x.get("translation", (0, 0, 0)))[f]); U.append(read(q["attributes"]["TEXCOORD_0"])[f])
    if not moving or not P: return
    P, U, page = np.concatenate(P), np.concatenate(U), dials(path); r = np.random.default_rng(1).dirichlet((1, 1, 1), 40); changed = []
    for x in moving:
        at = np.array(x.get("translation") or x["matrix"][12:15]); d = np.linalg.norm(P.mean(1)-at, axis=1); k = np.argsort(d)[:12]; k = k[d[k] < NEAR]
        if not len(k): continue
        uv = np.einsum("sj,kjc->ksc", r, U[k]).reshape(-1, 2); h, w = page.shape; face = np.median(page[(uv[:, 1]*h).astype(int) % h, (uv[:, 0]*w).astype(int) % w]); right = DARK if face > 128 else PALE; wrong = PALE if right == DARK else DARK
        if wrong not in names or not any(q["material"] == names.index(wrong) for q in js["meshes"][x["mesh"]]["primitives"]): continue
        if right not in names: names.append(right); js["materials"].append({**js["materials"][names.index(wrong)], "name": right})
        mesh = json.loads(json.dumps(js["meshes"][x["mesh"]])); x["mesh"] = len(js["meshes"]); js["meshes"].append(mesh); changed.append(x["name"])
        for q in mesh["primitives"]: q["material"] = names.index(right) if q["material"] == names.index(wrong) else q["material"]
    if not changed: return
    used = sorted({x["mesh"] for x in js["nodes"] if "mesh" in x}); js["meshes"] = [js["meshes"][i] for i in used]
    for x in js["nodes"]:
        if "mesh" in x: x["mesh"] = used.index(x["mesh"])
    j = json.dumps(js, separators=(",", ":")).encode(); j += b" "*(-len(j) % 4); rest = raw[20+n:]
    with open(path, "wb") as o: o.write(struct.pack("<4sII", b"glTF", 2, 20+len(j)+len(rest))+struct.pack("<I4s", len(j), b"JSON")+j+rest)
    print(path.split("boats/")[-1], "needles made to stand out:", ", ".join(changed))


if __name__ == "__main__": [match(p) for p in sys.argv[1:]]
