extends RefCounted
## The open bridge: what the watch needs is there, painted, and there is room to walk round it.

## The deck's height in each class, and how far along it a person walks on either side.
const BRIDGES := {"t_class": [5.85, -1.3, 1.9], "u_class": [4.95, -0.5, 2.1], "v_class": [5.5, -0.5, 1.8], "s_class": [5.93, -0.5, 1.9]}
const CONTROLS := ["door_conning_tower_bridge", "bridge_bearing", "bridge_sight", "klaxon_bridge", "signal_lamp", "telephone_bridge"]


func test_everything_is_there() -> String:
	var problems := PackedStringArray()
	for id: String in BRIDGES:
		var said: String = _everything_is_there(id)
		if said != "":
			problems.append(id + ": " + said)
	return "; ".join(problems)


func _everything_is_there(id: String) -> String:
	var bridge: Node3D = load("res://assets/boats/%s/bridge.tscn" % id).instantiate()
	var found := {}
	var problems := PackedStringArray()
	for node: Node3D in bridge.find_children("*", "Node3D", true, false):
		if node.has_meta("control_id") and node.has_node("Point"):
			found[node.get_meta("control_id")] = true
	for id_found: String in found:
		if id_found.begins_with("lookout_"):
			problems.append("mounted binoculars, but the watch carries its own")
	for control: String in CONTROLS:
		if not found.has(control):
			problems.append("no control " + control)
	for mesh: MeshInstance3D in bridge.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i)
			if paint == null or not paint.resource_path.begins_with("res://assets/"):
				problems.append("bare metal on %s" % mesh.name)
	bridge.free()
	return ", ".join(problems)


func test_room_to_keep_watch() -> String:
	var problems := PackedStringArray()
	for id: String in BRIDGES:
		var said: String = await _room_to_keep_watch(id)
		if said != "":
			problems.append(id + ": " + said)
	return "; ".join(problems)


func _room_to_keep_watch(id: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var bridge: Node3D = load("res://assets/boats/%s/bridge.tscn" % id).instantiate()
	tree.root.add_child(bridge)
	await tree.physics_frame
	await tree.physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.68
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = 1
	var stuck := PackedStringArray()
	var places: Array[Vector3] = []
	for marker: Marker3D in bridge.find_children("*", "Marker3D", true, false):
		places.append(marker.global_position)
	for side in [-1.0, 1.0]:
		for step in 17:
			places.append(Vector3(side * 0.62, BRIDGES[id][0], lerpf(BRIDGES[id][1], BRIDGES[id][2], step / 16.0)))
	for at in places:
		ask.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.9)
		if not bridge.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			stuck.append(str(at))
	bridge.free()
	return "" if stuck.is_empty() else "no room at " + ", ".join(stuck)
