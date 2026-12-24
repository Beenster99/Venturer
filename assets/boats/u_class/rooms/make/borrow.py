"""What every U-class room starts from: her hull, the shared dials, and the T-class scripts to borrow from."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "../../../t_class/rooms/make"))
import faces
from furniture import *
from borrowing import Moved, borrow

R0 = 2.26                      # pressure hull radius about the deck line, 0.18 less than the T-class
FAST = "--fast" in sys.argv


def make(name, z0, z1, radius=R0, seed=37):
    rm = Room(name, z0, z1, radius, seed=seed, fast=FAST); rm.uv = faces.uv; return rm


def save(rm): rm.save(os.path.join(HERE, f"../{rm.name}_mesh.glb"))
