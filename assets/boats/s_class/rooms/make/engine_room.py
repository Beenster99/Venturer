"""S-class engine and motor room, one long space. Her two eight-cylinder diesels drive the shafts directly through clutches, as the T-class's
do. Engines, motors and bulkheads are placed from the builder's drawings to about 0.5 m; the fittings are an estimate.
Run: python3 engine_room.py [--fast]"""
from borrow import *
import engine_room as E                  # the T-class script; this one is run, never imported

F, M, A = 5.4, 12.42, 16.9               # forward bulkhead, after end of the engines, after bulkhead
E0, NCYL, PITCH = 7.28, 8, .58
RM = make("engine_room", F, A, stern, 90); uv = RM.uv; put, solid, add, control = RM.put, RM.solid, RM.add, RM.control
SIDES = E.SIDES; PAINT = dict(engine="blue_grey", cream="blue_grey")


def structure():
    bare(RM, ((-120, -62, "grey"), (-62, 62, "white_worn"), (62, 120, "grey"))); RM.bulkhead(F, 1, ((0, .64, 1.74, .06),), (-1.7, -1.1, -.6, .6, 1.1, 1.7), "white_used", below=1.1); RM.bulkhead(A, -1, ((0, .64, 1.70, .06),), (-1.6, -1.1, -.6, .6, 1.1, 1.6), "white_used", below=1.0)
    RM.door_leaf(0, F+.03, 1, .64, 1.74, .06, 1, 97, "white_worn", "control_room_engine_room", "Door to the control room"); RM.door_leaf(0, A-.03, -1, .64, 1.70, .06, -1, 97, "white_worn", "motor_room_after_ends", "Door to the after ends")
    RM.plates(-.40, .40, F+.02, A-.02, "chequer", .80, .92); add("dark", box(3.0, .02, A-F, .001), T(0, -1.18, (A+F)/2))
    for s in (-1, 1):
        add("bright", box(.035, .07, M-F, .004), T(s*.42, -.034, (M+F)/2)); add("steel", box(.035, .07, M-F, .004), T(s*.70, -.036, (M+F)/2)); [add("steel", box(.28, .012, .045, .002), T(s*.56, -.008, z)) for z in np.arange(F+.2, M, .20)]
        for x, y, r, mt in ((s*.48, -.45, .045, "white_worn"), (s*.60, -.60, .055, "copper"), (s*.53, -.82, .05, "steel"), (s*.60, -.30, .022, "brass"), (s*.46, -.28, .014, "red_paint")): RM.long_pipe([(x, y, z) for z in np.arange(F+.1, A-.1, 1.1)], r, mt)
        add("chequer", box(.62, .012, A-M-.1, .002), T(s*.74, -.008, (A+M)/2+.05)); add("brass", box(.022, .005, A-M-.1, .0008), T(s*.44, .002, (A+M)/2+.05)); solid((s*1.46, 1, (F+A)/2), (1.52, 2.4, A-F)); solid((s*1.43, 1.2, F), (2.2, 2.6, .1)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1))
    RM.floor()


def engines():
    e = diesel(NCYL, PITCH, .74, 1.02, -.62)
    for s, side, name in SIDES:
        m = T(s*1.18, 0, E0) @ (R("y", 180) @ T(0, 0, -NCYL*PITCH) if s > 0 else I4)
        for mat, q in e.items:         # split so that each length is drawn only when it is in view
            h = q.moved(m); c = h.v[h.f].mean(1)[:, 2]
            if np.ptp(h.v[:, 2]) < 1.6: put(Part().add(mat, h), swap=PAINT); continue
            for z in np.arange(E0-.2, E0+NCYL*PITCH+.2, 1.7):
                f = h.f[(c >= z) & (c < z+1.7)]
                if len(f): put(Part().add(mat, Geo(h.v, h.n, h.uv, h.w, f)), swap=PAINT)
        # exhaust lagged in canvas outboard, water rail below it; a branch and an indicator cock to each cylinder
        RM.long_pipe([(s*1.68, 1.24, z) for z in np.linspace(E0-.3, M-.1, 5)], .130, "lagging", None, 28); RM.long_pipe([(s*1.84, .86, z) for z in np.linspace(E0-.3, M-.1, 5)], .065, "white_worn"); RM.long_pipe([(s*.90, 1.30, z) for z in np.linspace(E0-.1, E0+NCYL*PITCH, 5)], .020, "bright", None)
        for i in range(NCYL):
            z = E0+(i+.5)*PITCH; put(pipe([(s*1.36, .98, z), (s*1.36, 1.46, z), (s*1.68, 1.46, z), (s*1.68, 1.26, z)], .042, "bright", .10)); put(flange(.042, "steel"), frame((s*1.36, 1.06, z), (0, 1, 0))); put(E.ring_clamp(.133), frame((s*1.68, 1.24, z+PITCH/2), (0, 0, 1)))
            put(valve(.10, wheel="brass" if i % 2 else "black", stem=.05, s=.018), frame((s*1.34, 1.58, z), (-s, -.25, 0), (0, 1, 0))); put(pipe([(s*.90, 1.30, z+.12), (s*1.00, 1.40, z+.12), (s*1.12, 1.10, z+.12)], .009, "copper")); RM.dial(.075, "g4" if i % 2 else "g5", T(s*.815, .90, z) @ R("y", -s*90), -40+25*(i*3 % 5), "brass")
        RM.face("p_eng"+side[0], .22, .058, T(s*.84, .90, E0-.012) @ R("y", 180))
        fl = Part(); fl.add("steel", lathe([(.10, 0), (.44, 0), (.44, .10), (.10, .10)], 64, .006)); fl.add("bright", merge([bolt(.020, .022).moved(T(.36*math.cos(t), .36*math.sin(t), .10)) for t in np.radians(np.arange(0, 360, 30))])); put(fl, T(s*1.18, 0, E0+NCYL*PITCH+.04)); add("bright", cyl(.10, .75, 24, .003), T(s*1.18, -.05, E0+NCYL*PITCH+.1))
        # hand rail along the crankcase doors, held by brass pillars
        zz = np.linspace(E0+.15, E0+NCYL*PITCH-.15, 5); add("bright", sweep([(s*.74, .98, zz[0]), (s*.74, .98, zz[-1])], .014, 10)); [add("brass", sweep(fillet([(s*.82, .93, z), (s*.74, .93, z), (s*.74, .98, z)], .02), .010, 8)) for z in zz]


def stands():
    E.F, E.M = 10.2, 19.0; borrow(E, RM, z=-4.80, paint=PAINT); E.stands(); borrow(E, RM, z=-4.80, paint=dict(cream="white_worn")); E.forward_bulkhead()
    borrow(E, RM, paint=PAINT, M=M); E.clutches()


def motors():
    borrow(E, RM, z=-7.20, paint=dict(engine="blue_grey", wood="orange_wood", wood_dark="grey", cream="white_worn"), M=19.0, A=24.1); E.motor_room()


def overhead():
    # one riveted sheet trunk brings the engines their air; square, where the later classes have round pipe
    z = F+.45
    while z < 12.3:
        e = min(z+1.28, 12.4); m = T(.0, 2.03, (z+e)/2) @ R("x", 90); p = Part(); L = e-z; p.add("white_worn", box(.38, L-.010, .22, .010, .02)); p.add("white_worn", box(.42, .036, .26, .003, .02), T(0, L/2-.02, 0)); p.add("steel", merge([rivet(.006).moved(T(q, L/2-.02, .131)) for q in np.arange(-.18, .19, .04)])); put(p, m)
        put(louvre(.24, .18), m @ T(0, 0, .112)); z = e
    v = Part(); v.add("white_worn", lathe([(0, -.05), (.21, -.05), (.21, 0), (.17, .02), (.09, .05), (.09, .09), (.05, .10)], 40, .004)); v.add("steel", bolts(12, .188, .011, .012, 0)); v.add("bright", cyl(.016, .16, 14, .001, .08, False))
    q = frame((-.42, 1.93, 6.72), (.35, -.9, -.32)); put(v, q); put(pipe([(-.42, 1.97, 6.76), (-.25, 2.02, 6.76), (-.05, 2.02, 6.76)], .085, "white_worn", .1)); control("induction", "Engine air induction valve", q @ T(0, 0, .15), handwheel(.38, 5, "bronze", "brass"), ((0, 0, .05), (.42, .42, .16)), 0, -720, kind="valve"); RM.face("p_snort", .20, .05, q @ T(0, -.25, .02))
    for s, side, name in SIDES:
        q = frame((s*1.02, 1.70, 12.10), (-s*.7, -.55, -.35)); put(v, q @ S(.85)); put(pipe([(s*1.68, 1.24, 12.1), (s*1.47, 1.60, 12.2), (s*1.08, 1.78, 12.2)], .10, "lagging", .18)); control("exhaust_"+side, name+" exhaust valve", q @ T(0, 0, .13), handwheel(.30, 5, "red_paint", "brass"), ((0, 0, .04), (.34, .34, .14)), 0, -720, kind="valve"); RM.face("p_exh", .16, .044, q @ T(0, -.21, .02))
    RM.longs((22, 44), 1.0, second=False); RM.looms((-9,), 9, F+.1, M); RM.looms((8, -8), 8, M+.2)
    for z, r in ((5.95, .028), (13.1, .032), (14.7, .026), (16.4, .030)): RM.cross_pipe(z, -1.1, 1.1, 1.94, r, "white_worn", valves=((-.42, .14),))
    RM.droppers(5, M+.3, A-.3, ys=(1.76, 1.84), xs=(.64, .85)); RM.droppers(3, F+.3, 7.2, ys=(1.78, 1.86), xs=(.66, .85))
    RM.lamp("stands", T(-.32, 1.84, 6.15) @ R("x", 90), True, .90, 3.4, True); RM.lamp("engines", T(-.36, 1.90, 8.6) @ R("x", 90), True, .85, 3.4, True); RM.lamp("engines_a", T(.36, 1.90, 10.7) @ R("x", 90), True, .85, 3.4, True); RM.lamp("motors", T(.16, 2.02, 13.7) @ R("x", 90), True, .95, 3.6, True); RM.lamp("motors_a", T(-.16, 2.02, 15.8) @ R("x", 90), False, .8, 3.2, True)
    [RM.lamp(f"side{i}", RM.over(s*50, z, .34), False, .42, 2.2, False) for i, (s, z) in enumerate(((-1, 9.8), (1, 8.0)))]; [RM.lamp(f"night{i}", T(x, 1.96, z) @ R("x", 90), False, .9, 3.0, True, "red", .8) for i, (x, z) in enumerate(((.32, 7.0), (-.34, 11.4), (.10, 14.9)))]


if __name__ == "__main__": structure(); engines(); stands(); motors(); overhead(); save(RM)
