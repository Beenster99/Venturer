"""U-class after space: the steering gear in the narrowing stern, with two berths and the small lathe squeezed in ahead of it. The space is
measured from a published side view; its contents are an estimate. Run: python3 after_ends.py [--fast]"""
from borrow import *
import after_ends as X                   # the T-class script; this one is run, never imported

F, A = 17.0, 21.1
RM = make("after_ends", F, A, lambda z: R0-.16*max(0, (z-10)/7)**2.4, 117); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
GEAR = 18.95                             # where the steering gear begins


def structure():
    RM.shell(); RM.bulkhead(F, 1, ((0, .66, 1.72, .06),), (-1.6, -1.1, -.6, .6, 1.1, 1.6), below=.4); RM.bulkhead(A, -1, (), (-1.3, -.85, .85, 1.3), below=.4); solid((0, 1, A), (4.4, 2.6, .12)); [solid((s*1.40, 1.2, F), (2.14, 2.6, .1)) for s in (-1, 1)]
    RM.plates(-1.30, 1.30, F+.02, A-.02, "chequer", .65, .80); [add("dark", box(.6, .01, A-F, .001), T(s*1.6, -.02, (A+F)/2)) for s in (-1, 1)]; RM.floor(); solid((-1.8, 1, (F+A)/2), (.6, 2.2, A-F)); solid((1.8, 1, (F+A)/2), (.6, 2.2, A-F))
    f = T(0, 0, F+.014); RM.face("p_f117", .10, .073, f @ T(0, 1.92, .004)); RM.phone("after_ends", f @ T(-.70, 1.36, 0)); RM.extinguisher("after_ends", T(-.50, .02, F+.12)); RM.dial(.16, "depth", f @ T(-.70, 1.62, 0), 90); put(junction_box(.2, .2, .09, "cream", (3, 1)), f @ T(-1.05, 1.42, 0))


def berths():
    """Two berths to port over kit lockers, and the men's oilskins."""
    z = 18.05; m = frame((-1.62, 0, z), (1, 0, 0)); L = 1.78; k = Part(); k.add("grey", box(L, .42, .60, .005), T(0, .21, .36)); [k.add("grey", box(L/3-.02, .34, .012, .004), T((i-1)*L/3, .21, .668)) for i in range(3)]; [k.add("brass", torus(.015, .003, 14, 6), T((i-1)*L/3+.18, .23, .677)) for i in range(3)]; put(k, m); solid((-1.30, .8, z), (.72, 1.6, L))
    [put(bunk(L-.04, .60, 90+i), m @ T(0, y, .06)) for i, y in enumerate((.50, 1.16))]; [add("steel", box(.04, 1.66, .04, .004), m @ T(q*L/2, .83, .70)) for q in (-1, 1)]; add("brass", sweep([(-L/2, 1.62, .70), (L/2, 1.62, .70)], .008, 8), m); put(cloth(.34, 1.06, 4, .03, "cloth_navy", 95, .05), m @ T(-L/2+.20, 1.61, .70)); put(stowed_kitbag("canvas", .8), T(-1.02, 1.30, GEAR+.28))


def gear():
    borrow(X, RM, z=-7.42, paint=dict(cream="grey")); X.chamber(); borrow(X, RM, z=-11.1, paint=dict(cream="green_paint", bright="brass"), FLANGE=(.86, 1.74, 18.45+11.1)); X.steering(); borrow(X, RM, x=-.06, z=-11.1-.92, paint=dict(green_paint="grey")); X.lathe_bench()


def overhead():
    RM.longs((24, 48), 1.0, z1=A-.12); RM.looms((-12,), 9); RM.cross_pipe(18.3, -.95, .95, 1.84, .028, valves=((-.38, .13),)); RM.cross_pipe(20.2, -.85, .85, 1.74, .026, valves=((.32, .13),)); RM.droppers(3, z0=19.2, ys=(1.52, 1.62), xs=(.55, .75))
    RM.lamp("berths", T(-.14, 1.92, 17.95) @ R("x", 90), False, .85, 3.0, True); RM.lamp("gear", T(-.14, 1.76, 20.25) @ R("x", 90), True, .85, 2.8, True); RM.lamp("night0", T(.14, 1.88, 19.1) @ R("x", 90), False, .9, 2.8, True, "red", .8)


if __name__ == "__main__": structure(); berths(); gear(); overhead(); save(RM)
