extends "res://stations/tests/test_control_room.gd"
## The S-class control room, put through the same work.


func _init() -> void:
	boat = "s_class"


## The lever for the external tube on her firing panel makes it ready.
func test_stern_lever() -> String:
	if not ResourceLoader.exists("res://assets/boats/s_class/interior.tscn"):
		return "there is no S-class"
	await _open()
	var found: bool = stations.controls.has("tubes_external")
	await _close()
	return "" if found else "there is no lever for No. 7 tube"
