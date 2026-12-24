"""V-class conning tower: the T-class tube, a little lower, in her white paint. Height from the class's side view. Run: python3 conning_tower.py [--fast]"""
from borrow import *
import conning_tower as C                # the T-class script; this one is run, never imported

RM = make("conning_tower", .25, 1.65, seed=14)
if __name__ == "__main__":
    borrow(C, RM, 0, -.14, -.10, paint=dict(wood="grey"), HIGH=5.64); C.tube(); C.hatch(C.LOW, "control_room_conning_tower", "Lower hatch", False); C.hatch(C.HIGH, "conning_tower_bridge", "Upper hatch", True); C.fittings(); save(RM)
