"""T-class wireless office, galley and engine room artificers' mess, abaft the control room. No photograph of these spaces has been
found, so their arrangement is an estimate from the Thetis model's partitions. Run: python3 offices.py [--fast]"""
import faces
from furniture import *

F, D, A = 4.6, 7.48, 10.2              # control room partition, middle partition, engine room bulkhead
P = .38                                # half width of the passage
RM = Room("offices", F, A, seed=99, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, add = RM.put, RM.solid, RM.add



def knob_(r=.02, mat="black"):
    p = Part(); pts = [((r if i % 2 else r*.92)*math.cos(math.radians(i*15)), (r if i % 2 else r*.92)*math.sin(math.radians(i*15))) for i in range(24)]; p.add(mat, extrude(pts, r*.9, .001)); p.add("needle", box(r*.13, r*.7, .0014, .0002), T(0, r*.55, r*.9)); return p


def structure():
    RM.shell(); RM.bulkhead(A, -1, ((0, .66, 1.80, .06),), (-1.9, -1.2, -.6, .6, 1.2, 1.9), below=.3); add("lino", box(4.6, .02, A-F, .001), T(0, -.01, (A+F)/2)); RM.floor()
    for x in (-P+.02, P-.02): add("brass", box(.022, .004, A-F-.1, .0008), T(x, .001, (A+F)/2))
    # the forward partition is the control room's own; this is its after face
    r = 2.40; hole = [(-.36, .02), (-.36, 1.90), (.36, 1.90), (.36, .02)]; a = np.linspace(0, math.pi, 49); add("cream", extrude([(r*math.cos(t), r*math.sin(t)) for t in a], .012, .001, holes=[hole]), T(0, 0, F+.02))
    RM.cross_wall(D, -2.35, -P, 2.3, 1); RM.cross_wall(D, P, 2.35, 2.3, 1)
    for s in (-1, 1): solid((s*1.43, 1.2, F), (2.1, 2.6, .12)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1)); solid((s*2.0, 1, (F+A)/2), (.7, 2.2, A-F)); [add("wood_dark", box(.07, 2.12, .07, .005), T(s*P, 1.06, z)) for z in (F+.07, D, A-.06)]


def wireless():
    """The wireless office to port: receivers over a desk, the transmitter at its after end."""
    RM.wall(-P, F+.03, F+.62, 2.1, 1); RM.wall(-P-.04, F+.03, F+.62, 2.1, -1, solid=False); RM.wall(-P, D-.90, D, 2.1, 1); RM.wall(-P-.04, D-.90, D, 2.1, -1, solid=False); add("wood", box(.03, .18, 1.42, .003), T(-P-.02, 2.05, F+1.28)); RM.face("p_wt", .18, .054, T(-P+.012, 2.05, F+1.28) @ R("y", 90))
    add("brass", sweep([(-P-.02, 1.94, F+.62), (-P-.02, 1.94, D-.9)], .008, 8)); put(cloth(.26, 1.84, 5, .035, "cloth_green", 71, .04), T(-P-.02, 1.93, D-1.05) @ R("y", 90))
    zc = 5.98; m = frame((-1.52, 0, zc), (1, 0, 0)); L = 2.5; add("wood", box(L, .035, .62, .005), m @ T(0, .74, -.14)); add("wood_dark", box(L, .05, .02, .004), m @ T(0, .735, .17)); [add("wood_dark", box(.04, .72, .52, .004), m @ T(x, .36, -.16)) for x in (-L/2+.02, -.35, L/2-.02)]; solid((-1.72, .5, zc), (.75, 1.0, L))
    dr = Part(); [dr.add("wood", box(.72, .17, .5, .004), T(0, y, 0)) for y in (.62, .43)]; [dr.add("wood_dark", box(.68, .14, .012, .003), T(0, y, .254)) for y in (.62, .43)]; [dr.add("brass", torus(.015, .003, 14, 6), T(0, y, .264)) for y in (.62, .43)]; put(dr, m @ T(.15, 0, -.13))

    put(receiver(.58, .42, .32, (("scale_a", 0, .12, .34, .073),), ((-.2, -.02, .035), (-.08, -.03, .022), (.03, -.02, .035), (.15, -.03, .022), (.22, -.12, .015), (-.22, -.13, .015), (-.12, -.13, .015), (0, -.13, .015), (.12, -.13, .015))), m @ T(-.72, .97, -.12)); put(receiver(.62, .46, .32, (("scale_b", -.10, .14, .30, .064),), ((-.22, .0, .045), (.02, .0, .045), (.20, .12, .022), (.20, .03, .022), (.2, -.07, .022), (-.22, -.15, .016), (-.12, -.15, .016), (-.02, -.15, .016), (.08, -.15, .016))), m @ T(-.09, .99, -.12)); put(receiver(.44, .30, .26, (("scale_a", 0, .07, .28, .06),), ((-.12, -.04, .03), (0, -.05, .018), (.12, -.04, .03))), m @ T(-.70, 1.35, -.20)); put(receiver(.40, .26, .26, (("scale_b", 0, .06, .26, .056),), ((-.12, -.04, .024), (0, -.05, .018), (.12, -.04, .024))), m @ T(-.12, 1.36, -.20))
    # transmitter: a grey cabinet with mesh windows and glowing valves
    t = Part(); t.add("grey", box(.62, 1.30, .46, .008, .015), T(0, 0, 0)); [t.add("grey", box(.57, h, .012, .003, .01), T(0, y, .234)) for y, h in ((.47, .28), (.15, .30), (-.17, .28), (-.48, .28))]
    for y in (.15,):
        t.add("dark", box(.44, .20, .004), T(0, y, .242)); [t.add("glass", lathe([(0, 0), (.028, 0), (.034, .05), (.020, .10), (0, .11)], 16, 0), T(x, y-.08, .250) @ R("x", -90)) for x in (-.12, 0, .12)]; [t.add("lamp_dial", cyl(.006, .05, 8, 0), T(x, y-.05, .252) @ R("x", -90)) for x in (-.12, 0, .12)]; [t.add("steel", sweep([(-.22+i*.022, y-.10, .290), (-.22+i*.022, y+.10, .290)], .0014, 5)) for i in range(21)]; [t.add("steel", sweep([(-.22, y-.10+i*.022, .290), (.22, y-.10+i*.022, .290)], .0014, 5)) for i in range(10)]; t.add("grey", sweep([(-.23, y-.11, .28), (.23, y-.11, .28), (.23, y+.11, .28), (-.23, y+.11, .28)], .010, 6, closed=True))
    [t.put(knob_(r), T(x, y, .241)) for x, y, r in ((-.16, -.17, .04), (.02, -.17, .04), (.18, -.17, .026), (-.18, -.48, .026), (-.06, -.48, .026), (.06, -.48, .026), (.18, -.48, .026))]; [t.add("lens_red" if i else "lens_green", dome(.010, .008, 12, 4, .241), T(-.05+.05*i, -.06, 0)) for i in range(3)]
    q = m @ T(.90, 1.41, -.12); put(t, q); [RM.dial(.13, n, q @ T(x, .47, .240), a, "black") for x, n, a in ((-.17, "g9", 30), (0, "g10", -20), (.17, "g9", 70))]
    # key, headphones, pad, clock and the silent-routine notice
    b = m @ T(-.38, .7585, .05); ky = Part(); ky.add("wood_dark", box(.10, .012, .16, .003), T(0, .006, 0)); ky.add("brass", box(.012, .010, .12, .002), T(0, .036, .0)); [ky.add("brass", box(.008, .03, .02, .001), T(x, .025, -.01)) for x in (-.012, .012)]; ky.add("black", lathe([(0, 0), (.018, 0), (.021, .006), (.014, .014), (0, .016)], 20, .001), T(0, .040, .055) @ R("x", -90)); ky.add("brass", cyl(.006, .02, 10), T(0, .012, .055) @ R("x", -90)); put(ky, b); put(cable_run([[(.0, .01, -.08), (.03, .005, -.14), (.10, .005, -.18), (.14, .03, -.24)]], .003), b)
    hp = Part(); a = np.radians(np.arange(0, 181, 12)); hp.add("bright", sweep([(.085*math.cos(t), .09*math.sin(t), 0) for t in a], .0035, 8)); [hp.add("black", lathe([(0, -.014), (.034, -.014), (.036, 0), (.034, .016), (.012, .018)], 24, .002), T(e*.085, -.012, 0) @ R("y", -90*e)) for e in (-1, 1)]; put(hp, m @ T(-.02, .79, .04) @ R("x", -80) @ R("z", 25)); put(sheet(uv["n_signal"], .20, .152, 6), m @ T(.24, .7585, .06) @ R("y", 6)); put(sheet(uv["n_wt"], .15, .172, 7), m @ T(.47, .7585, .02) @ R("y", -14)); add("orange_wood", sweep([(.20, .764, .12), (.34, .764, .10)], .0036, 6), m); put(mug(), m @ T(-.62, .758, .10) @ R("x", -90)); put(book(.15, .21, .03, "book_navy"), m @ T(.50, .80, -.1) @ R("x", -90))
    w = T(0, 0, D-.017) @ R("y", 180); RM.dial(.20, "clock", w @ T(.72, 1.78, 0), 95, needle_mat="needle_dark"); put(sheet(uv["n_wt"], .19, .218, 9), w @ T(.68, 1.45, .002) @ R("x", 90)); put(junction_box(.2, .16, .08, "cream", (3, 0)), w @ T(1.05, 1.70, 0)); put(chair(), T(-.92, 0, 5.95) @ R("y", 84)); solid((-.92, .4, 5.95), (.42, .8, .42))
    for i in range(6): put(cable_run([[(-1.84, 1.52, 5.3+i*.2), (-1.78, 1.72, 5.3+i*.2), (-1.5, 1.88, 5.35+i*.2)]], .007))


def receiver(w, h, d, scales, knobs):
    p = Part(); p.add("black", box(w, h, d, .006, .012), T(0, 0, -d/2)); p.add("black", box(w-.02, h-.02, .010, .002, .008), T(0, 0, .004)); p.add("bright", screw_corners(w-.05, h-.05, .009, .005))
    for n, x, y, ww, hh in scales: p.add("brass", box(ww+.03, hh+.03, .008, .002, .006), T(x, y, .012)); p.add("dials", quad(ww, hh, uv[n], .0165), T(x, y, 0)); p.add("needle_red", box(.002, hh*.8, .001, .0002), T(x+ww*.12, y, .0175)); p.add("glass", quad(ww, hh, z=.019), T(x, y, 0))
    for x, y, r in knobs: p.put(knob_(r), T(x, y, .009) @ R("z", (x*997+y*313) % 200-100))
    for s in (-1, 1): p.add("bright", sweep(fillet([(s*(w/2-.025), -h*.25, .008), (s*(w/2-.025), -h*.25, .045), (s*(w/2-.025), h*.25, .045), (s*(w/2-.025), h*.25, .008)], .012), .0055, 8))
    return p


def galley():
    """The galley to starboard: an electric range, a sink and everything that must not slide."""
    zc = 5.75; m = frame((1.12, 0, zc), (-1, 0, 0)); L = 1.55; g = Part(); g.add("black", box(L, .84, .62, .006), T(0, .42, -.31)); g.add("steel", box(L+.03, .035, .66, .005), T(0, .86, -.31))
    for x in (-.50, 0.0, .50): g.add("black", lathe([(0, .878), (.13, .878), (.135, .885), (.13, .892), (0, .892)], 36, .001), T(x, 0, -.30) @ R("x", -90)); [g.add("steel", torus(rr, .0025, 30, 5), T(x, .893, -.30) @ R("x", 90)) for rr in (.045, .08, .115)]
    for x in (-.39, .39): g.add("black", box(.70, .50, .02, .006), T(x, .40, .008)); g.add("bright", sweep(fillet([(x-.24, .58, .02), (x-.24, .58, .06), (x+.24, .58, .06), (x+.24, .58, .02)], .02), .010, 8)); g.add("steel", box(.10, .03, .03, .004), T(x+.27, .40, .03))
    for i in range(5): g.put(knob_(.022), T(-.60+i*.30, .75, .0)); 
    rail = [(-L/2+.02, .96, .0), (L/2-.02, .96, .0)]; g.add("bright", sweep(fillet([(-L/2+.03, .96, -.58), (-L/2+.03, .96, -.02), (L/2-.03, .96, -.02), (L/2-.03, .96, -.58)], .04), .009, 8)); [g.add("bright", cyl(.007, .09, 8), T(x, .875, -.02) @ R("x", -90)) for x in (-L/2+.06, -.25, .25, L/2-.06)]; put(g, m); solid((1.45, .5, zc), (.68, 1.0, L))
    put(saucepan(.13, .17, "bright", True), m @ T(-.50, .895, -.30) @ R("y", 200)); put(saucepan(.11, .11, "copper"), m @ T(.02, .895, -.29) @ R("y", -60)); put(crockery(2), m @ T(.50, .895, -.32) @ R("y", 30)); add("tea", disc(.10, .085, 30), m @ T(.02, .895, -.29) @ R("x", -90))
    # sink and draining board at the after end, shelves of tins, plates in a rack
    s = frame((1.12, 0, 6.98), (-1, 0, 0)); q = Part(); q.add("wood", box(.82, .80, .60, .005), T(0, .40, -.31)); hole = [(x, y) for x, y in rect(.42, .34, .04)][::-1]; q.add("bright", extrude(rect(.86, .64, .01), .03, .003, True, holes=[hole]), T(0, .80, -.31) @ R("x", -90)); q.add("bright", box(.42, .004, .34, .001), T(0, .66, -.31)); [q.add("bright", box(*z), T(*c)) for z, c in (((.004, .16, .34), (-.21, .74, -.31)), ((.004, .16, .34), (.21, .74, -.31)), ((.42, .16, .004), (0, .74, -.48)), ((.42, .16, .004), (0, .74, -.14)))]; [q.add("wood_dark", box(.36, .56, .014, .004), T(x, .42, .002)) for x in (-.2, .2)]; q.add("brass", sweep(fillet([(0, .83, -.56), (0, 1.05, -.56), (0, 1.05, -.40), (0, 1.0, -.38)], .05), .012, 10)); [q.put(cock(.06, "black"), T(x, .90, -.55) @ R("x", -90)) for x in (-.08, .08)]; put(q, s); solid((1.45, .5, 6.98), (.66, 1.0, .84))
    tin = lambda r, h, m1: Part().add(m1, lathe([(0, 0), (r, 0), (r*1.02, .004), (r, .008), (r, h-.008), (r*1.02, h-.004), (r*.97, h), (r*.94, h-.004), (0, h-.004)], 24, .0006), R("x", -90))
    for y, d in ((1.32, .20), (1.60, .20)):
        c = frame((RM.half(y)-.33, y, 6.0), (-1, 0, 0)); add("wood_dark", box(2.6, .02, d, .003), c); add("bright", sweep([(-1.3, .07, d/2-.01), (1.3, .07, d/2-.01)], .005, 8), c); x = -1.2
        while x < 1.15:
            r = .032+RM.rnd.random()*.03; h = .08+RM.rnd.random()*.09; put(tin(r, h, ("bright", "bright", "book_red", "green_paint", "cream", "copper")[int(RM.rnd.random()*6)]), c @ T(x+r, .010, RM.rnd.normal(0, .015))); x += 2*r+.012+(.15 if RM.rnd.random() < .12 else 0)
    c = frame((1.42, 1.12, 5.6), (-1, 0, 0)); add("bright", sweep([(-.75, 0, .10), (.75, 0, .10)], .008, 8), c); [put(ladle(i), c @ T(-.62+i*.21, -.005, .10)) for i in range(7)]
    f = T(0, 0, F+.036); put(sheet(uv["n_menu"], .19, .254, 3), f @ T(.66, 1.50, .002) @ R("x", 90)); RM.face("p_galley", .15, .046, f @ T(.66, 1.72, .002)); rack = Part(); [rack.add("wood_dark", box(.02, .24, .20, .003), T(x, 0, .10)) for x in (-.26, .26)]; [rack.add("wood_dark", box(.52, .02, .02, .003), T(0, y, z)) for y in (-.11, .11) for z in (.02, .19)]; [rack.put(crockery(0), T(-.21+i*.042, .0, .10) @ R("z", 88)) for i in range(11)]; put(rack, f @ T(1.15, 1.42, 0))
    for z in (5.4, 6.25): put(junction_box(.14, .16, .08, "black", (2, 1)), RM.hull(1, 1.02, z, .22))
    bin_ = Part(); bin_.add("steel", lathe([(0, 0), (.15, 0), (.17, .38), (.178, .385), (.165, .383), (.147, .01), (0, .01)], 32, .002), R("x", -90)); bin_.add("wood_dark", ball(.045, 10, 6), T(.04, .34, .02)); [bin_.add("orange_wood", ball(.042, 10, 7) if i % 2 else ball(.036, 10, 7), T(.09*math.cos(i*1.3), .33+.02*(i % 3), .09*math.sin(i*1.3)) @ S(1.2, .8, 1)) for i in range(8)]; put(bin_, T(.66, 0, 7.18)); solid((.66, .2, 7.18), (.36, .4, .36))


def ladle(i):
    p = Part(); L = .20+.03*(i % 3); p.add("bright", sweep([(0, .012, 0), (0, 0, .006), (0, -L, 0)], .0045, 7)); t = T(0, -L-.03, .01)
    if i % 3 == 0: p.add("bright", dome(.045, .03, 20, 5), t @ R("x", 60)); p.add("bright", torus(.045, .002, 22, 5), t @ R("x", 60))
    elif i % 3 == 1: p.add("steel", box(.07, .10, .003, .001), t @ T(0, -.02, 0))
    else: p.add("steel", ring(.03, .055, .003, 26, .0005), t @ R("x", 5))
    return p


def artificers():
    zc = (D+A)/2-.02; m = frame((-1.98, 0, zc), (1, 0, 0)); put(settee(2.4, .52, .43, .46), m); put(table(1.30, .60), T(-1.04, 0, zc) @ R("y", 90)); solid((-1.04, .55, zc), (.62, .5, 1.3)); solid((-1.7, .4, zc), (.6, .9, 2.5)); [pole(-.80, z, RM) for z in (zc-.60, zc+.60)]
    put(crockery(0), T(-1.05, .744, zc-.35)); put(mug(), T(-.90, .744, zc-.10) @ R("x", -90)); put(mug("blue_grey"), T(-1.2, .744, zc+.30) @ R("y", 70) @ R("x", -90)); put(book(.13, .19, .025, "book_green"), T(-1.0, .746, zc+.18) @ R("y", 25) @ R("x", -90)); put(sheet(uv["n_letter"], .15, .197, 12), T(-1.15, .746, zc+.0) @ R("y", 75)); put(bunk(1.95, .62, 91), frame((-1.86, 1.42, zc), (1, 0, 0))); [put(shackle_chain((-1.24, 1.44, zc+q), (-1.32, 2.0, zc+q), .012, .0028)) for q in (-.85, .85)]
    w = T(0, 0, D+.017); RM.face("p_era", .20, .057, w @ T(-.70, 1.88, 0)); put(coat(93, "cloth", 1.0), w @ T(-.62, 1.66, .02)); put(coat(94, "cloth_navy", .95), w @ T(-1.02, 1.64, .02)); RM.dial(.15, "glass", w @ T(-1.40, 1.55, 0), -20, needle_mat="needle_dark")
    # starboard: stores and heads behind panelling
    RM.wall(P+.02, D+.03, A-.03, 2.1, -1); 
    for z, n in ((8.15, "p_heads"), (9.45, "p_dsea")):
        d = T(P+.008, 0, z) @ R("y", -90); w_ = .58; add("wood_dark", box(w_+.10, 1.92, .03, .005), d @ T(0, .96, .012)); add("wood", box(w_, 1.84, .03, .006), d @ T(0, .94, .026)); [add("wood_dark", box(w_-.16, h, .012, .005), d @ T(0, y, .044)) for y, h in ((.50, .66), (1.36, .72))]; add("brass", ball(.022, 14, 8), d @ T(w_/2-.05, .98, .075)); add("brass", box(.035, .13, .006, .002), d @ T(w_/2-.05, .98, .043)); put(louvre(w_-.22, .12, 5, "wood_dark"), d @ T(0, .24, .05)); RM.face(n, .15, .046, d @ T(0, 1.80, .042))
    solid((1.2, 1, (D+A)/2), (1.6, 2.1, A-D)); b = T(0, 0, A-.014) @ R("y", 180); RM.face("p_f89", .09, .065, b @ T(.50, 1.90, .004)); put(junction_box(.2, .22, .09, "cream", (3, 1)), b @ T(.70, 1.66, 0)); put(switch_box(.14, .2, .08), b @ T(1.0, 1.6, 0)); RM.face("p_quiet", .20, .062, b @ T(.62, 1.38, .003))


def overhead():
    RM.longs((22, 46), 1.0, side=(-1,)); RM.longs((22, 42), 1.0, side=(1,)); RM.looms((-12, 12), 8); RM.cross_pipe(5.2, -1.1, 1.1, 2.05, .030, valves=((-.35, .13),)); RM.cross_pipe(8.6, -1.1, 1.1, 2.05, .034, valves=((.3, .14),)); RM.cross_pipe(9.9, -1.1, 1.1, 2.04, .022); RM.droppers(4, ys=(1.92, 2.0), xs=(.60, .9))
    RM.lamp("wireless", T(-1.02, 2.10, 5.95) @ R("x", 90), True, 1.0, 3.0, True); RM.lamp("galley", T(.82, 2.10, 5.95) @ R("x", 90), True, 1.1, 3.0, True); RM.lamp("passage", T(.04, 2.22, 7.65) @ R("x", 90), False, .55, 2.8, False); RM.lamp("mess", T(-1.0, 2.12, 8.8) @ R("x", 90), True, 1.0, 3.2, True); [RM.lamp(f"night{i}", T(x, 2.18, z) @ R("x", 90), False, .85, 2.8, i == 0, "red", .8) for i, (x, z) in enumerate(((0, 6.4), (-.2, 9.3)))]



def safety():
    """What the control room compartment needs in an emergency stands here, by the galley and the mess."""
    RM.leak("control_room_1", "Weeping flange over the galley", frame((1.02, 1.80, 6.65), (-.9, -.35, 0)), .12); RM.leak("control_room_2", "Weeping flange over the mess table", frame((-1.02, 1.80, 8.15), (.9, -.35, 0)), .12)
    RM.phone("control_room", T(-P-.05, 1.42, D+.02) @ T(-.10, 0, 0)); RM.extinguisher("control_room", T(-P-.14, .02, A-.12) @ R("y", 180))


if __name__ == "__main__":
    structure(); safety(); wireless(); galley(); artificers(); overhead(); RM.save(os.path.join(faces.HERE, "../offices_mesh.glb"))
