"""Lets a U-class room use pieces written for the T-class ones: placed elsewhere, turned, or painted differently."""
import copy, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "../../../t_class/rooms/make"))
import faces
from furniture import *

R0 = 2.26                      # pressure hull radius about the deck line, 0.18 less than the T-class
FAST = "--fast" in sys.argv


def make(name, z0, z1, radius=R0, seed=37):
    rm = Room(name, z0, z1, radius, seed=seed, fast=FAST); rm.uv = faces.uv; return rm


def save(rm): rm.save(os.path.join(HERE, f"../{rm.name}_mesh.glb"))


class Moved(Room):
    """The same room seen from another origin. What is placed through it lands moved; the hull stays where it is."""
    def __init__(self, room, m=I4, paint=None): self.__dict__ = copy.copy(room.__dict__); self.room, self.m, self.paint = room, m, paint or {}; self.back = np.linalg.inv(m)
    def put(self, part, m=I4, swap=None):
        if part.items: v = np.concatenate([g.v for _, g in part.items]); c = np.eye(4); c[:3, 3] = (v.min(0)+v.max(0))/2; q = Part(); q.put(part, np.linalg.inv(c), {**self.paint, **(swap or {})}); self.room.put(q, self.m @ m @ c)
    def solid(self, c, s, yaw=0.0): self.room.solid((self.m @ np.append(c, 1.0))[:3], s, yaw+math.degrees(math.atan2(self.m[0, 2], self.m[2, 2])))
    def node(self, name, m, parent=None, part=None, **meta): return self.room.node(name, m if parent is not None else self.m @ m, parent, part, **meta)
    def hull(self, side, y, z, out=0.0): p = self.m @ np.array([0, y, z, 1.0]); return self.back @ self.room.hull(side*(1 if self.m[0, 0] > 0 else -1), p[1], p[2], out)
    def over(self, phi, z, out=0.0): return self.back @ self.room.over(phi, (self.m @ np.array([0, 0, z, 1.0]))[2], out)
    def pc(self, phi, out, z): return tuple((self.back @ np.append(self.room.pc(phi, out, (self.m @ np.array([0, 0, z, 1.0]))[2]), 1.0))[:3])
    def half(self, y, z=None, out=0.0): return self.room.half(y, None if z is None else (self.m @ np.array([0, 0, z, 1.0]))[2], out)


def borrow(module, room, x=0.0, y=0.0, z=0.0, turn=0.0, paint=None, **values):
    """Point a T-class room's script at this room, moved by x, y, z after a turn about the upright, with some of its values changed."""
    rm = Moved(room, T(x, y, z) @ R("y", turn), paint)
    for k in ("put", "solid", "add", "node", "control"):
        if hasattr(module, k): setattr(module, k, getattr(rm, k))
    module.RM = rm
    for k, v in values.items(): assert hasattr(module, k), k; setattr(module, k, v)
    return module
