extends RefCounted


func _node(path: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(path)


func test_every_row_is_complete() -> String:
	var settings := _node("Settings")
	var seen := {}
	for row: Dictionary in SettingsSchema.ROWS:
		if row.get("type", "") in ["heading", "action", "meter"] or not row.has("default"):
			continue
		if seen.has(row.key): return row.key + " appears twice"
		seen[row.key] = true
		if row.get("help", "") == "": return row.key + " has no help"
		if not settings.is_valid(row.key, row.default): return row.key + " has a default it would refuse"
	return ""


func test_set_and_restore() -> String:
	var settings := _node("Settings")
	var before: Variant = settings.get_value("multiplayer/host_port")
	settings.set_value("multiplayer/host_port", 30000)
	var stored: Variant = settings.get_value("multiplayer/host_port")
	settings.set_value("multiplayer/host_port", 80)
	var refused: bool = settings.get_value("multiplayer/host_port") == 30000
	settings.set_value("multiplayer/host_port", before)
	return "" if stored == 30000 and refused else "port did not store, or took a bad value"


func test_defaults_do_not_clash() -> String:
	# Pairs used in different situations may share a key: a hand on a control, or a view that has its own keys.
	var used := {}
	for group: Dictionary in InputCatalogue.GROUPS:
		for action: Array in group.actions:
			for text: String in action[2]:
				if text == "": continue
				if used.has(text): return "%s and %s both use %s" % [used[text], action[0], text]
				used[text] = action[0]
				if not InputMap.has_action(action[0]): return "no input action " + action[0]
	return ""


func test_units() -> String:
	var settings := _node("Settings")
	var before: Variant = settings.get_value("gameplay/units")
	settings.set_value("gameplay/units", "naval")
	var feet := Units.depth(12.2)
	settings.set_value("gameplay/units", "metric")
	var metres := Units.depth(12.2)
	settings.set_value("gameplay/units", before)
	return "" if feet == "40 ft" and metres == "12 m" else "%s, %s" % [feet, metres]


## Every action the other areas read must be in the catalogue, or it can't be pressed or rebound.
func test_actions_used_by_the_game_exist() -> String:
	var finder := RegEx.create_from_string("(?:action_pressed|action_just_pressed|action_released|action_just_released|get_action_strength)\\(\"([a-z_]+)\"|get_(?:axis|vector)\\(([^)]*)\\)")
	for area: String in ["player", "stations", "net", "core"]:
		for file in DirAccess.get_files_at("res://" + area):
			if not file.ends_with(".gd"): continue
			for found in finder.search_all(FileAccess.get_file_as_string("res://%s/%s" % [area, file])):
				var names := [found.get_string(1)] if found.get_string(1) != "" else Array(found.get_string(2).replace("\"", "").replace(" ", "").split(","))
				for action: String in names:
					if action != "" and not InputMap.has_action(action):
						return "%s/%s uses unknown action %s" % [area, file, action]
	return ""
