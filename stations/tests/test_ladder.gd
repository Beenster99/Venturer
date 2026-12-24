extends "res://stations/tests/test_whole_boat.gd"
## From the control room to the open bridge and back, with the keys a player has.


func _hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	await tree.physics_frame


func _hold_until(action: String, done: Callable) -> void:
	Input.action_press(action)
	for i in 60:
		await _wait(0.2)
		if done.call():
			break
	Input.action_release(action)
	await tree.physics_frame


func test_ladder() -> String:
	await _open()
	# The upper hatch belongs to the boat's state; here it is simply said to be open or shut.
	var doors := func(lower: bool, upper: bool) -> void:
		Net.snapshot.damage.doors.control_room_conning_tower = not lower
		Net.snapshot.damage.doors.conning_tower_bridge = not upper
	var set_doors := [false, false]
	var keep := func() -> void: doors.call(set_doors[0], set_doors[1])
	Net.snapshot_changed.connect(keep)
	keep.call()
	var problems := []
	await _look_from(Vector3(0.0, 0.02, 0.62), stations.controls.ladder_control_room.part.global_position)
	if player.focused != stations.controls.ladder_control_room:
		problems.append("the ladder cannot be pointed at (got %s)" % (player.focused.id if player.focused else "nothing"))
	player._take_ladder()
	await _wait(0.3)
	await _hold("move_forward", 1.6)
	if player.global_position.y > 0.8:
		problems.append("climbed through a shut lower hatch to %.2f" % player.global_position.y)
	set_doors[0] = true
	await _wait(0.3)
	await _hold("move_forward", 5.0)
	if player.global_position.y < 3.5 or player.global_position.y > 4.05:
		problems.append("the shut upper hatch should stop the climb near 4.0 m, not at %.2f" % player.global_position.y)
	Net.snapshot.boat.surfaced = true
	set_doors[1] = true
	await _wait(0.3)
	var up := func() -> void: Net.snapshot.boat.merge({"surfaced": true, "depth_m": 4.0}, true)
	Net.snapshot_changed.connect(up)
	await _hold_until("move_forward", func() -> bool: return not player._climbing)
	if player._climbing or absf(player.global_position.y - 5.85) > 0.08:
		problems.append("not standing on the bridge but at %s" % player.global_position)
	await _hold("move_forward", 0.6)
	if absf(player.global_position.y - 5.85) > 0.08:
		problems.append("fell from the bridge to %s" % player.global_position)
	for id: String in ["ladder_bridge", "lookout_starboard", "klaxon_bridge", "door_conning_tower_bridge"]:
		var control: BoatControl = stations.controls[id]
		var to: Vector3 = (control._parts[-1].node.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position if id.begins_with("door") \
			else (control.part.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position
		var seen := false
		for at: Vector3 in [Vector3(0.62, 5.87, 0.62), Vector3(-0.62, 5.87, 0.5), Vector3(0.62, 5.87, -1.3), Vector3(0.0, 5.87, -1.3), Vector3(0.7, 5.87, 1.05)]:
			await _look_from(at, to)
			seen = seen or player.focused == control
		if not seen:
			problems.append(id + " cannot be pointed at from the bridge")
	Net.snapshot_changed.disconnect(up)
	await _wait(0.6)
	if player.global_position.y > 4.0 or not player._climbing:
		problems.append("left on the bridge as she dived, at %s" % player.global_position)
	await _hold_until("move_back", func() -> bool: return not player._climbing)
	if player._climbing or player.global_position.y > 0.1:
		problems.append("not down again but at %s" % player.global_position)
	Net.snapshot_changed.disconnect(keep)
	await _close()
	return "\n     ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_doors() -> String:
	return ""
