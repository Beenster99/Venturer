extends "res://stations/tests/test_stations.gd"
## The same work in the finished T-class control room: can a player walk to everything, point at it and use it?

const CELL := 0.12
var cells := {}         # floor squares a player can walk to -> true
var _probe := PhysicsShapeQueryParameters3D.new()


func _room() -> Node3D:
	return load("res://assets/boats/t_class/control_room.tscn").instantiate()


func _fits(at: Vector3) -> bool:
	_probe.transform.origin = at + Vector3.UP * 0.89
	return player.get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty()


func _walk_everywhere() -> void:
	var body := CapsuleShape3D.new()
	body.radius = (player._shape.shape as CapsuleShape3D).radius
	body.height = 1.72
	_probe.shape = body
	_probe.collision_mask = 1
	var todo: Array[Vector2i] = []
	for spawn: Transform3D in player.get_parent()._spawns:
		todo.append(Vector2i(roundi(spawn.origin.x / CELL), roundi(spawn.origin.z / CELL)))
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if cells.has(cell) or absi(cell.x) > 25 or absi(cell.y) > 90 or not _fits(Vector3(cell.x * CELL, 0.03, cell.y * CELL)):
			continue
		cells[cell] = true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(cell + way)


func _face(control: BoatControl) -> void:
	if control.id.contains("_train") or control.id.contains("_mark"):
		if control.id.begins_with("periscope"):  # it has to be up to be used
			Net.send_command("periscope", {"raise": "attack" if control.id.ends_with("_attack") else "search"})
			await _wait(8.0)
	var to: Vector3 = (control.part.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position
	var spots := cells.keys().filter(func(c: Vector2i) -> bool:
		return Vector3(c.x * CELL, 1.4, c.y * CELL).distance_to(to) < LocalPlayer.REACH)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(Vector2(to.x, to.z) / CELL) < Vector2(b).distance_squared_to(Vector2(to.x, to.z) / CELL))
	for i in range(0, spots.size(), 3):
		await _look_from(Vector3(spots[i].x * CELL, 0.02, spots[i].y * CELL), to)
		if player.focused == control:
			return
		if OS.has_environment("WHY") and i < 15:
			var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.camera.global_position, to, 1))
			print(control.id, " at ", to, " from ", player.global_position, " got ", player.focused.id if player.focused else "-", " wall ", [hit.collider.name, hit.collider.get_parent().name, hit.position] if hit else [])


func _look_from(at: Vector3, to: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var d := to - (at + Vector3.UP * 1.62)
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	for i in 2:
		await tree.physics_frame
		await tree.process_frame


func _open() -> void:
	await super()
	_walk_everywhere()


func test_walking() -> String:
	await _open()
	var floor_m2 := cells.size() * CELL * CELL
	var missing := []
	for station: String in stations.markers:
		var at: Vector3 = stations.markers[station].global_position
		if not cells.keys().any(func(c: Vector2i) -> bool: return Vector2(c.x * CELL - at.x, c.y * CELL - at.z).length() < 0.75):
			missing.append(station)
	await _close()
	if floor_m2 < 3.0:
		return "only %.1f square metres to walk on" % floor_m2
	return "" if missing.is_empty() else "cannot walk to " + ", ".join(missing)


func test_poses() -> String:
	return ""  # nothing to do with the room


func test_sailors_make_way() -> String:
	await _open()
	var crew := player.get_parent()
	Net.set_station("attack")
	crew._empty_for["helm"] = 99.0
	await _wait(0.2)
	var problems := []
	var seen := {}
	for post: Array in crew._sailors:
		seen[post[1]] = true
		if post[1] == "attack" and post[0]._doing != CrewFigure.GOING:
			problems.append("the torpedo sailor did not leave")
	for station in Net.STATIONS:
		if not seen.has(station):
			problems.append("nobody works " + station)
	Engine.time_scale = 6.0
	await tree.create_timer(12.0).timeout
	Engine.time_scale = 1.0
	for post: Array in crew._sailors:
		if post[0].visible == (post[1] == "attack"):
			problems.append("%s sailor is %s after 12 s" % [post[1], "still here" if post[0].visible else "missing"])
		if post[1] != "attack" and post[0].position.distance_to(post[0]._place.origin) > 0.05:
			problems.append("%s sailor is not at his place" % post[1])
	await _close()
	return ", ".join(problems)
