extends "res://stations/tests/test_whole_boat.gd"
## The whole U-class, put through the same work as the T-class.


func _init() -> void:
	boat = "u_class"


## boat-art is bringing this telephone out from behind the wardroom cupboard; take this away when it is done.
func _skips(id: String) -> bool:
	return id == "telephone_wardroom" or super(id)
