extends Node
## Close pictures of one ship on the sea. args: scene out_prefix then "bearing,distance,height,fov,aim_height" for each shot.
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var w: SeaWorld = load("res://world/sea_world.tscn").instantiate()
	add_child(w)
	w.sky.state.merge({"sun_elevation_deg": 24.0, "sun_azimuth_deg": 215.0, "cloud": 0.35}, true)
	w._apply_sea({"sea_state": 1.5, "wind_kn": 9})
	var ship: Node3D = load(a[0]).instantiate()
	w.add_child(ship)
	w.set_process(false)
	if OS.has_environment("LIT") and ship is ShipModel:      # LIT=1 shows her by night with her lamps burning
		(ship as ShipModel).light_up(1.0)
		w.sky.state.merge({"sun_elevation_deg": -24.0, "sun_azimuth_deg": 330.0}, true)
	for i in range(2, a.size()):
		var p := a[i].split_floats(",")
		var b := deg_to_rad(p[0])
		w.camera.position = Vector3(sin(b) * p[1], p[2], -cos(b) * p[1])
		w.camera.fov = p[3]
		w.camera.look_at(Vector3(0, p[4], p[5] if p.size() > 5 else 0.0))
		w.sky.refresh()
		for f in 4:
			w.sky.step(0.03)
			w.ocean.step(0.03, 0.0, 0.0, w.camera)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s%d.png" % [a[1], i - 2])
	get_tree().quit()
