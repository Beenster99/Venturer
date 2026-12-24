"""T-class after ends: the stokers' mess and the steering gear in the narrowing stern. No photograph of this compartment has been
found. The bulkheads and the escape chamber follow the Thetis model; the rest is an estimate. Run: python3 after_ends.py [--fast]"""
import faces
from furniture import *

F, S_, A = 24.5, 30.05, 32.2             # bulkhead at frame 117, the frame where the steering gear begins, after end
RM = Room("after_ends", F, A, lambda z: 2.44-.50*max(0, (z-F)/(A-F))**1.6, seed=117, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
FLANGE = (.92, 1.78, 26.45)              # the second flange that can weep; other classes put it elsewhere


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((0, .66, 1.80, .06),), (-1.9, -1.3, -.6, .6, 1.3, 1.9), below=.4); RM.bulkhead(A, -1, (), (-1.5, -.95, .95, 1.5), below=.4); solid((0, 1, A), (4.4, 2.6, .12))
    for s in (-1, 1): solid((s*1.40, 1.2, F), (2.14, 2.6, .1))
    add("lino", box(3.0, .02, S_-F, .001), T(0, -.01, (F+S_)/2)); [add("lino", box(.95, .02, S_-F, .001), T(s*1.9, -.01, (F+S_)/2)) for s in (-1, 1)]; RM.floor(); RM.plates(-1.55, 1.55, S_, A-.02, "chequer", .62, .72); [add("dark", box(.5, .01, A-S_, .001), T(s*1.75, -.02, (S_+A)/2)) for s in (-1, 1)]
    for x in (-.42, .42): add("brass", box(.022, .004, S_-F-.1, .0008), T(x, .001, (F+S_)/2))
    h = Part(); h.add("steel", ring(.22, .26, .006, 44), R("x", -90)); h.add("chequer", cyl(.216, .006, 44), R("x", -90)); h.add("steel", sweep(fillet([(-.05, .004, 0), (-.05, .022, 0), (.05, .022, 0), (.05, .004, 0)], .01), .005, 8)); put(h, T(0, .0015, 28.4))
    # a deep web frame marks off the steering gear
    r = RM.r(S_)-.03; a = np.linspace(0, math.pi, 61); out = [(r*math.cos(t), r*math.sin(t)) for t in a]; hole = [(q*.70, y) for q, y in rect(2.16, 1.62, .42, 8)]; hole = [(q, y+.95) for q, y in hole][::-1]
    p = Part(); p.add("cream", extrude(out, .012, .001, True, holes=[hole])); p.add("cream", sweep([(q, y, .006) for q, y in hole], section=[(-.010, -.045), (.010, -.045), (.010, .045), (-.010, .045)], up=(0, 0, 1), closed=True)); [p.add("cream", rivet(.008), T((r-.10)*math.cos(t), (r-.10)*math.sin(t), .012)) for t in np.linspace(.06, math.pi-.06, 46)]
    put(p, T(0, 0, S_)); [solid((s*1.42, 1, S_), (1.30, 2.4, .08)) for s in (-1, 1)]; RM.face("p_f136", .11, .08, T(-.92, 1.52, S_-.006) @ R("y", 180))
    f = T(0, 0, F+.014); RM.face("p_f117", .11, .08, f @ T(-.40, 1.93, .004)); RM.face("p_watch", .20, .057, f @ T(0, 1.98, .004)); RM.phone("after_ends", f @ T(-.72, 1.40, 0)); RM.extinguisher("after_ends", T(-.50, .02, F+.12)); put(junction_box(.24, .20, .10, "cream", (4, 0)), f @ T(-1.05, 1.66, 0)); put(switch_box(.15, .22, .09), f @ T(-1.32, 1.42, 0)); RM.dial(.17, "depth", f @ T(-.72, 1.70, 0), 90)
    put(sheet(uv["n_rounds"], .19, .218, 15), f @ T(-1.04, 1.36, .004) @ R("x", 90))


def chamber():
    """Escape chamber to starboard, just inside the door, with the breathing sets beside it."""
    e = T(1.04, 0, F+.66) @ R("y", -62); put(escape_chamber(), e); RM.face("p_escape", .20, .057, e @ T(0, 1.80, .470)); [put(valve(.13, wheel=w), e @ T(-.38, y, .30)) for y, w in ((1.5, "red_paint"), (1.15, "steel"))]; solid((1.06, 1, F+.62), (1.0, 2.2, 1.05))
    m = frame((1.52, 1.45, 26.02), (-.75, 0, -.66)); lk = Part(); lk.add("wood", box(.50, .74, .24, .004), T(0, -.30, 0)); lk.add("wood_dark", box(.44, .68, .02, .004), T(0, -.30, .125)); lk.add("brass", torus(.015, .003, 14, 6), T(.16, -.30, .142)); put(lk, m); RM.face("p_dsea", .20, .057, m @ T(0, -.12, .137))


def stokers_mess():
    """Port side: a settee and table with bunks above. Starboard: two tiers of bunks over kit lockers."""
    zc = 27.75; m = frame((-1.86, 0, zc), (1, 0, 0)); L = 4.1; put(settee(L, .50, .43, .44), m); solid((-1.55, .4, zc), (.62, .9, L+.1)); solid((-1.95, 1.2, zc), (.5, 2.2, L+.2))
    for z in (zc-1.02, zc+1.02): put(table(1.85, .52), T(-.98, 0, z) @ R("y", 90)); solid((-.98, .58, z), (.52, .45, 1.85)); [pole(-.76, z+q, RM) for q in (-.80, .80)]
    for i, z in enumerate((zc-1.02, zc+1.02)): put(bunk(1.92, .60, 50+i), frame((-1.74, 1.36, z), (1, 0, 0))); [put(shackle_chain((-1.12, 1.38, z+q), (-1.20, 1.98, z+q), .012, .0028)) for q in (-.84, .84)]
    for x, z, k in ((-1.02, 26.35, 0), (-.92, 27.25, 0), (-1.08, 28.35, 1), (-.95, 29.15, 0)): put(crockery(k), T(x, .744, z))
    for x, z, a, c in ((-.90, 26.62, 40, "enamel"), (-1.12, 27.02, 160, "blue_grey"), (-.90, 28.62, 250, "enamel"), (-1.12, 29.38, 20, "enamel")): put(mug(c), T(x, .744, z) @ R("y", a) @ R("x", -90))
    put(sheet(uv["paper"], .30, .40, 21), T(-1.0, .746, 28.92) @ R("y", 82)); put(crockery(2), T(-1.05, .744, 26.88) @ R("y", 200)); put(bottle(), T(-1.12, .744, 27.42)); put(book(.13, .19, .03, "book_green"), T(-.92, .746, 28.0) @ R("y", 60) @ R("x", -90))
    for i, (x, z) in enumerate(((-.98, 28.17), (-.95, 28.14), (-1.01, 28.2), (-.90, 28.23))): add("paper", quad(.063, .088, z=.001+.0004*i), T(x, .7455, z) @ R("y", 53*i) @ R("x", -90))
    # starboard bunks over lockers
    zb = 28.15; L = 3.5; m = frame((1.72, 0, zb), (-1, 0, 0)); solid((1.42, 1, zb), (1.16, 2.2, L)); lk = Part(); lk.add("grey", box(L, .44, .56, .005), T(0, .22, .52)); n = 6
    for i in range(n): x = -L/2+L*(i+.5)/n; lk.add("grey", box(L/n-.02, .36, .012, .004), T(x, .22, .805)); lk.add("brass", torus(.015, .003, 14, 6), T(x+.18, .24, .814)); lk.put(louvre(.18, .06, 4, "grey"), T(x-.04, .33, .809))
    put(lk, m)
    for i, z in enumerate((-.88, .88)):
        for y in (.52, 1.24): put(bunk(1.70, .62, 60+i*2+(y > 1)), m @ T(z, y, .20))
    for x in (-L/2, 0, L/2): add("steel", box(.045, 1.86, .045, .004), m @ T(x, .93, .84)); add("steel", box(.045, .035, .66, .004), m @ T(x, 1.22, .52)); add("steel", box(.045, .035, .66, .004), m @ T(x, .50, .52))
    c = m @ T(0, 0, .87); add("brass", sweep([(-L/2, 1.90, 0), (L/2, 1.90, 0)], .008, 8), c); [put(cloth(w, h, 4, .03, "cloth_green", 81+i, .05), c @ T(x, 1.89, 0)) for i, (x, w, h) in enumerate(((-1.52, .32, 1.32), (.18, .36, .62)))]
    [put(stowed_kitbag("canvas" if i else "blanket", .9), T(1.42, y, z) @ R("y", a)) for i, (y, z, a) in enumerate(((1.34, 26.72, 20),))]; put(coat(71, "cloth_navy", .95), T(-.44, 1.66, 30.0) @ T(-.20, 0, -.02) @ R("y", 180)); put(coat(72, "cloth_oil", 1.0), T(.88, 1.62, 29.98) @ R("y", 180))


def steering():
    """The after planes and rudder rams, with the hand gear that works them when the power fails."""
    b = T(0, 0, A-.014) @ R("y", 180)
    # hand steering: a big spoked wheel on a pedestal, geared to the ram
    w = T(.30, 1.02, A-.62); pd = Part(); pd.add("cream", lathe([(.17, 0), (.17, .03), (.09, .07), (.065, .20), (.065, .86), (.09, .92)], 32, .004), R("x", -90)); pd.add("cream", box(.20, .24, .30, .02, .05), T(0, 1.02, 0)); pd.add("bright", cyl(.028, .30, 20), T(0, 1.02, -.42)); pd.add("bright", cyl(.030, .46, 20), T(0, 1.02, .14)); put(pd, T(.30, 0, A-.62)); [add("steel", bolt(.012, .012), T(.30+.14*math.cos(t), .03, A-.62+.14*math.sin(t)) @ R("x", -90)) for t in np.arange(6)*math.pi/3+.3]
    hw = handwheel(.74, 6, "bright", "brass"); hw.add("wood_dark", torus(.37, .019, 60, 10)); [hw.add("wood_dark", lathe([(.012, 0), (.018, .03), (.016, .11), (0, .125)], 14, .001), T(.37*math.cos(t), .37*math.sin(t), 0) @ R("z", math.degrees(t)) @ R("y", 90)) for t in np.arange(6)*math.pi/3]
    control("hand_steering", "Hand steering wheel", w @ T(0, 0, -.40) @ R("y", 180), hw, ((0, 0, .02), (.95, .95, .14)), 540, -540, kind="wheel"); solid((.30, .7, A-.60), (.36, 1.4, .60)); g, z = gauge(.26, uv["rudder"], "brass", "black", bolts_n=6, depth=.06); q = T(.30, 1.62, A-.56) @ R("y", 180) @ R("x", -8); put(g, q); RM.pointer("boat.rudder_deg", q @ T(0, 0, z), needle(.095), 120, -120, -30, 30); put(Part().add("steel", box(.05, .50, .03, .004), T(.30, 1.38, A-.52)))
    # rams: two cylinders low on each side with bright rods to the crosshead
    for s in (-1, 1):
        x = s*1.02; y = .42; r = Part(); r.add("cream", lathe([(.10, 0), (.13, 0), (.13, .03), (.10, .04), (.10, .78), (.13, .79), (.13, .83), (.055, .84), (.055, .88), (0, .88)], 36, .004)); r.add("bright", cyl(.034, .78, 24), T(0, 0, .86)); r.add("steel", bolts(8, .118, .008, .010, .83)); r.add("steel", box(.24, .40, .10, .008), T(0, -.22, .12)); r.add("steel", box(.24, .40, .10, .008), T(0, -.22, .70)); put(r, T(x, y, S_+.38)); solid((x, .4, S_+1.15), (.34, .9, 1.7))
        [put(pipe([(x, y+.10, z), (x, y+.30, z), (s*1.40, .95, z), (s*1.50, 1.35, z)], .014, "copper")) for z in (S_+.50, S_+1.10)]; [put(union(.014), frame((x, y+.20, z), (0, 1, 0))) for z in (S_+.50, S_+1.10)]
    ch = Part(); ch.add("cream", box(2.14, .12, .10, .015), T(0, .42, A-.16)); ch.add("steel", lathe([(.13, -.14), (.13, .14)], 32, .004), T(0, .42, A-.16) @ R("x", -90)); ch.add("bright", cyl(.055, .9, 24, .002, -.45), T(0, .42, A-.16) @ R("x", -90)); put(ch)
    # steering change-over and the after planes' hand gear on the after bulkhead
    q = b @ T(.42, 1.32, 0); bx = Part(); bx.add("cream", box(.30, .34, .10, .01, .02), T(0, 0, .05)); bx.add("steel", lathe([(.07, .10), (.07, .115), (.03, .13), (0, .13)], 32, .002)); bx.add("bright", screw_corners(.26, .30, .10, .007)); put(bx, q); h = Part(); h.add("bright", box(.030, .22, .016, .004), T(0, .09, 0)); h.add("red", ball(.024, 16, 10), T(0, .215, 0)); h.add("brass", lathe([(0, 0), (.028, 0), (.028, .02), (0, .026)], 20, .002)); control("steering_change", "Steering: hand or power", q @ T(0, 0, .130), h, ((0, .09, .02), (.18, .32, .12)), 50, -50, kind="switch"); RM.face("p_steer", .20, .057, q @ T(0, -.115, .101))
    p = T(-1.18, 1.05, 31.35) @ R("y", 90); hs = Part(); hs.add("cream", box(.30, .52, .24, .02, .05), T(0, -.02, -.14)); hs.add("bright", cyl(.022, .12, 18), T(0, .06, -.03)); hs.add("steel", box(.10, .80, .10, .006), T(0, -.62, -.16)); hs.add("bright", cyl(.026, .9, 18), T(0, .06, -.16) @ R("x", -90)); hs.add("steel", bolts(8, .10, .007, .008, -.02), T(0, .06, 0)); put(hs, p); solid((-1.30, .7, 31.35), (.36, 1.4, .5))
    v = handwheel(.46, 5, "bright", "brass"); v.add("wood_dark", lathe([(0, 0), (.013, 0), (.018, .03), (.015, .10), (0, .11)], 14, .001), T(.205, 0, .01)); control("after_planes_hand", "After planes, hand gear", p @ T(0, .06, .10), v, ((0, 0, .03), (.52, .52, .16)), 720, -720, kind="wheel"); RM.face("p_aplanes", .20, .048, p @ T(0, -.21, -.018)); g, z = gauge(.20, uv["planes"], "brass", "black", bolts_n=6, depth=.05); q = p @ T(.40, -.06, .03) @ R("x", -12); put(g, q); add("steel", box(.34, .05, .016, .003), p @ T(.23, -.06, .016))      # beside the wheel, clear of the pipes
    RM.pointer("boat.after_planes_deg", q @ T(0, 0, z), needle(.072), 120, -120, -25, 25, rises="right")
    RM.leak("after_ends_1", "Weeping stern gland", frame((.72, .72, A-.10), (0, 0, -1)), .13); RM.leak("after_ends_2", "Weeping flange over the bunks", frame(FLANGE, (-.85, -.4, 0)), .12)
    put(junction_box(.2, .24, .09, "cream", (3, 1)), b @ T(-.42, 1.45, 0)); put(switch_box(), b @ T(-.70, 1.30, 0)); RM.face("s7", .13, .033, b @ T(-.42, 1.29, .004)); RM.dial(.16, "g11", b @ T(0, 1.62, 0), 35)


def lathe_bench():
    """The boat's small lathe, starboard side by the steering gear."""
    m = frame((1.34, 0, 30.72), (-1, 0, 0)); p = Part(); p.add("green_paint", box(.92, .72, .34, .008, .02), T(0, .36, -.04)); p.add("wood", box(1.0, .05, .46, .004), T(0, .745, -.02)); [p.add("steel", box(.40, .60, .014, .004), T(s*.22, .36, .136)) for s in (-1, 1)]; [p.add("bright", cyl(.010, .06, 10), T(s*.05, .40, .14)) for s in (-1, 1)]
    for z in (-.07, .03): p.add("bright", box(.78, .035, .032, .003), T(.02, .85, z))
    p.add("green_paint", box(.18, .24, .20, .02, .04), T(-.32, .89, -.02)); p.add("bright", cyl(.055, .08, 28), T(-.23, .94, -.02) @ R("y", 90)); [p.add("steel", box(.03, .026, .04, .003), T(-.135, .94, -.02) @ R("x", 120*i) @ T(0, .034, 0)) for i in range(3)]; p.add("bright", cyl(.018, .36, 18), T(-.15, .94, -.02) @ R("y", 90)); p.add("green_paint", box(.10, .15, .13, .015, .02), T(.36, .90, -.02)); p.add("bright", cyl(.022, .10, 16), T(.27, .94, -.02) @ R("y", 90)); p.put(handwheel(.10, 4, "bright", "steel"), T(.42, .94, -.02) @ R("y", 90))
    p.add("green_paint", box(.15, .10, .20, .008), T(.06, .87, .01)); p.add("steel", box(.09, .04, .11, .004), T(.06, .935, .04)); p.add("bright", box(.012, .012, .09, .001), T(.02, .955, .02)); p.put(handwheel(.09, 3, "bright", "steel"), T(.06, .86, .12)); p.add("rubber", box(.035, .42, .012, .002), T(-.36, 1.16, -.02)); put(p, m); RM.face("p_lathe", .16, .046, m @ T(0, .62, .144)); solid((1.32, .5, 30.72), (.48, 1.0, 1.0)); put(Part().add("steel", box(.18, .012, .10, .002), T(.32, .776, .10)).add("bright", merge([sweep([(.26+.03*i, .786, .06), (.27+.03*i, .786, .14)], .004, 6) for i in range(5)])), m)


def overhead():
    RM.longs((22, 48), 1.0, z1=A-.12); RM.looms((-13, 13), 8); RM.cross_pipe(26.6, -1.05, 1.05, 2.03, .028, valves=((-.42, .14),)); RM.cross_pipe(29.3, -1.0, 1.0, 1.98, .034, valves=((.36, .15), (-.3, .13))); RM.cross_pipe(31.0, -.95, .95, 1.86, .022); RM.droppers(5, z0=30.2, ys=(1.62, 1.72), xs=(.62, .85)); RM.boxes(2, side=(-1,), y=(1.0, 1.4), z0=30.2)
    for s in (-1, 1): RM.long_pipe([(s*1.20, .13, F+.1), (s*1.12, .13, 28.0), (s*1.02, .13, S_-.05)], .045, "cream")
    RM.lamp("escape", T(.14, 2.16, 25.5) @ R("x", 90), True, .9, 3.0, True); RM.lamp("mess", T(-.32, 2.10, 28.15) @ R("x", 90), True, 1.1, 3.6, True); RM.lamp("gear", T(-.10, 1.92, 31.25) @ R("x", 90), True, .9, 2.8, True); [RM.lamp(f"night{i}", T(x, 2.12-.08*i, z) @ R("x", 90), False, .85, 2.8, i == 0, "red", .8) for i, (x, z) in enumerate(((.1, 26.9), (.1, 30.5)))]


if __name__ == "__main__":
    structure(); chamber(); stokers_mess(); steering(); lathe_bench(); overhead(); RM.save(os.path.join(faces.HERE, "../after_ends_mesh.glb"))
