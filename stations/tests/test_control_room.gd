extends "res://stations/tests/test_stations.gd"
## The same work in the finished T-class control room: can a player walk to everything, point at it and use it?

const CELL := 0.12
var cells := {}         # floor squares a player can walk to -> true
var _probe := PhysicsShapeQueryParameters3D.new()


func _room() -> Node3D:
	return load("res://assets/boats/%s/control_room.tscn" % boat).instantiate()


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
		if cells.has(cell) or absi(cell.x) > 25 or absi(cell.y) > 280 or not _fits(Vector3(cell.x * CELL, 0.03, cell.y * CELL)):
			continue
		cells[cell] = true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(cell + way)


func _face(control: BoatControl) -> void:
	var to: Vector3 = (control.part.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position
	var spots := cells.keys().filter(func(c: Vector2i) -> bool:
		return Vector3(c.x * CELL, 1.4, c.y * CELL).distance_to(to) < LocalPlayer.REACH)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(Vector2(to.x, to.z) / CELL) < Vector2(b).distance_squared_to(Vector2(to.x, to.z) / CELL))
	for i in range(0, spots.size(), 3):
		await _look_from(Vector3(spots[i].x * CELL, 0.02, spots[i].y * CELL), to)
		if player.focused == control:
			return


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


## The eyepieces are out of reach while they are lowered; test_periscope tries them.
func _skips(id: String) -> bool:
	return id.begins_with("periscope_train") or id.begins_with("periscope_mark")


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


## Both periscopes, raised in turn, with the boat still at periscope depth.
func test_periscope() -> String:
	await _open()
	var problems := []
	for which in ["search", "attack"]:
		Engine.time_scale = 5.0  # the masts take their usual time by the boat's clock
		Net.send_command("periscope", {"raise": "none"})
		await _wait(5.0)
		Net.send_command("periscope", {"raise": which})
		await _wait(6.0)
		Engine.time_scale = 1.0
		var end := "_attack" if which == "attack" else ""
		for id: String in ["periscope_mark" + end, "periscope_train" + end]:
			await _face(stations.controls[id])
			if player.focused != stations.controls[id]:
				problems.append("%s cannot be pointed at (got %s)" % [id, player.focused.id if player.focused else "nothing"])
		player._use()
		if player.mode != LocalPlayer.Mode.PERISCOPE:
			problems.append("the %s periscope did not open" % which)
		player.leave_station()
	await _close()
	return ", ".join(problems)


## A player alone sets a course and walks off to look through the periscope: the turn must go on.
func test_turn_goes_on() -> String:
	await _open()
	Net.set_station("helm")
	await _wait(0.5)
	var course := fposmod(roundf(Net.snapshot.boat.heading_deg) + 90.0, 360.0)
	Net.send_command("helm", {"heading_deg": course})
	await _wait(0.5)
	Net.set_station("attack")
	await _wait(1.5)
	var after: Variant = Net.snapshot.boat.ordered_heading_deg
	await _close()
	return "" if after != null and absf(after - course) < 0.5 else "ordered %s, but the sailors steer %s" % [course, after]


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


## A stern tube fires when the target lies astern, and never in the same salvo as the bow tubes.
func test_stern_tube() -> String:
	var tubes := [{"id": 1, "state": "ready", "facing": "bow"}, {"id": 2, "state": "loaded", "facing": "bow"}, {"id": 7, "state": "ready", "facing": "stern"}]
	for case: Array in [[{"contact": "A", "facing": "bow"}, [1]], [{"contact": "A", "facing": "stern"}, [7]], [{"contact": null}, [1]]]:
		var got := ControlTable.salvo({"weapons": {"tubes": tubes}, "solution": case[0]})
		if got != case[1]:
			return "with %s the salvo is %s" % [case[0], got]
	return "" if ControlTable.salvo({"weapons": {"tubes": tubes.slice(1)}}) == [7] else "the stern tube cannot be fired without a target"
