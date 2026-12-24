extends Node
## Finds stumbles in real play: a pretend player carries out an attack at the ship's own pace, and every frame that takes
## much longer than those around it is printed with what had just happened.
##   godot --path . --fullscreen res://tools/stutter.tscn -- --near [preset=ultra] [minutes=5] [long=25] [seed=1]

var _long := 25.0
var _last := 0
var _usual := 0.0
var _all := PackedFloat32Array()
var _news: Array[String] = []      # what happened lately, newest last
var _pipelines := 0


func _ready() -> void:
	set_process(false)
	var o := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")
		o[pair[0]] = pair[1] if pair.size() > 1 else ""
	if not "bench" in OS.get_user_data_dir().to_lower():
		push_error("Stutter: give it a user folder of its own first")
		get_tree().quit(1)
		return
	_long = float(o.get("long", "25"))
	await get_tree().process_frame
	get_tree().current_scene = null
	Settings.set_value("graphics/automatic", false)
	Settings.set_value("graphics/preset", o.get("preset", "ultra"))
	print("STUTTER card=%s window=%s preset=%s" % [RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), Settings.get_value("graphics/preset")])
	Net.host_game(true)
	Game.start_patrol({"seed": int(o.get("seed", "1")), "scenario_id": "first_contact"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	Net.sim_event.connect(func(e: Dictionary) -> void: _note("event " + str(e.get("type"))))
	var player: Node = load("res://player/rehearsal.gd").new()
	player.haste = false
	player.step.connect(_note)
	get_tree().root.add_child(player)
	_last = Time.get_ticks_usec()
	set_process(true)
	player.play()
	await get_tree().create_timer(float(o.get("minutes", "5")) * 60.0).timeout
	_sum_up()
	get_tree().quit()


func _note(what: String) -> void:
	_news.append("%.1f s: %s" % [Time.get_ticks_msec() / 1000.0, what.left(60)])
	if _news.size() > 3:
		_news.pop_front()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_all.append(ms)
	var made := 0
	for kind: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		made += RenderingServer.get_rendering_info(kind)
	if ms > _long and _all.size() > 60:
		print("STUMBLE at %.1f s, %.1f ms (usual %.1f), scripts %.1f, physics %.1f, nodes %d, new pipelines %d, after: %s" % [now / 1e6, ms, _usual,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			get_tree().get_node_count(), made - _pipelines, " | ".join(_news)])
	_pipelines = made
	_usual = lerpf(_usual, ms, 0.05)


func _sum_up() -> void:
	set_process(false)
	var sorted := _all.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	var late := 0
	for ms in sorted:
		total += ms
		late += int(ms > 16.7)
	print("STUTTER frames %d, mean %.2f ms, half %.2f, 95%% %.2f, 99%% %.2f, 99.9%% %.2f, worst %.2f, over 16.7 ms: %d (%.2f%%)" % [n, total / n,
		sorted[n / 2], sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[int(n * 0.999)], sorted[-1], late, 100.0 * late / n])
