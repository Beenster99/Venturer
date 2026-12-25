"""A torpedo on its own, for loading by hand: nose along -Z, the origin at the tip of its tail, the screws as nodes of their own that turn
about Z. Run: python3 torpedo.py"""
import os
from parts import *

L = 6.58
body = Node("Torpedo", I4, None, Part().put(torpedo(L, screws=False), T(0, 0, -L/2)), length_m=L, radius_m=.2665, alone=1, loose=1)
nodes = [body]+[Node(f"Screw_{k+1}", T(0, 0, -z), body, torpedo_screw(k), turns=1-2*k, loose=1) for k, z in enumerate(SCREWS)]
write_glb(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../torpedo_mesh.glb"), nodes+shadow_nodes(nodes), bake_ao(nodes))
print("triangles", body.part.tris())
