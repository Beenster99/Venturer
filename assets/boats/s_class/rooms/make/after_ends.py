"""S-class after ends: the stokers' cots, the high-pressure air compressor, the after escape hatch and the steering gear, in one space that
narrows towards the stern. Its length and what machinery stands here are read from the builder's drawings; the arrangement is an estimate.
Run: python3 after_ends.py [--fast]"""
from borrow import *
import after_ends as X                   # the T-class script; this one is run, never imported

F, G, A = 16.9, 22.45, 24.6              # bulkhead, the frame where the steering gear begins, after end
RM = make("after_ends", F, A, stern, 117); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
HATCH = 18.35                            # the escape hatch


def structure():
    bare(RM); RM.bulkhead(F, 1, ((0, .64, 1.70, .06),), (-1.7, -1.1, -.6, .6, 1.1, 1.7), "white_used", below=.4); RM.bulkhead(A, -1, (), (-1.3, -.85, .85, 1.3), "white_used", below=.4); solid((0, 1, A), (4.4, 2.6, .12)); [solid((s*1.40, 1.2, F), (2.16, 2.6, .1)) for s in (-1, 1)]
    RM.plates(-.62, .62, F+.02, A-.02, "chequer", .62, .95); [add("lino", box(1.5, .02, G-F, .001), T(s*1.37, -.012, (F+G)/2)) for s in (-1, 1)]; [add("chequer", box(1.2, .012, A-G, .001), T(s*1.22, -.008, (G+A)/2)) for s in (-1, 1)]; RM.floor(); [solid((s*2.0, 1, (F+A)/2), (.6, 2.2, A-F)) for s in (-1, 1)]
    r = stern(G)-.03; a = np.linspace(math.radians(-10), math.radians(190), 60); add("white_worn", sweep([(r*math.cos(t), r*math.sin(t), G) for t in a], section=[(-.05, -.19), (.05, -.19), (.05, -.178), (.006, -.178), (.006, .03), (-.006, .03), (-.006, -.178), (-.05, -.178)], up=(0, 0, 1)))      # a deep web frame before the gear
    f = T(0, 0, F+.014); RM.face("p_f117", .10, .073, f @ T(0, 1.92, .004)); RM.phone("after_ends", f @ T(-.66, 1.36, 0)); RM.extinguisher("after_ends", T(-.50, .02, F+.12)); RM.dial(.16, "depth", f @ T(-.66, 1.64, 0), 90, "bronze"); put(junction_box(.2, .2, .09, "cream", (3, 1)), f @ T(-1.05, 1.52, 0)); RM.face("p_watch", .20, .057, f @ T(-1.05, 1.80, .004)); put(sheet(uv["n_rounds"], .19, .218, 15), f @ T(-1.04, 1.24, .004) @ R("x", 90)); put(switch_box(.15, .22, .09), f @ T(.70, 1.50, 0))


def cots():
    """Port side: the stokers' cots in three tiers, one of them unlaced and bare, over kit lockers."""
    for i, z in enumerate((18.30, 20.30)):
        L = 1.88; m = frame((-1.78+.03*i, 0, z), (1, 0, 0)); put(kitlocker(L-.04, .38, .56, 3), m @ T(0, 0, .36)); solid((-1.42, .9, z), (.70, 1.8, L))
        [put(cot(L-.04, .62, 90+i*3+j, ("blanket", "cloth_navy")[(i+j) % 2], (i, j) != (1, 1)), m @ T(0, y, .04)) for j, y in enumerate((.48, 1.02, 1.54))]; [add("white_worn", cyl(.020, 1.92, 14, .001), m @ T(q*(L/2-.01), 0, .68) @ R("x", -90)) for q in (-1, 1)]
        put(cloth(.30, .62, 4, .03, "cloth_green", 95+i, .05), m @ T(L/2-.25, 1.50, .68)) if i == 0 else put(rolled(1.0, "canvas"), m @ T(0, 1.12, .34))
    put(coat(71, "cloth_navy", .95), T(-1.06, 1.74, 21.42) @ R("y", 90)); put(coat(72, "cloth_oil", 1.0), T(-1.04, 1.72, 21.86) @ R("y", 78)); [put(stowed_kitbag(c, .85), T(-1.32, .05, z) @ R("z", a)) for c, z, a in (("canvas", 21.50, 4), ("blanket", 21.95, -5))]
    t = Part(); t.put(mess_table(1.05, .44, .72)); put(t, T(.0, 0, 0) @ T(1.02, 0, 21.55) @ R("y", 90)); hung(RM, 1.02, 21.55, .72, .44, 1.05); solid((1.12, .5, 21.55), (.60, .9, 1.05)); put(mug(), T(.96, .725, 21.30) @ R("x", -90)); put(crockery(0), T(1.08, .725, 21.62)); put(crockery(2), T(1.06, .725, 21.95)); put(sheet(uv["paper"], .28, .37, 7), T(.98, .728, 21.72) @ R("y", 80))


def compressor():
    """Starboard: the electric air compressor that fills the bottles which blow her to the surface. Two cranks, four stages, and copper coolers."""
    m = frame((1.42, 0, 19.35), (-1, 0, 0)); p = Part(); p.add("green_paint", box(1.55, .14, .62, .010), T(.10, .07, 0)); p.add("green_paint", box(.78, .46, .46, .02, .05), T(-.18, .37, 0)); p.add("steel", merge([bolt(.014, .014).moved(T(-.18+x*.33, .37+y*.17, .232)) for x in (-1, -.33, .33, 1) for y in (-1, 1)])); p.add("bright", sweep(fillet([(-.28, .37, .23), (-.28, .37, .27), (-.08, .37, .27), (-.08, .37, .23)], .02), .009, 8))
    for x in (-.36, 0):                # each barrel steps in, stage above stage
        p.add("green_paint", lathe([(.17, 0), (.17, .04), (.145, .05), (.145, .34), (.17, .35), (.17, .39), (.095, .40), (.095, .60), (.12, .61), (.12, .65), (0, .66)], 40, .004), T(x, .60, 0) @ R("x", -90)); p.add("steel", merge([ring(.146, .166, .006, 40).moved(T(x, .67+.028*i, 0) @ R("x", -90)) for i in range(10)])); p.add("steel", bolts(8, .150, .010, .014, .39), T(x, .60, 0) @ R("x", -90)); p.add("brass", cyl(.034, .06, 6, .003, .65), T(x, .60, 0) @ R("x", -90))
        p.add("copper", sweep([(x+.215*math.cos(t), .64+.022*t/math.pi*1.4, .215*math.sin(t)) for t in np.linspace(0, 14*math.pi, 170)], .011, 8)); p.add("copper", sweep(fillet([(x, 1.28, 0), (x, 1.40, 0), (x, 1.44, -.14), (x+.05, 1.44, -.40)], .06), .013, 9))
    p.add("bright", lathe([(.05, 0), (.10, 0), (.10, .02), (.20, .03), (.20, .02), (.255, .015), (.255, .085), (.20, .08), (.20, .06), (.10, .06), (.05, .07)], 56, .003), T(.26, .37, 0) @ R("y", 90)); g = main_motor(.21, .66); p.put(g, T(.40, .37, 0) @ R("y", 90) @ T(0, 0, .02), dict(engine="green_paint"))
    p.add("white_worn", box(.56, .34, .05, .006), T(.46, 1.16, -.12)); [p.add("steel", box(.03, .95, .03, .003), T(.46+q*.24, .66, -.14)) for q in (-1, 1)]; put(p, m); solid((1.40, .6, 19.30), (.66, 1.3, 1.6))
    for i, (x, d, n, a) in enumerate(((.29, .12, "g0", 20), (.46, .15, "g1", 60), (.63, .12, "g2", -30))): RM.dial(d, n, m @ T(x, 1.20, -.092), a, "bronze"); put(pipe([(x, 1.10, -.08), (x, 1.02, -.08), (x-.10, .96, -.10)], .006, "copper"), m)
    put(valve(.13, wheel="red_paint", stem=.07, s=.022), m @ T(-.62, 1.10, -.05)); put(pipe([(-.62, .12, -.05), (-.62, 1.70, -.05), (-.55, 1.86, -.10)], .020, "copper"), m)
    for i in range(3): put(Part().add("grey", lathe([(0, 0), (.09, .01), (.115, .06), (.115, 1.22), (.09, 1.28), (.03, 1.30), (.03, 1.38), (0, 1.38)], 28, .003), R("x", -90)), T(1.60, .08, 17.28+.27*i)); add("brass", cyl(.022, .05, 6, .002, 1.38), T(1.60, .08, 17.28+.27*i) @ R("x", -90))
    [add("steel", box(.02, .05, .86, .003), T(1.47, y, 17.55)) for y in (.40, 1.10)]; put(pipe([(1.60, 1.52, 17.28), (1.60, 1.58, 17.28), (1.60, 1.58, 17.82), (1.55, 1.70, 18.3)], .010, "copper")); solid((1.62, .8, 17.55), (.40, 1.6, .9))
    tb = Part(); tb.add("grey", box(.46, .22, .24, .005), T(0, .11, 0)); tb.add("grey", box(.47, .02, .25, .003), T(0, .225, 0)); tb.add("bright", sweep([(-.10, .24, 0), (-.10, .27, 0), (.10, .27, 0), (.10, .24, 0)], .006, 7)); put(tb, T(1.02, 0, 20.62) @ R("y", 78)); [put(Part().add("bright", extrude([(-.010, 0), (.010, 0), (.012, .22), (.026, .25), (.022, .29), (.008, .27), (-.008, .27), (-.022, .29), (-.026, .25), (-.012, .22)], .008, .002), R("x", -90)), T(.98+.05*i, .238, 20.50+.08*i) @ R("y", 60+30*i)) for i in range(2)]


def stores():
    """Starboard, between the compressor and the table: an iron rack of oil cans, tins, a coil of rope and the spare hand lamps."""
    m = frame((1.80, 0, 20.72), (-1, 0, 0)); W = .74; p = Part(); [p.add("steel", box(.025, 1.52, .025, .002), T(q*W/2, .76, z)) for q in (-1, 1) for z in (.02, .34)]
    for y in (.10, .52, .92, 1.30): p.add("grey", box(W+.02, .018, .36, .003), T(0, y, .18)); p.add("steel", box(W+.02, .035, .008, .002), T(0, y+.055, .355))
    def tin(x, y, z, r, h, c, band=None):
        p.add(c, lathe([(0, 0), (r, 0), (r, h), (r-.006, h+.004), (r-.008, h-.004), (0, h-.004)], 32, .002), T(x, y+.009, z) @ R("x", -90))
        if band: p.add(band, lathe([(r+.0008, h*.25), (r+.0008, h*.72)], 32, 0), T(x, y+.009, z) @ R("x", -90))
    for x, z, r, h, c, b in ((-.27, .18, .085, .24, "red_paint", None), (-.07, .20, .085, .24, "green_paint", None), (.12, .16, .080, .20, "steel", "canvas"), (.29, .20, .070, .17, "steel", "red_paint")): tin(x, .52, z, r, h, c, b)
    for i in range(6): tin(-.29+.105*(i % 4), .92 if i < 4 else 1.039, .20, .048, .11, "bright", ("canvas", "blue_grey", "red_paint")[i % 3])
    for i in range(3): p.put(can(), T(.17+.085*i, .929, .16+.05*(i % 2)) @ R("y", 40*i-50))
    [p.add("rope", torus(.13-.006*(k % 2), .013, 40, 8), T(-.20, 1.322+.024*k, .19) @ R("x", 90)) for k in range(5)]; [p.put(rolled(.34, c), T(.18, 1.375, z)) for c, z in (("canvas", .12), ("cloth_oil", .26))]
    p.add("teak", box(.62, .26, .28, .005), T(0, .24, .19)); [p.add("rope", torus(.045, .008, 20, 8), T(q*.20, .27, .335) @ R("x", 20)) for q in (-1, 1)]; put(p, m); solid((1.62, .76, 20.72), (.38, 1.55, .78))
    [put(handwheel(d, 5, c), frame((1.985, y, z), (-1, -.25, 0))) for d, c, y, z in ((.20, "steel", 1.20, 21.35), (.16, "red_paint", .98, 21.55))]        # spare wheels hung on the frames


def can():
    """A long-spouted oil can."""
    p = Part(); p.add("copper", lathe([(0, 0), (.036, 0), (.038, .05), (.012, .085), (.008, .10), (0, .10)], 24, .002), R("x", -90)); p.add("copper", sweep([(0, .09, 0), (.01, .15, 0), (.05, .22, 0)], .0045, 8)); return p


def escape():
    """The after escape hatch: a steel trunk in the crown with its canvas skirt lashed up, a ladder clipped beside it, and breathing sets."""
    z = HATCH; m = T(0, 0, z) @ R("x", -90); r = .37; p = Part(); g = lathe([(r, 1.98), (r, 2.27)], 56, 0); g.n *= -1; p.add("white_worn", g, m); p.add("white_worn", lathe([(r+.09, 2.24), (r+.09, 2.02), (r+.012, 1.98), (r, 1.98)], 56, .004), m); p.add("steel", bolts(20, r+.05, .010, .012, -2.0), T(0, 0, z) @ R("x", 90)); p.add("white_worn", lathe([(0, 0), (r-.02, 0), (r-.03, .03), (.12, .07), (0, .075)], 48, .004), T(0, 2.22, z) @ R("x", 90)); p.put(handwheel(.30, 4, "bright", "brass"), T(0, 2.10, z) @ R("x", 90)); put(p)
    k = Part(); a = np.linspace(0, 2*math.pi, 91); k.add("canvas", sweep([((r+.045+.012*math.sin(9*t))*math.cos(t), 1.93+.010*math.sin(13*t), (r+.045+.012*math.sin(9*t))*math.sin(t)) for t in a], .046, 12, radii=[.046+.008*math.sin(17*t) for t in a])); [k.add("rope", torus(.054, .005, 18, 6), T((r+.045)*math.cos(t), 1.93, (r+.045)*math.sin(t)) @ R("y", -math.degrees(t))) for t in np.arange(8)*math.pi/4+.2]; put(k, T(0, 0, z))
    put(ladder(1.70, .30, 6), frame((-.985, .10, 18.38), (1, 0, 0), (0, 1, 0)))
    w = T(0, 0, F+.014); q = Part(); q.add("orange_wood", box(.62, .52, .20, .004), T(0, 0, .10)); [q.add("wood_dark", box(.28, .22, .02, .003), T(a*.15, b*.125, .20)) for a in (-1, 1) for b in (-1, 1)]; [q.add("cloth_oil", box(.20, .10, .03, .008, .02), T(a*.15, b*.125, .215)) for a in (-1, 1) for b in (-1, 1)]; put(q, w @ T(1.18, 1.20, 0)); RM.face("p_dsea", .20, .057, w @ T(1.18, 1.52, .06))


def gear():
    borrow(X, RM, z=-7.60, paint=dict(cream="green_paint", bright="bright")); X.steering()


def overhead():
    for a, b in ((F+.04, A-.10),): RM.longs((26, 48), 1.0, z1=b); RM.looms((-14,), 9, HATCH+.6)
    for z, y, r, v in ((19.6, 1.94, .030, ((-.42, .14),)), (21.1, 1.90, .026, ((.36, .13),)), (22.9, 1.78, .034, ((.30, .14), (-.34, .12)))): RM.cross_pipe(z, -1.0, 1.0, y, r, "white_worn", valves=v)
    RM.droppers(4, z0=22.6, ys=(1.52, 1.62), xs=(.58, .78))
    RM.lamp("door", T(.50, 1.98, 17.42) @ R("x", 90), False, .55, 2.6, True); RM.lamp("cots", T(-.12, 1.94, 19.15) @ R("x", 90), True, .90, 3.4, True); RM.lamp("mess", T(.24, 1.90, 21.4) @ R("x", 90), True, .80, 3.0, True); RM.lamp("gear", T(-.12, 1.72, 23.75) @ R("x", 90), True, .85, 2.8, True); [RM.lamp(f"night{i}", T(x, 1.98-.1*i, z) @ R("x", 90), False, .85, 2.8, True, "red", .8) for i, (x, z) in enumerate(((.30, 19.55), (.05, 22.3)))]


if __name__ == "__main__": structure(); cots(); compressor(); stores(); escape(); gear(); overhead(); save(RM)
