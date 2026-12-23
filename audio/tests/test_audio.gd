extends RefCounted
## The library is complete, every sound id resolves, and the hydrophone follows the sim's list.

func _phones() -> Hydrophone:
	var h := Hydrophone.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.active = true
	return h


func _run(h: Hydrophone, state: Dictionary, seconds: float) -> Array:
	for i in int(seconds * 20.0):
		h.update_sounds(state)
		h._process(0.05)
	return h.voices()


func _sound(kind: String, strength: float, rpm: float, bearing := 40.0) -> Dictionary:
	return {"kind": kind, "strength": strength, "peak": 1.0, "rpm": rpm, "bearing_deg": bearing, "blades": 3}


func test_every_file_exists() -> String:
	var licensed := DirAccess.dir_exists_absolute(SoundTable.LICENSED)
	if not licensed:
		print("NOTE audio/licensed is missing: run audio/fetch_licensed.sh before a build")
		return ""
	for id: String in SoundTable.SOUNDS:
		for file: String in SoundTable.SOUNDS[id].files:
			if SoundTable.path(file) == "":
				return "%s needs %s" % [id, file]
	for kind: String in Hydrophone.VOICES:
		for rpm: float in [20.0, 90.0, 200.0, 600.0]:
			var file: String = Hydrophone.file_for(kind, rpm).file
			if SoundTable.path(file) == "":
				return "%s needs %s" % [kind, file]
	return ""


func test_buses_reach_their_settings_slider() -> String:
	for pair: Array in [["Headphones", "Hydrophone"], ["HullEngines", "Engines"], ["HullEffects", "Effects"], ["Sea", "Effects"], ["Score", "Music"]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus < 0 or AudioServer.get_bus_send(bus) != StringName(pair[1]):
			return "%s does not feed %s" % pair
	return ""


func test_nearest_recording_keeps_pitch_natural() -> String:
	for kind: String in ["turbine", "diesel", "motor_ship", "steam_recip", "electric"]:
		var speeds: Array = Hydrophone.VOICES[kind]
		for rpm in range(int(speeds[0] * 0.8), int(speeds[-1] * 1.2), 5):
			var shift: float = rpm / Hydrophone.file_for(kind, rpm).anchor
			if shift < 0.72 or shift > 1.38:
				return "%s at %d rpm is shifted by %.2f" % [kind, rpm, shift]
	return ""


func test_hydrophone_follows_strength_and_forgets() -> String:
	var h := _phones()
	var loud := _run(h, {"works": true, "own_noise": 0.0, "sounds": [_sound("turbine", 0.9, 250.0), _sound("steam_recip", 0.3, 75.0, 200.0)]}, 2.0)
	var gone := _run(h, {"works": true, "own_noise": 0.0, "sounds": []}, 2.0)
	h.free()
	if loud.size() != 2 or loud[0].kind != "turbine" or loud[0].db - loud[1].db < 8.0:
		return "wrong balance: %s" % [loud]
	return "" if gone.is_empty() else "still sounding: %s" % [gone]


func test_own_speed_drowns_contacts() -> String:
	var h := _phones()
	var far := {"works": true, "own_noise": 0.05, "sounds": [_sound("steam_recip", 0.5, 75.0)]}
	var quiet: float = _run(h, far, 3.0)[0].db - h._beds.hydro_own.volume_db
	far.own_noise = 0.9
	var fast: float = _run(h, far, 3.0)[0].db - h._beds.hydro_own.volume_db
	h.free()
	return "" if quiet > 12.0 and fast < -6.0 else "contact over own noise: %.1f dB slow, %.1f dB fast" % [quiet, fast]


func test_broken_hydrophone_is_silent() -> String:
	var h := _phones()
	var heard := _run(h, {"works": false, "own_noise": 0.0, "sounds": [_sound("turbine", 1.0, 250.0)]}, 2.0)
	h.free()
	return "" if heard.is_empty() or heard[0].db < -60.0 else "%s" % [heard]


func test_a_cargo_diesel_is_not_a_corvette() -> String:
	var cargo := Hydrophone.voice_for({"kind": "diesel", "blades": 4})
	var corvette := Hydrophone.voice_for({"kind": "diesel", "blades": 3})
	return "" if cargo != corvette else "both are " + cargo


func test_a_bearing_change_keeps_the_same_voice() -> String:
	var h := _phones()
	for i in 80:
		h.update_sounds({"works": true, "sounds": [_sound("turbine", 0.8, 250.0 + i, 350.0 + i * 0.5)]})
		h._process(0.05)
	var count := h.voices().size()
	h.free()
	return "" if count == 1 else "%d voices for one ship" % count
