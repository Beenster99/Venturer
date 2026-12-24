"""V-class steering compartment. The gyro compass, and the black cushions on sacks of rope where a man off watch can lie down, follow a photograph taken
aboard HMS Voracious; the gear is the older classes', moved to fit. Run: python3 after_ends.py [--fast]"""
from borrow import *
import after_ends as X                   # the T-class script; this one is run, never imported

F, A = 17.9, 22.4
RM = make("after_ends", F, A, lambda z: R0-.16*max(0, (z-10.5)/7.4)**2.4, 118); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
U = borrow(u_class("after_ends"), RM, z=.92)


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((0, .66, 1.72, .06),), (-1.6, -1.1, -.6, .6, 1.1, 1.6), below=.4); RM.bulkhead(A, -1, (), (-1.3, -.85, .85, 1.3), below=.4); solid((0, 1, A), (4.4, 2.6, .12)); [solid((s*1.40, 1.2, F), (2.14, 2.6, .1)) for s in (-1, 1)]
    RM.plates(-1.30, 1.30, F+.02, A-.02, "chequer", .65, .80); [add("dark", box(.6, .01, A-F, .001), T(s*1.6, -.02, (A+F)/2)) for s in (-1, 1)]; RM.floor(); [solid((s*1.8, 1, (F+A)/2), (.6, 2.2, A-F)) for s in (-1, 1)]
    f = T(0, 0, F+.014); RM.face("p_f117", .10, .073, f @ T(0, 1.92, .004)); RM.phone("after_ends", f @ T(-.70, 1.36, 0)); RM.extinguisher("after_ends", T(-.50, .02, F+.12)); RM.dial(.16, "deep", f @ T(-.70, 1.62, 0), 90, "steel"); put(junction_box(.2, .2, .09, "white", (3, 1)), f @ T(-1.05, 1.42, 0))


def gear():
    borrow(X, RM, z=-6.52); X.chamber(); borrow(X, RM, z=-9.8, paint=dict(wood_dark="black"), FLANGE=(.86, 1.78, 19.10+9.8)); X.steering()


def gyro():
    """The master gyro compass in its white binnacle, with a black ring and a glass top, and its motor box beside it."""
    q = T(-1.10, 0, 20.42); g = Part(); g.add("white", lathe([(.20, 0), (.20, .04), (.13, .08), (.12, .42), (.21, .54), (.24, .62), (.24, .80)], 48, .005), R("x", -90)); g.add("black", lathe([(.24, .80), (.262, .80), (.262, .87), (.215, .895), (.205, .87)], 56, .003), R("x", -90)); g.add("dials", disc(.21, .872, 48, uv["compass"]), R("x", -90)); g.add("glass", disc(.21, .888, 36), R("x", -90)); g.add("steel", bolts(8, .25, .006, .006, .872), R("x", -90)); g.add("white", box(.30, .30, .16, .010, .02), T(-.10, 1.20, 0)); g.add("cable", sweep(fillet([(-.10, 1.05, 0), (-.20, .95, 0), (-.20, .60, 0)], .05), .012, 8)); put(g, q); solid((-1.12, .5, 20.42), (.54, 1.0, .54))


def sacks():
    """Rope and canvas sacks heaped on the starboard side, with two black cushions laid over them."""
    rnd = np.random.default_rng(4)
    for i, (x, z, w) in enumerate(((1.16, 19.62, .66), (1.18, 20.08, .64))):
        n = 28; u = np.linspace(-1, 1, n); X_, Z_ = np.meshgrid(u, u); h = (1-np.abs(X_)**4)*(1-np.abs(Z_)**4); y = .40*h**.35+.025*np.sin(5*X_+i)*np.cos(4*Z_+2*i)*h; g = quad(w, .50, z=0, nx=n-1, ny=n-1); v = g.v.copy(); a, b = v[:, 0]/(w/2), v[:, 1]/.25; hh = np.clip((1-np.abs(a)**4)*(1-np.abs(b)**4), 0, 1); v[:, 2] = .42*hh**.35+.025*np.sin(5*a+i)*np.cos(4*b+2*i)*hh; g.v = v
        t = v[g.f]; fn = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]); nn = np.zeros_like(v); [np.add.at(nn, g.f[:, k], fn) for k in range(3)]; g.n = nn/np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9); put(Part().add("cloth", g), T(x, .0, z) @ R("x", -90))
        put(cushion(.60, .40, .09), T(x-.02, .405, z) @ R("y", 6*i-3) @ R("z", 3-5*i))
    for i in range(5): add("rope", torus(.15-.004*i, .012, 32, 8).moved(R("x", 90)), T(.62, .016+i*.022, 19.30))
    solid((1.18, .3, 19.85), (.68, .6, 1.0))


def overhead():
    RM.longs((24, 48), 1.0, z1=A-.12); RM.looms((-12,), 9); RM.cross_pipe(19.3, -.95, .95, 1.88, .028, valves=((-.38, .13),)); RM.cross_pipe(21.4, -.85, .85, 1.78, .026, valves=((.32, .13),)); RM.droppers(3, z0=20.2, ys=(1.56, 1.66), xs=(.55, .75))
    for x, z in ((-.55, 20.0), (.10, 20.6)): f = Part(); f.add("steel", lathe([(.07, 0), (.07, .20), (.11, .20), (.11, .235), (0, .235)], 32, .003)); f.add("white", lathe([(.115, .15), (.115, .19), (.07, .19)], 32, .002)); f.add("bright", bolts(8, .09, .010, .014, .235)); put(f, T(x, 2.02, z) @ R("x", 90))      # blanked flanges that hang from the deckhead
    RM.lamp("berths", T(-.14, 1.96, 18.85) @ R("x", 90), False, .85, 3.0, True); RM.lamp("gear", T(-.14, 1.80, 21.5) @ R("x", 90), True, .85, 2.8, True); RM.lamp("sacks", RM.over(46, 19.7, .34), False, .45, 2.2, False); RM.lamp("night0", T(.14, 1.92, 20.2) @ R("x", 90), False, .9, 2.8, True, "red", .8)


if __name__ == "__main__": structure(); U.berths(); gear(); gyro(); sacks(); overhead(); save(RM)
