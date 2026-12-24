"""S-class wireless office and galley, between the control room and the engine room. The two bulkheads and the passage are measured from the
builder's drawings; what stands in the space is an estimate. Run: python3 offices.py [--fast]"""
from borrow import *
O = u_class("offices")                   # borrowed from, never run

F, A, P = 3.3, 5.4, .38                  # control room partition, engine room bulkhead, edge of the wireless office
RM = make("offices", F, A, seed=98); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add


def structure():
    bare(RM); RM.bulkhead(A, -1, ((0, .64, 1.74, .06),), (-1.8, -1.2, -.6, .6, 1.2, 1.8), "white_used", below=.3); RM.plates(-.34, .98, F+.02, A-.02, "chequer", .66, 1.02); [add("lino", box(1.4, .02, A-F, .001), T(x, -.012, (A+F)/2)) for x in (-1.05, 1.60)]; RM.floor()
    r = R0-.05; a = np.linspace(0, math.pi, 49); hole = [(.05, .02), (.05, 1.80), (.75, 1.80), (.75, .02)]; add("white_worn", extrude([(r*math.cos(t), r*math.sin(t)) for t in a], .012, .001, holes=[hole]), T(0, 0, F+.02))
    for x0, x1, z in ((-2.5, .05, F), (.75, 2.5, F), (-2.5, -.33, A), (.33, 2.5, A)): solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1))
    for s in (-1, 1): solid((s*1.95, 1, (F+A)/2), (.7, 2.2, A-F))


def wireless():
    borrow(O, RM, .02, 0, -1.22, paint=dict(grey="orange_wood"), F=F+1.22, A=A+1.22, P=P); O.wireless()


def galley():
    """A coal-black electric range and a wooden sink, with everything on hooks: food for forty-eight from a space a man can touch both sides of."""
    m = frame((1.14, 0, 4.42), (-1, 0, 0)); L = 1.72; g = Part(); g.add("black", box(1.06, .84, .60, .008), T(.31, .42, -.31)); g.add("steel", box(1.10, .035, .64, .005), T(.31, .86, -.31)); g.add("teak", box(.62, .84, .58, .004), T(-.54, .42, -.31)); g.add("teak", box(.64, .04, .64, .004), T(-.54, .86, -.31))
    for x in (.02, .50): g.add("black", lathe([(0, .878), (.16, .878), (.165, .886), (.16, .894), (0, .894)], 36, .001), T(x, 0, -.30) @ R("x", -90)); [g.add("steel", torus(q, .0028, 30, 5), T(x, .895, -.30) @ R("x", 90)) for q in (.05, .09, .13)]
    for x in (.06, .57):               # oven doors with bright strap hinges
        g.add("black", box(.44, .52, .022, .008), T(x, .40, .010)); [g.add("bright", box(.20, .030, .010, .002), T(x-.12, y, .026)) for y in (.24, .56)]; g.add("bright", sweep(fillet([(x+.15, .30, .02), (x+.15, .30, .06), (x+.15, .50, .06), (x+.15, .50, .02)], .02), .009, 8)); g.add("bronze", box(.12, .04, .006, .002), T(x, .44, .023))
    [g.put(O.O.knob_(.024), T(-.10+i*.20, .76, .0)) for i in range(5)]; g.add("dark", box(.44, .004, .36, .001), T(-.54, .884, -.31)); g.add("bright", box(.40, .008, .32, .002), T(-.54, .884, -.31)); [g.add("wood_dark", box(.27, .62, .014, .004), T(x, .42, .004)) for x in (-.68, -.40)]; [g.add("brass", torus(.015, .003, 14, 6), T(x, .50, .016)) for x in (-.58, -.50)]
    g.add("brass", sweep(fillet([(-.54, .88, -.56), (-.54, 1.12, -.56), (-.54, 1.12, -.38), (-.54, 1.06, -.38)], .05), .012, 9)); [g.put(cock(.07, "black"), T(-.54+q, .95, -.56) @ R("x", -90)) for q in (-.10, .10)]; g.add("bright", sweep(fillet([(-.20, .97, -.58), (-.20, .97, -.02), (.82, .97, -.02), (.82, .97, -.58)], .04), .010, 8)); [g.add("bright", cyl(.007, .10, 8), T(x, .875, -.02) @ R("x", -90)) for x in (-.14, .31, .76)]; put(g, m); solid((1.48, .5, 4.42), (.70, 1.0, L))
    put(saucepan(.15, .24, "copper", True), m @ T(.02, .895, -.30) @ R("y", 200)); put(saucepan(.13, .13, "bright"), m @ T(.50, .895, -.29) @ R("y", -50)); add("tea", disc(.12, .10, 30), m @ T(.50, .895, -.29) @ R("x", -90)); put(crockery(2), m @ T(-.72, .884, -.22) @ R("y", 30)); [put(mug(("enamel", "blue_grey")[i % 2]), m @ T(-.30, .884, -.52+i*.11) @ R("x", -90)) for i in range(4)]
    for y in (1.28, 1.56):
        c = frame((RM.half(y)-.32, y, 4.38), (-1, 0, 0)); add("teak", box(1.75, .022, .20, .003), c); add("bright", sweep([(-.86, .07, .09), (.86, .07, .09)], .005, 8), c); x = -.82
        while x < .74: r = .032+RM.rnd.random()*.032; h = .08+RM.rnd.random()*.09; put(Part().add(("bright", "book_red", "green_paint", "cream", "copper", "book_blue")[int(RM.rnd.random()*6)], lathe([(0, 0), (r, 0), (r*1.02, .004), (r, .008), (r, h-.008), (r*1.02, h-.004), (r*.97, h), (0, h-.002)], 24, .0006), R("x", -90)), c @ T(x+r, .010, 0)); x += 2*r+.012
    c = frame((1.40, 1.16, 4.55), (-1, 0, 0)); add("bright", sweep([(-.62, 0, .10), (.62, 0, .10)], .008, 8), c); [put(O.O.ladle(i), c @ T(-.54+i*.18, -.005, .10)) for i in range(7)]
    f = T(0, 0, F+.036); put(sheet(uv["n_menu"], .19, .254, 3), f @ T(1.02, 1.46, .002) @ R("x", 90)); RM.face("p_galley", .15, .046, f @ T(1.02, 1.70, .002))
    # a hanging net of bread over the passage, and potatoes in a sack
    n = Part(); q = np.random.default_rng(5)
    for i in range(9): n.add("teak", ball(.09, 14, 9), T(q.normal(0, .10), -.10-.055*(i//3)+q.normal(0, .01), -.30+.30*(i % 3)+q.normal(0, .02)) @ R("y", q.random()*90) @ S(.85, .62, 1.35))
    for i in range(7): x = (i-3)*.075; n.add("rope", sweep([(x, .02, -.52), (x*1.15, -.20-.05*math.cos(x*8), -.30), (x*1.15, -.27-.05*math.cos(x*8), 0), (x*1.15, -.20-.05*math.cos(x*8), .30), (x, .02, .52)], .0032, 5))
    for z in np.linspace(-.42, .42, 10): d = .05+.24*math.cos(z*2.7)**.7; n.add("rope", sweep([(-.24, .0, z), (-.27, -d*.6, z), (-.14, -d-.03, z), (0, -d-.05, z), (.14, -d-.03, z), (.27, -d*.6, z), (.24, .0, z)], .0032, 5))
    put(n, T(-1.02, 2.0, 4.10) @ S(.8))


def rest():
    b = T(0, 0, A-.014) @ R("y", 180); RM.face("p_f89", .09, .065, b @ T(0, 1.94, .004)); put(switch_box(.14, .2, .08), b @ T(-.62, 1.56, 0)); RM.face("p_quiet", .19, .059, b @ T(-.60, 1.32, .003)); put(junction_box(.18, .22, .09, "cream", (3, 1)), b @ T(-.92, 1.62, 0)); put(coat(94, "cloth", .9), b @ T(-.90, 1.30, .02) @ S(.8))
    RM.longs((26, 50), 1.0); RM.looms((-11, 11), 8); RM.cross_pipe(3.75, -1.0, 1.0, 1.97, .028, "white_worn", valves=((.32, .13),)); RM.cross_pipe(5.1, -1.0, 1.0, 1.98, .034, "white_worn", valves=((-.36, .14),)); RM.droppers(2, ys=(1.80, 1.88), xs=(.70, .9))
    RM.lamp("wireless", T(-.86, 1.90, 4.62) @ R("x", 90), False, .85, 2.8, True); RM.lamp("galley", T(.80, 1.92, 4.42) @ R("x", 90), True, .85, 2.8, True); RM.lamp("night0", T(.05, 2.08, 4.9) @ R("x", 90), False, .8, 2.6, True, "red", .8)


if __name__ == "__main__": structure(); wireless(); galley(); rest(); save(RM)
