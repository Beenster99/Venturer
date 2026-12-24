extends Node
## Watches one aircraft attack in the assembled game, from the outside view. args: out_dir
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	await get_tree().process_frame
	get_tree().current_scene = null
	Net.host_game(true)
	Game.start_patrol({"seed": 5, "scenario_id": "off_norway"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var press := InputEventAction.new()
	press.action = "outside_view"
	press.pressed = true
	Input.parse_input_event(press)
	var view: Node = get_tree().root.find_child("Stations", true, false).outside
	var w: SimWorld = Net._world
	print("height sun ", w.environment.sun_elevation_deg, " weather ", w.environment.weather, " daylight ", w.environment.daylight)
	w.environment.weather = "fair"
	w.environment.cloud = 0.4
	w.environment.visibility_m = 14000.0
	w.air.planes.append({"id": "aircraft 1", "type": "he115", "x": w.boat.x + 300.0, "y": w.boat.y + 1100.0, "height": 120.0, "heading": 195.0, "speed": 115.0,
		"state": "attack", "goal_x": w.boat.x, "goal_y": w.boat.y, "saw_s": w.clock.time_s(), "seen_s": w.clock.time_s(), "told": false, "bombs": 2, "until_s": 0.0})
	var last := -10.0
	var began := w.clock.time_s()
	for i in 1500:
		await RenderingServer.frame_post_draw
		var t := w.clock.time_s() - began
		if w.air.planes.is_empty() or t > 48.0:
			break
		var p: Dictionary = w.air.planes[0]
		p.seen_s = w.clock.time_s()
		# She stays up and is caught; the camera keeps the aircraft behind her.
		w.boat.depth = 4.5
		w.boat.main_ballast = 0.0
		if t < 18.0:
			view._yaw = w.bearing_to_point(p.x, p.y) + 165.0
		view._yaw_now = view._yaw
		view._pitch = 3.0
		view._distance = 85.0
		view._distance_now = 85.0
		if t - last < 1.5:
			continue
		last = t
		get_viewport().get_texture().get_image().save_png(out.path_join("air_%02d.png" % int(t)))
		var sea: SeaWorld = null
		for n in get_tree().root.find_children("*", "SeaWorld", true, false):
			sea = n
		print("t %.1f %s range %.0f height %.0f charges %s depth %.1f hull %.2f drawn %s" % [t, p.state, w.distance_to_point(p.x, p.y), p.height,
			w.ordnance.charges.map(func(c: Variant) -> float: return snappedf(c.depth, 0.1)), w.boat.depth, w.boat.hull, sea._planes.keys() if sea else null])
	get_tree().quit()
