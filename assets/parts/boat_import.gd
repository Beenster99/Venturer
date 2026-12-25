@tool
extends EditorScenePostImport
## Turns a boat mesh made by assets/parts/make/kit.py into a working interior: shared materials, control and gauge
## metadata, pointing areas, collision, markers and lamps. The notes the kit left on each node say what it is.

const MATERIALS := "res://assets/parts/materials/%s.tres"

var _dials: Material


func _post_import(scene: Node) -> Object:
	var folder := get_source_file().get_base_dir()
	var dial_path := folder.path_join("dials_%s.tres" % folder.get_file())
	if ResourceLoader.exists(dial_path):
		_dials = load(dial_path)
	var room := StaticBody3D.new()
	room.name = "Collision"
	room.collision_layer = 1
	room.collision_mask = 0
	scene.add_child(room)
	room.owner = scene
	for node in scene.find_children("*", "Node3D", true, false):
		if node != room:
			_convert(node, scene, room)
	return scene


func _convert(node: Node3D, scene: Node, room: StaticBody3D) -> void:
	if node is MeshInstance3D:
		_paint(node)
	var notes: Dictionary = node.get_meta("extras", {})
	if node.has_meta("extras"):
		node.remove_meta("extras")
	if notes.has("solid"):
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = _vec(notes.solid)
		shape.shape = box
		shape.transform = node.transform
		shape.name = node.name
		node.get_parent().remove_child(node)
		node.free()
		room.add_child(shape)
		shape.owner = scene
		return
	if notes.has("marker"):
		_marker(node, notes, scene)
		return
	if notes.has("lamp"):
		_lamp(node, notes, scene)
		return
	for key: String in notes:
		if key != "area" and key != "body":
			node.set_meta(key, _vec(notes[key]) if notes[key] is Array and notes[key].size() == 3 else notes[key])
	if notes.has("area"):
		var area := Area3D.new()
		area.name = "Point"
		area.collision_layer = 1 << 2
		area.collision_mask = 0
		area.monitoring = false
		area.position = _vec(notes.area.slice(0, 3))
		node.add_child(area)
		area.owner = scene
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = _vec(notes.area.slice(3, 6))
		shape.shape = box
		area.add_child(shape)
		shape.owner = scene
	if notes.has("body"):  # a door: something solid that moves with its leaf
		var leaf := AnimatableBody3D.new()
		leaf.name = "Body"
		leaf.collision_layer = 1
		leaf.collision_mask = 0
		leaf.sync_to_physics = false
		leaf.position = _vec(notes.body.slice(0, 3))
		node.add_child(leaf)
		leaf.owner = scene
		var bar := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size = _vec(notes.body.slice(3, 6))
		bar.shape = slab
		leaf.add_child(bar)
		bar.owner = scene
	if not node is GeometryInstance3D:
		return
	# Only the light stand-ins cast shadows. A moving part that took part in the bounce light would make all of it
	# be worked out again every frame.
	if notes.has("shadow"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		return
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		(node.mesh as ArrayMesh).shadow_mesh = null  # Never needed without shadows, and two fifths of the file.
	if notes.has("control_id") or notes.has("gauge") or notes.has("scope") or notes.has("scope_part") \
			or notes.has("loose"):
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _paint(node: MeshInstance3D) -> void:
	node.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	for i in node.mesh.get_surface_count():
		var id: String = node.mesh.surface_get_material(i).resource_name if node.mesh.surface_get_material(i) else ""
		if id == "dials" and _dials:
			node.mesh.surface_set_material(i, _dials)
		elif ResourceLoader.exists(MATERIALS % id):
			node.mesh.surface_set_material(i, load(MATERIALS % id))
		else:
			push_warning("No material named '%s'" % id)


func _marker(node: Node3D, notes: Dictionary, scene: Node) -> void:
	var marker := Marker3D.new()
	var parent := node.get_parent()
	marker.transform = node.transform
	marker.gizmo_extents = 0.1
	var id := String(node.name)
	parent.remove_child(node)
	node.free()
	marker.name = "eyepiece" if notes.marker == "eyepiece" else id
	parent.add_child(marker)
	marker.owner = scene
	for key: String in notes:
		if key != "marker":
			marker.set_meta(key, notes[key])


func _lamp(node: Node3D, notes: Dictionary, scene: Node) -> void:
	var kind: String = notes.lamp
	var light: Light3D
	if notes.has("spot"):
		var spot := SpotLight3D.new()
		spot.spot_range = notes.range
		spot.spot_angle = notes.spot
		spot.spot_angle_attenuation = 0.7
		spot.spot_attenuation = 1.3
		light = spot
		light.basis = Basis(Vector3.RIGHT, -PI / 2.0) if kind in ["dial", "day"] else Basis(Vector3.UP, PI)
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = notes.range
		omni.omni_attenuation = 1.7
		light = omni
	light.name = "Light"
	light.position = Vector3(0, 0, notes.offset) if kind != "dial" else Vector3(0, -0.03, 0)
	if notes.has("drop"):
		light.position = Vector3(0, -float(notes.drop), 0)
	light.light_energy = notes.energy
	light.light_color = Color(1.0, 0.10, 0.04) if kind == "red" else Color(1.0, 0.84, 0.66)
	light.light_size = 0.03
	light.shadow_enabled = int(notes.shadow) == 1
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.0
	light.shadow_blur = 1.4
	light.light_volumetric_fog_energy = 1.0
	light.set_meta("energy", notes.energy)
	light.set_meta("kind", kind)
	node.add_child(light)
	light.owner = scene
	if kind == "day":
		_sky_overhead(node, light, scene)
		return
	light.add_to_group("lamps_red" if kind == "red" else "lamps_white", true)
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.set_meta("lamp_kind", kind)
		if kind == "dial":
			(node as MeshInstance3D).mesh.surface_set_material(0, load(MATERIALS % "lamp_dial"))


## Daylight falling through an open hatch, and the patch of sky seen up through it. The interior's script sets both.
func _sky_overhead(node: Node3D, light: Light3D, scene: Node) -> void:
	light.light_color = Color.WHITE
	light.light_size = 0.25
	light.light_volumetric_fog_energy = 2.5
	light.visible = false
	var sky := MeshInstance3D.new()
	sky.name = "Sky"
	var disc := QuadMesh.new()
	disc.size = Vector2(1.6, 1.6)
	disc.orientation = PlaneMesh.FACE_Y
	disc.flip_faces = true
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color.BLACK
	disc.material = glow
	sky.mesh = disc
	sky.position.y = 0.4
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.add_child(sky)
	sky.owner = scene


func _vec(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])
