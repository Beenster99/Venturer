"""What every V-class room starts from: her welded white hull, her own page of faces, and the older classes' scripts to borrow from."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, "../../../t_class/rooms/make"), os.path.join(HERE, "../../make")]
import faces, v_faces
from furniture import *
from borrowing import Moved, borrow, script

R0 = 2.30                      # pressure hull radius about the deck line
FAST = "--fast" in sys.argv
PAINT = dict(cream="white", cork="white", wood_dark="grey", cloth_navy="cloth_green")
own = {k: f() for k, f in v_faces.BLACK.items() if k in ("deep", "battery")}; own.update(orders_p=v_faces.order_fan(560, "PORT"), orders_s=v_faces.order_fan(560, "STARBOARD"))
faces.finish(v_faces.again(faces.ATLAS, own), os.path.join(HERE, "../dials_rooms.png"))


def make(name, z0, z1, radius=R0, seed=68):
    rm = Room(name, z0, z1, radius, seed=seed, fast=FAST); rm.uv = faces.uv; rm.paint = PAINT; rm.riveted = False; return rm


def u_class(name):
    """The U-class script of that name. Its rooms are nearest to hers in size."""
    return script(os.path.join(HERE, "../../../u_class/rooms/make", name+".py"))


def save(rm): rm.save(os.path.join(HERE, f"../{rm.name}_mesh.glb"))
