"""U-class torpedo room and tube space: four tubes, four spare torpedoes, and the seamen who live on top of them. Bulkheads and torpedoes
are measured from a published side view; the rest is an estimate. Run: python3 stowage.py [--fast]"""
from borrow import *

BOW, B, A = -20.75, -18.8, -11.1       # behind the tube rear doors, tube space bulkhead, after bulkhead
FACE = BOW+.35                         # the tube rear doors
DOORS = tuple((x, .62, 1.52, .18) for x in (-.45, .45))      # in line with the tubes, so that torpedoes pass through
RM = make("stowage", BOW, A, lambda z: R0-max(0, -17.5-z)*.055, 25); uv = RM.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
OFF = 0.0                              # how far along another class has moved this room


def structure():
    RM.shell(); RM.bulkhead(B, 1, DOORS, (-1.75, -1.25, 0, 1.25, 1.75), below=1.1, back=True); RM.bulkhead(BOW+.1, 1, (), (), below=1.4, back=True)
    RM.bulkhead(A, -1, ((.40, .66, 1.74, .06),), (-1.75, -1.2, -.55, 1.1, 1.6), below=.4); RM.door_leaf(.40, A-.03, -1, .66, 1.74, .06, 1, 96, to="stowage_messes", title="Door to the crew space")
    for x, w, h, sill in DOORS: s = -1 if x < 0 else 1; RM.door_leaf(x, B-.05, -1, w, h, sill, s, 112, to="tube_space_stowage", title="Tube space doors", tag="_port" if s < 0 else "_starboard")      # one order works the pair
    RM.plates(-.86, .86, B+.03, A-.02, "chequer", .86, .96); RM.plates(-.92, .92, BOW+.40, B-.03, "deck_steel", .6, .7); RM.floor()
    for s in (-1, 1):
        add("steel", box(.03, .06, A-B, .004), T(s*.88, -.02, (A+B)/2)); add("dark", box(1.3, .01, A-B, .001), T(s*1.60, -.34, (A+B)/2)); solid((s*1.56, 1, (A+B)/2), (1.26, 2.3, A-B)); solid((s*1.62, 1, (BOW+B)/2), (1.3, 2.3, B-BOW)); solid((s*1.53, 1.2, B), (1.52, 2.6, .1))
    solid((0, 1, FACE-.12), (3, 2.4, .5)); solid((-1.10, 1.2, A), (2.34, 2.6, .1)); solid((1.55, 1.2, A), (1.64, 2.6, .1)); solid((0, 1.97, B), (1.6, .5, .1)); solid((0, 1.2, B), (.26, 2.6, .1))


def tubes():
    for c, x in enumerate((-.45, .45)):
        for r, y in enumerate((1.28, .50)):
            i = 2*r+c+1; m = T(x, y, FACE); put(tube_mouth(), m); d = tube_door(); s = -1 if c == 0 else 1; d.put(plate(uv[f"n{i}"], .075, .075), T(.409, -s*.15, .163) @ R("x", s*14) @ R("z", 0 if c == 0 else 180))
            dm = m @ T(s*.409, 0, 0) @ (I4 if c == 0 else R("z", 180))      # each hinges on its outboard side, so that both of a pair stand open at once
            control(f"tube_door_{i}", f"Tube {i} rear door", dm, d, ((.409, 0, .12), (.66, .66, .22)), 0, -104, axis=(0, 1, 0), kind="door")
            vm = T(s*.93, y+.10, FACE+.22) @ R("y", -s*50); put(valve(.09, stem=.045, s=.018, with_wheel=False), vm); control(f"tube_drain_{i}", f"Tube {i} drain", vm @ T(0, 0, .083), handwheel(.10, 4, "brass", "black"), ((0, 0, .01), (.12, .12, .08)), 0, -360, kind="valve")
            put(pipe([(s*.93, y-.40, FACE+.20), (s*.93, y+.42, FACE+.20)], .020, "copper")); g = T(s*.96, y+.42, FACE+.30) @ R("y", -s*50); RM.dial(.13, ("g0", "g1", "g2", "g3")[i-1], g, 50-35*i)
            q = T(x, y+.445, FACE+.02); p = Part(); p.add("brass", ring(.050, .060, .014, 32)); p.add("dials", disc(.052, .006, 36, uv[f"cap{i}"])); p.add("needle_dark", extrude([(-.004, -.012), (.004, -.012), (.0015, .038), (-.0015, .038)], .003, .0005), T(0, 0, .007)); put(p, q)
    for s in (-1, 1):
        RM.long_pipe([(s*1.10, 1.55, z) for z in (BOW+.2, B-.05)], .045, "cream", None); RM.long_pipe([(s*1.22, 1.35, z) for z in (BOW+.2, B-.05)], .026, "copper", None)
        for k, z in enumerate((FACE+.62, FACE+1.05)): put(valve(.15 if k else .12, wheel=("red_paint", "steel")[k], stem=.08), frame((s*1.12, 1.08+.18*k, z), (-s, 0, .25))); put(pipe([(s*1.2, .1, z+.1), (s*1.2, 1.3, z+.1), (s*1.0, 1.72, z+.1)], .014, "cream" if k else "red_paint"))
        put(Part().add("grey", lathe([(0, 0), (.08, .01), (.10, .05), (.10, .95), (.08, 1.0), (0, 1.01)], 28, .003)), T(s*1.30, .22, FACE+.10))
    put(Part().add("dark", box(.10, .012, .9, .002)), T(0, .012, B-.6)); RM.cross_pipe(B-.45, -1.1, 1.1, 1.86, .034, valves=((-.42, .14), (.42, .14))); RM.cross_pipe(FACE+.35, -1.0, 1.0, 1.92, .045)
    RM.leak("tube_space_1", "Weeping flange, port side", frame((-.92, 1.62, B-.75), (1, -.1, 0)), .12); RM.leak("tube_space_2", "Weeping flange, starboard side", frame((.92, 1.62, B-.75), (-1, -.1, 0)), .12); RM.extinguisher("tube_space", T(-.78, .02, B-.16) @ R("y", 180)); RM.phone("tube_space", T(.80, 1.36, B-.03) @ R("y", 180))
    RM.lamp("tubes", T(0, 1.86, B-.62) @ R("x", 90), False, .9, 2.8, True); RM.lamp("tubes_red", T(.30, 1.90, B-.25) @ R("x", 90), False, .5, 2.2, False, "red", .8)


def bulkhead_fittings():
    m = T(0, 0, B+.014)
    for x, y, d, w in ((-.96, 1.72, .17, "red_paint"), (.96, 1.74, .17, "steel"), (-1.12, 1.30, .14, "black"), (1.12, 1.32, .14, "brass"), (1.42, .95, .14, "steel")): put(valve(d, wheel=w, stem=.09, s=.028), m @ T(x, y, .08)); put(pipe([(x, y-.9, .05), (x, y-.05, .07)], .020, "cream"), m)
    for x, y, n, a in ((-.55, 1.92, "g1", 30), (-.34, 2.0, "g0", -20), (.36, 2.0, "g3", 70), (.57, 1.92, "g2", 0)): RM.dial(.15, n, m @ T(x, y, .004), a, "black")
    RM.face("p_f25", .10, .073, m @ T(0, 1.96, .004)); RM.face("n_load", .20, .267, m @ T(0, 1.32, .09)); put(voice_pipe([(1.26, 1.80, .05), (1.26, 1.62, .05), (1.24, 1.52, .13)], .018, .05), m)
    m = T(0, 0, A-.014) @ R("y", 180); RM.phone("stowage", m @ T(.18, 1.36, 0)); RM.dial(.17, "depth", m @ T(.18, 1.66, 0), 95); RM.face("p_mess", .20, .057, m @ T(-.40, 1.92, .004)); put(sheet(uv["n_rounds"], .19, .218, 5), m @ T(.46, 1.50, .004) @ R("x", 90)); RM.extinguisher("stowage", m @ T(.10, .40, .08))
    for i in range(6): bx = Part(); bx.add("orange_wood", box(.25, .19, .15, .004)); bx.add("cloth_oil", box(.21, .10, .02, .008, .02), T(0, .02, .08)); put(bx, m @ T(.86+(i % 3)*.27, 1.36+(i//3)*.21, .09))
    RM.face("p_dsea", .20, .057, m @ T(1.12, 1.76, .10)); put(coat(31, "cloth_oil", .95), m @ T(-1.05, 1.64, .06)); put(junction_box(.2, .22, .1, "cream", (3, 1)), m @ T(-1.32, 1.35, 0))


def torpedoes():
    """Two a side, one above the other, held in cradles; a boarded shelf over them carries the men's beds."""
    zc = (A+B)/2-.10; zs = (zc-2.5, zc-.85, zc+.85, zc+2.45)
    for s in (-1, 1):
        for tier, (y, x) in enumerate(((.76, 1.34), (.12, 1.24))):
            straps = Part()
            for z in zs:
                a = np.radians(np.arange(180, 361, 12)); r = .284; add("green_paint", sweep([(s*x+r*math.cos(q), y+r*math.sin(q), z) for q in a], section=[(-.045, -.008), (.045, -.008), (.045, .008), (-.045, .008)], up=(0, 0, 1)))
                b = np.radians(np.arange(0, 181, 12)); r = .273; straps.add("steel", sweep([(r*math.cos(q), r*math.sin(q), z-zc+.09) for q in b], section=[(-.020, -.002), (.020, -.002), (.020, .002), (-.020, .002)], up=(0, 0, 1))); straps.put(shackle_chain((-s*.27, .02, z-zc+.09), (-s*.30, -.20, z-zc+.09), .011, .0028))
            RM.spare(2*tier+(1 if s > 0 else 2), s*x, y, zc, 25*s+y*40, straps, node)
        for z in zs:                   # a single channel post by each cradle, carrying the shelf
            p = Part(); p.add("steel", box(.06, 1.46, .010, .002), T(0, .50, 0)); [p.add("steel", box(.010, 1.46, .05, .002), T(q*.028, .50, .02)) for q in (-1, 1)]; p.add("steel", merge([bolt(.009, .007).moved(T(0, y, .006)) for y in np.arange(0, 1.2, .16)])); put(p, T(s*.90, 0, z-.08)); add("steel", box(.92, .05, .05, .004), T(s*1.34, 1.14, z-.08)); add("steel", box(.40, .05, .05, .004), T(s*1.12, .42, z-.08))
        add("wood", box(.76, .028, A-B-.35, .004), T(s*1.27, 1.18, (A+B)/2)); add("wood_dark", box(.026, .11, A-B-.35, .004), T(s*.89, 1.215, (A+B)/2))
        for i in range(3):
            z = B+1.42+i*2.16; made = (i+(s > 0)) % 3; put(mattress(1.84, .60, .09, "blanket" if made else "canvas", 40+i+3*(s > 0)), T(s*1.27, 1.195, z) @ R("y", 90)); pl = Part(); pl.put(cushion(.44, .30, .10, "canvas")); put(pl, T(s*1.27, 1.29, z-.70) @ R("y", 90))
            if made == 2: put(cloth(.5, .30, 4, .03, "cloth_navy", 70+i, .1), T(s*.87, 1.21, z+.3) @ R("y", -s*90))
            if i < 2: add("wood_dark", box(.62, .34, .020, .003), T(s*1.27, 1.34, z+1.08))


def aisle():
    """A mess table that hangs from the deckhead on rods, benches made of kit lockers, and the tackle on its rail."""
    z = -14.3; tb = Part(); tb.put(table(1.45, .50, .72, "slate"), T(-.56, 0, z) @ R("y", 90)); solid((-.56, .6, z), (.5, .4, 1.45)); [tb.add("bright", cyl(.010, 1.34, 12, .001), T(-.56+q*.22, .72, z+w*.66) @ R("x", -90)) for q in (-1, 1) for w in (-1, 1)]
    for zz, k in ((z-.46, 0), (z+.10, 1), (z+.50, 0)): tb.put(crockery(k), T(-.58, .724, zz))
    for zz, x, a, c in ((z-.18, -.44, 30, "enamel"), (z+.32, -.68, 150, "blue_grey"), (z-.58, -.42, 260, "enamel")): tb.put(mug(c), T(x, .724, zz) @ R("y", a) @ R("x", -90))
    tb.put(sheet(uv["paper"], .28, .37, 5), T(-.52, .727, z+.28) @ R("y", 80)); tb.put(crockery(2), T(-.66, .724, z-.28) @ R("y", 40))
    for zz in (z-1.35, z+1.40): k = Part(); k.add("grey", box(.40, .40, .62, .006), T(0, .20, 0)); k.add("grey", box(.012, .32, .54, .003), T(.204, .20, 0)); k.add("brass", torus(.015, .003, 14, 6), T(.214, .24, .1) @ R("y", 90)); k.put(cushion(.40, .62, .05), T(0, .40, 0)); tb.put(k, T(-.62, 0, zz)); solid((-.62, .22, zz), (.42, .46, .64))
    mt = Part(); mt.put(tb, T(.56, 0, -z)); node("Mess_table", T(-.56, 0, z), None, mt, alone=1)      # all of it is struck down while a torpedo is slung
    # one rail down the middle of the deckhead, with a trolley and chain tackle
    y = R0-.26; sec = [(-.045, -.055), (.045, -.055), (.045, -.043), (.006, -.043), (.006, .043), (.045, .043), (.045, .055), (-.045, .055), (-.045, .043), (-.006, .043), (-.006, -.043), (-.045, -.043)]
    for a, b in zip(np.linspace(B+.12, A-.35, 6)[:-1], np.linspace(B+.12, A-.35, 6)[1:]): add("steel", sweep([(.30, y, a), (.30, y, b)], section=sec, up=(0, 1, 0)))
    for z0 in np.arange(B+.4, A-.4, 1.04): add("steel", box(.08, .14, .05, .004), T(.30, y+.11, z0)); add("steel", bolts(2, .02, .008, .006), T(.30, y+.10, z0+.025))
    tr = T(.30, y-.07, -16.6); control("reload_tackle", "Torpedo loading tackle", tr @ R("y", 70), hoist_block("green_paint"), ((0, -.40, 0), (.30, .95, .30)), 0, 0, kind="tool"); hk = shackle_chain((0, -.17, 0), (0, -.62, .02), .016, .004); hk.add("steel", torus(.035, .009, 20, 8, 270, 100), T(0, -.68, .02)); node("Tackle_hook", tr, None, hk, alone=1, rail=[.30, y-.055, A-.35+OFF, .30, y-.055, B+.12+OFF]); p = Part(); [p.add("steel", box(.014, .13, .16, .003), T(q*.055, .06, 0)) for q in (-1, 1)]; put(p, tr)
    # loading hatch in the crown
    m = RM.over(-20, -13.0, .09); h = Part(); h.add("cream", lathe([(.34, -.06), (.42, -.06), (.42, .02), (.34, .03)], 48, .004)); h.add("cream", lathe([(0, -.10), (.34, -.10), (.34, -.02), (.28, .03), (0, .05)], 48, .004)); h.add("steel", bolts(16, .38, .012, .012, .02)); h.put(handwheel(.24, 4, "bright", "brass"), T(0, 0, .12)); put(h, m)
    for i, z0 in enumerate((-17.6, -11.62)): put(stowed_kitbag("canvas" if i else "blanket", .85), T(-.70 if i else .90, 1.44, z0)); add("rope", sweep([(-.70 if i else .90, 1.90, z0), (-.70 if i else .90, 2.1, z0)], .006, 6))
    for i in range(6): add("rope", torus(.13-.003*i, .011, 32, 8).moved(R("x", 90)), T(.60, .015+i*.021, A-.55))
    add("rope", sweep([(.82, 1.86, -17.4), (.80, 1.81, -14.8), (.82, 1.86, -12.4)], .004, 6)); [put(cloth(w, h, 3, .02, c, 90+i, .1), T(.80, 1.82, z0) @ R("y", 88)) for i, (z0, w, h, c) in enumerate(((-15.4, .34, .40, "canvas"), (-14.7, .26, .30, "cloth_navy"), (-14.2, .30, .34, "canvas")))]


def overhead():
    RM.longs((27, 52), .9, z0=B+.03); RM.looms((-9,), 9, B+.1); RM.cross_pipe(-18.1, -1.05, 1.05, 1.90, .030, valves=((-.4, .14),)); RM.cross_pipe(-15.7, -1.05, 1.05, 1.93, .024, valves=((-.2, .12),)); RM.cross_pipe(-11.7, -1.05, 1.05, 1.90, .032, valves=((-.45, .14), (.62, .13))); RM.droppers(5, B+.5, A-.5, ys=(1.74, 1.84), xs=(.80, .98)); RM.boxes(2, y=(1.40, 1.62), z0=B+.4, z1=A-.5, out=.16)
    RM.leak("stowage_1", "Weeping flange, port side", frame((-1.0, 1.66, -16.9), (1, .1, 0)), .13); RM.leak("stowage_2", "Weeping flange, starboard side", frame((1.0, 1.66, -13.6), (-1, .1, 0)), .13)
    RM.lamp("front", T(-.12, 1.98, -17.75) @ R("x", 90), False, .85, 3.4, True); RM.lamp("table", T(-.52, 1.92, -14.3) @ R("x", 90), True, 1.15, 3.8, True); RM.lamp("after", T(-.10, 1.98, -11.95) @ R("x", 90), False, .75, 3.0, True)
    RM.lamp("berth_p", RM.over(-52, -16.2, .24), False, .40, 2.0, False); RM.lamp("berth_s", RM.over(52, -12.9, .24), False, .40, 2.0, False)
    for i, z in enumerate((-16.4, -12.6)): RM.lamp(f"night{i}", RM.over(-15 if i else -4, z, .26), False, .95, 3.0, True, "red", .8)


if __name__ == "__main__":
    structure(); tubes(); bulkhead_fittings(); torpedoes(); aisle(); overhead(); save(RM)
