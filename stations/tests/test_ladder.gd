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
	var under: float = stations.upper_hatch - LocalPlayer.STAND_HEIGHT
	if player.global_position.y < under - 0.5 or player.global_position.y > under + 0.05:
		problems.append("the shut upper hatch should stop the climb near %.1f m, not at %.2f" % [under, player.global_position.y])
	Net.snapshot.boat.surfaced = true
	set_doors[1] = true
	await _wait(0.3)
	var up := func() -> void: Net.snapshot.boat.merge({"surfaced": true, "depth_m": 4.0}, true)
	Net.snapshot_changed.connect(up)
	await _hold_until("move_forward", func() -> bool: return not player._climbing)
	if player._climbing or absf(player.global_position.y - stations.bridge_deck) > 0.08:
		problems.append("not standing on the bridge but at %s" % player.global_position)
	await _hold("move_forward", 0.6)
	if absf(player.global_position.y - stations.bridge_deck) > 0.08:
		problems.append("fell from the bridge to %s" % player.global_position)
	for id: String in ["ladder_bridge", "lookout_starboard", "klaxon_bridge", "door_conning_tower_bridge"]:
		var control: BoatControl = stations.controls[id]
		var to: Vector3 = (control._parts[-1].node.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position if id.begins_with("door") \
			else (control.part.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position
		var seen := false
		for at: Vector3 in [Vector3(0.62, 5.87, 0.62), Vector3(-0.62, 5.87, 0.5), Vector3(0.62, 5.87, -1.3), Vector3(0.0, 5.87, -1.3), Vector3(0.7, 5.87, 1.05)]:
			at.y += stations.bridge_deck - 5.85
			await _look_from(at, to)
			seen = seen or player.focused == control
		if not seen:
			problems.append(id + " cannot be pointed at from the bridge")
	problems.append_array(await _sweep_with_glasses())
	problems.append_array(await _find_the_way_down())
	player._take_ladder()
	await _wait(0.5)
	if not player._climbing:
		problems.append("let go of the ladder on the bridge before climbing down")
	await _hold_until("move_forward", func() -> bool: return not player._climbing)
	Net.snapshot_changed.disconnect(up)
	await _wait(0.6)
	if player.global_position.y > stations.bridge_deck - 1.0 or not player._climbing:
		problems.append("left on the bridge as she dived, at %s" % player.global_position)
	await _hold_until("move_back", func() -> bool: return not player._climbing)
	if player._climbing or player.global_position.y > 0.1:
		problems.append("not down again but at %s" % player.global_position)
	Net.snapshot_changed.disconnect(keep)
	await _close()
	return "\n     ".join(problems)


## Wherever he stands within a pace or two, looking down at the open hatch finds the ladder, and one click starts him down.
func _find_the_way_down() -> Array:
	var problems := []
	var hatch: Vector3 = stations.controls.ladder_bridge.middle()
	var found := 0
	var tried := 0
	for around in 8:
		for far: float in [0.6, 0.9, 1.3]:
			var at := hatch + Vector3(sin(around * TAU / 8.0), 0.0, cos(around * TAU / 8.0)) * far
			if absf(at.x) > 0.62:
				continue
			var high := Vector3.UP * 1.3
			var between := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hatch + high, at + high, 1))
			if not between.is_empty():
				continue      # behind the periscope standard
			at.y = stations.bridge_deck + 0.02
			tried += 1
			await _look_from(at, hatch + Vector3(0.0, 0.05, 0.0))
			found += int(player.focused == stations.controls.ladder_bridge)
	if tried < 6 or found < tried * 0.85:
		problems.append("the way down is found from %d places of %d" % [found, tried])
	var behind := -1.4 if boat in ["t_class", "u_class"] else 1.4
	await _look_from(Vector3(0.0, stations.bridge_deck + 0.02, hatch.z + behind), hatch)
	if player.focused == stations.controls.ladder_bridge:
		problems.append("the way down is found through the periscope standard")
	var before: float = stations.bridge_deck
	player._take_ladder()
	await _wait(1.6)
	if player.global_position.y > before - 0.6:
		problems.append("one click does not start him down")
	await _hold_until("move_forward", func() -> bool: return not player._climbing)
	return problems


## Holding the binoculars tells the boat which way is being searched, the lamp answers its switch and the sight marks.
func _sweep_with_glasses() -> Array:
	var problems := []
	var world: SimWorld = Net._world
	var depth: float = world.boat.depth
	var float_her := func() -> void: world.boat.depth = 3.0
	tree.physics_frame.connect(float_her)
	await _wait(0.2)
	player._glass = stations.controls.lookout_starboard
	player._glass_wait = 0.0
	player._go(player.Mode.GLASS)
	player.yaw = deg_to_rad(-90.0)
	await _wait(1.6)
	var searched: Array = world.sensors.watchers.values().map(func(v: Dictionary) -> int: return roundi(v.bearing - world.boat.heading + 360.0) % 360)
	if searched != [90]:
		problems.append("binoculars held to starboard, but the boat is searching %s" % [searched])
	player.leave_station()
	player._glass = stations.controls.bridge_sight
	player._glass_wait = 0.0
	player._go(player.Mode.GLASS)
	player.yaw = deg_to_rad(30.0)
	await _wait(0.6)
	if absf(wrapf(world.sensors.scope_wanted_bearing - world.boat.heading + 30.0, -180.0, 180.0)) > 2.0:
		problems.append("the night sight points %.0f, not 30 to port" % world.sensors.scope_wanted_bearing)
	player._use()
	if player.mode != player.Mode.GLASS:
		problems.append("marking put the night sight down")
	player.leave_station()
	stations.controls.signal_lamp.tap()
	await _wait(0.5)
	if not world.sensors.lamp or not Net.snapshot.periscope.lamp:
		problems.append("the signal lamp did not light")
	stations.controls.signal_lamp.tap()
	await _wait(0.5)
	if world.sensors.lamp:
		problems.append("the signal lamp stayed lit")
	tree.physics_frame.disconnect(float_her)
	world.boat.depth = depth
	return problems


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_doors() -> String:
	return ""


func test_leaning_over_the_bridge_screen() -> String:
	await _open()
	var keep := func() -> void:
		Net.snapshot.damage.doors.conning_tower_bridge = false
		Net.snapshot.boat.surfaced = true
		Net.snapshot.boat.depth_m = 4.9
	keep.call()
	Net.snapshot_changed.connect(keep)
	var problems := []
	player.place(Transform3D(Basis.IDENTITY, Vector3(0.75, stations.bridge_deck + 0.05, -1.0)))
	player.yaw = 0.0
	await _wait(0.5)
	Input.action_press("move_forward")
	await _wait(3.0)
	if player._over < 0.8:
		problems.append("walking on against the screen does not lean him out over it (%.2f, at %s)" % [player._over, player.global_position])
	Input.action_release("move_forward")
	await _wait(1.5)
	if player._over > 0.1:
		problems.append("he stays hanging over the screen")
	Net.snapshot_changed.disconnect(keep)
	await _close()
	return "; ".join(problems)
