extends "res://stations/tests/test_whole_boat.gd"
## What the first players stumbled over: no way out of the night sight, a planes wheel that did nothing, silent pumps.


func test_ladder() -> String: return ""
func test_every_control() -> String: return ""
func test_walking() -> String: return ""
func test_doors() -> String: return ""


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = down
		Input.parse_input_event(key)
		await tree.process_frame
		await tree.process_frame


func test_out_of_the_night_sight() -> String:
	await _open()
	var keep := func() -> void:
		Net.snapshot.boat.surfaced = true
		Net.snapshot.boat.depth_m = 4.9
	Net.snapshot_changed.connect(keep)
	keep.call()
	player.place(Transform3D(Basis.IDENTITY, Vector3(0.0, stations.bridge_deck + 0.05, -0.8)))
	await _wait(0.3)
	var problems := []
	for way: String in ["menu", "station_exit", "move_back"]:
		player._glass = stations.controls.bridge_sight
		player._go(LocalPlayer.Mode.GLASS)
		await _wait(0.2)
		if not Settings.key_name("station_exit") in str(player._label.get("detail", "")):
			problems.append("the night sight does not say how to step back")
		if way == "move_back":
			Input.action_press(way)
			await _wait(0.8)
			Input.action_release(way)
		else:
			await _press(way)
		if player.mode != LocalPlayer.Mode.WALK:
			problems.append("%s does not let go of the night sight" % way)
			player.leave_station()
	Net.snapshot_changed.disconnect(keep)
	await _close()
	return "; ".join(problems)


func test_the_hand_wheel_of_the_after_planes() -> String:
	await _open()
	var wheel: BoatControl = stations.controls.after_planes_hand
	var problems := []
	wheel.turn(-10.0 - snappedf(wheel.current(), 1.0))
	await _wait(2.5)
	if wheel.current() != -10.0:
		problems.append("the wheel springs back while the planes come round")
	await _wait(8.0)
	var s: Dictionary = Net.snapshot
	if not s.systems.hand_planes:
		problems.append("turning the wheel does not put the planes in hand gear")
	if s.boat.after_planes_deg > -9.0:
		problems.append("the planes stand at %.0f degrees, not 10 to dive" % s.boat.after_planes_deg)
	var said := wheel.words(false)
	if not "By hand" in said or not "10° to dive" in said or not "feet" in said:
		problems.append("the wheel says \"%s\"" % said)
	wheel.tap()
	await _wait(0.5)
	if Net.snapshot.systems.hand_planes:
		problems.append("a short press does not go back to power")
	await _close()
	return "; ".join(problems)


func test_pumps_say_what_they_do() -> String:
	await _open()
	var problems := []
	var said := []
	var note := func(text: String) -> void: said.append(text)
	Net.notice.connect(note)
	for id: String in stations.controls:
		if not id.begins_with("pump_"):
			continue
		var pump: BoatControl = stations.controls[id]
		var room: String = pump.entry.pump
		if pump.title == "Bilge pump":
			problems.append("%s does not name its room" % id)
		said.clear()
		pump.tap()
		if said.is_empty():
			problems.append("%s says nothing in a dry room" % id)
		Net._world.boat.compartments[room].water = 4.0
		await _wait(0.4)
		if not "tons" in pump.words(false):
			problems.append("%s says \"%s\" with water in the room" % [id, pump.words(false)])
		Net._world.boat.compartments[room].water = 0.0
	Net.notice.disconnect(note)
	await _close()
	return "; ".join(problems)


func test_a_line_round_what_can_be_used() -> String:
	await _open()
	var problems := []
	for id: String in stations.controls:
		var control: BoatControl = stations.controls[id]
		if not control.usable() or not is_instance_valid(control.part):
			continue
		control.light_up(true)
		var near: Node = control.part if id not in ["periscope_train", "periscope_train_attack"] else control.part.get_parent()
		var lit := near.find_children("*", "MeshInstance3D", true, false) + [near]
		if not lit.any(func(n: Node) -> bool: return n is MeshInstance3D and n.material_overlay != null):
			problems.append("%s gets no outline" % id)
		control.light_up(false)
		if lit.any(func(n: Node) -> bool: return n is MeshInstance3D and n.material_overlay != null):
			problems.append("%s keeps its outline" % id)
	await _close()
	return "; ".join(problems)


## Every telegraph aboard shows the same order, whoever gave it. The needles and the levers share one scale.
## The wheel, its needle, the words and the boat agree on which way is up. The scales are printed with DIVE on the left and RISE on the right.
func test_planes_wheels_and_boat_agree() -> String:
	await _open()
	var problems := []
	for id: String in ["fore_planes", "after_planes", "after_planes_hand"]:
		var wheel: BoatControl = stations.controls[id]
		var p: Dictionary = wheel._parts[0]
		if p.max > p.min:
			problems.append("%s turns to the left for rise" % id)
		for angle: float in [15.0, -15.0]:
			var way := "rise" if angle > 0.0 else "dive"
			if not ControlTable._planes_words(wheel.entry, angle, {}, true).contains("to " + way):
				problems.append("%s: the words do not say %s" % [id, way])
	for g: Gauge in stations.gauges:
		if g._path.ends_with("planes_deg"):
			if g._part.get_meta("rises", "") != "right":
				problems.append("%s stands at a scale that is not known to read RISE on the right" % g._part.name)
			if g._part.get_meta("max_deg") > g._part.get_meta("min_deg"):
				problems.append("%s goes to the left for rise" % g._part.name)
	var world: SimWorld = Net._world
	for wheels: Array in [["fore_planes"], ["after_planes"], ["fore_planes", "after_planes"]]:
		for angle: float in [15.0, -15.0]:
			world.boat.depth = 45.0
			world.boat.heave = 0.0
			world.boat.pitch = 0.0
			world.boat.main_ballast = 1.0
			world.boat.main_vents_open = true
			world.command("depth", {"depth_m": 45.0})
			world.command("telegraph", {"order": "half"})
			for i in int(200.0 / SimClock.TICK):
				world.tick()
			world.command("planes", {"fore_deg": 0.0, "after_deg": 0.0})
			for id: String in wheels:
				ControlTable.give(stations.controls[id].entry, angle, Net.snapshot)
			var before := world.boat.depth
			for i in int(60.0 / SimClock.TICK):
				world.tick()
			if signf(before - world.boat.depth) != signf(angle):
				problems.append("%s at %.0f took her from %.0f to %.0f m" % [wheels, angle, before, world.boat.depth])
	await _close()
	return "; ".join(problems)


## The same wheels and needles in every other boat.
func test_every_class_has_her_planes_the_right_way_round() -> String:
	var problems := []
	for its_class: String in ["t_class", "s_class", "u_class", "v_class"]:
		var inside: Node = load("res://assets/boats/%s/interior.tscn" % its_class).instantiate()
		var found := 0
		for node in inside.find_children("*", "Node3D", true, false):
			var reads := str(node.get_meta("gauge", node.get_meta("control_id", "")))
			if reads.trim_prefix("boat.").trim_suffix("_deg") not in ["fore_planes", "after_planes", "after_planes_hand"]:
				continue
			found += 1
			if node.get_meta("max_deg") > node.get_meta("min_deg") or node.has_meta("gauge") and node.get_meta("rises", "") != "right":
				problems.append("%s: %s goes the wrong way for rise" % [its_class, node.name])
		inside.free()
		if found != 6:
			problems.append("%s has %d planes wheels and needles, not 6" % [its_class, found])
	return "; ".join(problems)


## A crew on the sea bed is told why the engines do nothing, and what to do.
func test_the_telegraph_says_when_she_lies_on_the_bottom() -> String:
	var telegraph := ControlTable.find("telegraph_port")
	var half := SimCommands.TELEGRAPH.find("half")
	var lying := {"boat": {"bottomed": true, "surfaced": false, "depth_m": 60.0, "ordered_depth_m": 78.0}}
	var problems := []
	if "surface" not in ControlTable.words(telegraph, half, lying) or "surface" not in ControlTable.words(ControlTable.find("depth_order"), 78.0, lying):
		problems.append("nothing says she is on the bottom")
	lying.boat.ordered_depth_m = 30.0
	if "lifting" not in ControlTable.words(telegraph, half, lying):
		problems.append("nothing says she is being lifted off")
	lying.boat.bottomed = false
	if "bottom" in ControlTable.words(telegraph, half, lying):
		problems.append("she is said to be on the bottom when she is not")
	return "; ".join(problems)


func test_all_telegraphs_agree() -> String:
	await _open()
	var problems := []
	var needles: Array = stations.gauges.filter(func(g: Gauge) -> bool: return g._part.has_meta("telegraph"))
	if needles.size() < 2:
		problems.append("%d telegraph repeaters move, not at least 2" % needles.size())
	for order: String in ["full_astern", "half", "stop", "silent", "full", "slow"]:
		Net._world.command("telegraph", {"order": order})
		await _wait(3.0)
		var want := 120.0 - 40.0 * SimCommands.TELEGRAPH.find(order)
		for g: Gauge in needles:
			var shown := lerpf(g._part.get_meta("min_deg"), g._part.get_meta("max_deg"), g._at)
			if absf(shown - want) > 4.0:
				problems.append("%s points %.0f degrees at %s, not %.0f" % [g._part.name, shown, order, want])
		for id: String in ["telegraph_port", "telegraph_starboard"]:
			if absf(rad_to_deg(stations.controls[id].angle()) - want) > 4.0:
				problems.append("%s stands wrong at %s" % [id, order])
	await _close()
	return "; ".join(problems)
func test_what_is_seen_at_the_helm_answers() -> String: return ""
