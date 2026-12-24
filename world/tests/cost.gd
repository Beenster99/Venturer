extends Node
## What each part of the sea costs to draw. Prints milliseconds of graphics time; with software drawing only the shares mean anything.
## godot --path . --resolution 640x360 res://world/tests/cost.tscn

var _w: SeaWorld


func _ready() -> void:
	_w = load("res://world/sea_world.tscn").instantiate()
	add_child(_w)
	var ship := {"heading_deg": 100.0, "speed_kn": 12.0, "seen": true, "smoke": 0.6, "y_m": 900.0}
	_w.apply_scene({"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.2, "speed_kn": 3.0}, "torpedoes": [], "charges": [],
		"ships": [ship.merged({"id": "a", "ship_id": "ankara", "x_m": -100.0}), ship.merged({"id": "b", "ship_id": "orsa", "x_m": 130.0})],
		"environment": {"visibility_m": 15000.0, "sea_state": 3.0, "wind_kn": 14.0, "cloud": 0.45, "weather": "fair"}, "sun_elevation_deg": 25.0, "sun_azimuth_deg": 220.0})
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_w.set_view("eye")
	_w.set_eye(0.0, 1.0, 1.5, 30.0)
	await _report("everything")
	var steps: Variant = _w.sky._sky_mat.get_shader_parameter("cloud_steps")
	_w.sky._sky_mat.set_shader_parameter("cloud_steps", 1)
	await _report("clouds one step")
	_w.sky._sky_mat.set_shader_parameter("cloud_steps", steps)
	for v: Node3D in _w._ships.values():
		v.hide()
	await _report("no ships")
	_w.ocean.visible = false
	await _report("and no water")
	_w.process_mode = Node.PROCESS_MODE_DISABLED
	await _report("and nothing moving")
	get_tree().quit()


func _report(what: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var gpu := 0.0
	for i in 4:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 4.0
	print("COST %-20s frame %6.0f ms, drawing %6.0f ms, triangles %d, draw calls %d" % [what, (Time.get_ticks_usec() - start) / 4000.0, gpu,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
