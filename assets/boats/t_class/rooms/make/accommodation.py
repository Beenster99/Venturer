"""T-class seamen's mess and wardroom, after photographs A10911 and A10912. Run: python3 accommodation.py [--fast]"""
import faces
from furniture import *

F, A, W = -15.2, -4.8, -9.42           # forward and after bulkheads, wardroom partition
RM = Room("accommodation", F, A, seed=41, fast="--fast" in sys.argv); RM.uv = uv = faces.uv; put, solid, add = RM.put, RM.solid, RM.add
PX0, PX1 = .02, .80                    # the passage runs just to starboard of the centre line


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((.40, .66, 1.78, .06),), (-1.9, -1.2, -.55, 1.2, 1.8), below=.3); RM.bulkhead(A, -1, ((.40, .70, 1.80, .05),), (-1.8, -1.1, -.5, 1.2, 1.8), below=.3, back=True); RM.door_leaf(.40, A-.03, -1, .70, 1.80, .05, -1, 97, to="wardroom_control_room", title="Door to the control room")
    add("lino", box(4.6, .02, A-F, .001), T(0, -.01, (A+F)/2)); RM.floor()
    for x in (PX0+.02, PX1-.02): add("brass", box(.022, .004, A-F-.1, .0008), T(x, .001, (A+F)/2))
    for z in np.arange(F+1.2, A, 1.3): add("brass", box(PX1-PX0-.06, .004, .022, .0008), T((PX0+PX1)/2, .0012, z))
    for z, r in ((-13.4, .22), (-7.1, .24)):     # battery hatches, chequered
        h = Part(); h.add("steel", ring(r-.02, r+.02, .006, 44), R("x", -90)); h.add("chequer", cyl(r-.024, .006, 44), R("x", -90)); put(h, T(.41, .0015, z))
    for x0, x1, z in ((-2.5, .06, F), (.74, 2.5, F), (-2.5, .04, A), (.76, 2.5, A)): solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1))
    RM.cross_wall(W, -2.4, PX0-.02, 2.35, 1); RM.cross_wall(W, PX1+.02, 2.4, 2.35, 1); add("wood_dark", box(.06, 2.15, .07, .005), T(PX0-.03, 1.07, W)); add("wood_dark", box(.06, 2.0, .07, .005), T(PX1+.03, 1.0, W))
    solid((-1.95, 1, (F+A)/2), (.75, 2.2, A-F)); solid((1.75, 1, (F+A)/2), (1.5, 2.2, A-F))


def mess():
    zc = -12.35; m = frame((-2.02, 0, zc), (1, 0, 0)); put(settee(4.6, .54, .43, .44), m); solid((-1.7, .4, zc), (.6, .9, 4.8))
    for z, L in ((zc-1.15, 1.95), (zc+1.15, 1.95)): put(table(L, .66), T(-1.02, 0, z) @ R("y", 90)); solid((-1.02, .55, z), (.68, .5, L))
    for z in (zc-2.05, zc-.22, zc+.22, zc+2.05): pole(-.74, z, RM); pole(-1.28, z, RM, .43) if z in (zc-.22, zc+.22) else None
    for z in (zc-1.15, zc+1.15): b = Part(); b.add("wood_dark", box(1.7, .05, .27, .004), T(0, .40, 0)); b.put(cushion(1.7, .28, .05), T(0, .425, 0)); [b.add("wood_dark", box(.04, .40, .24, .004), T(q, .2, 0)) for q in (-.75, .75)]; put(b, T(-.44, 0, z) @ R("y", 90)); solid((-.44, .22, z), (.28, .44, 1.7))
    # on the tables
    for x, z, k, r in ((-1.02, -13.9, 0, 0), (-.90, -13.35, 0, 0), (-1.16, -12.85, 1, 0), (-.92, -11.75, 0, 0), (-1.12, -10.6, 1, 0)): put(crockery(k), T(x, .744, z))
    for x, z, a in ((-1.18, -13.75, 20), (-.86, -13.1, 120), (-1.0, -12.68, 200), (-1.2, -11.6, 60), (-.85, -10.9, 300), (-1.2, -10.45, 10)): put(mug(), T(x, .744, z) @ R("y", a) @ R("x", -90))
    put(sheet(uv["paper"], .30, .40, 1), T(-1.08, .746, -11.1) @ R("y", 70)); put(sheet(uv["n_letter"], .16, .21, 2), T(-1.12, .746, -13.35) @ R("y", 100)); put(crockery(2), T(-1.06, .744, -12.98) @ R("y", 40)); put(bottle(), T(-1.15, .744, -10.75)); put(bottle("wood_dark", .24), T(-1.10, .744, -10.62))
    for i, (x, z) in enumerate(((-.95, -11.45), (-.93, -11.42), (-.98, -11.38), (-.90, -11.50), (-1.1, -11.35))): add("paper", quad(.063, .088, z=.001+.0004*i), T(x, .7455, z) @ R("y", 47*i) @ R("x", -90))      # a hand of cards
    add("wood", box(.30, .025, .10, .003), T(-1.12, .757, -13.98) @ R("y", 12)); add("needle", merge([cyl(.004, .012, 6, 0).moved(T(-1.12+.10*q, .770, -13.98+.02*(i % 2)) @ R("x", -90)) for i, q in enumerate(np.linspace(-1, 1, 9))]))      # cribbage board
    # upper bunks over the settee, one made up and one triced up
    for i, z in enumerate((-13.55, -11.25)): put(bunk(1.95, .62, 3+i), frame((-1.86, 1.42, z), (1, 0, 0))); [put(shackle_chain((-1.24, 1.44, z+q), (-1.32, 2.0, z+q), .012, .0028)) for q in (-.85, .85)]
    # mugs, shelf, dado and notices on the forward bulkhead
    b = T(0, 0, F+.014); d = Part(); d.add("wood", box(2.05, 1.08, .02, .003), T(-1.10, .54, .09)); [d.add("wood_dark", box(.05, 1.08, .014, .003), T(x, .54, .104)) for x in (-2.05, -1.42, -.78, -.12)]; d.add("wood_dark", box(2.06, .06, .04, .005), T(-1.10, 1.09, .10)); put(d, b)
    rail = Part(); rail.add("wood_dark", box(1.0, .05, .02, .003), T(-1.02, 1.72, .10)); rail.add("wood_dark", box(1.0, .05, .02, .003), T(-1.02, 1.50, .10)); put(rail, b)
    for i in range(11): put(mug(("enamel", "enamel", "blue_grey")[i % 3]), b @ T(-1.46+.085*i+(.04 if i % 2 else 0), 1.62-.22*(i % 2), .135) @ R("z", 96+RM.rnd.normal(0, 7)) @ R("x", -90) @ T(0, -.02, -.04))
    put(sheet(uv["n_rounds"], .19, .218, 5), b @ T(-.32, 1.52, .100) @ R("x", 90)); RM.face("p_mess", .20, .057, b @ T(-.32, 1.76, .10)); RM.face("p_f41", .09, .065, b @ T(.03, 1.98, .005)); RM.phone("messes", b @ T(1.02, 1.45, .0)); put(junction_box(.2, .2, .1, "cream", (3, 1)), b @ T(-1.72, 1.62, .0)); RM.dial(.15, "depth", b @ T(1.38, 1.5, 0), 100)
    # ditty boxes on a shelf, books and a fiddle rail along the ship's side
    for z0, z1 in ((-14.9, -12.45), (-12.35, -9.7)):
        s = frame((-2.0, 1.16, (z0+z1)/2), (1, 0, 0)); L = z1-z0; add("wood_dark", box(L, .02, .20, .003), s @ T(0, 0, .08)); add("brass", sweep([(-L/2, .06, .18), (L/2, .06, .18)], .005, 8), s)
        for i in range(int(L/.42)): x = -L/2+.25+.42*i; bx = Part(); bx.add("wood", box(.26, .15, .15, .003)); bx.add("wood_dark", box(.27, .02, .16, .003), T(0, .06, 0)); bx.add("brass", box(.03, .03, .004, .001), T(0, .03, .077)); put(bx if i % 3 != 2 else book(.15, .20, .04, ("book_red", "book_green")[i % 2]), s @ T(x, .088 if i % 3 != 2 else .11, .09) @ R("y", RM.rnd.normal(0, 6)))


def mess_starboard():
    """Two tiers of bunks behind curtains along the passage, with kit drawers beneath."""
    for i, z in enumerate((-14.05, -12.05, -10.25)):
        L = 1.92 if i < 2 else 1.25; m = frame((1.62, 0, z), (-1, 0, 0))
        if i < 2:
            for y in (.50, 1.28): put(bunk(L-.04, .66, 10+i*2+(y > 1)), m @ T(0, y, 0)); 
            dr = Part(); dr.add("wood", box(L, .42, .60, .004), T(0, .21, .36)); [dr.add("wood_dark", box(L/2-.03, .17, .016, .004), T(q*L/4, y, .664)) for q in (-1, 1) for y in (.13, .32)]; [dr.add("brass", sweep(fillet([(q*L/4-.03, y, .672), (q*L/4-.028, y-.01, .69), (q*L/4+.028, y-.01, .69), (q*L/4+.03, y, .672)], .008), .0035, 8)) for q in (-1, 1) for y in (.13, .32)]; put(dr, m)
        else:
            lk = Part(); lk.add("grey", box(L, 1.86, .66, .006), T(0, .93, .36)); [lk.add("grey", box(L/3-.02, .86, .012, .004), T((q-1)*L/3, y, .695)) for q in range(3) for y in (.50, 1.40)]; [lk.add("brass", torus(.015, .003, 14, 6), T((q-1)*L/3+.12, y, .704)) for q in range(3) for y in (.50, 1.40)]; [lk.put(louvre(.16, .07, 4, "grey"), T((q-1)*L/3, y+.32, .700)) for q in range(3) for y in (.50, 1.40)]; put(lk, m)
    for z in (-15.04, -13.05, -11.07): add("wood_dark", box(.07, 2.05, .06, .005), T(.90, 1.02, z))
    add("brass", sweep([(.88, 1.93, -15.04), (.88, 1.93, -11.07)], .009, 8)); 
    for i, (z, w, y, h) in enumerate(((-14.75, .42, 1.92, .95), (-13.28, .30, 1.92, .95), (-12.80, .36, 1.92, 1.35), (-11.30, .34, 1.92, .95))): put(cloth(w, h, 4, .03, "cloth_green", 20+i, .05), T(.88, y, z) @ R("y", -90))
    for y in (.52, 1.30): add("wood_dark", box(.03, .09, 3.92, .004), T(.92, y, -13.05))
    put(coat(21, "cloth_navy", .95), T(.84, 1.80, -10.8) @ R("y", -90)); put(coat(22, "cloth", .9), T(.84, 1.78, -9.85) @ R("y", -90))


def hanging():
    """Everything that hangs from the deckhead: hammocks, kit, chain and washing."""
    for x, z, s in ((-1.05, -14.6, 1), (-.55, -9.95, 1)): put(stowed_kitbag("canvas", .9), T(x, 1.42, z)); add("rope", sweep([(x, 1.92, z), (x, 2.25, z)], .006, 6))
    put(shackle_chain((-.72, 2.2, -12.9), (-.72, 1.55, -12.9), .02, .0045)); put(cloth(.42, .34, 3, .02, "canvas", 31, .1), T(-1.05, 1.98, -11.9) @ R("y", 78)); add("rope", sweep([(-1.3, 2.0, -14.8), (-1.05, 1.965, -12.3), (-1.2, 2.0, -9.8)], .004, 6)); put(cloth(.26, .55, 2, .02, "cloth", 32, .1), T(-1.13, 1.95, -10.6) @ R("y", 85))
    RM.longs((21, 47), 1.0, z1=W-.05); RM.looms((-12, 12), 8, F+.1, W-.1); RM.cross_pipe(-14.55, -1.1, 1.1, 2.05, .030, valves=((-.35, .13),)); RM.cross_pipe(-10.0, -1.1, 1.1, 2.06, .024, valves=((.3, .12),)); RM.droppers(5, F+.6, W-.4, ys=(1.92, 2.0), xs=(.62, .95)); RM.boxes(3, side=(-1,), y=(1.62, 1.74), z0=F+.2, z1=W-.2, out=.22)
    for z0, z1 in ((F+.1, W-.1), (W+.1, A-.1)):      # ventilation trunk
        m = frame((1.42, 1.80, (z0+z1)/2), (-.8, -.6, 0)); L = z1-z0; add("cream", box(L, .24, .18, .008, .03), m); [put(louvre(.22, .13), m @ T(x, 0, .092)) for x in np.arange(-L/2+.6, L/2-.3, 1.3)]


def wardroom():
    zc = -7.35; m = frame((-2.06, 0, zc-.18), (1, 0, 0)); put(settee(3.3, .58, .43, .58), m); solid((-1.7, .4, zc), (.7, .9, 3.6))
    t = T(-1.08, 0, zc-.10) @ R("y", 90); put(table(1.75, .74, .74, "baize", .010, True), t); solid((-1.08, .5, zc-.1), (.74, .8, 1.75))
    put(chair(), T(-.46, 0, zc-.55) @ R("y", -78)); solid((-.46, .4, zc-.55), (.44, .8, .44)); put(chair(), T(-.55, 0, zc+.50) @ R("y", -104) ); solid((-.50, .4, zc+.5), (.44, .8, .44)); j = cloth(.44, .62, 3, .03, "cloth_navy", 40, .15); put(j, T(-.27, .89, zc-.55) @ R("y", 90)); put(cloth(.42, .16, 3, .02, "cloth_navy", 41, .1), T(-.31, .885, zc-.55) @ R("y", -90))
    # the table as the captain left it
    put(typewriter(), T(-1.02, .747, zc-.62) @ R("y", 68)); put(sheet(uv["chart"], .62, .443, 3, .012), T(-1.14, .746, zc+.12) @ R("y", 96)); put(sheet(uv["n_signal"], .20, .152, 4), T(-.90, .756, zc+.38) @ R("y", 60)); put(book(.17, .23, .035, "book_navy"), T(-1.30, .746, zc-.28) @ R("y", 20) @ R("x", -90)); put(book(.14, .20, .028, "book_red"), T(-1.29, .782, zc-.28) @ R("y", 44) @ R("x", -90)); put(mug("green_enamel"), T(-.85, .746, zc+.02) @ R("x", -90)); add("orange_wood", sweep([(-1.0, .752, zc+.05), (-.98, .752, zc+.22)], .0036, 6))
    ash = Part().add("brass", lathe([(0, 0), (.045, 0), (.055, .022), (.050, .024), (.042, .006), (0, .006)], 28, .0006), R("x", -90)); put(ash, T(-1.33, .746, zc+.42)); add("paper", sweep([(-1.36, .772, zc+.40), (-1.29, .764, zc+.43)], .004, 7)); put(bottle("green_enamel", .30), T(-1.36, .746, zc+.60)); [put(Part().add("glass", lathe([(0, 0), (.030, 0), (.034, .07), (.032, .07), (.028, .006), (0, .006)], 24, .0004), R("x", -90)), T(-1.24+.09*i, .746, zc+.66+.03*i)) for i in range(2)]
    # bookshelves above the settee, between the painted frames
    s = frame((-2.02, 0, zc-.18), (1, 0, 0))
    for y, d in ((1.16, .15), (1.44, .24)):
        add("wood_dark", box(3.3, .022, d, .003), s @ T(0, y, d/2-.02)); add("wood_dark", box(3.3, .05, .014, .003), s @ T(0, y+.03, d-.03)); x = -1.6
        while x < 1.5:
            if RM.rnd.random() < .16: x += .10+RM.rnd.random()*.2; continue
            w = .018+RM.rnd.random()*.03; h = .15+RM.rnd.random()*.075; put(book(.13, h, w, "book_"+("red", "blue", "navy", "green")[int(RM.rnd.random()*4)]), s @ T(x, y+.011+h/2, d/2-.02) @ R("z", 0 if RM.rnd.random() < .85 else -9) @ R("y", 90)); x += w+.003
    # wardrobe and drawers at the after end, dial cluster on the forward partition
    q = Part(); q.add("wood", box(.98, 2.0, .60, .005), T(0, 1.0, 0)); [q.add("wood_dark", box(.44, 1.05, .018, .005), T(e*.235, 1.38, .305)) for e in (-1, 1)]; [q.add("wood", box(.33, .92, .012, .004), T(e*.235, 1.38, .314)) for e in (-1, 1)]; [q.add("brass", ball(.013, 12, 6), T(e*.045, 1.36, .325)) for e in (-1, 1)]
    for y in (.14, .38, .62): q.add("wood_dark", box(.90, .21, .018, .005), T(0, y, .305)); q.add("brass", box(.07, .035, .008, .002), T(0, y, .318)); q.add("brass", torus(.018, .003, 16, 6), T(0, y-.012, .325))
    put(q, T(-1.38, 0, A-.36) @ R("y", 180)); solid((-1.4, 1, A-.35), (1.6, 2, .62)); add("wood", box(.40, 2.0, .58, .005), T(-.68+.0, 1.0, A-.36)) ; put(coat(23, "cloth", 1.05), T(-.70, 1.78, A-.67) @ R("y", 180))
    w = T(0, 0, W+.017); add("cream", box(1.15, .62, .012, .003), w @ T(-1.12, 1.62, .006)); RM.dial(.21, "clock", w @ T(-.92, 1.76, .012), 60, needle_mat="needle_dark"); put(needle(.06, "needle_dark"), w @ T(-.92, 1.76, .058) @ R("z", -70)); RM.dial(.17, "glass", w @ T(-1.17, 1.77, .012), 30, needle_mat="needle_dark"); RM.dial(.17, "depth", w @ T(-1.05, 1.53, .012), 95)
    lat = Part(); [lat.add("brass", box(.36, .010, .004, .0008), T(0, 0, .010+.004*(k > 0)) @ R("z", 45*k) @ T(0, o, 0)) for k in (-1, 1) for o in (-.10, -.05, 0, .05, .10)]; put(lat, w @ T(-1.50, 1.52, .0)); RM.face("p_wardroom", .17, .052, w @ T(-.66, 1.90, .013));  put(junction_box(.14, .12, .07, "cream", (2, 0)), w @ T(-1.42, 1.80, .012)); put(sheet(uv["n_wt"], .16, .184, 8), w @ T(-.60, 1.66, .010) @ R("x", 90))
    pk = Part(); pk.add("wood_dark", box(.42, .30, .02, .004)); pk.add("wood_dark", box(.42, .22, .014, .004), T(0, -.05, .09) @ R("x", -14)); put(pk, w @ T(-1.05, 1.13, .02)); [put(sheet(uv["paper" if i else "n_menu"], .22, .28, i), w @ T(-1.12+i*.13, 1.20, .055+.012*i) @ R("z", -8+15*i) @ R("x", 90)) for i in range(2)]
    # half-height screen and curtains towards the passage
    for z0, z1 in ((W+.02, W+.62), (A-.72, A-.02)): RM.wall(PX0-.02, z0, z1, 2.05, 1); RM.wall(PX0-.06, z0, z1, 2.05, -1, solid=False)
    add("brass", sweep([(PX0-.04, 2.0, W+.6), (PX0-.04, 2.0, A-.7)], .010, 8)); put(cloth(.44, 1.88, 6, .035, "cloth_green", 50, .06), T(PX0-.04, 1.985, W+.86) @ R("y", 90)); put(cloth(.40, 1.88, 6, .035, "cloth_green", 51, .06), T(PX0-.04, 1.985, A-.95) @ R("y", 90)); [add("brass", torus(.017, .0025, 14, 5), T(PX0-.04, 1.995, z)) for z in np.concatenate([np.arange(W+.66, W+1.08, .07), np.arange(A-1.14, A-.76, .07)])]
    add("wood_dark", box(.07, .02, A-W-1.3, .004), T(PX0-.04, .01, (A+W)/2))
    # suitcase and a briefcase that nobody has stowed
    c = Part(); c.add("leather", box(.48, .32, .15, .012, .02)); [c.add("brass", box(.03, .04, .006, .001), T(x, .10, .077)) for x in (-.14, .14)]; c.add("leather", sweep(fillet([(-.06, .16, 0), (-.06, .19, 0), (.06, .19, 0), (.06, .16, 0)], .015), .008, 8)); [c.add("orange_wood", box(.05, .05, .155, .004), T(x, y, 0)) for x in (-.22, .22) for y in (-.14, .14)]; put(c, T(-.40, .16, W+.22) @ R("y", 8))


def starboard_cabins():
    """Panelled side of the wardroom flat: captain's cabin door, an officer's bunk and the pantry."""
    z0, z1 = W+.05, A-.05; RM.wall(PX1+.02, z0, -8.35, 2.05, -1); RM.wall(PX1+.02, -6.35, z1, 2.05, -1)
    for z, plate_, w in ((-8.86, "p_heads", .56), (-5.55, "p_maker", .62)):
        d = T(PX1+.012, 0, z) @ R("y", -90); add("wood_dark", box(w+.10, 1.92, .03, .005), d @ T(0, .96, .012)); add("wood", box(w, 1.84, .03, .006), d @ T(0, .94, .026)); [add("wood_dark", box(w-.16, h, .012, .005), d @ T(0, y, .044)) for y, h in ((.50, .66), (1.36, .72))]; add("brass", ball(.022, 14, 8), d @ T(w/2-.05, .98, .075)); add("brass", box(.035, .13, .006, .002), d @ T(w/2-.05, .98, .043)); put(louvre(w-.22, .12, 5, "wood_dark"), d @ T(0, .24, .05)); RM.face(plate_, .15, .046, d @ T(0, 1.80, .042))
    m = frame((1.62, 0, -7.35), (-1, 0, 0)); [put(bunk(1.92, .70, 60+i, "blanket"), m @ T(0, y, 0)) for i, y in enumerate((.55, 1.30))]; dr = Part(); dr.add("wood", box(1.98, .46, .66, .004), T(0, .23, .40)); [dr.add("wood_dark", box(.94, .19, .016, .004), T(q*.49, y, .735)) for q in (-1, 1) for y in (.14, .35)]; [dr.add("brass", torus(.017, .003, 16, 6), T(q*.49, y, .75)) for q in (-1, 1) for y in (.14, .35)]; put(dr, m)
    [add("wood_dark", box(.05, .12, 1.98, .005), T(.86, y, -7.35)) for y in (.60, 1.35)]; add("brass", sweep([(.86, 1.98, -8.35), (.86, 1.98, -6.35)], .009, 8)); put(cloth(.40, 1.42, 5, .03, "cloth_green", 61, .05), T(.86, 1.97, -8.13) @ R("y", -90)); put(cloth(.32, 1.42, 4, .03, "cloth_green", 62, .05), T(.86, 1.97, -6.55) @ R("y", -90)); [add("wood_dark", box(.06, 2.05, .06, .005), T(.84, 1.02, z)) for z in (-8.35, -6.35)]; put(book(.13, .19, .03, "book_red"), T(1.2, 1.44, -6.9) @ R("y", 30) @ R("x", -80))
    RM.longs((24, 44), .8, side=(1,), z0=W+.1); RM.longs((30, 46), .8, side=(-1,), second=False, z0=W+.1); RM.looms((14, -18), 8, W+.1, A-.1); RM.cross_pipe(-5.6, -1.1, 1.1, 2.06, .026, valves=((.1, .12),)); RM.cross_pipe(-8.75, -1.1, 1.1, 2.07, .022)
    b = T(0, 0, A-.014) @ R("y", 180); RM.extinguisher("wardroom", b @ T(.08, .42, .08)); q = b @ T(.10, 1.42, 0); sw = Part(); sw.add("black", box(.15, .22, .06, .005, .012), T(0, 0, .03)); sw.add("bright", screw_corners(.12, .19, .06, .005)); put(sw, q); h = Part(); h.add("brass", extrude([(-.010, -.02), (.010, -.02), (.006, .075), (-.006, .075)], .010, .002)); h.add("black", ball(.012, 12, 6), T(0, .078, .005)); RM.control("battery_vent", "Battery ventilation", q @ T(0, .01, .062), h, ((0, .02, .01), (.18, .24, .09)), 50, -50); RM.face("p_hv", .10, .04, q @ T(0, -.075, .0605))
    RM.extinguisher("messes", T(-.18, .02, F+.10)); RM.phone("wardroom", b @ T(-.95, 1.22, 0)); RM.leak("messes_1", "Weeping flange, seamen's mess", frame((-.98, 1.74, -10.35), (.9, -.3, .3)), .12); RM.leak("messes_2", "Weeping flange over the bunks", frame((1.02, 1.86, -12.0), (-.9, -.3, .2)), .12); RM.leak("wardroom_2", "Weeping flange over the settee", frame((-1.10, 1.80, -5.7), (.9, -.3, -.2)), .12); RM.leak("wardroom_1", "Weeping flange, wardroom flat", frame((1.02, 1.86, -8.6), (-.9, -.3, .2)), .12)
    RM.face("p_f60", .09, .065, b @ T(-.85, 1.86, .006)); put(junction_box(.2, .2, .09, "cream", (3, 1)), b @ T(-1.05, 1.62, .0))


def lamps():
    RM.lamp("mess_f", T(-1.0, 2.10, -13.55) @ R("x", 90), True, 1.7, 4.2, True); RM.lamp("mess_a", T(-.98, 2.10, -11.2) @ R("x", 90), True, 1.5, 4.0, True); RM.lamp("mess_passage", T(.42, 2.20, -12.3) @ R("x", 90), False, .6, 3.0, False); RM.lamp("flat", T(.42, 2.20, -6.2) @ R("x", 90), False, .6, 3.0, False)
    p, g = lampshade(); m = T(-1.12, 2.04, -7.4); add("cable", sweep([(-1.12, 2.36, -7.4), (-1.12, 2.05, -7.4)], .005, 6)); put(p, m); RM.node("Lamp_white_wardroom", m, None, g, lamp="shade", energy=2.0, range=3.8, shadow=1, offset=0.0, drop=.16)
    put(cable_run([[(-1.4, 2.0, -8.3), (-1.4, 1.62, -8.3)]], .003)); add("wood_dark", lathe([(0, 0), (.013, .006), (.016, .03), (.008, .06), (0, .062)], 16, .001), T(-1.4, 1.62, -8.3) @ R("x", 90))      # bell push on a cord
    [RM.lamp(f"night{i}", T(.42 if i != 1 else -.5, 2.16, z) @ R("x", 90), False, .85, 3.0, i < 2, "red", .8) for i, z in enumerate((-13.8, -11.0, -7.6))]


if __name__ == "__main__":
    structure(); mess(); mess_starboard(); hanging(); wardroom(); starboard_cabins(); lamps(); RM.save(os.path.join(faces.HERE, "../accommodation_mesh.glb"))
