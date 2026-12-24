class_name CanoeBag
extends RefCounted
## The folding canoe in its canvas valise, lying on the deck of the bridge along the starboard plating, below the
## lifebuoy. The boats' own scenes have none, so it is stowed here in all four classes.

const TALL := 1.04
const WIDE := 0.30
const DEEP := 0.17
const ABAFT_M := 0.80        ## from the ladder


static func stow(bridge: Node3D) -> void:
	var foot := bridge.find_child("Climb_bridge", true, false) as Node3D
	var line := bridge.get_node_or_null("HeavingLine") as Node3D
	if foot == null or line == null:
		return
	var bag := Node3D.new()
	bag.name = "CanoeBag"
	bag.set_meta("control_id", "folboat")
	bag.set_meta("title", "Folding canoe")
	# Laid down: its length along the boat, its broad side on the gratings, the buckles up.
	bag.transform = Transform3D(Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT),
		Vector3(line.position.x - 0.10, HeavingLine._place(foot, bridge).y + DEEP / 2.0 + 0.01, HeavingLine._place(foot, bridge).z + ABAFT_M))
	bridge.add_child(bag)
	HeavingLine._add(bag, _sack(), _canvas())
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.13, 0.075, 0.04)
	leather.roughness = 0.6
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.55, 0.42, 0.20)
	brass.metallic = 1.0
	brass.roughness = 0.42
	for up: float in [-0.30, 0.02, 0.33]:
		var strap := _band(up, 0.036)
		HeavingLine._add(bag, strap, leather)
		var buckle := TorusMesh.new()
		buckle.inner_radius = 0.016
		buckle.outer_radius = 0.022
		buckle.rings = 4
		buckle.ring_segments = 6
		HeavingLine._add(bag, buckle, brass).transform = Transform3D(Basis(Vector3.BACK, PI / 2.0) * Basis(Vector3.UP, PI / 4.0), Vector3(-_half(up).x - 0.016, up, 0.0))
	# Two paddles, taken apart, pushed under the straps on top.
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.23, 0.12)
	wood.roughness = 0.55
	for side: float in [-1.0, 1.0]:
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.014
		shaft.bottom_radius = 0.014
		shaft.height = 0.86
		shaft.radial_segments = 12
		HeavingLine._add(bag, shaft, wood).position = Vector3(-DEEP / 2.0 - 0.008, -0.05, side * 0.085)
		var blade := SphereMesh.new()
		blade.radius = 0.5
		blade.height = 1.0
		HeavingLine._add(bag, blade, wood).transform = Transform3D(Basis.from_scale(Vector3(0.020, 0.30, 0.105)), Vector3(-DEEP / 2.0 - 0.008, 0.45, side * 0.085))
	var reach := Area3D.new()
	reach.collision_layer = 1 << 2
	reach.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(DEEP + 0.04, TALL, WIDE + 0.06)
	shape.shape = box
	reach.add_child(shape)
	bag.add_child(reach)


## Half its depth and width at this height: pulled in by the straps, slack between them, gathered at the neck.
static func _half(up: float) -> Vector2:
	var share := up / TALL + 0.5
	var full := 1.0 - 0.28 * smoothstep(0.86, 1.0, share) - 0.10 * smoothstep(0.08, 0.0, share)
	for strap: float in [-0.30, 0.02, 0.33]:
		full -= 0.10 * exp(-pow((up - strap) / 0.045, 2.0))
	return Vector2(DEEP, WIDE) * 0.5 * full


static func _point(up: float, a: float) -> Vector3:
	var half := _half(up)
	var c := cos(a)
	var s := sin(a)
	# A rounded box, with the lumps of the folded ribs showing through.
	var lump := 1.0 + 0.030 * sin(up * 23.0 + a * 3.0) + 0.018 * sin(up * 9.0 - a * 5.0)
	return Vector3(signf(c) * pow(absf(c), 0.55) * half.x * lump, up, signf(s) * pow(absf(s), 0.55) * half.y * lump)


static func _sack() -> ArrayMesh:
	return _wrap(-TALL / 2.0, TALL / 2.0, 72, 0.0, true)


static func _band(up: float, wide: float) -> ArrayMesh:
	return _wrap(up - wide / 2.0, up + wide / 2.0, 2, 0.012, false)


static func _wrap(from: float, to: float, rows: int, proud: float, lid: bool) -> ArrayMesh:
	const ROUND := 40
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows + 1:
		var up := lerpf(from, to, float(row) / rows)
		for i in ROUND + 1:
			var a := i * TAU / ROUND
			var p := _point(up, a)
			tool.set_uv(Vector2(float(i) / ROUND * 0.9, up) * 6.0)
			tool.add_vertex(p + Vector3(p.x, 0.0, p.z).normalized() * proud)
	for row in rows:
		for i in ROUND:
			var a := row * (ROUND + 1) + i
			for corner: int in [a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1]:
				tool.add_index(corner)
	if lid:
		var top := (rows + 1) * (ROUND + 1)
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(Vector3(0.0, to + 0.015, 0.0))
		for i in ROUND:
			for corner: int in [rows * (ROUND + 1) + i, rows * (ROUND + 1) + i + 1, top]:
				tool.add_index(corner)
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


## Waterproofed cotton duck, close woven and a little stained.
static func _canvas() -> StandardMaterial3D:
	var colour := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var height := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var dirt := FastNoiseLite.new()
	dirt.frequency = 0.05
	for y in 64:
		for x in 64:
			var weave := 0.5 + 0.5 * sin(x * TAU / 4.0) * sin(y * TAU / 4.0)
			colour.set_pixel(x, y, Color(0.27, 0.27, 0.17) * (0.72 + 0.28 * weave) * (1.0 + 0.25 * dirt.get_noise_2d(x, y)))
			height.set_pixel(x, y, Color.WHITE * weave)
	height.bump_map_to_normal_map(1.2)
	colour.generate_mipmaps()
	height.generate_mipmaps()
	var canvas := StandardMaterial3D.new()
	canvas.albedo_texture = ImageTexture.create_from_image(colour)
	canvas.normal_enabled = true
	canvas.normal_texture = ImageTexture.create_from_image(height)
	canvas.roughness = 0.9
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	return canvas
