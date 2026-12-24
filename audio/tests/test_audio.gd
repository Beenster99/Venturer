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
	for kind: String in ["turbine", "diesel", "motor_ship", "steam_recip", "steam_escort", "uboat", "cruiser", "electric"]:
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


func test_every_ship_has_a_voice_at_her_own_speeds() -> String:
	for id: String in SimData.ids("ships"):
		var noise: Dictionary = SimData.ship(id).noise
		var voice := Hydrophone.voice_for(noise)
		if voice == "":
			return id + " is silent"
		var rpm: float = noise.rpm_per_kn * SimData.ship(id).max_speed_kn
		var shift: float = rpm / Hydrophone.file_for(voice, rpm).anchor
		if shift > 1.4:
			return "%s flat out shifts %s by %.2f" % [id, voice, shift]
	return ""


func test_a_bearing_change_keeps_the_same_voice() -> String:
	var h := _phones()
	for i in 80:
		h.update_sounds({"works": true, "sounds": [_sound("turbine", 0.8, 250.0 + i, 350.0 + i * 0.5)]})
		h._process(0.05)
	var count := h.voices().size()
	h.free()
	return "" if count == 1 else "%d voices for one ship" % count


func test_incoming_torpedo_grows_louder_and_goes() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept: Array = [Net.scene_state, Net.snapshot]
	Net.snapshot = {"boat": {"heading_deg": 0.0}}
	var sound := (load("res://audio/boat_sound.tscn") as PackedScene).instantiate()
	root.add_child(sound)
	var levels: Array[float] = []
	for metres: float in [1200.0, 600.0, 100.0]:
		Net.scene_state = {"boat": {"x_m": 0.0, "y_m": 0.0}, "torpedoes": [{"id": "e1", "x_m": metres, "y_m": 0.0}]}
		if levels.is_empty():
			sound._on_event({"type": "torpedo_incoming", "bearing_deg": 90.0})
		sound._torpedoes()
		for i in 60:
			sound._process(0.05)
		if not sound._incoming.has("e1"):
			break
		levels.append(sound._incoming["e1"].player.volume_db)
	var starboard: bool = sound._incoming.has("e1") and sound._incoming["e1"].player.position.x > 3.0
	Net.scene_state = {"boat": {}, "torpedoes": []}
	sound._torpedoes()
	for i in 60:
		sound._process(0.05)
	var gone: bool = sound._incoming.is_empty()
	sound.free()
	Net.scene_state = kept[0]
	Net.snapshot = kept[1]
	if levels.size() < 3 or not (levels[0] < levels[1] and levels[1] < levels[2]):
		return "levels were %s" % [levels]
	return "" if starboard and gone else "starboard %s, gone %s" % [starboard, gone]


class StubDoor extends Node3D:
	var openness := 1.0


## A bare boat: every bulkhead with a door in it, all open.
static func stub_boat() -> Node3D:
	var boat := Node3D.new()
	for spec: Array in [["tube_space_stowage", -23.2], ["stowage_messes", -15.2], ["wardroom_control_room", -4.8], ["control_room_engine_room", 10.2], ["motor_room_after_ends", 24.5]]:
		var door := StubDoor.new()
		door.name = "Door_" + spec[0]
		door.position = Vector3(0, 0, spec[1])
		boat.add_child(door)
	for spec: Array in [["control_room_conning_tower", 2.55], ["conning_tower_bridge", 5.2]]:
		var hatch := StubDoor.new()
		hatch.name = "Door_" + spec[0]
		hatch.position = Vector3(0, spec[1], 1.05)
		boat.add_child(hatch)
	return boat


func test_a_shut_door_muffles_and_an_open_one_carries() -> String:
	var boat := stub_boat()
	var a := BoatAcoustics.new()
	a.find_doors(boat)
	var diesel := Vector3(1.0, 0.7, 13.6)
	a.listen_from(Vector3(0, 1.6, 0))
	var open := a.hear(diesel)
	(boat.get_node("Door_control_room_engine_room") as StubDoor).openness = 0.0
	a.listen_from(Vector3(0, 1.6, 0))
	var shut := a.hear(diesel)
	a.listen_from(Vector3(0, 1.6, 12.0))
	var beside := a.hear(diesel)
	var found := a.links.filter(func(l: Dictionary) -> bool: return not l.doors.is_empty()).size()
	boat.free()
	if found != 7:
		return "%d of 7 doors were found" % found
	if open.muffled or not shut.muffled or beside.muffled:
		return "muffled: open %s, shut %s, beside %s" % [open.muffled, shut.muffled, beside.muffled]
	if open.db - shut.db < 15.0 or beside.db != 0.0:
		return "open %.1f, shut %.1f, beside %.1f dB" % [open.db, shut.db, beside.db]
	return "" if open.position.z > 5.0 else "heard from %s" % open.position


func test_open_air_needs_both_hatches() -> String:
	var boat := stub_boat()
	var a := BoatAcoustics.new()
	a.find_doors(boat)
	var levels: Array[float] = []
	for at: Vector3 in [Vector3(0, 7, 1), Vector3(0, 3.5, 1), Vector3(0, 1.6, 0), Vector3(0, 1.6, 20)]:
		a.listen_from(at)
		levels.append(a.open_air())
	(boat.get_node("Door_conning_tower_bridge") as StubDoor).openness = 0.0
	a.listen_from(Vector3(0, 1.6, 0))
	var sealed := a.open_air()
	boat.free()
	var falling := levels[0] == 1.0 and levels[1] < 1.0 and levels[2] < levels[1] and levels[3] < levels[2]
	return "" if falling and sealed == 0.0 else "%s, sealed %.2f" % [levels, sealed]


func test_every_compartment_knows_its_own_middle() -> String:
	var a := BoatAcoustics.new()
	for entry in BoatAcoustics.HULL:
		if a.room_at(a.middle(entry[0])) != entry[0]:
			return entry[0]
	for id: String in ["conning_tower", "bridge"]:
		if a.room_at(a.middle(id)) != id:
			return id
	return "" if a.room_at(a.middle("torpedo_stowage")) == "stowage" else "old names"


func test_events_with_unknown_details_are_survived() -> String:
	var sound := (load("res://audio/boat_sound.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(sound)
	var before: Dictionary = Net.snapshot
	Net.snapshot = {"boat": {"heading_deg": 0.0}}
	var reached := []
	for type: String in ["torpedo_missed", "torpedo_hit", "asdic_ping", "charge_splash", "charge_explosion", "hull_creak", "leak", "equipment_damaged", "gun_fired", "shell_splash", "torpedo_incoming", "fire_started"]:
		sound._on_event({"type": type, "bearing_deg": null, "strength": null, "range_m": null, "distance_m": null, "above_m": null, "shock": null, "compartment": null, "equipment": null, "by": null})
		reached.append(type)
	# A runtime error abandons the call, so check that a sound really came out of the last one.
	var alarm := Audio._placed.any(func(p: AudioStreamPlayer3D) -> bool: return p.get_meta("id", "") == "alarm")
	var pinged := Audio._placed.any(func(p: AudioStreamPlayer3D) -> bool: return p.get_meta("id", "") == "asdic")
	sound.free()
	Net.snapshot = before
	return "" if alarm and pinged else "alarm %s, asdic %s" % [alarm, pinged]


func test_a_film_hushes_the_boat_and_gives_it_back() -> String:
	var film: HarbourFilm = Audio._film
	var hull: AudioEffectAmplify = film._hush[&"HullEffects"]
	Audio.film("lerwick", false, 27.0)
	for i in 60:
		film._process(0.05)
	var hushed := hull.volume_db
	var playing := film._music.playing
	Audio.film_over()
	for i in 60:
		film._process(0.05)
	Audio.film_over()  # Leaving afterwards may call it again.
	if hushed > -55.0 or not playing:
		return "hushed to %.0f dB, music %s" % [hushed, playing]
	return "" if hull.volume_db == 0.0 and not film._music.playing and not film._loops.gulls.playing else "the boat did not come back"


func test_leaving_the_game_ends_a_film() -> String:
	Audio.film("malta", true, 27.0)
	Audio._on_state(&"MENU", &"PATROL")
	var stopped := not Audio._film.running
	for i in 60:
		Audio._film._process(0.05)
	Audio._on_state(&"BOOT", &"MENU")
	Audio._menu.stop()
	Audio._menu_target = Audio.MUSIC_FLOOR_DB
	return "" if stopped else "still running"


func test_the_closing_piece_waits_for_the_homecoming_film() -> String:
	var success := SoundTable.stream("cue_success")
	var heard: Array[bool] = []
	for order: String in ["film first", "piece first", "piece already over"]:
		Audio._on_state(&"BOOT", &"PATROL")
		if order == "film first":
			Audio.film("malta", true, 27.0)
		Audio.cue("success")
		if order == "piece already over":
			Audio._cue.stop()
		if order != "film first":
			Audio.film("malta", true, 27.0)
		var early := Audio._cue.playing
		Audio.film_over()
		heard.append(not early and Audio._cue.playing and Audio._cue.stream == success)
		Audio._cue.stop()
	Audio._on_state(&"BOOT", &"PATROL")
	Audio.film("malta", true, 27.0)
	Audio.film_over()
	var stale := Audio._cue.playing
	return "" if heard == [true, true, true] and not stale else "%s, from an earlier patrol %s" % [heard, stale]


## Every boat that can be sailed, with her own rooms and all her doors.
func test_sound_fits_every_boat() -> String:
	var wrong := []
	for id: String in ["s_class", "t_class", "u_class", "v_class"]:
		var boat := (load("res://assets/boats/%s/interior.tscn" % id) as PackedScene).instantiate() as Node3D
		var doors := boat.find_children("Door_*", "Node3D", true, false)
		for door: Node in doors:
			door.set_script(load("res://stations/door_leaf.gd"))
			door.set("openness", 1.0)
		var a := BoatAcoustics.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(boat)
		a.find_doors(boat)
		var known: int = a.links.reduce(func(sum: int, l: Dictionary) -> int: return sum + l.doors.size(), 0)
		if known != doors.size() or known < 7:
			wrong.append("%s: %d of %d doors" % [id, known, doors.size()])
		for entry in BoatAcoustics.HULL:
			var length := a.along(entry[0], 1.0).z - a.along(entry[0], 0.0).z
			if length < 1.5 or length > 16.0 or a.room_at(a.middle(entry[0])) != entry[0]:
				wrong.append("%s %s is %.1f m long" % [id, entry[0], length])
			if a.middle(entry[0]).z != clampf(a.middle(entry[0]).z, -30.0, 32.0):
				wrong.append("%s %s lies outside the boat" % [id, entry[0]])
			# With every door open, nothing below is dulled anywhere.
			a.listen_from(a.middle("control_room"))
			if a.hear(a.middle(entry[0])).muffled:
				wrong.append("%s %s is muffled with all doors open" % [id, entry[0]])
		# The engines stand between their own controls and the clutches.
		var throttle := (boat.find_child("Ctl_diesel_port", true, false) as Node3D).global_position.z
		var clutch := (boat.find_child("Ctl_engine_clutch_port", true, false) as Node3D).global_position.z
		var engine := a.along("engine_room", 0.55).z
		if engine < throttle or engine > clutch:
			wrong.append("%s engine heard at %.1f, not between %.1f and %.1f" % [id, engine, throttle, clutch])
		for door: Node in doors:
			door.set("openness", 0.0)
		a.listen_from(a.middle("wardroom"))
		var through := a.hear(a.middle("control_room"))
		if through.muffled == (id == "s_class"):  # Only the S-class wardroom has no door aft.
			wrong.append("%s wardroom to control room, all doors shut: muffled %s" % [id, through.muffled])
		boat.free()
	return ", ".join(wrong)
