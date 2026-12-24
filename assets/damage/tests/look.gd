extends Node
## Pictures of damage. args: folder boat list.json    each entry: {name, eye [x,y,z], at [x,y,z], fov, light, rooms {id: {water, leak_tps, fire, smoke, power}}, pitch, roll, shut [doors], frames, blow}
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var boat: Node3D = load("res://assets/boats/%s/interior.tscn" % a[1]).instantiate()
	add_child(boat)
	var cam := Camera3D.new()
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(a[2])):
		boat.set_lighting(s.get("light", "white"), true)
		for d: Node3D in boat.find_children("Door_*", "Node3D", true, false):
			if d.has_meta("max_deg"):
				if not d.has_meta("home"):
					d.set_meta("home", d.basis)
				d.basis = d.get_meta("home")
				if not s.get("shut", []).any(func(n: String) -> bool: return String(d.name).begins_with(n)) and not "conning_tower" in d.name:
					d.rotate_object_local(d.get_meta("axis"), deg_to_rad(d.get_meta("max_deg")))
		cam.position = Vector3(s.eye[0], s.eye[1], s.eye[2])
		cam.look_at(Vector3(s.at[0], s.at[1], s.at[2]))
		cam.fov = s.get("fov", 75.0)
		var view: DamageView = load("res://assets/damage/damage_view.tscn").instantiate()
		add_child(view)
		view.setup(boat)
		var list: Array = []
		for id: String in s.rooms:
			list.append((s.rooms[id] as Dictionary).merged({"id": id}))
		view.show_damage({"compartments": list, "doors": {}}, {"pitch_deg": s.get("pitch", 0.0), "roll_deg": s.get("roll", 0.0)}, true)
		var t := Time.get_ticks_msec()
		for i in int(s.get("frames", 24)):
			if s.has("blow") and i == int(s.get("frames", 24)) - int(s.get("after", 5)):
				view.blow(s.blow)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], s.name])
		print("shot %s %d ms a frame" % [s.name, (Time.get_ticks_msec() - t) / int(s.get("frames", 24))])
		view.queue_free()
	get_tree().quit()
