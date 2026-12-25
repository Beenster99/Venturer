"""S-class open bridge. Its outline follows the exterior model, so it drops in place of that model's plain bridge; the fittings are the T-class
ones, drawn in to suit a shorter bridge. Run: python3 bridge.py [--fast]"""
from borrow import *
import bridge as B                       # the T-class script; this one is run, never imported

FLOOR, ZF, ZA, HALF = 5.93, -2.00, 3.30, 1.20
DROP = FLOOR-B.FLOOR; HATCH = .92; WIDE = B.HALF
RM = Room("bridge", ZF, ZA, seed=79, chunk=2.5, fast=FAST); RM.uv = faces.uv


class Gathered(Moved):
    """Draws what stood along the longer bridge ahead of its periscopes in towards them, and a little inboard."""
    def spot(self, p): return np.array([p[0]*(HALF/WIDE), p[1]+DROP, float(np.interp(p[2], [-3.03, -1.30, -.50, 1.8, 2.62, 4.37], [ZF, -.70, -.42, 1.70, 2.42, ZA]))])
    def shift(self, p): return T(*(self.spot(p)-p))
    def put(self, part, m=I4, swap=None):
        if part.items: v = np.concatenate([g.v for _, g in part.items]); c = np.eye(4); c[:3, 3] = (v.min(0)+v.max(0))/2; q = Part(); q.put(part, np.linalg.inv(c), swap); w = m @ c; self.room.put(q, self.shift(w[:3, 3]) @ w)
    def solid(self, c, s, yaw=0.0): self.room.solid(self.spot(np.array(c, float)), s, yaw)
    def node(self, name, m, parent=None, part=None, **meta): return self.room.node(name, m if parent is not None else self.shift(m[:3, 3]) @ m, parent, part, **meta)


if __name__ == "__main__":
    rim = ([ZF, -.60, .60, 2.00, 3.30], [h-DROP for h in (7.13, 7.05, 6.93, 6.78, 6.48)])
    borrow(B, RM, y=DROP, ZF=ZF, ZA=ZA, HALF=HALF, NOSE=1.2, TAIL=1.6, HATCH=HATCH, SCOPE=1.80, LADDER=2.42, RIM=rim); B.walls(); B.floor(); B.standards()
    borrow(B, RM, -HATCH, DROP, HATCH, 90); B.hatch()                  # the lid is hinged aft, over the tower's ladder
    g = Gathered(RM)
    for k in ("put", "solid", "add", "node", "control"): setattr(B, k, getattr(g, k))
    B.RM = g; B.REACH = .16; B.fittings(); save(RM)
