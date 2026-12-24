extends RefCounted
## The joined T-class: every door works, a person can walk her whole length, and only what can be seen is drawn.

const BOAT := "res://assets/boats/t_class/interior.tscn"
const DOORS := ["Door_tube_space_stowage", "Door_stowage_messes", "Door_wardroom_control_room", "Door_control_room_engine_room",
	"Door_motor_room_after_ends", "Door_control_room_conning_tower", "Door_conning_tower_bridge"]
## The way through the boat at deck level, from the tubes to the steering gear.
const WALK := [Vector2(0, -24.6), Vector2(0.46, -23.8), Vector2(0.46, -22.4), Vector2(0.2, -21), Vector2(0.4, -16.4), Vector2(0.4, -9.4),
	Vector2(0.4, -4), Vector2(0.4, -1.7), Vector2(0.72, -0.6), Vector2(0.72, 2.2), Vector2(0.05, 3.2), Vector2(0, 9), Vector2(0, 29), Vector2(-0.2, 30.8)]


func test_doors_and_controls() -> String:
	var boat: Node3D = load(BOAT).instantiate()
	var problems := PackedStringArray()
	var ids := {}
	for node: Node3D in boat.find_children("*", "Node3D", true, false):
		if not node.has_meta("control_id"):
			continue
		var id: String = node.get_meta("control_id")
		if ids.has(id) and not str(node.name).begins_with("Door_tube_space_stowage"):
			problems.append("two controls called " + id)
		ids[id] = true
		if node.get_node_or_null("Point") == null:
			problems.append(id + " cannot be pointed at")
		if not node.get_meta("axis") is Vector3:
			problems.append(id + " has no axis")
	for door: String in DOORS:
		var leaves := boat.find_children(door + "*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("control_id"))
		if leaves.is_empty():
			problems.append("no " + door)
		for leaf: Node3D in leaves:
			if leaf.get_node_or_null("Body") == null:
				problems.append(str(leaf.name) + " is not solid")
	boat.free()
	return ", ".join(problems)


func test_every_surface_is_painted() -> String:
	var boat: Node3D = load(BOAT).instantiate()
	var bare := PackedStringArray()
	for mesh: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i)
			if paint == null or not paint.resource_path.begins_with("res://assets/"):
				bare.append("%s:%d" % [mesh.name, i])
	boat.free()
	return "" if bare.is_empty() else "no shared material on " + ", ".join(bare.slice(0, 8))


func test_a_person_can_walk_through() -> String:
	var boat := await _aboard()
	_swing(boat, "Door_", 1.0)
	await boat.get_tree().physics_frame
	await boat.get_tree().physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.68
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = 1
	var stuck := PackedStringArray()
	for i in WALK.size() - 1:
		for step in 40:
			var at: Vector2 = WALK[i].lerp(WALK[i + 1], step / 40.0)
			body.height = 1.18 if absf(at.y + 23.2) < 0.6 else 1.68  # stooping through the tube space doors
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.06 + body.height / 2.0, at.y))
			var hit := boat.get_world_3d().direct_space_state.intersect_shape(ask, 1)
			if not hit.is_empty():
				var shape := hit[0].collider.shape_owner_get_owner(hit[0].collider.shape_find_owner(hit[0].shape)) as Node3D
				stuck.append("(%.2f, %.2f) on %s at %s" % [at.x, at.y, hit[0].collider.get_parent().name, shape.global_position])
	boat.free()
	return "" if stuck.is_empty() else "%d places blocked: %s" % [stuck.size(), "; ".join(stuck.slice(0, 6))]


func test_only_what_can_be_seen_is_drawn() -> String:
	var boat := await _aboard()
	var rooms: BoatRooms = boat.get_node("Rooms")
	var problems := PackedStringArray()
	if rooms.rooms_seen(Vector3(0, 1.6, 1)).keys() != ["control_room", "offices"]:
		problems.append("with the doors shut the control room shows %s" % [rooms.rooms_seen(Vector3(0, 1.6, 1)).keys()])
	_swing(boat, "Door_wardroom_control_room", 1.0)
	if not rooms.rooms_seen(Vector3(0.4, 1.6, -2)).has("accommodation"):
		problems.append("the wardroom is not seen through its open door")
	if rooms.rooms_seen(Vector3(-1.4, 1.6, -9.6)).has("offices"):
		problems.append("the offices are seen round a corner")
	_swing(boat, "Door_control_room_conning_tower", 1.0)
	if not rooms.rooms_seen(Vector3(0, 1.6, 0.9)).has("conning_tower") or not rooms.rooms_seen(Vector3(0, 4, 1.05)).has("control_room"):
		problems.append("the open lower hatch shows nothing")
	if rooms.compartment_at(Vector3(0, 4, 1.05)) != "conning_tower":
		problems.append("the conning tower is not known")
	for pair in [["tube_space", -24.0], ["messes", -12.0], ["wardroom", -7.0], ["control_room", 8.0], ["motor_room", 22.0], ["after_ends", 28.0]]:
		if rooms.compartment_at(Vector3(0, 1, pair[1])) != pair[0]:
			problems.append("%s is taken for %s" % [pair[0], rooms.compartment_at(Vector3(0, 1, pair[1]))])
	boat.free()
	return ", ".join(problems)


func test_daylight_falls_through_the_open_hatch() -> String:
	var boat := await _aboard()
	boat.set_daylight(Color(0.6, 0.7, 0.9), 1.0)
	var light := boat.find_child("Lamp_day_hatch", true, false).get_node("Light") as Light3D
	var dark := light.visible
	_swing(boat, "Door_conning_tower_bridge", 1.0)
	boat.get_node("Rooms")._process(0.0)
	var lit := light.visible and light.light_energy > 1.0
	boat.free()
	return "" if lit and not dark else "daylight is wrong: shut %s, open %s" % [dark, lit]


func _aboard() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var boat: Node3D = load(BOAT).instantiate()
	tree.root.add_child(boat)
	await tree.physics_frame
	return boat


func _swing(boat: Node3D, door: String, share: float) -> void:
	for leaf: Node3D in boat.find_children(door + "*", "Node3D", true, false):
		if leaf.has_meta("max_deg"):
			var least: float = leaf.get_meta("min_deg")
			leaf.rotate_object_local(leaf.get_meta("axis"), deg_to_rad(lerpf(least, leaf.get_meta("max_deg"), share)))
