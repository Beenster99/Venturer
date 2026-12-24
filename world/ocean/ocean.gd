class_name Ocean
extends MeshInstance3D
## The visible sea: a fan of triangles that follows the camera, finest close by, reaching past the horizon.

var sim := WaveSim.new()
var time := 0.0
var _waited := 0.0       # since the waves were last worked out
var _mat := ShaderMaterial.new()
var _origin := Vector2.ZERO
var _boils: Array[Dictionary] = []
var _slicks: Array[Dictionary] = []

const QUALITY := {
	"low": [128, 120, 260], "medium": [256, 170, 380], "high": [256, 230, 560], "ultra": [512, 300, 760],
}


func setup(quality: String, sea_seed: int) -> void:
	var q: Array = QUALITY.get(quality, QUALITY.high)
	mesh = _fan_mesh(q[1], q[2])
	custom_aabb = AABB(Vector3(-40000, -400, -40000), Vector3(80000, 800, 80000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shader = load("res://world/ocean/ocean.gdshader")
	_mat.set_shader_parameter("foam_tex", load("res://world/ocean/foam.png"))
	_mat.set_shader_parameter("kelvin", load("res://world/ocean/kelvin.png"))
	_mat.set_shader_parameter("spokes", float(q[1]))
	_mat.set_shader_parameter("rings", float(q[2]))
	_mat.set_shader_parameter("mirror_ships", quality != "low")
	_mat.render_priority = -10
	material_override = _mat
	sim.setup(q[0], sea_seed)


## origin = the boat's true place (x east, z south) in metres, so the waves stay put while the boat moves.
func step(delta: float, origin_x: float, origin_z: float, cam: Camera3D, rest := false) -> void:
	time += delta
	_waited += delta
	_origin = Vector2(fposmod(origin_x, 521.0 * 89.0), fposmod(origin_z, 521.0 * 89.0))
	if not rest:
		sim.step(time, _waited)
		_waited = 0.0
	if sim.ready:
		RenderingServer.global_shader_parameter_set("sea_disp", sim.displacement)
		RenderingServer.global_shader_parameter_set("sea_slope", sim.slopes)
	var l := sim.patch_len
	RenderingServer.global_shader_parameter_set("sea_origin_a", Vector4(
		fposmod(origin_x, l.x * 5.0), fposmod(origin_z, l.x * 5.0), fposmod(origin_x, l.y * 8.0), fposmod(origin_z, l.y * 8.0)))
	var fwd := -cam.global_basis.z
	var yaw := atan2(fwd.x, -fwd.z)
	var h := maxf(absf(cam.global_position.y), 0.4)
	var vfov := deg_to_rad(cam.fov)
	var size := cam.get_viewport().get_visible_rect().size
	var hfov := 2.0 * atan(tan(vfov * 0.5) * size.x / maxf(size.y, 1.0))
	var pitch := asin(clampf(fwd.y, -1.0, 1.0))
	var low := pitch - vfov * 0.5     # steepest downward (or, under water, upward) ray in view
	if cam.global_position.y < 0.0:
		low = -(pitch + vfov * 0.5)
	var half := PI if low < -0.9 else minf(hfov * 0.5 / maxf(cos(low), 0.2) + 0.06, PI)
	var nearest := clampf(h / tan(maxf(-low, 0.004)) * 0.6 - 2.0, 0.15, 400.0) if low > -1.2 else 0.15
	_mat.set_shader_parameter("fan", Vector4(yaw, half, nearest, 45000.0))
	_mat.set_shader_parameter("eye", cam.global_position)
	for i in range(_boils.size() - 1, -1, -1):
		_boils[i].age += delta
		if _boils[i].age > _boils[i].life:
			_boils.remove_at(i)
	var list := PackedVector4Array()
	for b in _boils:
		var f: float = b.age / b.life
		list.append(Vector4(b.x - origin_x, b.z - origin_z, b.radius * (0.35 + 0.65 * sqrt(f)), b.strength * (1.0 - f) * minf(b.age * 4.0, 1.0)))
	while list.size() < 12:
		list.append(Vector4.ZERO)
	_mat.set_shader_parameter("boils", list)
	_mat.set_shader_parameter("boil_count", _boils.size())
	var oil := PackedVector4Array()
	for s in _slicks:
		s.age += delta
		oil.append(Vector4(s.x - origin_x, s.z - origin_z, s.radius * (0.25 + 0.75 * (1.0 - exp(-s.age / 90.0))), smoothstep(0.0, 8.0, s.age) * (1.0 - smoothstep(900.0, 1500.0, s.age))))
	oil.resize(4)
	_mat.set_shader_parameter("slicks", oil)
	_mat.set_shader_parameter("slick_count", _slicks.size())


## A round patch of white, churned water that spreads and fades. Place in true metres.
func add_boil(x: float, z: float, radius: float, strength: float, life: float) -> void:
	if _boils.size() >= 12:
		_boils.pop_front()
	_boils.append({"x": x, "z": z, "radius": radius, "strength": strength, "life": life, "age": 0.0})


## Oil that a dying ship leaves, spreading for some minutes. Place in true metres.
func add_slick(x: float, z: float, radius: float) -> void:
	if _slicks.size() >= 4:
		_slicks.pop_front()
	_slicks.append({"x": x, "z": z, "radius": radius, "age": 0.0})


## Each entry: {pos: Vector2 (relative), yaw: radians, length, beam, speed_mps}
func set_ships(ships: Array) -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	for s: Dictionary in ships.slice(0, 6):
		a.append(Vector4(s.pos.x, s.pos.y, sin(s.yaw), -cos(s.yaw)))
		b.append(Vector4(s.length, s.beam, s.speed_mps, clampf(pow(s.speed_mps / 9.0, 1.6), 0.0, 1.5)))
	var n := a.size()
	while a.size() < 6:
		a.append(Vector4.ZERO)
		b.append(Vector4.ZERO)
	_mat.set_shader_parameter("ship_pos", a)
	_mat.set_shader_parameter("ship_dim", b)
	_mat.set_shader_parameter("ship_count", n)


## Shore lamps that glint on the water: Vector4(x, y, z, brightness), six at most. A brightness below 0 is a red light.
func set_lamps(lamps: PackedVector4Array) -> void:
	_mat.set_shader_parameter("lamp_count", mini(lamps.size(), 6))
	lamps.resize(6)
	_mat.set_shader_parameter("lamps", lamps)


## Height of the water at a place given relative to the boat.
func height_at(rel: Vector2) -> float:
	return sim.height_at(_origin.x + rel.x, _origin.y + rel.y, time)


func _fan_mesh(spokes: int, rings: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		for s in spokes + 1:
			v.append(Vector3(2.0 * s / spokes - 1.0, 0.0, float(r) / rings))
	for r in rings:
		for s in spokes:
			var i := r * (spokes + 1) + s
			idx.append_array(PackedInt32Array([i, i + spokes + 1, i + 1, i + 1, i + spokes + 1, i + spokes + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _exit_tree() -> void:
	sim.free_all()
