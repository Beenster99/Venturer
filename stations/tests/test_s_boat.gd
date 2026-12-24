extends "res://stations/tests/test_whole_boat.gd"
## The whole S-class, put through the same work as the T-class.


func _init() -> void:
	boat = "s_class"


## Her wardroom opens straight into the control room, with the watertight door forward of it.
func _doors() -> Array:
	return DOORS.map(func(id: String) -> String: return "messes_wardroom" if id == "wardroom_control_room" else id)
