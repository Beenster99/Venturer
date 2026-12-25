"""U-class open bridge: smaller and lower than the T-class one, with the same watch kept on it. Its outline follows the exterior model, so it
drops in place of that model's plain bridge. Run: python3 bridge.py [--fast]"""
from borrow import *
import bridge as B                       # the T-class script; this one is run, never imported

FLOOR, ZF, ZA, HALF = 4.95, -1.80, 3.90, 1.18
DROP = FLOOR-B.FLOOR
RM = Room("bridge", ZF, ZA, seed=78, chunk=2.5, fast=FAST); RM.uv = faces.uv


class Gathered(Moved):
    """Draws what stood along the longer bridge ahead of its periscopes in towards them, and a little inboard."""
    def spot(self, p): return np.array([p[0]*(HALF/B0), p[1]+DROP, float(np.interp(p[2], [-3.03, -1.30, -.50, 9], [ZF, -.62, -.40, 9.1]))])
    def shift(self, p): return T(*(self.spot(p)-p))
    def put(self, part, m=I4, swap=None):
        if part.items: v = np.concatenate([g.v for _, g in part.items]); c = np.eye(4); c[:3, 3] = (v.min(0)+v.max(0))/2; q = Part(); q.put(part, np.linalg.inv(c), swap); w = m @ c; self.room.put(q, self.shift(w[:3, 3]) @ w)
    def solid(self, c, s, yaw=0.0): self.room.solid(self.spot(np.array(c, float)), s, yaw)
    def node(self, name, m, parent=None, part=None, **meta): return self.room.node(name, m if parent is not None else self.shift(m[:3, 3]) @ m, parent, part, **meta)


B0 = B.HALF
if __name__ == "__main__":
    borrow(B, RM, y=DROP, ZF=ZF, ZA=ZA, HALF=HALF, NOSE=1.2, TAIL=1.6, HATCH=.95, SCOPE=2.10, LADDER=2.72, RIM=([-1.80, -.75, -.15, 1.65, 2.65, 3.90], [h-DROP for h in (6.23, 6.17, 6.05, 5.95, 5.80, 5.50)]))
    B.walls(); B.floor(); B.hatch(); B.standards()
    g = Gathered(RM)
    for k in ("put", "solid", "add", "node", "control"): setattr(B, k, getattr(g, k))
    B.RM = g; B.REACH = .14; B.fittings(); save(RM)
