extends Node
## Walks the listener through a boat, bare or real, and records it, to check each compartment and the doors.
##   godot --headless res://audio/tests/demo_walk.tscn -- <out.wav> [s_class|t_class|u_class|v_class]

const Stub := preload("res://audio/tests/test_audio.gd")
const STOPS := ["bridge", "conning_tower", "control_room", "wardroom", "messes", "stowage", "tube_space", "control_room", "engine_room", "motor_room", "after_ends"]
const STAY_S := 4.0


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	var args := OS.get_cmdline_user_args()
	var boat: Node3D
	if args.size() > 1:
		boat = (load("res://assets/boats/%s/interior.tscn" % args[1]) as PackedScene).instantiate()
		for door: Node in boat.find_children("Door_*", "Node3D", true, false):
			door.set_script(load("res://stations/door_leaf.gd"))
			door.set("openness", 1.0)
	else:
		boat = Stub.stub_boat()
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
			var at := where.middle(STOPS[i])
			camera.position = Vector3(0, at.y + 0.8, at.z)
			marks.append(STOPS[i])
		else:  # Back in the control room: engine room door shut, then a fire behind it.
			camera.position = where.along("control_room", 0.8, 0.0, 1.6)
			boat.find_child("Door_control_room_engine_room", true, false).openness = 0.0
			if i > STOPS.size():
				Net.snapshot.damage = {"compartments": [{"id": "control_room", "fire": 0.8, "water": 0.0, "leak_tps": 0.0}]}
			marks.append(["door shut", "fire"][i - STOPS.size()])
		for tick in int(STAY_S * 10.0):
			Net.snapshot_changed.emit()
			await get_tree().create_timer(0.1).timeout
	record.set_recording_active(false)
	record.get_recording().save_to_wav(args[0])
	print("RECORDED ", marks)
	get_tree().quit()
