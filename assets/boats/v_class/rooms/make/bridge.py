"""V-class open bridge. Its outline follows the exterior model, so it drops in place of that model's plain bridge. Run: python3 bridge.py [--fast]"""
from borrow import *
import bridge as B                       # the T-class script; this one is run, never imported

FLOOR, ZF, ZA = 5.5, -1.85, 3.65
RM = make("bridge", ZF, ZA, seed=79); RM.chunk = 2.5; U = u_class("bridge"); U.FLOOR, U.ZF, U.ZA, U.DROP = FLOOR, ZF, ZA, FLOOR-B.FLOOR
if __name__ == "__main__":
    borrow(B, RM, y=U.DROP, ZF=ZF, ZA=ZA, HALF=1.18, NOSE=1.2, TAIL=1.6, HATCH=.95, SCOPE=1.80, LADDER=2.42, RIM=([-1.85, -.45, .75, 2.35, 3.65], [h-U.DROP for h in (6.76, 6.68, 6.55, 6.40, 6.10)]))
    B.walls(); B.floor(); B.hatch(); B.standards(); g = U.Gathered(RM)
    for k in ("put", "solid", "add", "node", "control"): setattr(B, k, getattr(g, k))
    B.RM = g; B.REACH = .14; B.fittings(); save(RM)
