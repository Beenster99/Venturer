class_name GunPipe
extends RefCounted
## The voice pipe from the bridge to the gun platform, on the port plating abaft the telephone. The boats' own scenes have
## none, so it is fitted here in all four classes. Its lid lifts when the gun's crew is spoken to.

const PIPE_M := 0.024
const MOUTH_M := 0.058
const TALL_M := 0.98         ## the mouth above the gratings
const OUT_M := 0.13          ## the mouth from the plating
const SIDES := 24


static func fit(bridge: Node3D) -> void:
	var foot := bridge.find_child("Climb_bridge", true, false) as Node3D
	var telephone: Node3D = null
	for node: Node3D in bridge.find_children("*", "Node3D", true, false):
		if str(node.get_meta("control_id", "")) == "telephone_bridge":
			telephone = node
	if foot == null or telephone == null:
		return
	var at := HeavingLine._place(telephone, bridge)
	var pipe := Node3D.new()
	pipe.name = "GunPipe"
	pipe.position = Vector3(at.x + 0.05, HeavingLine._place(foot, bridge).y, at.z + 0.56)
	bridge.add_child(pipe)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.50, 0.37, 0.17)
	brass.metallic = 1.0
	brass.roughness = 0.38
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.20, 0.22, 0.23)
	paint.roughness = 0.6
	# Up the plating, over in a swan neck, and open towards the man who speaks.
	var line := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.40, 0.0), Vector3(0.0, TALL_M - 0.14, 0.0)])
	var wide := PackedFloat32Array([PIPE_M, PIPE_M, PIPE_M])
	for i in range(1, 9):
		var a := i / 8.0 * deg_to_rad(62.0)
		line.append(Vector3(0.10 * (1.0 - cos(a)), TALL_M - 0.14 + 0.10 * sin(a), 0.0))
		wide.append(PIPE_M)
	var way := (line[-1] - line[-2]).normalized()
	for i in range(1, 8):
		var share := i / 7.0
		line.append(line[10] + way * 0.075 * share)
		wide.append(lerpf(PIPE_M, MOUTH_M, share * share))
	HeavingLine._add(pipe, _tube(line, wide), brass)
	for up: float in [0.24, 0.62]:
		var clip := BoxMesh.new()
		clip.size = Vector3(0.062, 0.030, 0.085)
		HeavingLine._add(pipe, clip, paint).position = Vector3(-0.012, up, 0.0)
	# A white tally on the plating above it, as there is on every pipe that is needed in a hurry.
	var tally := BoxMesh.new()
	tally.size = Vector3(0.006, 0.075, 0.20)
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.72, 0.69, 0.58)
	ivory.roughness = 0.7
	HeavingLine._add(pipe, tally, ivory).position = Vector3(-0.02, TALL_M + 0.13, 0.0)
	var word := Label3D.new()
	word.text = "GUN"
	word.font_size = 64
	word.pixel_size = 0.0009
	word.outline_size = 0
	word.modulate = Color(0.09, 0.09, 0.09)
	word.shaded = true
	word.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.0155, TALL_M + 0.13, 0.0))
	pipe.add_child(word)
	# The lid, hinged at the upper edge of the mouth.
	var across := Vector3(way.y, -way.x, 0.0)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.set_meta("control_id", "gun_pipe")
	lid.set_meta("title", "Voice pipe to the gun")
	lid.set_meta("axis", Vector3.BACK)
	lid.set_meta("min_deg", 0.0)
	lid.set_meta("max_deg", 105.0)
	lid.transform = Transform3D(Basis(across, way, Vector3.BACK).orthonormalized(), line[-1] - across * MOUTH_M)
	pipe.add_child(lid)
	var plate := CylinderMesh.new()
	plate.top_radius = MOUTH_M * 0.92
	plate.bottom_radius = MOUTH_M + 0.003
	plate.height = 0.010
	plate.radial_segments = SIDES
	HeavingLine._add(lid, plate, brass).position = Vector3(MOUTH_M, 0.005, 0.0)
	var knob := SphereMesh.new()
	knob.radius = 0.011
	knob.height = 0.022
	knob.radial_segments = 12
	knob.rings = 6
	HeavingLine._add(lid, knob, brass).position = Vector3(MOUTH_M * 1.7, 0.017, 0.0)
	var hinge := CylinderMesh.new()
	hinge.top_radius = 0.006
	hinge.bottom_radius = 0.006
	hinge.height = 0.05
	hinge.radial_segments = 10
	HeavingLine._add(lid, hinge, brass).transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	var reach := Area3D.new()
	reach.collision_layer = 1 << 2
	reach.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.19, 0.20, 0.17)
	shape.shape = box
	reach.position = Vector3(MOUTH_M, -0.03, 0.0)
	reach.add_child(shape)
	lid.add_child(reach)


## A round tube along a line in the plane of z = 0, with its own width at each point, closed inside the mouth.
static func _tube(line: PackedVector3Array, wide: PackedFloat32Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := line.size() + 1
	for i in rings:
		var k := mini(i, line.size() - 1)
		var way := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		var side := Vector3(way.y, -way.x, 0.0)
		var at := line[k] if i < line.size() else line[k] - way * 0.07
		var radius := wide[k] if i < line.size() else 0.004
		for j in SIDES + 1:
			var a := j * TAU / SIDES
			tool.set_uv(Vector2(j / float(SIDES), i))
			tool.add_vertex(at + (side * cos(a) + Vector3.BACK * sin(a)) * radius)
	for i in rings - 1:
		for j in SIDES:
			var a := i * (SIDES + 1) + j
			for corner: int in [a, a + SIDES + 1, a + 1, a + 1, a + SIDES + 1, a + SIDES + 2]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()
