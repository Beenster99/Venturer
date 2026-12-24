extends Node
## What the outside costs to draw: the graphics time of a few views, at each quality. On software Vulkan only the ratios mean anything.
## godot --path . res://world/tests/cost_views.tscn -- shots.json low medium high
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for q: String in args.slice(1):
		get_node("/root/Settings").call("set_value", "graphics/water", q)
		for s: Dictionary in shots:
			var w: SeaWorld = load("res://world/sea_world.tscn").instantiate()
			add_child(w)
			w.set_eye(s.eye.b, s.eye.e, s.eye.h, s.eye.fov)
			w.apply_scene(s.scene)
			w.sky.refresh()
			if s.has("outside"):
				w.set_view("outside")
				w.set_outside(s.outside.yaw, s.outside.pitch, s.outside.distance)
			w._process(0.01)
			w.bed.finish(w.camera.position)
			for i in 6:
				await RenderingServer.frame_post_draw
			var sum := 0.0
			for i in 4:
				await RenderingServer.frame_post_draw
				sum += RenderingServer.viewport_get_measured_render_time_gpu(view)
			print("COST %-7s %-18s %7.0f ms, triangles %d" % [q, s.name, sum / 4.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			w.free()
	get_tree().quit()
