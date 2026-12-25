"""V-class torpedo room and tube space. The two round-headed doorways side by side, ringed with bolts, and the benches in front of them follow
a photograph taken aboard HMS Voracious; torpedoes, berths and tackle are the U-class arrangement, moved to fit. Run: python3 stowage.py [--fast]"""
from borrow import *

BOW, B, A = -22.35, -20.4, -12.1       # behind the tube rear doors, tube space bulkhead, after bulkhead
DOORS = tuple((x, .62, 1.52, .18) for x in (-.45, .45)); DZ = -1.3
RM = make("stowage", BOW, A, lambda z: R0-max(0, -19.2-z)*.055, 26); uv = RM.uv; put, solid, node, add, control = RM.put, RM.solid, RM.node, RM.add, RM.control
U = borrow(u_class("stowage"), RM, z=DZ, BOW=BOW-DZ, B=B-DZ, A=A-DZ, FACE=BOW-DZ+.35, OFF=DZ)


def structure():
    RM.shell(); m = RM.bulkhead(B, 1, DOORS, (-1.75, -1.25, 0, 1.25, 1.75), below=1.1, back=True); RM.bulkhead(BOW+.1, 1, (), (), below=1.4, back=True); RM.bulkhead(A, -1, ((.40, .66, 1.74, .06),), (-1.75, -1.2, -.55, 1.1, 1.6), below=.4); RM.door_leaf(.40, A-.03, -1, .66, 1.74, .06, 1, 96, mat="white", to="stowage_messes", title="Door to the crew space")
    for x, w, h, sill in DOORS:            # a broad ring of plate round each doorway, held by bolts
        q = np.array(door_outline(w+.13, h+.13, 0)); q[:, 1] += sill-.065; hole = [(a, b+sill) for a, b in door_outline(w, h, 0)]; g = Part(); g.add("white", extrude([tuple(a) for a in q], .016, .002, holes=[hole[::-1]])); put(g, m @ T(x, 0, .012))
        c = np.array(door_outline(w+.075, h+.075, 0)); c[:, 1] += sill-.037; c = np.vstack([c, c[:1]]); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; add("steel", merge([bolt(.011, .010).moved(T(np.interp(t, d, c[:, 0]), np.interp(t, d, c[:, 1]), .028)) for t in np.arange(0, d[-1]-.04, .105)]), m @ T(x, 0, 0))
        s = -1 if x < 0 else 1; RM.door_leaf(x, B-.05, -1, w, h, sill, s, 112, mat="white", to="tube_space_stowage", title="Tube space doors", tag="_port" if s < 0 else "_starboard")
    RM.plates(-.86, .86, B+.03, A-.02, "chequer", .86, .96); RM.plates(-.92, .92, BOW+.40, B-.03, "deck_steel", .6, .7); RM.floor()
    for s in (-1, 1):
        add("steel", box(.03, .06, A-B, .004), T(s*.88, -.02, (A+B)/2)); add("dark", box(1.3, .01, A-B, .001), T(s*1.60, -.34, (A+B)/2)); solid((s*1.56, 1, (A+B)/2), (1.26, 2.3, A-B)); solid((s*1.62, 1, (BOW+B)/2), (1.3, 2.3, B-BOW)); solid((s*1.53, 1.2, B), (1.52, 2.6, .1))
    solid((0, 1, BOW+.23), (3, 2.4, .5)); solid((0, 1.2, B), (.28, 2.6, .1)); solid((-1.10, 1.2, A), (2.34, 2.6, .1)); solid((1.55, 1.2, A), (1.64, 2.6, .1)); solid((0, 1.97, B), (1.6, .5, .1))


def bulkhead_fittings():
    m = T(0, 0, B+.014); RM.face("p_f25", .10, .073, m @ T(0, 2.02, .004)); put(sheet(uv["n_load"], .17, .227, 3), m @ T(0, 1.42, .093) @ R("x", 90)); add("wood", box(.20, .26, .010, .002), m @ T(0, 1.42, .086))
    for x, y, d, w in ((-1.02, 1.62, .17, "red_paint"), (1.02, 1.64, .17, "steel"), (-1.12, 1.24, .14, "black"), (1.12, 1.26, .14, "brass"), (0, 1.74, .13, "steel")): put(valve(d, wheel=w, stem=.09, s=.028), m @ T(x, y, .08)); put(pipe([(x, y-.9, .05), (x, y-.05, .07)], .020, "white"), m) if x else None
    for x, y, n, a in ((-.90, 1.88, "g1", 30), (-1.10, 1.80, "g0", -20), (.90, 1.88, "g2", 0)): RM.dial(.15, n, m @ T(x, y, .004), a, "steel")
    put(voice_pipe([(1.20, 1.95, .05), (1.20, 1.60, .05), (1.18, 1.50, .13)], .018, .05), m)
    m = T(0, 0, A-.014) @ R("y", 180); RM.phone("stowage", m @ T(.18, 1.36, 0)); RM.dial(.17, "deep", m @ T(.18, 1.66, 0), 95, "steel"); RM.face("p_mess", .20, .057, m @ T(-.40, 1.92, .004)); put(sheet(uv["n_rounds"], .19, .218, 5), m @ T(.46, 1.50, .004) @ R("x", 90)); RM.extinguisher("stowage", m @ T(.10, .40, .08))
    for i in range(6): bx = Part(); bx.add("grey", box(.25, .19, .15, .004)); bx.add("bright", torus(.018, .003, 14, 6), T(0, 0, .078)); put(bx, m @ T(.86+(i % 3)*.27, 1.36+(i//3)*.21, .09))
    RM.face("p_dsea", .20, .057, m @ T(1.12, 1.76, .10)); put(coat(31, "cloth_oil", .95), m @ T(-1.05, 1.64, .06)); put(junction_box(.2, .22, .1, "white", (3, 1)), m @ T(-1.32, 1.35, 0))


def benches():
    """A bench each side in front of the doorways, where the seamen sit, with polished staples and pull rods on the frames above."""
    for s in (-1, 1):
        b = Part(); b.add("grey", box(1.12, .38, .36, .005), T(0, .20, 0)); [b.add("grey", box(.50, .28, .012, .004), T(q*.27, .20, .184)) for q in (-1, 1)]; [b.add("bright", torus(.015, .003, 14, 6), T(q*.27, .24, .194)) for q in (-1, 1)]; b.put(cushion(1.12, .40, .06), T(0, .39, 0)); put(b, T(s*1.05, 0, B+.72) @ R("y", -s*90))
        add("wood", box(.30, .03, 1.1, .004), T(s*1.36, .98, B+.72)); [put(crockery(k), T(s*1.34, .996, B+.45+.5*k)) for k in (0, 1)]
        for z in (B+.30, B+1.22): add("bright", sweep(fillet([(s*1.42, .60, z), (s*1.18, .70, z), (s*1.10, 1.80, z), (s*1.30, 1.92, z)], .06), .013, 10)); add("bright", cyl(.022, .10, 14, .002, -.05), T(s*1.13, 1.35, z) @ R("x", 90))

    RM.lamp("benches", T(.05, 2.02, B+1.05) @ R("x", 90), False, .85, 3.2, False)


if __name__ == "__main__":
    structure(); U.tubes(); bulkhead_fittings(); benches(); U.B += 1.30; U.torpedoes(); U.B -= 1.30; U.aisle(); U.overhead(); save(RM)
