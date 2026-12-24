extends RefCounted


## Whatever a player can point at, in any of the boats, has to say what it is and what it does.
func test_every_control_is_explained() -> String:
	var missing := {}
	for boat_id in Library.data_ids("boats"):
		var path := "res://assets/boats/%s/interior.tscn" % boat_id
		if not ResourceLoader.exists(path):
			continue
		var boat: Node = (load(path) as PackedScene).instantiate()
		for node in boat.find_children("*", "Node3D", true, false):
			if node.has_meta("control_id"):
				var id: String = node.get_meta("control_id")
				var info := ControlGuide.info(id, "")
				if info.name == "" or info.get("detail", "") == "" and id != "handbook" or info.page == "":
					missing[id] = boat_id
		boat.free()
	return "" if missing.is_empty() else "not explained: " + str(missing)
