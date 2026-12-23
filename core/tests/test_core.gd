extends RefCounted

func _node(path: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(path)

func test_schema_defaults_are_valid() -> String:
	var settings := _node("Settings")
	for key: String in settings.items:
		if not settings._valid(settings.items[key], settings.items[key].default):
			return "invalid default for " + key
	return ""

func test_every_action_has_an_input() -> String:
	for action: Dictionary in _node("Settings").schema.actions:
		if InputMap.action_get_events(action.id).is_empty():
			return action.id + " has no input"
	return ""

func test_boats_name_known_weapons() -> String:
	var data := _node("Data")
	for boat: Dictionary in data.boats.values():
		if not data.weapons.has(boat.torpedo):
			return boat.id + " has unknown torpedo"
	return ""
