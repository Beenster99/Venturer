"""U-class conning tower: the T-class tube, lower and shorter. Height from the class's side view. Run: python3 conning_tower.py [--fast]"""
from borrow import *
import conning_tower as C                # the T-class script; this one is run, never imported

RM = make("conning_tower", .25, 1.65, seed=13)
if __name__ == "__main__":
    borrow(C, RM, 0, -.18, -.10, paint=dict(cloth="cloth_navy", wood="green_paint", wood_dark="grey"), HIGH=5.13)
    C.tube(); C.hatch(C.LOW, "control_room_conning_tower", "Lower hatch", False); C.hatch(C.HIGH, "conning_tower_bridge", "Upper hatch", True); C.fittings(); save(RM)
