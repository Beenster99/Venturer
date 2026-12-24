extends RefCounted
## The open bridge: what the watch needs is there, painted, and there is room to walk round it.

const BRIDGE := "res://assets/boats/t_class/bridge.tscn"
const CONTROLS := ["door_conning_tower_bridge", "bridge_bearing", "bridge_sight", "lookout_port", "lookout_starboard", "klaxon_bridge",
	"signal_lamp", "telephone_bridge"]
const DECK := 5.85


func test_everything_is_there() -> String:
	var bridge: Node3D = load(BRIDGE).instantiate()
	var found := {}
	var problems := PackedStringArray()
	for node: Node3D in bridge.find_children("*", "Node3D", true, false):
		if node.has_meta("control_id") and node.has_node("Point"):
			found[node.get_meta("control_id")] = true
	for id: String in CONTROLS:
		if not found.has(id):
			problems.append("no control " + id)
	for mesh: MeshInstance3D in bridge.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i)
			if paint == null or not paint.resource_path.begins_with("res://assets/"):
				problems.append("bare metal on %s" % mesh.name)
	bridge.free()
	return ", ".join(problems)


func test_room_to_keep_watch() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var bridge: Node3D = load(BRIDGE).instantiate()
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
			places.append(Vector3(side * 0.62, DECK, -1.3 + step * 0.2))
	for at in places:
		ask.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.9)
		if not bridge.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			stuck.append(str(at))
	bridge.free()
	return "" if stuck.is_empty() else "no room at " + ", ".join(stuck)
