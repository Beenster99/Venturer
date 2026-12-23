class_name TorpedoMesh
## The 21-inch Mark VIII: 6.6 m long, bronze and steel, with four fins and twin screws. Bow -Z.

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial


static func shape() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof: Array[Vector2] = [Vector2(0.0, -3.3), Vector2(0.12, -3.28), Vector2(0.2, -3.15), Vector2(0.255, -2.85), Vector2(0.267, -2.5), Vector2(0.267, 1.9), Vector2(0.24, 2.4), Vector2(0.17, 2.85), Vector2(0.08, 3.15), Vector2(0.05, 3.3)]
	for k in prof.size() - 1:
		for s in 20:
			var a := TAU * s / 20.0
			var b := TAU * (s + 1) / 20.0
			var p := prof[k]
			var q := prof[k + 1]
			var v := [Vector3(cos(a) * p.x, sin(a) * p.x, p.y), Vector3(cos(b) * p.x, sin(b) * p.x, p.y), Vector3(cos(b) * q.x, sin(b) * q.x, q.y), Vector3(cos(a) * q.x, sin(a) * q.x, q.y)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				var n: Vector3 = Vector3(v[i].x, v[i].y, 0).normalized()
				st.set_normal((n + Vector3(0, 0, -1.0 if k < 3 else 0.0) * 0.6).normalized())
				st.add_vertex(v[i])
	for f in 4:
		var a := TAU * f / 4.0
		var o := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0) * 0.008
		for sgn: float in [-1.0, 1.0]:
			var pts := [o * 0.2 + Vector3(0, 0, 2.3), o * 0.33 + Vector3(0, 0, 2.75), o * 0.33 + Vector3(0, 0, 3.1), o * 0.08 + Vector3(0, 0, 3.12)]
			for i: int in ([0, 1, 2, 0, 2, 3] if sgn < 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(side.normalized() * sgn)
				st.add_vertex(pts[i] + side * sgn)
	_mesh = st.commit()
	return _mesh


static func paint() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/ships/ship.gdshader")
		_mat.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
		_mat.set_shader_parameter("paint", Color(0.16, 0.17, 0.17))
		_mat.set_shader_parameter("rough", 0.4)
		_mat.set_shader_parameter("metal", 0.4)
	return _mat
