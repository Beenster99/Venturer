"""S-class crew space, between the torpedo room and the wardroom: the seamen's, petty officers' and artificers' messes and the
wash-place, then a watertight bulkhead. Bulkheads and the order of the messes are measured from the builder's drawings;
the furniture is an estimate. Run: python3 accommodation.py [--fast]"""
from borrow import *

F, A = -13.2, -4.8                       # torpedo room bulkhead, wardroom bulkhead
PO, ERA, WASH = -10.2, -8.1, -6.05       # where the petty officers' and artificers' messes and the wash-place begin
PX0, PX1 = .05, .76                      # the passage runs just to starboard of the centre line
RM = make("accommodation", F, A, seed=41); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add


def structure():
    bare(RM); RM.bulkhead(F, 1, ((PASS, .64, 1.74, .06),), (-1.75, -1.1, -.5, 1.15, 1.65), "white_used", below=.3); RM.bulkhead(A, -1, ((PASS, .66, 1.74, .05),), (-1.7, -1.05, -.45, 1.15, 1.65), "white_used", below=.3)
    add("lino", box(4.4, .02, A-F, .001), T(0, -.012, (A+F)/2)); RM.plates(PX0+.02, PX1-.02, F+.02, A-.02, "chequer", .69, .98); RM.floor()
    for z, a, b in ((F, .06, .74), (A, .06, .74)): [solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1)) for x0, x1 in ((-2.5, a), (b, 2.5))]
    solid((-1.85, 1, (F+A)/2), (.75, 2.2, A-F)); solid((1.72, 1, (F+A)/2), (1.5, 2.2, A-F))
    for z in (PO, ERA): RM.cross_wall(z, -2.2, PX0-.02, 2.2, 1, "white_used", "grey"); RM.cross_wall(z, PX1+.02, 2.2, 2.2, 1, "white_used", "grey"); [add("grey", box(.05, h, .06, .004), T(x, h/2, z)) for x, h in ((PX0-.03, 2.12), (PX1+.03, 2.02))]
    RM.cross_wall(WASH, -2.2, PX0-.02, 2.2, 1, "white_used", "grey"); RM.wall(PX0-.02, WASH, A-.05, 2.0, 1, "white_used", "grey"); solid((-.9, 1, (WASH+A)/2), (1.84, 2.2, A-WASH))


def crockery_on(places, y=.734):
    for x, z, a, c in places: put(mug(c) if isinstance(c, str) else crockery(c), T(x, y, z) @ R("y", a) @ (R("x", -90) if isinstance(c, str) else I4))


def seamen():
    """Two long tables hung from the deckhead with kit lockers to sit on, and more hammocks above; the men here sleep in turns."""
    zc = (F+PO)/2; L = 2.62
    for i in range(3): put(kitlocker(L/3-.015, .42, .44), frame((-1.80, 0, zc+(i-1)*L/3), (1, 0, 0)))
    for i in range(2): put(kitlocker(.86, .42, .27, 2), frame((-.31, 0, zc-.62+i*1.24), (-1, 0, 0)))
    solid((-1.75, .4, zc), (.6, .9, L)); solid((-.31, .22, zc), (.28, .46, 2.12)); m = T(-.98, 0, zc) @ R("y", 90); put(mess_table(2.35, .60), m); hung(RM, -.98, zc, .73, .60, 2.35); solid((-.98, .55, zc), (.60, .5, 2.35))
    # a berth hung over the settee, and beside it a shelf for the men's ditty boxes
    b = frame((-2.02, 0, PO-1.06), (1, 0, 0)); put(cot(1.90, .60, 47, "blanket"), b @ T(0, 1.12, .04)); [put(shackle_chain(tuple((b @ np.array([q, 1.14, .64, 1]))[:3]), tuple((b @ np.array([q, 1.72, .50, 1]))[:3]), .012, .0028)) for q in (-.85, .85)]
    s = frame((-1.98, 0, F+.50), (1, 0, 0)); add("teak", box(.86, .022, .34, .003), s @ T(0, 1.16, .14)); add("teak", box(.86, .05, .016, .003), s @ T(0, 1.195, .31)); [add("steel", sweep([(q, 1.15, .28), (q, .98, .02)], .008, 8), s) for q in (-.34, .34)]
    for q, h, c, t in ((-.29, .17, "teak", 4), (.01, .20, "wood_dark", -7), (.29, .15, "orange_wood", 3)): d = Part(); d.add(c, box(.25, h, .20, .005), T(0, h/2, 0)); d.add("brass", box(.254, .008, .204, .001), T(0, h*.70, 0)); d.add("brass", box(.028, .036, .006, .001), T(0, h*.66, .102)); put(d, s @ T(q, 1.171, .16) @ R("y", t))
    put(rolled(.72, "canvas"), s @ T(0, 1.46, .14))
    # the partition at the after end of the table: oilskins, a towel, the watch bill and somebody's picture of home
    w = T(0, 0, PO-.022) @ R("y", 180); put(coat(61, "cloth_oil", .95), w @ T(1.42, 1.70, .02)); put(coat(62, "cloth_navy", .9), w @ T(1.18, 1.72, .02)); put(coat(63, "cloth", .85), w @ T(.24, 1.70, .02)); add("orange_wood", box(.62, .045, .02, .003), w @ T(1.30, 1.74, .01))
    for k, (x, y, sx, sy, r) in enumerate(((.80, 1.62, .20, .264, 1), (.56, 1.66, .13, .171, -3), (.60, 1.44, .11, .145, 4))): put(sheet(uv[("n_menu", "n_letter", "paper")[k]], sx, sy, 40+k), w @ T(x, y, .004) @ R("z", r) @ R("x", 90))
    crockery_on(((-.88, -12.62, 0, 0), (-1.12, -12.22, 0, 0), (-.90, -11.55, 0, 1), (-1.10, -10.85, 0, 0), (-1.14, -12.55, 20, "enamel"), (-.84, -12.08, 200, "blue_grey"), (-.82, -11.10, 70, "enamel"), (-1.14, -11.30, 310, "enamel"), (-1.12, -11.95, 60, 2)))
    put(bottle(), T(-1.16, .734, -11.62)); put(sheet(uv["paper"], .30, .40, 31), T(-1.02, .737, -12.42) @ R("y", 95)); put(sheet(uv["n_letter"], .15, .197, 32), T(-.86, .737, -11.80) @ R("y", 80))
    for i, (x, z) in enumerate(((-.94, -11.35), (-.91, -11.32), (-.96, -11.28), (-.88, -11.38), (-1.02, -11.26))): add("paper", quad(.063, .088, z=.001+.0004*i), T(x, .7355, z) @ R("y", 47*i) @ R("x", -90))
    put(Part().add("bright", lathe([(0, 0), (.115, 0), (.12, .012), (.095, .20), (.10, .205), (.09, .203), (0, .19)], 32, .002), R("x", -90)).add("bright", sweep([(.10, .17, 0), (.19, .15, 0), (.20, .06, 0), (.11, .04, 0)], .008, 8)), T(-.98, .734, -10.62))      # tea fanny
    put(hammock(1.70, 51, True), T(-1.34, 1.96, zc-.30) @ R("y", 90)); [put(rolled(1.2, c), T(x, 1.62+.0*i, z) @ R("y", 90)) for i, (x, z, c) in enumerate(((1.50, -12.3, "canvas"),))]
    f = T(0, 0, F+.014); RM.phone("messes", f @ T(-.22, 1.38, 0)); RM.dial(.18, "clock", f @ T(-.22, 1.70, 0), 40, "bronze", needle_mat="needle_dark"); RM.extinguisher("messes", T(-.10, .02, F+.12)); put(junction_box(.2, .2, .1, "cream", (3, 1)), f @ T(1.0, 1.52, 0))
    for i in range(8): put(mug(("enamel", "blue_grey")[i % 2]), f @ T(-1.22+.085*i, 1.40, .10) @ R("z", 96+RM.rnd.normal(0, 7)) @ R("x", -90) @ T(0, -.02, -.04))
    add("orange_wood", box(.74, .04, .02, .003), f @ T(-.92, 1.46, .06)); put(sheet(uv["n_menu"], .17, .227, 6), f @ T(-.58, 1.70, .004) @ R("x", 90)); put(coat(33, "cloth_navy", .9), f @ T(-1.44, 1.52, .04))


def starboard():
    """Along the starboard side: bread and kit lockers, then cots in two tiers behind curtains, a man's height apart from the passage."""
    z = (F+PO)/2-.02; m = frame((1.58, 0, z), (-1, 0, 0)); L = 2.70; k = Part(); n = 5; w = L/n
    for i in range(n):
        for y, h in ((.36, .66), (1.06, .66)): x = (i+.5)*w-L/2; k.add("grey", box(w-.012, h, .02, .004), T(x, y, .60)); k.put(louvre(.26, .10, 5, "grey"), T(x, y+.20, .612)); k.add("brass", box(.012, .06, .018, .002), T(x+w*.34, y, .616)); k.add("brass", box(.10, .035, .004, .001), T(x, y+.05, .612))
    k.add("grey", box(L, 1.44, .56, .004), T(0, .72, .31)); k.add("teak", box(L+.02, .03, .62, .004), T(0, 1.455, .30)); put(k, m)
    for i, (x, w, h, c) in enumerate(((-1.05, .34, .22, "leather"), (-.62, .30, .20, "cloth_oil"), (.38, .40, .24, "teak"), (.92, .36, .20, "book_blue"))): b = Part(); b.add(c, box(w, h, .26, .008, .015), T(0, h/2, 0)); b.add("wood_dark" if i % 2 else "brass", box(w+.004, .012, .264, .002), T(0, h*.72, 0)); put(b, m @ T(x, 1.47, .34) @ R("y", RM.rnd.normal(0, 6)))
    for j, (z0, z1, cl) in enumerate(((PO, ERA, "cloth_green"), (ERA, A, "cloth_navy"))):
        for i in range(1 if j == 0 else 1):
            L = z1-z0-.16 if j == 0 else 1.92; zc = z0+.08+L/2; m = frame((1.56, 0, zc), (-1, 0, 0)); [put(cot(L-.06, .64, 20+j*4+int(y*3), "blanket" if j else "cloth_navy", True), m @ T(0, y, .02)) for y in (.56, 1.24)]; put(kitlocker(L-.04, .40, .54, 3), m @ T(0, 0, .34))
            [add("white_worn", cyl(.020, 1.95, 14, .001), m @ T(q*(L/2-.02), 0, .70) @ R("x", -90)) for q in (-1, 1)]; add("brass", sweep([(-L/2, 1.86, .70), (L/2, 1.86, .70)], .008, 8), m); [put(cloth(w, h, 4, .03, cl, 30+i*3+j*7+q, .05), m @ T(x, 1.85, .71)) for q, (x, w, h) in enumerate(((-L/2+.20, .32, 1.22), (L/2-.22, .36, .58 if j else 1.22)))]
    # the ladder of pipes and the battery ventilation valve that stand before the watertight bulkhead
    z = A-.62; k = Part(); k.add("grey", box(1.05, 1.90, .50, .006), T(0, .95, .30)); [k.add("grey", box(.48, .86, .014, .004), T(x, y, .556)) for x in (-.26, .26) for y in (.50, 1.42)]; [k.add("brass", box(.012, .06, .018, .002), T(x, y, .570)) for x in (-.06, .06) for y in (.55, 1.40)]; [k.put(louvre(.30, .12, 6, "grey"), T(x, 1.66, .564)) for x in (-.26, .26)]; put(k, frame((1.58, 0, z), (-1, 0, 0))); RM.face("p_dsea", .19, .054, frame((1.014, 1.24, z-.26), (-1, 0, 0)))


def small_mess(z0, z1, wood, cloth_, seed, name=None):
    """A mess for four to six: cots in two tiers over a cushioned locker to port, a hung table before them, a curtain to the passage."""
    zc = (z0+z1)/2; L = z1-z0-.12; m = frame((-2.02, 0, zc), (1, 0, 0))
    k = Part(); k.add(wood, box(L, .40, .56, .004), T(0, .20, .30)); [k.add("grey", box(L/3-.03, .30, .012, .004), T((i-1)*L/3, .20, .584)) for i in range(3)]; [k.add("brass", torus(.015, .003, 14, 6), T((i-1)*L/3+.18, .24, .594)) for i in range(3)]; k.put(cushion(L-.02, .56, .10, "leather"), T(0, .40, .30)); put(k, m)
    put(cot(L-.04, .60, seed, "blanket"), m @ T(0, 1.12, .04)); [put(shackle_chain(tuple((m @ np.array([q, 1.14, .64, 1]))[:3]), tuple((m @ np.array([q, 1.72, .50, 1]))[:3]), .012, .0028)) for q in (-L/2+.15, L/2-.15)]
    t = min(1.45, L-.35); put(mess_table(t, .56), T(-.92, 0, zc) @ R("y", 90)); hung(RM, -.92, zc, .73, .56, t); solid((-1.75, .4, zc), (.6, .9, L)); solid((-.92, .55, zc), (.56, .5, t)); put(kitlocker(.86, .42, .27, 2), frame((-.34, 0, zc), (-1, 0, 0))); solid((-.34, .22, zc), (.28, .46, .86))
    add("brass", sweep([(PX0-.04, 1.94, z0+.05), (PX0-.04, 1.94, z1-.05)], .010, 8)); put(cloth(.38, 1.84, 6, .035, cloth_, seed+5, .06), T(PX0-.04, 1.925, z0+.26) @ R("y", 90)); put(cloth(.26, 1.84, 5, .035, cloth_, seed+6, .06), T(PX0-.04, 1.925, z1-.20) @ R("y", 90))
    s = frame((-1.92, 0, zc), (1, 0, 0)); x = -.62
    add("wood", box(L-.3, .020, .15, .003), s @ T(0, 1.55, .02)); add("wood", box(L-.3, .05, .014, .003), s @ T(0, 1.575, .09))
    while x < .55: w = .018+RM.rnd.random()*.03; h = .14+RM.rnd.random()*.05; put(book(.11, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), s @ T(x, 1.56+h/2, .02) @ R("y", 90)); x += w+.003+(.12 if RM.rnd.random() < .1 else 0)


def messes():
    small_mess(PO+.05, ERA-.03, "orange_wood", "cloth_green", 60); small_mess(ERA+.05, WASH-.03, "grey", "cloth_navy", 70)
    crockery_on(((-.84, -9.55, 0, 0), (-1.04, -8.85, 0, 1), (-1.06, -9.30, 40, "enamel"), (-.80, -9.12, 190, "blue_grey"), (-.84, -7.42, 0, 0), (-1.02, -6.72, 0, 0), (-1.06, -7.12, 70, "enamel"), (-.78, -6.90, 220, "enamel")))
    put(sheet(uv["chart"], .30, .214, 3, .01), T(-.98, .736, -9.05) @ R("y", 84)); add("orange_wood", box(.30, .03, .30, .003), T(-.98, .750, -7.10+.0) @ R("y", 14)); add("baize", box(.24, .004, .24, .001), T(-.98, .767, -7.10) @ R("y", 14))      # a draughts board
    for i in range(9): q = T(-.98, .770, -7.10) @ R("y", 14) @ T(-.105+.03*(i*5 % 8), 0, -.105+.03*(i*3 % 8)); add("wood_dark" if i % 2 else "canvas", cyl(.011, .007, 16, .001), q @ R("x", -90))
    for z, n, c1, c2 in ((PO, "p_mess", "cloth", "cloth_navy"), (ERA, "p_era", "cloth_oil", "cloth")): w = T(0, 0, z+.022); RM.face(n, .19, .054, w @ T(-.46, 1.92, 0)); put(coat(int(-z*10), c1, .95), w @ T(-.26, 1.72, .02)); put(coat(int(-z*10)+1, c2, .9), w @ T(-1.30, 1.70, .02)); RM.dial(.16, "glass" if z == PO else "clock", w @ T(-.80, 1.66, 0), 50, "bronze", needle_mat="needle_dark")
    # the wash-place door
    d = T(PX0-.006, 0, (WASH+A)/2-.02) @ R("y", 90); add("grey", box(.64, 1.86, .03, .005), d @ T(0, .95, .012)); add("white_worn", box(.55, 1.76, .03, .006), d @ T(0, .93, .026)); add("brass", ball(.022, 14, 8), d @ T(.21, .95, .062)); put(louvre(.32, .14, 6, "white_worn"), d @ T(0, .32, .043)); RM.face("p_heads", .15, .046, d @ T(0, 1.56, .043))


def overhead():
    RM.longs((23, 50), 1.0); RM.looms((13,), 9)
    for z, r, v in ((-12.6, .030, (-.32, .13)), (-9.7, .024, (.24, .12)), (-7.6, .030, (-.30, .13)), (-5.4, .026, (.26, .12))): RM.cross_pipe(z, -1.05, 1.05, 1.96, r, "white_worn", valves=(v,))
    RM.droppers(5, F+.5, WASH-.4, ys=(1.80, 1.88), xs=(.62, .90)); RM.boxes(2, y=(1.42, 1.60), z0=F+.3, z1=PO-.2, side=(-1,), out=.16)
    # the ventilation trunk of riveted sheet, as in the control room
    z = F+.05
    while z < A-.2:
        e = min(z+1.28, A-.05); m = frame((1.36, 1.74, (z+e)/2), (-1, -.55, 0)); p = Part(); p.add("white_worn", box(e-z-.010, .20, .17, .008, .02)); p.add("white_worn", box(.034, .23, .20, .003, .02), T((e-z)/2-.02, 0, 0)); p.add("steel", merge([rivet(.006).moved(T((e-z)/2-.02, q, .101)) for q in np.arange(-.08, .1, .04)])); put(p, m)
        [put(louvre(.20, .12), m @ T(q, 0, .086)) for q in (-.30, .30) if e-z > .9]; z = e
    RM.leak("messes_1", "Weeping flange over the mess table", frame((-.98, 1.70, -12.85), (.9, -.3, .3)), .12); RM.leak("messes_2", "Weeping flange over the berths", frame((.94, 1.76, -8.00), (-.9, -.3, 0)), .12)
    RM.lamp("seamen", T(-.62, 2.0, -11.55) @ R("x", 90), True, 1.1, 3.6, True); RM.lamp("po", T(-.62, 1.98, -9.1) @ R("x", 90), True, .95, 3.0, True); RM.lamp("era", T(-.62, 1.98, -7.2) @ R("x", 90), True, .95, 3.0, True); RM.lamp("flat", T(.42, 2.08, -5.55) @ R("x", 90), False, .6, 2.8, True)
    [RM.lamp(f"night{i}", T(x, 2.06, z) @ R("x", 90), False, .85, 2.8, True, "red", .8) for i, (x, z) in enumerate(((.30, -11.9), (.42, -7.9)))]


if __name__ == "__main__": structure(); seamen(); starboard(); messes(); overhead(); save(RM)
