extends RefCounted
## The report on a crash must not tell whose computer it was.


func test_report_names_nobody() -> String:
	var kept: String = Settings.get_value("multiplayer/player_name")
	Settings._values["multiplayer/player_name"] = "Harper"
	var log := "\n".join(["Godot Engine", "Harper joined from 81.2.69.142:24642", "ERROR: Cannot open C:\\Users\\Harper Lane\\AppData\\Venturer\\a b.dat now",
		"   at: load (res://ui/ui.gd:12)", "SCRIPT ERROR: Bad peer 81.2.69.142:24642", "ERROR: /home/harper/games/venturer.pck missing", "ERROR: user://patrols/ab12.patrol broken",
		"ERROR: peer fe80::1ff:fe23:4567:890a gone", "ERROR: Harper left"])
	var out := "\n".join(LastSession.faults(log))
	Settings._values["multiplayer/player_name"] = kept
	for bad: String in ["Harper", "harper", "Users", "AppData", "81.2", "/home", "ab12", "fe80", "Lane"]:
		if out.contains(bad): return "the report still says %s: %s" % [bad, out]
	if not out.contains("res://ui/ui.gd:12"): return "the place in the game's own code should stay: " + out
	return ""


func test_a_session_left_behind_is_noticed() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var folder := "user://test_sessions"
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder + "/1.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": "0.0.1", "began": 100.0, "beat": 400.0, "place": "on patrol", "area": "first_contact", "boat": "t_class", "crew": 1, "sea_s": 240.0}))
	file.close()
	var watch := LastSession.new()
	watch.folder = folder
	tree.root.add_child(watch)
	watch.begin()
	await watch.ended_badly
	await tree.process_frame
	var wrong := ""
	if watch.last.get("place") != "on patrol": wrong = "the last session should be known"
	elif FileAccess.file_exists(folder + "/1.json"): wrong = "it should be told only once"
	elif not watch.report().contains("about 5 minutes"): wrong = "the report should say how long the game ran"
	watch.free()
	if wrong == "" and not DirAccess.get_files_at(folder).is_empty(): wrong = "a proper close should leave nothing behind"
	DirAccess.remove_absolute(folder)
	return wrong
