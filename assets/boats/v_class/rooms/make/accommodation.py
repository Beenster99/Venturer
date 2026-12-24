"""V-class crew space, pantry and wardroom, between the torpedo room and the control room. The wire-framed shade over the mess table and the clock
behind it follow a photograph taken aboard HMS Voracious; the division of the space is an estimate. Run: python3 accommodation.py [--fast]"""
from borrow import *
import quarters

F, M, W, A = -12.1, -8.45, -7.65, -4.4          # forward bulkhead, after end of the mess, wardroom partition, after bulkhead
PX0, PX1 = .04, .78
RM = make("accommodation", F, A, seed=43); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
RM.paint = {**PAINT, "orange_wood": "wood"}
FORE = borrow(u_class("accommodation"), RM, z=-1.0); AFT = borrow(u_class("accommodation"), RM, z=-.2, PANEL="white", TRIM="grey")


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((.40, .66, 1.74, .06),), (-1.75, -1.1, -.5, 1.15, 1.65), below=.3); RM.bulkhead(A, -1, ((.40, .70, 1.76, .05),), (-1.7, -1.05, -.45, 1.15, 1.65), below=.3, back=True); RM.door_leaf(.40, A-.03, -1, .70, 1.76, .05, -1, 97, mat="white", to="wardroom_control_room", title="Door to the control room")
    add("lino", box(4.4, .02, A-F, .001), T(0, -.012, (A+F)/2)); RM.plates(PX0+.02, PX1-.02, F+.02, A-.02, "chequer", .70, .98); RM.floor()
    for x0, x1, z in ((-2.5, .06, F), (.74, 2.5, F), (-2.5, .04, A), (.76, 2.5, A)): solid(((x0+x1)/2, 1.2, z), (x1-x0, 2.6, .1))
    for z, f in ((M, -1), (W, 1)): RM.cross_wall(z, -2.2, PX0-.02, 2.2, f, "white", "grey"); RM.cross_wall(z, PX1+.02, 2.2, 2.2, f, "white", "grey")
    solid((-1.85, 1, (F+A)/2), (.75, 2.2, A-F)); solid((1.70, 1, (F+A)/2), (1.5, 2.2, A-F))
    [add("grey", box(.05, h, .06, .004), T(x, h/2, z)) for z in (M, W) for x, h in ((PX0-.03, 2.05), (PX1+.03, 1.95))]


def pantry():
    """Between the two: a steward's pantry to port, open to the passage, and the heads to starboard."""
    zc = (M+W)/2; L = W-M-.08; m = frame((-1.30, 0, zc), (1, 0, 0)); c = Part(); c.add("grey", box(L, .84, .56, .005), T(0, .42, 0)); [c.add("white", box(L/2-.03, .62, .014, .004), T(q*L/4, .40, .284)) for q in (-1, 1)]; [c.add("bright", box(.012, .10, .016, .002), T(q*.04, .52, .295)) for q in (-1, 1)]; c.add("steel", box(L, .030, .60, .004), T(0, .86, .01)); c.add("bright", box(.38, .010, .34, .003), T(-.10, .877, 0)); c.add("dark", box(.31, .004, .27, .001), T(-.10, .883, 0)); c.add("bright", sweep(fillet([(-.10, .87, -.23), (-.10, 1.10, -.23), (-.10, 1.10, -.04), (-.10, 1.03, -.04)], .04), .010, 9)); put(c, m); solid((-1.30, .5, zc), (.62, 1.0, L))
    for y in (1.22, 1.50):
        s = m @ T(0, y, -.12); add("wood", box(L, .02, .22, .003), s); add("bright", sweep([(-L/2, .06, .10), (L/2, .06, .10)], .005, 8), s); [put(mug("enamel"), s @ T(-.26+.105*i, .012, 0) @ R("y", 60*i) @ R("x", -90)) for i in range(6)] if y < 1.4 else [put(crockery(i), s @ T(-.17+.30*i, .012, 0)) for i in range(2)]
    put(saucepan(.11, .13, "bright", True), m @ T(.24, .877, .05) @ R("y", 150)); put(cloth(.26, .34, 3, .02, "canvas", 77, .1), m @ T(-.24, .84, .31)); RM.lamp("pantry", RM.over(-24, zc, .22), False, .5, 2.2, False)
    RM.wall(PX1+.02, M+.04, W-.04, 1.96, -1, "white", "grey"); d = T(PX1+.012, 0, zc) @ R("y", -90); add("grey", box(.62, 1.80, .03, .005), d @ T(0, .92, .012)); add("white", box(.52, 1.70, .03, .006), d @ T(0, .90, .026)); add("bright", ball(.022, 14, 8), d @ T(.20, .92, .062)); RM.face("p_heads", .15, .046, d @ T(0, 1.52, .043))


def shade():
    """The wide parchment shade in its wire frame, low over the mess table."""
    p, g = lampshade(.44, .20); [p.add("steel", torus(r, .0028, 40, 6), T(0, y, 0) @ R("x", 90)) for r, y in ((.226, -.16), (.14, .02))]; m = T(-.90, 1.80, -10.55); add("cable", sweep([(-.90, 2.12, -10.55), (-.90, 1.81, -10.55)], .005, 6)); put(p, m); RM.node("Lamp_white_mess", m, None, g, lamp="shade", energy=1.9, range=4.0, shadow=1, offset=0.0, drop=.13)


def overhead():
    RM.longs((23, 48), 1.0, z1=M-.05); RM.longs((26, 46), .8, z0=W+.1, second=False); RM.looms((-9,), 9, F+.1, M-.1); RM.looms((14,), 8, W+.1, A-.1)
    RM.cross_pipe(-11.6, -1.0, 1.0, 1.94, .028, valves=((-.32, .12),)); RM.cross_pipe(-8.95, -1.0, 1.0, 1.95, .024, valves=((.2, .12),)); RM.cross_pipe(-5.0, -1.0, 1.0, 1.94, .026, valves=((-.3, .12),)); RM.droppers(4, F+.5, M-.4, ys=(1.78, 1.86), xs=(.60, .88)); RM.boxes(2, y=(1.42, 1.60), z0=F+.3, z1=M-.2, side=(-1,), out=.16)
    m = frame((1.30, 1.74, (F+M)/2), (-.8, -.6, 0)); L = M-F-.2; add("white", box(L, .20, .16, .008, .03), m); [put(louvre(.20, .12), m @ T(x, 0, .082)) for x in np.arange(-L/2+.5, L/2-.3, 1.2)]
    RM.leak("messes_1", "Weeping flange over the mess table", frame((-.90, 1.68, -11.35), (.9, -.3, .3)), .12); RM.leak("messes_2", "Weeping flange over the berths", frame((.94, 1.74, -8.85), (-.9, -.3, 0)), .12)
    shade(); RM.lamp("mess_a", T(.10, 2.10, -9.15) @ R("x", 90), False, .75, 3.0, True)
    p, g = lampshade(.34, .20); m = T(-.96, 1.88, -6.18); add("cable", sweep([(-.96, 2.07, -6.18), (-.96, 1.89, -6.18)], .005, 6)); put(p, m); RM.node("Lamp_white_wardroom", m, None, g, lamp="shade", energy=1.7, range=3.4, shadow=1, offset=0.0, drop=.13)
    RM.leak("wardroom_1", "Weeping flange over the captain's berth", frame((.94, 1.74, -6.65), (-.9, -.3, 0)), .12); RM.leak("wardroom_2", "Weeping flange over the settee", frame((-.90, 1.68, -5.30), (.9, -.3, -.2)), .12)
    RM.lamp("captain", frame((1.54, 1.50, -5.85), (-1, -.3, 0)), False, .45, 2.0, False, scale=.7); RM.lamp("flat", T(.42, 2.06, -5.1) @ R("x", 90), False, .55, 2.6, False); RM.lamp("pantry_flat", T(.42, 2.06, -7.35) @ R("x", 90), False, .6, 2.8, True); [RM.lamp(f"night{i}", T(x, 2.06, z) @ R("x", 90), False, .85, 2.8, True, "red", .8) for i, (x, z) in enumerate(((.30, -11.0), (.42, -7.0)))]


def notices(): quarters.notice_wall(RM, uv, T(0, 0, M-.021) @ R("y", 180), .06, 1.35, 5, "blanket")


if __name__ == "__main__": structure(); FORE.mess(); notices(); FORE.berths(); pantry(); AFT.wardroom(); AFT.captain(); overhead(); save(RM)
