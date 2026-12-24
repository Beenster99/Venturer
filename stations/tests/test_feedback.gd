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
