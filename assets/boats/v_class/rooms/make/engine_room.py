"""V-class engine and motor room, after photographs taken aboard HMS Voracious: two big telegraphs hanging under the deckhead with a lamp between
them, bright rounded covers on the ends of low engines, white generators, and boxes of spares stacked both sides. Diesel-electric like the U-class.
Lengths are scaled from her sister class's side view; what the photographs do not show is an estimate. Run: python3 engine_room.py [--fast]"""
from borrow import *
import engine_room as E                  # the T-class script; this one is run, never imported

F, M, A = 6.8, 13.0, 17.9                # forward bulkhead, after end of the generators, after bulkhead
RM = make("engine_room", F, A, lambda z: R0-.40*max(0, (z-10.5)/7.4)**2.4*.4, 91); uv = RM.uv; put, solid, add, control = RM.put, RM.solid, RM.add, RM.control
RM.paint = {**PAINT, "green_paint": "white", "wood": "black"}
U = borrow(u_class("engine_room"), RM, z=.5, F=F-.5, M=M-.5, A=A-.5, E0=8.40, PAINT=dict(engine="grey")); SIDES = E.SIDES


def structure():
    RM.shell("white", low=-120); RM.bulkhead(F, 1, ((0, .66, 1.76, .06),), (-1.7, -1.1, -.6, .6, 1.1, 1.7), below=1.1); RM.bulkhead(A, -1, ((0, .66, 1.72, .06),), (-1.6, -1.1, -.6, .6, 1.1, 1.6), below=1.0)
    RM.door_leaf(0, F+.03, 1, .66, 1.76, .06, 1, 97, mat="white", to="control_room_engine_room", title="Door to the control room"); RM.door_leaf(0, A-.03, -1, .66, 1.72, .06, -1, 97, mat="white", to="motor_room_after_ends", title="Door to the after space")
    RM.plates(-.42, .42, F+.02, A-.02, "chequer", .84, .80); add("dark", box(3.0, .02, A-F, .001), T(0, -1.15, (A+F)/2))
    for s in (-1, 1):
        add("steel", box(.035, .07, A-F, .004), T(s*.44, -.036, (A+F)/2)); add("steel", box(.035, .07, M-F, .004), T(s*.72, -.036, (M+F)/2)); [add("steel", box(.28, .012, .045, .002), T(s*.58, -.008, z)) for z in np.arange(F+.2, M, .20)]
        for x, y, r, mt in ((s*.50, -.45, .045, "white"), (s*.62, -.60, .055, "copper"), (s*.55, -.80, .05, "steel"), (s*.62, -.30, .022, "brass")): RM.long_pipe([(x, y, z) for z in np.arange(F+.1, A-.1, 1.1)], r, mt)
        add("chequer", box(.62, .012, A-M-.1, .002), T(s*.76, -.008, (A+M)/2+.05)); solid((s*1.46, 1, (F+A)/2), (1.52, 2.4, A-F)); solid((s*1.43, 1.2, F), (2.2, 2.6, .1)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1))
        # two bright bent feed pipes along each engine, where the U-class has a guard rail
        for k in (0, 1): x = .72+.07*k; y = .74-.13*k; add("bright", sweep(fillet([(s*(x+.10), .30, 9.05), (s*x, y, 9.35), (s*x, y, M-.35), (s*(x+.08), .05, M-.12)], .12), .024, 12)); [put(union(.024, "bright"), frame((s*x, y, z), (0, 0, 1))) for z in (9.75, 11.3)]
    RM.floor()


def stands():
    """The control position at the forward end of each engine: a bright rounded cover, the fuel wheel and starting lever on a low box, and a round gauge on a stalk."""
    for s, side, name in SIDES:
        m = T(s*1.0, 0, 8.52) @ R("y", 180); p = Part(); arch = [(-.36, 0), (.36, 0), (.36, .46)]+[(.36*math.cos(a), .46+.34*math.sin(a)) for a in np.linspace(.1, math.pi-.1, 14)]+[(-.36, .46)]
        p.add("grey", extrude(arch, .30, .02, True, -.32)); p.add("bright", extrude([(x*.93, .03+y*.93) for x, y in arch], .030, .012), T(0, 0, -.02)); p.add("steel", merge([bolt(.013, .012).moved(T(.315*math.cos(a), .46+.295*math.sin(a), .010)) for a in np.linspace(0, math.pi, 9)]+[bolt(.013, .012).moved(T(q*.315, y, .010)) for q in (-1, 1) for y in (.10, .25, .40)])); put(p, m)
        c = Part(); c.add("black", lathe([(.20, 0), (.20, .05), (.14, .07), (.14, .10), (.05, .11), (0, .11)], 44, .004)); c.add("steel", bolts(10, .175, .009, .009, .05)); put(c, m @ T(0, .27, .010))      # bearing cap low down
        b = Part(); b.add("grey", box(.56, .20, .16, .012, .03), T(0, .66, .07)); b.add("bright", screw_corners(.50, .15, .151, .008)); put(b, m)
        hub = Part(); hub.add("brass", lathe([(.05, 0), (.05, .02), (.03, .03), (.022, .06), (.022, .09)], 24, .002)); w = m @ T(-s*.14, .66, .15); put(hub, w); wh = handwheel(.25, 4, "bright", "steel"); wh.add("black", lathe([(0, 0), (.012, 0), (.016, .03), (.012, .07), (0, .074)], 14, 0), T(.110, 0, .045)); control("diesel_throttle_"+side, name+" engine fuel wheel", w @ T(0, 0, .075), wh, ((0, 0, .04), (.30, .30, .13)), 0, -540, kind="wheel")
        w = m @ T(s*.15, .64, .15); lv = Part(); lv.add("steel", lathe([(0, -.016), (.03, -.016), (.03, .016), (0, .016)], 20, .001)); lv.add("bright", extrude([(-.012, 0), (.012, 0), (.008, .24), (-.008, .24)], .012, .002, True, -.006)); lv.add("black", lathe([(0, .23), (.014, .23), (.017, .28), (.014, .34), (0, .35)], 16, .001), R("x", -90)); control("diesel_"+side, name+" diesel, start and stop", w @ T(0, 0, .03) @ R("y", 90) @ R("z", 90), lv, ((0, .16, 0), (.24, .38, .16)), 38, -38)
        RM.face("p_eng"+side[0], .20, .052, m @ T(0, .595, .1515))
        # revolution counter on a bright stalk, small gauges beside it, oil and water cocks below
        g, z = gauge(.26, uv["revs"], "bright", "steel", bolts_n=0, depth=.07); q = m @ T(0, 1.18, .03) @ R("x", -10); put(g, q); RM.pointer(f"machinery.{side}.engine_rpm", q @ T(0, 0, z), needle(.095, "needle_dark"), 135, -135, 0, 400); add("bright", cyl(.017, .30, 14, .002), m @ T(0, .76, .04) @ R("x", -90))
        for x, y, n, a in ((-.25, 1.08, "g4", -30), (.25, 1.08, "g5", 40), (-.27, 1.27, "g6", 10), (.27, 1.27, "g3", -60)): RM.dial(.13, n, m @ T(x, y, .02), a, "bright"); put(pipe([(x, y-.06, .03), (x*.9, .86, .02), (x*.7, .72, .0)], .006, "copper"), m)
        for x, y, d, wl in ((-.30, .20, .15, "steel"), (.30, .20, .15, "steel"), (.0, .06, .12, "brass")): put(valve(d, wheel=wl, stem=.07, s=.026, body="grey"), m @ T(x, y, .03))
        solid((s*.98, .7, 8.46), (.74, 1.4, .44))


def telegraphs():
    """The pair of telegraph drums over the gangway, with a caged lamp between them, read from the control position while looking aft."""
    for s, side, name in SIDES:
        q = T(s*.60, 1.76, 8.98) @ R("y", 180) @ R("x", 10); d = Part(); d.add("bright", lathe([(0, -.20), (.20, -.20), (.235, -.16), (.235, .02), (.222, .035), (.205, .035), (.205, .015)], 56, .006)); d.add("dials", disc(.207, .016, 56, uv["orders_"+side[0]])); d.add("glass", disc(.205, .028, 40)); d.add("grey", lathe([(0, .017), (.090, .017), (.085, .032), (0, .036)], 36, .002)); d.add("steel", bolts(6, .070, .006, .006, .033)); put(d, q); RM.node(f"Repeater_hanging_{side}", q @ T(0, 0, .024), None, needle(.150, "needle_dark", w=.012), telegraph=side, axis=[0, 0, 1], min_deg=120, max_deg=-120)
        h = Part(); [h.add("steel", box(.030, .44, .030, .003), T(x, .26, -.10)) for x in (-.12, .12)]; h.add("bright", cyl(.012, .5, 10, .001), T(.0, .20, -.08) @ R("x", -90)); put(h, q)
        k = Part(); k.add("bright", extrude(rect(.30, .22, .06), .010, .003, True)); k.add("black", lathe([(0, 0), (.026, 0), (.026, .016), (.012, .022), (0, .022)], 20, .001), T(-.04, .02, .010)); k.add("black", box(.012, .07, .010, .002), T(-.04, -.01, .030)); put(k, q @ T(0, -.335, -.05)); [add("bright", cyl(.007, .16, 8), q @ T(x, -.26, -.05) @ R("x", -90)) for x in (-.10, .10)]
    RM.lamp("stands", T(0, 1.93, 8.80) @ R("x", 90), False, 1.0, 3.6, True, scale=1.25); add("steel", box(1.5, .035, .06, .004), T(0, 2.02, 9.02))


def boxes():
    """White wooden boxes of spares, strapped in stacks to either side of the way in."""
    rnd = np.random.default_rng(5)
    for s in (-1, 1):
        add("steel", box(.56, .04, 1.0, .004), T(s*1.18, .30, 7.62)); [add("steel", box(.035, .6, .035, .003), T(s*x, 0, z)) for x in (.93, 1.42) for z in (7.16, 8.08)]
        for i in range(4):
            y = .32+i*.215; j = rnd.normal(0, 1.4); b = Part(); b.add("white", box(.50, .175, .92, .006), T(0, .0875, 0)); b.add("white", box(.52, .028, .94, .005), T(0, .190, 0)); [b.add("steel", box(.008, .11, .035, .002), T(-s*.253, .15, z)) for z in (-.28, .28)]; [b.add("bright", torus(.018, .003, 14, 6), T(-s*.262, .115, z) @ R("y", 90)) for z in (-.28, .28)]; [b.add("canvas", box(.53, .004, .030, .001), T(0, .206, z)) for z in (-.15, .15)]; put(b, T(s*1.18, y, 7.62) @ R("y", j))
        solid((s*1.2, .6, 7.62), (.62, 1.3, 1.0))
    add("canvas", box(.40, .05, .60, .02, .03), T(-1.18, 1.205, 7.6)); put(mug(), T(1.02, 1.182, 7.40) @ R("x", -90)); put(book(.15, .22, .03, "book_blue"), T(1.12, 1.184, 7.78) @ R("y", 20) @ R("x", -90)); oc = Part(); oc.add("copper", lathe([(0, 0), (.06, 0), (.062, .01), (.05, .07), (.018, .11), (.012, .125), (0, .126)], 26, .001), R("x", -90)); oc.add("copper", sweep([(0, .12, 0), (.03, .19, 0), (.11, .25, 0)], .005, 8, radii=[.009, .006, .003])); put(oc, T(-.98, 1.23, 7.32) @ R("y", 40))


def forward():
    m = T(0, 0, F+.014); put(sheet(uv["n_eng"], .21, .28, 4), m @ T(-.62, 1.52, .004) @ R("x", 90)); RM.face("p_f89", .09, .065, m @ T(-.42, 1.92, .004)); RM.phone("engine_room", m @ T(-.95, 1.46, 0)); RM.extinguisher("engine_room", T(-.46, .02, F+.12)); RM.dial(.18, "clock", m @ T(-1.30, 1.55, 0), -60, "steel", "needle_dark"); RM.dial(.18, "deep", m @ T(.60, 1.86, 0), 100, "steel")
    for x, u, name in ((.80, "tgp", "PORT"), (1.16, "tgs", "STARBOARD")):       # telegraph repeaters
        g, z = gauge(.30, uv[u], "steel", "white", bolts_n=8, depth=.08); put(g, m @ T(x, 1.52, 0)); h = Part(); h.add("needle_dark", extrude([(-.010, -.03), (.010, -.03), (.006, .115), (0, .125), (-.006, .115)], .003, .0005)); h.add("brass", lathe([(0, 0), (.022, 0), (.022, .008), (0, .010)], 20, .001)); RM.node(f"Repeater_{name.lower()}", m @ T(x, 1.52, z+.003), None, h, telegraph=name.lower(), axis=[0, 0, 1], min_deg=120, max_deg=-120)
    [put(junction_box(w, h, .1, "white", (3, 1)), m @ T(x, y, 0)) for x, y, w, h in ((-1.62, 1.20, .22, .26), (1.60, 1.2, .24, .30))]
    RM.leak("engine_room_1", "Weeping cooling-water flange", frame((-.98, 1.68, 12.6), (.9, -.2, 0)), .13); RM.leak("engine_room_2", "Weeping fuel joint", frame((.98, 1.68, 10.6), (-.9, -.2, 0)), .13)


def motors():
    borrow(E, RM, z=-6.55, paint=dict(engine="white", wood_dark="grey"), M=19.0, A=24.45); E.motor_room()


def overhead():
    RM.long_pipe([(.52, 1.99, z) for z in np.linspace(9.4, 12.1, 4)], .115, "white", 1.6, 30); put(pipe([(.52, 1.99, 12.0), (.52, 1.99, 12.4), (.45, 2.30, 12.6)], .115, "white", .22)); [put(louvre(.20, .12), T(.52, 1.87, z) @ R("x", 90)) for z in (10.1, 11.3)]
    v = Part(); v.add("white", lathe([(0, -.05), (.21, -.05), (.21, 0), (.17, .02), (.09, .05), (.09, .09), (.05, .10)], 40, .004)); v.add("steel", bolts(12, .188, .011, .012, 0)); v.add("bright", cyl(.016, .16, 14, .001, .08, False))
    q = frame((-.16, 1.94, 10.05), (0, -.9, -.42)); put(v, q); put(pipe([(-.16, 1.99, 10.09), (.10, 2.06, 10.09), (.48, 2.0, 10.09)], .085, "white", .1)); control("induction", "Engine air induction valve", q @ T(0, 0, .15), handwheel(.38, 4, "red_paint", "brass"), ((0, 0, .05), (.42, .42, .16)), 0, -720, kind="valve"); RM.face("p_snort", .20, .05, q @ T(0, -.25, .02))
    for s, side, name in SIDES:
        q = frame((s*1.0, 1.70, 12.75), (-s*.7, -.55, -.35)); put(v, q @ S(.85)); put(pipe([(s*1.66, 1.20, 12.7), (s*1.45, 1.55, 12.8), (s*1.06, 1.78, 12.8)], .10, "lagging", .18)); control("exhaust_"+side, name+" exhaust valve", q @ T(0, 0, .13), handwheel(.30, 4, "red_paint", "brass"), ((0, 0, .04), (.34, .34, .14)), 0, -720, kind="valve"); RM.face("p_exh", .16, .044, q @ T(0, -.21, .02)); RM.long_pipe([RM.pc(s*49, .30, z) for z in np.linspace(F+.1, M-.5, 5)], .055, "white", 1.8, 20)
    RM.longs((24, 40), 1.0, second=False); RM.looms((-6,), 9, F+.1); RM.looms((8,), 8, M+.2)
    for z, r in ((7.35, .028), (13.9, .032), (15.7, .026), (17.6, .024)): RM.cross_pipe(z, -1.1, 1.1, 1.92, r, valves=((-.42, .14),))
    RM.droppers(5, M+.3, A-.3, ys=(1.76, 1.84), xs=(.62, .85))
    RM.lamp("door", T(-.30, 1.98, 7.15) @ R("x", 90), True, .75, 3.0, True); RM.lamp("engines", T(-.40, 1.96, 10.75) @ R("x", 90), False, .95, 3.4, True); RM.lamp("generators", T(-.10, 1.98, 12.5) @ R("x", 90), True, .85, 3.2, True); RM.lamp("motors", T(.16, 1.98, 14.7) @ R("x", 90), True, 1.0, 3.6, True); RM.lamp("board", T(-.12, 1.98, 16.7) @ R("x", 90), False, .85, 3.2, True)
    [RM.lamp(f"side{i}", RM.over(s*50, z, .34), False, .45, 2.2, False) for i, (s, z) in enumerate(((-1, 11.3), (1, 9.7)))]; [RM.lamp(f"night{i}", T(x, 2.0, z) @ R("x", 90), False, .9, 3.0, True, "red", .8) for i, (x, z) in enumerate(((.05, 8.0), (.05, 13.4), (-.10, 16.8)))]


if __name__ == "__main__": structure(); U.engines(); stands(); telegraphs(); boxes(); forward(); motors(); overhead(); save(RM)
