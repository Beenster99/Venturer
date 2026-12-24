class_name DamageThings
extends RefCounted
## Small things that float about in a flooded boat. make() returns {node, half, sinks}: half its height, and how deep it lies in the water.

const KINDS: Array[String] = ["paper", "crate", "mug", "cap", "potato", "vest", "book", "tin", "paper", "potato", "plank", "bottle"]


static func make(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var st := SurfaceTool.new()
	var node := MeshInstance3D.new()
	var half := 0.03
	var sinks := 0.0
	var tone := Color(0.6, 0.6, 0.55)
	var rough := 0.8
	match kind:
		"paper":
			_box(st, Vector3(0.20, 0.002, 0.29) * rng.randf_range(0.6, 1.0), Vector3.ZERO)
			half = 0.004
			sinks = -0.004
			tone = Color(0.66, 0.61, 0.47)
		"crate":
			for y: float in [-0.09, 0.0, 0.09]:
				for s: float in [-1.0, 1.0]:
					_box(st, Vector3(0.42, 0.07, 0.012), Vector3(0, y, s * 0.14))
					_box(st, Vector3(0.012, 0.07, 0.28), Vector3(s * 0.21, y, 0))
			_box(st, Vector3(0.41, 0.012, 0.27), Vector3(0, -0.12, 0))
			half = 0.13
			sinks = 0.04
			tone = Color(0.42, 0.31, 0.18)
		"plank":
			_box(st, Vector3(0.09, 0.02, 0.62), Vector3.ZERO)
			half = 0.01
			sinks = 0.004
			tone = Color(0.45, 0.33, 0.20)
		"mug":
			_tube(st, [Vector2(0.04, -0.045), Vector2(0.042, 0.045), Vector2(0.037, 0.045), Vector2(0.035, -0.035), Vector2(0.0, -0.035)])
			half = 0.045
			sinks = 0.02
			tone = Color(0.72, 0.72, 0.66)
			rough = 0.25
		"cap":
			_tube(st, [Vector2(0.095, -0.025), Vector2(0.098, 0.01), Vector2(0.135, 0.035), Vector2(0.10, 0.05), Vector2(0.0, 0.045)])
			half = 0.025
			sinks = 0.0
			tone = Color(0.06, 0.07, 0.10)
		"potato":
			var ball := SphereMesh.new()
			ball.radius = 0.036
			ball.height = 0.062
			ball.radial_segments = 10
			ball.rings = 6
			for i in 3:
				st.append_from(ball, 0, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(1.25, 0.9, 1.0)), Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))))
			half = 0.03
			sinks = 0.018
			tone = Color(0.44, 0.33, 0.18)
		"vest":
			for s: float in [-1.0, 1.0]:
				_box(st, Vector3(0.15, 0.07, 0.40), Vector3(s * 0.10, 0, 0))
				_box(st, Vector3(0.13, 0.085, 0.36), Vector3(s * 0.10, 0, 0))
			_box(st, Vector3(0.36, 0.05, 0.06), Vector3(0, 0.02, 0.05))
			half = 0.04
			sinks = 0.0
			tone = Color(0.50, 0.44, 0.31)
			rough = 0.95
		"book":
			_box(st, Vector3(0.14, 0.022, 0.20), Vector3.ZERO)
			half = 0.012
			sinks = 0.008
			tone = Color(0.20, 0.07, 0.05)
		"tin":
			_tube(st, [Vector2(0.0, -0.05), Vector2(0.036, -0.05), Vector2(0.036, 0.05), Vector2(0.0, 0.05)], Basis(Vector3.BACK, PI / 2))
			half = 0.036
			sinks = 0.012
			tone = Color(0.52, 0.50, 0.44)
			rough = 0.3
		"bottle":
			_tube(st, [Vector2(0.0, -0.11), Vector2(0.034, -0.11), Vector2(0.036, 0.03), Vector2(0.014, 0.08), Vector2(0.014, 0.13), Vector2(0.0, 0.13)], Basis(Vector3.BACK, PI / 2 - 0.2))
			half = 0.034
			sinks = 0.014
			tone = Color(0.05, 0.10, 0.04)
			rough = 0.08
	st.generate_normals()
	node.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = tone * rng.randf_range(0.8, 1.15)
	m.albedo_texture = null
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"node": node, "half": half, "sinks": sinks}


static func _box(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size
	st.append_from(b, 0, Transform3D(Basis(), at))


## A turned shape: radius and height from the foot up.
static func _tube(st: SurfaceTool, outline: Array[Vector2], turned: Basis = Basis()) -> void:
	var am := ArrayMesh.new()
	var own := SurfaceTool.new()
	own.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size() - 1:
		for s in 16:
			var a := s / 16.0 * TAU
			var b := (s + 1) / 16.0 * TAU
			var p := outline[i]
			var q := outline[i + 1]
			var v: Array[Vector3] = [Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(b) * p.x, p.y, sin(b) * p.x), Vector3(cos(b) * q.x, q.y, sin(b) * q.x), Vector3(cos(a) * q.x, q.y, sin(a) * q.x)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				own.add_vertex(v[k])
	own.generate_normals()
	own.commit(am)
	st.append_from(am, 0, Transform3D(turned, Vector3.ZERO))
