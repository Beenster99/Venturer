class_name FoamTrail
extends MeshInstance3D
## A ribbon of foam laid behind something that moves. Points are kept in true metres (east, south).

var life := 180.0
var start_width := 6.0
var end_width := 18.0
var strength := 0.8
var spacing := 14.0
var every := 0.05      ## seconds between two drawings of it; longer for one far off
var dead := false      ## Set when the maker is gone; frees itself once faded.

var _pts: Array[Vector4] = []   # x, z, when it was laid, strength (relative to the anchor)
var _clock := 0.0
var _anchor_x := 0.0
var _anchor_z := 0.0
var _mesh := ImmediateMesh.new()
var _head := Vector4.ZERO
var _tick := 0.0


func setup(is_torpedo: bool) -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9000, -80, -9000), Vector3(18000, 160, 18000))
	var m := ShaderMaterial.new()
	m.shader = load("res://world/fx/trail.gdshader")
	m.set_shader_parameter("foam_tex", load("res://world/ocean/foam.png"))
	m.set_shader_parameter("bubbles", 1.0 if is_torpedo else 0.0)
	m.render_priority = -5
	material_override = m


func lay(x: float, z: float, amount: float) -> void:
	if _pts.is_empty():
		_anchor_x = x
		_anchor_z = z
	_head = Vector4(x - _anchor_x, z - _anchor_z, _clock, amount)
	if _pts.is_empty() or Vector2(_pts[-1].x - _head.x, _pts[-1].y - _head.y).length() > spacing:
		_pts.append(_head)


func step(delta: float, origin_x: float, origin_z: float) -> void:
	position = Vector3(_anchor_x - origin_x, 0, _anchor_z - origin_z)
	_clock += delta
	while not _pts.is_empty() and _clock - _pts[0].z > life:
		_pts.remove_at(0)
	if dead and _pts.is_empty():
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = every
	_mesh.clear_surfaces()
	if not is_visible_in_tree():
		return
	var list: Array[Vector4] = _pts.duplicate()
	if not dead:
		list.append(_head)
	if list.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in list.size():
		var p := list[i]
		var a := list[maxi(i - 1, 0)]
		var b := list[mini(i + 1, list.size() - 1)]
		var dir := Vector2(b.x - a.x, b.y - a.y).normalized()
		var f := clampf((_clock - p.z) / life, 0.0, 1.0)
		var half := lerpf(start_width, end_width, sqrt(f)) * 0.5
		var c := Color(1, 1, 1, p.w * strength * pow(1.0 - f, 1.4))
		for s: float in [-1.0, 1.0]:
			_mesh.surface_set_color(c)
			_mesh.surface_set_uv(Vector2(s * 0.5 + 0.5, 0))
			_mesh.surface_add_vertex(Vector3(p.x - dir.y * half * s, 0, p.y + dir.x * half * s))
	_mesh.surface_end()
