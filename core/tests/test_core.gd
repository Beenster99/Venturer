extends RefCounted

func test_autoloads_present() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	for id in ["Settings", "Events", "Version", "Net", "UI", "Game"]:
		if not root.has_node(id):
			return id + " is missing"
	return ""

func test_audio_buses() -> String:
	for bus in ["Hydrophone", "Engines", "Voices", "Effects", "Music", "Interface", "Voice"]:
		if AudioServer.get_bus_index(bus) < 0:
			return bus + " bus is missing"
	return ""

## Areas agree on action names only through the input catalogue, so check every use of one.
func test_every_action_used_exists() -> String:
	var pattern := RegEx.create_from_string("(?:is_action\\w*|get_action_\\w*|get_axis|get_vector|action_press|action_release)\\(([^)]*)\\)")
	var name_pattern := RegEx.create_from_string("\"([a-z_]+)\"")
	for area in ["core", "player", "stations", "ui", "help", "audio", "world", "net"]:
		for path in _scripts("res://" + area):
			for call in pattern.search_all(FileAccess.get_file_as_string(path)):
				for found in name_pattern.search_all(call.get_string(1)):
					if not InputMap.has_action(found.get_string(1)):
						return "%s uses unknown action %s" % [path, found.get_string(1)]
	return ""


func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return out
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(sub)))
	return out
