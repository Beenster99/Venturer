extends Node
## Takes pictures of the sea in many weathers, for checking by eye. Not part of the game.
## godot --path . res://world/tests/look.tscn -- shots.json out_dir

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var w: SeaWorld
	for s: Dictionary in shots:
		# A new sea for each picture, so nothing is left over from the last one.
		if w:
			w.free()
		if s.has("quality"):
			get_node("/root/Settings").call("set_value", "graphics/water", s.quality)
		w = load("res://world/sea_world.tscn").instantiate()
		add_child(w)
		w.sky.state.merge(s.get("sky", {}), true)
		w._apply_sea(s.get("sea", {}))
		w.sky.refresh()
		var e: Dictionary = s.eye
		w.set_eye(e.b, e.get("e", 0.0), e.h, e.get("fov", 40.0))
		if s.has("scene"):
			w.call("apply_scene", s.scene)
			w.sky.refresh()
		w.set_view("eye")
		if s.has("coast"):
			w.set_coast(CoastShape.new(s.coast, 7))
			if s.has("scene"):
				w.apply_scene(s.scene)      # lights and huts stand on the land
		for ev: Dictionary in s.get("events", []):
			w.call("play_event", ev)
		if s.has("bridge"):
			var b: Dictionary = s.bridge
			w.set_view("bridge")
			w.apply_scene(s.scene)
			if w._boat and s.get("fine", true):
				w._boat.fit_bridge(load("res://assets/boats/%s/bridge.tscn" % w._boat.model.ship_id).instantiate())
			if s.has("gun"):
				var crew := GunCrew.of(w._boat.inside)
				crew.step(0.1, {"boat": s.scene.boat, "weapons": {"gun": {"manned": true, "ready": true}}})
				crew.fired(s.gun)
				for i in 60:
					crew.step(0.1, {"boat": s.scene.boat, "weapons": {"gun": {"manned": true, "ready": true}}})
			w.set_bridge(Transform3D(Basis.from_euler(Vector3(deg_to_rad(b.pitch), -deg_to_rad(b.yaw), 0)), BoatView.BRIDGE_DECK[s.get("scene", {}).get("boat", {}).get("class_id", "t_class")] + Vector3(b.get("x", 0.0), b.get("y", 1.62), b.get("z", -0.6))), b.get("fov", 70.0))
		if s.has("outside"):
			w.set_view("outside")
			w.set_outside(s.outside.yaw, s.outside.pitch, s.outside.distance)
		if s.has("floor"):
			# A diver's view: so many metres above the bottom at a place beside the boat.
			var f: Dictionary = s.floor
			w._process(0.01)
			w.set_view("free")
			w.camera.fov = 65.0
			w.camera.position = Vector3(f.get("x", 0.0), 0, f.get("z", 0.0))
			w.camera.position.y = w.bed.height_at(Vector2(w.camera.position.x, w.camera.position.z)) + f.up
			w.camera.rotation = Vector3(deg_to_rad(f.pitch), -deg_to_rad(f.yaw), 0)
			w.sky.eye_depth = -w.camera.position.y
		# Runs the boat along for a while first, so she has a wake behind her.
		for i in int(s.get("run", 0)):
			var b: Dictionary = s.scene.boat
			b.x_m += sin(deg_to_rad(b.heading_deg)) * b.speed_kn * 0.5144 * 0.5
			b.y_m += cos(deg_to_rad(b.heading_deg)) * b.speed_kn * 0.5144 * 0.5
			w.apply_scene(s.scene)
			w._process(0.5)
		# Torpedoes run on, leaving their tracks.
		for i in int(s.get("torp", 0)) * 4:
			for t: Dictionary in s.scene.torpedoes:
				t.x_m += sin(deg_to_rad(t.heading_deg)) * 23.0 * 0.25
				t.y_m += cos(deg_to_rad(t.heading_deg)) * 23.0 * 0.25
			w.apply_scene(s.scene)
			w._process(0.25)
		w._process(0.01)
		for ev: Dictionary in s.get("events", []):
			w.call("play_event", ev)
		w.bed.finish(w.camera.position)
		w.ocean.time = s.get("t", 100.0)
		if s.has("aim"):      # {part, train, up, sight}: a gun laid by hand, seen through its sight if that gives a field of view
			var gun: Node3D = w._boat.model.parts[s.aim.part]
			gun.rotation.y = -deg_to_rad(s.aim.train)
			(gun.get_node("elevate") as Node3D).rotation.x = deg_to_rad(s.aim.up)
			if s.aim.has("sight"):
				w.set_bridge(w.on_deck().global_transform.affine_inverse() * (gun.get_node("elevate/eye") as Node3D).global_transform, s.aim.sight)
		Engine.time_scale = s.get("rush", 1.0)
		for i in int(s.get("frames", 12)):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1].path_join(s.name + ".png"))
		if s.get("pano", false):
			RenderingServer.call_on_render_thread(func() -> void:
				var rd := RenderingServer.get_rendering_device()
				var im := Image.create_from_data(1024, 512, false, Image.FORMAT_RGBAH, rd.texture_get_data(w.sky._res.pano, 0).slice(0, 1024 * 512 * 8))
				im.convert(Image.FORMAT_RGBAF)
				for y in 512:
					for x in 1024:
						im.set_pixel(x, y, (im.get_pixel(x, y) * w.sky.exposure).linear_to_srgb())
				im.flip_y()
				im.save_png(args[1].path_join("pano.png")))
			await get_tree().create_timer(1.0).timeout
		print("shot ", s.name, " exposure ", snappedf(w.sky.exposure, 0.01), " haze ", w.sky.haze_col, " fps ", Engine.get_frames_per_second())
	get_tree().quit()
