"""T-class engine room and motor room, one long space, after Tribune's 1942 photographs. Run: python3 engine_room.py [--fast]"""
import faces
from furniture import *

F, M, A = 10.2, 19.0, 24.5             # forward bulkhead, archway between engines and motors, after bulkhead
RM = Room("engine_room", F, A, seed=98, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, add, control = RM.put, RM.solid, RM.add, RM.control
SIDES = ((-1, "port", "Port"), (1, "starboard", "Starboard")); E0, NCYL, PITCH = 12.15, 6, 1.02
COOLING = 17.0                           # where the cooling-water flange that can weep stands; other classes put it elsewhere


def structure():
    RM.shell("cream", low=-128); RM.bulkhead(F, 1, ((0, .66, 1.80, .06),), (-1.9, -1.2, -.6, .6, 1.2, 1.9), below=1.2); RM.bulkhead(A, -1, ((0, .66, 1.80, .06),), (-1.9, -1.3, -.6, .6, 1.3, 1.9), below=1.2)
    RM.door_leaf(0, F+.03, 1, .66, 1.80, .06, 1, 97, to="control_room_engine_room", title="Door to the control room"); RM.door_leaf(0, A-.03, -1, .66, 1.80, .06, -1, 97, to="motor_room_after_ends", title="Door to the after ends")
    RM.plates(-.36, .36, F+.02, M+.1, "chequer", .72, .92); add("dark", box(3.2, .02, M-F, .001), T(0, -1.30, (M+F)/2))
    for s in (-1, 1):       # open edges of the gangway, with the bilge below
        add("steel", box(.035, .07, M-F, .004), T(s*.375, -.036, (M+F)/2)); add("steel", box(.035, .07, M-F, .004), T(s*.70, -.036, (M+F)/2)); [add("steel", box(.33, .012, .045, .002), T(s*.535, -.008, z)) for z in np.arange(F+.2, M, .24)]
        for x, y, r, mt in ((s*.45, -.50, .045, "copper"), (s*.58, -.62, .06, "cream"), (s*.5, -.85, .05, "steel"), (s*.62, -.34, .022, "brass"), (s*.40, -.30, .016, "copper")): RM.long_pipe([(x, y, z) for z in np.arange(F+.1, M+.2, 1.1)], r, mt)
    add("chequer", box(2.6, .02, A-M-.1, .001), T(0, -.03, (A+M)/2)); RM.plates(-.95, .95, M+.1, A-.02, "deck_steel", .95, 1.05); RM.floor()
    for s in (-1, 1): solid((s*1.45, 1, (F+M)/2), (1.58, 2.4, M-F)); solid((s*1.62, 1, (M+A)/2), (1.24, 2.4, A-M)); add("brass", box(.022, .004, A-M-.2, .0008), T(s*.93, .001, (A+M)/2)); solid((s*1.43, 1.2, F), (2.2, 2.6, .1)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1))
    # the archway
    r = 2.36; a = np.radians(np.arange(-88, 88.1, 4)); add("cream", sweep([(r*math.sin(t), r*math.cos(t), M) for t in a], section=[(-.05, -.16), (.05, -.16), (.05, .06), (-.05, .06)], up=(0, 0, 1)))


def engines():
    e = diesel(NCYL, PITCH)
    for s, side, name in SIDES:
        m = T(s*1.22, 0, E0) @ (R("y", 180) @ T(0, 0, -NCYL*PITCH) if s > 0 else I4)
        # split so that each length is drawn only when it is in view
        for mat, g in e.items:
            h = g.moved(m); c = h.v[h.f].mean(1)[:, 2]
            if np.ptp(h.v[:, 2]) < 1.6: put(Part().add(mat, h)); continue
            for z in np.arange(E0-.2, E0+NCYL*PITCH+.2, 1.7):
                f = h.f[(c >= z) & (c < z+1.7)]
                if len(f): put(Part().add(mat, Geo(h.v, h.n, h.uv, h.w, f)))
        RM.long_pipe([(s*1.80, 1.34, z) for z in np.linspace(E0-.5, M-.3, 6)], .155, "lagging", None, 28); RM.long_pipe([(s*1.98, .92, z) for z in np.linspace(E0-.3, M-.3, 6)], .085, "cream")
        for i in range(NCYL):
            z = E0+(i+.5)*PITCH
            for dz in (-.23, .23): put(pipe([(s*1.42, 1.06, z+dz), (s*1.42, 1.62, z+dz), (s*1.82, 1.62, z+dz), (s*1.82, 1.36, z+dz)], .040, "bright", .10)); put(flange(.040, "steel"), frame((s*1.42, 1.14, z+dz), (0, 1, 0)))
            put(ring_clamp(.158), frame((s*1.80, 1.34, z), (0, 0, 1)))
            put(pipe([(s*1.60, .80, z+.1), (s*1.90, .86, z+.1), (s*1.98, .92, z+.1)], .030, "cream")); put(valve(.10, wheel="brass" if i % 2 else "steel", stem=.05, s=.02), frame((s*1.40, 1.72, z), (-s, -.25, 0), (0, 1, 0)))
        RM.face("p_eng"+side[0], .24, .062, T(s*.86, .98, E0-.012) @ R("y", 180)); fl = Part(); fl.add("steel", lathe([(.10, 0), (.50, 0), (.50, .11), (.10, .11)], 64, .006)); fl.add("bright", merge([bolt(.022, .025).moved(T(.40*math.cos(t), .40*math.sin(t), .11)) for t in np.radians(np.arange(0, 360, 30))])); put(fl, T(s*1.22, -.02, E0+NCYL*PITCH+.06)); add("bright", cyl(.10, M-E0-NCYL*PITCH+1.2, 24, .003), T(s*1.22, -.02, E0+NCYL*PITCH+.1))


def ring_clamp(r):
    p = Part(); p.add("steel", ring(r-.004, r+.006, .05, 28, .002, -.025)); p.add("steel", box(.05, .035, .05, .003), T(r+.022, 0, 0)); p.add("bright", bolt(.008, .01), T(r+.022, .0175, 0) @ R("x", -90)); return p


def stands():
    """The matched control stands at the forward end: big revolution counters above, wheels and levers below."""
    for s, side, name in SIDES:
        m = T(s*.98, 0, 11.86) @ R("y", 180); p = Part(); p.add("engine", box(.74, 1.02, .30, .010, .03), T(0, .42, -.16)); p.add("engine", box(.80, .06, .36, .008), T(0, .95, -.15)); p.add("steel", merge([bolt(.012, .010).moved(T(a*.33, y, -.01)) for a in (-1, 1) for y in (.0, .3, .6, .88)])); put(p, m)
        b = Part(); b.add("engine", box(.44, .50, .10, .010, .04), T(0, 1.42, -.10)); [b.add("bright", cyl(.020, .30, 14, .001), T(a*.15, .97, -.12) @ R("x", -90)) for a in (-1, 1)]; put(b, m)
        g, z = gauge(.36, uv["revs"], "bright", "engine", bolts_n=8, depth=.09); gm = m @ T(0, 1.46, -.055); put(g, gm); RM.pointer(f"machinery.{side}.engine_rpm", gm @ T(0, 0, z), needle(.135, "needle_dark"), 135, -135, 0, 400); RM.face("p_eng"+side[0], .20, .052, m @ T(0, 1.225, -.048))
        put(pipe([(-s*.44, -.1, .06), (-s*.44, 1.0, .06), (-s*.40, 1.42, .06), (-s*.05, 1.95, .02), (s*.2, 2.05, -.3)], .032, "bright", .16), m)      # the bright bent rail by each stand
        for i, (x, y, d, n, a) in enumerate(((-.27, .84, .125, "g4", -30), (-.09, .84, .125, "g5", 20), (.09, .84, .125, "g6", 60), (.27, .84, .125, "g3", 0), (.31, 1.36, .15, "g7", -10), (-.31, 1.36, .15, "g8", 40))): RM.dial(d, n, m @ T(x, y, -.008 if y < 1 else -.09), a, needle_mat="needle"); put(pipe([(x, y-d/2, .01 if y < 1 else -.07), (x, y-.17, .008 if y < 1 else -.09), (x*.8, y-.32, -.03)], .006, "copper"), m)
        hub = Part(); hub.add("brass", lathe([(.06, 0), (.06, .02), (.04, .03), (.035, .06), (.022, .07), (.022, .10)], 24, .002)); hub.add("steel", bolts(6, .05, .006, .006, .02))
        w = m @ T(.13*s*-1, .55, -.008); put(hub, w); wh = handwheel(.27, 5, "bright", "brass"); wh.add("wood_dark", lathe([(0, 0), (.012, 0), (.016, .03), (.012, .07), (0, .074)], 14, 0), T(.118, 0, .05)); control("diesel_throttle_"+side, name+" engine fuel wheel", w @ T(0, 0, .085), wh, ((0, 0, .04), (.31, .31, .13)), 0, -540, kind="wheel")
        w = m @ T(-.13*s*-1, .50, -.008); q = Part(); q.add("black", extrude([(-.05, -.10), (.05, -.10), (.05, .13), (-.05, .13)], .03, .004)); q.add("dark", box(.016, .20, .003), T(0, .015, .031)); put(q, w); lv = Part(); lv.add("steel", lathe([(0, -.016), (.03, -.016), (.03, .016), (0, .016)], 20, .001)); lv.add("bright", extrude([(-.013, 0), (.013, 0), (.008, .20), (-.008, .20)], .012, .002, True, -.006)); lv.add("red", ball(.022, 16, 8), T(0, .215, 0)); control("diesel_"+side, name+" diesel, start and stop", w @ T(0, 0, .03) @ R("y", 90) @ R("z", 90), lv, ((0, .10, 0), (.24, .30, .16)), 38, -38)
        for x, y, d, wl in ((-.24, .20, .20, "steel"), (.24, .20, .20, "steel"), (0, .10, .15, "black"), (0, .30, .12, "brass")): put(valve(d, wheel=wl, stem=.07, s=.030, body="engine"), m @ T(x, y, .02)); 
        for i in range(4): put(pipe([(-.30+.2*i, .06, .03), (-.30+.2*i, -.25, .03), (-.30+.2*i, -.55, -.10)], .014, "copper" if i % 2 else "cream"), m)


def clutches():
    """The levers at the after end of the engines that join them to the shafts."""
    for s, side, name in SIDES:
        c = T(s*.80, 0, M-.42); q = Part(); q.add("engine", box(.20, .30, .30, .008, .02), T(0, .15, 0)); q.add("steel", bolts(4, .06, .010, .008, .102), T(0, .15, 0) @ R("y", -90*s)); [q.add("steel", box(.012, .10, .34, .002), T(x, .33, 0)) for x in (-.03, .03)]; put(q, c)
        lv = Part(); lv.add("steel", lathe([(0, -.03), (.035, -.03), (.035, .03), (0, .03)], 22, .002)); lv.add("bright", extrude([(-.022, 0), (.022, 0), (.013, .62), (-.013, .62)], .018, .003, True, -.009)); lv.add("black", lathe([(0, .60), (.017, .60), (.020, .66), (.018, .76), (0, .775)], 18, .001), R("x", -90)); lv.add("bright", sweep([(.022, .56, 0), (.034, .62, 0), (.034, .74, 0)], .005, 7))
        control("engine_clutch_"+side, name+" engine clutch", c @ T(0, .33, 0) @ R("y", 90), lv, ((0, .45, 0), (.46, .75, .16)), -24, 24); RM.face("p_clutch", .16, .046, c @ T(-s*.101, .22, 0) @ R("y", -90*s)); solid((s*.80, .4, M-.42), (.25, .8, .4))


def overhead():
    # induction trunk down the crown, with its hull valve, and an exhaust valve on each side
    RM.long_pipe([(.0, 2.12, z) for z in np.linspace(F+.55, 16.6, 6)], .150, "cream", 2.0, 30); put(pipe([(0, 2.12, 16.5), (0, 2.12, 17.0), (0, 2.45, 17.2)], .15, "cream", .3)); put(louvre(.24, .15), T(0, 1.965, 13.9) @ R("x", 90)); put(louvre(.24, .15), T(0, 1.965, 15.6) @ R("x", 90))
    v = Part(); v.add("cream", lathe([(0, -.05), (.24, -.05), (.24, 0), (.20, .02), (.09, .05), (.09, .09), (.05, .10)], 40, .004)); v.add("steel", bolts(12, .215, .012, .012, 0)); v.add("bright", cyl(.018, .16, 14, .001, .08, False)); q = T(.02, 1.98, 12.75) @ R("x", 90); put(v, q); control("induction", "Engine air induction valve", q @ T(0, 0, .16), handwheel(.46, 5, "bright", "brass"), ((0, 0, .05), (.50, .50, .16)), 0, -720, kind="valve"); RM.face("p_snort", .22, .052, T(0, 1.90, 13.10) @ R("x", 30) @ R("y", 180))
    for s, side, name in SIDES:
        q = frame((s*1.05, 1.80, 18.25), (-s*.6, -.62, -.35)); put(v, q @ S(.8)); put(pipe([(s*1.80, 1.34, 18.7-.2), (s*1.55, 1.75, 18.35), (s*1.12, 1.88, 18.25)], .11, "lagging", .22)); control("exhaust_"+side, name+" exhaust valve", q @ T(0, 0, .13), handwheel(.34, 5, "red_paint", "brass"), ((0, 0, .04), (.38, .38, .14)), 0, -720, kind="valve"); RM.face("p_exh", .17, .046, frame((s*.86, 1.98, 17.75), (-s*.5, -.8, -.3)))
        for ph, rr in ((37, .10), (51, .07)): RM.long_pipe([RM.pc(s*ph, .24+rr, z) for z in np.linspace(F+.1, M-.8, 6)], rr, "lagging" if ph < 40 else "cream", 2.2, 24)
    RM.longs((16, 32), 1.0, second=False); RM.looms((-10, 10), 8, M+.2); RM.looms((-13, 13), 7, F+.1, M-.1)
    for z, y, r in ((10.75, 2.02, .032), (17.6, 2.03, .036), (19.5, 2.05, .030), (22.0, 2.05, .034), (24.1, 2.03, .026)): RM.cross_pipe(z, -1.25, 1.25, y, r, valves=((-.45, .16), (.42, .14)))
    RM.droppers(6, F+.3, M-.8, ys=(1.82, 1.94), xs=(.74, .95)); RM.droppers(6, M+.3, A-.3, ys=(1.86, 1.98), xs=(.70, 1.0)); RM.boxes(2, y=(1.5, 1.72), z0=F+.1, z1=11.9, out=.22)


def forward_bulkhead():
    m = T(0, 0, F+.014); put(sheet(uv["n_eng"], .21, .28, 4), m @ T(-.62, 1.52, .004) @ R("x", 90)); RM.face("p_f89", .09, .065, m @ T(-.42, 1.92, .004)); RM.phone("engine_room", m @ T(-.95, 1.36, 0)); RM.extinguisher("engine_room", T(-.46, .02, F+.12))
    for i, (x, u, name) in enumerate(((.86, "tgp", "PORT"), (1.22, "tgs", "STARBOARD"))):       # telegraph repeaters
        g, z = gauge(.30, uv[u], "brass", "cream", bolts_n=8, depth=.08); put(g, m @ T(x, 1.55, 0)); h = Part(); h.add("needle_dark", extrude([(-.010, -.03), (.010, -.03), (.006, .115), (0, .125), (-.006, .115)], .003, .0005)); h.add("brass", lathe([(0, 0), (.022, 0), (.022, .008), (0, .010)], 20, .001)); RM.node(f"Repeater_{name.lower()}", m @ T(x, 1.55, z+.003), None, h, telegraph=name.lower(), axis=[0, 0, 1], min_deg=120, max_deg=-120)
    RM.dial(.18, "clock", m @ T(-1.30, 1.55, 0), -60, needle_mat="needle_dark"); RM.dial(.18, "depth", m @ T(.60, 1.86, 0), 100); [put(junction_box(w, h, .1, "cream", (3, 1)), m @ T(x, y, 0)) for x, y, w, h in ((-1.65, 1.35, .22, .26), (1.62, 1.2, .24, .30), (-.80, .85, .2, .24), (.80, .95, .24, .2))]
    for i in range(5): put(pipe([(.95+i*.16, -.4, .06), (.95+i*.16, .9-.05*i, .06), (1.05+i*.13, 1.28, .05)], (.02, .012, .026, .014, .018)[i], ("cream", "copper", "cream", "brass", "red_paint")[i]), m)
    RM.leak("engine_room_1", "Weeping cooling-water flange", frame((-.98, 1.66, COOLING), (.9, -.2, 0)), .13); RM.leak("engine_room_2", "Weeping fuel joint", frame((.98, 1.66, 14.9), (-.9, -.2, 0)), .13)
    # spanners, an oilcan and cotton waste where the stokers left them
    oc = Part(); oc.add("copper", lathe([(0, 0), (.06, 0), (.062, .01), (.05, .07), (.018, .11), (.012, .125), (0, .126)], 26, .001), R("x", -90)); oc.add("copper", sweep([(0, .12, 0), (.03, .19, 0), (.11, .25, 0)], .005, 8, radii=[.009, .006, .003])); oc.add("copper", sweep(fillet([(-.045, .08, 0), (-.10, .09, 0), (-.09, .03, 0), (-.058, .025, 0)], .02), .004, 6)); put(oc, T(-.98, .985, 11.93) @ R("y", 40)); put(oc, T(1.02, 1.115, 14.65) @ R("y", 150))


def motor_room():
    mm = main_motor()
    for s, side, name in SIDES:
        put(mm, T(s*1.42, -.12, 19.85)); d = Part(); d.add("cream", box(.46, .42, .60, .05, .12)); put(d, T(s*1.46, .66, 20.15)); put(pipe([(s*1.46, .80, 20.15), (s*1.46, 1.25, 20.15), (s*1.30, 1.75, 20.3), (s*1.05, 2.02, 20.9)], .13, "cream", .25))      # fan casing and its trunk
        RM.face("p_m"+side[0], .20, .052, frame((s*.86, .13, 20.8), (-s, .0, 0)))
        # the switchboard: slate panels leaning back over the motor, in an angle-iron frame
        z0, z1 = 20.55, 23.75; zc = (z0+z1)/2; L = z1-z0; b = frame((s*1.14, 1.16, zc), (-s, .16, 0)); add("steel", box(L+.06, 1.02, .02, .004), b @ T(0, 0, -.03)); [add("steel", box(.05, 1.06, .06, .004), b @ T(x, 0, -.01)) for x in np.linspace(-L/2, L/2, 6)]; [add("steel", box(L+.10, .05, .06, .004), b @ T(0, y, -.01)) for y in (-.52, .52)]
        for i in range(5):
            x = -L/2+L*(i+.5)/5; w = L/5-.07; put(Part().add("slate", box(w, .96, .025, .004)), b @ T(x, 0, .0)); put(Part().add("brass", screw_corners(w-.05, .90, .0125, .008)), b @ T(x, 0, 0)); order = (0, 1, 2, 3, 4)[i]
            if i in (1, 3):
                for k in range(3): put(knife_switch(.062, .30, (i+k+(s > 0)) % 3 != 0, 2), b @ T(x-w*.30+k*w*.30, -.02, .013)); RM.face(f"s{(i*2+k+(5 if s > 0 else 0)) % 12}", .13, .033, b @ T(x-w*.30+k*w*.30, -.205, .0135))
                [RM.dial(.14, n, b @ T(x+dx, .35, .013), a, "black") for dx, n, a in ((-.17, "g9", 40-30*i), (.0, "g10", 10), (.17, "g9", -20*i))]; [put(fuse(), b @ T(x-.2+.1*k, -.37, .013)) for k in range(5)]
            elif i in (0, 4):
                for r in range(2):
                    for k in range(4): put(knife_switch(.045, .20, (r+k+i) % 4 != 1, 1), b @ T(x-w*.33+k*w*.22, .16-.26*r, .013))
                RM.face(f"s{(i+r+3) % 12}", .15, .038, b @ T(x, -.24, .0135)); [put(fuse(), b @ T(x-.2+.1*k, -.37, .013)) for k in range(5)]; [RM.dial(.12, "g10", b @ T(x+dx, .385, .013), 30*dx*10, "black") for dx in (-.14, .14)]
        x = 0.0; g, z = gauge(.26, uv["motor_revs"], "brass", "black", bolts_n=6, depth=.05); q = b @ T(x, .30, .013); put(g, q); RM.pointer(f"machinery.{side}.rpm", q @ T(0, 0, z), needle(.095), 135, -135, 0, 400)
        q = b @ T(x, -.18, .013); r = Part(); r.add("black", lathe([(0, 0), (.13, 0), (.13, .02), (.05, .035), (.05, .05), (0, .05)], 40, .002)); r.add("copper", merge([cyl(.010, .010, 10, .001, .02).moved(T(.11*math.cos(t), .11*math.sin(t), 0)) for t in np.linspace(.6, 2*math.pi-.6, 18)])); put(r, q); w = handwheel(.25, 4, "bright", "brass"); w.add("wood_dark", lathe([(0, 0), (.012, 0), (.016, .03), (.012, .07), (0, .074)], 14, 0), T(.108, 0, .045)); control("motor_"+side, name+" motor field regulator", q @ T(0, 0, .07), w, ((0, 0, .03), (.29, .29, .13)), 135, -135, kind="wheel"); RM.face("p_fld", .16, .038, b @ T(x, -.375, .0135)); RM.face("p_m"+side[0], .17, .044, b @ T(x, .475, .0135))
        rail = Part(); rail.add("wood", sweep([(-L/2, -.56, .16), (L/2, -.56, .16)], .020, 12)); [rail.add("brass", sweep(fillet([(x, -.56, -.02), (x, -.56, .10), (x, -.56, .16)], .02), .010, 8)) for x in np.linspace(-L/2+.05, L/2-.05, 5)]; put(rail, b)        # insulated grab rail
        for k in range(6): put(pipe([(s*1.42, 1.70, z0+.25+k*.52), (s*1.52, 1.86, z0+.25+k*.52), (s*1.36, 2.0, z0+.3+k*.52)], .016, "cable"))
    # grouping switch and main breaker on their own pedestal by the archway
    for s, cid, title, face_, lo in ((-1, "battery_group", "Batteries in series or parallel", "p_grp", 40), (1, "main_breaker", "Main breaker", "p_hv", 55)):
        b = frame((s*1.02, 1.12, 19.62), (-s, .0, 0)); q = Part(); q.add("black", box(.42, .62, .16, .008, .02), T(0, 0, -.08)); q.add("slate", box(.36, .52, .02, .003), T(0, .02, .008)); [q.add("copper", box(.035, .06, .05, .002), T(x, y, .035)) for x in (-.09, 0, .09) for y in (-.13, .15)]; put(q, b); h = Part(); [h.add("copper", box(.014, .32, .030, .001), T(x, .14, 0)) for x in (-.09, 0, .09)]; h.add("black", box(.26, .026, .030, .004), T(0, .30, .006)); h.add("red" if s > 0 else "black", lathe([(0, 0), (.015, 0), (.019, .03), (.016, .11), (0, .12)], 16, .001), T(0, .30, .02)); control(cid, title, b @ T(0, -.13, .055), h, ((0, .18, .06), (.34, .46, .22)), 0, lo, axis=(1, 0, 0), kind="switch"); RM.face(face_, .20, .056, b @ T(0, -.21, .0185)); solid((s*1.1, .9, 19.62), (.35, 1.8, .5))
    # battery gauge and hanging telegraph
    m = T(-.62, 1.62, 19.35); g, z = gauge(.32, uv["tgp"], "black", "black", bolts_n=8, depth=.11); put(g, m); RM.node("Repeater_motor_room", m @ T(0, 0, z), None, needle(.12, "needle_dark"), telegraph="port", axis=[0, 0, 1], min_deg=120, max_deg=-120); put(Part().add("steel", box(.05, .5, .05, .004), T(0, .36, .04)), m); m = T(.62, 1.62, 19.35); g, z = gauge(.32, uv["battery"], "black", "black", bolts_n=8, depth=.09); put(g, m); RM.pointer("systems.battery", m @ T(0, 0, z), needle(.118, "needle_dark"), 135, -135, 0, 1); put(Part().add("steel", box(.05, .5, .05, .004), T(0, .36, .04)), m)
    bn = Part(); bn.add("wood_dark", box(.42, .40, 1.1, .006), T(0, .20, 0)); [bn.put(cushion(.42, .54, .07), T(0, .40, z)) for z in (-.27, .27)]; put(bn, T(.72, 0, 23.72)); solid((.72, .23, 23.72), (.42, .46, 1.1)); put(sheet(uv["paper"], .28, .37, 7), T(.72, .488, 23.55) @ R("y", -70)); put(mug(), T(.62, .475, 24.05) @ R("x", -90)); put(book(.14, .20, .03, "book_blue"), T(.80, .478, 24.0) @ R("y", 30) @ R("x", -90))
    m = T(0, 0, A-.014) @ R("y", 180); cv = Part(); cv.add("cream", lathe([(.43, 0), (.43, .05), (.36, .05), (.34, .035), (0, .035)], 56, .004)); cv.add("steel", bolts(24, .395, .012, .014, .05)); [cv.add("bright", sweep(fillet([(x-.05, 0, .035), (x-.05, 0, .09), (x+.05, 0, .09), (x+.05, 0, .035)], .02), .010, 8)) for x in (-.18, .18)]; put(cv, m @ T(-1.18, 1.22, 0)); RM.face("p_f117", .11, .07, m @ T(-.50, 1.90, .004))
    [put(junction_box(w, h, .1, mt, g), m @ T(x, y, 0)) for x, y, w, h, mt, g in ((.72, 1.70, .2, .2, "cream", (3, 0)), (1.10, 1.55, .26, .30, "cream", (4, 1)), (1.45, 1.2, .2, .26, "black", (2, 2)), (-.72, 1.75, .18, .14, "cream", (2, 1)))]; RM.phone("motor_room", m @ T(.72, 1.28, 0)); RM.extinguisher("motor_room", T(-.50, .02, A-.14)); put(coat(61, "cloth_navy", .95), m @ T(1.05, 1.22, .10) @ S(.95))
    RM.leak("motor_room_1", "Weeping flange, port side", frame((-1.0, 1.84, 21.6), (.8, -.5, 0)), .12); RM.leak("motor_room_2", "Weeping flange, starboard side", frame((1.0, 1.84, 22.9), (-.8, -.5, 0)), .12)


def fuse():
    p = Part(); p.add("enamel", box(.042, .085, .030, .006, .01), T(0, 0, .015)); p.add("copper", box(.020, .11, .010, .001), T(0, 0, .006)); return p


def lamps():
    RM.lamp("stands", T(-.34, 2.05, 11.05) @ R("x", 90), True, 1.1, 3.8, True); RM.lamp("engines_f", T(.40, 2.02, 14.1) @ R("x", 90), True, 1.0, 3.8, True); RM.lamp("engines_a", T(-.40, 2.02, 16.9) @ R("x", 90), True, 1.0, 3.8, True); RM.lamp("motors_f", T(.18, 2.10, 20.4) @ R("x", 90), True, 1.1, 3.8, True); RM.lamp("motors_a", T(-.15, 2.10, 22.9) @ R("x", 90), True, 1.0, 3.6, True)
    for i, (s, z) in enumerate(((-1, 15.4), (1, 12.8), (1, 17.5))): RM.lamp(f"side{i}", RM.over(s*48, z, .42), False, .5, 2.4, False)
    for i, (x, z) in enumerate(((.38, 11.6), (-.36, 15.5), (.3, 18.6), (-.2, 21.7))): RM.lamp(f"night{i}", T(x, 2.08, z) @ R("x", 90), False, .9, 3.2, i in (0, 3), "red", .8)


if __name__ == "__main__":
    structure(); engines(); stands(); clutches(); overhead(); forward_bulkhead(); motor_room(); lamps(); RM.save(os.path.join(faces.HERE, "../engine_room_mesh.glb"))
