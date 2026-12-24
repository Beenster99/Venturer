extends Node3D
## The glass of a burst lamp: slivers that fall, scatter and lie on the deck until somebody sweeps up.

const COUNT := 26
const GRAVITY := 9.8

static var _glass: StandardMaterial3D

var _field: MultiMesh
var _pieces: Array[Dictionary] = []


func burst(luck: RandomNumberGenerator) -> void:
	_field = MultiMesh.new()
	_field.transform_format = MultiMesh.TRANSFORM_3D
	_field.mesh = _sliver()
	_field.instance_count = COUNT
	var view := MultiMeshInstance3D.new()
	view.multimesh = _field
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.custom_aabb = AABB(Vector3(-1.5, -3.0, -1.5), Vector3(3.0, 3.3, 3.0))
	add_child(view)
	global_rotation = Vector3.ZERO
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	for i in COUNT:
		var out := Vector3(luck.randfn(0.0, 0.55), luck.randf_range(-0.6, 0.7), luck.randfn(0.0, 0.55))
		var from := out.normalized() * 0.03
		# Where it comes to rest: the first solid thing under the place its flight carries it to.
		var fall := sqrt(2.0 * maxf(global_position.y, 0.2) / GRAVITY)
		var lands := from + Vector3(out.x, 0.0, out.z) * fall
		var deck := -global_position.y
		if space:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + lands, global_position + lands + Vector3.DOWN * 4.0, 1))
			if hit:
				deck = hit.position.y - global_position.y
		_pieces.append({"at": from, "speed": out, "deck": deck + 0.003, "turn": Basis.from_euler(Vector3(luck.randf(), luck.randf(), luck.randf()) * TAU),
			"spin": Vector3(luck.randfn(0.0, 1.0), luck.randfn(0.0, 1.0), luck.randfn(0.0, 1.0)).normalized() * luck.randf_range(4.0, 14.0), "size": luck.randf_range(0.5, 1.7), "still": false})
		_show(i)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var moving := false
	for i in _pieces.size():
		var p := _pieces[i]
		if p.still:
			continue
		moving = true
		p.speed.y -= GRAVITY * delta
		p.at += p.speed * delta
		p.turn = Basis((p.spin as Vector3).normalized(), (p.spin as Vector3).length() * delta) * p.turn
		if p.at.y <= p.deck:
			p.at.y = p.deck
			if p.speed.y < -1.2:
				p.speed = Vector3(p.speed.x * 0.45, -p.speed.y * 0.18, p.speed.z * 0.45)
			else:
				p.still = true
				p.turn = Basis(Vector3.UP, i * 2.4)  # Flat on the deck
		_show(i)
	if not moving:
		set_process(false)


func _show(i: int) -> void:
	var p := _pieces[i]
	_field.set_instance_transform(i, Transform3D((p.turn as Basis).scaled(Vector3.ONE * p.size), p.at))


static func _sliver() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for v: Vector3 in [Vector3(-0.007, 0, -0.004), Vector3(0.009, 0, -0.002), Vector3(-0.001, 0, 0.010)]:
		tool.add_vertex(v)
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.62, 0.66, 0.62)
		_glass.roughness = 0.06
		_glass.metallic_specular = 0.9
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(_glass)
	return tool.commit()
