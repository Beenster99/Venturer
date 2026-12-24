extends Node3D
## One fire close up, for judging the flame shader quickly. Give a folder; it saves flames.png.

func _ready() -> void:
	var w := WorldEnvironment.new()
	w.environment = load("res://assets/boats/t_class/environment.tres")
	add_child(w)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 0.7, 2.6)
	cam.fov = 60
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(5, 0.05, 1.2)
	wall.mesh = box
	add_child(wall)
	var back := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(5, 3, 0.05)
	back.mesh = b2
	back.position = Vector3(0, 1, -0.6)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.45, 0.43, 0.38)
	back.material_override = paint
	wall.material_override = paint
	add_child(back)
	for i in 3:
		for k in 5:
			var card := MeshInstance3D.new()
			card.mesh = QuadMesh.new()
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/damage/flame.gdshader")
			m.set_shader_parameter("noise_tex", DamageRoom.NOISE)
			m.set_shader_parameter("beat", i * 3.7 + k * 1.31)
			m.set_shader_parameter("size", [0.45, 0.8, 1.2][i] * [1.0, 0.8, 0.7, 0.55, 0.5][k])
			card.material_override = m
			card.position = Vector3([-1.2, -0.2, 1.0][i] + [0.0, 0.13, -0.15, 0.24, -0.25][k] * [0.45, 0.8, 1.2][i], 0.03, 0.05 * k - 0.1)
			card.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
			add_child(card)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.43, 0.13)
		l.light_energy = 1.0
		l.position = Vector3([-1.2, -0.2, 1.0][i], 0.5, 0.2)
		add_child(l)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/flames.png")
	get_tree().quit()
