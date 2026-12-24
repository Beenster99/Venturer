"""V-class control room, after photographs taken aboard HMS Voracious in 1945: black gauges on a white board over the plane wheels, the diving
panel's rows of small wheels between polished grab rails, and the box of tube orders. Her length is scaled from her sister class's side view and the
places of the other stations are estimates. Run: python3 control_room.py [--fast]"""
import os, sys
V = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [V, os.path.join(V, "../../t_class/make"), os.path.join(V, "../../../parts/make")]
import importlib.util
import v_faces as VF
spec = importlib.util.spec_from_file_location("t_control_room", os.path.join(V, "../../t_class/make/control_room.py")); C = importlib.util.module_from_spec(spec); spec.loader.exec_module(C)
from kit import *
from parts import *
from room import Room

C.HR, C.ZF, C.AFTER_SCOPE, C.TUBES, C.EXTERNAL = 2.30, -4.4, 1.80, 4, False
C.rnd = rnd = np.random.default_rng(68)
WHITE = dict(cream="white", cork="white", wood_dark="grey", blue_grey="steel", orange_wood="white", cloth_green="cloth_navy")
C.PALETTE.update(WHITE)
IN, LOW = .13, 2.30-2.44
put, solid, node, control, pointer, at, over, uv = C.put, C.solid, C.node, C.control, C.pointer, C.at, C.over, C.uv
HULL = Room("control_room", C.ZF, C.ZA, C.HR, seed=68, fast=C.FAST); HULL.paint, HULL.riveted = WHITE, False


def faces_():
    """Her own atlas: the shared faces with black gauges and the tube orders box."""
    board = tuple(int(q*C.A.size) for q in uv["n_damage"]); board = C.A.im.crop(board); new = {k: f() for k, f in VF.BLACK.items()}; new["tube_orders"] = VF.tube_orders(); new["n_damage"] = board
    A = VF.again(C.A, new); uv.update(A.pack()); A.im.save(os.path.join(V, "../dials_v_class.png"))


def hull_():
    """A welded hull: smooth plating, frames without rivets, round-headed doorways."""
    HULL.shell("white", "white", skip=lambda x, y, z: math.hypot(x, z-.95) < .74 and y > 0, gap=(.2, 1.7, 20)); HULL.bulkhead(C.Z0, 1, ((.40, .70, 1.80, .04),), (-1.7, -1.05, 1.0, 1.55)); HULL.bulkhead(C.Z1, -1, ((0, .68, 1.82, .03),), (-1.5, -.55, .55, 1.5))
    for z, x0, x1 in ((C.Z0, .05, .75), (C.Z1, -.34, .34)): [solid(((a+b)/2, 1.2, z), (b-a, 2.4, .1)) for a, b in ((-2.3, x0), (x1, 2.3))]; solid((0, 2.14, z), (4, .6, .1))


def stool(back=True, w=.40, d=.36, h=.46):
    """Folding canvas-topped stool in light steel tube."""
    p = Part()
    for s in (-1, 1): p.add("bright", sweep(fillet([(-w*.45, .01, s*d*.42), (w*.40, h-.03, s*d*.42)], .02), .011, 8)); p.add("bright", sweep(fillet([(w*.45, .01, s*d*.36), (-w*.40, h-.03, s*d*.36)], .02), .011, 8)); p.add("bright", sweep([(s*w*.40, h-.03, -d*.45), (s*w*.40, h-.03, d*.45)], .012, 8)); p.add("bright", sweep([(s*w*.45, .012, -d*.42), (s*w*.45, .012, d*.42)], .011, 8))
    p.put(cushion(w, d, .045), T(0, h-.02, 0)); return p


def wheel(R0=.31):
    """Three broad spokes, bright rim worn by hands."""
    p = Part(); p.add("bright", torus(R0, .016, 60, 14)); p.add("steel", lathe([(0, -.05), (.05, -.05), (.056, .02), (.040, .05), (0, .055)], 32, .003))
    for i in range(3): a = math.radians(120*i+90); m = R("z", 120*i); p.add("steel", extrude([(-.022, .04), (.022, .04), (.012, R0-.01), (-.012, R0-.01)], .010, .003, True, -.005), m)
    p.add("black", lathe([(0, .01), (.012, .01), (.017, .05), (.015, .10), (.018, .12), (0, .135)], 18, 0), T(0, R0, 0)); return p


def plane_board():
    """White board carrying two big shallow gauges with the deep gauge between and above, trim and speed below, and a small arc over each wheel."""
    m = frame((-1.60, 1.47, 1.20), (1, -.12, 0)); b = Part(); b.add("white", box(1.98, .94, .016, .003, .03), T(0, -.02, -.012)); b.add("steel", box(1.90, .035, .03, .003), T(0, -.44, .0)); b.add("bright", screw_corners(1.88, .84, -.002, .009)); put(b, m)
    for x, y, d, u, path, a0, a1, lo, hi, nm in ((.65, .05, .44, "shallow", "boat.depth_m", 135, -135, 0, 100*.3048, "shallow"), (-.65, .05, .44, "shallow", "boat.depth_m", 135, -135, 0, 100*.3048, "after"), (0, .14, .34, "deep", "boat.depth_m", 135, -135, 0, 350*.3048, "deep"),
                                                 (.15, -.19, .25, "trim", "boat.pitch_deg", 110, -110, -20, 20, "trim"), (-.15, -.19, .25, "heavy", "systems.trim_error_t", 110, -110, -10, 10, "heavy"), (.33, -.05, .15, "speed", "boat.speed_kn", 135, -135, 0, 16, "speed")):
        g, zz = gauge(d, uv[u], "steel", "steel", bolts_n=12 if d > .3 else 8, depth=.085 if d > .3 else .06); put(g, m @ T(x, y, 0)); pointer(path, m @ T(x, y, zz), d*.37, a0, a1, lo, hi, z=.010)
        q = m @ T(x, y-d*.5-.045, .02)
        if d > .3: put(Part().add("brass", cyl(.013, .14, 14, .001, -.07), R("y", 90)).add("brass", lathe([(.012, 0), (.020, .01), (.020, .03), (0, .036)], 16, .001)).add("brass", cyl(.008, .06, 10), T(0, .0, 0) @ R("x", -90)), q)
    for x in (.65, -.65): lp, lg = dial_lamp(.17); lm = m @ T(x, .325, .15); put(lp, lm); node(f"Lamp_dial_board{'f' if x > 0 else 'a'}", lm, None, lg, lamp="dial", energy=.36, range=1.1, shadow=0, offset=0, spot=62)
    k = Part(); k.add("brass", lathe([(0, 0), (.032, 0), (.034, .008), (.034, .022), (.026, .03), (0, .03)], 26, .001)); k.add("red", box(.005, .024, .002, .0003), T(0, .017, .031)); q = m @ T(.0, -.40, .02); put(Part().add("black", box(.15, .12, .05, .006, .02)), q @ T(0, 0, -.02)); control("depth_order", "Ordered depth", q @ T(0, .008, .008), k, ((0, 0, .02), (.11, .11, .08)), 135, -135, kind="knob"); put(plate(uv["p_depth"], .13, .032), q @ T(0, -.047, .008))


def diving_panel():
    """Banks of small wheels on valve blocks, white cast chests between them, upright grab rails in front, gauges above; the levers on a dark plate aft."""
    zc = .74; W = 1.72; m = frame((1.62, 1.02, zc), (-1, -.05, 0)); p = Part(); p.add("dark", box(W, 1.20, .016, .003), T(0, .02, -.03)); [p.add("steel", box(W+.02, .04, .05, .004), T(0, y, -.01)) for y in (-.60, .62)]; put(p, m); solid((1.82, 1.0, zc), (.62, 2.0, W))
    k = 0
    for g, x0 in enumerate((-.74, -.30)):
        for c in range(2):
            for r in range(5):
                x = x0+c*.150; y = -.46+r*.165; v = Part(); v.add("steel", box(.10, .11, .07, .010, .02), T(0, 0, .035)); v.add("brass", lathe([(.028, .07), (.028, .09), (.016, .10), (.016, .13)], 14, .001)); v.add("steel", bolts(4, .040, .005, .005, .07)); v.put(handwheel(.112, 5, "steel" if (r+c+g) % 3 else "black", "brass"), T(0, 0, .155) @ R("z", rnd.random()*72)); put(v, m @ T(x, y, 0))
                if c == 0: put(plate(uv[f"p_v{k % 16}"], .058, .020), m @ T(x+.075, y-.078, .012)); k += 1
        for x in (x0-.072, x0+.224): put(Part().add("bright", sweep(fillet([(x, -.54, .02), (x, -.54, .22), (x, .30, .22), (x, .30, .02)], .06, 8), .014, 12)), m)
        # white chest and its cross-handled master cock
        h = Part(); x = x0+.320; h.add("white", lathe([(0, -.44), (.045, -.44), (.052, -.42), (.052, -.12), (.070, -.10), (.070, .02), (.052, .04), (.052, .28), (.045, .30), (0, .30)], 28, .004), T(x, 0, .075) @ R("x", -90)); h.add("steel", bolts(6, .050, .007, .008, .13), T(x, -.04, 0)); h.add("brass", cyl(.020, .09, 16, .002, .13), T(x, -.04, 0)); [h.add("bright", sweep([(x-.06*math.cos(a), -.04-.06*math.sin(a), .215), (x+.06*math.cos(a), -.04+.06*math.sin(a), .215)], .009, 9)) for a in ((.3, 1.87) if g else (1.2, 2.77))]; put(h, m)
        for i in range(3): put(pipe([(x0-.02+i*.12, .34, .035), (x0-.02+i*.12, .58, .035), (x0-.02+i*.12, .80, -.05)], .013 if i else .020, ("copper", "white", "steel")[(i+g) % 3]), m); put(union(.013 if i else .020), frame((m @ np.array([x0-.02+i*.12, .60, .035, 1]))[:3], (0, 1, 0)))
    for x, d, u, path, hi in ((-.70, .19, "hpair", "systems.hp_air", 1), (-.48, .19, "air", "systems.air_quality", 1), (-.26, .15, "small0", None, 0), (-.07, .15, "small2", None, 0)):
        g, z = gauge(d, uv[u], "steel", bolts_n=6 if d > .18 else 0); q = m @ T(x, .50, .03); put(g, q)
        if path: pointer(path, q @ T(0, 0, z), d*.36, 135, -135, 0, hi)
        else: put(needle(d*.36), q @ T(0, 0, z) @ R("z", 60+200*x))
    # dark plate with the working levers, braced by two bright bars
    x = .42; s = Part(); s.add("black", box(.70, 1.12, .014, .003), T(.50, .02, -.004)); [s.add("bright", box(.74, .035, .010, .002), T(.50, y, .010)) for y in (.60, .085)]; s.add("bright", bolts(1, 0, .012, .010, .012), T(.17, .60, 0)); put(s, m)
    q = Part(); q.add("steel", box(.17, .30, .045, .006, .015), T(0, .02, .022)); q.add("dark", box(.020, .24, .003), T(0, .04, .046))
    for dx, cid, t, grip in ((0, "main_vents", "Main vents", "red"), (.25, "q_tank", "Q tank", "black")): put(q, m @ T(x+dx, .33, .004)); control(cid, t, m @ T(x+dx, .33, .045) @ R("y", 90) @ R("z", 90), C.lever(.21, grip), ((0, .11, 0), (.30, .26, .14)), -38, 38); put(plate(uv["p_"+cid], .16, .052), m @ T(x+dx, .140, .005))
    bv = Part(); bv.add("brass", lathe([(.05, 0), (.05, .02), (.035, .03), (.035, .07), (.02, .08), (.02, .10)], 22, .002)); bv.add("steel", bolts(6, .043, .005, .005, .02))
    for dx, cid, t, d, paint, turn, sz in ((0, "blow_main", "Blow main ballast", .22, "red_paint", -540, (.24, .24, .10)), (.25, "compressor", "Air compressor", .16, "white", -360, (.18, .18, .10))): put(bv, m @ T(x+dx, -.08, .004)); control(cid, t, m @ T(x+dx, -.08, .10), handwheel(d, 5, paint, "brass"), ((0, 0, .03), sz), 0, turn, kind="valve"); put(plate(uv["p_"+cid], .14, .042), m @ T(x+dx, -.225, .005))
    tb = Part(); tb.add("steel", lathe([(0, 0), (.085, 0), (.085, .025), (.075, .032), (0, .032)], 36, .002)); put(tb, m @ T(x+.125, -.38, .004)); h = Part(); h.add("brass", extrude([(-.012, -.03), (.012, -.03), (.007, .085), (-.007, .085)], .012, .002)); h.add("red", dome(.013, .02, 14, 5), T(0, .075, .010)); control("trim_pump", "Trim pump", m @ T(x+.125, -.38, .040), h, ((0, 0, .02), (.18, .18, .08)), 75, -75); put(plate(uv["p_trim_pump"], .24, .056), m @ T(x+.125, -.500, .005))
    c = Part(); c.add("grey", box(W, .42, .30, .005), T(0, .21, -.17)); [c.add("grey", box(.38, .32, .012, .004), T(-W/2+.24+i*.41, .22, -.014)) for i in range(4)]; [c.add("bright", box(.012, .06, .018, .002), T(-W/2+.38+i*.41, .26, .0)) for i in range(4)]; put(c, frame((1.62, 0, zc), (-1, 0, 0)))


def tube_orders():
    """The box of lit windows above the firing panel, on the after bulkhead beside it, sloping up to the reader."""
    m = T(-.70, .74, C.Z1-.17) @ R("y", 180) @ R("x", -20) @ S(.78); w, h = .46, .351; b = Part(); b.add("black", box(w, h, .09, .006, .012), T(0, 0, -.045)); b.add("dials", quad(w-.02, h-.02, uv["tube_orders"], .001)); b.add("bright", screw_corners(w-.045, h-.045, .001, .008))
    [b.put(C.knob(.018, "bright"), T(-w/2+.0605+i*.1131, -.132, .001) @ R("z", 25*i-40)) for i in range(4)]; put(b, m); put(cable_run([[(-.1+.05*i, h/2-.02, -.05), (-.1+.05*i, h/2+.05, -.07), (-.1+.05*i, h/2+.16, -.20)] for i in range(4)], .008), m); put(Part().add("steel", box(.30, .05, .18, .004), T(0, -.02, -.16)), m)


def lights():
    lamp = C.lamp; lamp("helm", over(-9, -.88, .18), True, .70, 3.3); lamp("chart", over(25, -.98, .28), False, .52, 2.5, False); lamp("planes", over(-18, .45, .28), False, .66, 3.0); lamp("panel", over(27, 1.62, .30), False, .62, 2.9)
    lamp("after", over(4, 3.05, .18), True, .72, 3.4); lamp("phones", over(31, 3.95, .32), False, .46, 2.4, False); lamp("firing", over(-24, 3.40, .38), False, .46, 2.4, False); lamp("passage", T(.40, 2.02, -3.0) @ R("x", 90), False, .52, 2.9, True)
    for n, phi, z, o, e in (("a", -20, -1.05, .30, .95), ("b", 19, .95, .34, .95), ("c", -19, 3.25, .30, .95)): lamp(n, over(phi, z, o), False, e, 2.7, True, "red", None, .8)


def places():
    [solid((side*(C.HR-.34), 1.0, (C.ZF+C.ZA)/2), (.35, 2.2, C.ZA-C.ZF)) for side in (-1, 1)]
    for name, x, z, look, eye in (("helm", -.42, -.62, (0, -1), 1.15), ("planes", -.57, 1.20, (-1, 0), 1.35), ("ballast", .89, 1.05, (1, 0), 1.62), ("hydrophone", .73, 3.40, (1, 0), 1.15), ("periscope", 0, .62, (0, -1), 1.62), ("fruit_machine", -.69, 2.98, (-1, 0), 1.62), ("chart", .60, -.82, (1, 0), 1.62), ("torpedo", -.67, 3.98, (-1, 0), 1.62)): node("Stn_"+name, frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="station", eye_height=eye)
    for i, (x, z, yaw) in enumerate(((.35, 2.75, 0), (.05, 3.45, 0), (.05, 4.10, 0))): node(f"Spawn_{i+1}", T(x, 0, z) @ R("y", yaw), None, None, marker="spawn")
    for i, (x, z, look, pose) in enumerate(((-.42, -.66, (0, -1), "sit"), (-.49, .55, (-1, 0), "sit"), (-.49, 1.85, (-1, 0), "sit"), (.95, .45, (1, 0), "stand"), (.73, 3.40, (1, 0), "sit"), (-.75, 4.05, (-1, 0), "stand"))): node(f"Crew_{i+1}", frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="crew", pose=pose)


if __name__ == "__main__":
    faces_(); C.seat, C.planes_wheel = stool, wheel
    hull_(); C.deck(); at(0, LOW, -.10); C.trunk(); at(); C.PALETTE["wood"] = "white"; C.passage(C.Z0, C.ZF+.012, .05, .75); C.PALETTE["wood"] = "wood"
    C.longs(); at(0, LOW, 0); C.crown(); at(); lights(); C.helm()
    at(IN); C.plane_wheels(); plane_board(); C.behind_planes(); C.fruit_machine(); C.torpedo_panel(); tube_orders(); at(-IN); diving_panel(); at(-IN, -.12); C.tank_dials(); at(-IN); C.hydrophone(); at(-.05); C.chart_table()
    at(); C.after_end(); at(0, LOW*.8); C.scopes(); at(); C.dressing(); C.fill(); places()
    for n in HULL.nodes: n.name = "Hull"+n.name
    C.nodes.extend(HULL.nodes); C.save(os.path.join(V, "../control_room_mesh.glb"))
