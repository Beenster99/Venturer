"""Builds the S-class control room after the builder's 1945 drawings of Sturdy and Stygian. Run: python3 control_room.py [--fast]

The hull, the length of the room, both periscopes, the ladder and the passage to starboard are measured from the drawings, to about
0.4 m. The stations are the T-class ones, 6 per cent smaller to suit the hull and moved to where they fit; which instrument stands
where, the paint and the small fittings are estimates, because no photograph of an S-class control room is in the library.
"""
import contextlib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, "../../t_class/make"), os.path.join(HERE, "../../../parts/make")]
from room import *
from hull import bare
import control_room as C           # the T-class script

HR = 2.30                      # pressure hull radius, centre on the deck line
Z0, Z1 = -2.3, 3.3             # wardroom bulkhead to the partition before the small compartments
PASS = (.05, .75, 1.80)        # the one passage runs through the boat to starboard: its sides, and the height of its doorways
K = .943                       # her hull against the T-class's
AFT = 1.8                      # the after periscope
TOWER = (0, .92, .64)          # conning tower: x, z, inside radius

RM = Room("control_room", Z0, Z1, HR, seed=219, fast="--fast" in sys.argv); put = RM.put; uv = RM.uv = C.uv


_paint = {}
_where = lambda m: I4          # where the station being built now stands


@contextlib.contextmanager
def at(m, **paint):
    """Builds T-class stations moved by m, a frame or a function that gives one for each piece, and in other paint."""
    global _where, _paint
    old = _where, _paint; _where = m if callable(m) else (lambda _: m); _paint = paint
    yield
    _where, _paint = old


def moved(dx=0.0, dz=0.0, s=K, dy=0.0): return T(dx, dy, dz) @ S(s)


def middle(part, m):
    v = np.concatenate([g.v for _, g in part.items]); return (m @ np.append((v.min(0)+v.max(0))/2, 1))[:3]


def l_put(part, m=I4, swap=None):
    if part.items: q = Part(); q.put(part, _where(middle(part, m)) @ m, {**_paint, **(swap or {})}); put(q)


def l_node(name, m, parent=None, part=None, **meta):
    """Nodes keep a scale of 1, because the game turns and slides them: their shapes are made smaller instead."""
    w = _where(m[:3, 3] if parent is None else np.zeros(3)); s = np.linalg.norm(w[:3, 0]) if parent is None else parent.meta.get("_s", 1.0); q = Part()
    if part: q.put(part, S(s), _paint)
    m = m.copy(); m[:3, 3] *= 1 if parent is None else s
    if parent is None: m = w @ m; m[:3, :3] /= s
    for k in ("offset", "hoist_travel_m", "slide_m", "range"):
        if k in meta: meta[k] = meta[k]*s
    if "area" in meta: meta["area"] = [a*s for a in meta["area"]]
    n = RM.node(name, m, parent, q, **meta); n.meta["_s"] = s; return n


def l_solid(c, s, yaw=0.0):
    w = _where(np.array(c, float)); k = np.linalg.norm(w[:3, 0]); RM.solid((w @ np.append(c, 1))[:3], [q*k for q in s], yaw+math.degrees(math.atan2(-w[2, 0], w[0, 0])))


C.put, C.node, C.solid, C.nodes, C.HR, C.Z0, C.Z1, C.ZF, C.ZA, C.AFTER_SCOPE, C.EXTERNAL, C.rnd = l_put, l_node, l_solid, RM.nodes, HR, Z0, Z1, Z0, Z1, AFT, False, RM.rnd


# ---------- fittings of her own ----------
def bench(back=True, w=.40, d=.36, h=.46):
    """A planesman's or helmsman's seat: teak slats on a bent pipe frame, with a canvas pad and a strap to lean on."""
    p = Part()
    for s in (-1, 1): p.add("steel", sweep(fillet([(s*w*.44, 0, -d*.46), (s*w*.44, h-.03, -d*.40), (s*w*.44, h-.03, d*.40), (s*w*.44, 0, d*.50)], .05), .013, 10)); p.add("steel", sweep([(s*w*.44, h*.36, -d*.44), (s*w*.44, h*.36, d*.47)], .008, 8)); [p.add("steel", lathe([(0, 0), (.030, 0), (.030, .008), (.014, .014)], 16, .001), T(s*w*.44, 0, z) @ R("x", -90)) for z in (-d*.46, d*.50)]
    for i in range(5): p.add("teak", box(w, .020, d*.165, .004), T(0, h-.010, d*(i-2)*.20))
    p.put(cushion(w*.96, d*.94, .035, "canvas"), T(0, h, 0))
    if back:
        for s in (-1, 1): p.add("steel", sweep(fillet([(s*w*.44, h-.03, d*.36), (s*w*.44, h+.10, d*.52), (s*w*.44, h+.44, d*.60)], .06), .012, 10))
        p.add("leather", sweep([(x, h+.35, d*.575+.045*(1-(x/(w*.44))**2)) for x in np.linspace(-w*.46, w*.46, 13)], section=[(-.003, -.055), (.003, -.055), (.003, .055), (-.003, .055)], up=(0, 1, 0)))
    return p


def wooden_wheel(R0=.36):
    """The plane wheels: a teak rim with brass joints on five iron spokes, older than the T-class's bright steel."""
    p = Part(); p.add("orange_wood", torus(R0, .019, 64, 14)); p.add("gloss", lathe([(0, -.05), (.05, -.05), (.060, -.02), (.060, .02), (.045, .05), (0, .055)], 32, .003)); p.add("brass", lathe([(0, .055), (.030, .055), (.026, .075), (0, .080)], 24, .002))
    for i in range(5):
        a = math.radians(72*i+90); c, s = math.cos(a), math.sin(a); p.add("gloss", sweep([(.05*c, .05*s, 0), (.5*R0*c, .5*R0*s, .008), (R0*c, R0*s, 0)], .0125, 12, cap=False)); p.add("brass", torus(.0205, .010, 18, 8), T(R0*c, R0*s, 0) @ R("z", 72*i+90) @ R("x", 90))
    a = math.radians(54); p.add("brass", cyl(.009, .03, 12), T(R0*math.cos(a), R0*math.sin(a), .01)); p.add("wood_dark", lathe([(0, .02), (.013, .02), (.018, .05), (.016, .10), (.019, .13), (.012, .145), (0, .147)], 18, 0), T(R0*math.cos(a), R0*math.sin(a), .01)); return p


C.seat, C.planes_wheel = bench, wooden_wheel


# ---------- the boat herself ----------
def shell(): bare(RM, hole=TOWER)


def deck():
    """Steel plates, not linoleum. Two wells in it take the periscopes."""
    holes = [circle(.31, 40, 0, 0, True), circle(.25, 40, 0, -AFT, True)]; w = HR-.03
    put(Part().add("chequer", extrude([(-w, -Z1), (w, -Z1), (w, -Z0), (-w, -Z0)], .012, .001, holes=holes), T(0, -.012, 0) @ R("x", -90))); p = Part()
    for x in (-1.12, -.44, .44, 1.0): p.add("dark", box(.007, .0012, Z1-Z0, .0002), T(x, .0002, (Z0+Z1)/2))
    for i, z in enumerate((-1.62, -.62, .62, 1.38, 2.62)): p.add("dark", box(2.12, .0012, .007, .0002), T(-.06, .0002, z))
    for x in (-1.12, -.44, .44, 1.0):
        for z in np.arange(Z0+.12, Z1, .24): p.add("steel", merge([dome(.008, .0014, 9, 1).moved(T(x+s*.03, 0, z) @ R("x", -90)) for s in (-1, 1)]))
    put(p)
    for x, z in ((.72, -1.12), (.72, .10), (-.78, 2.0)):       # lifting rings let into the plates
        put(Part().add("dark", cyl(.030, .0012, 20, .0002)).add("bright", torus(.020, .0035, 20, 6), T(0, 0, .002)), T(x, .0002, z) @ R("x", -90))
    for z, r, coam in ((0, .31, True), (AFT, .25, False)):
        w = Part(); g = lathe([(r, -1.25), (r, 0)], 40, 0); g.n *= -1; w.add("dark", g, R("x", -90)); w.add("dark", disc(r, -1.25, 40), R("x", -90))
        if coam: w.add("black", lathe([(r, 0), (r+.085, 0), (r+.085, .08), (r+.07, .09)], 56, .003), R("x", -90)); w.add("bright", lathe([(r+.07, .09), (r+.088, .094), (r+.088, .118), (r+.07, .13), (r, .13), (r, 0)], 56, .003), R("x", -90)); RM.solid((0, .065, 0), (.76, .13, .76))
        else: w.add("bright", ring(r-.005, r+.05, .008, 48), R("x", -90)); w.add("steel", bolts(12, r+.022, .006, .003, .008), R("x", -90))
        put(w, T(0, 0, z))
    RM.solid((0, -.05, (Z0+Z1)/2), (5, .1, Z1-Z0+.2))


def tower():
    """The collar of the lower hatch, and the ladder: it stands to one side so that both periscopes stay clear."""
    x, z, r = TOWER; m = T(x, 0, z) @ R("x", -90); p = Part(); g = lathe([(r, 2.06), (r, 2.34)], 48, 0); g.n *= -1; p.add("white_worn", g, m); p.add("white_worn", lathe([(r, 2.10), (r+.09, 2.10), (r+.09, 2.34)], 56, .004), m); p.add("steel", bolts(24, r+.045, .010, .010, -2.10), T(x, 0, z) @ R("x", 90)); put(p)
    foot, top = np.array([.50, 0, z]), np.array([.42, 2.30, z]); d = top-foot; put(ladder(float(np.linalg.norm(d)), .30, 9), frame(foot, (-1, 0, 0), d)); RM.solid((.48, 1.0, z), (.08, 2.0, .34))


def doorways():
    """Light partitions, each with an open doorway. The wardroom has no watertight door of its own: the bulkhead stands on its far side."""
    x0, x1, h = PASS
    with at(I4, cream="white_worn"): C.bulkhead(Z0, 1, (-1.7, -1.0, 1.05, 1.6), PASS, "f60"); C.bulkhead(Z1, -1, (-1.6, -1.0, 1.1, 1.6), PASS, "f98")
    [RM.solid(((a+b)/2, 1.1, z), (b-a, 2.2, .1)) for z in (Z0, Z1) for a, b in ((-2.4, x0), (x1, 2.4))]


def stations():
    C.Z0 = -1.6
    with at(moved(0, Z0+1.6*K)): C.helm()
    C.Z0 = Z0
    with at(moved(0, -.86), blue_grey="gloss", wood="grey", wood_dark="grey"): C.planes()
    with at(moved(0, -.85), cream="slate", steel="bronze", copper="brass"): C.blowing_panel()
    with at(moved(0, -.80), wood="grey", wood_dark="wood"): C.chart_table()
    with at(moved(0, 1.085-2.24*K)): C.tank_dials()
    with at(moved(0, 2.13-3.42*K)): C.hydrophone()
    with at(moved(0, 1.97-3.98*K)): C.torpedo_panel()
    with at(T(-.46, 0, 2.80) @ R("y", 90) @ S(K) @ T(1.38, 0, -2.98)): C.fruit_machine()       # across the after partition, facing the bow
    C.Z1 = 4.6; dz = Z1-4.6*K
    def after(p): return moved(-.30, dz) if p[0] < .1 else moved(.98-.90*.86, Z1-4.6*.86, .86)
    with at(after): C.after_end()
    C.Z1 = Z1
    with at(I4): C.scopes()


def overhead():
    C.longs()
    RM.looms((-15, 15), 8, Z0+.05, .20); RM.looms((-15, 15), 8, 1.66, Z1-.05); RM.looms((-6, 6), 5, 2.10, Z1-.05)
    for z, y, r, vs in ((-1.95, 1.93, .030, ((-.5, .14), (.45, .12))), (-1.10, 1.96, .022, ((.30, .11),)), (2.45, 1.92, .034, ((-.55, .15), (.62, .13))), (3.02, 1.95, .022, ((.2, .11),))): RM.cross_pipe(z, -1.15, 1.15, y, r, "cream" if r < .03 else "white_worn", .30, vs)
    RM.droppers(9, Z0+.3, Z1-.3, (1.78, 1.88), (.74, 1.02))
    # one fat ventilation trunk to port, the other to starboard is smaller: both riveted sheet
    for side, w, d, y in ((-1, .24, .19, 1.74), (1, .18, .15, 1.70)):
        x = side*(math.sqrt(HR**2-y*y)-.17); n = (-side, -.55, 0); z = Z0+.04
        while z < Z1-.1:
            e = min(z+1.28, Z1-.03); m = frame((x, y, (z+e)/2), n); p = Part(); p.add("white_worn", box(e-z-.010, w, d, .008, .02)); p.add("white_worn", box(.034, w+.03, d+.03, .003, .02), T((e-z)/2-.02, 0, 0)); p.add("steel", merge([rivet(.006).moved(T((e-z)/2-.02, q, d/2+.016)) for q in np.arange(-w/2+.02, w/2, .04)])); put(p, m)
            for q in (-.30, .30): put(louvre(.22, w*.6), m @ T(q, 0, d/2+.001))
            z = e
    sp = Part(); sp.add("black", lathe([(0, 0), (.06, 0), (.095, .05), (.1, .055), (.1, .065), (.085, .065)], 32, .002)); sp.add("dark", disc(.086, .058, 30)); sp.add("steel", torus(.05, .002, 24, 5), T(0, 0, .064)); put(sp, RM.over(-34, 2.30, .27))


def lamps():
    """Mostly naked bulbs under small shades: harder light and blacker corners than in the T-class."""
    lamp = lambda name, phi, z, out, bare, e, reach=3.0, shadow=True, **k: RM.lamp(name, RM.over(phi, z, out), bare, e, reach, shadow, **k)
    lamp("helm", -9, -1.52, .16, True, .74, 3.3); lamp("planes", -20, .36, .29, True, .66, 3.0); lamp("panel", 25, -.02, .30, True, .60, 2.9)
    lamp("after", 5, 2.72, .17, True, .66, 3.2); lamp("chart_side", 25, -1.86, .28, False, .42, 2.4, False); lamp("phones", 27, 2.10, .30, False, .46, 2.5, False)
    for n, phi, z in (("a", -20, -1.30), ("b", 20, .62), ("c", -18, 2.35)): lamp(n, phi, z, .30, False, .95, 2.7, True, color="red", scale=.8)


def dressing():
    f = Z0+.05
    # starboard side of the forward bulkhead, over the end of the chart table, and to port beyond the telegraphs
    for x, y, w, h, d, mt, g in ((1.02, 1.72, .20, .16, .09, "cream", (3, 0)), (1.28, 1.52, .16, .22, .08, "black", (2, 1)), (.92, 1.40, .10, .15, .06, "black", (2, 1)), (-1.55, 1.18, .18, .24, .09, "cream", (2, 1)), (-.12, 1.80, .15, .13, .08, "black", (2, 0)), (-.10, .82, .12, .18, .07, "steel", (1, 2)), (-1.05, .62, .24, .28, .10, "grey", (0, 4))): put(junction_box(w, h, d, mt, g), T(x, y, f+.03))
    for i, (x, r) in enumerate(((-1.92, .022), (-1.85, .012), (-1.78, .017), (-1.72, .009), (1.76, .018), (1.70, .010), (1.83, .013))): put(pipe([(x, .05, f+.05), (x, .95-.04*i, f+.05), (x*.90, 1.24, f+.05), (x*.86, 1.44, f+.06)], r, ("cream", "copper", "white_worn", "red_paint")[i % 4])); put(clip(r), frame((x, .55, f+.05), (0, 1, 0), (0, 0, 1)))
    # hull sides that show between the stations
    for side, z0, z1, ys in ((-1, 2.42, Z1-.05, (1.30, 1.38, 1.46)), (1, -2.2, -.95, (1.06, 1.14, 1.21)), (1, .76, 2.9, (1.38, 1.46, 1.53))):
        for i, y in enumerate(ys): r = (.014, .021, .011)[i]; x = side*(math.sqrt(HR**2-y*y)-.18); RM.long_pipe([(x, y, z0), (x, y, z1)], r, ("cream", "white_worn", "copper")[i], None); [put(clip(r), frame((x, y, z), (0, 0, 1), (side*-.7, -.7, 0))) for z in np.arange(z0+.2, z1, .49)]; put(union(r), frame((x, y, (z0+z1)/2), (0, 0, 1)))
    RM.boxes(3, (1,), (1.10, 1.40), .85, Z1-.2, .19); RM.boxes(1, (-1,), (.9, 1.2), 2.5, Z1-.1, .19)
    lk = Part(); lk.add("grey", box(.62, .80, .34, .006)); lk.add("grey", box(.56, .72, .012, .004), T(0, 0, .175)); lk.add("bright", box(.012, .06, .018, .002), T(.22, .05, .185)); put(lk, frame((-1.75, .41, -1.42), (1, 0, 0))); RM.solid((-1.8, .6, -1.45), (.5, 1.2, .95))
    for i in range(3): put(Part().add("bright", lathe([(0, 0), (.046, 0), (.046, .12), (.042, .125), (0, .12)], 24, .002), R("x", -90)), T(-1.70, .82, -1.62+i*.12))
    for i in range(5): put(Part().add("rope", torus(.115-.004*i, .010, 32, 8), R("x", 90)), T(-1.36, .02+i*.019, -1.72))
    put(stowed_kitbag("canvas", .9), T(-1.42, 0, 2.86) @ R("z", 6)); put(bottle(), T(-1.62, .82, -1.22)); put(mug(), T(-1.50, .43, .24) @ R("x", -90))
    RM.leak("control_room_1", "Weeping flange, starboard side", frame((1.55, 1.62, .70), (-.8, -.6, 0), (0, 1, 0)), .11); RM.leak("control_room_2", "Weeping flange, port side", frame((-1.60, 1.24, 2.62), (1, -.2, 0), (0, 1, 0)), .11)
    RM.extinguisher("control_room", T(.88, .10, Z1-.13) @ R("y", 180))


def people():
    RM.solid((2.05, 1.0, .5), (.45, 2.2, 5.6)); RM.solid((-2.05, 1.0, .5), (.45, 2.2, 5.6))
    for name, x, z, look, eye in (("helm", -.40, -1.36, (0, -1), 1.15), ("planes", -.66, .27, (-1, 0), 1.30), ("ballast", .98, .12, (1, 0), 1.62), ("hydrophone", .82, 2.12, (1, 0), 1.15), ("periscope", 0, .62, (0, -1), 1.62), ("fruit_machine", -.46, 2.26, (0, 1), 1.62), ("chart", .70, -1.52, (1, 0), 1.62), ("torpedo", -.80, 1.97, (-1, 0), 1.62)):
        RM.node("Stn_"+name, frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="station", eye_height=eye)
    for i, (x, z, yaw) in enumerate(((.40, 2.75, 0), (.40, -.35, 0), (.72, -1.10, 0))): RM.node(f"Spawn_{i+1}", T(x, 0, z) @ R("y", yaw), None, None, marker="spawn")
    for i, (x, z, look, pose) in enumerate(((-.40, -1.41, (0, -1), "sit"), (-.585, -.34, (-1, 0), "sit"), (-.585, .885, (-1, 0), "sit"), (1.02, -.35, (1, 0), "stand"), (.81, 2.11, (1, 0), "sit"), (-.86, 2.0, (-1, 0), "stand"))): RM.node(f"Crew_{i+1}", frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="crew", pose=pose)


if __name__ == "__main__":
    shell(); deck(); tower(); doorways(); stations(); overhead(); lamps(); dressing(); people()
    for n in RM.nodes: n.meta.pop("_s", None)
    RM.save(os.path.join(HERE, "../control_room_mesh.glb"))
