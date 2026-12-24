extends "res://world/tests/cost_worst.gd"
## How fast the game runs on a real graphics card, place by place, with the graphics card and the processor timed apart.
##   godot --path . --fullscreen res://tools/bench.tscn -- out=folder [preset=ultra] [places=menu,convoy,...] [seconds=4] [parts] [shots] [set=graphics/fog:high,...]
## Start it with --gpu-profile as well to have the drawing of each place divided into its steps.
## It changes settings, so it runs only when its user folder is not the player's own: set APPDATA (XDG_DATA_HOME on Linux) to a folder with "bench" in its name.

const WORST := ["menu", "convoy", "shore", "night", "room"]
const BOAT := ["port", "control_room", "engine_room", "stowage", "red", "bridge", "outside", "under", "periscope"]

var _seconds := 4.0
var _out := ""
var _preset := "ultra"
var _views: Array[RID] = []
var _picture := false


func _ready() -> void:
	var o := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")
		o[pair[0]] = pair[1] if pair.size() > 1 else ""
	if not "bench" in OS.get_user_data_dir().to_lower():
		push_error("Bench: give it a user folder of its own first")
		get_tree().quit(1)
		return
	_out = o.get("out", "")
	_seconds = float(o.get("seconds", "4"))
	_preset = o.get("preset", "ultra")
	_picture = o.has("shots")
	await get_tree().process_frame
	get_tree().current_scene = null                          # the game swaps the current scene
	Settings.set_value("graphics/automatic", false)
	Settings.set_value("graphics/preset", _preset)
	Settings.set_value("graphics/vsync", "off")
	Settings.set_value("graphics/frame_limit", 0)
	Settings.set_value("graphics/fov", 90.0)               # more in view, as the person this was first measured for plays
	for pair: String in String(o.get("set", "")).split(",", false):
		var kv := pair.split(":")
		var now: Variant = Settings.get_value(kv[0])
		Settings.set_value(kv[0], type_convert(kv[1], typeof(now)) if not now is bool else kv[1] == "true")
	var size := get_tree().root.size
	print("BENCH card=%s driver=%s screen=%s window=%s scale=%s preset=%s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), DisplayServer.screen_get_size(), size, Settings.render_scale(), _preset])
	print("BENCH place, part, fps, frame ms, 95% ms, 99% ms, worst ms, card ms, draw calls ms, scripts ms, physics ms, setup ms, triangles k, calls")
	var places: PackedStringArray = String(o.places).split(",") if o.has("places") else PackedStringArray(WORST + BOAT)
	for s in places:
		if s in WORST:
			await _one(s, o.has("parts"))
	var boat := Array(places).filter(func(s: String) -> bool: return s in BOAT)
	if not boat.is_empty():
		await _aboard(boat)
	print("BENCH done")
	get_tree().quit()


func _one(s: String, parts: bool) -> void:
	var w: Node
	if s == "menu":
		w = load("res://world/harbour.tscn").instantiate()
		add_child(w)
	else:
		w = await _open(s)
	_views = [get_viewport().get_viewport_rid()]
	await _run_for(2.5)
	await _measure(s, "")
	if parts:
		await _take_apart(_preset, s, w.sea if s == "menu" else w)
	w.queue_free()
	_damage = null
	for i in 5:
		await get_tree().process_frame


func _aboard(places: Array) -> void:
	Net.host_game(true)
	Game.start_patrol({"seed": 1, "scenario_id": "first_contact"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await _run_for(6.0)
	var film := UI.top()
	if film is PortScreen:
		if "port" in places:
			_views = [film.find_children("*", "SubViewport", true, false)[0].get_viewport_rid()]
			await _measure("port", "")
		film.on_back()
		await _run_for(1.5)
	places.erase("port")
	var player: LocalPlayer = get_tree().root.find_children("*", "LocalPlayer", true, false)[0]
	var stations: Node = get_tree().root.find_child("Stations", true, false)
	_views = [get_tree().root.get_viewport_rid(), Game.patrol.sea_view.get_viewport_rid()]
	var world: SimWorld = Net._world
	for s: String in places:
		match s:
			"control_room", "red":
				player.place(Transform3D(Basis.IDENTITY, Vector3(0.35, 0, 3.2)))
			"engine_room":
				player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, 17.5)))
			"stowage":
				player.place(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -22.0)))
			"bridge":
				player.place(Transform3D(Basis.IDENTITY, (stations._interior.find_child("Climb_bridge", true, false) as Node3D).global_position + Vector3.UP * 0.05))
			"under":
				world.boat.depth = 28.0
		if s == "red":
			Game.patrol.interior.set_lighting("red", true)
		if s in ["outside", "under"]:
			stations.outside.look()
			for part: Array in [["_yaw", 140.0], ["_pitch", 9.0], ["_distance", 90.0], ["_distance_now", 90.0]]:
				stations.outside.set(part[0], part[1])
		if s == "periscope":
			world.boat.depth = 9.0
			Net.send_command("periscope", {"raise": "search"})
			stations.outside.close()
			stations.periscope.look()
		await _run_for(8.0 if s in ["under", "periscope"] else 3.0)
		await _measure(s, "")
		if s == "outside" or s == "under":
			stations.outside.close()
	Game.go_to_menu()
	await _run_for(1.0)


func _run_for(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	for i in 3:
		await get_tree().process_frame
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _report(_q: String, s: String, part: String) -> void:
	await _run_for(0.7)
	await _measure(s, part)


func _measure(place: String, part: String) -> void:
	for view in _views:
		RenderingServer.viewport_set_measure_render_time(view, true)
	for i in 4:
		await get_tree().process_frame
	var ms := PackedFloat64Array()
	var sums := [0.0, 0.0, 0.0, 0.0, 0.0]
	var last := Time.get_ticks_usec()
	var end := last + int(_seconds * 1e6 * (1.0 if part == "" else 0.4))
	while last < end or ms.size() < 3:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		for view in _views:
			sums[0] += RenderingServer.viewport_get_measured_render_time_gpu(view)
			sums[1] += RenderingServer.viewport_get_measured_render_time_cpu(view)
		sums[2] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		sums[3] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		sums[4] += RenderingServer.get_frame_setup_time_cpu()
	var total := 0.0
	for t in ms: total += t
	var n := ms.size()
	ms.sort()
	print("BENCH %s, %s, %.1f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %d, %d" % [place, part, 1000.0 * n / total, total / n, ms[int(n * 0.95)], ms[int(n * 0.99)], ms[-1],
		sums[0] / n, sums[1] / n, sums[2] / n, sums[3] / n, sums[4] / n,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	if part == "":
		await _steps(place)
		if _picture and _out != "":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(_out.path_join("%s-%s.png" % [place, _preset]))


## The card's own clock at each step of one frame, when started with --gpu-profile.
func _steps(place: String) -> void:
	await RenderingServer.frame_post_draw
	RenderingServer.call_on_render_thread(func() -> void:
		var rd := RenderingServer.get_rendering_device()
		if rd == null or rd.get_captured_timestamps_count() < 3:
			return
		var by := {}
		for i in rd.get_captured_timestamps_count() - 1:
			var took := (rd.get_captured_timestamp_gpu_time(i + 1) - rd.get_captured_timestamp_gpu_time(i)) / 1e6
			var what := rd.get_captured_timestamp_name(i)
			by[what] = by.get(what, 0.0) + took
		var names := by.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
		for what: String in names.slice(0, 22):
			if by[what] >= 0.02:
				print("STEP %s, %s, %.2f" % [place, what, by[what]]))
	await get_tree().process_frame
