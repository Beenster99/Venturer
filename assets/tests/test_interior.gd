extends RefCounted
## The joined boats: every door works, a person can walk the whole length, and only what can be seen is drawn.

const FORWARD := "Door_wardroom_control_room"
const DOORS := ["Door_tube_space_stowage", "Door_stowage_messes", FORWARD, "Door_control_room_engine_room",
	"Door_motor_room_after_ends", "Door_control_room_conning_tower", "Door_conning_tower_bridge"]
## forward: the watertight door ahead of the control room, when it is not the wardroom's after door; open_to is then what lies before it.
## walk: the way through at deck level, from the tubes to the steering gear. low: a door one stoops through. at: a place in each compartment.
const BOATS := {
	"t_class": {
		"walk": [Vector2(0, -24.6), Vector2(0.46, -23.8), Vector2(0.46, -22.4), Vector2(0.2, -21), Vector2(0.4, -16.4), Vector2(0.4, -9.4),
			Vector2(0.4, -4), Vector2(0.4, -1.7), Vector2(0.72, -0.6), Vector2(0.72, 2.2), Vector2(0.05, 3.2), Vector2(0, 9), Vector2(0, 29), Vector2(-0.2, 30.8)],
		"low": -23.2, "tower": Vector3(0, 4, 1.05),
		"at": {"tube_space": -24.0, "messes": -12.0, "wardroom": -7.0, "control_room": 8.0, "motor_room": 22.0, "after_ends": 28.0}},
	"u_class": {
		"walk": [Vector2(0.45, -19.4), Vector2(0.45, -17.8), Vector2(0.2, -15), Vector2(0.4, -11.8), Vector2(0.4, -7.4),
			Vector2(0.4, -3.8), Vector2(0.4, -1.25), Vector2(0.72, -0.8), Vector2(0.72, -0.2), Vector2(0.88, 0.1), Vector2(0.88, 1.9), Vector2(0.05, 2.9), Vector2(0, 5), Vector2(0, 18.4), Vector2(-0.2, 19.4)],
		"low": -18.8, "tower": Vector3(0, 3.6, 0.95),
		"at": {"tube_space": -19.4, "messes": -9.0, "wardroom": -6.0, "control_room": 5.5, "motor_room": 15.0, "after_ends": 19.0}},
	"s_class": {
		"walk": [Vector2(0.46, -21.9), Vector2(0.46, -19.6), Vector2(0.2, -17), Vector2(0.4, -13.8), Vector2(0.4, -3),
			Vector2(0.4, -1.7), Vector2(0.72, -0.8), Vector2(0.82, 0.2), Vector2(0.82, 1.3), Vector2(0.37, 1.75), Vector2(0.37, 2.5), Vector2(0.4, 3.7), Vector2(0, 4.7), Vector2(0, 20), Vector2(-0.2, 23)],
		"forward": "Door_messes_wardroom", "open_to": ["wardroom"],
		"low": -20.6, "tower": Vector3(0, 4, 0.92),
		"at": {"tube_space": -21.5, "messes": -9.0, "wardroom": -3.5, "control_room": 4.5, "motor_room": 15.0, "after_ends": 19.0}},
	"v_class": {
		"walk": [Vector2(0.44, -21.0), Vector2(0.44, -19.4), Vector2(0.2, -17), Vector2(0.4, -12.8), Vector2(0.4, -7.4),
			Vector2(0.4, -3.8), Vector2(0.4, -1.25), Vector2(0.72, -0.8), Vector2(0.72, -0.2), Vector2(0.88, 0.1), Vector2(0.88, 1.9), Vector2(0.05, 2.9), Vector2(0, 5), Vector2(0, 19.4), Vector2(-0.1, 20.6)],
		"low": -20.4, "tower": Vector3(0, 3.9, 0.95),
		"at": {"tube_space": -21.0, "messes": -10.0, "wardroom": -6.5, "control_room": 5.7, "motor_room": 15.0, "after_ends": 20.0}},
}


func test_doors_and_controls() -> String:
	return await _each(_doors_and_controls)


func _doors_and_controls(id: String) -> String:
	var boat: Node3D = _boat(id)
	var problems := PackedStringArray()
	var ids := {}
	for node: Node3D in boat.find_children("*", "Node3D", true, false):
		if not node.has_meta("control_id"):
			continue
		var control: String = node.get_meta("control_id")
		if ids.has(control) and not str(node.name).begins_with("Door_tube_space_stowage"):
			problems.append("two controls called " + control)
		ids[control] = true
		if node.get_node_or_null("Point") == null:
			problems.append(control + " cannot be pointed at")
		if not node.get_meta("axis") is Vector3:
			problems.append(control + " has no axis")
	for listed: String in DOORS:
		var door := _forward(id) if listed == FORWARD else listed
		var leaves := boat.find_children(door + "*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("control_id"))
		if leaves.is_empty():
			problems.append("no " + door)
		for leaf: Node3D in leaves:
			if leaf.get_node_or_null("Body") == null:
				problems.append(str(leaf.name) + " is not solid")
	boat.free()
	return ", ".join(problems)


func test_flanges_stand_where_they_leak() -> String:
	return await _each(_flanges_stand_where_they_leak)


## Each compartment has two flanges that can weep, and both are inside it: the crew is sent to a room by its name.
func _flanges_stand_where_they_leak(id: String) -> String:
	var boat: Node3D = await _aboard(id)
	var problems := PackedStringArray()
	var rooms: BoatRooms = boat.get_node("Rooms")
	for place: String in ["tube_space", "stowage", "messes", "wardroom", "control_room", "engine_room", "motor_room", "after_ends", "conning_tower"]:
		for number in [1, 2]:
			var flange: Node3D = boat.find_child("Ctl_leak_%s_%d" % [place, number], true, false)
			if flange == null:
				problems.append("no flange %d in %s" % [number, place])
			elif rooms.compartment_at(boat.to_local(flange.global_position)) != place:
				problems.append("flange %d of %s is in %s" % [number, place, rooms.compartment_at(boat.to_local(flange.global_position))])
	boat.free()
	return ", ".join(problems)


func test_telegraph_faces_can_move() -> String:
	return await _each(_telegraph_faces_can_move)


## Two repeaters in the engine room and one over the switchboards; the V-class has two big ones under the deckhead besides.
func _telegraph_faces_can_move(id: String) -> String:
	var boat: Node3D = _boat(id)
	var needles := boat.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("telegraph"))
	var problems := PackedStringArray()
	if needles.size() != (5 if id == "v_class" else 3):
		problems.append("%d telegraph needles" % needles.size())
	for needle: Node3D in needles:
		if not needle.get_meta("axis") is Vector3 or needle.get_meta("min_deg") != 120.0 or needle.get_meta("max_deg") != -120.0:
			problems.append("%s does not turn from full astern to full ahead" % needle.name)
	boat.free()
	return ", ".join(problems)


func test_planes_turn_right_to_rise() -> String:
	return await _each(_planes_turn_right_to_rise)


## Rise is on the right of every planes dial, and the wheels turn that way for it, in the control room and aft.
func _planes_turn_right_to_rise(id: String) -> String:
	var boat: Node3D = _boat(id)
	var problems := PackedStringArray()
	var needles := 0
	for node: Node3D in boat.find_children("*", "Node3D", true, false):
		var dial: bool = node.get_meta("gauge", "") in ["boat.fore_planes_deg", "boat.after_planes_deg"]
		if dial:
			needles += 1
			if node.get_meta("rises", "") != "right":
				problems.append("%s does not say which way is rise" % node.name)
		if dial or node.get_meta("control_id", "") in ["fore_planes", "after_planes", "after_planes_hand"]:
			if node.get_meta("max_deg") >= node.get_meta("min_deg"):
				problems.append("%s turns left to rise" % node.name)
	if needles != 3:
		problems.append("%d planes dials" % needles)
	boat.free()
	return ", ".join(problems)


func test_every_surface_is_painted() -> String:
	return await _each(_every_surface_is_painted)


func _every_surface_is_painted(id: String) -> String:
	var boat: Node3D = _boat(id)
	var bare := PackedStringArray()
	for mesh: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i)
			if paint == null or not paint.resource_path.begins_with("res://assets/"):
				bare.append("%s:%d" % [mesh.name, i])
	boat.free()
	return "" if bare.is_empty() else "no shared material on " + ", ".join(bare.slice(0, 8))


func test_a_person_can_walk_through() -> String:
	return await _each(_a_person_can_walk_through)


func _a_person_can_walk_through(id: String) -> String:
	var boat := await _aboard(id)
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
	var walk: Array = BOATS[id].walk
	for i in walk.size() - 1:
		for step in 40:
			var at: Vector2 = walk[i].lerp(walk[i + 1], step / 40.0)
			body.height = 1.18 if absf(at.y - BOATS[id].low) < 0.6 else 1.68  # stooping through the tube space doors
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.06 + body.height / 2.0, at.y))
			var hit := boat.get_world_3d().direct_space_state.intersect_shape(ask, 1)
			if not hit.is_empty():
				var shape := hit[0].collider.shape_owner_get_owner(hit[0].collider.shape_find_owner(hit[0].shape)) as Node3D
				stuck.append("(%.2f, %.2f) on %s at %s" % [at.x, at.y, hit[0].collider.get_parent().name, shape.global_position])
	boat.free()
	return "" if stuck.is_empty() else "%d places blocked: %s" % [stuck.size(), "; ".join(stuck.slice(0, 6))]


func test_only_what_can_be_seen_is_drawn() -> String:
	return await _each(_only_what_can_be_seen_is_drawn)


func _only_what_can_be_seen_is_drawn(id: String) -> String:
	var boat := await _aboard(id)
	var rooms: BoatRooms = boat.get_node("Rooms")
	var problems := PackedStringArray()
	var shown := rooms.rooms_seen(Vector3(0, 1.6, 1)).keys()
	shown.sort()
	if shown != ["control_room", "offices"] + BOATS[id].get("open_to", []):
		problems.append("with the doors shut the control room shows %s" % [shown])
	_swing(boat, _forward(id), 1.0)
	if not rooms.rooms_seen(Vector3(0.4, 1.6, -2)).has("accommodation"):
		problems.append("the wardroom is not seen through its open door")
	if rooms.rooms_seen(Vector3(-1.4, 1.6, -7)).has("offices"):
		problems.append("the offices are seen round a corner")
	_swing(boat, "Door_control_room_conning_tower", 1.0)
	if not rooms.rooms_seen(Vector3(0, 1.6, 0.9)).has("conning_tower") or not rooms.rooms_seen(BOATS[id].tower).has("control_room"):
		problems.append("the open lower hatch shows nothing")
	if rooms.compartment_at(BOATS[id].tower) != "conning_tower":
		problems.append("the conning tower is not known")
	for name: String in BOATS[id].at:
		if rooms.compartment_at(Vector3(0, 1, BOATS[id].at[name])) != name:
			problems.append("%s is taken for %s" % [name, rooms.compartment_at(Vector3(0, 1, BOATS[id].at[name]))])
	boat.free()
	return ", ".join(problems)


func test_lamps_come_on_one_by_one_when_a_door_opens() -> String:
	return await _each(_lamps_come_on_one_by_one_when_a_door_opens)


func _lamps_come_on_one_by_one_when_a_door_opens(id: String) -> String:
	var boat := await _aboard(id)
	var rooms: BoatRooms = boat.get_node("Rooms")
	var eye := Vector3(0.4, 1.6, -2)
	rooms.look_from(eye)
	_swing(boat, _forward(id), 1.0)
	rooms.look_from(eye)
	var waiting := rooms._waiting.size()
	for i in waiting:
		rooms._process(0.0)
	var dark := 0
	for lamp: Node3D in rooms._shaded.accommodation:
		dark += 0 if lamp.visible else 1
	boat.free()
	return "" if waiting > 1 and dark == 0 else "%d lamps waited, %d never lit" % [waiting, dark]


func test_daylight_falls_through_the_open_hatch() -> String:
	return await _each(_daylight_falls_through_the_open_hatch)


func _daylight_falls_through_the_open_hatch(id: String) -> String:
	var boat := await _aboard(id)
	boat.set_daylight(Color(0.6, 0.7, 0.9), 1.0)
	var light := boat.find_child("Lamp_day_hatch", true, false).get_node("Light") as Light3D
	var dark := light.visible
	_swing(boat, "Door_conning_tower_bridge", 1.0)
	boat.get_node("Rooms")._process(0.0)
	var lit := light.visible and light.light_energy > 1.0
	boat.free()
	return "" if lit and not dark else "daylight is wrong: shut %s, open %s" % [dark, lit]


func _forward(id: String) -> String:
	return BOATS[id].get("forward", FORWARD)


func _each(check: Callable) -> String:
	var problems := PackedStringArray()
	for id: String in BOATS:
		var said: String = await check.call(id)
		if said != "":
			problems.append(id + ": " + said)
	return "; ".join(problems)


func _boat(id: String) -> Node3D:
	return load("res://assets/boats/%s/interior.tscn" % id).instantiate()


func _aboard(id: String) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var boat: Node3D = _boat(id)
	tree.root.add_child(boat)
	await tree.physics_frame
	return boat


func _swing(boat: Node3D, door: String, share: float) -> void:
	for leaf: Node3D in boat.find_children(door + "*", "Node3D", true, false):
		if leaf.has_meta("max_deg"):
			var least: float = leaf.get_meta("min_deg")
			leaf.rotate_object_local(leaf.get_meta("axis"), deg_to_rad(lerpf(least, leaf.get_meta("max_deg"), share)))


## Loading by hand: every spare the rules give her is on the racks as a piece of its own, and each tube looks out through a doorway.
func test_torpedoes_can_be_loaded() -> String:
	var problems := PackedStringArray()
	for id: String in ["t_class", "u_class", "v_class", "s_class"]:
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boats/%s.json" % id))
		var room: Node3D = load("res://assets/boats/%s/rooms/stowage.tscn" % id).instantiate()
		var spares := room.find_children("Spare_*", "Node3D", true, false)
		if spares.size() != int(spec.reloads):
			problems.append("%s shows %d spares, not %d" % [id, spares.size(), int(spec.reloads)])
		var hook := room.find_child("Tackle_hook", true, false)
		if hook == null or not hook.has_meta("rail"):
			problems.append(id + " has no hook on a rail")
		var doors: Array[AABB] = []
		for door: Node3D in room.find_children("Door_tube_space_stowage*", "MeshInstance3D", true, false):
			doors.append(_in_room(door, room) * (door as MeshInstance3D).get_aabb())
		for tube: Node3D in room.find_children("Ctl_tube_door_*", "MeshInstance3D", true, false):
			var at := (_in_room(tube, room) * (tube as MeshInstance3D).get_aabb()).get_center()
			if not doors.any(func(d: AABB) -> bool: return at.y - 0.27 > d.position.y and at.y + 0.27 < d.end.y and absf(at.x - d.get_center().x) < 0.1):
				problems.append("%s: no way through for %s at %s" % [id, tube.name, at])
		room.free()
	return "; ".join(problems)


func _in_room(node: Node3D, room: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node != room:
		at = node.transform * at
		node = node.get_parent()
	return at
