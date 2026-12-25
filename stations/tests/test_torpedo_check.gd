extends RefCounted
## Drawing a torpedo back to check it: the words and the hands at the rear door, and the tail that slides out.


func _tube(state: String, progress := 1.0, stage: Variant = null, checked := false, found := "", hands := 1) -> Dictionary:
	return {"id": 2, "kind": "internal", "state": state, "progress": progress, "stage": stage, "checked": checked, "found": found, "hands": hands,
		"looked": clampi(floori((progress - 0.3) / 0.4 * 3.0 + 0.01), 0, 3)}


func _says(t: Dictionary) -> String:
	return ControlTable.words(ControlTable.find("tube_door_2"), null, {"weapons": {"tubes": [t]}}, false)


func test_the_words_at_the_door() -> String:
	var problems := []
	var entry: Dictionary = ControlTable.find("tube_door_2")
	for want: Array in [
			[_tube("loaded"), "Loaded", "Draw it back and check it"],
			[_tube("service", 0.11, "draw"), "No. 2: coming back", "Heave it back"],
			[_tube("service", 0.31, "check"), "No. 2: drawn back", "Look over the gyro"],
			[_tube("service", 0.57, "check"), "No. 2: drawn back", "Look over the pistol"],
			[_tube("service", 0.8, "home", true, "gyro"), "No. 2: checked, and still drawn back. The gyro was sticking: cured", "Heave it home"],
			[_tube("loaded", 1.0, null, true), "Checked. Runs true", ""],
			[_tube("loaded", 1.0, null, true, "pistol"), "Checked. The pistol was bad: cured", ""]]:
		if _says(want[0]) != want[1]:
			problems.append("says '%s', not '%s'" % [_says(want[0]), want[1]])
		var verb := ControlTable.verb(entry, {"weapons": {"tubes": [want[0]]}})
		if verb != want[2]:
			problems.append("offers '%s', not '%s'" % [verb, want[2]])
	return "; ".join(problems)


func test_the_tail_slides_out_and_home() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var door := Node3D.new()
	tree.root.add_child(door)
	door.position = Vector3(-0.88, 1.5, -25.0)
	var tail := TorpedoTail.behind(door, 2)
	tree.root.add_child(tail)
	var problems := []
	var out := {}
	for p: Array in [["loaded", 1.0, null], ["service", 0.02, "draw"], ["service", 0.5, "check"], ["service", 0.99, "home"], ["loaded", 1.0, null]]:
		for i in 60:
			tail.step(0.1, _tube(p[0], p[1], p[2], p[2] == "home"))
		out["%s %s" % [p[0], p[2]]] = tail.global_position.z if tail.visible else -INF
	if out["loaded <null>"] != -INF:
		problems.append("it shows with the door shut")
	if out["service check"] - out["service draw"] < 0.6 or absf(out["service home"] - out["service draw"]) > 0.05:
		problems.append("it does not slide out and home: %s" % [out])
	tail.free()
	door.free()
	return "; ".join(problems)


## With the real rules: nine strokes draw it out, look it over and bring it home, and it stays put when he lets go.
func test_one_man_checks_a_torpedo() -> String:
	var world := SimWorld.create("first_contact", {"seed": 5, "strays": false, "requests": []})
	var problems := []
	var entry: Dictionary = ControlTable.find("tube_door_2")
	var at := func() -> Dictionary: return ControlTable.tube(world.snapshot(), 2)
	var work := func(strokes: int) -> void:
		for n in strokes:
			var job := HandWork.now(entry, world.snapshot())
			if job.has("order"):
				world.command(job.order[0], job.order[1])
			for i in roundi(HandWork.STROKE_S / SimClock.TICK):
				world.tick()
	work.call(2)
	var drawn: float = at.call().progress
	for i in int(20.0 / SimClock.TICK):
		world.tick()
	if at.call().state != "service" or absf(at.call().progress - drawn) > 0.001:
		problems.append("left alone it goes on from %.2f to %.2f" % [drawn, at.call().progress])
	work.call(7)
	if at.call().state != "loaded" or not at.call().checked:
		problems.append("after nine strokes: %s" % [at.call()])
	return "; ".join(problems)
