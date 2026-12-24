extends Node
## Does the weather change without a jump? Plays a patrol from fair to a squall, then fog, then clear, in two minutes, and compares each picture
## with the one before. Prints the largest step in brightness of any of 16x9 fields, and saves a strip of pictures. args: out_prefix
const STEP := 0.25     # the sea takes its reflections from a sky redrawn every eight frames, so steps of two seconds are the test, not the game
const FRAMES := 480

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var w: SeaWorld = load("res://world/sea_world.tscn").instantiate()
	add_child(w)
	w.set_process(false)
	var last: Image
	var worst: Array = []
	for i in FRAMES:
		var t := i * STEP
		var e := {"weather": "fair", "cloud": 0.3, "visibility_m": 24000.0, "sea_state": 2.0, "wind_kn": 10.0, "wind_deg": 300.0, "moon": 0.3, "latitude": 36.0}
		if t > 10.0:
			e.merge({"weather": "squall", "cloud": 0.9, "visibility_m": 5000.0, "sea_state": 4.0, "wind_kn": 28.0, "wind_deg": 340.0}, true)
		if t > 50.0:
			e.merge({"weather": "fog", "cloud": 0.7, "visibility_m": 800.0, "sea_state": 1.0, "wind_kn": 4.0}, true)
		if t > 85.0:
			e.merge({"weather": "fair", "cloud": 0.2, "visibility_m": 26000.0, "sea_state": 1.5, "wind_kn": 8.0}, true)
		w._since = STEP
		w.apply_scene({"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.2, "speed_kn": 0.0}, "ships": [], "environment": e, "sun_elevation_deg": 34.0 - t * 0.01, "sun_azimuth_deg": 200.0})
		w._process(STEP)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		if i % 40 == 0:
			im.save_png("%s%02d.png" % [out, i / 40])
		im.convert(Image.FORMAT_RGBF)
		im.resize(16, 9, Image.INTERPOLATE_LANCZOS)
		if last and i > 8:
			var most := 0.0
			for y in 9:
				for x in 16:
					most = maxf(most, absf(im.get_pixel(x, y).get_luminance() - last.get_pixel(x, y).get_luminance()))
			worst.append([snappedf(most, 0.001), t])
		last = im
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("largest steps (brightness 0..1, at second): ", worst.slice(0, 10), "  middle: ", worst[worst.size() / 2][0])
	get_tree().quit()
