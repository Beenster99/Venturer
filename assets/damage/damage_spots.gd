class_name DamageSpots
extends Resource
## Where trouble can start in one class of boat, found by assets/damage/tools/find_spots.gd from the rooms' own geometry.

## Compartment id -> {z0, z1, floor, ceiling, jets, drips, fires}. A jet is {at, way, side, end, t}: it leaves `side`
## (the outward normal) with the direction `way`, flies t seconds at JET_SPEED and lands at `end`. A drip is {at, end}, a fire {at, room}.
@export var rooms: Dictionary = {}

const JET_SPEED := 8.0
