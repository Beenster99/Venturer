class_name TorpedoTail
extends Node3D
## The after end of a 21-inch torpedo, seen when one is drawn back out of its tube to be looked over, and when a spare
## is hauled in. It rides on the tube's own axis; the sim says how far it has come.

const OUT_M := 0.80            ## how far it stands out of the tube while it is worked on
const FROM_HINGE_M := 0.409    ## the tube's middle from the hinge of its rear door
const BODY := 0.262
const SIDES := 40
const CHALK := Vector3(0.10, 0.13, 0.300)

static var _mesh: ArrayMesh
static var _blades: ArrayMesh

var tube := 0
var _out := 0.0
var _shafts: Array[Node3D] = []
var _seat := Vector3.ZERO
var _reach := Area3D.new()
var _chalk := Label3D.new()    # on the door, once somebody has looked this one over


## The tail for the tube behind this rear door. Forward is -Z in the bow, and the other way at the stern.
static func behind(door: Node3D, id: int) -> TorpedoTail:
	if _mesh == null:
		_make()
	var tail := TorpedoTail.new()
	tail.name = "TorpedoTail%d" % id
	tail.tube = id
	var way := -1.0 if door.global_position.z < 0.0 else 1.0
	var boxes := door.find_children("*", "CollisionShape3D", true, false)
	var side := signf((boxes[0] as Node3D).global_position.x - door.global_position.x) if not boxes.is_empty() else 1.0
	tail._seat = Vector3(door.global_position.x + side * FROM_HINGE_M, door.global_position.y, door.global_position.z + way * 0.10)
	tail.basis = Basis.IDENTITY if way < 0.0 else Basis(Vector3.UP, PI)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.40, 0.41, 0.40)
	steel.metallic = 0.45
	steel.roughness = 0.38
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.52, 0.38, 0.19)
	bronze.metallic = 1.0
	bronze.roughness = 0.32
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.material_override = steel
	tail.add_child(body)
	for i in 2:
		var shaft := MeshInstance3D.new()
		shaft.mesh = _blades
		shaft.material_override = bronze
		shaft.position.z = -0.17 + i * 0.09
		shaft.scale.x = 1.0 if i == 0 else -1.0
		shaft.rotation.z = i * 0.5
		tail.add_child(shaft)
		tail._shafts.append(shaft)
	# The door has swung aside with its handle, so the torpedo itself can be taken hold of.
	tail.set_meta("control_id", "tube_door_%d" % id)
	tail._reach.collision_mask = 0
	tail._reach.collision_layer = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 0.5)
	shape.shape = box
	shape.position.z = -0.3
	tail._reach.add_child(shape)
	tail.add_child(tail._reach)
	tail._chalk.text = "OK"
	tail._chalk.font_size = 96
	tail._chalk.pixel_size = 0.0011
	tail._chalk.outline_size = 0
	tail._chalk.modulate = Color(0.93, 0.93, 0.90, 0.95)
	tail._chalk.shaded = true
	tail._chalk.visible = false
	door.add_child(tail._chalk)
	tail._chalk.global_transform = Transform3D(tail.basis * Basis(Vector3.BACK, 0.16), tail._seat + tail.basis * CHALK)
	tail.visible = false
	return tail


## t: the tube's part of the snapshot.
static func wanted_out(t: Dictionary) -> float:
	var p: float = t.get("progress", 0.0)
	match [t.get("state", ""), t.get("stage")]:
		["service", "draw"]: return smoothstep(0.0, 0.3, p)
		["service", "check"]: return 1.0
		["service", "home"]: return 1.0 - smoothstep(0.7, 1.0, p)
		["loading", "haul"]: return 1.6 * (1.0 - smoothstep(0.55, 0.85, p)) if p > 0.55 else -1.0
	return -1.0


func step(delta: float, t: Dictionary) -> void:
	var want := wanted_out(t)
	_chalk.visible = t.get("checked", false)
	_reach.collision_layer = 1 << 2 if t.get("state", "") == "service" else 0
	if want < 0.0:
		_out = -1.0
		visible = false
		return
	_out = want if _out < 0.0 else lerpf(_out, want, 1.0 - exp(-delta * 3.0))
	visible = true
	global_position = _seat + basis.z * (OUT_M * _out - 0.06)
	if t.get("stage") == "check" and t.get("hands", 0) > 0:      # he runs the engine over by hand
		_shafts[0].rotation.z += delta * 1.4
		_shafts[1].rotation.z -= delta * 1.4


static func _make() -> void:
	# (metres forward of the tip of the shaft, radius)
	var line := [Vector2(0.0, 0.018), Vector2(0.03, 0.026), Vector2(0.05, 0.034), Vector2(0.22, 0.050), Vector2(0.24, 0.072), Vector2(0.40, 0.112),
		Vector2(0.60, 0.165), Vector2(0.80, 0.209), Vector2(1.00, 0.240), Vector2(1.20, 0.257), Vector2(1.36, BODY), Vector2(1.372, BODY - 0.004), Vector2(1.384, BODY), Vector2(2.2, BODY)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size():
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		var slope := (b - a).normalized()
		for j in SIDES + 1:
			var around := j * TAU / SIDES
			var out := Vector3(cos(around), sin(around), 0.0)
			tool.set_normal((out * slope.x + Vector3.BACK * slope.y).normalized())
			tool.set_uv(Vector2(j / float(SIDES), line[i].x))
			tool.add_vertex(out * line[i].y + Vector3.FORWARD * line[i].x)
	for i in line.size() - 1:
		for j in SIDES:
			var k := i * (SIDES + 1) + j
			for corner: int in [k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1]:
				tool.add_index(corner)
	_mesh = tool.commit()
	# Four fins, with the rudders behind them.
	var fins := SurfaceTool.new()
	fins.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var turn := Basis(Vector3.BACK, i * TAU / 4.0)
		_plate(fins, turn, [Vector2(0.30, 0.06), Vector2(0.86, 0.19), Vector2(0.74, 0.252), Vector2(0.40, 0.252)], 0.007)
		_plate(fins, turn, [Vector2(0.255, 0.075), Vector2(0.29, 0.075), Vector2(0.385, 0.250), Vector2(0.30, 0.250)], 0.005)
	fins.generate_normals()
	fins.commit(_mesh)
	var screw := SurfaceTool.new()
	screw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 4:
		var turn := Basis(Vector3.BACK, blade * TAU / 4.0)
		var steps := 10
		for face: float in [1.0, -1.0]:
			for i in steps:
				var pair := []
				for k in [i, i + 1]:
					var share: float = k / float(steps)
					var r := lerpf(0.045, 0.205, share)
					var wide: float = 0.075 * sqrt(maxf(0.0, 1.0 - pow(absf(share * 1.7 - 0.7), 3.0))) + 0.004
					var pitch := lerpf(1.05, 0.50, share)
					var chord := Vector3(cos(pitch), 0.0, sin(pitch)) * wide
					var middle := Vector3(0.0, r, face * 0.003)
					pair.append([turn * (middle - chord), turn * (middle + chord)])
				var quad: Array = [pair[0][0], pair[0][1], pair[1][0], pair[1][0], pair[0][1], pair[1][1]]
				if face < 0.0:
					quad.reverse()
				for v: Vector3 in quad:
					screw.add_vertex(v)
	screw.generate_normals()
	_blades = screw.commit()


## A flat fin: its outline as (metres forward, metres out) and half its thickness.
static func _plate(tool: SurfaceTool, turn: Basis, outline: Array, half: float) -> void:
	var at := func(p: Vector2, side: float) -> Vector3: return turn * Vector3(side * half, p.y, -p.x)
	for side: float in [1.0, -1.0]:
		var face := [0, 1, 2, 0, 2, 3]
		if side > 0.0:
			face.reverse()
		for i: int in face:
			tool.add_vertex(at.call(outline[i], side))
	for i in 4:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % 4]
		for v: Vector3 in [at.call(a, 1.0), at.call(b, 1.0), at.call(a, -1.0), at.call(a, -1.0), at.call(b, 1.0), at.call(b, -1.0)]:
			tool.add_vertex(v)
