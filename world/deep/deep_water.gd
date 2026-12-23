class_name DeepWater
extends Node3D
## What the eye meets below the surface: the glow of the water, sunbeams, drifting specks and a passing shoal.

var _back := MeshInstance3D.new()
var _shafts := MeshInstance3D.new()
var _snow := MultiMeshInstance3D.new()
var _snow_mat := ShaderMaterial.new()


func setup(quality: String) -> void:
	for pair: Array in [[_back, "open_water", -20], [_shafts, "shafts", 6]]:
		var m: MeshInstance3D = pair[0]
		var quad := QuadMesh.new()
		m.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = load("res://world/deep/%s.gdshader" % pair[1])
		mat.render_priority = pair[2]
		m.material_override = mat
		m.custom_aabb = AABB(Vector3.ONE * -50000, Vector3.ONE * 100000)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var beams := _shafts.material_override as ShaderMaterial
	beams.set_shader_parameter("foam_tex", load("res://world/ocean/foam.png"))
	beams.set_shader_parameter("steps", {"low": 7, "medium": 10, "high": 14, "ultra": 22}.get(quality, 14))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = {"low": 500, "medium": 1000, "high": 1800, "ultra": 3000}.get(quality, 1800)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf())))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf()))
	_snow.multimesh = mm
	_snow_mat.shader = load("res://world/deep/snow.gdshader")
	_snow.material_override = _snow_mat
	_snow.custom_aabb = AABB(Vector3.ONE * -50000, Vector3.ONE * 100000)
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)
	visible = false


func step(origin: Vector2, eye_y: float) -> void:
	visible = eye_y < -0.15
	if visible:
		_snow_mat.set_shader_parameter("drift", Vector3(fposmod(origin.x, 26.0), 0, fposmod(origin.y, 26.0)))
