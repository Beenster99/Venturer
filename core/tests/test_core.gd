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
