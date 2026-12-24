extends Node
## Pictures from the real, assembled game: starts a patrol alone and puts the boat where each shot wants her.
## args: shots.json out_dir
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	await get_tree().process_frame
	# The game swaps the current scene, so step out of its way.
	get_tree().current_scene = null
	Net.host_game(true)
	Game.start_patrol({"seed": 5, "scenario_id": "first_contact"})
	print("loading ", Time.get_ticks_msec())
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	print("patrol ", Time.get_ticks_msec())
	var press := InputEventAction.new()
	press.action = "outside_view"
	press.pressed = true
	Input.parse_input_event(press)
	var stations: Node = get_tree().root.find_child("Stations", true, false)
	for s: Dictionary in shots:
		var w: SimWorld = Net._world
		if s.has("clock_h"):
			w.clock.start_unix += int(float(s.clock_h) * 3600.0)
		var b: Dictionary = s.boat
		for k: String in b:
			w.boat.set(k, b[k])
		var view: Node = stations.outside
		view._yaw = s.yaw
		view._pitch = s.pitch
		view._distance = s.distance
		view._distance_now = s.distance
		await get_tree().create_timer(float(s.get("wait", 6.0))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1].path_join(s.name + ".png"))
		print("real ", s.name, " depth ", w.boat.depth, " bed ", w.terrain.depth_m(w.boat.x, w.boat.y))
	get_tree().quit()
