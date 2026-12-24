"""T-class conning tower: a steel tube 1.4 m across between the control room and the bridge, with a hatch at each end.
Its size follows the Thetis model; its fittings are an estimate. Run: python3 conning_tower.py [--fast]"""
import faces
from furniture import *

ZC, LOW, HIGH, HR = 1.05, 2.47, 5.80, .70      # axis, lower and upper plates, inside radius
RM = Room("conning_tower", ZC-.7, ZC+.7, seed=12, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
UP = T(0, 0, ZC) @ R("x", -90)                 # turned shapes stand upright here


def wall(deg, y, out=0.0):
    """A frame on the wall facing the axis. 0 degrees is ahead, 90 to starboard."""
    a = math.radians(deg); n = np.array([-math.sin(a), 0, math.cos(a)]); return frame(np.array([0, y, ZC])-n*(HR-out), n)


def hatch_lid(above):
    """Lid with its origin on the hinge. It lies along +X when shut and stands up when open; above is the side the weather sees."""
    p = Part(); m = T(.40, 0, 0) @ R("x", -90); p.add("cream" if not above else "sea_paint", lathe([(0, .012), (.34, .012), (.37, .020), (.37, .045), (.30, .075), (.12, .095), (0, .10)], 56, .004), m); p.add("cream", disc(.35, 0, 48), m @ R("x", 180) @ T(0, 0, -.011)); p.add("rubber", torus(.335, .012, 56, 8), m @ T(0, 0, .008))
    for s in (-1, 1): p.add("steel", box(.16, .045, .035, .005), T(.05, .045, s*.10)); p.add("steel", cyl(.020, .07, 16, .002, -.035), T(0, .03, s*.10))
    p.add("bright", cyl(.018, .16, 18, .002, -.12), m); p.put(handwheel(.24, 4, "bright", "brass"), T(.40, -.11, 0) @ R("x", 90))
    for k in range(4): a = math.radians(45+90*k); p.add("steel", box(.24, .022, .030, .004), T(.40+.20*math.cos(a), -.028, .20*math.sin(a)) @ R("y", -math.degrees(a))); p.add("steel", box(.05, .035, .045, .004), T(.40+.325*math.cos(a), -.026, .325*math.sin(a)) @ R("y", -math.degrees(a)))
    return p


def hatch(y, to, title, above):
    """The plate, its coaming and the hinged lid, which rests shut."""
    p = Part(); p.add("cream", lathe([(.31, 0), (HR, 0), (HR, .012), (.31, .012), (.31, 0)], 64, .001), UP @ T(0, 0, y)); p.add("cream", lathe([(.31, -.05), (.345, -.05), (.345, .045), (.31, .045), (.31, -.05)], 56, .003), UP @ T(0, 0, y)); p.add("steel", bolts(20, .42, .010, .010, .012), UP @ T(0, 0, y))
    [p.add("steel", box(.06, .05, .05, .004), T(-.40, y+.03, ZC+s*.10)) for s in (-.62, .62)]; put(p)
    control("door_"+to, title, T(-.40, y+.045, ZC), hatch_lid(above), ((.40, 0, 0), (.80, .26, .76)), 0, 96, axis=(0, 0, 1), kind="door", name="Door_"+to, body=[.40, .03, 0, .72, .06, .72])


def tube():
    p = Part(); n = 14; ys = np.linspace(LOW, HIGH, n+1)
    for a, b in zip(ys[:-1], ys[1:]): q = lathe([(HR, a), (HR, b)], 72, 0); q.n = q.n*-1; q.f = q.f[:, ::-1]; p.add("cream", q, UP)
    for y in (3.05, 3.90, 4.75): p.add("cream", lathe([(HR, -.035), (HR-.05, -.035), (HR-.05, -.027), (HR-.008, -.027), (HR-.008, .027), (HR-.05, .027), (HR-.05, .035), (HR, .035)], 72, .001), UP @ T(0, 0, y))
    for d in (118, 242): p.add("cream", box(.05, HIGH-LOW, .010, .002), wall(d, (LOW+HIGH)/2, .008)); p.add("cream", merge([rivet(.007).moved(T(s*.016, y, .006)) for y in np.arange(-(HIGH-LOW)/2+.065, (HIGH-LOW)/2-.065, .075) for s in (-1, 1)]), wall(d, (LOW+HIGH)/2, .008))
    put(p); lad = ladder(HIGH-LOW-.08, .32, 13); put(lad, frame((0, LOW+.02, 1.42), (0, 0, -1))); [add("steel", box(.03, .012, .22, .002), T(s*.16, y, 1.53)) for s in (-1, 1) for y in np.linspace(LOW+.63, HIGH-.70, 3)]


def fittings():
    # voice pipe from the bridge, cables and pipes up the ship's side of the ladder
    for d, r, m, y0, y1 in ((62, .024, "brass", LOW, HIGH), (72, .014, "copper", LOW, HIGH), (79, .018, "cream", LOW, HIGH), (300, .030, "cream", LOW, HIGH), (311, .012, "red_paint", LOW, 4.9), (318, .012, "cream", LOW, HIGH)):
        a = wall(d, 0, r+.028)[:3, 3]; put(pipe([(a[0], y0, a[2]), (a[0], y1, a[2])], r, m)); [put(clip(r), frame((a[0], y, a[2]), (0, 1, 0), wall(d, 0)[:3, 2])) for y in np.arange(y0+.35, y1, .72)]; put(union(r, "brass"), frame((a[0], 3.55+d/400, a[2]), (0, 1, 0)))
    for k in range(6): a = wall(278+2.6*k, 0, .034)[:3, 3]; put(cable_run([[(a[0], LOW, a[2]), (a[0], (LOW+HIGH)/2, a[2]), (a[0], HIGH, a[2])]], .0075))
    [add("steel", box(.24, .02, .006, .001), wall(284.5, y, .046)) for y in np.arange(2.9, HIGH-.10, .46)]
    # lookouts' things: binocular box, signal lamp, oilskins, flares
    m = wall(28, 4.12); b = Part(); b.add("wood", box(.24, .20, .13, .004), T(0, 0, .085)); b.add("wood_dark", box(.25, .03, .14, .004), T(0, .11, .085)); b.add("brass", box(.03, .04, .006, .001), T(0, .07, .153)); put(b, m); b = Part(); [b.add("black", lathe([(0, 0), (.030, 0), (.034, .02), (.022, .09), (.026, .15), (0, .15)], 22, .001), T(q, .17, .09) @ R("x", -78)) for q in (-.036, .036)]; b.add("black", cyl(.010, .05, 12, 0, -.025), T(0, .18, .06) @ R("y", 90)); put(b, m @ T(0, .0, -.02))
    m = wall(330, 3.42); sl = Part(); sl.add("grey", lathe([(0, -.12), (.05, -.12), (.085, -.02), (.09, .06), (.08, .065), (.075, .02), (0, .0)], 32, .002), T(0, 0, .17) @ R("y", 20)); sl.add("bright", dome(.074, .02, 28, 4), T(0, 0, .175) @ R("y", 20)); sl.add("black", box(.03, .13, .035, .006), T(0, -.12, .12)); sl.add("steel", box(.06, .10, .10, .004), T(0, -.02, .05)); put(sl, m)
    put(coat(121, "cloth_oil", .95), wall(112, HIGH-1.18, .03) @ S(.86)); put(coat(122, "cloth", .9), wall(236, HIGH-1.22, .03) @ S(.84)); m = wall(150, 3.35); r = Part(); r.add("wood_dark", box(.30, .05, .09, .003), T(0, -.10, .05)); r.add("wood_dark", box(.30, .03, .09, .003), T(0, .06, .05)); [r.add("red_paint" if i % 2 else "green_paint", cyl(.017, .22, 16), T(-.11+.055*i, -.09, .05) @ R("x", -90)) for i in range(5)]; put(r, m)
    # upper hatch notice, depth, boxes, and the joint that can weep
    RM.face("p_watch", .20, .057, wall(0, HIGH-.42, .006)); RM.dial(.17, "depth", wall(0, HIGH-1.18), 90); put(junction_box(.16, .14, .08, "cream", (2, 0)), wall(338, HIGH-.78)); put(switch_box(.12, .17, .07), wall(20, HIGH-.80)); put(junction_box(.14, .18, .08, "black", (2, 1)), wall(8, 2.95)); RM.phone("conning_tower", wall(0, 4.02) @ S(.9))
    a = wall(300, 3.62, .058)[:3, 3]; RM.leak("conning_tower_1", "Weeping flange, conning tower", frame(a, wall(300, 0)[:3, 2], (0, 1, 0)) @ R("z", 90), .11); a = wall(79, HIGH-1.10, .046)[:3, 3]; RM.leak("conning_tower_2", "Weeping joint under the bridge", frame(a, wall(79, 0)[:3, 2], (0, 1, 0)) @ R("z", 90), .10)
    RM.lamp("tower", wall(352, 3.36), False, .55, 2.6, True); RM.lamp("tower_night", wall(8, HIGH-.20, .0) @ T(0, -.05, 0), False, .8, 2.6, False, "red", .8)
    node("Lamp_day_hatch", T(0, HIGH+.35, ZC), None, None, lamp="day", energy=22.0, range=8.5, shadow=1, offset=0, spot=17)
    # the way up, for whoever climbs
    for name, y, z in (("control_room", 0, 1.10), ("conning_tower", 3.1, 1.10), ("bridge", HIGH+.05, .62)): node("Climb_"+name, T(0 if name != "bridge" else .62, y, z), None, None, marker="climb")


if __name__ == "__main__":
    tube(); hatch(LOW, "control_room_conning_tower", "Lower hatch", False); hatch(HIGH, "conning_tower_bridge", "Upper hatch", True); fittings(); RM.save(os.path.join(faces.HERE, "../conning_tower_mesh.glb"))
