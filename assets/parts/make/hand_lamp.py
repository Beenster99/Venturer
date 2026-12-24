"""Builds the battery hand lamp that is hung up where the electric light has failed: python3 hand_lamp.py
A black battery case with a bail handle, and under it a clear globe in a wire guard. It hangs from its cord at the origin."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from parts import *

DROP = .20          # from the hook to the top of the case
up = R("x", -90)
p = Part()
p.add("rope", cyl(.0045, .72, 8), up); p.add("rope", ball(.011, 12, 8), T(0, .004, 0))
p.add("steel", sweep(fillet([(-.050, -DROP-.03, 0), (-.050, -DROP+.09, 0), (0, -.012, 0), (.050, -DROP+.09, 0), (.050, -DROP-.03, 0)], .03), .0028, 8))
case = -DROP-.125
p.add("black", lathe([(0, 0), (.050, 0), (.053, .004), (.053, .108), (.048, .118), (.020, .124), (0, .125)], 40, .002), T(0, case, 0) @ up)
for y in (.018, .098): p.add("brass", lathe([(.053, y), (.0555, y+.002), (.0555, y+.008), (.053, y+.010)], 40, .0005), T(0, case, 0) @ up)
p.add("steel", bolts(2, .052, .006, .005, 0), T(0, case+.10, 0) @ R("z", 0)); p.add("brass", box(.020, .010, .012, .002), T(0, case+.060, .055)); p.add("red", ball(.005, 10, 6), T(0, case+.072, .056))
p.add("brass", lathe([(.030, 0), (.047, 0), (.047, -.012), (.040, -.018), (.030, -.018)], 40, .001), T(0, case, 0) @ up)
for i in range(6):
    a = math.pi*i/3; p.add("steel", sweep([(.042*math.cos(a), case-.014, .042*math.sin(a)), (.050*math.cos(a), case-.050, .050*math.sin(a)), (.036*math.cos(a), case-.095, .036*math.sin(a)), (.006*math.cos(a), case-.112, .006*math.sin(a))], .0020, 6))
p.add("steel", torus(.050, .0020, 36, 6), T(0, case-.052, 0) @ R("x", 90)); p.add("steel", disc(.010, 0, 14), T(0, case-.113, 0) @ R("x", 90))
g = Part(); g.add("lamp_white", lathe([(0, -.092), (.018, -.088), (.033, -.066), (.035, -.040), (.030, -.016), (.026, -.010)], 28, .001))
case_n, lamp = Node("Case", I4, None, p), Node("Lamp_white_hand", T(0, case, 0), None, g, lamp="hand", energy=.62, range=4.2, shadow=1, drop=.055, offset=0)
write_glb(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../hand_lamp_mesh.glb"), [case_n, lamp], bake_ao([case_n, lamp]))
