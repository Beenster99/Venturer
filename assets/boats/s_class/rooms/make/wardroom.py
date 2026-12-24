"""S-class wardroom. A watertight bulkhead stands before it and none behind it: it opens straight into the control room, as the builder's drawings
show. The furniture is an estimate. Run: python3 wardroom.py [--fast]"""
from borrow import *
import quarters

F, A = -4.8, -2.3                        # watertight bulkhead, control room partition
PX0, PX1 = .05, .76                      # the passage runs just to starboard of the centre line
RM = make("wardroom", F, A, seed=43); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add


def structure():
    bare(RM); RM.bulkhead(F, 1, ((PASS, .66, 1.74, .05),), (-1.7, -1.05, -.45, 1.15, 1.65), "white_used", below=.3); RM.door_leaf(PASS, F+.03, 1, .66, 1.74, .05, 1, 93, "white_used", "messes_wardroom", "Door to the messes")
    # the after partition is the control room's own; this is its forward face, panelled
    r = R0-.05; a = np.linspace(0, math.pi, 49); hole = [(-.75, .02), (-.75, 1.80), (-.05, 1.80), (-.05, .02)]; m = T(0, 0, A-.02) @ R("y", 180); add("white_worn", extrude([(r*math.cos(t), r*math.sin(t)) for t in a], .012, .001, holes=[hole]), m)
    add("orange_wood", sweep([(-.79, 0, .02), (-.79, 1.84, .02), (-.01, 1.84, .02), (-.01, 0, .02)], section=[(-.035, -.012), (.035, -.012), (.035, .012), (-.035, .012)], up=(0, 0, 1)), m)
    add("lino", box(4.4, .02, A-F, .001), T(0, -.012, (A+F)/2)); RM.plates(PX0+.02, PX1-.02, F+.02, A-.02, "chequer", .69, .82); RM.floor()
    [solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1)) for z, a, b in ((F, .06, .74), (A, .05, .75)) for x0, x1 in ((-2.5, a), (b, 2.5))]; solid((-1.85, 1, (F+A)/2), (.75, 2.2, A-F)); solid((1.72, 1, (F+A)/2), (1.5, 2.2, A-F))


def wardroom():
    """Four officers live in eight feet of the boat: settees that are also beds round one table, and the captain's cot across the passage."""
    z0, z1 = F+.06, A-.06; zc = (z0+z1)/2; L = z1-z0; wood = dict(wood="orange_wood")
    m = frame((-1.86, 0, zc), (1, 0, 0)); put(settee(L-.04, .54, .42, .44), m, wood); solid((-1.55, .4, zc), (.62, .9, L)); put(settee(.80, .46, .42, .40, True, True), T(-.82, 0, z0+.02), wood); solid((-.82, .4, z0+.25), (.82, .8, .5))
    put(table(1.28, .66, .73, "baize", .010, True), T(-.90, 0, zc+.28) @ R("y", 90), wood); solid((-.90, .5, zc+.28), (.66, .8, 1.28)); put(chair(), T(-.30, 0, zc+.42) @ R("y", -86)); solid((-.32, .4, zc+.42), (.42, .8, .42)); put(cloth(.42, .58, 3, .03, "cloth_navy", 40, .15), T(-.10, .88, zc+.42) @ R("y", -90))
    put(sheet(uv["chart"], .52, .371, 3, .012), T(-.94, .736, zc+.55) @ R("y", 94)); put(sheet(uv["n_signal"], .19, .145, 4), T(-.76, .746, zc+.14) @ R("y", 60)); put(book(.16, .22, .035, "book_navy"), T(-1.06, .737, zc+.02) @ R("y", 14) @ R("x", -90)); put(mug("enamel"), T(-.70, .734, zc-.08) @ R("y", 200) @ R("x", -90)); put(mug("blue_grey"), T(-1.14, .734, zc+.82) @ R("x", -90)); put(bottle("green_enamel"), T(-1.16, .734, zc+.24))
    put(Part().add("brass", lathe([(0, 0), (.045, 0), (.055, .022), (.050, .024), (.042, .006), (0, .006)], 28, .0006), R("x", -90)), T(-.70, .734, zc+.80)); [add("bright", sweep([(-1.08, .742, zc+.43), q], .003, 6)) for q in ((-.96, .742, zc+.63), (-.93, .742, zc+.49))]
    put(bunk(1.84, .58, 44, "blanket"), frame((-1.72, 1.20, zc), (1, 0, 0))); [put(shackle_chain((-1.12, 1.22, zc+q), (-1.20, 1.84, zc+q), .012, .0028)) for q in (-.84, .84)]
    # glass-fronted bookcase and the officers' pistols on the bulkhead before the control room
    b = T(0, 0, A-.014) @ R("y", 180); k = Part(); k.add("orange_wood", box(.70, .56, .18, .004), T(0, 0, .09)); [k.add("glass", box(.30, .48, .004, .001), T(q*.165, 0, .188)) for q in (-1, 1)]; [k.add("orange_wood", box(w, h, .014, .002), T(x, y, .190)) for x, y, w, h in ((-.33, 0, .03, .54), (0, 0, .03, .54), (.33, 0, .03, .54), (0, .26, .69, .03), (0, -.26, .69, .03), (0, 0, .69, .012))]
    for y in (-.24, .012):
        x = -.30
        while x < .27: w = .018+RM.rnd.random()*.03; h = .15+RM.rnd.random()*.05; k.put(book(.11, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), T(x, y+h/2, .13) @ R("y", 90)); x += w+.003
    put(k, b @ T(.62, 1.40, 0)); RM.extinguisher("wardroom", b @ T(.12, .40, .08)); RM.face("p_f60", .09, .065, b @ T(.12, 1.95, .004)); put(junction_box(.18, .2, .09, "cream", (3, 1)), b @ T(1.22, 1.40, 0))
    w = T(0, 0, F+.02); RM.dial(.17, "clock", w @ T(-.38, 1.62, 0), -60, "bronze", needle_mat="needle_dark"); RM.dial(.17, "glass", w @ T(-.62, 1.62, 0), 50, "bronze", needle_mat="needle_dark"); RM.dial(.17, "depth", w @ T(-.86, 1.62, 0), 80, "bronze"); RM.face("p_wardroom", .17, .052, w @ T(-.62, 1.86, 0))
    quarters.officers_wall(RM, uv, T(0, 0, F+.075), x1=.02, seed=3, rack_at=-.75)
    # half-height panelling and a curtain towards the passage
    for a, e in ((z0, z0+.30), (z1-.26, z1)): RM.wall(PX0-.02, a, e, 1.96, 1, "orange_wood", "wood"); RM.wall(PX0-.06, a, e, 1.96, -1, "orange_wood", "wood", solid=False)
    add("brass", sweep([(PX0-.04, 1.90, z0+.28), (PX0-.04, 1.90, z1-.25)], .010, 8)); put(cloth(.36, 1.80, 6, .035, "cloth_green", 50, .06), T(PX0-.04, 1.885, z0+.50) @ R("y", 90))
    # the captain, to starboard, never more than two steps from the periscope
    Lc = 1.90; m = frame((1.56, 0, z1-Lc/2-.02), (-1, 0, 0)); put(bunk(Lc-.04, .64, 60, "blanket"), m @ T(0, .66, 0)); k = Part(); k.add("orange_wood", box(Lc, .56, .60, .004), T(0, .28, .34)); [k.add("wood", box(Lc/3-.03, .22, .014, .004), T((i-1)*Lc/3, y, .647)) for i in range(3) for y in (.15, .41)]; [k.add("brass", box(.07, .02, .010, .002), T((i-1)*Lc/3, y+.04, .658)) for i in range(3) for y in (.15, .41)]; put(k, m)
    add("orange_wood", box(Lc, .11, .026, .004), m @ T(0, .71, .65)); add("brass", sweep([(-Lc/2, 1.88, .70), (Lc/2, 1.88, .70)], .008, 8), m); [put(cloth(w, 1.18, 5, .03, "cloth_green", 61+i, .05), m @ T(x, 1.87, .70)) for i, (x, w) in enumerate(((Lc/2-.2, .34), (-Lc/2+.16, .28)))]; s = m @ T(0, 1.22, -.02); add("orange_wood", box(1.2, .022, .16, .003), s @ T(-.2, 0, .08)); x = -.74
    while x < .3: w = .02+RM.rnd.random()*.03; h = .15+RM.rnd.random()*.06; put(book(.12, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), s @ T(x, .011+h/2, .08) @ R("y", 90)); x += w+.004
    RM.phone("wardroom", frame((PX0-.018, 1.38, z0+.16), (1, 0, 0))); put(sheet(uv["n_letter"], .15, .197, 41), m @ T(-.2, .86, .42) @ R("y", 24)); RM.dial(.16, "compass", m @ T(.80, 1.48, .12), 0, "bronze"); RM.dial(.16, "depth", m @ T(.62, 1.52, .10), 60, "bronze")
    add("orange_wood", box(.60, 1.90, .04, .004), T(1.16, .95, z1-Lc-.05)); solid((1.4, 1, z0+.25), (1.0, 2.2, .5))


def overhead():
    RM.longs((23, 50), 1.0); RM.looms((13,), 9); RM.cross_pipe(-3.6, -1.05, 1.05, 1.98, .028, "white_worn", valves=((-.3, .12),))
    p, g = lampshade(.34, .20); zc = (F+A)/2+.25; m = T(-.92, 1.88, zc); add("cable", sweep([(-.92, 2.07, zc), (-.92, 1.89, zc)], .005, 6)); put(p, m); RM.node("Lamp_white_wardroom", m, None, g, lamp="shade", energy=1.6, range=3.4, shadow=1, offset=0.0, drop=.13)
    RM.leak("wardroom_1", "Weeping flange over the captain's berth", frame((.96, 1.78, -3.05), (-.9, -.3, 0)), .12); RM.leak("wardroom_2", "Weeping flange over the settee", frame((-.96, 1.70, -2.85), (.9, -.3, -.2)), .12)
    RM.lamp("captain", frame((1.60, 1.52, -2.62), (-1, -.3, 0)), False, .45, 2.0, False, scale=.7); RM.lamp("night0", T(.42, 2.06, -3.9) @ R("x", 90), False, .85, 2.8, True, "red", .8)


if __name__ == "__main__": structure(); wardroom(); overhead(); save(RM)
