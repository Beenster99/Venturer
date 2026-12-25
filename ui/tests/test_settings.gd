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
				if used.has(text) and InputCatalogue.SHARED.get(text, []) == [used[text], action[0]]: continue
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


## The engine gives a controller no button to choose with or to go back, so the game has to.
func test_controller_works_in_menus() -> String:
	for wanted: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.button_index = wanted[1]
		event.pressed = true
		if not InputMap.event_is_action(event, wanted[0]): return "no controller button for " + wanted[0]
	return ""


## Changing a picture option must change something the renderer sees.
func test_picture_options_act() -> String:
	var settings := _node("Settings")
	var root := (Engine.get_main_loop() as SceneTree).root
	var env := Environment.new()
	for effect: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		env.set(effect, true)
	settings.apply_environment(env)
	var look := func() -> String:
		var out: Array = []
		for p: String in ["scaling_3d_mode", "scaling_3d_scale", "use_taa", "screen_space_aa", "msaa_3d", "positional_shadow_atlas_size", "anisotropic_filtering_level", "texture_mipmap_bias", "mesh_lod_threshold"]:
			out.append(root.get(p))
		for p: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "glow_enabled"]:
			out.append(env.get(p))
		return str(out)
	var changes := {"graphics/upscaling": ["fsr2", "off"], "graphics/render_scale": [0.6, 1.0], "graphics/antialiasing": ["off", "msaa4"], "graphics/shadows": ["low", "ultra"],
		"graphics/textures": ["low", "ultra"], "graphics/detail": ["low", "ultra"], "graphics/lighting": ["low", "high"], "graphics/reflections": ["off", "high"], "graphics/bloom": [false, true]}
	var problem := ""
	for key: String in changes:
		var before: Variant = settings.get_value(key)
		settings.set_value(key, changes[key][0])
		var first: String = look.call()
		settings.set_value(key, changes[key][1])
		if look.call() == first: problem = key + " changes nothing"
		settings.set_value(key, before)
	return problem


func test_volumes_act() -> String:
	var settings := _node("Settings")
	for key: String in settings.BUS_KEYS:
		var bus := AudioServer.get_bus_index(settings.BUS_KEYS[key])
		if bus < 0: return "%s has no bus %s" % [key, settings.BUS_KEYS[key]]
		var before: Variant = settings.get_value(key)
		settings.set_value(key, 0.5)
		var half := AudioServer.get_bus_volume_db(bus)
		settings.set_value(key, 0.0)
		var silent := AudioServer.is_bus_mute(bus)
		settings.set_value(key, before)
		if absf(half + 12.04) > 0.1 or not silent: return key + " does not set its volume"
	return ""


## The game may choose the quality only until the player does.
func test_choosing_quality_by_hand_ends_automatic() -> String:
	var settings := _node("Settings")
	var before: Dictionary = settings._values.duplicate()
	settings.set_value("graphics/automatic", true)
	settings.choose_graphics("medium", 0.67)
	var kept: bool = settings.get_value("graphics/automatic") and settings.get_value("graphics/preset") == "medium"
	settings.set_value("graphics/shadows", "ultra")
	var ended: bool = not settings.get_value("graphics/automatic")
	settings.reset_page("graphics")
	var back: bool = settings.get_value("graphics/automatic") and settings.get_value("graphics/preset") == "high"
	settings._values = before
	settings.apply_all()
	return "" if kept and ended and back else "kept %s, ended %s, back after a reset %s" % [kept, ended, back]


func test_first_quality_for_a_card() -> String:
	var hd := 1920 * 1080
	var own := RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	var part := RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	for c: Array in [["NVIDIA GeForce RTX 4090", own, hd, 0], ["NVIDIA GeForce RTX 4060", own, hd, 1], ["NVIDIA GeForce RTX 3060 Laptop GPU", own, hd, 2],
			["NVIDIA GeForce GTX 1060 6GB", own, hd, 4], ["AMD Radeon RX 7800 XT", own, hd, 0], ["AMD Radeon RX 6600", own, hd, 1], ["Radeon RX 580 Series", own, hd, 4],
			["Intel(R) Arc(TM) A770 Graphics", own, hd, 2], ["Intel(R) UHD Graphics 630", part, hd, 6], ["AMD Radeon(TM) Graphics", part, hd, 6],
			["NVIDIA GeForce RTX 3080", own, 3840 * 2160, 2], ["Something new", own, hd, 3]]:
		var step := GraphicsTuner.first_step(c[0], c[1], c[2])
		if step != c[3]: return "%s starts at step %d, not %d" % [c[0], step, c[3]]
	if not GraphicsTuner.is_software("llvmpipe (LLVM 20.1.2, 256 bits)", RenderingDevice.DEVICE_TYPE_CPU): return "software drawing not noticed"
	return ""


func test_judging_the_speed() -> String:
	var wanted := GraphicsTuner.wanted_fps(60.0, 0)
	for c: Array in [[60.0, 12.0, wanted, "smooth"], [31.0, 30.0, wanted, "card"], [31.0, 0.0, wanted, "card"], [31.0, 6.0, wanted, "processor"],
			[30.0, 8.0, GraphicsTuner.wanted_fps(60.0, 30), "smooth"], [30.0, 8.0, GraphicsTuner.wanted_fps(30.0, 0), "smooth"]]:
		if GraphicsTuner.judge(c[0], c[1], c[2]) != c[3]: return "%s should be %s" % [c, c[3]]
	return ""


## A key the player gave to something else stays theirs when a new version brings an action that would like it.
func test_a_new_action_does_not_take_a_chosen_key() -> String:
	var settings := _node("Settings")
	var before: Dictionary = settings._bindings.duplicate(true)
	settings._bindings = InputCatalogue.defaults()
	settings._bindings.hand_lamp = ["key:B", "", ""]
	settings._yield_to_the_player(PackedStringArray(["hand_lamp"]))
	var wrong := ""
	if settings._bindings.hand_lamp[0] != "key:B": wrong = "the player's key is gone"
	elif settings._bindings.binoculars[0] != "": wrong = "both use B"
	elif settings._bindings.binoculars[2] != "pad:2" or settings._bindings.decline[2] != "pad:2": wrong = "the shared button stays with both"
	settings._bindings = before
	return wrong


## The hint about the binoculars comes only on the open bridge.
func test_binoculars_are_told_of_on_the_bridge() -> String:
	var quiet := {"boat": {"surfaced": true}, "clock": {"time_s": 60.0}}
	var ids := func(place: StringName) -> Array: return HintRules.for_state(quiet, place).map(func(h: Dictionary) -> String: return h.id)
	if not "binoculars" in ids.call(&"open_bridge"): return "nothing on the bridge"
	return "" if not "binoculars" in ids.call(&"") else "it comes below as well"


## Nothing lies over the picture in the binoculars, a sight or the periscope, except what is about that view.
func test_hints_wait_while_looking_through_glass() -> String:
	var busy := {"boat": {"surfaced": true}, "contacts": [{"status": "tracked"}], "clock": {"time_s": 60.0}}
	for view: String in ["binoculars", "sight", "gun_deck", "gun_light"]:
		if not HintRules.for_view(busy, &"", view).is_empty(): return "a hint lies over the %s" % view
	if HintRules.for_view(busy, &"", "").is_empty(): return "it should come back afterwards"
	var through := HintRules.for_view(busy, &"eyepiece", "periscope").map(func(h: Dictionary) -> String: return h.id)
	return "" if through == ["search"] else "in the periscope: %s" % [through]
