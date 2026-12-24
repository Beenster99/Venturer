class_name Outline
extends RefCounted
## The thin brass line round whatever the player could use now. It is laid over the fitting's own meshes and taken off
## again, so a fitting nobody points at costs nothing.

const STRENGTH := 0.85

static var _over: ShaderMaterial
static var _line: ShaderMaterial


static func show_on(nodes: Array, on: bool) -> void:
	if _over == null:
		_make()
	for node: Node in nodes:
		if not is_instance_valid(node):
			continue
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			meshes.append(node)
		for mesh: MeshInstance3D in meshes:
			if on and mesh.material_overlay == null:
				mesh.material_overlay = _over
			elif not on and mesh.material_overlay == _over:
				mesh.material_overlay = null


static func _make() -> void:
	_line = ShaderMaterial.new()
	_line.shader = preload("res://stations/shaders/outline_line.gdshader")
	_line.render_priority = 101
	var brass := VTheme.colour("brass")
	_line.set_shader_parameter("colour", Vector3(brass.r, brass.g, brass.b))
	_line.set_shader_parameter("strength", STRENGTH)
	_over = ShaderMaterial.new()
	_over.shader = preload("res://stations/shaders/outline_mark.gdshader")
	_over.render_priority = 100
	_over.next_pass = _line
