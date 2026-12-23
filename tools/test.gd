extends SceneTree
## Runs every */tests/test_*.gd. Each is `extends RefCounted` with test_* methods that return
## "" (or nothing) when they pass and a message when they fail. Optional filter: -- <text>
func _initialize() -> void:
	await process_frame
	var filter := " ".join(OS.get_cmdline_user_args())
	var failed := 0
	var passed := 0
	for area in DirAccess.get_directories_at("res://"):
		var folder := "res://%s/tests" % area
		for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
			if not (file.begins_with("test_") and file.ends_with(".gd")):
				continue
			var script := load(folder.path_join(file)) as GDScript
			if script == null or not script.can_instantiate():
				print("FAIL %s/%s does not compile" % [area, file])
				failed += 1
				continue
			for method: Dictionary in script.get_script_method_list():
				var full := "%s/%s:%s" % [area, file, method.name]
				if not method.name.begins_with("test_") or (filter != "" and not filter in full):
					continue
				if OS.has_environment("TEST_NAMES"):
					print("> ", full)
				var result: Variant = await script.new().call(method.name)
				if result is String and result != "":
					print("FAIL %s  %s" % [full, result])
					failed += 1
				else:
					passed += 1
	print("TESTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
