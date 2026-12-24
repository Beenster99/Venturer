"""V-class wireless office to starboard and galley to port, abaft the control room: the U-class pair the other way round. The space is scaled from
her sister class's side view; what stands in it is an estimate. Run: python3 offices.py [--fast]"""
from borrow import *

F, A = 4.6, 6.8
RM = make("offices", F, A, seed=70); uv = RM.uv; put, solid, add = RM.put, RM.solid, RM.add
U = borrow(u_class("offices"), RM, z=11.25, turn=180, paint=dict(green_paint="red_paint"), F=4.45, A=6.63)


def structure():
    RM.shell(); RM.bulkhead(A, -1, ((0, .66, 1.76, .06),), (-1.8, -1.2, 1.2, 1.8), below=.3); RM.plates(-.62, .62, F+.02, A-.02, "chequer", .62, .88); [add("lino", box(1.5, .02, A-F, .001), T(s*1.36, -.012, (A+F)/2)) for s in (-1, 1)]; RM.floor()
    r = 2.25; hole = [(-.36, .02), (-.36, 1.86), (.36, 1.86), (.36, .02)]; a = np.linspace(0, math.pi, 49); add("white", extrude([(r*math.cos(t), r*math.sin(t)) for t in a], .012, .001, holes=[hole]), T(0, 0, F+.02))
    for s in (-1, 1): solid((s*1.43, 1.2, F), (2.1, 2.6, .12)); solid((s*1.43, 1.2, A), (2.2, 2.6, .1)); solid((s*1.95, 1, (F+A)/2), (.7, 2.2, A-F))


def rest():
    b = T(0, 0, A-.014) @ R("y", 180); RM.face("p_f89", .09, .065, b @ T(0, 1.94, .004)); RM.phone("control_room", b @ T(-.56, 1.40, 0)); RM.extinguisher("control_room", b @ T(-.50, .30, .08)); put(switch_box(.14, .2, .08), b @ T(-.86, 1.56, 0)); RM.face("p_quiet", .19, .059, b @ T(-.58, 1.66, .003))
    RM.leak("control_room_1", "Weeping flange over the galley", frame((-.92, 1.72, 6.35), (.9, -.35, 0)), .12); RM.leak("control_room_2", "Weeping flange over the wireless", frame((.92, 1.74, 5.05), (-.9, -.35, 0)), .12)
    RM.longs((26, 50), 1.0); RM.looms((-11, 11), 8); RM.cross_pipe(6.5, -1.0, 1.0, 1.95, .028, valves=((.32, .13),)); RM.droppers(2, ys=(1.80, 1.88), xs=(.66, .9))
    RM.lamp("wireless", T(.86, 1.88, 5.50) @ R("x", 90), False, .80, 2.8, True); RM.lamp("galley", T(-.80, 1.90, 5.75) @ R("x", 90), True, .85, 2.8, True); RM.lamp("night0", T(-.05, 2.08, 5.4) @ R("x", 90), False, .8, 2.6, True, "red", .8)


if __name__ == "__main__": structure(); U.wireless(); U.galley(); rest(); save(RM)
