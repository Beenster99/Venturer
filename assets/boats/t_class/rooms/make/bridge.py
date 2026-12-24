"""T-class open bridge: everything above its floor. Its outline follows the exterior model, so it drops in place of that model's
plain bridge; the fittings are after photographs of British submarine bridges. Run: python3 bridge.py [--fast]"""
import faces
from furniture import *

FLOOR, ZF, ZA, HALF = 5.85, -3.03, 4.37, 1.22  # deck, front, after end, half breadth
NOSE, TAIL = 1.25, 2.2                         # length of the curved ends
HATCH, SCOPE, LADDER = 1.05, 2.32, 1.74     # the upper hatch, the after periscope, the ladder up the standards
RIM = ([-3.03, -1.23, -.23, 1.77, 3.27, 4.37], [7.32, 7.25, 7.05, 6.60, 6.05, 5.92])      # height of the screen along the bridge
RM = Room("bridge", ZF, ZA, seed=77, chunk=2.5, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
P = "sea_paint"


def outline(inset=0.0, n=22):
    """Plan of the bridge as (x, z), from the middle of the after end round by starboard and back: elliptical ends, straight sides."""
    w, nose, tail = HALF-inset, NOSE-inset, TAIL-inset; q = np.linspace(0, math.pi/2, n)
    star = [(w*math.sin(a), ZA-inset-tail*(1-math.cos(a))) for a in q]+[(w*math.cos(a), ZF+inset+nose-nose*math.sin(a)) for a in q]
    return star+[(-x, z) for x, z in reversed(star[1:-1])]


def rim(z): return float(np.interp(z, *RIM))


def skin(pts, lows, highs, out, rows=6):
    """A plate standing on a closed plan. lows and highs are heights at each point; out = +1 faces outwards."""
    p = np.array(pts); n = len(p); d = np.roll(p, -1, 0)-np.roll(p, 1, 0); nn = np.stack([-d[:, 1], d[:, 0]], 1); nn /= np.linalg.norm(nn, axis=1)[:, None]; c = p.mean(0)
    if np.sum((p-c)*nn) < 0: nn = -nn
    V, N, F = [], [], []
    for i in range(rows+1): t = i/rows; V.append(np.stack([p[:, 0], np.array(lows)*(1-t)+np.array(highs)*t, p[:, 1]], 1)); N.append(np.stack([nn[:, 0], 0*nn[:, 0], nn[:, 1]], 1)*out)
    for i in range(rows):
        for j in range(n): a, b, e, f = i*n+j, i*n+(j+1) % n, (i+1)*n+(j+1) % n, (i+1)*n+j; F += [(a, b, e), (a, e, f)]
    V, N, F = np.concatenate(V), np.concatenate(N), np.array(F); fn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); flip = np.sum(fn*N[F[:, 0]], 1) < 0; F[flip] = F[flip][:, ::-1]; return Geo(V, N, None, None, F)


def walls():
    o, i = outline(), outline(.045); tops = [rim(z) for _, z in o]; add(P, skin(o, [FLOOR-.90]*len(o), tops, 1, 8)); add(P, skin(i, [FLOOR-.05]*len(i), [rim(z) for _, z in o], -1, 6))
    cap = [(x*.983, h, z+(.02 if z < 0 else -.02)) for (x, z), h in zip(o, tops)]; add(P, sweep(cap, .034, 10, closed=True))
    for y in (FLOOR+.01, FLOOR-.83): add(P, sweep([(x, y, z) for x, z in o], section=[(-.012, -.03), (.012, -.03), (.012, .03), (-.012, .03)], closed=True, up=(0, 1, 0)))
    pts = np.array(i); step = np.linalg.norm(np.diff(np.vstack([pts, pts[:1]]), axis=0), axis=1); cum = np.concatenate([[0], np.cumsum(step)])
    for t in np.arange(.2, cum[-1], .56):       # stiffeners inside, brackets at their feet
        k = min(int(np.searchsorted(cum, t))-1, len(pts)-1); a, b = pts[k], pts[(k+1) % len(pts)]; q = a+(b-a)*(t-cum[k])/max(step[k], 1e-6); d = np.array([-q[0], -(q[1]-np.clip(q[1], ZF+NOSE, ZA-TAIL))]); d = d/max(np.linalg.norm(d), 1e-6); h = rim(q[1])-FLOOR
        if h < .25: continue
        m = frame((q[0], FLOOR+h/2, q[1]), (d[0], 0, d[1])); g = Part(); g.add(P, box(.008, h-.02, .06, .001), T(0, 0, .03)); g.add(P, box(.045, h-.02, .008, .001), T(0, 0, .062)); g.add(P, extrude([(0, 0), (.13, 0), (0, .16)], .008, .001, True), T(0, -h/2, .06) @ R("y", -90)); g.add(P, merge([rivet(.007).moved(T(s*.022, y, .001)) for y in np.arange(-h/2+.08, h/2-.04, .11) for s in (-1, 1)])); put(g, m)
    fr = sorted([(x, z) for x, z in o if z < ZF+2.11], key=lambda q: math.atan2(q[0], -(q[1]-ZF-1.70)))       # the spray deflector flares out round the front
    def flare(k, dy): return [(x*k, rim(z)+dy, ZF+1.70+(z-ZF-1.70)*k) for x, z in fr]
    A, B, C = np.array(flare(1.0, -.22)), np.array(flare(1.12, -.10)), np.array(flare(1.16, .03)); g = Part()
    for U, W in ((A, B), (B, C)):
        for s in (1, -1):
            V = np.concatenate([U, W]); n = len(U); F = np.array([f for j in range(n-1) for f in ((j, j+1, n+j+1), (j, n+j+1, n+j))]); fn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); N = np.zeros_like(V); [np.add.at(N, F[:, q], fn) for q in range(3)]; N /= np.linalg.norm(N, axis=1)[:, None]
            g.add(P, Geo(V, N, None, None, F) if s > 0 else Geo(V, -N, None, None, F[:, ::-1]))
    g.add(P, sweep(C, .016, 8)); put(g); 
    for j in range(2, len(fr)-1, 5): add(P, sweep([A[j], (A[j]*.35+C[j]*.65)+np.array([0, -.10, 0]), C[j]], .010, 6))
    # solid edges, one box to each straight run
    big = outline(.02, 6); 
    for a, b in zip(big, big[1:]+big[:1]): a, b = np.array(a), np.array(b); c = (a+b)/2; L = np.linalg.norm(b-a); solid((c[0], FLOOR+.65, c[1]), (.10, 1.5, L+.04), math.degrees(math.atan2(b[0]-a[0], b[1]-a[1])))


def floor():
    w = lambda z: np.interp(z, *zip(*sorted((q, x) for x, q in outline(.05, 40) if x >= 0)))
    o = outline(.04); add("deck_steel", extrude([(x, -z) for x, z in o][::1] if sum(a[0]*-b[1]-b[0]*-a[1] for a, b in zip(o, o[1:]+o[:1])) > 0 else [(x, -z) for x, z in o][::-1], .01, .001, holes=[circle(.36, 40, 0, -HATCH, True)]), T(0, FLOOR-.055, 0) @ R("x", -90))
    # teak grating: slats fore and aft on cross bearers, cut round the hatch
    zs = np.arange(ZF+.05, ZA-.02, .04)
    for x in np.arange(-1.155, 1.16, .066):
        run = None
        for z in list(zs)+[99]:
            ok = z < 90 and abs(x)+.024 < w(z) and not (abs(x) < .50 and abs(z-HATCH) < .50) and math.hypot(x, z) > .37 and math.hypot(x, z-SCOPE) > .37
            if ok and run is None: run = z
            if not ok and run is not None:
                e = (z if z < 90 else zs[-1])-.04
                if e-run > .12: add("teak", box(.046, .028, e-run, .003), T(x, FLOOR-.014, (run+e)/2))
                run = None
    for z in np.arange(ZF+.25, ZA-.1, .42):
        h = w(z)-.05
        for a, b in (((-h, h),) if abs(z-HATCH) > .5 else ((-h, -.5), (.5, h))): add("teak", box(b-a, .018, .05, .002), T((a+b)/2, FLOOR-.036, z))
    c = Part(); c.add("teak", box(1.06, .035, .05, .004), T(0, FLOOR-.014, HATCH-.51)); c.add("teak", box(1.06, .035, .05, .004), T(0, FLOOR-.014, HATCH+.51)); [c.add("teak", box(.05, .035, 1.06, .004), T(s*.51, FLOOR-.014, HATCH)) for s in (-1, 1)]; put(c); solid((0, FLOOR-.05, (ZF+ZA)/2), (2.44, .1, ZA-ZF))


def hatch():
    """The upper hatch and the top of the ladder below it."""
    up = T(0, FLOOR, HATCH) @ R("x", -90); p = Part(); p.add(P, lathe([(.31, -.10), (.36, -.10), (.36, .07), (.345, .085), (.32, .085), (.31, .07), (.31, -.10)], 56, .004), up); p.add("steel", bolts(16, .40, .011, .012, -.04), up); g = lathe([(.31, -1.6), (.31, -.05)], 48, 0); g.n *= -1; g.f = g.f[:, ::-1]; p.add("cream", g, up); p.add("dark", disc(.31, -1.6, 40), up); put(p); put(ladder(1.5, .28, 5), frame((0, FLOOR-1.58, HATCH+.24), (0, 0, -1)))
    l = Part(); m = T(.40, 0, 0) @ R("x", -90); l.add(P, lathe([(0, .012), (.34, .012), (.37, .020), (.37, .045), (.30, .075), (.12, .095), (0, .10)], 56, .004), m); l.add("cream", disc(.36, 0, 48), m @ R("x", 180) @ T(0, 0, -.011)); l.add("rubber", torus(.335, .012, 56, 8), m @ T(0, 0, .008)); l.add("bright", cyl(.018, .16, 18, .002, -.12), m); l.put(handwheel(.24, 4, "bright", "brass"), T(.40, -.11, 0) @ R("x", 90)); l.put(handwheel(.16, 4, "bright", "brass"), T(.40, .13, 0) @ R("x", -90))
    for s in (-1, 1): l.add("steel", box(.16, .045, .035, .005), T(.05, .045, s*.10)); l.add("steel", cyl(.020, .07, 16, .002, -.035), T(0, .03, s*.10)); add("steel", box(.07, .10, .05, .004), T(-.42, FLOOR+.06, HATCH+s*.165))
    for k in range(4): a = math.radians(45+90*k); l.add("steel", box(.24, .022, .030, .004), T(.40+.20*math.cos(a), -.028, .20*math.sin(a)) @ R("y", -math.degrees(a)))
    control("door_conning_tower_bridge", "Upper hatch", T(-.40, FLOOR+.085, HATCH), l, ((.40, 0, 0), (.80, .26, .76)), 0, 96, axis=(0, 0, 1), kind="door", name="Door_conning_tower_bridge", body=[.40, .03, 0, .72, .06, .72])
    RM.lamp("hatch", T(0, FLOOR-1.45, HATCH) @ R("x", -90), False, .5, 2.4, False)


def standards():
    up = R("x", -90)
    for z in (0, SCOPE):
        r = .30; p = Part(); p.add(P, lathe([(r+.06, -.3), (r+.06, .06), (r+.05, .10), (r+.02, .28), (r, .40), (r, 2.30), (r+.035, 2.32), (r+.035, 2.50), (r-.06, 2.55), (r-.10, 2.55), (r-.10, 2.40)], 60, .004), up); [p.add(P, torus(r+.004, .012, 56, 8), T(0, y, 0) @ R("x", 90)) for y in (.75, 1.55)]; p.add("steel", bolts(16, r+.048, .010, .012, .062), up)
        [p.add(P, merge([rivet(.008).moved(R("y", a) @ T(0, y, r)) for y in np.arange(.5, 2.25, .10)])) for a in (87, 93)]; p.add("bronze", ring(.118, .19, .05, 48, .004), T(0, 2.52, 0) @ up); put(p, T(0, FLOOR, z)); solid((0, FLOOR+1.2, z), (.48, 2.4, .48), 45); solid((0, FLOOR+1.2, z), (.48, 2.4, .48))
    # the bracket that ties them, with its rails and the web between
    top = Part(); pts = fillet([(-.40, -.63, 0), (.40, -.63, 0), (.40, SCOPE+.55, 0), (-.40, SCOPE+.55, 0)], .36, 8, True)[:, :2]; hol = [circle(.215, 40, 0, 0, True), circle(.215, 40, 0, SCOPE, True)]; top.add(P, extrude([(x, y) for x, y in pts], .05, .004, True, holes=hol), T(0, 8.17, 0) @ R("x", 90)); put(top); [add(P, sweep([(0, 7.34, a), (0, 8.10, b)], section=[(-.006, -.03), (.006, -.03), (.006, .03), (-.006, .03)], up=(1, 0, 0))) for a, b in ((.36, SCOPE/2), (SCOPE-.36, SCOPE/2))]; [add(P, box(.06, .03, SCOPE-.70, .002), T(0, y, SCOPE/2)) for y in (7.32, 8.10)]
    for s in (-1, 1):
        for y in (8.45, 8.72): add("steel", sweep([(s*.38, y, -.45), (s*.38, y, SCOPE+.38)], .010 if y > 8.5 else .006, 8))
        [add("steel", sweep([(s*.38, 8.16, z), (s*.38, 8.73, z)], .012, 8)) for z in np.linspace(-.45, SCOPE+.38, 5)]
    put(ladder(2.24, .32, 8), frame((.17, FLOOR, LADDER), (1, 0, 0)))


def fittings():
    up = R("x", -90)
    # gyro repeater on its pedestal, at the front
    b = T(0, FLOOR, -2.10); p = Part(); p.add(P, lathe([(.17, 0), (.17, .03), (.10, .08), (.085, .25), (.085, .82), (.12, .90), (.17, .95), (.18, .99), (.18, 1.10), (.165, 1.12), (.15, 1.12), (.15, 1.06), (0, 1.06)], 44, .004), up); p.add("steel", bolts(6, .145, .012, .012, .03), up); p.add("brass", ring(.150, .172, .022, 56, .003, 1.115), up); put(p, b); put(plate(uv["compass"], .28, .28), b @ T(0, 1.075, 0) @ up); add("glass", disc(.15, 1.125, 40), b @ up); RM.pointer("boat.heading_deg", b @ T(0, 1.082, 0) @ up, needle(.10, "needle_red"), 0, -360, 0, 360); solid((0, FLOOR+.55, -2.10), (.30, 1.1, .30))
    az = Part(); az.add("brass", ring(.158, .176, .014, 48, .002), up); [az.add("brass", box(.012, .09, .010, .002), T(0, .05, s*.165)) for s in (-1, 1)]; az.add("black", box(.03, .03, .05, .003), T(0, .03, .15)); control("bridge_bearing", "Bearing sight", b @ T(0, 1.14, 0), az, ((0, .04, 0), (.38, .16, .38)), 0, -360, axis=(0, 1, 0), kind="wheel")
    # two voice pipes with their whistles, and the handset
    for s, n in ((-1, "helm"), (1, "control")):
        put(voice_pipe([(s*.55, FLOOR-.05, -1.80), (s*.55, FLOOR+1.06, -1.80), (s*.55, FLOOR+1.20, -1.70)], .026, .070)); add("brass", torus(.034, .007, 28, 8), T(s*.55, FLOOR+.40, -1.80) @ R("x", 90)); add("steel", box(.05, .02, .22, .002), T(s*.55, FLOOR+.80, -1.91))
    solid((-.55, FLOOR+.6, -1.78), (.12, 1.2, .16)); solid((.55, FLOOR+.6, -1.78), (.12, 1.2, .16)); q = frame((-1.155, 6.62, -.95), (1, 0, 0)); RM.phone("bridge", q); 
    # klaxon push, in a watertight box within the captain's reach
    q = frame((.98, 6.74, -2.12), (-.72, 0, .70)); bx = Part(); bx.add(P, box(.15, .17, .09, .008, .015), T(0, 0, .045)); bx.add("bright", screw_corners(.12, .14, .09, .006)); bx.add("brass", ring(.034, .048, .018, 30, .002, .09), T(0, .015, 0)); put(bx, q); put(cable_run([[(0, -.09, .04), (0, -.24, .02), (.02, -.80, .02)]], .009), q); bt = Part(); bt.add("red", lathe([(0, 0), (.030, 0), (.030, .018), (.022, .028), (0, .031)], 28, .002)); control("klaxon_bridge", "Diving alarm", q @ T(0, .015, .092), bt, ((0, 0, .02), (.14, .16, .10)), slide=-.012, kind="button")
    # night sight for the torpedoes, on the front rail
    q = T(0, 7.30, -2.76); st = Part(); st.add(P, box(.10, .30, .12, .01), T(0, -.12, .06)); st.add("bronze", lathe([(.07, 0), (.07, .02), (.04, .03), (.04, .07), (0, .07)], 32, .002), T(0, .02, .06) @ up); put(st, q); sg = Part(); sg.add("bronze", box(.05, .035, .34, .006), T(0, .02, 0)); sg.add("black", extrude([(-.09, 0), (.09, 0), (.075, .05), (-.075, .05)], .008, .001, True), T(0, .035, -.14)); [sg.add("bright", cyl(.003, .10, 8, 0), T(x, .04, z) @ up) for x, z in ((0, .15), (0, -.14), (-.055, -.14), (.055, -.14))]; sg.add("bronze", box(.02, .05, .02, .002), T(0, .045, .15)); control("bridge_sight", "Torpedo night sight", q @ T(0, .09, .06), sg, ((0, .05, 0), (.30, .20, .42)), 60, -60, axis=(0, 1, 0), kind="wheel"); solid((0, 6.6, -2.76), (.2, 1.4, .3))
    # lookouts' big binoculars on pivots each side
    for s, n in ((-1, "port"), (1, "starboard")):
        x, z = s*.98, .52; add(P, lathe([(.07, 0), (.07, .02), (.032, .05), (.028, 1.18), (.045, 1.20), (.045, 1.26), (0, 1.26)], 28, .003), T(x, FLOOR, z) @ up); solid((x, FLOOR+.6, z), (.10, 1.2, .10)); g = Part(); g.add("steel", box(.09, .03, .06, .004), T(0, .03, 0)); g.add("black", box(.16, .05, .10, .012), T(0, .075, 0))
        for e in (-.040, .040): g.add("black", lathe([(0, -.17), (.020, -.17), (.024, -.14), (.022, -.10), (.034, -.06), (.036, .02), (.030, .05), (.040, .14), (.043, .19), (.038, .195), (.036, .185), (0, .180)], 28, .002), T(e*1.05, .085, 0) @ R("y", 180)); g.add("lens", dome(.036, .008, 24, 4), T(e*1.05, .085, -.186) @ R("y", 180)); g.add("rubber", torus(.021, .006, 22, 8), T(e*1.05, .085, .168))
        control("lookout_"+n, ("Port" if s < 0 else "Starboard")+" lookout's binoculars", T(x, FLOOR+1.27, z), g, ((0, .08, 0), (.26, .20, .46)), 180, -180, axis=(0, 1, 0), kind="wheel"); node("Stn_lookout_"+n, frame((s*.62, FLOOR, z-.02), (-s, 0, 0)), None, None, marker="station", eye_height=1.62)
    for n, x, z, d in (("bridge", 0, -1.30, (0, 0, 1)), ("bridge_sight", .42, -2.40, (.7, 0, .7))): node("Stn_"+n, frame((x, FLOOR, z), d), None, None, marker="station", eye_height=1.62)
    node("Climb_bridge", T(.70, FLOOR, 1.05), None, None, marker="climb")
    # signal lamp on its bracket, navigation lights, lifebuoy, canvas and line
    q = T(.86, 7.40, -1.55) @ R("y", -35); sl = Part(); sl.add("black", lathe([(0, -.13), (.06, -.13), (.10, -.03), (.105, .08), (.095, .085), (.09, .03), (0, .01)], 36, .003), T(0, .10, 0) @ R("y", 180)); sl.add("bright", dome(.088, .02, 30, 4), T(0, .10, -.015) @ R("y", 180)); [sl.add("black", box(.17, .010, .004, .001), T(0, .10+dy, -.082)) for dy in (-.05, -.025, 0, .025, .05)]; sl.add("steel", box(.05, .16, .04, .004), T(0, -.03, .02)); sl.add("wood_dark", cyl(.014, .11, 12), T(0, .10, .13)); control("signal_lamp", "Signal lamp", q, sl, ((0, .08, 0), (.26, .28, .32)), 150, -150, axis=(0, 1, 0), kind="lamp")
    for s, m in ((-1, "lens_red"), (1, "lens_green")): b = Part(); b.add(P, box(.05, .28, .34, .004), T(0, 0, 0)); b.add(P, box(.18, .015, .30, .003), T(s*.09, -.12, 0)); b.add("bronze", cyl(.05, .15, 24, .003, -.075), T(s*.10, 0, .04) @ up); b.add(m, cyl(.046, .09, 24, .003, -.045), T(s*.10, .0, .04) @ up @ S(1.12, 1.12, 1)); put(b, T(s*1.255, 6.72, -1.30))
    lb = Part(); lb.add("canvas", torus(.27, .055, 60, 14)); [lb.add("red_paint", torus(.27, .058, 14, 14, 26, a-13)) for a in (45, 135, 225, 315)]; [lb.add("rope", sweep([(.345*math.cos(t), .345*math.sin(t), .0) for t in np.radians(np.linspace(a, a+90, 10))], .006, 6)) for a in (0, 90, 180, 270)]; put(lb, T(1.10, 6.32, 2.02) @ R("y", -90) @ T(0, 0, .02))
    cv = Part(); cv.put(cloth(2.0, .52, 7, .018, "canvas", 191, .0)); [cv.add("rope", sweep([(x, .0, 0), (x+.02, .05, .02), (x+.03, .03, .04)], .004, 5)) for x in np.linspace(-.95, .95, 12)]; put(cv, T(-1.13, 6.50, 1.35) @ R("y", 90)); [put(Part().add("rope", torus(.12-.006*i, .009, 34, 8)), T(-.86, FLOOR+.012+.017*i, 2.86) @ up) for i in range(5)]
    b = Part(); b.add("wood", box(.40, .26, .20, .005)); b.add("wood_dark", box(.42, .03, .22, .004), T(0, .13, 0)); [b.add("rope", torus(.04, .007, 18, 6, 180), T(s*.205, .02, 0) @ R("y", 90)) for s in (-1, 1)]; put(b, T(.80, FLOOR+.13, 2.62) @ R("y", 80)); solid((.80, FLOOR+.14, 2.62), (.24, .28, .42)); RM.face("p_maker", .26, .072, T(0, FLOOR+1.86, .306)) 
    [put(pipe([(s*1.10, FLOOR, z), (s*1.10, FLOOR+.42, z)], .018, P)) for s in (-1, 1) for z in (-.6, -.5)]; put(cable_run([[(-1.14, FLOOR+.05, z+1.6), (-1.14, FLOOR+.30, z+.6), (-1.13, FLOOR+.62, z)] for z in (-1.02, -.98, -.94)], .008))
    for s in (-1, 1):       # rungs up the outside
        for x in (-.18, .18): add(P, sweep([(s*1.42, 3.6, 1.67+x), (s*1.36, 6.62, 1.67+x)], .014, 8))
        for y in np.arange(3.75, 6.6, .30): add(P, sweep([(s*(1.42-.02*(y-3.6)), y, 1.49), (s*(1.42-.02*(y-3.6)), y, 1.85)], .011, 8))
        add(P, box(.16, .03, .40, .003), T(s*1.30, 6.45, 1.67))


if __name__ == "__main__":
    walls(); floor(); hatch(); standards(); fittings(); RM.save(os.path.join(faces.HERE, "../bridge_mesh.glb"))
