extends RefCounted


## Whatever a player can point at has to say what it is and what it does.
func test_every_control_is_explained() -> String:
	var path := "res://assets/boats/t_class/interior.tscn"
	if not ResourceLoader.exists(path): return ""
	var boat: Node = (load(path) as PackedScene).instantiate()
	var missing := PackedStringArray()
	for node in boat.find_children("*", "Node3D", true, false):
		if node.has_meta("control_id"):
			var id: String = node.get_meta("control_id")
			var info := ControlGuide.info(id, "")
			if info.name == "" or info.get("detail", "") == "" and id != "handbook" or info.page == "":
				missing.append(id)
	boat.free()
	return "" if missing.is_empty() else "not explained: " + ", ".join(missing)
