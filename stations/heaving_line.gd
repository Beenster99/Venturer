class_name HeavingLine
extends RefCounted
## A coil of rope on the starboard side of the bridge, for taking men off a raft. The boats' own scenes have none,
## so it is hung here at the same height and place in all four classes.

const TURNS := 7
const DROP_M := 0.36


## Hangs a coil on this copy of the bridge, against the plating the telephone is fixed to on the other side.
static func hang(bridge: Node3D) -> void:
	var foot := bridge.find_child("Climb_bridge", true, false) as Node3D
	var wall := 1.12
	for node: Node3D in bridge.find_children("*", "Node3D", true, false):
		if str(node.get_meta("control_id", "")) == "telephone_bridge":
			wall = absf(_place(node, bridge).x)
	if foot == null:
		return
	var coil := Node3D.new()
	coil.name = "HeavingLine"
	coil.set_meta("control_id", "heaving_line")
	coil.set_meta("title", "Heaving line")
	coil.position = Vector3(wall - 0.055, _place(foot, bridge).y + 0.78, _place(foot, bridge).z + 0.42)
	bridge.add_child(coil)
	_add(coil, _rope(), _hemp())
	var hook := CylinderMesh.new()
	hook.top_radius = 0.009
	hook.bottom_radius = 0.009
	hook.height = 0.11
	hook.radial_segments = 10
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.16, 0.17, 0.18)
	steel.metallic = 0.8
	steel.roughness = 0.5
	_add(coil, hook, steel).transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.0, 0.0))
	var reach := Area3D.new()
	reach.collision_layer = 1 << 2
	reach.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, DROP_M + 0.06, 0.26)
	shape.shape = box
	shape.position.y = -DROP_M * 0.5
	reach.add_child(shape)
	coil.add_child(reach)


static func _place(node: Node3D, root: Node3D) -> Vector3:
	var at := node.transform
	var up := node.get_parent()
	while up != root and up is Node3D:
		at = (up as Node3D).transform * at
		up = up.get_parent()
	return at.origin


static func _add(to: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	to.add_child(part)
	return part


## One long rope laid in loops that hang from the hook, each a little out of line with the last, and three turns round the neck.
static func _rope() -> ArrayMesh:
	var line := PackedVector3Array()
	for i in TURNS * 28 + 1:
		var turn := i / 28.0
		var a := turn * TAU
		var loose := sin(turn * 2.4) * 0.012
		var wide := (0.075 + loose) * (0.55 + 0.45 * (0.5 - 0.5 * cos(a)))
		line.append(Vector3(-0.012 - 0.03 * absf(sin(turn * 1.7)), -DROP_M * (0.5 - 0.5 * cos(a)) * (1.0 + loose) + 0.012, sin(a) * wide))
	for i in 3 * 20:
		var a := i / 20.0 * TAU
		line.append(Vector3(-0.026 + cos(a) * 0.036, -0.085 - i * 0.00075, sin(a) * 0.055))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 7
	var run := 0.0
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(way)
		if i > 0:
			run += line[i].distance_to(line[i - 1])
		for j in SIDES + 1:
			var out := side * cos(j * TAU / SIDES) + up * sin(j * TAU / SIDES)
			tool.set_normal(out)
			tool.set_uv(Vector2(j / float(SIDES), run * 24.0))
			tool.add_vertex(line[i] + out * 0.0058)
	for i in line.size() - 1:
		for j in SIDES:
			var a := i * (SIDES + 1) + j
			for corner: int in [a, a + 1, a + SIDES + 1, a + 1, a + SIDES + 2, a + SIDES + 1]:
				tool.add_index(corner)
	tool.generate_tangents()
	return tool.commit()


## Three strands twisted together, drawn small enough to repeat along the rope.
static func _hemp() -> StandardMaterial3D:
	var colour := Image.create(48, 48, true, Image.FORMAT_RGB8)
	var height := Image.create(48, 48, true, Image.FORMAT_RGB8)
	for y in 48:
		for x in 48:
			var strand := absf(sin((x + y) / 48.0 * PI * 3.0))
			var fibre := 0.86 + 0.14 * sin((x * 5.0 - y * 11.0) * 0.9) * sin(y * 2.3 + x)
			colour.set_pixel(x, y, Color(0.50, 0.41, 0.27) * (0.35 + 0.65 * strand) * fibre)
			height.set_pixel(x, y, Color.WHITE * strand)
	height.bump_map_to_normal_map(3.0)
	colour.generate_mipmaps()
	height.generate_mipmaps()
	var hemp := StandardMaterial3D.new()
	hemp.albedo_texture = ImageTexture.create_from_image(colour)
	hemp.normal_enabled = true
	hemp.normal_texture = ImageTexture.create_from_image(height)
	hemp.roughness = 0.95
	hemp.cull_mode = BaseMaterial3D.CULL_DISABLED
	return hemp
