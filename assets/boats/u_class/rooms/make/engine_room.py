"""U-class engine and motor room. She is diesel-electric: each engine turns a generator and only the motors turn the shafts, so there is no
clutch, and a generator switch stands where the T-class has one. Engines and motors are placed from a published side view; the rest is
an estimate. Run: python3 engine_room.py [--fast]"""
from borrow import *
import engine_room as E                  # the T-class script; this one is run, never imported

F, M, A = 6.4, 12.45, 17.0               # forward bulkhead, after end of the generators, after bulkhead
E0, NCYL, PITCH = 8.30, 6, .50
RM = make("engine_room", F, A, lambda z: R0-.40*max(0, (z-10)/7)**2.4*.4, 90); uv = RM.uv; put, solid, add, control = RM.put, RM.solid, RM.add, RM.control
SIDES = E.SIDES; PAINT = dict(engine="green_paint")


def structure():
    RM.shell("cream", low=-120); RM.bulkhead(F, 1, ((0, .66, 1.76, .06),), (-1.7, -1.1, -.6, .6, 1.1, 1.7), below=1.1); RM.bulkhead(A, -1, ((0, .66, 1.72, .06),), (-1.6, -1.1, -.6, .6, 1.1, 1.6), below=1.0)
    RM.door_leaf(0, F+.03, 1, .66, 1.76, .06, 1, 97, to="control_room_engine_room", title="Door to the control room"); RM.door_leaf(0, A-.03, -1, .66, 1.72, .06, -1, 97, to="motor_room_after_ends", title="Door to the after space")
    RM.plates(-.42, .42, F+.02, A-.02, "deck_steel", .84, .80); add("dark", box(3.0, .02, A-F, .001), T(0, -1.15, (A+F)/2))
    for s in (-1, 1):
        add("steel", box(.035, .07, A-F, .004), T(s*.44, -.036, (A+F)/2)); add("steel", box(.035, .07, M-F, .004), T(s*.72, -.036, (M+F)/2)); [add("steel", box(.28, .012, .045, .002), T(s*.58, -.008, z)) for z in np.arange(F+.2, M, .20)]
        for x, y, r, mt in ((s*.50, -.45, .045, "cream"), (s*.62, -.60, .055, "copper"), (s*.55, -.80, .05, "steel"), (s*.62, -.30, .022, "brass")): RM.long_pipe([(x, y, z) for z in np.arange(F+.1, A-.1, 1.1)], r, mt)
        add("chequer", box(.62, .012, A-M-.1, .002), T(s*.76, -.008, (A+M)/2+.05)); add("brass", box(.022, .005, A-M-.1, .0008), T(s*.46, .002, (A+M)/2+.05)); solid((s*1.46, 1, (F+A)/2), (1.52, 2.4, A-F)); solid((s*1.43, 1.2, F), (2.2, 2.6, .1)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1))
        add("bright", sweep(fillet([(s*.70, .02, F+2.0), (s*.70, .92, F+2.0), (s*.70, .92, M-.1), (s*.70, .02, M-.1)], .10), .014, 10)); [add("bright", cyl(.012, .92, 10, .001), T(s*.70, 0, z) @ R("x", -90)) for z in (9.4, 10.6)]      # guard rail beside each engine
    RM.floor()


def engines():
    e = diesel(NCYL, PITCH, .72, .98, -.60); g = main_motor(.47, 1.20)
    for s, side, name in SIDES:
        m = T(s*1.18, 0, E0) @ (R("y", 180) @ T(0, 0, -NCYL*PITCH) if s > 0 else I4)
        for mat, q in e.items:         # split so that each length is drawn only when it is in view
            h = q.moved(m); c = h.v[h.f].mean(1)[:, 2]
            if np.ptp(h.v[:, 2]) < 1.6: put(Part().add(mat, h), swap=PAINT); continue
            for z in np.arange(E0-.2, E0+NCYL*PITCH+.2, 1.7):
                f = h.f[(c >= z) & (c < z+1.7)]
                if len(f): put(Part().add(mat, Geo(h.v, h.n, h.uv, h.w, f)), swap=PAINT)
        # exhaust and water rails outboard, one branch to a cylinder
        RM.long_pipe([(s*1.66, 1.20, z) for z in np.linspace(E0-.3, M-.2, 5)], .120, "lagging", None, 28); RM.long_pipe([(s*1.80, .84, z) for z in np.linspace(E0-.3, M-.2, 5)], .065, "cream")
        for i in range(NCYL):
            z = E0+(i+.5)*PITCH; put(pipe([(s*1.34, .94, z), (s*1.34, 1.40, z), (s*1.66, 1.40, z), (s*1.66, 1.22, z)], .038, "bright", .10)); put(flange(.038, "steel"), frame((s*1.34, 1.02, z), (0, 1, 0))); put(E.ring_clamp(.123), frame((s*1.66, 1.20, z+.25), (0, 0, 1)))
            put(valve(.09, wheel="brass" if i % 2 else "red_paint", stem=.05, s=.018), frame((s*1.32, 1.52, z), (-s, -.25, 0), (0, 1, 0)))
        RM.face("p_eng"+side[0], .22, .058, T(s*.84, .86, E0-.012) @ R("y", 180))
        # generator on the end of the engine, with its cooling trunk
        gz = E0+NCYL*PITCH; fl = Part(); fl.add("steel", lathe([(.10, 0), (.42, 0), (.42, .10), (.10, .10)], 64, .006)); fl.add("bright", merge([bolt(.020, .022).moved(T(.34*math.cos(t), .34*math.sin(t), .10)) for t in np.radians(np.arange(0, 360, 30))])); put(fl, T(s*1.18, .12, gz+.03)); put(g, T(s*1.18, .20, gz+.15), PAINT)
        put(pipe([(s*1.18, .62, gz+.72), (s*1.18, 1.05, gz+.72), (s*1.28, 1.60, gz+.65), (s*1.05, 1.86, gz+.40)], .11, "cream", .22)); put(louvre(.24, .16, mat="green_paint"), T(s*.72, .22, gz+.85) @ R("y", -s*90))
        # generator switch: a knife switch on slate, facing the gangway
        b = frame((s*.98, 1.18, gz+.40), (-s, 0, 0)); q = Part(); q.add("green_paint", box(.40, .56, .14, .008, .02), T(0, 0, -.07)); q.add("slate", box(.34, .48, .02, .003), T(0, 0, .008)); [q.add("copper", box(.032, .06, .05, .002), T(x, y, .035)) for x in (-.07, .07) for y in (-.12, .14)]; q.add("steel", box(.05, .60, .05, .004), T(0, -.58, -.08)); put(q, b)
        h = Part(); [h.add("copper", box(.014, .30, .028, .001), T(x, .13, 0)) for x in (-.07, .07)]; h.add("black", box(.20, .03, .04, .006), T(0, .27, .010)); h.add("wood_dark", lathe([(0, 0), (.014, .004), (.018, .04), (.013, .10), (0, .11)], 16, .001), T(0, .27, .03))
        control("engine_clutch_"+side, name+" generator switch", b @ T(0, -.12, .045), h, ((0, .16, .05), (.34, .46, .20)), 0, 62, axis=(1, 0, 0)); RM.face("s8" if s < 0 else "s9", .001, .001, b @ T(0, 0, -.13))
        RM.dial(.15, "g9", b @ T(-.09, .40, -.02), 40, "black"); RM.dial(.15, "g10", b @ T(.09, .40, -.02), -20, "black")


def stands():
    E.F, E.M = 10.2, 19.0; borrow(E, RM, z=-3.80, paint=PAINT, COOLING=11.7+3.8); E.stands(); E.forward_bulkhead()


def motors():
    borrow(E, RM, z=-7.35, paint=dict(engine="green_paint", wood="black", wood_dark="grey"), M=19.0, A=24.35); E.motor_room()


def overhead():
    # air comes in by one trunk to starboard of the crown and leaves by two exhaust valves
    RM.long_pipe([(.52, 1.93, z) for z in np.linspace(F+.45, 11.6, 5)], .125, "cream", 1.6, 30); put(pipe([(.52, 1.93, 11.5), (.52, 1.93, 11.9), (.45, 2.25, 12.1)], .125, "cream", .22)); [put(louvre(.20, .12), T(.52, 1.80, z) @ R("x", 90)) for z in (9.3, 10.8)]
    v = Part(); v.add("cream", lathe([(0, -.05), (.21, -.05), (.21, 0), (.17, .02), (.09, .05), (.09, .09), (.05, .10)], 40, .004)); v.add("steel", bolts(12, .188, .011, .012, 0)); v.add("bright", cyl(.016, .16, 14, .001, .08, False))
    q = frame((-.16, 1.90, 8.62), (0, -.9, -.42)); put(v, q); put(pipe([(-.16, 1.95, 8.66), (.10, 2.02, 8.66), (.48, 1.95, 8.66)], .085, "cream", .1)); control("induction", "Engine air induction valve", q @ T(0, 0, .15), handwheel(.38, 4, "red_paint", "brass"), ((0, 0, .05), (.42, .42, .16)), 0, -720, kind="valve"); RM.face("p_snort", .20, .05, q @ T(0, -.25, .02))
    for s, side, name in SIDES:
        q = frame((s*1.0, 1.66, 12.25), (-s*.7, -.55, -.35)); put(v, q @ S(.85)); put(pipe([(s*1.66, 1.20, 12.2), (s*1.45, 1.55, 12.3), (s*1.06, 1.74, 12.3)], .10, "lagging", .18)); control("exhaust_"+side, name+" exhaust valve", q @ T(0, 0, .13), handwheel(.30, 4, "red_paint", "brass"), ((0, 0, .04), (.34, .34, .14)), 0, -720, kind="valve"); RM.face("p_exh", .16, .044, q @ T(0, -.21, .02))
        RM.long_pipe([RM.pc(s*49, .30, z) for z in np.linspace(F+.1, M-.5, 5)], .055, "cream", 1.8, 20)
    RM.longs((24, 40), 1.0, second=False, side=(-1,)); RM.longs((32, 44), 1.0, second=False, side=(1,)); RM.looms((-6,), 9, F+.1); RM.looms((8,), 8, M+.2)
    for z, r in ((6.95, .028), (13.4, .032), (15.2, .026), (16.7, .024)): RM.cross_pipe(z, -1.1, 1.1, 1.88, r, valves=((-.42, .14),))
    RM.droppers(5, M+.3, A-.3, ys=(1.72, 1.80), xs=(.62, .85)); RM.droppers(3, F+.3, 8.2, ys=(1.74, 1.82), xs=(.66, .85))
    RM.lamp("stands", T(-.30, 1.92, 7.25) @ R("x", 90), True, .95, 3.4, True); RM.lamp("engines", T(-.40, 1.92, 9.95) @ R("x", 90), False, .95, 3.4, True); RM.lamp("generators", T(-.10, 1.94, 12.0) @ R("x", 90), True, .85, 3.2, True); RM.lamp("motors", T(.16, 1.94, 14.6) @ R("x", 90), True, 1.0, 3.6, True)
    [RM.lamp(f"side{i}", RM.over(s*50, z, .34), False, .45, 2.2, False) for i, (s, z) in enumerate(((-1, 10.8), (1, 9.0)))]; [RM.lamp(f"night{i}", T(x, 1.96, z) @ R("x", 90), False, .9, 3.0, True, "red", .8) for i, (x, z) in enumerate(((.05, 8.0), (.05, 12.9), (-.10, 16.0)))]


if __name__ == "__main__": structure(); engines(); stands(); motors(); overhead(); save(RM)
