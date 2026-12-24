extends SceneTree
## Renders stills of an interior. godot -s res://assets/boats/tools/shot_interior.gd -- scene.tscn out_dir WxH mode frames view[;view...]
## A view is name:px,py,pz:tx,ty,tz:fov. The prefix "up-" raises both periscopes, "up-s-" only the forward one.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var wh := a[2].split("x")
	var vp := SubViewport.new()
	vp.size = Vector2i(int(wh[0]), int(wh[1]))
	vp.use_taa = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.own_world_3d = true
	root.add_child(vp)
	var room: Node3D = load(a[0]).instantiate()
	vp.add_child(room)
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.far = 40.0
	vp.add_child(cam)
	cam.make_current()
	await process_frame
	var t := Time.get_ticks_msec()
	var gi := room.get_node_or_null("Bounce") as VoxelGI
	if gi and gi.data == null and not a[3].ends_with("-nogi"):
		gi.bake()
		print("baked ", Time.get_ticks_msec() - t, " ms")
	room.set_lighting(a[3].trim_suffix("-nogi"), true)
	for door: Node3D in room.find_children("*", "Node3D", true, false):  # stand every door open, and tube 1's
		if door.get_meta("kind", "") == "door" and (str(door.name).begins_with("Door_") or door.get_meta("control_id") == "tube_door_2"):
			door.rotate_object_local(door.get_meta("axis"), deg_to_rad(door.get_meta("max_deg")))
	if a.size() > 6:
		ResourceSaver.save(gi.data, a[6])
	for view in a[5].split(";"):
		var v := view.split(":")
		var up := v[0].begins_with("up-")
		room.set_periscope("search", 1.0 if up else 0.0, true)
		room.set_periscope("attack", 1.0 if up and not v[0].begins_with("up-s-") else 0.0, true)
		cam.position = _v(v[1])
		cam.look_at(_v(v[2]))
		cam.fov = float(v[3])
		t = Time.get_ticks_msec()
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in int(a[4]):
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(a[1].path_join(v[0] + ".png"))
		print(v[0], " ", Time.get_ticks_msec() - t, " ms")
	quit()


func _v(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])
