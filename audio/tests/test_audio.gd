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


## Lines exactly as the sim writes them, one of each kind, with awkward numbers.
const SPOKEN := {
	"hydrophone": ["Signal sent.", "Signal from base.", "Signal from Umber. Nothing seen here.", "Signal from Vireo. One hit. She has slowed down, but her destroyers will not let us near her again.",
		"Signal from Tyrian. She has gone. Two hits, and we watched her sink. We were in the right place, thanks to you.", "Propellers heard, bearing 007.", "Radar contact, bearing about 359.", "Contact A again, bearing 180.", "Contact H lost.", "Contact A: her propellers are speeding up.", "Contact R: her propellers are slowing down.", "Torpedo running, bearing 266!",
		"Radar: aircraft, about 14 miles.", "Asdic, sir. They are pinging.", "No explosion. That one missed.", "Torpedo hit!", "She's going down.",
		"Something is scraping along the side. It sounds like a wire.", "Something heavy knocked against the hull and slid away."],
	"lieutenant": ["Dive! Dive! Dive!", "Diving stations.", "Surface!", "Silent running.", "Bearing 045. Range 4200 yards. Course about 310.", "Bearing 300. Range 900 yards. Course about 001.",
		"Ship in sight, bearing 123.", "Contact B: Coaster, by the look of her.", "Contact C: Type VIIC U-boat.", "At the turning point. New course 090.", "At the last point of our route.",
		"Contact D is not what we took her for (Cargo steamer). She is this: Destroyer Hermes (ZG 3).", "That is meant for us.", "She will not cross our sights now. Hold fire.",
		"Grouped down: she cannot give full speed.", "High-pressure air is low.", "We are hit!", "Aground! Go astern to get her off.", "Casing party on deck. Stand by with a line.", "Casing party on deck. Folboat up.", "Folboat struck down below again.", "She has touched the bottom."],
	"helm": ["Course 045, sir.", "Dived. Depth 45 feet.", "Depth 98 feet, sir.", "Depth 121 feet, sir.", "Depth 300 feet, sir.", "Depth 212 feet, sir.", "Depth 30 feet, sir.", "Surfaced. Hatch open."],
	"torpedo": ["No. 1 tube ready.", "No. 6 fired.", "No. 9 external, amidships tube loaded.", "No. 7 external, stern fired."],
	"engines": ["Engine room: water coming in.", "After ends: leak stopped.", "Conning tower has lost power.", "Fire in the messes!", "Fire out in the motor room.", "Power back in the control room.",
		"Steering gear out of action.", "Asdic and hydrophones working again.", "Port engine running.", "Starboard engine choked. No air: the induction is shut, and so is the way up to the bridge.",
		"Engines stopped. Main motors in hand.", "Grouped up.", "The bridge hatch is open! Water is pouring down the tower.", "Battery gas has exploded under the messes!"],
	"lookout": ["Aircraft! Bearing 090.", "Torpedo track, bearing 214!", "Mine! Floating, bearing 031.", "Ship in sight, bearing 278.", "Hit!", "She has turned away, trailing smoke!",
		"A raft with 4 men on it. One of them is waving.", "3 men aboard. Airmen, ours, and very cold.", "Wreckage and oil, bearing 155.",
		"The fishing boat has seen us. They are hauling in their nets in a hurry.", "The fishing boat has seen us. They are standing and looking at us.", "There's a squall coming over.",
		"Fog coming down.", "The fog is thinning.", "It's coming on to rain.", "It's coming on to snow.", "It's clearing.", "Smoke over the anchorage, bearing 042, and more of it than there was.", "Folboat away.", "Folboat back aboard. They have their soundings.", "Folboat back aboard. All three are back.", "Folboat back aboard. They could not get near it.",
		"A red flare low over the water, bearing 123.", "An explosion ashore, bearing 123.", "Folboat back aboard. She has 2 with her.", "Folboat back aboard. Nobody was there, and they would not stay.", "Shots ashore! Bearing 123.",
		"A flare ashore, bearing 123.", "A light ashore, bearing 123. It is flashing the letter R.", "Her sides are dropping! She has guns behind there!"],
}


func test_the_crew_have_words_for_their_reports() -> String:
	var bank := VoiceBank.shared()
	if bank == null:
		return ""  # Not fetched on this computer: see fetch_licensed.sh.
	var silent := []
	for who: String in SPOKEN:
		for text: String in SPOKEN[who]:
			var line := bank.speak(who, text)
			if line == null:
				silent.append("%s: %s" % [who, text])
			elif line.get_length() < 0.25 or line.get_length() > 9.0:
				silent.append("%s lasts %.1f s" % [text, line.get_length()])
	# Every ship, tube, room and piece of equipment there is.
	for id: String in SimData.ids("ships"):
		if bank.compose("lieutenant", "Contact A: %s, by the look of her." % SimData.ship(id).name).is_empty():
			silent.append(SimData.ship(id).name)
	for id: String in SimData.ids("boats"):
		var boat := SimData.boat(id)
		for c: Dictionary in boat.compartments:
			if bank.compose("engines", "%s: water coming in." % c.name).is_empty() or bank.compose("engines", "Fire out in the %s." % c.name.to_lower()).is_empty():
				silent.append(c.name)
		for e: Dictionary in boat.equipment:
			if bank.compose("engines", "%s out of action." % e.name).is_empty():
				silent.append(e.name)
		for t: Dictionary in boat.tubes:
			if bank.compose("torpedo", "%s fired." % t.name).is_empty():
				silent.append(t.name)
	for n in 360:
		if bank.compose("helm", "Course %03d, sir." % n).is_empty() or bank.compose("lookout", "Aircraft! Bearing %03d." % n).is_empty():
			silent.append("bearing %d" % n)
	for n in range(10, 450):
		if bank.compose("helm", "Depth %d feet, sir." % n).is_empty():
			silent.append("%d feet" % n)
	return ", ".join(silent)


func test_an_alarm_is_said_before_smaller_news() -> String:
	if VoiceBank.shared() == null:
		return ""
	var follow := CrewVoice.subtitles_follow
	CrewVoice.subtitles_follow = false  # The order matters here, not which of her wordings is said.
	var crew := CrewVoice.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(crew)
	crew.report({"type": "depth_reached", "severity": "info", "text": "Depth 100 feet, sir."}, false)
	crew.report({"type": "tube_ready", "severity": "info", "text": "No. 1 tube ready."}, false)
	crew._process(0.05)
	crew.report({"type": "torpedo_incoming", "severity": "alarm", "text": "Torpedo running, bearing 090!"}, false)
	crew.report({"type": "torpedo_incoming", "severity": "alarm", "text": "Torpedo running, bearing 090!"}, false)
	crew.report({"type": "ended", "severity": "notice", "text": "Nobody has words for this."}, false)
	crew._process(0.05)
	var said := crew.said.duplicate()
	var left := crew._queue.size()
	for i in 300:  # What was waiting goes stale.
		crew._clock += 0.05
	crew._process(0.05)
	var stale := crew._queue.size()
	crew.free()
	CrewVoice.subtitles_follow = follow
	var wanted: Array[String] = ["Depth 100 feet, sir.", "Torpedo running, bearing 090!"]
	return "" if said == wanted and left == 1 and stale == 0 else "said %s, %d waiting, then %d" % [said, left, stale]


## A template from crew_wordings.json with its gaps filled.
static func filled(template: String, figures: String, number: String, letter: String, named: String) -> String:
	return template.replace("{b}", figures).replace("{n}", number).replace("{c}", letter).replace("{x}", named)


func test_every_way_of_saying_a_report_has_a_voice() -> String:
	var bank := VoiceBank.shared()
	if bank == null:
		return ""
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CrewVoice.WORDINGS))
	var silent := []
	for who: String in all:
		for template: String in all[who] if all[who] is Dictionary else {}:
			var named := "Engine room"
			if who == "torpedo":
				named = "No. 4"
			elif who == "lieutenant":
				named = "Coaster, by the look of her"
			elif " engine " in template:
				named = "Port"
			elif "action" in template or "working" in template:
				named = "Steering gear"
			for form: String in [template] + all[who][template]:
				for figures: String in ["000", "359", "128", "246"]:
					var text := filled(form, figures, "3300" if who == "lieutenant" else ("12" if who == "hydrophone" else "65"), "D", named)
					if bank.compose(who, text).is_empty():
						silent.append("%s: %s" % [who, text])
						break
	for talk: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(CrewChatter.TALK)).talk:
		for line: Array in talk.lines:
			if bank.talk(line[0], line[1]) == null:
				silent.append("%s: %s" % [line[0], line[1]])
	for text: String in ["Course 278, sir.", "Depth 145 feet, sir."]:
		for piece: Array in bank._join(bank.index.helm, VoiceBank.words(text), ["~"]) + [[]]:
			if piece.is_empty() and bank._join(bank.index.helm, VoiceBank.words(text), ["~"]).is_empty():
				silent.append("whispered: " + text)
	return ", ".join(silent)


func test_a_report_is_worded_alike_for_everybody_and_keeps_its_facts() -> String:
	if VoiceBank.shared() == null:
		return ""
	var seen := {}
	for id in 60:
		var event := {"id": id, "type": "order_ack", "text": "Bearing 045. Range 4200 yards. Course about 310."}
		var said := CrewVoice.wording(event, false)
		if said != CrewVoice.wording(event.duplicate(), false):
			return "worded two ways"
		if "045" not in said or "4200" not in said or "310" not in said or said.find("045") > said.find("310"):
			return said
		seen[said] = true
		var fire := CrewVoice.wording({"id": id, "type": "fire_out", "text": "Fire out in the motor room."}, false)
		var leak := CrewVoice.wording({"id": id, "type": "leak_stopped", "text": "Motor room: leak stopped."}, false)
		if "motor room" not in fire.to_lower() or "motor room" not in leak.to_lower() or "in the Motor" in leak:
			return fire + " / " + leak
	return "" if seen.size() == 3 else "%d ways" % seen.size()


func test_talk_suits_the_moment_and_gives_way() -> String:
	if VoiceBank.shared() == null:
		return ""
	var crew := CrewVoice.new()
	var talk := CrewChatter.new()
	talk.crew = crew
	talk.acoustics = BoatAcoustics.new()
	talk.acoustics.listen_from(Vector3(0, 1.6, 0))
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(crew)
	root.add_child(talk)
	var heard: Array[String] = []
	talk.overheard.connect(func(_who: String, text: String) -> void: heard.append(text))
	var moods: Array[String] = [talk.mood()]
	talk._wait = 0.0
	talk._process(0.1)
	talk._process(1.0)
	var spoke := heard.size() == 1 and talk._mouth.playing
	talk.danger = 2
	moods.append(talk.mood())
	var hushed := not talk._mouth.playing
	talk.danger = -1
	moods.append(talk.mood())
	crew.report({"type": "depth_reached", "severity": "info", "text": "Depth 100 feet, sir."}, false)
	talk._wait = 0.0
	talk._process(0.1)
	var waited := heard.size() == 1
	crew.free()
	talk.free()
	var wanted: Array[String] = ["calm", "hunted", "after"]
	return "" if moods == wanted and spoke and hushed and waited else "%s, spoke %s, hushed %s, waited %s" % [moods, spoke, hushed, waited]


func test_a_damaged_boat_has_her_sounds() -> String:
	for id: String in ["step_water", "cough", "extinguisher", "lamp_switch", "paddle", "rifle_far", "shell_ashore", "explosion_ashore", "morse_key", "deck_gun", "deck_gun_below", "breech", "oerlikon_last", "vickers_last", "part_seats",
			"tube_drain", "tube_door_open", "tube_door_shut", "tackle_heave", "torpedo_slide", "torpedo_home", "spanner_turn", "small_tool", "breech_open", "shell_ram", "breech_shut", "drum_off", "drum_on"]:
		if not SoundTable.SOUNDS.has(id):
			return id
		for file: String in SoundTable.SOUNDS[id].files:
			if VoiceBank.shared() != null and SoundTable.stream(file) == null:  # Only where the licensed sounds are fetched.
				return "no file for " + file
	return ""


func test_a_long_signal_is_announced_by_its_sender() -> String:
	if VoiceBank.shared() == null:
		return ""
	var sender := CrewVoice.opening("Signal from Umber. A convoy was seen off the cape at dawn. Four ships.")
	if sender != "Signal from Umber.":
		return "announced as '%s'" % sender
	if CrewVoice.opening("Smoke over the anchorage. More of it.") != "":
		return "something that is no signal is cut short"
	for group: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/flotilla.json")).classes.values():
		for boat: String in group.names:
			if VoiceBank.shared().compose("hydrophone", "Signal from %s." % boat).is_empty():
				return "nobody can say %s" % boat
	return ""


## A burst starts with the trigger, ends on a whole round, and does not run on when the word that it ended is lost.
func test_the_light_gun_fires_in_whole_rounds() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var before := Net.snapshot
	var guns := GunSound.new(BoatAcoustics.new())
	tree.root.add_child(guns)
	var problems := []
	for weapon: String in ["vickers_k", "oerlikon_20mm"]:
		var rate := float(SimData.weapon(weapon).rate_per_min)
		Net.snapshot = {"weapons": {"guns": {"light": {"weapon": weapon, "firing": true}}}}
		guns.light_gun(true)
		var rounds: float = guns._air.stream.get_length() * rate / 60.0
		if absf(rounds - roundf(rounds)) > 0.02:
			problems.append("%s: %.3f rounds to a loop" % [weapon, rounds])
		if not guns._air.playing or not guns._hull.playing:
			problems.append(weapon + " is silent")
		guns.light_gun(false)
		if guns._stop_in > 60.0 / rate + 0.001:
			problems.append(weapon + " fires on after the trigger is let go")
		guns._process(0.2)
		if guns.is_firing() or guns._air.playing:
			problems.append(weapon + " does not stop")
		guns.light_gun(true)
		Net.snapshot.weapons.guns.light.firing = false
		for i in 12:
			guns._process(0.1)
		if guns.is_firing():
			problems.append(weapon + " runs on although the boat says she is not firing")
	Net.snapshot = before
	guns.free()
	return "; ".join(problems)


## Sisters on one bearing stay two voices, each with what marks her out, and a missing trait is an even beat.
func test_sisters_are_told_apart_on_the_headphones() -> String:
	var h := _phones()
	var sounds := []
	for t: String in ["even", "tick", "whine", "flutter"]:
		sounds.append(_sound("turbine", 0.8, 250.0).merged({"key": "E" + t, "trait": t}))
	sounds.append(_sound("steam_escort", 0.8, 200.0))
	_run(h, {"works": true, "sounds": sounds}, 2.0)
	sounds.reverse()  # The list may come in any order.
	var problems := []
	var swing := {}
	for i in 60:
		for v: Dictionary in _run(h, {"works": true, "sounds": sounds}, 0.05):
			var c: Dictionary = h._contacts.filter(func(x: Dictionary) -> bool: return x.key == v.key)[0]
			var loudest: float = c.layers[v.kind].values().map(func(p: AudioStreamPlayer) -> float: return p.volume_db).max()
			var seen: Vector2 = swing.get(v.key, Vector2(loudest, loudest))
			swing[v.key] = Vector2(minf(seen.x, loudest), maxf(seen.y, loudest))
	for v: Dictionary in h.voices():
		var want: Array = {"tick": ["turbine", "chipped"], "whine": ["turbine", "singing"]}.get(v.trait, [v.kind])
		if v.layers != want:
			problems.append("%s is made of %s" % [v.key, v.layers])
		var moves: float = swing[v.key].y - swing[v.key].x
		if (moves > 10.0) != (v.trait == "flutter"):
			problems.append("%s swells and fades by %.1f dB" % [v.key, moves])
	if h.voices().size() != 5:
		problems.append("%d voices for five ships" % h.voices().size())
	h.free()
	return "; ".join(problems)


func test_a_change_of_speed_is_heard_without_a_step() -> String:
	for kind: String in Hydrophone.VOICES:
		if Hydrophone.VOICES[kind].is_empty():
			continue
		var before := Hydrophone.blend_for(kind, 30.0)
		for rpm in range(31, 520):
			var now := Hydrophone.blend_for(kind, rpm)
			var power := 0.0
			for a: float in now:
				power += now[a] * now[a]
				if absf(now[a] - before.get(a, 0.0)) > 0.12:
					return "%s jumps at %d turns" % [kind, rpm]
			if absf(power - 1.0) > 0.001:
				return "%s is %.2f loud at %d turns" % [kind, power, rpm]
			before = now
	var h := _phones()
	var state := {"works": true, "sounds": [_sound("turbine", 0.8, 180.0)]}
	_run(h, state, 2.0)
	state.sounds[0].rpm = 330.0
	var after: float = _run(h, state, 1.0)[0].rpm
	h.free()
	return "" if after > 315.0 else "a second after she worked up to 330 turns she still beats at %.0f" % after


func test_the_sailors_work_at_a_tube_is_heard_and_a_players_is_left_to_him() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var boat := stub_boat()
	tree.root.add_child(boat)
	var where := BoatAcoustics.new()
	where.find_doors(boat)
	where.listen_from(where.middle("tube_space"))
	var work := TubeWork.new(where, boat)
	tree.root.add_child(work)
	var problems := []
	var db := {}
	var tube := {"id": 3, "state": "service", "stage": "draw", "hands": 0, "progress": 0.0}
	var others := {"id": 1, "state": "loaded", "progress": 1.0}
	for stage: String in ["draw", "check", "home"]:
		tube.stage = stage
		tube.hands = 0
		tube.progress += 0.1
		work.update([others, tube])
		tube.progress += 0.1
		work.update([others, tube])
		if work._work.size() != 1 or not work._work["3"].player.playing:
			problems.append(stage + " by the sailors is silent")
			continue
		db[stage] = work._work["3"].player.volume_db
		work._process(2.0)
		var players: Array = [work._work["3"].player, work._work["3"].over]
		tube.hands = 1
		tube.progress += 0.05
		work.update([tube])
		if work._work.has("3") != (stage == "check"):
			problems.append("%s with a player at it: %s" % [stage, work._work.keys()])
		tube.hands = 0
		tube.sailors = false
		work.update([tube])
		tube.erase("sailors")
		await tree.create_timer(0.15).timeout
		if players.any(func(p: Variant) -> bool: return is_instance_valid(p) and p.playing):
			problems.append(stage + " goes on with nobody at it")
	if db.get("draw", 0.0) - db.get("check", 0.0) < 12.0:
		problems.append("the check is as loud as the tackle: %s" % [db])
	tube = {"id": 3, "state": "loading", "stage": "haul", "hands": 1, "progress": 0.4}
	work.update([tube])
	tube.progress = 0.5
	work.update([tube])
	if work.hauling:
		problems.append("the sailors' hoist runs under a player's hands")
	tube.hands = 0
	tube.progress = 0.6
	work.update([tube])
	if not work.hauling:
		problems.append("the sailors haul in silence")
	work.free()
	boat.free()
	return "; ".join(problems)


func test_a_held_extinguisher_stops_with_the_hand() -> String:
	if SoundTable.path("extinguisher_loop") == "":
		return ""
	for i in 3:
		Audio.hold("extinguisher", 7, Vector3(0, 1, 0))
		Audio._hold_on(0.1)
	var problems := []
	if Audio._held.size() != 1 or not Audio._held[7].player.playing:
		problems.append("silent while held")
	Audio._hold_on(0.5)
	if not Audio._held.is_empty():
		problems.append("goes on after the hand has gone")
	Audio.hold("extinguisher", 8, Vector3.ZERO)
	Audio.let_go(8)
	Audio.let_go(8)
	if not Audio._held.is_empty():
		problems.append("does not stop at once")
	return "; ".join(problems)


func test_the_deck_gun_stands_in_the_open() -> String:
	var where := BoatAcoustics.new()
	var gun := where.room_at(where.bridge_at + Vector3(0.0, -1.8, -7.5))
	var tower := where.room_at(where.tower_at + Vector3.UP)
	return "" if gun == "bridge" and tower == "conning_tower" else "the gun is in %s, the tower in %s" % [gun, tower]
