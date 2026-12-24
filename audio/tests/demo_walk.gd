extends Node
## Walks the listener through a bare boat and records it, to check each compartment and the doors.
##   godot --headless res://audio/tests/demo_walk.tscn -- <out.wav>

const Stub := preload("res://audio/tests/test_audio.gd")
const STOPS := [["bridge", 7.0], ["conning_tower", 3.5], ["control_room", 1.6], ["wardroom", 1.6], ["messes", 1.6], ["stowage", 1.6], ["tube_space", 1.6], ["control_room", 1.6], ["engine_room", 1.6], ["motor_room", 1.6], ["after_ends", 1.6]]
const STAY_S := 5.0


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	var boat := Stub.stub_boat()
	boat.name = "Interior"
	add_child(boat)
	Net.snapshot = {
		"boat": {"speed_kn": 10.0, "rpm": 240.0, "propulsion": "diesel_charge", "surfaced": true, "depth_m": 4.5, "heading_deg": 0.0, "telegraph": "half", "alive": true},
		"systems": {"charging": true, "main_ballast": 0.0}, "environment": {"sea_state": 4, "wind_kn": 22.0, "weather": "clear"},
		"weapons": {"tubes": [{"id": "1", "state": "loading"}]}, "damage": {"compartments": []}, "contacts": [],
	}
	var sound := (load("res://audio/boat_sound.tscn") as PackedScene).instantiate()
	add_child(sound)
	var where: BoatAcoustics = sound._acoustics
	var record := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, record)
	record.set_recording_active(true)
	var marks: Array = []
	for i in STOPS.size() + 2:
		if i < STOPS.size():
			var at := where.middle(STOPS[i][0])
			camera.position = Vector3(0, STOPS[i][1], at.z)
			marks.append(STOPS[i][0])
		else:  # Back in the control room: engine room door shut, then a fire behind it.
			camera.position = Vector3(0, 1.6, 6.0)
			boat.get_node("Door_control_room_engine_room").openness = 0.0
			if i > STOPS.size():
				Net.snapshot.damage = {"compartments": [{"id": "control_room", "fire": 0.8, "water": 0.0, "leak_tps": 0.0}]}
			marks.append(["door shut", "fire"][i - STOPS.size()])
		for tick in int(STAY_S * 10.0):
			Net.snapshot_changed.emit()
			await get_tree().create_timer(0.1).timeout
	record.set_recording_active(false)
	record.get_recording().save_to_wav(OS.get_cmdline_user_args()[0])
	print("RECORDED ", marks)
	get_tree().quit()
