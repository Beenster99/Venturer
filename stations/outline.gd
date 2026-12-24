class_name Outline
extends RefCounted
## The thin brass line round whatever the player could use now. It is laid over the fitting's own meshes and taken off
## again, so a fitting nobody points at costs nothing.

const STRENGTH := 0.85

static var _over: ShaderMaterial
static var _line: ShaderMaterial
static var _bare: ShaderMaterial    ## draws nothing


static func show_on(nodes: Array, on: bool) -> void:
	if _over == null:
		_make()
	for node: Node in nodes:
		if not is_instance_valid(node):
			continue
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			meshes.append(node)
		if meshes.is_empty():  # the eyepiece of a periscope is only a place on its tube
			meshes = node.get_parent().find_children("*", "MeshInstance3D", true, false)
			meshes.append(node.get_parent())
		for thing: Node in meshes:
			var mesh := thing as MeshInstance3D
			if mesh == null or mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			if mesh.has_meta("only_its_line"):
				mesh.visible = on
			if on and mesh.material_overlay == null:
				mesh.material_overlay = _over
			elif not on and mesh.material_overlay == _over:
				mesh.material_overlay = null


## A shape that is never seen itself, for a fitting that is built into the room, such as a ladder.
static func shape_for(mesh: Mesh) -> MeshInstance3D:
	if _over == null:
		_make()
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = _bare
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.set_meta("only_its_line", true)
	out.visible = false
	return out


static func _make() -> void:
	_bare = ShaderMaterial.new()
	_bare.shader = preload("res://stations/shaders/outline_mark.gdshader")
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
