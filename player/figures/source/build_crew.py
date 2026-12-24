"""Builds the crew figures from MakeHuman's CC0 people and clothes. Writes ../<name>.glb, without textures.

    pip install bpy numpy pillow
    python3 build_crew.py <mpfb2 source folder> <makehuman_system_assets folder> [name ...]

MPFB 2: https://github.com/makehumancommunity/mpfb2   Assets: MakeHuman "system assets" pack. Both assets are CC0.
paint_crew.py makes the textures.
"""
import importlib, math, os, random, sys
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

MPFB, ASSETS = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

SEAMEN = "neck/neck-scale-horiz-incr"

#            age 0.5 is 25 years, 1 is 90. beard: millimetres of growth, or 0 for a man who shaves (his stubble is painted by the shader).
#            hair None is a head cropped to a few millimetres. `odd` is how far his face strays from the average.
CREW = {
    "captain":   dict(age=.62, muscle=.55, weight=.50, height=.56, skin="middleage_caucasian_male", hair="short04", suit="02", cap="officer", beard=0, brows=4,
                      face={"nose/nose-hump-incr": .6, "chin/chin-width-incr": .3, "head/head-rectangular": .5}),
    "lieutenant": dict(age=.53, muscle=.50, weight=.44, height=.58, skin="young_caucasian_male2", hair="short04", suit="02", cap="officer", beard=0, brows=2,
                      face={"head/head-oval": .5, "nose/nose-hump-incr": .3, "chin/chin-height-incr": .35}),
    "signalman": dict(age=.50, muscle=.45, weight=.42, height=.55, skin="young_caucasian_male", hair="short04", suit="01", cap="rating", beard=0, brows=2,
                      face={"head/head-oval": .6, "chin/chin-height-incr": .2}),
    "coxswain":  dict(age=.70, muscle=.62, weight=.64, height=.50, skin="old_caucasian_male", hair="short02", suit="02", beard=13, brows=1,
                      face={"nose/nose-scale-horiz-incr": .5, "head/head-square": .4, SEAMEN: .4}),
    "seaman":    dict(age=.48, muscle=.50, weight=.45, height=.60, skin="young_caucasian_male", hair="short02", suit="02", beard=0, brows=3,
                      face={"head/head-triangular": .5, "nose/nose-point-down": .3, "ears/l-ear-wing-incr": .7, "ears/r-ear-wing-incr": .7}),
    "telegraphist": dict(age=.51, muscle=.38, weight=.38, height=.49, skin="young_caucasian_male2", hair="short01", suit="01", beard=0, brows=1,
                      face={"head/head-triangular": .6, "nose/nose-scale-vert-incr": .5}),
    "artificer": dict(age=.66, muscle=.48, weight=.40, height=.52, skin="middleage_caucasian_male", hair=None, suit="02", cap="rating", beard=0, brows=5,
                      face={"head/head-rectangular": .8, "cheek/l-cheek-volume-decr": .7, "cheek/r-cheek-volume-decr": .7, "nose/nose-hump-incr": .5}),
    "torpedoman": dict(age=.60, muscle=.75, weight=.60, height=.57, skin="middleage_caucasian_male", hair="short02", suit="01", cap="woolly", beard=9, brows=4,
                      face={"head/head-square": .3, "nose/nose-width1-incr": .5, "chin/chin-width-incr": .4}),
    "fireman":   dict(age=.56, muscle=.60, weight=.48, height=.53, skin="young_caucasian_male", hair="short01", suit="02", beard=5, brows=8,
                      face={"head/head-rectangular": .7, "cheek/l-cheek-bones-incr": .6, "cheek/r-cheek-bones-incr": .6}),
    "stoker":    dict(age=.52, muscle=.72, weight=.55, height=.47, skin="young_caucasian_male2", hair="short04", suit="01", beard=0, brows=3,
                      face={"head/head-round": .7, "nose/nose-width1-incr": .5, "nose/nose-scale-vert-decr": .5}),
    "leading_stoker": dict(age=.64, muscle=.80, weight=.70, height=.51, skin="old_caucasian_male", hair=None, suit="01", beard=0, brows=4,
                      face={"head/head-round": .5, "nose/nose-volume-incr": .6, "neck/neck-double-incr": .6, SEAMEN: .7}),
    "electrician": dict(age=.57, muscle=.42, weight=.46, height=.59, skin="middleage_caucasian_male", hair="short04", suit="02", beard=7, brows=2,
                      face={"head/head-oval": .7, "nose/nose-greek-incr": .5}),
    "leading_torpedoman": dict(age=.59, muscle=.66, weight=.52, height=.61, skin="old_caucasian_male", hair="short04", suit="01", cap="woolly", beard=0, brows=1,
                      face={"head/head-diamond": .6, "chin/chin-prominent-incr": .5, "chin/chin-cleft-incr": .7}),
    "cook":      dict(age=.58, muscle=.40, weight=.78, height=.46, skin="middleage_caucasian_male", hair="short01", suit="01", beard=0, brows=9,
                      face={"head/head-fat-incr": .7, "neck/neck-double-incr": .8, "nose/nose-point-up": .5}),
    "messenger": dict(age=.45, muscle=.36, weight=.36, height=.50, skin="young_caucasian_male", hair="short02", suit="02", cap="woolly", beard=0, brows=10,
                      face={"head/head-oval": .5, "ears/l-ear-scale-incr": .5, "ears/r-ear-scale-incr": .5}),
    "leading_seaman": dict(age=.61, muscle=.62, weight=.50, height=.54, skin="young_caucasian_male2", hair="short02", suit="02", beard=12, brows=6,
                      face={"nose/nose-curve-concave": .5, "head/head-invertedtriangular": .4, "forehead/forehead-scale-vert-incr": .4}),
}

# No two faces alike: each man strays from the average on these, by his own dice.
FEATURES = """nose/nose-scale-vert nose/nose-scale-horiz nose/nose-scale-depth nose/nose-hump nose/nose-volume nose/nose-width1 nose/nose-width2 nose/nose-width3
nose/nose-point-width nose/nose-flaring chin/chin-width chin/chin-height chin/chin-prominent chin/chin-bones head/head-scale-horiz head/head-fat
cheek/*-cheek-bones cheek/*-cheek-volume cheek/*-cheek-inner mouth/mouth-scale-horiz mouth/mouth-upperlip-height mouth/mouth-lowerlip-height
mouth/mouth-lowerlip-volume mouth/mouth-philtrum-volume eyes/*-eye-scale eyes/*-eye-height2 eyes/*-eye-height1 eyes/*-eye-bag
forehead/forehead-scale-vert forehead/forehead-temple forehead/forehead-nubian ears/*-ear-scale ears/*-ear-wing ears/*-ear-lobe""".split()


def own_face(name, look):
    dice = random.Random("venturer " + name); face = {}
    for feature in FEATURES:
        amount = max(-.8, min(.8, dice.gauss(0, .31)))
        if "eye-bag" in feature: amount = abs(amount) * (.5 + look["age"])
        for side in ("l", "r") if "*" in feature else ("",):
            own = amount + (dice.gauss(0, .06) if side else 0)       # nobody is quite even
            face[feature.replace("*", side) + ("-incr" if own > 0 else "-decr")] = abs(own)
    face["eyebrows/eyebrows-angle-up"] = dice.uniform(.3, .8)      # the plain model frowns
    face.update(look["face"])
    return face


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


def head_size(body):
    head = [body.matrix_world @ v.co for v in body.data.vertices]
    top = max(p.z for p in head)
    return head, top


def into_object(bm, rig, slots):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Cap"); bm.to_mesh(mesh); bm.free()
    cap = bpy.data.objects.new("Cap", mesh); bpy.context.collection.objects.link(cap)
    for name in slots: mesh.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))
    group = cap.vertex_groups.new(name="head"); group.add(range(len(mesh.vertices)), 1.0, "REPLACE")
    cap.modifiers.new("Armature", "ARMATURE").object = rig; cap.parent = rig
    return cap


class Fit:
    """Where a hat sits on this man: its edge a little above his eyebrows and lower at the back, and his skull above it."""

    def __init__(self, body, brows, gap, lean):
        head, self.top = head_size(body)
        self.tree = tree_of([body]); self.lean = lean
        brow = max((brows.matrix_world @ v.co).z for v in brows.data.vertices)
        self.edge = brow + gap - lean                                 # at his ears; `lean` more at the brow, `lean` less at the back
        slab = [p.y for p in head if abs(p.z - self.edge - .010) < .008]
        self.cy = (max(slab) + min(slab)) / 2; self.ry = (max(slab) - min(slab)) / 2
        n = 48; reach = [self._skull(2 * math.pi * i / n) for i in range(n)]
        self.reach = [sum(reach[(i + k) % n] * w for k, w in ((-2, .1), (-1, .2), (0, .4), (1, .2), (2, .1))) for i in range(n)]

    def height(self, y):
        """The height of the hat's edge, this far forward or back."""
        return self.edge - self.lean * (y - self.cy) / self.ry

    def _skull(self, a):
        """How far his head reaches this way, a little above the hat's edge. From inside, so his ears do not count."""
        out = Vector((math.sin(a), -math.cos(a), 0)); far = 0.0
        for up in (.004, .016, .028):
            hit = self.tree.ray_cast(Vector((0, self.cy, self.edge + self.lean * math.cos(a) + up)), out, .2)
            if hit[0] is not None: far = max(far, hit[3])
        return far or self.ry

    def girth(self, a):
        at = (a / (2 * math.pi) * len(self.reach)) % len(self.reach); i = int(at)
        return self.reach[i] + (self.reach[(i + 1) % len(self.reach)] - self.reach[i]) * (at - i)

    def rim(self, a, up, out):
        """A point round the hat: this far above its edge and out from his skull."""
        r = self.girth(a) + out
        return Vector((math.sin(a) * r, self.cy - math.cos(a) * r, self.edge + self.lean * math.cos(a) + up))

    def over(self, a, share, out):
        """A point over the crown of his head: share 0 is level with the turn-up and 1 the very top."""
        middle = Vector((0, self.cy, self.edge + .036)); rise = share * math.pi / 2; lean = self.lean * math.cos(a) * math.cos(rise)
        way = Vector((math.sin(a) * math.cos(rise), -math.cos(a) * math.cos(rise), math.sin(rise)))
        hit = self.tree.ray_cast(middle + Vector((0, 0, lean)), way, .25)
        return middle + Vector((0, 0, lean)) + way * ((hit[3] if hit[0] is not None else self.ry) + out)


def woolly_hat(body, brows, rig):
    """A knitted hat, close to the skull, with a turned-up edge."""
    fit = Fit(body, brows, .013, .012); n = 48
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); rings = []
    # (height, outwards): inside the turn-up, over its top, down and round its edge, then up the crown
    for up, out in ((.004, .001), (-.003, .004), (-.001, .0085), (.006, .0105), (.030, .0115), (.036, .0095), (.036, .0065)):
        rings.append([bm.verts.new(fit.rim(a, up, out + .0006 * math.sin(a * 5 + up * 90))) for a in [2 * math.pi * i / n for i in range(n)]])
    for share in (.12, .25, .38, .52, .66, .80, .92, .99):
        rings.append([bm.verts.new(fit.over(a, share, .0065 + .004 * share + .0015 * math.sin(a * 3 + share * 9) * (1 - share))) for a in [2 * math.pi * i / n for i in range(n)]])
    # Knitting has no dents: even the crown out, but never into his head.
    for _ in range(2):
        for r in range(8, len(rings) - 1):
            even = [(rings[r - 1][i].co + rings[r + 1][i].co + rings[r][i - 1].co + rings[r][(i + 1) % n].co) / 4 for i in range(n)]
            for v, e in zip(rings[r], even):
                near = fit.tree.find_nearest(e)
                if (e - near[0]).dot(near[1]) > .005: v.co = e
    for r in range(len(rings) - 1):
        for i in range(n):
            f = bm.faces.new([rings[r][i], rings[r][(i + 1) % n], rings[r + 1][(i + 1) % n], rings[r + 1][i]]); f.smooth = True
            for l in f.loops:
                ring = rings[r] if l.vert in rings[r] else rings[r + 1]; k = ring.index(l.vert)
                l[uv].uv = ((i + 1 if k == (i + 1) % n else i) / n, (r if ring is rings[r] else r + 1) / len(rings))
    f = bm.faces.new(rings[-1]); f.smooth = True
    for l in f.loops: l[uv].uv = (rings[-1].index(l.vert) / n, 1 - 1 / len(rings))
    into_object(bm, rig, ["cap_wool"])
    return fit


def naval_cap(body, brows, rig, officer):
    """An officer's cap: white top gone soft at sea, black band, shiny peak and a badge. Or a rating's: round, no peak, a ribbon."""
    fit = Fit(body, brows, .010 if officer else .013, .005 if officer else .008)
    tall = fit.top + (.012 if officer else .008) - fit.edge            # the crown clears his head
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); n = 48
    #          height, out from his skull, share of the way in to the middle, material
    profile = [(.004, .001, 0, 1), (0, .005, 0, 1), (.036, .006, 0, 1), (.038, .009, 0, 0), (tall * .60, .024, 0, 0), (tall * .74, .030, 0, 0), (tall * .84, .027, 0, 0), (tall * .93, .010, .06, 0), (tall * .98, 0, .42, 0), (tall, 0, .97, 0)]
    if not officer:
        profile = [(.004, .001, 0, 1), (0, .005, 0, 1), (.034, .005, 0, 1), (.036, .008, 0, 0), (tall * .47, .024, 0, 0), (tall * .58, .032, 0, 0), (tall * .72, .030, 0, 0), (tall * .86, .010, .08, 0), (tall * .98, 0, .46, 0), (tall, 0, .97, 0)]
    rings = []
    for r, (up, out, inward, _) in enumerate(profile):
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n; p = fit.rim(a, up, out)
            if r > 3:
                p.z += (.0035 * math.sin(3 * a + 1) + .0015 * math.sin(7 * a)) * (1 - inward)          # gone soft
                p.z += (.006 if officer else .002) * math.cos(a) * (1 - inward)                          # and stands up at the badge
            p.x *= 1 - inward; p.y = fit.cy + (p.y - fit.cy) * (1 - inward); p.z -= fit.lean * math.cos(a) * inward
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for r in range(len(rings) - 1):
        for i in range(n):
            f = bm.faces.new([rings[r][i], rings[r][(i + 1) % n], rings[r + 1][(i + 1) % n], rings[r + 1][i]])
            f.smooth = True; f.material_index = profile[r + 1][3] if r < 2 else 0
            for l in f.loops:
                if r < 2:      # the band: once round, starting at the back
                    k = i + 1 if l.vert in (rings[r][(i + 1) % n], rings[r + 1][(i + 1) % n]) else i
                    level = 0.0 if r == 0 else profile[r + (l.vert in rings[r + 1])][0] / .036
                    l[uv].uv = ((k / n + .5) % 1.0 if k != n // 2 else (0.0 if i == n // 2 else 1.0), min(1.0, max(0.0, level)))
                else: l[uv].uv = (l.vert.co.x * 3 + .5, l.vert.co.y * 3 + .5)
    f = bm.faces.new(rings[-1]); f.smooth = True
    for l in f.loops: l[uv].uv = (l.vert.co.x * 3 + .5, l.vert.co.y * 3 + .5)
    if not officer:
        into_object(bm, rig, ("cap_top", "cap_ribbon")); return fit
    # peak
    rows = 6; span = 1.02; cols = 24; grid = []
    for r in range(rows + 1):
        row = []
        for c in range(cols + 1):
            a = span * (2 * c / cols - 1); reach = .046 * math.cos(a / span * math.pi / 2) ** .6 * r / rows
            p = fit.rim(a, .004, .005)
            row.append(bm.verts.new((p.x + math.sin(a) * reach * .35, p.y - reach, p.z - .42 * reach - .10 * abs(math.sin(a)) * reach)))
        grid.append(row)
    for r in range(rows):
        for c in range(cols):
            f = bm.faces.new([grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]]); f.smooth = True; f.material_index = 2
            for l in f.loops: l[uv].uv = (c / cols, r / rows)
    # badge: an oval boss with a crown, raised from the band
    front = fit.rim(0, 0, .0055)
    for (dx, dz, w, h, deep) in ((0, .018, .014, .010, .006), (0, .032, .0075, .006, .007), (-.014, .016, .007, .0085, .004), (.014, .016, .007, .0085, .004)):
        ring = [bm.verts.new((dx + math.cos(k * math.pi / 6) * w, front.y + abs(dx) * .15, front.z + dz + math.sin(k * math.pi / 6) * h)) for k in range(12)]
        tip = bm.verts.new((dx, front.y - deep, front.z + dz))
        for k in range(12):
            f = bm.faces.new([ring[k], ring[(k + 1) % 12], tip]); f.material_index = 3; f.smooth = True
    into_object(bm, rig, ("cap_top", "cap_band", "cap_peak", "cap_badge"))
    return fit


def press_hair(hair, fit):
    """Cuts away the hair inside a hat, and presses down what comes out from under it."""
    world, into = hair.matrix_world, hair.matrix_world.inverted()
    bm = bmesh.new(); bm.from_mesh(hair.data)
    for v in bm.verts:
        p = world @ v.co; below = fit.height(p.y) - p.z
        if below > .045: continue
        a = math.atan2(p.x, -(p.y - fit.cy)); r = math.hypot(p.x, p.y - fit.cy)
        most = fit.girth(a) + .003 + .012 * smooth(.0, .045, below)
        if r > most: p.x *= most / r; p.y = fit.cy + (p.y - fit.cy) * most / r; v.co = into @ p
    up = (into.to_3x3() @ Vector((0, fit.lean / fit.ry, 1))).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=into @ Vector((0, fit.cy, fit.edge + .012)), plane_no=up, clear_outer=True)
    bm.to_mesh(hair.data); bm.free()


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)


def tree_of(objects):
    points, faces = [], []
    for o in objects:
        first = len(points); points += [o.matrix_world @ v.co for v in o.data.vertices]
        faces += [[first + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(points, faces)


def write(obj, name, colours, pairs):
    """Per vertex: a colour, and a second set of texture coordinates."""
    mesh = obj.data
    if colours:
        layer = mesh.color_attributes.new(name, "FLOAT_COLOR", "POINT")
        for i, c in enumerate(colours): layer.data[i].color = (*c, 1.0)
        mesh.color_attributes.active_color = layer; mesh.color_attributes.render_color_index = 0
    second = mesh.uv_layers.new(name="Second")
    for l in mesh.loops: second.data[l.index].uv = (pairs[l.vertex_index][0], 1 - pairs[l.vertex_index][1])


def ambient(points, normals, tree):
    """How open to the room each point is: 1 is open, 0 is shut in."""
    dice = random.Random(3); rays = []
    while len(rays) < 40:
        v = Vector((dice.gauss(0, 1), dice.gauss(0, 1), dice.gauss(0, 1))); v.normalize(); rays.append(v)
    out = []
    for p, n in zip(points, normals):
        seen = whole = 0.0
        for r in rays:
            c = r.dot(n); d = r if c > 0 else -r; c = abs(c); whole += c
            hit = tree.ray_cast(p + n * .0012, d, .11)
            seen += c * (1.0 if hit[0] is None else (hit[3] / .11) ** .7)
        out.append(seen / whole)
    return out


HAIRLINE = ((-1, .092), (.030, .090), (.055, .077), (.074, .048), (.083, .005), (.088, -.030), (.093, -.2))


def hairline(back):
    """How far above the tip of the nose hair begins, this far behind it."""
    for (a, up), (b, next_up) in zip(HAIRLINE, HAIRLINE[1:]):
        if back < b: return up + (next_up - up) * max(0.0, (back - a) / (b - a))
    return -.2


def grow_hair(skin, hair, rig, look, fit, others):
    """Marks where beard and scalp hair grow on the skin, and stands short hair up on it in layers, so that no edge is a line."""
    mesh = skin.data; world = skin.matrix_world
    points = [world @ v.co for v in mesh.vertices]; normals = [(world.to_3x3() @ v.normal).normalized() for v in mesh.vertices]
    top = max(p.z for p in points)
    nose = min((p for p in points if abs(p.x) < .012 and top - .17 < p.z < top - .07), key=lambda p: p.y)
    ear = max(abs(p.x) for p in points if p.z > top - .2)
    cover = tree_of([hair]); under = []
    for p, n in zip(points, normals):
        hit = cover.ray_cast(p - n * .004, n, .05) if p.z > top - .24 else (None,)
        under.append(hit[0] is not None and not (abs(p.x) > ear - .014 and p.z < top - .07))
    covered, bare = KDTree(len(points)), KDTree(len(points))
    for i, p in enumerate(points): (covered if under[i] else bare).insert(p, i)
    covered.balance(); bare.balance()
    scalp, inside, beard, wet = [], [], [], []
    for i, (p, n) in enumerate(zip(points, normals)):
        if p.z < top - .26:
            scalp.append(0.0); inside.append(0.0); beard.append(0.0); wet.append(0.3); continue
        away = covered.find(p)[2]; inside.append(bare.find(p)[2] if under[i] else 0.0)
        above, back = p.z - nose.z, p.y - nose.y
        on_ear = abs(p.x) > ear - .030 and -.055 < above < .036 and .094 < back < .155
        scalp.append(0.0 if on_ear else 1.0 if under[i] else 1 - smooth(.001, .013, away))
        scalp[-1] *= smooth(-.004, .007, above - hairline(back) - .010 * smooth(.022, .045, abs(p.x)) * (1 - smooth(.05, .064, abs(p.x))))
        below, back, side = nose.z - p.z, p.y - nose.y, abs(p.x)
        jaw = smooth(.004, .013, below) * (1 - smooth(.128, .150, below)) * (1 - smooth(.098, .118, back))
        line = .030 + .75 * max(0.0, below - .012)                                  # from the wing of the nose down to the jaw
        cheek = smooth(line - .003, line + .010, side) * (1 - smooth(.048, .066, below)) * (1 - smooth(.055, .075, back))
        burns = smooth(-.052, -.040, below) * (1 - smooth(.05, .065, below)) * smooth(.054, .061, side) * smooth(.078, .088, back) * (1 - smooth(.098, .110, back))
        beard.append(max(jaw * (1 - cheek), burns) * (0.0 if on_ear else 1.0))
        brow = smooth(.030, .050, -below) * (1 - smooth(.075, .1, side))
        wet.append(max(.25, brow * .9, (1 - smooth(.012, .022, side)) * (1 - smooth(.0, .03, abs(below)))))
    open_ = ambient(points, normals, tree_of([skin] + others))
    write(skin, "Growth", list(zip(beard, scalp, wet)), [(o, 0.0) for o in open_])
    # Layers of short hair, from the skin outwards
    lips = [abs(p.x) < .026 and .021 < nose.z - p.z < .047 and p.y - nose.y < .040 for p in points]
    cropped = look["hair"] is None
    long_ = []
    for i, p in enumerate(points):
        if fit is not None and p.z > fit.height(p.y) + .002: s = 0.0
        else: s = scalp[i] * (.0035 if cropped else .0060) * (1.0 if cropped or inside[i] < .022 else 0.0)
        b = beard[i] * look["beard"] / 1000 * (.55 + .45 * smooth(.02, .06, nose.z - p.z)) * (0.0 if lips[i] and abs(nose.z - p.z - .034) < .0062 else 1.0)
        long_.append((s, b))
    # The patch it grows from, with fewer faces than the skin.
    patch = mesh.copy()
    one, two = patch.color_attributes.new("One", "FLOAT_COLOR", "POINT"), patch.color_attributes.new("Two", "FLOAT_COLOR", "POINT")
    for i, (s, b) in enumerate(long_):
        one.data[i].color = (s * 50, b * 50, open_[i], 1); two.data[i].color = (beard[i], scalp[i], 0, 1)
    thin = bmesh.new(); thin.from_mesh(patch); thin.verts.ensure_lookup_table()
    bmesh.ops.delete(thin, geom=[f for f in thin.faces if max(max(long_[v.index]) for v in f.verts) <= .0006], context="FACES")
    thin.to_mesh(patch); thin.free()
    stand = bpy.data.objects.new("Patch", patch); bpy.context.collection.objects.link(stand); stand.matrix_world = world
    for g in skin.vertex_groups: stand.vertex_groups.new(name=g.name)
    fewer = stand.modifiers.new("Fewer", "DECIMATE"); fewer.ratio = .30
    ready = stand.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    one, two = [d.color[:] for d in ready.color_attributes["One"].data], [d.color[:] for d in ready.color_attributes["Two"].data]
    at_, up_ = [world @ v.co for v in ready.vertices], [(world.to_3x3() @ v.normal).normalized() for v in ready.vertices]
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); second = bm.loops.layers.uv.new("Second"); growth = bm.verts.layers.float_color.new("Growth")
    deform = bm.verts.layers.deform.verify(); layers = 5; source = ready.uv_layers[0].data; made = 0
    for layer in range(1, layers + 1):
        h = layer / layers; ring = []
        for v in ready.vertices:
            i = v.index; s, b = one[i][0] / 50, one[i][1] / 50; n = up_[i]; chin = b > s
            comb = Vector((0, -.25, -1)) if chin else Vector((0, .75, -1))
            comb = (comb - n * comb.dot(n)).normalized(); reach = max(s, b)
            w = bm.verts.new(at_[i] + n * (reach * h + .0004) + comb * reach * h * h * (.9 if chin else 1.3))
            w[growth] = (two[i][0] if b > .0003 else 0.0, two[i][1] if s > .0003 else 0.0, 0.0, 1.0)
            for g in v.groups: w[deform][g.group] = g.weight
            ring.append(w)
        for f in ready.polygons:
            face = bm.faces.new([ring[v] for v in f.vertices]); face.smooth = True; made += len(f.vertices) - 2
            for l, k, v in zip(face.loops, f.loop_indices, f.vertices):
                l[uv].uv = source[k].uv; l[second].uv = (h, 1 - one[v][2])
    names = {g.index: g.name for g in skin.vertex_groups}
    bpy.data.objects.remove(stand)
    data = bpy.data.meshes.new("Fuzz"); bm.to_mesh(data); bm.free()
    fuzz = bpy.data.objects.new("Fuzz", data); bpy.context.collection.objects.link(fuzz)
    for i in sorted(names): fuzz.vertex_groups.new(name=names[i])
    data.color_attributes.active_color_index = 0; data.color_attributes.render_color_index = 0
    one_material(fuzz, "fuzz"); fuzz.modifiers.new("Armature", "ARMATURE").object = rig; fuzz.parent = rig
    print("  short hair and beard:", made, "triangles")
    return [p for p, s in zip(points, scalp) if s < .5 and p.z > top - .26]


def soften_edge(hair, others, bare):
    """Tells the shader how far each part of the hair is from bare skin."""
    mesh = hair.data; world = hair.matrix_world
    points = [world @ v.co for v in mesh.vertices]; tree = KDTree(len(bare))
    for i, p in enumerate(bare): tree.insert(p, i)
    tree.balance()
    far = [min(1.0, max(0.0, tree.find(p)[2] - .004) / .03) for p in points]
    open_ = ambient(points, [(world.to_3x3() @ v.normal).normalized() for v in mesh.vertices], tree_of(others + [hair]))
    write(hair, "", None, list(zip(far, open_)))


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
    for target, amount in own_face(name, look).items():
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
    wear("eyes", "low-poly", "Eyes"); wear("eyebrows", "eyebrow%03d" % look["brows"], "Eyebrows"); wear("eyelashes", "eyelashes01", "Eyelashes")
    hair = wear("hair", look["hair"] or "short04", "Hair")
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
    fit = None; brows = next(o for o in bpy.data.objects if o.name == "Brows")
    before = set(bpy.data.objects)
    if look.get("cap"): fit = woolly_hat(copy, brows, rig) if look["cap"] == "woolly" else naval_cap(copy, brows, rig, look["cap"] == "officer")
    cap = [o for o in bpy.data.objects if o not in before]
    suit = [o for o in bpy.data.objects if o.name == "Suit"]
    if copy.data.uv_layers.active_index != 0: copy.data.uv_layers.active_index = 0
    bare = grow_hair(copy, hair, rig, look, fit, cap + suit)
    if look["hair"] is None: bpy.data.objects.remove(hair)
    else:
        if fit is not None: press_hair(hair, fit)
        soften_edge(hair, [copy] + cap, bare)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_materials="EXPORT",
        export_image_format="NONE", export_animations=False, export_skins=True, export_morph=False, export_all_influences=False, export_apply=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("built", name, tris, "triangles", {o.name: tuple(round(d, 2) for d in o.dimensions) for o in bpy.data.objects if o.type == "MESH"})


start()
for person in sys.argv[3:] or CREW: build(person, CREW[person])
