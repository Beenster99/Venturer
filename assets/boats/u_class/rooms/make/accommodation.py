"""U-class crew space and wardroom, between the torpedo room and the control room. The space is measured from a published side view; how it is
divided is an estimate. Run: python3 accommodation.py [--fast]"""
from borrow import *
import quarters

F, A, W = -11.1, -4.2, -7.45             # forward and after bulkheads, wardroom partition
PX0, PX1 = .04, .78                      # the passage runs just to starboard of the centre line
RM = make("accommodation", F, A, seed=41); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
PANEL, TRIM = "cream", "grey"            # her partitions are painted steel, not varnished wood


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((.40, .66, 1.74, .06),), (-1.75, -1.1, -.5, 1.15, 1.65), below=.3); RM.bulkhead(A, -1, ((.40, .70, 1.76, .05),), (-1.7, -1.05, -.45, 1.15, 1.65), below=.3, back=True); RM.door_leaf(.40, A-.03, -1, .70, 1.76, .05, -1, 97, to="wardroom_control_room", title="Door to the control room")
    add("lino", box(4.3, .02, A-F, .001), T(0, -.012, (A+F)/2)); RM.plates(PX0+.02, PX1-.02, F+.02, A-.02, "chequer", .70, .98); RM.floor()
    for x0, x1, z in ((-2.5, .06, F), (.74, 2.5, F), (-2.5, .04, A), (.76, 2.5, A)): solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1))
    RM.cross_wall(W, -2.2, PX0-.02, 2.2, 1, PANEL, TRIM); RM.cross_wall(W, PX1+.02, 2.2, 2.2, 1, PANEL, TRIM); solid((-1.85, 1, (F+A)/2), (.75, 2.2, A-F)); solid((1.70, 1, (F+A)/2), (1.5, 2.2, A-F))
    [add("grey", box(.05, h, .06, .004), T(x, h/2, W)) for x, h in ((PX0-.03, 2.05), (PX1+.03, 1.95))]


def mess():
    """Port side: one long table between a settee and a bench, with berths above the settee."""
    zc = -9.28; L = 3.3; m = frame((-1.86, 0, zc), (1, 0, 0)); put(settee(L, .50, .42, .36, buttons=False), m, dict(wood="grey", wood_dark="cream")); solid((-1.55, .4, zc), (.6, .9, L+.1))
    put(table(2.5, .56, .73, "slate"), T(-.98, 0, zc) @ R("y", 90), dict(wood="grey", wood_dark="steel")); solid((-.98, .55, zc), (.56, .5, 2.5)); [pole(-.98, zc+q, RM) for q in (-.9, .9)]
    b = Part(); b.add("grey", box(2.3, .36, .26, .004), T(0, .20, 0)); b.put(cushion(2.3, .27, .05), T(0, .39, 0)); put(b, T(-.46, 0, zc) @ R("y", 90)); solid((-.46, .22, zc), (.28, .46, 2.3))
    for z, k in ((-10.38, 0), (-9.62, 0), (-8.62, 1), (-8.14, 0)): put(crockery(k), T(-.90-.12*(k > 0), .734, z))
    for z, x, a, c in ((-10.05, -1.10, 20, "enamel"), (-9.45, -.84, 200, "blue_grey"), (-8.75, -.80, 70, "enamel"), (-8.05, -1.12, 310, "enamel")): put(mug(c), T(x, .734, z) @ R("y", a) @ R("x", -90))
    put(crockery(2), T(-1.08, .734, -9.05) @ R("y", 60)); put(bottle(), T(-1.14, .734, -8.45)); put(sheet(uv["paper"], .30, .40, 31), T(-1.0, .737, -9.86) @ R("y", 95)); put(sheet(uv["n_letter"], .15, .197, 32), T(-.86, .737, -9.20) @ R("y", 80)); put(book(.13, .19, .03, "book_red"), T(-1.14, .737, -9.30) @ R("y", 30) @ R("x", -90))
    for i, (x, z) in enumerate(((-.94, -8.95), (-.91, -8.92), (-.96, -8.88), (-.88, -8.98), (-1.02, -8.86))): add("paper", quad(.063, .088, z=.001+.0004*i), T(x, .7355, z) @ R("y", 47*i) @ R("x", -90))
    for i, z in enumerate((-10.08, -8.42)): put(bunk(1.62, .58, 13+i), frame((-1.68, 1.28, z), (1, 0, 0))); [put(shackle_chain((-1.08, 1.30, z+q), (-1.16, 1.84, z+q), .012, .0028)) for q in (-.74, .74)]
    f = T(0, 0, F+.014); RM.phone("messes", f @ T(-.30, 1.38, 0)); RM.face("p_f41", .09, .065, f @ T(.03, 1.94, .004)); RM.extinguisher("messes", T(-.16, .02, F+.12)); RM.dial(.18, "clock", f @ T(-.30, 1.70, 0), 40, needle_mat="needle_dark"); put(junction_box(.2, .2, .1, "cream", (3, 1)), f @ T(1.0, 1.52, 0))
    for i in range(7): put(mug(("enamel", "blue_grey")[i % 2]), f @ T(-1.18+.085*i, 1.22, .10) @ R("z", 96+RM.rnd.normal(0, 7)) @ R("x", -90) @ T(0, -.02, -.04))
    add("grey", box(.66, .04, .02, .003), f @ T(-.92, 1.28, .06)); put(sheet(uv["n_menu"], .17, .227, 6), f @ T(-.60, 1.56, .004) @ R("x", 90))


def berths():
    """Starboard side: two pairs of berths along the passage, each behind its own curtain, then lockers."""
    for i, z in enumerate((-10.14, -8.32)):
        L = 1.72; m = frame((1.50, 0, z), (-1, 0, 0)); [put(bunk(L-.04, .62, 20+i*2+(y > 1)), m @ T(0, y, 0)) for y in (.52, 1.22)]; k = Part(); k.add("grey", box(L, .42, .56, .004), T(0, .21, .34)); [k.add("cream", box(L/2-.04, .32, .014, .004), T(q*L/4, .22, .627)) for q in (-1, 1)]; [k.add("brass", torus(.016, .003, 14, 6), T(q*L/4, .25, .640)) for q in (-1, 1)]; put(k, m)
        [add("wood", box(L, .09, .026, .004), m @ T(0, y, .64)) for y in (.56, 1.26)]; [add("grey", box(.045, 1.92, .045, .004), m @ T(q*L/2, .96, .64)) for q in (-1, 1)]; add("brass", sweep([(-L/2, 1.84, .66), (L/2, 1.84, .66)], .008, 8), m)
        [put(cloth(w, h, 4, .03, "cloth_navy", 30+i*3+j, .05), m @ T(x, 1.83, .67)) for j, (x, w, h) in enumerate(((-.66, .30, 1.26), (.62, .38, .60 if i else 1.26)))]
    put(coat(21, "cloth_oil", .95), T(.81, 1.72, -7.60+.02) @ R("y", -90) @ S(.8)); put(stowed_kitbag("canvas", .85), T(1.12, 1.30, -9.23))


def wardroom():
    """An L of settee round a small table for three officers, with one berth over it and the books above."""
    z0, z1 = W+.06, A-.06; zc = -6.05; L = 2.5; m = frame((-1.86, 0, zc), (1, 0, 0)); put(settee(L, .54, .42, .44), m, dict(wood="orange_wood")); solid((-1.55, .4, zc), (.62, .9, L))
    q = T(-.80, 0, z0+.02); put(settee(.78, .46, .42, .40, True, True), q, dict(wood="orange_wood")); solid((-.80, .4, z0+.25), (.8, .8, .5)); put(table(1.35, .66, .73, "baize", .010, True), T(-.94, 0, -5.98) @ R("y", 90), dict(wood="orange_wood")); solid((-.94, .5, -5.98), (.66, .8, 1.35))
    put(chair(), T(-.34, 0, -5.78) @ R("y", -86)); solid((-.36, .4, -5.78), (.42, .8, .42)); put(cloth(.42, .58, 3, .03, "cloth_navy", 40, .15), T(-.14, .88, -5.78) @ R("y", -90))
    put(sheet(uv["chart"], .52, .371, 3, .012), T(-1.0, .736, -5.70) @ R("y", 94)); put(sheet(uv["n_signal"], .19, .145, 4), T(-.80, .746, -6.10) @ R("y", 60)); put(book(.16, .22, .035, "book_navy"), T(-1.10, .737, -6.30) @ R("y", 14) @ R("x", -90)); put(mug("enamel"), T(-.76, .734, -6.42) @ R("y", 200) @ R("x", -90)); put(mug("blue_grey"), T(-1.18, .734, -5.40) @ R("x", -90)); put(bottle("green_enamel"), T(-1.20, .734, -6.02))
    ash = Part().add("brass", lathe([(0, 0), (.045, 0), (.055, .022), (.050, .024), (.042, .006), (0, .006)], 28, .0006), R("x", -90)); put(ash, T(-.78, .734, -5.42)); add("bright", sweep([(-1.14, .742, -5.82), (-1.02, .742, -5.62)], .003, 6)); add("bright", sweep([(-1.14, .742, -5.82), (-.99, .742, -5.76)], .003, 6))      # dividers on the chart
    put(bunk(1.80, .58, 44, "blanket"), frame((-1.68, 1.22, -5.35), (1, 0, 0))); [put(shackle_chain((-1.08, 1.24, -5.35+q), (-1.16, 1.84, -5.35+q), .012, .0028)) for q in (-.82, .82)]
    s = frame((-1.72, 0, -6.86), (1, 0, 0))
    for y, d in ((1.10, .14), (1.40, .20)):
        add("orange_wood", box(1.0, .022, d, .003), s @ T(0, y, d/2-.02)); add("orange_wood", box(1.0, .05, .014, .003), s @ T(0, y+.03, d-.03)); x = -.48
        while x < .44: w = .018+RM.rnd.random()*.03; h = .15+RM.rnd.random()*.06; put(book(.12, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), s @ T(x, y+.011+h/2, d/2-.02) @ R("y", 90)); x += w+.003
    w = T(0, 0, W+.022); RM.dial(.17, "glass", w @ T(-.62, 1.62, 0), 50, needle_mat="needle_dark"); RM.dial(.17, "clock", w @ T(-.38, 1.62, 0), -60, needle_mat="needle_dark"); RM.dial(.17, "depth", w @ T(-.86, 1.62, 0), 80); RM.face("p_wardroom", .17, .052, w @ T(-.50, 1.86, 0))
    quarters.officers_wall(RM, uv, w @ T(0, 0, -.002))
    # sideboard at the after end
    k = Part(); k.add("orange_wood", box(1.05, .88, .42, .005), T(0, .44, 0)); [k.add("wood", box(.48, .60, .014, .004), T(q*.26, .36, .214)) for q in (-1, 1)]; [k.add("wood", box(.48, .15, .014, .004), T(q*.26, .77, .214)) for q in (-1, 1)]; [k.add("brass", box(.07, .02, .010, .002), T(q*.26, .78, .225)) for q in (-1, 1)]; k.add("brass", sweep([(-.52, .93, .20), (.52, .93, .20)], .005, 8)); put(k, T(-.80, 0, A-.26) @ R("y", 180)); solid((-.80, .45, A-.25), (1.1, .95, .46)); put(crockery(2), T(-.62, .884, A-.28)); [put(bottle(c), T(x, .884, A-.22)) for x, c in ((-1.02, "green_enamel"), (-1.12, "wood_dark"))]
    # half-height screen towards the passage
    RM.wall(PX0-.02, z0, z0+.50, 1.96, 1, PANEL, TRIM); RM.wall(PX0-.06, z0, z0+.50, 1.96, -1, PANEL, TRIM, solid=False); RM.wall(PX0-.02, z1-.52, z1, 1.96, 1, PANEL, TRIM); RM.wall(PX0-.06, z1-.52, z1, 1.96, -1, PANEL, TRIM, solid=False); add("brass", sweep([(PX0-.04, 1.90, z0+.48), (PX0-.04, 1.90, z1-.5)], .010, 8)); put(cloth(.40, 1.80, 6, .035, "cloth_navy", 50, .06), T(PX0-.04, 1.885, z0+.70) @ R("y", 90)); put(cloth(.36, 1.80, 6, .035, "cloth_navy", 51, .06), T(PX0-.04, 1.885, z1-.72) @ R("y", 90))


def captain():
    """Starboard side of the wardroom flat: the captain's berth, always open to the passage, and the heads."""
    zc = -6.28; L = 1.86; m = frame((1.50, 0, zc), (-1, 0, 0)); put(bunk(L-.04, .64, 60, "blanket"), m @ T(0, .66, 0)); k = Part(); k.add("orange_wood", box(L, .56, .60, .004), T(0, .28, .34)); [k.add("wood", box(L/3-.03, .22, .014, .004), T((i-1)*L/3, y, .647)) for i in range(3) for y in (.15, .41)]; [k.add("brass", box(.07, .02, .010, .002), T((i-1)*L/3, y+.04, .658)) for i in range(3) for y in (.15, .41)]; put(k, m)
    add("wood", box(L, .11, .026, .004), m @ T(0, .71, .65)); add("brass", sweep([(-L/2, 1.84, .67), (L/2, 1.84, .67)], .008, 8), m); put(cloth(.34, 1.16, 5, .03, "cloth_navy", 61, .05), m @ T(L/2-.2, 1.83, .67)); s = m @ T(0, 1.20, -.02); add("orange_wood", box(1.2, .022, .16, .003), s @ T(-.2, 0, .08)); x = -.74
    while x < .3: w = .02+RM.rnd.random()*.03; h = .15+RM.rnd.random()*.06; put(book(.12, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), s @ T(x, .011+h/2, .08) @ R("y", 90)); x += w+.004
    RM.phone("wardroom", frame((PX0-.002, 1.36, A-.32), (1, 0, 0))); put(sheet(uv["n_letter"], .15, .197, 41), m @ T(-.2, .86, .42) @ R("y", 24)); RM.dial(.16, "compass", m @ T(.80, 1.48, .10), 0)
    z0, z1 = zc+L/2+.02, A-.05; RM.wall(PX1+.02, z0, z1, 1.96, -1, PANEL, TRIM); d = T(PX1+.012, 0, (z0+z1)/2) @ R("y", -90); add("grey", box(.66, 1.80, .03, .005), d @ T(0, .92, .012)); add("cream", box(.56, 1.70, .03, .006), d @ T(0, .90, .026)); add("brass", ball(.022, 14, 8), d @ T(.22, .92, .062)); RM.face("p_heads", .15, .046, d @ T(0, 1.52, .043))
    b = T(0, 0, A-.014) @ R("y", 180); RM.extinguisher("wardroom", b @ T(.10, .40, .08)); RM.face("p_f60", .09, .065, b @ T(-.40, 1.93, .004))


def overhead():
    RM.longs((23, 48), 1.0, z1=W-.05); RM.longs((26, 46), .8, z0=W+.1, second=False); RM.looms((-9,), 9, F+.1, W-.1); RM.looms((14,), 8, W+.1, A-.1)
    RM.cross_pipe(-10.6, -1.0, 1.0, 1.92, .028, valves=((-.32, .12),)); RM.cross_pipe(-7.95, -1.0, 1.0, 1.93, .024, valves=((.2, .12),)); RM.cross_pipe(-4.8, -1.0, 1.0, 1.92, .026, valves=((-.3, .12),)); RM.droppers(4, F+.5, W-.4, ys=(1.78, 1.86), xs=(.60, .88)); RM.boxes(2, y=(1.42, 1.60), z0=F+.3, z1=W-.2, side=(-1,), out=.16)
    m = frame((1.28, 1.72, (F+W)/2), (-.8, -.6, 0)); Lt = W-F-.2; add("cream", box(Lt, .20, .16, .008, .03), m); [put(louvre(.20, .12), m @ T(x, 0, .082)) for x in np.arange(-Lt/2+.5, Lt/2-.3, 1.2)]
    RM.leak("messes_1", "Weeping flange over the mess table", frame((-.90, 1.66, -9.95), (.9, -.3, .3)), .12); RM.leak("messes_2", "Weeping flange over the berths", frame((.94, 1.72, -7.85), (-.9, -.3, 0)), .12)
    RM.lamp("mess", T(-.72, 1.96, -9.75) @ R("x", 90), True, 1.35, 3.8, True); RM.lamp("mess_a", T(.10, 2.08, -8.15) @ R("x", 90), False, .75, 3.0, True)
    RM.leak("wardroom_1", "Weeping flange over the captain's berth", frame((.94, 1.72, -6.45), (-.9, -.3, 0)), .12); RM.leak("wardroom_2", "Weeping flange over the settee", frame((-.90, 1.66, -5.10), (.9, -.3, -.2)), .12)
    p, g = lampshade(.34, .20); m = T(-.96, 1.86, -5.98); add("cable", sweep([(-.96, 2.05, -5.98), (-.96, 1.87, -5.98)], .005, 6)); put(p, m); RM.node("Lamp_white_wardroom", m, None, g, lamp="shade", energy=1.7, range=3.4, shadow=1, offset=0.0, drop=.13)
    RM.lamp("captain", frame((1.52, 1.50, -5.65), (-1, -.3, 0)), False, .45, 2.0, False, scale=.7); RM.lamp("flat", T(.42, 2.04, -4.9) @ R("x", 90), False, .55, 2.6, False); [RM.lamp(f"night{i}", T(x, 2.04, z) @ R("x", 90), False, .85, 2.8, True, "red", .8) for i, (x, z) in enumerate(((.30, -10.0), (.42, -6.4)))]


def notices(): quarters.notice_wall(RM, uv, T(0, 0, W-.021) @ R("y", 180), .06, 1.35)


if __name__ == "__main__": structure(); mess(); notices(); berths(); wardroom(); captain(); overhead(); save(RM)
