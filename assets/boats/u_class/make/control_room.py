"""U-class control room, with the small spaces ahead of it. Bulkheads, periscopes and headroom are measured from a published side view
of the class. No photograph of this room has been found, so the stations are the T-class instruments on smaller stands of her own,
arranged by estimate. Run: python3 control_room.py [--fast]"""
import os, sys
U = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(U, "../../t_class/make"))
import control_room as C
from control_room import *

C.HR, C.ZF, C.AFTER_SCOPE, C.TUBES, C.EXTERNAL = 2.26, -4.2, 1.86, 4, False
C.rnd = rnd = np.random.default_rng(37)
IN = .17                       # how far each side's stations stand in from where the T-class has them
LOW = 2.26-2.44                # how much lower the deckhead is
C.PALETTE.update(lino="chequer", wood_dark="grey", blue_grey="black", orange_wood="brass", cloth_green="cloth_navy", cloth="cloth_navy")


def stool(back=True, w=.40, d=.36, h=.46):
    """Round steel stool on a pillar bolted to the plates."""
    p = Part(); p.add("steel", lathe([(0, 0), (.13, 0), (.13, .012), (.05, .03), (.028, .05), (.028, h-.06), (.06, h-.04), (.06, h-.03), (0, h-.03)], 32, .002).moved(R("x", -90))); p.add("steel", bolts(6, .105, .008, .007, .012), R("x", -90))
    p.add("leather", lathe([(0, h-.035), (.165, h-.035), (.178, h-.015), (.172, h+.012), (.13, h+.028), (0, h+.032)], 40, .004).moved(R("x", -90))); p.add("brass", torus(.170, .004, 48, 6).moved(T(0, h-.028, 0) @ R("x", 90))); return p


def small_wheel(R0=.29):
    """Four spokes and a black rim, smaller than the T-class wheel."""
    p = Part(); p.add("gloss", torus(R0, .017, 60, 14)); p.add("brass", lathe([(0, -.05), (.045, -.05), (.052, .02), (.036, .05), (0, .058)], 32, .003))
    for i in range(4):
        a = math.radians(90*i+45); c, s = math.cos(a), math.sin(a); p.add("brass", sweep([(.04*c, .04*s, 0), (.6*R0*c, .6*R0*s, .012), (R0*c, R0*s, 0)], .0115, 12, cap=False))
    c = math.cos(math.radians(45)); p.add("brass", lathe([(0, .01), (.012, .01), (.016, .05), (.014, .10), (.017, .12), (0, .135)], 18, 0).moved(T(R0*c, R0*c, 0))); return p


def diving_panel():
    """High pressure air in two rows of five large valves, with the vent levers standing beside them."""
    zc = .72; W = 1.62; m = frame((1.60, 1.12, zc), (-1, -.05, 0)); p = Part()      # local +X runs aft
    p.add("green_paint", box(W, .74, .016, .003).moved(T(0, -.19, 0))); p.add("cream", box(W, .34, .016, .003).moved(T(0, .37, 0)))
    for y in (-.56, .19, .54): p.add("steel", box(W+.02, .035, .035, .004).moved(T(0, y, -.006)))
    for x in np.arange(-W/2+.06, W/2, .30): p.add("steel", bolt(.009, .008).moved(T(x, .19, .012))); p.add("steel", bolt(.009, .008).moved(T(x, -.56, .012)))
    put(p, m); solid((1.80, 1.0, zc), (.62, 2.0, W))
    for r, y in enumerate((-.38, -.08)):
        put(pipe([(-W/2+.05, y, .060), (.12, y, .060)], .030, "copper"), m)
        for c in range(5):
            x = -W/2+.13+c*.185; v = Part(); v.add("brass", lathe([(.026, .02), (.042, .03), (.042, .085), (.030, .095), (.030, .115), (.018, .12)], 18, .001)); v.add("brass", bolts(4, .035, .005, .005, .085)); v.add("bright", cyl(.0075, .05, 10, .0004, .115, False))
            v.put(handwheel(.150, 4, ("black", "red_paint")[r], "brass"), T(0, 0, .155) @ R("z", rnd.random()*80)); put(v, m @ T(x, y, 0)); put(plate(uv[f"p_v{(c+r*5) % 16}"], .070, .024), m @ T(x, y-.112, .009))
            put(pipe([(x, y+.03, .06), (x, y+.13, .045), (x, y+.17, .0)], .012, "copper"), m)
    for i, (x, d, u, path, hi) in enumerate(((-.64, .22, "hpair", "systems.hp_air", 1), (-.36, .22, "air", "systems.air_quality", 1), (-.12, .15, "small0", None, 0), (.07, .15, "small2", None, 0))):
        g, z = gauge(d, uv[u], "black", "brass", bolts_n=6 if d > .2 else 0); q = m @ T(x, .37, .004); put(g, q)
        if path: pointer(path, q @ T(0, 0, z), d*.36, 135, -135, 0, hi)
        else: put(needle(d*.36), q @ T(0, 0, z) @ R("z", 100-90*i))
        put(pipe([(x, .37-d*.5, .02), (x, .21, .03), (x, .16, .01)], .006, "copper"), m)
    # vent levers in a slotted quadrant stand, long enough to put an arm into
    x = .38; q = Part(); q.add("gloss", box(.18, .34, .05, .006, .015).moved(T(0, .02, .025))); q.add("dark", box(.022, .27, .003).moved(T(0, .03, .051))); q.add("brass", box(.10, .006, .004).moved(T(0, .16, .051))); q.add("brass", box(.10, .006, .004).moved(T(0, -.10, .051)))
    for dx, cid, t, grip in ((0, "main_vents", "Main vents", "red"), (.25, "q_tank", "Q tank", "brass")):
        put(q, m @ T(x+dx, .33, .008)); control(cid, t, m @ T(x+dx, .33, .045) @ R("y", 90) @ R("z", 90), lever(.23, grip), ((0, .12, 0), (.30, .28, .14)), -38, 38); put(plate(uv["p_"+cid], .16, .052), m @ T(x+dx, .125, .009))
    bv = Part(); bv.add("brass", lathe([(.05, 0), (.05, .02), (.035, .03), (.035, .07), (.02, .08), (.02, .10)], 22, .002)); bv.add("steel", bolts(6, .043, .005, .005, .02))
    put(bv, m @ T(x, -.06, .008)); control("blow_main", "Blow main ballast", m @ T(x, -.06, .105), handwheel(.23, 4, "red_paint", "brass"), ((0, 0, .03), (.24, .24, .10)), 0, -540, kind="valve"); put(plate(uv["p_blow_main"], .14, .046), m @ T(x, -.215, .009))
    put(bv, m @ T(x+.25, -.06, .008) @ S(.8)); control("compressor", "Air compressor", m @ T(x+.25, -.06, .085), handwheel(.16, 4, "brass", "brass"), ((0, 0, .03), (.18, .18, .10)), 0, -360, kind="valve"); put(plate(uv["p_compressor"], .14, .036), m @ T(x+.25, -.185, .009))
    tb = Part(); tb.add("black", lathe([(0, 0), (.085, 0), (.085, .025), (.075, .032), (0, .032)], 36, .002)); put(tb, m @ T(x+.125, -.36, .008)); h = Part(); h.add("brass", extrude([(-.012, -.03), (.012, -.03), (.007, .085), (-.007, .085)], .012, .002)); h.add("red", dome(.013, .02, 14, 5).moved(T(0, .075, .010)))
    control("trim_pump", "Trim pump", m @ T(x+.125, -.36, .045), h, ((0, 0, .02), (.18, .18, .08)), 75, -75); put(plate(uv["p_trim_pump"], .24, .056), m @ T(x+.125, -.482, .009))
    # air bottles racked under the panel in place of a chest
    for y in (.12, .34):
        put(Part().add("grey", lathe([(0, -.70), (.05, -.69), (.092, -.62), (.095, -.55), (.095, .55), (.092, .62), (.05, .69), (.026, .70), (.026, .76), (0, .76)], 28, .003)), T(1.78, y, zc)); put(Part().add("brass", lathe([(0, 0), (.032, 0), (.032, .05), (.018, .07), (0, .07)], 16, .002)), T(1.78, y, zc+.74))
        for z in (-.42, .42): put(Part().add("steel", torus(.099, .007, 32, 6)), T(1.78, y, zc+z))


def lights():
    """Fewer lamps than the T-class has, closer over the work."""
    lamp("helm", over(-13, -.90, .20), False, .70, 3.2); lamp("chart", over(27, -.95, .30), False, .50, 2.4, False); lamp("planes", over(-20, 1.20, .30), True, .66, 3.0); lamp("panel", over(24, .55, .28), True, .55, 2.8)
    lamp("after", over(3, 3.20, .19), False, .68, 3.3); lamp("firing", over(31, 3.55, .33), False, .42, 2.3, False); lamp("phones", over(-31, 3.55, .33), False, .42, 2.3, False); lamp("passage", T(.40, 1.98, -2.9) @ R("x", 90), False, .50, 2.8, True)
    for n, phi, z, o, e in (("a", -21, -.45, .30, .95), ("b", 21, 1.95, .32, .95), ("c", -17, 3.85, .28, .95)): lamp(n, over(phi, z, o), False, e, 2.6, True, "red", None, .8)


def places():
    [solid((side*(C.HR-.34), 1.0, (C.ZF+C.ZA)/2), (.35, 2.2, C.ZA-C.ZF)) for side in (-1, 1)]
    for name, x, z, look, eye in (("helm", -.42, -.62, (0, -1), 1.15), ("planes", -.53, 1.20, (-1, 0), 1.35), ("ballast", .85, 1.05, (1, 0), 1.62), ("hydrophone", -.69, 3.50, (-1, 0), 1.15), ("periscope", 0, .62, (0, -1), 1.62), ("fruit_machine", .65, 4.08, (1, 0), 1.62), ("chart", .55, -.82, (1, 0), 1.62), ("torpedo", .63, 3.08, (1, 0), 1.62)):
        node("Stn_"+name, frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="station", eye_height=eye)
    for i, (x, z, yaw) in enumerate(((.30, 2.75, 0), (.05, 3.40, 0), (.02, 4.10, 0))): node(f"Spawn_{i+1}", T(x, 0, z) @ R("y", yaw), None, None, marker="spawn")
    for i, (x, z, look, pose) in enumerate(((-.42, -.66, (0, -1), "sit"), (-.45, .55, (-1, 0), "sit"), (-.45, 1.85, (-1, 0), "sit"), (.90, .45, (1, 0), "stand"), (-.69, 3.50, (-1, 0), "sit"), (.70, 3.05, (1, 0), "stand"))): node(f"Crew_{i+1}", frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="crew", pose=pose)


if __name__ == "__main__":
    C.seat, C.planes_wheel = stool, small_wheel
    shell(); deck(); at(0, LOW, -.10); trunk(); at()
    C.PALETTE["wood"] = "cream"; bulkhead(Z0, 1, (-1.75, -1.05, 1.0, 1.5), (.05, .75, 1.84), "f69"); bulkhead(Z1, -1, (-1.5, -.55, .55, 1.5), (-.34, .34, 1.84), "f98"); passage(Z0, C.ZF+.012, .05, .75); del C.PALETTE["wood"]      # her passage is painted steel
    longs(); at(0, LOW, 0); crown(); at(); lights(); helm()
    at(IN); planes(); at(-IN); diving_panel(); tank_dials(); at(-.07); chart_table()
    at(IN, 0, 6.92, 180); hydrophone(); at(-IN, 0, 7.06, 180); fruit_machine(); torpedo_panel()      # the sound man to port, the firing side to starboard
    at(); after_end(); at(0, LOW*.8); scopes(); at(); dressing(); fill(); places()
    save(os.path.join(U, "../control_room_mesh.glb"))
