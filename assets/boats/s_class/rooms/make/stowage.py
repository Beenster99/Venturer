"""S-class torpedo room and tube space: six tubes in two columns of three, six spare torpedoes three high on each side, and the seamen's
hammocks slung over them. Bulkheads, tubes and torpedoes are measured from the builder's drawings to about 0.4 m; valves, tackle and
everything the men own are an estimate. Run: python3 stowage.py [--fast]"""
from borrow import *

BOW, B, A = -23.3, -20.6, -13.2        # behind the tube rear doors, tube space bulkhead, after bulkhead
FACE = BOW+.35                         # the tube rear doors
RM = make("stowage", BOW, A, bow, 25); uv = RM.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
ROWS = (1.67, 1.01, .35)               # heights of the tubes
DOORS = tuple((x, .62, 1.94, .04) for x in (-.46, .46))      # in line with the tubes and as tall as all three, so that torpedoes pass through
RACK = ((.70, 1.33), (.06, 1.36), (-.58, 1.28))       # (height, distance from the middle) of the spare torpedoes
SHELF = 1.05


def structure():
    bare(RM, ((-125, -66, "grey"), (-66, 66, "white_worn"), (66, 125, "grey"))); RM.bulkhead(B, 1, DOORS, (-1.8, -1.3, 0, 1.3, 1.8), "white_used", below=1.2, back=True); RM.bulkhead(BOW+.1, 1, (), (), "white_used", below=1.5, back=True)
    RM.bulkhead(A, -1, ((PASS, .64, 1.74, .06),), (-1.75, -1.2, -.55, 1.1, 1.6), "white_used", below=1.0); RM.door_leaf(PASS, A-.03, -1, .64, 1.74, .06, 1, 96, "white_used", "stowage_messes", "Door to the seamen's mess")
    for x, w, h, sill in DOORS: s = -1 if x < 0 else 1; RM.door_leaf(x, B-.05, -1, w, h, sill, s, 100, "white_worn", "tube_space_stowage", "Tube space doors", "_port" if s < 0 else "_starboard")      # one order works the pair
    RM.plates(-.86, .86, B+.03, A-.02, "chequer", .86, 1.04); RM.plates(-.92, .92, BOW+.40, B-.03, "chequer", .6, .66); RM.floor()
    for s in (-1, 1):
        add("steel", box(.03, .07, A-B, .004), T(s*.885, -.025, (A+B)/2)); add("dark", box(1.2, .01, A-B, .001), T(s*1.40, -1.02, (A+B)/2)); solid((s*1.58, 1, (A+B)/2), (1.26, 2.3, A-B)); solid((s*1.62, 1, (BOW+B)/2), (1.3, 2.3, B-BOW)); solid((s*1.53, 1.2, B), (1.52, 2.6, .1))
    solid((0, 1, FACE-.12), (3, 2.4, .5)); solid((-1.10, 1.2, A), (2.36, 2.6, .1)); solid((1.55, 1.2, A), (1.64, 2.6, .1)); solid((0, 2.25, B), (1.6, .5, .1)); solid((0, 1.2, B), (.26, 2.6, .1))


def tubes():
    for c, x in enumerate((-.46, .46)):
        s = -1 if c == 0 else 1
        for r, y in enumerate(ROWS):
            i = 2*r+c+1; m = T(x, y, FACE); put(tube_mouth(stacked=True), m, dict(cream="white_worn")); d = tube_door(); d.put(plate(uv[f"n{i}"], .075, .075), T(.409, -s*.15, .163) @ R("x", s*14) @ R("z", 0 if c == 0 else 180))
            dm = m @ T(s*.409, 0, 0) @ (I4 if c == 0 else R("z", 180))      # each hinges outboard, so that a pair can stand open at once
            control(f"tube_door_{i}", f"Tube {i} rear door", dm, d, ((.409, 0, .12), (.62, .62, .22)), 0, -104, axis=(0, 1, 0), kind="door")
            vm = T(s*.93, y+.08, FACE+.24) @ R("y", -s*50); put(valve(.09, stem=.045, s=.018, with_wheel=False), vm); control(f"tube_drain_{i}", f"Tube {i} drain", vm @ T(0, 0, .083), handwheel(.10, 4, "red_paint", "brass"), ((0, 0, .01), (.12, .12, .08)), 0, -360, kind="valve")
            RM.dial(.115, ("g0", "g1", "g2", "g3", "g0", "g1")[i-1], T(s*.98, y+.27, FACE+.30) @ R("y", -s*50), 50-35*i, "bronze")
            q = T(s*.055, y+.30, FACE+.10); p = Part(); p.add("bronze", ring(.046, .058, .016, 32)); p.add("dials", disc(.048, .006, 36, uv[f"cap{i}"])); p.add("needle_dark", extrude([(-.004, -.012), (.004, -.012), (.0015, .036), (-.0015, .036)], .003, .0005), T(0, 0, .007)); put(p, q)
        put(pipe([(s*.93, -.1, FACE+.20), (s*.93, 1.86, FACE+.20)], .021, "copper"))
        # the firing gear: a brass tube-firing lever for each column stands in a quadrant between them
    pl = Part(); pl.add("bronze", box(.10, 1.9, .05, .006), T(0, .95, FACE+.06)); [pl.add("bronze", box(.96, .04, .03, .004), T(0, y+.33, FACE+.05)) for y in ROWS]; put(pl)
    for s in (-1, 1):
        RM.long_pipe([(s*1.10, 1.62, z) for z in (BOW+.2, B-.05)], .050, "white_worn", None); RM.long_pipe([(s*1.24, 1.40, z) for z in (BOW+.2, B-.05)], .028, "copper", None); RM.long_pipe([(s*1.30, .72, z) for z in (BOW+.2, B-.05)], .085, "white_worn", None)
        for k, z in enumerate(np.arange(FACE+.66, B-.25, .40)):
            put(valve((.16, .12, .14, .12)[k % 4], wheel=("steel", "red_paint", "black", "brass")[(k+(s > 0)) % 4], stem=.08), frame((s*1.15, 1.02+.24*(k % 2), z), (-s, 0, .25))); put(pipe([(s*1.2, -.1, z+.1), (s*1.2, 1.35, z+.1), (s*1.02, 1.76, z+.1)], .014, ("white_worn", "copper", "red_paint")[k % 3])); RM.dial(.11, ("g1", "g3", "g0")[k % 3], frame((s*1.06, 1.50, z+.16), (-s, -.2, .4)), 60*k-70)
        for k in range(2): put(Part().add("grey", lathe([(0, 0), (.09, .01), (.115, .06), (.115, 1.02), (.09, 1.08), (.03, 1.10), (.03, 1.16), (0, 1.16)], 28, .003), R("x", -90)), T(s*1.42, -.35, B-.36-.30*k))
    RM.cross_pipe(B-.50, -1.1, 1.1, 2.02, .034, "white_worn", valves=((0, .14),)); RM.cross_pipe(B-1.15, -1.1, 1.1, 2.03, .046, "white_worn", valves=((0, .17),)); RM.cross_pipe(FACE+.50, -1.0, 1.0, 1.99, .026, "copper")
    RM.leak("tube_space_1", "Weeping flange, port side", frame((-.92, 1.64, B-.95), (1, -.1, 0)), .12); RM.leak("tube_space_2", "Weeping flange, starboard side", frame((.92, 1.64, B-.95), (-1, -.1, 0)), .12); RM.extinguisher("tube_space", T(-.78, .02, B-.16) @ R("y", 180)); RM.phone("tube_space", T(.80, 1.30, B-.03) @ R("y", 180))
    RM.lamp("tubes", T(.02, 1.92, B-.82) @ R("x", 90), True, .85, 3.0, True); RM.lamp("tubes_red", T(.0, 1.97, B-.28) @ R("x", 90), False, .5, 2.2, False, "red", .8)


def bulkhead_fittings():
    m = T(0, 0, B+.014)
    for x, y, d, w in ((-1.0, 1.88, .20, "red_paint"), (1.0, 1.88, .20, "steel"), (-1.14, 1.62, .15, "black"), (1.14, 1.64, .15, "brass"), (0, 2.12, .16, "black")): put(valve(d, wheel=w, stem=.09, s=.030), m @ T(x, y, .08)); put(pipe([(x-.34, y, .07), (x+.34, y, .07)] if x == 0 else [(x, y-.18, .05), (x, y+.16, .05)], .023, "white_worn"), m)
    for x, y, n, a in ((-1.02, 1.34, "g1", 30), (1.02, 1.34, "g3", 70), (-1.22, 1.34, "g0", -20), (1.22, 1.34, "g2", 0)): RM.dial(.15, n, m @ T(x, y, .004), a, "bronze"); put(pipe([(x, y-.08, .02), (x, SHELF+.1, .02), (x*1.08, SHELF, .03)], .007, "copper"), m)
    RM.face("p_f25", .10, .073, m @ T(-.06, 1.80, .10)); put(voice_pipe([(.08, 2.05, .05), (.08, 1.66, .05), (.07, 1.55, .13)], .018, .05), m)
    m = T(0, 0, A-.014) @ R("y", 180); RM.phone("stowage", m @ T(.20, 1.36, 0)); RM.dial(.17, "depth", m @ T(.20, 1.66, 0), 95); RM.face("p_mess", .20, .057, m @ T(-.40, 1.92, .004)); RM.face("n_load", .19, .253, m @ T(.48, 1.52, .004)); RM.extinguisher("stowage", m @ T(.14, .40, .08)); put(junction_box(.2, .22, .1, "cream", (3, 1)), m @ T(-1.20, 1.45, 0))
    put(coat(31, "cloth_oil", .95), m @ T(.90, 1.70, .06)); put(coat(32, "cloth_navy", .9), m @ T(1.22, 1.66, .06))


def torpedoes():
    """Three a side, the lowest half under the deck plates; pipe rails and hooped straps hold them, and a boarded shelf lies on top."""
    zc = (A+B)/2-.05; zs = [zc+q for q in (-2.55, -.85, .85, 2.55)]
    for s in (-1, 1):
        for tier, (y, x) in enumerate(RACK):
            straps = Part()
            for z in zs:
                a = np.radians(np.arange(180, 361, 12)); r = .284; add("grey", sweep([(s*x+r*math.cos(q), y+r*math.sin(q), z) for q in a], section=[(-.045, -.008), (.045, -.008), (.045, .008), (-.045, .008)], up=(0, 0, 1)))
                if tier < 2: b = np.radians(np.arange(0, 181, 12)); r = .273; straps.add("bronze", sweep([(r*math.cos(q), r*math.sin(q), z-zc+.09) for q in b], section=[(-.022, -.002), (.022, -.002), (.022, .002), (-.022, .002)], up=(0, 0, 1))); straps.put(shackle_chain((-s*.275, .02, z-zc+.09), (-s*.30, -.20, z-zc+.09), .011, .0028))
            RM.spare(2*tier+(1 if s > 0 else 2), s*x, y, zc, 25*s+y*60, straps, node)
        for z in zs:                   # a pipe stanchion by each cradle
            put(Part().add("white_worn", cyl(.026, 2.36, 16, .001), R("x", -90)), T(s*.945, -.95, z-.08)); [put(clip(.026), frame((s*.945, y, z-.08), (0, 1, 0), (s, 0, 0))) for y in (.38, SHELF-.10)]
            [add("steel", box(.44, .05, .05, .004), T(s*1.14, y-.33, z-.08)) for y, _ in RACK[:2]]; add("steel", box(.80, .05, .05, .004), T(s*1.36, SHELF-.04, z-.08))
        add("teak", box(.36, .026, A-B-.35, .004), T(s*1.17, SHELF, (A+B)/2)); add("teak", box(.36, .026, A-B-.35, .004), T(s*1.545, SHELF, (A+B)/2)); add("wood_dark", box(.024, .10, A-B-.35, .004), T(s*.985, SHELF+.035, (A+B)/2))


def living():
    """What twenty men keep in here: hammocks, ditty boxes, boots, washing, and a bench for the torpedoes' upkeep."""
    for s, z, k in ((-1, -19.15, 1), (1, -18.70, 0), (-1, -16.70, 0), (1, -16.15, 2), (-1, -14.45, 0)):
        x = 1.02; m = T(s*x, 1.76, z) @ R("y", 90); put(hammock(1.62, 20+k+int(-z), k > 0), m) if k or s > 0 else put(rolled(1.35), T(s*1.30, SHELF+.12, z) @ R("y", 90))
        if k or s > 0: [add("steel", sweep([(s*x, 2.04, z+q), (s*x, 1.93, z+q), (s*(x-.02), 1.92, z+q*.985)], .007, 7)) for q in (-1.18, 1.18)]
    for i, (s, z, w) in enumerate(((-1, -17.95, .5), (1, -17.35, .42), (1, -14.75, .5), (-1, -15.45, .42), (1, -19.95, .40), (-1, -20.1, .40))):      # ditty boxes and small cases on the shelf
        k = Part(); k.add(("teak", "orange_wood", "book_blue", "leather", "grey", "teak")[i], box(w, .19, .28, .006), T(0, .095, 0)); k.add("wood_dark" if i != 2 else "leather", box(w+.006, .012, .286, .002), T(0, .145, 0)); [k.add("brass", box(.03, .04, .006, .001), T(q*w*.3, .145, .143)) for q in (-1, 1)]; k.add("leather", sweep(fillet([(-.05, .10, .142), (-.05, .10, .165), (.05, .10, .165), (.05, .10, .142)], .012), .006, 7)); put(k, T(s*1.20, SHELF+.015, z) @ R("y", -90*s+RM.rnd.normal(0, 6)))
    [put(stowed_kitbag(c, .85), T(s*1.30, SHELF+.10, z) @ R("z", 90) @ R("x", a)) for s, z, c, a in ((-1, -18.15, "canvas", 80), (1, -13.95, "cloth_navy", 95))]
    for s, z in ((-1, -19.6), (-1, -19.42), (1, -15.35)):        # sea boots stood in the gangway's edge
        for q in (0, .11): b = Part(); b.add("rubber", lathe([(0, 0), (.048, 0), (.050, .05), (.046, .14), (.058, .33), (.062, .335), (.054, .33), (.040, .12), (0, .10)], 22, .002), R("x", -90)); b.add("rubber", box(.085, .062, .19, .02, .035), T(0, .031, .075)); put(b, T(s*.84, 0, z+q) @ R("y", -s*78))
    # rail down the middle of the deckhead, with a trolley and chain tackle
    y = R0-.25; sec = [(-.045, -.055), (.045, -.055), (.045, -.043), (.006, -.043), (.006, .043), (.045, .043), (.045, .055), (-.045, .055), (-.045, .043), (-.006, .043), (-.006, -.043), (-.045, -.043)]
    for s in (-1, 1):
        for a, b in zip(np.linspace(B+.12, A-.30, 6)[:-1], np.linspace(B+.12, A-.30, 6)[1:]): add("steel", sweep([(s*.36, y-.02, a), (s*.36, y-.02, b)], section=sec, up=(0, 1, 0)))
        for z0 in np.arange(B+.4, A-.4, .98): add("steel", box(.08, .16, .05, .004), T(s*.36, y+.09, z0)); add("steel", bolts(2, .02, .008, .006), T(s*.36, y+.08, z0+.025))
    tr = T(.36, y-.09, -18.4); control("reload_tackle", "Torpedo loading tackle", tr @ R("y", 70), hoist_block("black"), ((0, -.40, 0), (.30, .95, .30)), 0, 0, kind="tool"); hk = shackle_chain((0, -.17, 0), (0, -.62, .02), .016, .004); hk.add("steel", torus(.035, .009, 20, 8, 270, 100), T(0, -.68, .02)); node("Tackle_hook", tr, None, hk, alone=1, rail=[.36, y-.075, A-.30, .36, y-.075, B+.12]); [put(Part().add("bronze", box(.014, .13, .16, .003), T(q*.055, .06, 0)), tr) for q in (-1, 1)]
    put(hoist_block("black"), T(-.36, y-.09, -13.62) @ R("y", 60)); put(shackle_chain((-.39, y-.31, -13.62), (-.41, y-.80, -13.62), .014, .0032))
    # work bench folded down over the port shelf by the after bulkhead, with a vice and a gyroscope in its box
    b = T(-1.02, 0, -13.78); k = Part(); k.add("teak", box(.50, .045, .92, .004), T(0, .93, 0)); [k.add("steel", box(.04, .90, .04, .003), T(.20, .46, q*.42)) for q in (-1, 1)]; k.add("grey", box(.44, .30, .84, .005), T(-.02, .74, 0)); [k.add("brass", box(.012, .02, .08, .002), T(.206, .78, q)) for q in (-.22, .22)]
    k.add("green_paint", box(.12, .09, .10, .012, .02), T(.10, 1.00, -.30)); k.add("bright", box(.03, .07, .15, .003), T(.12, 1.06, -.30)); k.add("bright", box(.03, .07, .15, .003), T(.18, 1.06, -.30)); k.add("bright", cyl(.009, .16, 12, .001, -.08), T(.24, 1.02, -.30)); k.add("bright", cyl(.013, .12, 12), T(.15, 1.02, -.30) @ R("y", 90))
    k.add("orange_wood", box(.24, .10, .24, .004), T(.02, 1.005, .22)); k.add("brass", torus(.075, .010, 36, 10), T(.02, 1.10, .22) @ R("x", 62)); k.add("bright", lathe([(0, -.022), (.05, -.022), (.058, 0), (.05, .022), (0, .022)], 36, .002), T(.02, 1.10, .22) @ R("y", 90)); put(k, b); solid((-1.02, .5, -13.78), (.5, 1.0, .92))
    for i in range(6): put(Part().add("rope", torus(.13-.003*i, .011, 32, 8), R("x", 90)), T(.62, .015+i*.021, A-.50))
    bk = Part(); bk.add("steel", lathe([(0, 0), (.10, 0), (.13, .24), (.137, .245), (.128, .243), (.098, .008), (0, .008)], 28, .001), R("x", -90)); bk.add("steel", sweep([(.13*math.cos(a), .24+.12*math.sin(a), .03) for a in np.linspace(0, math.pi, 14)], .003, 6)); put(bk, T(-.88, 0, -16.4))
    add("rope", sweep([(-.82, 1.92, -17.5), (-.84, 1.87, -16.0), (-.82, 1.92, -14.5)], .004, 6)); [put(cloth(w, h, 3, .02, c, 90+i, .1), T(-.84, 1.88, z0) @ R("y", 88)) for i, (z0, w, h, c) in enumerate(((-16.6, .34, .40, "canvas"), (-15.9, .26, .30, "cloth_navy"), (-15.4, .30, .44, "cloth")))]


def overhead():
    RM.longs((28, 52), .9, z0=B+.03); RM.looms((-3,), 9, B+.1); RM.cross_pipe(-19.7, -1.05, 1.05, 2.01, .034, "white_worn", valves=((0, .16),)); RM.cross_pipe(-17.2, -1.05, 1.05, 2.02, .026, valves=((.08, .13),)); RM.cross_pipe(-14.3, -1.05, 1.05, 2.01, .034, "white_worn", valves=((-.08, .15),)); RM.droppers(5, B+.5, A-.5, ys=(1.74, 1.84), xs=(.88, .98)); RM.boxes(2, y=(1.35, 1.55), z0=B+.5, z1=A-.6, out=.17)
    m = RM.over(0, -15.55, .10); h = Part(); h.add("white_worn", lathe([(.36, -.06), (.44, -.06), (.44, .02), (.36, .03)], 48, .004)); h.add("white_worn", lathe([(0, -.10), (.36, -.10), (.36, -.02), (.30, .03), (0, .05)], 48, .004)); h.add("steel", bolts(16, .40, .012, .012, .02)); h.put(handwheel(.26, 4, "bright", "brass"), T(0, 0, .12)); put(h, m)      # loading hatch in the crown
    RM.leak("stowage_1", "Weeping flange, port side", frame((-1.0, 1.60, -17.9), (1, .1, 0)), .13); RM.leak("stowage_2", "Weeping flange, starboard side", frame((1.0, 1.62, -15.0), (-1, .1, 0)), .13)
    RM.lamp("front", T(-.05, 1.96, -19.55) @ R("x", 90), True, .80, 3.4, True); RM.lamp("middle", T(.06, 1.96, -17.0) @ R("x", 90), True, .85, 3.6, True); RM.lamp("after", T(-.05, 1.96, -14.35) @ R("x", 90), True, .80, 3.4, True)
    RM.lamp("shelf_p", RM.over(-58, -17.1, .22), False, .36, 1.8, False); RM.lamp("shelf_s", RM.over(58, -14.6, .22), False, .36, 1.8, False)
    for i, z in enumerate((-18.6, -14.9)): RM.lamp(f"night{i}", T(.10-.2*i, 1.98, z) @ R("x", 90), False, .95, 3.0, True, "red", .8)


if __name__ == "__main__":
    structure(); tubes(); bulkhead_fittings(); torpedoes(); living(); overhead(); save(RM)
