extends Node
## Lead's tool: how much each part of the patrol adds to a frame, by turning parts off one at a time.
## tools/frame_cost.sh prints graphics-card milliseconds. On software Vulkan only the shares mean anything.

func _ready() -> void:
	await get_tree().process_frame
	reparent(get_tree().root)
	Net.host_game(true)
	Game.start_patrol({"seed": 1, "scenario_id": "first_contact"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	print("COST loaded at %.1f s" % (Time.get_ticks_msec() / 1000.0))
	var view := get_viewport()
	var patrol := get_tree().root.find_child("Interior", true, false).get_parent()
	var env: Environment = view.get_camera_3d().environment if view.get_camera_3d() else null
	if env == null:
		env = view.find_world_3d().environment
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	RenderingServer.viewport_set_measure_render_time(patrol.sea_view.get_viewport_rid(), true)
	await _report("everything", patrol)
	print("COST sea view mode %d, size %s; draw calls %d, triangles %d" % [patrol.sea_view.render_target_update_mode, patrol.sea_view.size,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	patrol.sea.process_mode = Node.PROCESS_MODE_DISABLED
	await _report("sea not updating", patrol)
	for mesh: GeometryInstance3D in patrol.crew.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await _report("crew cast no shadow", patrol)
	for mesh: GeometryInstance3D in patrol.find_children("*", "GeometryInstance3D", true, false):
		if mesh.gi_mode != GeometryInstance3D.GI_MODE_STATIC:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await _report("only fixed shadows", patrol)
	patrol.crew.visible = false
	await _report("and no crew", patrol)
	for light: Light3D in patrol.find_children("*", "Light3D", true, false):
		light.shadow_enabled = false
	await _report("and no lamp shadows", patrol)
	for gi: VoxelGI in patrol.find_children("*", "VoxelGI", true, false):
		gi.visible = false
	await _report("and no VoxelGI", patrol)
	if env:
		env.volumetric_fog_enabled = false
		await _report("and no fog", patrol)
		env.ssr_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		await _report("and no screen effects", patrol)
	get_tree().quit()


func _report(what: String, patrol: Node) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_msec()
	for i in 2:
		await RenderingServer.frame_post_draw
	print("COST %-22s frame %6d ms, room %6.0f, sea %6.0f" % [what, (Time.get_ticks_msec() - start) / 2,
		RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
		RenderingServer.viewport_get_measured_render_time_gpu(patrol.sea_view.get_viewport_rid())])
