extends "res://stations/tests/test_control_room.gd"
## The whole T-class: every compartment can be reached, every control in it works, and doors stop people only when shut.

const DOORS := ["tube_space_stowage", "stowage_messes", "wardroom_control_room", "control_room_engine_room", "motor_room_after_ends"]


func _room() -> Node3D:
	return load("res://assets/boats/%s/interior.tscn" % boat).instantiate()


func _open() -> void:
	await super()
	await _wait(2.0)  # the doors swing open as the boat's state arrives
	await tree.physics_frame
	cells.clear()
	_walk_everywhere()


## The low doorways of the tube space are passed stooping.
func _fits(at: Vector3) -> bool:
	if super(at):
		return true
	var body := _probe.shape as CapsuleShape3D
	body.height = LocalPlayer.CROUCH_HEIGHT
	_probe.transform.origin = at + Vector3.UP * (0.03 + body.height / 2.0)
	var clear := player.get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty()
	body.height = 1.72
	return clear and absf(at.z - _ends("tube_space")) < 0.7


func _doors() -> Array:
	return DOORS


## Where a compartment ends, going aft.
func _ends(name: String) -> float:
	for c: Dictionary in stations._interior.get_node("Rooms").compartments:
		if c.name == name:
			return c.z
	return INF


## The control room has its own test, and the conning tower is reached by the ladder.
func _skips(id: String) -> bool:
	var at: Vector3 = stations.controls[id].part.global_position
	return id.begins_with("periscope") or (at.z > _ends("wardroom") and at.z < 4.6) or at.y > 2.2


func test_walking() -> String:
	await _open()
	var rooms: BoatRooms = stations._interior.get_node("Rooms")
	var reached := {}
	for cell: Vector2i in cells:
		reached[rooms.compartment_at(Vector3(cell.x * CELL, 1.0, cell.y * CELL))] = true
	var missing := []
	for c: Dictionary in rooms.compartments:
		if not reached.has(c.name):
			missing.append(c.name)
	await _close()
	return "" if missing.is_empty() else "cannot walk to " + ", ".join(missing)


func test_doors() -> String:
	await _open()
	var problems := []
	for id: String in _doors():
		var door: BoatControl = stations.controls["door_" + id]
		var way: Vector3 = Vector3.ZERO
		for opening: Dictionary in stations._interior.get_node("Rooms").openings:
			if opening.door == "Door_" + id:
				way = Vector3(opening.x, 0.05, opening.z)
		if way == Vector3.ZERO:
			way = Vector3({"t_class": 0.46, "v_class": 0.44}.get(boat, 0.0), 0.05, _ends("tube_space"))
		await _face(door)
		player._use()
		player.global_position = Vector3(0.0, 0.05, 1.5)  # a door stays soft while anyone is against it
		await _wait(1.8)
		if not Net.snapshot.damage.doors[id] or not _blocked(way):
			problems.append(id + " does not hold people back when shut")
		if door.part.openness > 0.02:
			problems.append(id + " does not look shut")
		await _face(door)
		player._use()
		await _wait(1.8)
		if Net.snapshot.damage.doors[id] or _blocked(way):
			problems.append(id + " is in the way when open")
		if door.part.openness < 0.95:
			problems.append(id + " does not look open")
		# Shut on somebody standing in the doorway, it waits until they have gone.
		player.global_position = way
		Net.send_command("door", {"door": id, "shut": true})
		await _wait(1.8)
		if _blocked(way):
			problems.append(id + " shut on somebody")
		player.global_position = Vector3(0.0, 0.05, 1.5)
		await _wait(0.2)
		if not _blocked(way):
			problems.append(id + " stayed soft after the way was clear")
		Net.send_command("door", {"door": id, "shut": false})
		await _wait(0.3)
	await _close()
	return "\n     ".join(problems)


## Whether anyone could walk through this doorway, at any height they could stoop to.
func _blocked(way: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.1
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = 1
	for i in 9:
		ask.transform.origin = Vector3(way.x, 0.12 + 0.55, way.z + (i - 4) * 0.12)
		if not player.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return true
	return false


func test_periscope() -> String:
	return ""  # tried in the control room


func test_turn_goes_on() -> String:
	return ""


func test_sailors_make_way() -> String:
	return ""


## Looking at the middle of a control picks that one and not the next in the row, from nearly wherever one can stand.
func test_looking_at_a_control_picks_it() -> String:
	await _open()
	var space := player.get_world_3d().direct_space_state
	var problems := []
	for id: String in stations.controls:
		var control: BoatControl = stations.controls[id]
		var at := control.middle()
		if absf(at.z) > 6.0 or at.y > 2.3 or not control.usable():
			continue
		var seen := 0
		var right := 0
		var instead := {}
		for cell: Vector2i in cells:
			var eye := Vector3(cell.x * CELL, LocalPlayer.STAND_EYE, cell.y * CELL)
			var to := at - eye
			if to.length() > LocalPlayer.REACH - 0.15 or Vector2(to.x, to.z).length() < 0.4:
				continue
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, 1))
			if not wall.is_empty() and wall.position.distance_to(at) >= 0.3:
				continue
			seen += 1
			var picked := player.control_ahead(eye, to.normalized())
			if picked == control:
				right += 1
			else:
				var other: String = picked.id if picked != null else "nothing"
				instead[other] = instead.get(other, 0) + 1
		if right < seen * 0.8:
			problems.append("%s is picked from %d of %d spots, otherwise %s" % [id, right, seen, instead])
	await _close()
	return "; ".join(problems)


## What can be seen of the helm's instruments answers when it is looked at, judged by what is drawn and not by the blocks for the feet.
func test_what_is_seen_at_the_helm_answers() -> String:
	await _open()
	const DRAWN := 1 << 20
	var drawn := StaticBody3D.new()
	drawn.collision_layer = DRAWN
	stations.add_child(drawn)
	var middles := {}
	for id: String in ["course_order", "telegraph_port", "telegraph_starboard", "klaxon"]:
		middles[id] = stations.controls[id].middle()
	for mesh: MeshInstance3D in stations._interior.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		if mesh.mesh == null or not mesh.is_visible_in_tree() or not middles.values().any(func(at: Vector3) -> bool: return box.grow(LocalPlayer.REACH).has_point(at)):
			continue
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		if shape.shape != null:
			(shape.shape as ConcavePolygonShape3D).backface_collision = true
			drawn.add_child(shape)
			shape.global_transform = mesh.global_transform
	await tree.physics_frame
	await tree.physics_frame
	var space := player.get_world_3d().direct_space_state
	var problems := []
	for id: String in middles:
		var at: Vector3 = middles[id]
		var seen := 0
		var right := 0
		for cell: Vector2i in cells:
			var eye := Vector3(cell.x * CELL, LocalPlayer.STAND_EYE, cell.y * CELL)
			if eye.distance_to(at) > LocalPlayer.REACH - 0.1 or eye.distance_to(at) < 0.35:
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, DRAWN))
			if hit.is_empty() or hit.position.distance_to(at) < 0.16:
				seen += 1
				right += int(player.control_ahead(eye, (at - eye).normalized()) == stations.controls[id])
		print("    %s, %s: seen from %d spots, answers from %d" % [boat, id, seen, right])
		if seen == 0 or right < seen * 0.8:
			problems.append("%s answers from only %d of the %d spots it is seen from" % [id, right, seen])
	drawn.queue_free()
	await _close()
	return "; ".join(problems)
