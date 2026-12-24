extends Node
## Plays the crew's reports in the T-class, heard from three places, and records them.
##   godot --headless res://audio/tests/demo_voices.tscn -- <out.wav> [nocrew | varied]

const LINES := [
	["contact_new", "notice", "Propellers heard, bearing 046."], ["heading_reached", "info", "Course 238, sir."], ["depth_reached", "info", "Depth 98 feet, sir."],
	["order_ack", "info", "Bearing 046. Range 4200 yards. Course about 310."], ["tube_ready", "info", "No. 1 tube ready."],
	["torpedo_incoming", "alarm", "Torpedo running, bearing 159!"], ["leak", "alarm", "Engine room: water coming in."], ["contact_regained", "notice", "Contact B again, bearing 270."],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var camera := Camera3D.new()
	add_child(camera)
	var boat: Node3D = (load("res://assets/boats/t_class/interior.tscn") as PackedScene).instantiate()
	boat.name = "Interior"
	for door: Node in boat.find_children("Door_*", "Node3D", true, false):
		door.set_script(load("res://stations/door_leaf.gd"))
	add_child(boat)
	Net.snapshot = {
		"boat": {"speed_kn": 4.0, "rpm": 140.0, "propulsion": "motor", "surfaced": false, "depth_m": 30.0, "heading_deg": 0.0, "telegraph": "half", "alive": true},
		"systems": {"main_ballast": 1.0}, "environment": {"sea_state": 2, "wind_kn": 8.0, "weather": "clear"},
		"weapons": {"tubes": []}, "damage": {"compartments": []}, "contacts": [],
	}
	var sound := (load("res://audio/boat_sound.tscn") as PackedScene).instantiate()
	add_child(sound)
	var record := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, record)
	var where: BoatAcoustics = sound._acoustics
	for i in 30:
		Net.snapshot_changed.emit()
		await get_tree().create_timer(0.1).timeout
	record.set_recording_active(true)
	if args.size() > 1 and args[1] == "varied":
		await _varied(sound, where, camera)
	else:
		await _plain(sound, where, camera, args.size() < 2)
	record.set_recording_active(false)
	record.get_recording().save_to_wav(args[0])
	get_tree().quit()


func _plain(sound: Node, where: BoatAcoustics, camera: Camera3D, crew: bool) -> void:
	for place: Vector3 in [where.middle("control_room") + Vector3.UP * 0.8, where.middle("engine_room") + Vector3.UP * 0.8]:
		camera.position = place
		await get_tree().create_timer(1.0).timeout
		for l: Array in LINES:
			sound._crew._last.clear()
			if crew:
				Net.sim_event.emit({"type": l[0], "severity": l[1], "text": l[2], "bearing_deg": null})
			await get_tree().create_timer(3.4).timeout
			print("%s over %s" % [l[2], sound._crew._mouth.bus])


## The same reports in other words, then hunted, then what the men say among themselves.
func _varied(sound: Node, where: BoatAcoustics, camera: Camera3D) -> void:
	CrewVoice.subtitles_follow = true
	Audio.overheard.connect(func(who: String, text: String) -> void: print("  %s: %s" % [who, text]))
	camera.position = where.middle("control_room") + Vector3.UP * 0.8
	var id := 100
	for hunted: bool in [false, true]:
		if hunted:
			Net.snapshot.threat = {"level": "hunted"}
			Net.snapshot_changed.emit()
		for l: Array in [LINES[0], LINES[1], LINES[2], LINES[7], LINES[4]]:
			id += 1
			sound._crew._last.clear()
			Net.sim_event.emit({"id": id, "type": l[0], "severity": l[1], "text": l[2]})
			await get_tree().create_timer(0.1).timeout
			while sound._crew.busy():
				await get_tree().create_timer(0.1).timeout
			print("%s | %s" % [l[2], sound._crew.said[-1]])
	for scene: Array in [["control_room", 1, "shock"], ["control_room", 1, "hunted"], ["messes", 1, "hunted"], ["messes", 0, "after"], ["messes", 0, "calm"], ["engine_room", 0, "calm"], ["stowage", 0, "calm"]]:
		camera.position = where.middle(scene[0]) + Vector3.UP * 0.8
		await get_tree().create_timer(0.5).timeout
		sound._chatter._begin(scene[2])
		while not sound._chatter._lines.is_empty() or sound._chatter._mouth.playing:
			await get_tree().create_timer(0.2).timeout
