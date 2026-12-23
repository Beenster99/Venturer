extends Node3D
## The living picture behind the main menu: our boat alongside a quay by moonlight.
## The left third stays dark, because the menu stands there.

const LAMPS: Array[Vector3] = [Vector3(-6.4, 6.9, -46), Vector3(-6.4, 6.9, -16), Vector3(-6.4, 6.9, 17), Vector3(-6.4, 6.9, 44)]
const WARM := Color(1.0, 0.78, 0.56)

var sea: SeaWorld
var _time := 0.0
var _sway := 1.0
var _flicker := 1.0
var _lights: Array[SpotLight3D] = []


func _ready() -> void:
	sea = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	add_child(sea)
	sea.set_view("free")
	sea.apply_scene({
		"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5, "speed_kn": 0.0},
		"environment": {"visibility_m": 14000.0, "sea_state": 1.0, "wind_deg": 285.0, "wind_kn": 5.0, "moon": 0.86, "cloud": 0.34, "weather": "fair"},
		"sun_elevation_deg": -38.0, "sun_azimuth_deg": 330.0})
	var s := sea.sky.state
	s.moon_elevation_deg = 17.0
	s.moon_azimuth_deg = 184.0
	sea.sky.refresh()
	add_child((load("res://world/harbour/quay.tscn") as PackedScene).instantiate())
	_hills()
	var glints := PackedVector4Array()
	for at in LAMPS:
		var l := SpotLight3D.new()
		l.position = at
		l.rotation.x = -PI / 2
		l.spot_angle = 68.0
		l.spot_range = 20.0
		l.spot_attenuation = 0.7
		l.light_color = WARM
		l.light_energy = 0.8
		l.light_specular = 0.6
		l.shadow_enabled = true
		add_child(l)
		_lights.append(l)
		glints.append(Vector4(at.x, at.y, at.z, 1.3))
	# A little light spills from the open conning tower hatch.
	var hatch := OmniLight3D.new()
	hatch.position = Vector3(0.0, 4.9, -1.5)
	hatch.light_color = Color(1.0, 0.45, 0.25)
	hatch.light_energy = 0.05
	hatch.omni_range = 4.0
	add_child(hatch)
	sea.ocean.set_lamps(glints)
	var settings := get_node_or_null("/root/Settings")
	if settings:
		_sway = float(settings.call("get_value", "accessibility/camera_motion"))
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var cam := sea.camera
	var t := _time * TAU
	var drift := Vector3(sin(t / 71.0) * 3.2, sin(t / 47.0) * 0.45, sin(t / 97.0) * 4.0) * _sway
	cam.position = Vector3(17.5, 3.3, -67.0) + drift
	cam.look_at(Vector3(4.5, 6.0, 0.0) + Vector3(sin(t / 83.0) * 0.7, 0, 0) * _sway)
	cam.fov = 44.0
	# One lamp has a poor connection.
	if randf() < 0.004 and not sea.fx.calm:
		_flicker = 0.35
	_flicker = move_toward(_flicker, 1.0, delta * 3.0)
	_lights[1].light_energy = 0.8 * _flicker


func _hills() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 1.0 / 900.0
	noise.fractal_octaves = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tops: Array[Vector3] = []
	const ROWS := 9
	const COLS := 260
	for r in ROWS:
		for c in COLS:
			var a := lerpf(deg_to_rad(95.0), deg_to_rad(300.0), c / (COLS - 1.0))
			var f := r / (ROWS - 1.0)
			var d := lerpf(950.0, 2300.0, f) + 260.0 * sin(a * 5.0) + 120.0 * sin(a * 11.0 + 1.0)
			var p := Vector3(sin(a) * d, 0, -cos(a) * d)
			var rise := sin(minf(f * 1.25, 1.0) * PI * 0.5)
			# Lower in the middle, where the harbour mouth opens to the moon.
			var mouth := smoothstep(0.05, 0.22, absf(a - deg_to_rad(183.0)))
			p.y = -2.0 + rise * (55.0 + 150.0 * (noise.get_noise_2d(p.x, p.z) + 0.45)) * mouth
			st.set_smooth_group(0)
			st.add_vertex(p)
			if r == 2 or r == 4:
				tops.append(p)
	for r in ROWS - 1:
		for c in COLS - 1:
			var i := r * COLS + c
			for k: int in [i, i + COLS, i + 1, i + 1, i + COLS, i + COLS + 1]:
				st.add_index(k)
	st.generate_normals()
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://world/harbour/land.gdshader")
	m.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
	land.material_override = m
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	# Few lights: there is a war on.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 26
	for i in mm.instance_count:
		var p: Vector3 = tops[rng.randi() % tops.size()]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p * 0.985 + Vector3(0, 7, 0)))
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.2, 1.0), rng.randf(), rng.randf()))
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = mm
	var lm := ShaderMaterial.new()
	lm.shader = load("res://world/harbour/far_light.gdshader")
	lights.material_override = lm
	lights.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
	add_child(lights)
