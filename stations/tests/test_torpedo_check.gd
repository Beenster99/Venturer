extends RefCounted
## Drawing a torpedo back to check it: the words and the hands at the rear door, and the tail that slides out.


func _tube(state: String, progress := 1.0, stage: Variant = null, checked := false, found := "", hands := 1) -> Dictionary:
	return {"id": 2, "kind": "internal", "state": state, "progress": progress, "stage": stage, "checked": checked, "found": found, "hands": hands}


func _says(t: Dictionary) -> String:
	return ControlTable.words(ControlTable.find("tube_door_2"), null, {"weapons": {"tubes": [t]}}, false)


func test_the_words_at_the_door() -> String:
	var problems := []
	var entry: Dictionary = ControlTable.find("tube_door_2")
	for want: Array in [
			[_tube("loaded"), "Loaded", "Hold to draw it back and check it"],
			[_tube("service", 0.15, "draw"), "No. 2: drawing back. Loud, 15%", "Hold to work on it"],
			[_tube("service", 0.5, "check"), "No. 2: checking. Quiet, 50%", "Hold to work on it"],
			[_tube("service", 0.5, "check", false, "", 0), "No. 2: drawn back, and nobody at it, 50%", "Hold to work on it"],
			[_tube("service", 0.8, "home", true, "gyro"), "No. 2: running home. Loud, 80%. The gyro was sticking: cured", "Hold to work on it"],
			[_tube("loaded", 1.0, null, true), "Checked. Runs true", "Hold to load"],
			[_tube("loaded", 1.0, null, true, "pistol"), "Checked. The pistol was bad: cured", "Hold to load"]]:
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
