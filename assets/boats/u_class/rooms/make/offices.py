"""U-class wireless office and galley, two alcoves abaft the after periscope. The space is measured from a published side view; what stands
in it is an estimate. Run: python3 offices.py [--fast]"""
from borrow import *
import offices as O                      # the T-class script; this one is run, never imported

F, A, P = 4.6, 6.4, .38
RM = make("offices", F, A, seed=98); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add


def structure():
    RM.shell(); RM.bulkhead(A, -1, ((0, .66, 1.76, .06),), (-1.8, -1.2, -.6, .6, 1.2, 1.8), below=.3); RM.plates(-.62, .62, F+.02, A-.02, "chequer", .62, .88); [add("lino", box(1.5, .02, A-F, .001), T(s*1.36, -.012, (A+F)/2)) for s in (-1, 1)]; RM.floor()
    r = 2.21; hole = [(-.36, .02), (-.36, 1.86), (.36, 1.86), (.36, .02)]; a = np.linspace(0, math.pi, 49); add("cream", extrude([(r*math.cos(t), r*math.sin(t)) for t in a], .012, .001, holes=[hole]), T(0, 0, F+.02))
    for s in (-1, 1): solid((s*1.43, 1.2, F), (2.1, 2.6, .12)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1)); solid((s*1.95, 1, (F+A)/2), (.7, 2.2, A-F))


def wireless():
    m = frame((-1.38, 0, 5.52), (1, 0, 0)); L = 1.62; add("grey", box(L, .035, .56, .004), m @ T(0, .74, -.16)); add("grey", box(L, .70, .03, .004), m @ T(0, .36, -.38)); [add("grey", box(.04, .72, .50, .004), m @ T(x, .36, -.16)) for x in (-L/2+.02, L/2-.02, .10)]; solid((-1.52, .5, 5.52), (.62, .9, L))
    [add("wood", box(.62, .16, .012, .003), m @ T(.45, y, .10)) for y in (.62, .43, .24)]; [add("brass", torus(.015, .003, 14, 6), m @ T(.45, y, .110)) for y in (.62, .43, .24)]
    put(O.receiver(.62, .40, .30, (("scale_a", 0, .11, .34, .073),), ((-.22, -.02, .035), (-.08, -.03, .022), (.05, -.02, .035), (.20, -.03, .022), (-.20, -.13, .015), (-.08, -.13, .015), (.08, -.13, .015), (.20, -.13, .015))), m @ T(-.46, .965, -.10))
    put(O.receiver(.62, .34, .30, (("scale_b", -.12, .06, .26, .056),), ((.16, .05, .05), (-.22, -.09, .022), (-.08, -.09, .022), (.06, -.10, .015), (.20, -.10, .015))), m @ T(-.46, 1.345, -.10))
    put(O.receiver(.70, .62, .34, (("scale_a", -.13, .20, .30, .064), ("scale_b", -.13, .06, .30, .064)), ((.19, .16, .055), (.19, -.02, .04), (-.24, -.12, .028), (-.10, -.12, .028), (.04, -.12, .028), (-.24, -.23, .018), (-.10, -.23, .018), (.04, -.23, .018), (.20, -.23, .018))), m @ T(.30, 1.20, -.14)); add("grey", box(.72, .14, .34, .004), m @ T(.30, .825, -.31))
    b = m @ T(-.20, .7585, .06); ky = Part(); ky.add("wood_dark", box(.10, .012, .16, .003), T(0, .006, 0)); ky.add("brass", box(.012, .010, .12, .002), T(0, .036, 0)); [ky.add("brass", box(.008, .03, .02, .001), T(x, .025, -.01)) for x in (-.012, .012)]; ky.add("black", lathe([(0, 0), (.018, 0), (.02, .008), (.012, .016), (0, .018)], 20, .001), T(0, .041, .055) @ R("x", -90)); put(ky, b)
    put(sheet(uv["n_signal"], .20, .152, 9), m @ T(-.50, .759, .03)); put(mug("blue_grey"), m @ T(.60, .758, .03) @ R("x", -90)); add("orange_wood", sweep([(-.40, .765, .02), (-.30, .765, .06)], .0036, 6), m)
    put(chair(), T(-.76, 0, 5.40) @ R("y", 84)); solid((-.76, .4, 5.40), (.42, .8, .42)); w = T(0, 0, A-.017) @ R("y", 180); RM.dial(.19, "clock", w @ T(.66, 1.66, 0), 95, needle_mat="needle_dark"); put(sheet(uv["n_wt"], .17, .195, 9), w @ T(.62, 1.38, .002) @ R("x", 90)); RM.face("p_wt", .18, .054, w @ T(.64, 1.84, .002)); put(junction_box(.2, .16, .08, "cream", (3, 0)), w @ T(1.0, 1.50, 0))
    add("brass", sweep([(-P-.04, 1.88, F+.06), (-P-.04, 1.88, A-.06)], .008, 8)); put(cloth(.30, 1.80, 6, .035, "cloth_navy", 71, .04), T(-P-.04, 1.87, F+.24) @ R("y", 90))
    [put(cable_run([[(-1.72, 1.52, 4.95+i*.2), (-1.66, 1.68, 4.95+i*.2), (-1.42, 1.80, 5.0+i*.2)]], .007)) for i in range(6)]


def galley():
    borrow(O, RM, .06, 0, -.24, paint=dict(black="enamel", wood_dark="grey"), F=F+.24)
    m = frame((1.12, 0, 5.50), (-1, 0, 0)); L = 1.44; g = Part(); g.add("enamel", box(L, .84, .60, .006), T(0, .42, -.31)); g.add("steel", box(L+.03, .035, .64, .005), T(0, .86, -.31))
    for x in (-.48, -.05): g.add("black", lathe([(0, .878), (.15, .878), (.155, .885), (.15, .892), (0, .892)], 36, .001), T(x, 0, -.30) @ R("x", -90)); [g.add("steel", torus(q, .0025, 30, 5), T(x, .893, -.30) @ R("x", 90)) for q in (.05, .09, .13)]
    g.add("black", box(.62, .50, .02, .006), T(-.30, .40, .008)); g.add("bright", sweep(fillet([(-.52, .58, .02), (-.52, .58, .06), (-.08, .58, .06), (-.08, .58, .02)], .02), .010, 8)); g.add("grey", box(.56, .60, .02, .006), T(.38, .42, .008)); g.add("brass", torus(.016, .003, 14, 6), T(.18, .44, .022)); [g.put(O.knob_(.022), T(-.56+i*.18, .75, 0)) for i in range(3)]
    g.add("bright", box(.42, .010, .36, .003), T(.38, .882, -.31)); g.add("dark", box(.34, .004, .28, .001), T(.38, .888, -.31)); g.add("bright", sweep(fillet([(.38, .88, -.55), (.38, 1.08, -.55), (.38, 1.08, -.38), (.38, 1.02, -.38)], .04), .010, 9)); g.add("bright", sweep(fillet([(-L/2+.03, .96, -.58), (-L/2+.03, .96, -.02), (.12, .96, -.02), (.12, .96, -.58)], .04), .009, 8)); put(g, m); solid((1.45, .5, 5.50), (.66, 1.0, L))
    put(saucepan(.14, .19, "bright", True), m @ T(-.48, .895, -.30) @ R("y", 200)); put(crockery(2), m @ T(-.05, .895, -.30) @ R("y", 30)); [put(mug(), m @ T(.60, .882, -.52+i*.10) @ R("x", -90)) for i in range(3)]
    for y in (1.26, 1.54):
        c = frame((RM.half(y)-.30, y, 5.5), (-1, 0, 0)); add("grey", box(1.5, .02, .18, .003), c); add("bright", sweep([(-.75, .07, .08), (.75, .07, .08)], .005, 8), c); x = -.70
        while x < .62: r = .032+RM.rnd.random()*.03; h = .08+RM.rnd.random()*.08; put(Part().add(("bright", "book_red", "green_paint", "cream", "copper", "book_blue")[int(RM.rnd.random()*6)], lathe([(0, 0), (r, 0), (r*1.02, .004), (r, .008), (r, h-.008), (r*1.02, h-.004), (r*.97, h), (0, h-.002)], 24, .0006), R("x", -90)), c @ T(x+r, .010, 0)); x += 2*r+.012
    c = frame((1.36, 1.10, 5.3), (-1, 0, 0)); add("bright", sweep([(-.45, 0, .10), (.45, 0, .10)], .008, 8), c); [put(O.ladle(i), c @ T(-.36+i*.20, -.005, .10)) for i in range(4)]
    f = T(0, 0, F+.036); put(sheet(uv["n_menu"], .19, .254, 3), f @ T(.60, 1.46, .002) @ R("x", 90)); RM.face("p_galley", .15, .046, f @ T(.60, 1.70, .002))


def rest():
    b = T(0, 0, A-.014) @ R("y", 180); RM.face("p_f89", .09, .065, b @ T(0, 1.94, .004)); RM.phone("control_room", b @ T(-.56, 1.40, 0)); RM.extinguisher("control_room", b @ T(-.50, .30, .08)); put(switch_box(.14, .2, .08), b @ T(-.86, 1.56, 0)); RM.face("p_quiet", .19, .059, b @ T(-.58, 1.66, .003))
    RM.leak("control_room_1", "Weeping flange over the galley", frame((.92, 1.70, 6.05), (-.9, -.35, 0)), .12); RM.leak("control_room_2", "Weeping flange over the wireless", frame((-.92, 1.72, 4.95), (.9, -.35, 0)), .12)
    RM.longs((26, 50), 1.0); RM.looms((-11, 11), 8); RM.cross_pipe(5.0, -1.0, 1.0, 1.93, .028, valves=((.32, .13),)); RM.droppers(2, ys=(1.78, 1.86), xs=(.66, .9))
    RM.lamp("wireless", T(-.86, 1.86, 5.75) @ R("x", 90), False, .80, 2.8, True); RM.lamp("galley", T(.80, 1.88, 5.50) @ R("x", 90), True, .85, 2.8, True); RM.lamp("night0", T(.05, 2.06, 5.9) @ R("x", 90), False, .8, 2.6, True, "red", .8)


if __name__ == "__main__": structure(); wireless(); galley(); rest(); save(RM)
