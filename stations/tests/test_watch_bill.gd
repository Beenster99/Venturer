extends "res://stations/tests/test_stations.gd"
## The hands outside the control room: they stand their watches, go where the boat needs them, and stop at shut doors.


func _room() -> Node3D:
	return load("res://assets/boats/%s/interior.tscn" % boat).instantiate()


func test_hands_go_where_they_are_needed() -> String:
	await _open()
	await _wait(2.0)
	var bill: WatchBill = player.get_parent().get_node("WatchBill")
	var problems := []
	if bill.hands.size() < WatchBill.WATCHES.size():
		problems.append("only %d of %d men found a place to stand" % [bill.hands.size(), WatchBill.WATCHES.size()])
	for i in bill.hands.size():
		for j in i:
			if bill.hands[i].position.distance_to(bill.hands[j].position) < 0.45:
				problems.append("two men stand in one place: %s and %s" % [bill._home[i].id, bill._home[j].id])
	if bill.plan.cells.size() > 6000:
		problems.append("the plan of the deck runs outside the boat: %d squares" % bill.plan.cells.size())
	var ids := ["extinguisher_messes", "leak_stowage_1", "leak_after_ends_1", "leak_motor_room_1", "tube_door_1", "tube_door_6" if boat == "t_class" else "tube_door_4"]
	for id: String in ids:
		if bill.plan.place_by(stations.controls[id].part.global_position, [] as Array[Vector3]) == Vector3.INF:
			problems.append("nowhere to stand at " + id)
	# A player takes the helm: the helmsman walks off to his mess, and comes back when it is left.
	var helmsman: CrewFigure
	for post: Array in player.get_parent()._sailors:
		if post[1] == "helm":
			helmsman = post[0]
	Net.set_station("sensors")
	Engine.time_scale = 5.0
	await _wait(25.0)
	var post_at: Vector3 = helmsman._post.at.origin
	if helmsman.position.distance_to(post_at) > 0.1:
		problems.append("the helmsman is not at the wheel to begin with")
	Net.set_station("helm")
	await _wait(25.0)
	if not helmsman.visible or helmsman.position.distance_to(helmsman._berth.origin) > 0.1:
		problems.append("the helmsman did not go off watch but is at %s" % helmsman.position)
	Net.set_station("sensors")
	await _wait(35.0)
	if helmsman.position.distance_to(post_at) > 0.1 or helmsman._stance != helmsman._post.stance:
		problems.append("the helmsman did not come back but is at %s" % helmsman.position)
	Engine.time_scale = 1.0
	# A leak in the seamen's mess, seen by every machine in the boat's state.
	var leak := func() -> void:
		for c: Dictionary in Net.snapshot.damage.compartments:
			if c.id == "messes":
				c.merge({"leak_tps": 0.2, "teams": 2}, true)
	Net.snapshot_changed.connect(leak)
	leak.call()
	Engine.time_scale = 5.0
	await _wait(3.0)
	var on_the_way := bill.hands.filter(func(m: CrewFigure) -> bool: return not m._path.is_empty())
	if on_the_way.is_empty():
		problems.append("nobody went to the leak")
	await _wait(35.0)
	var flange: Vector3 = stations.controls.leak_messes_1.part.global_position
	if not bill.hands.any(func(m: CrewFigure) -> bool: return m._path.is_empty() and Vector2(m.position.x - flange.x, m.position.z - flange.z).length() < 1.1):
		problems.append("nobody reached the leak")
	Net.snapshot_changed.disconnect(leak)
	await _wait(40.0)
	for i in bill.hands.size():
		if bill.hands[i].position.distance_to(bill._home[i].at) > 0.2:
			problems.append("%s did not come back to his place" % bill._home[i].id)
	# With the mess cut off by shut doors, a man aft stays aft.
	Net.send_command("door", {"door": "motor_room_after_ends", "shut": true})
	await _wait(3.0)
	var bulkhead := 0.0
	for c: Dictionary in stations._interior.get_node("Rooms").compartments:
		if c.name == "motor_room":
			bulkhead = c.z
	if bill.plan.way_is_open(bulkhead - 3.0, bulkhead + 2.0) or not bill.plan.way_is_open(bulkhead - 6.0, bulkhead - 3.0):
		problems.append("the plan does not know which doors are shut")
	var aft: CrewFigure = bill.hands[-1]
	aft.go_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, bulkhead - 6.0)), [] as Array[BoatControl])
	await _wait(30.0)
	if aft.position.z < bulkhead:
		problems.append("walked through a shut door to %.1f" % aft.position.z)
	Engine.time_scale = 1.0
	await _close()
	return "\n     ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""
