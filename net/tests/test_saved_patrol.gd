extends RefCounted
## A patrol saved by the host goes on from the same moment, with the same people in the same places.

var tree := Engine.get_main_loop() as SceneTree


func _put_to_sea(session: Dictionary) -> void:
	var game := tree.root.get_node("Game")
	Net.patrol_starting.disconnect(game.load_patrol)
	Net.host_game(true)
	Net.start_patrol(session)
	Net.patrol_starting.connect(game.load_patrol)
	Net.report_loaded()
	await tree.create_timer(0.6).timeout


func test_going_on_with_a_saved_patrol() -> String:
	await _put_to_sea({"seed": 11, "date": "1942-02-03"})
	Net.set_station("sensors")
	Net.send_command("helm", {"heading_deg": 123.0})
	Net.send_command("door", {"door": "stowage_messes", "shut": true})
	await tree.create_timer(1.5).timeout
	var saved: Dictionary = bytes_to_var(var_to_bytes(Net.save_patrol()))  # as it comes back from a file
	var before: Dictionary = Net.snapshot.duplicate(true)
	Net.leave()
	await tree.process_frame
	if not Net.save_patrol().is_empty():
		return "saved a patrol that was over"
	await _put_to_sea({"seed": 5, "scenario_id": "first_contact", "resume": saved})
	var after: Dictionary = Net.snapshot
	var station := Net.local_station()
	var told: Dictionary = Net.get_options()
	Net.leave()
	await tree.process_frame
	if absf(after.clock.time_s - before.clock.time_s) > 2.0 or after.clock.date != "1942-02-03":
		return "went on at %s, not %s" % [after.clock, before.clock]
	if absf(after.boat.ordered_heading_deg - 123.0) > 0.1 or not after.damage.doors.stowage_messes:
		return "the orders were forgotten"
	if station != "sensors":
		return "put at '%s', not at the hydrophone" % station
	if told.has("resume") or told.seed != 11:
		return "friends would be told %s" % [told.keys()]
	return ""


func test_a_save_from_another_version() -> String:
	var reasons := []
	var note := func(reason: String) -> void: reasons.append(reason)
	Net.join_failed.connect(note)
	await _put_to_sea({"resume": {"session": {}, "crew": [], "state": {"format": -1}}})
	Net.join_failed.disconnect(note)
	var state := Net.get_state()
	Net.leave()
	return "" if state == "offline" and reasons.any(func(r: String) -> bool: return "different version" in r) else "ended %s: %s" % [state, reasons]
