"""Shared parts for building ships in Blender from numbers. Metres. x = starboard, y = forward, z = up from the waterline.
Run a ship with: python orsa.py  (needs `pip install bpy`). Writes <ship>.glb and <ship>_ao.png."""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector

class Ship:
    def __init__(self, name, length):
        self.name, self.L = name, length
        self.groups = {}          # object name -> dict(verts, faces, mats)
        self.mats = []
        self.cur = 'body'
        self.off = np.zeros(3)
        self.yaw = 0.0
        self.mirror = False

    # ---- low level ----
    def part(self, name, pivot=(0, 0, 0)):
        """Later pieces go into a separate moving part with its own pivot (pivot = station, abeam, height)."""
        self.cur = name
        self.groups.setdefault(name, dict(v=[], f=[], m=[], s=[], pivot=self.P(pivot)))
        return self

    def P(self, p):
        """(metres from the stern, starboard, up) to Blender space."""
        return np.array([p[1], p[0] - self.L / 2, p[2]], float)

    def add(self, verts, faces, mat, smooth=True, raw=False, solid=False):
        g = self.groups.setdefault(self.cur, dict(v=[], f=[], m=[], s=[], pivot=np.zeros(3)))
        if mat not in self.mats: self.mats.append(mat)
        verts = np.asarray(verts, float).reshape(-1, 3)
        if not raw:
            verts = np.stack([verts[:, 1], verts[:, 0] - self.L / 2, verts[:, 2]], 1)
        if solid:      # turn the faces outwards, judged from the middle of the piece
            c = verts - verts.mean(0); vol = 0.0
            for f in faces:
                for i in range(1, len(f) - 1): vol += np.dot(c[f[0]], np.cross(c[f[i]], c[f[i + 1]]))
            if vol < 0: faces = [tuple(reversed(f)) for f in faces]
        seen, twins = set(), []; faces = [tuple(f) for f in faces]
        for f in faces:        # a thin sheet seen from both sides: its back gets points of its own, 4 mm off, or Blender throws it away
            if frozenset(f) in seen: twins.append(f)
            seen.add(frozenset(f))
        if twins:
            verts = [np.array(p) for p in verts]; faces = [f for f in faces if f not in twins]
            for f in twins:
                p = np.array([verts[i] for i in f]); nrm = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1)); nrm = nrm / max(np.linalg.norm(nrm), 1e-9)
                faces.append(tuple(range(len(verts), len(verts) + len(f)))); verts.extend(p + nrm * .004)
            verts = np.array(verts)
        b = len(g['v'])
        g['v'].extend(verts.tolist())
        for f in faces:
            g['f'].append([b + i for i in f]); g['m'].append(self.mats.index(mat)); g['s'].append(smooth)

    # ---- solids. All positions are (station from the stern, starboard, up) ----
    def box(self, x0, x1, y0, y1, z0, z1, mat, taper=0.0, slope_f=0.0, slope_a=0.0):
        t = taper
        v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
             (x0 + slope_a, y0 + t, z1), (x1 - slope_f, y0 + t, z1), (x1 - slope_f, y1 - t, z1), (x0 + slope_a, y1 - t, z1)]
        self.add(v, [(0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)], mat, False)

    def prism(self, outline, z0, z1, mat, top=None, cap=True, inset=0.0):
        """Vertical walls round an outline of (station, starboard) points, listed anticlockwise from above (x fwd, y stbd)."""
        o = np.array(outline, float); n = len(o)
        area = 0.5 * np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1])
        if area > 0: o = o[::-1]
        c = o.mean(0); o2 = c + (o - c) * (1 - inset)
        z0a = np.broadcast_to(z0, n); z1a = np.broadcast_to(z1, n)
        v = [(*o[i], z0a[i]) for i in range(n)] + [(*o2[i], z1a[i]) for i in range(n)]
        f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        self.add(v, f, mat, True, solid=True)
        if cap:
            self.add(v[n:], [tuple(range(n))], top or mat, False)
            self.add(v[:n], [tuple(reversed(range(n)))], mat, False)

    def deck(self, outline, z, mat, thick=0.06, edge=None):
        self.prism(outline, z - thick, z, edge or mat, top=mat)

    def rod(self, a, b, r0, mat, r1=None, seg=8, caps=True):
        a, b = np.array(a, float), np.array(b, float); r1 = r0 if r1 is None else r1
        d = b - a; ln = np.linalg.norm(d)
        if ln < 1e-6: return
        d /= ln; u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
        v = []
        for c, r in ((a, r0), (b, r1)):
            for i in range(seg):
                t = 2 * math.pi * i / seg; v.append(c + r * (math.cos(t) * u + math.sin(t) * w))
        f = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)]
        if caps: f += [tuple(reversed(range(seg))), tuple(range(seg, 2 * seg))]
        self.add(v, f, mat, seg > 5, solid=True)

    def pipe(self, pts, r, mat, seg=8):
        for a, b in zip(pts[:-1], pts[1:]): self.rod(a, b, r, mat, seg=seg)

    def lathe(self, base, profile, mat, seg=20, axis=(0, 0, 1), cap=True):
        """profile = list of (radius, distance along axis)."""
        base = np.array(base, float); d = np.array(axis, float); d /= np.linalg.norm(d)
        u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
        v = [base + d * h + r * (math.cos(2 * math.pi * i / seg) * u + math.sin(2 * math.pi * i / seg) * w) for r, h in profile for i in range(seg)]
        f = []
        for k in range(len(profile) - 1):
            for i in range(seg):
                j = (i + 1) % seg; f.append((k * seg + i, k * seg + j, (k + 1) * seg + j, (k + 1) * seg + i))
        if cap:
            f.append(tuple(reversed(range(seg)))); f.append(tuple(range((len(profile) - 1) * seg, len(profile) * seg)))
        self.add(v, f, mat, True, solid=True)

    def loft(self, rings, mat, cap=True, closed=True):
        """Skin over rings of equal point count, each a list of 3D points."""
        n = len(rings[0]); v = [p for r in rings for p in r]; f = []
        for k in range(len(rings) - 1):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n; f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
        if cap: f += [tuple(reversed(range(n))), tuple(range((len(rings) - 1) * n, len(rings) * n))]
        if not closed: f = [tuple(reversed(q)) for q in f]     # hull sides and decks, listed starboard to port
        self.add(v, f, mat, True, solid=closed)

    # ---- fittings ----
    def rail(self, pts, mat='rail', h=1.05, wires=3, step=1.6, closed=False):
        pts = [np.array(p, float) for p in pts]
        if closed: pts.append(pts[0])
        for a, b in zip(pts[:-1], pts[1:]):
            n = max(1, int(round(np.linalg.norm(b - a) / step)))
            for i in range(n + 1):
                p = a + (b - a) * i / n; self.rod(p, p + [0, 0, h], .02, mat, seg=4, caps=False)
            for w in range(wires):
                z = h * (w + 1) / wires; self.rod(a + [0, 0, z], b + [0, 0, z], .012, mat, seg=3, caps=False)

    def ladder(self, a, b, mat='metal', w=.4):
        a, b = np.array(a, float), np.array(b, float); d = b - a; side = np.array([0, 1.0, 0]) if abs(d[1]) < .1 else np.array([1.0, 0, 0])
        for s in (-1, 1): self.rod(a + side * s * w / 2, b + side * s * w / 2, .025, mat, seg=4)
        n = max(2, int(np.linalg.norm(d) / .3))
        for i in range(1, n): self.rod(a + d * i / n - side * w / 2, a + d * i / n + side * w / 2, .016, mat, seg=4)

    def porthole(self, x, y, z, sgn, mat='dark', r=.16, nx=0.0):
        """Scuttle on a side facing starboard (sgn=1) or port, nx leans the normal forward."""
        n = np.array([nx, sgn, 0.0]); n /= np.linalg.norm(n)
        c = np.array([x, y, z])
        self.lathe(c - n * .03, [(r + .05, 0), (r + .05, .055), (r, .06), (r, .035)], 'metal', 12, n, False)
        self.lathe(c - n * .03, [(r, .04)] + [(0.001, .041)], mat, 12, n, False)

    def door(self, x, y, z, sgn, w=.65, h=1.75):
        """Watertight door on a fore-and-aft wall."""
        self.box(x - w / 2, x + w / 2, min(y, y + sgn * .05), max(y, y + sgn * .05), z + .2, z + .2 + h, 'trim')
        for dz in (.45, 1.0, 1.55): self.rod((x + w * .3, y + sgn * .07, z + .2 + dz), (x + w * .5, y + sgn * .07, z + .2 + dz), .025, 'metal', seg=4)

    def boat(self, x, y, z, ln=7.0, beam=2.0, mat='boat', cover=True):
        rings = []
        for i in range(13):
            t = i / 12 * 2 - 1; b = beam / 2 * (1 - abs(t) ** 2.6) + .02; k = .75 * (abs(t) ** 4) * .5
            sh = .22 * t * t
            ring = [(x + t * ln / 2, y + b * math.cos(a), z + k + (.95 + sh - k) * (1 - max(math.sin(a), 0) ** .7)) for a in np.linspace(0, math.pi, 9)]
            rings.append(ring)
        self.loft([list(reversed(r)) for r in rings], mat, cap=False, closed=False); self.loft([[(px, y + (py - y) * .985, pz + .006) for px, py, pz in r] for r in rings], mat, cap=False, closed=False)
        top = []
        for i in range(13):
            t = i / 12 * 2 - 1; b = beam / 2 * (1 - abs(t) ** 2.6) + .02; sh = .22 * t * t
            top.append([(x + t * ln / 2, y + b * s, z + .95 + sh + (.28 * (1 - abs(s)) * (1 - t * t) if cover else -.25 * (1 - abs(s)))) for s in np.linspace(-1, 1, 7)])
        self.loft([list(reversed(r)) for r in top], 'canvas' if cover else 'wood', cap=False, closed=False)
        self.loft([[(px, py, pz - .006) for px, py, pz in r] for r in top], 'canvas', cap=False, closed=False)

    def davits(self, x, y, z, sgn, ln=7.0, h=3.0):
        for e in (-.33, .33):
            p = []
            for a in np.linspace(0, 1, 8):
                p.append((x + e * ln, y - sgn * .5 + sgn * (1.1 * a ** 3), z + h * math.sin(a * math.pi / 2) ** .8))
            self.pipe(p, .07, 'paint', 6)
            self.rod(p[-1], (p[-1][0], p[-1][1], z + 1.3), .015, 'wire', seg=3)

    def cowl(self, x, y, z, h, r, mat='paint', face=1):
        self.lathe((x, y, z), [(r * 1.15, 0), (r, .1), (r, h)], mat, 14, cap=False)
        rings = []
        for k in range(7):
            a = k / 6 * math.pi / 2; rr = r * (1 + .75 * (k / 6) ** 1.5); c = np.array([x + face * r * 1.1 * (1 - math.cos(a)), y, z + h + r * 1.5 * math.sin(a)])
            n = np.array([face * math.sin(a), 0, math.cos(a)]); u = np.array([0, 1.0, 0]); w = np.cross(n, u)
            rings.append([c + rr * (math.cos(t) * u + math.sin(t) * w) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)])
        self.loft(rings, mat, cap=False); self.loft([[np.array(p) * 1.0 for p in rings[-1]], [np.mean(rings[-1], 0) - [face * r * .5, 0, 0] + (np.array(p) - np.mean(rings[-1], 0)) * .8 for p in rings[-1]]], 'dark', cap=True)

    def raft(self, x, y, z, ln=2.6, w=1.5, tilt=0.0):
        for k in range(20):
            a0, a1 = 2 * math.pi * k / 20, 2 * math.pi * (k + 1) / 20
            q = lambda a: (x + ln / 2 * np.sign(math.cos(a)) * abs(math.cos(a)) ** .6, y + w / 2 * np.sign(math.sin(a)) * abs(math.sin(a)) ** .6 * math.cos(tilt), z + w / 2 * math.sin(a) * math.sin(tilt))
            self.rod(q(a0), q(a1), .2, 'canvas', seg=6, caps=False)
        self.box(x - ln / 2 + .2, x + ln / 2 - .2, y - w / 2 * math.cos(tilt) + .1, y + w / 2 * math.cos(tilt) - .1, z - .1, z - .04, 'wood')

    def gun_aa(self, x, y, z, barrels=2, ln=1.5, elev=25, face=1, shield=False):
        """Light anti-aircraft gun on a pedestal."""
        self.lathe((x, y, z), [(.38, 0), (.22, .15), (.16, .75), (.25, .85), (.25, 1.0)], 'gun', 12)
        e = math.radians(elev); d = np.array([face * math.cos(e), 0, math.sin(e)]); c = np.array([x, y, z + 1.2])
        for b in range(barrels):
            o = c + np.array([0, (b - (barrels - 1) / 2) * .28, 0])
            self.rod(o - d * .7, o + d * .35, .07, 'gun', seg=8); self.rod(o + d * .35, o + d * (.35 + ln), .035, 'gun', r1=.028, seg=8)
            self.rod(o + d * (.25 + ln), o + d * (.38 + ln), .05, 'gun', seg=8)
        self.box(x - .15, x + .15, y - .35, y + .35, z + .95, z + 1.15, 'gun')
        self.rod(c - d * .6 + [0, 0, -.1], c - d * .9 + [0, 0, -.25], .12, 'dark', seg=8)

    def bollards(self, x, y, z):
        for d in (-.35, .35): self.lathe((x + d, y, z), [(.16, 0), (.14, .1), (.14, .45), (.18, .5), (.18, .56)], 'metal', 10)
        self.box(x - .6, x + .6, y - .22, y + .22, z, z + .06, 'metal')

    def crew(self, x, y, z, face=0.0, pose='stand', mat='uniform'):
        c, s = math.cos(face), math.sin(face)
        def q(f, r, u): return (x + c * f - s * r, y + s * f + c * r, z + u)
        for r in (-.1, .1):
            self.rod(q(0, r, .05), q(0, r * .9, .85), .07, mat, r1=.09, seg=6); self.rod(q(-.05, r, .04), q(.16, r, .04), .05, 'dark', seg=5)
        self.loft([[q(.11 * math.cos(a) * k, .19 * math.sin(a) * k, h) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)] for k, h in ((.85, .82), (.9, 1.0), (1.1, 1.3), (1.0, 1.45), (.4, 1.52))], mat)
        up = pose == 'look'
        for r in (-1, 1):
            e = q(.16, r * .3, 1.22) if up else q(.02, r * .27, 1.12); h = q(.24, r * .06, 1.6) if up else q(.1, r * .24, .88)
            self.rod(q(0, r * .2, 1.42), e, .05, mat, seg=5); self.rod(e, h, .042, mat, seg=5)
        self.lathe(q(0, 0, 1.52), [(.05, 0), (.085, .06), (.1, .14), (.09, .22), (.04, .27)], 'skin', 10)
        self.lathe(q(-.01, 0, 1.70), [(.108, 0), (.115, .03), (.105, .08), (.05, .1)], 'cap', 10)

    def foil(self, pts_root, pts_tip, t0, t1, mat):   # lens-shaped wing between a root chord and a tip chord
        a0, a1 = map(np.array, pts_root); b0, b1 = map(np.array, pts_tip); up = np.cross(a1 - a0, b0 - a0); up = up / np.linalg.norm(up); rows = []
        for v in np.linspace(0, 1, 6):
            k = v if v < 1 else 1; p, q = a0 + (b0 - a0) * k, a1 + (b1 - a1) * k; th = (t0 + (t1 - t0) * v) * (1 if v < 1 else .15); row = []
            us = np.linspace(0, 1, 9)
            for u in us: row.append(p + (q - p) * u + up * th * math.sin(math.pi * u ** .75) ** .8)
            for u in us[::-1][1:-1]: row.append(p + (q - p) * u - up * th * math.sin(math.pi * u ** .75) ** .8)
            rows.append(row)
        self.loft(rows, mat)

    def wall(self, o, z0, tops, mat, th=.05, closed=True):       # upstand with an inside face and a rolled edge
        o = np.array(o, float); n = len(o); c = o.mean(0); z0 = np.broadcast_to(z0, n); tops = np.broadcast_to(tops, n)
        nx = np.roll(o, -1, 0) - np.roll(o, 1, 0); nm = np.stack([nx[:, 1], -nx[:, 0]], 1); nm /= np.linalg.norm(nm, axis=1)[:, None] + 1e-9
        sg = np.sign((nm * (o - c)).sum(1)); nm *= np.where(sg == 0, 1, sg)[:, None]; i2 = o - nm * th
        m = n if closed else n - 1; vo = [(*o[i], z0[i]) for i in range(n)] + [(*o[i], tops[i]) for i in range(n)] + [(*i2[i], tops[i]) for i in range(n)] + [(*i2[i], z0[i]) for i in range(n)]
        f = []
        for i in range(m):
            j = (i + 1) % n; f += [(i, j, n + j, n + i), (n + i, n + j, 2 * n + j, 2 * n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i), (3 * n + i, 3 * n + j, j, i)]
        self.add(vo, f, mat, True, solid=True)
        for i in range(m):
            j = (i + 1) % n; self.rod((*((o[i] + i2[i]) / 2), tops[i]), (*((o[j] + i2[j]) / 2), tops[j]), .035, mat, seg=12, caps=False)

    def wire(self, a, b, sag=.25, n=16):
        a, b = np.array(a, float), np.array(b, float); p = [a + (b - a) * u - [0, 0, sag * 4 * u * (1 - u)] for u in np.linspace(0, 1, n)]; self.pipe(p, .018, 'wire', 6)
        ln = np.linalg.norm(b - a)
        for d in (2.2, 2.42, 2.64, 4.4, 4.62):       # strings of egg insulators, metres down the wire
            u = d / ln; q = a + (b - a) * u - [0, 0, sag * 4 * u * (1 - u)]; e = (b - a) - [0, 0, sag * 4 * (1 - 2 * u)]
            self.lathe(q, [(.012, -.012), (.026, .0), (.043, .022), (.050, .055), (.050, .085), (.043, .118), (.026, .14), (.012, .152)], 'egg', 18, e / np.linalg.norm(e))

    # ---- output ----
    def build(self, ao_size=2048, ao_samples=48, out=None):
        out = out or os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), '..', self.name)
        os.makedirs(out, exist_ok=True)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = []
        for m in self.mats:
            mt = bpy.data.materials.new(m); mt.use_nodes = True; mats.append(mt)
        objs = []; tris = 0
        for name, g in self.groups.items():
            me = bpy.data.meshes.new(name); piv = g['pivot'] if name != 'body' else np.zeros(3)
            me.from_pydata((np.array(g['v']) - piv).tolist(), [], g['f'])
            for m in mats: me.materials.append(m)
            me.polygons.foreach_set('material_index', g['m']); me.polygons.foreach_set('use_smooth', g['s'])
            me.validate(); bm = bmesh.new(); bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
            bmesh.ops.dissolve_degenerate(bm, dist=.0002, edges=bm.edges)
            bm.to_mesh(me); bm.free(); me.set_sharp_from_angle(angle=math.radians(38)); me.update()
            o = bpy.data.objects.new(name, me); o.location = piv; bpy.context.collection.objects.link(o); objs.append(o)
            me.calc_loop_triangles(); tris += len(me.loop_triangles)
        print(self.name, 'triangles', tris, 'materials', self.mats)
        body = objs[0]
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0008, area_weight=0.0, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        if ao_size:
            sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = ao_samples
            sc.world = bpy.data.worlds.new('w'); sc.world.light_settings.distance = 4.0
            img = bpy.data.images.new('ao', ao_size, ao_size); img.generated_color = (1, 1, 1, 1)
            for m in mats:
                n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = img; m.node_tree.nodes.active = n
            sc.render.bake.margin = 4
            bpy.ops.object.bake(type='AO', margin=4)
            img.filepath_raw = os.path.join('/tmp', self.name + '_ao.png'); img.file_format = 'PNG'; img.save()
            from PIL import Image
            Image.open(img.filepath_raw).convert('L').save(os.path.join(out, self.name + '_ao.png'))
            for m in mats: m.node_tree.nodes.remove(m.node_tree.nodes.active)
        marks = []
        for o in objs:         # parts carried by other parts
            up = getattr(self, 'nest', {}).get(o.name)
            if up: up = bpy.data.objects[up]; o.parent = up; o.location = [a - b for a, b in zip(o.location, up.location)]
        for name, (up, at) in getattr(self, 'marks', {}).items():        # bare places: where a man stands, where the muzzle is
            e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = self.P(at)
            if up: e.parent = bpy.data.objects[up]; e.location = self.P(at) - self.groups[up]['pivot']
            e.select_set(True); marks.append(e)
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, self.name + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=False)
        for e in marks: e.select_set(False)

def smooth(t): t = min(max(t, 0), 1); return t * t * (3 - 2 * t)
def interp(x, xs, ys): return float(np.interp(x, xs, ys))
def rounded(x0, x1, w, nose, tail, n=12):
    """Plan outline with elliptical ends, starboard side from aft to forward and then back down the port side."""
    st = [(x0 + tail * (1 - math.cos(a)), w * math.sin(a)) for a in np.linspace(0, math.pi / 2, n)] + [(x1 - nose + nose * math.sin(a), w * math.cos(a)) for a in np.linspace(0, math.pi / 2, n)]
    return st + [(x, -y) for x, y in reversed(st[1:-1])]
