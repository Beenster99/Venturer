"""S-class conning tower: a steel tube a little narrower than the T-class one, its ladder to starboard so that both periscopes stay clear.
Its height follows the exterior model; its fittings are an estimate. Run: python3 conning_tower.py [--fast]"""
from borrow import *
import conning_tower as C                # the T-class script; this one is run, never imported

Z, RADIUS, LOW, HIGH = .92, .64, 2.33, 5.93        # axis, inside radius, lower plate, bridge deck
RM = make("conning_tower", Z-.70, Z+.70, seed=13)
if __name__ == "__main__":
    dy = LOW-C.LOW; borrow(C, RM, -C.ZC, dy, Z, 90, paint=dict(cream="white_worn", cloth="cloth_navy", wood="teak"), HR=RADIUS, HIGH=HIGH-dy)
    C.tube(); C.hatch(C.LOW, "control_room_conning_tower", "Lower hatch", False); C.hatch(C.HIGH, "conning_tower_bridge", "Upper hatch", True); C.fittings()
    for n in RM.nodes:                 # where a climber stands at each end
        if n.name == "Climb_control_room": n.m = T(-.10, 0, Z)
        if n.name == "Climb_bridge": n.m = T(.62, HIGH, .52)
    save(RM)
