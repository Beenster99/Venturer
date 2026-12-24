"""T-class torpedo stowage and tube space, after the Tribune and Thetis photographs. Run: python3 stowage.py [--fast]"""
import faces
from room import *

B, A, BOW = -23.2, -15.2, -26.1          # frame 25 bulkhead, after bulkhead, tube rear doors
RM = Room("stowage", BOW, A, lambda z: 2.44-max(0, -23.2-z)*.10, seed=25, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, node = RM.put, RM.solid, RM.node
DOORS = ((-.46, .62, 1.44, .28), (.46, .62, 1.44, .28))


def structure():
    RM.shell(); RM.bulkhead(B, 1, DOORS, (-1.95, -1.45, -.95, 0, .95, 1.45, 1.95), below=1.1); RM.bulkhead(B-.012, -1, DOORS, (-1.5, 1.5), below=1.1); RM.bulkhead(BOW+.1, 1, (), (), below=1.6)
    RM.bulkhead(A, -1, ((.40, .66, 1.78, .06),), (-1.9, -1.3, -.6, 1.1, 1.7), below=.4); RM.door_leaf(.40, A-.03, -1, .66, 1.78, .06, 1, 96, to="stowage_messes", title="Door to the seamen's mess")
    m = T(0, 0, B+.012)
    for x, w, h, s in DOORS:           # clips round each opening, as on Tribune's frame 25
        ring_ = fillet([(px+x, py, 0) for px, py in door_outline(w, h, s, k=8)], .01, 1, True); d = np.linalg.norm(np.diff(np.vstack([ring_, ring_[:1]]), axis=0), axis=1); cum = np.concatenate([[0], np.cumsum(d)]); cen = np.array([x, s+h/2, 0])
        for t in np.linspace(0, cum[-1], 11)[:-1]:
            i = int(np.searchsorted(cum, t, "right"))-1; q = ring_[i]+(ring_[(i+1) % len(ring_)]-ring_[i])*(t-cum[i])/max(d[i], 1e-6); e = ring_[(i+1) % len(ring_)]-ring_[i]; a = math.degrees(math.atan2(e[1], e[0]))-90
            c = Part(); c.add("steel", box(.12, .055, .016, .003, .01), T(.075, 0, .052)); c.add("steel", box(.03, .07, .05, .004), T(.055, 0, .025)); c.add("bright", bolt(.012, .014), T(.055, 0, .060)); c.add("steel", box(.035, .02, .014, .002), T(.135, .022, .052)); c.add("steel", box(.035, .02, .014, .002), T(.135, -.022, .052)); put(c, m @ T(*q) @ R("z", a))
    RM.face("p_f25", .11, .08, m @ T(-.18, 1.93, .004)); solid((0, 1.0, B), (.26, 2.4, .1)); solid((-1.66, 1.2, B), (1.7, 2.6, .1)); solid((1.65, 1.2, B), (1.7, 2.6, .1)); solid((0, 2.15, B), (2, .8, .1)); solid((-1.2, 1.2, A), (2.54, 2.6, .1)); solid((1.6, 1.2, A), (1.74, 2.6, .1))
    RM.plates(-.92, .92, B+.36, A-.02, "deck_steel", .92, 1.12); RM.floor(); solid((-1.6, 1, -19.2), (1.30, 2.2, 8.0)); solid((1.6, 1, -19.2), (1.30, 2.2, 8.0)); solid((-1.75, 1, -24.7), (1.3, 2.2, 3)); solid((1.75, 1, -24.7), (1.3, 2.2, 3)); solid((0, 1, BOW+.2), (3, 2.4, .6))
    for s in (-1, 1): RM.add("steel", box(.03, .06, A-B-.4, .004), T(s*.94, -.02, (A+B)/2+.18)); RM.add("deck_steel", box(1.4, .01, A-B, .001), T(s*1.75, -.40, (A+B)/2))


def bolted_bulkhead():
    """Valves, plates and gauges on the white bulkhead between and above the doors."""
    m = T(0, 0, B+.012)
    c = Part(); c.add("brass", lathe([(.0, 0), (.15, 0), (.15, .02), (.135, .035), (.135, .03)], 48, .002)); put(c, m @ T(0, 1.62, .088)); RM.dial(.25, "clock", m @ T(0, 1.62, .10), 0, needle_mat="needle_dark"); put(needle(.05, "needle_dark"), m @ T(0, 1.62, .148) @ R("z", 140))
    for x, y, d, w in ((-.10, 2.12, .15, "black"), (.22, 2.10, .28, "steel"), (-.92, 1.86, .16, "steel"), (.95, 1.90, .16, "black"), (-1.30, 1.55, .13, "brass"), (1.32, 1.58, .13, "steel"), (-1.55, 1.2, .14, "steel"), (0, .30, .16, "steel")): put(valve(d, wheel=w, stem=.10, s=.028), m @ T(x, y, .09)); put(pipe([(x-.42, y, .09), (x+.42, y, .09)], .026), m)
    for i, (x, y, d, n, a) in enumerate(((-1.12, 1.30, .16, "g1", 60), (1.12, 1.32, .16, "g0", 20), (-1.12, 1.08, .14, "g2", -40), (1.12, 1.10, .14, "g3", 80), (.0, 1.30, .13, "g3", -60))): RM.dial(d, n, m @ T(x, y, .004), a); put(pipe([(x, y-d*.5, .02), (x, y-.2, .02), (x*1.05, .2, .03)], .007, "copper"), m)
    for i in range(6): x = (-1 if i % 2 else 1)*(1.36 if i < 4 else 1.60); y = (.95, .95, .62, .62, .75, .75)[i]; p = Part(); p.add("brass", ring(.085, .098, .016, 36)); p.add("dials", disc(.088, .006, 40, uv[f"cap{i+1}"])); p.add("needle_dark", extrude([(-.006, -.02), (.006, -.02), (.002, .06), (-.002, .06)], .003, .0005), T(0, 0, .010) @ R("z", -52)); put(p, m @ T(x, y, .004))
    put(cable_run([[(-.05+i*.02, 2.0, .02), (-.05+i*.02, 1.85, .02), (-.17+i*.085, 1.75, .02), (-.17+i*.085, .45, .02)] for i in range(5)], .006, "cream"), m)
    for x, y, g in ((-.78, 2.02, (3, 0)), (.72, 2.04, (2, 1)), (1.45, 1.86, (2, 1)), (-1.42, 1.86, (3, 1))): put(junction_box(.18, .15, .09, "cream", g), m @ T(x, y, 0))
    RM.face("p_inner", .14, .036, m @ T(0, 1.13, .004)); put(voice_pipe([(-.66, 2.2, .05), (-.66, 1.95, .05), (-.60, 1.84, .13)], .018, .05), m)
    # oilskins on hooks beside the port door
    put(coat(11, "cloth_navy", 1.05), m @ T(-1.17, 1.76, .10)); put(coat(12, "cloth_oil", .95), m @ T(1.18, 1.74, .10) @ S(.9))


def tube_space():
    """The cramped space seen through the doors: six rear doors, their valves and the firing gear."""
    f = BOW+.35
    for c, x in enumerate((-.47, .47)):
        for r, y in enumerate((1.56, .84, .12)):
            i = 2*r+c+1; m = T(x, y, f); put(tube_mouth(), m); d = tube_door(); d.put(plate(uv[f"n{i}"], .075, .075), T(.409, .15, .163) @ R("x", -14))
            RM.control(f"tube_door_{i}", f"Tube {i} rear door", m @ T(-.409, 0, 0), d, ((.409, 0, .12), (.66, .66, .22)), 0, -108, axis=(0, 1, 0), kind="door")
            vm = m @ T(.36 if c else -.36, .33, .12); put(valve(.08, stem=.045, s=.016, with_wheel=False), vm); RM.control(f"tube_drain_{i}", f"Tube {i} drain", vm @ T(0, 0, .079), handwheel(.085, 5, "brass", "black"), ((0, 0, .01), (.11, .11, .08)), 0, -360, kind="valve")
    for s in (-1, 1):
        RM.long_pipe([(s*1.05, 1.95-.1*k, z) for k, z in ((0, BOW+.2), (0, B-.1))], .05, "cream", None); RM.long_pipe([(s*1.22, 1.6, BOW+.2), (s*1.22, 1.6, B-.1)], .03, "copper", None); RM.long_pipe([(s*1.2, .9, BOW+.2), (s*1.2, .9, B-.1)], .10, "cream", None)
        for k, z in enumerate(np.arange(BOW+.7, B-.2, .42)):
            put(valve(.16 if k % 2 else .12, wheel=("steel", "red_paint", "black")[k % 3], stem=.09), frame((s*1.18, 1.28+.22*(k % 2), z), (-s, 0, .3))); put(pipe([(s*1.2, .2, z+.1), (s*1.2, 1.6, z+.1), (s*.98, 2.0, z+.1)], .014, "copper" if k % 2 else "cream")); RM.dial(.12, ("g0", "g1", "g3")[k % 3], frame((s*1.05, 1.75, z+.18), (-s, -.2, .5)), 40*k-60)
        cy = Part(); cy.add("grey", lathe([(0, 0), (.09, .01), (.12, .06), (.12, 1.1), (.09, 1.16), (0, 1.17)], 28, .003)); put(cy, T(s*1.45, .35, BOW+.9))
    RM.leak("tube_space_1", "Weeping flange, port side", frame((-1.0, 1.75, B-1.45), (1, -.1, 0)), .12); RM.leak("tube_space_2", "Weeping flange, starboard side", frame((1.0, 1.75, B-1.45), (-1, -.1, 0)), .12); RM.extinguisher("tube_space", T(-1.0, .02, B-.25)); RM.phone("tube_space", T(1.12, 1.40, B-.03) @ R("y", 180))
    for s in (-1, 1): RM.door_leaf(s*.46, B-.05, -1, .62, 1.44, .28, s, 112, to="tube_space_stowage", title="Tube space doors", tag="_port" if s < 0 else "_starboard")      # one order works the pair
    RM.cross_pipe(B-.5, -1.3, 1.3, 2.0, .035, valves=((-.4, .16), (.4, .16))); RM.cross_pipe(B-1.3, -1.3, 1.3, 2.02, .05, valves=((0, .2),)); RM.plates(-1.05, 1.05, BOW+.42, B-.05, "chequer", .7, .8)
    RM.lamp("tubes", T(0, 2.0, B-.95) @ R("x", 90), True, 1.0, 3.0, True); RM.lamp("tubes_red", T(.1, 2.16, B-1.6) @ R("x", 90), False, .5, 2.4, False, "red", .8)


def torpedoes():
    t = torpedo(); zc = B+.42+3.29
    for s in (-1, 1):
        for y, x in ((.30, 1.42), (1.02, 1.50)):
            if s < 0 and y > .5: x = 1.50
            put(t, T(s*x, y, zc) @ R("z", 20*s+y*30))
            for z in (zc-2.45, zc-.55, zc+1.35):       # bearers and straps
                a = np.radians(np.arange(180, 361, 12)); r = .282; RM.add("steel", sweep([(s*x+r*math.cos(q), y+r*math.sin(q), z) for q in a], section=[(-.05, -.007), (.05, -.007), (.05, .007), (-.05, .007)], up=(0, 0, 1)))
                b = np.radians(np.arange(0, 181, 12)); r = .273; RM.add("bright", sweep([(s*x+r*math.cos(q), y+r*math.sin(q), z+.10) for q in b], section=[(-.022, -.002), (.022, -.002), (.022, .002), (-.022, .002)], up=(0, 0, 1))); put(cock(.08, "black"), T(s*x-s*.30, y+.02, z+.10) @ R("y", -90*s))
            for z in (zc-2.45, zc-.55, zc+1.35): RM.add("steel", box(1.0, .075, .10, .005), T(s*(x+.18), y-.33, z)); RM.add("steel", bolts(4, .03, .009, .008), T(s*(x-.24), y-.33, z+.05))
        for z in (zc-2.45, zc-.55, zc+1.35):          # posts carrying both tiers
            p = Part(); p.add("steel", box(.075, 2.0, .012, .003), T(0, .78, 0)); [p.add("steel", box(.012, 2.0, .07, .003), T(q*.034, .78, 0)) for q in (-1, 1)]; p.add("steel", merge([bolt(.010, .008).moved(T(0, y, .006)) for y in np.arange(0, 1.7, .14)])); put(p, T(s*1.08, 0, z-.09)); RM.add("steel", sweep(fillet([(s*1.06, .60, z+.02), (s*.985, .70, z+.02), (s*.985, 1.30, z+.02), (s*1.06, 1.40, z+.02)], .04), section=[(-.022, -.006), (.022, -.006), (.022, .006), (-.022, .006)], up=(0, 0, 1)))
        for y in (.62, 1.36): RM.add("steel", box(.05, .09, 6.3, .004), T(s*1.055, y, zc)); RM.add("steel", merge([bolt(.009, .007).moved(T(s*1.03, y, z) @ R("y", -90*s)) for z in np.arange(zc-3.0, zc+3.1, .30)]))


def overhead():
    # loading beams that close in towards the doors, with trolleys and tackle
    for s in (-1, 1):
        for x0, x1, y0, y1, sz in ((.98, .52, 1.90, 2.12, .11), (.62, .30, 2.16, 2.18, .08)):
            a, b = np.array((s*x0, y0, A-.5)), np.array((s*x1, y1, B+.15)); h = sz; sec = [(-h*.38, -h*.5), (h*.38, -h*.5), (h*.38, -h*.38), (h*.06, -h*.38), (h*.06, h*.38), (h*.38, h*.38), (h*.38, h*.5), (-h*.38, h*.5), (-h*.38, h*.38), (-h*.06, h*.38), (-h*.06, -h*.38), (-h*.38, -h*.38)]
            for t0 in np.linspace(0, 1, 5)[:-1]: RM.add("steel", sweep([a+(b-a)*t0, a+(b-a)*(t0+.25)], section=[(q, p) for q, p in [(yy, xx) for xx, yy in sec][::-1]], up=(0, 1, 0)))
            for t in np.linspace(.06, .94, 7): c = a+(b-a)*t; RM.add("steel", box(.06, .22, .05, .004), T(c[0], c[1]+.13, c[2])); RM.add("steel", bolts(2, .02, .008, .006), T(c[0], c[1]+.10, c[2]+.025))
        for t, side in ((.30, 1), (.62, -1)):
            if side != s: continue
            x = s*(.98+(.52-.98)*t); z = A-.5+(B+.15-A+.5)*t; y = 1.90+.22*t-.06; hm = T(x, y, z) @ R("y", 70); RM.control("reload_tackle", "Torpedo loading tackle", hm, hoist_block("red_paint"), ((.0, -.40, 0), (.30, .95, .30)), 0, 0, kind="tool") if s > 0 else put(hoist_block("grey"), hm); put(shackle_chain((x+.03, y-.22, z), (x+.05, y-.62 if s > 0 else y-.80, z+.02), .014, .0032)); put(shackle_chain((x-.05, y-.22, z), (x-.05, y-.5, z), .014, .0032)); RM.add("steel", torus(.035, .009, 20, 8, 270, 100), T(x+.05, y-(.68 if s > 0 else .86), z+.02)); RM.face("p_hoist", .13, .036, T(x-s*.012, y+.055, z-.3) @ R("y", -90*s))
    RM.longs((24, 50), 1.0); RM.looms((-11, 11), 8, B+.2); RM.cross_pipe(-21.9, -1.15, 1.15, 2.04, .034, valves=((-.35, .15), (.3, .2))); RM.cross_pipe(-19.3, -1.15, 1.15, 2.06, .026, valves=((.1, .13),)); RM.cross_pipe(-17.0, -1.1, 1.1, 2.03, .036, valves=((-.4, .16), (.4, .14))); RM.droppers(8, B+.6, A-.4, xs=(.80, 1.0)); RM.boxes(5, y=(1.45, 1.75), z0=B+.3, out=.20)
    # torpedo-loading hatch, sloping up through the crown
    m = RM.over(0, -17.95, .10); h = Part(); h.add("cream", lathe([(.36, -.06), (.44, -.06), (.44, .02), (.36, .03)], 48, .004)); h.add("cream", lathe([(0, -.10), (.36, -.10), (.36, -.02), (.30, .03), (0, .05)], 48, .004)); h.add("steel", bolts(16, .40, .012, .012, .02)); h.add("bright", torus(.13, .012, 36, 8), T(0, 0, .13)); [h.add("bright", sweep([(0, 0, .05), (.13*math.cos(a), .13*math.sin(a), .13)], .008, 8)) for a in np.radians((0, 90, 180, 270))]; put(h, m)


def living():
    """Lockers, hammocks and the clutter of men who sleep among the torpedoes."""
    for s in (-1, 1):
        for i, z in enumerate((-22.0, -19.9, -17.8)):
            if s < 0 and i == 1: continue
            hm = Part(); L = 1.75; xs = np.linspace(-L/2, L/2, 22); prof = [(x, -.10*math.cos(x/L*math.pi)) for x in xs]; rr = [.02+.095*math.cos(x/L*math.pi)**.6 if abs(x) < L/2-.01 else .012 for x in xs]; hm.add("canvas", sweep([(x, y, 0) for x, y in prof], .1, 14, radii=rr)); [hm.add("rope", torus(.02+.095*math.cos(x/L*math.pi)**.6+.004, .005, 18, 5), T(x, -.10*math.cos(x/L*math.pi), 0) @ R("y", 90)) for x in np.linspace(-.62, .62, 6)]; hm.add("rope", sweep([(-L/2, 0, 0), (-L/2-.25, .12, 0)], .007, 7)); hm.add("rope", sweep([(L/2, 0, 0), (L/2+.25, .12, 0)], .007, 7)); put(hm, T(s*1.50, 1.62, z) @ R("y", 90))
        for z in np.arange(B+.7, A-.9, 1.15): lk = Part(); lk.add("wood_dark", box(1.10, .26, .30, .004)); [lk.add("wood", box(.34, .20, .012, .003), T(q, 0, .152)) for q in (-.36, 0, .36)]; [lk.add("brass", torus(.014, .0025, 14, 5), T(q, 0, .162)) for q in (-.36, 0, .36)]; put(lk, frame((s*2.02, 1.52, z), (-s, -.35, 0))) if s > 0 else None
    # tools and spares on the after bulkhead and along the port side
    m = T(0, 0, A-.012) @ R("y", 180); RM.face("n_load", .21, .28, m @ T(.42, 1.50, .008)); RM.face("p_quiet", .20, .062, m @ T(-.42, 1.98, .008)); RM.face("p_f41", .11, .08, m @ T(-.40, 2.08, .008) if False else m @ T(.05, 1.98, .008))
    put(junction_box(.24, .30, .12, "cream", (4, 1)), m @ T(.85, 1.55, 0)); put(switch_box(), m @ T(1.2, 1.5, 0)); RM.phone("stowage", m @ T(-1.0, 1.32, 0)); RM.dial(.18, "depth", m @ T(.15, 1.62, 0), 90)
    for i, (x, l) in enumerate(((1.45, .55), (1.53, .42), (1.61, .48))): sp = Part(); sp.add("steel", extrude([(-.012, 0), (.012, 0), (.014, l), (.034, l+.04), (.03, l+.10), (.012, l+.07), (-.012, l+.07), (-.03, l+.10), (-.034, l+.04), (-.014, l)], .010, .002)); put(sp, m @ T(x, .95, .01))
    # escape chamber to port at the after end
    ch = Part(); up = R("x", -90); a0 = 50
    ch.add("cream", lathe([(.46, .0), (.46, 2.25)], 40, 0), up); [ch.add("cream", torus(.465, .014, 48, 8), T(0, y, 0) @ R("x", 90)) for y in (.06, .75, 1.45, 2.05)]
    d = [(x, y) for x, y in rect(.44, 1.30, .20, 6)]; ch.add("cream", sweep([(x, y+1.0, .47) for x, y in d], .024, 10, closed=True, up=(0, 0, 1))); ch.add("cream", extrude(d, .05, .010, z0=.435), T(0, 1.0, 0)); [ch.add("steel", box(.08, .03, .022, .003), T(s*.23, 1.0+y, .495)) for s in (-1, 1) for y in (-.4, 0, .4)]; ch.add("bright", torus(.10, .010, 30, 8), T(0, 1.05, .56)); ch.add("bright", cyl(.014, .09, 12), T(0, 1.05, .48)); ch.add("lens", dome(.05, .012, 24, 4, .485), T(0, 1.42, 0)); ch.add("brass", ring(.05, .068, .02, 28, .002, .480), T(0, 1.42, 0))
    e = T(-.98, 0, A-.62) @ R("y", 62); put(ch, e); RM.face("p_escape", .20, .057, e @ T(0, 1.80, .470)); put(valve(.13, wheel="red_paint"), e @ T(.38, 1.5, .30)); put(valve(.13, wheel="steel"), e @ T(.38, 1.15, .30)); solid((-.98, 1, A-.62), (1.0, 2.2, 1.0))
    # breathing sets, boots, a bucket and spare rope
    for i in range(4): bx = Part(); bx.add("orange_wood", box(.26, .20, .15, .004)); bx.add("cloth_oil", box(.22, .10, .02, .008, .02), T(0, .02, .08)); put(bx, m @ T(-1.05-(i % 2)*.29, 1.35+(i//2)*.22, .08))
    RM.face("p_dsea", .20, .057, m @ T(-1.2, 1.70, .10)); bk = Part(); bk.add("steel", lathe([(0, 0), (.10, 0), (.13, .24), (.137, .245), (.128, .243), (.098, .008), (0, .008)], 28, .001), R("x", -90)); bk.add("steel", sweep([(.13*math.cos(a), .24+.0*a, .13*math.sin(a)) if False else (.13*math.cos(a), .24+.12*math.sin(a), .03) for a in np.linspace(0, math.pi, 14)], .003, 6)); put(bk, T(-.80, 0, -17.2))
    for i in range(6): RM.add("rope", torus(.13-.003*i, .011, 32, 8).moved(R("x", 90)), T(.78, .015+i*.021, A-.95))
    put(cable_run([[(-.75, 2.0, -20.5), (-.72, 1.5, -20.4), (-.6, 1.2, -20.2), (-.55, 1.28, -19.9), (-.72, 1.7, -19.7), (-.8, 2.0, -19.6)]], .007, "rubber")); RM.extinguisher("stowage", m @ T(.24, .50, .08))
    RM.leak("stowage_1", "Weeping flange, port side", frame((-1.02, 1.62, -21.3), (1, .1, 0)), .13); RM.leak("stowage_2", "Weeping flange, starboard side", frame((1.02, 1.62, -18.6), (-1, .1, 0)), .13)


def lamps():
    RM.lamp("tubes_front", T(.02, 2.02, B+1.05) @ R("x", 90), True, .85, 3.6, True); RM.lamp("mid", T(-.10, 2.05, -19.9) @ R("x", 90), True, 1.0, 4.2, True); RM.lamp("after", T(.15, 2.04, A-1.2) @ R("x", 90), True, .85, 3.6, True)
    RM.lamp("side_p", RM.over(-47, -18.4, .30), False, .55, 2.4, False); RM.lamp("side_s", RM.over(47, -21.5, .30), False, .55, 2.6, False)
    for i, z in enumerate((B+1.3, A-1.9)): RM.lamp(f"night{i}", RM.over(-17 if i else 17, z, .28), False, .95, 3.2, True, "red", .8)


structure(); bolted_bulkhead(); tube_space(); torpedoes(); overhead(); living(); lamps(); RM.save(os.path.join(faces.HERE, "../stowage_mesh.glb"))
