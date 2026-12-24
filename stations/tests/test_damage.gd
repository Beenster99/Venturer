extends "res://stations/tests/test_watch_bill.gd"
## People in a damaged boat: wading, lamps in the dark, men at leaks and fires, and out of flooded rooms.


func test_hands_go_where_they_are_needed() -> String:
	return ""


func _room_z(id: String) -> Vector2:
	var fore := -INF
	for c: Dictionary in stations._interior.get_node("Rooms").compartments:
		if c.name == id:
			return Vector2(fore, c.z)
		fore = c.z
	return Vector2.ZERO


func _is_in(man: CrewFigure, id: String) -> bool:
	var ends := _room_z(id)
	return man.position.z > ends.x and man.position.z < ends.y


## Keeps a room as bad as this, whatever the men do about it, for so many seconds.
func _keep(id: String, what: Dictionary, seconds: float) -> void:
	for i in int(seconds * 2.0):
		_hurt(id, what)
		Net._world.rooms.dark_s[id] = 0.0  # nobody gets to the breaker
		await _wait(0.5)


func _hurt(id: String, what: Dictionary) -> void:
	Net._world.boat.compartments[id].merge(what, true)


func test_people_in_a_damaged_boat() -> String:
	await _open()
	await _wait(2.0)
	var crew: Node = player.get_parent()
	var bill: WatchBill = crew.get_node("WatchBill")
	var volume: float = Net._world.boat.room("messes").volume_t
	var problems := []
	# Knee deep and dark, in the messes.
	for id: String in ["messes"]:
		_hurt(id, {"water": volume * 0.40, "power": false})
		for door: String in Net._world.rooms.doors:
			if id in door:
				Net._world.rooms.doors[door].shut = true
	await _wait(1.0)
	var flange: Vector3 = stations.controls.leak_messes_1.part.global_position
	var floor_by := bill._place_in("messes", flange, [] as Array[Vector3], 0.5, 1.9)
	player.global_position = floor_by + Vector3.UP * 0.03
	player.reset_physics_interpolation()
	await _wait(0.5)
	if absf(player._water - 0.8) > 0.35:
		problems.append("the water should come to his thighs, but is %.2f m deep" % player._water)
	if RoomState.pace(player._water) > 0.75 or RoomState.pace(0.05) < 1.0:
		problems.append("water does not slow him")
	if not player._lamp.on:
		problems.append("no lamp in a dark room")
	if player.camera.global_position.distance_to(player._lamp.global_position) > 0.6:
		problems.append("the lamp is not in his hand")
	# A friend beside him is soaked to the same line, and has his lamp lit.
	var friend := CrewFigure.new()
	crew.add_child(friend)
	friend.become_player("Bob", 7, "signalman")
	for i in 25:
		friend.follow(CrewPose.unpack(CrewPose.pack(floor_by, 0.0, 0.0, false, 0, -1, true)), Vector3.INF)
		await _wait(0.07)
	if friend._lamp == null or not friend._lamp.on:
		problems.append("a friend's lamp cannot be seen")
	if absf(friend._wet.x - player._water) > 0.12 or friend._wet.y < 0.9:
		problems.append("a friend's clothes are wet to %s, in %.2f m" % [friend._wet, player._water])
	player.global_position = Vector3(0.0, 0.03, _room_z("control_room").y - 2.0)
	for i in 25:
		friend.follow(CrewPose.unpack(CrewPose.pack(player.global_position, 0.0, 0.0, false, 0, -1)), Vector3.INF)
		await _wait(0.07)
	if player._lamp.on:
		problems.append("the lamp stays lit in a lit room")
	if friend._wet.y < 0.8 or friend._wet.x < 0.4:
		problems.append("his clothes dried at once")
	friend.queue_free()
	# A leak there, with men sent to it. They come through the shut doors.
	Engine.time_scale = 4.0
	await _keep("messes", {"leak": 0.2, "teams": 2, "power": false, "water": volume * 0.2}, 60.0)
	var at_work := bill.hands.filter(func(m: CrewFigure) -> bool: return m.task == "leak" and m._path.is_empty() and _is_in(m, "messes"))
	if at_work.size() != 2:
		problems.append("%d men work at the leak, not 2" % at_work.size())
	for man: CrewFigure in at_work:
		if man.body.hands[0] == null or man.body.hands[1] == null or (man.body.hands[1] as Vector3).distance_to(man.position + Vector3.UP) > 1.6:
			problems.append("a man at the leak has idle hands")
		if man._lamp == null or not man._lamp.on:
			problems.append("a man works in the dark without a lamp")
	if Net.snapshot.damage.doors.values().count(true) < 2:
		problems.append("the doors were left open")
	# It gets the better of them.
	await _keep("messes", {"water": volume * 0.85, "leak": 0.0, "teams": 0}, 50.0)
	for man in bill.hands + bill._off_duty:
		if _is_in(man, "messes"):
			problems.append("%s stays in a flooded room" % man.body.who)
	# Fire in the motor room, with smoke.
	await _keep("motor_room", {"fire": 0.3, "smoke": 0.4, "teams": 2}, 45.0)
	var fighting := bill.hands.filter(func(m: CrewFigure) -> bool: return m.task == "fire" and m._path.is_empty() and _is_in(m, "motor_room"))
	if fighting.size() != 2:
		problems.append("%d men fight the fire, not 2: %s" % [fighting.size(), Net._world.boat.compartments.motor_room])
	elif fighting[0]._spray == null or fighting[0]._next_cough == 3.0:
		problems.append("a man at the fire neither sprays nor coughs")
	# All clear again: everybody goes back to where he belongs.
	_hurt("motor_room", {"fire": 0.0, "smoke": 0.0, "teams": 0})
	_hurt("messes", {"water": 0.0, "power": true})
	for door: String in Net._world.rooms.doors:
		Net._world.rooms.doors[door].shut = false
	await _wait(80.0)
	for i in bill.hands.size():
		if bill._doing[i] == "" and bill.hands[i].position.distance_to(bill._home[i].at) > 0.2:
			problems.append("%s did not come back to his place" % bill._home[i].id)
	Engine.time_scale = 1.0
	# Under water too long, he is hauled out.
	_hurt("messes", {"water": volume * 0.99})
	Net._world.rooms.doors.values().map(func(d: Dictionary) -> void: d.shut = true)
	await _wait(0.5)
	player.global_position = floor_by + Vector3.UP * 0.03
	await _wait(8.5)
	if _is_in_z(player.global_position.z, "messes"):
		problems.append("he was left to drown")
	await _close()
	return "\n     ".join(problems)


func _is_in_z(z: float, id: String) -> bool:
	return z > _room_z(id).x and z < _room_z(id).y
