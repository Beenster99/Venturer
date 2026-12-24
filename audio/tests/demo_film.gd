extends Node
## Records a harbour film over a boat that is already running.
##   godot --headless res://audio/tests/demo_film.tscn -- <malta|lerwick> <out|home> <skip after s, 0 = whole> <out.wav>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	add_child(Camera3D.new())
	Net.snapshot = {"boat": {"speed_kn": 8.0, "rpm": 200.0, "propulsion": "diesel", "surfaced": true, "depth_m": 4.5, "alive": true}, "systems": {}, "environment": {"sea_state": 2, "wind_kn": 8.0}}
	add_child((load("res://audio/boat_sound.tscn") as PackedScene).instantiate())
	Audio._on_state(&"PATROL", &"LOADING")
	var record := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, record)
	record.set_recording_active(true)
	var home := args[1] == "home"
	if home:
		Audio.cue("success")
	var skip := float(args[2])
	Audio.film(args[0], home, 27.0)
	for i in int((skip if skip > 0.0 else 27.0) * 10.0) + 80:
		if i == int((skip if skip > 0.0 else 27.0) * 10.0):
			Audio.film_over()
		Net.snapshot_changed.emit()
		await get_tree().create_timer(0.1).timeout
	record.get_recording().save_to_wav(args[3])
	print("RECORDED ", args)
	get_tree().quit()
