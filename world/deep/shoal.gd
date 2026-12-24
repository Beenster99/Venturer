class_name Shoal
extends MultiMeshInstance3D
## A shoal of fish wheeling over a wreck or a rock. The graphics card moves every fish, so a shoal costs one draw call.

static var _fish: ArrayMesh
static var _skin: ShaderMaterial


## spread = how far the shoal ranges, in metres.
func gather(rng: RandomNumberGenerator, spread: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _shape()
	mm.instance_count = rng.randi_range(240, 620)
	var size := rng.randf_range(0.34, 0.8)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size * rng.randf_range(0.75, 1.2)), Vector3.ZERO))
		# Place along the shoal, how far out, how high, and a number of its own.
		mm.set_instance_custom_data(i, Color(rng.randfn(0.0, 0.42), clampf(rng.randfn(0.0, 0.42), -1.2, 1.2), clampf(rng.randfn(0.0, 0.42), -1.2, 1.2), rng.randf()))
	multimesh = mm
	material_override = _material()
	set_instance_shader_parameter("reach", spread)
	set_instance_shader_parameter("start", rng.randf() * TAU)
	custom_aabb = AABB(Vector3(-1.5, -0.35, -1.5) * spread, Vector3(3.0, 0.7, 3.0) * spread)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 110.0


static func _material() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = load("res://world/deep/shoal.gdshader")
	return _skin


## One fish a metre long, nose to -Z: a flattened spindle with a forked tail and a back fin.
static func _shape() -> ArrayMesh:
	if _fish:
		return _fish
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Vector3] = [Vector3(0.0, 0.0, -0.5), Vector3(0.045, 0.085, -0.36), Vector3(0.062, 0.135, -0.14), Vector3(0.045, 0.105, 0.10), Vector3(0.014, 0.036, 0.34)]
	for k in rings.size() - 1:
		for s in 6:
			var a := TAU * s / 6.0
			var b := TAU * (s + 1) / 6.0
			var p := rings[k]
			var q := rings[k + 1]
			var v: Array[Vector3] = [Vector3(cos(a) * p.x, sin(a) * p.y, p.z), Vector3(cos(b) * p.x, sin(b) * p.y, p.z), Vector3(cos(b) * q.x, sin(b) * q.y, q.z), Vector3(cos(a) * q.x, sin(a) * q.y, q.z)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(v[i].x * 3.0, v[i].y, 0.0001).normalized())
				st.add_vertex(v[i])
	for fin: Array in [[Vector3(0, 0, 0.30), Vector3(0, 0.15, 0.52), Vector3(0, 0, 0.43)], [Vector3(0, 0, 0.30), Vector3(0, -0.15, 0.52), Vector3(0, 0, 0.43)], [Vector3(0, 0.11, -0.12), Vector3(0, 0.19, 0.04), Vector3(0, 0.09, 0.14)]]:
		for v: Vector3 in fin:
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(v)
	_fish = st.commit()
	return _fish
