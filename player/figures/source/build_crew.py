"""Builds the crew figures from MakeHuman's CC0 people and clothes. Writes ../<name>.glb, without textures.

    pip install bpy numpy pillow
    python3 build_crew.py <mpfb2 source folder> <makehuman_system_assets folder> [name ...]

MPFB 2: https://github.com/makehumancommunity/mpfb2   Assets: MakeHuman "system assets" pack. Both assets are CC0.
paint_crew.py makes the textures.
"""
import importlib, json, math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Vector

MPFB, ASSETS = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

#            age 0.5 is 25 years, 1 is 90
CREW = {
    "captain":   dict(age=.62, muscle=.55, weight=.50, height=.56, skin="middleage_caucasian_male", hair="short04", suit="02", cap=True,
                      face={"nose/nose-hump-incr": .5, "chin/chin-width-incr": .3, "head/head-rectangular": .5}),
    "coxswain":  dict(age=.70, muscle=.62, weight=.62, height=.50, skin="old_caucasian_male", hair="short02", suit="02",
                      face={"nose/nose-scale-horiz-incr": .5, "head/head-square": .7, "neck/neck-scale-horiz-incr": .4}),
    "signalman": dict(age=.50, muscle=.45, weight=.42, height=.55, skin="young_caucasian_male", hair="short04", suit="01",
                      face={"head/head-oval": .6, "chin/chin-height-incr": .2}),
    "stoker":    dict(age=.52, muscle=.70, weight=.55, height=.47, skin="young_caucasian_male2", hair="short04", suit="01",
                      face={"head/head-round": .6, "nose/nose-width1-incr": .4}),
    "seaman":    dict(age=.48, muscle=.50, weight=.45, height=.60, skin="young_caucasian_male", hair="short02", suit="02",
                      face={"head/head-triangular": .4, "nose/nose-point-down": .3, "cheek/l-cheek-bones-incr": .3, "cheek/r-cheek-bones-incr": .3}),
    "lieutenant": dict(age=.53, muscle=.50, weight=.44, height=.58, skin="young_caucasian_male2", hair="short04", suit="02", cap=True,
                      face={"head/head-oval": .5, "nose/nose-hump-incr": .3, "chin/chin-height-incr": .35}),
    "telegraphist": dict(age=.51, muscle=.40, weight=.40, height=.49, skin="young_caucasian_male2", hair="short04", suit="01",
                      face={"head/head-triangular": .6, "nose/nose-scale-horiz-incr": .3}),
    "torpedoman": dict(age=.60, muscle=.75, weight=.60, height=.57, skin="middleage_caucasian_male", hair="short02", suit="01",
                      face={"head/head-square": .5, "nose/nose-width1-incr": .5, "chin/chin-width-incr": .4}),
    "fireman":   dict(age=.56, muscle=.60, weight=.48, height=.53, skin="middleage_caucasian_male", hair="short04", suit="02",
                      face={"head/head-rectangular": .7, "cheek/l-cheek-bones-incr": .5, "cheek/r-cheek-bones-incr": .5}),
}


def service(module, key):
    return getattr(importlib.import_module("bl_ext.user_default.mpfb.services." + module), key)


def start():
    """MPFB only runs as an installed Blender extension, so link it into place."""
    import addon_utils
    home = os.path.join(bpy.utils.user_resource("EXTENSIONS", create=True), "user_default")
    os.makedirs(home, exist_ok=True)
    link = os.path.join(home, "mpfb")
    if not os.path.exists(link): os.symlink(MPFB, link)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")


def newest(before):
    return [o for o in bpy.data.objects if o not in before]


def top_loop(bm):
    """The neck opening: the boundary loop with the highest average height."""
    edges = {e for e in bm.edges if e.is_boundary}
    best, height = None, -1e9
    while edges:
        edge = edges.pop()
        loop, at, first = [edge.verts[0]], edge.verts[1], edge.verts[0]
        while at != first:
            loop.append(at)
            onward = next((e for e in at.link_edges if e in edges), None)
            if onward is None:
                break
            edges.discard(onward)
            at = onward.other_vert(at)
        mean = sum(v.co.z for v in loop) / len(loop)
        if len(loop) > 8 and mean > height:
            best, height = loop, mean
    return best


def roll_collar(suit):
    """A submariner's roll neck, grown from the jersey's neck opening."""
    bm = bmesh.new(); bm.from_mesh(suit.data)
    deform = bm.verts.layers.deform.verify(); uv = bm.loops.layers.uv.active
    loop = top_loop(bm)
    centre = sum((v.co for v in loop), Vector()) / len(loop)
    n = len(loop)
    # (height above the opening, distance out from the neck), in metres: up inside, over the top and down outside
    profile = [(.012, -.006), (.030, -.010), (.046, -.008), (.055, -.001), (.054, .007), (.044, .013), (.028, .016), (.012, .017), (.002, .013), (.004, .006)]
    front = sorted(loop, key=lambda v: v.co.y)[0].co
    rings = [loop]
    for up, out in profile:
        ring = []
        for v in loop:
            away = Vector((v.co.x - centre.x, v.co.y - centre.y, 0)); r = away.length; away.normalize()
            level = centre.z + (v.co.z - centre.z) * max(0.0, 1 - up / .06)     # evens out towards the top
            narrow = min(r, .066 + .3 * max(0, r - .066) * max(0.0, 1 - up / .04))
            p = Vector((centre.x, centre.y + .004, 0)) + away * (narrow + out)
            w = bm.verts.new((p.x, p.y + up * -.10, level + up)); 
            for g, weight in v[deform].items(): w[deform][g] = weight
            ring.append(w)
        rings.append(ring)
    slot = loop[0].link_faces[0].material_index
    # orientation: match the jersey
    face = next(f for f in loop[0].link_faces if loop[1] in f.verts)
    order = [l.vert for l in face.loops]; flip = order[(order.index(loop[0]) + 1) % len(order)] == loop[1]
    for r in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            quad = [rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]]
            if flip: quad.reverse()
            f = bm.faces.new(quad); f.material_index = slot; f.smooth = True
            for l in f.loops:
                k = r if l.vert in (rings[r][i], rings[r][j]) and l.vert not in (rings[r + 1][i], rings[r + 1][j]) else r + 1
                a = i if l.vert in (rings[r][i], rings[r + 1][i]) else i + 1
                l[uv].uv = (.02 + .70 * a / n, .985 - .06 * k / len(rings))
    bm.to_mesh(suit.data); bm.free(); suit.data.update()


def officers_cap(body, rig):
    """A naval officer's cap: white top gone soft at sea, black band, shiny peak and a badge."""
    head = [body.matrix_world @ v.co for v in body.data.vertices]
    top = max(p.z for p in head)
    band = [p for p in head if top - .097 < p.z < top - .077]
    cx = 0.0; cy = (max(p.y for p in band) + min(p.y for p in band)) / 2
    rx = (max(p.x for p in band) - min(p.x for p in band)) / 2 + .010
    ry = (max(p.y for p in band) - min(p.y for p in band)) / 2 + .010
    base = top - .080
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); n = 48
    #          height, spread, material
    profile = [(-.004, .985, 1), (0, 1.0, 1), (.036, 1.015, 1), (.038, 1.05, 0), (.056, 1.25, 0), (.066, 1.315, 0), (.072, 1.29, 0), (.080, 1.05, 0), (.084, .6, 0), (.083, .02, 0)]
    rings = []
    for up, spread, _ in profile:
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            sag = .003 * math.sin(3 * a + 1) + .0015 * math.sin(7 * a) if spread > 1.04 else 0
            front = -math.cos(a)   # -y is forward
            tilt = (.014 * -front if spread > 1.04 else 0) * (spread - .6)
            ring.append(bm.verts.new((cx + math.sin(a) * rx * spread, cy - math.cos(a) * ry * spread, base + up + sag - tilt * -1 + .012 * math.sin(math.radians(8)) * front)))
        rings.append(ring)
    for r in range(len(rings) - 1):
        for i in range(n):
            f = bm.faces.new([rings[r][i], rings[r][(i + 1) % n], rings[r + 1][(i + 1) % n], rings[r + 1][i]])
            f.smooth = True; f.material_index = profile[r + 1][2] if r < 2 else 0
            for l in f.loops: l[uv].uv = (l.vert.co.x * 3 + .5, l.vert.co.y * 3 + .5)
    # peak
    rows = 6; span = 1.02; cols = 24; grid = []
    for r in range(rows + 1):
        row = []
        for c in range(cols + 1):
            a = span * (2 * c / cols - 1); t = r / rows
            reach = .050 * math.cos(a / span * math.pi / 2) ** .6 * t
            x, y = math.sin(a) * (rx * 1.0 + reach * .35), cy - math.cos(a) * ry * 1.0 - reach
            row.append(bm.verts.new((x, y, base + .003 - .62 * reach - .10 * abs(math.sin(a)) * reach)))
        grid.append(row)
    for r in range(rows):
        for c in range(cols):
            f = bm.faces.new([grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]]); f.smooth = True; f.material_index = 2
            for l in f.loops: l[uv].uv = (c / cols, r / rows)
    # badge: an oval boss with a crown, raised from the band
    for (dx, dz, w, h, deep) in ((0, .017, .017, .012, .007), (0, .034, .009, .007, .008), (-.017, .015, .008, .010, .005), (.017, .015, .008, .010, .005)):
        ring = [bm.verts.new((dx + math.cos(k * math.pi / 6) * w, cy - ry * 1.02 + abs(dx) * .12, base + dz + math.sin(k * math.pi / 6) * h)) for k in range(12)]
        tip = bm.verts.new((dx, cy - ry * 1.02 - deep, base + dz))
        for k in range(12):
            f = bm.faces.new([ring[k], ring[(k + 1) % 12], tip]); f.material_index = 3; f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Cap"); bm.to_mesh(mesh); bm.free()
    cap = bpy.data.objects.new("Cap", mesh); bpy.context.collection.objects.link(cap)
    for name in ("cap_top", "cap_band", "cap_peak", "cap_badge"): mesh.materials.append(bpy.data.materials.new(name))
    group = cap.vertex_groups.new(name="head"); group.add(range(len(mesh.vertices)), 1.0, "REPLACE")
    cap.modifiers.new("Armature", "ARMATURE").object = rig; cap.parent = rig
    return base


def trim_hair(hair, above):
    """Hair that would poke through the cap."""
    bm = bmesh.new(); bm.from_mesh(hair.data)
    into = hair.matrix_world.inverted()
    up = (into.to_3x3() @ Vector((0, 0, 1))).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=into @ Vector((0, 0, above + .012)), plane_no=up, clear_outer=True)
    bm.to_mesh(hair.data); bm.free()


def one_material(obj, name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    obj.data.materials.clear(); obj.data.materials.append(m)
    for p in obj.data.polygons: p.material_index = 0


def build(name, look):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    Human, Target = service("humanservice", "HumanService"), service("targetservice", "TargetService")
    Export = service("exportservice", "ExportService"); Objects = service("objectservice", "ObjectService")
    macro = Target.get_default_macro_info_dict()
    macro.update(gender=1.0, age=look["age"], muscle=look["muscle"], weight=look["weight"], height=look["height"], proportions=.6)
    macro["race"] = {"asian": 0.0, "caucasian": 1.0, "african": 0.0}
    body = Human.create_human(macro_detail_dict=macro)
    for target, amount in look["face"].items():
        path = os.path.join(MPFB, "data", "targets", target + ".target.gz")
        if not os.path.exists(path): print("  no target", target); continue
        Target.load_target(body, path, weight=amount)
    rig = Human.add_builtin_rig(body, "game_engine")
    pieces = {}
    def wear(folder, item, label, levels=0):
        before = list(bpy.data.objects)
        Human.add_mhclo_asset(os.path.join(ASSETS, folder, item, item + ".mhclo") if folder != "eyes" else os.path.join(ASSETS, folder, item, item + ".mhclo"),
            body, asset_type=label, subdiv_levels=levels, material_type="GAMEENGINE")
        pieces[item] = next(o for o in newest(before) if o.type == "MESH")
        return pieces[item]
    suit = wear("clothes", "male_casualsuit" + look["suit"], "Clothes", 1 if look["suit"] == "02" else 0)
    wear("eyes", "low-poly", "Eyes"); wear("eyebrows", "eyebrow%03d" % (1 + len(name) % 4), "Eyebrows"); wear("eyelashes", "eyelashes01", "Eyelashes")
    hair = wear("hair", look["hair"], "Hair")
    wear("clothes", "shoes03", "Clothes")
    root = Export.create_character_copy(body, name_suffix="_x")
    copy = Objects.find_object_of_type_amongst_nearest_relatives(root, "Basemesh")
    Export.bake_modifiers_remove_helpers(copy, bake_masks=True, bake_subdiv=True, remove_helpers=True, also_proxy=True)
    parts = [root] + Objects.get_list_of_children(root)
    for o in [o for o in bpy.data.objects if o not in parts]: bpy.data.objects.remove(o)
    rig = root if root.type == "ARMATURE" else next(o for o in parts if o.type == "ARMATURE")
    for o in [o for o in parts if o.type == "MESH"]:
        bpy.context.view_layer.objects.active = o
        key = o.name.lower()
        if o.data.shape_keys: 
            o.shape_key_add(name="all", from_mix=True)
            for k in list(o.data.shape_keys.key_blocks): o.shape_key_remove(k)
        kind = ("suit" if "casualsuit" in key else "shoes" if "shoes" in key else "eyes" if "poly" in key else "brows" if "eyebrow" in key
                else "lashes" if "eyelash" in key else "hair" if "short" in key else "skin")
        o.name = kind.capitalize(); one_material(o, kind)
        if kind == "suit" and look["suit"] == "02": roll_collar(o)
        if kind == "skin": copy = o
        if kind == "hair": hair = o
    if look.get("cap"): trim_hair(hair, officers_cap(copy, rig))
    # where a beard would grow, for paint_crew.py
    mesh = copy.data; layer = mesh.uv_layers.active.data
    np.savez_compressed("/tmp/skin_%s.npz" % look["skin"], tri=np.array([[(*layer[l].uv, *(copy.matrix_world @ mesh.vertices[mesh.loops[l].vertex_index].co)) for l in p.loop_indices[:4]] for p in mesh.polygons if len(p.loop_indices) == 4]))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_materials="EXPORT",
        export_image_format="NONE", export_animations=False, export_skins=True, export_morph=False, export_all_influences=False, export_apply=False)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("built", name, tris, "triangles", {o.name: tuple(round(d, 2) for d in o.dimensions) for o in bpy.data.objects if o.type == "MESH"})


start()
for person in sys.argv[3:] or CREW: build(person, CREW[person])
